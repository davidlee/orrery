(defpackage #:orrery/tests
  (:use #:cl #:fiveam #:orrery
        #:orrery.foreign #:orrery.model #:orrery.wm #:orrery.river
        #:orrery.session #:orrery.commands)
  (:local-nicknames (#:gen #:com.andrewsoutar.cl-wayland-client.generator)
                    (#:rwm #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1)
                    (#:xkb-bindings
                     #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1)
                    (#:layer-shell
                     #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-layer-shell-v1))
  (:export #:run-suite))
(in-package #:orrery/tests)

(def-suite :unit)
(def-suite :integration)

(defun run-suite (suite)
  "Run SUITE with *STYLE* set to the zero style; signal an error when any check
fails, so scripts exit non-zero. *STYLE* is set globally, not bound: the WM
thread reads it, and a binding is invisible there. The previous value comes
back when the run ends."
  (let ((previous *style*))
    (setf *style* (make-style))
    (unwind-protect
         (unless (run! suite)
           (error "Test suite ~S failed." suite))
      (setf *style* previous))))

(defvar *test-keymap* (empty-keymap)
  "A keymap variable for unit tests: a mode target or a bound root. Tests set
or bind it before use.")
