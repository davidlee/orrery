(in-package #:orrery.wm)

;;; The cell: one tree and the plan last evaluated from it. See design
;;; § Cell, manage sequence and appliers.
;;;
;;; Writers are few by design. EDIT-TREE is the only writer of the tree.
;;; REPLAN and CELL-REMOVE-WINDOWS are the only writers of the plan.
;;; SET-HINT, TAKE-HINT and CELL-REMOVE-WINDOWS are the only writers of the
;;; insertion hint. Everything else reads CELL-TREE, CELL-PLAN and CELL-HINT.

(defvar *rules* '(master-stack share-h share-v overlay)
  "The rules CYCLE-RULE steps through, in order; each names a function that
supplies a layout. A new cell's root container takes the first.")

(defvar *new-window-position* :after-focused
  "Where a new window enters the tree: :first or :last in the root container,
or :after-focused, after the focused window in its container (:last when
nothing is focused).")

(defstruct (cell (:conc-name cell-%)
                 (:predicate nil)
                 (:constructor make-cell
                     (&key (tree (container (first *rules*))) (plan '()))))
  "A tree, the plan last evaluated from it and an insertion hint. Read it with
CELL-TREE, CELL-PLAN and CELL-HINT; the writers are named in the header."
  tree
  plan
  (hint nil))

(defun cell-tree (cell)
  "The tree of CELL."
  (cell-%tree cell))

(defun cell-plan (cell)
  "The plan last evaluated from CELL's tree: the stored list, shared with the
cell, never to be modified."
  (cell-%plan cell))

(defun edit-tree (cell function)
  "Replace CELL's tree with the result of calling FUNCTION on it; return the
new tree. The only writer of the tree."
  (setf (cell-%tree cell) (funcall function (cell-%tree cell))))

(defun cell-hint (cell)
  "The insertion hint of CELL, (target side), or NIL."
  (cell-%hint cell))

(defun set-hint (cell target side)
  "Store (TARGET SIDE) as CELL's insertion hint, replacing any; return it."
  (setf (cell-%hint cell) (list target side)))

(defun take-hint (cell)
  "Return CELL's insertion hint, or NIL, and clear it: a hint is used once."
  (shiftf (cell-%hint cell) nil))

(defun evaluate-cell (cell area history)
  "The plan of CELL's tree in AREA, where HISTORY is the focus history, most
recent first; '() without an AREA, or after warning when evaluation fails.
Stores nothing."
  (and area
       (handler-case (evaluate (cell-%tree cell) area history)
         (error (condition)
           (warn "orrery: evaluating the layout failed: ~A" condition)
           '()))))

(defun replan (cell area history)
  "Store and return the plan of CELL's tree in AREA, as EVALUATE-CELL computes
it. The stored plan is emptied first, so a condition that escapes evaluation
leaves it empty."
  (setf (cell-%plan cell) '())
  (setf (cell-%plan cell) (evaluate-cell cell area history)))

(defun cell-remove-windows (cell windows)
  "Drop the stale plan of CELL, clear its hint when the hint's target is among
WINDOWS, and remove WINDOWS from its tree. Windows not in the tree are ignored."
  (setf (cell-%plan cell) '())
  (when (member (first (cell-%hint cell)) windows)
    (setf (cell-%hint cell) nil))
  (edit-tree cell (lambda (tree) (tree-remove-windows tree windows))))
