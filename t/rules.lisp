;;;; The rule form: placement and rule traits. See design § Rules.

(in-package #:orrery/tests)

(def-suite* rule-form :in :unit)

(test rule-traits-default-for-an-untraited-symbol
  (let ((traits (rule-traits (make-symbol "UNTRAITED"))))
    (is (rule-traits-p traits))
    (is (null (rule-traits-axis traits)))
    (is (null (rule-traits-transparent-p traits)))
    (is (null (rule-traits-move-edge traits)))))

(test rule-traits-set-is-read-back-on-the-next-call
  (let ((rule (make-symbol "TRAITED")))
    (setf (rule-traits rule)
          (make-rule-traits :axis :horizontal :transparent-p t
                            :move-edge 'some-handler))
    (let ((traits (rule-traits rule)))
      (is (eq :horizontal (rule-traits-axis traits)))
      (is-true (rule-traits-transparent-p traits))
      (is (eq 'some-handler (rule-traits-move-edge traits))))
    ;; traits belong to the symbol: another symbol keeps the defaults
    (is (null (rule-traits-axis (rule-traits (make-symbol "OTHER")))))))

(test rule-traits-set-again-replaces-the-traits
  (let ((rule (make-symbol "CHANGED")))
    (setf (rule-traits rule) (make-rule-traits :axis :horizontal))
    (setf (rule-traits rule) (make-rule-traits :axis :vertical))
    (is (eq :vertical (rule-traits-axis (rule-traits rule))))))

(test placement-visible-defaults-to-true
  (let* ((r (rect 0 0 10 10))
         (p (placement r)))
    (is (placement-p p))
    (is (eq r (placement-rect p)))
    (is-true (placement-visible-p p))))

(test placement-takes-an-explicit-visibility
  (let ((r (rect 0 0 10 10)))
    (is-false (placement-visible-p (placement r nil)))
    (is-true (placement-visible-p (placement r t)))))

;;;; The built-in rules and edge moves. See design § Rules → Built-in rules
;;;; and § The tree and its edits → Resize: moving an edge.
;;;;
;;;; WITH-RULES and IS-TREE come from t/tree-literal.lisp. An untraited rule
;;;; here is a bare MAKE-SYMBOL.
;;;; Built-in traits are only ever read, never set.

(defparameter *tile* (rect 10 20 120 60)
  "The rect the rule tests lay out: an offset origin catches a rule that
forgets x or y.")

(defun placement-form (placement)
  "PLACEMENT as data: (x y width height), plus :hidden when not visible."
  (let ((rect (placement-rect placement)))
    (append (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect))
            (unless (placement-visible-p placement) '(:hidden)))))

(defun placements-of (rule child-forms &key params (rect *tile*) (active 0))
  "The placements, as data, that RULE gives the children written as
CHILD-FORMS (tree-literal child forms). ACTIVE indexes the active child."
  (let ((children (container-children (tree-of (list* 'host nil child-forms)))))
    (mapcar #'placement-form
            (funcall rule children params rect (nth active children)))))

(defun move-edge-form (form window edge delta)
  "The literal of the tree FORM after moving WINDOW's EDGE by DELTA."
  (tree-form (tree-move-edge (tree-of form) window edge delta)))

(defmacro is-unchanged (form window edge delta)
  "Check that moving WINDOW's EDGE of the tree FORM returns the tree itself."
  `(let* ((tree (tree-of ,form))
          (moved (tree-move-edge tree ,window ,edge ,delta)))
     (is (eq tree moved) "~S ~S ~S by ~S gave ~S" (tree-form tree) ,window ,edge
         ,delta (tree-form moved))))

(defun child-share (tree window)
  "WINDOW's weight as a share of the root's total weight."
  (let ((children (container-children tree)))
    (/ (child-weight (find window children :key #'child-item))
       (reduce #'+ children :key #'child-weight))))

(def-suite* built-in-rules :in :unit)

;;; share-h

(test share-h-one-child-gets-the-whole-rect
  (is (equal '((10 20 120 60)) (placements-of 'share-h '(a)))))

(test share-h-two-children-split-the-width-evenly
  (is (equal '((10 20 60 60) (70 20 60 60))
             (placements-of 'share-h '(a b)))))

(test share-h-several-children-split-the-width-by-weight
  ;; weights 1 2 3 of 6: widths 20 40 60 at x 10, 30, 70
  (is (equal '((10 20 20 60) (30 20 40 60) (70 20 60 60))
             (placements-of 'share-h '(a (b 2) (c 3))))))

(test share-h-keeps-non-integer-sizes-exact
  ;; weights 1 2 of 3 on width 100: 100/3 and 200/3; second starts 10 + 100/3
  (is (equal '((10 20 100/3 60) (130/3 20 200/3 60))
             (placements-of 'share-h '(a (b 2)) :rect (rect 10 20 100 60)))))

;;; share-v

(test share-v-one-child-gets-the-whole-rect
  (is (equal '((10 20 120 60)) (placements-of 'share-v '(a)))))

(test share-v-several-children-split-the-height-evenly
  ;; heights 20 at y 20, 40, 60
  (is (equal '((10 20 120 20) (10 40 120 20) (10 60 120 20))
             (placements-of 'share-v '(a b c)))))

(test share-v-two-children-split-the-height-by-weight
  ;; weights 1 3 of 4: heights 15 and 45; second at y 20 + 15
  (is (equal '((10 20 120 15) (10 35 120 45))
             (placements-of 'share-v '(a (b 3))))))

(test share-v-keeps-non-integer-sizes-exact
  ;; weights 1 2 of 3 on height 50: 50/3 and 100/3; second at y 20 + 50/3
  (is (equal '((10 20 120 50/3) (10 110/3 120 100/3))
             (placements-of 'share-v '(a (b 2)) :rect (rect 10 20 120 50)))))

;;; master-stack

(test master-stack-one-child-gets-the-whole-rect
  (is (equal '((10 20 120 60)) (placements-of 'master-stack '(m)))))

(test master-stack-one-child-ignores-a-non-default-ratio
  (is (equal '((10 20 120 60))
             (placements-of 'master-stack '(m) :params '(:ratio 1/3)))))

(test master-stack-two-children-split-the-width-at-the-default-ratio
  ;; ratio 1/2: master 60 wide, stack from x 70, 60 wide
  (is (equal '((10 20 60 60) (70 20 60 60))
             (placements-of 'master-stack '(m a)))))

(test master-stack-stack-children-share-the-height-by-weight
  ;; stack weights 1 3 of 4 on height 60: 15 and 45
  (is (equal '((10 20 60 60) (70 20 60 15) (70 35 60 45))
             (placements-of 'master-stack '(m a (b 3))))))

(test master-stack-uses-the-ratio-param
  ;; ratio 1/3: master 40 wide, stack from x 50, 80 wide, heights 30
  (is (equal '((10 20 40 60) (50 20 80 30) (50 50 80 30))
             (placements-of 'master-stack '(m a b) :params '(:ratio 1/3)))))

(test master-stack-keeps-a-non-integer-ratio-exact
  ;; ratio 2/7: master 120 * 2/7 = 240/7; stack from x 10 + 240/7 = 310/7,
  ;; 120 * 5/7 = 600/7 wide
  (is (equal '((10 20 240/7 60) (310/7 20 600/7 60))
             (placements-of 'master-stack '(m a) :params '(:ratio 2/7)))))

(test master-stack-ignores-the-master-weight
  (is (equal (placements-of 'master-stack '(m a (b 3)))
             (placements-of 'master-stack '((m 7) a (b 3))))))

;;; overlay

(test overlay-one-child-gets-the-whole-rect-and-is-visible
  (is (equal '((10 20 120 60)) (placements-of 'overlay '(a)))))

(test overlay-two-children-show-only-the-active-one
  (is (equal '((10 20 120 60 :hidden) (10 20 120 60))
             (placements-of 'overlay '(a b) :active 1))))

(test overlay-several-children-all-get-the-whole-rect
  (is (equal '((10 20 120 60) (10 20 120 60 :hidden) (10 20 120 60 :hidden))
             (placements-of 'overlay '(a (b 2) (c 5)) :active 0))))

;;; traits

(test share-h-traits-are-horizontal-and-transparent-with-the-default-move
  (let ((traits (rule-traits 'share-h)))
    (is (eq :horizontal (rule-traits-axis traits)))
    (is-true (rule-traits-transparent-p traits))
    (is (null (rule-traits-move-edge traits)))))

(test share-v-traits-are-vertical-and-transparent-with-the-default-move
  (let ((traits (rule-traits 'share-v)))
    (is (eq :vertical (rule-traits-axis traits)))
    (is-true (rule-traits-transparent-p traits))
    (is (null (rule-traits-move-edge traits)))))

(test master-stack-traits-are-horizontal-and-transparent-with-its-own-move
  (let ((traits (rule-traits 'master-stack)))
    (is (eq :horizontal (rule-traits-axis traits)))
    (is-true (rule-traits-transparent-p traits))
    (is (eq 'master-stack-move-edge (rule-traits-move-edge traits)))))

(test overlay-traits-have-no-axis-are-opaque-and-ignore-edge-moves
  (let ((traits (rule-traits 'overlay)))
    (is (null (rule-traits-axis traits)))
    (is-false (rule-traits-transparent-p traits))
    (is (eq 'ignore-edge-move (rule-traits-move-edge traits)))))

(test normalise-collapses-a-one-child-share-h
  (is-tree '(outer () x a) (normalise (tree-of '(outer () x (share-h () a))))))

(test normalise-collapses-a-one-child-share-v
  (is-tree '(outer () x a) (normalise (tree-of '(outer () x (share-v () a))))))

(test normalise-collapses-a-one-child-master-stack
  (is-tree '(outer () x a)
           (normalise (tree-of '(outer () x (master-stack (:ratio 1/3) a))))))

(test normalise-keeps-a-one-child-overlay
  (is-tree '(outer () x (overlay () a))
           (normalise (tree-of '(outer () x (overlay () a))))))

;;;; Edge moves

(def-suite* edge-moves :in :unit)

;;; clamp-transfer

(test minimum-share-defaults-to-one-twentieth
  (is (eql 1/20 *minimum-share*)))

(test clamp-transfer-passes-a-delta-the-floor-allows
  (is (eql 1/10 (clamp-transfer 1/2 1/2 1/10)))
  (is (eql -1/10 (clamp-transfer 1/2 1/2 -1/10))))

(test clamp-transfer-of-zero-is-zero
  (is (eql 0 (clamp-transfer 1/2 1/2 0))))

(test clamp-transfer-growing-stops-at-the-givers-floor
  ;; giver 1/4 may lose 1/4 - 1/20 = 1/5
  (is (eql 1/5 (clamp-transfer 3/4 1/4 1/2))))

(test clamp-transfer-shrinking-stops-at-the-growers-floor
  ;; grower 3/10 may lose 3/10 - 1/20 = 1/4
  (is (eql -1/4 (clamp-transfer 3/10 7/10 -1/2))))

(test clamp-transfer-never-shrinks-a-giver-at-or-below-the-floor
  (is (eql 0 (clamp-transfer 19/20 1/20 1/10)))
  (is (eql 0 (clamp-transfer 99/100 1/100 1/10))))

(test clamp-transfer-never-shrinks-a-grower-at-or-below-the-floor
  (is (eql 0 (clamp-transfer 1/20 19/20 -1/10)))
  (is (eql 0 (clamp-transfer 1/100 99/100 -1/10))))

(test clamp-transfer-lets-a-side-at-or-below-the-floor-grow
  (is (eql 1/10 (clamp-transfer 1/20 19/20 1/10)))
  (is (eql 1/10 (clamp-transfer 1/100 99/100 1/10)))
  (is (eql -1/10 (clamp-transfer 19/20 1/20 -1/10)))
  (is (eql -1/10 (clamp-transfer 99/100 1/100 -1/10))))

(test clamp-transfer-follows-minimum-share
  ;; giver 1/5: default floor 1/20 leaves 3/20, floor 1/10 leaves 1/10
  (is (eql 3/20 (clamp-transfer 4/5 1/5 1/2)))
  (let ((*minimum-share* 1/10))
    (is (eql 1/10 (clamp-transfer 4/5 1/5 1/2)))
    (is (eql -1/10 (clamp-transfer 1/5 4/5 -1/2)))))

;;; trade-weight

(defun trade-weights (form grower giver delta)
  "The weights of FORM's children after TRADE-WEIGHT, GROWER and GIVER being
indices into them."
  (let ((children (container-children (tree-of form))))
    (mapcar #'child-weight
            (trade-weight children (nth grower children) (nth giver children)
                          delta))))

(test trade-weight-moves-weight-from-giver-to-grower
  ;; 3 children of weight 1, share 1/3 each: 1/10 of the extent is 3/10
  (is (equal '(1 13/10 7/10) (trade-weights '(host () a b c) 1 2 1/10)))
  (is (equal '(13/10 1 7/10) (trade-weights '(host () a b c) 2 0 -1/10))))

(test trade-weight-keeps-the-sum-of-the-pair
  (let ((weights (trade-weights '(host () a (b 2) (c 3) d) 1 2 1/10)))
    ;; share of 7 total: 1/10 of the extent is 7/10
    (is (equal '(1 27/10 23/10 1) weights))
    (is (= 5 (+ (second weights) (third weights))))))

(test trade-weight-leaves-the-other-children-the-same-objects
  (let* ((children (container-children (tree-of '(host () a b c d))))
         (traded (trade-weight children (second children) (third children) 1/10)))
    (is (eq (first children) (first traded)))
    (is (eq (fourth children) (fourth traded)))
    (is (equal (mapcar #'child-item children) (mapcar #'child-item traded)))))

(test trade-weight-takes-shares-of-the-list-it-is-given
  ;; the stack (b c) has total weight 2: 1/10 of the extent is 1/5
  (let* ((children (container-children (tree-of '(host () (m 5) b c))))
         (stack (rest children))
         (traded (trade-weight stack (first stack) (second stack) 1/10)))
    (is (equal '(6/5 4/5) (mapcar #'child-weight traded)))))

(test trade-weight-returns-the-same-list-when-the-clamp-allows-nothing
  ;; weights 1 and 19: a is at the floor, 1/20
  (let* ((children (container-children (tree-of '(host () a (b 19)))))
         (a (first children))
         (b (second children)))
    (is (eq children (trade-weight children b a 1/10)))
    (is (eq children (trade-weight children a b -1/10)))))

;;; default handler: share-h

(test share-h-right-edge-grows-the-window-into-the-next-sibling
  ;; shares 1/3: 1/10 of the extent is 3/10
  (is (equal '(share-h () a (b 13/10) (c 7/10))
             (move-edge-form '(share-h () a b c) 'b :right 1/10))))

(test share-h-left-edge-grows-the-window-into-the-previous-sibling
  (is (equal '(share-h () (a 7/10) (b 13/10) c)
             (move-edge-form '(share-h () a b c) 'b :left 1/10))))

(test share-h-negative-delta-on-the-right-edge-shrinks-the-window
  (is (equal '(share-h () a (b 7/10) (c 13/10))
             (move-edge-form '(share-h () a b c) 'b :right -1/10))))

(test share-h-negative-delta-on-the-left-edge-shrinks-the-window
  (is (equal '(share-h () (a 13/10) (b 7/10) c)
             (move-edge-form '(share-h () a b c) 'b :left -1/10))))

(test share-h-edges-across-the-axis-do-nothing
  (dolist (edge '(:top :bottom))
    (is-unchanged '(share-h () a b c) 'b edge 1/10)
    (is-unchanged '(share-h () a b c) 'b edge -1/10)))

(test share-h-edges-at-the-ends-of-the-container-do-nothing
  (dolist (delta '(1/10 -1/10))
    (is-unchanged '(share-h () a b c) 'a :left delta)
    (is-unchanged '(share-h () a b c) 'c :right delta)))

(test share-h-end-windows-move-their-inner-edges
  (is (equal '(share-h () (a 13/10) (b 7/10) c)
             (move-edge-form '(share-h () a b c) 'a :right 1/10)))
  (is (equal '(share-h () a (b 7/10) (c 13/10))
             (move-edge-form '(share-h () a b c) 'c :left 1/10))))

;;; default handler: share-v

(test share-v-bottom-edge-grows-the-window-into-the-next-sibling
  (is (equal '(share-v () a (b 13/10) (c 7/10))
             (move-edge-form '(share-v () a b c) 'b :bottom 1/10))))

(test share-v-top-edge-grows-the-window-into-the-previous-sibling
  (is (equal '(share-v () (a 7/10) (b 13/10) c)
             (move-edge-form '(share-v () a b c) 'b :top 1/10))))

(test share-v-negative-delta-on-the-bottom-edge-shrinks-the-window
  (is (equal '(share-v () a (b 7/10) (c 13/10))
             (move-edge-form '(share-v () a b c) 'b :bottom -1/10))))

(test share-v-negative-delta-on-the-top-edge-shrinks-the-window
  (is (equal '(share-v () (a 13/10) (b 7/10) c)
             (move-edge-form '(share-v () a b c) 'b :top -1/10))))

(test share-v-edges-across-the-axis-do-nothing
  (dolist (edge '(:left :right))
    (is-unchanged '(share-v () a b c) 'b edge 1/10)
    (is-unchanged '(share-v () a b c) 'b edge -1/10)))

(test share-v-edges-at-the-ends-of-the-container-do-nothing
  (dolist (delta '(1/10 -1/10))
    (is-unchanged '(share-v () a b c) 'a :top delta)
    (is-unchanged '(share-v () a b c) 'c :bottom delta)))

;;; default handler: no axis, generally

(test a-rule-with-no-axis-does-nothing-for-every-edge
  (let ((rule (make-symbol "NO-AXIS")))
    (dolist (edge '(:left :right :top :bottom))
      (is-unchanged (list rule () 'a 'b 'c) 'b edge 1/10))))

(test edge-move-of-an-unknown-window-changes-nothing
  (is-unchanged '(share-h () a b c) 'absent :right 1/10)
  (is-unchanged '(share-h () a b c) nil :right 1/10))

(test edge-move-changes-only-the-two-traded-weights
  (is (equal '(1 27/10 23/10 1)
             (mapcar #'child-weight
                     (container-children
                      (tree-move-edge (tree-of '(share-h () a (b 2) (c 3) d))
                                      'b :right 1/10))))))

(test edge-move-in-a-nested-container-rebuilds-only-that-container
  (is (equal '(outer () x (share-h () (a 6/5) (b 4/5)))
             (move-edge-form '(outer () x (share-h () a b)) 'a :right 1/10))))

(test edge-move-steps-the-same-share-on-every-press
  ;; b's share: 1/3, then 13/30, then 16/30; each press moves it by delta
  (let* ((tree0 (tree-of '(share-h () a b c)))
         (tree1 (tree-move-edge tree0 'b :right 1/10))
         (tree2 (tree-move-edge tree1 'b :right 1/10)))
    (is (eql 1/10 (- (child-share tree1 'b) (child-share tree0 'b))))
    (is (eql 1/10 (- (child-share tree2 'b) (child-share tree1 'b))))))

;;; master-stack-move-edge: the divider

(test master-stack-master-right-edge-grows-the-ratio
  (is (equal '(master-stack (:ratio 3/5) m a b)
             (move-edge-form '(master-stack () m a b) 'm :right 1/10)))
  (is (equal '(master-stack (:ratio 7/10) m a b)
             (move-edge-form '(master-stack (:ratio 3/5) m a b) 'm :right 1/10))))

(test master-stack-master-right-edge-with-negative-delta-shrinks-the-ratio
  (is (equal '(master-stack (:ratio 2/5) m a b)
             (move-edge-form '(master-stack () m a b) 'm :right -1/10))))

(test master-stack-stack-left-edge-shrinks-the-ratio
  (is (equal '(master-stack (:ratio 2/5) m a b)
             (move-edge-form '(master-stack () m a b) 'a :left 1/10)))
  (is (equal '(master-stack (:ratio 2/5) m a b)
             (move-edge-form '(master-stack () m a b) 'b :left 1/10))))

(test master-stack-stack-left-edge-with-negative-delta-grows-the-ratio
  (is (equal '(master-stack (:ratio 3/5) m a b)
             (move-edge-form '(master-stack () m a b) 'a :left -1/10))))

(test master-stack-divider-clamps-the-giver-at-the-floor
  ;; ratio 3/5, stack 2/5 may lose 2/5 - 1/20 = 7/20: 3/5 + 7/20 = 19/20
  (is (equal '(master-stack (:ratio 19/20) m a)
             (move-edge-form '(master-stack (:ratio 3/5) m a) 'm :right 1/2)))
  ;; ratio 2/5, master may lose 7/20: 2/5 - 7/20 = 1/20
  (is (equal '(master-stack (:ratio 1/20) m a)
             (move-edge-form '(master-stack (:ratio 2/5) m a) 'a :left 1/2))))

(test master-stack-divider-clamps-the-shrinking-grower-at-the-floor
  ;; master 3/5 may lose 3/5 - 1/20 = 11/20: 3/5 - 11/20 = 1/20
  (is (equal '(master-stack (:ratio 1/20) m a)
             (move-edge-form '(master-stack (:ratio 3/5) m a) 'm :right -1))))

(test master-stack-divider-clamps-the-stack-shrinking-at-the-floor
  ;; stack 2/5 may lose 7/20: ratio 3/5 + 7/20 = 19/20
  (is (equal '(master-stack (:ratio 19/20) m a)
             (move-edge-form '(master-stack (:ratio 3/5) m a) 'a :left -1))))

(test master-stack-ratio-below-the-floor-cannot-shrink-the-master
  (is-unchanged '(master-stack (:ratio 1/100) m a) 'm :right -1/10)
  (is-unchanged '(master-stack (:ratio 1/100) m a) 'a :left 1/10))

(test master-stack-ratio-below-the-floor-can-grow-the-master
  (is (equal '(master-stack (:ratio 11/100) m a)
             (move-edge-form '(master-stack (:ratio 1/100) m a) 'm :right 1/10)))
  (is (equal '(master-stack (:ratio 11/100) m a)
             (move-edge-form '(master-stack (:ratio 1/100) m a) 'a :left -1/10))))

(test master-stack-ratio-below-the-floor-grows-the-master-to-the-stacks-floor
  ;; stack 99/100 may lose 99/100 - 1/20 = 47/50: 1/100 + 47/50 = 19/20
  (is (equal '(master-stack (:ratio 19/20) m a)
             (move-edge-form '(master-stack (:ratio 1/100) m a) 'm :right 1))))

(test master-stack-ratio-above-the-floor-complement-cannot-grow-the-master
  (is-unchanged '(master-stack (:ratio 99/100) m a) 'm :right 1/10)
  (is-unchanged '(master-stack (:ratio 99/100) m a) 'a :left -1/10))

(test master-stack-ratio-above-the-floor-complement-can-shrink-the-master
  (is (equal '(master-stack (:ratio 89/100) m a)
             (move-edge-form '(master-stack (:ratio 99/100) m a) 'm :right -1/10)))
  (is (equal '(master-stack (:ratio 89/100) m a)
             (move-edge-form '(master-stack (:ratio 99/100) m a) 'a :left 1/10))))

;;; master-stack-move-edge: the stack

(test master-stack-stack-bottom-edge-trades-with-the-window-below
  ;; the stack (a b c) has total 3, master weight excluded: 1/10 is 3/10
  (is (equal '(master-stack () (m 3) a (b 13/10) (c 7/10))
             (move-edge-form '(master-stack () (m 3) a b c) 'b :bottom 1/10))))

(test master-stack-stack-top-edge-trades-with-the-window-above
  (is (equal '(master-stack () (m 3) (a 7/10) (b 13/10) c)
             (move-edge-form '(master-stack () (m 3) a b c) 'b :top 1/10))))

(test master-stack-stack-vertical-edges-with-negative-delta-shrink-the-window
  (is (equal '(master-stack () m a (b 7/10) (c 13/10))
             (move-edge-form '(master-stack () m a b c) 'b :bottom -1/10)))
  (is (equal '(master-stack () m (a 13/10) (b 7/10) c)
             (move-edge-form '(master-stack () m a b c) 'b :top -1/10))))

(test master-stack-first-stack-window-top-edge-does-nothing
  (is-unchanged '(master-stack () m a b) 'a :top 1/10)
  (is-unchanged '(master-stack () m a b) 'a :top -1/10))

(test master-stack-last-stack-window-bottom-edge-does-nothing
  (is-unchanged '(master-stack () m a b) 'b :bottom 1/10)
  (is-unchanged '(master-stack () m a b) 'b :bottom -1/10))

(test master-stack-stack-vertical-edges-leave-the-ratio-and-master-alone
  (is (equal '(master-stack (:ratio 1/3) (m 3) a (b 13/10) (c 7/10))
             (move-edge-form '(master-stack (:ratio 1/3) (m 3) a b c) 'b :bottom 1/10))))

(test master-stack-master-has-no-left-top-or-bottom-edge-move
  (dolist (edge '(:left :top :bottom))
    (is-unchanged '(master-stack () m a b) 'm edge 1/10)
    (is-unchanged '(master-stack () m a b) 'm edge -1/10)))

(test master-stack-stack-windows-have-no-right-edge-move
  (dolist (window '(a b))
    (is-unchanged '(master-stack () m a b) window :right 1/10)
    (is-unchanged '(master-stack () m a b) window :right -1/10)))

(test master-stack-one-child-every-edge-does-nothing
  (dolist (edge '(:left :right :top :bottom))
    (dolist (delta '(1/10 -1/10))
      (is-unchanged '(master-stack () m) 'm edge delta)
      (is-unchanged '(master-stack (:ratio 3/5) m) 'm edge delta))))

(test master-stack-one-child-adds-no-ratio-key
  (is (equal '(master-stack () m)
             (move-edge-form '(master-stack () m) 'm :right 1/10))))

;;; ignore-edge-move

(test ignore-edge-move-returns-the-container-itself
  (let ((container (tree-of '(overlay () a b))))
    (dolist (edge '(:left :right :top :bottom))
      (is (eq container
              (ignore-edge-move container (first (container-children container))
                                edge 1/10))))))

(test overlay-edge-moves-leave-the-tree-unchanged
  (dolist (edge '(:left :right :top :bottom))
    (is-unchanged '(overlay () a b) 'a edge 1/10)
    (is-unchanged '(overlay () a b) 'b edge -1/10)))
