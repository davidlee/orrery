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

(defun folded-answer (plan bars items answer)
  "The container whose folded strip is where ANSWER, a candidate of PLAN's
picture, was found, BARS being its placed bars and ITEMS its items: nil for a
window the picture shows itself, and for a stripped leaf, whose strip names the
leaf."
  (unless (assoc answer items :test #'eq)
    (loop for placed in bars
          for bar = (placed-bar-bar placed)
          for subject = (bar-subject bar)
          when (and (container-p subject) (eq answer (bar-window plan bar)))
            return subject)))

(defun group-partner (tree window folded windows)
  "The item WINDOW, the neighbour of WINDOWS found through FOLDED, if any
\(PLAN-NEIGHBOUR), stands for when they group with it in TREE: the outermost
container that holds it, holds none of WINDOWS and is FOLDED or shows one child
at a time (the stacked-p trait), else WINDOW. Nil without WINDOW, and when FOLDED
holds any of WINDOWS."
  (flet ((apart-p (container)
           (null (intersection (tree-windows container) windows))))
    (unless (and folded (not (apart-p folded)))
      (or (find-if (lambda (item)
                     (and (container-p item)
                          (or (eq item folded)
                              (rule-stacked-p (container-rule item)))
                          (apart-p item)))
                   (reverse (lineage tree window)))
          window))))

(defun plan-neighbour (plan windows side &key into-folds)
  "The visible window nearest WINDOWS, a run of windows, towards SIDE in PLAN, or
nil. Only windows of the first window's layer (see PLAN-LAYER) are candidates,
so a tile ignores the floats over it and a float ignores the tiles beneath it,
and no window of WINDOWS is one. The direction is measured from the union of the
item rects of those of WINDOWS that PLAN-ITEM-RECTS shows; when it shows none,
from the first window's own placement, as one window's is, and the answer is nil
when that has none. Of the other visible items (what the picture shows, so a
folded leaf's strip is a candidate and a window inside a folded container is
not), those strictly past the run's far edge form the pool, or all those whose
centre is past it when none is (the diagonal fallback). The nearest centre wins,
a tie going to the earlier item; no wrap. INTO-FOLDS admits a folded container's
strip to the pool too, standing for the window a press on that strip focuses
(FOLDED-CONTAINER-RECTS); it changes neither the origin nor, with no placement,
whether there is one. Returns (values window folded): FOLDED is the container
that strip folds when WINDOW was found through a strip, else nil."
  (let* ((bars (placed-bars plan))
         (items (plan-item-rects plan bars))
         (style (plan-style plan))
         (first-window (first windows))
         (placement (plan-placement plan first-window))
         (shown (loop for window in windows
                      for entry = (assoc window items :test #'eq)
                      when entry collect (cdr entry)))
         (origin (cond (shown (reduce #'rect-union shown))
                       (placement
                        (window-item-rect first-window placement bars style))
                       (t nil))))
    (when origin
      (let* ((candidates (if into-folds
                             (append items (folded-container-rects plan bars))
                             items))
             ;; neighbours sharing a border overlap, and are still past it
             (from (grown-rect origin (if style (- (overlap-allowance style)) 0)))
             (layer (plan-layer plan first-window))
             (beyond (loop for (other . rect) in candidates
                           when (and (not (member other windows :test #'eq))
                                     (eq layer (plan-layer plan other))
                                     (beyond-p rect from side))
                             collect (cons other rect)))
             (strict (remove-if-not (lambda (candidate)
                                      (strict-p (cdr candidate) from side))
                                    beyond))
             (answer (nearest-window (or strict beyond) from)))
        (values answer
                (and answer (folded-answer plan bars items answer)))))))
