;;;; Check where test helpers live (STD-003, CHR-031); exit non-zero on any report.
;;;;
;;;; A test file must compile with only the support files loaded: each is compiled alone,
;;;; in a process forked from an image that holds them, and the names it lacks are
;;;; reported with the file that defines them. The support files must lack nothing either.
;;;; And no name may be defined twice: every test file is in one package, so the later
;;;; definition would win, silently.
;;;;
;;;; Not seen: a class named only as a quoted symbol, which the compiler does not check.

(defvar *problems* '())

(defun note-problem (control &rest arguments)
  (push (apply #'format nil control arguments) *problems*))

;;; The files

(defparameter *support* '("package" "tree-literal" "named-trees" "workers" "run-suite" "headless")
  "The support files outside t/fixtures/: STD-003's, and the suite runner.")

(defun source-files (system)
  "The source files of SYSTEM, in the order it lists them."
  (labels ((files (component)
             (if (typep component 'asdf:parent-component)
                 (mapcan #'files (asdf:component-children component))
                 (list (asdf:component-pathname component)))))
    (files (asdf:find-system system))))

(defun support-p (file)
  (or (equal "fixtures" (first (last (pathname-directory file))))
      (member (pathname-name file) *support* :test #'equal)))

(defun file-label (file)
  (enough-namestring file (asdf:system-source-directory "orrery")))

;;; The names a file lacks

(defun call-collecting-undefined (function)
  "The names that are undefined at the end of FUNCTION's compilations, as text without a
package."
  (let ((names '()))
    (handler-bind ((warning
                     (lambda (warning)
                       (let ((text (remove #\Newline (princ-to-string warning))))
                         (when (and (uiop:string-prefix-p "undefined " text) (find #\: text))
                           (pushnew (string-left-trim ": " (subseq text (position #\: text :from-end t)))
                                    names :test #'equal)))
                       (muffle-warning warning))))
      (let ((*error-output* (make-broadcast-stream))
            (*standard-output* (make-broadcast-stream)))
        (with-compilation-unit (:override t) (funcall function))))
    (sort names #'string<)))

(defun load-support (system)
  "Load SYSTEM's dependencies and its support files."
  (handler-bind ((warning #'muffle-warning))
    (apply #'asdf:load-systems (remove "orrery/tests" (asdf:system-depends-on (asdf:find-system system))
                                       :test #'equal)))
  (dolist (name (call-collecting-undefined
                 (lambda () (mapc #'load (remove-if-not #'support-p (source-files system))))))
    (note-problem "the support files of ~A lack ~(~A~)" system name)))

(load-support "orrery/tests")

(defmacro plain-test (name &body body)
  "A FiveAM test as a function. TEST itself quotes its body, and compiles it only when the
test is loaded."
  `(defun ,(gensym (princ-to-string name)) () ,@body))

(sb-ext:without-package-locks
  (setf (macro-function 'fiveam:test) (macro-function 'plain-test)))

(defun lacked-names (file)
  "The names FILE, a namestring, lacks when it is compiled alone, or :FAILED."
  (let* ((compiled-p nil)
         (names (call-collecting-undefined
                 (lambda ()
                   (uiop:with-temporary-file (:pathname output :type "fasl")
                     (setf compiled-p (ignore-errors (compile-file file :output-file output))))))))
    (if compiled-p names :failed)))

(defun check-alone (system)
  "Compile each test file of SYSTEM alone over the support files loaded so far; an alist of
the files and what each lacks."
  (let* ((files (mapcar #'uiop:native-namestring (remove-if #'support-p (source-files system))))
         (answers (orrery/tests::run-in-workers files #'lacked-names 8)))
    (loop for file in files
          collect (cons file (let ((entry (assoc file answers :test #'equal)))
                               (if entry (rest entry) :failed))))))

;;; The names defined

(defun definition (form)
  "The namespace and the name that the top-level FORM defines, as a list, or NIL."
  (when (consp form)
    (let ((namespace (case (first form)
                       ((defun defmacro defgeneric) :function)
                       ((defvar defparameter defconstant) :variable)
                       ((defclass defstruct define-condition deftype) :type)
                       ((fiveam:test fiveam:def-suite fiveam:def-suite*) :test)))
          (name (second form)))
      (when namespace
        (list namespace (if (and (consp name) (not (eq 'setf (first name)))) (first name) name))))))

(defun definitions (file)
  "The DEFINITION of each top-level form of FILE that has one."
  (let ((*package* (find-package "ORRERY/TESTS")))
    (remove nil (mapcar #'definition (uiop:read-file-forms file)))))

(let* ((unit (check-alone "orrery/tests"))
       (integration (progn (load-support "orrery/integration")
                           (check-alone "orrery/integration")))
       (places (make-hash-table :test 'equal)))
  (dolist (file (append (source-files "orrery/tests") (source-files "orrery/integration")))
    (dolist (definition (definitions file))
      (push (file-label file) (gethash definition places))))
  (flet ((definers (text)
           (loop for (nil name) being the hash-keys of places using (hash-value files)
                 when (string-equal text (princ-to-string name))
                   append files)))
    (loop for (file . names) in (append unit integration)
          do (if (eq :failed names)
                 (note-problem "~A does not compile" (file-label file))
                 (dolist (name names)
                   (note-problem "~A lacks ~(~A~)~@[, of ~{~A~^, ~}~]" (file-label file) name
                                 (definers name))))))
  (loop for (nil name) being the hash-keys of places using (hash-value files)
        when (rest files)
          do (note-problem "~(~A~) is defined in ~{~A~^ and ~}" name (reverse files)))
  (format t "~&~{~A~%~}isolation: ~D file~:P, ~D problem~:P~%" (reverse *problems*)
          (+ (length unit) (length integration)) (length *problems*)))

(uiop:quit (if *problems* 1 0))
