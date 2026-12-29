;;;; Init file for startup-is-complete-once-the-init-file-has-returned
;;;; (t/session-script.lisp). Read by the session's own SBCL, in CL-USER.
;;;; Writes orrery's process id and display name to the file
;;;; $ORRERY_TEST_MARKER, then says, as its last form, that it is done. The
;;;; call into the WM thread before that runs whatever was posted to it
;;;; earlier, so a line posted before this file returned would come first.

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))

(orrery:call-in-wm (lambda ()))

(progn (format *error-output* "~&init file: done~%")
       (finish-output *error-output*))
