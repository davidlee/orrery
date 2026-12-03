(in-package #:orrery.model)

;;;; The evaluator, the plan and the operations. See design § Evaluator and
;;;; plan.
;;;;
;;;; A plan is an alist ((window . placement) ...) in tree order, each
;;;; placement's rect rounded to integers.
;;;;
;;;; Operations are what an applier sends to put a plan on screen: pure data,
;;;; each a proper list headed by its kind.
;;;;
;;;;   (:propose window width height)  propose the window's size
;;;;   (:show window)                  show the window
;;;;   (:hide window)                  hide the window
;;;;   (:position window x y)          put the window's origin at x, y
;;;;   (:top window)                   raise the window above the others

;;; Invalid rule results

(define-condition invalid-placements (error)
  ((rule :initarg :rule :reader invalid-placements-rule))
  (:report (lambda (condition stream)
             (format stream "The rule ~S returned something other than one ~
sendable placement per child."
                     (invalid-placements-rule condition))))
  (:documentation "A rule's result was not one sendable placement per child."))

(defun valid-placements-p (placements children)
  "True when PLACEMENTS is a proper list with one sendable placement per child
of CHILDREN."
  (and (listp placements)
       (handler-case (eql (list-length placements) (length children))
         (type-error () nil))
       (every (lambda (placed)
                (and (placement-p placed)
                     (sendable-rect-p (placement-rect placed))))
              placements)))

;;; Active child

(defun history-positions (history)
  "A table from each window of HISTORY to its first position in it; nil when
HISTORY is empty."
  (when history
    (let ((positions (make-hash-table :test #'eq)))
      (loop for window in history
            for position from 0
            unless (nth-value 1 (gethash window positions))
              do (setf (gethash window positions) position))
      positions)))

(defun most-recent-child (children positions)
  "The child of CHILDREN holding, at any depth, the window with the smallest
position in POSITIONS, and that position; nil when none holds one."
  (let ((best nil)
        (best-position nil))
    (dolist (child children (values best best-position))
      (let ((position (held-position (child-item child) positions)))
        (when (and position
                   (or (null best-position) (< position best-position)))
          (setf best child
                best-position position))))))

(defun held-position (item positions)
  "The smallest position in POSITIONS of ITEM, a window, or of any window
ITEM, a container, holds at any depth; nil when there is none."
  (if (container-p item)
      (nth-value 1 (most-recent-child (container-children item) positions))
      (values (gethash item positions))))

(defun active-child (container history)
  "The child of CONTAINER the focus history points at: the one holding the
first window of HISTORY (most recent first) found inside CONTAINER, else the
first child; nil when CONTAINER is empty. Visits each window of HISTORY and of
CONTAINER once."
  (let ((children (container-children container))
        (positions (history-positions history)))
    (or (and positions (most-recent-child children positions))
        (first children))))

;;; Leaf step

(defun leaf-placement (rect visible-p)
  "The placement of a window given RECT, rounded by round-rect. Visible when
VISIBLE-P and both rounded sizes are positive; a hidden placement keeps its
rounded rect."
  (let ((rounded (round-rect rect)))
    (placement rounded (and visible-p (has-area-p rounded)))))

;;; Evaluation

(defun rule-placements (container rect history)
  "The rule of CONTAINER applied to its children in RECT, checked as a whole:
one sendable placement per child, else invalid-placements."
  (let* ((children (container-children container))
         (placements (funcall (container-rule container) children
                              (container-params container) rect
                              (active-child container history))))
    (unless (valid-placements-p placements children)
      (error 'invalid-placements :rule (container-rule container)))
    placements))

(defun evaluate-container (container rect visible-p history)
  "The plan entries of CONTAINER laid out in RECT, inheriting VISIBLE-P. An
empty container contributes nothing and its rule is not called."
  (when (container-children container)
    (loop with placements = (rule-placements container rect history)
          for child in (container-children container)
          for placed in placements
          for item = (child-item child)
          for tile = (placement-rect placed)
          for visible = (and visible-p (placement-visible-p placed))
          append (if (container-p item)
                     (evaluate-container item tile visible history)
                     (list (cons item (leaf-placement tile visible)))))))

(defun evaluate (tree area history)
  "The plan of TREE in AREA, a rect: ((window . placement) ...) in tree order.
HISTORY lists windows, most recent first, and picks each container's active
child. Signals invalid-placements when a rule's result cannot be used."
  (evaluate-container tree area t history))

(defun plan-placement (plan window)
  "The placement of WINDOW in PLAN, or nil."
  (cdr (assoc window plan :test #'eq)))

;;; Operations

(defun sendable-rect (placed)
  "The rect of the plan entry PLACED, which must be an integer rect: a type
error otherwise. A plan is integer by construction; this checks it where it
turns into requests."
  (let ((rect (placement-rect placed)))
    (check-type rect (satisfies integer-rect-p))
    rect))

(defun arrange-operations (plan)
  "Operations proposing each window's size: (:propose window width height) in
plan order, for every entry with area, visible or not."
  (loop for (window . placed) in plan
        for rect = (sendable-rect placed)
        when (has-area-p rect)
          collect (list :propose window (rect-width rect) (rect-height rect))))

(defun window-render-operations (window placed size-of)
  "The operations that show WINDOW at PLACED, or hide it. SIZE-OF maps a window
to the (values width height) it reported."
  (let ((rect (sendable-rect placed)))
    (if (placement-visible-p placed)
        (multiple-value-bind (width height) (funcall size-of window)
          (multiple-value-bind (x y) (align rect width height)
            (list (list :show window) (list :position window x y))))
        (list (list :hide window)))))

(defun render-operations (plan size-of focused)
  "Operations that put PLAN on screen: in plan order, :show and :position for a
visible window (centred by the size SIZE-OF reports), :hide for a hidden one;
then (:top FOCUSED) when FOCUSED has a visible entry."
  (let ((focused-placement (plan-placement plan focused)))
    (append (loop for (window . placement) in plan
                  append (window-render-operations window placement size-of))
            (when (and focused-placement
                       (placement-visible-p focused-placement))
              (list (list :top focused))))))
