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
SIDE and INPUTS, under WITH-MASTER-LEFT."
  (with-master-left
    (let ((handler (rule-handler (first form) question)))
      (answer-data (apply #'handler-answer handler form
                          (unless (eq question :entry) window)
                          side inputs)))))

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
                                 collect `(:entry nil ,side (:after a))))
                       :entry-policy :after-recent)
           (loop for side in across
                 do (is-answers `(,rule () a b c) `((:entry nil ,side (:after b)))
                                :history '(b) :entry-policy :after-recent)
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
  (with-rules ((untraited))
    (is-answers `(,untraited () a b c)
                '((:step b :right (:after c)) (:step b :bottom (:after c))
                  (:step b :left (:before a)) (:step b :top (:before a))
                  (:step c :right nil) (:step c :bottom nil)
                  (:step a :left nil) (:step a :top nil)
                  (:step a :right (:after b)) (:step c :top (:before b)))))
  ;; overlay has no step on any side (DEC-401)
  (is-answers '(overlay () a b c)
              (loop for side in *sides* collect `(:step b ,side nil))))

(test default-beside-of-a-rule-with-no-axis-is-nil-on-every-side
  (call-with-no-axis-rules
   (lambda (rule)
     (is-answers `(,rule () a b c)
                 (loop for side in *sides* collect `(:beside b ,side nil))))))

(test default-entry-of-a-rule-with-no-axis-is-after-the-most-recent-child
  (call-with-no-axis-rules
   (lambda (rule)
     (dolist (policy '(:after-recent :last))
       (is-answers `(,rule () a b c)
                   (loop for side in *sides* collect `(:entry nil ,side (:after a)))
                   :entry-policy policy)
       (is-answers `(,rule () a b c)
                   (loop for side in *sides* collect `(:entry nil ,side (:after b)))
                   :history '(b) :entry-policy policy)))))

;;; the answers read the axis trait, so changing it changes them with placement

(test default-answers-follow-axis-trait
  (with-rule-traits (('share-h :axis :vertical :transparent-p t))
    (is-answers '(share-h () a b c)
                '((:step b :bottom (:after c)) (:step b :top (:before a))
                  (:step b :right nil) (:step b :left nil)
                  (:beside b :bottom (:after b)) (:beside b :top (:before b))
                  (:beside b :right nil) (:beside b :left nil)
                  (:entry nil :bottom :first) (:entry nil :top :last)
                  (:entry nil :right (:after a)) (:entry nil :left (:after a)))
                :entry-policy :after-recent))
  ;; the old traits are back
  (is-answers '(share-h () a b c)
              '((:step b :right (:after c)) (:step b :bottom nil)
                (:entry nil :right :first) (:entry nil :bottom (:after a)))
              :entry-policy :after-recent))

;;; entry-predecessor

(defun predecessor-form (form &rest inputs)
  "The literal of the item of the child that ENTRY-PREDECESSOR picks among the
children of the container FORM, given INPUTS."
  (item-form (child-item (apply #'entry-predecessor (container-children (tree-of form))
                                                    inputs))))

(test entry-predecessor-after-recent-is-the-child-holding-the-most-recent-window
  (is (eq 'c (predecessor-form '(host () a b c) :history '(c a)
                               :entry-policy :after-recent)))
  (is (eq 'b (predecessor-form '(host () a b c) :history '(x b c)
                               :entry-policy :after-recent)))
  ;; the first of the history that is in the container wins, however many follow
  (is (eq 'a (predecessor-form '(host () a b c) :history '(a b c)
                               :entry-policy :after-recent))))

(test entry-predecessor-after-recent-is-the-first-child-when-the-history-holds-none
  (is (eq 'a (predecessor-form '(host () a b c) :history '(x y)
                               :entry-policy :after-recent)))
  (is (eq 'a (predecessor-form '(host () a b c) :history nil
                               :entry-policy :after-recent)))
  (is (eq 'a (predecessor-form '(host () a b c) :entry-policy :after-recent))))

(test entry-predecessor-after-recent-reads-through-a-container-child
  (let* ((children (container-children (tree-of '(host () a (share-v () b c) d))))
         (predecessor (entry-predecessor children :history '(c a)
                                         :entry-policy :after-recent)))
    (is (eq (second children) predecessor))))

(test entry-predecessor-last-is-the-last-child
  (is (eq 'c (predecessor-form '(host () a b c) :history '(a))) "the default")
  (is (eq 'c (predecessor-form '(host () a b c) :entry-policy :last)))
  (is (eq 'c (predecessor-form '(host () a b c) :history '(a) :entry-policy :last))))

(test entry-predecessor-ignores-inputs-it-does-not-know
  (is (eq 'b (predecessor-form '(host () a b c) :history '(b)
                               :entry-policy :after-recent :seat 1))))

(test entry-predecessor-chooses-among-the-open-children
  ;; history (b c) names only minimised b, so c; history (b) falls back to a
  (let ((form '(host () a (:minimised b) c)))
    (is (eq 'c (predecessor-form form :history '(b c) :entry-policy :after-recent)))
    (is (eq 'a (predecessor-form form :history '(b) :entry-policy :after-recent)))
    (is (eq 'c (predecessor-form form :entry-policy :last)))
    (is (eq 'b (predecessor-form '(host () a b (:minimised c))
                                 :entry-policy :last))))
  (is (eq 'b (predecessor-form '(host () (:minimised a) b)
                               :entry-policy :after-recent)))
  (let ((form '(host () a (:minimised (overlay () x y)))))
    (is (eq 'a (predecessor-form form :history '(x) :entry-policy :after-recent)))
    (is (eq 'a (predecessor-form form :entry-policy :last))))
  (let ((children (container-children
                   (tree-of '(host () (:minimised a) (:minimised b))))))
    (dolist (inputs (list '() '(:entry-policy :last) '(:history (a b))
                          '(:history (a b) :entry-policy :last)))
      (is (null (apply #'entry-predecessor children inputs)) "~S" inputs))))

(defparameter *recent-open-child-cases*
  '(("the latest of the history held" (host () a b c) (b a) b)
    ("a window held inside a container child"
     (host () a (share-v () b c) d) (c a) (share-v () b c))
    ("the history names a bar, then the next window"
     (host () a (:minimised b) c) (b c) c)
    ("the history names none, so the first open"
     (host () (:minimised a) b c) (x y) b)
    ("no open child" (host () (:minimised a) (:minimised b)) (a b) nil))
  "Rows for RECENT-OPEN-CHILD: (NAME FORM HISTORY EXPECTED ITEM).")

(test recent-open-child
  (loop for (name form history expected) in *recent-open-child-cases*
        for children = (container-children (tree-of form))
        for child = (orrery.model::recent-open-child children history)
        for actual = (and child (item-form (child-item child)))
        do (is (equal expected actual)
               "~A: ~S with history ~S: expected ~S, got ~S"
               name form history expected actual)))

;;; master-stack

(test default-entry-of-an-empty-container-is-last-across-the-axis
  (is-answers '(share-h ()) '((:entry nil :top :last) (:entry nil :bottom :last))))

(test master-stack-master-steps-right-by-swapping-with-the-most-recent-stack-window
  (let ((form '(master-stack () m s1 s2 s3)))
    ;; no stack window in the history: the first of the stack
    (is-answers form '((:step m :right (:swap s1))))
    (is-answers form '((:step m :right (:swap s1))) :history '(m x))
    ;; the most recent stack window
    (is-answers form '((:step m :right (:swap s2))) :history '(s2 s1))
    (is-answers form '((:step m :right (:swap s3))) :history '(x s3 m s2))
    ;; whatever the entry policy
    (is-answers form '((:step m :right (:swap s1)))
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

(test master-stack-entry-is-first-from-every-side
  (let ((form '(master-stack () m s1 s2))
        (cases (loop for side in *sides* collect `(:entry nil ,side :first))))
    (is-answers form cases)
    (is-answers form cases :history '(s2))
    (is-answers form cases :history '(s2) :entry-policy :last)))

(test master-stack-lone-child-has-no-step-and-is-beside-as-the-master
  (is-answers '(master-stack () m)
              `(,@(loop for side in *sides* collect `(:step m ,side nil))
                (:beside m :left (:before m)) (:beside m :right (:after m))
                (:beside m :top nil) (:beside m :bottom nil)
                (:entry nil :right :first) (:entry nil :left :first))))

;;; master-stack: beside the master

(defun beside-the-master-form (form side)
  "The literal of the container FORM after a window x is placed beside its
master on SIDE, under WITH-MASTER-LEFT."
  (with-master-left
    (tree-form (tree-insert (tree-of form) 'x (list :beside (third form) side)))))

(defun restacked (form items)
  "The container literal FORM with ITEMS, a list of child forms, as its children."
  (list* (first form) (second form) items))

(defparameter *master-stack-layouts*
  '(("master-left" (master-stack () m a b) (x m a b) (m x a b))
    ("centred: the left column's bottom overflows to the top of the right"
     (master-stack (:left-max 1) m a b c) (m x a b c) (m a x b c))
    ("master-right, :all" (master-stack (:left-max :all) m a b) (m x a b) (x m a b))
    ("a lone master, an integer cap" (master-stack (:left-max 3) m) (x m) (m x))
    ("a lone master, no cap" (master-stack () m) (x m) (m x))
    ("a cap above the visible count, one stack window: a moves left to fill it"
     (master-stack (:left-max 1) m a) (m x a) (m a x))
    ("a full left column of two, a right column"
     (master-stack (:left-max 2) m a b c d) (m x a b c d) (m a b x c d)))
  "The layouts of design § Handlers' table: (NAME FORM BESIDE-LEFT BESIDE-RIGHT),
the child items, in order, after x is placed beside the master on its left or
its right.")

(test master-stack-beside-the-master-places-the-newcomer-in-each-layout
  (loop for (name form from-left from-right) in *master-stack-layouts*
        do (loop for (side items) in `((:left ,from-left) (:right ,from-right))
                 for expected = (restacked form items)
                 do (is (equal expected (beside-the-master-form form side))
                        "~A: beside the master of ~S on the ~(~S~)" name form side))))

(test master-stack-entry-is-first-for-every-cap-and-size
  (dolist (cap '(nil 0 1 2 3 5 :all))
    (loop for size from 1 to 6
          for form = `(master-stack ,(and cap `(:left-max ,cap))
                                    ,@(subseq '(m a b c d e) 0 size))
          do (dolist (side *sides*)
               (let ((children (mapcar #'child-form
                                       (container-children
                                        (tree-of (entered-container form side))))))
                 (is (equal (cons 'w (cddr form)) children)
                     "~S from the ~(~S~): expected w first, got ~S"
                     form side children))))))

(test master-stack-entry-of-an-empty-container-is-first-from-every-side
  (dolist (form '((master-stack ()) (master-stack (:left-max 1))
                  (master-stack (:left-max :all))))
    (is-answers form (loop for side in *sides* collect `(:entry nil ,side :first)))))

(test master-stack-beside-the-master-above-or-below-groups-it-in-every-layout
  (dolist (form (mapcar #'second *master-stack-layouts*))
    (is-answers form '((:beside m :top nil) (:beside m :bottom nil)))))

(test master-stack-beside-a-column-window-is-above-or-below-it-in-a-centred-layout
  (is-answers (columns '(l1 l2) 'm '(r1 r2))
              (loop for window in '(l1 l2 r1 r2)
                    append `((:beside ,window :top (:before ,window))
                             (:beside ,window :bottom (:after ,window))
                             (:beside ,window :left nil)
                             (:beside ,window :right nil)))))

(test master-stack-nothing-signals-beside-an-empty-container
  (dolist (form '((master-stack ()) (master-stack (:left-max 1))
                  (master-stack (:left-max :all))))
    (dolist (side *sides*)
      (finishes (funcall (rule-handler 'master-stack :beside) (tree-of form) nil side)))))

(test master-stack-the-master-slot-may-hold-a-container
  (let* ((grouped (beside-the-master-form (columns '(a) 'm '(b c)) :bottom))
         (master (first (container-children (tree-of grouped)))))
    (is (equal '(master-stack (:left-max 1) (share-v () m x) a b c) grouped))
    (is (equal '(m x) (child-items (child-item master))))
    ;; the group, as the first child, is the master: it takes the master's tile
    (is (equal (first (root-placements (restacked grouped '(master a b c))))
               (first (root-placements grouped))))))

(test master-stack-overflow-keeps-the-cap
  (let ((full (columns '(a b) 'm '(c))))
    (loop for (name placed left right)
            in `(("beside a, below it: b overflows"
                  ,(tree-form (tree-insert (tree-of full) 'x '(:beside a :bottom)))
                  (a x) (b c))
                 ("beside b, below the full column: x is what overflows"
                  ,(tree-form (tree-insert (tree-of full) 'x '(:beside b :bottom)))
                  (a b) (x c)))
          do (is (equal (list left 'm right) (columns-of placed)) "~A: ~S" name placed)
             (is (equal (second full) (second placed))
                 "~A: the cap changed in ~S" name placed))))

;;; master-stack over columns: swap with the master, in-column steps, the hop

(defun is-hop (form window side items left-max)
  "Check that the step of WINDOW towards SIDE in the container FORM is a hop:
(:replace ITEMS :left-max LEFT-MAX)."
  (let ((answer (direction-answer :step form window side)))
    (is (equal (list :replace items :left-max left-max) answer)
        "~S towards ~S in ~S answers ~S, not a hop to ~S with :left-max ~S"
        window side form answer items left-max)))

(test master-stack-column-windows-swap-with-the-master-on-their-facing-side
  (is-answers (columns '(l1 l2) 'm '(r1 r2))
              '((:step l1 :right (:swap m)) (:step l2 :right (:swap m))
                (:step r1 :left (:swap m)) (:step r2 :left (:swap m))
                (:step l1 :left nil) (:step l2 :left nil)
                (:step r1 :right nil) (:step r2 :right nil))))

(test master-stack-centred-master-swaps-into-the-column-it-moves-towards
  (let ((form (columns '(l1 l2) 'm '(r1 r2))))
    ;; the most recently focused window of that column
    (is-answers form '((:step m :left (:swap l2)) (:step m :right (:swap r2)))
                :history '(r2 x l2 l1))
    (is-answers form '((:step m :left (:swap l1)) (:step m :right (:swap r2)))
                :history '(r2 l1 l2))
    ;; no history entry in the column: its first
    (is-answers form '((:step m :left (:swap l1)) (:step m :right (:swap r1)))
                :history '(x))
    (is-answers form '((:step m :left (:swap l2)) (:step m :right (:swap r1)))
                :history '(l2))))


(defparameter *master-swap-cases*
  `((,(columns '(l1 l2) 'm '(r1 r2)) (l1 r2) :left (:swap l1))
    (,(columns '(l1 l2) 'm '(r1 r2)) (l1 r2) :right (:swap r2))
    (,(columns '(l1 l2) 'm '(r1 r2)) nil :left (:swap l1))
    (,(columns '(l1 l2) 'm '(r1 r2)) nil :right (:swap r1))
    (,(columns '((:minimised l1) l2) 'm '((:minimised r1) r2))
     nil :left (:swap l2))
    (,(columns '((:minimised l1) l2) 'm '((:minimised r1) r2))
     nil :right (:swap r2)))
  "Master steps under either policy: (FORM HISTORY SIDE EXPECTED).")

(test the-masters-swap-ignores-the-entry-policy
  (loop for (form history side expected) in *master-swap-cases*
        do (dolist (policy '(:after-recent :last))
             (let ((actual (direction-answer :step form 'm side
                                             :history history
                                             :entry-policy policy)))
               (is (equal expected actual)
                   "~S towards ~S, history ~S, ~S: expected ~S, got ~S"
                   form side history policy expected actual)))))

(test master-stack-master-has-no-step-towards-an-empty-column-or-along-the-stack
  ;; :all: the master is on the right, its right column is empty
  (is-answers (columns '(l1 l2) 'm '())
              '((:step m :right nil) (:step m :left (:swap l1))
                (:step m :top nil) (:step m :bottom nil)))
  ;; the default: the left column is empty
  (is-answers (columns '() 'm '(r1 r2))
              '((:step m :left nil) (:step m :right (:swap r1))))
  (is-answers (columns '(l1) 'm '(r1))
              '((:step m :top nil) (:step m :bottom nil))))

(test master-stack-column-windows-step-along-their-own-column
  (let ((form (columns '(l1 l2 l3) 'm '(r1 r2 r3))))
    (is-answers form '((:step l2 :top (:before l1)) (:step l2 :bottom (:after l3))
                       (:step l3 :top (:before l2)) (:step l1 :bottom (:after l2))
                       (:step r2 :top (:before r1)) (:step r2 :bottom (:after r3))
                       (:step r3 :top (:before r2)) (:step r1 :bottom (:after r2))))))

(test master-stack-column-ends-do-not-step-into-the-other-column
  ;; one window each side: nothing to hop over, and no step into the other column
  (is-answers (columns '(l1) 'm '(r1))
              '((:step l1 :top nil) (:step l1 :bottom nil)
                (:step r1 :top nil) (:step r1 :bottom nil))))

(test master-stack-a-hop-keeps-the-end-and-moves-the-left-count-by-one
  (let ((form (columns '(l1 l2) 'm '(r1 r2))))
    (is-hop form 'r1 :top '(m r1 l1 l2 r2) 3)
    (is-hop form 'r2 :bottom '(m l1 l2 r2 r1) 3)
    (is-hop form 'l1 :top '(m l2 l1 r1 r2) 1)
    (is-hop form 'l2 :bottom '(m l1 r1 r2 l2) 1)))

(test master-stack-hop-worked-figures
  (is-hop (columns '(l1 l2) 'm '(r1 r2)) 'r1 :top '(m r1 l1 l2 r2) 3)
  (is-hop (columns '(l1 l2) 'm '(r1)) 'l2 :bottom '(m l1 r1 l2) 1))

(test master-stack-a-hop-keeps-the-other-params
  (let ((params (stored-rule-params
                 (tree-move (tree-of (columns '(l1 l2) 'm '(r1 r2)
                                              :params '(:ratio 2/5)))
                            'r1 :top))))
    (is (eql 3 (getf params :left-max)))
    (is (eql 2/5 (getf params :ratio)))))

(test master-stack-a-hop-never-empties-or-creates-a-column
  ;; the only window of a column stays; the other column may still hop
  (let ((form (columns '(l1) 'm '(r1 r2))))
    (is-answers form '((:step l1 :top nil) (:step l1 :bottom nil)))
    (is-hop form 'r1 :top '(m r1 l1 r2) 2)
    (is-hop form 'r2 :bottom '(m l1 r2 r1) 2))
  (is-answers (columns '(l1 l2) 'm '(r1))
              '((:step r1 :top nil) (:step r1 :bottom nil)))
  ;; side layouts: the ends of the stack answer nil as today
  (is-answers '(master-stack () m s1 s2 s3)
              '((:step s1 :top nil) (:step s3 :bottom nil)))
  (is-answers (columns '(l1 l2) 'm '())
              '((:step l1 :top nil) (:step l2 :bottom nil))))

(test master-stack-a-hop-steps-from-the-visible-count
  ;; the cap 5 exceeds the visible left count 2: the hop out of the left
  ;; column stores 1, not 4
  (is-hop '(master-stack (:left-max 5) m l1 l2 r1) 'l2 :bottom '(m l1 r1 l2) 1))

(test master-stack-step-of-an-empty-container-answers-nil-on-every-side
  (dolist (form '((master-stack ()) (master-stack (:left-max 1))))
    (dolist (side *sides*)
      (is (null (funcall (rule-handler 'master-stack :step) (tree-of form) nil side))
          "~S towards ~S" form side))))

;;; grid: a b c over d e, and four windows 2x2

(test grid-steps-swap-with-the-cell-towards-the-side
  (is-answers '(grid () a b c d e)
              '((:step b :left (:swap a)) (:step b :right (:swap c))
                (:step d :right (:swap e)) (:step e :left (:swap d))
                ;; between rows of three and two: the cell the centre faces
                (:step a :bottom (:swap d)) (:step c :bottom (:swap e))
                (:step d :top (:swap a)) (:step e :top (:swap c))
                ;; b's centre is on the line between d and e: the left one
                (:step b :bottom (:swap d))))
  (is-answers '(grid (:columns 2) a b c d e)
              '((:step c :top (:swap a)) (:step d :bottom (:swap e))
                (:step e :top (:swap c)))))

(test grid-steps-stop-at-the-edge-and-at-the-end-of-a-row
  (is-answers '(grid () a b c d e)
              '((:step a :left nil) (:step c :right nil) (:step d :left nil)
                (:step e :right nil) (:step a :top nil) (:step d :bottom nil))))

(test grid-steps-change-places-with-a-bar
  (is-answers '(grid () a (:minimised b) c d)
              '((:step a :right (:swap b)) (:step d :top (:swap b)))))

(test grid-beside-is-a-cell-only-for-a-window-leaving-one
  (loop for (side expected) in '((:left (:before b)) (:top (:before b))
                                 (:right (:after b)) (:bottom (:after b)))
        do (is-answers '(grid () a b c d) `((:beside b ,side nil)))
           (is-answers '(grid () a b c d) `((:beside b ,side ,expected))
                       :leaving t)))

;;;; Directional move. See design § Directional move.

(def-suite* directional-move :in :unit)

(defun edit-outcome (edit form window side &rest inputs)
  "What EDIT does to the tree FORM: :UNCHANGED when it returns the tree itself,
else the literal of the result. EDIT is a function designator. Under
WITH-MASTER-LEFT."
  (with-master-left
    (let* ((tree (tree-of form))
           (moved (apply edit tree window side inputs)))
      (if (eq tree moved) :unchanged (tree-form moved)))))

(defun move-outcome (form window side &rest inputs)
  "What TREE-MOVE does to the tree FORM: :UNCHANGED when it returns the tree
itself, else the literal of the result."
  (apply #'edit-outcome 'tree-move form window side inputs))

(defun join-outcome (form window side &rest inputs)
  "What TREE-JOIN does to the tree FORM: :UNCHANGED when it returns the tree
itself, else the literal of the result."
  (apply #'edit-outcome 'tree-join form window side inputs))

(defun entered-container (form side &key minimised history
                                      (entry-policy :after-recent))
  "The literal of the container FORM after a window w enters it travelling SIDE:
w stands left of the container in a share-h for :right, right of it for :left,
above it in a share-v for :bottom, below it for :top. MINIMISED makes w a bar."
  (let* ((child (if minimised '(:minimised w) 'w))
         (around (ecase side
                   (:right `(share-h () ,child ,form))
                   (:left `(share-h () ,form ,child))
                   (:bottom `(share-v () ,child ,form))
                   (:top `(share-v () ,form ,child)))))
    (third (join-outcome around 'w side
                         :history history :entry-policy entry-policy))))

(defparameter *worked-moves*
  `(("step, window sibling"
     ,(named-form :flat-row) b :right () (share-h () a c b))
    ("step nil, no ancestor"
     ,(named-form :flat-row) c :right () :unchanged)
    ("across the axis, no ancestor"
     ,(named-form :flat-row) b :top () (share-v () b (share-h () a c)))
    ("climb beside the column; c takes the column's 5"
     (share-h () a ((share-v () (b 2) (c 3)) 5) d) b :right ()
     (share-h () a (c 5) b d))
    ("step nil at the end, climb"
     ,(named-form :row-in-row) b :left () (share-h () a b c d))
    ("end of the tab order, climb; a one-tab overlay stays"
     ,(named-form :tabs-in-row) c :right () (share-h () a (overlay () b) c d))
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
    ("master-stack swap under :entry-policy :last takes the first stack window"
     ,(named-form :master-stack) m :right (:entry-policy :last)
     (master-stack () s1 m s2 s3))
    ("master-stack swap: weights stay on their windows"
     (master-stack () m (s1 5) s2) m :right (:history (s1))
     (master-stack () (s1 5) m s2))
    ("master-stack step within the stack"
     ,(named-form :master-stack) s3 :top () (master-stack () m s1 s3 s2))
    ("accordion: a step onto a tab group takes its slot, not a tab"
     (accordion () a (tabbed () b c) d) a :bottom ()
     (accordion () (tabbed () b c) a d))
    ("accordion: a step onto a column takes its slot"
     (accordion () (share-v () a b) c) c :top ()
     (accordion () c (share-v () a b)))
    ("accordion: the slot takes the weight of the item it trades with"
     (accordion () (a 2) (tabbed () b c)) a :bottom ()
     (accordion () (tabbed () b c) (a 2)))
    ("accordion: a window inside a slot climbs out to a slot of its own"
     (accordion () (share-v () a b) c) b :bottom ()
     (accordion () a b c))
    ("grid: down swaps with the cell below"
     (grid () a b c d) a :bottom () (grid () c b a d))
    ("grid: a window at the edge leaves the grid"
     (grid () a b c d) b :right () (share-h () (grid () a c d) b))
    ("grid: a window leaving a column in a cell takes a cell beside it"
     (grid () a (share-v () b c) d) b :left () (grid () a b c d))
    ("tabbed: up leaves the tabs, above"
     (share-v () a (tabbed () b c d) e) c :top ()
     (share-v () a c (tabbed () b d) e))
    ("tabbed: down leaves the tabs, below"
     (share-v () a (tabbed () b c d) e) c :bottom ()
     (share-v () a (tabbed () b d) c e)))
  "The worked moves of design § Directional move: (NAME FORM WINDOW SIDE INPUTS
EXPECTED), EXPECTED a literal or :UNCHANGED.")

(defparameter *worked-joins*
  `(("enter the column, after its active child b"
     (share-h () a (share-v () b c) d) a :right
     (:history (b c) :entry-policy :after-recent)
     (share-h () (share-v () b a c) d))
    ("enter the overlay"
     (share-h () a (overlay () b) c d) c :left ()
     (share-h () a (overlay () b c) d))
    ("enter the left column after its active child l1"
     ,(named-form :centred) m :left
     (:history (l1 l2) :entry-policy :after-recent)
     (share-h () (share-v () l1 m l2) (share-v () r1 r2 r3)))
    ("tabbed: entry travelling right lands first"
     (share-h () a (tabbed () b c) d) a :right (:history (c))
     (share-h () (tabbed () a b c) d))
    ("tabbed: entry travelling left lands last"
     (share-h () a (tabbed () b c) d) d :left (:history (b))
     (share-h () a (tabbed () b c d)))
    ("tabbed: entry from above lands after the recent tab"
     (share-v () a (tabbed () b c) d) a :bottom (:history (b))
     (share-v () (tabbed () b a c) d))
    ("tabbed: a step along the bar onto a container tab enters it (RV-268 F-2)"
     (tabbed () a (share-v () k1 k2)) a :right
     (:history (k1) :entry-policy :after-recent)
     (tabbed () (share-v () k1 a k2))))
  "The worked joins of design § Directional move: (NAME FORM WINDOW SIDE INPUTS
EXPECTED), EXPECTED a literal or :UNCHANGED.")

(defun check-worked-table (edit table)
  "Check each (NAME FORM WINDOW SIDE INPUTS EXPECTED) row of TABLE by EDIT."
  (loop for (name form window side inputs expected) in table
        do (is (equal expected (apply #'edit-outcome edit form window side inputs))
               "~A: ~S ~S towards ~S with ~S" name form window side inputs)))

(test worked-moves-and-joins-give-the-table
  (check-worked-table 'tree-move *worked-moves*)
  (check-worked-table 'tree-join *worked-joins*))

(defparameter *move-and-join-cases*
  (with-rules ((rowish :axis :horizontal :transparent-p t)
               (stacked :axis :horizontal :stacked-p t)
               (plain))
    (let ((e (embed "k" "m")))
      `(("enter the column from the left, across its axis"
         (share-h () a (share-v () b c) d) a :right (:entry-policy :last)
         (share-h () (share-v () b c) a d)
         (share-h () (share-v () b c a) d))
        ("enter the column from the right, across its axis"
         (share-h () a (share-v () b c) d) d :left (:entry-policy :last)
         (share-h () a d (share-v () b c))
         (share-h () a (share-v () b c d)))
        ("enter the row from below, across its axis"
         (share-v () a (share-h () b c) d) a :bottom (:entry-policy :last)
         (share-v () (share-h () b c) a d)
         (share-v () (share-h () b c a) d))
        ("enter the row from its left, along its axis"
         (share-h () a (share-h () b c) d) a :right ()
         (share-h () (share-h () b c) a d)
         (share-h () (share-h () a b c) d))
        ("the first row under a transparent row rule"
         (,rowish () a (share-v () b c) d) a :right (:entry-policy :last)
         (,rowish () (share-v () b c) a d)
         (,rowish () (share-v () b c a) d))
        ("the first row under a rule with no traits"
         (,plain () a (share-v () b c) d) a :right (:entry-policy :last)
         (,plain () (share-v () b c) a d)
         (,plain () (share-v () b c a) d))
        ("pass a bar in the row"
         (share-h () a (:minimised b) c) a :right ()
         (share-h () (:minimised b) a c)
         (share-h () (:minimised b) a c))
        ("pass a minimised container"
         (share-h () a (:minimised (share-v () x y)) c) a :right ()
         (share-h () (:minimised (share-v () x y)) a c)
         (share-h () (:minimised (share-v () x y)) a c))
        ("pass an embed"
         (share-h () a ,e c) a :right ()
         (share-h () ,e a c)
         (share-h () ,e a c))
        ("a window leaves its column to climb beside it"
         (share-h () a (share-v () b c) d) b :left ()
         (share-h () a b c d)
         (share-h () a b c d))
        ("wrap the root above the row"
         (share-h () a b) b :top ()
         (share-v () b a)
         (share-v () b a))
        ("a window leaves its row to climb beside it"
         (share-v () (share-h () a b) c) b :right ()
         (share-h () (share-v () a c) b)
         (share-h () (share-v () a c) b))
        ("step within a tabbed bar"
         (tabbed () a b c) a :right ()
         (tabbed () b a c)
         (tabbed () b a c))
        ("a stacked rule enters a container beside it"
         (,stacked () a (share-v () b c)) a :right (:entry-policy :last)
         (,stacked () (share-v () b c) a)
         (,stacked () (share-v () b c a)))
        ("tabbed enters a container tab beside it"
         (tabbed () a (share-v () k1 k2)) a :right (:entry-policy :last)
         (tabbed () (share-v () k1 k2) a)
         (tabbed () (share-v () k1 k2 a)))
        ("a tabbed window climbs out to the row"
         (share-h () (tabbed () a b) c) b :right ()
         (share-h () (tabbed () a) b c)
         (share-h () (tabbed () a) b c))
        ("a tabbed window climbs out to the column"
         (share-v () (tabbed () a b) c) b :bottom ()
         (share-v () (tabbed () a) b c)
         (share-v () (tabbed () a) b c))
        ("accordion enters a tabbed slot from below"
         (accordion () a (tabbed () b c) d) a :bottom ()
         (accordion () (tabbed () b c) a d)
         (accordion () (tabbed () b a c) d))
        ("a window climbs out of an accordion"
         (share-h () x (accordion () a b)) a :left ()
         (share-h () x a (accordion () b))
         (share-h () x a (accordion () b)))
        ("a run rule enters a container beside it"
         (run-h () a (share-v () b c) d) a :right (:entry-policy :last)
         (run-h () (share-v () b c) a d)
         (run-h () (share-v () b c a) d))
        ("weight and width stay on the container as the window joins"
         (share-h () (a 2 1/5) ((share-v () (b 2) c) 3 1/4) (d 4)) a :right
         (:entry-policy :last)
         (share-h () ((share-v () (b 2) c) 3 1/4) (a 2 1/5) (d 4))
         (share-h () ((share-v () (b 2) c a) 3 1/4) (d 4)))
        ("hop from the right column to the top of the left"
         (master-stack (:left-max 2) m l1 l2 r1 r2) r1 :top ()
         (master-stack (:left-max 3) m r1 l1 l2 r2)
         (master-stack (:left-max 3) m r1 l1 l2 r2))
        ("pass a bar below in the stack column"
         (master-stack () m c (:minimised b) d) c :bottom ()
         (master-stack () m (:minimised b) c d)
         (master-stack () m (:minimised b) c d))
        ("the master passes a bar below it"
         (master-stack () m (:minimised b)) m :bottom ()
         (master-stack () (:minimised b) m)
         (master-stack () (:minimised b) m))
        ("master swaps right with a container, joining into it"
         (master-stack (:left-max 1) m l (share-v () x y) r) m :right
         (:entry-policy :last)
         (master-stack (:left-max 1) (share-v () x y) l m r)
         (master-stack (:left-max 1) (share-v () x y m) l r))
        ("master swaps left with a container, joining into it"
         (master-stack (:left-max 1) m (share-v () x y) r1 r2) m :left
         (:entry-policy :last)
         (master-stack (:left-max 1) (share-v () x y) m r1 r2)
         (master-stack () (share-v () x y m) r1 r2))
        ("a side window swaps with a container master, joining into it"
         (master-stack (:left-max 1) (share-v () m1 m2) l r1 r2) l :right
         (:entry-policy :last)
         (master-stack (:left-max 1) l (share-v () m1 m2) r1 r2)
         (master-stack () (share-v () m1 m2 l) r1 r2))
        ("a right window joins a container master, which keeps the first slot"
         (master-stack (:left-max 1) (share-v () m1 m2) l r1 r2) r1 :left
         (:entry-policy :last)
         (master-stack (:left-max 1) r1 l (share-v () m1 m2) r2)
         (master-stack (:left-max 1) (share-v () m1 m2 r1) l r2)))))
  "Worked moves and joins: (NAME FORM WINDOW SIDE INPUTS MOVE-EXPECTED JOIN-EXPECTED).
EXPECTED is a literal, as in *WORKED-MOVES*.")

(defun check-move-and-join-table (table)
  "Check each (NAME FORM WINDOW SIDE INPUTS MOVE-EXPECTED JOIN-EXPECTED) row of
TABLE by TREE-MOVE and TREE-JOIN."
  (loop for (name form window side inputs move-expected join-expected)
          in table
        do (is (equal move-expected
                      (apply #'edit-outcome 'tree-move form window side inputs))
               "~A: move ~S ~S towards ~S with ~S: expected ~S"
               name form window side inputs move-expected))
  (loop for row in table
        do (destructuring-bind (name form window side inputs move-expected
                                join-expected)
               row
             (declare (ignore move-expected))
             (is (equal join-expected
                        (apply #'edit-outcome 'tree-join form window side inputs))
                 "~A: join ~S ~S towards ~S with ~S: expected ~S"
                 name form window side inputs join-expected))))

(test move-and-join-give-the-table
  (with-master-left
    (check-move-and-join-table *move-and-join-cases*)))

(defparameter *stacking-cases*
  (with-rules ((stacked :axis :horizontal :stacked-p t))
    (let ((e (embed "k" "m")))
      `(("across the row, the first window joins"
         (share-h () a b d) a :right ()
         (share-h () b a d)
         (share-h () (share-v () b a) d))
        ("across the row, the second joins left"
         (share-h () a b d) b :left ()
         (share-h () b a d)
         (share-h () (share-v () a b) d))
        ("across the column, the first joins bottom"
         (share-v () a b d) a :bottom ()
         (share-v () b a d)
         (share-v () (share-h () b a) d))
        ("across the column, the last joins top"
         (share-v () a b d) d :top ()
         (share-v () a d b)
         (share-v () a (share-h () b d)))
        ("history does not change the stack"
         (share-h () a b d) a :right
         (:history (b d) :entry-policy :after-recent)
         (share-h () b a d)
         (share-h () (share-v () b a) d))
        ("an accordion stacks across its axis"
         (accordion () a b d) a :bottom ()
         (accordion () b a d)
         (accordion () (share-h () b a) d))
        ("a tabbed bar still passes its neighbour"
         (tabbed () a b c) c :left ()
         (tabbed () a c b)
         (tabbed () a c b))
        ("a stacked-p rule still passes its neighbour"
         (,stacked () a b) a :right ()
         (,stacked () b a)
         (,stacked () b a))
        ("the stack keeps the sibling's weight and width"
         (share-h () (a 5 1/5) (b 3 1/4) (d 4)) a :right ()
         (share-h () (b 3 1/4) (a 5 1/5) (d 4))
         (share-h () ((share-v () b a) 3 1/4) (d 4)))
        ("a root of two windows stacks without merging"
         (share-h () a b) a :right ()
         (share-h () b a)
         (share-h () (share-v () b a)))
        ("a bar joins as the newcomer"
         (share-h () (:minimised a) b d) a :right ()
         (share-h () b (:minimised a) d)
         (share-h () (share-v () b (:minimised a)) d))
        ("an embed joins as the newcomer"
         (share-h () ,e b d) ,e :right ()
         (share-h () b ,e d)
         (share-h () (share-v () b ,e) d)))))
  "Stacking joins: (NAME FORM WINDOW SIDE INPUTS MOVE-EXPECTED JOIN-EXPECTED).")

(test join-stacks-two-windows-with-the-newcomer-second
  (check-move-and-join-table *stacking-cases*))

(defparameter *merge-cases*
  (with-rules ((own :axis :horizontal :transparent-p t :cross-rule 'made-rule))
    `(("merged into the column above, sharing the row's weight"
       (share-v () (a 2) (share-h () b c)) b :right ()
       (share-v () (a 2) (c 1/2) (b 1/2)))
      ("merged into the row above, sharing the column's weight"
       (share-h () (a 2) ((share-v () b c) 3 1/4) d) c :top ()
       (share-h () (a 2) (b 3/2) (c 3/2) d))
      ("merged when a master-stack held the two"
       (share-v () a (master-stack () b c)) b :right ()
       (share-v () a (c 1/2) (b 1/2)))
      ("merged by the cross-rule, not by the side"
       (accordion () a (,own (:made accordion) b c)) b :right ()
       (accordion () a (c 1/2) (b 1/2)))
      ("not merged when the cross-rule differs from the rule above"
       (share-v () a (,own (:made accordion) b c)) b :right ()
       (share-v () a (accordion () c b)))
      ("not merged with a third child"
       (share-v () a (share-h () b c d)) b :right ()
       (share-v () a (share-h () (share-v () c b) d)))
      ("not merged with a third child, a bar"
       (share-v () a (share-h () b c (:minimised x))) b :right ()
       (share-v () a (share-h () (share-v () c b) (:minimised x))))
      ("not merged when the two are all of the root"
       (share-h () b c) b :right ()
       (share-h () (share-v () c b)))
      ("not merged when their container does not collapse"
       (share-h () a (accordion () b c)) b :bottom ()
       (share-h () a (accordion () (share-h () c b))))
      ("not merged into tabs"
       (tabbed () a (share-h () b c)) b :right ()
       (tabbed () a (share-v () c b)))
      ("not merged into a row above a row"
       (share-h () a (share-h () b c)) b :right ()
       (share-h () a (share-v () c b)))
      ("not merged when the window enters a container"
       (share-v () a (share-h () b (share-v () c d))) b :right
       (:entry-policy :last)
       (share-v () a (share-v () c d b)))))
  "Joins that merge the stack into the container above, and that
do not: (NAME FORM WINDOW SIDE INPUTS EXPECTED).")

(test a-stack-is-merged-into-a-parent-of-its-own-rule
  (check-worked-table 'tree-join *merge-cases*))

(defparameter *strip-join-cases*
  (with-rules ((own :axis :horizontal :cross-rule 'made-rule))
    `(("share-v decides the column" share-v
       (run-h () a b c) a :right (run-h () (share-v () b a) c))
      ("tabbed decides the column" tabbed
       (run-h () a b c) a :right (run-h () (tabbed () b a) c))
      ("tabbed decides from the other side" tabbed
       (run-h () a b c) b :left (run-h () (tabbed () a b) c))
      ("the root's column-rule wins over the default" share-v
       (run-h (:column-rule tabbed) a b) a :right
       (run-h (:column-rule tabbed) (tabbed () b a)))
      ("an absent column-rule takes the default" accordion
       (run-h () a b) a :right (run-h () (accordion () b a)))
      ("a nil column-rule gives share-v" accordion
       (run-h (:column-rule nil) a b) a :right
       (run-h (:column-rule nil) (share-v () b a)))
      ("a root-only default rule gives share-v" run-h
       (run-h () a b) a :right (run-h () (share-v () b a)))
      ("a root-only column-rule param gives share-v" tabbed
       (run-h (:column-rule run-h) a b) a :right
       (run-h (:column-rule run-h) (share-v () b a)))
      ("the stack keeps the sibling's weight and width" tabbed
       (run-h () (a 1 1/2) (b 1 1/3)) a :right
       (run-h () ((tabbed () b a) 1 1/3)))
      ("in a column, the strip is not asked" tabbed
       (run-h () (share-v () a b d) c) a :bottom
       (run-h () (share-v () (share-h () b a) d) c))
      ("a rule's own cross-rule decides" tabbed
       (,own (:made accordion) a b) a :right
       (,own (:made accordion) (accordion () b a)))))
  "A join in a strip follows the column rule:
\(NAME DEFAULT-COLUMN-RULE FORM WINDOW SIDE JOIN).")

(test a-join-in-a-strip-follows-the-column-rule
  (loop for (name column-rule form window side expected) in *strip-join-cases*
        do (with-column-rule (column-rule)
             (is (equal expected (join-outcome form window side))
                 "~A: ~S ~S towards ~S with column rule ~S: expected ~S"
                 name form window side column-rule expected))))

(test an-overlay-is-left-on-every-side
  (let ((cases
          '(("b leaves the root overlay to the left"
             (overlay () a b c) b :left (share-h () b (overlay () a c)))
            ("b leaves the root overlay to the right"
             (overlay () a b c) b :right (share-h () (overlay () a c) b))
            ("b leaves the root overlay to the top"
             (overlay () a b c) b :top (share-v () b (overlay () a c)))
            ("b leaves the root overlay to the bottom"
             (overlay () a b c) b :bottom (share-v () (overlay () a c) b))
            ("b leaves an overlay in a row to the left"
             (share-h () x (overlay () a b) y) b :left
             (share-h () x b (overlay () a) y))
            ("b leaves an overlay in a row to the right"
             (share-h () x (overlay () a b) y) b :right
             (share-h () x (overlay () a) b y))
            ("b leaves an overlay in a row to the top"
             (share-h () x (overlay () a b) y) b :top
             (share-v () b (share-h () x (overlay () a) y)))
            ("a leaves an overlay beside a container"
             (overlay () a (share-v () b c)) a :right
             (share-h () (overlay () (share-v () b c)) a))
            ("a leaves an overlay beside a bar"
             (overlay () a (:minimised b)) a :right
             (share-h () (overlay () (:minimised b)) a)))))
    (dolist (edit '(tree-move tree-join))
      (loop for (name form window side expected) in cases
            do (is (equal expected (edit-outcome edit form window side))
                   "~A: ~S ~S towards ~S by ~S: expected ~S"
                   name form window side edit expected)))))

(test move-and-join-stop-for-the-same-reasons
  (loop for (name form window side inputs stop)
          in '(("an absent window" (share-h () a b) absent :right () (:no-subject))
               ("a lone window" (share-h () a) a :right () (:no-candidate))
               ("at the end of the row" (share-h () a b) b :right ()
                 (:inadmissible :along-axis share-h))
               ("at the edge of a root-only root" (run-h () a b) b :top ()
                 (:inadmissible :root-only run-h))
               ("at the edge with :wrap nil" (share-h () a b) b :top (:wrap nil)
                 (:edge)))
        do (dolist (edit '(tree-move tree-join))
             (let* ((tree (tree-of form))
                    (moved (apply edit tree window side inputs))
                    (actual (apply #'edit-stop edit form window side inputs)))
               (is (eq tree moved)
                   "~A: ~S by ~S returned a new tree" name form edit)
               (is (equal stop actual)
                   "~A: ~S ~S towards ~S with ~S by ~S: expected ~S, got ~S"
                   name form window side inputs edit stop actual)))))

(test a-step-onto-a-container-passes-it-in-every-rule-by-move-and-enters-it-by-join
  ;; Moving past a container swaps with its slot in every rule; joining enters
  ;; it. The accordion has no special case (DEC-401).
  (is (equal '(share-h () a c (overlay () b) d)
             (move-outcome '(share-h () a (overlay () b) c d) 'c :left)))
  (is (equal '(share-h () a (overlay () b c) d)
             (join-outcome '(share-h () a (overlay () b) c d) 'c :left)))
  (is (equal '(share-h () (share-v () b c) a d)
             (move-outcome '(share-h () a (share-v () b c) d) 'a :right
                           :history '(b c) :entry-policy :after-recent)))
  (is (equal '(share-h () (share-v () b a c) d)
             (join-outcome '(share-h () a (share-v () b c) d) 'a :right
                           :history '(b c) :entry-policy :after-recent)))
  (is (equal '(accordion () (tabbed () b c) a d)
             (move-outcome '(accordion () a (tabbed () b c) d) 'a :bottom)))
  (is (equal '(accordion () (tabbed () b a c) d)
             (join-outcome '(accordion () a (tabbed () b c) d) 'a :bottom))))

(test tree-move-of-an-absent-window-returns-its-input
  (let ((tree (tree-of (named-form :flat-row))))
    (is (eq tree (tree-move tree 'absent :right)))))

(defun edit-stop (edit form window side &rest inputs)
  "EDIT's second value for the tree FORM, WINDOW and SIDE, with INPUTS: why
nothing moved, nil when an outcome was taken. EDIT is a function designator."
  (nth-value 1 (apply edit (tree-of form) window side inputs)))

(defun move-stop (form window side &rest inputs)
  "TREE-MOVE's second value for the tree FORM, WINDOW and SIDE, with INPUTS:
why nothing moved, nil when an outcome was taken."
  (apply #'edit-stop 'tree-move form window side inputs))

(test tree-move-of-an-absent-window-stops-with-no-subject
  (is (equal '(:no-subject) (move-stop (named-form :flat-row) 'absent :right))))

(test tree-move-of-a-lone-window-stops-with-no-candidate
  ;; the premise comes before admissibility: no other window remains, whatever
  ;; the root's rule
  (is (equal '(:no-candidate) (move-stop '(share-h () a) 'a :right)))
  (is (equal '(:no-candidate) (move-stop '(run-h () a) 'a :top))))

(test tree-move-of-a-container-holding-every-window-stops-with-no-candidate
  ;; under a root that refuses the wrap and under one that admits it
  (dolist (case '(((tabbed () (share-v () a b)) :left)
                  ((share-h () (share-v () a b)) :top)))
    (let* ((tree (tree-of (first case)))
           (item (child-item (first (container-children tree)))))
      (multiple-value-bind (moved stop) (tree-move tree item (second case))
        (is (eq tree moved))
        (is (equal '(:no-candidate) stop))))))

(test tree-move-at-the-end-of-a-share-h-root-stops-along-its-axis
  (is (equal '(:inadmissible :along-axis share-h)
             (move-stop (named-form :flat-row) 'c :right))))

(test tree-move-at-the-edge-of-a-root-only-root-stops-with-root-only
  (is (equal '(:inadmissible :root-only run-h)
             (move-stop '(run-h () a w) 'w :top))))

(test tree-move-that-takes-an-outcome-stops-with-nil
  (is (null (move-stop (named-form :flat-row) 'b :right)) "a step")
  (is (null (move-stop (named-form :flat-row) 'b :top)) "a wrap")
  (is (null (move-stop '(master-stack () m w) 'w :right)) "a wrap with no axis"))

(test tree-move-of-nil-is-a-type-error
  (let ((window nil))
    (signals type-error
      (tree-move (tree-of (named-form :flat-row)) window :right))))

(test tree-move-of-root-is-a-type-error
  (let ((window :root))
    (signals type-error
      (tree-move (tree-of (named-form :flat-row)) window :right))))

(test tree-join-enters-along-the-targets-axis-by-the-side-it-travels
  (loop for (form window side expected)
          in '(((share-h () a (master-stack () m s1)) a :right
                (share-h () (master-stack () a m s1)))
               ((share-h () (master-stack () m s1) a) a :left
                (share-h () (master-stack () a m s1)))
               ((share-h () a (share-h () b c)) a :right
                (share-h () (share-h () a b c)))
               ((share-h () a (overlay ()) d) a :right
                (share-h () (overlay () a) d)))
        do (is (equal expected (join-outcome form window side))
               "~S towards ~S in ~S" window side form)))

(test tree-move-climbs-past-more-than-one-level
  (is (equal '(share-h () a b (share-v () c d) e)
             (move-outcome '(share-h () a (share-v () (share-h () b c) d) e) 'b :left)))
  ;; an overlay ancestor has no place beside, so the climb passes over it
  (is (equal '(share-h () a (share-v () (overlay () b) d) c e)
             (move-outcome '(share-h () a (share-v () (overlay () b c) d) e) 'c :right))))

(test tree-join-entry-is-decided-by-the-history-input
  (let ((form '(share-h () a (share-v () b c d) e)))
    (is (equal '(share-h () (share-v () b c a d) e)
               (join-outcome form 'a :right :history '(c b)
                             :entry-policy :after-recent)))
    (is (equal '(share-h () (share-v () b c d a) e)
               (join-outcome form 'a :right :history '(d) :entry-policy :last)))
    (is (equal '(share-h () (share-v () b a c d) e)
               (join-outcome form 'a :right :entry-policy :after-recent)))))

(defparameter *entering-window-cases*
  (with-rules ((untraited))
    `(("share-v, history (a), across"
       (share-v () a b c (:minimised d)) (:right :left) (a)
       (a b c w (:minimised d)) (a w b c (:minimised d)))
      ("share-v, no history, across"
       (share-v () a b c (:minimised d)) (:right) nil
       (a b c w (:minimised d)) (a w b c (:minimised d)))
      ("share-h, history (a), across"
       (share-h () a b c (:minimised d)) (:bottom :top) (a)
       (a b c w (:minimised d)) (a w b c (:minimised d)))
      ("share-h, history (b), right"
       (share-h () a b c (:minimised d)) (:right) (b)
       (w a b c (:minimised d)) (w a b c (:minimised d)))
      ("share-h, history (b), left"
       (share-h () a b c (:minimised d)) (:left) (b)
       (a b c (:minimised d) w) (a b c (:minimised d) w))
      ("share-v, only bars, right"
       (share-v () (:minimised a) (:minimised b)) (:right) nil
       ((:minimised a) (:minimised b) w) ((:minimised a) (:minimised b) w))
      ("tabbed, history (a), across"
       (tabbed () a b c (:minimised d)) (:bottom :top) (a)
       (a w b c (:minimised d)) (a w b c (:minimised d)))
      ("tabbed, history (a), right"
       (tabbed () a b c (:minimised d)) (:right) (a)
       (w a b c (:minimised d)) (w a b c (:minimised d)))
      ("tabbed, history (a), left"
       (tabbed () a b c (:minimised d)) (:left) (a)
       (a b c (:minimised d) w) (a b c (:minimised d) w))
      ("overlay, history (b), every side"
       (overlay () a b c) (:left :right :top :bottom) (b)
       (a b w c) (a b w c))
      ("rule with no traits, history (b), every side"
       (,untraited () a b c) (:left :right :top :bottom) (b)
       (a b w c) (a b w c))
      ("master-stack, history (b), every side"
       (master-stack () a b c) (:left :right :top :bottom) (b)
       (w a b c) (w a b c))))
  "Entering a container: (NAME FORM SIDES HISTORY :LAST :AFTER-RECENT), the
children after w enters from each of SIDES under both policies.")

(test an-entering-window-lands-by-the-container-and-the-policy
  (loop for (name form sides history last-order recent-order)
          in *entering-window-cases*
        do (dolist (side sides)
             (dolist (policy '(:after-recent :last))
               (let* ((expected (if (eq policy :last) last-order recent-order))
                      (moved (entered-container form side :history history
                                                :entry-policy policy))
                      (actual (mapcar #'child-form
                                      (container-children (tree-of moved)))))
                 (is (equal expected actual)
                     "~A: ~S towards ~S, history ~S, ~S: expected ~S, got ~S"
                     name form side history policy expected actual))))))

(test tree-join-enters-a-container-one-level-only
  ;; the column's own children are windows and a row: a lands in the column
  (is (equal '(share-h () (share-v () b a (share-h () c d)))
             (join-outcome '(share-h () a (share-v () b (share-h () c d))) 'a :right
                           :history '(b) :entry-policy :after-recent))))

(test tree-move-and-join-weights-travel-within-a-container-and-reset-across
  (is (equal '(share-h () a (c 3) (b 2))
             (move-outcome '(share-h () a (b 2) (c 3)) 'b :right)))
  (is (equal '(share-h () (share-v () x b y) c)
             (join-outcome '(share-h () (b 2) (share-v () x y) c) 'b :right
                           :entry-policy :after-recent))))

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

;;; A move with no place wraps the root (DEC-175, revised by IMP-120). See design § A move with no
;;; place.

(defun move-chain (form presses)
  "The outcomes, as EDIT-OUTCOME gives them, of PRESSES made in turn on the tree
of FORM: each press is (WINDOW SIDE EXPECTED), or (WINDOW SIDE EDIT EXPECTED) with
EDIT defaulting to TREE-MOVE; a press acts on the tree the one before it gave.
Under WITH-MASTER-LEFT."
  (with-master-left
    (let ((tree (tree-of form)))
      (loop for press in presses
            collect (let* ((window (first press))
                           (side (second press))
                           (edit (if (<= (length press) 3) #'tree-move (third press)))
                           (moved (funcall edit tree window side))
                           (outcome (if (eq tree moved) :unchanged (tree-form moved))))
                      (setf tree moved)
                      outcome)))))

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
    ("no axis: wraps on every side"
     (master-stack () m s1 s2)
     (((m :left (share-h () m (master-stack () s1 s2))))
      ((s1 :top (share-v () s1 (master-stack () m s2))))
      ((s2 :right (share-h () (master-stack () m s1) s2)))
      ((s2 :bottom (share-v () (master-stack () m s1) s2)))))
    ("no axis, two windows: the old root collapses"
     (master-stack () m s)
     (((s :right (share-h () m s))) ((s :bottom (share-v () m s)))))
    ("a window goes round a master-stack, and comes back from above as the master"
     (master-stack () m s1 s2)
     (((s2 :right (share-h () (master-stack () m s1) s2))
       (s2 :bottom (share-v () (master-stack () m s1) s2))
       (s2 :left (share-h () s2 (master-stack () m s1)))
       (s2 :top (share-v () s2 (master-stack () m s1)))
       (s2 :bottom tree-join (share-v () (master-stack () s2 m s1))))))
    ("as today: the step handler answers, the master exchanges with a stack child"
     (master-stack () m s1 s2)
     (((m :right (master-stack () s1 m s2)))))
    ("tabbed steps along its bar, and leaves it up and down"
     (tabbed () a b c)
     (((b :left (tabbed () b a c))) ((b :top (share-v () b (tabbed () a c))))))
    ("first tab has no step; no axis, so it wraps"
     (tabbed () a b c)
     (((a :left (share-h () a (tabbed () b c))))))
    ("an opaque old root is kept round its last window"
     (tabbed () a b)
     (((b :right (share-h () (tabbed () a) b)))))
    ("the only window, no axis"
     (master-stack () m)
     (((m :left :unchanged)) ((m :top :unchanged)))))
  "The rows of design § A move with no place → The wrap: (NAME FORM SEQUENCES).
Each sequence is a list of presses (WINDOW SIDE EXPECTED) made in turn on FORM,
EXPECTED a literal or :UNCHANGED, the tree before the press.")

(test a-move-with-no-place-gives-the-table-of-wraps
  (loop for (name form sequences) in *no-place-moves*
        do (dolist (presses sequences)
             (is (equal (mapcar (lambda (press) (car (last press))) presses)
                        (move-chain form presses))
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

(test a-move-across-a-run-h-root-never-wraps-it
  ;; a root-only root stays the root (DEC-222, amended on RV-093 F-2): no new
  ;; root of the side's rule above the strip, whether the window is a column
  ;; or the edge window of a column's own container
  (is (eq :unchanged (move-outcome '(run-h (:width 1/3) a b c) 'b :top)))
  (is (eq :unchanged (move-outcome '(run-h (:width 1/3) a b c) 'b :bottom)))
  (is (eq :unchanged
          (move-outcome '(run-h (:width 1/3) a (share-v () b c)) 'c :bottom)))
  ;; within the column, the move still steps
  (is (equal '(run-h (:width 1/3) a (share-v () c b))
             (move-outcome '(run-h (:width 1/3) a (share-v () b c)) 'b :bottom))))

;;; master-stack over columns: moves. See design § Handlers.

(defparameter *column-moves*
  `(("a left column window swaps with the master, moving nothing else"
     ,(columns '(l1 l2) 'm '(r1 r2)) l1 :right ()
     ,(columns '(m l2) 'l1 '(r1 r2)))
    ("a right column window swaps with the master, moving nothing else"
     ,(columns '(l1 l2) 'm '(r1 r2)) r1 :left ()
     ,(columns '(l1 l2) 'r1 '(m r2)))
    ("the master swaps into the left column's first window without history"
     ,(columns '(l1 l2) 'm '(r1 r2)) m :left ()
     ,(columns '(m l2) 'l1 '(r1 r2)))
    ("the master swaps into the left column's most recently focused window"
     ,(columns '(l1 l2) 'm '(r1 r2)) m :left (:history (l2 r1))
     ,(columns '(l1 m) 'l2 '(r1 r2)))
    ("the master swaps into the right column's most recently focused window"
     ,(columns '(l1 l2) 'm '(r1 r2)) m :right (:history (r2 l1))
     ,(columns '(l1 l2) 'r2 '(r1 m)))
    ("the master's :last swap ignores the policy and takes the left recent window"
     ,(columns '(l1 l2) 'm '(r1 r2)) m :left (:history (l1) :entry-policy :last)
     ,(columns '(m l2) 'l1 '(r1 r2)))
    ("the master's :last swap ignores the policy and takes the right recent window"
     ,(columns '(l1 l2) 'm '(r1 r2)) m :right (:history (r1) :entry-policy :last)
     ,(columns '(l1 l2) 'r1 '(m r2)))
    ("the outer side of the left column climbs, as out of a share-h"
     (share-h () a ,(columns '(l1 l2) 'm '(r1)) b) l1 :left ()
     (share-h () a l1 (master-stack (:left-max 2) m l2 r1) b))
    ("a hop out of the right column's top lands at the left column's top"
     ,(columns '(l1 l2) 'm '(r1 r2)) r1 :top ()
     ,(columns '(r1 l1 l2) 'm '(r2)))
    ("a hop out of the left column's bottom lands at the right column's bottom"
     ,(columns '(l1 l2) 'm '(r1)) l2 :bottom ()
     ,(columns '(l1) 'm '(r1 l2)))
    ("a hop keeps the window's weight"
     ,(columns '(l1 l2) 'm '((r1 3) r2)) r1 :top ()
     ,(columns '((r1 3) l1 l2) 'm '(r2)))
    ("a hop steps from the visible count, not from a larger cap"
     (master-stack (:left-max 5) m l1 l2 r1) l2 :bottom ()
     ,(columns '(l1) 'm '(r1 l2)))
    ("the only window of the left column climbs instead of hopping"
     (share-v () a ,(columns '(l1) 'm '(r1 r2))) l1 :top ()
     (share-v () a l1 (master-stack (:left-max 1) m r1 r2))))
  "Moves in a master-stack with columns: (NAME FORM WINDOW SIDE INPUTS
EXPECTED), EXPECTED a literal.")

(defparameter *column-joins*
  `(("a join towards a container master enters it; the emptied column is gone"
     ,(columns '(l) '(share-v () m1 m2) '(r)) l :right
     (:entry-policy :after-recent)
     (master-stack (:left-max 1) (share-v () m1 l m2) r))
    ("a master joining a column's container makes it the master; l stays left"
     ,(columns '(l) 'm '((share-v () r1 r2))) m :right
     (:entry-policy :after-recent)
     ,(columns '(l) '(share-v () r1 m r2) '())))
  "Joins in a master-stack with columns: (NAME FORM WINDOW SIDE INPUTS
EXPECTED), EXPECTED a literal.")

(test tree-move-and-join-over-columns
  (check-worked-table 'tree-move *column-moves*)
  (check-worked-table 'tree-join *column-joins*))

(test tree-move-the-same-hop-again-undoes-it
  (flet ((twice (form window side)
           (let ((once (move-outcome form window side)))
             (if (eq :unchanged once)
                 once
                 (move-outcome once window side)))))
    (let ((form (columns '(l1 l2) 'm '(r1 r2))))
      (is (equal form (twice form 'r1 :top)))
      (is (equal form (twice form 'r2 :bottom)))
      (is (equal form (twice form 'l1 :top)))
      (is (equal form (twice form 'l2 :bottom)))))
  ;; the opposite move steps along the new column
  (is (equal (columns '(l1 r1 l2) 'm '(r2))
             (move-outcome (columns '(r1 l1 l2) 'm '(r2)) 'r1 :bottom))))

(defun lossy-step (container child side &rest inputs)
  "A step handler that answers a (:replace …) losing the first child."
  (declare (ignore child side inputs))
  `(:replace ,(rest (container-children container))))

(defun duplicating-step (container child side &rest inputs)
  "A step handler that answers a (:replace …) of the right length with the
first child twice and the second lost."
  (declare (ignore child side inputs))
  (let ((children (container-children container)))
    `(:replace ,(list* (first children) (first children) (cddr children)))))

(defun inflating-step (container child side &rest inputs)
  "A step handler that answers a (:replace …) with the first child twice."
  (declare (ignore child side inputs))
  (let ((children (container-children container)))
    `(:replace ,(cons (first children) children))))

(defun reversing-step (container child side &rest inputs)
  "A step handler that answers a (:replace …) reversing the children."
  (declare (ignore child side inputs))
  `(:replace ,(reverse (container-children container))))

(test tree-move-replace-answer-with-all-the-children-reorders-them
  (with-rules ((reversing :step 'reversing-step))
    (is (equal `(,reversing () c b a)
               (move-outcome `(,reversing () a b c) 'b :right)))))

(test tree-move-replace-answer-with-a-lost-or-duplicated-child-is-an-error
  (with-rules ((lossy :step 'lossy-step)
               (duplicating :step 'duplicating-step)
               (inflating :step 'inflating-step))
    (dolist (rule (list lossy duplicating inflating))
      (signals error (tree-move (tree-of `(,rule () a b c)) 'b :right)))))

(test tree-move-a-hop-keeps-the-containers-id-rule-and-other-rules-params
  (let* ((plain (tree-of (columns '(l1 l2) 'm '(r1 r2))))
         (other (rule-params-key 'share-h))
         (tree (stamp-ids (container 'master-stack
                                     :params (list :master-stack '(:left-max 2)
                                                   other '(:ratio 1/3))
                                     :children (container-children plain))
                          (counting-minter)))
         (moved (tree-move tree 'r1 :top)))
    (is-false (eq tree moved))
    (is (equal (container-id tree) (container-id moved)))
    (is (eq (container-rule tree) (container-rule moved)))
    (is (equal '(:ratio 1/3) (getf (container-params moved) other)))
    (is (eql 3 (getf (stored-rule-params moved) :left-max)))))

(defun capping-step (container child side &rest inputs)
  "A step handler that reverses the children and caps the left column at 2."
  (declare (ignore child side inputs))
  (list :replace (reverse (container-children container)) :left-max 2))

(defun nil-entry-step (container child side &rest inputs)
  "A step handler written for the old answer, with a nil entry."
  (declare (ignore child side inputs))
  (list :replace (reverse (container-children container)) nil))

(defun whole-entry-step (container child side &rest inputs)
  "A step handler written for the old answer, with its entry in one piece."
  (declare (ignore child side inputs))
  (list :replace (reverse (container-children container)) '(:left-max 2)))

(defun unchanged-step (container child side &rest inputs)
  "A step handler that answers a (:replace …) of the parent's own children, in
their order: an edit that changes nothing."
  (declare (ignore child side inputs))
  (list :replace (copy-list (container-children container))))

(test an-old-form-step-answer-is-an-error-and-leaves-the-tree
  (with-rules ((cleared :step 'nil-entry-step)
               (whole :step 'whole-entry-step))
    (dolist (rule (list cleared whole))
      (let* ((cell (make-cell :tree (tree-of `(,rule () a b c))
                              :minter (counting-minter)))
             (before (cell-tree cell)))
        (signals error
          (edit-tree cell (lambda (tree) (tree-move tree 'b :right))))
        (is (eq before (cell-tree cell)))))))

(test a-replace-answer-with-no-change-keeps-the-params
  (with-rules ((plain :step 'reversing-step))
    (is (equal `(,plain (:ratio 2/3 :left-max 1) c b a)
               (move-outcome `(,plain (:ratio 2/3 :left-max 1) a b c)
                             'b :right)))))

(test a-replace-answer-with-a-change-stores-it-alone
  (with-rules ((capping :step 'capping-step))
    (is (equal `(,capping (:left-max 2 :ratio 2/3) c b a)
               (move-outcome `(,capping (:ratio 2/3) a b c) 'b :right)))))

(test tree-move-a-replace-answer-that-changes-nothing-returns-its-input
  (with-rules ((plain :step 'unchanged-step))
    (is (eq :unchanged (move-outcome `(,plain (:ratio 2/3) a b c) 'b :right)))))

(test a-window-passes-a-minimised-neighbour-in-one-step
  (dolist (inputs (list '(:history (b x) :entry-policy :after-recent)
                        '(:entry-policy :last)))
    (dolist (edit '(tree-move tree-join))
      (loop for (rule earlier later) in '((share-h :left :right)
                                         (share-v :top :bottom)
                                         (run-h :left :right)
                                         (accordion :top :bottom)
                                         (tabbed :left :right))
            do (dolist (neighbour '((:minimised b)
                                    (:minimised (tabbed () x y))))
                 (let ((form `(,rule () a ,neighbour c)))
                   (is (equal `(,rule () ,neighbour a c)
                              (apply #'edit-outcome edit form 'a later inputs)))
                   (is (equal `(,rule () a c ,neighbour)
                              (apply #'edit-outcome edit form 'c earlier inputs)))))))))

(test a-window-joining-never-enters-a-minimised-container
  (let ((m '(:minimised (tabbed () x y))))
    (is (equal `(share-h () (share-v () b a ,m c))
               (join-outcome `(share-h () a (share-v () b ,m c)) 'a :right
                             :history '(x) :entry-policy :after-recent)))
    (is (equal `(share-h () (share-v () b ,m c a))
               (join-outcome `(share-h () a (share-v () b ,m c)) 'a :right
                             :entry-policy :last)))
    (dolist (inputs (list '(:history (x)) '(:entry-policy :last)))
      (is (equal `(share-h () (share-v () (:minimised b) ,m a))
                 (apply #'join-outcome
                        `(share-h () a (share-v () (:minimised b) ,m))
                        'a :right inputs))))
    (dolist (edit '(tree-move tree-join))
      (is (equal `(share-h () b a ,m c)
                 (edit-outcome edit `(share-h () (share-v () a b) ,m c)
                               'a :right))))))

;;; master-stack with bars

(defparameter *arrival-cases*
  '((1 ((:minimised b) a c d) :left ((:minimised b) x a c d))
    (1 ((:minimised b) a c d) :right ((:minimised b) a x c d))
    (2 ((:minimised b) a c d) :left ((:minimised b) a x c d))
    (2 ((:minimised b) a c d) :right ((:minimised b) a c x d)))
  "x arrives beside the master a: (LEFT-MAX CHILDREN SIDE EXPECTED-CHILDREN).")

(test a-window-put-beside-the-master-lands-in-the-column-it-was-sent-to
  (loop for (left-max children side expected-children) in *arrival-cases*
        for form = `(master-stack (:left-max ,left-max) ,@children)
        for actual = (tree-form
                      (tree-insert (tree-of form) 'x
                                   (list :beside 'a side)))
        do (is (equal (restacked form expected-children) actual)
               "~S from ~S" form side)))

(defparameter *group-leave-cases*
  '((1 ((share-v () x (:minimised y)) c d) :left ((:minimised y) x c d) 2)
    (1 ((share-v () x (:minimised y)) c d) :right ((:minimised y) x c d) 2)
    (0 ((share-v () x (:minimised y)) c d) :left ((:minimised y) x c d) 0)
    (0 ((share-v () x (:minimised y)) c d) :right ((:minimised y) x c d) 0)
    (1 ((:minimised b) (share-v () x (:minimised y)) c d) :left
     ((:minimised b) (:minimised y) x c d) 0)
    (1 ((:minimised b) (share-v () x (:minimised y)) c d) :right
     ((:minimised b) (:minimised y) x c d) 0)
    (1 ((share-v () x (:minimised (tabbed () y z))) c d) :left
     ((:minimised (tabbed () y z)) x c d) 2)
    (1 ((share-v () x (:minimised (tabbed () y z))) c d) :right
     ((:minimised (tabbed () y z)) x c d) 2)
    (1 ((share-v () (accordion () x) (:minimised y)) c d) :left
     ((:minimised y) x c d) 2)
    (1 ((share-v () (accordion () x) (:minimised y)) c d) :right
     ((:minimised y) x c d) 2)
    (1 ((share-v () x (:minimised y) (:minimised z)) c d) :left
     ((share-v () (:minimised y) (:minimised z)) x c d) 2)
    (1 ((share-v () x (:minimised y) (:minimised z)) c d) :right
     ((share-v () (:minimised y) (:minimised z)) c x d) 1)
    (0 ((share-v () x (:minimised y) (:minimised z)) c d) :left
     ((share-v () (:minimised y) (:minimised z)) x c d) 1)
    (0 ((share-v () x (:minimised y) (:minimised z)) c d) :right
     ((share-v () (:minimised y) (:minimised z)) x c d) 0)
    (1 ((:minimised b) (share-v () x (:minimised y) (:minimised z)) c d)
     :left
     ((:minimised b) (share-v () (:minimised y) (:minimised z)) x c d) 2)
    (1 ((:minimised b) (share-v () x (:minimised y) (:minimised z)) c d)
     :right
     ((:minimised b) (share-v () (:minimised y) (:minimised z)) x c d) 0)
    (1 ((share-v () (share-h () x (:minimised z)) (:minimised y)) c d)
     :left
     ((share-v () (:minimised z) (:minimised y)) x c d) 2)
    (1 ((share-v () x y) c d) :right (y c x d) 1))
  "x leaves the master-stack group: (LEFT-MAX CHILDREN SIDE EXPECTED LEFT-MAX-AFTER).")

(test the-last-open-window-to-leave-the-masters-group-becomes-the-master
  (with-master-left
    (loop for (left-max children side expected-children left-max-after)
            in *group-leave-cases*
          for form = `(master-stack (:left-max ,left-max) ,@children)
          for moved = (tree-of (move-outcome form 'x side))
          do (is (equal (list left-max-after expected-children)
                        (list (getf (rule-params moved) :left-max)
                              (cddr (tree-form moved))))
                 "~S ~S towards ~S" form 'x side))))

(defparameter *master-container-leave-cases*
  '((1 ((share-v () x y) c d) :left ((x c) y (d)) 2)
    (1 ((share-v () x y) c d) :right ((c) y (x d)) 1)
    (0 ((share-v () x y) c d) :left ((x) y (c d)) 1)
    (0 ((share-v () x y) c d) :right (() y (x c d)) 0)
    (:all ((share-v () x y) c d) :left ((x c d) y ()) :all)
    (:all ((share-v () x y) c d) :right ((c d) y (x)) 2)
    (5 ((share-v () x y) c d) :left ((x c) y (d)) 5)
    (5 ((share-v () x y) c d) :right ((c) y (x d)) 1)
    (5 ((share-v () x y) c) :left ((x) y (c)) 5)
    (5 ((share-v () x y) c) :right (() y (x c)) 0)
    (1 ((:minimised b) (share-v () x y) c d) :left ((b x) y (c d)) 2)
    (1 ((:minimised b) (share-v () x y) c d) :right (() y (b x c d)) 0)
    (2 ((:minimised b) (share-v () x y) c d) :left ((b x c) y (d)) 3)
    (2 ((:minimised b) (share-v () x y) c d) :right ((b c) y (x d)) 2)
    (1 ((share-v () x y) c (:minimised d)) :left ((x c d) y ()) :all)
    (1 ((share-v () x y) c (:minimised d)) :right ((c d) y (x)) 2)
    (1 ((share-v () x (:minimised y)) c d) (:left :right) ((y c) x (d)) 2)
    (0 ((share-v () x (:minimised y)) c d) (:left :right) (() x (y c d)) 0)
    (1 ((share-v () x (tabbed () (:minimised y) (:minimised z))) c d)
     (:left :right)
     (((tabbed () (:minimised y) (:minimised z)) c) x (d)) 2)
    (1 ((tabbed () (:minimised y) (:minimised z) x) c d) :right
     (((tabbed () (:minimised y) (:minimised z)) c) x (d)) 2)
    (1 ((share-v () x (:minimised y) (:minimised z)) c d) :left
     ((x c) (share-v () (:minimised y) (:minimised z)) (d)) 2)
    (1 ((share-v () x (:minimised y) (:minimised z)) c d) :right
     ((c) (share-v () (:minimised y) (:minimised z)) (x d)) 1)
    (0 ((share-v () x (:minimised y) (:minimised z)) c d) :left
     ((x) (share-v () (:minimised y) (:minimised z)) (c d)) 1)
    (0 ((share-v () x (:minimised y) (:minimised z)) c d) :right
     (() (share-v () (:minimised y) (:minimised z)) (x c d)) 0)
    (1 ((accordion () x) c d) (:left :right) ((c) x (d)) 1)
    (0 ((accordion () x) c d) (:left :right) (() x (c d)) 0))
  "x leaves the master container: (LEFT-MAX CHILDREN SIDE SHOWN LEFT-MAX-AFTER).")

(test a-window-leaving-the-masters-container-moves-no-other-window
  (with-master-left
    (loop for (left-max children side shown left-max-after)
            in *master-container-leave-cases*
          for form = `(master-stack (:left-max ,left-max) ,@children)
          do (dolist (direction (if (listp side) side (list side)))
               (let ((expected (append shown (list left-max-after)))
                     (actual (shown-layout (tree-of (move-outcome form 'x direction)))))
                 (is (equal expected actual)
                     "~S towards ~S: expected ~S, got ~S"
                     form direction expected actual))))))

(defparameter *side-column-leave-cases*
  (let ((e (embed "k" "m")))
    `((1 (m (share-h () b a) c d) :bottom ((b a) m (c d)) 2)
      (1 (m (share-h () b a) c d) :top ((a b) m (c d)) 2)
      (1 (m c (share-h () b a) d) :bottom ((c) m (b a d)) 1)
      (1 (m c (share-h () b a) d) :top ((c) m (a b d)) 1)
      (:all (m (share-h () b a) c) :bottom ((b a c) m ()) :all)
      (2 (m (share-h () b a)) :bottom (() m (b a)) 0)
      (1 (m (share-h () (:minimised b) a) c d) :bottom ((b a) m (c d)) 2)
      (1 (m (share-h () ,e a) c d) :bottom ((,e a) m (c d)) 2)
      (1 (m (accordion () a) c d) :top ((a) m (c d)) 1)))
  "a leaves a side column's container: (LEFT-MAX CHILDREN SIDE SHOWN LEFT-MAX-AFTER).")

(test a-window-leaving-a-side-columns-container-stays-in-that-column
  (with-master-left
    (loop for (left-max children side shown left-max-after)
            in *side-column-leave-cases*
          for form = `(master-stack (:left-max ,left-max) ,@children)
          do (let ((expected (append shown (list left-max-after)))
                   (actual (shown-layout (tree-of (move-outcome form 'a side)))))
               (is (equal expected actual)
                   "~S towards ~S: expected ~S, got ~S"
                   form side expected actual)))))

(defparameter *master-stack-leave-cases*
  '(((share-h () (master-stack (:left-max 2) m a b c) z)
     c :right ((a) m (b)) 2)
    ((master-stack (:left-max 2) m a b c)
     c :right ((a) m (b)) 2)
    ((master-stack (:left-max 2) (share-v () x y) a b c)
     x :top ((a b) y (c)) 2))
  "A window leaves the master-stack altogether: (FORM WINDOW SIDE SHOWN LEFT-MAX-AFTER).")

(test a-window-leaving-a-master-stack-leaves-its-left-count-as-it-was
  (loop for (form window side shown left-max-after) in *master-stack-leave-cases*
        for result = (move-outcome form window side)
        for stack = (find 'master-stack (tree-containers (tree-of result))
                          :key #'container-rule)
        for expected = (append shown (list left-max-after))
        for actual = (and stack (shown-layout stack))
        do (is (equal expected actual)
               "~S ~S towards ~S: expected ~S, got ~S"
               form window side expected actual)))

(defparameter *master-stack-entry-cases*
  (let ((e (embed "k" "m")))
    `((2 (m a b c) ((m a b) w (c)) 3 nil)
      (1 (m a b) ((m a) w (b)) 2 nil)
      (5 (m a b c) ((m a b) w (c)) 5 nil)
      (:all (m a b) ((m a b) w ()) :all nil)
      (1 (m a (:minimised b)) ((m a b) w ()) 2 nil)
      (2 ((:minimised b) m a c) ((b m a) w (c)) 3 nil)
      (2 (m ,e a c) ((m ,e a) w (c)) 3 nil)
      (0 (m a b) (() w (m a b)) 0 nil)
      (1 (m a) ((m) w (a)) 1 nil)
      (2 (m a) ((m) w (a)) 2 nil)
      (2 (m (:minimised b) (:minimised c) d e) ((m) w (b c d e)) 1 nil)
      (1 ((:minimised b) a c) (() w (b a c)) 0 nil)
      (:all (m) ((m) w ()) :all nil)
      (2 (m) (() w (m)) 2 nil)
      (:all (m (:minimised b) (:minimised c)) ((m b c) w ()) :all nil)
      (1 ((:minimised b) a c d) (() w (b a c d)) 0 nil)
      (2 ((:minimised b) a c d) ((b a c) w (d)) 3 nil)
      (1 ((:minimised b) (:minimised e) a c) (() w (b e a c)) 0 nil)
      (3 ((:minimised b) (:minimised e) a c) (() w (b e a c)) 0 nil)
      (:all ((:minimised b) a c) ((b a c) w ()) :all nil)
      (0 ((:minimised b) a c) (() w (b a c)) 0 nil)
      (1 (a (:minimised b) c) ((a) w (b c)) 1 nil)
      (1 ((:minimised b) (:minimised e)) (() w ()) 1 nil)
      (2 (m a b c) ((w a b) m (c)) 3 t)
      (0 (m a b) (() m (w a b)) 0 t)))
  "w enters a master-stack from any side: (LEFT-MAX CHILDREN SHOWN
LEFT-MAX-AFTER W-BAR-P). SHOWN is (LEFT MASTER RIGHT).")

(test a-window-entering-a-master-stack-is-the-master-and-moves-no-other
  (with-master-left
    (loop for (left-max children shown left-max-after w-bar-p)
            in *master-stack-entry-cases*
          for form = `(master-stack (:left-max ,left-max) ,@children)
          do (dolist (side *sides*)
               (let* ((moved (entered-container form side :minimised w-bar-p))
                      (actual (shown-layout (tree-of moved)))
                      (expected (append shown (list left-max-after))))
                 (is (equal expected actual)
                     "~S towards ~S (w a bar ~S): expected ~S, got ~S"
                     form side w-bar-p expected actual))))))

(defparameter *join-column-cases*
  (let ((e (embed "k" "m")))
    `(((master-stack (:left-max 2) m a (share-v () x y) c d)
       a :bottom (((share-v () a x y)) m (c d)) 1)
      ((master-stack (:left-max 3) m a (share-v () x y) ,e c d)
       a :bottom (((share-v () a x y) ,e) m (c d)) 2)
      ((master-stack (:left-max 2) m (share-v () x y) a c d)
       a :top (((share-v () x y a)) m (c d)) 1)
      ((master-stack (:left-max 1) m l a (share-v () x y) d)
       a :bottom ((l) m ((share-v () a x y) d)) 1)
      ((master-stack (:left-max 2) m a b c d)
       a :bottom (((share-h () b a)) m (c d)) 1)
      ((master-stack (:left-max 2) m a b c d)
       b :top (((share-h () a b)) m (c d)) 1)
      ((master-stack (:left-max 2) m a b c d)
       c :bottom ((a b) m ((share-h () d c))) 2)
      ((master-stack (:left-max 3) m a b ,e c d)
       a :bottom (((share-h () b a) ,e) m (c d)) 2)
      ((master-stack (:left-max 1) m a b c)
       b :bottom ((a) m ((share-h () c b))) 1)
      ((master-stack (:left-max 2) m a b c)
       a :bottom (((share-h () b a)) m (c)) 2)
      ((master-stack (:left-max :all) m a b)
       a :bottom (((share-h () b a)) m ()) :all)
      ((master-stack (:left-max :all) m a b c)
       a :bottom (((share-h () b a) c) m ()) :all)
      ((master-stack () m a b c)
       a :bottom (() m ((share-h () b a) c)) 0)))
  "A window joining into a side column, entering a container or stacking with a
window: (FORM WINDOW SIDE SHOWN LEFT-MAX).")

(test a-window-that-joins-in-a-side-column-moves-no-other
  (with-master-left
    (loop for (form window side shown left-max) in *join-column-cases*
          for expected = (append shown (list left-max))
          for actual = (with-master-left
                         (shown-layout (tree-of (join-outcome form window side))))
          do (is (equal expected actual)
                 "~S ~S towards ~S: expected ~S, got ~S"
                 form window side expected actual))))

(defparameter *master-pair-cases*
  '(("the master joins the recent right window"
     (master-stack (:left-max 2) m a b c d) m :right (:history (d))
     ((a b) (share-v () d m) (c)) 2)
    ("the master joins the recent left window"
     (master-stack (:left-max 2) m a b c d) m :left (:history (b))
     ((a) (share-v () b m) (c d)) 1)
    ("a left window joins the master"
     (master-stack (:left-max 2) m a b c d) a :right (:history (m))
     ((b) (share-v () m a) (c d)) 1)
    ("a right window joins the master"
     (master-stack (:left-max 2) m a b c d) c :left (:history (m))
     ((a b) (share-v () m c) (d)) 2)
    ("a lone left window joins the master"
     (master-stack (:left-max 1) m l r) m :left ()
     (() (share-v () l m) (r)) 1)
    ("a bar before the master"
     (master-stack () (:minimised b) m c) m :right ()
     (() (share-v () c m) ()) 0))
  "A pair with the master is the master:
\(NAME FORM WINDOW SIDE INPUTS SHOWN LEFT-MAX).")

(test a-pair-with-the-master-is-the-master
  (with-master-left
    (loop for (name form window side inputs shown left-max) in *master-pair-cases*
          for expected = (append shown (list left-max))
          for actual = (with-master-left
                         (shown-layout
                          (tree-of (apply #'join-outcome form window side inputs))))
          do (is (equal expected actual) "~A: ~S ~S towards ~S: expected ~S, got ~S"
                 name form window side expected actual))))

(defun column-leaf-sets (tree)
  "The sets of leaves in the (left master right) columns TREE shows."
  (destructuring-bind (left master right) (shown-columns tree)
    (flet ((leaf-set (items)
             (loop for item in items append (orrery.model::item-leaves item))))
      (list (leaf-set left)
            (leaf-set (and master (list master)))
            (leaf-set right)))))

(defparameter *join-leave-cases*
  (let ((e (embed "k" "m")))
    `(((master-stack (:left-max 2) m a b c d)
       ((a :bottom) (b :top) (c :bottom) (d :top)) (:top :bottom))
      ((master-stack (:left-max 3) m a b ,e c d)
       ((a :bottom)) (:top :bottom))
      ((master-stack (:left-max 2) m a (share-v () x y) c d)
       ((a :bottom)) (:top))))
  "Joining then leaving a side column: (FORM ((WINDOW JOIN-SIDE) ...) LEAVE-SIDES).")

(test joining-and-leaving-puts-every-window-back-in-its-column
  (loop for (form joins leave-sides) in *join-leave-cases*
        do (dolist (join joins)
             (destructuring-bind (window join-side) join
               (dolist (leave-side leave-sides)
                 (dolist (leave-edit (list #'tree-join #'tree-move))
                   (let* ((tree (tree-of form))
                          (before (column-leaf-sets tree))
                          (joined (tree-join tree window join-side))
                          (left (funcall leave-edit joined window leave-side)))
                     (is (not (eq (tree-container-of joined window) joined))
                         "~S ~S towards ~S joined nothing: ~S"
                         form window join-side (tree-form joined))
                     (is (every #'same-set-p before (column-leaf-sets left))
                         "~S ~S towards ~S then ~S with ~S: ~S -> ~S"
                         form window join-side leave-side
                         (if (eq leave-edit #'tree-join) 'join 'move)
                         before (column-leaf-sets left)))))))))

(defparameter *swap-master-cases*
  '(((master-stack () a c (:minimised b))
     (master-stack () (:minimised b) c a) c)
    ((master-stack () a (:minimised b) c)
     (master-stack () (:minimised b) a c) a))
  "Swapping a and b: (FORM EXPECTED MASTER).")

(test trading-the-master-for-a-bar-makes-the-next-open-child-the-master
  (loop for (form expected master) in *swap-master-cases*
        for moved = (tree-swap-items (tree-of form) 'a 'b)
        do (is-tree expected moved)
           (is (eq master (shown-master moved)) "master of ~S" (tree-form moved))))

(defparameter *mirror-bar-cases*
  '(((master-stack (:left-max 1) (:minimised b) a c d)
     a (() a (b c d)))
    ((master-stack (:left-max 1) (:minimised b) (:minimised e) a c d)
     a (() a (b e c d))))
  "Mirrors: (FORM MASTER COLUMNS-OF-ITEMS).")

(test a-mirror-keeps-the-master-behind-a-bar
  (loop for (form master columns) in *mirror-bar-cases*
        for once = (rule-mirrored (tree-of form))
        for twice = (rule-mirrored once)
        do (is (eq master (shown-master once)) "~S mirrored" form)
           (is (equal columns (shown-columns twice)) "~S mirrored twice" form)))

(defparameter *bar-pass-cases*
  '(((master-stack () a (:minimised b) c d) c :top
     (master-stack () a c (:minimised b) d))
    ((master-stack () a c (:minimised b) d) c :bottom
     (master-stack () a (:minimised b) c d))
    ((master-stack () a (:minimised (tabbed () y z)) c) c :top
     (master-stack () a c (:minimised (tabbed () y z))))
    ((master-stack () (:minimised b) a c d) c :top
     (master-stack () a c (:minimised b) d))
    ((master-stack () (:minimised b) a c (:minimised d)) c :bottom
     (master-stack () (:minimised b) a (:minimised d) c))
    ((master-stack (:left-max 1) a (:minimised b) c d) c :top
     (master-stack () a c (:minimised b) d))
    ((master-stack (:left-max 1) a c (:minimised b) (:minimised d)) c :bottom
     (master-stack (:left-max :all) a (:minimised b) c (:minimised d)))
    ((master-stack (:left-max 2) a (:minimised b) c d) c :top
     (master-stack (:left-max 2) a c (:minimised b) d))
    ((master-stack (:left-max 1) a (:minimised b) (:minimised c)) a :bottom
     (master-stack (:left-max 1) (:minimised b) a (:minimised c)))
    ((master-stack () (:minimised b) a) a :top
     (master-stack () a (:minimised b)))
    ;; no bar on that side to pass: the move wraps the root
    ((master-stack () a (:minimised b)) a :top (share-v () a (:minimised b)))
    ((master-stack () a (:minimised b)) a :left (share-h () a (:minimised b)))
    ((master-stack () a (:minimised b)) a :right (share-h () (:minimised b) a)))
  "Passing bars: (FORM WINDOW SIDE EXPECTED).")

(test a-window-passes-a-bar-in-a-column-of-a-master-stack
  (with-master-left
    (loop for (form window side expected) in *bar-pass-cases*
          do (dolist (policy '(:after-recent :last))
               (is (equal expected (move-outcome form window side :entry-policy policy))
                   "~S ~S towards ~S under ~S" form window side policy)))))

(defparameter *master-stack-choice-cases*
  '(((master-stack () (:minimised b) a c d) c :left ()
     (master-stack () (:minimised b) c a d))
    ((master-stack () (:minimised b) a c d) a :right (:history (d))
     (master-stack () (:minimised b) d c a))
    ((master-stack () a c (:minimised d)) a :right (:entry-policy :last)
     (master-stack () c a (:minimised d)))
    ((master-stack () a c (:minimised d)) a :right
     (:history (d c) :entry-policy :after-recent)
     (master-stack () c a (:minimised d)))
    ((master-stack (:left-max 1) a c (:minimised b)) a :left ()
     (master-stack (:left-max 1) c a (:minimised b)))
    ;; no open window on that side: the move wraps the root
    ((master-stack (:left-max 1) a c (:minimised b)) a :right ()
     (share-h () (master-stack (:left-max 1) c (:minimised b)) a))
    ((master-stack (:left-max 2) (:minimised b) a c d e) d :top ()
     (master-stack (:left-max 3) a d (:minimised b) c e))
    ((master-stack (:left-max 2) (:minimised b) a c d e) e :bottom ()
     (master-stack (:left-max 3) (:minimised b) a c e d))
    ((master-stack (:left-max 1) a c d (:minimised e)) d :top ()
     (share-v () d (master-stack (:left-max 1) a c (:minimised e)))))
  "Master-stack steps: (FORM WINDOW SIDE INPUTS EXPECTED).")

(test a-master-stack-step-chooses-among-the-open-windows
  (loop for (form window side inputs expected) in *master-stack-choice-cases*
        do (is (equal expected (apply #'move-outcome form window side inputs))
               "~S ~S towards ~S with ~S" form window side inputs)))

(test with-nothing-open-a-master-stack-takes-no-step
  (is-answers '(master-stack (:left-max 1) (:minimised a) (:minimised b) (:minimised c))
              (loop for window in '(a b c)
                    append (loop for side in *sides*
                                 collect `(:step ,window ,side nil)))))

;;; From one display to the next: what focus and move do at the edge of a display, beside
;;; another, and what join, reach, split and group do there. Which display lies on a side
;;; and where a step between two lands are pure (CROSSING, t/monitor-model.lisp).

(def-suite* direction-across-displays :in :unit)

(defun tiled-displays-wm (focus &rest displays)
  "A WM over DISPLAYS, each (CONNECTOR (x y width height) FORM . FLOATS), as MAKE-TEST-WM's
:outputs: the current context's cell there has the tree of FORM, a blank one when NIL, and
floats each of FLOATS in *FLOAT-BOX*. A symbol is one window, of its keyword's proxy, in
every cell that names it. FOCUS, (CONNECTOR . NAMES), is where the keyboard ends, having
focused NAMES there in order."
  (let* ((names (remove-duplicates
                 (loop for (nil nil form . floats) in displays
                       append (and form (tree-windows (tree-of form)))
                       append floats)))
         (by-name (pairlis names
                           (apply #'adopted-windows
                                  (mapcar #'alexandria:make-keyword names))))
         (wm (apply #'register-windows
                    (make-test-wm :outputs (loop for (connector rect) in displays
                                                 collect (list connector rect)))
                    (mapcar #'cdr by-name))))
    (loop for (connector nil form . floats) in displays
          for cell = (cell-of wm (current-context wm) connector)
          do (when form
               (edit-tree cell (constantly (tree-of (sublis by-name form)))))
             (add-floats cell (apply #'floats-in-box (windows-named floats by-name))))
    (destructuring-bind (connector . names) focus
      (focus-output-from wm connector)
      (focus-names wm connector names))
    wm))

(defun focus-names (wm connector names)
  "Focus the windows called NAMES, symbols, in turn in the current context's cell on
CONNECTOR of WM."
  (focus-in-order (wm-seat wm) (cell-of wm (current-context wm) connector)
                  (loop for name in names
                        collect (called wm (alexandria:make-keyword name)))
                  wm))

(defun side-by-side (focus near far)
  "A TILED-DISPLAYS-WM of A, 400 by 300 with the tree of NEAR, and B, its like to the
right, with FAR. FOCUS is the window focused on A."
  (tiled-displays-wm (list "A" focus)
                     (list "A" '(0 0 400 300) near) (list "B" '(400 0 400 300) far)))

(defun keyboard-place-on (wm &optional (seat (wm-seat wm)))
  "Where SEAT's keyboard is, as (NAME CONNECTOR)."
  (destructuring-bind (window connector) (keyboard-on wm seat)
    (list (and window (window-proxy window)) connector)))

(defun places-after (wm function side count)
  "KEYBOARD-PLACE-ON after each of COUNT calls of FUNCTION on SIDE."
  (loop repeat count
        do (run-command wm function side)
        collect (keyboard-place-on wm)))

(defun tiles-on (wm connector &optional (context (current-context wm)))
  "The tree of CONTEXT's cell on CONNECTOR, windows by name."
  (cell-proxy-form (cell-of wm context connector)))

;;; focus

(test focus-crosses-to-the-window-nearest-the-edge-and-level-with-the-one-left
  (with-manage-config
    (loop
      for (side from expected . displays)
        in '((:right ("A" b) (:c "B")
              ("A" (0 0 400 300) (share-h () a b)) ("B" (400 0 400 300) (share-h () c d)))
             (:left ("B" c) (:b "A")
              ("A" (0 0 400 300) (share-h () a b)) ("B" (400 0 400 300) (share-h () c d)))
             (:right ("A" a) (:c "B")
              ("A" (0 0 400 300) (share-v () a b)) ("B" (400 0 400 300) (share-v () c d)))
             (:right ("A" b) (:d "B")
              ("A" (0 0 400 300) (share-v () a b)) ("B" (400 0 400 300) (share-v () c d)))
             (:bottom ("A" b) (:d "B")
              ("A" (0 0 400 300) (share-h () a b)) ("B" (0 300 400 300) (share-h () c d)))
             (:top ("B" c) (:a "A")
              ("A" (0 0 400 300) (share-h () a b)) ("B" (0 300 400 300) (share-h () c d)))
             ;; of unequal size, and not aligned
             (:right ("A" a) (:c "B")
              ("A" (0 0 400 600) (share-v () a b)) ("B" (400 200 200 300) (share-v () c d)))
             (:right ("A" b) (:d "B")
              ("A" (0 0 400 600) (share-v () a b)) ("B" (400 200 200 300) (share-v () c d)))
             ;; level with none of them, and with a space between the displays
             (:right ("A" a) (:c "B")
              ("A" (0 0 400 600) (share-v () a b)) ("B" (500 400 200 200) (share-v () c d)))
             ;; as near to two of them: the first
             (:right ("A" a) (:c "B")
              ("A" (0 0 400 300) (share-h () a)) ("B" (400 0 400 300) (share-v () c d)))
             ;; what lies on that side here comes first
             (:right ("A" a) (:b "A")
              ("A" (0 0 400 300) (share-h () a b)) ("B" (400 0 400 300) (share-h () c d))))
      do (let ((wm (apply #'tiled-displays-wm from displays)))
           (is (null (command-warnings wm #'focus side)))
           (is (equal expected (keyboard-place-on wm))
               "~S from ~S over ~S" side from displays)))))

(test focus-reaches-every-column-of-a-strip-before-the-next-display
  ;; the third column, off screen, lies where the next display is
  (with-manage-config
    (let ((wm (side-by-side 'a '(run-h (:width 1/2) a b c) '(share-h () d e))))
      (is (equal '((:b "A") (:c "A") (:d "B")) (places-after wm #'focus :right 3)))
      (is (equal '((:c "A") (:b "A") (:a "A") (:a "A"))
                 (places-after wm #'focus :left 4))))))

(test focus-enters-a-strip-at-the-columns-in-sight
  (with-manage-config
    (let ((wm (side-by-side 'a '(share-h () a) '(run-h (:width 1/2) c d e))))
      (focus-names wm "B" '(e))
      (focus-names wm "A" '(a))
      (run-command wm #'focus :right)
      (is (equal '(:d "B") (keyboard-place-on wm))))))

(test focus-crosses-from-a-float-and-onto-one
  (with-manage-config
    (flet ((crossed-to (from side)
             (let ((wm (tiled-displays-wm from
                                    '("A" (0 0 400 300) (share-h () a) f)
                                    '("B" (400 0 400 300) nil g))))
               (run-command wm #'focus side)
               (keyboard-place-on wm))))
      (is (equal '(:g "B") (crossed-to '("A" a f) :right)))
      (is (equal '(:g "B") (crossed-to '("A" f a) :right)))
      ;; as near as the tile beneath it, which is not where the eye is
      (is (equal '(:f "A") (crossed-to '("B" g) :left))))))

(test focus-crosses-from-a-shown-pad-and-onto-one
  (with-manage-config
    (destructuring-bind (b p) (adopted-windows :b :p)
      (multiple-value-bind (wm seat pad a) (app-pad-wm)
        (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
        (tile-last (cell-of wm (current-context wm) "DP-2") b)
        (register-also wm b p)
        (summon-pad pad seat wm p)
        (is (equal '(:p "DP-1") (keyboard-place-on wm)) "fixture")
        (run-command wm #'focus :right)
        (is (equal '(:b "DP-2") (keyboard-place-on wm)))
        ;; the pad is over the middle of A, so its middle is as near: what is above wins
        (focus-in-order seat (cell-of wm (current-context wm) "DP-1") (list a) wm)
        (run-command wm #'focus :right)
        (run-command wm #'focus :left)
        (is (equal '(:p "DP-1") (keyboard-place-on wm)))))
    (multiple-value-bind (wm seat pad a)
        (app-pad-wm :window (first (adopted-windows :p)))
      (show-on wm pad "DP-2")
      (focus-in-order seat (cell-of wm (current-context wm) "DP-1") (list a) wm)
      (run-command wm #'focus :right)
      (is (equal '(:p "DP-2") (keyboard-place-on wm)))
      (is-true (eq (cell-of wm pad "DP-2") (nth-value 1 (keyboard-focus seat wm)))))))

(test focus-crosses-onto-a-pin-shown-there-and-not-onto-a-hidden-one
  (loop for (shown-p . expected) in '((t :p "DP-2") (nil nil "DP-2"))
        do (with-manage-config
             (destructuring-bind (a p) (adopted-windows :a :p)
               (let ((wm (register-windows
                          (two-monitor-wm :tree (list 'share-h nil a) :focus (list a)) a p)))
                 (add-floats (cell-of wm (pinned-context wm) "DP-2") (floats-in-box p))
                 (setf (tier-shown-p :pinned wm) shown-p)
                 (run-command wm #'focus :right)
                 (is (equal expected (keyboard-place-on wm)) "shown: ~S" shown-p))))))

(test focus-crosses-from-an-empty-display-and-to-one
  (with-manage-config
    (let ((wm (side-by-side 'a '(share-h () a) nil)))
      (is (equal '((nil "B") (nil "B")) (places-after wm #'focus :right 2)))
      (is (equal '((:a "A")) (places-after wm #'focus :left 1))))
    ;; level with the whole edge, so its middle is nearest
    (let ((wm (tiled-displays-wm '("A") '("A" (0 0 400 300) nil)
                           '("B" (400 0 400 300) (share-v () c d e)))))
      (is (equal '((:d "B")) (places-after wm #'focus :right 1))))))

(test focus-crosses-only-onto-what-is-in-sight
  (with-manage-config
    (loop for (far used zoom expected)
            in '(((tabbed () c d) d nil :d)
                 ((share-h () (:minimised c) d) d nil :d)
                 ((share-h () (:minimised (share-v () c e)) d) d nil :d)
                 ((share-h () c d) d toggle-fullscreen :d)
                 ((share-h () c d) d toggle-maximized :d)
                 ((share-h () c d) d nil :c))
          do (let ((wm (side-by-side 'a '(share-h () a) far)))
               (focus-names wm "B" (list used))
               (when zoom
                 (run-command wm zoom))
               (focus-names wm "A" '(a))
               (run-command wm #'focus :right)
               (is (equal (list expected "B") (keyboard-place-on wm)) "~S ~S" far zoom)))))

(test focus-crosses-onto-the-fullscreen-window-whatever-is-above-or-below-it
  ;; C and the pin are both nearer the edge than the middle of the display
  (with-manage-config
    (loop for fullscreen in '(:d :p)
          do (destructuring-bind (p) (adopted-windows :p)
               (let* ((wm (side-by-side 'a '(share-h () a) '(share-h () c d)))
                      (pins (cell-of wm (pinned-context wm) "B")))
                 (register-also wm p)
                 (add-floats pins (list (list p '(0 1/4 1/2 1/2))))
                 (take-focus (wm-seat wm) (called wm fullscreen) wm)
                 (run-command wm #'toggle-fullscreen)
                 (focus-names wm "A" '(a))
                 (run-command wm #'focus :right)
                 (is (equal (list fullscreen "B") (keyboard-place-on wm))))))))

(test focus-crosses-onto-a-maximised-pin-and-not-onto-the-tiles-it-covers
  (with-manage-config
    (destructuring-bind (p) (adopted-windows :p)
      (let ((wm (side-by-side 'a '(share-h () a) '(share-h () c d))))
        (register-also wm p)
        (add-floats (cell-of wm (pinned-context wm) "B") (floats-in-box p))
        (take-focus (wm-seat wm) p wm)
        (run-command wm #'toggle-maximized)
        (focus-names wm "A" '(a))
        (run-command wm #'focus :right)
        (is (equal '(:p "B") (keyboard-place-on wm)))))))

(test focus-crosses-onto-a-window-that-both-displays-hold
  ;; A shows W, as the display used last; focused on B, it is drawn there
  (with-manage-config
    (let ((wm (side-by-side 'a '(share-h () w a) '(share-h () w d))))
      (run-command wm #'focus :right)
      (is (equal '(:w "B") (keyboard-place-on wm))))))

(test focus-crosses-past-a-window-minimised-in-a-pin-above-the-tile-it-also-is
  (with-manage-config
    (let* ((wm (side-by-side 'a '(share-h () a) '(share-h () c d)))
           (pins (cell-of wm (pinned-context wm) "B")))
      (add-floats pins (floats-in-box (called wm :c)))
      (run-command wm #'minimise-item wm pins (called wm :c))
      (run-command wm #'focus :right)
      (is (equal '(:d "B") (keyboard-place-on wm))))))

(test focus-onto-a-display-with-nothing-in-sight-focuses-the-display
  (with-manage-config
    (loop for far in '((share-h () (:minimised c)) (share-h () (:minimised (share-v () c d))))
          do (let ((wm (side-by-side 'a '(share-h () a) far)))
               (is (equal '((nil "B")) (places-after wm #'focus :right 1)))
               (is (equal far (sublis '((:c . c) (:d . d)) (tiles-on wm "B"))))))))

(test focus-goes-along-a-row-of-displays-one-at-a-time
  (with-manage-config
    (let ((wm (tiled-displays-wm '("A" a) '("A" (0 0 400 300) (share-h () a))
                           '("B" (400 0 400 300) nil) '("C" (800 0 400 300) (share-h () c)))))
      (is (equal '((nil "B") (:c "C") (:c "C")) (places-after wm #'focus :right 3)))
      (is (equal '((nil "B") (:a "A") (:a "A")) (places-after wm #'focus :left 3))))))

(test a-display-above-another-lies-on-no-other-side-of-it
  ;; of unequal width, so the middle of each is to one side of the other's
  (with-manage-config
    (let ((displays '(("T" (0 0 500 300) (share-h () a)) ("L" (0 300 400 300) (share-h () b)))))
      (loop for (from side expected) in '(("L" :right (:b "L")) ("L" :left (:b "L"))
                                          ("L" :bottom (:b "L")) ("L" :top (:a "T"))
                                          ("T" :left (:a "T")) ("T" :right (:a "T"))
                                          ("T" :top (:a "T")) ("T" :bottom (:b "L")))
            do (dolist (command (list #'focus #'move))
                 (let ((wm (apply #'tiled-displays-wm
                                  (list from (if (equal from "T") 'a 'b)) displays)))
                   (run-command wm command side)
                   (is (equal (if (eq command #'focus)
                                  expected
                                  (list (if (equal from "T") :a :b) (second expected)))
                              (keyboard-place-on wm))
                       "~S of ~S by ~S" side from command)))))))

(test focus-enters-the-context-a-display-holds
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (destructuring-bind (w) (adopted-windows :w)
        (register-also wm w)
        (tile-last (cell-of wm "web" "DP-2") w)
        (hold wm "web" "DP-2")
        (focus-in-order seat near (list a) wm)
        (run-command wm #'focus :right)
        (is (equal '(:w "DP-2") (keyboard-place-on wm)))
        (is (eq (find-context wm "web") (current-context wm)))))))

(test focus-of-another-seat-crosses-from-the-display-its-keyboard-is-on
  (with-manage-config
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :one) (make-seat :two)))
      (declare (ignore far))
      (let ((other (second (wm-seats wm))))
        (take-focus other b wm (monitor-on wm "DP-2"))
        (focus-in-order seat near (list a) wm)
        (run-command-as wm other #'focus :left)
        (is (equal '(:a "DP-1") (keyboard-place-on wm other)))))))

;; tiers of one display: which a zoom leaves, and how it is reckoned

(defun pinned-beside (near far &optional (box '(1/2 1/4 1/2 1/2)))
  "A SIDE-BY-SIDE of NEAR and FAR, the keyboard on :A, with the pin :P floating in BOX on
A, the display with NEAR."
  (destructuring-bind (p) (adopted-windows :p)
    (let ((wm (side-by-side 'a near far)))
      (register-also wm p)
      (add-floats (cell-of wm (pinned-context wm) "A") (list (list p box)))
      wm)))

(test focus-crosses-onto-a-display-as-its-zooms-show-once-it-is-used
  ;; both displays tile W, and B, used last, has it; on A it is zoomed, and P is pinned
  (with-manage-config
    (loop for (zoom box expected)
            in '((toggle-fullscreen (1/2 1/4 1/2 1/2) :w)
                 ;; above a maximised tile a pin is in sight: by nearness
                 (toggle-maximized (1/2 1/4 1/2 1/2) :p)
                 (toggle-maximized (0 1/4 1/4 1/2) :w))
          do (let ((wm (pinned-beside '(share-h () w a) '(share-h () d w) box)))
               (focus-names wm "A" '(w))
               (run-command wm zoom)
               (focus-names wm "B" '(d))
               (run-command wm #'focus :left)
               (is (equal (list expected "A") (keyboard-place-on wm))
                   "~S ~S" zoom box)))))

(test focus-crosses-onto-the-tab-a-display-shows-once-it-is-used
  ;; B has W, so A, not in use, shows C; focused, A shows W, used last there
  (with-manage-config
    (let ((wm (side-by-side 'c '(tabbed () c w) '(share-h () d w))))
      (focus-names wm "A" '(w))
      (focus-names wm "B" '(d))
      (run-command wm #'focus :left)
      (is (equal '(:w "A") (keyboard-place-on wm))))))

(test focus-crosses-onto-the-topmost-of-two-zoomed-tiers
  ;; C is zoomed in the tiles and P, a pin, above it; F, floating between them, is
  ;; nearest the edge
  (with-manage-config
    (dolist (zoom (list #'toggle-fullscreen #'toggle-maximized))
      (destructuring-bind (f p) (adopted-windows :f :p)
        (let ((wm (side-by-side 'a '(share-h () a) '(share-h () c))))
          (register-also wm f p)
          (add-floats (cell-of wm (current-context wm) "B")
                      (list (list f '(0 1/4 1/4 1/2))))
          (add-floats (cell-of wm (pinned-context wm) "B") (floats-in-box p))
          (focus-names wm "B" '(c))
          (run-command wm zoom)
          (take-focus (wm-seat wm) p wm)
          (run-command wm zoom)
          (focus-names wm "A" '(a))
          (run-command wm #'focus :right)
          (is (equal '(:p "B") (keyboard-place-on wm)) "~A" zoom))))))

(test focus-crosses-from-where-a-zoomed-window-lies-in-its-layout
  ;; zoomed, B covers A; in its layout it is the lower half, level with D
  (with-manage-config
    (dolist (zoom (list #'toggle-fullscreen #'toggle-maximized))
      (let ((wm (side-by-side 'b '(share-v () a b) '(share-v () c d))))
        (run-command wm zoom)
        (run-command wm #'focus :right)
        (is (equal '(:d "B") (keyboard-place-on wm)) "~A" zoom)))))

(test of-two-displays-equally-near-on-a-side-the-one-used-last-is-taken
  ;; so a step one way and back returns to the display it came from
  (with-manage-config
    (loop for (used window) in '(("B" x) ("C" y))
          do (loop for (command moved-p) in (list (list #'focus nil) (list #'move t)
                                                  (list #'focus-output nil))
                   do (let ((wm (tiled-displays-wm '("A" a) '("A" (0 0 400 600) (share-h () a))
                                                   '("B" (400 0 400 300) (share-h () x))
                                                   '("C" (400 300 400 300) (share-h () y)))))
                        (focus-names wm used (list window))
                        (focus-names wm "A" '(a))
                        (run-command wm command :right)
                        (is (equal (list (if moved-p :a (intern (symbol-name window) :keyword)) used)
                                   (keyboard-place-on wm))
                            "~A with ~A used last" command used))))))

;;; move

(test move-crosses-at-the-end-of-the-root-into-the-first-or-last-place
  (with-manage-config
    (dolist (rule '(share-h share-v tabbed accordion overlay master-stack run-h))
      (let ((wm (side-by-side 'b '(share-h () a b) `(,rule () c d))))
        (is (null (command-warnings wm #'move :right)))
        (is (equal '(share-h () :a) (tiles-on wm "A")))
        (is (equal `(,rule () :b :c :d) (tiles-on wm "B")))
        (is (equal '(:b "B") (keyboard-place-on wm)) "~S" rule))
      (let ((wm (tiled-displays-wm '("B" c) `("A" (0 0 400 300) (,rule () a b))
                             '("B" (400 0 400 300) (share-h () c d)))))
        (run-command wm #'move :left)
        (is (equal `(,rule () :a :b :c) (tiles-on wm "A")))
        (is (equal '(share-h () :d) (tiles-on wm "B")))
        (is (equal '(:c "A") (keyboard-place-on wm)) "~S" rule)))))

(test move-crosses-down-into-the-first-place-and-up-into-the-last
  (with-manage-config
    (flet ((moved (from side)
             (let ((wm (tiled-displays-wm from '("T" (0 0 400 300) (share-v () a b))
                                    '("L" (0 300 400 300) (share-v () c d)))))
               (run-command wm #'move side)
               (list (tiles-on wm "T") (tiles-on wm "L") (keyboard-place-on wm)))))
      (is (equal '((share-v () :a) (share-v () :b :c :d) (:b "L")) (moved '("T" b) :bottom)))
      (is (equal '((share-v () :a :b :c) (share-v () :d) (:c "T")) (moved '("L" c) :top))))))

(test move-does-all-it-does-on-one-display-before-it-crosses
  (with-manage-config
    (flet ((steps (form focus count)
             (let ((wm (side-by-side focus form nil)))
               (loop repeat count
                     do (run-command wm #'move :right)
                     collect (tiles-on wm "A")
                     collect (tiles-on wm "B")))))
      ;; past a sibling
      (is (equal '((share-h () :b :a) (share-h ()) (share-h () :b) (share-h () :a))
                 (steps '(share-h () a b) 'a 2)))
      ;; out of a container, the last of its windows too
      (is (equal '((share-h () :a :c :b) (share-h ()) (share-h () :a :c) (share-h () :b))
                 (steps '(share-h () a (share-v () b c)) 'b 2)))
      (is (equal '((share-h () :a :b) (share-h ()) (share-h () :a) (share-h () :b))
                 (steps '(share-h () a (tabbed () b)) 'b 2)))
      ;; beside the whole of a root that runs the other way
      (is (equal '((share-h () :b :a) (share-h ()) (share-h () :b) (share-h () :a))
                 (steps '(share-v () a b) 'a 2))))))

(test move-takes-the-only-window-across-on-every-side
  (with-manage-config
    (loop for (side rect) in '((:right (400 0 400 300)) (:left (-400 0 400 300))
                               (:top (0 -300 400 300)) (:bottom (0 300 400 300)))
          do (dolist (rule '(share-h run-h))
               (let ((wm (tiled-displays-wm '("A" a) `("A" (0 0 400 300) (,rule () a))
                                      (list "B" rect nil))))
                 (is (null (command-warnings wm #'move side)))
                 (is (equal `(,rule ()) (tiles-on wm "A")))
                 (is (equal '(share-h () :a) (tiles-on wm "B")))
                 (is (equal '(:a "B") (keyboard-place-on wm)) "~S ~S" side rule))))))

(test move-crosses-from-a-strip-and-refuses-only-where-no-display-lies
  (with-manage-config
    (let ((displays '(("A" (0 0 400 300) (run-h (:width 1/2) a b c))
                      ("R" (400 0 400 300) (share-h () r)) ("T" (0 -300 400 300) (share-h () u)))))
      (loop for (focus side near to there)
              in '((c :right (run-h (:width 1/2) :a :b) "R" (share-h () :c :r))
                   (b :top (run-h (:width 1/2) :a :c) "T" (share-h () :u :b)))
            do (let ((wm (apply #'tiled-displays-wm (list "A" focus) displays)))
                 (is (null (command-warnings wm #'move side)))
                 (is (equal near (tiles-on wm "A")))
                 (is (equal there (tiles-on wm to)))))
      (let ((wm (apply #'tiled-displays-wm '("A" b) displays)))
        (is-refused-unchanged wm "run-h" #'move :bottom))
      (let ((wm (apply #'tiled-displays-wm '("A" a) displays)))
        (is (null (command-warnings wm #'move :left)))
        (is (equal '(run-h (:width 1/2) :a :b :c) (tiles-on wm "A")))))))

(defun selected-forms (wm)
  "What the seat's selection covers in the focused cell: a window by name, a container by
its literal."
  (let ((items (run-command wm #'orrery.commands::selected-run)))
    (named-by-proxy (wm-windows wm) (mapcar #'item-form items))))

(test move-takes-a-container-across-whole-and-selected
  (with-manage-config
    (loop for (near focus far left there)
            in '(((share-h () a (share-v () b c)) b (share-h () d)
                  (share-h () :a) (share-h () (share-v () :b :c) :d))
                 ;; the whole of what is there, into a display with nothing
                 ((share-h () (share-v () b c)) c nil
                  (share-h ()) (share-h () (share-v () :b :c))))
          do (let ((wm (side-by-side focus near far)))
               (select-up wm 1)
               (is (equal '((share-v () :b :c)) (selected-forms wm)) "fixture")
               (run-command wm #'move :right)
               (is (equal left (tiles-on wm "A")))
               (is (equal there (tiles-on wm "B")))
               (is (equal '((share-v () :b :c)) (selected-forms wm)))
               (is (equal "B" (second (keyboard-place-on wm))))))))

(test move-takes-a-run-across-in-its-order-and-selected
  (with-manage-config
    (loop for (from focus side near far)
            in '(("A" b :right (share-h () :a) (share-h () :b :c :d :e :f))
                 ("B" d :left (share-h () :a :b :c :d :e) (share-h () :f)))
          do (let ((wm (tiled-displays-wm (list from focus)
                                    '("A" (0 0 400 300) (share-h () a b c))
                                    '("B" (400 0 400 300) (share-h () d e f)))))
               (run-command wm #'start-span)
               (run-command wm #'span-forward)
               (let ((run (selected-forms wm)))
                 (is (= 2 (length run)) "fixture")
                 (run-command wm #'move side)
                 (is (equal near (tiles-on wm "A")))
                 (is (equal far (tiles-on wm "B")))
                 (is (equal run (selected-forms wm))))))))

(test move-into-a-display-that-holds-the-window-leaves-it-where-it-is-there
  (with-manage-config
    (let ((wm (side-by-side 'w '(share-h () a w) '(share-h () c w d))))
      (run-command wm #'move :right)
      (is (equal '(share-h () :a) (tiles-on wm "A")))
      (is (equal '(share-h () :c :w :d) (tiles-on wm "B")))
      (is (equal '(:w "B") (keyboard-place-on wm))))))

(test move-enters-the-context-a-display-holds-and-leaves-its-pending-split
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
      (destructuring-bind (w) (adopted-windows :w)
        (register-also wm w)
        (let ((web (cell-of wm "web" "DP-2")))
          (tile-last web w)
          (set-hint web w :bottom)
          (hold wm "web" "DP-2")
          (focus-in-order seat near (list a) wm)
          (run-command wm #'move :right)
          (is (null (cell-windows near)))
          (is (equal (list b) (cell-windows far)))
          (is (equal '(share-h () :a :w) (tiles-on wm "DP-2" (find-context wm "web"))))
          (is (equal (list w :bottom) (hint-data (cell-hint web))))
          (is (equal '(:a "DP-2") (keyboard-place-on wm))))))))

(test move-at-an-embeds-edge-leaves-the-embed-and-not-the-display
  (with-manage-config
    (multiple-value-bind (wm host web w1) (two-cell-web-wm)
      (tile-last host (embed-of wm web "DP-1"))
      (focus-in-order (wm-seat wm) host (list w1) wm)
      (run-command wm #'move :right)
      (is (equal (list w1) (cell-windows host)))
      (is (null (cell-windows (cell-of wm (current-context wm) "DP-2"))))
      ;; now a tile of the host's own, at the end of its root
      (run-command wm #'move :right)
      (is (null (cell-windows host)))
      (is (equal '("DP-2") (holds-on wm (current-context wm) w1)))
      (is (equal '("DP-1") (holds-on wm web w1)) "its home keeps it"))))

(test move-takes-neither-a-whole-embed-nor-the-root-across
  (with-manage-config
    (loop for (rule side fragment) in '((share-h :right nil) (run-h :right nil)
                                        (run-h :bottom "run-h"))
          do (multiple-value-bind (wm host web w1)
                 (two-cell-web-wm)
               (set-up-monitor wm "DP-3" :area '(0 100 100 100))
               (destructuring-bind (a) (adopted-windows :a)
                 (register-also wm a)
                 (edit-tree host (constantly (tree-of (list rule nil a))))
                 (tile-last host (embed-of wm web "DP-1")))
               (focus-in-order (wm-seat wm) host (list w1) wm)
               (select-up wm 1)
               (let ((before (context-state wm))
                     (warnings (command-warnings wm #'move side)))
                 (is (equal before (context-state wm)) "~S ~S" rule side)
                 (is (if fragment
                         (search fragment (first warnings))
                         (null warnings))))))
    (let ((wm (side-by-side 'a '(share-h () a b) nil)))
      (select-up wm 1)
      (let ((before (context-state wm)))
        (is (null (command-warnings wm #'move :right)))
        (is (equal before (context-state wm)))))))

(test move-of-what-floats-stays-on-its-display
  (with-manage-config
    (destructuring-bind (p q) (adopted-windows :p :q)
      (loop for (place kind)
              in '((:base :window) (:base :container) (:base :inside)
                   (:pins :window) (:pins :inside) (:pad :window) (:pad :inside))
            do (multiple-value-bind (wm seat pad) (app-pad-wm)
                 (let ((context (ecase place
                                  (:base (current-context wm))
                                  (:pins (pinned-context wm))
                                  (:pad pad))))
                   (flet ((cell (connector) (cell-of wm context connector)))
                     (add-floats (cell "DP-1")
                                 (floats-in-box
                                  (list (if (eq kind :window) p (list 'share-h nil q p)))))
                     (register-also wm p q)
                     (if (eq place :pad)
                         (summon-pad pad seat wm p)
                         (focus-in-order seat (cell "DP-1") (list p) wm))
                     (when (eq kind :container)
                       (select-up wm 1))
                     (let ((windows (cell-windows (cell "DP-1")))
                           (box (floating-box (cell "DP-1") p)))
                       (is (null (command-warnings wm #'move :right)))
                       (is (equal windows (cell-windows (cell "DP-1"))) "~S ~S" place kind)
                       (is (null (cell-windows (cell "DP-2"))))
                       (is (equal '(:p "DP-1") (keyboard-place-on wm)) "~S ~S" place kind)
                       (is (eq (eq kind :inside)
                               (equalp box (floating-box (cell "DP-1") p)))
                           "~S ~S: the box moves unless one inside it does" place kind)))))))))

(test move-while-a-switch-previews-crosses-from-the-display-of-the-window-it-moves
  ;; right of C's display there is none; right of A's, where the focus is, there is B
  (with-manage-config
    (let ((wm (tiled-displays-wm '("A" a) '("A" (0 0 400 300) (share-h () a))
                           '("B" (400 0 400 300) nil) '("C" (800 0 400 300) (share-h () c)))))
      (focus-names wm "C" '(c))
      (focus-names wm "A" '(a))
      (start-previewing wm (wm-seat wm) :switch :c)
      (run-command wm #'move :right)
      (is (equal '(share-h () :c) (tiles-on wm "C")))
      (is (equal '(share-h ()) (tiles-on wm "B"))))))

;;; What stays within its display

(defun edge-outcome (wm function side)
  "What FUNCTION, called on SIDE, leaves on display A of WM and says, as data: the tiles,
the pending split, what the switcher or a reach previews, the keyboard and the messages."
  (let ((warnings (command-warnings wm function side))
        (cell (cell-of wm (current-context wm) "A")))
    (list warnings
          (cell-proxy-form cell)
          (named-by-proxy (wm-windows wm) (hint-data (cell-hint cell)))
          (let ((window (pending-subject (wm-seat wm) wm)))
            (and window (window-proxy window)))
          (keyboard-place-on wm))))

(test join-reach-split-and-group-at-the-edge-do-what-they-do-on-one-display
  (with-manage-config
    (with-column-rule ('share-v)
      (loop for form in '((share-h () a b) (share-v () a b) (share-h () b) (tabbed () a b)
                          (run-h (:width 1/2) a b) (share-h () a (share-v () c b)))
            do (dolist (function '(join reach split group))
                 (dolist (side *sides*)
                   (let ((one (tiled-displays-wm '("A" b) (list "A" '(0 0 400 300) form)))
                         (several (tiled-displays-wm
                                   '("A" b) (list "A" '(0 0 400 300) form)
                                   '("R" (400 0 400 300) (share-h () r))
                                   '("L" (-400 0 400 300) (share-h () l))
                                   '("T" (0 -300 400 300) (share-h () u))
                                   '("D" (0 300 400 300) (share-h () d)))))
                     (is (equal (edge-outcome one function side)
                                (edge-outcome several function side))
                         "~S ~S in ~S" function side form)
                     (is (equal '((share-h () :r) (share-h () :l) (share-h () :u)
                                  (share-h () :d))
                                (loop for connector in '("R" "L" "T" "D")
                                      collect (tiles-on several connector)))))))))))

(test with-one-display-focus-and-move-at-its-edge-change-nothing
  (with-manage-config
    (loop for (form focus . refusing) in '(((share-h () a) a) (nil nil)
                                           ((share-h () a b) b :left :top :bottom)
                                           ((run-h (:width 1/2) b) b))
          do (dolist (side (set-difference *sides* refusing))
               (dolist (function (list #'focus #'move))
                 (let* ((wm (tiled-displays-wm (if focus (list "A" focus) '("A"))
                                         (list "A" '(0 0 400 300) form)))
                        (before (context-state wm))
                        (owned (owned-state wm)))
                   (is (null (command-warnings wm function side)))
                   (is (equal before (context-state wm)) "~S ~S" form side)
                   (is (equal owned (owned-state wm)) "~S ~S" form side)))))))
