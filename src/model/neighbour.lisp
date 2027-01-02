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

(defun across-side (side)
  "The side that SIDE-SPAN reads for the axis across SIDE's."
  (if (axis-step :horizontal side) :bottom :right))

(defun beside-p (rect from side)
  "True when RECT is level with FROM towards SIDE: their extents across SIDE's
axis overlap by more than an edge."
  (let ((across (across-side side)))
    (multiple-value-bind (near far) (side-span rect across)
      (multiple-value-bind (from-near from-far) (side-span from across)
        (and (< near from-far) (< from-near far))))))

(defun centre-distance-squared (a b)
  "The squared distance between the doubled centres of rects A and B."
  (flet ((gap (side) (- (doubled-centre a side) (doubled-centre b side))))
    (+ (expt (gap :right) 2) (expt (gap :bottom) 2))))

;;; A stop: one place directional focus can land (SL-041 design § Stops).

(defstruct (focus-stop (:constructor focus-stop (subject window rect &optional strip))
                       (:copier nil))
  "One place a step of directional focus can land. SUBJECT: the window or
container it stands for. WINDOW: the window choosing it focuses. RECT: where it
is, in the plan's screen coordinates. STRIP: the container whose shared tab bar,
shown or folded (FOLDED-TABS), it is a tab of, else NIL."
  (subject nil :read-only t)
  (window nil :read-only t)
  (rect nil :read-only t)
  (strip nil :read-only t))

(defun nearest-stop (stops from)
  "The first stop of STOPS whose rect's centre is nearest FROM's; nil when there
are none."
  (let ((best nil) (best-distance nil))
    (loop for stop in stops
          for distance = (centre-distance-squared (focus-stop-rect stop) from)
          when (or (null best-distance) (< distance best-distance))
            do (setf best stop best-distance distance))
    best))

(defun step-towards (stops origin side style)
  "The first of STOPS nearest ORIGIN, a rect, towards SIDE (DEC-018), ORIGIN shrunk
by the overlap allowance of STYLE: among the strict stops that lie beside it, else
among the strict ones, else among all beyond it; NIL when none is past ORIGIN."
  (let ((from (grown-rect origin (if style (- (overlap-allowance style)) 0))))
    (flet ((among (stops predicate)
             (remove-if-not (lambda (stop)
                              (funcall predicate (focus-stop-rect stop) from side))
                            stops)))
      (let* ((beyond (among stops #'beyond-p))
             (strict (among beyond #'strict-p))
             (beside (among strict #'beside-p)))
        (nearest-stop (or beside strict beyond) from)))))

(defun layer-stops (plan stops window)
  "The stops of STOPS whose window is in WINDOW's layer of PLAN (PLAN-LAYER,
DEC-188): a tile's step never offers a float, nor a float's a tile."
  (let ((layer (plan-layer plan window)))
    (remove-if-not (lambda (stop)
                     (eq layer (plan-layer plan (focus-stop-window stop))))
                   stops)))

(defun subject-window (subject owned history)
  "SUBJECT itself when it is a window; else the first of SUBJECT's OPEN-WINDOWS
that OWNED holds, most recent in HISTORY first, or of all its windows when SUBJECT
opens at one of them (CLOSED-STACK-P); NIL when there is none."
  (if (container-p subject)
      (let ((windows (if (closed-stack-p subject)
                         (item-windows subject)
                         (open-windows subject))))
        (first (recent-first (owned-only windows owned) history)))
      subject))

(defun strip-stops (plan bars)
  "The stops the bars of BARS add to PLAN's items: for each folded container's
strip, a stop with the container as subject and the window it focuses
(FOLDED-CONTAINER-BARS), in its bar's box."
  (loop for (subject window box) in (folded-container-bars plan bars)
        collect (focus-stop subject window (box-rect box))))

;;; Reach (SL-041): directional focus that can also land on an inactive tab, a
;;; minimised window's bar and a minimised container's strip.

(defun folded-tabs (container rect)
  "(window rect CONTAINER) for each window of CONTAINER, a CLOSED-STACK-P folded to a
strip in RECT: side by side across it, as the tabs of its bar would be, so that steps
walk them one by one."
  (let ((windows (item-windows container)))
    (loop for window in windows
          for (x . width) in (split-weighted (rect-x rect) (rect-width rect)
                                             (mapcar (constantly 1) windows))
          collect (list window (rect x (rect-y rect) width (rect-height rect))
                        container))))

(defun reach-pool (plan owned history)
  "The stops reach may land on in PLAN, in plan order: each tab of a shown tab
bar, each folded or minimised container's strip, or each of its FOLDED-TABS when
nothing in it is open, then each window frame
PLAN-ITEM-FRAMES gives but those a shared tab bar frames. A stop's window is
SUBJECT-WINDOW of its subject over OWNED and HISTORY; a stop without one, or
whose window OWNED does not hold, is left out."
  (let ((bars (placed-bars plan)))
    (loop for (subject rect strip)
            in (append
                (loop for placed in bars
                      for bar = (placed-bar-bar placed)
                      for container = (bar-subject bar)
                      append (case (bar-kind bar)
                               (:tab (loop for (item . rect) in (bar-item-rects placed)
                                           collect (list item rect container)))
                               (:strip
                                (let ((box (box-rect (placed-bar-box placed))))
                                  (cond ((closed-stack-p container)
                                         (folded-tabs container box))
                                        ((container-p container)
                                         (list (list container box nil))))))))
                (loop for (window rect bar) in (plan-item-frames plan bars)
                      unless (and bar (eq :tab (bar-kind (placed-bar-bar bar))))
                        collect (list window rect nil)))
          for window = (subject-window subject owned history)
          when (and window (member window owned :test #'eq))
            collect (focus-stop subject window rect strip))))

(defun reach-step (plan pool subject window side)
  "The stop of POOL, built from PLAN, reached from SUBJECT towards SIDE; NIL when
none is. The origin is SUBJECT's stop in POOL, else WINDOW's own placement in
PLAN (WINDOW-ITEM-RECT). Stops standing for SUBJECT or for WINDOW are not
offered, nor are stops outside WINDOW's layer. From a stop with a strip, towards
a side along its bar's axis, the stops of that strip are chosen from first
\(DEC-391)."
  (let* ((style (plan-style plan))
         (bars (placed-bars plan))
         (origin-stop (find subject pool
                             :key #'focus-stop-subject :test #'eq))
         (placement (plan-placement plan window))
         (origin (cond (origin-stop (focus-stop-rect origin-stop))
                       (placement (window-item-rect window placement bars style))
                       (t nil))))
    (when origin
      (let* ((candidates
               (layer-stops plan
                            (remove-if (lambda (stop)
                                         (or (eq subject (focus-stop-subject stop))
                                             (eq window (focus-stop-window stop))))
                                       pool)
                            window))
             (strip (and origin-stop (focus-stop-strip origin-stop))))
        (or (and strip (axis-step +tab-bar-axis+ side)
                 (step-towards (remove-if-not (lambda (stop) (eq strip (focus-stop-strip stop)))
                                              candidates)
                               origin side style))
            (step-towards candidates origin side style))))))

(defun group-partner (tree window folded leaves)
  "The item WINDOW, the neighbour of LEAVES found through FOLDED, if any
\(PLAN-NEIGHBOUR), stands for when they group with it in TREE: the outermost
container that holds it, holds none of LEAVES and is FOLDED or shows one child
at a time (the stacked-p trait), else WINDOW. Nil without WINDOW, and when FOLDED
holds any of LEAVES, the windows or the embed of TREE that are grouped."
  (flet ((apart-p (container)
           (null (intersection (tree-leaves container) leaves))))
    (unless (and folded (not (apart-p folded)))
      (or (find-if (lambda (item)
                     (and (container-p item)
                          (or (same-item-p item folded)
                              (rule-stacked-p (container-rule item)))
                          (apart-p item)))
                   (reverse (lineage tree window)))
          window))))

(defun step-origin (plan windows &optional (bars (placed-bars plan))
                                           (items (plan-item-rects plan bars)))
  "The rect in PLAN that a step of directional focus from WINDOWS starts at: the union of
the item rects of those ITEMS has, the PLAN-ITEM-RECTS; with none, the first window's own
placement, as of a hidden one; NIL when that has none."
  (let ((shown (loop for window in windows
                     for entry = (assoc window items :test #'eq)
                     when entry collect (cdr entry)))
        (placement (plan-placement plan (first windows))))
    (cond (shown (reduce #'rect-union shown))
          (placement (window-item-rect (first windows) placement bars (plan-style plan))))))

(defun plan-neighbour (plan windows side &key into-folds)
  "The visible window nearest WINDOWS, a run of windows, towards SIDE in PLAN, or
nil. Only windows of the first window's layer (see PLAN-LAYER) are candidates,
so a tile ignores the floats over it and a float ignores the tiles beneath it,
and no window of WINDOWS is one. The direction is measured from their STEP-ORIGIN, and
the answer is nil without one. The pool is the stops of the other visible items (what the
picture shows, so a folded leaf's strip is a candidate and a window inside a
folded container is not), and with INTO-FOLDS the strip of each folded
container too, standing for the window a press on that strip focuses
(STRIP-STOPS). STEP-TOWARDS chooses from it, ties to the earlier stop; no wrap. INTO-FOLDS changes neither the origin nor, with no placement, whether
there is one. Returns (values window folded): FOLDED is the container that
strip folds when WINDOW was found through a strip, else nil."
  (let* ((bars (placed-bars plan))
         (items (plan-item-rects plan bars))
         (origin (step-origin plan windows bars items)))
    (when origin
      (let* ((stops (append (loop for (window . rect) in items
                                  collect (focus-stop window window rect))
                            (and into-folds (strip-stops plan bars))))
             (pool (layer-stops plan
                                (remove-if (lambda (stop)
                                             (member (focus-stop-window stop) windows
                                                     :test #'eq))
                                           stops)
                                (first windows)))
             (answer (step-towards pool origin side (plan-style plan))))
        (values (and answer (focus-stop-window answer))
                (and answer
                     (let ((subject (focus-stop-subject answer)))
                       (and (container-p subject) subject))))))))
