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
      (:cubic-out (expt left 3))
      (:cubic-in-out (if (< progress 1/2)
                         (- 1 (* 4 (expt progress 3)))
                         (/ (expt (* 2 left) 3) 2)))
      ;; exact at both ends, where the curve alone stops 1/2048 short
      (:expo-in-out (cond ((<= progress 0) 1)
                          ((>= progress 1) 0)
                          ((< progress 1/2)
                           (- 1 (/ (expt 2 (- (* 20 progress) 10)) 2)))
                          (t (/ (expt 2 (- 10 (* 20 progress))) 2)))))))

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

;;; The folds. An accordion's concertina is its children's edges: the y of each
;;; child's top, then the bottom of the last. A fold eases each edge from where it
;;; was drawn to its target, one MOTION per edge, so two edges that move alike round
;;; alike and a strip between them stays a strip. A child is then placed by its
;;; frame height (FOLD-PLACEMENT): the mask is its placement, which render clips
;;; its client to, and its chrome is drawn from the same placement.

(defstruct (drawn-fold (:copier nil))
  "An accordion as a render drew it: the EDGES of its target concertina, and the
MOTIONS, one per edge, that ease each from where it was drawn; nil at rest.
FOLD-AFTER makes every one."
  (edges nil :read-only t)
  (motions nil :read-only t))

(defun placement-edges (placements)
  "The edges of PLACEMENTS when they stack as a concertina, two or more of them,
each from where the one before it ends; nil otherwise."
  (when (rest placements)
    (let ((rects (mapcar #'placement-rect placements)))
      (when (loop for (one other) on rects
                  while other
                  always (= (+ (rect-y one) (rect-height one)) (rect-y other)))
        (let ((last (first (last rects))))
          (append (mapcar #'rect-y rects)
                  (list (+ (rect-y last) (rect-height last)))))))))

(defun fold-edges-at (fold instant)
  "The edges FOLD draws at INSTANT: each target edge offset by its motion."
  (let ((motions (drawn-fold-motions fold)))
    (if motions
        (mapcar (lambda (edge motion) (+ edge (motion-offset motion instant)))
                (drawn-fold-edges fold) motions)
        (drawn-fold-edges fold))))

(defun same-extent-p (edges others)
  "True when the concertinas of EDGES and OTHERS fill the same height at the same
place: their outer edges are equal."
  (and (= (first edges) (first others))
       (= (first (last edges)) (first (last others)))))

(defun fold-at (edges motions instant)
  "The drawn fold of target EDGES under MOTIONS at INSTANT: at rest once no edge
is off its target."
  (make-drawn-fold :edges edges
                   :motions (when (some (lambda (motion)
                                          (/= 0 (motion-offset motion instant)))
                                        motions)
                              motions)))

(defun fold-after (fold placements params instant)
  "The drawn fold that follows FOLD, the last one drawn or nil, when PLACEMENTS
are the accordion's target at INSTANT and PARAMS its params. Nil when PLACEMENTS
are no concertina (PLACEMENT-EDGES). A changed target starts a fold from the edges
FOLD draws now, over :duration along :easing, 220 ms and :expo-in-out by default;
an unchanged one lets the live motions go on. At rest with nothing before, when
the child count changed, when the accordion itself moved or was resized
\(SAME-EXTENT-P), since its neighbours are drawn at their targets and it would lie
over them, and at a duration of 0. The second value is true when a
fold was due and its settings are invalid (INVALID-MOTION-PARAMS), which puts it
at rest too."
  (let ((edges (placement-edges placements))
        (duration (run-duration params 220)))
    (flet ((after (motions) (fold-at edges motions instant)))
      (cond ((null edges) nil)
            ((or (null fold)
                 (/= (length edges) (length (drawn-fold-edges fold)))
                 (not (same-extent-p edges (drawn-fold-edges fold))))
             (after nil))
            ((equal edges (drawn-fold-edges fold))
             (after (drawn-fold-motions fold)))
            ((invalid-motion-params params) (values (after nil) t))
            ((zerop duration) (after nil))
            (t (after (loop with easing = (run-easing params :expo-in-out)
                            for edge in edges
                            for drawn in (fold-edges-at fold instant)
                            collect (make-motion :from (- drawn edge)
                                                 :start instant
                                                 :duration duration
                                                 :easing easing))))))))

(defun fold-placements (fold placements instant)
  "PLACEMENTS, an accordion's target concertina, as FOLD draws them at INSTANT:
each child between its frame edges, open or a strip by its height
\(FOLD-PLACEMENT), the strip as high as the target's shortest child."
  (let ((strip (reduce #'min placements
                       :key (lambda (placed) (rect-height (placement-rect placed))))))
    (loop for placed in placements
          for (top bottom) on (fold-edges-at fold instant)
          for rect = (placement-rect placed)
          collect (fold-placement (rect (rect-x rect) top (rect-width rect)
                                        (- bottom top))
                                  strip))))

(defun foldable-p (container)
  "True when CONTAINER's children may fold by mask: it is an accordion with an
id, and every child is a window. A container child would be squeezed, not
masked."
  (and (eq 'accordion (container-rule container))
       (container-id container)
       (notany #'container-p (container-children container))))

(defun call-with-folds (folds instant thunk)
  "Call THUNK, an evaluation, with each foldable accordion placed as it folds
from FOLDS, the folds last drawn, an alist of container id to drawn fold, at
INSTANT. Return THUNK's value and the folds drawn, an alist of the same kind. A
fold due with invalid settings warns and snaps."
  (let ((drawn '()))
    (let ((*frame-placements*
            (lambda (container placements)
              (if (foldable-p container)
                  (let ((id (container-id container))
                        (params (rule-params container)))
                    (multiple-value-bind (fold invalid-p)
                        (fold-after (cdr (assoc id folds)) placements params instant)
                      (when invalid-p
                        (warn "orrery: an accordion did not fold, for its ~
                               invalid~{ ~(~S~) ~S~^,~}."
                              (invalid-motion-params params)))
                      (cond (fold (push (cons id fold) drawn)
                                  (fold-placements fold placements instant))
                            (t placements))))
                  placements))))
      (values (funcall thunk) drawn))))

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
