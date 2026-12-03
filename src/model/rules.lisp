(in-package #:orrery.model)

;;;; The built-in rules and their traits. A rule is a pure function
;;;; (children params rect active) -> one placement per child, in exact
;;;; rationals. See design § Rules → Built-in rules.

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
  (share :horizontal children rect))

(defun share-v (children params rect active)
  "Place CHILDREN top to bottom, heights by weight."
  (declare (ignore params active))
  (share :vertical children rect))

;;; master-stack

(defun master-ratio (params)
  "The master's share of the width in PARAMS; 1/2 when unset."
  (getf params :ratio 1/2))

(defun master-stack (children params rect active)
  "Place the first child, the master, on the left at :ratio of the width and
the rest stacked on the right by weight. The master's own weight is ignored;
a lone child gets all of RECT."
  (declare (ignore active))
  (if (null (rest children))
      (list (placement rect))
      (let* ((ratio (master-ratio params))
             (master-width (* (rect-width rect) ratio))
             (stack-rect (rect (+ (rect-x rect) master-width) (rect-y rect)
                               (* (rect-width rect) (- 1 ratio))
                               (rect-height rect))))
        (cons (placement (rect (rect-x rect) (rect-y rect) master-width
                               (rect-height rect)))
              (share :vertical (rest children) stack-rect)))))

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

;;; overlay

(defun overlay (children params rect active)
  "Give every child all of RECT; only the ACTIVE child is visible."
  (declare (ignore params))
  (loop for child in children
        collect (placement rect (eq child active))))

(defun ignore-edge-move (container child edge delta)
  "The edge-move handler of overlay: hidden weights are not edited."
  (declare (ignore child edge delta))
  container)

;;; traits

(setf (rule-traits 'share-h)
      (make-rule-traits :axis :horizontal :transparent-p t)
      (rule-traits 'share-v)
      (make-rule-traits :axis :vertical :transparent-p t)
      (rule-traits 'master-stack)
      (make-rule-traits :axis :horizontal :transparent-p t
                        :move-edge 'master-stack-move-edge)
      (rule-traits 'overlay)
      (make-rule-traits :move-edge 'ignore-edge-move))
