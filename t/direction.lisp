;;;; Direction handlers and directional move. See design § Rules and
;;;; direction and § Directional move.
;;;;
;;;; Handlers answer with child structs (EQ). ANSWER-DATA reads an answer as
;;;; data, naming the child's item, so tests compare literals. WITH-RULES,
;;;; WITH-RULE-TRAITS, NAMED-FORM and TREE-OF come from the tree-literal and
;;;; named-tree files, *SHARE-AXES* from t/fixtures/rules.lisp, ANSWER-DATA
;;;; from t/fixtures/answers.lisp.

(in-package #:orrery/tests)

(def-suite* direction-answers :in :unit)

(defun direction-answer (question form window side &rest inputs)
  "The answer, as data, that the handler of the container FORM's rule gives for
QUESTION (:step, :beside or :entry), about WINDOW's child (none for :entry),
SIDE and INPUTS."
  (let ((handler (rule-handler (first form) question)))
    (answer-data (apply #'handler-answer handler form
                        (unless (eq question :entry) window)
                        side inputs))))

(defun is-answers (form cases &rest inputs)
  "Check, for the container FORM and each of CASES, (QUESTION WINDOW SIDE
EXPECTED), that the answer is EXPECTED when the handler is given INPUTS."
  (loop for (question window side expected) in cases
        do (is (equal expected
                      (apply #'direction-answer question form window side inputs))
               "~S about ~S towards ~S in ~S with ~S" question window side form inputs)))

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

(test default-entry-lands-at-the-near-end-along-the-axis-and-by-the-entry-predecessor-across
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
                                :entry-policy :last))))

(test default-entry-along-the-axis-ignores-the-inputs
  (loop for (rule before after) in *share-axes*
        do (is-answers `(,rule () a b c)
                       `((:entry nil ,after :first) (:entry nil ,before :last))
                       :history '(c) :entry-policy :last)))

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

(test default-entry-of-a-rule-with-no-axis-is-after-the-entry-predecessor
  (call-with-no-axis-rules
   (lambda (rule)
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:entry nil ,side (:after a))))
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:entry nil ,side (:after b)))
                 :history '(b))
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:entry nil ,side (:after c)))
                 :entry-policy :last))))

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

;;; entry-predecessor

(defun predecessor-form (form &rest inputs)
  "The literal of the item of the child that ENTRY-PREDECESSOR picks among the
children of the container FORM, given INPUTS."
  (item-form (child-item (apply #'entry-predecessor (container-children (tree-of form))
                                                    inputs))))

(test entry-predecessor-after-recent-is-the-child-holding-the-most-recent-window
  (is (eq 'c (predecessor-form '(host () a b c) :history '(c a))))
  (is (eq 'b (predecessor-form '(host () a b c) :history '(x b c) :entry-policy :after-recent)))
  ;; the first of the history that is in the container wins, however many follow
  (is (eq 'a (predecessor-form '(host () a b c) :history '(a b c)))))

(test entry-predecessor-after-recent-is-the-first-child-when-the-history-holds-none
  (is (eq 'a (predecessor-form '(host () a b c) :history '(x y))))
  (is (eq 'a (predecessor-form '(host () a b c) :history nil)))
  (is (eq 'a (predecessor-form '(host () a b c)))))

(test entry-predecessor-after-recent-reads-through-a-container-child
  (let* ((children (container-children (tree-of '(host () a (share-v () b c) d))))
         (predecessor (entry-predecessor children :history '(c a))))
    (is (eq (second children) predecessor))))

(test entry-predecessor-last-is-the-last-child
  (is (eq 'c (predecessor-form '(host () a b c) :entry-policy :last)))
  (is (eq 'c (predecessor-form '(host () a b c) :history '(a) :entry-policy :last))))

(test entry-predecessor-ignores-inputs-it-does-not-know
  (is (eq 'b (predecessor-form '(host () a b c) :history '(b) :seat 1))))

;;; master-stack

(test default-entry-of-an-empty-container-is-last-across-the-axis
  (is-answers '(share-h ()) '((:entry nil :top :last) (:entry nil :bottom :last))))

(test master-stack-master-steps-right-by-swapping-with-its-entry-predecessor
  (let ((form '(master-stack () m s1 s2 s3)))
    ;; no stack window in the history: the first of the stack
    (is-answers form '((:step m :right (:swap s1))))
    (is-answers form '((:step m :right (:swap s1))) :history '(m x))
    ;; the most recent stack window
    (is-answers form '((:step m :right (:swap s2))) :history '(s2 s1))
    (is-answers form '((:step m :right (:swap s3))) :history '(x s3 m s2))
    ;; :last is the last stack window, whatever the history
    (is-answers form '((:step m :right (:swap s3)))
                :history '(s1) :entry-policy :last)))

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
              :history '(s2) :entry-policy :last))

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
     ,(named-form :flat-row) b :top () (share-v () b (share-h () a c)))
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
     ,(named-form :tabs-in-row) b :top ()
     (share-v () b (share-h () a (overlay () c) d)))
    ("climb one level, beside the inner row in the column"
     ,(named-form :three-deep) c :top () (share-h () a (share-v () b c d)))
    ("master-stack swap with the most recent stack window s2"
     ,(named-form :master-stack) m :right (:history (s2))
     (master-stack () s2 s1 m s3))
    ("master-stack swap with the first stack window"
     ,(named-form :master-stack) m :right (:history (x))
     (master-stack () s1 m s2 s3))
    ("master-stack swap with the last stack window"
     ,(named-form :master-stack) m :right (:entry-policy :last)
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
               (move-outcome form 'a :right :history '(d) :entry-policy :last)))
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

;;; A move with no place wraps the root (DEC-175). See design § A move with no
;;; place.

(defun move-chain (form presses)
  "The outcomes, as MOVE-OUTCOME gives them, of PRESSES, each (WINDOW SIDE
...), made in turn on the tree of FORM: a press acts on the tree the one before
it gave."
  (let ((tree (tree-of form)))
    (loop for (window side) in presses
          for moved = (tree-move tree window side)
          collect (if (eq tree moved) :unchanged (tree-form moved))
          do (setf tree moved))))

(defparameter *no-place-moves*
  '(("the decided example"
     (share-h () a b c d)
     (((b :bottom (share-v () (share-h () a c d) b)))))
    ("along the root's axis, at the end"
     (share-h () a b c d)
     (((a :left :unchanged))))
    ("the old root collapses"
     (share-h () a b)
     (((b :top (share-v () b a)))))
    ("deep item; inner container collapses"
     (share-h () a (share-v () b c))
     (((c :bottom (share-v () (share-h () a b) c)))))
    ("a deep item in a root with one child wraps; the old root collapses"
     (share-h () (tabbed () a b c))
     (((c :bottom (share-v () (tabbed () a b) c)))))
    ("two presses: the first wrap makes the share-v the second climbs into; the old root collapses"
     (share-h () a b c)
     (((b :bottom (share-v () (share-h () a c) b))
       (c :bottom (share-v () a c b)))))
    ("no other window remains"
     (share-h () (overlay () b))
     (((b :bottom :unchanged))))
    ("the only window"
     (share-h () a)
     (((a :left :unchanged)) ((a :right :unchanged))
      ((a :top :unchanged)) ((a :bottom :unchanged))))
    ("no axis: never wraps"
     (master-stack () m s1 s2)
     (((m :left :unchanged)) ((s1 :top :unchanged)) ((s2 :right :unchanged))))
    ("as today: the step handler answers, the master exchanges with a stack child"
     (master-stack () m s1 s2)
     (((m :right (master-stack () s1 m s2)))))
    ("a rule with no axis steps by order"
     (tabbed () a b c)
     (((b :left (tabbed () b a c))) ((b :top (tabbed () b a c)))))
    ("first tab has no step; no axis, no wrap"
     (tabbed () a b c)
     (((a :left :unchanged)))))
  "The rows of design § A move with no place → The wrap: (NAME FORM SEQUENCES).
Each sequence is a list of presses (WINDOW SIDE EXPECTED) made in turn on FORM,
EXPECTED a literal or :UNCHANGED, the tree before the press.")

(test a-move-with-no-place-gives-the-table-of-wraps
  (loop for (name form sequences) in *no-place-moves*
        do (dolist (presses sequences)
             (is (equal (mapcar #'third presses) (move-chain form presses))
                 "~A: ~S, pressing ~S" name form
                 (mapcar (lambda (press) (subseq press 0 2)) presses)))))

(test a-wrap-applies-to-a-container-item-as-to-a-window
  (let* ((tree (tree-of '(share-h () a (share-v () b c) d)))
         (moved (tree-move tree (nth-item tree 1) :bottom)))
    (is-tree '(share-v () (share-h () a d) (share-v () b c)) moved)))

(test a-wrapped-item-has-weight-1-whatever-its-weight-was
  (let ((window-tree (tree-of '(share-h () (a 3) b)))
        (container-tree (tree-of '(share-h () ((share-v () a b) 3) c))))
    (is-tree '(share-v () a b) (tree-move window-tree 'a :top))
    (is-tree '(share-v () (share-v () a b) c)
             (tree-move container-tree (nth-item container-tree 0) :top))))

(test moving-the-wrapped-item-back-is-an-ordinary-move
  (is (equal '((share-v () b a) (share-v () a b))
             (move-chain '(share-h () a b) '((b :top) (b :bottom))))))

(test overlay-moves-by-order-as-tabbed-does
  (is (equal '(:unchanged) (move-chain '(overlay () a b c) '((a :left)))))
  (is (equal '((overlay () b a c)) (move-chain '(overlay () a b c) '((b :left))))))

(test a-second-press-along-the-new-roots-axis-at-its-end-changes-nothing
  (is (equal '((share-v () (share-h () a c d) b) :unchanged)
             (move-chain '(share-h () a b c d) '((b :bottom) (b :bottom))))))

(test a-wrap-keeps-the-old-roots-id-and-gives-the-new-root-none
  (let ((tree (stamped '(share-h () a b c))))
    (is-ids '(nil (1 a c) b) (tree-move tree 'b :bottom)))
  ;; the old root's child container collapses, the old root itself does not
  (let ((tree (stamped '(share-h () a (share-v () b c)))))
    (is-ids '(nil (1 a b) c) (tree-move tree 'c :bottom))))

;;; run-h: columns swap along the strip (DEC-018)

(test directional-move-on-a-run-h-root-swaps-columns-along-the-strip
  (let ((form '(run-h (:width 1/3) a b c)))
    (is (equal '(run-h (:width 1/3) a c b) (move-outcome form 'b :right)))
    (is (equal '(run-h (:width 1/3) b a c) (move-outcome form 'b :left)))
    (is (eq :unchanged (move-outcome form 'c :right)))))
