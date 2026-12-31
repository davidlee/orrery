;;;; Seat selection: the pure resolver, raise and lower, edit-through-selection
;;;; and the outline's input (L1). See SL-008 design § Representation and
;;;; resolver. Selections are observed through the five functions only; a
;;;; selection's level is the number of lineage items below what it stands for.

(in-package #:orrery/tests)

(def-suite* selection :in :unit)

;;; Fixtures

(defmacro with-deep-tree ((tree &key stamped) &body body)
  "Bind TREE to (outer () x (middle () (inner () w y) z)) over fresh opaque
rules, and OUTER, MIDDLE, INNER to those rules; with STAMPED, each container
has an id (STAMPED), as a cell's tree has. W's lineage is
\(w inner middle outer): levels 0 and 1 reach INNER, 2 MIDDLE, 3 the root."
  `(with-rules ((outer) (middle) (inner))
     (let ((,tree (,(if stamped 'stamped 'tree-of)
                   `(,outer () x (,middle () (,inner () w y) z)))))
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

(defun marked (container)
  "CONTAINER with its rule's params (:marker t): the edit that shows what it
reached."
  (container (container-rule container)
             :params (list (rule-params-key (container-rule container))
                           '(:marker t))
             :children (container-children container)))

(defun marked-around (tree window)
  "TREE with the container holding WINDOW marked: another tree, not eq to TREE."
  (let ((holder (rest (lineage tree window))))
    (replant holder (marked (first holder)))))

(defun with-rule-of (rule)
  "A container-to-container function setting a container's rule to RULE."
  (lambda (container)
    (container rule :params (container-params container)
                    :children (container-children container))))

;;; The resolver

(test resolver-without-a-focus-is-the-root
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is (equal (list tree) (selected-lineage nil tree nil history)))
      (is (equal (list tree)
                 (selected-lineage (selection-at 'w 2 tree history)
                                   tree nil history))))))

(test resolver-for-a-focus-not-in-the-tree-is-nil
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is (null (selected-lineage nil tree 'absent history))))))

(test resolver-gives-the-void-lineage-when-the-selection-does-not-apply
  (with-deep-tree (tree)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (void (lineage tree 'w))
           (edited-tree (marked-around tree 'y)))
      (is (equal void (selected-lineage nil tree 'w history)))
      ;; another window
      (is (equal void (selected-lineage (selection-at 'y 2 tree history)
                                        tree 'w history)))
      ;; another tree: an edited one is not eq, though w is still in it
      (is (not (eq tree edited-tree)))
      (is (equal (lineage edited-tree 'w)
                 (selected-lineage (selection-at 'w 2 tree history)
                                   edited-tree 'w history)))
      ;; another history: a re-focus of w conses an equal but not eq list
      (let ((refocused (mru-raise history 'w)))
        (is (equal history refocused))
        (is (not (eq history refocused)))
        (is (equal void (selected-lineage (selection-at 'w 2 tree history)
                                          tree 'w refocused)))))))

(test resolver-gives-the-lineage-from-the-selected-level
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w))
          (full (lineage tree 'w)))
      (is (= 4 (length full)))
      (dotimes (level 4)
        (is (equal (nthcdr level full)
                   (selected-lineage (selection-at 'w level tree history)
                                     tree 'w history)))))))

(test non-root-collapse-leaves-a-resolvable-selection
  ;; (outer () x (middle () (tabbed () w))), level 2 is middle; making middle
  ;; transparent collapses it, and the new selection stands for tabbed, which
  ;; replaced it
  (with-rules ((outer) (middle) (tabbed) (clear :transparent-p t))
    (let* ((tree (stamped `(,outer () x (,middle () (,tabbed () w)))))
           (history (mru-raise nil 'w))
           (selection (selection-at 'w 2 tree history)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection selection tree 'w history (with-rule-of clear))
        (is-tree `(,outer () x (,tabbed () w)) new-tree)
        (let ((resolved (selected-lineage new-selection new-tree 'w history)))
          (is (not (null resolved)))
          (is (equal (nthcdr 1 (lineage new-tree 'w)) resolved)))))))

;;; Raise and lower

(test raise-from-void-gives-level-one
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is (= 1 (selection-level (raise-selection nil tree 'w history)
                         tree 'w history)))
      (is (equal (rest (lineage tree 'w))
                 (selected-lineage (raise-selection nil tree 'w history)
                                   tree 'w history))))))

(test raise-goes-one-level-up-from-the-selected-level
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (dotimes (level 3)
        (is (= (1+ level)
               (selection-level (raise-selection (selection-at 'w level tree history)
                                          tree 'w history)
                         tree 'w history)))))))

(test raise-stops-at-the-root
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w))
          (selection nil))
      (dotimes (count 10)
        (setf selection (raise-selection selection tree 'w history)))
      (is (equal (list tree) (selected-lineage selection tree 'w history)))
      (is (= 3 (selection-level selection tree 'w history))))))

(test lower-goes-one-level-down-and-floors-at-the-window
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is (= 1 (selection-level (lower-selection (selection-at 'w 2 tree history)
                                          tree 'w history)
                         tree 'w history)))
      (is (= 0 (selection-level (lower-selection (selection-at 'w 1 tree history)
                                          tree 'w history)
                         tree 'w history)))
      (is (equal (lineage tree 'w)
                 (selected-lineage (lower-selection (selection-at 'w 0 tree history)
                                                    tree 'w history)
                                   tree 'w history)))
      (is (equal (lineage tree 'w)
                 (selected-lineage (lower-selection nil tree 'w history)
                                   tree 'w history))))))

(test lower-shrinks-a-run-to-its-anchor-then-descends
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (run (selection-at 'w 1 tree history 1)) ; inner and z
           (shrunk (lower-selection run tree 'w history)))
      (is (= 1 (selection-level shrunk tree 'w history)))
      (is (= 0 (selection-extent shrunk tree 'w history)))
      (is (equal (list (second (lineage tree 'w))) (selected-items shrunk tree 'w history))
          "the run shrank to its anchor")
      (is (= 0 (selection-level (lower-selection shrunk tree 'w history)
                                tree 'w history))
          "and lowering again descends"))))

(test raise-from-a-run-selects-the-container-holding-it
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (run (selection-at 'w 0 tree history 1)) ; w and y, inside inner
           (raised (raise-selection run tree 'w history)))
      (is (= 1 (selection-level raised tree 'w history)))
      (is (= 0 (selection-extent raised tree 'w history)) "raise drops the run")
      (is (eq (second (lineage tree 'w))
              (selected-item raised tree 'w history))
          "the holding container"))))

(test raise-and-lower-name-the-focus-when-the-selection-did-not-apply
  (with-deep-tree (tree)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (for-y (selection-at 'y 3 tree history)))
      ;; void for w, so raise starts at level 0 and lower stays there
      (is (= 1 (selection-level (raise-selection for-y tree 'w history) tree 'w history)))
      (is (= 0 (selection-level (lower-selection for-y tree 'w history) tree 'w history)))
      ;; the result names w: it is void again for y
      (is (= 0 (selection-level (raise-selection for-y tree 'w history) tree 'y history))))))

(test raise-and-lower-return-the-input-without-a-usable-focus
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (selection (selection-at 'w 2 tree history)))
      (dolist (focus '(nil absent))
        (is (null (raise-selection nil tree focus history)))
        (is (null (lower-selection nil tree focus history)))
        (is (eq selection (raise-selection selection tree focus history)))
        (is (eq selection (lower-selection selection tree focus history)))))))

(test raised-and-lowered-selections-store-the-given-tree-and-history
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (edited-tree (marked-around tree 'y))
           (later-history (mru-raise history 'w))
           (raised (raise-selection nil tree 'w history))
           (lowered (lower-selection (selection-at 'w 3 tree history)
                                     tree 'w history)))
      ;; raised from void reaches inner; lowered from the root reaches middle
      (is (eq (second (lineage tree 'w))
              (selected-item raised tree 'w history)))
      (is (eq (third (lineage tree 'w))
              (selected-item lowered tree 'w history)))
      (dolist (selection (list raised lowered))
        (is (plusp (selection-level selection tree 'w history)))
        ;; ... and not to an edited tree or a later history
        (is (= 0 (selection-level selection edited-tree 'w history)))
        (is (= 0 (selection-level selection tree 'w later-history)))))))

;;; Acting through the selection

(test levels-zero-and-one-edit-one-container-and-level-two-its-parent
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (dolist (level '(0 1))
        (is-tree `(,outer () x (,middle () (,inner (:marker t) w y) z))
                 (edit-through-selection (selection-at 'w level tree history)
                                         tree 'w history #'marked)))
      (is-tree `(,outer () x (,middle (:marker t) (,inner () w y) z))
               (edit-through-selection (selection-at 'w 2 tree history)
                                       tree 'w history #'marked))
      (is-tree `(,outer (:marker t) x (,middle () (,inner () w y) z))
               (edit-through-selection (selection-at 'w 3 tree history)
                                       tree 'w history #'marked))
      ;; a void selection acts as level 0
      (is-tree `(,outer () x (,middle () (,inner (:marker t) w y) z))
               (edit-through-selection nil tree 'w history #'marked)))))

(test acting-keeps-the-selection-at-its-level-for-the-new-tree-and-history
  (with-deep-tree (tree :stamped t)
    (let ((history (mru-raise nil 'w)))
      (dolist (level '(0 1 2 3))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w level tree history)
                                    tree 'w history #'marked)
          (is (not (eq tree new-tree)))
          (is (= level (selection-level new-selection new-tree 'w history)))
          (is (equal (nthcdr level (lineage new-tree 'w))
                     (selected-lineage new-selection new-tree 'w history)))))
      ;; it stores the new tree and the same history, and names the same window
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection (selection-at 'w 2 tree history)
                                  tree 'w history #'marked)
        (is (= 0 (selection-level new-selection tree 'w history)))
        (is (= 0 (selection-level new-selection new-tree 'w (mru-raise history 'w))))
        (is (= 0 (selection-level new-selection new-tree 'y history)))))))

(test acting-from-a-nil-or-void-selection-gives-a-level-zero-selection-naming-the-focus
  (with-deep-tree (tree)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (void (selection-at 'y 2 tree history)))
      (dolist (selection (list nil void))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection selection tree 'w history #'marked)
          (is-tree `(,outer () x (,middle () (,inner (:marker t) w y) z)) new-tree)
          (is (not (null new-selection)))
          (is (= 0 (selection-level new-selection new-tree 'w history)))
          ;; the new selection can be raised in the new tree: it applies there
          (is (= 1 (selection-level (raise-selection new-selection new-tree 'w history)
                             new-tree 'w history))))))))

(test acting-without-an-applicable-focus-returns-the-inputs
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (selection (selection-at 'w 1 tree history)))
      (dolist (selection (list nil selection))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection selection tree 'absent history #'marked)
          (is (eq tree new-tree))
          (is (eq selection new-selection)))))))

(test acting-without-a-focus-edits-the-root-and-has-no-selection
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (dolist (selection (list nil (selection-at 'w 1 tree history)))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection selection tree nil history #'marked)
          (is-tree `(,outer (:marker t) x (,middle () (,inner () w y) z)) new-tree)
          (is (null new-selection)))))))

;;; Collapse adjustment

(test collapse-of-the-selected-container-lowers-the-selection-to-its-replacement
  ;; (outer () x (tabbed () w)), level 1 is tabbed; transparent, it collapses
  ;; into w, which replaces it
  (with-rules ((outer) (tabbed) (clear))
    (with-rule-traits ((clear :transparent-p t))
      (let* ((tree (stamped `(,outer () x (,tabbed () w))))
             (history (mru-raise nil 'w)))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w 1 tree history)
                                    tree 'w history (with-rule-of clear))
          (is-tree `(,outer () x w) new-tree)
          (is (orrery.model::selection-applies-p new-selection new-tree 'w
                                                 history))
          (is (eq 'w (selected-item new-selection new-tree 'w history)))
          (is (= 0 (selection-level new-selection new-tree 'w history)))
          (is (eq 'w (first (selected-lineage new-selection new-tree 'w history)))))))))

(test collapse-above-the-window-lowers-the-selection-by-one-level
  ;; (outer () x (tabbed () (inner () w y))), level 2 is tabbed; transparent, it
  ;; collapses into inner, which replaces it
  (with-rules ((outer) (tabbed) (inner) (clear))
    (with-rule-traits ((clear :transparent-p t))
      (let* ((tree (stamped `(,outer () x (,tabbed () (,inner () w y)))))
             (history (mru-raise nil 'w))
             (inner-container (second (lineage tree 'w))))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w 2 tree history)
                                    tree 'w history (with-rule-of clear))
          (is-tree `(,outer () x (,inner () w y)) new-tree)
          (is (= 1 (selection-level new-selection new-tree 'w history)))
          (is (eq (container-rule inner-container)
                  (container-rule
                   (first (selected-lineage new-selection new-tree 'w history))))))))))

(test an-edit-without-collapse-keeps-the-level
  (with-rules ((outer) (inner) (other))
    (let* ((tree (stamped `(,outer () x (,inner () w y))))
           (history (mru-raise nil 'w)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection (selection-at 'w 1 tree history)
                                  tree 'w history
                                  (lambda (container)
                                    (container-with-rule container other)))
        (is-tree `(,outer () x (,other () w y)) new-tree)
        (is (= 1 (selection-level new-selection new-tree 'w history)))
        (is (eq other (container-rule
                       (first (selected-lineage new-selection new-tree 'w
                                                history)))))))))

;;; Keeping the item or its replacement (DEC-277)

(test stamped-ancestor-collapse-keeps-the-selection-on-the-selected-container
  ;; (outer () x (a () (b () w y))), focus w, b selected at level 1; a's opaque
  ;; rule is replaced by a transparent clear, so a collapses into b above the
  ;; selection
  (with-rules ((outer) (a) (b) (clear :transparent-p t))
    (let* ((tree (stamped `(,outer () x (,a () (,b () w y)))))
           (history (mru-raise nil 'w))
           (selected (selection-at 'w 1 tree history))
           (b-container (second (lineage tree 'w))))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection selected tree 'w history
                                  (with-rule-of clear)
                                  (lambda (container)
                                    (eq a (container-rule container))))
        (is-tree `(,outer () x (,b () w y)) new-tree)
        (is (= 1 (selection-level new-selection new-tree 'w history)))
        (is (same-item-p b-container
                         (selected-item new-selection new-tree 'w history)))))))

(test item-after-edit-answers-the-new-root-when-the-edit-replaced-the-root
  ;; (h () (v () (tier () w y)) x), focus w, tier selected at level 1; the
  ;; new tree is a fresh unstamped root holding w, so no old ancestor is on
  ;; its lineage
  (with-rules ((h) (v) (tier) (other))
    (let* ((tree (stamped `(,h () (,v () (,tier () w y)) x)))
           (new-tree (tree-of `(,other () (,tier () w y))))
           (item (second (lineage tree 'w))))
      (is-ids '(1 (2 (3 w y)) x) tree)
      (is (null (container-id new-tree)) "fixture: the new root is unstamped")
      (is (eq new-tree (orrery.model::item-after-edit item tree new-tree 'w)))
      (is (null (orrery.model::item-after-edit item tree new-tree 'z))))))

(test item-after-edit-skips-an-ancestor-that-survived-off-the-focus-lineage
  ;; (h () (v () (tier () w y)) x), focus w, tier selected; v and h keep their
  ;; ids but v moves off w's lineage and tier is replaced by tier2 under h
  (with-rules ((h) (v) (tier) (tier2))
    (let* ((tree (stamped `(,h () (,v () (,tier () w y)) x)))
           (new-tree (orrery.model::tree-rename
                      (stamped `(,h () (,v () x) (,tier2 () w y)))
                      3 4))
           (item (second (lineage tree 'w))))
      (is-ids '(1 (2 (3 w y)) x) tree)
      (is-ids '(1 (2 x) (4 w y)) new-tree)
      (is (eq (second (lineage new-tree 'w))
              (orrery.model::item-after-edit item tree new-tree 'w)))
      (is (null (orrery.model::item-after-edit item tree new-tree 'z))))))

(test item-after-edit-finds-the-item-rebuilt-under-its-id-below-a-new-parent
  ;; (h () (p () (a () w y))), focus w, a selected; the new tree holds a's
  ;; replacement under a new container q: h keeps its id, the replacement
  ;; carries a's old id, and q has the id neither p nor a had
  (with-rules ((h) (p) (a) (q) (a2))
    (let* ((tree (stamped `(,h () (,p () (,a () w y)))))
           (new-tree (nth-value 0 (orrery.model::tree-rename
                                   (stamped `(,h () (,q () (,a2 () w y))))
                                   2 4)))
           (item (second (lineage tree 'w))))
      (is-ids '(1 (2 (3 w y))) tree)
      (is-ids '(1 (4 (3 w y))) new-tree)
      (is (not (eq item (second (lineage new-tree 'w))))
          "fixture: w's holder is a new object under a new parent")
      (is (eq (second (lineage new-tree 'w))
              (orrery.model::item-after-edit item tree new-tree 'w)))
      (is (null (orrery.model::item-after-edit item tree new-tree 'z))))))

(test item-after-edit-ignores-the-item-kept-off-the-focus-lineage
  ;; (h () (a () w x) y), focus w, a selected; the new tree keeps h and a with
  ;; their old ids but a no longer holds w, which a new container b holds
  (with-rules ((h) (a) (b))
    (let* ((tree (stamped `(,h () (,a () w x) y)))
           (new-tree (stamped `(,h () (,a () x) (,b () w) y)))
           (item (second (lineage tree 'w)))
           (holder (second (lineage new-tree 'w))))
      (is-ids '(1 (2 w x) y) tree)
      (is-ids '(1 (2 x) (3 w) y) new-tree)
      (is (not (eq item holder)) "fixture: w's holder is a new container")
      (is (eq holder (orrery.model::item-after-edit item tree new-tree 'w)))
      (is (null (orrery.model::item-after-edit item tree new-tree 'z))))))

(test kept-run-stays-a-run-when-its-stamped-middle-is-rebuilt
  ;; (k () a (m () b c) d e), stamped; the run a..d covers a, m and d; m's
  ;; rule changes, rebuilding it with the same id
  (with-rules ((k) (m) (other))
    (let* ((tree (stamped `(,k () a (,m () b c) d e)))
           (history (mru-raise nil 'a))
           (selection (selection-of 'a tree 'a history 'd))
           (middle (second (lineage tree 'b)))
           (old-run (list 'a middle 'd)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection
           selection tree 'a history
           (lambda (container)
             (orrery.model::replace-children
              container
              (mapcar (lambda (child)
                        (if (eq middle (child-item child))
                            (orrery.model::reitem
                             child (container-with-rule middle other))
                            child))
                      (container-children container)))))
        (is-tree `(,k () a (,other () b c) d e) new-tree)
        (let ((new-run (selected-items new-selection new-tree 'a history)))
          (is (= 3 (length new-run)))
          (is (= 2 (selection-extent new-selection new-tree 'a history)))
          (is (every #'same-item-p old-run new-run))
          (is (not (eq middle (second new-run))))
          (is (same-item-p middle (second new-run))))))))

(test kept-run-across-a-container-with-rule-change-on-its-holder
  ;; (k () a (m () b c) d e), unstamped; the same run a..d, the holder k's
  ;; rule changed so every member is the same object in the new tree
  (with-rules ((k) (m) (other))
    (let* ((tree (tree-of `(,k () a (,m () b c) d e)))
           (history (mru-raise nil 'a))
           (selection (selection-of 'a tree 'a history 'd))
           (middle (second (lineage tree 'b)))
           (old-run (list 'a middle 'd)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection selection tree 'a history
                                  (lambda (container)
                                    (container-with-rule container other)))
        (is-tree `(,other () a (,m () b c) d e) new-tree)
        (let ((new-run (selected-items new-selection new-tree 'a history)))
          (is (= 3 (length new-run)))
          (is (= 2 (selection-extent new-selection new-tree 'a history)))
          (is (every #'eq old-run new-run)))))))

(test kept-run-that-loses-a-member-keeps-the-anchor-only
  ;; (k () a (m () b c) d e), focus b; the run m..e covers m, d and e, and
  ;; removing d leaves m and e both in place, so only the membership check
  ;; rejects the run and the anchor alone is kept
  (with-rules ((k) (m))
    (let* ((tree (tree-of `(,k () a (,m () b c) d e)))
           (history (mru-raise nil 'b))
           (anchor (second (lineage tree 'b)))
           (selection (selection-of anchor tree 'b history 'e)))
      (multiple-value-bind (new-tree kept)
          (edit-through-selection selection tree 'b history
                                  (lambda (container)
                                    (orrery.model::remove-item container 'd)))
        (is-tree `(,k () a (,m () b c) e) new-tree)
        (is (eq anchor (selected-item kept new-tree 'b history))
            "the anchor alone is kept")
        (is (= 0 (selection-extent kept new-tree 'b history))
            "not the shorter run m..e")
        (is (orrery.model::selection-applies-p kept new-tree 'b history))))))

;;; Carrying a kept selection across the stamp: the pair (EDITED, STORED)

(defun stored-from (edited)
  "The tree the cell stores for EDITED: its real stamp (STAMP-IDS)."
  (stamp-ids edited (counting-minter)))

(test a-selection-carried-across-the-stamp-still-applies
  (with-deep-tree (edited)
    (let* ((stored (stored-from edited))
           (selection (selection-at 'w 2 edited '()))
           (carried (selection-in-tree selection edited stored)))
      (is (not (eq edited stored)) "fixture: the stamp copied the tree")
      (is (= 2 (selection-level carried stored 'w '())) "the stamp moved the selection")
      (is (eq (nth 2 (lineage stored 'w)) (outlined-container carried stored 'w '()))
          "the stamp lost the selection"))))

(test a-run-carried-across-the-stamp-still-applies
  (with-deep-tree (edited)
    (let* ((stored (stored-from edited))
           (selection (selection-at 'w 1 edited '() 1))
           (carried (selection-in-tree selection edited stored)))
      (is (not (eq edited stored)) "fixture: the stamp copied the tree")
      (is (= 1 (selection-extent carried stored 'w '()))
          "the stamp keeps the extent")
      (is (= 2 (length (selected-items carried stored 'w '())))
          "and the run survives the stamped containers"))))

(test a-selection-carried-across-the-stamp-keeps-its-window-and-history
  (with-deep-tree (edited)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (other (mru-raise nil 'w))
           (stored (stored-from edited))
           (carried (selection-in-tree (selection-at 'w 2 edited history)
                                       edited stored)))
      (is (eq (nth 2 (lineage stored 'w)) (outlined-container carried stored 'w history))
          "the carried selection does not apply under its own history")
      (is (null (outlined-container carried stored 'w other))
          "the carried selection applies under another history"))))

(test a-real-stamp-of-a-fresh-group-keeps-the-selection-on-the-stamped-container
  (with-rules ((band) (group))
    (let* ((tree (tree-of `(,band () a b c d)))
           (history (mru-raise nil 'b)))
      (multiple-value-bind (edited kept)
          (group-selection (selection-at 'b 0 tree history 1) tree 'b history group)
        (let* ((stored (stored-from edited))
               (carried (selection-in-tree kept edited stored))
               (container (second (lineage stored 'b))))
          (is (null (container-id (second (lineage edited 'b))))
              "fixture: the group is unstamped when edited")
          (is (container-id container) "fixture: the stamp gave it an id")
          (is (eq container (selected-item carried stored 'b history))))))))

(test a-stale-selection-comes-back-unchanged-and-void
  (with-deep-tree (stale-tree)
    (let* ((history (mru-raise nil 'w))
           (stale (selection-at 'w 2 stale-tree history))
           (edited (marked-around stale-tree 'y))
           (stored (stored-from edited)))
      (is (eq stale (selection-in-tree stale edited stored)))
      (is (= 0 (selection-level stale stored 'w history)))
      (is (null (outlined-container stale stored 'w history))))))

(test the-unfitting-stale-rebind-test-a-collapsed-ancestor-keeps-the-selection-void
  ;; RV-141 F-1: the selection's level does not fit the lineage in the new tree
  (with-rules ((outer) (middle) (inner))
    (let* ((history (mru-raise nil 'w))
           (before (tree-of `(,outer () x (,middle () (,inner () w y) z))))
           (stale (selection-at 'w 3 before history))
           (edited (tree-of `(,outer () x (,middle () w z))))
           (stored (stored-from edited)))
      (is (< (length (lineage stored 'w)) 4) "fixture: the lineage no longer fits")
      (let ((carried (selection-in-tree stale edited stored)))
        (is (eq stale carried) "a stale selection is returned, not rebound")
        (is (= 0 (selection-level carried stored 'w history)))
        (is (null (outlined-container carried stored 'w history)))))))

(test a-selection-against-stored-comes-back-as-the-same-object
  (let* ((tree (stamped '(share-h () (share-v () w x) a)))
         (history (mru-raise nil 'w))
         (selection (selection-at 'w 1 tree history)))
    (is (eq selection (selection-in-tree selection tree tree))
        "EDITED and STORED are the same tree")
    (let* ((edited (tree-of '(share-h () (share-v () w x) a)))
           (stored (stored-from edited))
           (carried (selection-in-tree (selection-at 'w 1 edited history)
                                       edited stored)))
      (is (not (eq edited stored)) "fixture: the stamp copied the tree")
      (is (eq carried (selection-in-tree carried edited stored))
          "a selection already carried to STORED comes back as itself"))))

(test a-nil-selection-has-no-tree
  (with-deep-tree (tree)
    (is (null (selection-in-tree nil tree (stored-from tree))))))

(test edit-through-selection-keeps-no-selection-when-the-edit-removes-the-focus
  ;; RV-141 F-1: the callback returns (overlay () x), which holds no w
  (let* ((tree (stamped '(share-h () (share-v () w x) a)))
         (history (mru-raise nil 'w))
         (selection (selection-of (second (lineage tree 'w)) tree 'w history)))
    (multiple-value-bind (new-tree kept)
        (edit-through-selection selection tree 'w history
                                (lambda (container)
                                  (declare (ignore container))
                                  (tree-of '(overlay () x))))
      (is-tree '(share-h () (overlay () x) a) new-tree)
      (is (null kept)))))

;;; The outline's input

(test outlined-container-is-nil-at-level-zero-when-void-and-without-a-focus
  (with-deep-tree (tree)
    (let ((history (mru-raise (mru-raise nil 'y) 'w))
          (stale (mru-raise nil 'w)))
      (is (null (outlined-container (selection-at 'w 0 tree history)
                                    tree 'w history)))
      (is (null (outlined-container nil tree 'w history)))
      (is (null (outlined-container (selection-at 'y 2 tree history)
                                    tree 'w history)))
      ;; another history: void
      (is (null (outlined-container (selection-at 'w 2 tree stale)
                                    tree 'w history)))
      ;; no focus, or one not in the tree
      (is (null (outlined-container (selection-at 'w 2 tree history)
                                    tree nil history)))
      (is (null (outlined-container nil tree nil history)))
      (is (null (outlined-container (selection-at 'w 2 tree history)
                                    tree 'absent history))))))

(test outlined-container-is-the-selected-container-at-level-one-or-above
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w))
          (full (lineage tree 'w)))
      (loop for level from 1 to 3
            do (is (eq (nth level full)
                       (outlined-container (selection-at 'w level tree history)
                                           tree 'w history)))))))

;;; The selected item

(test selected-item-is-the-outlined-container-at-level-one-or-more
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (raised (raise-selection nil tree 'w history))
           (twice (raise-selection raised tree 'w history)))
      (is (eq (second (lineage tree 'w))
              (selected-item raised tree 'w history)))
      (is (eq (third (lineage tree 'w))
              (selected-item twice tree 'w history))))))

(test selected-item-is-the-focus-at-level-zero-and-when-void
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (raised (raise-selection nil tree 'w history)))
      (is (eq 'w (selected-item nil tree 'w history)))
      (is (eq 'w (selected-item (lower-selection raised tree 'w history)
                                tree 'w history)))
      ;; void: made under another history
      (is (eq 'w (selected-item raised tree 'w (copy-list history)))))))

(test selected-item-is-nil-without-a-focus
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (raised (raise-selection nil tree 'w history)))
      (is (null (selected-item nil tree nil history)))
      (is (null (selected-item raised tree nil history))))))

;;; The selection of an item

(test selection-of-a-container-outlines-that-container
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (loop for level from 1
            for container in (rest (lineage tree 'w))
            for selection = (selection-of container tree 'w history)
            do (is (eq container (outlined-container selection tree 'w history)))
               (is (= level (selection-level selection tree 'w history)))))))

(test selection-of-the-window-is-level-zero
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (selection (selection-of 'w tree 'w history)))
      (is (null (outlined-container selection tree 'w history)))
      (is (eq 'w (selected-item selection tree 'w history)))
      (is (= 0 (selection-level selection tree 'w history))))))

(test selection-of-an-item-off-the-lineage-is-nil
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is (null (selection-of 'y tree 'w history)))
      (is (null (selection-of 'absent tree 'w history)))
      (is (null (selection-of 'w tree 'absent history))))))

(test selection-of-a-run-reads-from-item-to-end
  (with-deep-tree (tree)
    (let ((w-history (mru-raise nil 'w))
          (y-history (mru-raise nil 'y)))
      (is (= 0 (selection-extent (selection-of 'w tree 'w w-history)
                                 tree 'w w-history)))
      (is (equal '(w y) (selected-items (selection-of 'w tree 'w w-history 'y)
                                        tree 'w w-history)))
      (is (equal '(w y) (selected-items (selection-of 'w tree 'w w-history 'y)
                                        tree 'w w-history)))
      (is (= 1 (selection-extent (selection-of 'w tree 'w w-history 'y)
                                 tree 'w w-history)))
      (is (equal '(w y) (selected-items (selection-of 'y tree 'y y-history 'w)
                                        tree 'y y-history)))
      (is (= -1 (selection-extent (selection-of 'y tree 'y y-history 'w)
                                  tree 'y y-history))
          "an end before the item gives a run grown backwards")
      (is (= 0 (selection-extent (selection-of 'w tree 'w w-history 'x)
                                 tree 'w w-history))
          "an end that is no sibling leaves the item alone"))))

(test selection-of-finds-the-container-by-identity-not-by-value-or-id
  ;; The copy is equal to the real container by value and by id, and is not in
  ;; the tree; a search by value or id would find the real one for it.
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (stamped (stamp-ids tree (counting-minter)))
           (real (second (lineage stamped 'w)))
           (copy (container (container-rule real)
                            :id (container-id real)
                            :params (container-params real)
                            :children (container-children real))))
      (is (not (eq real copy)))
      (is (tree-equal-p real copy) "fixture: the copy differs by value")
      (is (equal (container-id real) (container-id copy))
          "fixture: the copy differs by id")
      (is (null (selection-of copy stamped 'w history)))
      (is (eq real (outlined-container (selection-of real stamped 'w history)
                                       stamped 'w history))))))

;;; Keeping the selection through moves

(defun outlined-ids (steps window history)
  "The container-id of the container each of STEPS, (tree . selection) pairs,
outlines; nil for a step that outlines nothing."
  (mapcar (lambda (step)
            (let ((container (outlined-container (cdr step) (car step)
                                                 window history)))
              (and container (container-id container))))
          steps))

(defun is-outline-kept-through-moves (form path window sides)
  "Check that the container at PATH in the stamped tree of FORM stays outlined,
by id, across moves towards SIDES, each of which changes the tree."
  (let* ((tree (stamped form))
         (item (apply #'nested-item tree path))
         (id (container-id item))
         (history (mru-raise nil window))
         (steps (selections-through-edits tree item window history
                                          #'tree-move sides)))
    (is (integerp id) "fixture: the item has an id")
    (is (equal (make-list (length sides) :initial-element id)
               (outlined-ids steps window history)))
    (loop for previous = tree then (car step)
          for step in steps
          do (is (not (tree-equal-p previous (car step)))
                 "fixture: a move changed nothing"))))

(test an-outlined-container-keeps-its-id-through-two-moves-that-collapse-its-old-parent
  ;; moving T out of share-v [T, d] leaves d alone, and the parent collapses
  (is-outline-kept-through-moves
   '(share-h () a (share-v () (tabbed () b c) d))
   '(1 0) 'b '(:right :left)))

(test an-outlined-container-keeps-its-id-through-two-moves-into-a-sibling-container
  (is-outline-kept-through-moves
   '(share-h () (tabbed () b c) (share-v () d e))
   '(0) 'b '(:right :left)))

(test an-outlined-container-keeps-its-id-through-two-moves-across-the-root
  ;; :bottom has no place in a row: the root wraps, then :top steps inside it
  (is-outline-kept-through-moves
   '(share-h () a (tabbed () b c))
   '(1) 'b '(:bottom :top)))

(test a-move-through-a-void-selection-moves-the-window-and-selects-it
  ;; a void selection resolves to the focus (DEC-083): the move takes the
  ;; window, and the kept selection stands for the window in the moved tree,
  ;; not for the container it was once made on
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (selection (selection-of (second (lineage tree 'w)) tree 'w history))
           (edited (marked-around tree 'y)))
      (is (not (orrery.model::selection-applies-p selection edited 'w history))
          "fixture: the selection no longer applies")
      (multiple-value-bind (moved kept)
          (travel-selection selection edited 'w history :right #'tree-move)
        (is (equal '(y w)
                   (mapcar #'child-item
                           (container-children (second (lineage moved 'w)))))
            "the window moved, not the container it was selected in")
        (is (orrery.model::selection-applies-p kept moved 'w history)
            "a selection is kept, made against the moved tree")
        (is (= 0 (selection-level kept moved 'w history)))
        (is (eq 'w (selected-item kept moved 'w history)))))))

;;; The sibling step

(defmacro with-siblings ((tree) &body body)
  "Bind TREE to (outer () a (inner () b c) d): inner between two windows."
  `(with-rules ((outer) (inner))
     (let ((,tree (tree-of `(,outer () a (,inner () b c) d))))
       ,@body)))

(test sibling-step-gives-a-window-sibling-and-that-window
  (with-siblings (tree)
    (let ((history (mru-raise nil 'd)))
      (multiple-value-bind (sibling window)
          (sibling-step nil tree 'd history '(d) :next)
        (is (eq 'a sibling))
        (is (eq 'a window)))
      (multiple-value-bind (sibling window)
          (sibling-step nil tree 'a history '(a) :previous)
        (is (eq 'd sibling))
        (is (eq 'd window))))))

(test sibling-step-gives-a-container-sibling-and-its-recent-window-under-windows
  (with-siblings (tree)
    (let ((history (mru-raise nil 'a))
          (inner (nested-item tree 1)))
      (dolist (windows '((c b a) (b c a)))
        (multiple-value-bind (sibling window)
            (sibling-step nil tree 'a history windows :next)
          (is (eq inner sibling))
          (is (eq (first windows) window)))))))

(test sibling-step-steps-from-a-raised-selection-between-containers
  (with-rules ((outer) (left) (right))
    (let* ((tree (tree-of `(,outer () (,left () a b) (,right () c d))))
           (history (mru-raise nil 'a))
           (selection (selection-of (nested-item tree 0) tree 'a history)))
      (multiple-value-bind (sibling window)
          (sibling-step selection tree 'a history '(d c a) :next)
        (is (eq (nested-item tree 1) sibling))
        (is (eq 'd window))))))

(test sibling-step-steps-from-a-selected-container-only-under-its-stored-history
  (with-siblings (tree)
    (let* ((history (mru-raise nil 'b))
           (selection (selection-of (nested-item tree 1) tree 'b history))
           ;; a list that is not HISTORY, with the same contents
           (windows (copy-list history)))
      ;; from inner, :next is d
      (multiple-value-bind (sibling window)
          (sibling-step selection tree 'b history windows :next)
        (is (eq 'd sibling))
        (is (eq 'd window)))
      ;; WINDOWS is not the stored history: the selection is void and the step
      ;; is from b, whose next is c
      (multiple-value-bind (sibling window)
          (sibling-step selection tree 'b windows history :next)
        (is (eq 'c sibling))
        (is (eq 'c window)))
      ;; and a fresh equal history is not the stored one either
      (multiple-value-bind (sibling window)
          (sibling-step selection tree 'b (copy-list history) windows :next)
        (is (eq 'c sibling))
        (is (eq 'c window))))))

(test sibling-step-is-nil-at-the-root
  (with-siblings (tree)
    (let* ((history (mru-raise nil 'b))
           (selection (selection-of tree tree 'b history)))
      (is (null (sibling-step selection tree 'b history '(b) :next)))
      (is (null (sibling-step selection tree 'b history '(b) :previous))))))

(test sibling-step-is-nil-for-an-only-child
  (with-rules ((outer) (inner))
    (let* ((tree (tree-of `(,outer () (,inner () a))))
           (history (mru-raise nil 'a))
           (selection (selection-of (nested-item tree 0) tree 'a history)))
      ;; a is alone in inner, and inner alone in outer
      (is (null (sibling-step nil tree 'a history '(a) :next)))
      (is (null (sibling-step selection tree 'a history '(a) :previous))))))

(test sibling-step-is-nil-without-a-focus-and-when-the-sibling-holds-no-window
  (with-siblings (tree)
    (is (null (sibling-step nil tree nil '() '() :next))))
  (with-rules ((outer) (inner))
    (let ((tree (tree-of `(,outer () a (,inner ()))))
          (history (mru-raise nil 'a)))
      (is (null (sibling-step nil tree 'a history '(a) :next))))))

;;; arrived-selection: what stands for the container the windows arrived as

(defun is-arrived-selection-outlining (expected windows tree window)
  "Check that ARRIVED-SELECTION of WINDOWS in TREE through WINDOW outlines
EXPECTED, a container of TREE, under a history of WINDOW."
  (let* ((history (mru-raise nil window))
         (selection (arrived-selection windows tree window history)))
    (is (eq expected (outlined-container selection tree window history)))))

(test arrived-selection-stands-for-a-container-placed-in-the-root
  (let ((tree (tree-insert (tree-of '(share-h () a b))
                           (tree-of '(overlay () x y)) :last)))
    (is-arrived-selection-outlining (nested-item tree 2) '(x y) tree 'x)))

(test arrived-selection-stands-for-a-container-placed-after-an-anchor-in-a-nested-one
  (let ((tree (tree-insert (tree-of '(share-h () a (share-v () b c) d))
                           (tree-of '(overlay () x y)) '(:after b))))
    (is-tree '(share-h () a (share-v () b (overlay () x y) c) d) tree)
    (is-arrived-selection-outlining (nested-item tree 1 1) '(x y) tree 'y)))

(test arrived-selection-stands-for-the-arrived-container-not-the-group-it-is-in
  (let ((tree (tree-insert (tree-of '(share-h () a (overlay () b c)))
                           (tree-of '(share-v () x y)) '(:beside b :right))))
    (is-tree '(share-h () a (overlay () (share-h () b (share-v () x y)) c)) tree)
    (is-arrived-selection-outlining (nested-item tree 1 0 1) '(x y) tree 'x)))

(test arrived-selection-stands-for-the-container-that-is-the-roots-only-child
  (let ((tree (tree-insert (tree-of '(share-h ())) (tree-of '(overlay () x y))
                           :last)))
    (is-tree '(share-h () (overlay () x y)) tree)
    (is-arrived-selection-outlining (nested-item tree 0) '(x y) tree 'y)))

(test arrived-selection-is-nil-when-the-windows-arrived-as-one-window
  (let ((tree (tree-insert (tree-of '(share-h () a b)) (tree-of '(share-v () x))
                           :last))
        (history (mru-raise nil 'x)))
    (is-tree '(share-h () a b x) tree)
    (is (null (arrived-selection '(x) tree 'x history)))))

(test arrived-selection-is-nil-when-the-window-did-not-arrive
  ;; the destination already held a, so only x and y arrived
  (let ((tree (tree-insert (tree-of '(share-h () b (overlay () a)))
                           (tree-of '(share-v () x y)) '(:after a)))
        (history (mru-raise nil 'a)))
    (is-tree '(share-h () b (overlay () a (share-v () x y))) tree)
    (is (null (arrived-selection '(x y) tree 'a history)))))

;;; Acting on the first container that satisfies a predicate (SL-019 PHASE-04)

(defun has-rule-p (rule)
  "A container predicate: true of the containers whose rule is RULE."
  (lambda (container) (eq rule (container-rule container))))

(test a-predicate-sends-the-edit-to-the-first-container-of-the-lineage-that-satisfies-it
  (with-deep-tree (tree :stamped t)
    (let ((history (mru-raise nil 'w)))
      ;; from the inner container (level 0) and from the middle one (level 2)
      ;; the first middle container is the middle one; inner is skipped
      (dolist (level '(0 2))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w level tree history)
                                    tree 'w history #'marked (has-rule-p middle))
          (is-tree `(,outer () x (,middle (:marker t) (,inner () w y) z)) new-tree)
          (is (= level (selection-level new-selection new-tree 'w history))
              "the selection kept its level ~D" level)))))
  ;; two nested containers of one rule: the inner one, nearest the selection,
  ;; is the first the predicate meets
  (with-rules ((same))
    (let* ((tree (tree-of `(,same () x (,same () w y))))
           (history (mru-raise nil 'w)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection (selection-at 'w 0 tree history)
                                  tree 'w history #'marked (has-rule-p same))
        (is-tree `(,same () x (,same (:marker t) w y)) new-tree)
        (is (= 0 (selection-level new-selection new-tree 'w history)))))))

(test a-predicate-no-container-at-or-above-the-selection-satisfies-leaves-tree-and-selection
  (with-deep-tree (tree)
    (let* ((history (mru-raise nil 'w))
           (below (selection-at 'w 3 tree history))
           (none (selection-at 'w 0 tree history)))
      ;; nothing above the root satisfies a rule only the middle has
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection below tree 'w history #'marked (has-rule-p middle))
        (is (eq tree new-tree))
        (is (eq below new-selection)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection none tree 'w history #'marked (constantly nil))
        (is (eq tree new-tree))
        (is (eq none new-selection))))))

(test no-predicate-acts-on-the-selected-container-as-before
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is-tree `(,outer () x (,middle () (,inner (:marker t) w y) z))
               (edit-through-selection (selection-at 'w 0 tree history)
                                       tree 'w history #'marked nil)))))

;;; Acting on the run (IMP-141): an item command acts on the whole selection,
;;; its run, as one item. *ROW* (t/named-trees.lisp) holds four children so that a
;;; run can sit in the middle of it, and their weights differ so a spread shows.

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

(test a-run-swapped-takes-both-its-items-and-keeps-the-run
  (with-run ((tree history selection) *row* 'b 'c)
    (multiple-value-bind (new-tree kept stop)
        (edit-run selection tree 'b history
                  (lambda (tree item) (tree-swap tree item :next)))
      (is-tree '(share-h () a (d 4) (b 2) (c 3)) new-tree)
      (is (null stop))
      (is (= 1 (selection-extent kept new-tree 'b history)))
      (is (equal '(b c) (selected-items kept new-tree 'b history))
          "the run moved with its items"))))

(test a-run-goes-to-an-end-as-one-item
  (with-run ((tree history selection) *row* 'b 'c)
    (multiple-value-bind (new-tree kept)
        (edit-run selection tree 'b history
                  (lambda (tree item) (tree-to-end tree item :first)))
      (is-tree '(share-h () (b 2) (c 3) a (d 4)) new-tree)
      (is (equal '(b c) (selected-items kept new-tree 'b history))))))

(test a-run-moves-into-a-sibling-container-as-a-container-of-the-rule-it-left
  ;; it lands where a newcomer entering across the axis lands under
  ;; :after-recent: after the container's entry predecessor, here its first child
  (with-run ((tree history selection)
             '(share-h () (a 1) (b 2) (c 3) (share-v () d e)) 'b 'c)
    (multiple-value-bind (new-tree kept)
        (travel-selection selection tree 'b history :right #'tree-join
                          :entry-policy :after-recent)
      (is-tree '(share-h () a (share-v () d (share-h () (b 2) (c 3)) e)) new-tree)
      (is (equal '(b c) (selected-items kept new-tree 'b history))))))

(test a-run-climbs-out-of-a-container-with-no-place-for-it
  ;; a column has no :right place, so the run climbs to the row beside the
  ;; column; the column, left with d alone, collapses into it
  (with-run ((tree history selection)
             '(share-h () (a 1) (share-v () (b 2) (c 3) (d 1))) 'b 'c)
    (multiple-value-bind (new-tree kept)
        (travel-selection selection tree 'b history :right #'tree-move)
      (is-tree '(share-h () a d (share-v () (b 2) (c 3))) new-tree)
      (is (equal '(b c) (selected-items kept new-tree 'b history))))))

(test a-run-wraps-the-root-as-one-item
  (with-run ((tree history selection) *row* 'b 'c)
    (multiple-value-bind (new-tree kept)
        (travel-selection selection tree 'b history :top #'tree-move)
      (is-tree '(share-v () (share-h () (b 2) (c 3)) (share-h () a (d 4))) new-tree)
      (is (equal '(b c) (selected-items kept new-tree 'b history))
          "the run is found again under the new root"))))

(test a-run-moved-within-its-container-stays-loose
  (with-run ((tree history selection) *row* 'b 'c)
    (is-tree '(share-h () a (d 4) (b 2) (c 3))
             (travel-selection selection tree 'b history :right #'tree-move))))

(test a-run-moved-into-a-container-of-the-rule-it-left-joins-it-weighing-1
  ;; the overlay has no place on its left, so the run climbs to the outer row
  (with-run ((tree history selection)
             '(share-h () x (overlay () (share-h () (a 3) (b 5) c) y)) 'a 'b)
    (multiple-value-bind (new-tree kept)
        (travel-selection selection tree 'a history :left #'tree-join)
      (is-tree '(share-h () x (a 3/8) (b 5/8) (overlay () c y)) new-tree)
      (is (equal '(a b) (selected-items kept new-tree 'a history))))))

(test a-run-of-columns-leaving-a-root-only-strip-stays-loose-weighing-1
  ;; a strip's rule is never below the root, so the run cannot keep it
  (with-run ((tree history selection)
             '(run-h () (a 3) (b 5) (share-v () c d)) 'a 'b)
    (multiple-value-bind (new-tree kept)
        (travel-selection selection tree 'a history :right #'tree-join
                          :entry-policy :after-recent)
      (is-tree '(run-h () (share-v () c (a 3/8) (b 5/8) d)) new-tree)
      (is (equal '(a b) (selected-items kept new-tree 'a history))))))

(defun shown-after-travel (form anchor end side)
  "SHOWN-COLUMNS of the master-stack FORM once the run from ANCHOR to END moved to SIDE."
  (with-run ((tree history selection) form anchor end)
    (shown-columns (travel-selection selection tree anchor history side #'tree-move))))

(test a-run-that-passes-a-bar-in-its-master-stack-keeps-every-window-in-its-column
  ;; ISS-064: the run spans columns, which its gathered container cannot tell
  (loop for (form anchor end side columns)
          in '(((master-stack (:left-max 2) (:minimised p) q r s) q s :top
                ((r) q (s p)))
               ((master-stack (:left-max 1) q r s (:minimised p)) q s :bottom
                ((p r) q (s)))
               ;; without the master
               ((master-stack (:left-max 1) q r s (:minimised p)) r s :bottom
                ((p r) q (s)))
               ;; a bar behind the last window on the left stays there
               ((master-stack (:left-max 3) (:minimised p) q r (:minimised o) s) q s :top
                ((r o) q (s p))))
        do (is (equal columns (shown-after-travel form anchor end side))
               "~S to ~S, ~S in ~S" anchor end side form)))

;;; A run carries the widths of its columns (SL-034): a kept container enters
;;; with none, a dissolved one leaves its children theirs.

(test a-kept-run-container-enters-with-no-width
  ;; the columns' widths are latent under a share rule; the container has none
  ;; and the one it enters keeps its own
  (with-run ((tree history selection)
             '(share-h () (a 1) (b 2 1/3) (c 3 1/4) ((share-v () d e) 1 1/2)) 'b 'c)
    (is-tree '(share-h () a ((share-v () d (share-h () (b 2 1/3) (c 3 1/4)) e) 1 1/2))
             (travel-selection selection tree 'b history :right #'tree-join
                               :entry-policy :after-recent)))
  (with-run ((tree history selection)
             '(share-h () (a 1) (b 2 1/3) (c 3 1/4) (d 4 1/5)) 'b 'c)
    (is-tree '(share-v () (share-h () (b 2 1/3) (c 3 1/4)) (share-h () a (d 4 1/5)))
             (travel-selection selection tree 'b history :top #'tree-move))))

(test a-dissolved-run-keeps-its-childrens-widths
  ;; a strip's rule is never below the root, so the run is dissolved into the
  ;; column, its weights spread and its widths its own
  (with-run ((tree history selection)
             '(run-h () (a 1 1/5) (b 2 1/3) (c 3 1/4) (share-v () d e)) 'b 'c)
    (is-tree '(run-h () (a 1 1/5) (share-v () d (b 2/5 1/3) (c 3/5 1/4) e))
             (travel-selection selection tree 'b history :right #'tree-join
                               :entry-policy :after-recent)))
  ;; and one moved within its own strip
  (with-run ((tree history selection)
             '(run-h () (a 1 1/5) (b 2 1/3) (c 3 1/4) (d 4 1/6)) 'b 'c)
    (is-tree '(run-h () (a 1 1/5) (d 4 1/6) (b 2 1/3) (c 3 1/4))
             (travel-selection selection tree 'b history :right #'tree-move))))

(test a-run-moved-within-its-strip-keeps-its-weights-every-time
  ;; the strip shows no weights, but gathering the run to move it is not a
  ;; group: nothing is lost, however often it moves (ISS-062)
  (with-run ((tree history selection) '(run-h () (a 2) b c d) 'a 'b)
    (multiple-value-bind (once kept)
        (travel-selection selection tree 'a history :right #'tree-move)
      (is-tree '(run-h () c (a 2) b d) once)
      (is-tree '(run-h () c d (a 2) b)
               (travel-selection kept once 'a history :right #'tree-move)))))

(test a-run-moved-out-and-back-acts-as-its-container
  (with-run ((tree history selection) '(share-h () a b c) 'a 'b)
    (multiple-value-bind (up kept)
        (travel-selection selection tree 'a history :top #'tree-move)
      (is-tree '(share-v () (share-h () a b) c) up)
      (is-tree '(share-v () c (share-h () a b))
               (travel-selection kept up 'a history :bottom #'tree-move)))))

(test a-selection-of-one-moves-as-its-item
  (let ((tree (tree-of '(share-h () a b c)))
        (history (row-history 'a)))
    (is-tree '(share-v () a (share-h () b c))
             (travel-selection nil tree 'a history :top #'tree-move))
    (is (eq tree (travel-selection nil tree nil history :top #'tree-move))
        "no focus")))

;;; A run in a master-stack: its columns are read from the tree as it is, not
;;; from the one where the run is a single child.

(defun moved-in-stack (form anchor end side)
  "The literal for FORM after the run from ANCHOR to END moves towards SIDE."
  (with-run ((tree history selection) form anchor end)
    (tree-form (travel-selection selection tree anchor history side #'tree-move))))

(defun resized-run (form anchor end edge delta)
  "The run of FORM from ANCHOR to END with its EDGE moved by DELTA: (values
new-tree new-selection history tree selection). Under WITH-MASTER-LEFT."
  (with-master-left
    (with-run ((tree history selection) form anchor end)
      (multiple-value-bind (new-tree kept)
          (resize-selection selection tree anchor history edge delta)
        (values new-tree kept history tree selection)))))

(defun resized-in-stack (form anchor end edge)
  "The literal for FORM after the run from ANCHOR to END grows at EDGE by 1/10."
  (tree-form (resized-run form anchor end edge 1/10)))

(defun is-run-unmoved (form anchor end edge delta)
  "Check that moving EDGE of the run of FORM from ANCHOR to END by DELTA answers
the tree and the selection it was given."
  (multiple-value-bind (new-tree kept history tree selection)
      (resized-run form anchor end edge delta)
    (declare (ignore history))
    (is (eq tree new-tree) "~S by ~S gave ~S" edge delta (tree-form new-tree))
    (is (eq selection kept) "~S by ~S changed the selection" edge delta)))

(test a-run-of-the-master-and-a-bar-resizes-at-the-masters-edge
  ;; the bar is in the side column, but no edge of the run is its
  (let ((form '(master-stack () m (:minimised b) c)))
    (is (equal '(master-stack (:ratio 3/5) m (:minimised b) c)
               (resized-in-stack form 'm 'b :right)))
    (is-run-unmoved form 'm 'b :left 1/10)))

(test a-run-hops-whole-from-one-column-of-a-master-stack-to-the-other
  (with-master-left
    (is (equal '(master-stack (:left-max 3) a b d e c)
               (moved-in-stack '(master-stack (:left-max 1) a b c d e)
                               'd 'e :bottom))
        "right to left, under b")
    (is (equal '(master-stack (:left-max 1) a f d e b c)
               (moved-in-stack '(master-stack (:left-max 3) a f b c d e)
                               'b 'c :bottom))
        "left to right, under e")))

(test a-run-that-is-a-whole-column-of-a-master-stack-does-not-hop-but-wraps
  (with-run ((tree history selection) '(master-stack (:left-max 2) a b c d e) 'b 'c
             :stamped t)
    (is (equal '(share-v () (master-stack (:left-max 2) a d e) (share-v () b c))
               (tree-form (travel-selection selection tree 'b history :bottom
                                            #'tree-move))))))

(test a-run-steps-within-its-column-of-a-master-stack
  (is (equal '(master-stack (:left-max 3) a d b c e f)
             (moved-in-stack '(master-stack (:left-max 3) a b c d e f)
                             'b 'c :bottom))))

(test a-run-in-one-column-of-a-master-stack-trades-weight-there-alone
  (is (equal '(master-stack (:left-max 2) a b c d e)
             (resized-in-stack '(master-stack (:left-max 2) a b c d e)
                               'b 'c :bottom))
      "it is the whole left column; d, on the right, gives nothing")
  (is (equal '(master-stack (:left-max 3) a (b 23/20) (c 23/20) (d 7/10) e f)
             (resized-in-stack '(master-stack (:left-max 3) a b c d e f)
                               'b 'c :bottom)))
  ;; the entry's keys may come in any order
  (is (equal '(3/10 2)
             (destructuring-bind (rule params &rest children)
                 (resized-in-stack '(master-stack (:left-max 2) a b c d e)
                                   'b 'c :right)
               (declare (ignore rule children))
               (list (getf params :ratio) (getf params :left-max))))
      "its edge facing the master moves both dividers"))

(test a-run-across-columns-of-a-master-stack-has-only-its-outer-edges
  (let ((form '(master-stack () a b c d)))
    (dolist (edge '(:left :right :top :bottom))
      (is (equal form (resized-in-stack form 'a 'b edge))
          "~S: the divider is inside the run" edge)))
  ;; b stands above c in the left column, but the run's bottom is not b's
  (let ((form '(master-stack (:left-max 2) a b c d)))
    (dolist (edge '(:top :bottom))
      (is (equal form (resized-in-stack form 'a 'b edge)) "~S" edge)))
  (is (equal '(master-stack (:ratio 7/10 :left-max 1) a b c d)
             (resized-in-stack '(master-stack (:left-max 1) a b c d) 'a 'b :right))
      "master and left column: the right divider is the run's edge"))

(defparameter *gathered-run-embed-cases*
  (let ((e (embed "k" "m")))
    `(((master-stack (:left-max 3) m a b ,e c d)
       a b :bottom ((,e a b) m (c d)) 3)
      ((master-stack (:left-max 3) m ,e a b c d)
       a b :top ((a b ,e) m (c d)) 3)))
  "A run moved within a master-stack with an embed:
\(FORM ANCHOR END SIDE SHOWN LEFT-MAX-AFTER).")

(test a-gathered-run-leaves-an-embed-in-its-column
  (loop for (form anchor end side shown left-max-after)
          in *gathered-run-embed-cases*
        do (with-run ((tree history selection) form anchor end :stamped t)
             (let* ((result (tree-form
                             (travel-selection selection tree anchor history side
                                               #'tree-move)))
                    (expected (append shown (list left-max-after)))
                    (actual (shown-layout (tree-of result))))
               (is (equal expected actual)
                   "~S run ~S..~S towards ~S: expected ~S, got ~S"
                   form anchor end side expected actual)))))

(defparameter *run-leave-master-stack-cases*
  '(((share-h () (master-stack (:left-max 2) a b c d e) x)
     b c :left
     (share-h () (share-v () b c) (master-stack (:left-max 2) a d e) x)
     ((d) a (e)) 2 a)
    ((share-h () (master-stack (:left-max 2) a b c d e) x)
     d e :right
     (share-h () (master-stack (:left-max 2) a b c)
                 (share-v () d e) x)
     ((b) a (c)) 2 a)
    ((master-stack (:left-max 2) m a b c)
     m a :top
     (share-v () (master-stack (:left-max :all) m a) (master-stack (:left-max 2) b c))
     (() b (c)) 2 b))
  "A run leaving a master-stack altogether:
\(FORM ANCHOR END SIDE EXPECTED SHOWN LEFT-MAX-AFTER KEEPER).")

(test a-run-leaving-a-master-stack-leaves-its-left-count-as-it-was
  ;; the stored tree has ids, as a cell's has
  (loop for (form anchor end side expected-form shown left-max-after keeper)
          in *run-leave-master-stack-cases*
        do (with-run ((tree history selection) form anchor end :stamped t)
             (let* ((result (tree-form
                             (travel-selection selection tree anchor history side
                                               #'tree-move)))
                    (stack (find-if
                            (lambda (container)
                              (and (eq 'master-stack (container-rule container))
                                   (member keeper (tree-windows container))))
                            (tree-containers (tree-of result))))
                    (expected (append shown (list left-max-after)))
                    (actual (and stack (shown-layout stack))))
               (is (equal expected-form result)
                   "~S run ~S..~S towards ~S: expected ~S, got ~S"
                   form anchor end side expected-form result)
               (is (equal expected actual)
                   "~S run ~S..~S towards ~S: expected shown ~S, got ~S"
                   form anchor end side expected actual)))))

(test a-run-grows-and-shrinks-as-one-tile-and-shares-the-change
  (with-run ((tree history selection) *row* 'b 'c)
    (multiple-value-bind (new-tree kept)
        (resize-selection selection tree 'b history :right 1/10)
      (is-tree '(share-h () a (b 12/5) (c 18/5) (d 3)) new-tree)
      (is (equal '(b c) (selected-items kept new-tree 'b history))
          "both windows grew, in proportion"))
    (multiple-value-bind (new-tree)
        (resize-selection selection tree 'b history :left -1/10)
      (is-tree '(share-h () (a 2) (b 8/5) (c 12/5) (d 4)) new-tree))))

(test a-run-grown-counts-the-minimised-only-where-they-take-space-by-weight
  (with-minimum-share
    (with-rules ((weighs-all :axis :horizontal))
      (loop for (form anchor end edge expected) in
            `(;; the open ones gain 1/10 of the space the bars leave; b keeps its weight
              ((share-h () a (:minimised b) c d) a c :right
               (share-h () (a 23/20) (:minimised b) (c 23/20) (d 7/10)))
              ((share-h () (a 2) (b 1) ((:minimised c) 4) (d 1)) b c :left
               (share-h () (a 8/5) (b 7/5) ((:minimised c) 4) d))
              ;; a column of a master-stack
              ((master-stack (:ratio 3/5) m a (:minimised b) c d) a c :bottom
               (master-stack (:ratio 3/5) m (a 23/20) (:minimised b) (c 23/20) (d 7/10)))
              ;; the whole container is one item, at its own weight
              ((share-h () (share-v () a (:minimised b)) d) a b :right
               (share-h () ((share-v () a (:minimised b)) 6/5) (d 4/5)))
              ;; a rule that lays its minimised children out by weight
              ((,weighs-all () a (:minimised b) c d) a c :right
               (,weighs-all () (a 17/15) ((:minimised b) 17/15) (c 17/15) (d 3/5))))
            do (is-tree expected (resized-run form anchor end edge 1/10))))))

(test a-run-of-minimised-items-alone-does-not-move
  (is-run-unmoved '(share-h () a (:minimised b) (:minimised c) d) 'b 'c :right 1/10))

(test a-run-that-cannot-grow-leaves-the-tree-alone
  ;; d is already at *MINIMUM-SHARE*, so the edge cannot move and FN changes
  ;; nothing: the answer is the tree and the selection as they were
  (with-run ((tree history selection)
             '(share-h () (a 1) (b 2) (c 3) (d 1/20)) 'b 'c)
    (multiple-value-bind (new-tree kept stop)
        (resize-selection selection tree 'b history :right 1/10)
      (is (eq tree new-tree))
      (is (eq selection kept))
      (is (eq :no-edge-moved stop)))))

(test a-run-grown-backwards-is-kept-backwards
  (let* ((tree (tree-of *row*))
         (history (row-history 'c))
         (selection (selection-of 'c tree 'c history 'b)))   ; c back to b
    (multiple-value-bind (new-tree kept)
        (resize-selection selection tree 'c history :right 1/10)
      (is-tree '(share-h () a (b 12/5) (c 18/5) (d 3)) new-tree)
      (is (= -1 (selection-extent kept new-tree 'c history))
          "the run still reads backwards from its anchor")
      (is (equal '(b c) (selected-items kept new-tree 'c history))))))

(test a-run-that-is-all-its-containers-children-acts-on-the-container
  ;; the run is both of share-v's children, so the edit reaches share-v itself:
  ;; the edge trade is with the row's d, and the rule survives
  (with-run ((tree history selection)
             '(share-h () (a 1) ((share-v () b c) 2) (d 4)) 'b 'c)
    (multiple-value-bind (new-tree kept)
        (resize-selection selection tree 'b history :right 1/10)
      (is-tree '(share-h () a ((share-v () b c) 27/10) (d 33/10)) new-tree)
      (is (equal '(b c) (selected-items kept new-tree 'b history))))))

;;; A run of columns of a strip: its outer edges are those of its end columns

(test a-run-of-columns-resizes-at-its-outer-edges
  (with-minimum-share
    (loop for (edge delta . widths) in '((:right 1/10 1/4 () 13/30)
                                         (:right -1/10 1/4 () 7/30)
                                         (:left 1/10 3/20 (13/30) 1/3)
                                         (:left -1/10 7/20 (7/30) 1/3))
          for expected = (destructuring-bind (a b c) widths
                           `(run-h (:width 1/3) (a 2 ,a) (b 1/2 ,@b) (c 3 ,c) (d 2)))
          do (loop for (anchor end extent) in '((b c 1) (c b -1))
                   do (multiple-value-bind (new-tree kept history)
                          (resized-run '(run-h (:width 1/3)
                                         (a 2 1/4) (b 1/2) (c 3 1/3) (d 2))
                                       anchor end edge delta)
                        (is-tree expected new-tree)
                        (is (equal '(b c) (selected-items kept new-tree anchor history)))
                        (is (= extent (selection-extent kept new-tree anchor history))
                            "from ~A, the run turned round" anchor))))))

(test a-run-that-ends-in-a-bar-resizes-at-its-last-open-column
  (with-minimum-share
    (let ((form '(run-h (:width 1/3) a (b 1 1/4) (:minimised c) d)))
      (loop for (anchor end edge expected)
              in '((a c :right (a (b 1 7/20) (:minimised c) d))
                   (b c :right (a (b 1 7/20) (:minimised c) d))
                   (c d :left (a (b 1 3/20) (:minimised c) (d 1 13/30))))
            do (is-tree `(run-h (:width 1/3) ,@expected)
                        (resized-run form anchor end edge 1/10))))))

(test a-run-of-the-whole-strip-resizes-at-its-right-end-alone
  (with-minimum-share
    (let ((form '(run-h (:width 1/3) (a 1 1/4) b (c 2 1/2))))
      (loop for (delta width) in '((1/10 3/5) (-1/10 2/5))
            do (multiple-value-bind (new-tree kept history)
                   (resized-run form 'a 'c :right delta)
                 (is-tree `(run-h (:width 1/3) (a 1 1/4) b (c 2 ,width)) new-tree)
                 (is (equal '(a b c) (selected-items kept new-tree 'a history))))
               (is-run-unmoved form 'a 'c :left delta)))))

(test a-run-of-columns-has-no-vertical-edge
  (let ((form '(run-h (:width 1/3) (a 1 1/4) ((share-v () x y) 1 1/2) (c 2 1/3) d)))
    (loop for (anchor end) in '((c x) (a d))
          do (dolist (edge '(:top :bottom))
               (dolist (delta '(1/10 -1/10))
                 (is-run-unmoved form anchor end edge delta))))))

(test a-run-of-columns-that-cannot-move-is-left-alone
  (with-minimum-share
    (is-run-unmoved '(run-h (:width 1/3) a b (c 1 2) d) 'b 'c :right 1/10)
    (is-run-unmoved '(run-h (:width 1/3) a b (c 1 1/10) d) 'b 'c :right -1/10)
    (is-run-unmoved '(run-h (:width 1/3) (a 1 1/10) b c d) 'b 'c :left 1/10)))

(test one-selected-column-climbs-as-a-window-does
  (with-minimum-share
    (is-tree '(run-h (:width 1/3) a (b 2 3/5) c)
             (resized-run '(run-h (:width 1/3) a (b 2 1/2) c) 'b 'b :right 1/10))
    ;; raised to the row in its column: c's edge is the column's
    (let* ((tree (tree-of '(run-h (:width 1/3) a (share-h () b c) d)))
           (history (row-history 'c))
           (selection (selection-at 'c 1 tree history)))
      (multiple-value-bind (new-tree kept)
          (resize-selection selection tree 'c history :right 1/10)
        (is-tree '(run-h (:width 1/3) a ((share-h () b c) 1 13/30) d) new-tree)
        (is (= 1 (selection-level kept new-tree 'c history)))))))

(test a-run-of-a-containers-first-children-is-not-all-of-them
  (with-run ((tree history selection) '(share-h () a (share-v () b c d)) 'b 'c)
    (is-tree '(share-h () a (share-v () d b c))
             (edit-run selection tree 'b history
                       (lambda (tree item) (tree-to-end tree item :last))))))

(test edit-run-hands-ungroup-the-container-the-run-left
  (with-run ((tree history selection) '(share-h () a (share-v () b c d)) 'b 'c)
    (let ((left nil))
      (edit-run selection tree 'b history
                (lambda (tree item) (tree-to-end tree item :last))
                (lambda (tree container from)
                  (setf left from)
                  (tree-unwrap-spread tree container)))
      (is (eq (second (lineage tree 'b)) left)))))

(test a-run-of-all-the-roots-children-is-the-root-and-no-item-edit-moves-it
  (let* ((tree (tree-of '(share-h () a b c d)))
         (history (row-history 'a))
         (run (selection-of 'a tree 'a history 'd))
         (root (selection-of tree tree 'a history)))
    (dolist (fn (list (lambda (tree item) (tree-swap tree item :next))
                      (lambda (tree item) (tree-to-end tree item :first))
                      (lambda (tree item) (tree-move tree item :right))
                      (lambda (tree item) (tree-move-edge tree item :right 1/10))))
      (multiple-value-bind (new-tree kept)
          (edit-run run tree 'a history fn)
        (is (eq tree new-tree))
        (is (eq run kept))))
    ;; tree-move stops as it does on the root alone, its only item
    (let ((mover (lambda (tree item) (tree-move tree item :right))))
      (is (equal (nth-value 2 (edit-run run tree 'a history mover))
                 (nth-value 2 (edit-run root tree 'a history mover)))))))

(test a-run-may-hold-a-container-beside-a-window
  (let* ((tree (tree-of '(share-h () a (share-v () x y) b c)))
         (history (row-history 'x))
         (selection (selection-of (second (lineage tree 'x)) tree 'x
                                  history 'b)))
    (multiple-value-bind (new-tree kept)
        (edit-run selection tree 'x history
                  (lambda (tree item) (tree-to-end tree item :last)))
      (is-tree '(share-h () a c (share-v () x y) b) new-tree)
      (is (equal (list (second (lineage new-tree 'x)) 'b)
                 (selected-items kept new-tree 'x history))
          "the run holds the container and the window"))))

(test an-edit-that-changes-nothing-keeps-the-tree-and-the-selection
  (with-run ((tree history selection) *row* 'b 'c)
    (multiple-value-bind (new-tree kept stop)
        (edit-run selection tree 'b history
                  (lambda (tree item) (declare (ignore item)) tree))
      (is (eq tree new-tree))
      (is (eq selection kept))
      (is (null stop)))))

(test edit-run-without-a-focus-returns-its-inputs
  (with-run ((tree history selection) *row* 'b 'c)
    (multiple-value-bind (new-tree kept stop)
        (edit-run selection tree nil history
                  (lambda (tree item) (tree-swap tree item :next)))
      (is (eq tree new-tree))
      (is (eq selection kept))
      (is (null stop)))))

;;; The windows of the selection

(test selected-windows-spans-every-item-the-selection-covers
  (let* ((tree (tree-of '(share-h () a (share-v () x y) b)))
         (history (row-history 'x))
         (run (selection-of (second (lineage tree 'x)) tree 'x history 'b)))
    (is (equal '(x y b) (selected-windows run tree 'x history))
        "a container gives its windows, in order")
    (is (equal '(b) (selected-windows nil tree 'b history)) "a run of one")
    (is (equal '(z) (selected-windows nil tree 'z history))
        "a focus that floats gives just that window")
    (is (null (selected-windows nil tree nil history)) "no focus")))

;;; Unwrapping the run

(test unwrap-of-a-run-unwraps-every-container-in-it
  (let* ((tree (tree-of *unwrapping-row*))
         (history (row-history 'a))
         (run (selection-of (second (lineage tree 'a)) tree 'a history 'e)))
    (multiple-value-bind (new-tree kept stop)
        (unwrap-selection run tree 'a history)
      (is-tree '(share-h () a b c d e) new-tree)
      (is (null stop))
      (is (eq new-tree (selected-item kept new-tree 'a history))
          "the parent of the anchor's container is selected"))))

(test unwrap-of-a-run-leaves-the-windows-it-holds-alone
  (let* ((tree (tree-of '(share-h () (share-v () a b) d e)))
         (history (row-history 'a))
         (run (selection-of (second (lineage tree 'a)) tree 'a history 'd)))
    (multiple-value-bind (new-tree kept)
        (unwrap-selection run tree 'a history)
      (is-tree '(share-h () a b d e) new-tree)
      (is (eq new-tree (selected-item kept new-tree 'a history))
          "the parent of the anchor's container is selected"))))

(test unwrap-of-a-run-grown-backwards-takes-both-containers
  (let* ((tree (tree-of *unwrapping-row*))
         (history (row-history 'c))
         (run (selection-of (second (lineage tree 'c)) tree 'c history
                            (second (lineage tree 'a)))))
    (is (= -1 (selection-extent run tree 'c history)) "fixture: grown backwards")
    (multiple-value-bind (new-tree)
        (unwrap-selection run tree 'c history)
      (is-tree '(share-h () a b c d e) new-tree))))

(test unwrap-of-a-nested-container-takes-only-the-one-level
  (let* ((tree (tree-of '(share-h () ((share-v () a (share-h () b c)) 2) d)))
         (history (row-history 'a))
         (run (selection-of (second (lineage tree 'a)) tree 'a history 'd)))
    (multiple-value-bind (new-tree)
        (unwrap-selection run tree 'a history)
      (is-tree '(share-h () a (share-h () b c) d) new-tree)
      (is (container-p (second (lineage new-tree 'b)))
          "the container the run did not hold survives"))))

(test unwrap-with-no-container-in-the-run-changes-nothing
  (let* ((tree (tree-of *row*))
         (history (row-history 'b))
         (run (selection-of 'b tree 'b history 'c)))
    (multiple-value-bind (new-tree kept stop)
        (unwrap-selection run tree 'b history)
      (is (eq tree new-tree))
      (is (eq run kept))
      (is (null stop)))))

(test unwrap-containers-unwraps-a-stamped-later-member-rebuilt-by-normalisation
  ;; (share-h () (share-v () a b) (overlay () (clear () c)) d); the run of the
  ;; two containers; unwrapping the first collapses the clear in the second,
  ;; rebuilding the overlay with the same id, which must still be found
  (with-rules ((clear :transparent-p t))
    (let* ((tree (stamped `(share-h () (share-v () a b)
                                     (overlay () (,clear () c)) d)))
           (history (mru-raise nil 'a))
           (first (second (lineage tree 'a)))
           (second (child-item (second (container-children tree))))
           (selection (selection-of first tree 'a history second)))
      (multiple-value-bind (after after-stop) (tree-unwrap tree first)
        (is (null after-stop))
        (is (not (eq second (item-in-tree after second)))
            "fixture: normalisation rebuilt the later member")
        (is (same-item-p second (item-in-tree after second))))
      (multiple-value-bind (new-tree kept stop)
          (unwrap-selection selection tree 'a history)
        (is-tree '(share-h () a b c d) new-tree)
        (is (null stop))
        (is (same-item-p tree (selected-item kept new-tree 'a history))
            "the kept selection lands on the root")
        (is (orrery.model::selection-applies-p kept new-tree 'a history)))
      (multiple-value-bind (unwrapped stop)
          (orrery.model::unwrap-containers tree (list first second))
        (is (null stop))
        (is-tree '(share-h () a b c d) unwrapped)))))

(test unwrap-selection-rolls-back-when-a-later-target-is-absent
  ;; (share-h () (share-v () a b) (clear () c) d), the run of the share-v and
  ;; the transparent clear; unwrapping the first collapses the clear itself,
  ;; so the second target is gone and the unwrap stops
  (with-rules ((clear :transparent-p t))
    (let* ((tree (stamped `(share-h () (share-v () a b) (,clear () c) d)))
           (history (mru-raise nil 'a))
           (first (second (lineage tree 'a)))
           (second (child-item (second (container-children tree))))
           (selection (selection-of first tree 'a history second)))
      (multiple-value-bind (new-tree kept stop)
          (unwrap-selection selection tree 'a history)
        (is (eq tree new-tree))
        (is (eq selection kept))
        (is (eq :absent stop))))))

;;; The branches of ITEM-AFTER-EDIT a normal tree cannot reach (SL-031
;;; PHASE-05/EX-6): the trees are stamped, never normalised, so the container
;;; holding the unwrapped one is left collapsible and goes with it.

(test unwrapping-a-lone-tabbed-selects-its-window
  ;; (share-h () a (share-v () (tabbed () w))): the share-v is left holding w
  ;; alone and collapses, so the occupant of its place is the window, not the
  ;; root
  (let* ((tree (stamped '(share-h () a (share-v () (tabbed () w)))))
         (history (mru-raise nil 'w))
         (holder-id (container-id (third (lineage tree 'w))))
         (selection (selection-at 'w 1 tree history)))
    (is-true holder-id "fixture: the share-v has an id")
    (multiple-value-bind (new-tree kept stop)
        (unwrap-selection selection tree 'w history)
      (is (null stop))
      (is-tree '(share-h () a w) new-tree)
      (is (null (find-container new-tree holder-id)) "the share-v collapsed")
      (is (orrery.model::selection-applies-p kept new-tree 'w history)
          "the kept selection is not void")
      (is (eq 'w (selected-item kept new-tree 'w history))
          "the window took the collapsed share-v's place"))))

(test unwrapping-a-lone-tabbed-holding-an-overlay-outlines-the-overlay
  ;; (share-h () a (share-v () (tabbed () (overlay () w x)))): the share-v
  ;; collapses, and the occupant of its place is the overlay, with its id
  (let* ((tree (stamped '(share-h () a (share-v () (tabbed () (overlay () w x))))))
         (history (mru-raise nil 'w))
         (overlay (second (lineage tree 'w)))
         (holder-id (container-id (fourth (lineage tree 'w))))
         (selection (selection-at 'w 2 tree history)))
    (is-true holder-id "fixture: the share-v has an id")
    (is-true (container-id overlay) "fixture: the overlay has an id")
    (multiple-value-bind (new-tree kept stop)
        (unwrap-selection selection tree 'w history)
      (is (null stop))
      (is (null (find-container new-tree holder-id)) "the share-v collapsed")
      (is (orrery.model::selection-applies-p kept new-tree 'w history)
          "the kept selection is not void")
      (let ((outlined (outlined-container kept new-tree 'w history)))
        (is (container-p outlined))
        (when (container-p outlined)
          (is (equal (container-id overlay) (container-id outlined))
              "the overlay keeps its id")
          (is (equal '(w x) (tree-windows outlined))))))))

(test unwrap-selection-from-a-window-anchor-selects-the-parents-replacement
  ;; (share-h () z (tabbed () b (share-v () c d) e)), stamped; focus b and
  ;; the run from b over the share-v, whose unwrap rebuilds the tabbed parent
  (let* ((tree (stamped '(share-h () z (tabbed () b (share-v () c d) e))))
         (history (mru-raise nil 'b))
         (parent (second (lineage tree 'b)))
         (container (second (lineage tree 'c)))
         (selection (selection-of 'b tree 'b history container)))
    (is-ids '(1 z (2 b (3 c d) e)) tree)
    (multiple-value-bind (new-tree new-selection stop)
        (unwrap-selection selection tree 'b history)
      (is-tree '(share-h () z (tabbed () b c d e)) new-tree)
      (is (null stop))
      (is (= 1 (selection-level new-selection new-tree 'b history)))
      (is (same-item-p parent
                       (selected-item new-selection new-tree 'b history))))))

;;; A run joining within its master-stack (SL-046)

(test a-run-joining-within-its-master-stack-moves-no-other-window
  (with-master-left
    ;; The tree must carry container ids: RELEASE-RUN finds the master-stack the run
    ;; came from by its id, so without one it never puts back the old :left-max, and
    ;; code that does so wrongly passes.
    (with-run ((tree history selection)
               '(master-stack (:left-max 3) m a b (share-v () e f) c d)
               'a 'b :stamped t)
      (multiple-value-bind (new-tree kept stop)
          (travel-selection selection tree 'a history :bottom #'tree-join)
        (is (null stop) "the join stopped: ~S" stop)
        (is (equal '(((a b e f)) m (c d) 1)
                   (destructuring-bind (left . others) (shown-layout new-tree)
                     (cons (mapcar #'literal-windows left) others)))
            "the columns shown are ~S" (shown-layout new-tree))
        (is (equal '(a b) (selected-items kept new-tree 'a history))
            "the run is not still selected")))))

;;; Several windows settle (SL-046). The trees are stamped: a settling finds the
;;; container a run left by its id, so without ids wrong code passes.

(defun travelled-run (form run side edit &rest inputs)
  "RUN, the windows of siblings of FORM in order, taken towards SIDE by EDIT with
INPUTS, anchored at its first: (values new-tree stop kept unchanged-p), KEPT being the
windows the kept selection covers, and UNCHANGED-P true when the tree and the selection
came back as they were."
  (with-column-rule ('share-v)
    (let ((anchor (first run)))
      (with-run ((tree history selection) form anchor (first (last run)) :stamped t)
        (multiple-value-bind (new-tree kept stop)
            (apply #'travel-selection selection tree anchor history side edit
                   :entry-policy :last inputs)
          (values new-tree
                  stop
                  (selected-items kept new-tree anchor history)
                  (and (eq tree new-tree) (eq selection kept))))))))

(defun check-travelled-run (name form run side edit expected)
  "Check that EDIT takes RUN of FORM towards SIDE to the tree EXPECTED, RUN still
selected (see TRAVELLED-RUN). NAME labels the messages. Answers the new tree.
Under WITH-MASTER-LEFT."
  (with-master-left
    (multiple-value-bind (new-tree stop kept) (travelled-run form run side edit)
      (is (null stop) "~A, ~A: it stopped: ~S" name edit stop)
      (is (equal expected (tree-form new-tree))
          "~A, ~A: expected ~S, got ~S" name edit expected (tree-form new-tree))
      (is (equal run kept) "~A, ~A: ~S is selected, not the run" name edit kept)
      new-tree)))

(defparameter *settled-runs*
  '(("a window"
     (share-h () a b s d) (a b) :right
     (share-h () s a b d)
     (share-h () (share-v () s (share-h () a b)) d))
    ("a sibling of the old rule"
     (share-h () a b (share-h () x y) d) (a b) :right
     (share-h () (share-h () x y) a b d)
     (share-h () (share-h () (share-h () a b) x y) d))
    ("the same in tabs"
     (tabbed () a b (tabbed () x y) d) (a b) :right
     (tabbed () (tabbed () x y) a b d)
     (tabbed () (tabbed () (tabbed () a b) x y) d))
    ("a sibling of the old rule, the old container gone"
     (share-v () q (share-h () a b (share-h () x y))) (a b) :right
     (share-v () q (share-h () (share-h () x y) a b))
     (share-v () q (share-h () (share-h () a b) x y)))
    ("a sibling of another rule"
     (share-h () a b (share-v () x y) d) (a b) :right
     (share-h () (share-v () x y) a b d)
     (share-h () (share-v () x y (share-h () a b)) d))
    ("a column's run next to a window"
     (master-stack (:left-max 3) m a b e c d) (a b) :bottom
     (master-stack (:left-max 3) m e a b c d)
     (master-stack (:left-max 1) m (share-h () e (share-v () a b)) c d))
    ("a column's run into a column"
     (master-stack (:left-max 3) m a b (share-v () e f) c d) (a b) :bottom
     (master-stack (:left-max 3) m (share-v () e f) a b c d)
     (master-stack (:left-max 1) m (share-v () (share-v () a b) e f) c d))
    ("a column's run into a master-stack"
     (master-stack () m a b (master-stack () x y)) (a b) :bottom
     (master-stack () m (master-stack () x y) a b)
     (master-stack () m (master-stack () (share-v () a b) x y)))
    ("a column's run out of its master-stack"
     (share-h () (master-stack (:left-max 2) a b c d e) x) (b c) :left
     (share-h () (share-v () b c) (master-stack (:left-max 2) a d e) x)
     (share-h () (share-v () b c) (master-stack (:left-max 2) a d e) x))
    ("into an ancestor of the old rule"
     (share-h () x (share-v () y (share-h () a b c))) (a b) :left
     (share-h () x (a 1/2) (b 1/2) (share-v () y c))
     (share-h () x (a 1/2) (b 1/2) (share-v () y c)))
    ("into a new root of the old rule"
     (share-h () (share-v () a b c) d) (a b) :top
     (share-v () (a 1/2) (b 1/2) (share-h () c d))
     (share-v () (a 1/2) (b 1/2) (share-h () c d)))
    ("a stack merged into the container above"
     (share-v () q (share-h () a b c)) (a b) :right
     (share-v () q (share-h () c a b))
     (share-v () q (c 1/2) ((share-h () a b) 1/2)))
    ("not merged: the old container is the root"
     (share-h () a b c) (a b) :right
     (share-h () c a b)
     (share-h () (share-v () c (share-h () a b))))
    ("widths and weights, kept"
     (share-h () (b 2 1/3) (c 3 1/4) (s 1 1/5) d) (b c) :right
     (share-h () (s 1 1/5) (b 2 1/3) (c 3 1/4) d)
     (share-h () ((share-v () s (share-h () (b 2 1/3) (c 3 1/4))) 1 1/5) d))
    ("the master and a stack window, their stack merged into the container above"
     (share-v () x (master-stack (:left-max 1 :ratio 2/3) m a b)) (m a) :right
     (share-v () x (master-stack (:ratio 2/3) b m a))
     (share-v () x (b 1/2)
              ((master-stack (:left-max :all :ratio 2/3) m a) 1/2))))
  "What a run's move and its join give: (NAME FORM RUN SIDE MOVED JOINED).")

(test a-run-settles-by-where-it-lands
  (with-master-left
    (loop for (name form run side moved joined) in *settled-runs*
          do (check-travelled-run name form run side 'tree-move moved)
             (check-travelled-run name form run side 'tree-join joined))))

(defparameter *kept-master-stack-cases*
  '(("the only stack window taken stays left"
     (share-h () (master-stack (:left-max 1 :ratio 2/3) m a b) c d) (m a)
     (share-v () (share-h () b c d) (master-stack (:left-max :all :ratio 2/3) m a))
     ((a) m ()))
    ("from all on the left"
     (share-h () (master-stack (:left-max :all :ratio 2/3) m a b) c d) (m a)
     (share-v () (share-h () b c d) (master-stack (:left-max :all :ratio 2/3) m a))
     ((a) m ()))
    ("from both columns"
     (share-h () (master-stack (:left-max 1 :ratio 2/3) m a b c) d) (m a b)
     (share-v () (share-h () c d) (master-stack (:left-max 1 :ratio 2/3) m a b))
     ((a) m (b)))
    ("from the right"
     (share-h () (master-stack (:left-max 0 :ratio 2/3) m a b) d) (m a)
     (share-v () (share-h () b d) (master-stack (:left-max 0 :ratio 2/3) m a))
     (() m (a))))
  "What a run with the master gives, taken down by a move or a join, and the columns
its master-stack then shows: (NAME FORM RUN EXPECTED SHOWN).")

(test a-kept-master-stack-keeps-its-params-and-sides
  (loop for (name form run expected shown) in *kept-master-stack-cases*
        do (dolist (edit '(tree-move tree-join))
             (let ((new-tree (check-travelled-run name form run :bottom edit expected)))
               (is (equal shown (butlast (shown-layout (second (lineage new-tree 'm)))))
                   "~A, ~A: the columns shown" name edit)))))

(defparameter *run-strip-join-cases*
  '(("a run joins a window neighbour"
     (run-h () a b s d) (a b) :right
     (run-h () (share-v () s (a 1/2) (b 1/2)) d))
    ("a run joins a column neighbour"
     (run-h () a b (share-v () s u) d) (a b) :right
     (run-h () (share-v () s u (a 1/2) (b 1/2)) d))
    ("a run joins with its widths kept"
     (run-h () (a 1 1/5) (b 2 1/3) (s 1 1/4) d) (a b) :right
     (run-h () ((share-v () s (a 1/3 1/5) (b 2/3 1/3)) 1 1/4) d))
    ("a run joins leftwards"
     (run-h () (share-v () s u) a b d) (a b) :left
     (run-h () (share-v () s u (a 1/2) (b 1/2)) d)))
  "A strip's run joining: (NAME FORM RUN SIDE JOINED).")

(test a-run-from-a-strip-joins-as-separate-windows
  (loop for (name form run side joined) in *run-strip-join-cases*
        do (check-travelled-run name form run side 'tree-join joined)))

(defparameter *run-stop-cases*
  '(((share-h () c a b) :right () (:inadmissible :along-axis share-h))
    ((run-h () a b c) :top () (:inadmissible :root-only run-h))
    ((share-h () c a b) :top (:wrap nil) (:edge)))
  "Why the run of a and b goes nowhere: (FORM SIDE INPUTS STOP).")

(test a-run-that-cannot-go-stays-and-says-why
  (loop for (form side inputs expected) in *run-stop-cases*
        do (dolist (edit '(tree-move tree-join))
             (multiple-value-bind (new-tree stop kept unchanged-p)
                 (apply #'travelled-run form '(a b) side edit inputs)
               (is (equal expected stop) "~A ~S ~S: ~S" edit form side stop)
               (is-true unchanged-p "~A ~S ~S: ~S, with ~S selected"
                        edit form side (tree-form new-tree) kept)))))
