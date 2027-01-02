;;;; Init file for the project-attributes tests (t/session-script.lisp). Read by
;;;; the session's own orrery, in CL-USER, while it is running. It is an
;;;; integration example of a project-aware config built on the facade alone:
;;;; a project is the string value of the context attribute "project", a key
;;;; only this file interprets. Last, once its commands are defined, it writes to
;;;; the file $ORRERY_TEST_MARKER orrery's process id, a newline, and the display
;;;; name river gave its init command.
;;;;
;;;; The registry (project id -> root directory) and the declarations (context
;;;; name -> project id) are this file's own data; no user config is read.
;;;; Declarations are never applied at load or at restore: PROJECT-SETUP is
;;;; run on demand.

(defparameter *project-registry*
  (let ((here (uiop:pathname-directory-pathname *load-truename*)))
    (list (cons "alpha" here)                                   ; an existing directory
          (cons "ghost" (merge-pathnames "no-such-root/" here)))) ; an invalid root
  "Project id -> root directory.")

(defparameter *project-declarations* (list (cons "work" "alpha") (cons "play" "ghost"))
  "Context name -> project id, in setup order. Nothing applies them but PROJECT-SETUP.")

(defun project-record-patch (id)
  "The attribute patch that sets the project to ID, or deletes it when ID is NIL."
  (list (cons "project" id)))

(defun project-root (id)
  "The existing root directory of project ID, as a native namestring, or NIL when
ID is not a registered string or its root does not exist."
  (let ((root (and (stringp id) (cdr (assoc id *project-registry* :test #'string=)))))
    (and root (uiop:directory-exists-p root) (uiop:native-namestring root))))

(defun context-project (context)
  "The value of CONTEXT's \"project\" attribute: NIL when absent, else whatever
was stored (a string, or a list of strings)."
  (cdr (assoc "project" (orrery:context-attributes context) :test #'string=)))

(orrery:defcommand project-declare ((name string) (project string))
  "Declare that the context NAME is for PROJECT, replacing an earlier declaration
of NAME. Applies nothing: see PROJECT-SETUP."
  (setf *project-declarations*
        (append (remove name *project-declarations* :key #'car :test #'string=)
                (list (cons name project)))))

(orrery:defcommand project-associate ((project string) &optional (context string nil))
  "Set the project of CONTEXT, a context's name, to PROJECT, leaving its other
attributes alone; by default the current context."
  (orrery:set-context-attributes (or context (orrery:current-context))
                                 (project-record-patch project)))

(orrery:defcommand project-clear (&optional (context string nil))
  "Delete the project of CONTEXT, a context's name, leaving its other attributes
alone; by default the current context."
  (orrery:set-context-attributes (or context (orrery:current-context))
                                 (project-record-patch nil)))

(defun setup-problem (name project)
  "Why the declaration of PROJECT for the context NAME cannot be applied, or NIL.
Pure: it reads the WM, and changes nothing. A context that exists is checked
against its own record, a new one against NIL."
  (let ((existing (orrery:find-context orrery:*wm* name)))
    (cond ((not (and (stringp name) (plusp (length name))))
           "a context name must be a non-empty string")
          ((and existing (not (orrery:sequence-context-p orrery:*wm* existing)))
           "it is an overlay, outside the sequence")
          (t (nth-value 1 (orrery:checked-merge-attributes
                           (and existing (orrery:context-attributes existing))
                           (project-record-patch project)))))))

(orrery:defcommand project-setup ()
  "Apply every declaration: name, creating when there is none, the context of
each, and set its project. Every declaration is checked before any context is
created, named or written; one that cannot be applied refuses them all. Running
it again keeps the contexts and their other attributes, and changes only the
project."
  (dolist (declaration *project-declarations*)
    (let ((problem (setup-problem (car declaration) (cdr declaration))))
      (when problem
        (return-from project-setup
          (orrery:refuse "project-setup: ~S for ~S: ~A; nothing changed."
                         (cdr declaration) (car declaration) problem)))))
  (loop for (name . project) in *project-declarations*
        do (unless (orrery:find-context orrery:*wm* name)
             (orrery:rename-context name (orrery:trailing-context orrery:*wm*)))
           (orrery:set-context-attributes name (project-record-patch project))))

(orrery:defquery project-directory (&optional (context string nil))
  "The project of CONTEXT, a context's name (by default the current context),
when its attribute is a string, and that project's root directory. The directory is null, and fallback true, for no project, an
unknown id, a value that is not a string and a root that does not exist."
  (:fields (project :string) (directory :string) (fallback :boolean))
  (:line project directory)
  (let* ((value (context-project (or context (orrery:current-context))))
         (directory (project-root value)))
    (list (list :project (and (stringp value) value)
                :directory directory
                :fallback (null directory)))))

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
