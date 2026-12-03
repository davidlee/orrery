(in-package #:orrery.wm)

;;; The cell: one layout tree and the plan last evaluated from it. See design
;;; § Cell, manage sequence and appliers.
;;;
;;; Writers are few by design. EDIT-TREE is the only writer of the tree.
;;; ARRANGE (wm.lisp) and CELL-REMOVE-WINDOWS are the only writers of the
;;; plan. Everything else reads CELL-TREE and CELL-PLAN.

(defvar *layouts* '(master-stack share-h share-v overlay)
  "The layout rules, in cycling order. A new cell's root container takes the
first.")

(defvar *new-window-position* :after-focused
  "Where a new window enters the tree: :first or :last in the root container,
or :after-focused, after the focused window in its container (:last when
nothing is focused).")

;; Defined here, not in wm.lisp, because CURRENT-CELL below defaults to it.
(defvar *wm* nil
  "The running WM, or NIL.")

(defstruct (cell (:conc-name cell-%)
                 (:constructor make-cell
                     (&key (tree (container (first *layouts*))) (plan '()))))
  "A layout tree and the plan last evaluated from it. Read it with CELL-TREE
and CELL-PLAN; the writers are named in the header."
  tree
  plan)

(defun cell-tree (cell)
  "The layout tree of CELL."
  (cell-%tree cell))

(defun cell-plan (cell)
  "The plan last evaluated from CELL's tree."
  (cell-%plan cell))

(defun insert-position (policy focused)
  "The tree-insert position POLICY gives a new window when FOCUSED, a window
or NIL, is in focus."
  (ecase policy
    ((:first :last) policy)
    (:after-focused (if focused (list :after focused) :last))))

(defun edit-tree (cell function)
  "Replace CELL's tree with the result of calling FUNCTION on it; return the
new tree. The only writer of the tree."
  (setf (cell-%tree cell) (funcall function (cell-%tree cell))))

(defun cell-remove-windows (cell windows)
  "Drop the stale plan of CELL and remove WINDOWS from its tree. Windows not in
the tree are ignored."
  (setf (cell-%plan cell) '())
  (edit-tree cell (lambda (tree) (reduce #'tree-remove windows :initial-value tree))))

(defun current-cell (&optional (wm *wm*))
  "The cell of WM: the only way code finds a cell."
  (wm-cell wm))
