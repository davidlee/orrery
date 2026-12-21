;;;; Seat selection: a seat's selection, the resolver that maps it to a
;;;; lineage, its run of siblings, raise, lower and extend, acting through it,
;;;; and the outline's input.
;;;;
;;;; A selection is a value: every function takes the stored one and returns a
;;;; new one, and only this file reads the struct's slots (DEC-064). Its item is
;;;; its anchor: the window itself or a container holding it, an object of the
;;;; tree it was made under. Its extent is the signed count of siblings from
;;;; that anchor to the far end of its run; 0 is a run of one. See design
;;;; § Representation and resolver.
;;;;
;;;; Two kinds of edit keep a selection, each in the way its edit allows
;;;; (design § The selected item and the kept selection). A container edit acts
;;;; on the container the selection stands for and keeps the item, or what took
;;;; its place (ITEM-AFTER-EDIT, DEC-277); for a run of several it acts on the
;;;; container holding the run, and keeps the run where it can
;;;; (EDIT-THROUGH-SELECTION, KEPT-RUN-SELECTION). An item edit acts on the
;;;; item, or on the run as one item, and finds it again in the new tree
;;;; (EDIT-RUN, REFOUND-SELECTION, DEC-176).

(in-package #:orrery.model)

(defstruct (seat-selection (:constructor make-seat-selection
                                (window item tree history &optional (extent 0)))
                           (:copier nil) (:predicate nil))
  "A seat selection: WINDOW, the selection's window; ITEM, its anchor, WINDOW
or a container holding it, an object in TREE; TREE, the cell tree and HISTORY,
the seat's stored focus history, it was made or last acted under; EXTENT, the
signed count of siblings from ITEM to the run's far end, 0 being a run of one.
Immutable. Read only in this file (DEC-064)."
  (window nil :read-only t)
  (item nil :read-only t)
  (tree nil :read-only t)
  (history nil :read-only t)
  (extent 0 :type integer :read-only t))

;;; The level a selection stands for

(defun selection-applies-p (selection tree focus history)
  "True when SELECTION, made or last acted under some tree and history, still
stands in TREE for FOCUS: its window is FOCUS, its tree is TREE (the same
version, by EQ) and its history is HISTORY, the seat's stored one. The one
identity guard: what a selection stands for is stale the moment any of the
three moves."
  (and selection
       (eq focus (seat-selection-window selection))
       (eq tree (seat-selection-tree selection))
       (eq history (seat-selection-history selection))
       t))

(defun anchor-level (selection lineage tree focus history)
  "The position of SELECTION's item on LINEAGE, FOCUS's lineage in TREE, when
SELECTION applies there; else 0."
  (if (selection-applies-p selection tree focus history)
      (position (seat-selection-item selection) lineage :test #'eq)
      0))

(defun selection-level (selection tree focus history)
  "How many levels above FOCUS SELECTION's item stands in TREE: 0 for FOCUS
itself, and when SELECTION does not apply."
  (anchor-level selection (lineage tree focus) tree focus history))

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
FOCUS's lineage from SELECTION's item up when it applies (see
SELECTION-APPLIES-P), else from FOCUS. TREE's lineage, (TREE), without a
FOCUS; nil when FOCUS is not in TREE."
  (if focus
      (let ((lineage (lineage tree focus)))
        (if (selection-applies-p selection tree focus history)
            (member (seat-selection-item selection) lineage :test #'eq)
            lineage))
      (list tree)))

;;; Raise and lower

(defun moved-selection (selection tree focus history delta)
  "The selection DELTA levels from SELECTION's in TREE under HISTORY, naming
FOCUS, clamped to the root and one item wide; SELECTION itself when FOCUS is nil or not in
TREE."
  (let ((lineage (lineage tree focus)))
    (if lineage
        (make-seat-selection
         focus
         (nth (min (1- (length lineage))
                   (max 0 (+ delta (anchor-level selection lineage tree focus history))))
              lineage)
         tree history)
        selection)))

(defun raise-selection (selection tree focus history)
  "The selection one level above SELECTION's, clamped at the root, made in
TREE under HISTORY, naming FOCUS and carrying no run. SELECTION itself when
FOCUS is nil or not in TREE."
  (moved-selection selection tree focus history 1))

(defun shrunk-selection (selection tree focus history)
  "SELECTION's run shrunk to its anchor, its level kept. SELECTION itself when
FOCUS is nil or not in TREE."
  (moved-selection selection tree focus history 0))

(defun lower-selection (selection tree focus history)
  "A run of several shrunk to its anchor, else the selection one level below
SELECTION's, floored at FOCUS, made in TREE under HISTORY, naming FOCUS.
SELECTION itself when there is no run to shrink and FOCUS is nil or not in
TREE."
  (moved-selection selection tree focus history
                   (if (zerop (selection-extent selection tree focus history))
                       -1
                       0)))

;;; The outline's input: what the selection stands for

(defun outlined-container (selection tree focus history)
  "The container SELECTION stands for in TREE when it is a container, level 1
or above; nil at level 0, when void, or without a FOCUS in TREE."
  (let ((item (selected-item selection tree focus history)))
    (and (container-p item) item)))

;;; The selected item, its run and the selection of an item

(defun lineage-item (lineage focus)
  "The item a selection whose SELECTED-LINEAGE is LINEAGE stands for: LINEAGE's
first, when a container, else FOCUS (nil without one). The anchor of its run."
  (and focus
       (if (container-p (first lineage)) (first lineage) focus)))

(defun selected-item (selection tree focus history)
  "The item SELECTION stands for in TREE: the outlined container, else FOCUS
(nil without one). The anchor of its run."
  (lineage-item (selected-lineage selection tree focus history) focus))

(defun sibling-items (tree item)
  "The items of the container holding ITEM in TREE, in order, ITEM among them;
nil when none holds it."
  (mapcar #'child-item (sibling-children tree item)))

(defun run-items (tree anchor extent)
  "The run of siblings in TREE from ANCHOR over EXTENT, the signed count of
siblings to its far end, in sibling order: (ANCHOR) when EXTENT is 0, nil
without an ANCHOR."
  (cond ((null anchor) '())
        ((zerop extent) (list anchor))
        (t (let* ((items (sibling-items tree anchor))
                  (from (position anchor items :test #'eq))
                  (to (+ from extent)))
             (subseq items (min from to) (1+ (max from to)))))))

(defun resolved-run (selection tree focus history)
  "SELECTION resolved once in TREE, given FOCUS and HISTORY, for a caller that
needs more than one of its readings: (values anchor run lineage), its item
\(SELECTED-ITEM), its run (SELECTED-ITEMS) and that item's lineage
\(SELECTED-LINEAGE)."
  (let* ((lineage (selected-lineage selection tree focus history))
         (anchor (lineage-item lineage focus)))
    (values anchor
            (run-items tree anchor (selection-extent selection tree focus history))
            lineage)))

(defun selected-items (selection tree focus history)
  "The run of siblings SELECTION stands for in TREE, given FOCUS and HISTORY,
in sibling order: one item when its extent is 0, nil when there is no item."
  (nth-value 1 (resolved-run selection tree focus history)))

(defun run-unit (tree run)
  "The one item RUN, siblings in TREE, acts as: its item, or, for a run of all
its container's children, that container. Nil for any other run and for none."
  (cond ((null (rest run)) (first run))
        ((equal run (sibling-items tree (first run)))
         (second (lineage tree (first run))))))

(defun selected-unit (selection tree focus history)
  "The one item SELECTION acts as in TREE, given FOCUS and HISTORY: its item, or,
for a run of all its container's children, that container (RUN-UNIT). Nil for
any other run and without an item."
  (run-unit tree (selected-items selection tree focus history)))

(defun selected-windows (selection tree focus history)
  "The windows of every item SELECTION covers in TREE, given FOCUS and HISTORY,
in order: a container's windows, in tree order. Nil without an item; a FOCUS
that floats, one TREE does not hold, gives just itself."
  (mapcan #'item-windows (selected-items selection tree focus history)))

(defun run-end (anchor run)
  "The far end of RUN, its items in sibling order, from ANCHOR, its anchor: the
item at the end opposite ANCHOR, which is the run's last when it reads forwards
and its first when it reads backwards."
  (if (eq anchor (first run)) (first (last run)) (first run)))

(defun selection-far-end (selection tree focus history)
  "The far end (RUN-END) of the run SELECTION stands for in TREE, given FOCUS and
HISTORY: the item that moves as the run is extended. Nil without an item."
  (multiple-value-bind (anchor run) (resolved-run selection tree focus history)
    (and anchor (run-end anchor run))))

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
        (make-seat-selection focus item tree history extent)
        selection)))

(defun selection-of (item tree window history &optional (end item))
  "The selection that stands for ITEM, WINDOW or a container holding it, in
TREE under HISTORY: WINDOW at ITEM's place on its lineage, with the run from
ITEM to END when END is its sibling in TREE. ITEM must be an object of TREE.
Nil when ITEM is not on WINDOW's lineage."
  (and (member item (lineage tree window) :test #'eq)
       (let* ((items (sibling-items tree item))
              (to (position end items :test #'eq)))
         (make-seat-selection window item tree history
                              (if to
                                  (- to (position item items :test #'eq))
                                  0)))))

;;; Acting through the selection

(defun item-after-edit (item tree new-tree focus)
  "ITEM, an item on FOCUS's lineage in TREE, in NEW-TREE, which an edit made
from TREE, looked for on FOCUS's lineage in NEW-TREE: the same item
(SAME-ITEM-P); else the occupant of its place, the item just below the
nearest of ITEM's old ancestors on that lineage; else NEW-TREE's root. Nil
when FOCUS is not in NEW-TREE."
  (let ((from-root (reverse (lineage new-tree focus))))
    (and from-root
         (or (find item from-root :test #'same-item-p)
             (loop for ancestor in (rest (member item (lineage tree focus)
                                                 :test #'eq))
                   for tail = (member ancestor from-root :test #'same-item-p)
                   when tail return (second tail))
             (first from-root)))))

;;; Keeping a run through a container edit

(defun refound-selection (anchor new-tree focus history &optional (end anchor))
  "The selection of the run from ANCHOR to END, items of the tree an edit took
to NEW-TREE, found again there (ITEM-IN-TREE), naming FOCUS under HISTORY: to
END when it is found too, else ANCHOR alone. Nil when ANCHOR is not found."
  (let ((kept (item-in-tree new-tree anchor)))
    (and kept
         (selection-of kept new-tree focus history
                       (item-in-tree new-tree end)))))

(defun kept-run-selection (anchor run tree new-tree focus history)
  "The selection to keep, naming FOCUS under HISTORY, when an edit of the
container holding RUN, a selection's run from ANCHOR (RESOLVED-RUN), took TREE
to NEW-TREE: the run, when the same items lie between its ends there; else its
anchor, or what took the anchor's place (ITEM-AFTER-EDIT)."
  (let ((kept (refound-selection anchor new-tree focus history
                                 (run-end anchor run))))
    (if (and kept
             (null (set-exclusive-or run (selected-items kept new-tree focus history)
                                     :test #'same-item-p)))
        kept
        (selection-of (item-after-edit anchor tree new-tree focus)
                      new-tree focus history))))

(defun edit-through-selection (selection tree focus history fn &optional predicate)
  "Apply FN, a container-to-container function, to the container SELECTION
stands for in TREE: a selected container itself, or the container holding a
selected window or a run of several. With PREDICATE, a container predicate,
apply it to the first container from that one up that satisfies it. Returns
(values new-tree new-selection). NEW-TREE is normalised. NEW-SELECTION keeps
the item, or what took its place (ITEM-AFTER-EDIT), in NEW-TREE under
HISTORY, naming FOCUS; a run of several keeps KEPT-RUN-SELECTION's. TREE and
SELECTION unchanged when the resolver gives nil or PREDICATE matches nothing;
NEW-SELECTION is nil without a FOCUS."
  (multiple-value-bind (anchor run lineage)
      (resolved-run selection tree focus history)
    (let* ((candidates (if (rest run) (rest lineage) lineage))
           (target (and candidates
                        (if predicate
                            (member-if (lambda (item)
                                         (and (container-p item)
                                              (funcall predicate item)))
                                       candidates)
                            (if (container-p (first candidates))
                                candidates
                                (rest candidates))))))
      (if target
          (let ((new-tree (edit-lineage target fn)))
            (values new-tree
                    (if (rest run)
                        (kept-run-selection anchor run tree new-tree focus
                                            history)
                        (selection-of (item-after-edit anchor tree new-tree focus)
                                      new-tree focus history))))
          (values tree selection)))))

(defun unwrap-run (tree container from)
  "TREE with CONTAINER, the temporary one a run moved in, dissolved into its
parent (TREE-UNWRAP-SPREAD), wherever the run came FROM: EDIT-RUN's default
UNGROUP."
  (declare (ignore from))
  (tree-unwrap-spread tree container))

(defun release-run (edited from token ungroup)
  "EDITED, a tree with a run gathered (TREE-GATHER) out of FROM, its container
before the gathering, and edited, with the gathered container, the one TOKEN
names (FIND-CONTAINER), dissolved by UNGROUP, which is told FROM. FROM has its
params as before the gathering again when it no longer holds the run, at any depth:
then only the gathering had refitted them. TOKEN's life ends here: a
container UNGROUP keeps, as SETTLE-RUN may, comes back with id nil, for the cell
to mint (DEC-087)."
  (let* ((gathered (find-container edited token))
         (restored (if (member from (rest (lineage edited gathered))
                               :test #'same-item-p)
                       edited
                       (with-params-of edited from)))
         (released (funcall ungroup restored (find-container restored token)
                            from)))
    (values (tree-rename released token nil))))

(defun edit-run (selection tree focus history fn
                 &optional (ungroup #'unwrap-run))
  "Apply FN, (tree item) -> (values tree stop), to what SELECTION covers in TREE,
given FOCUS and HISTORY, as one item: its unit (RUN-UNIT), else its run, gathered
in a temporary container (TREE-GATHER) whose incumbent is the run's anchor
\(DEC-280), which UNGROUP, (tree container from) ->
tree, FROM being the container the run left, then dissolves (RELEASE-RUN).
Returns (values new-tree new-selection stop): the selection found again
\(REFOUND-SELECTION), nil when the edit took the anchor, and FN's STOP. TREE
and SELECTION themselves when FN changes nothing, as without an item, when FN
is not called."
  (multiple-value-bind (anchor run lineage)
      (resolved-run selection tree focus history)
    (if (null run)
        (values tree selection nil)
        (let ((unit (run-unit tree run)))
          (multiple-value-bind (start token)
              (if unit (values tree nil) (tree-gather tree anchor run))
            (multiple-value-bind (edited stop)
                (funcall fn start (or unit (find-container start token)))
              (if (eq edited start)
                  (values tree selection stop)
                  (let ((new-tree (if unit
                                      edited
                                      (release-run edited (second lineage)
                                                   token ungroup))))
                    (values new-tree
                            (refound-selection anchor new-tree focus history
                                               (run-end anchor run))
                            stop)))))))))

(defun selection-in-tree (selection edited stored)
  "SELECTION carried from EDITED, a tree an edit through it returned, to
STORED, the cell's stamping of that exact tree (STAMP-IDS). Nil for nil.
SELECTION itself when its tree is STORED already, or is not EDITED: another
version, under which it stays void. Otherwise SELECTION against STORED, its
item the one at the same place on its window's lineage, its extent kept; STORED
itself when that is shorter, as where a float shed its root (SETTLED-ENTRY)."
  (let ((tree (and selection (seat-selection-tree selection))))
    (if (and tree (not (eq tree stored)) (eq tree edited))
        (let ((window (seat-selection-window selection)))
          (make-seat-selection
           window
           (or (nth (position (seat-selection-item selection)
                              (lineage edited window) :test #'eq)
                    (lineage stored window))
               stored)
           stored
           (seat-selection-history selection)
           (seat-selection-extent selection)))
        selection)))

;;; Unwrapping the selected container

(defun unwrap-containers (tree containers)
  "TREE with each of CONTAINERS, items of TREE, unwrapped in turn, each found
in the tree the previous unwrap left (ITEM-IN-TREE): (values tree stop), STOP
being TREE-UNWRAP's reason, or :ABSENT for one not found, when one stops it."
  (loop for container in containers
        do (let ((current (item-in-tree tree container)))
             (multiple-value-bind (new-tree stop)
                 (if current (tree-unwrap tree current) (values tree :absent))
               (if stop
                   (return (values tree stop))
                   (setf tree new-tree))))
        finally (return (values tree nil))))

(defun unwrap-selection (selection tree focus history)
  "Unwrap every container the selection covers, in order, and select the
anchor's parent, the container holding it, or what took its place
\(ITEM-AFTER-EDIT). Windows in the run are left where they are, and a run of no
container changes nothing. Returns (values new-tree new-selection stop), STOP
being TREE-UNWRAP's reason, or :ABSENT for a container no longer in the tree,
when an unwrap stops. TREE and SELECTION are unchanged on a stop and when no
container is covered."
  (multiple-value-bind (anchor run lineage)
      (resolved-run selection tree focus history)
    (declare (ignore anchor))
    (let ((containers (remove-if-not #'container-p run)))
      (if containers
          (multiple-value-bind (unwrapped stop) (unwrap-containers tree containers)
            (if stop
                (values tree selection stop)
                (values unwrapped
                        (selection-of (item-after-edit (second lineage)
                                                       tree unwrapped focus)
                                      unwrapped focus history)
                        nil)))
          (values tree selection nil)))))

(defun arrived-run-end (tree item windows)
  "The furthest sibling of ITEM in TREE, contiguous with it, whose windows are
all among WINDOWS: forwards from ITEM when one of those fits, else backwards,
else ITEM itself."
  (let* ((items (sibling-items tree item))
         (from (position item items :test #'eq))
         (fits (lambda (sibling)
                 (subsetp (item-windows sibling) windows :test #'eq))))
    (flet ((furthest (siblings)
             (first (last (loop for sibling in siblings
                                while (funcall fits sibling)
                                collect sibling)))))
      (or (furthest (nthcdr (1+ from) items))
          (furthest (reverse (subseq items 0 from)))
          item))))

(defun arrived-selection (windows tree window history)
  "The selection that stands for the run WINDOWS arrived in TREE as, through
WINDOW, under HISTORY: the outermost item below the root, on WINDOW's lineage,
whose windows are all among WINDOWS, taken from that item to the furthest
sibling contiguous with it whose windows are all among WINDOWS
(ARRIVED-RUN-END). Nil when that item is a window and WINDOWS is a run of one:
a single window arriving alone stands for no run."
  (let ((item (find-if (lambda (item)
                         (subsetp (item-windows item) windows :test #'eq))
                       (reverse (butlast (lineage tree window))))))
    (if (and item (or (container-p item) (rest windows)))
        (selection-of item tree window history
                      (arrived-run-end tree item windows))
        nil)))

;;; Grouping a run

(defun group-selection (selection tree focus history rule)
  "Group the items SELECTION's run covers in TREE under RULE, given FOCUS and
HISTORY: (values new-tree kept), KEPT the selection standing for the new
container, with extent 0, or, when normalisation dissolved it, for the anchor
found again (REFOUND-SELECTION), or nothing. (values tree selection), the same
objects, when the run holds fewer than two items or is already grouped."
  (multiple-value-bind (anchor run) (resolved-run selection tree focus history)
    (if (rest run)
        (multiple-value-bind (grouped group)
            ;; a run is contiguous: any member will do
            (tree-group tree (first run) run rule)
          (if (eq grouped tree)
              (values tree selection)
              (values grouped
                      (if group
                          (selection-of group grouped focus history)
                          (refound-selection anchor grouped focus history)))))
        (values tree selection))))

;;; The sibling step

(defun sibling-step (selection tree focus history windows direction
                     &optional (owned (item-windows tree)))
  "The DIRECTION sibling of the item SELECTION stands for in TREE, and the
window to focus in it: (values sibling window). SELECTION applies under FOCUS
and HISTORY, the seat's stored history; WINDOWS, the windows the seat has
focused in the cell, most recent first, pick a sibling's window (RECENT-WINDOW),
resolved against OWNED, the windows the cell owns (every window of TREE by
default), as a strip's press is (STRIP-FOCUS-WINDOW). A sibling holding no window
of OWNED is passed over, the step going on round the siblings in DIRECTION. Nil
when there is no selected item, it is the root or an only child, or no sibling
holds a window of OWNED."
  (let ((item (selected-item selection tree focus history)))
    (when item
      (loop for sibling = (tree-sibling tree item direction)
              then (tree-sibling tree sibling direction)
            until (or (null sibling) (eq sibling item))
            do (let ((window (strip-focus-window (recent-window sibling windows)
                                                 sibling owned)))
                 (when (member window owned :test #'eq)
                   (return (values sibling window))))))))
