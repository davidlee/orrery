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
  (child (child-item child) (+ (child-weight child) amount)))

(defun trade-weight (children grower giver delta)
  "CHILDREN with weight moved from GIVER to GROWER, both members of CHILDREN,
so that GROWER's share of the list grows by what CLAMP-TRANSFER allows of
DELTA. Their sum is kept and every other child is the same object. CHILDREN
itself when nothing moves."
  (let* ((total (reduce #'+ children :key #'child-weight))
         (applied (clamp-transfer (/ (child-weight grower) total)
                                  (/ (child-weight giver) total)
                                  delta))
         (moved (* applied total)))
    (if (zerop applied)
        children
        (mapcar (lambda (child)
                  (cond ((eq child grower) (child-plus-weight child moved))
                        ((eq child giver) (child-plus-weight child (- moved)))
                        (t child)))
                children))))

(defun trade-edge (children child axis edge delta)
  "CHILDREN with CHILD's EDGE moved by DELTA on AXIS: weight traded with the
sibling that shares the edge. Nil when the edge has no sibling: it lies across
AXIS, at an end of CHILDREN, or AXIS is nil."
  (let* ((direction (axis-step axis edge))
         (giver (and direction (neighbour children child direction))))
    (and giver (trade-weight children child giver delta))))

;;; Handlers

(defun default-move-edge (container child edge delta)
  "The edge-move handler of a rule without its own: trade weight along the
rule's axis, as the design's axis table says. Nil when CHILD has no such
edge in CONTAINER; CONTAINER itself when the edge cannot move."
  (let ((traded (trade-edge (container-children container) child
                            (rule-axis (container-rule container)) edge delta)))
    (and traded (replace-children container traded))))

(defun move-divider (container edge delta)
  "CONTAINER with the master/stack divider moved by DELTA of the width, as the
master's :right edge or a stack window's :left edge. The floor holds on both
sides. CONTAINER itself when the divider does not move."
  (let* ((params (container-params container))
         (ratio (master-ratio params))
         (shift (ecase edge
                  (:right (clamp-transfer ratio (- 1 ratio) delta))
                  (:left (- (clamp-transfer (- 1 ratio) ratio delta))))))
    (if (zerop shift)
        container
        (rebuild-container container
                           :params (params-with params :ratio (+ ratio shift))))))

(defun move-stack-edge (container child edge delta)
  "CONTAINER with the top or bottom EDGE of the stack window CHILD moved by
DELTA: weight traded within the stack, which excludes the master. Nil when the
edge has no sibling in the stack."
  (multiple-value-bind (master stack)
      (master-and-stack (container-children container))
    (let ((traded (trade-edge stack child :vertical edge delta)))
      (and traded (replace-children container (cons master traded))))))

(defun master-stack-move-edge (container child edge delta)
  "The edge-move handler of master-stack: the master's :right and a stack
window's :left move the divider; a stack window's :top and :bottom trade with
the window above or below. Every other edge, and a lone child, are nil."
  (multiple-value-bind (master stack)
      (master-and-stack (container-children container))
    (cond ((null stack) nil)
          ((eq child master)
           (and (eq edge :right) (move-divider container :right delta)))
          ((eq edge :left) (move-divider container :left delta))
          (t (move-stack-edge container child edge delta)))))

;;; The edit

(defun climb-move-edge (lineage edge delta)
  "The root of LINEAGE, (X G . above), with EDGE of X moved by DELTA in the
nearest container that has it: G's handler answers nil to pass the edge up, a
container to settle it, the container itself (eq) meaning it cannot move.
Nil when no container has the edge, or the one that has it cannot move it."
  (loop for tail on lineage
        for (x g) = tail
        while g
        do (let ((answer (funcall (rule-handler (container-rule g) :move-edge)
                                  g (find-child (container-children g) x)
                                  edge delta)))
             (when answer
               (return (and (not (eq answer g))
                          (normalise (replant (rest tail) answer))))))))

(defun tree-move-edge (tree window edge delta)
  "TREE with EDGE (:left, :right, :top or :bottom) of WINDOW's tile moved by
DELTA, a fraction of the container's extent: positive grows the window. The
nearest ancestor whose rule has that edge moves it, by its edge-move handler;
the child that grows is the subtree holding WINDOW. Unchanged when WINDOW is
absent, no ancestor has the edge, or the move does nothing; a type error when
WINDOW is nil or :root."
  (check-type window tree-window)
  (or (climb-move-edge (lineage tree window) edge (rational delta))
      tree))
