;;;; The selection's run of siblings, its far end, and grouping it (IMP-142).
;;;;
;;;; A run is a signed count of siblings from the anchor, the item the selection
;;;; stands for, to its far end; 0 is a run of one. It reads in sibling order
;;;; whichever end was grown.

(in-package #:orrery/tests)

(def-suite* span :in :unit)

(defmacro with-band ((tree) &body body)
  "Bind TREE to (band () a b c d) over a fresh opaque rule BAND, so the
container's own rule is none of the builtin ones."
  `(with-rules ((band))
     (let ((,tree (tree-of `(,band () a b c d))))
       ,@body)))

(defun run-of (window levels extent tree &optional (history '()))
  "The items a selection of WINDOW at LEVELS, its run EXTENT siblings from its
anchor, covers in TREE under HISTORY."
  (selected-items (selection-at window levels tree history extent)
                  tree window history))

(defun grouped (window extent tree rule &optional (history '()))
  "The tree grouping WINDOW's run in TREE under RULE, and the selection kept."
  (group-selection (selection-at window 0 tree history extent)
                   tree window history rule))

;;; The run

(test a-run-reads-in-sibling-order-from-either-end
  (with-band (tree)
    (is (equal '(a b c) (run-of 'a 0 2 tree)))
    (is (equal '(a b c) (run-of 'c 0 -2 tree))
        "grown backwards, the run still reads in tree order")
    (is (equal '(a) (run-of 'a 0 0 tree)) "an extent of 0 is a run of one")
    (is (equal '(b c) (run-of 'b 0 1 tree)))))

(test a-run-holds-a-container-among-its-siblings
  (let* ((tree (tree-of '(share-h () a (tabbed () b c) d)))
         (tabs (child-item (second (container-children tree)))))
    (is (equal (list 'a tabs) (run-of 'a 0 1 tree))
        "the folded tab group is an item of the run")
    (is (equal (list tabs 'd) (run-of 'd 0 -1 tree)))))

(test a-run-from-a-raised-selection-runs-among-the-selected-containers-siblings
  (with-rules ((band) (outer))
    (let* ((tree (tree-of `(,outer () (,band () a b c d) e)))
           (band-item (child-item (first (container-children tree)))))
      (is (equal (list band-item 'e) (run-of 'a 1 1 tree))))))

;;; The far end

(test extending-moves-the-far-end-and-narrows-back
  (with-band (tree)
    (let* ((selection (selection-at 'a 0 tree '()))
           (wide (extended-selection selection tree 'a '() :next)))
      (is (= 1 (selection-extent wide tree 'a '())))
      (is (equal '(a b) (selected-items wide tree 'a '())))
      (is (equal '(a) (selected-items (extended-selection wide tree 'a '() :previous)
                                      tree 'a '()))
          "towards the anchor, the run narrows")
      (is (equal '(a b)
                 (selected-items
                  (extended-selection
                   (extended-selection wide tree 'a '() :previous)
                   tree 'a '() :next)
                  tree 'a '()))
          "and away from it, widens again"))))

(test the-far-end-is-the-end-of-the-run-away-from-its-anchor
  (with-band (tree)
    (is (eq 'd (selection-far-end (selection-at 'a 0 tree '() 3) tree 'a '())))
    (is (eq 'b (selection-far-end (selection-at 'c 0 tree '() -1) tree 'c '()))
        "a run grown backwards ends before its anchor")
    (is (eq 'a (selection-far-end (selection-at 'a 0 tree '()) tree 'a '()))
        "a run of one ends at its anchor")
    (is (null (selection-far-end nil tree nil '())) "no focus, no far end")))

(test extending-stops-at-the-end-of-its-container
  (with-band (tree)
    (let ((last (selection-at 'a 0 tree '() 3))
          (first (selection-at 'c 0 tree '() -2)))
      (is (eq last (extended-selection last tree 'a '() :next))
          "no wrap, and no new selection")
      (is (equal '(a b c d) (selected-items last tree 'a '())))
      (is (eq first (extended-selection first tree 'a '() :previous))
          "nor before the first"))))

(test stepping-towards-the-anchor-from-a-run-grown-backwards-pops-the-far-end
  (with-band (tree)
    (let ((selection (selection-at 'c 0 tree '() -2)))
      (is (equal '(b c)
                 (selected-items (extended-selection selection tree 'c '() :next)
                                 tree 'c '()))))))

(test extending-a-void-selection-starts-from-the-focus
  (with-band (tree)
    (let* ((void (selection-at 'b 0 tree '(b)))
           (extended (extended-selection void tree 'a '() :next)))
      (is (equal '(a b) (selected-items extended tree 'a '())))
      (is (= 1 (selection-extent extended tree 'a '()))))))

;;; Shrinking

(test shrinking-a-run-keeps-its-anchor-and-level
  (with-rules ((outer) (inner))
    (let* ((tree (tree-of `(,outer () (,inner () a b c) d)))
           (selection (selection-at 'a 1 tree '() 1))
           (shrunk (shrunk-selection selection tree 'a '())))
      (is (= 1 (selection-level shrunk tree 'a '())))
      (is (= 0 (selection-extent shrunk tree 'a '())))
      (is (equal (list (second (lineage tree 'a)))
                 (selected-items shrunk tree 'a '()))))))

;;; Grouping the run

(test grouping-a-run-makes-a-container-and-selects-it
  (with-rules ((band) (group))
    (multiple-value-bind (new kept) (grouped 'b 1 (tree-of `(,band () a b c d)) group)
      (is (equal `(,band () a ((,group () b c) 2) d) (tree-form new))
          "the group takes the run's weight in its place")
      (is (eq (second (lineage new 'b)) (selected-item kept new 'b '())))
      (is (= 0 (selection-extent kept new 'b '()))))))

(test grouping-one-item-or-a-grouped-run-changes-nothing
  (with-rules ((band :transparent-p t) (group) (outer))
    (let* ((tree (tree-of `(,outer () (,band () a b c d) e)))
           (alone (selection-at 'a 0 tree '()))
           (whole (selection-at 'a 0 tree '() 3)))
      (multiple-value-bind (new kept) (group-selection alone tree 'a '() group)
        (is (eq tree new) "one item groups nothing")
        (is (eq alone kept) "and the selection is the one it had"))
      (multiple-value-bind (new kept) (group-selection whole tree 'a '() band)
        (is (eq tree new) "the run is the whole container under its own rule")
        (is (eq whole kept) "and it stays selected")))))

(test a-partial-run-under-the-containers-own-rule-nests-as-asked
  (with-rules ((band) (outer))
    (let ((tree (tree-of `(,outer () (,band () a b c d) e))))
      (multiple-value-bind (new kept) (grouped 'a 1 tree band)
        (is (equal `(,outer () (,band () ((,band () a b) 2) c d) e) (tree-form new)))
        (is (eq (second (lineage new 'a)) (selected-item kept new 'a '())))))))

(test a-run-over-two-containers-groups-them
  (with-rules ((band) (outer) (group))
    (let* ((tree (tree-of `(,band () (,outer () a b) (,outer () c d) e)))
           (first-outer (child-item (first (container-children tree)))))
      (multiple-value-bind (new kept)
          (group-selection (selection-at 'a 1 tree '() 1) tree 'a '() group)
        (is (equal `(,band () ((,group () (,outer () a b) (,outer () c d)) 2) e)
                   (tree-form new)))
        (is (eq (second (lineage new first-outer)) (selected-item kept new 'a '()))
            "the selection stands for the group, two levels above the focus")))))

(test grouping-the-folded-tab-group-keeps-both-tabs-intact
  (let ((tree (tree-of *fold-beside-an-open-child*)))
    (multiple-value-bind (new kept)
        (grouped 'a 1 tree 'share-v)
      (is (equal '(accordion () (share-v () a (tabbed () b c)) d)
                 (tree-form new)))
      (is (eq (second (lineage new 'a)) (selected-item kept new 'a '())))
      (is (= 1 (selection-level kept new 'a '()))
          "and the selection still names the focused window"))))

(test a-run-grown-backwards-groups-from-its-anchor
  (with-rules ((band) (group))
    (let ((tree (tree-of `(,band () a b c d))))
      (multiple-value-bind (new kept) (grouped 'c -2 tree group)
        (is (equal `(,band () ((,group () a b c) 3) d) (tree-form new)))
        (is (eq (second (lineage new 'c)) (selected-item kept new 'c '())))))))

;;; A run-edge resize that collapses the anchor

(test resize-selection-at-a-run-edge-lands-on-the-collapsed-anchors-replacement
  ;; (master-stack (:left-max 1) m (share-v () b) d e), stamped: focus b, the
  ;; run grown back from the one-child share-v to the master spans the left
  ;; column and the master, so the run's :right edge is the master's; moving
  ;; it rebuilds the stack and normalisation collapses the share-v into b
  (let* ((tree (stamped '(master-stack (:left-max 1) m (share-v () b) d e)))
         (history (mru-raise nil 'b))
         (selection (selection-at 'b 1 tree history -1))
         (anchor (second (lineage tree 'b)))
         (run (selected-items selection tree 'b history)))
    (is-ids '(1 m (2 b) d e) tree)
    (is (not (null (orrery.model::run-edge-item tree run :right)))
        "fixture: the run's :right edge belongs to one item")
    (multiple-value-bind (new-tree kept stop)
        (resize-selection selection tree 'b history :right 1/10)
      (is (null stop))
      (is (not (eq tree new-tree)) "fixture: the resize normalised the tree")
      (is (null (item-in-tree new-tree anchor))
          "fixture: the anchor collapsed")
      (is (eq 'b (selected-item kept new-tree 'b history))
          "the selection lands on the window the anchor held")
      (is (orrery.model::selection-applies-p kept new-tree 'b history))
      (is (= 0 (selection-level kept new-tree 'b history))))))

;;; Moving or grouping a run whose anchor or members normalisation changes
;;; (SL-031 PHASE-04)

(defun applies-p (kept tree window history)
  "True when KEPT, the selection an edit kept, still stands in TREE."
  (orrery.model::selection-applies-p kept tree window history))

(test moving-a-run-whose-anchor-normalisation-dissolves-drops-the-outline
  (loop for (edit expected) in '((tree-move (share-h () a b c))
                                 (tree-join (share-h () (share-v () a (share-h () b c)))))
        do (let* ((tree (stamped '(share-h () (share-v () b) c a)))
                  (history (mru-raise nil 'b))
                  (anchor (second (lineage tree 'b)))
                  (selection (selection-at 'b 1 tree history 1)))
             (is (eq 'share-v (container-rule anchor)) "fixture: the anchor is share-v")
             (is (equal (list anchor 'c) (selected-items selection tree 'b history))
                 "fixture: the run is the share-v and c")
             (multiple-value-bind (new kept)
                 (travel-selection selection tree 'b history :right edit)
               (is-tree expected new)
               (is (null (item-in-tree new anchor)) "fixture: the anchor is gone")
               (is (null kept)
                   "~A keeps nothing: the outline drops with the anchor (DEC-176)"
                   edit)))))

(test moving-a-run-whose-anchor-is-rebuilt-keeps-the-anchor-selected
  (loop for (edit expected)
          in '((tree-move (share-h () a (tabbed () b x) c))
               (tree-join (share-h () (share-v () a (share-h () (tabbed () b x) c)))))
        do (let* ((tree (stamped '(share-h () (tabbed () (share-v () b) x) c a)))
                  (history (mru-raise nil 'b))
                  (anchor (third (lineage tree 'b)))
                  (selection (selection-at 'b 2 tree history 1)))
             (is (eq 'tabbed (container-rule anchor)) "fixture: the anchor is tabbed")
             (is (equal (list anchor 'c) (selected-items selection tree 'b history))
                 "fixture: the run is the tabbed and c")
             (multiple-value-bind (new kept)
                 (travel-selection selection tree 'b history :right edit)
               (is-tree expected new)
               (let ((rebuilt (item-in-tree new anchor)))
                 (is (and rebuilt (not (eq rebuilt anchor)))
                     "fixture: the anchor was rebuilt under its id")
                 (is (applies-p kept new 'b history))
                 (is (same-item-p anchor (orrery.model::outlined-container
                                          kept new 'b history))
                     "~A: the selection stands for the container with the anchor's id"
                     edit))))))

(test grouping-a-run-whose-member-is-rebuilt-outlines-the-new-group
  (let* ((tree (stamped '(share-h () (tabbed () (share-v () b) x) c a)))
         (history (mru-raise nil 'b))
         (tabs (third (lineage tree 'b)))
         (selection (selection-at 'b 2 tree history 1)))
    (is (eq 'tabbed (container-rule tabs)) "fixture: the member is tabbed")
    (multiple-value-bind (new kept)
        (group-selection selection tree 'b history 'overlay)
      (is (not (eq tree new)) "fixture: the run was grouped")
      (is (applies-p kept new 'b history))
      (let ((group (orrery.model::outlined-container kept new 'b history)))
        (is (eq 'overlay (and group (container-rule group)))
            "the selection stands for the new group")
        (is (and group (not (same-item-p tabs group))))
        (is (and group (member 'c (item-windows group)))
            "the group holds c")))))

(defparameter *tabs-beside-an-empty-container*
  '(share-h () (tabbed () b x) (overlay ()) a))

(defun tabs-over-empty ()
  "The stamped tree, its tabbed, and the selection of that tabbed extended over
the empty overlay beside it, focus b, and the history: all as values."
  (let* ((tree (stamped *tabs-beside-an-empty-container*))
         (history (mru-raise nil 'b))
         (tabs (second (lineage tree 'b)))
         (selection (selection-at 'b 1 tree history 1)))
    (assert (eq 'tabbed (container-rule tabs)))
    (values tree tabs selection history)))

(test moving-a-run-with-an-empty-member-keeps-the-anchor-selected
  (multiple-value-bind (tree tabs selection history) (tabs-over-empty)
    (multiple-value-bind (new kept)
        (travel-selection selection tree 'b history :right #'tree-move)
      (is (not (eq tree new)) "fixture: the run moved")
      (is (applies-p kept new 'b history))
      (is (same-item-p tabs (orrery.model::outlined-container
                             kept new 'b history))))))

(test grouping-a-run-with-an-empty-member-outlines-the-new-group-not-the-anchor
  (multiple-value-bind (tree tabs selection history) (tabs-over-empty)
    (multiple-value-bind (new kept)
        (group-selection selection tree 'b history 'overlay)
      (is (not (eq tree new)) "fixture: the run was grouped")
      (is (applies-p kept new 'b history))
      (let ((group (orrery.model::outlined-container kept new 'b history)))
        (is (and group (not (same-item-p tabs group)))
            "the new group, not the tabbed that holds the same windows")
        (is (eq 'overlay (and group (container-rule group))))
        (is (and group (member tabs (mapcar #'child-item
                                            (container-children group))
                               :test #'same-item-p))
            "the group holds the tabbed")))))

(test a-one-tile-grow-right-that-collapses-the-selected-container-drops-the-outline
  (let* ((tree (stamped '(share-h () (share-v () (tabbed () b x)) a)))
         (history (mru-raise nil 'b))
         (selection (selection-at 'b 2 tree history))
         (selected (selected-item selection tree 'b history)))
    (is (eq 'share-v (container-rule selected)) "fixture: share-v is selected")
    (multiple-value-bind (new kept)
        (resize-selection selection tree 'b history :right 1/10)
      (is (not (eq tree new)) "the resize changed the tree")
      (is (null (item-in-tree new selected)) "fixture: the container collapsed")
      (is (null kept) "the movement rule keeps nothing"))))

(test a-run-kept-under-another-rule-carries-no-token-in-its-tree
  (let* ((tree (stamped '(share-h () a b c)))
         (history (mru-raise nil 'a))
         (selection (selection-at 'a 0 tree history 1)))
    (multiple-value-bind (new kept)
        (travel-selection selection tree 'a history :top #'tree-move)
      (is (equal '(share-v () (share-h () a b) c) (tree-form new))
          "fixture: the run stayed together under the left rule")
      (is (applies-p kept new 'a history))
      (is (every (lambda (id) (typep id '(or null integer)))
                 (tree-container-ids new))
          "no gather token reached the tree"))))
