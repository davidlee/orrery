;;;; Init file for the stock session's test (t/projects-headless.lisp). Read by
;;;; the session's own orrery, in CL-USER. Makes the directory the test filled
;;;; beside $ORRERY_TEST_MARKER the whole PATH, so that the session finds no
;;;; noctalia and none of the user's applications, sets the terminal to the
;;;; stand-in there, which is told what the session finds as noctalia, then writes
;;;; orrery's process id, a newline and the display name river gave its init
;;;; command to the marker.

(setf (uiop:getenv "PATH")
      (concatenate 'string (uiop:getenv "ORRERY_TEST_MARKER") ".path"))

(setf orrery.commands::*terminal*
      (lambda (&key directory command)
        (declare (ignore directory))
        (values (list* "stock-terminal"
                       (format nil "noctalia=~A"
                               (orrery.session::program-on-path "noctalia"))
                       command)
                "stock-terminal")))

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
