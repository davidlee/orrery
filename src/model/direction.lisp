(in-package #:orrery.model)

;;;; Direction: the default and master-stack direction handlers, entry-predecessor
;;;; and tree-move. See design § Rules and direction, § Directional move.
;;;;
;;;; A handler answers for its own container only, with child structs (EQ): step
;;;; answers a container position, a (:replace CHILDREN ENTRY) reordering the
;;;; container's own children, or nil ("not in this container"); beside answers
;;;; a container position or nil; entry always a container position. Handlers
;;;; take the move's inputs as &rest/&key and pass them on unread to
;;;; ENTRY-PREDECESSOR, the one reader of :history and :entry-policy. No handler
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

(defun entry-predecessor (children &key history (entry-policy :after-recent)
                          &allow-other-keys)
  "The child of CHILDREN a newcomer lands after when it enters across an axis,
or that master-stack's master swaps with. ENTRY-POLICY :after-recent: the
child holding the most recently focused window of HISTORY (most recent first),
else the first child; :last: the last child. Nil when CHILDREN is empty."
  (ecase entry-policy
    (:last (first (last children)))
    (:after-recent (recent-child children history))))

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

(defun default-entry (container side &rest inputs &key &allow-other-keys)
  "The entry handler of a rule without its own: along the axis the near end,
:first travelling :next and :last travelling :previous; across it, and for a
rule with no axis, after the ENTRY-PREDECESSOR of INPUTS (:last when CONTAINER is
empty)."
  (let ((children (container-children container)))
    (case (axis-step (rule-axis (container-rule container)) side)
      (:next :first)
      (:previous :last)
      (t (let ((predecessor (apply #'entry-predecessor children inputs)))
           (if predecessor (list :after predecessor) :last))))))

;;; master-stack

(defun swap-with (child)
  "The step answer swapping the moving window with CHILD; nil for nil."
  (and child (list :swap child)))

(defun master-step (left right side inputs)
  "The master's step towards SIDE: a swap with the ENTRY-PREDECESSOR under
INPUTS of the column SIDE faces; nil for an empty column or a side along the
stack."
  (swap-with (let ((column (case side (:left left) (:right right))))
               (and column (apply #'entry-predecessor column inputs)))))

(defun at-end (column child side)
  "COLUMN with CHILD at the end SIDE names: the first for :top, the last for
:bottom."
  (if (eq side :top) (cons child column) (append column (list child))))

(defun hop-answer (master left right child side into-left params)
  "The step answer (:replace CHILDREN ENTRY) of a hop: CHILD, a window of one
side column, moves to the same end of the other (the left one when INTO-LEFT),
and the rule's params entry PARAMS takes :left-max as the visible left count
plus one when CHILD joins the left column, minus one when it leaves."
  (multiple-value-bind (new-left new-right)
      (if into-left
          (values (at-end left child side) (remove child right))
          (values (remove child left) (at-end right child side)))
    (list :replace
          (cons master (append new-left new-right))
          (params-with params :left-max (+ (length left) (if into-left 1 -1))))))

(defun column-step (left right params master child side)
  "The step of CHILD, a window of a side column: towards the master it swaps
with it, outwards it answers nil, along its column it steps to the neighbour
there, and at the column's end it hops into the other column when that one
holds a window and its own holds at least two; nil otherwise."
  (let* ((in-left (member child left))
         (column (if in-left left right))
         (other (if in-left right left))
         (facing (if in-left :right :left)))
    (cond ((eq side facing) (swap-with master))
          ((eq side (opposite-side facing)) nil)
          ((step-toward column child (axis-step :vertical side)))
          ((and other (rest column))
           (hop-answer master left right child side (not in-left) params)))))

(defun master-stack-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of master-stack over the columns MASTER-COLUMNS reads: the
master swaps towards a side column that holds a window with that column's
ENTRY-PREDECESSOR under INPUTS; a column window swaps towards the master with
it, steps :top and :bottom within its own column, and hops at its column's end
into the other column as (:replace CHILDREN ENTRY), CHILDREN the parent's
children reordered and ENTRY its rule's params with a new :left-max. Nil
otherwise, on a lone child's every side, and for an empty container."
  (let ((children (container-children container))
        (params (rule-params container)))
    (multiple-value-bind (left master right) (master-columns children params)
      (when master
        (cond ((eq child master) (master-step left right side inputs))
              ((or (member child left) (member child right))
               (column-step left right params master child side)))))))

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

(defun column-top (container side)
  "The container position that puts a newcomer at the top of CONTAINER's
column on SIDE (:left or :right) of the master, or nil when that column will
not exist once it is in: with A the left count after the insertion, :left
exists when A >= 1, after the master, and :right when A is below the new stack
size, after the child at index A."
  (let* ((children (container-children container))
         (stack-size (length children))
         (left (left-count (getf (rule-params container) :left-max 0) stack-size)))
    (when children
      (ecase side
        (:left (and (plusp left) (list :after (first children))))
        (:right (and (< left stack-size) (list :after (nth left children))))))))

(defun master-stack-beside (container child side &rest inputs &key &allow-other-keys)
  "The beside handler of master-stack: :left and :right of the master, at
COLUMN-TOP of that side, else before the master; :top and :bottom of a column
window, before and after it; nil on the other sides and in an empty container."
  (declare (ignore inputs))
  (let ((master (first (container-children container))))
    (cond ((null master) nil)
          ((eq child master)
           (and (member side '(:left :right))
                (or (column-top container side) (list :before master))))
          (t (toward (axis-step :vertical side) child)))))

(defun master-stack-entry (container side &rest inputs &key &allow-other-keys)
  "The entry handler of master-stack: a window travelling :right arrives on the
master's left and one travelling :left on its right, at COLUMN-TOP of that
side, else :first, so it becomes the master; :last travelling :top or :bottom;
:first into an empty container."
  (declare (ignore inputs))
  (let ((children (container-children container)))
    (cond ((null children) :first)
          ((member side '(:left :right))
           (or (column-top container (opposite-side side)) :first))
          (t :last))))

(defun master-stack-mirror (container)
  "CONTAINER, a master-stack, mirrored: the master keeps its place, the whole
left column and the whole right one exchange places, and everywhere each
column keeps its order and every child its weight. :left-max becomes the old
right count, :all when only the right column held windows and 0 when only the
left. CONTAINER itself for a lone master or no children."
  (let ((params (rule-params container)))
    (multiple-value-bind (left master right)
        (master-columns (container-children container) params)
      (if (or left right)
          (container-with-rule-params
           (replace-children container (cons master (append right left)))
           (params-with params :left-max
                        (cond ((null left) :all)
                              ((null right) 0)
                              (t (length right)))))
          container))))

;;; The edit

(defun enter-container (container child side inputs)
  "CONTAINER with CHILD's item entered at weight 1, at the container position
CONTAINER's entry handler answers towards SIDE with INPUTS."
  (insert-at container (fresh-child child)
             (apply (rule-handler (container-rule container) :entry)
                    container side inputs)))

(defun vacate (lineage child)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, removed from P.
Not normalised."
  (let ((parent (first lineage)))
    (replant lineage
             (replace-children parent (remove child (container-children parent))))))

(defun take-step (parent child answer side inputs)
  "PARENT after CHILD takes the step ANSWER, which names a sibling: CHILD moves
among the children, keeping its weight, when the sibling holds a window;
otherwise it leaves PARENT and enters the sibling's container at weight 1, at
that container's entry answer towards SIDE."
  (let* ((children (container-children parent))
         (sibling (second answer))
         (target (child-item sibling)))
    (replace-children
     parent
     (if (container-p target)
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
and its item placed at weight 1 beside the subtree holding it in the nearest
ancestor whose beside handler has a place towards SIDE. Nil when none has."
  (multiple-value-bind (answer tail)
      (apply #'climb-answer lineage :beside side inputs)
    (when answer
      (destructuring-bind (holder ancestor &rest above) tail
        (let* ((holder-child (find-child (container-children ancestor) holder))
               ;; placed before the holder is rebuilt: ANSWER names its old child
               (placed (place-child (container-children ancestor)
                                    (fresh-child child) answer))
               (vacated (vacate (ldiff lineage (rest tail)) child)))
          (replant (cons ancestor above)
                   (replace-children ancestor
                                     (with-item placed holder-child vacated))))))))

(defun wrap-constraint (rule side)
  "The constraint of RULE that refuses a wrap on SIDE, nil when its traits
admit one: :no-axis when RULE has no axis to cross, else :along-axis when SIDE
runs along the axis, else :root-only when a wrap would nest RULE (DEC-222). In
that order, so a rule with more than one is named by the first."
  (let ((axis (rule-axis rule)))
    (cond ((null axis) :no-axis)
          ((axis-step axis side) :along-axis)
          ((rule-root-only-p rule) :root-only))))

(defun wrap-root (lineage child side)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, taken out and
its item placed beside the whole arrangement on SIDE: a new root of SIDE's
side-rule holding the old root and the item, both at weight 1, the item first
for :left and :top. P is the root or any container below it. Nil when
WRAP-CONSTRAINT names a constraint or the old root without the item holds no
window. Not normalised."
  (let* ((root (car (last lineage)))
         (rule (container-rule root)))
    (unless (wrap-constraint rule side)
      (let ((old-root (vacate lineage child)))
        (when (tree-windows old-root)
          (container (side-rule side)
                     :children (side-ordered side (fresh-child child)
                                             (child old-root))))))))

(defun tree-move (tree window side &rest inputs &key &allow-other-keys)
  "TREE with WINDOW moved one step towards SIDE (:left, :right, :top or
:bottom), normalised once. Its container's step handler moves it among its
siblings, into a sibling container, or, as (:replace CHILDREN ENTRY), with the
parent's children and its rule's params entry rebuilt; with no step, it climbs
to the nearest ancestor with a place beside the subtree it left; with neither,
it wraps the root, a new root of SIDE's rule beside the whole arrangement.
Return (values TREE STOP): STOP nil when an outcome was taken, else why not:
\(:no-subject) when WINDOW is not in TREE, (:no-candidate) when no other window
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
          (if moved
              (values (normalise moved) nil)
              (let ((wrapped (wrap-root lineage child side))
                    (rule (container-rule (car (last lineage)))))
                (cond (wrapped (values (normalise wrapped) nil))
                      ((tree-windows (vacate lineage child))
                       (values tree (list :inadmissible
                                          (wrap-constraint rule side) rule)))
                      (t (values tree '(:no-candidate))))))))))

(defun settle-run (tree container rule)
  "TREE with CONTAINER, the temporary one a run that left a container of RULE
moved in, dissolved where its parent has that RULE, as it has when the run never
left it, and where RULE may not be below the root; elsewhere kept, as a
container of RULE."
  (destructuring-bind (container parent &rest above) (lineage tree container)
    (declare (ignore above))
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
            (lambda (edited container)
              (settle-run edited container
                          (container-rule
                           (second (lineage tree (selected-item selection tree
                                                                focus history))))))))
