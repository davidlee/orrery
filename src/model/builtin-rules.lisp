(in-package #:orrery.model)

;;;; The built-in rules and their traits. A rule is a pure function
;;;; (children params rect active) -> one placement per child, in exact
;;;; rationals. Their handlers (resize.lisp, direction.lisp) are named here
;;;; only as symbols. See design § Rules → Built-in rules.

;;; bars in place of minimised children

(defun bar-params (style)
  "What a rule that places bars beside tiles derives from STYLE: its bar height,
and the room around a bar, what the leaf step takes from a tile along an axis."
  (multiple-value-bind (top right bottom left) (leaf-insets style)
    (declare (ignore right left))
    (list :bar-height (style-bar-height style) :bar-room (+ top bottom))))

(defun bar-extent (params extent count)
  "The extent one minimised child takes of EXTENT shared by COUNT children:
the bar and the room around it, at most an equal share; 0 without a bar. The
room is negative where boxes share a border, and a thinner bar then takes 0."
  (let ((height (getf params :bar-height 0)))
    (if (plusp height)
        (max 0 (min (+ height (getf params :bar-room 0)) (/ extent count)))
        0)))

(defun placed-along (axis rect children extents &optional (folded axis))
  "A placement for each of CHILDREN, one after the other along AXIS from RECT's
start, its own of EXTENTS long and as wide across as RECT: a minimised child's
is a strip folded along the axis FOLDED."
  (loop with offset = 0
        for child in children
        for extent in extents
        collect (placement (rect-slice rect axis offset extent)
                           t (and (minimised-p child) (folded-along folded)))
        do (incf offset extent)))

;;; share-h, share-v

(defun extents-beside-bars (items bar-p weight params extent)
  "How much of EXTENT each of ITEMS takes: one that BAR-P is true of its
BAR-EXTENT under PARAMS, the others the rest in proportion to their WEIGHT, a
function of an item."
  (let* ((open (remove-if bar-p items))
         (bars (- (length items) (length open)))
         (bar (if (plusp bars) (bar-extent params extent (length items)) 0))
         (shares (split-weighted 0 (- extent (* bars bar)) (mapcar weight open))))
    (loop for item in items
          collect (if (funcall bar-p item) bar (cdr (pop shares))))))

(defun shared-extents (children params extent)
  "How much of EXTENT each of CHILDREN takes: a minimised one its BAR-EXTENT
under PARAMS, the others the rest by weight."
  (extents-beside-bars children #'minimised-p #'child-weight params extent))

(defun share (axis children params rect)
  "Placements for CHILDREN side by side (AXIS :horizontal) or top to bottom
\(:vertical) in RECT, sized by SHARED-EXTENTS under PARAMS."
  (placed-along axis rect children
                (shared-extents children params (rect-extent rect axis))))

(defun share-h (children params rect active)
  "Place CHILDREN side by side, widths by weight; a minimised one is a narrow
column."
  (declare (ignore active))
  (share (rule-axis 'share-h) children params rect))

(defun share-v (children params rect active)
  "Place CHILDREN top to bottom, heights by weight; a minimised one is a bar's
row."
  (declare (ignore active))
  (share (rule-axis 'share-v) children params rect))

;;; master-stack

(defun master-ratio (params)
  "The master's share of the width, :ratio in PARAMS."
  (getf params :ratio))

(defun left-count (left-max n)
  "How many of N stack children sit left of the master under LEFT-MAX: N for
:all; 1 for :auto once N is above 2, so that the master is centred;
min(LEFT-MAX, N − 1), not below 0, for a non-negative integer; 0 for anything
else."
  (cond ((eq left-max :all) n)
        ((eq left-max :auto) (if (> n 2) 1 0))
        ((typep left-max '(integer 0)) (min left-max (max 0 (1- n))))
        (t 0)))

;; LEFT-MAX-ADJUSTED lives here, not in tree.lisp, because tree.lisp compiles
;; first in the system and LEFT-COUNT is defined below it (POL-001 allows no
;; forward reference).

(defun left-max-showing (left n)
  "The :left-max change (CONTAINER-WITH-CHANGE) that shows LEFT of N stack children
left of a master-stack's master: :default when the rule's default shows that many,
so that the container follows it again; :all when that is all of them, so the master
stays on the right as the stack grows; else LEFT."
  (cond ((= left (left-count (getf (rule-defaults 'master-stack) :left-max) n))
         :default)
        ((= left n) :all)
        (t left)))

(defun with-left-count (container left)
  "CONTAINER, a master-stack, showing LEFT of its stack children left of the
master (LEFT-MAX-SHOWING). CONTAINER itself when it already shows that many."
  (let ((n (length (rest (container-children container)))))
    (if (= left (left-count (getf (rule-params container) :left-max) n))
        container
        (container-with-change container :left-max (left-max-showing left n)))))

(defun left-max-adjusted (container delta)
  "CONTAINER, a master-stack, with its visible left count moved by DELTA and
clamped to the stack (WITH-LEFT-COUNT). CONTAINER itself when nothing changes or
it has no stack."
  (let* ((n (length (rest (container-children container))))
         (visible (left-count (getf (rule-params container) :left-max) n)))
    (with-left-count container (min n (max 0 (+ visible delta))))))

(defun master-columns (children params)
  "The columns CHILDREN of a master-stack are dealt to under its PARAMS entry, as
\(values left master right): the first open child, nil when none is, and around it
two lists of the others, in order. What :left-max means is read from these; what
is shown, from MASTER-STACK-COLUMNS."
  (let* ((master (find-if-not #'minimised-p children))
         (stack (remove master children))
         (count (left-count (getf params :left-max) (length stack))))
    (values (subseq stack 0 count) master (nthcdr count stack))))

(defun master-stack-columns (children params)
  "The columns a master-stack with CHILDREN and its PARAMS entry shows, as
MASTER-COLUMNS answers those it deals: a side column is laid out only while it
holds an open child, and the other then holds every child but the master, in
order. With neither, both lists are nil: all of CHILDREN share one column."
  (multiple-value-bind (left master right) (master-columns children params)
    (flet ((open-p (column) (notevery #'minimised-p column)))
      (cond ((and (open-p left) (open-p right)) (values left master right))
            ((open-p left) (values (append left right) master '()))
            ((open-p right) (values '() master (append left right)))
            (t (values '() master '()))))))

(defun master-among-p (container items)
  "True when the master of CONTAINER, a master-stack, is one of ITEMS: the
weightless-p handler of master-stack, which ignores its master's weight alone."
  (let ((master (nth-value 1 (master-columns (container-children container)
                                             (rule-params container)))))
    (and master (member (child-item master) items :test #'eq) t)))

(defun master-stack-run-rule (container run)
  "The run-rule handler of master-stack: a run with the master in it is one too, and
one of the stack alone is a column."
  (if (master-among-p container run) 'master-stack 'share-v))

(defun with-master (master others index)
  "OTHERS with MASTER inserted at INDEX, or before their first open child when
that comes sooner, so that MASTER is still the first open child."
  (insert-nth others master
              (min index (or (position-if-not #'minimised-p others) index))))

(defun holding-any (children leaves)
  "Those of CHILDREN that hold one of LEAVES, windows and embeds."
  (remove-if-not (lambda (child) (intersection (item-leaves (child-item child)) leaves))
                 children))

(defun kept-left-count (from stack)
  "How many of STACK, the stack children of a master-stack, reach to the last open one
that holds a leaf FROM, the master-stack before, deals to its left column, or to its
master when it has a left column: what is spread out of the master stays beside it. The
bars next to it that FROM deals there count too, but none beyond a child it does not."
  (multiple-value-bind (left master)
      (master-columns (container-children from) (rule-params from))
    (let ((kept (holding-any stack (mapcan (lambda (child)
                                             (copy-list (item-leaves (child-item child))))
                                           (if (and left master) (cons master left) left)))))
      (flet ((kept-p (child) (member child kept)))
        (let ((last-open (position-if (lambda (child)
                                        (and (kept-p child) (not (minimised-p child))))
                                      stack :from-end t)))
          (or (position-if-not #'kept-p stack :start (if last-open (1+ last-open) 0))
              (length stack)))))))

(defun entry-left-count (from left)
  "How many stack children sit left of a newcomer that is now the master of FROM, so
that every other open window stays in the column FROM shows it in; nil, any number,
when FROM shows no side column. LEFT is what :left-max deals to the left now. The old
master goes left when FROM shows a left column, or :left-max puts it alone there."
  (let ((children (container-children from))
        (params (rule-params from)))
    (multiple-value-bind (shown-left old-master shown-right)
        (master-stack-columns children params)
      (cond (shown-left (1+ (length (master-columns children params))))
            (shown-right (if (and left (eq old-master (first left))) 1 0))))))

(defun exit-left-count (container from side stack)
  "How many of STACK, the stack children of CONTAINER, sit left of its master now that
an item has left the master's container in FROM, the master-stack before, towards
SIDE, so that every other open window stays in the column FROM shows it in. The item
is the master when nothing open stays behind."
  (multiple-value-bind (left old-master)
      (master-stack-columns (container-children from) (rule-params from))
    ;; the rest of the old master, unless nothing is left of it, then the item
    (destructuring-bind (rest &optional gone)
        (holding-any (container-children container)
                     (item-leaves (child-item old-master)))
      (let ((shown (length left)))
        (cond ((or (null gone) (minimised-p rest))
               (if (plusp shown) (+ shown (if gone 1 0)) 0))
              ((eq side :right) shown)
              ;; GONE tops the left column, below the bars from before the master
              (t (1+ (max shown (position gone stack)))))))))

(defun master-stack-refit (container from &key exit &allow-other-keys)
  "CONTAINER, a master-stack, with a :left-max that keeps the leaves of FROM, the one
it was, in the columns they were in, after one of these edits: children gathered into
one, or spread out of one (KEPT-LEFT-COUNT; a child gathered from both columns goes
left); an item entered (ENTRY-LEFT-COUNT); an item that left a child placed beside it,
towards EXIT, which is :left or :right when it left the master (EXIT-LEFT-COUNT).
CONTAINER itself when nothing in it is open: it shows no columns."
  (multiple-value-bind (left master right)
      (master-columns (container-children container) (rule-params container))
    (let* ((stack (append left right))
           (count (cond ((null master) nil)
                        ((null (holding-any (list master) (tree-leaves from)))
                         (entry-left-count from left))
                        ((member exit '(:left :right))
                         (exit-left-count container from exit stack))
                        (t (kept-left-count from stack)))))
      (if count (with-left-count container count) container))))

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
      (master-stack-columns (container-children container) (rule-params container))
    (let ((items (loop for column in (list left (list master) right)
                       for item = (find-if (lambda (item) (member item run))
                                           (mapcar #'child-item column))
                       when item collect item)))
      (when (rest items)
        (outer-item container items edge)))))

(defun master-stack (children params rect active)
  "Place CHILDREN in the columns MASTER-STACK-COLUMNS reads. Those laid out share
the width, from one split in screen order: the master at :ratio and each side
column (1 - :ratio) / 2, so only :all puts the master on the right. A side column
shares its height as share-v does, a minimised child taking a bar's row; with no
side column all of CHILDREN share RECT so, and a lone master fills it. The
master's own weight is ignored. One placement per child, in child order."
  (declare (ignore active))
  (multiple-value-bind (left master right) (master-stack-columns children params)
    (if (or left right)
        (let* ((ratio (master-ratio params))
               (side (/ (- 1 ratio) (count-if #'identity (list left right))))
               (placed (loop for column in (list left (list master) right)
                             for (x . width)
                               in (split-weighted (rect-x rect) (rect-width rect)
                                                  (list (if left side 0) ratio
                                                        (if right side 0)))
                             nconc (mapcar #'cons column
                                           (share :vertical column params
                                                  (rect x (rect-y rect) width
                                                        (rect-height rect)))))))
          (loop for child in children collect (cdr (assoc child placed))))
        (share :vertical children params rect))))

;;; grid

(defun grid-rows (children params)
  "CHILDREN, those of a grid, in its rows. Each holds :columns in PARAMS, or the
square root of their count, rounded up, unless that is a positive integer; the
last holds what is left. Minimised ones count, so minimising moves no window to
another row."
  (loop with given = (getf params :columns)
        with columns = (if (typep given '(integer 1))
                           given
                           (ceiling (sqrt (length children))))
        for rest on children by (lambda (rest) (nthcdr columns rest))
        collect (subseq rest 0 (min columns (length rest)))))

(defun grid (children params rect active)
  "Place CHILDREN in equal cells, row by row (GRID-ROWS), a short last row
stretched to RECT's width; weights are ignored. A minimised child is a narrow
column in its row, and a row with none open is a bar high, its bars side by side."
  (declare (ignore active))
  (flet ((bars-p (row) (every #'minimised-p row))
         (even-extents (items bar-p extent)
           (extents-beside-bars items bar-p (constantly 1) params extent)))
    (loop with rows = (grid-rows children params)
          with offset = 0
          for row in rows
          for height in (even-extents rows #'bars-p (rect-height rect))
          for band = (rect-slice rect :vertical offset height)
          for folded = (bars-p row)
          nconc (placed-along :horizontal band row
                              (even-extents row
                                            (if folded (constantly nil) #'minimised-p)
                                            (rect-width rect))
                              (if folded :vertical :horizontal))
          do (incf offset height))))

;;; run-h

(defun run-width (params)
  "The width of a run's column without a width of its own, as a fraction of the
viewport, :width in PARAMS."
  (getf params :width))

(defun run-margin (params)
  "How far inside the viewport's edge, in pixels, the camera lands a run's
tile it moves, :margin in PARAMS. Read by the camera step, not by the rule."
  (getf params :margin))

(defun run-centre (params)
  "When the camera centres a run's focused column, :centre in PARAMS: :never,
:always, or :on-overflow, when it and the column the focus came from cannot
share the viewport. :never when unset or anything else. Read by the camera
step, not by the rule."
  (let ((centre (getf params :centre :never)))
    (if (member centre '(:always :on-overflow)) centre :never)))

(defun run-centre-fitting (params)
  "True when the camera centres a run that fits its viewport rather than showing
it from its left edge, :centre-fitting in PARAMS; nil when unset. Read by the
camera step, not by the rule."
  (getf params :centre-fitting))

(defun run-params (style)
  "What a run derives from STYLE: BAR-PARAMS, and the camera's :centre and
:centre-fitting. A root's own params win over these key by key."
  (list* :centre (style-strip-centre style)
         :centre-fitting (style-strip-centre-fitting style)
         (bar-params style)))

(defun run-duration (params)
  "How long a run's strip slides when its camera moves, or an accordion folds, in
milliseconds: :duration in PARAMS. 0 turns the motion off."
  (getf params :duration))

(defparameter *easings* '(:linear :cubic-out :cubic-in-out :expo-in-out)
  "The easings a motion may take: those EASING-REMAINING knows.")

(defun run-easing (params)
  "How a run's strip slows down as it slides, or an accordion folds: :easing in
PARAMS, one of *EASINGS*."
  (getf params :easing))

(defun invalid-motion-params (params)
  "The settings of PARAMS a slide or a fold cannot use, as a plist of :duration and
:easing; nil when both are valid. A duration is a real number, 0 or more."
  (let ((duration (run-duration params))
        (easing (run-easing params)))
    (append (unless (typep duration '(real 0)) (list :duration duration))
            (unless (member easing *easings*) (list :easing easing)))))

(defun run-column-rule (params)
  "The cross-rule handler of run-h: the :column-rule of PARAMS; share-v for nil,
and in place of a root-only rule, which no column can have."
  (let ((rule (or (getf params :column-rule) 'share-v)))
    (if (rule-root-only-p rule) 'share-v rule)))

(defconstant +widest-column+ 2
  "The width, as a fraction of the viewport, that no column of a run is shown
beyond.")

(defun effective-run-width (child params)
  "The width of CHILD's column in a run under PARAMS, as a fraction of the
viewport, at most +WIDEST-COLUMN+: CHILD's own width, else RUN-WIDTH."
  (min +widest-column+ (or (child-width child) (run-width params))))

(defun column-extents (children params span)
  "How wide each of CHILDREN's columns is in a run under PARAMS, shown in a
viewport SPAN wide: a minimised one its BAR-EXTENT of SPAN, any other its
EFFECTIVE-RUN-WIDTH of it."
  (loop for child in children
        collect (if (minimised-p child)
                    (bar-extent params span (length children))
                    (* span (effective-run-width child params)))))

(defun run-extent (children params rect)
  "The canvas rect CHILDREN, the columns of a run called with PARAMS, take in
RECT: from RECT's left edge, RECT's full height, as wide as their COLUMN-EXTENTS
together."
  (rect (rect-x rect) (rect-y rect)
        (reduce #'+ (column-extents children params (rect-width rect)))
        (rect-height rect)))

(defun run-columns (children params rect)
  "The canvas rect of each of CHILDREN's columns, a run called with PARAMS in
RECT, as RUN-H places them."
  (mapcar #'placement-rect (run-h children params rect nil)))

(defun run-h (children params rect active)
  "Place CHILDREN left to right from RECT's left edge, each its COLUMN-EXTENTS
wide and RECT's full height; weights are ignored. The strip may run past RECT's
right edge; the camera (SHOW-CAMERA) shows the part around the focus. Allowed
only at a cell's root (root-only-p). New windows join its end when the context's
new-window policy is :last."
  (declare (ignore active))
  (placed-along (rule-axis 'run-h) rect children
                (column-extents children params (rect-width rect))))

(defun column-width-presets-p (widths)
  "True when WIDTHS can be a run's presets (PRESET-LIST-P), none above
+WIDEST-COLUMN+."
  (preset-list-p widths (lambda (width) (<= width +widest-column+))))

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
\(values reserve content). The bar is :bar-height in PARAMS high (BAR-PARAMS
derives it from STYLE), at most as high as RECT's inset box, and lies at the top
of that box. The content spans RECT's full width below the bar, so a child's own
leaf step insets it once. NIL when the bar is 0 high, or RECT or its inset box has no
area."
  (let ((box (drawn-box rect style))
        (height (getf params :bar-height)))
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

(defun fold-placement (rect strip)
  "An accordion child's placement in RECT, whose strips are STRIP high: open, a
title STRIP high over its client, when RECT is taller than a strip, else a
folded strip. Both a concertina at rest and one in mid-fold place by this."
  (placement rect t (if (> (rect-height rect) strip)
                        (title-request strip)
                        (folded-along (rule-axis 'accordion)))))

(defun concertina (children index strip rect)
  "CHILDREN in RECT around the open child at INDEX, or from the top with no open
child and INDEX nil: STRIP-high folded tiles above and below it, the open child
between them carrying a title STRIP high over the rest. The siblings before the
open child hang from RECT's top edge and those after it from its bottom, so
neither end drifts."
  (let* ((count (length children))
         (index (or index count))
         (x (rect-x rect))
         (top (rect-y rect))
         (across (rect-width rect))
         (bottom (+ top (rect-height rect)))
         (open (accordion-open-height rect count strip)))
    (loop for child in children
          for i from 0
          collect (cond ((= i index)
                         (fold-placement (rect x (+ top (* i strip)) across open)
                                         strip))
                        ((< i index)
                         (fold-placement (rect x (+ top (* i strip)) across strip)
                                         strip))
                        (t (fold-placement (rect x (- bottom (* (- count i) strip))
                                                 across strip)
                                           strip))))))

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
  "Placements when no strip would paint: the open child, at INDEX if there is
one, takes RECT and the others are hidden, each still placed so the tree-order
focus commands reach it."
  (loop for child in children
        for i from 0
        collect (placement rect (eql i index))))

(defun accordion (children params rect active)
  "Place CHILDREN in RECT as a concertina around ACTIVE: a STRIP-high folded
strip for each child it folds, above ACTIVE before it and below after, and a
title of the same height on ACTIVE, which takes the rest. RECT is the one box
they share (see ACCORDION-CHILD-INSETS). PARAMS supplies
:strip-height and :open-min, from the style unless the container says
otherwise. An explicit :strip-height of zero, or none, shares RECT equally
and asks for no bars; a height with no room for a strip, or that leaves ACTIVE less
than OPEN-MIN, gives the whole of RECT to ACTIVE and no bars; a single child takes
RECT and a title when it fits. A minimised child is never the open one: without
ACTIVE the first other child is, and with every child minimised all are strips,
from the top. The container is kept at one child, so the rule
and its identity survive a second child's arrival."
  (when children
    (let* ((request (getf params :strip-height 0))
           (positive (plusp request))
           ;; one common snapped tile keeps every band whole and both outer
           ;; seams shared with the enclosing layout
           (tile (if positive (round-rect rect) rect))
           (count (length children))
           (index (or (position active children :test #'eq)
                      (position-if-not #'minimised-p children)))
           ;; with no open child, none needs room kept for it
           (params (if index params (list* :open-min 0 params)))
           (strip (and positive (accordion-strip params tile count))))
      (cond ((not positive) (share-v children params rect active))
            ((and index (<= count 1)) (list (accordion-single params tile)))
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
      (make-rule-traits :axis :horizontal :transparent-p t :collapses t
                        :style-params 'bar-params)
      (rule-traits 'share-v)
      (make-rule-traits :axis :vertical :transparent-p t :collapses t
                        :style-params 'bar-params)
      (rule-traits 'master-stack)
      (make-rule-traits :transparent-p t :weightless-p 'master-among-p
                        :collapses t
                        :style-params 'bar-params
                        :move-edge 'master-stack-move-edge
                        :step 'master-stack-step :beside 'master-stack-beside
                        :entry 'master-stack-entry :mirror 'master-stack-mirror
                        :refit 'master-stack-refit
                        :run-edge 'master-stack-run-edge
                        :run-rule 'master-stack-run-rule)
      (rule-traits 'grid)
      (make-rule-traits :transparent-p t :weightless-p t :collapses t
                        :style-params 'bar-params
                        :step 'grid-step :beside 'grid-beside)
      (rule-traits 'overlay)
      (make-rule-traits :stacked-p t :weightless-p t :collapses t
                        :step 'no-step)
      (rule-traits 'tabbed)
      (make-rule-traits :stacked-p t :weightless-p t :collapses t
                        :style-params 'bar-params :reserve 'tab-reserve
                        :step 'tabbed-step :entry 'tabbed-entry)
      (rule-traits 'accordion)
      (make-rule-traits :axis :vertical :weightless-p t :collapses t
                        :move-edge 'accordion-move-edge
                        :style-params 'accordion-params
                        :child-insets 'accordion-child-insets)
      (rule-traits 'run-h)
      (make-rule-traits :axis :horizontal :root-only-p t :weightless-p t
                        :collapses t
                        :style-params 'run-params
                        :cross-rule 'run-column-rule
                        :move-edge 'run-move-edge :run-edge 'outer-item))
