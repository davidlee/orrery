(in-package #:orrery.model)

;;;; Direction: the default and per-rule direction handlers, entry-predecessor
;;;; and tree-move. See design § Rules and direction, § Directional move.
;;;;
;;;; A handler answers for its own container only, with child structs (EQ): step
;;;; answers a container position, a (:replace CHILDREN ENTRY) reordering the
;;;; container's own children, or nil ("not in this container"); beside answers
;;;; a container position or nil; entry always a container position. Handlers
;;;; take the move's inputs as &rest/&key: :history is read by RECENT-OPEN-CHILD
;;;; alone, and :entry-policy by ENTRY-PREDECESSOR. No handler
;;;; tests whether a sibling is a container: tree-move enters one when a step
;;;; names it.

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

(defun hop-answer (master index left right child side into-left params)
  "The step answer (:replace CHILDREN ENTRY) of a hop: CHILD, a window of one
side column, moves to the same end of the other (the left one when INTO-LEFT),
and the rule's params entry PARAMS takes :left-max as the visible left count
plus one when CHILD joins the left column, minus one when it leaves. INDEX is
the place of MASTER among the children (WITH-MASTER)."
  (multiple-value-bind (new-left new-right)
      (if into-left
          (values (at-end left child side) (remove child right))
          (values (remove child left) (at-end right child side)))
    (list :replace
          (with-master master (append new-left new-right) index)
          (params-with params :left-max (+ (length left) (if into-left 1 -1))))))

(defun bar-pass-answer (container child answer)
  "The step answer (:replace CHILDREN ENTRY) of CHILD, a window of a
side column CONTAINER, a master-stack, shows, that passes a bar there by ANSWER,
a position in that column. The master and the columns shown stay: where the
new order would deal an open window to the side that shows none, :left-max
becomes 0 or :all, so that all stay in the one column."
  (let ((params (rule-params container))
        (children (container-children container)))
    (multiple-value-bind (left master right) (master-stack-columns children params)
      (flet ((moved (column)
               (if (member child column) (move-child column child answer) column)))
        (let* ((left (moved left))
               (children (with-master master (append left (moved right))
                                      (position master children))))
          (list :replace children
                (if (equal left (master-stack-columns children params))
                    params
                    (params-with params :left-max (if left :all 0)))))))))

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
                       left right child side (not in-left)
                       (rule-params container))))))

(defun master-stack-step (container child side &key history &allow-other-keys)
  "The step handler of master-stack over the columns MASTER-STACK-COLUMNS reads:
the master swaps towards a side column with that column's RECENT-OPEN-CHILD under
HISTORY, and passes the bars it shares the one column with; a column window swaps
towards the master with it, steps :top and :bottom within its own column, and
hops at its column's end into the other column as (:replace CHILDREN ENTRY),
CHILDREN the parent's children reordered and ENTRY its rule's params with a new
:left-max. Nil otherwise, on a lone child's every side, and with no child open."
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
         (left (left-count (getf params :left-max 0) stack-size)))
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
before the master can end up after it. :left-max becomes the old right count,
:all when only the right column held children and 0 when only the left.
CONTAINER itself for a lone master, with no child open, and for no children."
  (let ((params (rule-params container))
        (children (container-children container)))
    (multiple-value-bind (left master right) (master-columns children params)
      (if (and master (or left right))
          (container-with-rule-params
           (replace-children container
                             (with-master master (append right left)
                                          (position master children)))
           (params-with params :left-max
                        (cond ((null left) :all)
                              ((null right) 0)
                              (t (length right)))))
          container))))

;;; accordion

(defun accordion-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of accordion: CHILD changes places with the neighbour
towards SIDE along the axis, as (:replace CHILDREN ENTRY) with the rule's own
params. An accordion's children are its slots, so a step along its axis takes a
slot, whether that slot holds a window or a container, where a step otherwise
enters a container it names (SPEC-002 § Directional movement; ISS-036). Nil at
an end and across the axis, leaving the climb and the root wrap to answer."
  (declare (ignore inputs))
  (let* ((children (container-children container))
         (direction (side-direction (container-rule container) side))
         (neighbour (and direction (neighbour children child direction))))
    (and neighbour
         (list :replace (swap-members children child neighbour)
               (rule-params container)))))

;;; tabbed

(defun tabbed-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of tabbed: the neighbouring tab towards SIDE along the tab
bar (+TAB-BAR-AXIS+), which TREE-MOVE enters when it holds a container; nil
across the bar and at an end, leaving the climb and the root wrap to answer
\(DEC-392)."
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

(defun take-step (parent child answer side inputs)
  "PARENT after CHILD takes the step ANSWER, which names a sibling: CHILD moves
among the children, keeping its weight and width, when the sibling holds a
window or is minimised; otherwise it leaves PARENT and enters the sibling's container at weight
1 with no width, at that container's entry answer towards SIDE."
  (let* ((children (container-children parent))
         (sibling (second answer))
         (target (child-item sibling)))
    (replace-children
     parent
     (if (and (container-p target) (not (minimised-p sibling)))
         (with-item (remove child children) sibling
           (enter-container target child side inputs))
         (move-child children child answer)))))

(defun replaced-parent (parent answer)
  "PARENT with the (:replace CHILDREN ENTRY) ANSWER applied: its children in
their new order and its rule's params entry ENTRY. An error when CHILDREN is
not PARENT's children, each once, and when ENTRY is missing: the handler has a
bug."
  (destructuring-bind (children entry) (rest answer)
    (unless (same-set-p children (container-children parent))
      (error "the step handler of ~S lost or duplicated a child"
             (container-rule parent)))
    (container-with-rule-params (replace-children parent children) entry)))

(defun step-result (parent child answer side inputs)
  "PARENT after CHILD takes the step ANSWER: a (:replace CHILDREN ENTRY)
rebuilds PARENT's children and params entry; every other answer names a
sibling, which TAKE-STEP takes."
  (if (eq :replace (first answer))
      (replaced-parent parent answer)
      (take-step parent child answer side inputs)))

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

(defun tree-move (tree window side &rest inputs &key (wrap t) &allow-other-keys)
  "TREE with WINDOW moved one step towards SIDE (:left, :right, :top or
:bottom), normalised once. Its container's step handler moves it among its
siblings, into a sibling container, or, as (:replace CHILDREN ENTRY), with the
parent's children and its rule's params entry rebuilt; with no step, it climbs
to the nearest ancestor with a place beside the subtree it left; with neither,
it wraps the root, a new root of SIDE's rule beside the whole arrangement, but not
without WRAP. Return (values TREE STOP): STOP nil when an outcome was taken, else why not:
\(:no-subject) when WINDOW is not in TREE, (:edge) where it would wrap the root without
WRAP, (:no-candidate) when no other leaf
would remain beside it (judged before the root's rule), and (:inadmissible
CONSTRAINT RULE) when the root's RULE refuses the wrap, CONSTRAINT from
WRAP-CONSTRAINT.
INPUTS (:history, :entry-policy) go to the handlers unread. TREE itself with
STOP when nothing has a place for WINDOW; a type error when WINDOW is nil or
:root; an error when a (:replace …) answer loses or duplicates a child."
  (check-type window tree-window)
  (let ((lineage (rest (lineage tree window))))
    (if (null lineage)
        (values tree '(:no-subject))
        (let* ((parent (first lineage))
               (child (find-child (container-children parent) window))
               (answer (apply (rule-handler (container-rule parent) :step)
                              parent child side inputs))
               (moved (if answer
                          (replant lineage
                                   (step-result parent child answer side inputs))
                          (climb-beside lineage child side inputs))))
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

(defun settle-run (tree container from)
  "TREE with CONTAINER, the temporary one a run that left FROM moved in,
dissolved where its parent has FROM's rule, as it has when the run never left
it, and where that rule may not be below the root; elsewhere kept, as a
container of that rule. EDIT-RUN's UNGROUP for MOVE-SELECTION."
  (let ((parent (second (lineage tree container)))
        (rule (container-rule from)))
    (if (or (eq rule (container-rule parent)) (rule-root-only-p rule))
        (tree-unwrap-spread tree container)
        (edit-lineage (lineage tree container)
                      (lambda (run) (container-with-rule run rule))))))

(defun move-selection (selection tree focus history side &rest inputs)
  "Move what SELECTION covers in TREE, given FOCUS and HISTORY, one step towards
SIDE as TREE-MOVE moves one item, with INPUTS. A run stays loose in its container,
and one that leaves it keeps its arrangement (SETTLE-RUN). Returns (values
new-tree new-selection stop), as EDIT-RUN does."
  (edit-run selection tree focus history
            (lambda (tree item) (apply #'tree-move tree item side inputs))
            #'settle-run))
