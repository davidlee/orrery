;;;; Init file for the promoted project workflow's session test
;;;; (t/projects-headless.lisp). A config in its own package, written with the
;;;; facade and the project library's exported names alone: it sets the three
;;;; application roles to stand-ins of the test's, adds a file action and a key
;;;; in the project mode, and defines a query that answers what the readers do.
;;;; Then writes orrery's process id, a newline and the display name river gave
;;;; its init command to the file $ORRERY_TEST_MARKER.

(defpackage #:shared-projects-config
  (:use #:cl #:orrery))

(in-package #:shared-projects-config)

(setf *editor* (lambda (&key directory file)
                 (list* "stand-in-editor" "--in" directory (and file (list file))))
      *terminal* (lambda (&key directory command)
                   (values (list* "stand-in-terminal" directory command)
                           "stand-in-terminal"))
      *file-manager* "stand-in-files")

(defun note-file (file root)
  (spawn (list "stand-in-notes" file) :directory root))

(setf *file-actions* (append (default-file-actions)
                             '(("note" "Note it" note-file))))

(bind-keys project-mode
  ("o" "Super+o" open-project-files))

(defquery shared-projects-state ()
  "The current project as the readers answer it."
  (:fields (id :string) (name :string) (root :string) (cwd :string))
  (:line id name root cwd)
  (let ((project (current-project)))
    (list (list :id (current-project-id)
                :name (and project (orrery.projects:project-name project))
                :root (current-project-root)
                :cwd (current-working-directory)))))

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
