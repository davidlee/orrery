;;;; Direction handlers and directional move. See design § Rules and
;;;; direction and § Directional move.
;;;;
;;;; Handlers answer with child structs (EQ). ANSWER-DATA reads an answer as
;;;; data, naming the child's item, so tests compare literals. WITH-RULES,
;;;; WITH-RULE-TRAITS, NAMED-FORM and TREE-OF come from the tree-literal and
;;;; named-tree files, *SHARE-AXES* from t/rules.lisp.

(in-package #:orrery/tests)

(def-suite* direction-answers :in :unit)

(defun answer-data (answer)
  "ANSWER, a handler's answer, as data: a position (:before CHILD) or (:after
CHILD) names the child's item in place of the child."
  (if (and (consp answer) (child-p (second answer)))
      (list (first answer) (child-item (second answer)))
      answer))

(defun direction-answer (question form window side &rest inputs)
  "The answer, as data, that the handler of the container FORM's rule gives for
QUESTION (:step, :beside or :entry), about WINDOW's child (none for :entry),
SIDE and INPUTS."
  (let* ((container (tree-of form))
         (handler (rule-handler (container-rule container) question))
         (child (find window (container-children container) :key #'child-item)))
    (answer-data (if (eq question :entry)
                     (apply handler container side inputs)
                     (apply handler container child side inputs)))))

(defun is-answers (form cases &rest inputs)
  "Check, for the container FORM and each of CASES, (QUESTION WINDOW SIDE
EXPECTED), that the answer is EXPECTED when the handler is given INPUTS."
  (loop for (question window side expected) in cases
        do (is (equal expected
                      (apply #'direction-answer question form window side inputs))
               "~S about ~S towards ~S in ~S with ~S" question window side form inputs)))

(defparameter *sides* '(:left :right :top :bottom))

;;; default-step, default-beside and default-entry: a rule with an axis

(test default-step-goes-to-the-neighbour-along-the-axis
  (loop for (rule before after . across) in *share-axes*
        do (is-answers `(,rule () a b c)
                       `((:step b ,after (:after c))
                         (:step b ,before (:before a))
                         (:step a ,after (:after b))
                         (:step c ,before (:before b))
                         (:step a ,before nil)
                         (:step c ,after nil)
                         ,@(loop for side in across
                                 collect `(:step b ,side nil))))))

(test default-step-of-a-lone-child-is-nil-on-every-side
  (loop for (rule) in *share-axes*
        do (is-answers `(,rule () a)
                       (loop for side in *sides* collect `(:step a ,side nil)))))

(test default-beside-is-before-or-after-the-child-along-the-axis
  (loop for (rule before after . across) in *share-axes*
        do (loop for window in '(a b c)
                 do (is-answers `(,rule () a b c)
                                `((:beside ,window ,after (:after ,window))
                                  (:beside ,window ,before (:before ,window))
                                  ,@(loop for side in across
                                          collect `(:beside ,window ,side nil)))))))

(test default-entry-lands-at-the-near-end-along-the-axis-and-by-anchor-across
  (loop for (rule before after . across) in *share-axes*
        do (is-answers `(,rule () a b c)
                       `((:entry nil ,after :first)
                         (:entry nil ,before :last)
                         ,@(loop for side in across
                                 collect `(:entry nil ,side (:after a)))))
           (loop for side in across
                 do (is-answers `(,rule () a b c) `((:entry nil ,side (:after b)))
                                :history '(b))
                    (is-answers `(,rule () a b c) `((:entry nil ,side (:after c)))
                                :entry-position :last))))

(test default-entry-along-the-axis-ignores-the-inputs
  (loop for (rule before after) in *share-axes*
        do (is-answers `(,rule () a b c)
                       `((:entry nil ,after :first) (:entry nil ,before :last))
                       :history '(c) :entry-position :last)))

;;; the same, for a rule with no axis: overlay and an untraited rule

(defun call-with-no-axis-rules (function)
  "Call FUNCTION with each rule of no axis: overlay, and an untraited symbol."
  (with-rules ((untraited))
    (dolist (rule (list 'overlay untraited))
      (funcall function rule))))

(test default-step-of-a-rule-with-no-axis-goes-by-order
  (call-with-no-axis-rules
   (lambda (rule)
     (is-answers `(,rule () a b c)
                 '((:step b :right (:after c)) (:step b :bottom (:after c))
                   (:step b :left (:before a)) (:step b :top (:before a))
                   (:step c :right nil) (:step c :bottom nil)
                   (:step a :left nil) (:step a :top nil)
                   (:step a :right (:after b)) (:step c :top (:before b)))))))

(test default-beside-of-a-rule-with-no-axis-is-nil-on-every-side
  (call-with-no-axis-rules
   (lambda (rule)
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:beside b ,side nil))))))

(test default-entry-of-a-rule-with-no-axis-is-after-the-anchor
  (call-with-no-axis-rules
   (lambda (rule)
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:entry nil ,side (:after a))))
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:entry nil ,side (:after b)))
                 :history '(b))
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:entry nil ,side (:after c)))
                 :entry-position :last))))

;;; the answers read the axis trait, so changing it changes them with placement

(test default-answers-follow-axis-trait
  (with-rule-traits (('share-h :axis :vertical :transparent-p t))
    (is-answers '(share-h () a b c)
                '((:step b :bottom (:after c)) (:step b :top (:before a))
                  (:step b :right nil) (:step b :left nil)
                  (:beside b :bottom (:after b)) (:beside b :top (:before b))
                  (:beside b :right nil) (:beside b :left nil)
                  (:entry nil :bottom :first) (:entry nil :top :last)
                  (:entry nil :right (:after a)) (:entry nil :left (:after a)))))
  ;; the old traits are back
  (is-answers '(share-h () a b c)
              '((:step b :right (:after c)) (:step b :bottom nil)
                (:entry nil :right :first) (:entry nil :bottom (:after a)))))

;;; entry-anchor

(defun anchor-form (form &rest inputs)
  "The literal of the item of the child that ENTRY-ANCHOR picks among the
children of the container FORM, given INPUTS."
  (item-form (child-item (apply #'entry-anchor (container-children (tree-of form))
                                inputs))))

(test entry-anchor-after-recent-is-the-child-holding-the-most-recent-window
  (is (eq 'c (anchor-form '(host () a b c) :history '(c a))))
  (is (eq 'b (anchor-form '(host () a b c) :history '(x b c) :entry-position :after-recent)))
  ;; the first of the history that is in the container wins, however many follow
  (is (eq 'a (anchor-form '(host () a b c) :history '(a b c)))))

(test entry-anchor-after-recent-is-the-first-child-when-the-history-holds-none
  (is (eq 'a (anchor-form '(host () a b c) :history '(x y))))
  (is (eq 'a (anchor-form '(host () a b c) :history nil)))
  (is (eq 'a (anchor-form '(host () a b c)))))

(test entry-anchor-after-recent-reads-through-a-container-child
  (let* ((children (container-children (tree-of '(host () a (share-v () b c) d))))
         (anchor (entry-anchor children :history '(c a))))
    (is (eq (second children) anchor))))

(test entry-anchor-last-is-the-last-child
  (is (eq 'c (anchor-form '(host () a b c) :entry-position :last)))
  (is (eq 'c (anchor-form '(host () a b c) :history '(a) :entry-position :last))))

(test entry-anchor-ignores-inputs-it-does-not-know
  (is (eq 'b (anchor-form '(host () a b c) :history '(b) :seat 1))))

;;; master-stack

(test default-entry-of-an-empty-container-is-last-across-the-axis
  (is-answers '(share-h ()) '((:entry nil :top :last) (:entry nil :bottom :last))))

(test master-stack-names-its-direction-handlers
  (loop for (question handler) in '((:step master-stack-step)
                                    (:beside master-stack-beside)
                                    (:entry master-stack-entry)
                                    (:move-edge master-stack-move-edge))
        do (is (eq handler (rule-handler 'master-stack question)) "~S" question)))

(test master-stack-master-steps-right-by-swapping-with-the-entry-anchor-of-the-stack
  (let ((form '(master-stack () m s1 s2 s3)))
    ;; no stack window in the history: the first of the stack
    (is-answers form '((:step m :right (:swap s1))))
    (is-answers form '((:step m :right (:swap s1))) :history '(m x))
    ;; the most recent stack window
    (is-answers form '((:step m :right (:swap s2))) :history '(s2 s1))
    (is-answers form '((:step m :right (:swap s3))) :history '(x s3 m s2))
    ;; :last is the last stack window, whatever the history
    (is-answers form '((:step m :right (:swap s3)))
                :history '(s1) :entry-position :last)))

(test master-stack-master-has-no-other-step
  (is-answers '(master-stack () m s1 s2)
              '((:step m :left nil) (:step m :top nil) (:step m :bottom nil))))

(test master-stack-stack-windows-step-left-to-swap-with-the-master
  (is-answers '(master-stack () m s1 s2 s3)
              '((:step s1 :left (:swap m)) (:step s2 :left (:swap m))
                (:step s3 :left (:swap m)))))

(test master-stack-stack-windows-step-up-and-down-the-stack
  (is-answers '(master-stack () m s1 s2 s3)
              '((:step s2 :top (:before s1)) (:step s3 :top (:before s2))
                (:step s1 :top nil)
                (:step s1 :bottom (:after s2)) (:step s2 :bottom (:after s3))
                (:step s3 :bottom nil))))

(test master-stack-stack-windows-have-no-step-to-the-right
  (is-answers '(master-stack () m s1 s2)
              '((:step s1 :right nil) (:step s2 :right nil))))

(test master-stack-beside-the-master-is-left-and-right-of-it
  (is-answers '(master-stack () m s1 s2)
              '((:beside m :left (:before m)) (:beside m :right (:after m))
                (:beside m :top nil) (:beside m :bottom nil))))

(test master-stack-beside-a-stack-window-is-above-and-below-it
  (is-answers '(master-stack () m s1 s2)
              '((:beside s1 :top (:before s1)) (:beside s1 :bottom (:after s1))
                (:beside s2 :top (:before s2)) (:beside s2 :bottom (:after s2))
                (:beside s1 :left nil) (:beside s1 :right nil)
                (:beside s2 :left nil) (:beside s2 :right nil))))

(test master-stack-entry-is-first-towards-the-right-and-last-otherwise
  (is-answers '(master-stack () m s1 s2)
              '((:entry nil :right :first) (:entry nil :left :last)
                (:entry nil :top :last) (:entry nil :bottom :last)))
  (is-answers '(master-stack () m s1 s2)
              '((:entry nil :right :first) (:entry nil :left :last))
              :history '(s2) :entry-position :last))

(test master-stack-lone-child-has-no-step-and-is-beside-as-the-master
  (is-answers '(master-stack () m)
              `(,@(loop for side in *sides* collect `(:step m ,side nil))
                (:beside m :left (:before m)) (:beside m :right (:after m))
                (:beside m :top nil) (:beside m :bottom nil)
                (:entry nil :right :first) (:entry nil :left :last))))

;;;; Directional move. See design § Directional move.

(def-suite* directional-move :in :unit)

(defun move-outcome (form window side &rest inputs)
  "What TREE-MOVE does to the tree FORM: :UNCHANGED when it returns the tree
itself, else the literal of the result."
  (let* ((tree (tree-of form))
         (moved (apply #'tree-move tree window side inputs)))
    (if (eq tree moved) :unchanged (tree-form moved))))

(defparameter *worked-moves*
  `(("step, window sibling"
     ,(named-form :flat-row) b :right () (share-h () a c b))
    ("step nil, no ancestor"
     ,(named-form :flat-row) c :right () :unchanged)
    ("across the axis, no ancestor"
     ,(named-form :flat-row) b :top () :unchanged)
    ("enter the column, after its active child b"
     (share-h () a (share-v () b c) d) a :right (:history (b c))
     (share-h () (share-v () b a c) d))
    ("climb beside the column; c takes the column's 5"
     (share-h () a ((share-v () (b 2) (c 3)) 5) d) b :right ()
     (share-h () a (c 5) b d))
    ("step nil at the end, climb"
     ,(named-form :row-in-row) b :left () (share-h () a b c d))
    ("end of the tab order, climb; a one-tab overlay stays"
     ,(named-form :tabs-in-row) c :right () (share-h () a (overlay () b) c d))
    ("enter the overlay"
     (share-h () a (overlay () b) c d) c :left ()
     (share-h () a (overlay () b c) d))
    ("first in the order, the row has no place above"
     ,(named-form :tabs-in-row) b :top () :unchanged)
    ("climb one level, beside the inner row in the column"
     ,(named-form :three-deep) c :top () (share-h () a (share-v () b c d)))
    ("master-stack swap with the most recent stack window s2"
     ,(named-form :master-stack) m :right (:history (s2))
     (master-stack () s2 s1 m s3))
    ("master-stack swap with the first stack window"
     ,(named-form :master-stack) m :right (:history (x))
     (master-stack () s1 m s2 s3))
    ("master-stack swap with the last stack window"
     ,(named-form :master-stack) m :right (:entry-position :last)
     (master-stack () s3 s1 s2 m))
    ("master-stack swap: weights stay on their windows"
     (master-stack () m (s1 5) s2) m :right (:history (s1))
     (master-stack () (s1 5) m s2))
    ("master-stack step within the stack"
     ,(named-form :master-stack) s3 :top () (master-stack () m s1 s3 s2))
    ("enter the left column after its active child l1"
     ,(named-form :centred) m :left (:history (l1 l2))
     (share-h () (share-v () l1 m l2) (share-v () r1 r2 r3))))
  "The worked cases of design § Directional move: (NAME FORM WINDOW SIDE INPUTS
EXPECTED), EXPECTED a literal or :UNCHANGED.")

(test tree-move-worked-cases
  (loop for (name form window side inputs expected) in *worked-moves*
        do (is (equal expected (apply #'move-outcome form window side inputs))
               "~A: ~S ~S towards ~S with ~S" name form window side inputs)))

(test tree-move-has-sixteen-worked-cases
  (is (= 16 (length *worked-moves*))))

(test tree-move-of-an-absent-window-returns-its-input
  (let ((tree (tree-of (named-form :flat-row))))
    (is (eq tree (tree-move tree 'absent :right)))))

(test tree-move-of-nil-is-a-type-error
  (let ((window nil))
    (signals type-error
      (tree-move (tree-of (named-form :flat-row)) window :right))))

(test tree-move-of-root-is-a-type-error
  (let ((window :root))
    (signals type-error
      (tree-move (tree-of (named-form :flat-row)) window :right))))

(test tree-move-enters-along-the-targets-axis-by-the-side-it-travels
  (loop for (form window side expected)
          in '(((share-h () a (master-stack () m s1)) a :right
                (share-h () (master-stack () a m s1)))
               ((share-h () (master-stack () m s1) a) a :left
                (share-h () (master-stack () m s1 a)))
               ((share-h () a (share-h () b c)) a :right
                (share-h () (share-h () a b c)))
               ((share-h () a (overlay ()) d) a :right
                (share-h () (overlay () a) d)))
        do (is (equal expected (move-outcome form window side))
               "~S towards ~S in ~S" window side form)))

(test tree-move-climbs-past-more-than-one-level
  (is (equal '(share-h () a b (share-v () c d) e)
             (move-outcome '(share-h () a (share-v () (share-h () b c) d) e) 'b :left)))
  ;; an overlay ancestor has no place beside, so the climb passes over it
  (is (equal '(share-h () a (share-v () (overlay () b) d) c e)
             (move-outcome '(share-h () a (share-v () (overlay () b c) d) e) 'c :right))))

(test tree-move-entry-is-decided-by-the-history-input
  (let ((form '(share-h () a (share-v () b c d) e)))
    (is (equal '(share-h () (share-v () b c a d) e)
               (move-outcome form 'a :right :history '(c b))))
    (is (equal '(share-h () (share-v () b c d a) e)
               (move-outcome form 'a :right :history '(d) :entry-position :last)))
    (is (equal '(share-h () (share-v () b a c d) e)
               (move-outcome form 'a :right)))))

(test tree-move-enters-a-container-one-level-only
  ;; the column's own children are windows and a row: a lands in the column
  (is (equal '(share-h () (share-v () b a (share-h () c d)))
             (move-outcome '(share-h () a (share-v () b (share-h () c d))) 'a :right
                           :history '(b)))))

(test tree-move-weights-travel-within-a-container-and-reset-across
  (is (equal '(share-h () a (c 3) (b 2))
             (move-outcome '(share-h () a (b 2) (c 3)) 'b :right)))
  (is (equal '(share-h () (share-v () x b y) c)
             (move-outcome '(share-h () (b 2) (share-v () x y) c) 'b :right))))

(test tree-move-collapse-gives-its-weight-to-the-survivor
  ;; the column of b and c collapses to c, which takes its weight 3
  (is (equal '(share-h () a (c 3) b d)
             (move-outcome (named-form :column-in-row) 'b :right))))

(defun child-items (tree)
  "The items of the children of the container TREE."
  (mapcar #'child-item (container-children tree)))

(test tree-move-shares-the-subtrees-it-does-not-touch
  (flet ((overlay-kept-p (form window side)
           (let* ((tree (tree-of form))
                  (overlay (find-if #'container-p (child-items tree) :from-end t))
                  (moved (tree-move tree window side)))
             (and (not (eq tree moved))
                  (member overlay (child-items moved))))))
    ;; a step within the row, and a climb out of the inner row
    (is-true (overlay-kept-p '(share-h () a b (overlay () e f)) 'a :right))
    (is-true (overlay-kept-p '(share-h () a (share-h () b c) (overlay () e f))
                             'b :left))))

;;;; Directional focus over a plan. See design § Directional focus and the
;;;; fresh plan.

(def-suite* directional-focus :in :unit)

(defun neighbour-in (literal window side)
  "The window PLAN-NEIGHBOUR answers for WINDOW towards SIDE in the plan of the
literal LITERAL ((window x y width height [:hidden]) ...), in plan order."
  (plan-neighbour (plan-from-literal literal) window side))

(defparameter *figure*
  '((a 0 0 100 50) (b 120 0 100 50) (c 0 70 140 50) (d 160 70 60 50))
  "Design § Directional focus's figure, as a plan literal: a and b on top, c
under a and into b's columns, d under b.")

(test side-span-is-the-extent-along-the-side-signed-towards-it
  (let ((rect (rect 10 20 30 40)))
    (loop for (side near far) in '((:right 10 40) (:left -40 -10)
                                   (:bottom 20 60) (:top -60 -20))
          do (is (equal (list near far) (multiple-value-list (side-span rect side)))
                 "~S" side))))

(test plan-neighbour-in-the-figure-from-a-right-is-b
  ;; b and d are strict (c overlaps a's columns); b has the nearer centre
  (is (eq 'b (neighbour-in *figure* 'a :right)))
  ;; with b gone the strict d beats the merely beyond c
  (is (eq 'd (neighbour-in (remove 'b *figure* :key #'first) 'a :right)))
  ;; with b and d gone only c is beyond, and it is not strict: the fallback
  (is (eq 'c (neighbour-in (remove-if (lambda (w) (member w '(b d))) *figure*
                                      :key #'first)
                           'a :right))))

(test plan-neighbour-in-the-figure-from-c-top-is-a
  ;; a and b are strict; a has the nearer centre
  (is (eq 'a (neighbour-in *figure* 'c :top)))
  (is (eq 'b (neighbour-in (remove 'a *figure* :key #'first) 'c :top)))
  (is (eq 'c (neighbour-in *figure* 'a :bottom)))
  (is (eq 'a (neighbour-in *figure* 'b :left))))

(test plan-neighbour-prefers-a-farther-strict-candidate-to-a-nearer-diagonal
  (is (eq 'strict
          (neighbour-in '((diagonal 60 100 100 100) (strict 300 0 100 100)
                          (me 0 0 100 100))
                        'me :right))))

(test plan-neighbour-falls-back-to-the-nearest-beyond-without-a-strict-candidate
  (is (eq 'near (neighbour-in '((far 80 200 100 100) (near 60 100 100 100)
                                (behind -200 0 100 100) (me 0 0 100 100))
                              'me :right))))

(test plan-neighbour-has-no-wrap-at-the-edge
  (let ((plan '((a 0 0 100 50) (b 120 0 100 50) (c 0 70 100 50))))
    (is (null (neighbour-in plan 'b :right)))
    (is (null (neighbour-in plan 'a :left)))
    (is (null (neighbour-in plan 'a :top)))
    (is (null (neighbour-in plan 'c :bottom)))))

(test plan-neighbour-never-answers-a-hidden-entry
  (is (eq 'far (neighbour-in '((me 0 0 100 100) (tab 100 0 100 100 :hidden)
                               (far 300 0 100 100))
                             'me :right)))
  (is (null (neighbour-in '((me 0 0 100 100) (tab 100 0 100 100 :hidden))
                          'me :right))))

(test plan-neighbour-starts-from-a-hidden-window
  (is (eq 'b (neighbour-in '((me 0 0 100 100 :hidden) (b 100 0 100 100))
                           'me :right))))

(test plan-neighbour-of-a-window-with-no-entry-is-nil
  (is (null (neighbour-in *figure* 'absent :right)))
  (is (null (neighbour-in '() 'a :right)))
  (is (null (plan-neighbour (make-plan) 'a :right))))

(test plan-neighbour-never-answers-the-window-itself
  (is (null (neighbour-in '((me 0 0 100 100)) 'me :right))))

(test plan-neighbour-tie-goes-to-the-earlier-entry
  ;; above and below are mirrored about me's centre line
  (let ((me '(me 0 100 100 100))
        (above '(above 200 0 100 100))
        (below '(below 200 200 100 100)))
    (is (eq 'above (neighbour-in (list me above below) 'me :right)))
    (is (eq 'below (neighbour-in (list below me above) 'me :right)))))
