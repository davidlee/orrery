(in-package #:orrery.model)

;;;; The motion layer: what eases a strip from one camera to the next. Pure. Time
;;;; comes in as an instant, a real number of milliseconds on a monotonic clock
;;;; someone else reads, so a late or a merged tick changes how often a strip is
;;;; drawn and not where it is. See design § The motion layer.

;;; One motion

(defstruct (motion (:copier nil))
  "An offset easing to 0: FROM whole pixels at the instant START, over DURATION
milliseconds, along EASING, one of those EASING-REMAINING knows."
  (from 0 :read-only t)
  (start 0 :read-only t)
  (duration nil :read-only t)
  (easing nil :read-only t))

(defun easing-remaining (easing progress)
  "The share of the distance still to go at PROGRESS, from 0 to 1, along EASING.
It only ever falls, so an offset that has rounded to 0 stays 0."
  (let ((left (- 1 progress)))
    (ecase easing
      (:linear left)
      (:cubic-out (expt left 3)))))

(defun motion-offset (motion instant)
  "The whole pixels MOTION is from rest at INSTANT: 0 once its duration is over."
  (let ((elapsed (- instant (motion-start motion)))
        (duration (motion-duration motion)))
    (if (>= elapsed duration)
        0
        (values (round (* (motion-from motion)
                          (easing-remaining (motion-easing motion)
                                            (/ elapsed duration))))))))

;;; The drawn strip

(defstruct (drawn-strip (:copier nil))
  "A strip as a render drew it: the target PLAN of its tiles as displayed, the
MOTION still live after that render or nil, and the OFFSET it was drawn at, 0
exactly when MOTION is nil. STRIP-AFTER makes every one."
  (plan nil :read-only t)
  (motion nil :read-only t)
  (offset 0 :read-only t))

(defun easing-strip-p (plan)
  "True when PLAN, a plan of tiles, is a strip that may slide: it has a tree, the
root's rule is root-only, and no tile is zoomed."
  (and (plan-tree plan)
       (rule-root-only-p (container-rule (plan-tree plan)))
       (null (plan-zooms plan))))

(defun shown-tile (plan window)
  "The placement of WINDOW in PLAN, nil when PLAN has none or hides it, as it hides
an inactive tab. A window scrolled out of view is shown."
  (let ((placed (plan-placement plan window)))
    (and placed (placement-visible-p placed) placed)))

(defun held-window (drawn plan)
  "The first window of PLAN's history that DRAWN, the plan last drawn, and PLAN
both show as a tile, or nil: the one a slide draws first where it was."
  (recent-entry-window plan (lambda (window)
                              (and (shown-tile plan window)
                                   (shown-tile drawn window)))))

(defun starting-offset (strip plan window)
  "How far right of its place in PLAN the drawn STRIP has WINDOW, in whole pixels:
past the strip's ends too."
  (flet ((x (plan) (rect-x (placement-rect (plan-placement plan window)))))
    (- (+ (x (drawn-strip-plan strip)) (drawn-strip-offset strip))
       (x plan))))

(defun strip-at (plan motion instant)
  "The strip of PLAN drawn at INSTANT under MOTION, at rest when MOTION is nil or
has reached 0."
  (let ((offset (if motion (motion-offset motion instant) 0)))
    (make-drawn-strip :plan plan :offset offset
                      :motion (if (zerop offset) nil motion))))

(defun strip-after (strip plan instant)
  "The drawn strip that follows STRIP, the last one drawn or nil, when PLAN, a
plan of tiles, is the target at INSTANT. A camera that moved starts a slide from
where the HELD-WINDOW was drawn, at that window's STARTING-OFFSET, by the
settings PLAN's root has now; an unchanged one lets the live motion go on. The
strip is at rest without a held window, when that window stays where it is, and
at a duration of 0. The second value is true when a slide was due and its settings
are invalid (INVALID-MOTION-PARAMS), which puts the strip at rest too."
  (let* ((drawn (and strip (drawn-strip-plan strip)))
         (held (and strip (held-window drawn plan))))
    (flet ((after (motion) (strip-at plan motion instant)))
      (cond ((null held) (after nil))
            ((equalp (plan-camera plan) (plan-camera drawn))
             (after (drawn-strip-motion strip)))
            (t (let ((from (starting-offset strip plan held))
                     (params (rule-params (plan-tree plan))))
                 (cond ((zerop from) (after nil))
                       ((invalid-motion-params params) (values (after nil) t))
                       ((zerop (run-duration params)) (after nil))
                       (t (after (make-motion :from from :start instant
                                              :duration (run-duration params)
                                              :easing (run-easing params)))))))))))

;;; The ticks

(defconstant +tick-period+ 50/3
  "The milliseconds from one tick to the next: 60 ticks a second.")

(defun next-tick (due now)
  "The instant of the tick after the one due at DUE: a period after it, or a
period after NOW when that has passed, after a pause or a late wake. Deadlines
are absolute, so one late wake does not delay the next tick."
  (let ((next (+ due +tick-period+)))
    (if (< next now)
        (+ now +tick-period+)
        next)))
