;;;; Seat selection: a seat's selection, the resolver that maps it to a
;;;; lineage, raise and lower, acting through it, and the outline's input.
;;;;
;;;; A selection is a value: every function takes the stored one and returns a
;;;; new one, and only this file reads the struct's slots (DEC-064). Its level
;;;; is how many levels above the seat's focus it stands for, 0 being the
;;;; window itself. See design § Representation and resolver.
;;;;
;;;; Two kinds of edit keep a selection, each in the way its edit allows
;;;; (design § The selected item and the kept selection). A container edit acts
;;;; on the container the selection stands for and lowers its level by the
;;;; levels the edit removed from the focus's lineage (EDIT-THROUGH-SELECTION);
;;;; an item edit acts on the item and finds it again in the new tree
;;;; (SELECTION-OF, DEC-176).

(in-package #:orrery.model)

(defstruct (seat-selection (:constructor make-seat-selection
                                (window levels tree history))
                           (:copier nil) (:predicate nil))
  "A seat selection: WINDOW, the selection's window; LEVELS, how many levels
above it, 0 being the window; TREE, the cell tree and HISTORY, the seat's
stored focus history, it was made or last acted under. Immutable. Read only in
this file (DEC-064)."
  (window nil :read-only t)
  (levels 0 :type (integer 0) :read-only t)
  (tree nil :read-only t)
  (history nil :read-only t))

;;; The level a selection stands for

(defun selection-applies-p (selection tree focus history)
  "True when SELECTION, made or last acted under some tree and history, still
stands in TREE for FOCUS: its window is FOCUS, its tree is TREE and its history
is HISTORY, the seat's stored one. The one identity guard: what a selection
stands for is stale the moment any of the three moves."
  (and selection
       (eq focus (seat-selection-window selection))
       (eq tree (seat-selection-tree selection))
       (eq history (seat-selection-history selection))
       t))

(defun selection-level (selection tree focus history)
  "The level SELECTION resolves to in TREE for FOCUS under HISTORY: the level
it stores when it applies (see SELECTED-LINEAGE), otherwise 0."
  (if (selection-applies-p selection tree focus history)
      (seat-selection-levels selection)
      0))

;;; The resolver

(defun selected-lineage (selection tree focus history)
  "The lineage in TREE of what SELECTION stands for, given FOCUS and HISTORY:
FOCUS's lineage from the selected level up. The level is SELECTION's when it
applies (see SELECTION-APPLIES-P); otherwise 0. TREE's lineage, (TREE), without
a FOCUS; nil when FOCUS is not in TREE."
  (if focus
      (let ((lineage (lineage tree focus)))
        (and lineage
             (nthcdr (selection-level selection tree focus history) lineage)))
      (list tree)))

;;; Raise and lower

(defun moved-selection (selection tree focus history delta)
  "The selection DELTA levels from SELECTION's in TREE under HISTORY, naming
FOCUS and clamped to the root; SELECTION itself when FOCUS is nil or not in
TREE."
  (let ((lineage (lineage tree focus)))
    (if lineage
        (make-seat-selection
         focus
         (min (1- (length lineage))
              (max 0 (+ delta (selection-level selection tree focus history))))
         tree history)
        selection)))

(defun raise-selection (selection tree focus history)
  "The selection one level above SELECTION's, clamped at the root, made in
TREE under HISTORY, naming FOCUS. SELECTION itself when FOCUS is nil or not in
TREE."
  (moved-selection selection tree focus history 1))

(defun lower-selection (selection tree focus history)
  "The selection one level below SELECTION's, floored at FOCUS, made in TREE
under HISTORY, naming FOCUS. SELECTION itself when FOCUS is nil or not in
TREE."
  (moved-selection selection tree focus history -1))

;;; Acting through the selection

(defun selection-shortening (old-tree new-tree focus)
  "How many levels the edit from OLD-TREE to NEW-TREE removed from FOCUS's
lineage: the difference in their lengths."
  (- (length (lineage old-tree focus))
     (length (lineage new-tree focus))))

(defun selection-after-edit (selection tree new-tree focus history &optional (levels 0))
  "The selection to keep when an edit took TREE to NEW-TREE: FOCUS's selection,
LEVELS above SELECTION's before the edit, lowered by the levels the edit
removed from FOCUS's lineage, floored at 0, in NEW-TREE under HISTORY. Nil
without FOCUS."
  (and focus
       (make-seat-selection
        focus
        (max 0 (- (+ (selection-level selection tree focus history) levels)
                  (selection-shortening tree new-tree focus)))
        new-tree history)))

(defun edit-through-selection (selection tree focus history fn &optional predicate)
  "Apply FN, a container-to-container function, to the container SELECTION
stands for in TREE: a selected container itself, or the container holding a
selected window. With PREDICATE, a container predicate, apply it to the first
container of that lineage, from the selected level up, that satisfies it.
Returns (values new-tree new-selection). NEW-TREE is normalised.
NEW-SELECTION names FOCUS, stores NEW-TREE and HISTORY, and lowers its level by
the number of levels the edit removed from FOCUS's lineage, floored at 0. TREE
and SELECTION unchanged when the resolver gives nil or PREDICATE matches
nothing; NEW-SELECTION is nil without a FOCUS."
  (let* ((lineage (selected-lineage selection tree focus history))
         (target (and lineage
                      (if predicate
                          (member-if (lambda (item)
                                       (and (container-p item)
                                            (funcall predicate item)))
                                     lineage)
                          (if (container-p (first lineage))
                              lineage
                              (rest lineage))))))
    (if target
        (let ((new-tree (edit-lineage target fn)))
          (values new-tree
                  (selection-after-edit selection tree new-tree focus history)))
        (values tree selection))))

(defun selection-in-tree (selection tree)
  "SELECTION standing against TREE, the tree the cell stored after the edit the
selection was made by: an edit's result is stamped, and stamping a tree that
gained a container hands the cell a copy, so a selection made against the
result would never apply (RSK-011). SELECTION's level is already the edit's,
and stamping keeps the tree's shape, so only its tree is stale. SELECTION
itself when it stands against TREE already; NIL when SELECTION is."
  (and selection
       (if (eq tree (seat-selection-tree selection))
           selection
           (make-seat-selection (seat-selection-window selection)
                                (seat-selection-levels selection)
                                tree
                                (seat-selection-history selection)))))

;;; The outline's input

(defun outlined-container (selection tree focus history)
  "The container SELECTION stands for in TREE when it is a container, level 1
or above; nil at level 0, when void, or without a FOCUS in TREE."
  (let ((container (first (selected-lineage selection tree focus history))))
    (and focus
         (plusp (selection-level selection tree focus history))
         (container-p container)
         container)))

(defun selection-after-unwrap (selection tree new-tree focus history)
  "Select the unwrapped container's parent or its replacement after
normalisation. It sits just below the nearest surviving ancestor above the
old parent. Use container ids so a collapse above the parent cannot move the
selection further down."
  (let* ((above-parent (cddr (selected-lineage selection tree focus history)))
         (ids (remove nil (mapcar #'container-id above-parent)))
         (path (lineage new-tree focus))
         (level (position-if (lambda (container)
                               (member (container-id container) ids :test #'equal))
                             (rest path))))
    (cond (level (make-seat-selection focus level new-tree history))
          ((null above-parent) (make-seat-selection focus (1- (length path))
                                                    new-tree history))
          (t (selection-after-edit selection tree new-tree focus history 1)))))

(defun unwrap-selection (selection tree focus history)
  "Unwrap the outlined container and select its parent or the parent's
replacement. Returns (values new-tree new-selection stop), STOP being
TREE-UNWRAP's reason when nothing changed. TREE and SELECTION are unchanged
on a stop and when no container is outlined."
  (let ((container (outlined-container selection tree focus history)))
    (if container
        (multiple-value-bind (new-tree stop)
            (tree-unwrap tree container)
          (if stop
              (values tree selection stop)
              (values new-tree
                      (selection-after-unwrap selection tree new-tree focus history)
                      nil)))
        (values tree selection nil))))

;;; The selected item and the selection of an item

(defun selected-item (selection tree focus history)
  "The item SELECTION stands for in TREE: the outlined container, else FOCUS
(nil without one)."
  (or (outlined-container selection tree focus history) focus))

(defun selection-of (item tree window history)
  "The selection that stands for ITEM, WINDOW or a container holding it, in
TREE under HISTORY: WINDOW at ITEM's place on its lineage. Nil when ITEM is
not on WINDOW's lineage."
  (let ((level (position item (lineage tree window) :test #'eq)))
    (and level (make-seat-selection window level tree history))))

(defun arrived-selection (windows tree window history)
  "The selection that stands for the item WINDOWS arrived in TREE as, through
WINDOW, under HISTORY: the outermost container below the root, on WINDOW's
lineage, whose windows are all among WINDOWS. Nil when there is none."
  (let ((item (find-if (lambda (item)
                         (and (container-p item)
                              (subsetp (tree-windows item) windows)))
                       (reverse (butlast (lineage tree window))))))
    (and item (selection-of item tree window history))))

;;; The sibling step

(defun sibling-step (selection tree focus history windows direction)
  "The DIRECTION sibling of the item SELECTION stands for in TREE, and the
window to focus in it: (values sibling window). SELECTION applies under FOCUS
and HISTORY, the seat's stored history; WINDOWS, the windows the seat has
focused in the cell, most recent first, pick the window. Nil when there is no
selected item, it is the root or an only child, or the sibling holds no
window."
  (let* ((item (selected-item selection tree focus history))
         (sibling (and item (tree-sibling tree item direction)))
         (window (and sibling (recent-window sibling windows))))
    (and window (values sibling window))))
