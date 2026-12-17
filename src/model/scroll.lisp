;;;; Scroll accumulation (IMP-064): the distances river reports for an axis
;;;; binding become steps, each of which is a press of a wheel.
;;;;
;;;; River sends distances and leaves the policy to the window manager. A wheel
;;;; counts in 120ths of a notch; a touchpad sends only a distance, so a
;;;; threshold says how far a step is. A cooldown keeps one gesture, or one
;;;; spin of a wheel, from running a command many times.

(in-package #:orrery.model)

(defstruct (scroll (:constructor make-scroll (&key (progress 0) ready-at)))
  "How far one axis binding has scrolled towards its next step."
  (progress 0 :type real :read-only t)          ; in steps, signed, short of one
  (ready-at nil :type (or null real) :read-only t)) ; when the cooldown ends, or NIL

(defun scroll-by (scroll value value120 now &key threshold cooldown)
  "SCROLL after river reports VALUE and VALUE120 at NOW, and the step that makes:
1 down or right, -1 up or left, or NIL. A step is 120 of VALUE120, or THRESHOLD of
VALUE when VALUE120 is 0. Turning back starts the distance again. After a step,
what is scrolled for COOLDOWN is dropped. NOW and COOLDOWN are in one unit. One
report makes one step at most: river joins reports while the WM is busy."
  (let* ((distance (if (zerop value120) (/ value threshold) (/ value120 120)))
         (progress (scroll-progress scroll))
         (total (if (minusp (* progress distance)) distance (+ progress distance)))
         (ready-at (scroll-ready-at scroll)))
    (cond ((and ready-at (< now ready-at)) (values scroll nil))
          ((< (abs total) 1) (values (make-scroll :progress total) nil))
          (t (values (make-scroll :ready-at (+ now cooldown)) (signum total))))))

(defun scroll-stopped (scroll)
  "SCROLL after the fingers lift: the distance short of a step is discarded, and a
cooldown goes on."
  (make-scroll :ready-at (scroll-ready-at scroll)))
