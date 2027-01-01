(in-package #:orrery.wm)

;;; The cell: one tree, the floating list beside it, the plan last evaluated
;;; from them, the camera the next plan is shown from, and the minter that names
;;; the tree's containers. See design §
;;; Cell, manage sequence and appliers.
;;;
;;; The cell is given its minter when it is made and stamps every tree it
;;; stores: each container of a cell's tree carries an id from that minter.
;;;
;;; Writers are few by design. EDIT-TREE and STORE-EDITED-TREES are the only
;;; writers of the tree, and both store only stamped trees; storing any tree, the
;;; one held included, ends the root's following of the default rule
;;; (FOLLOW-DEFAULT-RULE). EDIT-FLOATING is the only writer of the floating list,
;;; so it is where a window that stops floating remembers its box; its users are
;;; FLOAT-ITEM, UNFLOAT-ITEM, ADD-FLOATING, CELL-REMOVE-WINDOWS,
;;; CELL-REMOVE-FLOATS, FLOATING-BOX's setf, EDIT-HOLDING-TREE and
;;; EDIT-MARKS on a float, and STORE-CONTENTS, when a display goes or returns.
;;; REPLAN and EXPECT-DEPARTURE are the only writers of the
;;; plan, and REPLAN the only writer of the camera stored beside it. SET-HINT,
;;; TAKE-HINT, CLEAR-HINT and EXPECT-DEPARTURE are the only writers of the insertion
;;; hint. The setfs of CELL-GUESTS and CELL-DISPLACEMENT are the only writers of those two.
;;; Everything else reads CELL-TREE, the floating list through CELL-FLOATING,
;;; CELL-PLAN and CELL-CAMERA; PENDING-SPLIT alone reads CELL-HINT, but for the tests.

;; REMEMBER-BOX is defined in wm.lisp, after this file; declaring it here keeps
;; the call below free of undefined-function warnings.
(declaim (ftype (function (t t) t) remember-box))

(defvar *rules* '(master-stack share-h share-v overlay tabbed accordion)
  "The rules CYCLE-RULE steps through, in order; each names a function that
supplies a layout.")

(defvar *default-rule* 'master-stack
  "The rule a new cell's root container takes. Any rule will do, one that is
root-only included. The first context and the pinned one, when no saved state
replaces them, take the value the init file leaves, unless it edited their root
\(FOLLOW-DEFAULT-RULE).")

(defun default-style ()
  "The style orrery starts with: an inner gap of 8, padding of 4 on every
side, an unreserved ring 1 wide inside an unreserved ring 2 wide, bars 20 high
with a 1px border, a 1px inner border, ordinary titles off, one palette for tabs and bars, a
selection outline 3 wide, a nearly opaque strip 20 wide for a pending split, a 13
pixel font, a first float box offset (16 16), a
float margin of 32 and a float shadow of ((3 6) \"#00000014\"). A matter of
taste: no test reads it."
  (make-style :inner-gap 8
              :padding '(4 4 4 4)
              :rings (list (make-ring :width 1 :reserved-p nil
                                      :focused "#fabd2f" :unfocused "#504945")
                           (make-ring :width 2 :reserved-p nil
                                      :focused "#d79921" :unfocused "#282828"))
              :bar-height 20
              :tab-focused '("#d79921" "#282828")
              :tab-active '("#504945" "#ebdbb2")
              :tab-inactive '("#282828" "#a89984")
              :bar-focused '("#d79921" "#282828")
              :bar-active '("#504945" "#ebdbb2")
              :bar-inactive '("#282828" "#a89984")
              :bar-border "#a89984"
              :inner-border '(:width 1 :focused "#a89984" :unfocused "#504945")
              :selection-width 3
              :selection-colour "#83a598"
              :split-width 20
              :split-colour "#8ec07cdd"
              :font-family "Hasklug Nerd Font Propo"
              :font-size 13
              :float-offset '(16 16)
              :float-margin 32
              :float-shadow '((3 6) "#00000014")))

(defvar *style* (default-style)
  "The global style: what plans are evaluated with, less what a context has its own
value for (CONTEXT-STYLE). A new value takes effect at the next manage sequence.")

(defvar *cursor-theme* nil
  "The xcursor theme, (NAME . SIZE), such as (\"Adwaita\" . 24), or NIL to leave
river's default and the environment alone. A new value takes effect at the next
manage sequence (RECONCILE-CURSOR-THEMES) and in the environment of a client
SPAWN-ENVIRONMENT starts; river keeps the last theme sent until it restarts, so
setting NIL again does not restore its default.")

(defvar *new-window-policy* :after-focused
  "Where a new window enters the tree: :first or :last in the root container,
:after-focused, after the focused window in its container (:last when nothing
is focused), or :first-in-focused, first in the container holding the focused
window (the master, in a master-stack; :first when nothing is focused).")

(defstruct (cell (:conc-name cell-%)
                 (:predicate nil)
                 (:constructor make-cell
                     (&key (minter (error "A cell needs a minter."))
                           ((:tree tree-argument) (container *default-rule*))
                           (floating '())
                           (plan (make-plan))
                           (camera (origin-camera))
                      &aux (tree (stamp-ids tree-argument minter)))))
  "A tree whose every container carries an id from MINTER, its floating list
\(CHILD in floated order, empty unless the cell is made with one), the plan last
evaluated from them, the camera its next plan is shown from, an insertion hint, and
what it owes to and had before displays that went (CELL-GUESTS, CELL-DISPLACEMENT).
Read it with CELL-TREE, CELL-PLAN and CELL-CAMERA (the tests also read CELL-HINT); the
writers are named in the header.

A tree enters a cell at two points only: as the tree it is made with, and as
the result of an EDITED-TREE function (the one whose result EDIT-TREE and
STORE-EDITED-TREES store). At both it must meet two conditions: each id is
empty or came from the WM's minter, and no id is on two containers of the
tree. STAMP-IDS fills the empty ids and checks neither, so
a tree that breaks one is the caller's error; the result is wrong chrome, not
a failure: FIND-CONTAINER returns the first match, depth first, and two bars
with one key are reconciled as one. A speculative tree, such as a drop
preview recomputed per event, is not stored through EDIT-TREE: each store of
a tree with a new group mints an id and destroys and creates a tab bar."
  minter
  tree
  (floating '())
  plan
  (camera (origin-camera))
  (hint nil)
  ;; what the cell owes to displays that are away: a list of GUEST, replaced whole
  (guests '() :type list)
  ;; what the cell had when its own display went, or nil; no membership
  (displacement nil :type (or null displacement))
  ;; the last shown tree and what it was made from; only REMEMBERED-TREE uses it
  (shown nil)
  ;; true while TAKE-DEFAULT-RULE is still to give the root the default rule
  (follows-default-p nil))

(define-owned-slots cell
  :conc-name "CELL-%"
  :owned (tree floating plan camera hint guests displacement follows-default-p)
  :excluded ((minter :e5) (shown :e4)))

(defun cell-tree (cell)
  "The tree of CELL."
  (cell-%tree cell))

(defun cell-plan (cell)
  "The plan last evaluated from CELL's tree and floating list: the stored plan,
shared with the cell, never to be modified."
  (cell-%plan cell))

(defun cell-camera (cell)
  "The camera the cell's next plan is shown from: the camera of the last plan
REPLAN stored that had one, the origin camera until then. Only REPLAN writes
it."
  (cell-%camera cell))

(defun cell-guests (cell)
  "The guests of CELL: what it owes to displays that are away, a GUEST for each leaf
owed to one. Shared with the cell, never to be modified."
  (cell-%guests cell))

(defun (setf cell-guests) (guests cell)
  "Replace CELL's guests with GUESTS, a list of GUEST; return it."
  (setf (cell-%guests cell) guests))

(defun cell-displacement (cell)
  "The DISPLACEMENT of CELL, what it had when its display went, or NIL. CELL holds none
of its windows: what asks which cells hold a window does not look here."
  (cell-%displacement cell))

(defun (setf cell-displacement) (displacement cell)
  "Replace CELL's displacement with DISPLACEMENT, or NIL for none; return it."
  (setf (cell-%displacement cell) displacement))

(defun remembered-tree (cell sources make)
  "The shown tree CELL last made, when it was made from SOURCES, a list compared item by
item with EQ; else the result of calling MAKE, remembered with SOURCES. So the same
sources answer the same tree, which is how PLAN-CURRENT-P knows a plan."
  (destructuring-bind (&optional old-sources . tree) (cell-%shown cell)
    (if (and tree (same-members-p sources old-sources))
        tree
        (let ((tree (funcall make)))
          (setf (cell-%shown cell) (cons sources tree))
          tree))))

(defun edited-tree (cell function)
  "The tree EDIT-TREE would store: FUNCTION of CELL's tree, stamped with
CELL's minter. Stores nothing."
  (stamp-ids (funcall function (cell-%tree cell)) (cell-%minter cell)))

(defun edit-tree (cell function)
  "Replace CELL's tree with EDITED-TREE's result for FUNCTION; return the new
tree. One of the two writers of the tree."
  (let ((tree (edited-tree cell function)))
    (setf (cell-%follows-default-p cell) nil
          (cell-%tree cell) tree)))

(defun store-edited-trees (cell tree other-cell other-tree)
  "Store TREE in CELL and OTHER-TREE in OTHER-CELL, each the tree EDITED-TREE
returned for its cell. Slot writes and nothing else: no call that can signal
comes between them: both cells' types are checked on entry, before the first."
  (declare (type cell cell other-cell))
  (setf (cell-%follows-default-p cell) nil
        (cell-%follows-default-p other-cell) nil
        (cell-%tree cell) tree
        (cell-%tree other-cell) other-tree))

(defun follow-default-rule (cell)
  "Have TAKE-DEFAULT-RULE give CELL's root the default rule of that moment,
unless a tree is stored in CELL first."
  (setf (cell-%follows-default-p cell) t))

(defun take-default-rule (cell)
  "Give the root of a CELL that follows the default rule *DEFAULT-RULE*; it
follows no longer. Any other cell is left alone."
  (when (cell-%follows-default-p cell)
    (edit-tree cell (lambda (tree) (container-with-rule tree *default-rule*)))))

(defun edit-floating (cell function)
  "Replace CELL's floating list with the result of calling FUNCTION on it, each entry
settled (SETTLED-ENTRY) and its containers stamped with CELL's minter; return the new
list. An entry no edit changed comes back EQ: SETTLED-ENTRY, NORMALISE-CHILD and
STAMP-CHILD each return their argument when nothing changes, so a `:grow` drag in a
floating container stays live only while its float's tree is EQ the one it wrote
(DRAG-LIVE-P). Each window that floated alone there and no longer does remembers the
box it had \(REMEMBER-BOX). The only writer of the floating list."
  (let* ((old (cell-%floating cell))
         (new (loop for entry in (funcall function old)
                    for settled = (settled-entry entry)
                    when settled collect (stamp-child settled (cell-%minter cell)))))
    (setf (cell-%floating cell) new)
    (dolist (entry old new)
      (let ((item (child-item entry)))
        (unless (or (container-p item) (floating-entry new item))
          (remember-box item (child-box entry)))))))

(defun cell-remove-floats (cell)
  "Empty CELL's floating list: what its windows remember of it is their boxes."
  (edit-floating cell (constantly '())))

(defun store-collections (cell tree floating)
  "Store TREE and FLOATING as CELL's tree and floating list, through EDIT-TREE
and EDIT-FLOATING, writing each only when it is not the one CELL holds: an edit
of one collection leaves the other the same object."
  (unless (eq tree (cell-tree cell))
    (edit-tree cell (constantly tree)))
  (unless (eq floating (cell-%floating cell))
    (edit-floating cell (constantly floating))))

(defun floating-box (cell window)
  "The box of CELL's float that holds WINDOW, a rect of fractions, or NIL when it does
not float there."
  (floating-window-box (cell-%floating cell) window))

(defun (setf floating-box) (box cell window)
  "Put CELL's float that holds WINDOW in BOX; return BOX. Nothing when it does not
float there: a float is made with its box (FLOAT-ITEM, ADD-FLOATING)."
  (store-collections cell (cell-tree cell)
                     (with-entry (cell-%floating cell) window
                       (lambda (entry) (child-with entry :box box))))
  box)

(defun forest-windows (forest)
  "The windows of FOREST, (tree . floating): the tree's in tree order, then the floating
windows in stored order."
  (append (tree-windows (car forest)) (floating-windows (cdr forest))))

(defun cell-windows (cell)
  "The FOREST-WINDOWS CELL stores. Those an embed shows are its home's, not CELL's."
  (forest-windows (cell-forest cell)))

(defun cell-suppressed-windows (cell)
  "The windows of CELL that are minimised or inside a minimised container
(SUPPRESSED-WINDOWS)."
  (suppressed-windows (cell-tree cell) (cell-%floating cell)))

(defun cell-holds-window-p (cell window)
  "True when WINDOW is a member of CELL: a leaf of its tree or of a float. A cell holds
a window at most once (invariant 1), so membership is the whole test. Nothing here
recurses (see TREE-WINDOWS): it runs in PUBLISH-STATE, in MANAGE's cleanup, where a
second walk of the stack after one exhaustion would be fatal."
  (and (member window (cell-windows cell) :test #'eq) t))

(defun float-item (cell item box)
  "Float ITEM, a window, a container or a list of siblings, in CELL as one float in BOX, a
rect of fractions: move it from the tree to the end of the floating list (FLOATED).
Nothing when the tree does not hold ITEM."
  (check-type box rect)
  (multiple-value-bind (tree floating)
      (floated (cell-tree cell) (cell-%floating cell) item box)
    (store-collections cell tree floating)))

(defun unfloat-item (cell item tree-position)
  "Tile ITEM, a whole float of CELL or an item inside one: move it to TREE-POSITION with
its marks (UNFLOATED). Nothing when ITEM does not float."
  (multiple-value-bind (tree floating)
      (unfloated (cell-tree cell) (cell-%floating cell) item tree-position)
    (store-collections cell tree floating)))

(defun add-floating (cell child)
  "Append CHILD, which holds a window or a container, to CELL's floating list. CHILD
must have a box; the caller ensures CELL does not already hold any window in it
\(invariant 1)."
  (unless (child-box child)
    (error "orrery: ~A has no box to float in." (child-item child)))
  (edit-floating cell (lambda (floating) (append floating (list child)))))

(defun edit-marks (cell window function)
  "Replace the marks of WINDOW's occurrence in CELL by FUNCTION of them, in
whichever collection holds it; WINDOW may be a container. Nothing
when CELL does not hold WINDOW."
  (multiple-value-bind (tree floating)
      (with-occurrence-marks (cell-tree cell) (cell-%floating cell)
                             window function)
    (store-collections cell tree floating)))

(defun cell-floating (cell)
  "CELL's floating list: its children, in stored order. Shared with the cell,
never to be modified."
  (cell-%floating cell))

(defun cell-forest (cell)
  "CELL's forest as it is stored: the pair (tree . floating) of its tree and floating
list. A plan is evaluated from SHOWN-FOREST."
  (cons (cell-tree cell) (cell-%floating cell)))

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

(defun clear-hint (cell windows)
  "Clear CELL's insertion hint when its target is among WINDOWS: a hint names a
tile, and WINDOWS have left the tiles."
  (let ((hint (cell-%hint cell)))
    (when (and hint (member (hint-target hint) windows))
      (setf (cell-%hint cell) nil))))

(defun evaluate-cell (inputs)
  "The SHOWN-PLAN of INPUTS, a cell's PLAN-INPUTS: the empty plan when they have
no area, which is no failure. A failing evaluation signals. Stores nothing."
  (if (plan-inputs-area inputs)
      (shown-plan inputs)
      (make-plan)))

(defun clear-plan (cell)
  "Store the empty plan in CELL and return it; CELL keeps its camera."
  (setf (cell-%plan cell) (make-plan)))

(defun replan (cell inputs)
  "Store in CELL and return the plan EVALUATE-CELL makes of INPUTS, CELL's
PLAN-INPUTS. The stored plan is emptied first, so a condition that escapes
evaluation leaves it empty and the camera the cell had. Then, when the plan has
a camera, it is stored in the cell."
  (clear-plan cell)
  (let* ((plan (evaluate-cell inputs))
         (shown-camera (plan-camera plan)))
    (when shown-camera
      (setf (cell-%camera cell) shown-camera))
    (setf (cell-%plan cell) plan)))

(defun expect-departure (cell windows)
  "Drop CELL's stale plan and clear its hint when the hint's target is among
WINDOWS, which are about to leave its tiles."
  (clear-plan cell)
  (clear-hint cell windows))

(defun cell-remove-windows (cell windows)
  "Drop the stale plan of CELL, clear its hint when the hint's target is among
WINDOWS, and remove WINDOWS from its tree and floating list, writing each only
when it changed. Windows the cell does not hold are ignored."
  (expect-departure cell windows)
  (multiple-value-bind (tree floating)
      (without-windows (cell-tree cell) (cell-%floating cell) windows)
    (store-collections cell tree floating)))
