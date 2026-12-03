;;;; The evaluator, the plan and the operations. See design § Evaluator and plan.

(in-package #:orrery/tests)

;;;; Windows are symbols. WITH-RULES, IS-PLAN, IS-OPERATIONS, *TILE* and the
;;;; plan literals come from t/tree-literal.lisp. *TILE* is (rect 10 20 120 60).

(def-suite* evaluation :in :unit)

(defun plan-of (form &key history (area *tile*))
  "The plan of the tree literal FORM in AREA."
  (evaluate (tree-of form) area history))

;;; A rule written as data in the test: bad output on demand

(defun rule-function (result-fn)
  "A rule function that returns (funcall RESULT-FN children rect)."
  (lambda (children params rect active)
    (declare (ignore params active))
    (funcall result-fn children rect)))

(defun evaluate-ruled-by (rule result-fn &optional (windows '(a b)))
  "Evaluate a flat tree of WINDOWS in *TILE*, ruled by the symbol RULE defined
for the duration as the rule function of RESULT-FN."
  (with-rule-functions ((rule (rule-function result-fn)))
    (plan-of (list* rule nil windows))))

(defmacro caught-invalid-placements (form)
  "The invalid-placements condition FORM signals, or NIL when it signals none."
  `(handler-case (progn ,form nil)
     (invalid-placements (condition) condition)))

(defmacro is-rejected-naming (rule form)
  "Check that FORM signals invalid-placements, and that it names RULE."
  `(let ((condition (caught-invalid-placements ,form)))
     (is-true condition "no invalid-placements was signalled")
     (when condition
       (is (eq ,rule (invalid-placements-rule condition)))
       (is (search (symbol-name ,rule) (princ-to-string condition))
           "the report does not name the rule: ~A" condition))))

(defun placements-of-rect (children rect)
  "One visible placement of all of RECT per child."
  (mapcar (lambda (child) (declare (ignore child)) (placement rect)) children))

;;; Evaluation

(test evaluation-places-a-flat-tree
  ;; share-h in (10 20 120 60): two children of width 60.
  (is-plan '((a 10 20 60 60) (b 70 20 60 60))
           (plan-of '(share-h () a b))))

(test evaluation-places-a-nested-tree
  ;; the inner share-v is the second child's tile (70 20 60 60), split in two
  ;; heights of 30.
  (is-plan '((a 10 20 60 60) (b 70 20 60 30) (c 70 50 60 30))
           (plan-of '(share-h () a (share-v () b c)))))

(test evaluation-of-an-empty-tree-is-an-empty-plan
  (is (null (plan-of '(share-h ()))))
  ;; an empty nested container contributes nothing but still holds a place
  (is-plan '((a 10 20 60 60)) (plan-of '(share-h () a (share-v ())))))

(test evaluation-of-an-empty-container-contributes-nothing
  ;; whatever its rule: master-stack would place a child that is not there
  (is (null (plan-of '(master-stack ()))))
  (is-plan '((a 10 20 60 60)) (plan-of '(share-h () a (master-stack ())))))

(test evaluation-never-calls-the-rule-of-an-empty-container
  (with-rules ((spy))
    (let ((calls 0))
      (with-rule-functions ((spy (rule-function
                                  (lambda (children rect)
                                    (incf calls)
                                    (placements-of-rect children rect)))))
        (is (null (plan-of (list spy nil))))
        (is-plan '((a 10 20 60 60)) (plan-of (list 'share-h nil 'a (list spy nil)))))
      (is (zerop calls) "the rule was called ~D times" calls))))

(test evaluation-is-in-tree-order-with-one-entry-per-window
  (let* ((tree (tree-of '(share-h () a (share-v () b (share-h () c d)) e)))
         (plan (evaluate tree *tile* nil)))
    (is (equal (tree-windows tree) (mapcar #'car plan)))
    (is (= 5 (length plan)))))

(test evaluation-hides-the-windows-of-an-inactive-container
  ;; overlay: only the first child is active, so c and d inherit hidden and
  ;; keep the rects their share-h gives them in the full tile.
  (is-plan '((a 10 20 60 60) (b 70 20 60 60)
             (c 10 20 60 60 :hidden) (d 70 20 60 60 :hidden))
           (plan-of '(overlay () (share-h () a b) (share-h () c d)))))

(test evaluation-shows-the-container-holding-the-newest-history-window
  ;; d lies inside the second container, so it is the active child.
  (is-plan '((a 10 20 60 60 :hidden) (b 70 20 60 60 :hidden)
             (c 10 20 60 60) (d 70 20 60 60))
           (plan-of '(overlay () (share-h () a b) (share-h () c d))
                    :history '(d)))
  ;; a window of the first container, nested one level down
  (is-plan '((a 10 20 60 60) (b 70 20 60 60)
             (c 10 20 60 60 :hidden) (d 70 20 60 60 :hidden))
           (plan-of '(overlay () (share-h () a b) (share-h () c d))
                    :history '(b))))

(test evaluation-keeps-the-rect-of-a-hidden-window
  (is-plan '((a 10 20 120 60) (b 10 20 120 60 :hidden) (c 10 20 120 60 :hidden))
           (plan-of '(overlay () a b c))))

(test evaluation-hides-a-leaf-that-rounds-to-zero-area
  ;; share-h in (10 20 1 60), thirds: edges at 10, 31/3, 32/3 and 11 round to
  ;; 10, 10, 11 and 11. So a is 0 wide at 10, b is 1 wide at 10, c is 0 wide
  ;; at 11.
  (is-plan '((a 10 20 0 60 :hidden) (b 10 20 1 60) (c 11 20 0 60 :hidden))
           (plan-of '(share-h () a b c) :area (rect 10 20 1 60))))

(test evaluation-rounds-share-h-into-an-exact-partition
  ;; share-h in (5 7 100 30), thirds: edges 5, 38 1/3, 71 2/3 and 105 round
  ;; to 5, 38, 72 and 105: widths 33, 34 and 33, with no gap or overlap.
  (is-plan '((a 5 7 33 30) (b 38 7 34 30) (c 72 7 33 30))
           (plan-of '(share-h () a b c) :area (rect 5 7 100 30))))

(test evaluation-rounds-share-v-into-an-exact-partition
  ;; as above, down the height: edges 7, 40, 74 and 107.
  (is-plan '((a 5 7 30 33) (b 5 40 30 34) (c 5 74 30 33))
           (plan-of '(share-v () a b c) :area (rect 5 7 30 100))))

;;; Leaf step

(test leaf-step-rounds-the-four-edges-not-the-size
  ;; (1/2 3/2 1 1): x 0 and 2 (round 1/2 = 0, round 3/2 = 2), y 2 and 2
  ;; (round 3/2 = 2, round 5/2 = 2): width 2, height 0, so hidden.
  (is (equal '(0 2 2 0 :hidden)
             (placement-form (leaf-placement (rect 1/2 3/2 1 1) t))))
  ;; (5/2 7/2 2 2): x 2 and 4 (round 9/2 = 4), y 4 and 6 (round 7/2 = 4,
  ;; round 11/2 = 6): a 2 by 2 window, visible.
  (is (equal '(2 4 2 2)
             (placement-form (leaf-placement (rect 5/2 7/2 2 2) t)))))

(test leaf-step-keeps-the-rect-of-a-hidden-placement
  (is (equal '(1 2 3 4 :hidden)
             (placement-form (leaf-placement (rect 1 2 3 4) nil)))))

(test leaf-step-is-hidden-when-either-rounded-size-is-zero
  (is (equal '(1 2 0 4 :hidden)
             (placement-form (leaf-placement (rect 1 2 0 4) t))))
  (is (equal '(1 2 3 0 :hidden)
             (placement-form (leaf-placement (rect 1 2 3 0) t)))))

;;; Invalid rule results

(test evaluation-rejects-a-result-with-the-wrong-number-of-placements
  (with-rules ((too-few) (too-many))
    (is-rejected-naming
     too-few
     (evaluate-ruled-by too-few
                        (lambda (children rect)
                          (rest (placements-of-rect children rect)))))
    (is-rejected-naming
     too-many
     (evaluate-ruled-by too-many
                        (lambda (children rect)
                          (cons (placement rect)
                                (placements-of-rect children rect)))))))

(test evaluation-rejects-a-result-that-is-not-placements
  (with-rules ((not-a-list) (not-placements))
    (is-rejected-naming not-a-list
                        (evaluate-ruled-by not-a-list
                                           (lambda (children rect)
                                             (declare (ignore children rect))
                                             42)))
    (is-rejected-naming not-placements
                        (evaluate-ruled-by not-placements
                                           (lambda (children rect)
                                             (declare (ignore children rect))
                                             (list :one :two))))))

(test evaluation-rejects-a-width-that-cannot-be-sent
  ;; 2^31 does not fit a signed 32-bit integer.
  (with-rules ((too-wide))
    (is-rejected-naming
     too-wide
     (evaluate-ruled-by too-wide
                        (lambda (children rect)
                          (declare (ignore children))
                          (list (placement (rect (rect-x rect) (rect-y rect)
                                                 (expt 2 31) 10))))
                        '(a)))))

(test evaluation-rejects-an-inner-container-and-names-its-rule
  (with-rules ((inner-bad))
    (with-rule-functions ((inner-bad (rule-function
                                      (lambda (children rect)
                                        (declare (ignore children))
                                        (list (placement rect))))))
      (is-rejected-naming
       inner-bad (plan-of (list 'share-h nil 'a (list inner-bad nil 'b 'c)))))))

(test evaluation-checks-a-result-before-descending-into-a-child
  ;; the spy container comes first, so an evaluator that checked while
  ;; descending would reach it before it saw the bad second entry
  (with-rules ((outer-bad) (spy))
    (let ((spied '()))
      (with-rule-functions
          ((outer-bad (rule-function (lambda (children rect)
                                       (declare (ignore children))
                                       (list (placement rect) :not-a-placement))))
           (spy (rule-function (lambda (children rect)
                                 (push :called spied)
                                 (placements-of-rect children rect)))))
        (is-rejected-naming
         outer-bad (plan-of (list outer-bad nil (list spy nil 'b) 'a))))
      (is (null spied)))))

(defun circular-list-of (item)
  (let ((list (list item)))
    (setf (cdr list) list)))

(test evaluation-rejects-a-circular-result-without-hanging
  (with-rules ((circular))
    (let ((outcome
            (handler-case
                (sb-ext:with-timeout 2
                  (caught-invalid-placements
                   (evaluate-ruled-by circular
                                      (lambda (children rect)
                                        (declare (ignore children))
                                        (circular-list-of (placement rect))))))
              (sb-ext:timeout () :hung))))
      (is-true (typep outcome 'invalid-placements)
               "expected invalid-placements, got ~S" outcome)
      (when (typep outcome 'invalid-placements)
        (is (eq circular (invalid-placements-rule outcome)))))))

(test evaluation-lets-a-negative-size-fail-inside-the-rule
  ;; a type error from rect itself, not the evaluator's invalid-placements
  (with-rules ((negative))
    (is (eq :type-error
            (handler-case
                (evaluate-ruled-by negative
                                   (lambda (children rect)
                                     (declare (ignore children))
                                     (list (placement
                                            (rect 0 0 (- (rect-width rect))
                                                  10))))
                                   '(a))
              (invalid-placements () :invalid-placements)
              (type-error () :type-error))))))

;;; Active child

(defun active-of (form history)
  "The active child of the root container of the tree literal FORM."
  (active-child (tree-of form) history))

(defmacro is-active (index form history)
  "Check that the INDEXth child of the container FORM is its active child."
  `(let ((tree (tree-of ,form)))
     (is (eq (nth ,index (container-children tree))
             (active-child tree ,history)))))

(test active-child-is-the-direct-child-holding-a-history-window
  (is-active 2 '(share-h () a b c) '(c))
  (is-active 1 '(share-h () a b c) '(b a)))

(test active-child-is-decided-by-the-first-history-window-found
  ;; x is not in the container, so d, the next, decides; a is older.
  (is-active 2 '(share-h () a b d) '(x d a)))

(test active-child-finds-a-window-nested-at-any-depth
  ;; c is inside the second child, two levels down
  (is-active 1 '(share-h () a (share-v () b (share-h () c d))) '(c))
  (is-active 1 '(share-h () a (share-v () b (share-h () c d))) '(d a)))

(test active-child-falls-back-to-the-first-child
  (is-active 0 '(share-h () a b c) '(x y))
  (is-active 0 '(share-h () a b c) '()))

(test active-child-of-an-empty-container-is-nil
  (is (null (active-of '(share-h ()) '(a))))
  (is (null (active-of '(share-h ()) '()))))

;;; Rule redefinition

(test evaluation-follows-a-rule-redefined-through-its-symbol
  (with-rules ((live))
    (let ((tree (tree-of (list live nil 'a 'b))))
      (with-rule-functions ((live (rule-function #'placements-of-rect)))
        (is-plan '((a 10 20 120 60) (b 10 20 120 60))
                 (evaluate tree *tile* nil))
        ;; the same tree, the symbol redefined: the next plan differs
        (setf (fdefinition live)
              (rule-function
               (lambda (children rect)
                 (placements-of-rect
                  children (rect (rect-x rect) (rect-y rect)
                                 (/ (rect-width rect) 2)
                                 (rect-height rect))))))
        (is-plan '((a 10 20 60 60) (b 10 20 60 60))
                 (evaluate tree *tile* nil))))))

(test with-rule-functions-restores-a-global-rule-and-unbinds-a-fresh-one
  (let ((before (plan-of '(share-h () a b))))
    (with-rules ((fresh))
      (with-rule-functions (('share-h (rule-function #'placements-of-rect))
                            (fresh (rule-function #'placements-of-rect)))
        (is-plan '((a 10 20 120 60) (b 10 20 120 60))
                 (plan-of '(share-h () a b))))
      (is-false (fboundp fresh)))
    (is-plan (plan-form before) (plan-of '(share-h () a b)))))

;;; Round trip

(test evaluation-returns-the-same-plan-after-a-trip-through-overlay
  ;; ratio 3/5 of 120 = 72, so the master is (10 20 72 60). The stack is
  ;; (82 20 48 60) split 2:1 in height: b is 40 high, c 20.
  (let* ((tree (tree-of '(master-stack (:ratio 3/5) a (b 2) c)))
         (before (evaluate tree *tile* nil))
         (overlaid (evaluate (tree-set-rule tree nil 'overlay) *tile* nil))
         (after (evaluate (tree-set-rule (tree-set-rule tree nil 'overlay) nil
                                         'master-stack)
                          *tile* nil)))
    (is-plan '((a 10 20 72 60) (b 82 20 48 40) (c 82 60 48 20)) before)
    ;; overlay: the whole tile, the first child active
    (is-plan '((a 10 20 120 60) (b 10 20 120 60 :hidden)
               (c 10 20 120 60 :hidden))
             overlaid)
    (is-plan (plan-form before) after)))

;;; Plan lookup

(test plan-lookup-finds-a-windows-placement-or-nothing
  (let ((plan (plan-of '(share-h () a b))))
    (is (eq (cdr (second plan)) (plan-placement plan 'b)))
    (is (equal '(10 20 60 60) (placement-form (plan-placement plan 'a))))
    (is (null (plan-placement plan 'z)))
    (is (null (plan-placement '() 'a)))))

;;; Operations

(def-suite* operations :in :unit)

(defun sizes-of (&rest entries)
  "A SIZE-OF function from ENTRIES (window width height); a window not listed
has reported no size: 0 by 0."
  (lambda (window)
    (values-list (or (rest (assoc window entries)) '(0 0)))))

(defparameter *mixed-plan*
  '((a 0 0 100 50)                      ; visible
    (b 100 0 100 50 :hidden)            ; hidden, positive area
    (c 7 7 0 50 :hidden))               ; hidden, zero area
  "One entry per row of the applier contract.")

(test arrange-proposes-each-window-that-has-area
  (is (equal '((:propose a 100 50) (:propose b 100 50))
             (arrange-operations (plan-from-form *mixed-plan*)))))

(test arrange-never-proposes-a-zero-area-window
  (is (null (arrange-operations (plan-from-form '((a 3 3 0 50 :hidden))))))
  (is (null (arrange-operations (plan-from-form '((a 3 3 50 0 :hidden)))))))

(test arrange-and-render-make-nothing-of-an-empty-plan
  (is (null (arrange-operations '())))
  (is (null (render-operations '() (sizes-of) nil)))
  (is (null (render-operations '() (sizes-of) 'a))))

(test render-shows-and-positions-a-visible-window
  (is-operations '((:show a) (:position a 0 0))
                 (render-operations (plan-from-form '((a 0 0 100 50)))
                                    (sizes-of '(a 100 50)) nil)))

(test render-hides-a-hidden-window-with-area
  (is-operations '((:hide b))
                 (render-operations (plan-from-form '((b 100 0 100 50 :hidden)))
                                    (sizes-of) nil)))

(test render-hides-a-zero-area-window
  (is-operations '((:hide c))
                 (render-operations (plan-from-form '((c 7 7 0 50 :hidden)))
                                    (sizes-of) nil)))

(test render-follows-plan-order
  (is (equal '((:show a) (:position a 0 0) (:hide b) (:hide c) (:top a))
             (render-operations (plan-from-form *mixed-plan*)
                                (sizes-of '(a 100 50)) 'a))))

(defun position-of (rect-form size)
  "The (x y) of the :position that a lone visible window in RECT-FORM
(x y width height), reporting SIZE (width height), is given."
  (let ((operation
          (find :position
                (render-operations (plan-from-form (list (cons 'a rect-form)))
                                   (sizes-of (cons 'a size)) nil)
                :key #'first)))
    (rest (rest operation))))

(test render-centres-a-window-smaller-than-its-rect
  ;; rect (10 20 100 60), window 40 by 20: spare 60 and 40, so offsets 30
  ;; and 20.
  (is (equal '(40 40) (position-of '(10 20 100 60) '(40 20))))
  ;; an odd spare takes the extra pixel on the right and below: window 41 by
  ;; 21, spare 59 and 39, offsets 29 and 19.
  (is (equal '(39 39) (position-of '(10 20 100 60) '(41 21)))))

(test render-puts-a-window-larger-than-its-rect-at-the-origin
  (is (equal '(10 20) (position-of '(10 20 100 60) '(150 80))))
  ;; per axis: wider than the rect, shorter than it: x at the origin, y
  ;; centred (spare 40, offset 20)
  (is (equal '(10 40) (position-of '(10 20 100 60) '(150 20)))))

(test render-puts-a-window-that-reported-no-size-at-the-origin
  (is (equal '(10 20) (position-of '(10 20 100 60) '(0 0)))))

(test render-raises-the-focused-visible-window-last
  (is-operations '((:show a) (:position a 0 0) (:show b) (:position b 100 0)
                   (:top b))
                 (render-operations
                  (plan-from-form '((a 0 0 100 50) (b 100 0 100 50)))
                  (sizes-of '(a 100 50) '(b 100 50)) 'b)))

(test render-raises-nothing-that-is-not-visible-and-planned
  (let ((plan (plan-from-form *mixed-plan*))
        (sizes (sizes-of '(a 100 50))))
    ;; focused but hidden, positive area
    (is-operations '((:show a) (:position a 0 0) (:hide b) (:hide c))
                   (render-operations plan sizes 'b))
    ;; focused but hidden, zero area
    (is-operations '((:show a) (:position a 0 0) (:hide b) (:hide c))
                   (render-operations plan sizes 'c))
    ;; nothing focused
    (is-operations '((:show a) (:position a 0 0) (:hide b) (:hide c))
                   (render-operations plan sizes nil))
    ;; focused, but not in the plan
    (is-operations '((:show a) (:position a 0 0) (:hide b) (:hide c))
                   (render-operations plan sizes 'z))))

(test operations-refuse-a-non-integer-plan-rect
  ;; a plan is integer by construction (the leaf step rounds); one that is
  ;; not is refused where it turns into requests, visible or hidden
  (dolist (form '(((a 1/2 0 100 50))
                  ((a 0 0 201/2 50))
                  ((a 0 0 100 50) (b 0 0 100 101/2 :hidden))))
    (let ((plan (plan-from-form form)))
      (signals type-error (arrange-operations plan))
      (signals type-error (render-operations plan (sizes-of) nil)))))

