;;;; CHR-043: which wake source should drive SL-037's camera animation?
;;;;
;;;; A throwaway probe, not orrery code. It reaches internals freely, redefines
;;;; nothing for good, and takes its surfaces down when it ends.
;;;;
;;;; Headless, from the repository root:
;;;;   nix develop -c sbcl --script .doctrine/backlog/chore/043/run-headless.lisp
;;;;
;;;; On a real monitor, from a REPL in the running orrery (a white bar sweeps the
;;;; screen once per arm, and the table is printed):
;;;;   (load "/path/to/clock-spike.lisp")
;;;;   (clock-spike:compare)
;;;;
;;;; Two 1x1 surfaces. The REFERENCE asks for a frame callback on every commit
;;;; and never touches the WM: each callback is one output frame. The TICKER is
;;;; the surface under test. An arm is a wake source; every wake asks for a full
;;;; manage, and every render samples the motion clock once and moves the bar.
;;;; Then, for each output frame, which sample was newest when it was drawn?

(defpackage #:clock-spike
  (:use #:cl)
  (:local-nicknames (#:wm #:orrery.wm) (#:wl #:com.andrewsoutar.cl-wayland-client)
                    (#:rwm #:com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1))
  (:export #:compare #:occlusion #:idle #:*trace-p*))

(in-package #:clock-spike)

(defun now ()
  "Monotonic microseconds, at full resolution (GET-INTERNAL-REAL-TIME steps by 1 ms)."
  (multiple-value-bind (seconds nanoseconds)
      (sb-unix:clock-gettime sb-unix:clock-monotonic)
    (+ (* seconds 1000000) (floor nanoseconds 1000))))

;;; State: written on the WM thread only, read by the driver between arms.

(defstruct pixel surface role node buffer viewport (frames '()) (chained-p nil) (pending nil))

(defvar *reference* nil)
(defvar *ticker* nil)
(defvar *bar* nil)
(defvar *cover* nil)
(defvar *moving-p* nil "True while an arm runs.")
(defvar *arm* nil ":callback, or NIL when something else wakes the WM.")
(defvar *samples* '() "When each render sampled the motion clock, newest first.")
(defvar *manages* '() "Microseconds each manage took, newest first.")
(defvar *renders* '() "Microseconds each render took, newest first.")

;;; The first output: the one the probe runs on

(defun output-size ()
  (let ((output (first (wm:wm-outputs wm:*wm*))))
    (values (wm::output-width output) (wm::output-height output))))

(defun put-pixel (pixel x y)
  "Put PIXEL at X Y of the first output. Call inside a manage or render sequence."
  (let ((output (first (wm:wm-outputs wm:*wm*))))
    (rwm:river-node-v1-set-position (pixel-node pixel)
                                    (+ x (wm::output-x output))
                                    (+ y (wm::output-y output)))))

;;; Surfaces

(defclass frame-callback (wl:wl-callback)
  ((pixel :initarg :pixel :reader callback-pixel)))

(defun request-frame (pixel)
  "Ask for PIXEL's next frame callback and commit; nothing else changes."
  (unless (pixel-pending pixel)
    (setf (pixel-pending pixel)
          (wl:wl-surface-frame (pixel-surface pixel)
                               (make-instance 'frame-callback :pixel pixel)))
    (wl:wl-surface-commit (pixel-surface pixel))))

(defmethod wl:wl-callback-done ((callback frame-callback) data)
  (declare (ignore data))
  (let ((pixel (callback-pixel callback)))
    (push (now) (pixel-frames pixel))
    ;; `done' is a destructor event: the binding has destroyed CALLBACK already.
    (setf (pixel-pending pixel) nil)
    (cond ((pixel-chained-p pixel) (request-frame pixel))
          ((and *moving-p* (eq *arm* :callback))
           (wm::send-manage-dirty wm:*wm*)))))

(defun show-pixel (x y &key (width 1) (height 1) (colour '(0 0 0 0)) opaque-p chained-p)
  "Map a WIDTH by HEIGHT single-pixel surface at X Y. Call inside a manage sequence."
  (let* ((wm wm:*wm*)
         (surface (wl:wl-compositor-create-surface (wm:wm-compositor wm)
                                                   (make-instance 'wl:wl-surface)))
         (role (rwm:river-window-manager-v1-get-shell-surface
                (wm:wm-manager wm) (make-instance 'rwm:river-shell-surface-v1) surface))
         (node (rwm:river-shell-surface-v1-get-node
                role (make-instance 'rwm:river-node-v1)))
         (viewport (wm::wp-viewporter-get-viewport
                    (wm:wm-viewporter wm) (make-instance 'wm::wp-viewport) surface))
         (buffer (apply #'wm::wp-single-pixel-buffer-manager-v1-create-u32-rgba-buffer
                        (wm:wm-single-pixel-buffers wm) (make-instance 'wl:wl-buffer)
                        colour))
         (region (wl:wl-compositor-create-region (wm:wm-compositor wm)
                                                 (make-instance 'wl:wl-region)))
         (pixel (make-pixel :surface surface :role role :node node :viewport viewport
                            :buffer buffer :chained-p chained-p)))
    ;; No input anywhere on it: presses go to what lies beneath.
    (wl:wl-surface-set-input-region surface region)
    (when opaque-p
      (wl:wl-region-add region 0 0 width height)
      (wl:wl-surface-set-opaque-region surface region))
    (wl:wl-region-destroy region)
    (wm::wp-viewport-set-destination viewport width height)
    (wl:wl-surface-attach surface buffer 0 0)
    (wl:wl-surface-damage surface 0 0 width height)
    (put-pixel pixel x y)
    (rwm:river-node-v1-place-top node)
    (if chained-p (request-frame pixel) (wl:wl-surface-commit surface))
    pixel))

(defun drop-pixel (pixel)
  (when pixel
    (setf (pixel-chained-p pixel) nil)
    (when (pixel-pending pixel) (wl:wayland-destroy (pixel-pending pixel)))
    (rwm:river-node-v1-destroy (pixel-node pixel))
    (rwm:river-shell-surface-v1-destroy (pixel-role pixel))
    (wm::wp-viewport-destroy (pixel-viewport pixel))
    (wl:wl-surface-destroy (pixel-surface pixel))
    (wl:wl-buffer-destroy (pixel-buffer pixel))))

;;; The WM's side

(defparameter *sweep* 1000000 "Microseconds the bar takes to cross the output.")

(defun after-render ()
  "Sample the clock, move the bar, and ask for the ticker's next frame. Raises run
every time, the pixels last: orrery's own raises have just put every window above
them, and an opaque surface over a pixel stops its callbacks."
  (when *moving-p*
    (let ((sample (now)))
      (push sample *samples*)
      (when *bar*
        (put-pixel *bar* (floor (* (output-size) (mod sample *sweep*)) *sweep*) 0)
        (rwm:river-node-v1-place-top (pixel-node *bar*)))))
  (dolist (pixel (list *ticker* *reference*))
    (when pixel (rwm:river-node-v1-place-top (pixel-node pixel))))
  (when (and *moving-p* (eq *arm* :callback))
    (request-frame *ticker*)))

(defun timed (record function wm)
  (let ((start (now)))
    (multiple-value-prog1 (funcall function wm)
      (funcall record (- (now) start)))))

(defun install ()
  (sb-int:encapsulate 'wm::manage 'clock-spike
                      (lambda (function wm)
                        (timed (lambda (cost) (when *moving-p* (push cost *manages*)))
                               function wm)))
  (sb-int:encapsulate 'wm::render 'clock-spike
                      (lambda (function wm)
                        (timed (lambda (cost) (when *moving-p* (push cost *renders*)))
                               function wm)
                        (after-render))))

(defun uninstall ()
  (sb-int:unencapsulate 'wm::manage 'clock-spike)
  (sb-int:unencapsulate 'wm::render 'clock-spike))

(defmacro in-wm (&body body)
  `(orrery.session::call-in-wm (lambda () ,@body)))

(defmacro with-probe (() &body body)
  `(unwind-protect
        (progn (setf *moving-p* nil *arm* nil)
               (install)
               (in-wm
                 ;; The reference low on the right, clear of a bar along an edge.
                 (multiple-value-bind (width height) (output-size)
                   (setf *reference* (show-pixel (- width 40) (floor height 2) :chained-p t)
                         *ticker* (show-pixel 40 (floor height 2)))))
               ,@body)
     (in-wm (setf *moving-p* nil)
            (mapc #'drop-pixel (list *reference* *ticker* *bar* *cover*))
            (setf *reference* nil *ticker* nil *bar* nil *cover* nil))
     (uninstall)))

;;; Arms

(defun wake-every (period until)
  "SL-037's proposed ticker: post to the mailbox and ask for a manage, every
PERIOD microseconds on absolute deadlines, until the clock reads UNTIL."
  (loop for deadline from (+ (now) (random period)) by period
        while (< deadline until)
        do (let ((left (- deadline (now))))
             (when (plusp left) (sleep (/ left 1000000))))
           (orrery.session::post-to-manage wm:*wm* (lambda ()))))

(defun run-arm (arm period duration)
  "Run ARM for DURATION microseconds; (values frames samples manages renders),
the first two oldest first."
  (in-wm (setf *samples* '() *manages* '() *renders* '()
               (pixel-frames *reference*) '()
               *arm* arm *moving-p* t))
  (let ((until (+ (now) duration)))
    (if (eq arm :callback)
        (sleep (/ duration 1000000))
        (wake-every period until)))
  (in-wm (setf *moving-p* nil)
         (values (reverse (pixel-frames *reference*)) (reverse *samples*)
                 (copy-list *manages*) (copy-list *renders*))))

;;; Reading the result

(defvar *trace-p* nil "Print where in each trial the uneven steps fall.")

(defun percentile (numbers fraction)
  (let ((sorted (sort (copy-list numbers) #'<)))
    (if sorted
        (elt sorted (min (1- (length sorted)) (floor (* fraction (length sorted)))))
        0)))

(defun steps (frames samples)
  "For each output frame after the first sample, how far the motion clock moved
since the frame before: 0 is a repeated picture, and an even motion gives the
frame period every time."
  (let ((shown (loop with newest = nil
                     for frame in frames
                     do (loop while (and samples (< (first samples) frame))
                              do (setf newest (pop samples)))
                     when newest collect newest)))
    ;; The first frames straddle the arm's start.
    (loop for (before after) on (nthcdr 3 shown) while after collect (- after before))))

(defun intervals (frames)
  (loop for (before after) on frames while after collect (- after before)))

(defun report (label period steps samples manages renders)
  (let ((frames (max 1 (length steps))))
    (format t "~&~18A ~6D ~6D ~6,1F% ~6,1F% ~8,2F ~8,2F ~7,2F ~7,2F~%"
            label frames samples
            (* 100 (/ (count 0 steps) frames))
            (* 100 (/ (count-if (lambda (step) (> step (* 3/2 period))) steps) frames))
            (/ (reduce #'+ steps :key (lambda (step) (abs (- step period)))) frames 1000.0)
            (/ (percentile (mapcar (lambda (step) (abs (- step period))) steps) 95/100) 1000.0)
            (/ (percentile manages 1/2) 1000.0)
            (/ (percentile renders 1/2) 1000.0))))

(defun measured-period ()
  (in-wm (setf (pixel-frames *reference*) '()))
  (sleep 1)
  (percentile (intervals (reverse (in-wm (copy-list (pixel-frames *reference*))))) 1/2))

(defun compare (&key (trials 8) (seconds 1) (bar-p t))
  "Run each wake source TRIALS times for SECONDS, the timer from a random phase
each time, and print how evenly the motion clock advances from frame to frame."
  (with-probe ()
    (when bar-p
      (in-wm (setf *bar* (show-pixel 0 0 :width 60 :height (nth-value 1 (output-size))
                                         :colour (make-list 4 :initial-element #xffffffff)
                                         :opaque-p t))))
    (let ((period (measured-period)))
      (format t "~&output frame period ~,3F ms, ~D windows~%" (/ period 1000.0)
              (length (wm:wm-windows wm:*wm*)))
      (format t "~&~18A ~6@A ~6@A ~7@A ~7@A ~8@A ~8@A ~7@A ~7@A~%" "wake source" "frames"
              "renders" "repeat" "skip" "err ms" "err p95" "manage" "render")
      (loop for (label arm every) in `(("frame callback" :callback ,period)
                                       ("timer 1x" :timer ,period)
                                       ("timer 2x" :timer ,(floor period 2))
                                       ("timer fixed 60 Hz" :timer 16667))
            do (let (steps manages renders (samples 0))
                 (loop repeat trials
                       do (multiple-value-bind (frames sampled managed rendered)
                              (run-arm arm every (* seconds 1000000))
                            (when *trace-p*
                              (format t "~&  ~A: ~D frames ~D samples, uneven ~S~%" label
                                      (length frames) (length sampled)
                                      (loop for step in (steps frames sampled) for i from 0
                                            when (> (abs (- step period)) (/ period 2))
                                              collect (list i (round step 1000)))))
                            (setf steps (append (steps frames sampled) steps)
                                  manages (append managed manages)
                                  renders (append rendered renders)
                                  samples (+ samples (length sampled)))))
                 (report label period steps samples manages renders))))))

;;; When does the callback stop?

(defun ticks-in (seconds)
  "How many frame callbacks the ticker and the reference get in SECONDS while
the callback arm runs."
  (in-wm (setf (pixel-frames *ticker*) '() (pixel-frames *reference*) '()
               *arm* :callback *moving-p* t))
  (sleep seconds)
  (in-wm (setf *moving-p* nil)
         (list (length (pixel-frames *ticker*)) (length (pixel-frames *reference*)))))

(defun place-ticker (x y)
  (in-wm (put-pixel *ticker* x y)))

(defun occlusion ()
  "Print the ticker's callbacks in one second against the reference's, with the
ticker shown, covered, uncovered and off the output."
  (with-probe ()
    (flet ((show (label) (format t "~&~24A ticker/reference ~S~%" label (ticks-in 1))))
      (show "shown")
      ;; AFTER-RENDER raises the ticker, so hold the cover above it.
      (in-wm (setf *cover* (show-pixel 0 0 :width 200 :height (nth-value 1 (output-size))
                                           :colour (list 0 0 0 #xffffffff) :opaque-p t)))
      (sb-int:encapsulate 'after-render 'cover
                          (lambda (function)
                            (funcall function)
                            (when *cover* (rwm:river-node-v1-place-top (pixel-node *cover*)))))
      (unwind-protect
           (progn (show "under an opaque surface")
                  (in-wm (drop-pixel (shiftf *cover* nil)))
                  (show "uncovered again"))
        (sb-int:unencapsulate 'after-render 'cover))
      (place-ticker -100 -100)
      (show "off the output")
      (place-ticker 40 300)
      (show "back on the output"))))

(defun idle ()
  "Print how many manages run in the second after a motion ends."
  (with-probe ()
    (ticks-in 1/2)
    (let ((count 0))
      (sb-int:encapsulate 'wm::manage 'idle
                          (lambda (function wm) (incf count) (funcall function wm)))
      (unwind-protect (sleep 1) (sb-int:unencapsulate 'wm::manage 'idle))
      (format t "~&manages in the second after a motion ended: ~D~%" count))))
