;;;; Seat span: the run a selection gesture holds, the step that moves its far
;;;; end and the container it commits to (L1). See SL-028 design § The value,
;;;; § Extend and § Commit.
;;;;
;;;; A span's run is contiguous and inclusive of both ends, so it always holds
;;;; every sibling between the anchor and the cursor.

(in-package #:orrery/tests)

(def-suite* span :in :unit)

(defmacro with-band ((tree) &body body)
  "Bind TREE to (band () a b c d) over a fresh opaque rule BAND, so the
container's own rule is none of the builtin ones."
  `(with-rules ((band))
     (let ((,tree (tree-of `(,band () a b c d))))
       ,@body)))

(defun span-at (window levels cursor tree history)
  "A span whose selection is WINDOW at LEVELS in TREE under HISTORY, its cursor
on CURSOR."
  (orrery.model::make-seat-span (selection-at window levels tree history) cursor))

(defun span-cursor (span)
  "The item at SPAN's far end."
  (orrery.model::seat-span-cursor span))

(defun span-commit (span tree rule &optional (window 'a) (history '()))
  "The tree SPAN groups its run into in TREE under RULE, and the selection kept
on the new container: (values tree selection)."
  (span-grouped span tree window history rule))

;;; The run

(test a-span-covers-the-run-between-the-selected-item-and-its-cursor
  (with-band (tree)
    (is (equal '(a b c) (span-items (span-at 'a 0 'c tree '()) tree 'a '())))
    (is (equal '(a b c) (span-items (span-at 'c 0 'a tree '()) tree 'c '()))
        "the run reads in sibling order, whichever end the cursor is at")
    (is (equal '(a) (span-items (span-at 'a 0 'a tree '()) tree 'a '()))
        "a cursor on the anchor is a run of one")
    (is (equal '(b c) (span-items (span-at 'b 0 'c tree '()) tree 'b '())))))

(test a-span-covers-a-run-of-siblings-of-a-container-in-the-run
  (let* ((tree (tree-of '(share-h () a (tabbed () b c) d)))
         (tabs (child-item (second (container-children tree)))))
    (is (equal (list 'a tabs)
               (span-items (span-at 'a 0 tabs tree '()) tree 'a '()))
        "the folded tab group is an item of the run")
    (is (equal (list tabs 'd)
               (span-items (span-at 'd 0 tabs tree '()) tree 'd '())))))

(test a-span-from-a-raised-selection-runs-among-the-selected-containers-siblings
  ;; Super+i raises the selection to a top-level container; the span then runs
  ;; among that container's own siblings (SL-028 Q6).
  (with-rules ((band) (outer))
    (let* ((tree (tree-of `(,outer () (,band () a b c d) e)))
           (band-item (child-item (first (container-children tree))))
           (span (span-at 'a 1 'e tree '())))
      (is (equal (list band-item 'e) (span-items span tree 'a '()))))))

;;; The stand

(test a-span-stands-on-the-item-the-selection-names
  (with-band (tree)
    (let ((span (span-of (selection-at 'a 0 tree '()) tree 'a '())))
      (is (eq 'a (span-anchor span tree 'a '())))
      (is (equal '(a) (span-items span tree 'a '()))))))

(test a-span-stands-on-the-focus-when-the-seats-selection-is-stale
  ;; the selection was made under another focus history, so it no longer
  ;; applies: the span stands on the focus rather than on nothing
  (with-band (tree)
    (is (eq 'a (span-anchor (span-of (selection-at 'b 0 tree '(b)) tree 'a '())
                            tree 'a '())))))

(test a-span-does-not-stand-on-the-root
  ;; the root has no siblings, so it runs among nothing
  (with-band (tree)
    (is (null (span-of (selection-at 'a 1 tree '(a)) tree 'a '(a))))))

;;; The step

(test extending-a-span-moves-its-cursor-one-sibling-and-narrows-back
  (with-band (tree)
    (let* ((span (span-at 'a 0 'a tree '()))
           (wide (span-extended span tree :next)))
      (is (eq 'b (span-cursor wide)))
      (is (equal '(a b) (span-items wide tree 'a '())))
      (is (equal '(a) (span-items (span-extended wide tree :previous) tree 'a '()))
          "towards the anchor, the run narrows")
      (is (equal '(a b) (span-items (span-extended (span-extended wide tree :previous)
                                                   tree :next)
                                    tree 'a '()))
          "and away from it, widens again"))))

(test extending-a-span-stops-at-the-end-of-its-container
  (with-band (tree)
    (let ((last (span-at 'a 0 'd tree '()))
          (first (span-at 'c 0 'a tree '())))
      (is (eq last (span-extended last tree :next)) "no wrap, and no new span")
      (is (equal '(a b c d) (span-items last tree 'a '())))
      (is (eq first (span-extended first tree :previous)) "nor before the first"))))

(test stepping-towards-the-anchor-from-a-run-grown-backwards-pops-the-far-end
  ;; the cursor walked back from c to a, so the run reads (a b c) while the walk
  ;; reads c, b, a: the cursor is one end of the run, not a direction it grows
  ;; in, so a step forward moves it to b and the run narrows to (b c)
  (with-band (tree)
    (let ((span (span-at 'c 0 'a tree '())))
      (is (equal '(b c) (span-items (span-extended span tree :next) tree 'c '()))))))

;;; When a span no longer applies

(test a-span-does-not-apply-once-the-tree-is-edited
  (with-rules ((band) (other))
    (let* ((tree (tree-of `(,band () a b c d)))
           (span (span-at 'a 0 'c tree '()))
           (edited (tree-set-rule tree :root other)))
      (is (null (span-items span edited 'a '())))
      (multiple-value-bind (new kept) (span-commit span edited other)
        (is (eq edited new) "the tree is unchanged")
        (is (null kept) "and the caller keeps the selection it had")))))

(test a-span-does-not-apply-once-the-focus-history-changes
  (with-band (tree)
    (let ((span (span-at 'a 0 'c tree (list 'b))))
      (is (null (span-items span tree 'a (list 'a))) "the span's history is not the seat's")
      (is (null (span-items (span-at 'a 0 'c tree '()) tree 'b '()))
          "and its window is not the focus"))))

;;; The commit

(test a-span-commits-its-run-to-a-new-container-and-selects-it
  (with-rules ((band) (group))
    (let* ((tree (tree-of `(,band () a b c d)))
           (span (span-at 'b 0 'c tree '())))
      (multiple-value-bind (new kept) (span-commit span tree group 'b)
        (is (equal `(,band () a ((,group () b c) 2) d) (tree-form new))
            "the group takes the run's weight in its place")
        (is (eq (second (lineage new 'b)) (selected-item kept new 'b '()))
            "the selection stands for the new container")))))

(test a-span-commits-nothing-for-one-item-or-for-a-run-already-grouped
  (with-rules ((band :transparent-p t) (group) (outer))
    (let ((tree (tree-of `(,outer () (,band () a b c d) e))))
      (multiple-value-bind (new kept) (span-commit (span-at 'a 0 'a tree '()) tree group)
        (is (eq tree new) "one item groups nothing")
        (is (null kept) "and the caller keeps its own selection"))
      (multiple-value-bind (new kept) (span-commit (span-at 'a 0 'd tree '()) tree band)
        (is (eq tree new) "the run is the whole container under its own rule")
        (is (null kept))))))

(test a-partial-run-under-the-containers-own-rule-nests-as-the-gesture-asked
  (with-rules ((band) (outer))
    (let* ((tree (tree-of `(,outer () (,band () a b c d) e)))
           (span (span-at 'a 0 'b tree '())))
      (multiple-value-bind (new kept) (span-commit span tree band)
        (is (equal `(,outer () (,band () ((,band () a b) 2) c d) e) (tree-form new)))
        (is (eq (second (lineage new 'a)) (selected-item kept new 'a '())))))))

(test a-span-over-two-containers-groups-them
  ;; a raised selection: the run is containers, so the group takes containers
  ;; where GROUP-CHILDREN would otherwise take windows, and their weights add up
  (with-rules ((band) (outer) (group))
    (let* ((tree (tree-of `(,band () (,outer () a b) (,outer () c d) e)))
           (first-outer (child-item (first (container-children tree))))
           (second-outer (child-item (second (container-children tree))))
           (span (span-at 'a 1 second-outer tree '())))
      (multiple-value-bind (new kept) (span-commit span tree group 'a)
        (is (equal `(,band () ((,group () (,outer () a b) (,outer () c d)) 2) e)
                   (tree-form new)))
        (is (eq (second (lineage new first-outer)) (selected-item kept new 'a '()))
            "the selection stands for the group, two levels above the focus")))))

(test a-span-commits-the-folded-tab-group-with-both-tabs-intact
  ;; IDE-007's first case: a and the folded tab group become one container, the
  ;; tab group a member of it, and the selection stands for the new container.
  (let* ((tree (tree-of *fold-beside-an-open-child*))
         (tabs (child-item (second (container-children tree))))
         (span (span-at 'a 0 tabs tree '())))
    (multiple-value-bind (new kept) (span-commit span tree 'share-v 'a)
      (is (equal '(accordion () ((share-v () a (tabbed () b c)) 2) d)
                 (tree-form new)))
      (is (eq (second (lineage new 'a)) (selected-item kept new 'a '()))
          "the outline is on the new group")
      (is (eq 'a (orrery.model::seat-selection-window kept))
          "and the selection still names the focused window"))))

(test a-run-grown-backwards-groups-from-its-anchor
  ;; the cursor walked left from c to a: the group still takes the anchor's
  ;; place, and the run's order is the tree's, not the walk's
  (with-rules ((band) (group))
    (let* ((tree (tree-of `(,band () a b c d)))
           (span (span-at 'c 0 'a tree '())))
      (multiple-value-bind (new kept) (span-commit span tree group 'c)
        (is (equal `(,band () ((,group () a b c) 3) d) (tree-form new)))
        (is (eq (second (lineage new 'c)) (selected-item kept new 'c '())))))))
