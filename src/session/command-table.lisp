;;;; The command table: the one stored table (*command-table*), the definition
;;;; lock, and the three macros that write it (defcommand, defquery,
;;;; define-parameter-type), plus the string type and the commands query. See
;;;; SL-011 design § The command table and phase-03-api.md.

(in-package #:orrery.session)

;;; The macro-time environment

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *command-table* (make-table)
    "The published command table: the one place a table is stored. defcommand,
defquery and define-parameter-type are its only writers.")

  (defvar *compile-time-types* '()
    "Type names that define-parameter-type has seen while compiling; read only by
the defining macros, to check a parameter's type at macroexpansion. Never
cleared: a name stays known for the image's life, and a parameter whose type
was compiled but never loaded is refused at the call (bad-arguments).")

  (defun known-parameter-type-p (name)
    "True when NAME is a defined parameter type, or was defined earlier in the file being compiled."
    (or (member name *compile-time-types*)
        (find-type *command-table* name)))

  (defun definition-error (macro form control &rest arguments)
    "Signal a definition error for MACRO's FORM, formatted from CONTROL and ARGUMENTS."
    (error "~A: ~S: ~A." macro form (apply #'format nil control arguments)))

  (defun lambda-list-keyword-p (form)
    "True when FORM is a lambda-list keyword."
    (and (symbolp form)
         (plusp (length (symbol-name form)))
         (char= #\& (char (symbol-name form) 0))))

  (defun parse-parameter (macro form optional-p)
    "The parameter FORM of MACRO, OPTIONAL-P when it follows &OPTIONAL."
    (cond
      ((not (consp form))
       (definition-error macro form "a parameter must be a (name type) list"))
      ((and optional-p (= (length form) 2))
       (definition-error macro form "an optional parameter needs a default"))
      ((/= (length form) (if optional-p 3 2))
       (definition-error macro form "~:[a required~;an optional~] parameter must have ~D elements"
                         optional-p (if optional-p 3 2)))
      ((not (and (symbolp (first form)) (symbolp (second form))))
       (definition-error macro form "a parameter's name and type must be symbols"))
      ((not (known-parameter-type-p (second form)))
       (definition-error macro form "~S is not a defined parameter type" (second form)))
      (t form)))

  (defun parse-lambda-list (macro lambda-list)
    "The required and optional parameters of MACRO's LAMBDA-LIST, as two lists."
    (let ((required '())
          (optional '())
          (optional-p nil))
      (dolist (form lambda-list)
        (if (lambda-list-keyword-p form)
            (if (eq form '&optional)
                (if optional-p
                    (definition-error macro lambda-list "a second &OPTIONAL")
                    (setf optional-p t))
                (definition-error macro lambda-list
                                  "unsupported lambda-list keyword ~A" form))
            (if optional-p
                (push (parse-parameter macro form t) optional)
                (push (parse-parameter macro form nil) required))))
      (values (nreverse required) (nreverse optional))))

  (defun stripped-lambda-list (required optional)
    "The DEFUN lambda list for REQUIRED and OPTIONAL parameters."
    (append (mapcar #'first required)
            (when optional
              (cons '&optional
                    (mapcar (lambda (parameter)
                              (list (first parameter) (third parameter)))
                            optional)))))

  (defun parameter-form (parameter optional-p)
    "The MAKE-PARAMETER form for PARAMETER, OPTIONAL-P when it is optional."
    `(make-parameter ',(first parameter) ',(second parameter) ,optional-p))

  (defun parameter-forms (required optional)
    "The MAKE-PARAMETER forms for REQUIRED and OPTIONAL parameters, in order."
    (append (mapcar (lambda (parameter) (parameter-form parameter nil)) required)
            (mapcar (lambda (parameter) (parameter-form parameter t)) optional)))

  (defun split-docstring (body)
    "BODY's leading docstring, when it has one, and the rest of BODY."
    (if (and (stringp (first body)) (rest body))
        (values (first body) (rest body))
        (values nil body)))

  (defun query-clause-p (form)
    "True when FORM is a query clause."
    (and (consp form) (member (first form) '(:fields :line))))

  (defun parse-query-clauses (macro form body)
    "The :FIELDS and :LINE clauses of BODY, and BODY without them."
    (let ((fields nil)
          (line nil)
          (fields-p nil)
          (line-p nil))
      (loop while (query-clause-p (first body))
            for clause = (pop body)
            do (case (first clause)
                 (:fields
                  (when fields-p
                    (definition-error macro clause "a second :FIELDS clause"))
                  (setf fields-p t
                        fields (rest clause)))
                 (:line
                  (when line-p
                    (definition-error macro clause "a second :LINE clause"))
                  (setf line-p t
                        line (rest clause)))))
      (unless fields-p
        (definition-error macro form "a :FIELDS clause is missing"))
      (unless line-p
        (definition-error macro form "a :LINE clause is missing"))
      (dolist (field line)
        (unless (assoc field fields :test #'eq)
          (definition-error macro form
                             "the :LINE field ~S is not a :FIELDS name" field)))
      (dolist (remaining body)
        (when (query-clause-p remaining)
          (definition-error macro remaining
                            "a query clause must come before the body")))
      (values fields line body)))

  (defun definition-function (name required optional doc body)
    "The DEFUN form for a definition of NAME."
    `(defun ,name ,(stripped-lambda-list required optional)
       ,@(when doc (list doc))
       ,@body))

  (defun expand-definition (kind name lambda-list doc body fields line)
    "The expansion of a command or query definition of NAME by KIND."
    (let ((macro (if (eq kind :query) 'defquery 'defcommand))
          (before (gensym "BEFORE")))
      (multiple-value-bind (required optional)
          (parse-lambda-list macro lambda-list)
        `(progn
           (declaim (ftype function ,name))
           (with-definition-lock
             (let ((,before *command-table*))
               (check-definition ,before ',name ,kind)
               ,(definition-function name required optional doc body)
               (publish-table
                (table-add-entry
                 ,before
                 (make-entry :name ',name :kind ,kind
                             :parameters (list ,@(parameter-forms required optional))
                             :documentation ,doc
                             ,@(when (eq kind :query)
                                 `(:fields ',fields :line ',line))
                             :function #',name)))
               ',name)))))))

;;; The lock and its test seam

(defvar *definition-lock* (sb-thread:make-mutex :name "orrery definition lock"))

(defvar *definition-stage-hook* nil
  "Test seam. NIL, or a function of one argument called with :BLOCKED when a
definition finds the lock held by another thread (just before it waits) and with
:PUBLISH when a definition holds the lock and is about to publish. Bind it in the
thread that should observe or pause; a binding is not seen by other threads.")

(defun note-definition-stage (stage)
  "Tell *definition-stage-hook*, when there is one, that a definition is at STAGE."
  (when *definition-stage-hook*
    (funcall *definition-stage-hook* stage)))

(defun call-with-definition-lock (function)
  "Call FUNCTION holding the definition lock; return its values. The lock is not
recursive: a definition inside a definition signals an error rather than deadlock."
  (unless (sb-thread:grab-mutex *definition-lock* :waitp nil)
    (note-definition-stage :blocked)
    (sb-thread:grab-mutex *definition-lock*))
  (unwind-protect (funcall function)
    (sb-thread:release-mutex *definition-lock*)))

(defmacro with-definition-lock (&body body)
  "Run BODY holding the definition lock (CALL-WITH-DEFINITION-LOCK)."
  `(call-with-definition-lock (lambda () ,@body)))

(defun check-definition (table name kind)
  "Signal an error when TABLE cannot take an entry of NAME and KIND (the wire name
is held by another symbol or kind). Change nothing."
  (table-add-entry table (make-entry :name name :kind kind)))

(defun publish-table (table)
  "Make TABLE the published command table: the one SETF of *command-table*."
  (note-definition-stage :publish)
  (setf *command-table* table))

;;; The defining macros

(defmacro defcommand (name lambda-list &body body)
  "Define NAME as a command and publish it in *command-table*. Return NAME.

LAMBDA-LIST holds required parameters (NAME TYPE) and, after &OPTIONAL,
optional parameters (NAME TYPE DEFAULT); no other lambda-list keyword is
accepted, and every TYPE must be a defined parameter type. A leading docstring
is the command's documentation, as for DEFUN.

The author contract for BODY is check, then change: BODY checks everything
that could make it refuse before it changes any state, and calls REFUSE only
before its first change, so a refused request has changed nothing."
  (multiple-value-bind (doc body) (split-docstring body)
    (expand-definition :command name lambda-list doc body nil nil)))

(defmacro defquery (name lambda-list &body body)
  "Define NAME as a query, with its :FIELDS and :LINE clauses, and publish it in
*COMMAND-TABLE*. Return NAME.

LAMBDA-LIST is as for DEFCOMMAND. A leading docstring is the query's
documentation. Exactly one (:FIELDS (NAME TYPE) ...) clause and exactly one
(:LINE NAME ...) clause follow the docstring, in either order; each :LINE name
must be a :FIELDS name. The clauses describe one item of the body's list, and
are removed from the function's body."
  (let ((form `(defquery ,name ,lambda-list ,@body)))
    (multiple-value-bind (doc body) (split-docstring body)
      (multiple-value-bind (fields line body)
          (parse-query-clauses 'defquery form body)
        (expand-definition :query name lambda-list doc body fields line)))))

(defmacro define-parameter-type (name &rest options)
  "Define NAME as a parameter type, with :PARSE and an optional :RESOLVE. Return
NAME.

PARSE runs in the socket thread and turns a JSON argument into a value or NIL;
RESOLVE runs in the WM thread on the parsed value and may refuse. RESOLVE
defaults to NIL, meaning identity. The name is registered at compile time too,
so a definition later in the same file may use it."
  (let ((form `(define-parameter-type ,name ,@options))
        (parse nil)
        (parse-p nil)
        (resolve nil))
    (when (oddp (length options))
      (definition-error 'define-parameter-type form "an option needs a value"))
    (loop for (key value) on options by #'cddr
          do (case key
               (:parse
                (setf parse value
                      parse-p t))
               (:resolve
                (setf resolve value))
               (t
                (definition-error 'define-parameter-type form "unknown keyword ~S" key))))
    (unless parse-p
      (definition-error 'define-parameter-type form ":PARSE is required"))
    `(progn
       (eval-when (:compile-toplevel)
         (pushnew ',name *compile-time-types*))
       (with-definition-lock
         (publish-table
          (table-add-type *command-table*
                          (make-parameter-type ',name ,parse ,resolve)))
         ',name))))

;;; The shipped type and query

(define-parameter-type string
  :parse #'parse-string-argument)

(defun parameter-item (parameter)
  "PARAMETER as a plist for the COMMANDS query."
  (list :name (wire-name (parameter-name parameter))
        :type (wire-name (parameter-type parameter))
        :optional (parameter-optional-p parameter)))

(defun documentation-summary (documentation)
  "DOCUMENTATION's first line, or NIL when there is none."
  (when documentation
    (text-before #\Newline documentation)))

(defun command-item (entry)
  "ENTRY as a plist for the COMMANDS query."
  (list :name (wire-name (entry-name entry))
        :kind (string-downcase (symbol-name (entry-kind entry)))
        :parameters (mapcar #'parameter-item (entry-parameters entry))
        :doc (entry-documentation entry)
        :summary (documentation-summary (entry-documentation entry))))

(defquery commands ()
  "Every command and query the socket serves, by name, each with its parameters,
its documentation, and the documentation's first line as its summary."
  (:fields (name :string) (kind :string) (parameters :objects) (doc :string)
           (summary :string))
  (:line name kind summary)
  (mapcar #'command-item (table-entry-list *serving-table*)))
