(in-package #:orrery.model)

;;;; Resize: moving one edge of a window's tile. tree-move-edge finds the
;;;; container holding the window and calls its rule's :move-edge handler;
;;;; the handlers trade weight or move a divider. See design § The tree and
;;;; its edits → Resize: moving an edge.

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

(defun edge-direction (axis edge)
  "Which sibling shares EDGE on AXIS: :previous, :next, or nil when the edge
lies across the axis or AXIS is nil."
  (ecase edge
    (:left (and (eq axis :horizontal) :previous))
    (:right (and (eq axis :horizontal) :next))
    (:top (and (eq axis :vertical) :previous))
    (:bottom (and (eq axis :vertical) :next))))

(defun trade-edge (children child axis edge delta)
  "CHILDREN with CHILD's EDGE moved by DELTA on AXIS: weight traded with the
sibling that shares the edge. CHILDREN itself when the edge has no sibling."
  (let* ((direction (edge-direction axis edge))
         (giver (and direction (neighbour children child direction))))
    (if giver
        (trade-weight children child giver delta)
        children)))

;;; Handlers

(defun default-move-edge (container child edge delta)
  "The edge-move handler of a rule without its own: trade weight along the
rule's axis, as the design's axis table says."
  (let ((axis (rule-traits-axis (rule-traits (container-rule container)))))
    (replace-children container
                      (trade-edge (container-children container) child axis edge
                                  delta))))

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
DELTA: weight traded within the stack, which excludes the master."
  (let ((children (container-children container)))
    (replace-children container
                      (cons (first children)
                            (trade-edge (rest children) child :vertical edge
                                        delta)))))

(defun master-stack-move-edge (container child edge delta)
  "The edge-move handler of master-stack: the master's :right and a stack
window's :left move the divider; a stack window's :top and :bottom trade with
the window above or below. Every other edge, and a lone child, do nothing."
  (let ((children (container-children container)))
    (cond ((null (rest children)) container)
          ((eq child (first children))
           (if (eq edge :right)
               (move-divider container :right delta)
               container))
          ((eq edge :left) (move-divider container :left delta))
          (t (move-stack-edge container child edge delta)))))

(defun ignore-move-edge (container child edge delta)
  "The edge-move handler of overlay: hidden weights are not edited."
  (declare (ignore child edge delta))
  container)

;;; The edit

(defun move-edge-handler (container)
  "The edge-move handler of CONTAINER's rule."
  (or (rule-traits-move-edge (rule-traits (container-rule container)))
      'default-move-edge))

(defun tree-move-edge (tree window edge delta)
  "TREE with EDGE (:left, :right, :top or :bottom) of WINDOW's tile moved by
DELTA, a fraction of the container's extent: positive grows the window. The
rule's edge-move handler decides what that changes. Unchanged when WINDOW is nil
or absent, or the move does nothing."
  (if window
      (let ((delta (rational delta)))
        (edit-container
         tree window
         (lambda (container)
           (funcall (move-edge-handler container) container
                    (find-child (container-children container) window)
                    edge delta))))
      tree))
