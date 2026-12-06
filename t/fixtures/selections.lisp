;;;; Editing the selected item and keeping the selection on it.

(in-package #:orrery/tests)

(defun edit-keeping-selection (tree selection window history edit side)
  "TREE after (EDIT tree item SIDE), ITEM being the item SELECTION stands for,
and the selection of that item in the result: (values new-tree
new-selection). WINDOW is the focus and HISTORY the stored history SELECTION
was made under."
  (let* ((item (selected-item selection tree window history))
         (edited (funcall edit tree item side)))
    (values edited (selection-of item edited window history))))

(defun selections-through-edits (tree item window history edit sides)
  "ITEM selected in TREE, then edited by (EDIT tree item side) for each of
SIDES in turn, the selection kept on it each time: a list of
(tree . selection), one per edit, each selection made against its own tree."
  (let ((selection (selection-of item tree window history))
        (steps '()))
    (dolist (side sides (nreverse steps))
      (multiple-value-setq (tree selection)
        (edit-keeping-selection tree selection window history edit side))
      (push (cons tree selection) steps))))
