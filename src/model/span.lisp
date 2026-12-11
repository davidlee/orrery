;;;; Seat span: the run of siblings a selection gesture holds, the step that
;;;; moves its far end, and the container it commits to.
;;;;
;;;; A span is the selection's gesture, not the selection (SL-028 design § The
;;;; value). The selection outlives gestures (DEC-069, DEC-083), so a span holds
;;;; the selection it was made from rather than the seat's, and the item that
;;;; selection stands for is the run's anchor: the end that does not move.
;;;;
;;;; Everything else is derived. The run is the range between the anchor and the
;;;; cursor, in sibling order, so the step is one sibling of the cursor and a
;;;; cursor on the anchor is a run of one. The span's identity guard is the
;;;; selection's own (SELECTION-APPLIES-P): one guard, no second copy of it, and
;;;; any edit to the tree voids the span.

(in-package #:orrery.model)

(defstruct (seat-span (:constructor make-seat-span (selection cursor))
                      (:copier nil))
  "A span: SELECTION, the seat selection it was made from, and CURSOR, the item
at its far end. Immutable; read only in this file."
  (selection nil :read-only t)
  (cursor nil :read-only t))

;;; The run

(defun run-between (tree a b)
  "The children of the container holding both A and B in TREE, from one to the
other in that order; nil when they share no container."
  (let* ((items (mapcar #'child-item (sibling-children tree a)))
         (from (position a items :test #'eq))
         (to (position b items :test #'eq)))
    (when (and from to)
      (subseq items (min from to) (1+ (max from to))))))

(defun span-anchor (span tree focus history)
  "The item SPAN extends from in TREE, given FOCUS and HISTORY: the item its
selection stands for; nil when the selection no longer applies."
  (when (selection-applies-p (seat-span-selection span) tree focus history)
    (selected-item (seat-span-selection span) tree focus history)))

(defun span-items (span tree focus history)
  "The items SPAN covers in TREE, given FOCUS and HISTORY, in sibling order: the
run between the item its selection stands for and its cursor; nil when the
selection no longer applies, or the item stands for no run of siblings."
  (let ((anchor (span-anchor span tree focus history)))
    (and anchor (run-between tree anchor (seat-span-cursor span)))))

;;; The stand

(defun span-of (selection tree focus history)
  "The span to stand on the item SELECTION stands for in TREE, given FOCUS and
HISTORY (SELECTED-ITEM): FOCUS once SELECTION no longer applies. Nil when there
is no such item or it has no siblings to run among, as the root has none."
  (let ((anchor (selected-item selection tree focus history)))
    (when (sibling-children tree anchor)
      (make-seat-span (selection-of anchor tree focus history) anchor))))

;;; The step

(defun span-extended (span tree direction)
  "SPAN with its cursor moved one sibling DIRECTION (:next or :previous) in TREE,
so the run grows away from its anchor and narrows towards it. SPAN itself where
the container ends or the cursor is not in TREE: a span does not wrap."
  (let ((sibling (tree-sibling tree (seat-span-cursor span) direction :wrap nil)))
    (if sibling
        (make-seat-span (seat-span-selection span) sibling)
        span)))

;;; The commit

(defun span-grouped (span tree focus history rule)
  "Group the items SPAN covers in TREE under RULE, given FOCUS and HISTORY:
\(values new-tree kept), KEPT the selection standing for the new container.
\(values tree nil) when the span no longer applies, covers fewer than two items,
or the run is already grouped: nothing changed, and the caller keeps the
selection it has."
  (let ((items (span-items span tree focus history)))
    (if (rest items)
        (let* ((member (first items))   ; a run is contiguous: any member will do
               (grouped (tree-group tree member items rule)))
          (values grouped
                  (unless (eq grouped tree)
                    (selection-of (second (lineage grouped member)) grouped
                                  focus history))))
        (values tree nil))))
