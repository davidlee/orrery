;;;; The command table in tests: a table the test owns, and definitions made
;;;; to overlap on two threads with no sleep (SL-011 PHASE-03).

(in-package #:orrery/tests)

;;; The tests' own table

(defun shipped-entry (wire-name)
  "The entry the session ships under WIRE-NAME (\"commands\", \"contexts\", …),
to put into a table the test builds. Call it outside WITH-FRESH-COMMAND-TABLE."
  (find-entry *command-table* wire-name))

(defun shipped-type (name)
  "The parameter type the session ships under NAME, a string such as \"string\",
\"context\" or \"window\" (some of the types' symbols are internal to their
package), to put into a table the test builds. Call it outside
WITH-FRESH-COMMAND-TABLE."
  (cdr (find name (table-types *command-table*)
             :key (lambda (entry) (symbol-name (car entry)))
             :test #'string-equal)))

(defmacro with-fresh-command-table (&body body)
  "Run BODY with *COMMAND-TABLE* holding only the STRING type, then restore the
global. The table is SETF, never LET-bound: threads see only global values, and
a definition made in a thread must reach the table BODY reads."
  (let ((string-type (gensym "STRING-TYPE")))
    `(let ((,string-type (shipped-type "string")))
       (with-saved-values (*command-table*)
         (setf *command-table* (table-add-type (make-table) ,string-type))
         ,@body))))

(defun published-entry (wire-name)
  "The entry named WIRE-NAME in the table now published, or NIL."
  (find-entry *command-table* wire-name))

;;; Definitions on threads. Every wait is bounded, so a wrong implementation
;;; fails a test instead of hanging it.

(defun await-semaphore (semaphore)
  "Wait for SEMAPHORE at most ten seconds; signal an error when it never comes."
  (or (sb-thread:wait-on-semaphore semaphore :timeout 10)
      (error "A definition thread did not reach its stage within ten seconds.")))

(defun definition-thread (form &key hook)
  "A thread that evaluates FORM with *DEFINITION-STAGE-HOOK* bound to HOOK. Its
value is :DONE, or the error FORM signalled."
  (sb-thread:make-thread
   (lambda ()
     (let ((*definition-stage-hook* hook))
       (handler-case (progn (eval form) :done)
         (error (condition) condition))))
   :name "definition"))

(defun join-definition-thread (thread)
  "THREAD's value, or :TIMED-OUT when it has not finished in ten seconds."
  (sb-thread:join-thread thread :default :timed-out :timeout 10))

(defun overlapping-definitions (first-form second-form)
  "Evaluate FIRST-FORM on a thread held between its check and its publish; start
SECOND-FORM on another; release the first when the second can go no further
(blocked on the definition lock, or at its own publish when there is no lock).
Return the two threads' values: :DONE or the error."
  (let ((held (sb-thread:make-semaphore))
        (release (sb-thread:make-semaphore))
        (settled (sb-thread:make-semaphore))
        (first-thread nil)
        (second-thread nil))
    (unwind-protect
         (progn
           (setf first-thread
                 (definition-thread
                  first-form
                  :hook (lambda (stage)
                          (when (eq stage :publish)
                            (sb-thread:signal-semaphore held)
                            (sb-thread:wait-on-semaphore release :timeout 10)))))
           (await-semaphore held)
           (setf second-thread
                 (definition-thread
                  second-form
                  :hook (lambda (stage)
                          (when (member stage '(:blocked :publish))
                            (sb-thread:signal-semaphore settled)))))
           (await-semaphore settled))
      (sb-thread:signal-semaphore release))
    (values (join-definition-thread first-thread)
            (join-definition-thread second-thread))))

;;; Calling a function as the socket would: through PERFORM-CALL

(defun perform-command (wm function &rest arguments)
  "PERFORM-CALL's outcome for calling FUNCTION on ARGUMENTS, live objects or
designators passed as they are (their parameters' type is not defined in the
table, so nothing resolves them), with *WM* bound to WM as on the WM thread."
  (let* ((entry (make-entry :name 'perform-command-probe :kind :command
                            :function function
                            :parameters (mapcar (lambda (argument)
                                                  (declare (ignore argument))
                                                  (make-parameter 'argument 'live))
                                                arguments)))
         (table (table-add-entry (make-table) entry))
         (*wm* wm))
    (perform-call (make-call :entry entry :arguments arguments) table)))

(defun owned-state (wm)
  "The value of every slot a rollback puts back, object by object (WM-IMAGE), as lists to
compare with EQUAL: the order of the monitors, the selections, the claims and the pad among
them."
  (map 'list (lambda (entry) (cons (car entry) (coerce (cdr entry) 'list)))
       (wm-image wm)))

(defun is-refused-unchanged (wm fragment function &rest arguments)
  "Check that calling FUNCTION on ARGUMENTS through PERFORM-COMMAND is refused
with exactly one text containing FRAGMENT, and that WM's CONTEXT-STATE and OWNED-STATE
are equal after to what they were before."
  (let* ((before (context-state wm))
         (owned (owned-state wm))
         (outcome (apply #'perform-command wm function arguments)))
    (is (eq :refused (first outcome)) "~S was not refused: ~S" function outcome)
    (when (eq :refused (first outcome))
      (is (= 1 (length (second outcome))) "~S: ~S" function (second outcome))
      (is (search fragment (first (second outcome)))
          "the refusal of ~S does not say ~S: ~S" function fragment (second outcome)))
    (is (equal before (context-state wm))
        "~S changed the WM before it refused" function)
    (is (equal owned (owned-state wm))
        "~S changed an owned slot before it refused" function)))

(defun command-entry (name function &rest parameters)
  "A command entry called NAME that calls FUNCTION, over PARAMETERS."
  (make-entry :name name :kind :command :function function
              :parameters parameters))

(defun table-of (&rest entries)
  "A table of the shipped string, context, window and attributes types and
ENTRIES."
  (reduce #'table-add-entry entries
          :initial-value (reduce #'table-add-type
                                 (mapcar #'shipped-type
                                         '("string" "context" "window" "attributes"))
                                 :initial-value (make-table))))

(defun fine-table ()
  "A table of one command that does nothing."
  (table-of (command-entry 'fine (constantly nil))))

(defun big-reply-table (characters)
  "A table whose query SOCKET-BIG-REPLY replies one item of CHARACTERS characters,
and whose command FINE does nothing."
  (table-add-entry
   (fine-table)
   (make-entry :name 'socket-big-reply :kind :query
               :function (lambda () (list (list :text (make-string characters
                                                                   :initial-element #\x))))
               :fields '((text :string)) :line '(text))))

;;; Parsers of the wire's arguments

(defun tab-joined (&rest fields)
  "FIELDS with a tab between each, as a picker line holds them."
  (format nil "~{~A~^~C~}" (loop for (field . more) on fields
                                 collect field when more collect #\Tab)))

(defun parsed-as-expected-p (parser cases)
  "True when PARSER gives each of CASES, a list of (INPUT EXPECTED), what it
expects; print the first that differs."
  (loop for (input expected) in cases
        always (or (equal expected (funcall parser input))
                   (progn (format t "~&~S: ~S is not ~S~%" input
                                  (funcall parser input) expected)
                          nil))))

(defun window-argument (wm designator)
  "PERFORM-CALL's outcome for a command that answers its argument, given
DESIGNATOR, a window object or text parsed as a request's is, through the
shipped window parameter type, with *WM* bound to WM."
  (let* ((type (shipped-type "window"))
         (entry (make-entry :name 'window-probe :kind :command :function #'identity
                            :parameters (list (make-parameter
                                               'window (type-name type)))))
         (table (table-add-entry (table-add-type (make-table) type) entry))
         (value (if (stringp designator)
                    (funcall (type-parse type) designator)
                    designator))
         (*wm* wm))
    (perform-call (make-call :entry entry :arguments (list value)) table)))
