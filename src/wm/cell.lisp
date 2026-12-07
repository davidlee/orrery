(in-package #:orrery.wm)

;;; The cell: one tree and the plan last evaluated from it, and the minter
;;; that names the tree's containers. See design § Cell, manage sequence and
;;; appliers.
;;;
;;; The cell is given its minter when it is made and stamps every tree it
;;; stores: each container of a cell's tree carries an id from that minter.
;;;
;;; Writers are few by design. EDIT-TREE is the only writer of the tree.
;;; REPLAN and CELL-REMOVE-WINDOWS are the only writers of the plan.
;;; SET-HINT, TAKE-HINT and CELL-REMOVE-WINDOWS are the only writers of the
;;; insertion hint. Everything else reads CELL-TREE and CELL-PLAN; only the
;;; tests read CELL-HINT.

(defvar *rules* '(master-stack share-h share-v overlay tabbed)
  "The rules CYCLE-RULE steps through, in order; each names a function that
supplies a layout. A new cell's root container takes the first.")

(defun default-style ()
  "The style orrery starts with: an inner gap of 8, padding of 4 on every
side, a reserved ring 1 wide inside a reserved ring 2 wide, tab bars 22 high,
a selection outline 3 wide, a 13 pixel font, a first float box offset (16 16),
a float margin of 32 and a float shadow of ((3 6) \"#00000014\"). A matter of
taste: no test reads it."
  (make-style :inner-gap 8
              :padding '(4 4 4 4)
              :rings (list (make-ring :width 1 :focused "#fabd2f" :unfocused "#504945")
                           (make-ring :width 2 :focused "#d79921" :unfocused "#282828"))
              :bar-height 22
              :tab-focused '("#d79921" "#282828")
              :tab-active '("#504945" "#ebdbb2")
              :tab-inactive '("#282828" "#a89984")
              :selection-width 3
              :selection-colour "#83a598"
              :font-family "Hasklug Nerd Font Propo"
              :font-size 13
              :float-offset '(16 16)
              :float-margin 32
              :float-shadow '((3 6) "#00000014")))

(defvar *style* (default-style)
  "The style plans are evaluated with. PLAN-INPUTS reads it; a new value takes
effect at the next manage sequence.")

(defvar *cursor-theme* nil
  "The xcursor theme, (NAME . SIZE), such as (\"Adwaita\" . 24), or NIL to leave
river's default and the environment alone. A new value takes effect at the next
manage sequence (RECONCILE-CURSOR-THEMES) and in the environment of a client
SPAWN-ENVIRONMENT starts; river keeps the last theme sent until it restarts, so
setting NIL again does not restore its default.")

(defvar *new-window-policy* :after-focused
  "Where a new window enters the tree: :first or :last in the root container,
or :after-focused, after the focused window in its container (:last when
nothing is focused).")

(defstruct (cell (:conc-name cell-%)
                 (:predicate nil)
                 (:constructor make-cell
                     (&key (minter (error "A cell needs a minter."))
                           ((:tree tree-argument) (container (first *rules*)))
                           (plan (make-plan))
                      &aux (tree (stamp-ids tree-argument minter)))))
  "A tree whose every container carries an id from MINTER, the plan last
evaluated from it and an insertion hint. Read it with CELL-TREE and CELL-PLAN
\(the tests also read CELL-HINT); the writers are named in the header.

A tree enters a cell at two points only: as the tree it is made with, and as
the result of an EDIT-TREE function. At both it must meet two conditions:
each id is empty or came from this cell's minter, and no id is on two
containers of the tree. STAMP-IDS fills the empty ids and checks neither, so
a tree that breaks one is the caller's error; the result is wrong chrome, not
a failure: FIND-CONTAINER returns the first match, depth first, and two bars
with one key are reconciled as one. A speculative tree, such as a drop
preview recomputed per event, is not stored through EDIT-TREE: each store of
a tree with a new group mints an id and destroys and creates a tab bar."
  minter
  tree
  plan
  (hint nil))

(defun cell-tree (cell)
  "The tree of CELL."
  (cell-%tree cell))

(defun cell-plan (cell)
  "The plan last evaluated from CELL's tree: the stored plan, shared with the
cell, never to be modified."
  (cell-%plan cell))

(defun edit-tree (cell function)
  "Replace CELL's tree with the result of calling FUNCTION on it, stamped with
CELL's minter; return the new tree. The only writer of the tree."
  (setf (cell-%tree cell)
        (stamp-ids (funcall function (cell-%tree cell)) (cell-%minter cell))))

(defun cell-hint (cell)
  "The insertion hint of CELL (see HINT), or NIL."
  (cell-%hint cell))

(defun set-hint (cell target side)
  "Store a hint of TARGET and SIDE as CELL's insertion hint, replacing any;
return it."
  (setf (cell-%hint cell) (hint target side)))

(defun take-hint (cell)
  "Return CELL's insertion hint, or NIL, and clear it: a hint is used once."
  (shiftf (cell-%hint cell) nil))

(defun evaluate-cell (cell area history style)
  "The plan of CELL's tree in AREA with STYLE, where HISTORY is the focus
history, most recent first; the empty plan without an AREA, or after warning
when evaluation fails. Stores nothing."
  (if area
      (handler-case (evaluate (cell-%tree cell) area history style)
        (error (condition)
          (warn "orrery: evaluating the layout failed: ~A" condition)
          (make-plan)))
      (make-plan)))

(defstruct (zoom-inputs (:constructor make-zoom-inputs (requested-p output-rect))
                        (:copier nil))
  "What a plan's zoom is resolved from: REQUESTED-P answers whether a window's
client requests a zoom, and OUTPUT-RECT is the whole laid-out output, which a
fullscreen window covers. The constructor takes both and neither changes."
  (requested-p nil :read-only t)
  (output-rect nil :read-only t))

(defun replan (cell area history style &key zoom)
  "Store and return the plan of CELL's tree in AREA, as EVALUATE-CELL computes
it, shown with SHOW-ZOOM when :zoom, a ZOOM-INPUTS, is given (the zoom its
active window's marks and client requests resolve to); the rule plan otherwise. The stored plan is emptied
first, so a condition that escapes evaluation leaves it empty."
  (setf (cell-%plan cell) (make-plan))
  (setf (cell-%plan cell)
        (let ((plan (evaluate-cell cell area history style)))
          (if zoom
              (show-zoom plan
                         (zoom-inputs-requested-p zoom)
                         (zoom-inputs-output-rect zoom))
              plan))))

(defun cell-remove-windows (cell windows)
  "Drop the stale plan of CELL, clear its hint when the hint's target is among
WINDOWS, and remove WINDOWS from its tree. Windows not in the tree are ignored."
  (setf (cell-%plan cell) (make-plan))
  (let ((hint (cell-%hint cell)))
    (when (and hint (member (hint-target hint) windows))
      (setf (cell-%hint cell) nil)))
  (edit-tree cell (lambda (tree) (tree-remove-windows tree windows))))
