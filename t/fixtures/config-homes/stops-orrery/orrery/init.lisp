;;;; Init file for a-stop-from-the-init-file-leaves-startup-incomplete
;;;; (t/session-script.lisp). Read by the session's own SBCL, in CL-USER.
;;;; Writes orrery's process id and display name to the file
;;;; $ORRERY_TEST_MARKER, then stops orrery and returns.

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))

(orrery:stop)
