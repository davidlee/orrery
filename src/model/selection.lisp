;;;; Seat selection: a seat's selection, the resolver that maps it to a
;;;; lineage, its run of siblings, raise, lower and extend, acting through it,
;;;; and the outline's input.
;;;;
;;;; A selection is a value: every function takes the stored one and returns a
;;;; new one, and only this file reads the struct's slots (DEC-064). Its level
;;;; is how many levels above the seat's focus it stands for, 0 being the
;;;; window itself. Its extent is the signed count of siblings from the item it
;;;; stands for, its anchor, to the far end of its run; 0 is a run of one. See
;;;; design § Representation and resolver.
;;;;
;;;; Two kinds of edit keep a selection, each in the way its edit allows
;;;; (design § The selected item and the kept selection). A container edit acts
;;;; on the container the selection stands for and lowers its level by the
;;;; levels the edit removed from the focus's lineage (EDIT-THROUGH-SELECTION);
;;;; an item edit acts on the item and finds it again in the new tree
;;;; (SELECTION-OF, DEC-176).

(in-package #:orrery.model)

(defstruct (seat-selection (:constructor make-seat-selection
                                (window levels tree history &optional (extent 0)))
                           (:copier nil) (:predicate nil))
  "A seat selection: WINDOW, the selection's window; LEVELS, how many levels
above it, 0 being the window; TREE, the cell tree and HISTORY, the seat's
stored focus history, it was made or last acted under; EXTENT, the signed
count of siblings from its anchor to the run's far end, 0 being a run of one.
Immutable. Read only in this file (DEC-064)."
  (window nil :read-only t)
  (levels 0 :type (integer 0) :read-only t)
  (tree nil :read-only t)
  (history nil :read-only t)
  (extent 0 :type integer :read-only t))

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

(defun selection-extent (selection tree focus history)
  "The extent SELECTION resolves to in TREE for FOCUS under HISTORY: the signed
count of siblings from its anchor to its run's far end, or 0 when it does not
apply (see SELECTION-APPLIES-P)."
  (if (selection-applies-p selection tree focus history)
      (seat-selection-extent selection)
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
TREE under HISTORY, naming FOCUS and carrying no run. SELECTION itself when
FOCUS is nil or not in TREE."
  (moved-selection selection tree focus history 1))

(defun shrunk-selection (selection tree focus history)
  "SELECTION's run shrunk to its anchor, its level kept; SELECTION itself when
it is already one item."
  (if (zerop (selection-extent selection tree focus history))
      selection
      (moved-selection selection tree focus history 0)))

(defun lower-selection (selection tree focus history)
  "A run of several shrunk to its anchor, else the selection one level below
SELECTION's, floored at FOCUS, made in TREE under HISTORY, naming FOCUS.
SELECTION itself when there is no run to shrink and FOCUS is nil or not in
TREE."
  (if (zerop (selection-extent selection tree focus history))
      (moved-selection selection tree focus history -1)
      (shrunk-selection selection tree focus history)))

;;; The outline's input: what the selection stands for

(defun outlined-container (selection tree focus history)
  "The container SELECTION stands for in TREE when it is a container, level 1
or above; nil at level 0, when void, or without a FOCUS in TREE."
  (let ((container (first (selected-lineage selection tree focus history))))
    (and focus
         (plusp (selection-level selection tree focus history))
         (container-p container)
         container)))

;;; The selected item, its run and the selection of an item

(defun selected-item (selection tree focus history)
  "The item SELECTION stands for in TREE: the outlined container, else FOCUS
(nil without one). The anchor of its run."
  (or (outlined-container selection tree focus history) focus))

(defun sibling-items (tree item)
  "The items of the container holding ITEM in TREE, in order, ITEM among them;
nil when none holds it."
  (mapcar #'child-item (sibling-children tree item)))

(defun selected-items (selection tree focus history)
  "The run of siblings SELECTION stands for in TREE, given FOCUS and HISTORY,
in sibling order: one item when its extent is 0, nil when there is no item."
  (let ((item (selected-item selection tree focus history))
        (extent (selection-extent selection tree focus history)))
    (cond ((null item) '())
          ((zerop extent) (list item))
          (t (let* ((items (sibling-items tree item))
                    (from (position item items :test #'eq))
                    (to (+ from extent)))
               (subseq items (min from to) (1+ (max from to))))))))

(defun extended-selection (selection tree focus history direction)
  "SELECTION with its run's far end moved one sibling DIRECTION (:next or
:previous) in TREE, given FOCUS and HISTORY; a void selection starts from
FOCUS. SELECTION itself where the far end cannot move: a run does not wrap, and
the root has no siblings."
  (let* ((item (selected-item selection tree focus history))
         (items (sibling-items tree item))
         (from (position item items :test #'eq))
         (extent (+ (selection-extent selection tree focus history)
                    (ecase direction (:next 1) (:previous -1)))))
    (if (and from (< -1 (+ from extent) (length items)))
        (make-seat-selection focus (selection-level selection tree focus history)
                             tree history extent)
        selection)))

(defun selection-of (item tree window history &optional (end item))
  "The selection that stands for ITEM, WINDOW or a container holding it, in
TREE under HISTORY: WINDOW at ITEM's place on its lineage, with the run from
ITEM to END when END is its sibling in TREE. Nil when ITEM is not on WINDOW's
lineage."
  (let* ((level (position item (lineage tree window) :test #'eq))
         (items (sibling-items tree item))
         (to (position end items :test #'eq)))
    (and level
         (make-seat-selection window level tree history
                              (if to
                                  (- to (position item items :test #'eq))
                                  0)))))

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

;;; Keeping a run through a container edit

(defun kept-run (selection tree new-tree focus history)
  "The selection to keep when an edit of the container holding SELECTION's run
took TREE to NEW-TREE: the run, when its ends still bound the same items there,
else its anchor."
  (let* ((run (selected-items selection tree focus history))
         (anchor (selected-item selection tree focus history))
         (end (if (eq anchor (first run)) (first (last run)) (first run)))
         (kept (selection-of anchor new-tree focus history end)))
    (cond ((null kept)
           (selection-after-edit selection tree new-tree focus history))
          ((null (set-exclusive-or run (selected-items kept new-tree focus history)))
           kept)
          (t (selection-of anchor new-tree focus history)))))

(defun edit-through-selection (selection tree focus history fn &optional predicate)
  "Apply FN, a container-to-container function, to the container SELECTION
stands for in TREE: a selected container itself, or the container holding a
selected window. With a run of several, the target is the container holding
the run, and the kept selection is the run still, or its anchor when the edit
parted it (KEPT-RUN). With PREDICATE, a container predicate, apply
it to the first container of that lineage, from the selected level up, that
satisfies it. Returns (values new-tree new-selection). NEW-TREE is normalised.
Without a run, NEW-SELECTION names FOCUS, stores NEW-TREE and HISTORY, and
lowers its level by the number of levels the edit removed from FOCUS's lineage,
floored at 0. TREE and SELECTION unchanged when the resolver gives nil or
PREDICATE matches nothing; NEW-SELECTION is nil without a FOCUS."
  (let* ((run-p (rest (selected-items selection tree focus history)))
         (lineage (selected-lineage selection tree focus history))
         (lineage (if run-p (rest lineage) lineage))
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
                  (funcall (if run-p #'kept-run #'selection-after-edit)
                           selection tree new-tree focus history)))
        (values tree selection))))

(defun selection-in-tree (selection tree)
  "SELECTION standing against TREE, the tree the cell stored after the edit the
selection was made by: an edit's result is stamped, and stamping a tree that
gained a container hands the cell a copy, so a selection made against the
result would never apply (RSK-011). SELECTION's level and extent are already
the edit's, and stamping keeps the tree's shape, so only its tree is stale.
SELECTION itself when it stands against TREE already; NIL when SELECTION is."
  (and selection
       (if (eq tree (seat-selection-tree selection))
           selection
           (make-seat-selection (seat-selection-window selection)
                                (seat-selection-levels selection)
                                tree
                                (seat-selection-history selection)
                                (seat-selection-extent selection)))))

;;; Unwrapping the selected container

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

(defun arrived-selection (windows tree window history)
  "The selection that stands for the item WINDOWS arrived in TREE as, through
WINDOW, under HISTORY: the outermost container below the root, on WINDOW's
lineage, whose windows are all among WINDOWS. Nil when there is none."
  (let ((item (find-if (lambda (item)
                         (and (container-p item)
                              (subsetp (tree-windows item) windows)))
                       (reverse (butlast (lineage tree window))))))
    (and item (selection-of item tree window history))))

;;; Grouping a run

(defun group-selection (selection tree focus history rule)
  "Group the items SELECTION's run covers in TREE under RULE, given FOCUS and
HISTORY: (values new-tree kept), KEPT the selection standing for the new
container, with extent 0. (values tree selection), the same objects, when the
run holds fewer than two items or is already grouped."
  (let ((items (selected-items selection tree focus history)))
    (if (rest items)
        (let* ((member (first items))   ; a run is contiguous: any member will do
               (grouped (tree-group tree member items rule)))
          (if (eq grouped tree)
              (values tree selection)
              (values grouped
                      (selection-of (second (lineage grouped member)) grouped
                                    focus history))))
        (values tree selection))))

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
