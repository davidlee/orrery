(in-package #:orrery/tests)

;;;; The session's init file: loaded if present; a failure in it is reported,
;;;; not fatal, so a broken init file still leaves a usable session.

(def-suite* init-file :in :unit)

(defvar *init-file-mark* nil
  "Set by the init files these tests write.")

(defun call-with-init-file (text function)
  "Call FUNCTION with the pathname of a temporary file holding TEXT."
  (uiop:with-temporary-file (:pathname path :stream stream :direction :output
                             :type "lisp")
    (write-string text stream)
    :close-stream
    (funcall function path)))

(defun load-init-file-reporting (path)
  "Load PATH as the session does; return what it reported on *ERROR-OUTPUT*."
  (with-output-to-string (*error-output*)
    (load-init-file path)))

(test init-file-is-loaded
  (setf *init-file-mark* nil)
  (call-with-init-file "(setf orrery/tests::*init-file-mark* :loaded)"
                       #'load-init-file-reporting)
  (is (eq :loaded *init-file-mark*)))

(test init-file-failure-is-reported-not-signalled
  (setf *init-file-mark* nil)
  (let ((report (call-with-init-file
                 "(setf orrery/tests::*init-file-mark* :before)
                  (error \"a broken init file\")
                  (setf orrery/tests::*init-file-mark* :after)"
                 #'load-init-file-reporting)))
    (is (eq :before *init-file-mark*) "the forms before the error did not run")
    (is (search "a broken init file" report)
        "the report does not name the error: ~S" report)))

(test missing-init-file-is-ignored
  (is (string= "" (load-init-file-reporting #p"/nonexistent/orrery/init.lisp"))))
