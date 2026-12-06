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

(defun run-suite (suite)
  "Run SUITE; signal an error when any check fails, so scripts exit non-zero."
  (unless (run! suite)
    (error "Test suite ~S failed." suite)))

(defvar *test-keymap* (empty-keymap)
  "A keymap variable for unit tests: a mode target or a bound root. Tests set
or bind it before use.")
