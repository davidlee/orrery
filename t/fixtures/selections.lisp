;;;; Selections made, read and kept through an edit of the selected item.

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

(defun row-history (window)
  "A stored history holding WINDOW, most recent first."
  (mru-raise nil window))

(defmacro with-run (((tree history selection) form anchor end &key stamped)
                    &body body)
  "Bind TREE to the tree of FORM (STAMPED, with STAMPED), HISTORY to a stored
history holding ANCHOR, and SELECTION to the run from ANCHOR to END, siblings
in TREE, focused at ANCHOR."
  (let ((window (gensym "ANCHOR")))
    `(let* ((,window ,anchor)
            (,tree (,(if stamped 'stamped 'tree-of) ,form))
            (,history (row-history ,window))
            (,selection (selection-of ,window ,tree ,window ,history ,end)))
       ,@body)))

(defun selection-at (window levels tree history &optional (extent 0))
  "A selection of WINDOW, LEVELS above it, its run EXTENT siblings from its
anchor, made in TREE under HISTORY."
  (let* ((item (nth levels (lineage tree window)))
         (items (orrery.model::sibling-items tree item))
         (from (position item items :test #'eq))
         (end (if from (nth (+ from extent) items) item)))
    (assert item () "~S is not ~D levels deep in the tree" window levels)
    (assert (and end (or from (zerop extent))) ()
            "~S at level ~D has no sibling ~D along" window levels extent)
    (selection-of item tree window history end)))

(defun selected-names (wm)
  "The names of the windows WM's first seat has selected."
  (mapcar #'window-proxy (run-command wm #'orrery.commands::selected-run-windows)))

(defparameter *tiled-selections*
  '(("a run" (share-h () :a :b :c :x) 2 (:a :b) (share-h () :a :b) (share-h () :c :x))
    ("a container" (share-h () (share-v () :a :b) :c :x) :container (:a :b)
     (share-v () :a :b) (share-h () :c :x))
    ("a run of all the root's children" (share-h () :a :b :c) 3 (:a :b :c)
     (share-h () :a :b :c) (share-h ())))
  "Each (LABEL TREE HOW SELECTED FLOAT LEFT): tiles; how SELECT-TILES selects some of them
from a; the names it selects; the float they make; the tiles left.")

(defun select-tiles (wm how)
  "Select, with the keyboard on the first of the tiles, the container above it
\(:CONTAINER), or a run of HOW tiles."
  (if (eq how :container)
      (select-up wm 1)
      (dotimes (step (1- how) wm)
        (run-command (if (zerop step) (started wm) wm) #'span-forward))))
