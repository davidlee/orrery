;;;; The command other programs ask "which project holds this directory?"
;;;; (ISS-081): bin/orrery-project-for. It reads the declaration file itself,
;;;; so it needs no running Orrery and no export.

(in-package #:orrery.projects)

(defun getf-string (plist name)
  "The value after the string NAME in PLIST, or NIL."
  (loop for (key value) on plist by #'cddr
        when (string= key name) return value))

(defun field-text (field project snapshot)
  "The text of FIELD in PROJECT's export record; an error when the record has no
such field or its value is not text."
  (let ((value (getf-string (project-fields project snapshot) field)))
    (if (stringp value)
        value
        (error "A project has no field of text named ~S." field))))

(defun print-project-for (path &key (file (declarations-file))
                                 (stream *standard-output*) field)
  "Write the project FILE declares for PATH to STREAM and return it; write
nothing and return NIL when there is none. The project is written as one line
of JSON with an export's fields, or with FIELD as the text of that field alone,
for a caller with no JSON parser. Signals as loading FILE does."
  (let* ((snapshot (build-snapshot (lambda () (load-declarations file)) 0))
         (project (resolve-project path snapshot)))
    (when project
      (if field
          (write-string (field-text field project snapshot) stream)
          (com.inuoe.jzon:with-writer* (:stream stream)
            (apply #'com.inuoe.jzon:write-object* (project-fields project snapshot))))
      (terpri stream))
    project))

(defun absolute-argument (argument)
  "ARGUMENT, a path a shell passed, made absolute from the working directory."
  (if (uiop:string-prefix-p "/" argument)
      argument
      (uiop:strcat (uiop:native-namestring (uiop:getcwd)) argument)))

(defun command-options (arguments)
  "The command's ARGUMENTS, [--field NAME] [PATH], as the path, the working
directory by default, then PRINT-PROJECT-FOR's options."
  (let ((field (and (equal (first arguments) "--field")
                    (or (second arguments) (error "--field needs a name.")))))
    (destructuring-bind (&optional (path ".") &rest more)
        (if field (cddr arguments) arguments)
      (when (or more (uiop:string-prefix-p "--" path))
        (error "usage: orrery-project-for [--field NAME] [PATH]"))
      (list* path (and field (list :field field))))))

(defun main (&optional (arguments (uiop:command-line-arguments)))
  "Run the command with ARGUMENTS and exit: 0 with a project, 1 with none, with
declarations that do not load or with arguments it cannot use, the reason then
on standard error. Only the answer reaches standard output."
  (let ((answer *standard-output*)
        (*standard-output* *error-output*))
    (uiop:quit
     (handler-case
         (destructuring-bind (path &rest options) (command-options arguments)
           (if (apply #'print-project-for (absolute-argument path)
                      :stream answer options)
               0
               1))
       (error (condition)
         (format *error-output* "orrery-project-for: ~A~%" condition)
         1)))))
