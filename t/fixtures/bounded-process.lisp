;;;; A program run in an environment the test states, under a wall-clock bound:
;;;; a wrong program fails the test instead of hanging the suite (SL-011
;;;; PHASE-07).

(in-package #:orrery/tests)

(defun environment-arguments (environment)
  "The arguments of env(1) that give ENVIRONMENT, an alist of (NAME . VALUE):
-u NAME for a NIL VALUE (before any assignment, as env requires), then
NAME=VALUE for a string VALUE."
  (append (loop for (name . value) in environment
                unless value append (list "-u" name))
          (loop for (name . value) in environment
                when value collect (format nil "~A=~A" name value))))

(defun run-bounded (program arguments &key environment clean input (bound 20))
  "Run PROGRAM on ARGUMENTS under env(1) with ENVIRONMENT, an alist of
(NAME . VALUE) where a NIL VALUE unsets NAME; CLEAN starts from an empty
environment. INPUT is the text on its standard input (none by default). Kill it
after BOUND seconds. Return its exit code (:HUNG when it was killed), standard
output, standard error, and the seconds it took."
  (let ((directory (fresh-temporary-directory "run"))
        (started (get-internal-real-time)))
    (unwind-protect
         (flet ((file (name) (merge-pathnames name directory)))
           (with-open-file (out (file "in") :direction :output)
             (when input (write-string input out)))
           (multiple-value-bind (exit-code killed-p)
               (orrery.session::exit-code-within
                bound
                (uiop:launch-program (append (list "env")
                                             (and clean (list "-i"))
                                             (environment-arguments environment)
                                             (list program) arguments)
                                     :input (file "in") :output (file "out")
                                     :error-output (file "err")))
             (let ((elapsed (/ (- (get-internal-real-time) started)
                               internal-time-units-per-second)))
               (values (if killed-p :hung exit-code)
                       (uiop:read-file-string (file "out"))
                       (uiop:read-file-string (file "err"))
                       elapsed))))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))
