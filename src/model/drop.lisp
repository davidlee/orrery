(in-package #:orrery.model)

;;;; The drop proposal and the pure applier. See design § The drop proposal and § dropped.

;;; What a press carries

(defun carried-item (floating window)
  "What a window press on WINDOW carries: the item of the float holding WINDOW
and T when WINDOW floats, else WINDOW and NIL."
  (let ((entry (holding-entry floating window)))
    (if entry
        (values (child-item entry) t)
        (values window nil))))

(defun bar-carried-item (floating subject)
  "What a bar press on SUBJECT carries: the item of SUBJECT's float and T when
SUBJECT is an entry's item, else SUBJECT and NIL."
  (let ((entry (floating-entry floating subject)))
    (if entry
        (values (child-item entry) t)
        (values subject nil))))

;;; The drop proposal

(declaim (type (integer 0) *drop-band-width*))

(defparameter *drop-band-width* 24
  "The width, in pixels, of the band inside a tile's edge that bands a drop to
its parent container (EX-4).")

(defun placed-bar-at (plan point)
  "The last placed bar of PLAN whose box holds POINT, or NIL."
  (let ((found nil))
    (dolist (placed (placed-bars plan) found)
      (when (rect-holds-point-p (box-rect (placed-bar-box placed)) point)
        (setf found placed)))))

(defun layer-shows-p (plan point)
  "True when POINT, (x . y), lies on a hit rect of PLAN or a placed bar's box."
  (or (some (lambda (entry)
              (rect-holds-point-p (second entry) point))
            (plan-hit-rects plan))
      (placed-bar-at plan point)))

(defun bar-span-at (placed point)
  "The press span (item start . end) of PLACED, a placed bar, that holds POINT,
or NIL."
  (destructuring-bind (x y width height) (placed-bar-box placed)
    (declare (ignore y height))
    (find-if (lambda (span)
               (destructuring-bind (item start . end) span
                 (declare (ignore item))
                 (and (<= (+ x start) (car point))
                      (< (car point) (+ x end)))))
             (bar-press-spans (placed-bar-bar placed) width))))

(defun drop-site (plan point)
  "What PLAN shows under POINT, (x . y): (values window bar item). WINDOW is
the window a drop would act on, BAR the placed bar under the pointer or NIL for
a body hit, and ITEM the item the pointer names: a bar's subject or tab child,
else WINDOW. The topmost float that shows POINT wins, else the tiled layer; in it
a bar is read before the body, the last bar holding POINT."
  (let* ((layer (or (loop for float in (reverse (drawn-floats plan))
                          for picture = (float-picture plan float)
                          when (layer-shows-p picture point)
                            return picture)
                    (layer-plan plan :tiled)))
         (placed (placed-bar-at layer point)))
    (if placed
        (let ((span (bar-span-at placed point)))
          (if span
              (let ((item (first span)))
                (values (bar-caption-window item layer) placed item))
              (values nil placed nil)))
        (let ((window (hit-tile layer point)))
          (if window
              (values window nil window)
              (values nil nil nil))))))

(defun press-site (plan point)
  "(values window strip): the window a press with a modifier at POINT, (x . y),
acts on in PLAN, and the folded container whose strip in a float is there, or NIL.
On such a strip the window is its caption window while PLAN places it, else an
open one of the container, else of the float. Anywhere else it is HIT-TILE's."
  (multiple-value-bind (caption placed item) (drop-site plan point)
    (if (and placed
             (eq :strip (bar-kind (placed-bar-bar placed)))
             (container-p item)
             (eq :floating (plan-layer plan item)))
        (let ((float (child-item (holding-entry (plan-floating plan) item))))
          (values (find-if (lambda (window) (plan-placement plan window))
                           (cons caption (append (item-windows item)
                                                 (item-windows float))))
                  item))
        (hit-tile plan point))))

(defun folded-or-minimised-p (placed item)
  "True when PLACED, a placed bar, is a folded strip or a minimised bar. A :tab
bar is minimised when the child of its subject that is ITEM is minimised."
  (when placed
    (let ((bar (placed-bar-bar placed)))
      (or (eq :strip (bar-kind bar))
          (bar-minimised-p bar)
          (and (eq :tab (bar-kind bar))
               (let ((child (find-if (lambda (child)
                                       (same-item-p (child-item child) item))
                                     (container-children (bar-subject bar)))))
                 (and child (minimised-p child))))))))

(defun band-parent (plan window tile side point band-width)
  "The parent container WINDOW bands to at POINT, within BAND-WIDTH inside SIDE
of TILE, when that edge lies on the parent's rounded content in PLAN and the
parent is not the root of WINDOW's holding tree; else NIL."
  (let* ((tree (holding-tree (plan-tree plan) (plan-floating plan) window))
         (parent (second (lineage tree window))))
    (when (and parent (not (eq parent tree)))
      (let ((entry (plan-container-entry plan parent)))
        (when entry
          (let ((content (round-rect (container-entry-content entry)))
                (distance (side-distance side tile point)))
            (and (<= 0 distance band-width)
                 (= distance (side-distance side content point))
                 parent)))))))

(defun join-proposal (placed point item-under window)
  "The :join proposal for a drop on PLACED, a placed bar, naming ITEM-UNDER at
POINT with WINDOW its caption window."
  (let ((bar (placed-bar-bar placed)))
    (ecase (bar-kind bar)
      (:title (proposal :join :target (bar-subject bar) :window window))
      (:tab (let ((span (bar-span-at placed point)))
              (when span
                (destructuring-bind (x y width height)
                    (placed-bar-box placed)
                  (declare (ignore y width height))
                  (destructuring-bind (item start . end) span
                    (declare (ignore item))
                    (proposal :join :target (bar-subject bar)
                              :where (if (< (- (car point) x)
                                            (+ start (/ (- end start) 2)))
                                         (list :before item-under)
                                         (list :after item-under))
                              :window window)))))))))

(defun body-proposal (plan window point band-width)
  "The :band or :beside proposal for a drop at POINT on WINDOW's body tile in
PLAN."
  (let* ((layer (layer-plan plan (plan-layer plan window)))
         (bars (placed-bars layer))
         (placement (plan-placement layer window))
         (tile (window-tile-rect layer window placement bars))
         (side (nearest-edge point tile)))
    (let ((parent (band-parent layer window tile side point band-width)))
      (if parent
          (proposal :band :target parent :where side :window window)
          (proposal :beside :target window :where side :window window)))))

(defun float-box (drag item plan remembered)
  "The fraction box ITEM, DRAG's item as PLAN holds it, floats in when dropped on
PLAN (EX-6), or NIL when no box can be made. An item inside a float is lifted from
that float's picture, where it is a tile."
  (let* ((entry (entry-of (plan-floating plan) item))
         (holder (holding-entry (plan-floating plan) item))
         (base (if entry
                   (child-box entry)
                   (floated-box (if holder
                                    (float-picture plan (child-item holder))
                                    (layer-plan plan :tiled))
                                (list item) remembered))))
    (when base
      (let* ((area (plan-area plan))
             (fstyle (floating-style (plan-style plan)))
             (tile (floating-tile base area fstyle))
             (grab-plan (drag-plan drag))
             (resolved (resolved-item (plan-tree grab-plan)
                                      (plan-floating grab-plan) item))
             (corner (and resolved
                          (shown-item-rect grab-plan (placed-bars grab-plan)
                                           resolved)))
             (start (drag-start drag))
             (point (drag-point drag)))
        (when corner
          (let* ((offset-x (max 0 (min (- (car start) (rect-x corner))
                                       (rect-width tile))))
                 (offset-y (max 0 (min (- (cdr start) (rect-y corner))
                                       (rect-height tile))))
                 (placed (rect (- (car start) offset-x)
                               (- (cdr start) offset-y)
                               (rect-width tile)
                               (rect-height tile))))
            (moved-box (box-of-tile placed area fstyle)
                       area fstyle
                       (- (car point) (car start))
                       (- (cdr point) (cdr start)))))))))

(defun drop-proposal (drag plan above alt-p
                      &key (band-width *drop-band-width*)
                           remembered floating-drawn-p)
  "The proposal DRAG's release would make on PLAN, or NIL when refused. ABOVE
are the tiers whose shown surfaces block the drop, ALT-P whether Alt is held,
and FLOATING-DRAWN-P whether the floating layer is drawn; BAND-WIDTH is the
width of the band along a nested tile's shared edge and REMEMBERED is the box a
sole window remembers from its last float. ITEM is resolved in PLAN first
\(RESOLVED-ITEM), so a container rebuilt under its id is still ITEM; a whole
float's own entry is the carried float, so a target inside it is inside ITEM."
  (let* ((item (or (resolved-item (plan-tree plan) (plan-floating plan)
                                  (drag-item drag))
                   (drag-item drag)))
         (point (drag-point drag)))
    (when (and (not (some (lambda (tier)
                            (layer-shows-p (tier-plan tier) point))
                          above))
               (rect-holds-point-p (plan-area plan) point))
      (multiple-value-bind (window placed item-under) (drop-site plan point)
        (let ((folded (folded-or-minimised-p placed item-under)))
          (cond
            (alt-p
             (when (and (not folded)
                        item-under
                        (not (same-item-p item-under item))
                        (not (inside-p item-under item))
                        (not (inside-p item item-under)))
               (proposal :swap :target item-under :window window)))
            ((drag-floating-p drag)
             (when floating-drawn-p
               (let ((box (float-box drag item plan remembered)))
                 (when box (proposal :float :box box)))))
            (folded nil)
            ((or (null item-under)
                 (same-item-p item-under item)
                 (inside-p item-under item))
             nil)
            (placed (join-proposal placed point item-under window))
            (t (body-proposal plan window point band-width))))))))

(defun proposal-windows (proposal)
  "The windows PROPOSAL depends on: its WINDOW, the windows its TARGET stands
for (a container's tree, or the window itself), and the tab a :join anchors to
in WHERE. :box and :float depend on none."
  (let ((where (proposal-where proposal)))
    (remove nil
            (append (list (proposal-window proposal))
                    (and (proposal-target proposal)
                         (item-windows (proposal-target proposal)))
                    (and (consp where)
                         (second where)
                         (item-windows (second where)))))))

(defun proposal-onto (proposal target &optional (where (proposal-where proposal)))
  "PROPOSAL with TARGET and WHERE for its own."
  (proposal (proposal-operation proposal)
            :target target :where where
            :box (proposal-box proposal) :window (proposal-window proposal)))

;;; Applying a drop

(defun settle-floating (floating)
  "FLOATING with each entry settled and empty entries dropped; FLOATING itself
when nothing changes."
  (let ((settled (mapcar #'settled-entry floating)))
    (if (every #'eq settled floating)
        floating
        (remove nil settled))))

(defun settle-dropped (tree floating)
  "TREE normalised and FLOATING settled: (values tree* floating* applied-p),
applied true."
  (values (normalise tree)
          (settle-floating floating)
          t))

(defun plain-float-p (floating item)
  "ITEM's entry when ITEM is a plain float of FLOATING, a window that floats
alone; else NIL."
  (and (not (container-p item))
       (floating-entry floating item)))

(defun drop-target (tree floating proposal)
  "PROPOSAL's target resolved again in TREE and FLOATING after the take, and a
\:join tab's anchor resolved in WHERE: (values target where), or NIL when either
is missing. The root of a holding tree has no place beside it, so it is NIL too,
but for a tab's group, which is joined inside, and a plain float, which is lifted."
  (let* ((target (resolved-item tree floating (proposal-target proposal)))
         (where (proposal-where proposal))
         (anchor (and (consp where)
                      (resolved-item tree floating (second where)))))
    (when (and target
               (if (consp where)
                   anchor
                   (or (plain-float-p floating target)
                       (rest (lineage (holding-tree tree floating target) target)))))
      (values target (if (consp where) (list (first where) anchor) where)))))

(defun insert-dropped (held item child position)
  "HELD with ITEM inserted at POSITION, its marks restored from CHILD."
  (tree-set-marks (tree-insert held item position)
                  item (constantly (child-marks child))))

(defun put-dropped (tree floating item child proposal)
  "TREE and FLOATING with ITEM, taken out as CHILD, put by PROPOSAL:
\(values tree* floating* applied-p), NIL when the target does not resolve."
  (let ((operation (proposal-operation proposal)))
    (if (eq operation :float)
        (values tree
                (append floating
                        (list (child-with (fresh-child child)
                                          :box (proposal-box proposal))))
                t)
        (multiple-value-bind (target where)
            (drop-target tree floating proposal)
          (if (null target)
              (values tree floating nil)
              (let* ((entry (plain-float-p floating target))
                     (floating (if entry
                                   (substitute (lifted-entry tree floating target)
                                               entry floating :test #'eq)
                                   floating)))
                (multiple-value-bind (tree floating)
                    (with-holding-tree
                        tree floating target
                      (lambda (held)
                        (ecase operation
                          ((:beside :band)
                           (insert-dropped held item child
                                           (list :beside target where)))
                          (:join
                           (if where
                               (insert-dropped held item child where)
                               (tree-joined held target child 'tabbed))))))
                  (values tree floating t))))))))

(defun detached (tree floating item)
  "TREE and FLOATING without ITEM, which one of them holds: (values tree* floating*
applied-p), as DROPPED."
  (multiple-value-bind (tree floating) (taken-out tree floating item)
    (settle-dropped tree floating)))

(defun attached (tree floating child proposal)
  "Put CHILD's item, no window of which TREE or FLOATING holds, in them by PROPOSAL, any
operation but :box and :swap: (values tree* floating* applied-p), as DROPPED. Whoever else
holds the item keeps it."
  (multiple-value-bind (tree* floating* applied-p)
      (put-dropped tree floating (child-item child) child proposal)
    (if applied-p
        (settle-dropped tree* floating*)
        (values tree floating nil))))

(defun dropped (tree floating item proposal)
  "Apply PROPOSAL to TREE and FLOATING carrying ITEM: (values tree* floating*
applied-p). When APPLIED-P is NIL both collections come back unchanged.
\:box changes nothing; :swap exchanges ITEM and the target (EXCHANGED); every
other operation resolves ITEM, takes it out, resolves a named target again, puts
ITEM by operation, and settles."
  (flet ((settled (tree* floating* applied-p)
           (if applied-p
               (settle-dropped tree* floating*)
               (values tree floating nil))))
    (case (proposal-operation proposal)
      (:box (values tree floating t))
      (:swap (multiple-value-call #'settled
               (exchanged tree floating item (proposal-target proposal))))
      (t
       (let ((resolved (resolved-item tree floating item)))
         (if resolved
             (multiple-value-bind (tree* floating* child)
                 (taken-out tree floating resolved)
               (multiple-value-call #'settled
                 (put-dropped tree* floating* resolved child proposal)))
             (values tree floating nil)))))))

;;; The hint box

(defun landing-rect (plan item)
  "The rect ITEM, resolved in PLAN's collections, shows as in PLAN with its
placed bars, when of positive area; else NIL."
  (let* ((resolved (resolved-item (plan-tree plan) (plan-floating plan) item))
         (rect (and resolved
                    (shown-item-rect plan (placed-bars plan) resolved))))
    (and rect (has-area-p rect) rect)))

(defun landed-group (plan item)
  "The container ITEM landed in, in PLAN's collections: its parent in its holding
tree, or NIL."
  (let ((resolved (resolved-item (plan-tree plan) (plan-floating plan) item)))
    (and resolved
         (second (lineage (holding-tree (plan-tree plan) (plan-floating plan)
                                        resolved)
                          resolved)))))

(defun hint-box (drag inputs)
  "Where DRAG's item lands in INPUTS, a PLAN-INPUTS whose tree and floating list
are what is shown then: its rect in the SHOWN-PLAN, or, when it has none and the
container it landed in is STACKED-P, as when it lands as a hidden tab, that
container's visible rect. NIL when the evaluation signals, or no landing rect of
positive area shows."
  (let ((item (drag-item drag))
        (plan (handler-case (shown-plan inputs)
                (error () nil))))
    (and plan
         (or (landing-rect plan item)
             (let ((group (landed-group plan item)))
               (and group (rule-stacked-p (container-rule group))
                    (landing-rect plan group)))))))
