(in-package #:orrery.wm)

;;; The cell: one tree and the plan last evaluated from it. See design
;;; § Cell, manage sequence and appliers.
;;;
;;; Writers are few by design. EDIT-TREE is the only writer of the tree.
;;; REPLAN and CELL-REMOVE-WINDOWS are the only writers of the plan.
;;; Everything else reads CELL-TREE and CELL-PLAN.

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
  "A tree and the plan last evaluated from it. Read it with CELL-TREE
and CELL-PLAN; the writers are named in the header."
  tree
  plan)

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

(defun evaluate-or-warn (tree area history)
  "The plan of TREE in AREA, or '() after warning when evaluation fails."
  (handler-case (evaluate tree area history)
    (error (condition)
      (warn "orrery: arrange failed: ~A" condition)
      '())))

(defun replan (cell area history)
  "Store and return the plan of CELL's tree in AREA, where HISTORY is the focus
history, most recent first. The stored plan is emptied first, so a condition
that escapes evaluation leaves it empty; without an AREA, or when evaluation
fails, it stays empty."
  (setf (cell-%plan cell) '())
  (setf (cell-%plan cell)
        (and area (evaluate-or-warn (cell-%tree cell) area history))))

(defun cell-remove-windows (cell windows)
  "Drop the stale plan of CELL and remove WINDOWS from its tree. Windows not in
the tree are ignored."
  (setf (cell-%plan cell) '())
  (edit-tree cell (lambda (tree) (tree-remove-windows tree windows))))
