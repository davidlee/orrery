;;;; The tree: structs, queries, edits and normalise. See design § The
;;;; tree and its edits.
;;;;
;;;; Trees are written with the tree literal (t/tree-literal.lisp). Rules that
;;;; must be transparent get fresh uninterned symbols from WITH-RULES, so no
;;;; test leaks traits into another and PHASE-01 needs no built-in rules.

(in-package #:orrery/tests)

(def-suite* tree :in :unit)

;;; the tree literal

(test tree-form-inverts-tree-of
  (let ((form '(master-stack (:ratio 3/5) a (b 2) ((share-v () c d) 1/2))))
    (is (equal form (tree-form (tree-of form))))
    ;; and the literal builds what it says
    (let ((tree (tree-of form)))
      (is (eq 'master-stack (container-rule tree)))
      (is (equal '(:ratio 3/5) (container-params tree)))
      (is (equal '(1 2 1/2) (mapcar #'child-weight (container-children tree))))
      (is (container-p (child-item (third (container-children tree))))))))

;;; structs

(test container-defaults-to-no-params-and-no-children
  (let ((c (container 'outer)))
    (is (container-p c))
    (is (eq 'outer (container-rule c)))
    (is (null (container-params c)))
    (is (null (container-children c)))))

(test container-holds-its-params-and-children
  (let* ((kids (list (child 'a) (child 'b 2)))
         (c (container 'outer :params '(:ratio 1/2) :children kids)))
    (is (equal '(:ratio 1/2) (container-params c)))
    (is (equal kids (container-children c)))))

(test child-weight-defaults-to-one
  (let ((c (child 'a)))
    (is (child-p c))
    (is (eq 'a (child-item c)))
    (is (eql 1 (child-weight c))))
  (is (eql 3 (child-weight (child 'a 3)))))

(test a-leaf-is-any-item-that-is-not-a-container
  (is-false (container-p 'a))
  (is-false (container-p "window"))
  (is-false (container-p (child 'a)))
  (is-true (container-p (container 'outer))))

(test container-constructor-copies-its-lists
  (let* ((children (list (child 'a) (child 'b)))
         (params (list :ratio 1/2))
         (tree (container 'outer :params params :children children)))
    ;; changing the caller's lists never changes the tree
    (setf (first children) (child 'z)
          (second params) 3/4)
    (is-tree '(outer (:ratio 1/2) a b) tree)))

(test a-rule-must-be-a-symbol
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (dolist (rule (list #'identity "outer"))
      (signals type-error (container rule))
      (dolist (window '(:root a b absent))
        (signals type-error (tree-set-rule tree window rule))))))

;;; queries

(test tree-windows-lists-depth-first-in-order
  (is (equal '(a b c d e)
             (tree-windows (tree-of '(outer () a (inner () b (deep () c)) d e)))))
  (is (null (tree-windows (tree-of '(outer ()))))))

(test tree-container-of-finds-the-holding-container
  (let* ((tree (tree-of '(outer () a (inner () b c) d)))
         (inner (child-item (second (container-children tree))))
         (deep-tree (tree-of '(outer () a (inner () b (deep () c))))))
    (is (eq inner (tree-container-of tree 'b)))
    (is (eq inner (tree-container-of tree 'c)))
    (is (eq tree (tree-container-of tree 'a)))
    (is (eq 'deep (container-rule (tree-container-of deep-tree 'c))))))

;;; targets (DEC-020): :root, a window in the tree, an absent window, nil

(defun nested-item (container &rest indexes)
  "The item reached from CONTAINER by taking the INDEXES-th child at each step."
  (let ((item container))
    (dolist (index indexes item)
      (setf item (child-item (nth index (container-children item)))))))

(test tree-container-of-resolves-a-target
  (let* ((tree (named-tree :column-in-row))
         (column (nested-item tree 1)))
    (is (eq tree (tree-container-of tree :root)))
    (is (eq tree (tree-container-of tree 'a)))
    (is (eq column (tree-container-of tree 'b)))
    (is (eq column (tree-container-of tree 'c)))
    (is (null (tree-container-of tree 'absent)))))

(test tree-container-of-signals-a-type-error-for-nil
  (let ((tree (named-tree :flat-row))
        (target nil))
    (signals type-error (tree-container-of tree target))))

(test tree-set-rule-and-set-param-resolve-a-target
  (let ((tree (named-tree :column-in-row)))
    (is-tree '(overlay () a ((share-v () (b 2) c) 3) d)
             (tree-set-rule tree :root 'overlay))
    (is-tree '(share-h () a ((overlay () (b 2) c) 3) d)
             (tree-set-rule tree 'c 'overlay))
    (is-tree '(share-h (:k 1) a ((share-v () (b 2) c) 3) d)
             (tree-set-param tree :root :k 1))
    (is-tree '(share-h () a ((share-v (:k 1) (b 2) c) 3) d)
             (tree-set-param tree 'b :k 1))
    (is (eq tree (tree-set-rule tree 'absent 'overlay)))
    (is (eq tree (tree-set-param tree 'absent :k 1)))))

(test tree-set-rule-and-set-param-do-not-normalise-for-an-absent-window
  (let ((tree (tree-of '(outer () (inner ()) a))))
    (is (eq tree (tree-set-rule tree 'absent 'overlay)))
    (is (eq tree (tree-set-param tree 'absent :k 1)))))

(test tree-set-rule-and-set-param-signal-a-type-error-for-nil
  (let ((tree (named-tree :flat-row))
        (target nil))
    (signals type-error (tree-set-rule tree target 'overlay))
    (signals type-error (tree-set-param tree target :k 1))))

(defparameter *window-level-edits*
  (list (lambda (tree window) (tree-swap tree window :next))
        (lambda (tree window) (tree-swap tree window :previous))
        #'tree-promote
        (lambda (tree window) (tree-set-weight tree window 3))
        (lambda (tree window) (tree-move-edge tree window :right 1/10)))
  "Each edit that names a window, as a function of a tree and that window.")

(test window-level-edits-signal-a-type-error-for-nil-and-for-root
  (let ((tree (named-tree :column-in-row)))
    (dolist (edit *window-level-edits*)
      (dolist (target (list nil :root))
        (signals type-error (funcall edit tree target))))))

(test window-level-edits-return-their-input-for-an-absent-window
  (let ((tree (named-tree :column-in-row)))
    (dolist (edit *window-level-edits*)
      (is (eq tree (funcall edit tree 'absent))))))

(test tree-insert-signals-a-type-error-for-nil-and-for-root-as-the-window
  (let ((tree (named-tree :flat-row)))
    (dolist (window (list nil :root))
      (signals type-error (tree-insert tree window :last)))))

;;; lineage and replant

(test lineage-of-a-top-level-window-is-the-window-and-the-root
  (let ((tree (named-tree :column-in-row)))
    (is (equal (list 'a tree) (lineage tree 'a)))
    (is (equal (list 'd tree) (lineage tree 'd)))))

(test lineage-of-a-nested-window-runs-innermost-first
  (let* ((tree (named-tree :column-in-row))
         (column (nested-item tree 1))
         (deep (named-tree :three-deep)))
    (is (equal (list 'c column tree) (lineage tree 'c)))
    (is (equal (list 'd (nested-item deep 1 1) (nested-item deep 1) deep)
               (lineage deep 'd)))))

(test lineage-of-an-absent-window-or-of-root-is-nil
  (let ((tree (named-tree :column-in-row)))
    (is (null (lineage tree 'absent)))
    (is (null (lineage tree :root)))))

(test any-tail-of-a-lineage-starts-at-a-container-and-ends-at-the-root
  (let* ((tree (named-tree :column-in-row))
         (column (nested-item tree 1))
         (tail (rest (lineage tree 'c))))
    (is (equal (list column tree) tail))
    (is (equal tail (lineage tree column)))))

(test replant-rebuilds-the-lineage-keeping-rules-params-and-weights
  (let* ((tree (tree-of '(share-h (:k 1) a ((share-v (:j 2) (b 2) c) 3) d)))
         (result (replant (lineage tree 'c) 'x)))
    (is-tree '(share-h (:k 1) a ((share-v (:j 2) (b 2) x) 3) d) result)
    (is-tree '(share-h (:k 1) a ((share-v (:j 2) (b 2) c) 3) d) tree)))

(test replant-from-a-tail-replaces-a-container-and-keeps-its-weight
  (let* ((tree (named-tree :column-in-row))
         (column (nested-item tree 1))
         (new (container 'overlay :children (container-children column))))
    (is-tree '(share-h () a ((overlay () (b 2) c) 3) d)
             (replant (rest (lineage tree 'c)) new))))

(test replant-shares-every-subtree-off-the-lineage
  (let* ((tree (named-tree :centred))
         (result (replant (lineage tree 'r2) 'x)))
    (is-tree '(share-h () (share-v () l1 l2) m (share-v () r1 x r3)) result)
    (dolist (index '(0 1))
      (is (eq (nth index (container-children tree))
              (nth index (container-children result)))))
    (is (not (eq (nested-item tree 2) (nested-item result 2))))))

(test replant-with-the-item-it-replaces-returns-the-input
  (let ((tree (named-tree :column-in-row)))
    (dolist (window '(a c d))
      (let ((lineage (lineage tree window)))
        (is (eq tree (replant lineage (first lineage))))))
    (let ((tail (rest (lineage tree 'c))))
      (is (eq tree (replant tail (first tail)))))))

;;; place-child and move-child: container positions name child structs

(defun children-of-weights (&rest items-and-weights)
  "A children list: one child per (ITEM WEIGHT) pair of ITEMS-AND-WEIGHTS."
  (loop for (item weight) on items-and-weights by #'cddr
        collect (child item weight)))

(test place-child-puts-a-new-child-at-each-position
  (let* ((children (children-of-weights 'a 2 'b 3 'c 4))
         (new (child 'x))
         (a (first children)) (b (second children)) (c (third children)))
    (is (equal (list new a b c) (place-child children new :first)))
    (is (equal (list a b c new) (place-child children new :last)))
    (is (equal (list new a b c) (place-child children new (list :before a))))
    (is (equal (list a new b c) (place-child children new (list :before b))))
    (is (equal (list a new b c) (place-child children new (list :after a))))
    (is (equal (list a b c new) (place-child children new (list :after c))))))

(test place-child-keeps-the-new-childs-weight
  (let* ((children (children-of-weights 'a 2 'b 3))
         (new (child 'x 5))
         (result (place-child children new (list :after (first children)))))
    (is (eq new (second result)))
    (is (eql 5 (child-weight (second result))))))

(test move-child-moves-a-member-to-each-position
  (let* ((children (children-of-weights 'a 1 'b 2 'c 3 'd 4))
         (a (first children)) (b (second children)) (c (third children))
         (d (fourth children)))
    (is (equal (list c a b d) (move-child children c :first)))
    (is (equal (list b c d a) (move-child children a :last)))
    (is (equal (list a c b d) (move-child children b (list :after c))))
    (is (equal (list b a c d) (move-child children a (list :after b))))
    (is (equal (list a d b c) (move-child children d (list :before b))))
    (is (equal (list a b d c) (move-child children d (list :before c))))))

(test move-child-swaps-two-members
  (let* ((children (children-of-weights 'a 1 'b 2 'c 3 'd 4))
         (a (first children)) (b (second children)) (c (third children))
         (d (fourth children)))
    (is (equal (list b a c d) (move-child children a (list :swap b))))
    (is (equal (list c b a d) (move-child children a (list :swap c))))
    (is (equal (list a b d c) (move-child children d (list :swap c))))))

(test move-child-keeps-the-moved-childs-weight
  (let* ((children (children-of-weights 'a 1 'b 2 'c 3))
         (b (second children)))
    (dolist (position (list :first :last (list :before (first children))
                            (list :after (third children))
                            (list :swap (third children))))
      (let ((moved (find b (move-child children b position))))
        (is (eq b moved) "~S did not keep the child struct" position)
        (is (eql 2 (child-weight moved)))))))

;;; tree-insert at (:before w)

(test tree-insert-before-goes-into-the-container-holding-the-window
  (let ((tree (tree-of '(outer () a (inner () b c) d))))
    (is-tree '(outer () a (inner () x b c) d) (tree-insert tree 'x '(:before b)))
    (is-tree '(outer () x a (inner () b c) d) (tree-insert tree 'x '(:before a)))
    (is-tree '(outer () a (inner () b x c) d) (tree-insert tree 'x '(:before c)))))

(test tree-insert-before-in-a-nested-container-keeps-the-other-weights
  (let ((result (tree-insert (named-tree :column-in-row) 'x '(:before c))))
    (is-tree '(share-h () a ((share-v () (b 2) x c) 3) d) result)
    (is (eql 1 (child-weight (second (container-children
                                      (nested-item result 1))))))))

(test tree-insert-before-or-after-an-absent-window-goes-last-with-weight-one
  (dolist (position '((:before absent) (:after absent)))
    (let ((result (tree-insert (named-tree :column-in-row) 'x position)))
      (is-tree '(share-h () a ((share-v () (b 2) c) 3) d x) result)
      (is (eql 1 (child-weight (car (last (container-children result)))))))))

;;; tree-swap and tree-promote reorder within the window's own container

(test tree-swap-reorders-a-window-nested-in-a-column-in-a-row
  (let ((tree (named-tree :column-in-row)))
    ;; the weights travel with the children; column and row keep theirs
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-swap tree 'b :next))
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-swap tree 'c :previous))
    (is (eq tree (tree-swap tree 'c :next)))
    (is (eq tree (tree-swap tree 'b :previous)))))

(test tree-swap-reorders-a-window-nested-three-deep
  (let ((tree (named-tree :three-deep)))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-swap tree 'c :next))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-swap tree 'd :previous))
    (is-tree '(share-h () a (share-v () (share-h () c d) b)) (tree-swap tree 'b :next))
    (is (eq tree (tree-swap tree 'd :next)))))

;;; tree-swap-items exchanges two items' places, each place keeping its weight

(defun swapped-form (form a b)
  "The literal for the tree FORM reads as after TREE-SWAP-ITEMS of A and B."
  (tree-form (tree-swap-items (tree-of form) a b)))

(defun nth-item (container index)
  "The item of CONTAINER's INDEXth child."
  (child-item (nth index (container-children container))))

(test tree-swap-items-across-containers-keeps-each-places-weight
  (is (equal '(share-h () (c 2) (share-v () b a))
             (swapped-form '(share-h () (a 2) (share-v () b c)) 'a 'c))))

(test tree-swap-items-between-siblings-keeps-each-places-weight
  (is (equal '(share-h () (b 2) a)
             (swapped-form '(share-h () (a 2) b) 'a 'b)))
  (is (equal '(share-h () (b 2) a)
             (swapped-form '(share-h () (a 2) b) 'b 'a))))

(test tree-swap-items-leaves-the-other-children-of-both-containers-alone
  (is (equal '(share-h () (a 2) ((share-v () (b 2) d) 3) (share-v () c (e 4)))
             (swapped-form '(share-h () (a 2) ((share-v () (b 2) c) 3)
                             (share-v () d (e 4)))
                           'c 'd))))

(test tree-swap-items-shares-every-subtree-off-the-two-lineages
  ;; design: only the containers on the two lineages are rebuilt
  (let* ((tree (tree-of '(share-h () (a 2) ((share-v () b c) 3)
                                   (share-v () d e))))
         (sibling (nested-item tree 2))
         (result (tree-swap-items tree 'b 'c)))
    (is-tree '(share-h () (a 2) ((share-v () c b) 3) (share-v () d e)) result)
    (is (not (eq tree result)) "the root was not rebuilt")
    (is (eq sibling (nested-item result 2))
        "a container off both lineages was rebuilt")))

(test tree-swap-items-swaps-a-container-like-a-window
  (let ((tree (tree-of '(share-h () (a 2) ((share-v () b c) 3) (overlay () d e)))))
    (is-tree '(share-h () (a 2) ((overlay () d e) 3) (share-v () b c))
             (tree-swap-items tree (nth-item tree 1) (nth-item tree 2)))
    (is-tree '(share-h () ((share-v () b c) 2) (a 3) (overlay () d e))
             (tree-swap-items tree 'a (nth-item tree 1)))))

(test tree-swap-items-twice-restores-the-tree-by-value
  (let* ((tree (tree-of '(share-h () (a 2) ((share-v () b c) 3) (share-v () d e))))
         (once (tree-swap-items tree 'a 'e)))
    (is (not (tree-equal-p tree once)))
    (is (tree-equal-p tree (tree-swap-items once 'a 'e)))))

(test tree-swap-items-with-identical-absent-or-root-items-gives-the-same-tree
  (let ((tree (tree-of '(share-h () (a 2) (share-v () b c)))))
    (is (eq tree (tree-swap-items tree 'a 'a)) "identical")
    (is (eq tree (tree-swap-items tree 'a 'z)) "the second absent")
    (is (eq tree (tree-swap-items tree 'z 'a)) "the first absent")
    (is (eq tree (tree-swap-items tree 'y 'z)) "both absent")
    (is (eq tree (tree-swap-items tree 'a :root)) ":root")
    (is (eq tree (tree-swap-items tree :root 'a)) ":root first")))

(test tree-swap-items-with-the-tree-itself-gives-the-same-tree
  (let ((tree (tree-of '(share-h () (a 2) (share-v () b c)))))
    (is (eq tree (tree-swap-items tree tree 'a)))
    (is (eq tree (tree-swap-items tree 'a tree)))
    (is (eq tree (tree-swap-items tree tree (nth-item tree 1))))))

(test tree-swap-items-of-an-item-with-its-own-ancestor-gives-the-same-tree
  (let* ((tree (tree-of '(share-h () a (share-v () b (overlay () c d)))))
         (column (nth-item tree 1))
         (inner (nth-item column 1)))
    (is (eq tree (tree-swap-items tree column 'c)) "a container and its grandchild")
    (is (eq tree (tree-swap-items tree 'c column)) "the grandchild first")
    (is (eq tree (tree-swap-items tree column 'b)) "a container and its child")
    (is (eq tree (tree-swap-items tree column inner)) "a container and its sub-container")
    (is (eq tree (tree-swap-items tree inner column)) "the sub-container first")))

(test tree-promote-reorders-a-window-nested-in-a-column-in-a-row
  (let ((tree (named-tree :column-in-row)))
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-promote tree 'c))
    ;; the first child toggles with the second
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-promote tree 'b))))

(test tree-promote-moves-a-window-to-the-front-of-a-container-of-three
  (is-tree '(share-h () (share-v () l1 l2) m (share-v () r3 r1 r2))
           (tree-promote (named-tree :centred) 'r3)))

(test tree-promote-reorders-a-window-nested-three-deep
  (let ((tree (named-tree :three-deep)))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-promote tree 'd))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-promote tree 'c))
    (is-tree '(share-h () a (share-v () (share-h () c d) b)) (tree-promote tree 'b))))

;;; policy-position

(test policy-position-maps-each-policy
  (dolist (focused '(nil w))
    (is (eq :first (policy-position :first focused)))
    (is (eq :last (policy-position :last focused))))
  (is (equal '(:after w) (policy-position :after-focused 'w)))
  (is (eq :last (policy-position :after-focused nil))
      "with nothing focused, :after-focused falls back to :last"))

;;; tree-insert

(test tree-insert-first-and-last-go-into-the-root
  (let ((tree (tree-of '(outer () (a 2) (inner () b)))))
    (is-tree '(outer () x (a 2) (inner () b)) (tree-insert tree 'x :first))
    (is-tree '(outer () (a 2) (inner () b) x) (tree-insert tree 'x :last))))

(test tree-insert-into-an-empty-root
  (is-tree '(outer () x) (tree-insert (tree-of '(outer ())) 'x :last))
  (is-tree '(outer () x) (tree-insert (tree-of '(outer ())) 'x :first)))

(test tree-insert-after-goes-into-the-container-holding-the-window
  (let ((tree (tree-of '(outer () a (inner () b c) d))))
    (is-tree '(outer () a (inner () b x c) d) (tree-insert tree 'x '(:after b)))
    (is-tree '(outer () a x (inner () b c) d) (tree-insert tree 'x '(:after a)))
    (is-tree '(outer () a (inner () b c x) d) (tree-insert tree 'x '(:after c)))))

(test tree-insert-after-an-absent-window-goes-last
  (is-tree '(outer () a (inner () b) x)
           (tree-insert (tree-of '(outer () a (inner () b))) 'x '(:after absent))))

(test tree-insert-of-a-window-already-present-is-unchanged
  (let ((tree (tree-of '(outer () a (inner () b c)))))
    (dolist (position (list :first :last '(:after a)))
      (is-tree '(outer () a (inner () b c)) (tree-insert tree 'b position)))))

(test tree-insert-gives-the-new-window-weight-one
  (let ((result (tree-insert (tree-of '(outer () (a 2) (b 3))) 'x '(:after a))))
    (is-tree '(outer () (a 2) x (b 3)) result)
    (is (eql 1 (child-weight (second (container-children result)))))))

;;; tree-remove-windows

(test tree-remove-windows-removes-a-batch
  (with-rules ((op) (tr :transparent-p t))
    ;; windows in different containers and an absent one, in one call
    (is-tree `(,op () a (,op () d))
             (tree-remove-windows
              (tree-of `(,op () a b (,tr () c e) (,op () d f)))
              '(b c absent e f)))
    (let ((tree (tree-of `(,op () a (,tr () b c)))))
      (is (eq tree (tree-remove-windows tree '())))
      (is (eq tree (tree-remove-windows tree '(absent)))))))

(test tree-remove-windows-drops-the-window-and-leaves-other-weights
  (is-tree '(outer () (a 2) (c 5))
           (tree-remove-windows (tree-of '(outer () (a 2) (b 3) (c 5))) '(b)))
  (is-tree '(outer () a (inner () (b 3)))
           (tree-remove-windows (tree-of '(outer () a (inner () (b 3) (c 2))))
                                '(c))))

(test tree-remove-windows-prunes-a-container-left-empty
  (with-rules ((op) (tr :transparent-p t))
    (is-tree `(,op () a c)
             (tree-remove-windows (tree-of `(,op () a (,tr () b) c)) '(b)))
    (is-tree `(,op () a c)
             (tree-remove-windows (tree-of `(,op () a (,op () b) c)) '(b)))))

(test tree-remove-windows-collapses-a-transparent-container-left-with-one-child
  (with-rules ((op) (tr :transparent-p t))
    ;; the survivor takes the container's place and weight
    (is-tree `(,op () a (b 3))
             (tree-remove-windows (tree-of `(,op () a ((,tr () b c) 3)))
                                  '(c)))))

(test tree-remove-windows-keeps-an-opaque-container-left-with-one-child
  (with-rules ((op))
    (is-tree `(,op () a (,op () b))
             (tree-remove-windows (tree-of `(,op () a (,op () b c))) '(c)))))

;;; tree-swap

(test tree-swap-exchanges-with-the-neighbour
  (let ((tree (tree-of '(outer () a b c))))
    (is-tree '(outer () a c b) (tree-swap tree 'b :next))
    (is-tree '(outer () b a c) (tree-swap tree 'b :previous))))

(test tree-swap-weights-travel-with-the-children
  (is-tree '(outer () b (a 2) (c 3))
           (tree-swap (tree-of '(outer () (a 2) b (c 3))) 'a :next))
  (is-tree '(outer () (a 2) (c 3) b)
           (tree-swap (tree-of '(outer () (a 2) b (c 3))) 'c :previous)))

(test tree-swap-does-not-wrap
  (let ((tree (tree-of '(outer () a b c))))
    (is-tree '(outer () a b c) (tree-swap tree 'c :next))
    (is-tree '(outer () a b c) (tree-swap tree 'a :previous))))

(test tree-swap-acts-within-the-nested-container-holding-the-window
  (let ((tree (tree-of '(outer () x (inner () a b c)))))
    (is-tree '(outer () x (inner () a c b)) (tree-swap tree 'b :next))
    ;; a window at the end of its nested container does not escape it
    (is-tree '(outer () x (inner () a b c)) (tree-swap tree 'c :next))))

(test tree-swap-moves-a-container-sibling-whole
  (is-tree '(outer () (inner () b c) a)
           (tree-swap (tree-of '(outer () a (inner () b c))) 'a :next)))

(test a-boundary-swap-returns-its-input
  (dolist (form '((outer () a b c) (outer () x (inner () a b c))))
    (let ((tree (tree-of form)))
      (is (eq tree (tree-swap tree 'c :next)))
      (is (eq tree (tree-swap tree 'a :previous))))))

;;; tree-promote

(test tree-promote-moves-the-window-to-first-place
  (let ((tree (tree-of '(outer () a b c))))
    (is-tree '(outer () c a b) (tree-promote tree 'c))
    (is-tree '(outer () b a c) (tree-promote tree 'b))))

(test tree-promote-keeps-the-weight-with-the-window
  (is-tree '(outer () (b 2) a (c 3))
           (tree-promote (tree-of '(outer () a (b 2) (c 3))) 'b)))

(test tree-promote-of-the-first-child-swaps-it-with-the-second
  (is-tree '(outer () b a c) (tree-promote (tree-of '(outer () a b c)) 'a)))

(test tree-promote-twice-toggles-the-top-two
  (let* ((tree (tree-of '(outer () a b c)))
         (once (tree-promote tree 'a))
         (twice (tree-promote once 'b)))
    (is-tree '(outer () b a c) once)
    (is-tree '(outer () a b c) twice)))

(test tree-promote-of-an-only-child-is-unchanged
  (is-tree '(outer () a) (tree-promote (tree-of '(outer () a)) 'a)))

(test tree-promote-acts-within-the-nested-container
  (is-tree '(outer () x (inner () c a b))
           (tree-promote (tree-of '(outer () x (inner () a b c))) 'c)))

;;; tree-set-rule

(test tree-set-rule-keeps-params-children-and-weights
  (is-tree '(stack (:ratio 3/5) (a 2) b)
           (tree-set-rule (tree-of '(outer (:ratio 3/5) (a 2) b)) :root 'stack)))

(test tree-set-rule-addresses-the-root-for-root-target-and-the-holder-otherwise
  (let ((tree (tree-of '(outer () a (inner (:k 1) b (c 2))))))
    (is-tree '(stack () a (inner (:k 1) b (c 2))) (tree-set-rule tree :root 'stack))
    (is-tree '(stack () a (inner (:k 1) b (c 2))) (tree-set-rule tree 'a 'stack))
    (is-tree '(outer () a (stack (:k 1) b (c 2))) (tree-set-rule tree 'c 'stack))))

(test tree-set-rule-works-on-an-empty-root
  (is-tree '(stack ()) (tree-set-rule (tree-of '(outer ())) :root 'stack)))

(test tree-set-rule-to-the-current-rule-returns-its-input
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (is (eq tree (tree-set-rule tree :root 'outer)))
    (is (eq tree (tree-set-rule tree 'b 'inner)))))

;;; tree-set-param

(test tree-set-param-sets-a-param-on-the-root-for-root-target
  (let ((result (tree-set-param (tree-of '(outer () a b)) :root :ratio 1/2)))
    (is (eql 1/2 (getf (container-params result) :ratio)))
    (is (equal '(a b) (tree-windows result)))))

(test tree-set-param-addresses-the-container-holding-the-window
  (let ((result (tree-set-param (tree-of '(outer () a (inner () b c))) 'c :side :left)))
    (is-tree '(outer () a (inner (:side :left) b c)) result)))

(test tree-set-param-converts-a-float-to-a-rational
  (let ((result (tree-set-param (tree-of '(outer ())) :root :ratio 0.25)))
    (is (eql 1/4 (getf (container-params result) :ratio))))
  (is (eql 2 (getf (container-params (tree-set-param (tree-of '(outer ())) :root :n 2.0))
                   :n))))

(test tree-set-param-replaces-an-existing-key-and-keeps-the-rest
  (let ((params (container-params
                 (tree-set-param (tree-of '(outer (:ratio 1/2 :side :left)))
                                 :root :ratio 3/4))))
    (is (eql 3/4 (getf params :ratio)))
    (is (eq :left (getf params :side)))
    ;; replaced, not shadowed: one entry per key
    (is (= 4 (length params)))))

(test tree-set-param-to-the-current-value-returns-its-input
  (let ((tree (tree-of '(outer (:side :left :ratio 1/2) a (inner (:k 1) b)))))
    (is (eq tree (tree-set-param tree :root :ratio 1/2)))
    (is (eq tree (tree-set-param tree :root :ratio 0.5)))
    (is (eq tree (tree-set-param tree 'b :k 1)))))

;;; tree-set-weight

(test tree-set-weight-sets-the-child-weight
  (is-tree '(outer () a (b 3))
           (tree-set-weight (tree-of '(outer () a b)) 'b 3))
  (is-tree '(outer () a (inner () (b 5) c))
           (tree-set-weight (tree-of '(outer () a (inner () b c))) 'b 5)))

(test tree-set-weight-converts-a-float-to-a-rational
  (let ((result (tree-set-weight (tree-of '(outer () a)) 'a 0.5)))
    (is (eql 1/2 (child-weight (first (container-children result)))))))

(test tree-set-weight-errors-on-a-weight-that-is-not-positive
  (let ((tree (tree-of '(outer () a b))))
    (signals error (tree-set-weight tree 'a 0))
    (signals error (tree-set-weight tree 'a -1))
    (signals error (tree-set-weight tree 'a -0.5))))

(test tree-set-weight-to-the-current-weight-returns-its-input
  (let ((tree (tree-of '(outer () (a 2) (inner () b)))))
    (is (eq tree (tree-set-weight tree 'a 2)))
    (is (eq tree (tree-set-weight tree 'a 2.0)))
    (is (eq tree (tree-set-weight tree 'b 1)))))

;;; unknown window

(test every-edit-naming-an-unknown-window-is-unchanged
  (let ((form '(outer (:k 1) (a 2) (inner () b c))))
    (dolist (edit (list (lambda (tree) (tree-remove-windows tree '(absent)))
                        (lambda (tree) (tree-swap tree 'absent :next))
                        (lambda (tree) (tree-swap tree 'absent :previous))
                        (lambda (tree) (tree-promote tree 'absent))
                        (lambda (tree) (tree-set-rule tree 'absent 'stack))
                        (lambda (tree) (tree-set-param tree 'absent :k 2))
                        (lambda (tree) (tree-set-weight tree 'absent 3))))
      (is-tree form (funcall edit (tree-of form))))))

;;; normalise

(test normalise-prunes-a-child-container-with-no-children
  (with-rules ((op) (tr :transparent-p t))
    (is-tree `(,op () a (b 2))
             (normalise (tree-of `(,op () a (,op ()) (b 2)))))
    (is-tree `(,op () a b)
             (normalise (tree-of `(,op () a (,tr ()) b))))))

(test normalise-collapses-a-transparent-one-child-container-keeping-the-outer-weight
  (with-rules ((op) (tr :transparent-p t))
    ;; outer weight 3 wins over the grandchild's weight 5
    (is-tree `(,op () a (b 3))
             (normalise (tree-of `(,op () a ((,tr () (b 5)) 3)))))
    ;; a container grandchild is lifted whole
    (is-tree `(,op () ((,op () a b) 2) c)
             (normalise (tree-of `(,op () ((,tr () (,op () a b)) 2) c))))))

(test normalise-keeps-an-opaque-one-child-container
  (with-rules ((op))
    (is-tree `(,op () a (,op () b))
             (normalise (tree-of `(,op () a (,op () b)))))))

(test normalise-never-removes-or-collapses-the-root
  (with-rules ((op) (tr :transparent-p t))
    (is-tree `(,op ()) (normalise (tree-of `(,op ()))))
    (is-tree `(,tr ()) (normalise (tree-of `(,tr ()))))
    (is-tree `(,tr () a) (normalise (tree-of `(,tr () a))))
    ;; a nested transparent container collapses, but the root above it stays
    (is-tree `(,tr () a) (normalise (tree-of `(,tr () (,tr () a)))))))

(test normalise-works-bottom-up-in-one-pass
  (with-rules ((op) (tr :transparent-p t))
    ;; a chain of transparent one-child containers collapses entirely
    (is-tree `(,op () a (b 4))
             (normalise (tree-of `(,op () a ((,tr () (,tr () (,tr () b))) 4)))))
    ;; pruning the empty child leaves a one-child container, which collapses
    (is-tree `(,op () (c 2))
             (normalise (tree-of `(,op () ((,tr () (,op ()) c) 2)))))))

(test normalise-is-idempotent
  (with-rules ((op) (tr :transparent-p t))
    (let* ((messy (tree-of `(,op () a (,tr ()) ((,tr () (,tr () b)) 3)
                                (,op () (,tr () c)))))
           (once (normalise messy)))
      (is-tree `(,op () a (b 3) (,op () c)) once)
      (is-tree `(,op () a (b 3) (,op () c)) (normalise once)))))

;;; structural sharing

(test an-edit-shares-the-subtrees-it-does-not-touch
  (let* ((tree (tree-of '(outer () a (left () b c) (right () d e))))
         (left (child-item (second (container-children tree))))
         (right (child-item (third (container-children tree)))))
    ;; removing a root window rebuilds only the root
    (let ((children (container-children (tree-remove-windows tree '(a)))))
      (is (eq left (child-item (first children))))
      (is (eq right (child-item (second children)))))
    ;; swapping inside `left` leaves `right` alone
    (is (eq right (child-item (third (container-children (tree-swap tree 'b :next))))))
    ;; changing a weight inside `right` leaves `left` alone
    (is (eq left (child-item (second (container-children
                                      (tree-set-weight tree 'd 2))))))))

;;; side-rule and side-ordered (DEC-025)

(test side-rule-is-the-split-that-puts-a-window-on-that-side
  (is (eq 'share-h (side-rule :left)))
  (is (eq 'share-h (side-rule :right)))
  (is (eq 'share-v (side-rule :top)))
  (is (eq 'share-v (side-rule :bottom))))

(test side-ordered-puts-the-item-before-the-anchor-on-the-near-sides
  (dolist (side '(:left :top))
    (is (equal '(item anchor) (side-ordered side 'item 'anchor))))
  (dolist (side '(:right :bottom))
    (is (equal '(anchor item) (side-ordered side 'item 'anchor)))))

;;; group-children: the shared core of the hint and tree-group

(defun grouped-forms (children anchor members rule)
  "The child forms of (GROUP-CHILDREN CHILDREN ANCHOR MEMBERS RULE)."
  (mapcar #'child-form (group-children children anchor members rule)))

(test group-children-siblings-keep-their-weights-and-the-group-takes-their-sum
  ;; weights table, row 1
  (let* ((children (children-of-weights 'a 2 'b 1 'c 1))
         (a (first children)) (b (second children)))
    (is (equal '(((share-v () (a 2) b) 3) c)
               (grouped-forms children a (list a b) 'share-v)))))

(test group-children-the-hint-group-holds-the-target-and-a-new-window-at-weight-one
  ;; weights table, row 2: the hint is an instance of the group rule
  (let* ((children (children-of-weights 'a 1 'target 3))
         (target (second children)))
    (is (equal '(a ((share-v () new target) 3))
               (grouped-forms children target
                              (side-ordered :top (child 'new) target)
                              'share-v)))))

(test group-children-a-member-from-elsewhere-has-weight-one-and-the-anchor-too
  ;; weights table, row 3: the anchor is the only sibling, so it drops to 1
  (let* ((children (children-of-weights 'a 2 'b 1))
         (a (first children)))
    (is (equal '(((share-v () a x) 2) b)
               (grouped-forms children a (list a (child 'x)) 'share-v)))))

(test group-children-siblings-and-a-member-from-elsewhere
  ;; weights table, row 4
  (let* ((children (children-of-weights 'a 2 'b 1 'c 1))
         (a (first children)) (b (second children)))
    (is (equal '(((share-v () (a 2) b x) 3) c)
               (grouped-forms children a (list a b (child 'x)) 'share-v)))))

(test group-children-an-anchor-alone-keeps-its-weight-in-the-parent-only
  ;; weights table, row 5
  (let* ((children (children-of-weights 'a 2 'b 1))
         (a (first children)))
    (is (equal '(((overlay () a) 2) b)
               (grouped-forms children a (list a) 'overlay)))))

(test group-children-a-new-member-has-weight-one-whatever-it-carries
  (let* ((children (children-of-weights 'a 2 'b 1))
         (a (first children)))
    (is (equal '(((share-v () a x) 2) b)
               (grouped-forms children a (list a (child 'x 5)) 'share-v)))))

(test group-children-takes-the-anchors-place-and-leaves-the-rest-as-they-were
  (let* ((children (children-of-weights 'a 1 'b 1 'c 1 'd 1))
         (b (second children)) (d (fourth children))
         (result (group-children children d (list d b) 'share-v)))
    ;; the anchor's place: d's, with b gone
    (is (equal '(a c ((share-v () d b) 2)) (mapcar #'child-form result)))
    (is (eq (first children) (first result)))
    (is (eq (third children) (second result)))
    (is (container-p (child-item (third result))))
    (is (null (container-params (child-item (third result)))))))

;;; Tile stability: the one geometry guarantee of a group (EX-1)

(test grouping-a-run-of-adjacent-siblings-under-their-own-rule-keeps-every-tile
  (let* ((tree (tree-of '(share-h () a (b 2) c d e)))
         (grouped (tree-group tree 'b '(b c) 'share-h))
         (area (rect 0 0 120 60)))
    (is-tree '(share-h () a ((share-h () (b 2) c) 3) d e) grouped)
    (is-plan (windows-literal (evaluate tree area '() (make-style)))
             (evaluate grouped area '() (make-style)))))

;;; tree-insert at (:beside target side) (DEC-025)

(test tree-insert-beside-along-the-axis-places-the-window-next-to-the-target
  (let ((tree (named-tree :flat-row)))
    (is-tree '(share-h () a b x c) (tree-insert tree 'x '(:beside b :right)))
    (is-tree '(share-h () a x b c) (tree-insert tree 'x '(:beside b :left)))
    (is-tree '(share-h () x a b c) (tree-insert tree 'x '(:beside a :left)))
    (is-tree '(share-h () a b c x) (tree-insert tree 'x '(:beside c :right)))))

(test tree-insert-beside-across-the-axis-makes-a-container
  (let ((tree (named-tree :flat-row)))
    (is-tree '(share-h () a (share-v () b x) c)
             (tree-insert tree 'x '(:beside b :bottom)))
    (is-tree '(share-h () a (share-v () x b) c)
             (tree-insert tree 'x '(:beside b :top)))
    (is-tree '(share-v () a (share-h () x b) c)
             (tree-insert (tree-of '(share-v () a b c)) 'x '(:beside b :left)))
    (is-tree '(share-v () a (share-h () b x) c)
             (tree-insert (tree-of '(share-v () a b c)) 'x '(:beside b :right)))))

(test tree-insert-beside-a-weighted-target-gives-the-group-the-targets-weight
  ;; weights table, the hint row: the group takes 3, inside 1 and 1
  (let ((result (tree-insert (tree-of '(share-h () a (target 3)))
                             'x '(:beside target :bottom))))
    (is-tree '(share-h () a ((share-v () target x) 3)) result)
    (is (equal '(1 1) (mapcar #'child-weight
                              (container-children (nested-item result 1)))))))

(test tree-insert-beside-a-target-in-a-nested-container
  (let ((tree (tree-of '(share-h () a (share-v () b c) d))))
    ;; along the column's axis: a position in the column
    (is-tree '(share-h () a (share-v () b c x) d)
             (tree-insert tree 'x '(:beside c :bottom)))
    ;; across it: a group in the column
    (is-tree '(share-h () a (share-v () b (share-h () c x)) d)
             (tree-insert tree 'x '(:beside c :right)))))

(test tree-insert-beside-in-a-container-with-no-axis-makes-a-container
  (let ((tree (named-tree :tabs-in-row)))
    (is-tree '(share-h () a (overlay () (share-h () b x) c) d)
             (tree-insert tree 'x '(:beside b :right)))
    (is-tree '(share-h () a (overlay () b (share-v () c x)) d)
             (tree-insert tree 'x '(:beside c :bottom)))))

(test tree-insert-beside-follows-the-containers-own-beside-handler
  (let ((tree (named-tree :master-stack)))
    (is-tree '(master-stack () m x s1 s2 s3) (tree-insert tree 'x '(:beside m :right)))
    (is-tree '(master-stack () (share-v () m x) s1 s2 s3)
             (tree-insert tree 'x '(:beside m :bottom)))
    (is-tree '(master-stack () m (share-h () x s1) s2 s3)
             (tree-insert tree 'x '(:beside s1 :left)))
    (is-tree '(master-stack () m s1 s2 x s3)
             (tree-insert tree 'x '(:beside s2 :bottom)))))

(test tree-insert-beside-an-absent-target-goes-last-in-the-root
  (is-tree '(share-h () a ((share-v () (b 2) c) 3) d x)
           (tree-insert (named-tree :column-in-row) 'x '(:beside absent :bottom))))

(test tree-insert-beside-of-a-window-already-present-is-unchanged
  (let ((tree (named-tree :column-in-row)))
    (dolist (position '((:beside b :right) (:beside c :bottom) (:beside a :top)))
      (dolist (window '(a b c d))
        (is (eq tree (tree-insert tree window position)))))))

(test tree-insert-beside-shares-the-subtrees-it-does-not-touch
  (let* ((tree (tree-of '(share-h () (left () p q) a (right () r s))))
         (result (tree-insert tree 'x '(:beside a :bottom))))
    (is-tree '(share-h () (left () p q) (share-v () a x) (right () r s)) result)
    (is (eq (nested-item tree 0) (nested-item result 0)))
    (is (eq (nested-item tree 2) (nested-item result 2)))))

;;; tree-group

(defparameter *tree-group-rows*
  '(((share-h () a b c) b (a b) share-v
     (share-h () ((share-v () a b) 2) c))
    ((share-h () a (share-v () b c) d) a (a b) share-h
     (share-h () (share-h () a b) c d))
    ((share-h () a b) a (a b) overlay
     (share-h () ((overlay () a b) 2)))
    ((share-h () a b) a (a) overlay
     (share-h () (overlay () a) b))
    ((share-h () a b) a (a) share-v
     :unchanged)
    ((share-h () a (share-v () b c) d) c (b c) share-v
     :unchanged)
    ((share-h () a (share-v () b c) d) c (b c) overlay
     (share-h () a (overlay () b c) d))
    ((share-h () a (share-v () b c) d) c (b c d) share-v
     (share-h () a (share-v () b c d)))
    ((share-h () a (master-stack (:ratio 2/3) b c)) b (b c) master-stack
     :unchanged)
    ((share-h () a b) a (a b) share-h
     (share-h () ((share-h () a b) 2))))
  "The design's table of tree-group: (FORM ANCHOR MEMBERS RULE EXPECTED), EXPECTED
a result literal or :UNCHANGED for the input itself.")

(defun check-group (form anchor members rule expected)
  "Check (TREE-GROUP (TREE-OF FORM) ANCHOR MEMBERS RULE) against EXPECTED: a
result literal, or :UNCHANGED for the very tree it was given."
  (let* ((tree (tree-of form))
         (result (tree-group tree anchor members rule)))
    (if (eq expected :unchanged)
        (is (eq tree result) "grouping ~S in ~S under ~S gave ~S, not its input"
            members form rule (tree-form result))
        (is (equal expected (tree-form result))
            "grouping ~S in ~S under ~S: expected ~S, got ~S"
            members form rule expected (tree-form result)))))

(test tree-group-follows-the-design-table
  (dolist (row *tree-group-rows*)
    (apply #'check-group row)))

(test tree-group-of-an-absent-anchor-is-unchanged
  (check-group '(share-h () a b) 'absent '(absent a) 'share-v :unchanged)
  (check-group '(share-h () a b) 'absent '(absent) 'overlay :unchanged))

(test tree-group-ignores-absent-members
  ;; the first row of the table with an absent member: the same result
  (check-group '(share-h () a b c) 'b '(a b absent) 'share-v
               '(share-h () ((share-v () a b) 2) c))
  ;; the unchanged rows stay unchanged with an extra absent member
  (check-group '(share-h () a (share-v () b c) d) 'c '(b absent c) 'share-v
               :unchanged)
  (check-group '(share-h () a (master-stack (:ratio 2/3) b c)) 'b
               '(absent b c) 'master-stack :unchanged)
  ;; one member left under a transparent rule: nothing to wrap
  (check-group '(share-h () a b) 'a '(a absent) 'share-v :unchanged))

(test tree-group-signals-a-type-error-for-nil-and-for-root-as-the-anchor
  (let ((tree (named-tree :flat-row)))
    (dolist (anchor (list nil :root))
      (signals type-error (tree-group tree anchor (list anchor 'a) 'share-v)))))

(test tree-group-signals-an-error-for-members-without-the-anchor
  (let ((tree (named-tree :flat-row)))
    (signals simple-error (tree-group tree 'b '(a c) 'share-v))
    (signals simple-error (tree-group tree 'b '() 'share-v))
    ;; checked before the anchor is looked for
    (signals simple-error (tree-group tree 'absent '(a b) 'share-v))))

(test tree-group-signals-an-error-for-a-repeated-member
  (let ((tree (named-tree :flat-row)))
    (signals simple-error (tree-group tree 'a '(a b a) 'share-v))
    (signals simple-error (tree-group tree 'a '(a b b) 'share-v))
    (signals simple-error (tree-group tree 'a '(a absent absent) 'share-v))))

(test tree-group-makes-a-group-with-no-params
  ;; the order differs, so the edit goes ahead: the old container's ratio is
  ;; not carried over
  (let ((result (tree-group (tree-of '(share-h () a (master-stack (:ratio 2/3) b c)))
                            'b '(c b) 'master-stack)))
    (is-tree '(share-h () a (master-stack () c b)) result)))

(test tree-group-keeps-the-weights-of-siblings-and-the-groups-place
  (check-group '(share-h () (a 2) b c) 'a '(a b) 'share-v
               '(share-h () ((share-v () (a 2) b) 3) c))
  ;; a member from another container: the anchor drops to weight 1, the
  ;; emptied column collapses into its remaining window
  (check-group '(share-h () (a 2) (share-v () b c) d) 'a '(a b) 'share-h
               '(share-h () ((share-h () a b) 2) c d)))

(test tree-group-prunes-a-container-its-members-leave-empty
  (check-group '(outer () a (inner () b) c) 'a '(a b) 'share-v
               '(outer () (share-v () a b) c)))

(test tree-group-shares-the-subtrees-it-does-not-touch
  (let* ((tree (tree-of '(outer () a b (left () p q))))
         (result (tree-group tree 'a '(a b) 'share-v)))
    (is-tree '(outer () ((share-v () a b) 2) (left () p q)) result)
    (is (eq (nested-item tree 2) (nested-item result 1)))))

;;; policy-position with a hint (DEC-025)

(test policy-position-with-a-hint-on-the-focused-window-goes-beside-it
  (dolist (policy '(:first :last :after-focused))
    (is (equal '(:beside w :bottom) (policy-position policy 'w (hint 'w :bottom))))
    (is (equal '(:beside w :left) (policy-position policy 'w (hint 'w :left))))))

(test policy-position-ignores-a-hint-on-another-window
  (dolist (policy '(:first :last :after-focused))
    (is (equal (policy-position policy 'w)
               (policy-position policy 'w (hint 'x :bottom))))))

(test policy-position-with-nothing-focused-ignores-the-hint
  (dolist (policy '(:first :last :after-focused))
    (is (equal (policy-position policy nil)
               (policy-position policy nil (hint 'x :bottom))))
    (is (equal (policy-position policy nil)
               (policy-position policy nil (hint nil :bottom))))))

(test policy-position-with-no-hint-is-as-without-one
  (dolist (policy '(:first :last :after-focused))
    (dolist (focused '(nil w))
      (is (equal (policy-position policy focused)
                 (policy-position policy focused nil))))))

;;; ids: the helpers

(test id-form-shows-each-container-as-its-id-and-its-children
  (let* ((inner (container 'inner :id 8 :children (list (child 'b))))
         (tree (container 'outer :id 7 :children (list (child 'a 3) (child inner)))))
    (is (equal '(7 a (8 b)) (id-form tree)))
    (is (equal '(nil a (nil b)) (id-form (tree-of '(outer () (a 3) (inner () b))))))))

(test stamped-gives-every-container-an-id
  (is-ids '(1 a (2 b) (3 c)) (stamped '(share-h () a (share-v () b) (share-v () c)))))

(test stamped-without-a-minter-starts-a-new-counting-minter
  (is-ids '(1 a) (stamped '(share-h () a)))
  (is-ids '(1 a) (stamped '(share-h () a))))

;;; ids: stamp-ids, rebuild-container and find-container

(test stamp-ids-fills-every-empty-id-a-container-before-the-containers-inside-it
  (is-ids '(1 a (2 b (3 c)) (4 d))
          (stamped '(share-h () a (share-v () b (overlay () c)) (share-v () d)))))

(test stamp-ids-keeps-an-id-already-present
  (let* ((mint (counting-minter))
         (inner (stamped '(share-v () b) mint))
         (tree (container 'share-h :children (list (child 'a) (child inner)))))
    (is-ids '(1 b) inner)
    (is-ids '(2 a (1 b)) (stamp-ids tree mint))))

(test stamp-ids-returns-its-input-by-eq-when-no-id-is-empty
  (let* ((mint (counting-minter))
         (tree (stamped '(share-h () a (share-v () b)) mint)))
    (is (eq tree (stamp-ids tree mint)))
    (is (= 3 (funcall mint)) "stamping a stamped tree minted an id")))

(test stamp-ids-shares-each-unchanged-subtree-by-eq
  (let* ((mint (counting-minter))
         (left (stamped '(share-v () b c) mint))
         (tree (container 'share-h :children (list (child left)
                                                    (child (tree-of '(share-v () d e))))))
         (result (stamp-ids tree mint)))
    (is-ids '(2 (1 b c) (3 d e)) result)
    (is (eq left (child-item (first (container-children result)))))))

(test rebuild-container-returns-its-argument-when-no-slot-differs
  (let ((tree (stamped '(share-h (:k 1) a (share-v () b)))))
    (is (eq tree (orrery.model::rebuild-container tree)))
    (is (eq tree (orrery.model::rebuild-container
                  tree :id (container-id tree) :rule (container-rule tree)
                       :params (container-params tree)
                       :children (container-children tree))))))

(test rebuild-container-keeps-the-id-unless-given-another
  (let ((tree (stamped '(share-h () a))))
    (is-ids '(1 a) (orrery.model::rebuild-container tree :rule 'share-v))
    (is-ids '(7 a) (orrery.model::rebuild-container tree :id 7))))

(test find-container-finds-the-root
  (let ((tree (stamped '(share-h () a (share-v () b (overlay () c))))))
    (is (eq tree (find-container tree 1)))))

(test find-container-finds-a-nested-container
  (let ((tree (stamped '(share-h () a (share-v () b (overlay () c))))))
    (is-tree '(share-v () b (overlay () c)) (find-container tree 2))
    (is-tree '(overlay () c) (find-container tree 3))))

(test find-container-gives-nil-for-an-unknown-id
  (is (null (find-container (stamped '(share-h () a (share-v () b))) 99))))

;;; ids: identity across edits (design § Identity across edits)

(defun is-ids-edited (before after edit &optional (form '(share-h () a (share-v () b c) (overlay () d))))
  "Stamp FORM, which reads (1 a (2 b c) (3 d)) by default, and check its ids read
BEFORE. Apply EDIT, a function of the tree, and stamp the result with the same
minter, as a cell does. Check that it is another tree, whose ids read AFTER."
  (let* ((mint (counting-minter))
         (tree (stamped form mint))
         (result (stamp-ids (funcall edit tree) mint)))
    (is-ids before tree)
    (is (not (eq tree result)) "the edit changed nothing")
    (is-ids after result)))

(defun lineage-rule-edit (window rule)
  "A function of a tree that sets, through EDIT-LINEAGE and CONTAINER-WITH-RULE,
the rule of the container holding WINDOW to RULE: the selection's route."
  (lambda (tree)
    (orrery.model::edit-lineage (rest (lineage tree window))
                                (lambda (container)
                                  (container-with-rule container rule)))))

(test the-root-keeps-its-id-through-each-kind-of-l1-edit
  (let ((tree (stamped '(share-h () a (share-v () b c) d))))
    (dolist (edit (list (lambda (tree) (tree-set-rule tree :root 'tabbed))
                        (lambda (tree) (tree-set-param tree :root :k 1))
                        (lambda (tree) (tree-set-weight tree 'a 2))
                        (lambda (tree) (tree-swap tree 'a :next))
                        (lambda (tree) (tree-promote tree 'd))
                        (lambda (tree) (tree-insert tree 'e :last))
                        (lambda (tree) (tree-remove-windows tree '(a)))
                        (lambda (tree) (tree-move tree 'a :right))
                        (lambda (tree) (tree-move tree 'b :left))
                        (lambda (tree) (tree-group tree 'a '(a d) 'tabbed))))
      (is (eql 1 (container-id (funcall edit tree)))))))

;; change a rule or a param

(test tree-set-rule-keeps-the-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d))
                 (lambda (tree) (tree-set-rule tree 'b 'tabbed)))
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d))
                 (lambda (tree) (tree-set-rule tree :root 'tabbed))))

(test container-with-rule-keeps-the-id-through-edit-container
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d))
                 (lambda (tree)
                   (edit-container tree 'b (lambda (container)
                                             (container-with-rule container 'tabbed))))))

(test tree-set-param-keeps-the-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d))
                 (lambda (tree) (tree-set-param tree 'd :k 1))))

;; change a weight; reorder children

(test tree-set-weight-keeps-the-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d))
                 (lambda (tree) (tree-set-weight tree 'b 2))))

(test reorder-window-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 c b) (3 d))
                 (lambda (tree)
                   (orrery.model::reorder-window tree 'c (lambda (children child)
                                                           (declare (ignore children child))
                                                           :first)))))

(test tree-swap-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 c b) (3 d))
                 (lambda (tree) (tree-swap tree 'b :next))))

(test tree-promote-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 c b) (3 d))
                 (lambda (tree) (tree-promote tree 'c))))

;; a window enters or leaves a container

(test insert-at-keeps-every-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b e c) (3 d))
                 (lambda (tree) (tree-insert tree 'e '(:after b))))
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d) e)
                 (lambda (tree) (tree-insert tree 'e :last))))

(test remove-window-keeps-every-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 (2 b c) (3 d))
                 (lambda (tree) (tree-remove-windows tree '(a))))
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 c) (3 d))
                 (lambda (tree) (orrery.model::remove-window tree 'b))))

(test enter-container-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 (2 b c a) (3 d))
                 (lambda (tree) (tree-move tree 'a :right :entry-policy :last))))

(test vacate-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c e) (3 d)) '(1 a b (2 c e) (3 d))
                 (lambda (tree) (tree-move tree 'b :left))
                 '(share-h () a (share-v () b c e) (overlay () d))))

;; an edit through the selection

(test edit-lineage-through-the-selection-keeps-the-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d))
                 (lineage-rule-edit 'b 'tabbed)))

;; a group is made

(test tree-group-gives-the-group-the-next-id-and-the-parent-keeps-its-own
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 (4 a) (2 b c) (3 d))
                 (lambda (tree) (tree-group tree 'a '(a) 'tabbed))))

(test insert-beside-gives-the-group-the-next-id-and-the-parent-keeps-its-own
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 (4 e a) (2 b c) (3 d))
                 (lambda (tree) (tree-insert tree 'e '(:beside a :top)))))

;; normalise

(test a-collapsed-container-takes-its-id-with-it-and-the-replacement-keeps-its-own
  (is-ids-edited '(1 a (2 (3 b c))) '(1 a (3 b c)) #'normalise
                 '(share-h () a (share-v () (overlay () b c)))))

(test an-emptied-container-takes-its-id-with-it
  (is-ids-edited '(1 a (2) b) '(1 a b) #'normalise '(share-h () a (share-v ()) b)))

(test a-no-op-mints-nothing-and-returns-the-same-tree-by-eq
  (let* ((mint (counting-minter))
         (tree (stamped '(share-h () a (share-v () b c) (overlay () d)) mint)))
    (dolist (result (list (tree-set-rule tree 'b 'share-v)
                          (tree-swap tree 'd :next)
                          (normalise tree)))
      (is (eq tree result))
      (is (eq tree (stamp-ids result mint))))
    (is (= 4 (funcall mint)) "a no-op minted an id")))

;;; ids: a rule change, both outcomes, on both routes

(defparameter *rule-change-form* '(share-h () x (tabbed () a))
  "A container that a rule change either keeps (to overlay) or collapses (to
share-v, which is transparent).")

(test a-rule-change-that-keeps-a-container-keeps-its-id
  (is-ids-edited '(1 x (2 a)) '(1 x (2 a))
                 (lambda (tree) (tree-set-rule tree 'a 'overlay))
                 *rule-change-form*))

(test a-rule-change-that-collapses-a-container-drops-its-id
  (is-ids-edited '(1 x (2 a)) '(1 x a)
                 (lambda (tree) (tree-set-rule tree 'a 'share-v))
                 *rule-change-form*))

(test the-selection-route-keeps-the-id-of-a-surviving-container
  (is-ids-edited '(1 x (2 a)) '(1 x (2 a)) (lineage-rule-edit 'a 'overlay)
                 *rule-change-form*))

(test the-selection-route-drops-the-id-of-a-collapsed-container
  (is-ids-edited '(1 x (2 a)) '(1 x a) (lineage-rule-edit 'a 'share-v)
                 *rule-change-form*))

;;; ids: identity depends on the path taken

(test grouping-all-children-of-a-transparent-non-root-container-gives-a-new-id
  (is-ids-edited '(1 z (2 a b)) '(1 z (3 a b))
                 (lambda (tree) (tree-group tree 'a '(a b) 'tabbed))
                 '(share-h () z (share-v () a b))))

(test tree-set-rule-on-that-container-keeps-its-id
  (is-ids-edited '(1 z (2 a b)) '(1 z (2 a b))
                 (lambda (tree) (tree-set-rule tree 'a 'tabbed))
                 '(share-h () z (share-v () a b))))
