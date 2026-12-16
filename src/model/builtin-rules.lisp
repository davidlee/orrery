(in-package #:orrery.model)

;;;; The built-in rules and their traits. A rule is a pure function
;;;; (children params rect active) -> one placement per child, in exact
;;;; rationals. Their handlers (resize.lisp, direction.lisp) are named here
;;;; only as symbols. See design § Rules → Built-in rules.

;;; share-h, share-v

(defun share (axis children rect)
  "Placements for CHILDREN side by side (AXIS :horizontal) or top to bottom
(:vertical) in RECT, sized by weight."
  (let ((weights (mapcar #'child-weight children)))
    (ecase axis
      (:horizontal
       (loop for (x . width) in (split-weighted (rect-x rect) (rect-width rect)
                                                weights)
             collect (placement (rect x (rect-y rect) width (rect-height rect)))))
      (:vertical
       (loop for (y . height) in (split-weighted (rect-y rect) (rect-height rect)
                                                 weights)
             collect (placement (rect (rect-x rect) y (rect-width rect) height)))))))

(defun share-h (children params rect active)
  "Place CHILDREN side by side, widths by weight."
  (declare (ignore params active))
  (share (rule-axis 'share-h) children rect))

(defun share-v (children params rect active)
  "Place CHILDREN top to bottom, heights by weight."
  (declare (ignore params active))
  (share (rule-axis 'share-v) children rect))

;;; master-stack

(defun master-ratio (params)
  "The master's share of the width in PARAMS; 1/2 when unset."
  (getf params :ratio 1/2))

(defun left-count (left-max n)
  "How many of N stack children sit left of the master under LEFT-MAX: N for
:all; min(LEFT-MAX, N − 1), not below 0, for a non-negative integer; 0 for
anything else."
  (cond ((eq left-max :all) n)
        ((typep left-max '(integer 0)) (min left-max (max 0 (1- n))))
        (t 0)))

;; LEFT-MAX-ADJUSTED lives here, not in tree.lisp, because tree.lisp compiles
;; first in the system and LEFT-COUNT is defined below it (POL-001 allows no
;; forward reference).

(defun with-left-count (container left)
  "CONTAINER, a master-stack, showing LEFT of its stack children left of the
master: stored as :all when that is all of them, so the master stays on the
right as the stack grows. CONTAINER itself when it already shows that many."
  (let ((n (length (rest (container-children container))))
        (params (rule-params container)))
    (if (= left (left-count (getf params :left-max 0) n))
        container
        (container-with-rule-params
         container (params-with params :left-max (if (= left n) :all left))))))

(defun left-max-adjusted (container delta)
  "CONTAINER, a master-stack, with its visible left count moved by DELTA and
clamped to the stack (WITH-LEFT-COUNT). CONTAINER itself when nothing changes or
it has no stack."
  (let* ((n (length (rest (container-children container))))
         (visible (left-count (getf (rule-params container) :left-max 0) n)))
    (with-left-count container (min n (max 0 (+ visible delta))))))

(defun master-columns (children params)
  "The columns of a master-stack with CHILDREN and its PARAMS entry, as
\(values left master right): two lists of children, in order, around the master
child. All three nil when CHILDREN is empty."
  (let* ((stack (rest children))
         (count (left-count (getf params :left-max 0) (length stack))))
    (values (subseq stack 0 count) (first children) (nthcdr count stack))))

(defun master-stack-refit (container from)
  "CONTAINER, a master-stack of the windows of the master-stack FROM with some
children gathered into one or spread out of one, keeping the windows in the
columns FROM has them in. A child gathered from both columns goes left; what is
spread out of FROM's master goes left when FROM has a left column, so that it
stays beside the new master."
  (multiple-value-bind (left master)
      (master-columns (container-children from) (rule-params from))
    (let ((lefts (mapcan (lambda (child) (item-windows (child-item child)))
                         (if left (cons master left) '()))))
      (with-left-count container
        (count-if (lambda (child)
                    (intersection (item-windows (child-item child)) lefts))
                  (rest (container-children container)))))))

(defun outer-item (container items edge)
  "Whose EDGE is that of ITEMS, items of CONTAINER side by side in screen order:
the first's at :left, the last's at :right, and CONTAINER's at :top and :bottom."
  (case edge
    (:left (first items))
    (:right (first (last items)))
    (t container)))

(defun master-stack-run-edge (container run edge)
  "The item of CONTAINER, a master-stack, whose EDGE is that of RUN, some of its
items, when RUN lies in several columns: one in the column RUN reaches furthest
to at :left or :right, and CONTAINER itself at :top and :bottom. Nil when RUN
lies in one column."
  (multiple-value-bind (left master right)
      (master-columns (container-children container) (rule-params container))
    (let ((items (loop for column in (list left (list master) right)
                       for item = (find-if (lambda (item) (member item run))
                                           (mapcar #'child-item column))
                       when item collect item)))
      (when (rest items)
        (outer-item container items edge)))))

(defun master-stack (children params rect active)
  "Place CHILDREN in the columns MASTER-COLUMNS reads. The columns that hold a
window share the width, from one split in screen order: the master at :ratio
and each side column (1 − :ratio) / 2, so only :all puts the master on the
right, and a lone master fills RECT. A side column shares its height among its
windows by weight; the master's own weight is ignored. One placement per child,
the master first, then the side columns in child order."
  (declare (ignore active))
  (multiple-value-bind (left master right) (master-columns children params)
    (when master
      (let* ((ratio (master-ratio params))
             (sides (count-if #'identity (list left right)))
             (side (if (zerop sides) 0 (/ (- 1 ratio) sides)))
             (weights (list (if left side 0)
                            (if (zerop sides) 1 ratio)
                            (if right side 0)))
             (rects (loop for (x . width) in (split-weighted (rect-x rect)
                                                            (rect-width rect)
                                                            weights)
                          collect (rect x (rect-y rect) width
                                        (rect-height rect)))))
        (destructuring-bind (left-rect master-rect right-rect) rects
          (append (list (placement master-rect))
                  (and left (share :vertical left left-rect))
                  (and right (share :vertical right right-rect))))))))

;;; run-h

(defun run-width (params)
  "The width of a run's column without a width of its own, as a fraction of the
viewport, :width in PARAMS; 1/2 when unset."
  (getf params :width 1/2))

(defun run-margin (params)
  "How far inside the viewport's edge, in pixels, the camera lands a run's
tile it moves, :margin in PARAMS; 32 when unset. Read by the camera step, not
by the rule."
  (getf params :margin 32))

(defun run-duration (params)
  "How long a run's strip slides when its camera moves, in milliseconds,
:duration in PARAMS; 0, which turns the slide off, when unset."
  (getf params :duration 0))

(defun run-easing (params)
  "How a run's strip slows down as it slides, :easing in PARAMS, :cubic-out or
:linear; :cubic-out when unset."
  (getf params :easing :cubic-out))

(defun invalid-motion-params (params)
  "The settings of PARAMS a slide cannot use, as a plist of :duration and
:easing; nil when both are valid. A duration is a real number, 0 or more."
  (let ((duration (run-duration params))
        (easing (run-easing params)))
    (append (unless (typep duration '(real 0)) (list :duration duration))
            (unless (member easing '(:cubic-out :linear)) (list :easing easing)))))

(defconstant +widest-column+ 2
  "The width, as a fraction of the viewport, that no column of a run is shown
beyond.")

(defun effective-run-width (child params)
  "The width of CHILD's column in a run under PARAMS, as a fraction of the
viewport, at most +WIDEST-COLUMN+: CHILD's own width, else RUN-WIDTH."
  (min +widest-column+ (or (child-width child) (run-width params))))

(defun run-extent (children params rect)
  "The canvas rect CHILDREN, the columns of a run under PARAMS, take in RECT:
from RECT's left edge, RECT's full height, RECT's width times the sum of their
EFFECTIVE-RUN-WIDTHs wide."
  (rect (rect-x rect) (rect-y rect)
        (* (rect-width rect)
           (loop for child in children
                 sum (effective-run-width child params)))
        (rect-height rect)))

(defun run-h (children params rect active)
  "Place CHILDREN left to right from RECT's left edge, each its
EFFECTIVE-RUN-WIDTH of RECT's width wide and RECT's full height; weights are
ignored. The strip may run past RECT's right edge; the camera (SHOW-CAMERA)
shows the part around the focus. Allowed only at a cell's root (root-only-p).
New windows join its end when the context's new-window policy is :last."
  (declare (ignore active))
  (let ((span (rect-width rect))
        (x (rect-x rect)))
    (loop for child in children
          for width = (* span (effective-run-width child params))
          collect (placement (rect x (rect-y rect) width (rect-height rect)))
          do (incf x width))))

(defun column-width-presets-p (widths)
  "True when WIDTHS can be a run's presets: a proper list, nil included, of
distinct positive rationals, none above +WIDEST-COLUMN+."
  (and (alexandria:proper-list-p widths)
       (every (lambda (width)
                (and (positive-rational-p width) (<= width +widest-column+)))
              widths)
       (alexandria:setp widths)))

(defun tree-cycle-column-width (tree window fallback)
  "Step the column over WINDOW in TREE, whose root is run-h, to its next preset
width. Returns (values tree status): the new tree and :changed; or TREE itself,
with :invalid-presets or :unchanged.

The presets are the root's :widths param when it has one, nil included, else
FALLBACK: a list of distinct rationals above 0 and at most 2, else they are
invalid. The step goes in the list's order from the width the column is shown at,
from the last to the first, and to the first from a width not listed. :unchanged
means that the root is not run-h, WINDOW is not in TREE, the list is nil, or the
column stores that width already."
  (destructuring-bind (&optional column root) (last (lineage tree window) 2)
    (if (and root (eq 'run-h (container-rule root)))
        (let* ((params (rule-params root))
               (widths (getf params :widths fallback))
               (new (cond ((not (column-width-presets-p widths)) nil)
                          ((null widths) tree)
                          (t (replant-child
                              (list column root)
                              (lambda (child)
                                ;; CYCLE-AFTER compares with EQ: hand it the
                                ;; list's own number
                                (child-with
                                 child :width
                                 (cycle-after widths
                                              (find (effective-run-width child params)
                                                    widths)))))))))
          (values (or new tree)
                  (cond ((null new) :invalid-presets)
                        ((eq new tree) :unchanged)
                        (t :changed))))
        (values tree :unchanged))))

;;; overlay

(defun overlay (children params rect active)
  "Give every child all of RECT; only the ACTIVE child is visible."
  (declare (ignore params))
  (loop for child in children
        collect (placement rect (eq child active))))

;;; tabbed

(defun tabbed (children params rect active)
  "Place CHILDREN as overlay does; the tab bar is reserved by tab-reserve."
  (overlay children params rect active))

(defun tab-reserve (params rect style)
  "Split RECT into the tab bar on top and the content below, as
\(values reserve content). The bar is :bar-height in PARAMS high, else STYLE's
bar height, at most as high as RECT's inset box, and lies at the top of that
box. The content spans RECT's full width below the bar, so a child's own leaf
step insets it once. NIL when the bar is 0 high or RECT's inset box has no area."
  (let ((box (inset-tile rect style))
        (height (getf params :bar-height (style-bar-height style))))
    (when (and (has-area-p box) (plusp height))
      (let ((bar (min height (rect-height box))))
        (values (rect (rect-x box) (rect-y box) (rect-width box) bar)
                (rect (rect-x rect) (+ (rect-y box) bar) (rect-width rect)
                      (- (rect-height rect)
                         (- (rect-y box) (rect-y rect)) bar)))))))

;;; accordion

(defun accordion-params (style)
  "The accordion's layout parameters, derived from STYLE: a strip as tall as the
style's bar height, and the least height an open child needs for one client
row. A container's own params win over these key by key."
  (list :strip-height (style-bar-height style)
        :open-min (1+ (* 2 (inner-border-width style)))))

(defun accordion-child-insets (params style)
  "What an accordion gives up once, at its own edge, so that its children abut
inside: STYLE's leaf insets, less the border each child shares with the one
before. Nil when PARAMS ask for no strips: its children then lie apart as any
others do."
  (when (plusp (getf params :strip-height 0))
    (let ((border (inner-border-width style)))
      (mapcar #'+ (multiple-value-list (leaf-insets style))
              (list border 0 0 border)))))

(defun accordion-strip (params rect count)
  "The strip height the accordion uses in RECT for COUNT children: :strip-height
from PARAMS, rounded to whole pixels as REQUEST-RESERVE rounds a title, capped so
one strip fits each of the child shares (v0's floor of the height over one more
than the count) and so the open child keeps its title and OPEN-MIN for its
content."
  (let ((height (rect-height rect)))
    (min (round (getf params :strip-height 0))
         (floor height (1+ count))
         (floor (- height (getf params :open-min 0)) count))))

(defun accordion-open-height (rect count strip)
  "The height the open child keeps in RECT once COUNT-1 strips of STRIP are cut
for its folded siblings."
  (- (rect-height rect) (* (1- count) strip)))

(defun accordion-usable-p (params rect count strip)
  "True when STRIP paints a bar and the open child keeps OPEN-MIN under it."
  (and (plusp strip)
       (<= (getf params :open-min 1) (accordion-open-height rect count strip))))

(defun concertina (children index strip rect)
  "CHILDREN in RECT around the child at INDEX: STRIP-high folded tiles above and
below it, the open child between them carrying a title STRIP high over the
rest. The siblings before the open child hang from RECT's top edge and those
after it from its bottom, so neither end drifts."
  (let* ((count (length children))
         (x (rect-x rect))
         (top (rect-y rect))
         (across (rect-width rect))
         (bottom (+ top (rect-height rect)))
         (open (accordion-open-height rect count strip)))
    (loop for child in children
          for i from 0
          collect (cond ((= i index)
                         (placement (rect x (+ top (* i strip)) across open)
                                    t (title-request strip)))
                        ((< i index)
                         (placement (rect x (+ top (* i strip)) across strip)
                                    t (folded-request)))
                        (t (placement (rect x (- bottom (* (- count i) strip))
                                            across strip)
                                      t (folded-request)))))))

(defun accordion-single (params rect)
  "The placement of an accordion's only child in RECT: RECT with a title when
the title leaves the child a client row, else RECT whole."
  (let ((strip (round (getf params :strip-height 0))))
    (placement rect t
               (when (and (plusp strip)
                          (<= (getf params :open-min 1)
                              (- (rect-height rect) strip)))
                 (title-request strip)))))

(defun accordion-whole (children index rect)
  "Placements when no strip would paint: the open child takes RECT and the
others are hidden, each still placed so the tree-order focus commands reach
it."
  (loop for child in children
        for i from 0
        collect (if (= i index) (placement rect t) (placement rect nil))))

(defun accordion (children params rect active)
  "Place CHILDREN in RECT as a concertina around ACTIVE: a STRIP-high folded
strip for each child it folds, above ACTIVE before it and below after, and a
title of the same height on ACTIVE, which takes the rest. RECT is the one box
they share (see ACCORDION-CHILD-INSETS). PARAMS supplies
:strip-height and :open-min, from the style unless the container says
otherwise. An explicit :strip-height of zero, or none, shares RECT equally
and asks for no bars; a height with no room for a strip, or that leaves ACTIVE less
than OPEN-MIN, gives the whole of RECT to ACTIVE and no bars; a single child takes
RECT and a title when it fits. The container is kept at one child, so the rule
and its identity survive a second child's arrival."
  (when children
    (let* ((request (getf params :strip-height 0))
           (positive (plusp request))
           ;; one common snapped tile keeps every band whole and both outer
           ;; seams shared with the enclosing layout
           (tile (if positive (round-rect rect) rect))
           (count (length children))
           (index (or (position active children :test #'eq) 0))
           (strip (and positive (accordion-strip params tile count))))
      (cond ((not positive) (share-v children params rect active))
            ((<= count 1) (list (accordion-single params tile)))
            ((accordion-usable-p params tile count strip)
             (concertina children index strip tile))
            (t (accordion-whole children index rect))))))

(defun accordion-outer-edge-p (container child edge)
  "True when EDGE of CHILD is an outer edge of CONTAINER, the accordion's own
side rather than a fold boundary between two of its children."
  (let ((children (container-children container)))
    (or (member edge '(:left :right))
        (and (eq edge :top) (eq child (first children)))
        (and (eq edge :bottom) (eq child (car (last children)))))))

(defun accordion-move-edge (container child edge delta)
  "The edge-move handler of accordion: a fold boundary between children has no
weight to trade, so it is held as it is; an outer edge belongs to the enclosing
layout, so it passes."
  (declare (ignore delta))
  (unless (accordion-outer-edge-p container child edge)
    container))

;;; traits

(setf (rule-traits 'share-h)
      (make-rule-traits :axis :horizontal :transparent-p t)
      (rule-traits 'share-v)
      (make-rule-traits :axis :vertical :transparent-p t)
      (rule-traits 'master-stack)
      (make-rule-traits :transparent-p t :move-edge 'master-stack-move-edge
                        :step 'master-stack-step :beside 'master-stack-beside
                        :entry 'master-stack-entry :mirror 'master-stack-mirror
                        :refit 'master-stack-refit
                        :run-edge 'master-stack-run-edge)
      (rule-traits 'overlay)
      (make-rule-traits :stacked-p t)
      (rule-traits 'tabbed)
      (make-rule-traits :stacked-p t :reserve 'tab-reserve)
      (rule-traits 'accordion)
      (make-rule-traits :axis :vertical
                        :step 'accordion-step
                        :move-edge 'accordion-move-edge
                        :style-params 'accordion-params
                        :child-insets 'accordion-child-insets)
      (rule-traits 'run-h)
      (make-rule-traits :axis :horizontal :root-only-p t
                        :move-edge 'run-move-edge :run-edge 'outer-item))
