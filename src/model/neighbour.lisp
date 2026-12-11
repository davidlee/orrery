(in-package #:orrery.model)

;;;; Directional focus: the nearest visible window of a plan towards a side.
;;;; Visible items only (what the picture shows) and no wrap, though a hidden
;;;; window may be the starting point; a caller may also admit a folded
;;;; container's strip, which stands for a window that shows nowhere else. See
;;;; design § Directional focus.

(defun side-span (rect side)
  "The extent of RECT along SIDE's axis as (values near far), signed so that
towards SIDE is always greater: :right (x, x + width), :left (-(x + width), -x),
:bottom (y, y + height), :top (-(y + height), -y)."
  (ecase side
    (:right (values (rect-x rect) (+ (rect-x rect) (rect-width rect))))
    (:left (values (- (+ (rect-x rect) (rect-width rect))) (- (rect-x rect))))
    (:bottom (values (rect-y rect) (+ (rect-y rect) (rect-height rect))))
    (:top (values (- (+ (rect-y rect) (rect-height rect))) (- (rect-y rect))))))

(defun doubled-centre (rect side)
  "Twice the coordinate of RECT's centre along SIDE's axis, signed as by
SIDE-SPAN: an integer when RECT's are, so comparisons need no division."
  (multiple-value-bind (near far) (side-span rect side)
    (+ near far)))

(defun beyond-p (rect from side)
  "True when RECT's centre is strictly past FROM's towards SIDE."
  (> (doubled-centre rect side) (doubled-centre from side)))

(defun strict-p (rect from side)
  "True when RECT lies beyond FROM towards SIDE with its near edge at or past
FROM's far edge."
  (and (beyond-p rect from side)
       (>= (side-span rect side) (nth-value 1 (side-span from side)))))

(defun centre-distance-squared (a b)
  "The squared distance between the doubled centres of rects A and B."
  (flet ((gap (side) (- (doubled-centre a side) (doubled-centre b side))))
    (+ (expt (gap :right) 2) (expt (gap :bottom) 2))))

(defun nearest-window (candidates from)
  "The window of the first of CANDIDATES, (window . rect) pairs, whose rect's
centre is nearest FROM's; nil when there are none."
  (let ((best nil) (best-distance nil))
    (loop for candidate in candidates
          for distance = (centre-distance-squared (cdr candidate) from)
          when (or (null best-distance) (< distance best-distance))
            do (setf best candidate best-distance distance))
    (car best)))

(defun plan-neighbour (plan window side &key into-folds)
  "The visible window nearest WINDOW towards SIDE in PLAN, or nil. Only windows
of WINDOW's own layer (see PLAN-LAYER) are candidates, so a tile ignores the
floats over it and a float ignores the tiles beneath it. WINDOW's own item is
read even when it is hidden; with no entry the answer is nil. Of the other
visible items (PLAN-ITEM-RECTS: what the picture shows, so a folded leaf's strip
is a candidate and a window inside a folded container is not), those strictly past
WINDOW's far edge form the pool, or all those whose centre is past WINDOW's
when none is (the diagonal fallback). The nearest centre wins, a tie going to
the earlier item; no wrap. INTO-FOLDS admits a folded container's strip to the
pool too, standing for the window a press on that strip focuses
(FOLDED-CONTAINER-RECTS); it changes neither WINDOW's own item nor, with none,
its placement, which is always where the direction is measured from."
  (let ((placement (plan-placement plan window)))
    (when placement
      (let* ((bars (placed-bars plan))
             (items (plan-item-rects plan bars))
             (candidates (if into-folds
                             (append items (folded-container-rects plan bars))
                             items))
             (style (plan-style plan))
             ;; neighbours sharing a border overlap, and are still past it
             (from (grown-rect
                    (or (cdr (assoc window items :test #'eq))
                        (window-item-rect window placement bars
                                          style))
                    (if style (- (overlap-allowance style)) 0)))
             (layer (plan-layer plan window))
             (beyond (loop for (other . rect) in candidates
                           when (and (not (eq other window))
                                     (eq layer (plan-layer plan other))
                                     (beyond-p rect from side))
                             collect (cons other rect)))
             (strict (remove-if-not (lambda (candidate)
                                      (strict-p (cdr candidate) from side))
                                    beyond)))
        (nearest-window (or strict beyond) from)))))
