;;;; Building snapshots from declarations written as data.

(in-package #:orrery.projects/tests)

(defun snapshot-of (generation declarations)
  (orrery.projects::build-snapshot
   (lambda ()
     (dolist (arguments declarations)
       (apply #'define-project arguments)))
   generation))

(defun declared (&rest declarations)
  "A snapshot of DECLARATIONS, each a DEFINE-PROJECT argument list."
  (snapshot-of 1 declarations))

(defun publish (registry &rest declarations)
  "Publish DECLARATIONS as REGISTRY's next snapshot."
  (orrery.projects::publish-snapshot
   (snapshot-of (1+ (registry-generation (registry-snapshot registry)))
                declarations)
   registry))

(defun only-project (&rest arguments)
  "The project that DEFINE-PROJECT makes of ARGUMENTS."
  (first (list-projects (declared arguments))))

(defun refusal (&rest declarations)
  "The declaration error that DECLARATIONS signal, or NIL when they are accepted."
  (handler-case (progn (apply #'declared declarations) nil)
    (declaration-error (condition) condition)))

(defun ids (projects)
  (mapcar #'project-id projects))

(defun home-path (&optional relative)
  "RELATIVE, or nothing, below the home directory, as text."
  (format nil "~A~@[/~A~]"
          (string-right-trim "/" (uiop:native-namestring (user-homedir-pathname)))
          relative))

(defun with-code (string code)
  "STRING followed by the character numbered CODE."
  (format nil "~A~C" string (code-char code)))
