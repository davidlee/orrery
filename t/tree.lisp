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
      (dolist (window '(nil a b absent))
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

(test tree-container-of-defaults-to-the-root
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (is (eq tree (tree-container-of tree nil)))
    (is (eq tree (tree-container-of tree 'absent)))))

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

(test resolve-position-sends-an-absent-after-window-last
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (is (eq :first (resolve-position tree :first)))
    (is (eq :last (resolve-position tree :last)))
    (is (equal '(:after a) (resolve-position tree '(:after a))))
    (is (equal '(:after b) (resolve-position tree '(:after b))))
    (is (eq :last (resolve-position tree '(:after absent))))))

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
           (tree-set-rule (tree-of '(outer (:ratio 3/5) (a 2) b)) nil 'stack)))

(test tree-set-rule-addresses-the-root-for-nil-and-the-holder-otherwise
  (let ((tree (tree-of '(outer () a (inner (:k 1) b (c 2))))))
    (is-tree '(stack () a (inner (:k 1) b (c 2))) (tree-set-rule tree nil 'stack))
    (is-tree '(stack () a (inner (:k 1) b (c 2))) (tree-set-rule tree 'a 'stack))
    (is-tree '(outer () a (stack (:k 1) b (c 2))) (tree-set-rule tree 'c 'stack))))

(test tree-set-rule-works-on-an-empty-root
  (is-tree '(stack ()) (tree-set-rule (tree-of '(outer ())) nil 'stack)))

(test tree-set-rule-to-the-current-rule-returns-its-input
  (let ((tree (tree-of '(outer () a (inner () b)))))
    (is (eq tree (tree-set-rule tree nil 'outer)))
    (is (eq tree (tree-set-rule tree 'b 'inner)))))

;;; tree-set-param

(test tree-set-param-sets-a-param-on-the-root-for-nil
  (let ((result (tree-set-param (tree-of '(outer () a b)) nil :ratio 1/2)))
    (is (eql 1/2 (getf (container-params result) :ratio)))
    (is (equal '(a b) (tree-windows result)))))

(test tree-set-param-addresses-the-container-holding-the-window
  (let ((result (tree-set-param (tree-of '(outer () a (inner () b c))) 'c :side :left)))
    (is-tree '(outer () a (inner (:side :left) b c)) result)))

(test tree-set-param-converts-a-float-to-a-rational
  (let ((result (tree-set-param (tree-of '(outer ())) nil :ratio 0.25)))
    (is (eql 1/4 (getf (container-params result) :ratio))))
  (is (eql 2 (getf (container-params (tree-set-param (tree-of '(outer ())) nil :n 2.0))
                   :n))))

(test tree-set-param-replaces-an-existing-key-and-keeps-the-rest
  (let ((params (container-params
                 (tree-set-param (tree-of '(outer (:ratio 1/2 :side :left)))
                                 nil :ratio 3/4))))
    (is (eql 3/4 (getf params :ratio)))
    (is (eq :left (getf params :side)))
    ;; replaced, not shadowed: one entry per key
    (is (= 4 (length params)))))

(test tree-set-param-to-the-current-value-returns-its-input
  (let ((tree (tree-of '(outer (:side :left :ratio 1/2) a (inner (:k 1) b)))))
    (is (eq tree (tree-set-param tree nil :ratio 1/2)))
    (is (eq tree (tree-set-param tree nil :ratio 0.5)))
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
