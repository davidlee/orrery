(in-package #:orrery.model)

;;;; Direction: the default and per-rule direction handlers, entry-predecessor,
;;;; and the two edits that take a window towards a side, tree-move and tree-join.
;;;; See design § Rules and direction, § Directional move.
;;;;
;;;; A handler answers for its own container only, with child structs (EQ): step
;;;; answers a container position, a (:replace CHILDREN KEY VALUE ...)
;;;; reordering the container's own children and storing those params, or nil
;;;; ("not in this container"); beside answers a container position or nil; entry
;;;; always a container position. Handlers take the move's inputs as &rest/&key:
;;;; :history is read by RECENT-OPEN-CHILD alone, and :entry-policy by
;;;; ENTRY-PREDECESSOR. No handler tests whether a sibling is a container: where
;;;; a step names one, tree-move passes it and tree-join asks what it is
;;;; (JOIN-SIBLING).

;;; Container positions toward a direction

(defun toward (direction child)
  "The container position next to CHILD towards DIRECTION: (:after CHILD) for
:next, (:before CHILD) for :previous, nil for nil."
  (ecase direction
    (:next (list :after child))
    (:previous (list :before child))
    ((nil) nil)))

(defun step-toward (children child direction)
  "The step of CHILD towards DIRECTION in CHILDREN: next to its neighbour on
the far side, or nil at an end or for a nil DIRECTION."
  (let ((sibling (and direction (neighbour children child direction))))
    (and sibling (toward direction sibling))))

(defun recent-open-child (children history)
  "The open child of CHILDREN holding the most recently focused window of
HISTORY (most recent first), else the first open one. Nil when none is open."
  (recent-child (remove-if #'minimised-p children) history))

(defun entry-predecessor (children &key history (entry-policy :last)
                          &allow-other-keys)
  "The open child of CHILDREN a newcomer lands after when it enters across an
axis. ENTRY-POLICY :last: the last one; :after-recent: the RECENT-OPEN-CHILD of
HISTORY. Nil when no child is open."
  (ecase entry-policy
    (:last (find-if-not #'minimised-p children :from-end t))
    (:after-recent (recent-open-child children history))))

;;; Default handlers

(defun default-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of a rule without its own: next to the neighbour towards
SIDE by SIDE-DIRECTION; nil across the axis or at an end."
  (declare (ignore inputs))
  (step-toward (container-children container) child
               (side-direction (container-rule container) side)))

(defun default-beside (container child side &rest inputs &key &allow-other-keys)
  "The beside handler of a rule without its own: before or after CHILD along
the rule's axis; nil across it, and on every side for a rule with no axis."
  (declare (ignore inputs))
  (toward (axis-step (rule-axis (container-rule container)) side) child))

(defun entry-along (side axis predecessor)
  "The entry position of a newcomer travelling SIDE into a container laid along
AXIS: along it the near end, :first travelling :next and :last travelling
:previous; across it, and for a nil AXIS, after its child PREDECESSOR, or :last for
nil, when none is open."
  (case (axis-step axis side)
    (:next :first)
    (:previous :last)
    (t (if predecessor (list :after predecessor) :last))))

(defun default-entry (container side &rest inputs &key history &allow-other-keys)
  "The entry handler of a rule without its own: ENTRY-ALONG the rule's axis, and
across it after the ENTRY-PREDECESSOR of INPUTS. A rule with no axis has no end to
land at: there it is after the RECENT-OPEN-CHILD."
  (let ((children (container-children container))
        (axis (rule-axis (container-rule container))))
    (entry-along side axis
                 (if axis
                     (apply #'entry-predecessor children inputs)
                     (recent-open-child children history)))))

;;; master-stack

(defun swap-with (child)
  "The step answer swapping the moving window with CHILD; nil for nil."
  (and child (list :swap child)))

(defun master-step (left right side history)
  "The master's step towards SIDE: a swap with the RECENT-OPEN-CHILD under
HISTORY of the column SIDE faces; nil for an empty column or a side along the
stack."
  (swap-with (recent-open-child (case side (:left left) (:right right)) history)))

(defun at-end (column child side)
  "COLUMN with CHILD at the end SIDE names: the first for :top, the last for
:bottom."
  (if (eq side :top) (cons child column) (append column (list child))))

(defun hop-answer (master index left right child side into-left)
  "The step answer (:replace CHILDREN :left-max N) of a hop: CHILD, a window of
one side column, moves to the same end of the other (the left one when
INTO-LEFT), and N shows the left column so made (LEFT-MAX-SHOWING). INDEX is the
place of MASTER among the children (WITH-MASTER)."
  (multiple-value-bind (new-left new-right)
      (if into-left
          (values (at-end left child side) (remove child right))
          (values (remove child left) (at-end right child side)))
    (list :replace
          (with-master master (append new-left new-right) index)
          :left-max (left-max-showing (length new-left)
                                      (+ (length left) (length right))))))

(defun bar-pass-answer (container child answer)
  "The step answer (:replace CHILDREN KEY VALUE ...) of CHILD, a window of a
side column CONTAINER, a master-stack, shows, that passes a bar there by ANSWER,
a position in that column. The master and the columns shown stay: where the
new order would deal an open window to the side that shows none, :left-max
shows none or all on the left (LEFT-MAX-SHOWING), so that all stay in the one
column; otherwise no param changes."
  (let ((params (rule-params container))
        (children (container-children container)))
    (multiple-value-bind (left master right) (master-stack-columns children params)
      (flet ((moved (column)
               (if (member child column) (move-child column child answer) column)))
        (let* ((left (moved left))
               (children (with-master master (append left (moved right))
                                      (position master children))))
          (list* :replace children
                 (unless (equal left (master-stack-columns children params))
                   (list :left-max (left-max-showing (length left)
                                                     (1- (length children)))))))))))

(defun column-step (container left right master child side)
  "The step of CHILD, a window of the side column LEFT or RIGHT that CONTAINER, a
master-stack, shows: towards the master it swaps with it, outwards it answers
nil, along its column it steps to the neighbour there, and at the column's end it
hops into the other column when that one is shown and its own keeps an open
window; nil otherwise."
  (let* ((in-left (member child left))
         (column (if in-left left right))
         (other (if in-left right left))
         (facing (if in-left :right :left))
         (step (step-toward column child (axis-step :vertical side))))
    (cond ((eq side facing) (swap-with master))
          ((eq side (opposite-side facing)) nil)
          ((and step (minimised-p (second step)))
           (bar-pass-answer container child step))
          (step)
          ((and other (notevery #'minimised-p (remove child column)))
           (hop-answer master (position master (container-children container))
                       left right child side (not in-left))))))

(defun master-stack-step (container child side &key history &allow-other-keys)
  "The step handler of master-stack over the columns MASTER-STACK-COLUMNS reads:
the master swaps towards a side column with that column's RECENT-OPEN-CHILD under
HISTORY, and passes the bars it shares the one column with; a column window swaps
towards the master with it, steps :top and :bottom within its own column, and
hops at its column's end into the other column as (:replace CHILDREN :left-max
N), CHILDREN the parent's children reordered. Nil otherwise, on a lone child's
every side, and with no child open."
  (let ((children (container-children container)))
    (multiple-value-bind (left master right)
        (master-stack-columns children (rule-params container))
      (cond ((null master) nil)
            ((not (eq child master))
             (and (or (member child left) (member child right))
                  (column-step container left right master child side)))
            ((or left right) (master-step left right side history))
            (t (step-toward children master (axis-step :vertical side)))))))

(defun column-top (container side)
  "The container position that puts a newcomer at the top of CONTAINER's column
on SIDE (:left or :right) of the master, below the bars that stand before the
master, or nil when that column will not exist once it is in, or no child is
open. It is after the master, or the newcomer would be the first open child. With
M bars before the master and A the left count after the insertion, :left exists
when A is above M, after the master, and :right when A is below the new stack
size, after the child at index A or M, whichever is later."
  (let* ((params (rule-params container))
         (children (container-children container))
         (master (nth-value 1 (master-columns children params)))
         (stack-size (length children))
         (left (left-count (getf params :left-max) stack-size)))
    (when master
      (let ((index (position master children)))
        (ecase side
          (:left (and (> left index) (list :after master)))
          (:right (and (< left stack-size)
                       (list :after (nth (max left index) children)))))))))

(defun nothing-open-without-p (child leaving)
  "True when CHILD, a container's, is a bar (MINIMISED-P) or gone once LEAVING, a
child somewhere in it, has left it."
  (let ((rest (normalise-child
               (reitem child (remove-item (child-item child)
                                          (child-item leaving))))))
    (or (null rest) (minimised-p rest))))

(defun master-stack-beside (container child side &key leaving &allow-other-keys)
  "The beside handler of master-stack: :left and :right of the master, at
COLUMN-TOP of that side, else before the master; :top and :bottom of a column
window, before and after it; nil on the other sides and in an empty container.
LEAVING is the child on its way out of the master, if any. It goes to the top of the
column shown on that side, which its arrival can only lengthen; but where it leaves
nothing open behind (NOTHING-OPEN-WITHOUT-P), it takes the master's place."
  (multiple-value-bind (left master)
      (master-stack-columns (container-children container) (rule-params container))
    (cond ((null child) nil)
          ((not (eq child master)) (toward (axis-step :vertical side) child))
          ((not (member side '(:left :right))) nil)
          ((null leaving) (or (column-top container side) (list :before master)))
          ((and left (eq side :right) (not (nothing-open-without-p master leaving)))
           (list :after (first (last left))))
          (t (list :after master)))))

(defun master-stack-entry (container side &key &allow-other-keys)
  "The entry handler of master-stack: :first from every side, so that a newcomer
is the master."
  (declare (ignore container side))
  :first)

(defun master-stack-mirror (container)
  "CONTAINER, a master-stack, mirrored: the master stays the master, the whole
left column and the whole right one, as dealt, exchange places, and everywhere
each column keeps its order and every child its weight and width. Bars that stood
before the master can end up after it. The old right count is shown on the left
\(WITH-LEFT-COUNT). CONTAINER itself for a lone master, with no child open, and for
no children."
  (let ((children (container-children container)))
    (multiple-value-bind (left master right)
        (master-columns children (rule-params container))
      (if (and master (or left right))
          (with-left-count
           (replace-children container
                             (with-master master (append right left)
                                          (position master children)))
           (length right))
          container))))

;;; grid

(defun facing-cell (index row other)
  "The child of OTHER, a row of a grid, that faces the one at INDEX in ROW: the cell
its centre falls in, the left one on a tie, as directional focus chooses. Nil for no
OTHER."
  (and other
       (nth (1- (ceiling (* (+ index 1/2) (length other)) (length row))) other)))

(defun grid-step (container child side &key &allow-other-keys)
  "The step handler of grid: CHILD swaps with the cell towards SIDE; nil at the
grid's edge and at the end of a row."
  (let* ((rows (grid-rows (container-children container) (rule-params container)))
         (row (find child rows :test #'member))
         (index (position child row)))
    (swap-with (ecase side
                 ((:left :right)
                  (neighbour row child (axis-step :horizontal side)))
                 ((:top :bottom)
                  (facing-cell index row
                               (neighbour rows row (axis-step :vertical side))))))))

(defun grid-beside (container child side &key leaving &allow-other-keys)
  "The beside handler of grid: a window LEAVING a container in the cell CHILD takes
the cell before or after it. Nil for any other, which divides the cell."
  (declare (ignore container))
  (and leaving
       (toward (if (member side '(:left :top)) :previous :next) child)))

;;; overlay

(defun no-step (container child side &key &allow-other-keys)
  "The step handler of overlay: nil on every side. Its children have no places on
screen to step between, so the climb and the root wrap answer."
  (declare (ignore container child side))
  nil)

;;; tabbed

(defun tabbed-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of tabbed: the neighbouring tab towards SIDE along the tab
bar (+TAB-BAR-AXIS+); nil across the bar and at an end, leaving the climb and the
root wrap to answer (DEC-392)."
  (declare (ignore inputs))
  (step-toward (container-children container) child
               (axis-step +tab-bar-axis+ side)))

(defun tabbed-entry (container side &key history &allow-other-keys)
  "The entry handler of tabbed: ENTRY-ALONG the tab bar (DEC-392), and across it
after the RECENT-OPEN-CHILD, the tab in view."
  (let ((children (container-children container)))
    (entry-along side +tab-bar-axis+ (recent-open-child children history))))

;;; The edit

(defun enter-container (container child side inputs)
  "CONTAINER with CHILD's item entered at weight 1 and with no width, at the
container position CONTAINER's entry handler answers towards SIDE with INPUTS, and
refitted (RULE-REFITTED)."
  (rule-refitted (insert-at container (fresh-child child)
                            (apply (rule-handler (container-rule container) :entry)
                                   container side inputs))
                 container))

(defun vacate (lineage child)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, removed from P.
Not normalised."
  (let ((parent (first lineage)))
    (replant lineage
             (replace-children parent (remove child (container-children parent))))))

(defun pass-sibling (lineage child answer side inputs)
  "The root of LINEAGE, (P . above), after CHILD, a member of P, passes the sibling
ANSWER names, whatever that holds: it moves among P's children, keeping its weight
and width. TREE-MOVE's meeting with a sibling."
  (declare (ignore side inputs))
  (let ((parent (first lineage)))
    (replant lineage
             (replace-children parent (move-child (container-children parent)
                                                  child answer)))))

(defun slots-merged (children child sibling merged)
  "CHILDREN with MERGED in the earlier of the slots of CHILD and SIBLING, and the
other slot gone."
  (let* ((pair (list child sibling))
         (earlier (find-if (lambda (member) (member member pair)) children)))
    (substitute merged earlier
                (remove-if (lambda (member)
                             (and (member member pair) (not (eq member earlier))))
                           children))))

(defun shared-container (parent child sibling side inputs)
  "The container that CHILD and its SIBLING, both of PARENT, share once CHILD has joined
it going towards SIDE: SIBLING's own when that is a container, entered with INPUTS
\(ENTER-CONTAINER); else a new stack, SIBLING first, each at weight 1 with no width, of
the BESIDE-RULE for PARENT and SIDE. Nil where CHILD passes: SIBLING is minimised or an
embed, or a window in a PARENT that shows one child at a time."
  (let ((item (child-item sibling))
        (rule (container-rule parent)))
    (cond ((or (minimised-p sibling) (embed-p item)) nil)
          ((container-p item) (enter-container item child side inputs))
          ((rule-stacked-p rule) nil)
          (t (container (beside-rule parent (across-rule side))
                        :children (list (fresh-child sibling) (fresh-child child)))))))

(defun merges-into-p (stack lineage)
  "True when STACK, a new container of two children of P in LINEAGE, (P . above), would
stand for P inside a container of its own rule: P holds nothing else and collapses."
  (destructuring-bind (parent &optional holder &rest above) lineage
    (declare (ignore above))
    (and holder
         (eq (container-rule stack) (container-rule holder))
         (null (cddr (container-children parent)))
         (rule-traits-transparent-p (rule-traits (container-rule parent))))))

(defun join-sibling (lineage child answer side inputs)
  "The root of LINEAGE, (P . above), after CHILD, a member of P, goes together with
the sibling ANSWER names: TREE-JOIN's meeting with a sibling. The container they share
\(SHARED-CONTAINER) keeps the sibling's weight and width and takes the earlier of the two
slots; P is refitted (RULE-REFITTED). A new stack that MERGES-INTO-P the container above
is spread out there in P's place. With nothing to share, CHILD passes, as PASS-SIBLING
has it."
  (let* ((parent (first lineage))
         (sibling (second answer))
         (shared (shared-container parent child sibling side inputs)))
    (cond ((null shared) (pass-sibling lineage child answer side inputs))
          ((and (not (container-p (child-item sibling))) (merges-into-p shared lineage))
           (values (tree-unwrap-spread (replant lineage shared) shared)))
          (t (replant lineage
                      (rule-refitted
                       (replace-children parent
                                         (slots-merged (container-children parent) child
                                                       sibling (reitem sibling shared)))
                       parent))))))

(defun replaced-parent (parent answer)
  "PARENT with the (:replace CHILDREN KEY VALUE ...) ANSWER applied: its
children in their new order and each KEY changed to VALUE (CONTAINER-WITH-CHANGE).
An error when CHILDREN is not PARENT's children, each once, and when a KEY has no
VALUE: the handler has a bug."
  (destructuring-bind (children &rest changes) (rest answer)
    (unless (same-set-p children (container-children parent))
      (error "the step handler of ~S lost or duplicated a child"
             (container-rule parent)))
    (unless (evenp (length changes))
      (error "the step handler of ~S answered param changes that are not pairs ~
              of a key and a value: ~S" (container-rule parent) changes))
    (loop with new = (replace-children parent children)
          for (key value) on changes by #'cddr
          do (setf new (container-with-change new key value))
          finally (return new))))

(defun climb-beside (lineage child side inputs)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, taken out of P
and its item placed at weight 1 with no width beside the subtree holding it in
the nearest ancestor whose beside handler has a place towards SIDE. That ancestor is
refitted (RULE-REFITTED), with SIDE as its :exit, once a container left empty is
gone. Nil when no ancestor has a place. The handlers are told that CHILD is
:leaving, as what it leaves behind can decide the place."
  (multiple-value-bind (answer tail)
      (apply #'climb-answer lineage :beside side :leaving child inputs)
    (when answer
      (destructuring-bind (holder ancestor &rest above) tail
        (let* ((holder-child (find-child (container-children ancestor) holder))
               ;; placed before the holder is rebuilt: ANSWER names its old child
               (placed (place-child (container-children ancestor)
                                    (fresh-child child) answer))
               (vacated (vacate (ldiff lineage (rest tail)) child)))
          (replant (cons ancestor above)
                   (rule-refitted (normalise-container
                                   (replace-children
                                    ancestor (with-item placed holder-child vacated)))
                                  ancestor :exit side)))))))

(defun wrap-constraint (rule side)
  "The constraint of RULE that refuses a wrap on SIDE, nil when its traits
admit one, as those of a rule with no axis do on every side: :along-axis when SIDE
runs along RULE's axis, else :root-only when a wrap would nest RULE (DEC-222)."
  (cond ((axis-step (rule-axis rule) side) :along-axis)
        ((rule-root-only-p rule) :root-only)))

(defun wrap-root (lineage child side)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, taken out and
its item placed beside the whole arrangement on SIDE: a new root of SIDE's
side-rule holding the old root and the item, both at weight 1 with no width,
the item first for :left and :top. P is the root or any container below it.
Nil when WRAP-CONSTRAINT names a constraint or the old root without the item
holds no leaf. Not normalised."
  (let* ((root (car (last lineage)))
         (rule (container-rule root)))
    (unless (wrap-constraint rule side)
      (let ((old-root (vacate lineage child)))
        (when (tree-leaves old-root)
          (container (side-rule side)
                     :children (side-ordered side (fresh-child child)
                                             (child old-root))))))))

(defun tree-travel (tree window side meet &rest inputs &key (wrap t) &allow-other-keys)
  "TREE with WINDOW taken one step towards SIDE (:left, :right, :top or :bottom),
normalised once. Where its container's step handler names a sibling, MEET answers the
new root: a function of the lineage (P . above) of WINDOW's child in P, that child, the
answer, SIDE and INPUTS, which cannot decline. A (:replace CHILDREN KEY VALUE ...)
answer reorders the children of P and stores those params of its rule. With no
step, WINDOW climbs to the nearest ancestor with a place beside the subtree it
left; with neither, it wraps the root, a new root of SIDE's rule beside the
whole arrangement, but not without WRAP. Return (values TREE STOP): STOP nil
when an outcome was taken, else why not: (:no-subject) when WINDOW is not in
TREE, (:edge) where it would wrap the root without WRAP, (:no-candidate) when no
other leaf would remain beside it (judged before the root's rule), and
\(:inadmissible CONSTRAINT RULE) when the root's RULE refuses the wrap,
CONSTRAINT from WRAP-CONSTRAINT. INPUTS (:history, :entry-policy) go to the
handlers unread. TREE itself with STOP when nothing has a place for WINDOW; a
type error when WINDOW is nil or :root; an error when a (:replace …) answer
loses or duplicates a child."
  (check-type window tree-window)
  (let ((lineage (rest (lineage tree window))))
    (if (null lineage)
        (values tree '(:no-subject))
        (let* ((parent (first lineage))
               (child (find-child (container-children parent) window))
               (answer (apply (rule-handler (container-rule parent) :step)
                              parent child side inputs))
               (moved (case (first answer)
                        ((nil) (climb-beside lineage child side inputs))
                        (:replace (replant lineage (replaced-parent parent answer)))
                        (t (funcall meet lineage child answer side inputs)))))
          (cond (moved (values (normalise moved) nil))
                ((not wrap) (values tree '(:edge)))
                (t
                 (let ((wrapped (wrap-root lineage child side))
                       (rule (container-rule (car (last lineage)))))
                   (cond (wrapped (values (normalise wrapped) nil))
                         ((tree-leaves (vacate lineage child))
                          (values tree (list :inadmissible
                                             (wrap-constraint rule side) rule)))
                         (t (values tree '(:no-candidate)))))))))))

(defun tree-move (tree window side &rest inputs)
  "TREE with WINDOW moved past whatever is next to it on SIDE, never into it: a
TREE-TRAVEL, with its INPUTS and values, whose meeting is PASS-SIBLING."
  (apply #'tree-travel tree window side #'pass-sibling inputs))

(defun tree-join (tree window side &rest inputs)
  "TREE with WINDOW put together with what is next to it on SIDE: a TREE-TRAVEL, with
its INPUTS and values, whose meeting is JOIN-SIBLING. Where nothing is next to it, or
nothing it can share a container with, it does what TREE-MOVE does."
  (apply #'tree-travel tree window side #'join-sibling inputs))

(defun settle-run (tree container from)
  "TREE with CONTAINER, the temporary one a run that left FROM moved in, settled by
where it is. It is dissolved where its parent has FROM's rule, as FROM itself has when the
run never left it, but not where the run entered that parent, a child of FROM before;
and wherever that rule may not be below the root. Elsewhere it is kept, one item
\(KEPT-RUN). EDIT-RUN's UNGROUP for TRAVEL-SELECTION."
  (let* ((lineage (lineage tree container))
         (parent (second lineage))
         (rule (container-rule from))
         (entered (find parent (container-children from)
                        :key #'child-item :test #'same-item-p)))
    (if (or (rule-root-only-p rule)
            (and (eq rule (container-rule parent)) (not entered)))
        (tree-unwrap-spread tree container from)
        (edit-lineage lineage (lambda (run) (kept-run run from))))))

(defun travel-selection (selection tree focus history side edit &rest inputs)
  "Take what SELECTION covers in TREE, given FOCUS and HISTORY, one step towards SIDE
as EDIT, TREE-MOVE or TREE-JOIN, takes one item, with INPUTS. A run stays loose in its
container, and one that leaves it keeps its arrangement (SETTLE-RUN). Returns (values
new-tree new-selection stop), as EDIT-RUN does."
  (edit-run selection tree focus history
            (lambda (tree item) (apply edit tree item side inputs))
            #'settle-run))
