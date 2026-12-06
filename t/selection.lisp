;;;; Seat selection: the pure resolver, raise and lower, edit-through-selection
;;;; and the outline's input (L1). See SL-008 design § Representation and
;;;; resolver. Selections are observed through the five functions only; a
;;;; selection's level is the number of lineage items below what it stands for.

(in-package #:orrery/tests)

(def-suite* selection :in :unit)

;;; Fixtures

(defmacro with-deep-tree ((tree) &body body)
  "Bind TREE to (outer () x (middle () (inner () w y) z)) over fresh opaque
rules, and OUTER, MIDDLE, INNER to those rules. W's lineage is
\(w inner middle outer): levels 0 and 1 reach INNER, 2 MIDDLE, 3 the root."
  `(with-rules ((outer) (middle) (inner))
     (let ((,tree (tree-of `(,outer () x (,middle () (,inner () w y) z)))))
       ,@body)))

(defun selection-at (window levels tree history)
  "A selection of WINDOW, LEVELS above it, made in TREE under HISTORY."
  (orrery.model::make-seat-selection window levels tree history))

(defun level-of (selection tree focus history)
  "The level SELECTION resolves to for FOCUS in TREE, read off the lineage."
  (- (length (lineage tree focus))
     (length (selected-lineage selection tree focus history))))

(defun marked (container)
  "CONTAINER with params (:marker t): the edit that shows what it reached."
  (container (container-rule container)
             :params '(:marker t)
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
      (is (null (selected-lineage nil tree 'absent history)))
      (is (null (selected-lineage (selection-at 'absent 1 tree history)
                                  tree 'absent history))))))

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
    (let* ((tree (tree-of `(,outer () x (,middle () (,tabbed () w)))))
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
      (is (= 1 (level-of (raise-selection nil tree 'w history)
                         tree 'w history)))
      (is (equal (rest (lineage tree 'w))
                 (selected-lineage (raise-selection nil tree 'w history)
                                   tree 'w history))))))

(test raise-goes-one-level-up-from-the-selected-level
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (dotimes (level 3)
        (is (= (1+ level)
               (level-of (raise-selection (selection-at 'w level tree history)
                                          tree 'w history)
                         tree 'w history)))))))

(test raise-stops-at-the-root
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w))
          (selection nil))
      (dotimes (count 10)
        (setf selection (raise-selection selection tree 'w history)))
      (is (equal (list tree) (selected-lineage selection tree 'w history)))
      (is (= 3 (level-of selection tree 'w history))))))

(test lower-goes-one-level-down-and-floors-at-the-window
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (is (= 1 (level-of (lower-selection (selection-at 'w 2 tree history)
                                          tree 'w history)
                         tree 'w history)))
      (is (= 0 (level-of (lower-selection (selection-at 'w 1 tree history)
                                          tree 'w history)
                         tree 'w history)))
      (is (equal (lineage tree 'w)
                 (selected-lineage (lower-selection (selection-at 'w 0 tree history)
                                                    tree 'w history)
                                   tree 'w history)))
      (is (equal (lineage tree 'w)
                 (selected-lineage (lower-selection nil tree 'w history)
                                   tree 'w history))))))

(test raise-and-lower-name-the-focus-when-the-selection-did-not-apply
  (with-deep-tree (tree)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (for-y (selection-at 'y 3 tree history)))
      ;; void for w, so raise starts at level 0 and lower stays there
      (is (= 1 (level-of (raise-selection for-y tree 'w history) tree 'w history)))
      (is (= 0 (level-of (lower-selection for-y tree 'w history) tree 'w history)))
      ;; the result names w: it is void again for y
      (is (= 0 (level-of (raise-selection for-y tree 'w history) tree 'y history))))))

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
      (dolist (selection (list raised lowered))
        (is (plusp (level-of selection tree 'w history)))
        ;; applies to the tree and history it was made under ...
        (is (equal (nthcdr (level-of selection tree 'w history) (lineage tree 'w))
                   (selected-lineage selection tree 'w history)))
        ;; ... and not to an edited tree or a later history
        (is (= 0 (level-of selection edited-tree 'w history)))
        (is (= 0 (level-of selection tree 'w later-history)))))))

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
  (with-deep-tree (tree)
    (let ((history (mru-raise nil 'w)))
      (dolist (level '(0 1 2 3))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w level tree history)
                                    tree 'w history #'marked)
          (is (not (eq tree new-tree)))
          (is (= level (level-of new-selection new-tree 'w history)))
          (is (equal (nthcdr level (lineage new-tree 'w))
                     (selected-lineage new-selection new-tree 'w history)))))
      ;; it stores the new tree and the same history, and names the same window
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection (selection-at 'w 2 tree history)
                                  tree 'w history #'marked)
        (is (= 0 (level-of new-selection tree 'w history)))
        (is (= 0 (level-of new-selection new-tree 'w (mru-raise history 'w))))
        (is (= 0 (level-of new-selection new-tree 'y history)))))))

(test acting-from-a-nil-or-void-selection-gives-a-level-zero-selection-naming-the-focus
  (with-deep-tree (tree)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (void (selection-at 'y 2 tree history)))
      (dolist (selection (list nil void))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection selection tree 'w history #'marked)
          (is-tree `(,outer () x (,middle () (,inner (:marker t) w y) z)) new-tree)
          (is (not (null new-selection)))
          (is (= 0 (level-of new-selection new-tree 'w history)))
          ;; the new selection can be raised in the new tree: it applies there
          (is (= 1 (level-of (raise-selection new-selection new-tree 'w history)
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
      (let* ((tree (tree-of `(,outer () x (,tabbed () w))))
             (history (mru-raise nil 'w)))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w 1 tree history)
                                    tree 'w history (with-rule-of clear))
          (is-tree `(,outer () x w) new-tree)
          (is (= 0 (level-of new-selection new-tree 'w history)))
          (is (eq 'w (first (selected-lineage new-selection new-tree 'w history)))))))))

(test collapse-above-the-window-lowers-the-selection-by-one-level
  ;; (outer () x (tabbed () (inner () w y))), level 2 is tabbed; transparent, it
  ;; collapses into inner, which replaces it
  (with-rules ((outer) (tabbed) (inner) (clear))
    (with-rule-traits ((clear :transparent-p t))
      (let* ((tree (tree-of `(,outer () x (,tabbed () (,inner () w y)))))
             (history (mru-raise nil 'w))
             (inner-container (second (lineage tree 'w))))
        (multiple-value-bind (new-tree new-selection)
            (edit-through-selection (selection-at 'w 2 tree history)
                                    tree 'w history (with-rule-of clear))
          (is-tree `(,outer () x (,inner () w y)) new-tree)
          (is (= 1 (level-of new-selection new-tree 'w history)))
          (is (eq (container-rule inner-container)
                  (container-rule
                   (first (selected-lineage new-selection new-tree 'w history))))))))))

(test an-edit-without-collapse-keeps-the-level
  (with-rules ((outer) (inner) (other))
    (let* ((tree (tree-of `(,outer () x (,inner () w y))))
           (history (mru-raise nil 'w)))
      (multiple-value-bind (new-tree new-selection)
          (edit-through-selection (selection-at 'w 1 tree history)
                                  tree 'w history (with-rule-of other))
        (is-tree `(,outer () x (,other () w y)) new-tree)
        (is (= 1 (level-of new-selection new-tree 'w history)))
        (is (eq other (container-rule
                       (first (selected-lineage new-selection new-tree 'w
                                                history)))))))))

;;; Keeping a selection across the tree the edit stored

(defun marked-keeping-id (tree window)
  "TREE with the container holding WINDOW marked, keeping its id: what stamping
hands back when it copies the path to a container the edit made."
  (let* ((holder (rest (lineage tree window)))
         (container (first holder)))
    (replant holder (container (container-rule container)
                               :id (container-id container)
                               :params '(:marker t)
                               :children (container-children container)))))

(test a-selection-stored-against-a-copied-tree-still-applies
  (with-deep-tree (tree)
    (let* ((counter (let ((n 0)) (lambda () (incf n))))
           (stamped (stamp-ids tree counter))
           (selection (selection-at 'w 2 stamped '()))
           (copy (marked-keeping-id stamped 'w))
           (stored (selection-in-tree selection copy)))
      (is (not (eq stamped copy)) "fixture: the copy is the tree itself")
      (is (= 2 (level-of stored copy 'w '())) "the copy moved the selection")
      (is (eq (nth 2 (lineage copy 'w)) (outlined-container stored copy 'w '()))
          "the copy lost the selection"))))

(test a-selection-stored-against-a-new-tree-keeps-its-window-and-history
  (with-deep-tree (tree)
    (let* ((history (mru-raise (mru-raise nil 'y) 'w))
           (other (mru-raise nil 'w))
           (copy (marked-keeping-id tree 'w))
           (stored (selection-in-tree (selection-at 'w 2 tree history) copy)))
      (is (eq (nth 2 (lineage copy 'w)) (outlined-container stored copy 'w history))
          "the stored selection does not apply under its own history")
      (is (null (outlined-container stored copy 'w other))
          "the stored selection applies under another history"))))

(test a-nil-selection-has-no-tree
  (with-deep-tree (tree)
    (is (null (selection-in-tree nil tree)))))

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
