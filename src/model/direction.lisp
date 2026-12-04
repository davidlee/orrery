(in-package #:orrery.model)

;;;; Direction: the default and master-stack direction handlers, entry-anchor,
;;;; tree-move and directional focus (plan-neighbour). See design § Rules and
;;;; direction, § Directional move, § Directional focus.
;;;;
;;;; A handler answers for its own container only, with child structs (EQ):
;;;; step and beside answer a position or nil ("not in this container"), entry
;;;; always a position. Handlers take the move's inputs as &rest/&key and pass
;;;; them on unread to ENTRY-ANCHOR, the one reader of :history and
;;;; :entry-position. No handler tests whether a sibling is a container:
;;;; tree-move enters one when a step names it.

;;; Sides and positions

(defun side-order (rule side)
  "Which neighbour SIDE means in a container of RULE: along its axis, as
AXIS-STEP says; for a rule with no axis, :next for :right and :bottom and
:previous for :left and :top."
  (let ((axis (rule-axis rule)))
    (if axis
        (axis-step axis side)
        (or (axis-step :horizontal side) (axis-step :vertical side)))))

(defun toward (direction anchor)
  "The position next to ANCHOR towards DIRECTION: (:after ANCHOR) for :next,
\(:before ANCHOR) for :previous, nil for nil."
  (ecase direction
    (:next (list :after anchor))
    (:previous (list :before anchor))
    ((nil) nil)))

(defun step-toward (children child direction)
  "The step of CHILD towards DIRECTION in CHILDREN: next to its neighbour on
the far side, or nil at an end or for a nil DIRECTION."
  (let ((sibling (and direction (neighbour children child direction))))
    (and sibling (toward direction sibling))))

(defun entry-anchor (children &key history (entry-position :after-recent)
                     &allow-other-keys)
  "The child of CHILDREN a newcomer lands after when it enters across an axis,
or that master-stack's master swaps with. ENTRY-POSITION :after-recent: the
child holding the most recently focused window of HISTORY (most recent first),
else the first child; :last: the last child. Nil when CHILDREN is empty."
  (ecase entry-position
    (:last (first (last children)))
    (:after-recent
     (let ((positions (history-positions history)))
       (or (and positions (most-recent-child children positions))
           (first children))))))

;;; Default handlers

(defun default-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of a rule without its own: next to the neighbour towards
SIDE by SIDE-ORDER; nil across the axis or at an end."
  (declare (ignore inputs))
  (step-toward (container-children container) child
               (side-order (container-rule container) side)))

(defun default-beside (container child side &rest inputs &key &allow-other-keys)
  "The beside handler of a rule without its own: before or after CHILD along
the rule's axis; nil across it, and on every side for a rule with no axis."
  (declare (ignore inputs))
  (toward (axis-step (rule-axis (container-rule container)) side) child))

(defun default-entry (container side &rest inputs &key &allow-other-keys)
  "The entry handler of a rule without its own: along the axis the near end,
:first travelling :next and :last travelling :previous; across it, and for a
rule with no axis, after the ENTRY-ANCHOR of INPUTS (:last when CONTAINER is
empty)."
  (let ((children (container-children container)))
    (case (axis-step (rule-axis (container-rule container)) side)
      (:next :first)
      (:previous :last)
      (t (let ((anchor (apply #'entry-anchor children inputs)))
           (if anchor (list :after anchor) :last))))))

;;; master-stack

(defun master-stack-step (container child side &rest inputs &key &allow-other-keys)
  "The step handler of master-stack: the master swaps :right with the stack's
ENTRY-ANCHOR; a stack window swaps :left with the master and steps :top and
:bottom within the stack. Nil otherwise, and on every side for a lone child."
  (multiple-value-bind (master stack)
      (master-and-stack (container-children container))
    (cond ((null stack) nil)
          ((eq child master)
           (and (eq side :right) (list :swap (apply #'entry-anchor stack inputs))))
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
         (let ((entry (apply (rule-handler (container-rule target) :entry)
                             target side inputs)))
           (with-item (remove child children) sibling
                      (replace-children target
                                        (place-child (container-children target)
                                                     (child (child-item child))
                                                     entry))))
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
                                    (child (child-item child)) answer))
               (vacated (replant (ldiff lineage (rest tail))
                                 (replace-children (first lineage)
                                                   (remove child (container-children
                                                                  (first lineage)))))))
          (replant (cons ancestor above)
                   (replace-children ancestor
                                     (with-item placed holder-child vacated))))))))

(defun tree-move (tree window side &rest inputs &key &allow-other-keys)
  "TREE with WINDOW moved one step towards SIDE (:left, :right, :top or
:bottom), normalised once. Its container's step handler moves it among its
siblings, or into a sibling container; with no step, it climbs to the nearest
ancestor with a place beside the subtree it left. INPUTS (:history,
:entry-position) go to the handlers unread. TREE itself when WINDOW is absent
or nothing has a place for it; a type error when WINDOW is nil or :root."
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
                               (climb-beside lineage child side inputs))))
               (and moved (normalise moved))))
        tree)))

;;; Directional focus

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

(defun plan-neighbour (plan window side)
  "The visible window nearest WINDOW towards SIDE in PLAN, or nil. WINDOW's own
rect is read even when it is hidden; with no entry the answer is nil. Of the
other visible entries, those strictly past WINDOW's far edge form the pool, or
all those whose centre is past WINDOW's when none is (the diagonal fallback).
The nearest centre wins, a tie going to the earlier entry; no wrap."
  (let ((me (plan-placement plan window)))
    (when me
      (let* ((from (placement-rect me))
             (beyond (loop for (other . placed) in (plan-windows plan)
                           when (and (not (eq other window))
                                     (placement-visible-p placed)
                                     (beyond-p (placement-rect placed) from side))
                             collect (cons other (placement-rect placed))))
             (strict (remove-if-not (lambda (candidate)
                                      (strict-p (cdr candidate) from side))
                                    beyond)))
        (nearest-window (or strict beyond) from)))))
