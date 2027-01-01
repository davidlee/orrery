;;;; A river with two displays, and a display of them to work on: what the river tests
;;;; of several displays share.

(in-package #:orrery/tests)

(defun place-displays (display &rest before)
  "Run wlr-randr on DISPLAY with BEFORE, its arguments, then those that put the
two displays where and as they belong."
  (apply #'wlr-randr display
         (append before
                 '("--output" "HEADLESS-1" "--pos" "0,0"
                   "--output" "HEADLESS-2" "--pos" "1280,0" "--custom-mode" "1000x600"))))

(defmacro with-two-displays ((display) &body body)
  "Run BODY with DISPLAY that of a river with the two displays, an observer
installed and a rule that shares a display among its windows."
  `(with-saved-values (*default-rule*)
     (setf *default-rule* 'share-h)
     (with-headless-river (,display :outputs 2)
       (place-displays ,display)
       (with-observer ,@body))))

(defun connected-displays ()
  "The connectors of the WM's connected displays, sorted."
  (in-wm (sort (loop for monitor in (wm-monitors *wm*)
                     when (monitor-output monitor)
                       collect (monitor-connector monitor))
               #'string<)))

(defun await-displays (&optional (connectors '("HEADLESS-1" "HEADLESS-2")))
  "Wait until the WM has matched CONNECTORS, by default river's two, to monitors."
  (is-eventually (equal connectors (connected-displays))
                 "river's displays were not all matched"))

(defun focus-display (connector)
  (in-wm (focus-monitor (current-seat) (monitor-on *wm* connector))))

(defun open-window-on (connector &optional (command "foot"))
  "Give the keyboard to the display on CONNECTOR, open a window by COMMAND
there and answer it."
  (focus-display connector)
  (let ((before (in-wm (wm-windows *wm*))))
    (spawn-windows 1 command)
    (first (set-difference (in-wm (wm-windows *wm*)) before))))
