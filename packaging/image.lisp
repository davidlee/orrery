;;;; The saved executable (SL-057): what it does at each start. build-image.lisp
;;;; loads this after orrery, with the foreign libraries still open.

(defpackage #:orrery-image
  (:use #:cl)
  (:export #:start))
(in-package #:orrery-image)

(defparameter *libraries*
  (mapcar #'cffi:foreign-library-name (cffi:list-foreign-libraries))
  "The foreign libraries the build had open, which each start opens again.")

(defparameter *version* (asdf:component-version (asdf:find-system "orrery")))

(defun open-libraries ()
  "Open *LIBRARIES*. One that cannot be opened ends the process with status 1.
The handler is here only, so the session recovers from errors as in a checkout."
  (dolist (name *libraries*)
    (handler-case (cffi:load-foreign-library name)
      (error (condition)
        (format *error-output* "~&orrery: cannot load ~(~a~): ~a~%" name condition)
        (finish-output *error-output*)
        (sb-ext:exit :code 1 :abort t)))))

(defun start ()
  "Make this process what a fresh checkout would be, then run the session, or
with --version only say it. The runtime has taken its own options already."
  (sb-ext:disable-debugger)
  (uiop:call-image-restore-hook)
  (setf *random-state* (make-random-state t)
        (sb-ext:bytes-consed-between-gcs) (* 64 1024 1024))
  (orrery.session:use-default-project-paths)
  (open-libraries)
  ;; The saved interfaces point into the builder's memory.
  (com.andrewsoutar.cl-wayland-client/core:rebuild-interfaces)
  (let ((arguments (remove "--end-runtime-options" (rest sb-ext:*posix-argv*)
                           :test #'string=)))
    (cond ((null arguments)
           (orrery.session:run-session))
          ((equal arguments '("--version"))
           (format t "orrery ~a~%" *version*)
           (sb-ext:exit :code 0))
          (t
           (format *error-output* "usage: orrery-wm [--version]~%")
           (sb-ext:exit :code 2)))))
