;;;; Init file for toggle-show-pad-launches-hides-and-shows-a-real-terminal
;;;; (t/pads-headless.lisp). Read by the session's own orrery, in CL-USER,
;;;; while it is running: it gives the test one pad, whose command launches a
;;;; terminal river tells apart by its app id.

(orrery:define-pad "scratch"
  :command "foot --app-id orrery-test-pad"
  :app-id "orrery-test-pad"
  :box '(1/4 1/4 1/2 1/2))
