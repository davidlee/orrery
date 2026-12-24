;;;; Init file for the project commands' session test (t/projects-headless.lisp).
;;;; Read by the session's own orrery, in CL-USER, while it is running. Binds
;;;; one key of the test's own, then writes orrery's process id, a newline and
;;;; the display name river gave its init command to the file
;;;; $ORRERY_TEST_MARKER.

(orrery:bind "Super+F9" '(orrery:setup-project-context "id-demo"))

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
