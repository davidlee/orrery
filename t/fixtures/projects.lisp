;;;; A project site: a directory of its own for the declarations and exports of an
;;;; orrery that runs in this image, so that no test reads the user's declarations,
;;;; writes the user's exports or shows a notification on the user's desktop. A
;;;; launched session has its own (SESSION-ENVIRONMENT, t/headless.lisp).

(in-package #:orrery/tests)

(defvar *project-site* nil
  "The directory of the innermost WITH-PROJECT-SITE: a global value, for steps that
run on other threads.")

(defun site-path (relative)
  (uiop:merge-pathnames* relative *project-site*))

(defun site-export (type)
  "Where the site's projects are exported as TYPE, \"json\" or \"toml\"."
  (site-path (format nil "exports/projects.~A" type)))

(defun project-loads ()
  "The threads that load projects now."
  (remove "orrery projects" (sb-thread:list-all-threads)
          :key #'sb-thread:thread-name :test-not #'equal))

(defun await-project-loads (&optional (loads (project-loads)))
  "Wait until the threads LOADS have ended. What they posted to the WM thread is then
in its mailbox, before what the caller posts next."
  (mapc #'result-of loads))

(defun live-children ()
  "The live child processes this image started with run-program."
  (remove-if-not #'sb-ext:process-alive-p (copy-list sb-impl::*active-processes*)))

(defun await-children (&optional before)
  "Wait until every child process of this image but those of BEFORE has ended."
  (is-eventually (subsetp (live-children) before) "a child process never ended"))

(defun call-with-project-site (function)
  "Call FUNCTION with *PROJECT-SITE* a new directory, the project settings naming
files in it, the default registry a new one, and a noctalia first on PATH that
records its calls there. All are global values, which other threads see. The
directory is deleted once no load, and no child process FUNCTION left, can write
in it."
  (with-saved-values (*project-site* *project-registry-file* *project-json-export-file*
                      *project-toml-export-file* orrery.projects:*registry*)
    (setf *project-site* (fresh-temporary-directory "orrery-projects")
          *project-registry-file* (site-path "projects.lisp")
          *project-json-export-file* (site-export "json")
          *project-toml-export-file* (site-export "toml")
          orrery.projects:*registry* (orrery.projects:make-registry))
    (let ((before (live-children)))
      (unwind-protect
           (with-environment-variable
               ("PATH" (format nil "~A:~A" (install-recording-noctalia *project-site*)
                               (uiop:getenv "PATH")))
             (funcall function))
        (await-project-loads)
        (await-children before)
        (uiop:delete-directory-tree *project-site*
                                    :validate t :if-does-not-exist :ignore)))))

(defmacro with-project-site (&body body)
  "Run BODY as CALL-WITH-PROJECT-SITE describes."
  `(call-with-project-site (lambda () ,@body)))

(defun declaring (&rest ids)
  "The text of a declaration file of a project for each of IDS."
  (format nil "~{(define-project ~S)~%~}" ids))

(defun published-ids ()
  "The IDs of the projects published in the default registry."
  (mapcar #'orrery.projects:project-id (orrery.projects:list-projects)))

(defun declare-projects (text)
  "Publish the projects TEXT declares, in the site's registry, on this thread."
  (write-text *project-registry-file* text)
  (orrery.projects:reload-projects :registry orrery.projects:*registry*
                                   :file *project-registry-file*))

(defmacro with-declared-projects ((text) &body body)
  "Run BODY in a project site whose published projects are those TEXT declares."
  `(with-project-site
     (declare-projects ,text)
     ,@body))
