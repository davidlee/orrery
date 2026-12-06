(in-package #:orrery.model)

;;;; Direction: the default and master-stack direction handlers, entry-predecessor
;;;; and tree-move. See design § Rules and direction, § Directional move.
;;;;
;;;; A handler answers for its own container only, with child structs (EQ):
;;;; step and beside answer a container position or nil ("not in this
;;;; container"), entry always a container position. Handlers take the move's
;;;; inputs as &rest/&key and pass them on unread to ENTRY-PREDECESSOR, the one
;;;; reader of :history and :entry-policy. No handler tests whether a sibling
;;;; is a container: tree-move enters one when a step names it.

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

(defun master-stack-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of master-stack: the master swaps :right with the stack's
ENTRY-PREDECESSOR; a stack window swaps :left with the master and steps :top and
:bottom within the stack. Nil otherwise, and on every side for a lone child."
  (multiple-value-bind (master stack)
      (master-and-stack (container-children container))
    (cond ((null stack) nil)
          ((eq child master)
           (and (eq side :right) (list :swap (apply #'entry-predecessor stack inputs))))
          ((eq side :left) (list :swap master))
          (t (step-toward stack child (axis-step :vertical side))))))

(defun master-stack-beside (container child side &rest inputs &key &allow-other-keys)
  "The beside handler of master-stack: left and right of the master, above
and below a stack window; nil on the other sides."
  (declare (ignore inputs))
  (let ((axis (if (eq child (master-and-stack (container-children container)))
                  :horizontal
                  :vertical)))
    (toward (axis-step axis side) child)))

(defun master-stack-entry (container side &rest inputs &key &allow-other-keys)
  "The entry handler of master-stack: :first travelling :right, so the
newcomer becomes the master; :last otherwise."
  (declare (ignore container inputs))
  (if (eq side :right) :first :last))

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

(defun wrap-root (lineage child side)
  "The root of LINEAGE, (P . above), with CHILD, a member of P, taken out and
its item placed beside the whole arrangement on SIDE: a new root of SIDE's
side-rule holding the old root and the item, both at weight 1, the item first
for :left and :top. P is the root or any container below it. Nil when the
root's rule has no axis, when SIDE runs along it, or when the old root without
the item holds no window. Not normalised."
  (let* ((root (car (last lineage)))
         (axis (rule-axis (container-rule root))))
    (when (and axis (null (axis-step axis side)))
      (let ((old-root (vacate lineage child)))
        (when (tree-windows old-root)
          (container (side-rule side)
                     :children (side-ordered side (fresh-child child)
                                             (child old-root))))))))

(defun tree-move (tree window side &rest inputs &key &allow-other-keys)
  "TREE with WINDOW moved one step towards SIDE (:left, :right, :top or
:bottom), normalised once. Its container's step handler moves it among its
siblings, or into a sibling container; with no step, it climbs to the nearest
ancestor with a place beside the subtree it left; with neither, it wraps the
root, a new root of SIDE's rule beside the whole arrangement, when the root's
rule has an axis that SIDE runs across and another window remains. INPUTS
(:history, :entry-policy) go to the handlers unread. TREE itself when WINDOW
is absent or nothing has a place for it; a type error when WINDOW is nil or
:root."
  (check-type window tree-window)
  (let ((lineage (rest (lineage tree window))))
    (or (and lineage
             (let* ((parent (first lineage))
                    (child (find-child (container-children parent) window))
                    (answer (apply (rule-handler (container-rule parent) :step)
                                   parent child side inputs))
                    (moved (if answer
                               (replant lineage
                                        (take-step parent child answer side inputs))
                               (or (climb-beside lineage child side inputs)
                                   (wrap-root lineage child side)))))
               (and moved (normalise moved))))
        tree)))
