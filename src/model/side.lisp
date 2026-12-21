(in-package #:orrery.model)

;;;; The side vocabulary: which way a side points along an axis, and what a
;;;; side means for a container made beside one. See design § Model module
;;;; shape.

(defun axis-step (axis side)
  "Which neighbour SIDE means along AXIS: :previous (:left, :top), :next
\(:right, :bottom), or nil across AXIS or when AXIS is nil."
  (ecase side
    (:left (and (eq axis :horizontal) :previous))
    (:right (and (eq axis :horizontal) :next))
    (:top (and (eq axis :vertical) :previous))
    (:bottom (and (eq axis :vertical) :next))))

(defun side-direction (rule side)
  "Which neighbour SIDE means in a container of RULE: along its axis, as
AXIS-STEP says; for a rule with no axis, :next for :right and :bottom and
:previous for :left and :top. Answers in TOWARD's vocabulary, :next or
:previous."
  (let ((axis (rule-axis rule)))
    (if axis
        (axis-step axis side)
        (or (axis-step :horizontal side) (axis-step :vertical side)))))

(defun opposite-side (side)
  "The side across its axis from SIDE."
  (ecase side
    (:left :right)
    (:right :left)
    (:top :bottom)
    (:bottom :top)))

(defun side-rule (side)
  "The rule of a container made beside a window on SIDE: share-h for :left and
:right, share-v for :top and :bottom."
  (ecase side ((:left :right) 'share-h) ((:top :bottom) 'share-v)))

(defun across-rule (side)
  "The rule of a container that runs across the direction of SIDE: share-v for :left
and :right, share-h for :top and :bottom."
  (ecase side ((:left :right) 'share-v) ((:top :bottom) 'share-h)))

(defun side-ordered (side item incumbent)
  "ITEM and INCUMBENT in the order they take in a container made on SIDE of
INCUMBENT: ITEM first for :left and :top."
  (ecase side
    ((:left :top) (list item incumbent))
    ((:right :bottom) (list incumbent item))))
