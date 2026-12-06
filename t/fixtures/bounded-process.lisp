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

(defun await-process (process bound)
  "True when PROCESS ends within BOUND seconds; otherwise kill it and return NIL."
  (let ((deadline (+ (get-internal-real-time) (* bound internal-time-units-per-second))))
    (loop while (sb-ext:process-alive-p process)
          do (when (> (get-internal-real-time) deadline)
               (sb-ext:process-kill process 9)
               (sb-ext:process-wait process)
               (return-from await-process nil))
             (sleep 0.02))
    t))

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
           (let* ((process (sb-ext:run-program
                            "env"
                            (append (and clean (list "-i"))
                                    (environment-arguments environment)
                                    (list program) arguments)
                            :search t :wait nil
                            :input (file "in") :output (file "out") :error (file "err")
                            :if-output-exists :supersede :if-error-exists :supersede))
                  (finished (await-process process bound))
                  (elapsed (/ (- (get-internal-real-time) started)
                              internal-time-units-per-second)))
             (values (if finished (sb-ext:process-exit-code process) :hung)
                     (uiop:read-file-string (file "out"))
                     (uiop:read-file-string (file "err"))
                     elapsed)))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))
