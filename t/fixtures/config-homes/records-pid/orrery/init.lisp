;;;; Init file for a-kill-recovers-recent-state (t/session-script.lisp). Read
;;;; by the session's own SBCL, in CL-USER. Writes to the file
;;;; $ORRERY_TEST_MARKER orrery's process id, a newline, and the display name
;;;; river gave its init command ($WAYLAND_DISPLAY).

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
