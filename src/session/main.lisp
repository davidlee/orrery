(in-package #:orrery.session)

;;; orrery as the session's window manager: river's init command runs
;;; scripts/session.lisp, which calls MAIN. The init file is where a user sets
;;; the style and keymaps and, to attach Emacs, starts slynk (QUE-001).

(defun init-file ()
  (uiop:xdg-config-home "orrery/init.lisp"))

(defun load-init-file (&optional (path (init-file)))
  "Load PATH, if it exists, in CL-USER. A failure in it is reported on
*ERROR-OUTPUT*, not signalled: the forms before it have run, and the session
goes on without the rest."
  (when (probe-file path)
    (handler-case (let ((*package* (find-package '#:cl-user)))
                    (load path))
      (serious-condition (condition)
        (format *error-output* "~&orrery: ~A failed: ~A~%"
                (uiop:native-namestring path) condition)))))

(defun main ()
  "Manage the river session on $WAYLAND_DISPLAY until river finishes with
orrery, skipping errors in event handlers, then exit. The exit tells river no
window manager is running."
  (setf *skip-wm-errors* t)
  (let ((wm (start)))
    (format *error-output* "~&orrery: managing ~A~%" (wm-display-name wm))
    (load-init-file)
    (sb-thread:join-thread (wm-thread wm) :default nil)
    (sb-ext:exit :code (if (wm-finished-p wm) 0 1) :timeout 2)))
