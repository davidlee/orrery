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
      (is (equal '(:master-stack (:ratio 3/5)) (container-params tree)))
      (is (equal '(1 2 1/2) (mapcar #'child-weight (container-children tree))))
      (is (container-p (child-item (third (container-children tree))))))))

(test the-tree-literal-reads-and-prints-a-child-width
  (dolist (form '((outer () (a 1 1/2))
                  (outer () ((inner () b) 2 3/4))
                  (outer () ((inner () c) 1 5/2))))
    (is (equal form (tree-form (tree-of form))) "~S did not round trip" form))
  (let ((children (container-children
                   (tree-of '(outer () a (b 2) (c 1 1/2) ((inner () d) 1 3/4))))))
    (is (null (child-width (first children))) "a bare child has no width")
    (is (null (child-width (second children))) "a two-element child has no width")
    (is (eql 1/2 (child-width (third children))))
    (is (eql 3/4 (child-width (fourth children)))
        "a container child's width")))

;;; rule-owned params (SL-019): stored per rule, keyed by the rule's name

(test rule-params-key-is-the-rules-name-as-a-keyword
  (is (eq :master-stack (rule-params-key 'master-stack))))

(test the-constructor-refuses-params-of-the-wrong-type
  (signals type-error (container 'outer :params '(:left-max)))
  (signals type-error (container 'outer :params '(:master-stack (:left-max))))
  (signals type-error (container 'outer :params '(:ratio 1/3))))

(test the-constructor-does-not-share-the-callers-params-at-either-level
  (let* ((entry (list :ratio 1/3 :left-max 2))
         (params (list :master-stack entry :tabbed (list :bar-height 20)))
         (tree (container 'master-stack :params params)))
    (setf (second params) '(:ratio 9/10)
          (fourth params) '(:bar-height 99)
          (second entry) 9/10)
    (is (equal '(:master-stack (:ratio 1/3 :left-max 2) :tabbed (:bar-height 20))
               (container-params tree)))
    (is (equal '(:ratio 1/3 :left-max 2) (stored-rule-params tree)))))

(test stored-rule-params-is-the-current-rules-entry-or-nothing
  (let ((tree (container 'master-stack :params '(:tabbed (:bar-height 20)))))
    (is (null (stored-rule-params tree)))
    (is (equal '(:bar-height 20)
               (stored-rule-params
                (container 'tabbed :params (container-params tree)))))))

(test a-rule-sees-only-its-own-params
  ;; IMP-023: a :ratio set under one rule must not reach another rule
  (let* ((tree (tree-of '(master-stack () a b)))
         (set (tree-set-param tree :root :ratio 1/3))
         (other (tree-set-rule set :root 'share-h))
         (back (tree-set-rule other :root 'master-stack)))
    (is (equal '(:ratio 1/3) (stored-rule-params set)))
    (is (null (getf (stored-rule-params other) :ratio)) "share-h read master-stack's :ratio")
    (is (equal '(:ratio 1/3) (stored-rule-params back)) "master-stack lost its :ratio")))

(test tree-set-param-writes-to-the-current-rules-entry-only
  (let* ((tree (container 'master-stack :params '(:share-h (:gap 2))
                                        :children (list (child 'a) (child 'b))))
         (set (tree-set-param tree :root :ratio 1/2)))
    (is (equal '(:ratio 1/2) (stored-rule-params set)))
    (is (equal '(:gap 2) (stored-rule-params (tree-set-rule set :root 'share-h))))))

(test container-with-param-answers-the-container-for-a-value-it-stores
  (let ((tree (container 'master-stack
                         :params '(:master-stack (:ratio 1/3 :widths (1/4 1/2))))))
    (is (eq tree (container-with-param tree :ratio 1/3)))
    (is (eq tree (container-with-param tree :widths (list 1/4 1/2))))))

(test container-with-param-changes-one-key-of-the-current-rules-entry
  (let* ((tree (container 'master-stack
                          :params '(:master-stack (:ratio 1/3) :tabbed (:bar-height 20))))
         (new (container-with-param tree :left-max 2)))
    (is (equal '(:left-max 2 :ratio 1/3) (stored-rule-params new)))
    (is (equal '(:bar-height 20)
               (stored-rule-params
                (container 'tabbed :params (container-params new)))))
    (is (equal '(:ratio 1/3) (stored-rule-params tree)) "the original changed")))

(test container-with-param-makes-a-float-rational-and-stores-a-nil
  (let ((tree (container 'master-stack)))
    (is (eql 1/4 (getf (stored-rule-params (container-with-param tree :ratio 0.25))
                       :ratio)))
    (is (equal '(:widths nil)
               (stored-rule-params (container-with-param tree :widths nil))))))

(test container-without-param-answers-the-container-when-nothing-is-stored
  (let ((tree (container 'master-stack :params '(:tabbed (:ratio 1/3)))))
    (is (eq tree (orrery.model::container-without-param tree :ratio)))))

(test tree-clear-param-removes-only-the-key-named
  (let* ((tree (tree-of '(master-stack (:ratio 1/3 :left-max 2) m a b)))
         (tree (container 'master-stack
                          :params (list* :tabbed '(:ratio 1/5) (container-params tree))
                          :children (container-children tree)))
         (cleared (tree-clear-param tree :root :ratio)))
    (is (equal '(:left-max 2) (stored-rule-params cleared)))
    (is (equal '(:ratio 1/5) (getf (container-params cleared) :tabbed)))
    (is (equal '(:ratio 1/3 :left-max 2) (stored-rule-params tree))
        "the original changed")
    ;; the container then follows the default, as one that never stored it
    (with-rule-defaults '((master-stack :ratio 1/4))
      (flet ((windows (tree) (windows-literal (evaluated-plan tree))))
        (is (equalp (windows '(master-stack (:ratio 1/4 :left-max 2) m a b))
                    (windows cleared)))))))

(test tree-clear-param-answers-the-tree-when-nothing-is-stored
  (let ((tree (tree-of '(outer (:side :left) a (inner () b c)))))
    (is (eq tree (tree-clear-param tree :root :ratio)))
    (is (eq tree (tree-clear-param tree 'b :side)))
    (is (eq tree (tree-clear-param tree 'absent :side)))))

(test a-cleared-style-derived-param-follows-the-style-again
  (let ((style (barred-style :bar-height 20)))
    (flet ((rects (tree)
             (windows-literal (evaluated-plan tree :area *wide-area* :style style))))
      (let* ((plain (tree-of '(share-v () a (:minimised b))))
             (stored (tree-set-param plain :root :bar-height 30))
             (cleared (tree-clear-param stored :root :bar-height)))
        (is (not (equalp (rects plain) (rects stored)))
            "fixture: the stored height shows")
        (with-rule-defaults '((share-v :bar-height 40))
          (is (equalp (rects (tree-set-param plain :root :bar-height 20))
                      (rects cleared))
              "the style's height, not the default")
          (is (equalp (rects plain) (rects cleared))))))))

;;; structs

(test container-defaults-to-no-params-and-no-children
  (let ((c (container 'outer)))
    (is (container-p c))
    (is (eq 'outer (container-rule c)))
    (is (null (container-params c)))
    (is (null (container-children c)))))

(test container-holds-its-params-and-children
  (let* ((kids (list (child 'a) (child 'b 2)))
         (c (container 'outer :params '(:outer (:ratio 1/2)) :children kids)))
    (is (equal '(:outer (:ratio 1/2)) (container-params c)))
    (is (equal kids (container-children c)))))

(test child-weight-defaults-to-one
  (let ((c (child 'a)))
    (is (child-p c))
    (is (eq 'a (child-item c)))
    (is (eql 1 (child-weight c))))
  (is (eql 3 (child-weight (child 'a 3)))))

(test tree-equal-p-compares-child-widths
  (is-true (tree-equal-p (tree-of '(outer () (a 1 1/2) (b 2 3/4)))
                         (tree-of '(outer () (a 1 1/2) (b 2 3/4)))))
  (is-false (tree-equal-p (tree-of '(outer () (a 1 1/2)))
                          (tree-of '(outer () (a 1 3/4)))))
  (is-false (tree-equal-p (tree-of '(outer () (a 1)))
                          (tree-of '(outer () (a 1 1/2)))))
  (is-false (tree-equal-p (tree-of '(outer () (a 1 1/2)))
                          (tree-of '(outer () (a 1)))))
  (is-true (tree-equal-p (tree-of '(outer () ((inner () a) 1 1/2)))
                         (tree-of '(outer () ((inner () a) 1 1/2)))))
  (is-false (tree-equal-p (tree-of '(outer () ((inner () a) 1 1/2)))
                          (tree-of '(outer () ((inner () a) 1 3/4)))))
  ;; ids and marks are no part of the value
  (let ((form '(outer () (a 1 1/2) ((inner () b) 2))))
    (is-true (tree-equal-p (tree-of form) (stamped form)))
    (is-true (tree-equal-p (tree-of form) (marked-tree form)))))

(test a-leaf-is-any-item-that-is-not-a-container
  (is-false (container-p 'a))
  (is-false (container-p "window"))
  (is-false (container-p (child 'a)))
  (is-true (container-p (container 'outer))))

(test container-constructor-copies-its-lists
  (let* ((children (list (child 'a) (child 'b)))
         (entry (list :ratio 1/2))
         (params (list :outer entry))
         (tree (container 'outer :params params :children children)))
    ;; changing the caller's lists never changes the tree
    (setf (first children) (child 'z)
          (second params) (list :ratio 3/4)
          (second entry) 9/10)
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

(test tree-windows-answers-a-deeply-nested-tree-without-recursing
  ;; Built in a loop and never given to IS: printing the tree would recurse.
  (let ((beside 'beside)
        (tree (deeply-nested-tree 100000 'deep 'beside))
        (windows nil))
    (let ((escape (escaped (lambda () (setf windows (tree-windows tree))))))
      (is (null escape)
          "a ~S escaped where a deep tree's windows were due" (type-of escape))
      (when (null escape)
        (is (equal (list beside 'deep) windows)
            "the windows of a deep tree came back wrong: ~S" windows)))))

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
        (lambda (tree window) (tree-to-end tree window :first))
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

;;; tree-swap and tree-to-end reorder within the window's own container

(test tree-swap-reorders-a-window-nested-in-a-column-in-a-row
  (let ((tree (named-tree :column-in-row)))
    ;; the weights travel with the children; column and row keep theirs
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-swap tree 'b :next))
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-swap tree 'c :previous))
    ;; at an end the item wraps to the other; in two children that is a swap
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-swap tree 'c :next))
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-swap tree 'b :previous))))

(test tree-swap-reorders-a-window-nested-three-deep
  (let ((tree (named-tree :three-deep)))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-swap tree 'c :next))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-swap tree 'd :previous))
    (is-tree '(share-h () a (share-v () (share-h () c d) b)) (tree-swap tree 'b :next))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-swap tree 'd :next))))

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

(test an-exchange-leaves-each-place-its-width
  (let* ((tree (marked-tree '(outer () (a 2 1/5) (b 3 1/3) (c 4 1/4))))
         (swapped (tree-swap-items tree 'a 'b)))
    (is-tree '(outer () (b 2 1/5) (a 3 1/3) (c 4 1/4)) swapped)
    ;; the marks go with the occupant
    (dolist (window '(a b))
      (is (equal (child-marks (tree-child tree window))
                 (child-marks (tree-child swapped window)))
          "~S's marks stayed in the place" window)))
  ;; a place with no width keeps none, and one with a width keeps it
  (is (equal '(outer () (b 2) (a 3 1/3))
             (swapped-form '(outer () (a 2) (b 3 1/3)) 'a 'b)))
  (is (equal '(outer () (b 2 1/5) (a 3))
             (swapped-form '(outer () (a 2 1/5) (b 3)) 'a 'b)))
  ;; the width travels with the child under tree-swap
  (is-tree '(outer () (b 3 1/3) (a 2 1/5))
           (tree-swap (tree-of '(outer () (a 2 1/5) (b 3 1/3))) 'a :next)))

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

(test tree-to-end-first-reorders-a-window-nested-in-a-column-in-a-row
  (let ((tree (named-tree :column-in-row)))
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-to-end tree 'c :first))
    ;; the first child toggles with the second
    (is-tree '(share-h () a ((share-v () c (b 2)) 3) d) (tree-to-end tree 'b :first))))

(test tree-to-end-first-moves-a-window-to-the-front-of-a-container-of-three
  (is-tree '(share-h () (share-v () l1 l2) m (share-v () r3 r1 r2))
           (tree-to-end (named-tree :centred) 'r3 :first)))

(test tree-to-end-first-reorders-a-window-nested-three-deep
  (let ((tree (named-tree :three-deep)))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-to-end tree 'd :first))
    (is-tree '(share-h () a (share-v () b (share-h () d c))) (tree-to-end tree 'c :first))
    (is-tree '(share-h () a (share-v () (share-h () c d) b)) (tree-to-end tree 'b :first))))

;;; policy-position

(test policy-position-maps-each-policy
  (dolist (focused '(nil w))
    (is (eq :first (policy-position :first focused)))
    (is (eq :last (policy-position :last focused))))
  (is (equal '(:after w) (policy-position :after-focused 'w)))
  (is (eq :last (policy-position :after-focused nil))
      "with nothing focused, :after-focused falls back to :last"))

;;; entry-site

(test entry-site-enters-the-tiles-from-a-focused-tile
  (let ((tree (tree-of '(share-h () a b)))
        (floating (floating-list-of '((p)))))
    (multiple-value-bind (position site holder)
        (entry-site tree floating 'a '(a b) :after-focused nil)
      (is (eq tree site) "the tiles are the tree to enter")
      (is (equal '(:after a) position))
      (is (null holder) "the tiles need no holder"))))

(test entry-site-enters-the-floating-container-that-holds-the-focus
  (let* ((tree (tree-of '(share-h () a b)))
         (floating (floating-list-of '(((share-h () c d)))))
         (container (child-item (first floating))))
    (multiple-value-bind (position site holder)
        (entry-site tree floating 'c '(c) :after-focused nil)
      (is (eq container site))
      (is (equal '(:after c) position))
      (is (eq 'c holder) "the holder locates the floating container")
      (is (equal '(share-h () c x d)
                 (tree-form (tree-insert-run site (list (child 'x)) position)))))))

(test entry-site-makes-a-hinted-plain-float-a-container-of-itself-with-its-marks
  (let* ((tree (tree-of '(share-h () a b)))
         (floating (floating-list-of '((p :maximized :on)))))
    (multiple-value-bind (position site holder)
        (entry-site tree floating 'p '(p a) :after-focused (hint 'p :right))
      (is (eq 'share-h (container-rule site)))
      (is (equal '(p) (tree-windows site)))
      (is (equal '(:maximized :on) (occurrence-marks site '() 'p)))
      (is (equal '(:beside p :right) position))
      (is (eq 'p holder) "the holder locates the plain float")
      (let ((result (tree-insert-run site (list (child 'x)) position)))
        (is (equal '(p x) (tree-windows result)))
        (is (equal '(:maximized :on) (occurrence-marks result '() 'p)))))))

(test entry-site-floats-what-follows-a-plain-float-without-a-hint-for-it
  (let* ((tree (tree-of '(share-h () a b)))
         (floating (floating-list-of '((p :maximized :on)))))
    (multiple-value-bind (position site holder)
        (entry-site tree floating 'p '(p a) :after-focused (hint 'a :right))
      (is (eq :float position) "a hint on a tile lapses")
      (is (null site) "a plain float has no tree of its own to enter")
      (is (eq 'p holder) "the float it is placed by"))))

(test entry-site-enters-the-tiles-with-no-focus
  (let* ((tree (tree-of '(share-h () a b)))
         (floating (floating-list-of '((p)))))
    (multiple-value-bind (position site holder)
        (entry-site tree floating nil nil :after-focused (hint 'a :bottom))
      (is (eq tree site))
      (is (eq :last position) "without a focus the hint lapses")
      (is (null holder)))))

(test entry-site-enters-the-tiles-root-from-a-nested-tile
  (let ((tree (tree-of '(share-h () a (share-v () c d)))))
    (multiple-value-bind (position site holder)
        (entry-site tree '() 'c '(c a) :after-focused nil)
      (is (eq tree site) "a tile enters the tiles, not the container holding it")
      (is (equal '(:after c) position))
      (is (null holder)))))

(test entry-site-enters-a-floating-container-whose-window-the-hint-targets
  (let* ((floating (floating-list-of '(((share-h () c d)))))
         (container (child-item (first floating))))
    (multiple-value-bind (position site holder)
        (entry-site (tree-of '(share-h () a)) floating 'c '(c) :after-focused
                    (hint 'c :right))
      (is (eq container site) "the container is entered, not wrapped again")
      (is (equal '(:beside c :right) position))
      (is (eq 'c holder)))))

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

;;; tree-insert of a container (SL-018: what stands where it arrives)

(test tree-insert-a-container-last-adds-it-as-one-child-keeping-its-weights
  (let* ((tree (tree-of '(share-h () a b)))
         (container (tree-of '(share-v () (c 2) ((overlay () d e) 3))))
         (result (tree-insert tree container :last)))
    (is-tree '(share-h () a b (share-v () (c 2) ((overlay () d e) 3))) result)
    (is (eql 1 (child-weight (third (container-children result)))))))

(test tree-insert-a-container-after-a-window-follows-it-in-its-container
  (is-tree '(share-h () a (share-v () b (overlay () x y) c) d)
           (tree-insert (tree-of '(share-h () a (share-v () b c) d))
                        (tree-of '(overlay () x y))
                        '(:after b))))

(test tree-insert-a-container-beside-where-the-handler-gives-no-position-groups-it
  ;; overlay has no axis, so its beside handler answers nil
  (is-tree '(share-h () a (overlay () (share-h () b (share-v () x y)) c))
           (tree-insert (tree-of '(share-h () a (overlay () b c)))
                        (tree-of '(share-v () x y))
                        '(:beside b :right))))

(test a-transparent-container-holding-one-window-arrives-as-that-window
  (let* ((container (tree-set-marks (tree-of '(share-v () (x 5)))
                                    'x (constantly '(:fullscreen :on))))
         (result (tree-insert (tree-of '(share-h () a b)) container :last))
         (arrived (third (container-children result))))
    (is-tree '(share-h () a b x) result)
    (is (eql 1 (child-weight arrived)))
    (is-marks '(:fullscreen :on) (child-marks arrived))))

(test a-transparent-container-holding-one-container-arrives-as-the-inner-one
  (let* ((mint (counting-minter))
         (tree (stamped '(share-h () a b) mint))
         (container (stamped '(share-v () ((overlay () x y) 3)) mint)))
    (is-ids '(1 a b) tree)
    (is-ids '(2 (3 x y)) container)
    (let ((result (tree-insert tree container :last)))
      (is-tree '(share-h () a b (overlay () x y)) result)
      (is (eql 1 (child-weight (third (container-children result)))))
      ;; the outer container, id 2, is gone
      (is-ids '(1 a b (3 x y)) result))))

(test an-inserted-container-has-no-marks-and-its-windows-keep-theirs
  (let* ((container (tree-set-marks (tree-of '(overlay () x y))
                                    'x (constantly '(:maximized :on))))
         (result (tree-insert (tree-of '(share-h () a b)) container :last)))
    (is-tree '(share-h () a b (overlay () x y)) result)
    (is (marks-only-on-windows-p result))
    (is (null (child-marks (third (container-children result)))))
    (is-marks '(:maximized :on) (child-marks (tree-child result 'x)))))

(test a-one-child-container-with-an-opaque-rule-arrives-as-a-container
  (is-tree '(share-h () a b (overlay () x))
           (tree-insert (tree-of '(share-h () a b)) (tree-of '(overlay () x))
                        :last)))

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

(test tree-remove-windows-removes-a-nested-container-when-all-its-windows-go
  (with-rules ((op))
    (is-tree `(,op () a)
             (tree-remove-windows
              (tree-of `(,op () a (,op () (,op () b) c))) '(b c)))))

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

(test tree-swap-wraps-an-end-item-to-the-other-end
  (let ((tree (tree-of '(outer () a b c))))
    (is-tree '(outer () c a b) (tree-swap tree 'c :next))
    (is-tree '(outer () b c a) (tree-swap tree 'a :previous))))

(test tree-swap-acts-within-the-nested-container-holding-the-window
  (let ((tree (tree-of '(outer () x (inner () a b c)))))
    (is-tree '(outer () x (inner () a c b)) (tree-swap tree 'b :next))
    ;; a window at the end of its nested container wraps inside it
    (is-tree '(outer () x (inner () c a b)) (tree-swap tree 'c :next))))

(test tree-swap-moves-a-container-sibling-whole
  (is-tree '(outer () (inner () b c) a)
           (tree-swap (tree-of '(outer () a (inner () b c))) 'a :next)))

(test a-boundary-swap-wraps-in-its-own-container
  (is-tree '(outer () c a b) (tree-swap (tree-of '(outer () a b c)) 'c :next))
  (is-tree '(outer () b c a) (tree-swap (tree-of '(outer () a b c)) 'a :previous))
  (let ((tree (tree-of '(outer () x (inner () a b c)))))
    (is-tree '(outer () x (inner () c a b)) (tree-swap tree 'c :next))
    (is-tree '(outer () x (inner () b c a)) (tree-swap tree 'a :previous))))

;;; tree-to-end

(test tree-to-end-first-moves-the-window-to-first-place
  (let ((tree (tree-of '(outer () a b c))))
    (is-tree '(outer () c a b) (tree-to-end tree 'c :first))
    (is-tree '(outer () b a c) (tree-to-end tree 'b :first))))

(test tree-to-end-first-keeps-the-weight-with-the-window
  (is-tree '(outer () (b 2) a (c 3))
           (tree-to-end (tree-of '(outer () a (b 2) (c 3))) 'b :first)))

(test tree-to-end-first-of-the-first-child-swaps-it-with-the-second
  (is-tree '(outer () b a c) (tree-to-end (tree-of '(outer () a b c)) 'a :first)))

(test tree-to-end-first-twice-toggles-the-top-two
  (let* ((tree (tree-of '(outer () a b c)))
         (once (tree-to-end tree 'a :first))
         (twice (tree-to-end once 'b :first)))
    (is-tree '(outer () b a c) once)
    (is-tree '(outer () a b c) twice)))

(test tree-to-end-first-of-an-only-child-is-unchanged
  (is-tree '(outer () a) (tree-to-end (tree-of '(outer () a)) 'a :first)))

(test tree-to-end-first-acts-within-the-nested-container
  (is-tree '(outer () x (inner () c a b))
           (tree-to-end (tree-of '(outer () x (inner () a b c))) 'c :first)))

;;; the sibling swap wraps (DEC-160); to-end; rotate, mirror, equalise (DEC-161)

(test swap-moves-an-end-item-to-the-other-end-keeping-the-others-in-order
  (let ((tree (tree-of '(outer () a b c d))))
    (is-tree '(outer () d a b c) (tree-swap tree 'd :next))
    (is-tree '(outer () b c d a) (tree-swap tree 'a :previous))))

(test three-swap-nexts-return-a-three-child-container-to-its-first-order
  (let* ((tree (tree-of '(outer () a b c)))
         (once (tree-swap tree 'c :next))
         (twice (tree-swap once 'c :next))
         (thrice (tree-swap twice 'c :next)))
    (is-tree '(outer () c a b) once)
    (is-tree '(outer () a c b) twice)
    (is-tree '(outer () a b c) thrice)))

(test swap-carries-weights-with-the-children-at-the-ends
  (let ((tree (tree-of '(outer () (a 2) b (c 3)))))
    (is-tree '(outer () (c 3) (a 2) b) (tree-swap tree 'c :next))
    (is-tree '(outer () b (c 3) (a 2)) (tree-swap tree 'a :previous))))

(test swap-next-on-the-last-child-gives-the-order-of-one-rotate-next
  (let ((tree (tree-of '(outer () (a 2) b (c 3)))))
    (is-tree '(outer () (c 3) (a 2) b) (container-rotated tree :next))
    (is (tree-equal-p (container-rotated tree :next) (tree-swap tree 'c :next)))))

(test to-end-first-and-last-give-the-promote-and-demote-table
  (dolist (row '((b (outer () b a c) (outer () a c b))
                 (a (outer () b a c) (outer () b c a))
                 (c (outer () c a b) (outer () a c b))))
    (destructuring-bind (item promoted demoted) row
      (let ((tree (tree-of '(outer () a b c))))
        (is-tree promoted (tree-to-end tree item :first))
        (is-tree demoted (tree-to-end tree item :last))))))

(test to-end-keeps-weights-with-the-children
  (let ((tree (tree-of '(outer () a (b 2) (c 3)))))
    (is-tree '(outer () (c 3) a (b 2)) (tree-to-end tree 'c :first))
    (is-tree '(outer () (b 2) (c 3) a) (tree-to-end tree 'a :last))))

(test to-end-acts-within-the-nested-container
  (is-tree '(outer () x (inner () a c b))
           (tree-to-end (tree-of '(outer () x (inner () a b c))) 'b :last)))

(test one-press-of-rotate-and-mirror-moves-each-child-with-its-weight
  (let ((container (tree-of '(outer () a (b 2) (c 3)))))
    (is-tree '(outer () (c 3) a (b 2)) (container-rotated container :next))
    (is-tree '(outer () (b 2) (c 3) a) (container-rotated container :previous))
    (is-tree '(outer () (c 3) (b 2) a) (container-mirrored container))))

(test rotate-and-mirror-undo-themselves
  (let* ((form '(outer () a (b 2) (c 3)))
         (container (tree-of form)))
    (is-tree form (container-rotated (container-rotated container :next) :previous))
    (is-tree form (container-rotated (container-rotated container :previous) :next))
    (is-tree form (container-rotated
                   (container-rotated (container-rotated container :next) :next) :next))
    (is-tree form (container-mirrored (container-mirrored container)))))

(test equalise-makes-the-plans-extents-equal
  (let ((container (tree-of '(share-h () a (b 2) (c 3)))))
    (is-plan '((a 10 20 20 60) (b 30 20 40 60) (c 70 20 60 60))
             (evaluated-plan container))
    (is-plan '((a 10 20 40 60) (b 50 20 40 60) (c 90 20 40 60))
             (evaluated-plan (container-equalised container)))))

(test equalise-leaves-a-child-containers-children-alone
  (is-tree '(share-h () a (share-v () (b 2) c))
           (container-equalised (tree-of '(share-h () (a 2) ((share-v () (b 2) c) 3))))))

(test equalise-in-a-master-stack-evens-the-stack-and-keeps-the-masters-width
  (let* ((container (tree-of '(master-stack (:ratio 1/3 :left-max 0) m (s1 2) (s2 3))))
         (equalised (container-equalised container)))
    (flet ((rect-of (container window)
             (placement-rect (plan-placement (evaluated-plan container) window))))
      (is (/= (rect-height (rect-of container 's1)) (rect-height (rect-of container 's2))))
      (is (= (rect-height (rect-of equalised 's1)) (rect-height (rect-of equalised 's2))))
      (is (= (rect-width (rect-of container 'm)) (rect-width (rect-of equalised 'm)))))
    (is (equal '(:ratio 1/3 :left-max 0) (stored-rule-params equalised)))))

(test a-one-child-container-is-unchanged-by-each-ordering-edit
  (let ((tree (tree-of '(outer () a))))
    (is (eq tree (tree-swap tree 'a :next)))
    (is (eq tree (tree-swap tree 'a :previous)))
    (is (eq tree (tree-to-end tree 'a :first)))
    (is (eq tree (tree-to-end tree 'a :last)))
    (is (eq tree (container-rotated tree :next)))
    (is (eq tree (container-rotated tree :previous)))
    (is (eq tree (container-mirrored tree)))))

(test equalise-of-an-equal-container-is-unchanged
  (let ((tree (tree-of '(outer () a (inner () (b 2) c) d))))
    (is (eq tree (container-equalised tree)))))

(test an-equalised-container-keeps-its-childrens-widths
  (is-tree '(outer () (a 1 1/5) (b 1 1/3) ((inner () c d) 1 2/3) e)
           (container-equalised
            (tree-of '(outer () (a 2 1/5) (b 3 1/3) ((inner () c d) 4 2/3) (e 5)))))
  ;; with every weight 1 already, only the widths are left, and it is the tree
  (let ((tree (tree-of '(outer () (a 1 1/5) (b 1 1/3) (c 1)))))
    (is (eq tree (container-equalised tree)))))

(test swap-and-to-end-move-a-container-among-its-siblings-whole
  (let* ((tree (tree-of '(outer () a ((inner () (b 2) c) 3) d)))
         (inner (nested-item tree 1)))
    (is-tree '(outer () a d ((inner () (b 2) c) 3)) (tree-swap tree inner :next))
    (is-tree '(outer () ((inner () (b 2) c) 3) a d) (tree-swap tree inner :previous))
    (is-tree '(outer () ((inner () (b 2) c) 3) a d) (tree-to-end tree inner :first))
    (is-tree '(outer () a d ((inner () (b 2) c) 3)) (tree-to-end tree inner :last))))

(test swap-and-to-end-given-the-root-return-the-tree
  (let ((tree (tree-of '(outer () a (inner () b c)))))
    (is (eq tree (tree-swap tree tree :next)))
    (is (eq tree (tree-swap tree tree :previous)))
    (is (eq tree (tree-to-end tree tree :first)))
    (is (eq tree (tree-to-end tree tree :last)))))

;;; tree-sibling

(test tree-sibling-wraps-both-ways
  (let* ((tree (tree-of '(outer () a (inner () b c) d)))
         (inner (nested-item tree 1)))
    (is (eq inner (tree-sibling tree 'a :next)))
    (is (eq 'd (tree-sibling tree inner :next)))
    (is (eq 'a (tree-sibling tree 'd :next)))
    (is (eq 'd (tree-sibling tree 'a :previous)))
    (is (eq 'a (tree-sibling tree inner :previous)))
    (is (eq 'c (tree-sibling tree 'b :next)))
    (is (eq 'b (tree-sibling tree 'c :next)))
    (is (eq 'c (tree-sibling tree 'b :previous)))))

(test tree-sibling-is-nil-for-the-root-an-absent-item-and-an-only-child
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (is (null (tree-sibling tree tree :next)))
    (is (null (tree-sibling tree 'absent :next)))
    (is (null (tree-sibling tree 'b :next)))
    (is (null (tree-sibling tree 'b :previous)))
    (is (null (tree-sibling (tree-of '(outer () a)) 'a :next)))))

;;; tree-set-rule

(test tree-set-rule-keeps-params-children-and-weights
  ;; the params are stored under the old rule's key and stay there, so the
  ;; switch keeps them though the new rule reads none of them
  (let* ((tree (tree-of '(outer (:ratio 3/5) (a 2) b)))
         (switched (tree-set-rule tree :root 'stack)))
    (is (eq 'stack (container-rule switched)))
    (is (equal (container-params tree) (container-params switched))
        "the rule switch lost the params")
    (is (equal '(:outer (:ratio 3/5)) (container-params switched)))
    (is-tree '(stack () (a 2) b) switched)))

(test tree-set-rule-addresses-the-root-for-root-target-and-the-holder-otherwise
  (let ((tree (tree-of '(outer () a (inner (:k 1) b (c 2))))))
    (is-tree '(stack () a (inner (:k 1) b (c 2))) (tree-set-rule tree :root 'stack))
    (is-tree '(stack () a (inner (:k 1) b (c 2))) (tree-set-rule tree 'a 'stack))
    ;; the inner container's params are keyed by its old rule and stay put
    (let* ((inner (tree-container-of tree 'c))
           (switched (tree-set-rule tree 'c 'stack)))
      (is-tree '(outer () a (stack () b (c 2))) switched)
      (is (equal (container-params inner) (container-params (tree-container-of switched 'c)))
          "the rule switch lost the inner container's params")
      (is (equal '(:inner (:k 1)) (container-params (tree-container-of switched 'c)))))))

(test tree-set-rule-works-on-an-empty-root
  (is-tree '(stack ()) (tree-set-rule (tree-of '(outer ())) :root 'stack)))

(test tree-set-rule-to-the-current-rule-returns-its-input
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (is (eq tree (tree-set-rule tree :root 'outer)))
    (is (eq tree (tree-set-rule tree 'b 'inner)))))

(test a-rule-cycled-away-and-back-keeps-widths-weights-and-params
  (let* ((form '(run-h (:width 1/3 :widths (1/5 1/2) :margin 4)
                 (a 2 1/5) ((share-v () b c) 3 2/3) (d 1 1/2)))
         (start (tree-of form))
         (cycled start))
    (dolist (rule '(master-stack share-h share-v overlay tabbed accordion))
      (setf cycled (tree-set-rule cycled :root rule))
      (is (equal (mapcar #'child-form (container-children start))
                 (mapcar #'child-form (container-children cycled)))
          "~S changed the children" rule))
    (setf cycled (tree-set-rule cycled :root 'run-h))
    (is-true (tree-equal-p start cycled))
    (is-tree form cycled)))

;;; tree-set-param

(test tree-set-param-sets-a-param-on-the-root-for-root-target
  (let ((result (tree-set-param (tree-of '(outer () a b)) :root :ratio 1/2)))
    (is (eql 1/2 (getf (stored-rule-params result) :ratio)))
    (is (equal '(a b) (tree-windows result)))))

(test tree-set-param-addresses-the-container-holding-the-window
  (let ((result (tree-set-param (tree-of '(outer () a (inner () b c))) 'c :side :left)))
    (is-tree '(outer () a (inner (:side :left) b c)) result)))

(test tree-set-param-converts-a-float-to-a-rational
  (let ((result (tree-set-param (tree-of '(outer ())) :root :ratio 0.25)))
    (is (eql 1/4 (getf (stored-rule-params result) :ratio))))
  (is (eql 2 (getf (stored-rule-params
                    (tree-set-param (tree-of '(outer ())) :root :n 2.0))
                   :n))))

(test tree-set-param-replaces-an-existing-key-and-keeps-the-rest
  (let ((params (stored-rule-params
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
                        (lambda (tree) (tree-to-end tree 'absent :first))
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

(test side-ordered-puts-the-item-before-the-incumbent-on-the-near-sides
  (dolist (side '(:left :top))
    (is (equal '(item incumbent) (side-ordered side 'item 'incumbent))))
  (dolist (side '(:right :bottom))
    (is (equal '(incumbent item) (side-ordered side 'item 'incumbent)))))

;;; group-children: the shared core of the hint and tree-group

(defun grouped-forms (children incumbent members rule)
  "The child forms of (GROUP-CHILDREN CHILDREN INCUMBENT MEMBERS RULE)."
  (mapcar #'child-form (group-children children incumbent members rule)))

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

(test group-children-a-member-from-elsewhere-has-weight-one-and-the-incumbent-too
  ;; weights table, row 3: the incumbent is the only sibling, so it drops to 1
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

(test group-children-an-incumbent-alone-keeps-its-weight-in-the-parent-only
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

(test group-children-takes-the-incumbents-place-and-leaves-the-rest-as-they-were
  (let* ((children (children-of-weights 'a 1 'b 1 'c 1 'd 1))
         (b (second children)) (d (fourth children))
         (result (group-children children d (list d b) 'share-v)))
    ;; the incumbent's place: d's, with b gone
    (is (equal '(a c ((share-v () d b) 2)) (mapcar #'child-form result)))
    (is (eq (first children) (first result)))
    (is (eq (third children) (second result)))
    (is (container-p (child-item (third result))))
    (is (null (container-params (child-item (third result)))))))

(test a-sole-sibling-keeps-its-width-in-its-group
  (let ((a (child 'a 2 nil 1/3))
        (b (child 'b 3 nil 1/4))
        (x (child 'x 4 nil 1/2)))
    ;; the newcomer starts at weight 1 with none; the group takes a's
    (is (equal '(((share-v () (a 1 1/3) x) 2 1/3) (b 3 1/4))
               (grouped-forms (list a b) a (list a x) 'share-v)))))

(test a-group-of-an-implicit-column-has-no-width
  (let ((a (child 'a 2))
        (b (child 'b 3 nil 1/3)))
    (is (equal '(((share-v () (a 2) (b 3 1/3)) 5))
               (grouped-forms (list a b) a (list a b) 'share-v)))))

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
  (with-master-left
    (let ((tree (named-tree :master-stack)))
      (is-tree '(master-stack () m x s1 s2 s3) (tree-insert tree 'x '(:beside m :right)))
      (is-tree '(master-stack () (share-v () m x) s1 s2 s3)
               (tree-insert tree 'x '(:beside m :bottom)))
      (is-tree '(master-stack () m (share-h () x s1) s2 s3)
               (tree-insert tree 'x '(:beside s1 :left)))
      (is-tree '(master-stack () m s1 s2 x s3)
               (tree-insert tree 'x '(:beside s2 :bottom))))))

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

(test a-split-columns-group-takes-its-width
  (with-column-rule ('share-v)
    (let* ((strip '(run-h () (a 1 1/5) (b 2 2/3) (c 1 1/4)))
           (split (tree-insert (tree-of strip) 'x '(:beside b :bottom)))
           (group (nested-item split 1)))
      (is-tree '(run-h () (a 1 1/5) ((share-v () (b 1 2/3) x) 2 2/3) (c 1 1/4)) split)
      (is-tree strip (tree-remove-windows split '(x)))
      ;; the group's own width, set or cleared in between, is the column's after
      (is-tree '(run-h () (a 1 1/5) (b 2 1/2) (c 1 1/4))
               (tree-remove-windows (tree-with-width split group 1/2) '(x)))
      (is-tree '(run-h () (a 1 1/5) (b 2) (c 1 1/4))
               (tree-remove-windows (tree-with-width split group nil) '(x))))))

;;; The column rule (SL-046)

(defun made-rule (params)
  "A test cross-rule: the rule PARAMS names with :MADE."
  (getf params :made))

(test a-strip-makes-its-columns-by-the-column-rule
  (with-column-rule ('share-v)
    (let ((tree (tree-of '(run-h (:column-rule tabbed) a b))))
      (is-tree '(run-h (:column-rule tabbed) (tabbed () a x) b)
               (tree-insert tree 'x '(:beside a :bottom)))
      (is-tree '(run-h (:column-rule tabbed) (tabbed () x a) b)
               (tree-insert tree 'x '(:beside a :top))))
    (let* ((tree (tree-of '(run-h (:column-rule tabbed) (share-v () a b) c)))
           (column (tree-container-of tree 'a)))
      (is-tree '(run-h (:column-rule tabbed) (tabbed () x (share-v () a b)) c)
               (tree-insert tree 'x (list :beside column :top)))
      (is-tree '(run-h (:column-rule tabbed) x (share-v () a b) c)
               (tree-insert tree 'x (list :beside column :left)))
      (is-tree '(run-h (:column-rule tabbed) (share-v () a b) x c)
               (tree-insert tree 'x (list :beside column :right))))
    (with-column-rule ('accordion)
      (is-tree '(run-h () (accordion () a x) b)
               (tree-insert (tree-of '(run-h () a b)) 'x '(:beside a :bottom))))
    (with-column-rule ('tabbed)
      (is-tree '(run-h () (tabbed () a x) b)
               (tree-insert (tree-of '(run-h () a b)) 'x '(:beside a :bottom)))
      (is-tree '(run-h (:column-rule nil) (share-v () a x) b)
               (tree-insert (tree-of '(run-h (:column-rule nil) a b))
                            'x '(:beside a :bottom))))
    (with-column-rule ('tabbed)
      (let* ((first (tree-insert (tree-of '(run-h () a b c))
                                 'x '(:beside a :bottom)))
             (changed (tree-set-param first :root :column-rule 'share-v)))
        (is-tree '(run-h () (tabbed () a x) b c) first)
        (with-column-rule ('accordion)
          (is-tree '(run-h (:column-rule share-v) (tabbed () a x) (share-v () b y) c)
                   (tree-insert changed 'y '(:beside b :bottom))))))
    (let* ((tree (tree-set-param (tree-of '(run-h () a b))
                                 :root :column-rule 'tabbed))
           (there (tree-set-rule tree :root 'share-h))
           (back (tree-set-rule there :root 'run-h)))
      (is-tree '(run-h (:column-rule tabbed) (tabbed () a x) b)
               (tree-insert back 'x '(:beside a :bottom))))))

(test a-root-only-column-rule-gives-share-v
  (with-column-rule ('share-v)
    (multiple-value-bind (warnings result)
        (warnings-from
         (lambda ()
           (tree-insert (tree-of '(run-h (:column-rule run-h) a b))
                        'x '(:beside a :bottom))))
      (is (null warnings) "a root-only column rule warned: ~S" warnings)
      (is-tree '(run-h (:column-rule run-h) (share-v () a x) b) result)))
  (with-column-rule ('run-h)
    (multiple-value-bind (warnings result)
        (warnings-from
         (lambda ()
           (tree-insert (tree-of '(run-h () a b)) 'x '(:beside a :bottom))))
      (is (null warnings) "a root-only column rule warned: ~S" warnings)
      (is-tree '(run-h () (share-v () a x) b) result))))

(test a-rule-of-its-own-decides-what-is-made-beside-its-children
  (with-rules ((own))
    (with-rule-traits ((own :axis :horizontal :cross-rule 'made-rule))
      (with-column-rule ('accordion)
        (is-tree `(,own (:made overlay) (overlay () a x) b)
                 (tree-insert (tree-of `(,own (:made overlay) a b))
                              'x '(:beside a :bottom))))))
  (with-rule-traits (('run-h :axis :horizontal :root-only-p t :cross-rule nil))
    (with-column-rule ('tabbed)
      (is-tree '(run-h (:column-rule tabbed) (share-v () a x) b)
               (tree-insert (tree-of '(run-h (:column-rule tabbed) a b))
                            'x '(:beside a :bottom))))))

(test group-and-a-split-inside-a-column-ignore-the-column-rule
  (with-column-rule ('tabbed)
    (let ((tree (tree-of '(run-h (:column-rule tabbed) (share-v () a b) c))))
      (is-tree '(run-h (:column-rule tabbed) (share-v () (share-h () a x) b) c)
               (tree-insert tree 'x '(:beside a :right))))
    (is-tree '(run-h (:column-rule tabbed) (overlay () a c) b)
             (tree-group (tree-of '(run-h (:column-rule tabbed) a b c))
                         'a '(a c) 'overlay))))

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
  "The design's table of tree-group: (FORM INCUMBENT MEMBERS RULE EXPECTED),
EXPECTED a result literal or :UNCHANGED for the input itself.")

(defun check-group (form incumbent members rule expected)
  "Check (TREE-GROUP (TREE-OF FORM) INCUMBENT MEMBERS RULE) against EXPECTED: a
result literal, or :UNCHANGED for the very tree it was given."
  (let* ((tree (tree-of form))
         (result (tree-group tree incumbent members rule)))
    (if (eq expected :unchanged)
        (is (eq tree result) "grouping ~S in ~S under ~S gave ~S, not its input"
            members form rule (tree-form result))
        (is (equal expected (tree-form result))
            "grouping ~S in ~S under ~S: expected ~S, got ~S"
            members form rule expected (tree-form result)))))

(test tree-group-follows-the-design-table
  (dolist (row *tree-group-rows*)
    (apply #'check-group row)))

(test tree-group-of-an-absent-incumbent-is-unchanged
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

(test tree-group-signals-a-type-error-for-nil-and-for-root-as-the-incumbent
  (let ((tree (named-tree :flat-row)))
    (dolist (incumbent (list nil :root))
      (signals type-error
          (tree-group tree incumbent (list incumbent 'a) 'share-v)))))

(test tree-group-signals-an-error-for-members-without-the-incumbent
  (let ((tree (named-tree :flat-row)))
    (signals simple-error (tree-group tree 'b '(a c) 'share-v))
    (signals simple-error (tree-group tree 'b '() 'share-v))
    ;; checked before the incumbent is looked for
    (signals simple-error (tree-group tree 'absent '(a b) 'share-v))))

(test tree-group-signals-an-error-for-a-repeated-member
  (let ((tree (named-tree :flat-row)))
    (signals simple-error (tree-group tree 'a '(a b a) 'share-v))
    (signals simple-error (tree-group tree 'a '(a b b) 'share-v))
    (signals simple-error (tree-group tree 'a '(a absent absent) 'share-v))))

(test tree-group-signals-an-error-for-a-member-inside-another
  (let* ((tree (tree-of '(share-h () a (share-v () b (share-h () c d)))))
         (column (tree-container-of tree 'b))
         (row (tree-container-of tree 'c)))
    (signals simple-error (tree-group tree 'a (list 'a column 'b) 'tabbed))
    ;; at any depth, in any order
    (signals simple-error (tree-group tree 'a (list 'a 'd column) 'tabbed))
    ;; the incumbent, a container, inside another
    (signals simple-error (tree-group tree row (list row column) 'tabbed))
    (is (equal '(share-h () (tabbed () a (share-h () c d) b))
               (item-form (tree-group tree 'a (list 'a row 'b) 'tabbed)))
        "a container and a window beside it are no such pair")))

(test tree-group-makes-a-group-with-no-params
  ;; the order differs, so the edit goes ahead: the old container's ratio is
  ;; not carried over
  (let ((result (tree-group (tree-of '(share-h () a (master-stack (:ratio 2/3) b c)))
                            'b '(c b) 'master-stack)))
    (is-tree '(share-h () a (master-stack () c b)) result)))

(test tree-group-keeps-the-weights-of-siblings-and-the-groups-place
  (check-group '(share-h () (a 2) b c) 'a '(a b) 'share-v
               '(share-h () ((share-v () (a 2) b) 3) c))
  ;; a member from another container: the incumbent drops to weight 1, the
  ;; emptied column collapses into its remaining window
  (check-group '(share-h () (a 2) (share-v () b c) d) 'a '(a b) 'share-h
               '(share-h () ((share-h () a b) 2) c d)))

(test tree-group-under-a-weightless-rule-lets-no-weight-in
  ;; the parent shows no weights, so the group stands in for the incumbent
  ;; alone and its members start even (ISS-062)
  (with-rules ((blind :weightless-p t) (group))
    (check-group `(,blind () (a 2) (b 3) c) 'a '(a b) group
                 `(,blind () ((,group () a b) 2) c))
    (check-group `(,blind () (a 2) (b 3) c) 'b '(a b) group
                 `(,blind () ((,group () a b) 3) c)))
  (dolist (rule '(run-h tabbed overlay accordion))
    (check-group `(,rule () (a 2) b c) 'a '(a b) 'share-v
                 `(,rule () ((share-v () a b) 2) c))))

(test grouping-and-leaving-over-and-over-in-a-strip-keeps-every-weight-at-one
  (let ((tree (tree-of '(run-h () a b c))))
    (loop repeat 3
          do (setf tree (tree-group tree 'c '(b c) 'share-v))
             (is-tree '(run-h () a (share-v () b c)) tree)
             (setf tree (tree-move tree 'b :left))
             (is-tree '(run-h () a b c) tree))))

;;; A master-stack shows every weight but its master's (ISS-063)

(test tree-group-with-the-master-lets-no-weight-in
  (check-group '(master-stack () (m 3) (a 2) b) 'm '(m a) 'share-v
               '(master-stack () ((share-v () m a) 3) b))
  ;; from the stack's side: a becomes the master, and the group keeps b's share
  (check-group '(master-stack () (m 3) a (b 2)) 'b '(m b) 'share-v
               '(master-stack () a ((share-v () m b) 2)))
  ;; the master is the first open child
  (check-group '(master-stack () (:minimised x) (m 3) (a 2) b) 'a '(m a) 'share-v
               '(master-stack () (:minimised x) ((share-v () m a) 2) b)))

(test tree-group-of-stack-windows-keeps-their-weights
  (check-group '(master-stack () m (a 2) b c) 'a '(a b) 'share-h
               '(master-stack () m ((share-h () (a 2) b) 3) c))
  ;; with nothing open there is no master, and every bar is in one column
  (check-group '(master-stack () (:minimised a) (:minimised b) (:minimised c))
               'a '(a b) 'share-v
               '(master-stack () ((share-v () (:minimised a) (:minimised b)) 2)
                 (:minimised c))))

(test grouping-with-the-master-and-leaving-over-and-over-keeps-every-weight-at-one
  (with-master-left
    (let ((tree (tree-of '(master-stack () m a b))))
      (loop repeat 3
            do (setf tree (tree-group tree 'm '(m a) 'share-v))
               (is-tree '(master-stack () (share-v () m a) b) tree)
               (setf tree (tree-move tree 'a :right))
               (is-tree '(master-stack () m a b) tree)))))

(test tree-group-prunes-a-container-its-members-leave-empty
  (check-group '(outer () a (inner () b) c) 'a '(a b) 'share-v
               '(outer () (share-v () a b) c)))

(test tree-group-shares-the-subtrees-it-does-not-touch
  (let* ((tree (tree-of '(outer () a b (left () p q))))
         (result (tree-group tree 'a '(a b) 'share-v)))
    (is-tree '(outer () ((share-v () a b) 2) (left () p q)) result)
    (is (eq (nested-item tree 2) (nested-item result 1)))))

;;; tree-rename and tree-group's group (design § Naming the fresh container):
;;; the function that makes a container names it

(defun uninterned-token-ids (tree)
  "The uninterned symbols among TREE's container ids: the token TREE-GROUP names
its new container with, when one is left in the tree."
  (let ((tokens '()))
    (labels ((walk (form)
               (when (consp form)
                 (let ((id (first form)))
                   (when (and (symbolp id) (null (symbol-package id)))
                     (push id tokens)))
                 (mapc #'walk (rest form)))))
      (walk (id-form tree)))
    tokens))

(defun in-tree-p (tree item)
  "True when ITEM is an object of TREE."
  (eq tree (car (last (lineage tree item)))))

(test tree-rename-gives-a-container-a-new-id
  (let ((tree (stamped '(share-h () a (share-v (:ratio 2/3) b c)))))
    (multiple-value-bind (result container) (orrery.model::tree-rename tree 2 "x")
      (is (not (eq tree result)))
      (is (equal "x" (container-id container)))
      (is (eq container (find-container result "x")))
      (is (null (find-container result 2)) "the old id survived the rename")
      ;; CONTAINER is the object as it stands in the returned tree
      (is (in-tree-p result container))
      (is (eq container (item-in-tree result container)))
      ;; nothing else of it changed
      (is-tree '(share-v (:ratio 2/3) b c) container)
      (is-ids '(1 a ("x" b c)) result))))

(test tree-rename-of-an-unknown-id-answers-the-tree-and-nil
  (let ((tree (stamped '(share-h () a (share-v () b c)))))
    (dolist (id (list 99 "absent"))
      (multiple-value-bind (result container)
          (orrery.model::tree-rename tree id "x")
        (is (eq tree result) "renaming id ~S changed the tree" id)
        (is (null container) "renaming id ~S answered a container" id)))))

(test tree-group-answers-the-group-it-made
  (let ((tree (tree-of '(share-h () a b c))))
    (multiple-value-bind (result group) (tree-group tree 'b '(a b) 'share-v)
      (is-tree '(share-h () ((share-v () a b) 2) c) result)
      (is (container-p group))
      (is (null (container-id group)) "a group with no id asked for took one")
      ;; GROUP is the object of the returned tree, holding the members
      (is (in-tree-p result group))
      (is (eq group (tree-container-of result 'a)))
      (is (equal '(a b) (mapcar #'child-item (container-children group)))))))

(test tree-group-carries-the-id-it-is-given
  (let ((tree (stamped '(share-h () a b c))))
    (multiple-value-bind (result group)
        (tree-group tree 'b '(a b) 'share-v :id "g")
      (is (equal "g" (container-id group)))
      (is (eq group (find-container result "g")))
      (is (in-tree-p result group))
      (is-tree '(share-v () a b) group)
      (is-ids '(1 ("g" a b) c) result))))

(test tree-group-names-its-group-when-normalisation-collapses-its-parent
  ;; the group's parent, the transparent share-v, is left with the group alone
  ;; and collapses into it: the group takes its place.
  (let ((tree (stamped '(share-h () a (share-v () b c) d))))
    (multiple-value-bind (result group)
        (tree-group tree 'b '(b c) 'overlay :id "g")
      (is-tree '(share-h () a (overlay () b c) d) result)
      (is (container-p group))
      (is (equal "g" (container-id group)))
      (is (eq group (find-container result "g")))
      (is (in-tree-p result group))
      (is (equal '(b c) (mapcar #'child-item (container-children group)))))))

(test tree-group-answers-no-group-when-the-tree-is-unchanged
  (with-rules ((tr :transparent-p t))
    ;; already grouped: a transparent container over exactly its children
    (let ((tree (tree-of `(share-h () a (,tr () b c)))))
      (multiple-value-bind (result group) (tree-group tree 'b '(b c) tr)
        (is (eq tree result))
        (is (null group)))))
  ;; the incumbent is absent
  (let ((tree (tree-of '(share-h () a b))))
    (multiple-value-bind (result group)
        (tree-group tree 'absent '(absent a) 'share-v :id "g")
      (is (eq tree result))
      (is (null group)))))

(test tree-group-answers-no-group-when-normalisation-dissolves-it
  ;; a transparent rule left with one member: normalisation prunes the empty
  ;; member, then collapses the group into the survivor, so no group survives
  (with-rules ((tr :transparent-p t))
    (let* ((tree (tree-of `(share-h () (,tr ()) a b)))
           (empty (child-item (first (container-children tree)))))
      (multiple-value-bind (result group)
          (tree-group tree 'a (list 'a empty) tr :id "g")
        (is (not (eq tree result)) "grouping changed nothing")
        (is-tree '(share-h () (a 2) b) result)
        (is (null group) "a dissolved group was answered")))))

(test tree-group-leaves-no-token-id-in-the-tree
  (flet ((check (result)
           (is (null (uninterned-token-ids result))
               "a token id survived in ~S" (tree-form result))))
    (check (tree-group (tree-of '(share-h () a b c)) 'b '(a b) 'share-v))
    (check (tree-group (tree-of '(share-h () a b c)) 'b '(a b) 'share-v :id "g"))
    (check (tree-group (stamped '(share-h () a b c) (counting-minter))
                       'b '(a b) 'share-v))
    (with-rules ((tr :transparent-p t))
      (let* ((tree (tree-of `(share-h () (,tr ()) a b)))
             (empty (child-item (first (container-children tree)))))
        (check (tree-group tree 'a (list 'a empty) tr :id "g"))))))

;;; tree-unwrap: a container's children take its place (IMP-121)

(test tree-unwrap-splices-weighted-children-in-order-among-their-new-siblings
  (let* ((tree (tree-of '(share-h () a ((share-v () (b 2) c ((inner () r s) 1/2)) 3) d)))
         (column (tree-container-of tree 'b)))
    (is-tree '(share-h () a (b 2) c ((inner () r s) 1/2) d)
             (tree-unwrap tree column))))

(test tree-unwrap-keeps-the-ancestors-of-a-nested-container
  (let* ((tree (tree-of '(share-h () a ((share-v () m (inner () b c)) 3) d)))
         (inner (tree-container-of tree 'b)))
    (is-tree '(share-h () a ((share-v () m b c) 3) d) (tree-unwrap tree inner))))

(test tree-unwrap-keeps-each-childs-marks
  (let* ((tree (marked-tree '(share-h () a ((share-v () b c) 3) d)))
         (column (tree-container-of tree 'b))
         (result (tree-unwrap tree column)))
    (is-tree '(share-h () a b c d) result)
    (dolist (window '(a b c d))
      (is-marks (child-marks (tree-child tree window))
                (child-marks (tree-child result window))))))

(test tree-unwrap-normalises-the-tree-it-answers
  (let* ((tree (tree-of '(share-h () a ((share-v () (tabbed () b)) 3) c)))
         (tabs (tree-container-of tree 'b)))
    (is-tree '(share-h () a (b 3) c) (tree-unwrap tree tabs))))

(test tree-unwrap-of-the-root-or-an-absent-container-changes-nothing
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (absent (container 'overlay :children (list (child 'z)))))
    (multiple-value-bind (result stop) (tree-unwrap tree tree)
      (is (eq tree result) "unwrapping the root rebuilt it")
      (is (eq :root stop)))
    (multiple-value-bind (result stop) (tree-unwrap tree absent)
      (is (eq tree result) "an absent container changed the tree")
      (is (eq :absent stop)))))

;;; tree-unwrap-spread: children weighted to what their container weighed
;;; (IMP-141)

(test tree-unwrap-spread-scales-children-to-what-their-container-weighs
  ;; the column weighs 6 in the row and its children 3 between them: each
  ;; spreads to twice its weight
  (let* ((tree (tree-of '(share-h () a ((share-v () (b 2) (c 1)) 6) d)))
         (column (tree-container-of tree 'b)))
    (is-tree '(share-h () a (b 4) (c 2) d) (tree-unwrap-spread tree column))))

(test tree-unwrap-spread-is-exact
  (let* ((tree (tree-of '(share-h () a ((share-v () (b 2) (c 3)) 1) d)))
         (column (tree-container-of tree 'b)))
    (is-tree '(share-h () a (b 2/5) (c 3/5) d) (tree-unwrap-spread tree column))))

(test tree-unwrap-spread-leaves-children-that-already-weigh-their-container
  (let* ((tree (tree-of '(share-h () a ((share-v () (b 2) (c 1)) 3) d)))
         (column (tree-container-of tree 'b)))
    (is-tree '(share-h () a (b 2) c d) (tree-unwrap-spread tree column))))

(test tree-unwrap-spread-of-the-root-or-an-absent-container-answers-tree-unwraps
  (let* ((tree (tree-of '(share-h () a ((share-v () b c) 3))))
         (absent (container 'overlay :children (list (child 'z)))))
    (multiple-value-bind (result stop) (tree-unwrap-spread tree tree)
      (is (eq tree result))
      (is (eq :root stop)))
    (multiple-value-bind (result stop) (tree-unwrap-spread tree absent)
      (is (eq tree result))
      (is (eq :absent stop)))))

;;; tree-insert-run: children arriving together (IMP-141)

(test tree-insert-run-inserts-children-in-order-at-the-tree-position
  (let ((tree (tree-of '(share-h () a d))))
    (is-tree '(share-h () a b c d)
             (tree-insert-run tree (list (child 'b) (child 'c)) '(:after a)))
    (is-tree '(share-h () a d b c)
             (tree-insert-run tree (list (child 'b) (child 'c)) :last))))

(test tree-insert-run-gives-each-child-weight-one-and-keeps-its-marks
  (let* ((tree (tree-of '(share-h () a (d 3))))
         (result (tree-insert-run tree
                                  (list (child 'b 5 '(:maximized :on))
                                        (child 'c 1/2))
                                  :last)))
    (is-tree '(share-h () a (d 3) b c) result)
    (is-marks '(:maximized :on) (child-marks (tree-child result 'b)))
    (is (= 1 (child-weight (tree-child result 'b))))
    (is (= 1 (child-weight (tree-child result 'c))))))

(test tree-insert-run-with-no-children-changes-nothing
  (let ((tree (tree-of '(share-h () a b))))
    (is (eq tree (tree-insert-run tree '() :last)))))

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

;;; :first-in-focused (SL-019 PHASE-05)

(defun master-after-insert (form focused)
  "The master of the master-stack literal FORM after a window x is inserted
under :first-in-focused with FOCUSED focused."
  (let ((tree (tree-insert (tree-of form) 'x (policy-position :first-in-focused focused))))
    (second (columns-of (tree-form tree)))))

(test first-in-focused-makes-the-newcomer-the-master
  (dolist (focused '(m l1 l2 r1))
    (is (eq 'x (master-after-insert (columns '(l1 l2) 'm '(r1)) focused))
        "focus on ~A" focused))
  (is (eq 'x (master-after-insert (columns '() 'm '(s1 s2)) 's2))
      "a stack window of the default layout"))

(test first-in-focused-in-a-nested-container-goes-first-in-the-inner-one
  (is-tree '(share-h () a (share-v () x b c) d)
           (tree-insert (tree-of '(share-h () a (share-v () b c) d)) 'x
                        (policy-position :first-in-focused 'c))))

(test first-in-focused-with-no-recent-tile-falls-back-to-first
  (is (eq :first (policy-position :first-in-focused nil)))
  (is-tree '(outer () x)
           (tree-insert (tree-of '(outer ())) 'x (policy-position :first-in-focused nil)))
  (is-tree '(outer () x a b)
           (tree-insert (tree-of '(outer () a b)) 'x (policy-position :first-in-focused nil))))

(test first-in-focused-gives-way-to-a-hint-on-the-recent-tile
  (let ((position (policy-position :first-in-focused 'b (hint 'b :right))))
    (is (equal '(:beside b :right) position))
    (is-tree '(share-h () a b x c)
             (tree-insert (tree-of '(share-h () a b c)) 'x position))))

(test first-in-an-absent-window-goes-last
  (is-tree '(outer () a (inner () b) x)
           (tree-insert (tree-of '(outer () a (inner () b))) 'x '(:first-in absent))))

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

;;; identity across versions: same-item-p, item-in-tree (design § The two new
;;; functions): asking "the same item?" of two items of different versions

(test same-item-p-follows-the-design-table
  (flet ((check (expected a b)
           (is (eql expected (and (same-item-p a b) t)) "~S vs ~S" a b)))
    (let ((here (container 'share-h :id (copy-seq "g")))
          (there (container 'share-v :id (copy-seq "g")))
          (plain (container 'share-h))
          (other (container 'share-v)))
      ;; the same object is the same item, an unstamped container included
      (check t here here)
      (check t plain plain)
      ;; containers with the same id are the same item, compared with EQUAL
      (check t here there)
      (is (not (eq (container-id here) (container-id there))))
      (check t (container 'share-h :id 7) (container 'share-v :id 7))
      ;; a container with a nil id is never another container
      (check nil here plain)
      (check nil plain other)
      ;; the same window is itself, two windows never match
      (check t 'a 'a)
      (check nil 'a 'b)
      ;; and a window is never a container
      (check nil 'a plain)
      (check nil plain 'a))))

(test same-item-p-follows-the-ids-across-a-rebuild
  ;; unstamped: the rebuilt container is another object with a nil id, so it is
  ;; not the same item (DEC-084)
  (let* ((unstamped (tree-of '(share-h () a (share-v () b c))))
         (column (second (lineage unstamped 'b)))
         (rebuilt (orrery.model::replace-children
                   column (list (child 'b 2) (child 'c)))))
    (is (not (eq column rebuilt)) "the rebuild shared the container")
    (is (not (same-item-p column rebuilt))
        "two unstamped containers are not the same item"))
  ;; stamped: the rebuilt container carries the id, so it is
  (let* ((mint (counting-minter))
         (tree (stamped '(share-h () a (share-v () b c)) mint))
         (column (find-container tree 2))
         (rebuilt (orrery.model::replace-children
                   column (list (child 'b 2) (child 'c))))
         (edited (orrery.model::replant (lineage tree column) rebuilt)))
    (is (not (eq column rebuilt)) "the rebuild shared the container")
    (is (same-item-p column rebuilt))
    (is (not (eq column (find-container edited 2))))
    (is (same-item-p column (find-container edited 2)))))

(test item-in-tree-finds-the-exact-object-in-an-unstamped-tree
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (column (second (lineage tree 'b))))
    (is (eq 'a (item-in-tree tree 'a)))
    (is (eq column (item-in-tree tree column)))
    (is (null (item-in-tree tree 'absent)))
    ;; a container built again to the same shape is not the tree's object, and
    ;; with no id it cannot be found
    (is (null (item-in-tree
               tree (container 'share-v :children (list (child 'b)
                                                       (child 'c))))))))

(test item-in-tree-finds-a-stamped-rebuilt-container-by-its-id
  ;; three children, so removing one leaves the container standing rather than
  ;; collapsing it
  (let* ((mint (counting-minter))
         (before (stamped '(share-h () a (share-v () b c d)) mint))
         (column (find-container before 2))
         (after (stamp-ids (tree-remove-windows before '(d)) mint))
         (rebuilt (find-container after 2)))
    (is (container-p rebuilt) "the edit dissolved the container it rebuilt")
    (is (not (eq column rebuilt)) "the edit shared the container it rebuilt")
    (is (eq column (item-in-tree before column)))
    ;; the column of the old version is found in the new one by its id
    (is (eq rebuilt (item-in-tree after column)))
    (is (null (item-in-tree after 'd)))))

(test item-in-tree-misses-an-unstamped-rebuilt-container
  (let* ((tree (tree-of '(share-h () a (share-v () b c d))))
         (column (second (lineage tree 'b)))
         (after (tree-remove-windows tree '(d)))
         (rebuilt (second (lineage after 'b))))
    (is (container-p rebuilt) "the edit dissolved the container it rebuilt")
    (is (eq 'share-v (container-rule rebuilt)))
    (is (not (eq column rebuilt)))
    (is (eq column (item-in-tree tree column)))
    (is (null (item-in-tree after column))
        "an unstamped container was found across a rebuild")))

(test item-in-tree-misses-in-a-tree-stamped-by-the-same-minter
  ;; one minter for both trees, as a cell has, so the ids do not collide: two
  ;; fresh minters would both start at 1 (t/fixtures/ids.lisp)
  (let* ((mint (counting-minter))
         (left (stamped '(share-h () a (share-v () b c)) mint))
         (right (stamped '(share-h () a (share-v () b c)) mint))
         (column (find-container left 2)))
    (is-ids '(1 a (2 b c)) left)
    (is-ids '(3 a (4 b c)) right)
    (is (null (item-in-tree right column))
        "an item of one tree was answered for another")
    (is (not (same-item-p column (find-container right 4))))))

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
                        (lambda (tree) (tree-to-end tree 'd :first))
                        (lambda (tree) (tree-insert tree 'e :last))
                        (lambda (tree) (tree-remove-windows tree '(a)))
                        (lambda (tree) (tree-join tree 'a :right))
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

(test tree-to-end-first-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 c b) (3 d))
                 (lambda (tree) (tree-to-end tree 'c :first))))

;; a window enters or leaves a container

(test insert-at-keeps-every-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b e c) (3 d))
                 (lambda (tree) (tree-insert tree 'e '(:after b))))
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 b c) (3 d) e)
                 (lambda (tree) (tree-insert tree 'e :last))))

(test remove-item-keeps-every-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 (2 b c) (3 d))
                 (lambda (tree) (tree-remove-windows tree '(a))))
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 a (2 c) (3 d))
                 (lambda (tree) (orrery.model::remove-item tree 'b))))

(test enter-container-keeps-each-containers-id
  (is-ids-edited '(1 a (2 b c) (3 d)) '(1 (2 b c a) (3 d))
                 (lambda (tree) (tree-join tree 'a :right :entry-policy :last))))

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

;;; marks (SL-013 design § Marks through tree edits and context moves)

(defparameter *sample-marks*
  '((:fullscreen :on)
    (:maximized :off :fullscreen :on)
    (:maximized :on)
    (:fullscreen :off))
  "Distinct marks, handed to a tree's windows in turn.")

(defun marked-tree (form)
  "The tree of FORM with each window marked from *SAMPLE-MARKS*, in turn."
  (let ((tree (tree-of form)))
    (loop for window in (tree-windows tree)
          for index from 0
          for marks = (nth (mod index (length *sample-marks*)) *sample-marks*)
          do (setf tree (tree-set-marks tree window (constantly marks))))
    tree))

(defun marks-only-on-windows-p (tree)
  "True when every child of TREE holding a container has no marks."
  (every (lambda (child)
           (or (null (child-marks child))
               (not (container-p (child-item child)))))
         (tree-children tree)))

(defun is-marks (expected actual)
  "Check that ACTUAL is a valid marks plist giving each key the mark EXPECTED
does, whatever the key order."
  (is (marks-p actual) "~S is not marks" actual)
  (dolist (key '(:fullscreen :maximized :minimised))
    (is (eq (getf expected key) (getf actual key))
        "~S: expected ~S, got ~S" key expected actual)))

;;; the marks type

(test marks-p-accepts-a-plist-of-distinct-zooms-with-zoom-marks
  (dolist (marks '(() (:fullscreen :on) (:maximized :off)
                   (:fullscreen :on :maximized :off)
                   (:maximized :off :fullscreen :off)
                   (:minimised :on) (:minimised :off)
                   (:fullscreen :on :minimised :on)))
    (is-true (marks-p marks) "~S" marks)))

(test marks-p-rejects-anything-else
  (dolist (marks '((:fullscreen) (:fullscreen :nope) (:nope :on)
                   (:minimised t) (:minimised :on :minimised :on)
                   (:fullscreen :on :fullscreen :off)
                   (:fullscreen :on :maximized) (:fullscreen nil)
                   :on "marks"))
    (is-false (marks-p marks) "~S" marks)))

(test a-mark-key-is-a-zoom-or-minimised-which-is-no-zoom
  (loop for (key mark-key-p zoom-p) in '((:fullscreen t t) (:maximized t t)
                                         (:minimised t nil) (:nope nil nil))
        do (is (eq mark-key-p (typep key 'mark-key)) "~S" key)
           (is (eq zoom-p (typep key 'zoom)) "~S" key))
  (let ((marks (with-mark '(:maximized :on) :minimised :on)))
    (is-marks '(:maximized :on :minimised :on) marks)
    (is-marks '(:fullscreen :on :maximized :on :minimised :on)
              (toggled-marks marks :maximized :fullscreen))
    (is (equal '(:maximized :on) (with-mark marks :minimised nil)))))

;;; the child's marks slot and child-with

(test a-child-has-no-marks-unless-given-some
  (is (null (child-marks (child 'a))))
  (is (null (child-marks (child 'a 3))))
  (is (equal '(:fullscreen :on) (child-marks (child 'a 3 '(:fullscreen :on)))))
  (is (eql 3 (child-weight (child 'a 3 '(:fullscreen :on))))))

(test a-child-rejects-marks-outside-the-type
  (dolist (marks '((:nope :on) (:fullscreen :nope) (:fullscreen)))
    (signals type-error (child 'a 1 marks))))

(test child-with-nothing-to-change-returns-the-child
  (let ((child (child 'a 2 '(:fullscreen :on))))
    (is (eq child (child-with child)))
    (is (eq child (child-with child :item 'a :weight 2
                                    :marks (child-marks child))))))

(test child-with-keeps-sets-and-clears-the-width
  (is (null (child-width (child 'a))))
  (is (null (child-width (child 'a 3 '(:fullscreen :on)))))
  (let ((child (child 'a 2 nil 1/2)))
    (is (eql 1/2 (child-width (child-with child :item 'b))))
    (is (eql 3/4 (child-width (child-with child :width 3/4))))
    (is (null (child-width (child-with child :width nil))))
    (is (eq child (child-with child :width 1/2))))
  (dolist (width '(0 -1/2 0.5))
    ;; call indirectly so the compiler does not reject the deliberate values
    (signals type-error (funcall (symbol-function 'child) 'a 1 nil width))))

(test child-with-keeps-sets-and-clears-the-box
  (is (null (child-box (child 'a))))
  (let ((child (child 'a 2 nil nil (rect 0 0 1 1))))
    (is (equalp (rect 0 0 1 1) (child-box (child-with child :weight 3))))
    (is (equalp (rect 0 0 1 1) (child-box (fresh-child child))))
    (is (equalp (rect 0 0 1 1/2) (child-box (child-with child :box (rect 0 0 1 1/2)))))
    (is (null (child-box (child-with child :box nil))))
    (is (eq child (child-with child :box (rect 0 0 1 1))) "an equal box made a new child")))

(test child-with-replaces-the-slots-it-is-given-and-keeps-the-rest
  (let* ((marks '(:maximized :on))
         (child (child 'a 2 marks))
         (other-marks '(:fullscreen :off)))
    (let ((new (child-with child :item 'b)))
      (is (and (eq 'b (child-item new)) (eql 2 (child-weight new))
               (eq marks (child-marks new)))))
    (let ((new (child-with child :weight 5)))
      (is (and (eq 'a (child-item new)) (eql 5 (child-weight new))
               (eq marks (child-marks new)))))
    (let ((new (child-with child :marks other-marks)))
      (is (and (eq 'a (child-item new)) (eql 2 (child-weight new))
               (eq other-marks (child-marks new)))))
    (is (null (child-marks (child-with child :marks '()))))))

(test fresh-child-resets-the-weight-and-keeps-the-item-and-marks
  (let ((new (fresh-child (child 'a 3 '(:fullscreen :on)))))
    (is (eq 'a (child-item new)))
    (is (eql 1 (child-weight new)))
    (is (equal '(:fullscreen :on) (child-marks new)))))

(test fresh-child-of-a-weight-one-child-is-that-child
  (let ((child (child 'a 1 '(:fullscreen :on))))
    (is (eq child (fresh-child child)))))

(test fresh-child-clears-the-width
  (let ((new (fresh-child (child 'a 3 '(:fullscreen :on) 1/2))))
    (is (eq 'a (child-item new)))
    (is (eql 1 (child-weight new)))
    (is (null (child-width new)))
    (is (equal '(:fullscreen :on) (child-marks new))))
  (let* ((child (child 'a 1 '(:fullscreen :on) 1/2))
         (new (fresh-child child)))
    (is (not (eq child new)) "a weight-one child with a width came back as it was")
    (is (null (child-width new)))
    (is (equal '(:fullscreen :on) (child-marks new)))))

;;; a child holding a container has no zooms

(test reitem-with-a-new-container-carries-no-marks
  (let ((new (reitem (child 'a 2 '(:fullscreen :on)) (container 'share-h))))
    (is (container-p (child-item new)))
    (is (eql 2 (child-weight new)))
    (is (null (child-marks new)))))

(test reitem-with-the-same-item-returns-the-child-and-its-marks
  (let ((child (child 'a 2 '(:fullscreen :on))))
    (is (eq child (reitem child 'a)))))

(test the-group-child-carries-no-marks-and-its-members-keep-theirs
  (let* ((marks '(:fullscreen :on))
         (a (child 'a 2 marks))
         (b (child 'b 1 '(:maximized :off)))
         (x (child 'x 1 '(:maximized :on)))      ; a member from elsewhere
         (group (find-if (lambda (child) (container-p (child-item child)))
                         (group-children (list a b) a (list a x) 'share-v)))
         (inside (container-children (child-item group))))
    (is (null (child-marks group)))
    (is (equal '(:fullscreen :on) (child-marks (first inside))))
    (is (equal '(:maximized :on) (child-marks (second inside))))))

;;; with-mark

(test with-mark-sets-one-dimension-and-leaves-the-other
  (is-marks '(:fullscreen :on) (with-mark '() :fullscreen :on))
  (is-marks '(:fullscreen :on :maximized :off)
            (with-mark '(:maximized :off) :fullscreen :on))
  (is-marks '(:fullscreen :off :maximized :off)
            (with-mark '(:fullscreen :on :maximized :off) :fullscreen :off))
  (is-marks '(:fullscreen :on :maximized :on)
            (with-mark '(:maximized :off :fullscreen :on) :maximized :on)))

(test with-mark-nil-unsets-one-dimension-and-leaves-the-other
  (is-marks '(:maximized :off)
            (with-mark '(:fullscreen :on :maximized :off) :fullscreen nil))
  (is-marks '(:fullscreen :on)
            (with-mark '(:maximized :off :fullscreen :on) :maximized nil))
  (is (null (with-mark '(:fullscreen :on) :fullscreen nil))))

(test with-mark-returns-its-argument-when-nothing-changes-in-either-key-order
  (dolist (marks (list (list :maximized :on :fullscreen :off)
                       (list :fullscreen :off :maximized :on)))
    (is (eq marks (with-mark marks :maximized :on)))
    (is (eq marks (with-mark marks :fullscreen :off))))
  (let ((marks (list :maximized :on)))
    (is (eq marks (with-mark marks :fullscreen nil)))))

(test with-mark-rejects-a-zoom-or-mark-outside-its-type
  (dolist (arguments '((() :nope :on) (() :fullscreen :nope)
                       (() :nope nil) ((:fullscreen :on) :nope :on)
                       ((:fullscreen :on) :fullscreen :nope)))
    (signals error (apply #'with-mark arguments))))

;;; tree-set-marks

(defun sample-tree ()
  (tree-of '(share-h () a (share-v () b c) d)))

(test tree-set-marks-sets-and-clears-one-dimension-of-one-window
  (let* ((tree (sample-tree))
         (set (tree-set-marks tree 'c
                              (lambda (marks) (with-mark marks :fullscreen :on))))
         (both (tree-set-marks set 'c
                               (lambda (marks) (with-mark marks :maximized :off))))
         (cleared (tree-set-marks both 'c
                                  (lambda (marks) (with-mark marks :fullscreen nil)))))
    (is-marks '(:fullscreen :on) (window-marks set 'c))
    (is-marks '(:fullscreen :on :maximized :off) (window-marks both 'c))
    (is-marks '(:maximized :off) (window-marks cleared 'c))
    ;; no other window is touched, and the tree itself is as it was
    (dolist (window '(a b d))
      (is (null (window-marks both window))))
    (is (equal (tree-form tree) (tree-form cleared)))))

(test tree-set-marks-hands-the-function-the-current-marks
  (let ((seen '()))
    (let ((tree (marked-tree '(share-h () a b))))
      (tree-set-marks tree 'b (lambda (marks) (push marks seen) marks))
      (is (equal (list (second *sample-marks*)) seen)))))

(test tree-set-marks-of-an-absent-window-returns-the-tree
  (let ((tree (sample-tree)))
    (is (eq tree (tree-set-marks tree 'absent
                                 (lambda (marks) (with-mark marks :fullscreen :on)))))))

(test tree-set-marks-that-changes-nothing-returns-the-tree
  (let* ((tree (marked-tree '(share-h () a (share-v () b c) d)))
         (window 'c)
         (marks (window-marks tree window)))
    (is (eq tree (tree-set-marks tree window #'identity)))
    (is (eq tree (tree-set-marks tree window
                                 (lambda (marks)
                                   (with-mark marks :maximized
                                              (getf marks :maximized))))))
    (is (equal marks (window-marks tree window)))))

;;; toggled-marks: the design's table of the toggles (§ The toggles)

(defparameter *toggle-table*
  '((nil :fullscreen (:fullscreen :on))
    (:maximized :fullscreen (:fullscreen :on))
    (:fullscreen :fullscreen (:fullscreen :off))
    (nil :maximized (:maximized :on))
    (:maximized :maximized (:maximized :off))
    (:fullscreen :maximized (:fullscreen :off :maximized :on)))
  "(SHOWN TOGGLE SETS): what the occurrence shows, the toggle pressed, and the
marks the toggle sets; the other dimension keeps its mark.")

(defun marks-overridden (marks sets)
  "MARKS with each zoom of the plist SETS given SETS's mark."
  (loop for (zoom mark) on sets by #'cddr
        do (setf marks (with-mark marks zoom mark)))
  marks)

(test toggled-marks-gives-the-toggle-tables-marks-for-each-cell
  (loop for (shown toggle sets) in *toggle-table*
        do (is-marks sets (toggled-marks '() shown toggle))))

(test toggled-marks-leaves-the-dimension-it-does-not-set
  (dolist (start '((:fullscreen :off :maximized :off)
                   (:maximized :on :fullscreen :on)
                   (:maximized :off)))
    (loop for (shown toggle sets) in *toggle-table*
          do (is-marks (marks-overridden start sets)
                       (toggled-marks start shown toggle)))))

;;; the marks survive every tree edit

(defparameter *marks-survive-edits*
  `(("resize: tree-set-weight"
     (share-h () a b c)
     ,(lambda (tree) (tree-set-weight tree 'b 3)))
    ("resize: tree-set-weight inside a container"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-set-weight tree 'c 3)))
    ("resize: tree-move-edge trades weight between siblings"
     (share-h () a b c)
     ,(lambda (tree) (tree-move-edge tree 'b :right 1/10)))
    ("resize: tree-move-edge climbs to the container holding the subtree"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-move-edge tree 'c :left 1/10)))
    ("move: a step among siblings"
     (share-h () a b c)
     ,(lambda (tree) (tree-move tree 'b :right)))
    ("join: into a sibling container"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-join tree 'a :right :history '(b c))))
    ("move: out of a container, leaving one window to collapse"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-move tree 'b :right)))
    ("move: no place, wrapping the root"
     (share-h () a b c)
     ,(lambda (tree) (tree-move tree 'b :bottom)))
    ("regroup within a container"
     (share-h () a b c)
     ,(lambda (tree) (tree-group tree 'b '(a b) 'share-v)))
    ("regroup a window from another container"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-group tree 'a '(a c) 'overlay)))
    ("regroup windows from several containers"
     (share-h () (share-v () a b) (share-v () c d) e)
     ,(lambda (tree) (tree-group tree 'e '(b c e) 'overlay)))
    ("insert along the axis, beside a marked window"
     (share-h () a b c)
     ,(lambda (tree) (tree-insert tree 'x '(:beside b :right))))
    ("insert beside a marked window, grouping it"
     (share-h () a b c)
     ,(lambda (tree) (tree-insert tree 'x '(:beside b :bottom))))
    ("insert beside a marked window in a container with no axis"
     (share-h () a (overlay () b c) d)
     ,(lambda (tree) (tree-insert tree 'x '(:beside b :right))))
    ("swap"
     (share-h () a b c)
     ,(lambda (tree) (tree-swap tree 'b :next)))
    ("swap inside a container"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-swap tree 'b :next)))
    ("swap items: two windows across containers"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-swap-items tree 'a 'c)))
    ("swap items: a container with a sibling"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-swap-items tree 'a (nth-item tree 1))))
    ("promote"
     (share-h () a b c)
     ,(lambda (tree) (tree-to-end tree 'c :first)))
    ("promote inside a container"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-to-end tree 'c :first)))
    ("swap: wraps at the end"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-swap tree 'd :next)))
    ("to-end: first"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-to-end tree 'd :first)))
    ("to-end: last"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-to-end tree 'a :last)))
    ("rotate: next"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (container-rotated tree :next)))
    ("rotate: previous"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (container-rotated tree :previous)))
    ("mirror"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (container-mirrored tree)))
    ("equalise"
     (share-h () (a 2) ((share-v () b c) 3) d)
     ,(lambda (tree) (container-equalised tree)))
    ("collapse: removing a sibling leaves a marked window alone"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-remove-windows tree '(c))))
    ("collapse: a chain of containers around a marked window"
     (share-h () a (share-v () (share-h () b c) d) e)
     ,(lambda (tree) (tree-remove-windows tree '(c d))))
    ("rule change of a container"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-set-rule tree 'b 'overlay)))
    ("rule change of the root"
     (share-h () a (share-v () b c) d)
     ,(lambda (tree) (tree-set-rule tree :root 'master-stack))))
  "Each tree edit that rebuilds children: (NAME FORM EDIT), EDIT a function of
a tree whose windows are all marked. Add a row for a new edit.")

(test marks-survive-every-tree-edit
  (loop for (name form edit) in *marks-survive-edits*
        do (let* ((before (marked-tree form))
                  (after (funcall edit before)))
             (is (not (eq before after)) "~A: the edit changed nothing" name)
             (is (marks-only-on-windows-p after)
                 "~A: a container's child has marks" name)
             (dolist (window (tree-windows after))
               (when (member window (tree-windows before))
                 (is (equal (window-marks before window)
                            (window-marks after window))
                     "~A: ~S had marks ~S, has ~S" name window
                     (window-marks before window)
                     (window-marks after window)))))))

(test collapse-keeps-the-inner-childs-marks-and-the-outer-childs-weight
  (let* ((marks '(:maximized :off :fullscreen :on))
         (tree (container 'share-h
                          :children
                          (list (child 'a)
                                (child (container
                                        'share-v
                                        :children (list (child 'b 5 marks)))
                                       3))))
         (collapsed (normalise tree))
         (b (second (container-children collapsed))))
    (is (eq 'b (child-item b)))
    (is (eql 3 (child-weight b)))
    (is (equal marks (child-marks b)))))

(test a-collapse-keeps-the-outer-width
  ;; explicit or implicit, the outer child's width stands, the marks are inner
  (let ((marks '(:maximized :off :fullscreen :on)))
    (dolist (outer '(2/3 nil))
      (dolist (inner '(1/4 nil))
        (let* ((tree (container
                      'share-h
                      :children
                      (list (child 'a)
                            (child (container
                                    'share-v
                                    :children (list (child 'b 5 marks inner)
                                                    (child 'c)))
                                   3 nil outer))))
               (b (second (container-children (tree-remove-windows tree '(c))))))
          (is (eql outer (child-width b))
              "outer ~S, inner ~S: width ~S" outer inner (child-width b))
          (is (eql 3 (child-weight b)))
          (is (equal marks (child-marks b))))))))

;;; the width through every tree edit (SL-034 design § Child width and tree edits)

(defparameter *widths-form*
  '(share-h () (a 2 1/5) (b 3 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3) (e 1 1/6))
  "A row of four with a column in it. Each child has its own width, and no
weight equals a width.")

(defparameter *strip-widths-form*
  '(run-h (:width 1/2) (a 2 1/5) (b 3 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)
    (e 1 1/6))
  "*WIDTHS-FORM* as a strip.")

(defparameter *flat-widths-form*
  '(share-h () (a 2 1/5) (b 3 1/3) (c 4 1/4))
  "Three columns with their own widths.")

(defparameter *width-edits*
  `(("rebuild: a window replanted deep in the tree"
     ,*widths-form*
     ,(lambda (tree) (replant (lineage tree 'd) 'z))
     (share-h () (a 2 1/5) (b 3 1/3) ((share-v () (c 5 1/4) (z 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("rebuild: stamp-ids"
     ,*widths-form*
     ,(lambda (tree) (stamp-ids tree (counting-minter)))
     ,*widths-form*)
    ("reitem: a container child's item replaced, its width kept"
     ,*widths-form*
     ,(lambda (tree)
        (orrery.model::tree-update-child
         tree (nested-item tree 2)
         (lambda (old)
           (reitem old (container 'overlay
                                  :children (list (child 'x) (child 'y)))))))
     (share-h () (a 2 1/5) (b 3 1/3) ((overlay () x y) 4 2/3) (e 1 1/6)))
    ("marks: tree-set-marks"
     ,*widths-form*
     ,(lambda (tree)
        (tree-set-marks tree 'd (lambda (marks) (with-mark marks :fullscreen :on))))
     ,*widths-form*)
    ("marks: with-occurrence-marks of a tiled window, as a zoom does"
     ,*widths-form*
     ,(lambda (tree)
        (with-occurrence-marks tree '() 'd
          (lambda (marks) (with-mark marks :fullscreen :on))))
     ,*widths-form*)
    ("weight: tree-set-weight"
     ,*widths-form*
     ,(lambda (tree) (tree-set-weight tree 'c 7))
     (share-h () (a 2 1/5) (b 3 1/3) ((share-v () (c 7 1/4) (d 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("weight: tree-move-edge trades weight between siblings"
     ,*widths-form*
     ,(lambda (tree) (tree-move-edge tree 'b :right 1/10))
     (share-h () (a 2 1/5) (b 4 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 3 2/3)
      (e 1 1/6)))
    ("weight: equalise"
     ,*widths-form*
     ,(lambda (tree) (container-equalised tree))
     (share-h () (a 1 1/5) (b 1 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 1 2/3)
      (e 1 1/6)))
    ("weight: tree-unwrap-spread scales weights only"
     ,*widths-form*
     ,(lambda (tree) (tree-unwrap-spread tree (nested-item tree 2)))
     (share-h () (a 2 1/5) (b 3 1/3) (c 10/3 1/4) (d 2/3 1/2) (e 1 1/6)))
    ("rule: the strip root's rule set away from run-h"
     ,*strip-widths-form*
     ,(lambda (tree) (tree-set-rule tree :root 'share-h))
     ,*widths-form*)
    ("param: tree-set-param on the strip root"
     ,*strip-widths-form*
     ,(lambda (tree) (tree-set-param tree :root :width 1/3))
     (run-h (:width 1/3) (a 2 1/5) (b 3 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("reorder: tree-swap"
     ,*widths-form*
     ,(lambda (tree) (tree-swap tree 'a :next))
     (share-h () (b 3 1/3) (a 2 1/5) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("reorder: tree-to-end"
     ,*widths-form*
     ,(lambda (tree) (tree-to-end tree 'a :last))
     (share-h () (b 3 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3) (e 1 1/6)
      (a 2 1/5)))
    ("reorder: container-rotated :next"
     ,*widths-form*
     ,(lambda (tree) (container-rotated tree :next))
     (share-h () (e 1 1/6) (a 2 1/5) (b 3 1/3)
      ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)))
    ("reorder: container-rotated :previous"
     ,*widths-form*
     ,(lambda (tree) (container-rotated tree :previous))
     (share-h () (b 3 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3) (e 1 1/6)
      (a 2 1/5)))
    ("reorder: container-mirrored"
     ,*widths-form*
     ,(lambda (tree) (container-mirrored tree))
     (share-h () (e 1 1/6) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3) (b 3 1/3)
      (a 2 1/5)))
    ("reorder: rule-mirrored on a master-stack"
     (master-stack (:left-max 1) (m 2 1/5) (a 3 1/3) (b 1 1/4) (c 4 1/2))
     ,(lambda (tree) (rule-mirrored tree))
     (master-stack (:left-max 2) (m 2 1/5) (b 1 1/4) (c 4 1/2) (a 3 1/3)))
    ("move: a step among siblings"
     ,*widths-form*
     ,(lambda (tree) (tree-move tree 'a :right))
     (share-h () (b 3 1/3) (a 2 1/5) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("move: a hop into a master-stack's other column"
     (master-stack (:left-max 2) (m 2 1/5) (a 3 1/3) (b 1 1/4) (c 4 1/2))
     ,(lambda (tree) (tree-move tree 'b :bottom))
     (master-stack (:left-max 1) (m 2 1/5) (a 3 1/3) (c 4 1/2) (b 1 1/4)))
    ("move: a step along an accordion"
     (accordion () (a 2 1/5) (b 3 1/3) (c 1 1/4))
     ,(lambda (tree) (tree-move tree 'a :bottom))
     (accordion () (b 3 1/3) (a 2 1/5) (c 1 1/4)))
    ("join: into a sibling container, entering with no width"
     ,*widths-form*
     ,(lambda (tree) (tree-join tree 'b :right :entry-policy :after-recent))
     (share-h () (a 2 1/5) ((share-v () (c 5 1/4) b (d 1 1/2)) 4 2/3) (e 1 1/6)))
    ("move: out of a container, entering with no width and leaving a collapse"
     ,*widths-form*
     ,(lambda (tree) (tree-move tree 'c :right))
     (share-h () (a 2 1/5) (b 3 1/3) (d 4 2/3) c (e 1 1/6)))
    ("wrap: a move in a share root that wraps it"
     ,*widths-form*
     ,(lambda (tree) (tree-move tree 'b :top))
     (share-v () b (share-h () (a 2 1/5) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)
                    (e 1 1/6))))
    ("wrap: a row of two, whose old root collapses to the window that stays"
     (run-h () (a 1 1/3) (b 1 2/3))
     ,(lambda (tree) (tree-move (tree-set-rule tree :root 'share-h) 'a :top))
     (share-v () a b))
    ("exchange: two windows across containers"
     ,*widths-form*
     ,(lambda (tree) (tree-swap-items tree 'a 'c))
     (share-h () (c 2 1/5) (b 3 1/3) ((share-v () (a 5 1/4) (d 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("exchange: two siblings"
     ,*widths-form*
     ,(lambda (tree) (tree-swap-items tree 'a 'b))
     (share-h () (b 2 1/5) (a 3 1/3) ((share-v () (c 5 1/4) (d 1 1/2)) 4 2/3)
      (e 1 1/6)))
    ("exchange: a window and a container"
     ,*widths-form*
     ,(lambda (tree) (tree-swap-items tree 'a (nested-item tree 2)))
     (share-h () ((share-v () (c 5 1/4) (d 1 1/2)) 2 1/5) (b 3 1/3) (a 4 2/3)
      (e 1 1/6)))
    ("exchange: place A with no width, place B with one"
     (share-h () (a 2) (b 3 1/3) (c 4 1/4))
     ,(lambda (tree) (tree-swap-items tree 'a 'b))
     (share-h () (b 2) (a 3 1/3) (c 4 1/4)))
    ("exchange: place A with a width, place B with none"
     (share-h () (a 2 1/5) (b 3) (c 4 1/4))
     ,(lambda (tree) (tree-swap-items tree 'a 'b))
     (share-h () (b 2 1/5) (a 3) (c 4 1/4)))
    ("collapse: outer explicit, inner nil"
     (share-h () (a 2 1/5) ((share-v () (b 3) c) 4 2/3))
     ,(lambda (tree) (tree-remove-windows tree '(c)))
     (share-h () (a 2 1/5) (b 4 2/3)))
    ("collapse: outer nil, inner explicit"
     (share-h () (a 2 1/5) ((share-v () (b 3 1/3) c) 4))
     ,(lambda (tree) (tree-remove-windows tree '(c)))
     (share-h () (a 2 1/5) (b 4)))
    ("collapse: both explicit"
     (share-h () (a 2 1/5) ((share-v () (b 3 1/3) c) 4 2/3))
     ,(lambda (tree) (tree-remove-windows tree '(c)))
     (share-h () (a 2 1/5) (b 4 2/3)))
    ("collapse: a chain of two containers, all explicit"
     (share-h () (a 2 1/5)
      ((share-v () ((share-h () (b 3 1/3) c) 6 1/2) d) 4 2/3) (e 1 1/7))
     ,(lambda (tree) (tree-remove-windows tree '(c d)))
     (share-h () (a 2 1/5) (b 4 2/3) (e 1 1/7)))
    ("collapse: a chain with an implicit middle"
     (share-h () (a 2 1/5)
      ((share-v () ((share-h () (b 3 1/3) c) 6) d) 4 2/3) (e 1 1/7))
     ,(lambda (tree) (tree-remove-windows tree '(c d)))
     (share-h () (a 2 1/5) (b 4 2/3) (e 1 1/7)))
    ("collapse: a chain with an implicit outer"
     (share-h () (a 2 1/5)
      ((share-v () ((share-h () (b 3 1/3) c) 6 1/2) d) 4) (e 1 1/7))
     ,(lambda (tree) (tree-remove-windows tree '(c d)))
     (share-h () (a 2 1/5) (b 4) (e 1 1/7)))
    ("group: two siblings, the incumbent explicit"
     (share-h () (a 2 1/5) (b 3 1/3) (c 4 1/4) (d 1 1/2))
     ,(lambda (tree) (tree-group tree 'a '(a b) 'share-v))
     (share-h () ((share-v () (a 2 1/5) (b 3 1/3)) 5 1/5) (c 4 1/4) (d 1 1/2)))
    ("group: the incumbent implicit, the joining sibling explicit"
     (share-h () (a 2) (b 3 1/3) (c 4 1/4) (d 1 1/2))
     ,(lambda (tree) (tree-group tree 'a '(a b) 'share-v))
     (share-h () ((share-v () (a 2) (b 3 1/3)) 5) (c 4 1/4) (d 1 1/2)))
    ("group: the incumbent is not the first member"
     (share-h () (a 2 1/5) (b 3 1/3) (c 4 1/4) (d 1 1/2))
     ,(lambda (tree) (tree-group tree 'b '(a b) 'share-v))
     (share-h () ((share-v () (a 2 1/5) (b 3 1/3)) 5 1/3) (c 4 1/4) (d 1 1/2)))
    ("group: one sibling and a member from another container"
     (share-h () (a 2 1/5) ((share-v () (b 3 1/3) (x 5 1/4)) 4 2/3) (d 1 1/6))
     ,(lambda (tree) (tree-group tree 'a '(a x) 'share-v))
     (share-h () ((share-v () (a 1 1/5) x) 2 1/5) (b 4 2/3) (d 1 1/6)))
    ("insert: beside a column across the axis, splitting it"
     ,*flat-widths-form*
     ,(lambda (tree) (tree-insert tree 'x '(:beside b :bottom)))
     (share-h () (a 2 1/5) ((share-v () (b 1 1/3) x) 3 1/3) (c 4 1/4)))
    ("insert: beside a column along the axis"
     ,*flat-widths-form*
     ,(lambda (tree) (tree-insert tree 'x '(:beside b :right)))
     (share-h () (a 2 1/5) (b 3 1/3) x (c 4 1/4)))
    ("insert: last"
     ,*flat-widths-form*
     ,(lambda (tree) (tree-insert tree 'x :last))
     (share-h () (a 2 1/5) (b 3 1/3) (c 4 1/4) x))
    ("insert: a container whose children have widths"
     ,*flat-widths-form*
     ,(lambda (tree)
        (tree-insert tree (item-of '(share-v () (p 2 1/3) (q 1 1/2))) :last))
     (share-h () (a 2 1/5) (b 3 1/3) (c 4 1/4) (share-v () (p 2 1/3) (q 1 1/2))))
    ("insert-run: children with widths enter with none"
     ,*flat-widths-form*
     ,(lambda (tree)
        (tree-insert-run tree (list (child 'p 2 nil 1/3) (child 'q 3 nil 1/2)) :last))
     (share-h () (a 2 1/5) (b 3 1/3) (c 4 1/4) p q))
    ("unwrap: the children keep their widths, the container's goes"
     ,*widths-form*
     ,(lambda (tree) (tree-unwrap tree (nested-item tree 2)))
     (share-h () (a 2 1/5) (b 3 1/3) (c 5 1/4) (d 1 1/2) (e 1 1/6))))
  "Each tree edit that meets a width: (NAME FORM EDIT EXPECTED), EDIT a function
of the tree of FORM, EXPECTED the literal of what it gives, worked out from the
design's table. Add a row for a new edit.")

(defun is-each-edit (rows)
  "Check each (NAME FORM EDIT EXPECTED) of ROWS: the tree FORM reads as EXPECTED
once the function EDIT is applied to it."
  (loop for (name form edit expected) in rows
        do (let ((got (tree-form (funcall edit (tree-of form)))))
             (is (equal expected got)
                 "~A" (let ((*print-pretty* nil))
                        (format nil "~A: expected ~S, got ~S" name expected got))))))

(test child-width-follows-the-design-table
  (with-master-left
    (is-each-edit *width-edits*)))

(test a-strip-root-refuses-a-wrap-and-keeps-its-widths
  (let ((tree (tree-of '(run-h () (a 2 1/5) (b 3 1/3) (c 1 1/4)))))
    (multiple-value-bind (moved stop) (tree-move tree 'b :top)
      (is (eq tree moved))
      (is (equal '(:inadmissible :root-only run-h) stop))
      (is-tree '(run-h () (a 2 1/5) (b 3 1/3) (c 1 1/4)) moved))))

(test a-window-in-two-contexts-has-a-width-in-each
  (let ((here (tree-of '(outer () (a 2 1/5) (b 3 1/3))))
        (there (tree-of '(outer () (a 1 1/2) (c 4 1/4)))))
    (dolist (width '(3/4 nil))
      (let ((edited (tree-with-width here 'a width)))
        (is (eql width (child-width (tree-child edited 'a))))
        (is (eql 1/5 (child-width (tree-child here 'a))) "the edit changed its input")
        (is (eql 1/2 (child-width (tree-child there 'a)))
            "the width reached the other context")))
    (is (eq there (tree-with-width there 'a 1/2)))))

;;; Floating: a floating list holds children, in the order the windows floated.
;;; Windows are symbols; a list is written (WINDOW . MARKS) per entry.

(defun tree-with-marks (tree window marks)
  "TREE with WINDOW's marks set to MARKS."
  (tree-set-marks tree window (constantly marks)))

(defun floated-forms (tree-literal floating-literal window)
  "FLOATED of WINDOW over the literals, as (TREE-FORM FLOATING-FORM)."
  (multiple-value-bind (tree floating)
      (floated (tree-of tree-literal) (floating-list-of floating-literal) window
               (apply #'rect *float-box*))
    (list (tree-form tree) (floating-list-form floating))))

(test floating-a-tiled-window-moves-it-to-the-end-of-the-floats-with-its-marks-in-the-box
  (let ((tree (tree-with-marks (tree-of '(outer () (a 2) (b 3) c)) 'b '(:maximized :on))))
    (multiple-value-bind (tree* floating*)
        (floated tree (floating-list-of '((z))) 'b (apply #'rect *float-box*))
      (is-tree '(outer () (a 2) c) tree*)
      (is (equal '((z) (b :maximized :on)) (floating-list-form floating*)))
      (is (equal *float-box* (rect-form (child-box (second floating*)))))
      (is (eql 1 (child-weight (second floating*))) "the weight was not reset"))))

(test floating-a-window-not-in-the-tree-changes-nothing
  (let ((tree (tree-of '(outer () a b)))
        (floating (floating-list-of '((c :fullscreen :on)))))
    (multiple-value-bind (tree* floating*) (floated tree floating 'z (apply #'rect *float-box*))
      (is (eq tree tree*))
      (is (eq floating floating*)))
    (multiple-value-bind (tree* floating*) (floated tree floating 'c (apply #'rect *float-box*))
      (is (eq tree tree*) "a window that already floats is not in the tree")
      (is (eq floating floating*)))))

(test floating-the-last-window-of-a-nested-container-leaves-a-normalised-tree
  (with-rules ((op) (tr :transparent-p t))
    (is (equal `((,op () a) ((b)))
               (floated-forms `(,op () a (,tr () b)) '() 'b))
        "the emptied container was kept")
    (is (equal `((,op () a b) ((c)))
               (floated-forms `(,op () a (,tr () b c)) '() 'c))
        "the container left with one child was kept")))

(test floating-a-run-with-the-master-keeps-each-window-in-its-column
  (with-master-left
    (loop for (form . runs) in `((,(columns '(a) 'm '(b)) (m a) (m b) (m a b))
                                 (,(columns '(a b) 'm '(c d)) (m a) (m b c) (m a b d))
                                 (,(columns '(a b) 'm '()) (m a) (m a b)))
          for tree = (tree-of form)
          do (dolist (run runs)
               (flet ((floating (column)
                        (remove-if-not (lambda (item) (member item run)) column)))
                 (destructuring-bind (left master right) (shown-columns tree)
                   (is (equal (list (floating left) master (floating right))
                              (shown-columns (child-item (first (nth-value 1 (floated tree '() run nil))))))
                       "~S of ~S" run form)))))))

(test unfloating-puts-the-window-at-the-position-with-the-marks-it-had-floating
  (let ((floating (floating-list-of '((c) (b :maximized :on)))))
    (multiple-value-bind (tree* floating*)
        (unfloated (tree-of '(outer () a d)) floating 'b '(:after a))
      (is-tree '(outer () a b d) tree*)
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'b))))
      (is (eql 1 (child-weight (tree-child tree* 'b))))
      (is (equal '((c)) (floating-list-form floating*))))))

(test unfloating-a-window-with-no-entry-changes-nothing
  (let ((tree (tree-of '(outer () a b)))
        (floating (floating-list-of '((c)))))
    (dolist (window '(z a))
      (multiple-value-bind (tree* floating*) (unfloated tree floating window :last)
        (is (eq tree tree*) "~S" window)
        (is (eq floating floating*) "~S" window)))))

(test a-floated-window-comes-back-with-no-width
  (let* ((tree (marked-tree '(outer () (a 2 1/5) (b 3 1/3) (c 4 1/4))))
         (marks (window-marks tree 'b)))
    (multiple-value-bind (tree* floating) (floated tree '() 'b (apply #'rect *float-box*))
      (is (null (child-width (floating-entry floating 'b)))
          "the floating entry kept the width")
      (is (equal marks (child-marks (floating-entry floating 'b))))
      (multiple-value-bind (back floating*) (unfloated tree* floating 'b :last)
        (is-tree '(outer () (a 2 1/5) (c 4 1/4) b) back)
        (is (null (child-width (tree-child back 'b))))
        (is (equal marks (child-marks (tree-child back 'b))))
        (is (null floating*))))
    ;; an entry built with a width enters without it
    (let ((entry (child 'b 1 marks 1/2)))
      (is (null (child-width
                 (tree-child (unfloated (tree-of '(outer () a)) (list entry) 'b :last)
                             'b)))))))

(defun occurrences-of (window tree floating)
  "How many times WINDOW occurs in TREE and FLOATING together."
  (count window (append (tree-windows tree) (floating-windows floating))))

(test a-window-floated-and-unfloated-is-in-the-cell-exactly-once-at-each-step
  (let ((steps '((:float a) (:float c) (:float a) (:unfloat a :last)
                 (:unfloat a :last) (:float b) (:unfloat c :first)
                 (:float c) (:unfloat b (:after a)) (:unfloat z :last))))
    (loop with tree = (tree-of '(outer () a (inner () b c)))
          with floating = '()
          for (kind window position) in steps
          do (multiple-value-setq (tree floating)
               (if (eq kind :float)
                   (floated tree floating window (apply #'rect *float-box*))
                   (unfloated tree floating window position)))
             (dolist (name '(a b c))
               (is (= 1 (occurrences-of name tree floating))
                   "after ~S ~S: ~S in ~S and ~S" kind window name
                   (tree-form tree) (floating-list-form floating))))))

(test a-windows-marks-read-and-written-the-same-whether-it-is-tiled-or-floating
  (let* ((marks '(:maximized :on))
         (tiled (tree-with-marks (tree-of '(outer () a b)) 'a marks))
         (floating (floating-list-of `((c . ,marks)))))
    (is (equal marks (occurrence-marks tiled '() 'a)))
    (is (equal marks (occurrence-marks (tree-of '(outer () b)) floating 'c)))
    (is (null (occurrence-marks tiled floating 'z)) "a window in neither has no marks")
    (flet ((zoomed (window tree floating)
             (multiple-value-bind (tree* floating*)
                 (with-occurrence-marks tree floating window
                   (lambda (old) (with-mark old :fullscreen :on)))
               (occurrence-marks tree* floating* window))))
      (is-marks '(:maximized :on :fullscreen :on) (zoomed 'a tiled '()))
      (is-marks '(:maximized :on :fullscreen :on)
                (zoomed 'c (tree-of '(outer () b)) floating)))))

(test writing-marks-leaves-the-collection-not-holding-the-window-eq
  (let ((tree (tree-of '(outer () a b)))
        (floating (floating-list-of '((c)))))
    (flet ((set-zoomed (window)
             (with-occurrence-marks tree floating window
               (lambda (old) (with-mark old :fullscreen :on)))))
      (multiple-value-bind (tree* floating*) (set-zoomed 'a)
        (is (equal '(:fullscreen :on) (child-marks (tree-child tree* 'a))))
        (is (eq floating floating*)))
      (multiple-value-bind (tree* floating*) (set-zoomed 'c)
        (is (eq tree tree*))
        (is (equal '((c :fullscreen :on)) (floating-list-form floating*))))
      (multiple-value-bind (tree* floating*) (set-zoomed 'z)
        (is (eq tree tree*))
        (is (eq floating floating*))))))

(test without-windows-given-only-a-float-answers-the-same-tree
  (with-rules ((op) (tr :transparent-p t))
    ;; normalising would collapse the one-child container
    (let ((tree (tree-of `(,op () a (,tr () b))))
          (floating (floating-list-of '((c) (d)))))
      (multiple-value-bind (tree* floating*) (without-windows tree floating '(c z))
        (is (eq tree tree*) "a tree holding none of the windows was normalised")
        (is (equal '((d)) (floating-list-form floating*)))))))

(test without-windows-given-only-a-tile-answers-the-same-floating-list
  (with-rules ((op) (tr :transparent-p t))
    (let ((tree (tree-of `(,op () a (,tr () b c))))
          (floating (floating-list-of '((d)))))
      (multiple-value-bind (tree* floating*) (without-windows tree floating '(c z))
        (is-tree `(,op () a b) tree*)
        (is (eq floating floating*))))))

(test without-windows-removes-from-both-collections-and-nothing-from-neither
  (with-rules ((op))
    (let ((tree (tree-of `(,op () a b)))
          (floating (floating-list-of '((c) (d)))))
      (multiple-value-bind (tree* floating*) (without-windows tree floating '(a d))
        (is-tree `(,op () b) tree*)
        (is (equal '((c)) (floating-list-form floating*))))
      (multiple-value-bind (tree* floating*) (without-windows tree floating '(z))
        (is (eq tree tree*))
        (is (eq floating floating*))))))

(test floating-windows-lists-the-windows-in-stored-order-and-floating-entry-finds-one
  (let ((floating (floating-list-of '((c :maximized :on) (a) (b)))))
    (is (equal '(c a b) (floating-windows floating)))
    (is (null (floating-windows '())))
    (is (eq (first floating) (floating-entry floating 'c)))
    (is (eq (third floating) (floating-entry floating 'b)))
    (is (null (floating-entry floating 'z)))))

;;; left-max-adjusted (SL-019 PHASE-04): the master moves one column-step

(defun left-count-of (container)
  "How many stack windows sit left of the master of the master-stack CONTAINER."
  (length (master-columns (container-children container) (rule-params container))))

(defun adjusted-states (container deltas)
  "The (LEFT-COUNT CAP-IN-EFFECT) of CONTAINER after each of DELTAS in turn through
LEFT-MAX-ADJUSTED, and the container after the last."
  (let ((states '()))
    (dolist (delta deltas)
      (setf container (left-max-adjusted container delta))
      (push (list (left-count-of container)
                  (getf (rule-params container) :left-max))
            states))
    (values (nreverse states) container)))

(test adjusting-up-walks-the-master-from-left-to-right-and-back
  (with-master-left
    (let ((tree (tree-of '(master-stack (:left-max 0) m a b c))))
      (multiple-value-bind (states end)
          (adjusted-states tree '(1 1 1))
        (is (equal '((1 1) (2 2) (3 :all)) states))
        ;; the master is on the right: one more step changes nothing
        (is (eq end (left-max-adjusted end 1)))
        (multiple-value-bind (states left) (adjusted-states end '(-1 -1 -1))
          (is (equal '((2 2) (1 1) (0 0)) states))
          (is (eq left (left-max-adjusted left -1))))))))

(test reaching-every-stack-window-stores-all-so-a-new-window-joins-the-left
  (let* ((full (nth-value 1 (adjusted-states
                             (tree-of '(master-stack (:left-max 0) m a b)) '(1 1))))
         (grown (tree-insert full 'c :last)))
    (is (eq :all (getf (stored-rule-params full) :left-max)))
    (is (equal '((a b c) m ()) (columns-of (tree-form grown))))))

(test one-stack-window-adjusting-flips-the-master-between-left-and-right
  ;; C-161: with one stack window the command flips the master between left
  ;; and right
  (let* ((tree (tree-of '(master-stack (:left-max 0) m a)))
         (right (left-max-adjusted tree 1))
         (left (left-max-adjusted right -1)))
    (is (equal '(() m (a)) (columns-of (tree-form tree))))
    (is (equal '((a) m ()) (columns-of (tree-form right))))
    (is (equal '(() m (a)) (columns-of (tree-form left))))))

(test one-press-from-a-stale-cap-changes-the-layout
  ;; the cap 5 shows one window left of the master of a two-window stack
  (let ((tree (tree-of '(master-stack (:left-max 5) m a b))))
    (is (= 1 (left-count-of tree)))
    (is (= 0 (left-count-of (left-max-adjusted tree -1))))
    (is (= 2 (left-count-of (left-max-adjusted tree 1))))))

(test with-no-stack-adjusting-changes-nothing
  (dolist (form '((master-stack () m) (master-stack ())))
    (let ((tree (tree-of form)))
      (dolist (delta '(1 -1))
        (is (eq tree (left-max-adjusted tree delta))
            "~S by ~D" form delta)))))

;;; An edit that shows what the default deals stores no :left-max (IMP-255)

(defparameter *returns-to-the-default-count*
  `(("stepping up and back" (m a b c)
     ,(lambda (tree) (left-max-adjusted tree 1))
     ,(lambda (tree) (left-max-adjusted tree -1)))
    ("stepping down and back" (m a b c)
     ,(lambda (tree) (left-max-adjusted tree -1))
     ,(lambda (tree) (left-max-adjusted tree 1)))
    ("centring two stack windows and back" (m a b)
     ,(lambda (tree) (left-max-adjusted tree 1))
     ,(lambda (tree) (left-max-adjusted tree -1)))
    ("mirroring twice" (m a b c)
     ,#'rule-mirrored
     ,#'rule-mirrored)
    ("a hop and back" (m a b c d)
     ,(lambda (tree) (tree-move tree 'b :top))
     ,(lambda (tree) (tree-move tree 'b :top))))
  "Edits of a master-stack whose default is :auto: a name, the children, an edit
that shows another left count, and one that shows the first again.")

(test an-edit-back-to-the-default-count-follows-the-default-again
  (with-defaults-of ('master-stack '(:ratio 1/2 :left-max :auto))
    (flet ((stored-count-p (tree)
             (and (get-properties (stored-rule-params tree) '(:left-max)) t)))
      (loop for (name children away back) in *returns-to-the-default-count*
            for tree = (tree-of `(master-stack () ,@children))
            for moved = (funcall away tree)
            for returned = (funcall back moved)
            do (is (/= (left-count-of tree) (left-count-of moved)) "~A" name)
               (is (stored-count-p moved) "~A: nothing stored" name)
               (is (equal (columns-of (tree-form tree))
                          (columns-of (tree-form returned)))
                   "~A" name)
               (is (not (stored-count-p returned)) "~A: still stored" name)))))

(test a-count-stored-over-auto-stays-as-the-stack-changes
  (with-defaults-of ('master-stack '(:ratio 1/2 :left-max :auto))
    (let ((left (left-max-adjusted (tree-of '(master-stack () m a b c)) -1)))
      (is (= 0 (left-count-of (tree-insert left 'd :last)))))
    (let ((centred (left-max-adjusted (tree-of '(master-stack () m a b)) 1)))
      (is (= 1 (left-count-of (tree-insert centred 'c :last)))))))

;;; the minimised mark (SL-036)

(defparameter *minimised-container-edits*
  `(("weight" (share-h () (:minimised (share-v () a b c)) d)
     ,(lambda (tree) (tree-set-weight tree 'b 2))
     (share-h () (:minimised (share-v () a (b 2) c)) d))
    ("remove" (share-h () (:minimised (share-v () a b c)) d)
     ,(lambda (tree) (tree-remove-windows tree '(c)))
     (share-h () (:minimised (share-v () a b)) d))
    ("move" (share-h () (:minimised (share-v () a b c)) d)
     ,(lambda (tree) (tree-move tree 'a :bottom))
     (share-h () (:minimised (share-v () b a c)) d))
    ("rule" (share-h () (:minimised (share-v () a b c)) d)
     ,(lambda (tree) (tree-set-rule tree 'a 'overlay))
     (share-h () (:minimised (overlay () a b c)) d))
    ("insert" (share-h () (:minimised (share-v () a b c)) d)
     ,(lambda (tree) (tree-insert tree 'x '(:beside b :bottom)))
     (share-h () (:minimised (share-v () a b x c)) d))
    ("swap" (share-h () (:minimised (share-v () a b c)) d)
     ,(lambda (tree) (tree-swap-items tree 'a 'd))
     (share-h () (:minimised (share-v () d b c)) a))
    ("deep weight"
     (share-h () (:minimised (share-v () a (share-h () b c))) d)
     ,(lambda (tree) (tree-set-weight tree 'c 2))
     (share-h () (:minimised (share-v () a (share-h () b (c 2)))) d))
    ("deep remove"
     (share-h () (:minimised (share-v () a (share-h () b c))) d)
     ,(lambda (tree) (tree-remove-windows tree '(b)))
     (share-h () (:minimised (share-v () a c)) d)))
  "Each edit inside a minimised container: (NAME FORM EDIT EXPECTED). The
minimised container keeps its mark in every row; inner containers collapse only
as normalise says.")

(test an-edit-inside-a-minimised-container-keeps-its-mark
  (is-each-edit *minimised-container-edits*))

(test a-container-child-that-is-edited-loses-its-zooms-and-stays-minimised
  (let* ((inner (tree-of '(share-v () a b c)))
         (tree (container 'share-h
                          :children (list (child inner 2 '(:fullscreen :on
                                                           :minimised :on)))))
         (edited (tree-set-weight tree 'b 3)))
    (is (equal '(:fullscreen :on :minimised :on)
               (child-marks (first (container-children tree))))
        "fixture: the container child has both marks")
    (is-marks '(:minimised :on) (child-marks (first (container-children edited))))
    (is (null (child-marks (reitem (child 'a 1 '(:minimised :off)) inner))))))

(defparameter *minimised-collapses*
  `(("gains the mark" (share-h () d ((:minimised (share-v () a b)) 3 1/2))
     (share-h () d ((:minimised b) 3 1/2)) (:fullscreen :on :minimised :on))
    ("container child"
     (share-h () d ((:minimised (share-v () a (overlay () b c))) 3 1/2))
     (share-h () d ((:minimised (overlay () b c)) 3 1/2)) (:fullscreen :on))
    ("already minimised"
     (share-h () d ((:minimised (share-v () a (:minimised b))) 3 1/2))
     (share-h () d ((:minimised b) 3 1/2)) (:fullscreen :on :minimised :on))
    ("open"
     (share-h () d ((share-v () a b) 3 1/2))
     (share-h () d (b 3 1/2)) (:fullscreen :on))
    ("open child minimised"
     (share-h () d ((share-v () a (:minimised b)) 3 1/2))
     (share-h () d ((:minimised b) 3 1/2)) (:fullscreen :on :minimised :on)))
  "Collapsing a column of two into its last child, by removing a: (NAME FORM
EXPECTED EXPECTED-MARKS-OF-B). The child keeps the column's weight 3 and width
1/2; an outer minimised mark moves to it and an open one adds nothing.")

(test a-collapsing-minimised-container-passes-its-mark-on
  (loop for (name form expected marks) in *minimised-collapses*
        for zoomed = (tree-set-marks
                      (tree-of form) 'b
                      (lambda (old) (with-mark old :fullscreen :on)))
        for collapsed = (tree-remove-windows zoomed '(a))
        do (is (equal expected (tree-form collapsed))
               "~A: expected ~S, got ~S" name expected (tree-form collapsed))
           (is-marks marks (window-marks collapsed 'b))))

(defparameter *minimised-move-edits*
  `(("move among siblings" (share-h () (:minimised a) b c)
     ,(lambda (tree) (tree-move tree 'a :right))
     (share-h () b (:minimised a) c))
    ("join into a sibling container"
     (share-h () (:minimised a) (share-v () b c) d)
     ,(lambda (tree) (tree-join tree 'a :right :entry-policy :after-recent))
     (share-h () (share-v () b (:minimised a) c) d))
    ("move out beside its container"
     (share-h () a (share-v () (:minimised b) c) d)
     ,(lambda (tree) (tree-move tree 'b :right))
     (share-h () a c (:minimised b) d))
    ("move past the root's axis"
     (share-h () a (:minimised b) c)
     ,(lambda (tree) (tree-move tree 'b :bottom))
     (share-v () (share-h () a c) (:minimised b)))
    ("move a minimised container"
     (share-h () a (:minimised (share-v () b c)) d)
     ,(lambda (tree) (tree-move tree (tree-container-of tree 'b) :right))
     (share-h () a d (:minimised (share-v () b c))))
    ("swap" (share-h () a (:minimised b) c)
     ,(lambda (tree) (tree-swap tree 'b :next))
     (share-h () a c (:minimised b)))
    ("swap items: windows" (share-h () a (:minimised b) c)
     ,(lambda (tree) (tree-swap-items tree 'a 'b))
     (share-h () (:minimised b) a c))
    ("swap items: containers"
     (share-h () (:minimised (share-v () a b)) (overlay () c d))
     ,(lambda (tree)
        (tree-swap-items tree (nested-item tree 0) (nested-item tree 1)))
     (share-h () (overlay () c d) (:minimised (share-v () a b)))))
  "Each move or swap: (NAME FORM EDIT EXPECTED), the minimised mark travelling
with the window or container.")

(test moves-and-swaps-carry-the-minimised-mark
  (is-each-edit *minimised-move-edits*)
  (let ((tree (tree-of '(share-h () (:minimised a) b))))
    (multiple-value-bind (tree* floats) (floated tree '() 'a (apply #'rect *float-box*))
      (is-tree '(share-h () b) tree*)
      (is-marks '(:minimised :on) (child-marks (floating-entry floats 'a)))
      (multiple-value-bind (back floats*) (unfloated tree* floats 'a :last)
        (is-tree '(share-h () b (:minimised a)) back)
        (is (null floats*))))))

(test a-swap-with-a-minimised-tile-carries-its-mark
  (let ((tree (tree-of '(share-h () (a 2) ((:minimised b) 3) c))))
    (is-tree '(share-h () ((:minimised b) 3) (a 2) c)
             (tree-swap tree 'a :next)))
  (let ((tree (tree-of '(share-h () (a 2) (share-v () ((:minimised b) 3) c)))))
    (is-tree '(share-h () ((:minimised b) 2) (share-v () (a 3) c))
             (tree-swap-items tree 'a 'b)))
  (let ((tree (tree-of '(share-h () a (:minimised (overlay () x y)) c))))
    (is-tree '(share-h () (:minimised (overlay () x y)) a c)
             (tree-swap tree 'a :next))))

(test a-new-group-is-open-and-its-members-keep-their-marks
  ;; c comes from another container, which then holds d alone and collapses
  (let ((result (tree-group
                 (tree-of '(share-h () (:minimised a) b (share-v () (:minimised c) d)))
                 'a '(a b c) 'tabbed)))
    (is-tree '(share-h () ((tabbed () (:minimised a) b (:minimised c)) 2) d) result)
    (is (null (child-marks (first (container-children result))))
        "the new group is open")))

(test unwrapping-drops-the-containers-mark-and-keeps-its-childrens
  (let* ((tree (tree-of
                '(share-h () a ((:minimised (share-v () (:minimised b) c)) 3) d)))
         (tree (tree-set-marks tree 'c (constantly '(:fullscreen :on))))
         (container (tree-container-of tree 'b))
         (result (tree-unwrap tree container)))
    (is-tree '(share-h () a (:minimised b) c d) result)
    (is-marks '(:minimised :on) (window-marks result 'b))
    (is-marks '(:fullscreen :on) (window-marks result 'c))))

(test setting-a-mark-leaves-a-one-child-container-alone
  (let* ((form '(share-h () x (share-v () a) (share-v () b)))
         (tree (tree-of form))
         (elsewhere (nth-item tree 2)))
    (dolist (case '((:minimised
                     (share-h () x (share-v () (:minimised a)) (share-v () b)))
                    (:fullscreen
                     (share-h () x (share-v () a) (share-v () b)))))
      (destructuring-bind (key expected) case
        (let ((marked (tree-set-marks
                       tree 'a (lambda (marks) (with-mark marks key :on)))))
          (is-tree expected marked)
          (is (eq elsewhere (nth-item marked 2))
              "~S rebuilt the subtree off the path" key)
          (is-marks (list key :on) (window-marks marked 'a)))))
    (let ((container (nth-item tree 1)))
      (is-tree '(share-h () x (:minimised (share-v () a)) (share-v () b))
               (tree-set-marks tree container (constantly '(:minimised :on)))))
    (is (eq tree (tree-set-marks tree 'a #'identity)))
    (is (eq tree (tree-set-marks tree 'absent
                                 (constantly '(:minimised :on)))))
    (is (eq tree (tree-set-marks tree tree
                                 (constantly '(:minimised :on)))))))

(test suppressed-windows-are-the-minimised-and-those-under-a-minimised-container
  (let ((tree (tree-of
               '(share-h ()
                 (:minimised a)
                 (:minimised (share-v () (:minimised b) c (overlay () d)))
                 (tabbed () e (:minimised (overlay () f g)) h))))
        (floating (floating-list-of
                   '((p :minimised :on) (q) (r :minimised :on)))))
    ;; tree order then stored order; b is minimised twice and appears once; e or h
    ;; is hidden behind the other's tab, which does not suppress it
    (is (equal '(a b c d f g p r) (suppressed-windows tree floating)))
    (is (null (suppressed-windows (tree-of '(share-h () i j))
                                  (floating-list-of '((s) (t))))))
    (is (null (suppressed-windows
               (container 'share-h
                          :children (list (child 'u 1 '(:minimised :off))
                                          (child 'v)))
               (list (child 'w 1 '(:minimised :off))))))))

;; A container that shows one child at a time shows nothing when none is open, so it
;; is minimised in its parent without a mark of its own (IMP-187).

(test a-stacked-container-with-nothing-open-is-minimised-without-a-mark
  (loop for (form . expected)
          in '(((tabbed () (:minimised a) (:minimised b)) . t)
               ((overlay () (:minimised a)) . t)
               ((tabbed () (share-h () (:minimised a) (:minimised b))) . t)
               ((tabbed () (:minimised (share-h () a b))) . t)
               ((tabbed () (:minimised a) b))
               ((tabbed () (:minimised a) (share-h () (:minimised b) c)))
               ((tabbed ()))
               ((share-h () (:minimised a) (:minimised b)))
               ((accordion () (:minimised a) (:minimised b))))
        for child = (first (container-children (tree-of `(share-h () ,form c))))
        do (is (eq expected (and (minimised-p child) t)) "~S" form)
           (is (null (child-marks child)) "~S was marked" form)))

(test open-windows-leaves-out-what-is-minimised-within-the-item
  (let ((tree (tree-of
               '(share-h () a (:minimised b)
                 (:minimised (share-v () c (overlay () d)))
                 (share-h () e (:minimised (overlay () f)) g)))))
    (is (equal '(a e g) (open-windows tree)))
    (is (null (open-windows
               (tree-of '(share-v () (:minimised h)
                                 (:minimised (overlay () i))))))
        "every window is minimised or under a minimised container")
    (is (equal '(w) (open-windows 'w)) "a window is its own open window")
    ;; the item's own mark in its parent does not hide its children
    (let* ((marked (tree-of '(share-h () (:minimised (share-v () j k)) l)))
           (container (tree-container-of marked 'j)))
      (is (equal '(j k) (open-windows container))))))

;;; Floating containers: an entry whose item is a container

(test the-tree-that-holds-an-item-is-its-floats-or-the-tiles
  (let* ((tree (tree-of '(share-h () a b)))
         (floating (floating-list-of '((p) ((share-h () c (share-v () d e))))))
         (container (child-item (second floating))))
    (is (eq tree (holding-tree tree floating 'a)))
    (is (eq tree (holding-tree tree floating 'z)) "an item nothing holds is the tiles'")
    (is (eq 'p (holding-tree tree floating 'p)) "a plain float is a tree of one item")
    (dolist (item (list 'c 'e container (tree-container-of container 'd)))
      (is (eq container (holding-tree tree floating item)))
      (is (eq :floating (window-layer floating item))))
    (is (equal '(p c d e) (floating-windows floating)))))

(test a-floats-box-is-the-box-of-every-window-in-it
  (let* ((box (apply #'rect *float-box*))
         (floating (list (child (tree-of '(share-h () a (share-v () b c))) 1 nil nil box))))
    (dolist (window '(a b c))
      (is (eq box (floating-window-box floating window))))
    (is (null (floating-window-box floating 'z)))))

(test marks-inside-a-floating-container-are-read-and-written-there
  (let* ((tree (tree-of '(share-h () a)))
         (floating (floating-list-of '((p) ((share-h () c d)))))
         (container (child-item (second floating))))
    (flet ((minimised (item)
             (multiple-value-bind (tree* floating*)
                 (with-occurrence-marks tree floating item (constantly '(:minimised :on)))
               (is (eq tree tree*))
               (floating-list-form floating*))))
      (is (equal '((p) ((share-h () c (:minimised d)))) (minimised 'd)))
      (is (equal '((p) ((share-h () c d) :minimised :on)) (minimised container))))
    (is (eq (second floating) (occurrence-child tree floating container)))
    (is (eq 'd (child-item (occurrence-child tree floating 'd))))))

(test without-windows-takes-them-out-of-a-floating-container
  (let ((tree (tree-of '(share-h () a)))
        (floating (floating-list-of '((p) ((share-h () c d e)) ((share-v () f g))))))
    (multiple-value-bind (tree* floating*) (without-windows tree floating '(d))
      (is (eq tree tree*))
      (is (equal '((p) ((share-h () c e)) ((share-v () f g))) (floating-list-form floating*)))
      (is (eq (third floating) (third floating*)) "a float that lost nothing was rebuilt"))
    (is (eq floating (nth-value 1 (without-windows tree floating '(z)))))))

(test suppressed-windows-counts-those-of-a-floating-container
  (is (equal '(c e f)
             (suppressed-windows
              (tree-of '(share-h () a))
              (floating-list-of '(((share-h () (:minimised c) d))
                                  ((share-v () e f) :minimised :on)))))))

(test an-item-in-a-minimised-float-is-folded-away-and-the-float-itself-is-not
  (let* ((tree (tree-of '(share-h () a (:minimised (share-v () b c)))))
         (floating (floating-list-of '((p :minimised :on)
                                       ((share-h () d e) :minimised :on)
                                       ((share-h () f (:minimised (share-v () g h)))))))
         (container (child-item (second floating))))
    (dolist (item '(b d g))
      (is (folded-away-p tree floating item) "~S is folded away" item))
    (dolist (item (list 'a 'p 'f container))
      (is (not (folded-away-p tree floating item)) "~S has its own bar" item))))

(test a-float-settles-as-its-windows-go
  ;; The rule of a floating container makes no exception: one window left is a plain
  ;; float, in the same box (RFC-003 R7)
  (let ((box (apply #'rect *float-box*)))
    (loop for (entry expected)
            in '((((tabbed ())) nil)
                 (((tabbed () (share-v ()))) nil)
                 (((tabbed () (a 2))) ((a)))
                 (((share-h () (tabbed () a))) ((a)))
                 (((tabbed () (:minimised a))) ((a :minimised :on)))
                 (((tabbed () a) :minimised :on) ((a :minimised :on)))
                 (((tabbed () (:minimised (tabbed () a)))) ((a :minimised :on)))
                 (((tabbed () (share-v () a b))) (((tabbed () (share-v () a b)))))
                 (((share-h () (share-v () a b))) (((share-v () a b))))
                 ((a :maximized :on) ((a :maximized :on))))
          for settled = (settled-entry (child-with (first (floating-list-of (list entry)))
                                                   :box box))
          do (is (equal expected (floating-list-form (and settled (list settled))))
                 "~S settled as ~S" entry settled)
             (when settled
               (is (eq box (child-box settled)))
               (is (= 1 (child-weight settled)))))))

;;; SL-041 PHASE-03
(test unsuppressing-an-open-item-changes-nothing
  (let* ((tree (tree-of '(share-h () (:minimised a) (share-v () b c))))
         (floating (floating-list-of '((p) ((share-h () q (:minimised r))))))
         (subjects (list 'b (tree-container-of tree 'b) 'q 'p)))
    (dolist (subject subjects)
      (multiple-value-bind (tree* floating*)
          (unsuppressing tree floating subject)
        (is (eq tree tree*) "~S rebuilt the tree" subject)
        (is (eq floating floating*) "~S rebuilt the floats" subject)))))

(test unsuppressing-keeps-a-siblings-mark
  (let* ((tree (tree-of '(share-h () (:minimised a) (:minimised b))))
         (floating (floating-list-of '((p)))))
    (multiple-value-bind (tree* floating*)
        (unsuppressing tree floating 'b)
      (is (equal '(share-h () (:minimised a) b) (tree-form tree*)))
      (is (eq floating floating*) "the floats changed"))))

(test unsuppressing-clears-the-subject-and-its-ancestors
  (let* ((tree (tree-of
                '(share-h ()
                  (:minimised (share-v ()
                                (:minimised (tabbed ()
                                              (share-h () (:minimised b) c)))))
                  (:minimised (share-v () d)))))
         (floating (floating-list-of '((p)))))
    (multiple-value-bind (tree* floating*)
        (unsuppressing tree floating 'b)
      (is (equal '(share-h ()
                    (share-v () (tabbed () (share-h () b c)))
                    (:minimised (share-v () d)))
                  (tree-form tree*)))
      (is (eq floating floating*) "the floats changed")))
  (let* ((tree (tree-of '(share-h () a)))
         (floating (floating-list-of
                    '((p :minimised :on)
                      ((share-h () q (:minimised (share-v () (:minimised r) s)))
                       :minimised :on)))))
    (multiple-value-bind (tree* floating*)
        (unsuppressing tree floating 'r)
      (is (eq tree tree*))
      (is (equal '((p :minimised :on)
                   ((share-h () q (share-v () r s))))
                 (floating-list-form floating*))))))

;;; SL-040 drop helpers

(test resolved-item-finds-a-whole-float
  (let ((tree (tree-of '(share-h () a)))
        (floating (floating-list-of '((p :maximized :on)))))
    (is (eq 'p (resolved-item tree floating 'p)))))

(test resolved-item-finds-a-tiled-item
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (floating (floating-list-of '((p)))))
    (is (eq 'a (resolved-item tree floating 'a)))
    (is (eq 'c (resolved-item tree floating 'c)))
    (is (eq (tree-container-of tree 'b)
            (resolved-item tree floating (tree-container-of tree 'b))))))

(test resolved-item-finds-an-item-inside-a-floating-container
  (let* ((tree (tree-of '(share-h () a)))
         (floating (floating-list-of '(((share-h () c (share-v () d e))))))
         (container (child-item (first floating))))
    (is (eq 'c (resolved-item tree floating 'c)))
    (is (eq 'e (resolved-item tree floating 'e)))
    (is (eq (tree-container-of container 'd)
            (resolved-item tree floating (tree-container-of container 'd))))))

(test resolved-item-finds-a-container-rebuilt-under-its-id
  (let* ((mint (counting-minter))
         (tree (stamped '(share-h () a (share-v () b c)) mint))
         (floating (list (child (stamped '(share-h () p (share-v () q r)) mint)
                                1 nil nil (rect 0 0 1 1))))
         (old-tiled (tree-container-of tree 'b))
         (old-floating (tree-container-of (child-item (first floating)) 'q))
         (tree* (tree-set-marks tree 'b (constantly '(:maximized :on))))
         (floating* (list (child (tree-set-marks
                                  (child-item (first floating)) 'q
                                  (constantly '(:maximized :on)))
                                  1 nil nil (rect 0 0 1 1)))))
    (is (not (eq old-tiled (tree-container-of tree* 'b))))
    (is (not (eq old-floating
                 (tree-container-of (child-item (first floating*)) 'q))))
    (is (eq (tree-container-of tree* 'b)
            (resolved-item tree* floating* old-tiled)))
    (is (eq (tree-container-of (child-item (first floating*)) 'q)
            (resolved-item tree* floating* old-floating)))))

(test resolved-item-answers-nil-for-an-absent-item
  (let ((tree (tree-of '(share-h () a)))
        (floating (floating-list-of '((p)))))
    (is (null (resolved-item tree floating 'z)))
    (is (null (resolved-item tree floating (stamped '(share-v () q)))))))

(test entry-of-matches-a-float-by-id
  (let* ((mint (counting-minter))
         (container (stamped '(share-h () c d) mint))
         (floating (list (child container 1 nil nil (rect 0 0 1 1))))
         (rebuilt (tree-set-marks container 'c (constantly '(:maximized :on)))))
    (is (not (eq container rebuilt)))
    (is (equal (container-id container) (container-id rebuilt)))
    (is (eq (first floating) (entry-of floating container)))
    (is (eq (first floating) (entry-of floating rebuilt))))
  (let ((plain (floating-list-of '((p)))))
    (is (eq (first plain) (entry-of plain 'p)))
    (is (null (entry-of plain 'z)))))

(test taken-out-from-the-tiled-tree-keeps-marks-and-does-not-normalise
  (let* ((tree (tree-set-marks
                (tree-of '(share-h () (a 2 1/5) ((share-v () (b 3 1/3) (c 4)) 3)))
                'b (constantly '(:maximized :on))))
         (floating (floating-list-of '((p)))))
    (multiple-value-bind (tree* floating* child)
        (taken-out tree floating 'b)
      (is-tree '(share-h () (a 2 1/5) ((share-v () (c 4)) 3)) tree*)
      (is (eq floating floating*))
      (is (eq 'b (child-item child)))
      (is (equal '(:maximized :on) (child-marks child))))))

(test taken-out-from-a-floating-container-keeps-marks-and-does-not-normalise
  (let* ((box (apply #'rect *float-box*))
         (holder (tree-set-marks
                  (tree-of '(share-h () (b 2 1/5) (share-v () c d)))
                  'b (constantly '(:maximized :on))))
         (tree (tree-of '(share-h () a)))
         (floating (list (child holder 1 nil nil box))))
    (multiple-value-bind (tree* floating* child)
        (taken-out tree floating 'b)
      (is (eq tree tree*))
      (is (equal '(share-h () (share-v () c d))
                 (tree-form (child-item (first floating*)))))
      (is (equalp box (child-box (first floating*))))
      (is (eq 'b (child-item child)))
      (is (equal '(:maximized :on) (child-marks child))))))

(test taken-out-of-a-whole-float-returns-its-entry-with-marks-and-box
  (let* ((box (apply #'rect *float-box*))
         (other (rect 3/4 3/4 1/5 1/5))
         (floating (floating-entries
                    (list 'q nil other)
                    (list 'p '(:maximized :on) box)))
         (tree (tree-of '(share-h () a))))
    (multiple-value-bind (tree* floating* child)
        (taken-out tree floating 'p)
      (is (eq tree tree*))
      (is (eq (second floating) child))
      (is (equal '(:maximized :on) (child-marks child)))
      (is (equalp box (child-box child)))
      (is (equal '((q)) (floating-list-form floating*)))
      (is (eq (first floating) (first floating*))))))

(test with-holding-tree-edits-the-tiled-tree-and-leaves-the-floats-eq
  (let ((tree (tree-of '(share-h () (a 2) b)))
        (floating (floating-list-of '((p)))))
    (multiple-value-bind (tree* floating*)
        (with-holding-tree tree floating 'a
                           (lambda (held) (tree-insert held 'x '(:after a))))
      (is-tree '(share-h () (a 2) x b) tree*)
      (is (eq floating floating*)))))

(test with-holding-tree-edits-the-floating-entrys-tree-and-leaves-the-tiled-tree-eq
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () a)))
         (floating (list (child (tree-of '(share-h () c d))
                                1 '(:minimised :on) nil box))))
    (multiple-value-bind (tree* floating*)
        (with-holding-tree tree floating 'c
                           (lambda (held) (tree-insert held 'x '(:after c))))
      (is (eq tree tree*))
      (is (equal '(share-h () c x d)
                 (tree-form (child-item (first floating*)))))
      (is (equalp box (child-box (first floating*))))
      (is (equal '(:minimised :on) (child-marks (first floating*)))))))

(test tree-joined-groups-the-target-slot-with-an-outside-child-keeping-marks
  (let* ((tree (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3)))
                               'a (constantly '(:maximized :on))))
         (child (child 'x 4 '(:minimised :on) 3/7))
         (result (tree-joined tree 'a child 'tabbed))
         (group-child (first (container-children result)))
         (group (child-item group-child)))
    (is-tree '(share-h () ((tabbed () (a 1 1/5) (:minimised x)) 2 1/5) (b 3)) result)
    (is (eq 'tabbed (container-rule group)))
    (is (eql 2 (child-weight group-child)))
    (is (eql 1/5 (child-width group-child)))
    (is (eql 1 (child-weight (tree-child group 'a))))
    (is (eql 1/5 (child-width (tree-child group 'a))))
    (is (equal '(:maximized :on) (child-marks (tree-child group 'a))))
    (is (eql 1 (child-weight (tree-child group 'x))))
    (is (null (child-width (tree-child group 'x))))
    (is (equal '(:minimised :on) (child-marks (tree-child group 'x))))))

(test lifted-entry-lifts-a-plain-float-with-marks-inside-and-box-outside
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () a b)))
         (floating (floating-entries (list 'p '(:maximized :on) box)))
         (entry* (lifted-entry tree floating 'p))
         (container (child-item entry*)))
    (is-tree '(share-h () p) container)
    (is (equal '(:maximized :on) (child-marks (tree-child container 'p))))
    (is (eql 1 (child-weight (tree-child container 'p))))
    (is (null (child-width (tree-child container 'p))))
    (is (equalp box (child-box entry*)))
    (is (null (child-marks entry*)))
    (is (eql 1 (child-weight entry*)))
    (is (null (child-width entry*)))))

(test exchanged-swaps-two-slots-in-one-tree-keeping-slot-fields
  (let ((tree (tree-of '(share-h () (a 2 1/5) (b 3 1/3))))
        (floating (floating-list-of '((p)))))
    (setf tree (tree-set-marks tree 'a (constantly '(:maximized :on)))
          tree (tree-set-marks tree 'b (constantly '(:minimised :on))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'a 'b)
      (is-true applied-p)
      (is (eq floating floating*))
      (is-tree '(share-h () ((:minimised b) 2 1/5) (a 3 1/3)) tree*)
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'a))))
      (is (equal '(:minimised :on) (child-marks (tree-child tree* 'b)))))))

(test exchanged-swaps-two-slots-in-a-floating-containers-tree
  (let* ((inner (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3 1/3)))
                                'a (constantly '(:maximized :on))))
         (box (apply #'rect *float-box*))
         (tree (tree-of '(share-h () z)))
         (floating (list (child inner 1 nil nil box))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'a 'b)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (equal '(share-h () (b 2 1/5) (a 3 1/3))
                 (tree-form (child-item (first floating*)))))
      (is (equalp box (child-box (first floating*))))
      (is (equal '(:maximized :on)
                 (child-marks (tree-child (child-item (first floating*)) 'a)))))))

(test exchanged-swaps-a-tile-with-a-plain-float
  (let* ((box (apply #'rect *float-box*))
         (other (rect 3/4 3/4 1/5 1/5))
         (tree (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3)))
                               'a (constantly '(:maximized :on))))
         (floating (floating-entries
                    (list 'q nil other)
                    (list 'p '(:minimised :on) box))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'a 'p)
      (is-true applied-p)
      (is-tree '(share-h () ((:minimised p) 2 1/5) (b 3)) tree*)
      (is (null (child-box (tree-child tree* 'p))))
      (is (equal '(:minimised :on) (child-marks (tree-child tree* 'p))))
      (is (equal '((q) (a :maximized :on)) (floating-list-form floating*)))
      (is (equalp other (child-box (first floating*))))
      (is (equalp box (child-box (second floating*))))
      (is (eql 1 (child-weight (second floating*))))
      (is (null (child-width (second floating*)))))))

(test exchanged-swaps-a-whole-float-with-a-tile
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3)))
                               'a (constantly '(:fullscreen :on))))
         (floating (floating-entries
                    (list 'p '(:maximized :on) box)
                    (list 'q nil (rect 3/4 3/4 1/5 1/5)))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'p 'a)
      (is-true applied-p)
      (is-tree '(share-h () (p 2 1/5) (b 3)) tree*)
      (is (null (child-box (tree-child tree* 'p))))
      (is (equal '(:maximized :on) (child-marks (tree-child tree* 'p))))
      (is (equal '((a :fullscreen :on) (q)) (floating-list-form floating*)))
      (is (equalp box (child-box (first floating*))))
      (is (eql 1 (child-weight (first floating*))))
      (is (null (child-width (first floating*)))))))

(test exchanged-swaps-a-window-of-a-floating-container-with-a-plain-float
  (let* ((box (apply #'rect *float-box*))
         (other (rect 3/4 3/4 1/5 1/5))
         (inner (tree-set-marks (tree-of '(share-h () (c 2 1/5) d))
                                'c (constantly '(:fullscreen :on))))
         (tree (tree-of '(share-h () a)))
         (floating (list (child inner 1 nil nil box)
                         (first (floating-entries
                                 (list 'p '(:minimised :on) other))))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'c 'p)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (equal '(share-h () ((:minimised p) 2 1/5) d)
                 (tree-form (child-item (first floating*)))))
      (is (equal '(:minimised :on)
                 (child-marks (tree-child (child-item (first floating*)) 'p))))
      (is (null (child-box (tree-child (child-item (first floating*)) 'p))))
      (is (equalp box (child-box (first floating*))))
      (is (equal '((c :fullscreen :on)) (list (second (floating-list-form floating*)))))
      (is (equalp other (child-box (second floating*))))
      (is (eql 1 (child-weight (second floating*))))
      (is (null (child-width (second floating*)))))))

(test exchanged-swaps-a-tile-with-a-window-of-a-floating-container
  (let* ((box (apply #'rect *float-box*))
         (tree (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3)))
                               'a (constantly '(:maximized :on))))
         (inner (tree-set-marks (tree-of '(share-h () (c 3 1/3) (d 4)))
                                'c (constantly '(:fullscreen :on))))
         (floating (list (child inner 1 nil nil box))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'a 'c)
      (is-true applied-p)
      (is-tree '(share-h () (c 2 1/5) (b 3)) tree*)
      (is (equal '(:fullscreen :on) (child-marks (tree-child tree* 'c))))
      (is (null (child-box (tree-child tree* 'c))))
      (is (equal '(share-h () (a 3 1/3) (d 4))
                 (tree-form (child-item (first floating*)))))
      (is (equal '(:maximized :on)
                 (child-marks (tree-child (child-item (first floating*)) 'a))))
      (is (null (child-box (tree-child (child-item (first floating*)) 'a))))
      (is (equalp box (child-box (first floating*)))))))

(test exchanged-swaps-slots-in-two-floating-containers
  (let* ((box1 (apply #'rect *float-box*))
         (box2 (rect 3/4 3/4 1/5 1/5))
         (inner1 (tree-set-marks (tree-of '(share-h () (a 2 1/5) z))
                                 'a (constantly '(:maximized :on))))
         (inner2 (tree-set-marks (tree-of '(share-h () (b 3 1/3) y))
                                 'b (constantly '(:fullscreen :on))))
         (tree (tree-of '(share-h () t)))
         (floating (list (child inner1 1 nil nil box1)
                         (child inner2 1 nil nil box2))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'a 'b)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (equal '(share-h () (b 2 1/5) z)
                 (tree-form (child-item (first floating*)))))
      (is (equal '(share-h () (a 3 1/3) y)
                 (tree-form (child-item (second floating*)))))
      (is (equal '(:fullscreen :on)
                 (child-marks (tree-child (child-item (first floating*)) 'b))))
      (is (equal '(:maximized :on)
                 (child-marks (tree-child (child-item (second floating*)) 'a))))
      (is (null (child-box (tree-child (child-item (first floating*)) 'b))))
      (is (equalp box1 (child-box (first floating*))))
      (is (equalp box2 (child-box (second floating*)))))))

(test exchanged-swaps-two-whole-floats-boxes-and-positions
  (let* ((box1 (apply #'rect *float-box*))
         (box2 (rect 3/4 3/4 1/5 1/5))
         (box3 (rect 1/8 1/8 1/3 1/3))
         (tree (tree-of '(share-h () a)))
         (floating (floating-entries
                    (list 'p '(:maximized :on) box1)
                    (list 'r nil box3)
                    (list 'q '(:minimised :on) box2))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'p 'q)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (equal '((q :minimised :on) (r) (p :maximized :on))
                 (floating-list-form floating*)))
      (is (equalp box1 (child-box (first floating*))))
      (is (equalp box3 (child-box (second floating*))))
      (is (equalp box2 (child-box (third floating*))))
      (dolist (entry (list (first floating*) (third floating*)))
        (is (eql 1 (child-weight entry)))
        (is (null (child-width entry)))))))

(test exchanged-swaps-a-whole-float-with-an-item-in-another-floating-container
  (let* ((box1 (apply #'rect *float-box*))
         (box2 (rect 3/4 3/4 1/5 1/5))
         (inner (tree-set-marks (tree-of '(share-h () (c 2 1/5) d))
                                'c (constantly '(:fullscreen :on))))
         (tree (tree-of '(share-h () a)))
         (floating (list (first (floating-entries
                                 (list 'p '(:maximized :on) box1)))
                         (child inner 1 nil nil box2))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating 'p 'c)
      (is-true applied-p)
      (is (eq tree tree*))
      (is (equal '((c :fullscreen :on)
                   ((share-h () (p 2 1/5) d)))
                 (floating-list-form floating*)))
      (is (equalp box1 (child-box (first floating*))))
      (is (equalp box2 (child-box (second floating*))))
      (is (equal '(:maximized :on)
                 (child-marks (tree-child (child-item (second floating*)) 'p))))
      (is (eql 2 (child-weight (tree-child (child-item (second floating*)) 'p))))
      (is (eql 1/5 (child-width (tree-child (child-item (second floating*)) 'p))))
      (is (null (child-box (tree-child (child-item (second floating*)) 'p)))))))

(test exchanged-declines-an-absent-operand
  (let ((tree (tree-of '(share-h () (a 2) b)))
        (floating (floating-entries (list 'p nil (rect 0 0 1 1)))))
    (dolist (pair (list (list 'a 'z) (list 'z 'a) (list 'p 'z)
                        (list 'z 'p) (list 'z 'y)))
      (multiple-value-bind (tree* floating* applied-p)
          (exchanged tree floating (first pair) (second pair))
        (is (null applied-p) "~S should decline" pair)
        (is (eq tree tree*) "~S rebuilt the tree" pair)
        (is (eq floating floating*) "~S rebuilt the floats" pair)))))

(test exchanged-declines-when-one-holds-the-other
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (container (tree-container-of tree 'b))
         (box (rect 0 0 1 1))
         (float-container (tree-of '(share-v () d e)))
         (floating (floating-entries (list float-container nil box))))
    (flet ((declines (a b)
             (multiple-value-bind (tree* floating* applied-p)
                 (exchanged tree floating a b)
               (is (null applied-p) "~S ~S should decline" a b)
               (is (eq tree tree*) "~S ~S rebuilt the tree" a b)
               (is (eq floating floating*) "~S ~S rebuilt the floats" a b))))
      (declines container 'b)
      (declines 'b container)
      (declines float-container 'd)
      (declines 'd float-container)
      (declines 'a 'a))))

(test exchanged-swaps-a-whole-floating-container-with-a-tile
  (let* ((box (apply #'rect *float-box*))
         (float-container (tree-of '(share-h () c d)))
         (tree (tree-set-marks (tree-of '(share-h () (a 2 1/5) (b 3)))
                               'a (constantly '(:fullscreen :on))))
         (floating (floating-entries
                    (list float-container '(:minimised :on) box))))
    (multiple-value-bind (tree* floating* applied-p)
        (exchanged tree floating float-container 'a)
      (is-true applied-p)
      (is-tree '(share-h () ((:minimised (share-h () c d)) 2 1/5) (b 3)) tree*)
      (let ((container-child (tree-child tree* float-container)))
        (is (null (child-box container-child)))
        (is (equal '(:minimised :on) (child-marks container-child))))
      (is (equal '((a :fullscreen :on)) (floating-list-form floating*)))
      (is (equalp box (child-box (first floating*))))
      (is (eql 1 (child-weight (first floating*))))
      (is (null (child-width (first floating*)))))))
