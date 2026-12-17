(in-package #:orrery/tests)

;;;; Scroll accumulation (IMP-064): distances river reports become steps, at
;;;; most one per cooldown. Every test gives its own threshold and cooldown.

(def-suite* scroll :in :unit)

(defun scroll-steps (&rest events)
  "The step each of EVENTS makes, in order, with a threshold of 30 and a cooldown
of 150 ms. An event is (INSTANT VALUE VALUE120), or :STOP, which makes none."
  (let ((scroll (make-scroll)))
    (loop for event in events
          if (eq event :stop)
            do (setf scroll (scroll-stopped scroll))
          else
            collect (destructuring-bind (now value value120) event
                      (multiple-value-bind (next step)
                          (scroll-by scroll value value120 now :threshold 30 :cooldown 150)
                        (setf scroll next)
                        step)))))

(test a-wheel-notch-is-one-step-in-its-direction
  (is (equal '(1) (scroll-steps '(0 15 120))))
  (is (equal '(-1) (scroll-steps '(0 -15 -120)))))

(test fractions-of-a-notch-add-up-to-a-step
  (is (equal '(nil nil nil 1)
             (scroll-steps '(0 4 30) '(1 4 30) '(2 4 30) '(3 4 30)))))

(test touchpad-distance-adds-up-to-the-threshold
  (is (equal '(nil nil 1) (scroll-steps '(0 12 0) '(1 12 0) '(2 12 0))))
  (is (equal '(nil -1) (scroll-steps '(0 -59/2 0) '(1 -1/2 0)))))

(test a-stop-discards-the-distance-short-of-a-step
  (is (equal '(nil nil nil) (scroll-steps '(0 29 0) :stop '(1 2 0) '(2 27 0)))))

(test reversing-starts-the-distance-again
  (is (equal '(nil nil nil -1)
             (scroll-steps '(0 29 0) '(1 -10 0) '(2 -19 0) '(3 -1 0)))))

(test one-report-makes-one-step-however-far
  "River joins what scrolled while the WM was busy into one report."
  (is (equal '(1) (scroll-steps '(0 45 360)))))

(test scroll-within-the-cooldown-is-dropped
  (is (equal '(1 nil nil 1)
             (scroll-steps '(0 15 120) '(100 15 120) '(149 15 120) '(150 15 120))))
  (is (equal '(1 nil nil 1)
             (scroll-steps '(0 30 0) '(140 29 0) '(150 1 0) '(151 29 0)))
      "distance scrolled in the cooldown counted towards the next step"))

(test a-stop-leaves-the-cooldown-running
  (is (equal '(1 nil 1) (scroll-steps '(0 15 120) :stop '(100 15 120) '(150 15 120)))))
