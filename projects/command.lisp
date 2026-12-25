;;;; The command other programs ask "which project holds this directory?"
;;;; (ISS-081): bin/orrery-project-for. It reads the declaration file itself,
;;;; so it needs no running Orrery and no export.

(in-package #:orrery.projects)

(defun print-project-for (path &key (file (declarations-file))
                                 (stream *standard-output*))
  "Write the project FILE declares for PATH to STREAM, as one line of JSON with
an export's fields, and return it; write nothing and return NIL when there is
none. Signals as loading FILE does."
  (let* ((snapshot (build-snapshot (lambda () (load-declarations file)) 0))
         (project (resolve-project path snapshot)))
    (when project
      (com.inuoe.jzon:with-writer* (:stream stream)
        (apply #'com.inuoe.jzon:write-object* (project-fields project snapshot)))
      (terpri stream))
    project))

(defun absolute-argument (argument)
  "ARGUMENT, a path a shell passed, made absolute from the working directory."
  (if (uiop:string-prefix-p "/" argument)
      argument
      (uiop:strcat (uiop:native-namestring (uiop:getcwd)) argument)))

(defun main (&optional (arguments (uiop:command-line-arguments)))
  "Print the project of the path in ARGUMENTS, the working directory by default,
and exit: 0 with a project, 1 with none or with declarations that do not load,
the reason then on standard error. Only the answer reaches standard output."
  (let ((answer *standard-output*)
        (*standard-output* *error-output*))
    (uiop:quit
     (handler-case
         (if (print-project-for (absolute-argument (or (first arguments) "."))
                                :stream answer)
             0
             1)
       (error (condition)
         (format *error-output* "orrery-project-for: ~A~%" condition)
         1)))))
