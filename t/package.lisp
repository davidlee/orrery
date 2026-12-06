(defpackage #:orrery/tests
  (:use #:cl #:fiveam #:orrery
        #:orrery.foreign #:orrery.model #:orrery.wm #:orrery.river
        #:orrery.session #:orrery.commands)
  (:local-nicknames (#:gen #:com.andrewsoutar.cl-wayland-client.generator)
                    (#:wl #:com.andrewsoutar.cl-wayland-client)
                    (#:rwm #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1)
                    (#:xkb-bindings
                     #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1)
                    (#:layer-shell
                     #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-layer-shell-v1)
                    (#:workspace
                     #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-workspace-v1)
                    (#:ext
                     #:com.andrewsoutar.cl-wayland-client.protocol/staging/ext-workspace/ext-workspace-v1)
                    (#:vp
                     #:com.andrewsoutar.cl-wayland-client.protocol/unstable/wlr-virtual-pointer-unstable-v1))
  (:export #:run-suite))
(in-package #:orrery/tests)

(def-suite :unit)
(def-suite :integration)

(defparameter *suite-budgets* '((:unit . 5) (:integration . 75))
  "Seconds of wall time each suite may take (IMP-087). A run over budget is
reported, not failed: a loaded machine runs slower. To find the tests that
pushed a run over: scripts/time-tests.lisp.")

(defun suite-time-line (suite seconds budget)
  "The line that reports SUITE's run of SECONDS against its BUDGET."
  (format nil "~(~A~): ~,1F s, ~:[within~;over~] its ~A s budget"
          suite seconds (> seconds budget) budget))

(defun run-suite (suite)
  "Run SUITE and report its wall time against its budget; signal an error when
any check fails, so scripts exit non-zero."
  (let* ((start (get-internal-real-time))
         (passed (run! suite))
         (seconds (/ (- (get-internal-real-time) start)
                     internal-time-units-per-second)))
    (format t "~&~A~%" (suite-time-line suite seconds
                                         (cdr (assoc suite *suite-budgets*))))
    (unless passed
      (error "Test suite ~S failed." suite))))

(defvar *test-keymap* (empty-keymap)
  "A keymap variable for unit tests: a mode target or a bound root. Tests set
or bind it before use.")
