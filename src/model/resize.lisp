(in-package #:orrery.model)

;;;; Resize: moving one edge of a window's tile. tree-move-edge climbs from the
;;;; container holding the window to the nearest ancestor whose rule's
;;;; :move-edge handler has that edge (nil: not mine); the handlers trade
;;;; weight or move a divider. See design § Resize: the climb.

(defvar *minimum-share* 1/20
  "The smallest share of its container's extent that an edge move may leave a
side. A side already at or below it may grow, never shrink.")

;;; Trading weight

(defun clamp-transfer (grower giver delta)
  "The part of DELTA, a share of the extent, that moving an edge may apply
between two sides whose shares are GROWER and GIVER. A positive DELTA takes
from the giver, a negative one from the grower; neither goes below
*MINIMUM-SHARE*, and a side already at or below it gives nothing."
  (flet ((spare (share) (max 0 (- share *minimum-share*))))
    (cond ((plusp delta) (min delta (spare giver)))
          ((minusp delta) (- (min (- delta) (spare grower))))
          (t 0))))

(defun child-plus-weight (child amount)
  "CHILD with AMOUNT added to its weight."
  (child-with child :weight (+ (child-weight child) amount)))

(defun transfer (children grower giver amount plus)
  "CHILDREN with AMOUNT moved from GIVER to GROWER, both members of CHILDREN, by
PLUS, a function of a child and an amount. GIVER nil takes it from nobody. Every
other child is the same object, and CHILDREN itself when AMOUNT is zero."
  (if (zerop amount)
      children
      (mapcar (lambda (child)
                (cond ((eq child grower) (funcall plus child amount))
                      ((eq child giver) (funcall plus child (- amount)))
                      (t child)))
              children)))

(defun trade-weight (children grower giver delta &optional (sharers children))
  "CHILDREN with weight moved from GIVER to GROWER, both among SHARERS, the
members of CHILDREN whose weights divide the space, so that GROWER's share of
SHARERS grows by what CLAMP-TRANSFER allows of DELTA. Their sum is kept and
every other child is the same object. CHILDREN itself when nothing moves."
  (let ((total (reduce #'+ sharers :key #'child-weight)))
    (transfer children grower giver
              (* total (clamp-transfer (/ (child-weight grower) total)
                                       (/ (child-weight giver) total)
                                       delta))
              #'child-plus-weight)))

(defun weight-sharers-of (rule children)
  "The members of CHILDREN, laid out by RULE, whose weights divide the space:
the open ones where RULE places minimised children itself, else all."
  (if (rule-collapses-p rule) (remove-if #'minimised-p children) children))

(defun trade-edge (rule children child axis edge delta)
  "CHILDREN, which RULE lays out along AXIS, with CHILD's EDGE moved by DELTA:
weight traded with the nearest open sibling on that side. Nil when the edge has
none: it lies across AXIS, no child beyond it is open, or AXIS is nil. CHILDREN
itself for a minimised CHILD, whose edges along AXIS do not move. Minimised
children count in the shares only where RULE gives them space by weight."
  (let* ((open (remove-if #'minimised-p children))
         (direction (axis-step axis edge))
         (giver (and direction (neighbour open child direction))))
    (cond ((and direction (minimised-p child)) children)
          (giver (trade-weight children child giver delta
                               (weight-sharers-of rule children))))))

;;; Handlers

(defun default-move-edge (container child edge delta)
  "The edge-move handler of a rule without its own: trade weight along the
rule's axis, as the design's axis table says. Nil when CHILD has no such
edge in CONTAINER; CONTAINER itself when the edge cannot move."
  (let* ((rule (container-rule container))
         (traded (trade-edge rule (container-children container) child
                             (rule-axis rule) edge delta)))
    (and traded (replace-children container traded))))

(defun move-divider (container factor delta)
  "CONTAINER with its dividers moved by DELTA of the width, applied FACTOR
times: the master's share grows by FACTOR · DELTA, FACTOR being the number of
side columns that hold a window when the master grows and its negation when a
side column does. The master and each side column keep *MINIMUM-SHARE*, and a
side already under it may grow but never shrink. CONTAINER itself when the
dividers do not move."
  (let* ((ratio (master-ratio (rule-params container)))
         (moved (min (max ratio (- 1 (* (abs factor) *minimum-share*)))
                     (max (min ratio *minimum-share*)
                          (+ ratio (* factor delta))))))
    (if (= moved ratio)
        container
        (container-with-param container :ratio moved))))

(defun move-stack-edge (container child edge delta)
  "CONTAINER with the top or bottom EDGE of CHILD, a window of one of the side
columns, moved by DELTA: weight traded within that column alone, among the
windows stacked above and below CHILD. Nil when CHILD is in no side column, or
has no neighbour along that edge in its own column."
  (multiple-value-bind (left master right)
      (master-stack-columns (container-children container) (rule-params container))
    (flet ((rebuild (left right)
             (replace-children
              container
              (with-master master (append left right)
                           (position master (container-children container)))))
           (trade (column)
             (and (member child column)
                  (trade-edge (container-rule container) column child
                              :vertical edge delta))))
      (let ((traded (trade left)))
        (if traded
            (rebuild traded right)
            (let ((traded (trade right)))
              (and traded (rebuild left traded))))))))

(defun master-stack-move-edge (container child edge delta)
  "The edge-move handler of master-stack, over its columns: an edge of a window
that faces a column holding a window moves the divider there, and both
dividers when two columns hold windows; a column window's :top and :bottom
trade with the window above or below it in its own column. Nil for an empty
container, a lone master, an edge towards an empty column, and a column
window's outer edge; CONTAINER itself for a minimised CHILD."
  (multiple-value-bind (left master right)
      (master-stack-columns (container-children container) (rule-params container))
    (let ((sides (count-if #'identity (list left right))))
      (flet ((column-edge (facing)
               ;; a column window: its edge facing the master moves the
               ;; dividers; :top and :bottom trade in its column; else nil
               (if (eq edge facing)
                   (move-divider container (- sides) delta)
                   (move-stack-edge container child edge delta))))
        (cond ((minimised-p child) container)
              ((eq child master)
               (and (case edge (:left left) (:right right))
                    (move-divider container sides delta)))
              ((member child left) (column-edge :right))
              ((member child right) (column-edge :left)))))))

(defun clamp-widening (width giver delta)
  "The part of DELTA, a fraction of the viewport, that a column shown WIDTH wide
may gain, or lose when negative, where one shown GIVER wide loses or gains the
same, or none does for nil: what CLAMP-TRANSFER allows, and no more than takes
the one that gains to +WIDEST-COLUMN+."
  (if (plusp delta)
      (min (if giver (clamp-transfer width giver delta) delta)
           (- +widest-column+ width))
      (max (clamp-transfer width (or giver 0) delta)
           (if giver (- giver +widest-column+) delta))))

(defun run-move-edge (container child edge delta)
  "The edge-move handler of run-h, DELTA being a fraction of the viewport: the
:right edge of a column changes its width alone, and the :left edge trades width
with the nearest open column before it. Widths are the ones shown (EFFECTIVE-RUN-WIDTH), and
only a column that changes stores its own. Nil at :top and :bottom; CONTAINER
itself at the first open column's :left, for a minimised CHILD, and when nothing
can move."
  (let* ((children (container-children container))
         (before (neighbour (remove-if #'minimised-p children) child :previous)))
    (flet ((shown (child) (effective-run-width child (rule-params container))))
      (flet ((resized (giver)
               (replace-children
                container
                (transfer children child giver
                          (clamp-widening (shown child) (and giver (shown giver))
                                          delta)
                          (lambda (column amount)
                            (child-with column :width (+ (shown column) amount)))))))
        (case edge
          (:right (if (minimised-p child) container (resized nil)))
          (:left (if before (resized before) container)))))))

;;; What an edge's fraction is of

(defun weight-sharers (container child edge)
  "The children of CONTAINER, minimised ones included, whose weights say where
EDGE of CHILD lies, or nil when no weight does: the edge moves a ratio or a
width, lies across the rule's axis, or is another handler's than these."
  (let ((rule (container-rule container))
        (children (container-children container)))
    (case (rule-handler rule :move-edge)
      (default-move-edge (and (axis-step (rule-axis rule) edge) children))
      (master-stack-move-edge
       (and (axis-step :vertical edge)
            (multiple-value-bind (left master right)
                (master-stack-columns children (rule-params container))
              (declare (ignore master))
              (find child (list left right) :test #'member)))))))

;;; Presets: a share of the container

(defun shares-by-weight-p (rule)
  "True when RULE divides its axis among its children by weight, as share-h and
share-v do: an edge trades weight (DEFAULT-MOVE-EDGE)."
  (and (rule-axis rule)
       (not (rule-weightless-p rule))
       (eq 'default-move-edge (rule-handler rule :move-edge))))

(defun share-presets-p (shares)
  "True when SHARES can be share presets (PRESET-LIST-P), each below 1."
  (preset-list-p shares (lambda (share) (< share 1))))

(defun weight-for-share (share others)
  "The weight that takes SHARE of a space whose other sharers weigh OTHERS."
  (/ (* share others) (- 1 share)))

(defun tree-cycle-share (tree item presets)
  "Step ITEM's share of its container in TREE to the next of PRESETS. Returns
\(values tree status): the new tree and :changed; or TREE itself, with
:invalid-presets or :unchanged.

The share is ITEM's weight over that of the siblings that divide the space with
it (WEIGHT-SHARERS-OF), the step goes in PRESETS' order, from the last to the
first and to the first from a share not listed, and only ITEM's weight changes.
PRESETS must be distinct rationals above 0 and below 1, else they are invalid.
:unchanged means that ITEM is not in TREE, is the root or minimised, has no
sibling to share with, its container does not share by weight
\(SHARES-BY-WEIGHT-P), PRESETS is nil, or ITEM has that share already."
  (let* ((container (second (lineage tree item)))
         (rule (and container (container-rule container)))
         (child (and container (find-child (container-children container) item)))
         (sharers (and child (shares-by-weight-p rule)
                       (weight-sharers-of rule (container-children container))))
         (others (reduce #'+ (remove child sharers) :key #'child-weight)))
    (cond ((not (and (member child sharers) (plusp others)))
           (values tree :unchanged))
          ((not (share-presets-p presets)) (values tree :invalid-presets))
          ((null presets) (values tree :unchanged))
          (t (let* ((weight (child-weight child))
                    (share (/ weight (+ weight others)))
                    (new (weight-for-share
                          ;; CYCLE-AFTER compares with EQ: hand it the list's own number
                          (cycle-after presets (find share presets))
                          others)))
               (if (= new weight)
                   (values tree :unchanged)
                   (values (tree-set-weight tree item new) :changed)))))))

;;; The edit

(defun climb-move-edge (lineage edge delta)
  "The root of LINEAGE, (X G . above), with EDGE of X moved by DELTA in the
nearest container that has it: G's handler answers nil to pass the edge up, a
container to settle it, the container itself (eq) meaning it cannot move.
Nil when no container has the edge, or the one that has it cannot move it."
  (multiple-value-bind (answer tail)
      (climb-answer lineage :move-edge edge delta)
    (and answer
         (not (eq answer (second tail)))
         (normalise (replant (rest tail) answer)))))

(defun tree-move-edge (tree item edge delta)
  "TREE with EDGE (:left, :right, :top or :bottom) of ITEM's tile moved by
DELTA, a fraction of the container's extent, which for a strip is the viewport,
not the length of its columns: positive grows the item. The
nearest ancestor whose rule has that edge moves it, by its edge-move handler;
the child that grows is the subtree holding ITEM. Unchanged when ITEM is
absent, no ancestor has the edge, or the move does nothing; a type error when
ITEM is nil or :root."
  (check-type item tree-window)
  (or (climb-move-edge (lineage tree item) edge (rational delta))
      tree))

(defun run-edge-item (tree run edge)
  "The item of TREE whose EDGE is that of RUN, siblings, when their container's
rule says it is not the run's as one child's (the run-edge trait), else nil. A
bar's own edges do not move, so the open items of RUN say whose edge it is."
  (let* ((container (second (lineage tree (first run))))
         (run-edge (and (rest run)
                        (rule-traits-run-edge
                         (rule-traits (container-rule container)))))
         (open (and run-edge
                    (remove-if (lambda (item) (minimised-p (tree-child tree item)))
                               run))))
    (and open (funcall run-edge container open edge))))

(defun run-sharers (tree gathered)
  "The children of GATHERED, a container of TREE that holds a run (TREE-GATHER), whose
weights divide the space where the run lies (WEIGHT-SHARERS-OF); all when none does."
  (let ((children (container-children gathered)))
    (or (weight-sharers-of (container-rule (second (lineage tree gathered))) children)
        children)))

(defun move-gathered-edge (tree gathered edge delta)
  "TREE-MOVE-EDGE for GATHERED, a container of TREE that holds a run, at the weight of
its RUN-SHARERS alone, so that DELTA is a fraction of the space the run divides."
  (let* ((weight (reduce #'+ (run-sharers tree gathered) :key #'child-weight))
         (weighed (tree-set-weight tree gathered weight))
         (moved (tree-move-edge weighed gathered edge delta)))
    (if (eq moved weighed) tree moved)))

(defun resize-selection (selection tree focus history edge delta)
  "Move EDGE of the run SELECTION covers in TREE, given FOCUS and HISTORY, by
DELTA, a fraction of its container's extent, as TREE-MOVE-EDGE moves one item's:
the run grows or shrinks as one tile, and those of its items that take space by
weight, minimised ones only where the rule says so (RUN-SHARERS), share the change in
proportion to their weights (TREE-UNWRAP-SPREAD). Where the run is not one tile,
the item its edge belongs to moves it (RUN-EDGE-ITEM). Returns (values new-tree
new-selection stop), as EDIT-RUN does: STOP is :no-edge-moved when TREE is
unchanged, and NIL otherwise."
  (multiple-value-bind (anchor run) (resolved-run selection tree focus history)
    (let ((edge-item (run-edge-item tree run edge)))
      (multiple-value-bind (new-tree new-selection)
          (if edge-item
              (let ((new-tree (tree-move-edge tree edge-item edge delta)))
                (values new-tree
                        (if (eq new-tree tree)
                            selection
                            (kept-run-selection anchor run tree new-tree focus
                                                history))))
              (edit-run selection tree focus history
                        (lambda (start item)
                          (values (if (lineage tree item) ; a unit, not gathered
                                      (tree-move-edge start item edge delta)
                                      (move-gathered-edge start item edge delta))
                                  nil))
                        (lambda (edited gathered from)
                          (tree-unwrap-spread edited gathered from
                                              (run-sharers edited gathered)))))
        (values new-tree new-selection
                (and (eq new-tree tree) :no-edge-moved))))))
