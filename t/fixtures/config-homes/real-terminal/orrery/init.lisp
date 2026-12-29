;;;; Init file for a-launched-session-maps-a-real-terminal
;;;; (t/session-script.lisp). Read by the session's own orrery, in CL-USER, while
;;;; it is running: it sets the terminal to a foot river tells apart by its app
;;;; id, then writes orrery's process id, a newline and the display name river
;;;; gave its init command to the file $ORRERY_TEST_MARKER.

(setf orrery:*terminal*
      (lambda (&key directory command)
        (declare (ignore directory))
        (values (list* "foot" "--app-id" "orrery-test-terminal" command)
                "orrery-test-terminal")))

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
