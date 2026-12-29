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

(test rule-traits-with-replaces-only-the-slots-it-names
  ;; every builtin rule: a change of one slot keeps all the others, whatever
  ;; slots the traits have
  (dolist (rule '(share-h share-v master-stack overlay tabbed accordion run-h))
    (let* ((traits (rule-traits rule))
           (changed (rule-traits-with traits :entry 'some-entry)))
      (is (equalp traits (rule-traits-with traits)) "~S: nothing named" rule)
      (is (eq 'some-entry (rule-traits-entry changed)) "~S: the entry" rule)
      (is (equalp traits (rule-traits-with changed
                                           :entry (rule-traits-entry traits)))
          "~S: the rest kept" rule))))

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

;;; A placement's bar request: what a rule asks for above its leaf's content.
;;; See design § Rules and published bars → Rule interface.

(test a-placement-carries-a-bar-request-and-its-copies-keep-it
  (let* ((tile (rect 10 20 120 60))
         (title (title-request 12))
         (folded (folded-request))
         (titled (placement tile t title)))
    (is (eq title (placement-request titled)))
    (is (eq title (placement-request
                   (orrery.model::placement-with titled :rect *tile*))))
    (is (eq title (placement-request
                   (orrery.model::placement-with titled :visible-p nil))))
    (is (eq title (placement-request (hidden-placement titled))))
    (is (eq folded (placement-request (placement tile nil folded))))
    (is (null (placement-request (placement tile))))
    (is (null (placement-request (placement tile nil))))
    (is (null (placement-request (hidden-placement (placement tile)))))))

(test title-requests-of-one-height-are-equal-and-differ-from-a-folded-request
  (is (equalp (title-request 12) (title-request 12)))
  (is (not (equalp (title-request 12) (title-request 8))))
  (is (not (equalp (title-request 0) (folded-request))))
  (is (equalp (folded-request) (folded-request))))

(test a-four-argument-rule-asks-for-no-bars
  ;; Guards the trait, not the behaviour: no built-in rule's placements change
  ;; shape or acquire a request, so a rule cannot start asking for a bar by
  ;; accident. EX-1's "evaluates exactly as before" is carried by the unchanged
  ;; existing suite, which this test cannot replace.
  (loop for rule in *built-in-rules*
        do (let* ((tree (tree-of (list* rule nil '(a b))))
                  (children (container-children tree)))
             (is (every (lambda (placed) (null (placement-request placed)))
                        (funcall rule children
                                 (append *master-params* '(:width 1/3))
                                 *tile* (first children)))
                 "~S carried a bar request" rule))))

;;; What evaluation makes of a title request: it is checked with the placement,
;;; and a height too tall for the tile is capped to it. See design § Rules and
;;; published bars.

(test a-negative-title-height-is-rejected-at-the-placement
  (with-rules ((ruled))
    (with-rule-functions ((ruled (titled-placements -1)))
      (let ((condition (handler-case (progn (evaluated-plan (list ruled nil 'a 'b))
                                            nil)
                         (invalid-placements (condition) condition))))
        (is-true condition "a title of height -1 was laid out")
        (when condition
          (is (eq ruled (invalid-placements-rule condition))
              "the report names ~S, not the rule"
              (invalid-placements-rule condition)))))))

(test a-title-height-taller-than-the-tile-is-capped-to-it
  (with-rules ((ruled))
    (with-rule-functions ((ruled (titled-placements 500)))
      (let ((plan (evaluated-plan (list ruled nil 'a 'b) :style (test-style))))
        ;; the cap shows in the reserve: a 500-high title takes the whole tile
        ;; (10 20 120 60), not 500 rows of it, and leaves no content
        (is (equal '(10 20 120 60)
                   (rect-form (bar-reserve (first (plan-bars plan))))))
        (is (equal '(10 20 120 60)
                   (rect-form (bar-bounds (first (plan-bars plan)))))
            "a title's bounds are its subject's tile, capped or not")
        (is (= 2 (length (plan-bars plan))) "one capped title per leaf")
        (is-plan '((a 10 80 120 0 :hidden) (b 10 80 120 0 :hidden)) plan)))))

;;; Ordinary titles: a style option giving every visible tiled window a title of
;;; its own. See design § Rules and published bars → Ordinary titles.

(defun title-forms (plan)
  "The reserve of each of PLAN's titles, as (x y width height), in plan order."
  (loop for bar in (plan-bars plan)
        when (eq :title (bar-kind bar)) collect (rect-form (bar-reserve bar))))

(test title-bars-is-off-by-default-and-titles-every-visible-tiled-window
  ;; off publishes no ordinary title; on carves one per leaf, of the style's
  ;; bar height, from the inset box the bar and client share: two tiles of 200
  ;; by 100 inset by the gap (10, so 5 a side) and the reserved rings (1 + 2 =
  ;; 3) are (8 8 184 84) and (8 108 184 84). Each title is the top 20 rows of
  ;; its box, and its client is flush below it: (8 28 184 64) and
  ;; (8 128 184 64)
  (let ((area (rect 0 0 200 200)))
    (is (null (plan-bars (evaluated-plan '(share-v () a b) :area area
                                         :style (barred-style)))))
    (let ((plan (evaluated-plan '(share-v () a b) :area area
                                :style (barred-style :title-bars t))))
      (is-true (style-title-bars (plan-style plan))
               "the plan carries the style its titles were resolved from")
      (is (equal '((8 8 184 20) (8 108 184 20)) (title-forms plan)))
      (is-plan '((a 8 28 184 64) (b 8 128 184 64)) plan))))

(test an-explicit-request-wins-over-the-ordinary-title
  ;; a rule that asks for a bar of its own keeps it: the ordinary title is not
  ;; added on top, so one leaf carries one bar
  (with-rules ((ruled))
    (with-rule-functions ((ruled (titled-placements 6)))
      (let ((plan (evaluated-plan (list ruled nil 'a 'b) :area (rect 0 0 200 200)
                                  :style (barred-style :title-bars t))))
        (is (= 2 (length (title-forms plan))) "one bar per leaf, not two")
        (is (every (lambda (form) (= 6 (fourth form))) (title-forms plan))
            "the request's 6 rows, not the style's bar height: ~S"
            (title-forms plan))))))

(test a-shared-tab-row-titles-its-active-child-and-no-ordinary-title-is-added
  (let ((plan (evaluated-plan '(tabbed () a b) :area (rect 0 0 200 200)
                              :style (barred-style :title-bars t))))
    (is (equal '(:tab) (mapcar #'bar-kind (plan-bars plan)))
        "the shared row is the only bar: the active child is titled there")))

(test a-nested-layouts-leaves-are-titled-at-their-own-level
  ;; the nested container carries no title of its own; its leaves do. The outer
  ;; share-v gives the nested row and c 200 by 100 each, the inner one gives a
  ;; and b 100 by 100; each leaf's 20 high title is the top of its inset box, so
  ;; the reserves are c (8 108 184 20), a (8 8 84 20) and b (108 8 84 20). A
  ;; barred leaf's client is flush below its bar inside that box: (8 28 84 64),
  ;; (108 28 84 64) and (8 128 184 64)
  (let ((plan (evaluated-plan '(share-v () (share-h () a b) c)
                              :area (rect 0 0 200 200)
                              :style (barred-style :title-bars t))))
    (is (equal '((8 108 184 20) (8 8 84 20) (108 8 84 20)) (title-forms plan)))
    (is-plan '((a 8 28 84 64) (b 108 28 84 64) (c 8 128 184 64)) plan)))

(test a-leaf-with-no-area-gets-no-ordinary-title
  (let ((plan (evaluated-plan '(share-h () (a 1) (b 999))
                              :area (rect 0 0 200 200)
                              :style (barred-style :title-bars t))))
    (is (equal 1 (length (title-forms plan)))
        "a's tile has no area, so nothing is published for it")))

(test a-tile-with-no-extent-gets-no-bar-where-boxes-share-a-border
  ;; with no gap the leaf insets are -3 and 0: a box reaches 3 back from its tile,
  ;; and would be 3 long on a tile that rounds to nothing. The area gives up those 3
  ;; first, so one of 3 or less leaves both tiles nothing, and one of 4 leaves a 1
  (flet ((bar-kinds (form width height &rest style)
           (mapcar #'bar-kind
                   (plan-bars (evaluated-plan
                               form :area (rect 0 0 width height)
                               :style (apply #'test-style :title-bars t :bar-height 20
                                             :inner-border '(:width 3) style))))))
    (loop for (extent expected) in '((1 ()) (3 ()) (4 (:title)) (5 (:title :title)))
          do (is (equal expected (bar-kinds '(share-v () a b) 200 extent)) "~A high" extent)
             (is (equal expected (bar-kinds '(share-h () a b) extent 200)) "~A wide" extent))
    (dolist (style '(() (:nested-gap 4)))
      (is (equal '(:title) (apply #'bar-kinds '(share-v () a (tabbed () b c)) 200 4 style))
          "no tab row either, under ~S" style))))

(test a-float-gets-an-ordinary-title-after-the-tiles
  (let ((plan (evaluated-plan '(share-h () a) :area (rect 0 0 200 200)
                              :style (barred-style :title-bars t)
                              :floating '((f (0 0 1/2 1/2) ())))))
    (is (equal '(a f) (mapcar #'second (bar-forms plan))))))

(test an-accordions-own-request-leaves-the-ordinary-title-nothing-to-do
  ;; every child's placement asks for a bar of its own: a strip for the folded,
  ;; the rule's title for the open one. :title-bars adds none, so the picture is
  ;; the same with the option on, and no child is bar'd twice
  (let ((form '(accordion () a b c))
        (area (rect 0 0 120 60)))
    (is (equal (bar-forms (evaluated-plan form :area area
                                         :style (barred-style)))
               (bar-forms (evaluated-plan form :area area
                                          :style (barred-style :title-bars t))))
        "one bar per child, the same bars either way")))

;;;; The built-in rules and edge moves. See design § Rules → Built-in rules
;;;; and § The tree and its edits → Resize: moving an edge.
;;;;
;;;; WITH-RULES, IS-TREE, *TILE* and PLACEMENT-FORM come from t/tree-literal.lisp. An untraited rule
;;;; here is a bare MAKE-SYMBOL.
;;;; Built-in traits are only ever read, never set.

(defun edge-axis (edge)
  "The axis along which EDGE moves."
  (ecase edge
    ((:left :right) :horizontal)
    ((:top :bottom) :vertical)))

(defun split-forms (axis rect &rest cuts)
  "Placement forms that split RECT along AXIS at CUTS, fractions of its extent
from 0 to 1, each spanning RECT across AXIS."
  (let ((x (rect-x rect)) (y (rect-y rect))
        (width (rect-width rect)) (height (rect-height rect)))
    (loop for (from to) on cuts
          while to
          collect (ecase axis
                    (:horizontal
                     (list (+ x (* from width)) y (* (- to from) width) height))
                    (:vertical
                     (list x (+ y (* from height)) width (* (- to from) height)))))))

(defun placements-of (rule child-forms &key params (rect *tile*) (active 0))
  "The placements that RULE gives the children written as CHILD-FORMS
\(tree-literal child forms). ACTIVE indexes the active child. master-stack is
given *MASTER-PARAMS* under PARAMS."
  (let ((children (container-children (tree-of (list* 'host nil child-forms)))))
    (funcall rule children
             (if (eq rule 'master-stack) (append params *master-params*) params)
             rect (nth active children))))

(defun rule-placements (&rest arguments)
  "The PLACEMENTS-OF ARGUMENTS as data."
  (mapcar #'placement-form (apply #'placements-of arguments)))

(defun move-edge-form (form window edge delta)
  "The literal of the tree FORM after moving WINDOW's EDGE by DELTA, under
WITH-MASTER-LEFT."
  (with-master-left
    (tree-form (tree-move-edge (tree-of form) window edge delta))))

(defmacro is-edge-move-noop (form window edge delta)
  "Check that moving WINDOW's EDGE of the tree FORM returns the tree itself,
under WITH-MASTER-LEFT."
  `(with-master-left
     (let* ((tree (tree-of ,form))
            (moved (tree-move-edge tree ,window ,edge ,delta)))
       (is (eq tree moved) "~S ~S ~S by ~S gave ~S" (tree-form tree) ,window ,edge
           ,delta (tree-form moved)))))

(defun child-share (tree window)
  "WINDOW's weight as a share of the root's total weight."
  (let ((children (container-children tree)))
    (/ (child-weight (find window children :key #'child-item))
       (reduce #'+ children :key #'child-weight))))

(def-suite* built-in-rules :in :unit)

;;; share-h and share-v: the same split along their own axes. Expected
;;; placements are fractions of the rect along the axis, e.g. weights 1 2 3
;;; cut it at 1/6 and 1/2.

(test share-rules-one-child-gets-the-whole-rect
  (loop for (rule) in *share-axes*
        do (is (equal '((10 20 120 60)) (rule-placements rule '(a))) "~S" rule)))

(test share-rules-split-their-axis-evenly
  (loop for (rule before) in *share-axes*
        for axis = (edge-axis before)
        do (is (equal (split-forms axis *tile* 0 1/2 1) (rule-placements rule '(a b))))
           (is (equal (split-forms axis *tile* 0 1/3 2/3 1)
                      (rule-placements rule '(a b c))))))

(test share-rules-split-their-axis-by-weight
  (loop for (rule before) in *share-axes*
        for axis = (edge-axis before)
        do (is (equal (split-forms axis *tile* 0 1/4 1)
                      (rule-placements rule '(a (b 3)))))
           (is (equal (split-forms axis *tile* 0 1/6 1/2 1)
                      (rule-placements rule '(a (b 2) (c 3)))))))

(test share-rules-keep-non-integer-sizes-exact
  ;; weights 1 2 of 3 on 100 wide by 50 high: 100/3 and 50/3 along the axis
  (let ((rect (rect 10 20 100 50)))
    (loop for (rule before) in *share-axes*
          for axis = (edge-axis before)
          do (is (equal (split-forms axis rect 0 1/3 1)
                        (rule-placements rule '(a (b 2)) :rect rect))))))

;;; master-stack

(test master-stack-one-child-gets-the-whole-rect
  (is (equal '((10 20 120 60)) (rule-placements 'master-stack '(m)))))

(test master-stack-one-child-ignores-a-non-default-ratio
  (is (equal '((10 20 120 60))
             (rule-placements 'master-stack '(m) :params '(:ratio 1/3)))))

(test master-stack-stack-children-share-the-height-by-weight
  ;; stack weights 1 3 of 4 on height 60: 15 and 45
  (is (equal '((10 20 60 60) (70 20 60 15) (70 35 60 45))
             (rule-placements 'master-stack '(m a (b 3))))))

(test master-stack-uses-the-ratio-param
  ;; ratio 1/3: master 40 wide, stack from x 50, 80 wide, heights 30
  (is (equal '((10 20 40 60) (50 20 80 30) (50 50 80 30))
             (rule-placements 'master-stack '(m a b) :params '(:ratio 1/3)))))

(test master-stack-keeps-a-non-integer-ratio-exact
  ;; ratio 2/7: master 120 * 2/7 = 240/7; stack from x 10 + 240/7 = 310/7,
  ;; 120 * 5/7 = 600/7 wide
  (is (equal '((10 20 240/7 60) (310/7 20 600/7 60))
             (rule-placements 'master-stack '(m a) :params '(:ratio 2/7)))))

(test master-stack-ignores-the-master-weight
  (is (equal (rule-placements 'master-stack '(m a (b 3)))
             (rule-placements 'master-stack '((m 7) a (b 3))))))

;;; master-stack: the columns. See design § The column model.

(defun root-placements (form &key (rect *tile*))
  "The placements, as data, that the rule of the container literal FORM gives
its own children in RECT, under its own params."
  (destructuring-bind (rule params &rest child-forms) form
    (rule-placements rule child-forms :params params :rect rect)))

(test the-columns-fixture-shows-the-columns-it-is-given
  (with-master-left
    (loop for (left master right) in '((() m ()) (() m (a)) (() m (a b))
                                       ((a) m (b)) ((a b) m (c)) ((a) m (b c))
                                       ((a b) m ()) ((a) m ()))
          do (is (equal (list left master right)
                        (columns-of (columns left master right)))
                 "~S ~S ~S" left master right))))

(test the-columns-fixture-gives-the-default-literal-for-the-default-layout
  (is (equal '(master-stack () m a b) (columns '() 'm '(a b))))
  (is (equal '(master-stack (:ratio 1/3) m a) (columns '() 'm '(a) :params '(:ratio 1/3))))
  (is (equal '(master-stack () m) (columns '() 'm '()))))

(test left-count-follows-the-cap-and-the-stack-size
  ;; rows: the cap, then the left count for n = 0 1 2 3 stack windows
  (loop for (cap . counts) in '((:all 0 1 2 3) (0 0 0 0 0) (1 0 0 1 1) (2 0 0 1 2)
                                (5 0 0 1 2) (-1 0 0 0 0) (3/2 0 0 0 0)
                                (:several 0 0 0 0) (nil 0 0 0 0))
        do (is (equal counts (loop for n from 0 to 3 collect (left-count cap n)))
               "~S" cap)))

(test master-columns-reads-the-cap-from-the-params-entry
  (with-master-left
    (is (equal '((a b) m (c)) (columns-of '(master-stack (:left-max 2) m a b c))))
    (is (equal '(() m (a b c)) (columns-of '(master-stack () m a b c))))
    (is (equal '((a b c) m ()) (columns-of '(master-stack (:left-max :all) m a b c))))))

(test an-empty-container-has-no-columns
  (is (equal '(nil nil nil) (multiple-value-list (master-columns '() '())))))

;;; column-top: where a newcomer joins the top of a side column. See design
;;; § Handlers → Entry and beside the master.

(defun column-top-of (form side)
  "COLUMN-TOP of the master-stack literal FORM towards SIDE, as data: a position
names the child's item (see ANSWER-DATA). Under WITH-MASTER-LEFT."
  (with-master-left
    (answer-data (column-top (tree-of form) side))))

(defparameter *column-tops*
  '(("master-left: a left column would not exist, the right one is the stack"
     (master-stack () m a b) nil (:after m))
    ("centred, :left-max 1: the left column tops after the master, the right after a"
     (master-stack (:left-max 1) m a b c) (:after m) (:after a))
    ("master-right, :all: the left column holds the stack, no right one appears"
     (master-stack (:left-max :all) m a b) (:after m) nil)
    ("a lone master, an integer cap: only the right column would exist"
     (master-stack (:left-max 1) m) nil (:after m))
    ("a cap above the visible count, one stack window: the cap fills left first"
     (master-stack (:left-max 1) m a) (:after m) (:after a))
    ("a cap above the visible count, two stack windows"
     (master-stack (:left-max 5) m a b) (:after m) (:after b))
    ("an empty container has no master to be beside"
     (master-stack ()) nil nil)
    ("an empty container with a cap"
     (master-stack (:left-max 1)) nil nil))
  "COLUMN-TOP cases: (NAME FORM LEFT RIGHT), the answers towards :left and :right
as data.")

(test column-top-is-the-top-of-the-side-column-when-it-will-exist
  (loop for (name form left right) in *column-tops*
        do (is (equal left (column-top-of form :left)) "~A, :left: ~S" name form)
           (is (equal right (column-top-of form :right)) "~A, :right: ~S" name form)))

(test an-empty-master-stack-has-no-placements-whatever-the-cap
  (dolist (params '(() (:left-max 1) (:left-max :all) (:ratio 1/3)))
    (is (null (rule-placements 'master-stack '() :params params)) "~S" params)))

(test the-right-column-fills-first
  ;; with one stack window the master stays on the left, at any integer cap
  (dolist (cap '(1 2 5))
    (is (equal '((10 20 60 60) (70 20 60 60))
               (rule-placements 'master-stack '(m a) :params `(:left-max ,cap)))
        "~S" cap))
  ;; the second makes it centred: the first stack window goes left
  (is (equal '((40 20 60 60) (10 20 30 60) (100 20 30 60))
             (rule-placements 'master-stack '(m a b) :params '(:left-max 1)))))

(test all-puts-the-master-on-the-right
  (loop for (windows . expected)
          in '(((a) (70 20 60 60) (10 20 60 60))
               ((a b) (70 20 60 60) (10 20 60 30) (10 50 60 30))
               ((a b c) (70 20 60 60) (10 20 60 20) (10 40 60 20) (10 60 60 20)))
        do (is (equal expected
                      (rule-placements 'master-stack (cons 'm windows)
                                       :params '(:left-max :all)))
               "~S" windows)))

(test a-cap-survives-a-shrinking-stack
  (flet ((placed (&rest windows)
           (rule-placements 'master-stack (cons 'm windows) :params '(:left-max 2))))
    (let ((centred (placed 'a 'b 'c)))
      (is (equal '((40 20 60 60) (10 20 30 30) (10 50 30 30) (100 20 30 60))
                 centred))
      ;; two stack windows: one a side, the other the right column
      (is (equal '((40 20 60 60) (10 20 30 60) (100 20 30 60)) (placed 'a 'b)))
      ;; one: the side layout, the cap unchanged
      (is (equal '((10 20 60 60) (70 20 60 60)) (placed 'a)))
      ;; and back to three: the same left count
      (is (equal centred (placed 'a 'b 'c))))
    (is (equal '((a b) m (c)) (columns-of '(master-stack (:left-max 2) m a b c))))
    (is (equal '(() m (a)) (columns-of '(master-stack (:left-max 2) m a))))))

(test auto-centres-the-master-from-the-third-stack-window
  ;; one window on the left however long the stack grows, so none crosses the
  ;; master
  (loop for (stack left right) in '((() () ()) ((a) () (a)) ((a b) () (a b))
                                    ((a b c) (a) (b c))
                                    ((a b c d e) (a) (b c d e)))
        do (is (equal (list left 'm right)
                      (columns-of `(master-stack (:left-max :auto) m ,@stack)))
               "~S" stack)))

(test a-value-that-is-not-a-cap-reads-as-0
  (dolist (value '(-1 3/2 :several nil 0))
    (is (equal '((10 20 60 60) (70 20 60 30) (70 50 60 30))
               (rule-placements 'master-stack '(m a b)
                                :params `(:left-max ,value)))
        "~S" value)
    (is (equal '(() m (a b)) (columns-of `(master-stack (:left-max ,value) m a b)))
        "~S" value)))

(test centred-widths-are-the-ratio-for-the-master-and-equal-sides
  ;; ratio 2/7 of 120: the master 240/7, each side column 300/7
  (is (equal '((370/7 20 240/7 60) (10 20 300/7 60) (610/7 20 300/7 60))
             (root-placements (columns '(a) 'm '(b) :params '(:ratio 2/7)))))
  ;; the master's ratio, not its weight; weights count only within a column
  (is (equal '((40 20 60 60) (10 20 30 15) (10 35 30 45) (100 20 30 60))
             (root-placements (columns '(a (b 3)) '(m 7) '(c))))))

(test with-a-cap-of-0-every-other-window-is-on-the-right
  (let ((expected '((10 20 60 60) (70 20 60 15) (70 35 60 45))))
    (is (equal expected (rule-placements 'master-stack '(m a (b 3))
                                         :params '(:left-max 0))))
    (is (equal expected (root-placements (columns '() 'm '(a (b 3))))))
    (is (equal '((10 20 40 60) (50 20 80 30) (50 50 80 30))
               (root-placements (columns '() 'm '(a b) :params '(:ratio 1/3)))))))

(test a-lone-master-fills-the-rect-whatever-the-cap
  (dolist (params '(() (:left-max 0) (:left-max 1) (:left-max :all)
                    (:left-max 1 :ratio 1/3)))
    (is (equal '((10 20 120 60)) (rule-placements 'master-stack '(m) :params params))
        "~S" params)))

(test centred-side-columns-are-exactly-equal-at-an-uneven-width
  ;; 101 wide at ratio 50/101: the master 50, each side column 51/2
  (is (equal '((51/2 0 50 60) (0 0 51/2 60) (151/2 0 51/2 60))
             (root-placements (columns '(a) 'm '(b) :params '(:ratio 50/101))
                              :rect (rect 0 0 101 60)))))

;;; overlay

(test overlay-one-child-gets-the-whole-rect-and-is-visible
  (is (equal '((10 20 120 60)) (rule-placements 'overlay '(a)))))

(test overlay-two-children-show-only-the-active-one
  (is (equal '((10 20 120 60 :hidden) (10 20 120 60))
             (rule-placements 'overlay '(a b) :active 1))))

(test overlay-several-children-all-get-the-whole-rect
  (is (equal '((10 20 120 60) (10 20 120 60 :hidden) (10 20 120 60 :hidden))
             (rule-placements 'overlay '(a (b 2) (c 5)) :active 0))))

;;; grid

(defun grid-forms (&rest row-lengths)
  "The placement forms of a grid whose rows hold ROW-LENGTHS equal cells each and
share *TILE* evenly."
  (flet ((even-split (axis rect count)
           (apply #'split-forms axis rect
                  (loop for i from 0 to count collect (/ i count)))))
    (loop for length in row-lengths
          for row in (even-split :vertical *tile* (length row-lengths))
          append (even-split :horizontal (apply #'rect row) length))))

(test a-grid-is-as-near-square-as-its-count-allows-and-stretches-a-short-last-row
  (loop for (count . row-lengths) in '((1 1) (2 2) (3 2 1) (4 2 2) (5 3 2) (6 3 3)
                                       (7 3 3 1) (8 3 3 2) (9 3 3 3) (10 4 4 2))
        do (is (equal (apply #'grid-forms row-lengths)
                      (rule-placements 'grid (alexandria:iota count)))
               "~D windows" count)))

(test a-grid-takes-its-columns-from-a-positive-integer-param-only
  (loop for (columns . row-lengths) in '((1 1 1 1 1 1) (2 2 2 1) (4 4 1) (9 5)
                                         (nil 3 2) (0 3 2) (3/2 3 2) (:all 3 2))
        do (is (equal (apply #'grid-forms row-lengths)
                      (rule-placements 'grid '(a b c d e)
                                       :params (list :columns columns)))
               ":columns ~S" columns)))

(test a-grid-ignores-weights-and-places-no-children
  (is (equal (grid-forms 2 1) (rule-placements 'grid '((a 5) b (c 3)))))
  (is (null (rule-placements 'grid '()))))

;;; traits

(test share-rules-traits-are-their-axis-and-transparent-with-the-default-move
  (loop for (rule before) in *share-axes*
        for traits = (rule-traits rule)
        do (is (eq (edge-axis before) (rule-traits-axis traits)) "~S" rule)
           (is-true (rule-traits-transparent-p traits) "~S" rule)
           (is (null (rule-traits-move-edge traits)) "~S" rule)))

(test master-stack-traits-have-no-axis-and-are-transparent
  (let ((traits (rule-traits 'master-stack)))
    (is (null (rule-traits-axis traits)))
    (is-true (rule-traits-transparent-p traits))))

(test overlay-traits-have-no-axis-are-opaque-and-have-no-handler
  (let ((traits (rule-traits 'overlay)))
    (is (null (rule-traits-axis traits)))
    (is-false (rule-traits-transparent-p traits))
    (is (null (rule-traits-move-edge traits)))))

;; run-h's traits: the run-h-rule suite below shows what each does
(test run-h-traits-are-horizontal-root-only-opaque-with-their-own-move
  (let ((traits (rule-traits 'run-h)))
    (is (eq :horizontal (rule-traits-axis traits)))
    (is-true (rule-traits-root-only-p traits))
    (is-false (rule-traits-transparent-p traits))
    (is (eq 'run-move-edge (rule-traits-move-edge traits)))))

;;; tabbed and the reserve trait

(defun tab-reserve-forms (rect &key (params '()) (style (test-style)))
  "(RESERVE CONTENT) as forms: what tab-reserve gives for RECT, PARAMS and
STYLE; nil when it declines."
  (multiple-value-bind (reserve content) (tab-reserve params rect style)
    (and reserve (list (rect-form reserve) (rect-form content)))))

(test rule-reserve-is-nil-for-an-untraited-rule-and-the-built-ins-without-one
  (is (null (rule-reserve (make-symbol "UNTRAITED"))))
  (is (null (rule-traits-reserve (rule-traits (make-symbol "UNTRAITED")))))
  (dolist (rule (rules-without-reserve))
    (is (null (rule-reserve rule)) "~S" rule)))

(test rule-reserve-reads-the-declared-reserve
  (with-rules ((rule :reserve 'my-reserve) (other))
    (is (eq 'my-reserve (rule-reserve rule)))
    (is (eq 'my-reserve (rule-traits-reserve (rule-traits rule))))
    (is (null (rule-reserve other))))
  (is (eq 'tab-reserve (rule-reserve 'tabbed))))

(test tabbed-places-as-overlay
  (let ((odd-rect (rect 1/3 2/3 100/7 50/9)))
    (loop for (children params active) in '(((a) () 0)
                                            ((a b) () 1)
                                            ((a (b 2) (c 5)) (:bar-height 9) 0)
                                            ((a b c) (:ratio 1/3) 2))
          do (dolist (rect (list *tile* odd-rect))
               (is (equal (rule-placements 'overlay children :params params
                                                             :active active
                                                             :rect rect)
                          (rule-placements 'tabbed children :params params
                                                            :active active
                                                            :rect rect))
                   "~S ~S ~S in ~S" children params active rect)))))

(test normalise-keeps-a-one-child-tabbed
  (is-tree '(outer () x (tabbed () a))
           (normalise (tree-of '(outer () x (tabbed () a))))))

(test tab-reserve-is-the-top-of-the-rect-as-high-as-the-bar-height-param
  ;; *tile* is (10 20 120 60)
  (is (equal '((10 20 120 15) (10 35 120 45))
             (tab-reserve-forms *tile* :params '(:bar-height 15)))))

(test tab-reserve-takes-the-height-of-its-params-not-of-the-style
  (is (equal '((10 20 120 15) (10 35 120 45))
             (tab-reserve-forms *tile* :params '(:bar-height 15)
                                       :style (test-style :bar-height 8))))
  ;; a height of 0: no reserve at all
  (is (null (tab-reserve-forms *tile* :params '(:bar-height 0)
                                      :style (test-style :bar-height 20)))))

(test tab-reserve-of-a-rect-lower-than-the-bar-is-all-reserve
  ;; the content has no height, at the rect's bottom edge
  (is (equal '((10 20 120 5) (10 25 120 0))
             (tab-reserve-forms (rect 10 20 120 5) :params '(:bar-height 20))))
  ;; as high as the bar: the same
  (is (equal '((10 20 120 20) (10 40 120 0))
             (tab-reserve-forms (rect 10 20 120 20)
                                :params '(:bar-height 20)))))

(test normalise-collapses-a-one-child-share-rule
  (loop for (rule) in *share-axes*
        do (is-tree '(outer () x a) (normalise (tree-of `(outer () x (,rule () a)))))))

(test normalise-collapses-a-one-child-master-stack
  (is-tree '(outer () x a)
           (normalise (tree-of '(outer () x (master-stack (:ratio 1/3) a))))))

(test normalise-keeps-a-one-child-overlay
  (is-tree '(outer () x (overlay () a))
           (normalise (tree-of '(outer () x (overlay () a))))))

;;; accordion

(defun accordion-params-of (style)
  "The accordion's layout params under STYLE."
  (accordion-params style))

(defun probe-layout-params (style)
  "The layout params of the test rule PROBE: the style's bar height and gap, so
a test can tell what the evaluator resolved."
  (list :probe-bar (style-bar-height style) :probe-gap (style-inner-gap style)))

(defun accordion-placements (child-forms &key (active 0) (rect *tile*)
                                          (style (barred-style)) (params '()))
  "The placements the accordion gives CHILD-FORMS in RECT with STYLE, as data.
PARAMS, when given, win over the style's by key."
  (rule-placements 'accordion child-forms
                   :params (append params (accordion-params style))
                   :rect rect :active active))

(test accordion-derives-its-layout-params-from-the-style
  ;; bars 20 high; the open child keeps a row inside its inner border, and the
  ;; gap and rings, given up by the accordion as a whole, do not count
  (is (equal '(:strip-height 20 :open-min 1)
             (accordion-params-of (barred-style))))
  (is (equal '(:strip-height 20 :open-min 7)
             (accordion-params-of (barred-style :inner-border '(:width 3)))))
  (is (equal '(:strip-height 0 :open-min 1)
             (accordion-params-of (test-style)))))

(test params-over-lets-the-first-params-win-key-by-key
  (is (equal '(:a 1 :c 3 :b 2) (params-over '(:a 1 :c 3) '(:a 9 :b 2))))
  (is (equal '(:c 3) (params-over '(:c 3) '())))
  (is (equal '(:c 3 :a 9 :b 2) (params-over '(:c 3) '(:a 9 :b 2))))
  ;; a param whose value is a keyword is still a value, not a key
  (is (equal '(:fold :hide :a 9) (params-over '(:fold :hide) '(:a 9))))
  ;; and a value that spells a default's key neither matches it nor is matched
  (is (equal '(:fold :hide :strip 2)
             (params-over '(:fold :hide) '(:fold t :strip 2)))))

(test a-rule-traits-style-params-names-the-declared-function
  (with-rules ((rule :style-params 'my-params) (other))
    (is (eq 'my-params (rule-style-params rule)))
    (is (eq 'my-params (rule-traits-style-params (rule-traits rule))))
    (is (null (rule-style-params other))))
  (is (eq 'accordion-params (rule-style-params 'accordion)))
  (is (eq :vertical (rule-axis 'accordion)))
  (is (eq 'accordion-move-edge (rule-traits-move-edge (rule-traits 'accordion)))))

(test accordion-strips-one-child-and-titles-the-open-one
  ;; *tile* is 120 by 60: three children cap the strip at 15, a share of
  ;; four, so the open child keeps 30
  (is (equal '((10 20 120 15) (10 35 120 30) (10 65 120 15))
             (accordion-placements '(a b c) :active 1))))

(test accordion-keeps-tree-order-whatever-the-active-child
  ;; the folded siblings hang from the tile's near edge: nothing drifts when
  ;; the open child moves
  (is (equal '((10 20 120 30) (10 50 120 15) (10 65 120 15))
             (accordion-placements '(a b c) :active 0)))
  (is (equal '((10 20 120 15) (10 35 120 15) (10 50 120 30))
             (accordion-placements '(a b c) :active 2))))

(test an-accordion-folds-with-a-strip-and-titles-the-open-child
  (let* ((children (container-children (tree-of '(host () a b c))))
         (placed (funcall 'accordion children
                          (accordion-params (barred-style))
                          *tile* (second children))))
    (is (equal '(:strip :title :strip)
               (mapcar (lambda (p)
                         (bar-request-kind (placement-request p)))
                       placed)))
    (is (= 15 (bar-request-height (placement-request (second placed)))))
    (is (every (lambda (p) (null (bar-request-height (placement-request p))))
               (list (first placed) (third placed))))))

(test accordion-caps-the-strip-to-the-childs-share
  ;; a 40 pixel strip request would leave the open child too little: the cap
  ;; over one more than the count, and then over the open child's room, wins
  (is (equal '((10 20 120 15) (10 35 120 30) (10 65 120 15))
             (accordion-placements '(a b c) :active 1
                                             :params '(:strip-height 40))))
  ;; two children of a 50 high tile: the bars' 20 falls to 16, so the open
  ;; child keeps its title and room to spare
  (is (equal '((10 20 120 34) (10 54 120 16))
             (accordion-placements '(a b) :active 0
                                           :rect (rect 10 20 120 50)))))

(test accordion-with-a-zero-strip-height-shares-the-rect-and-asks-for-no-bars
  (let ((children (container-children (tree-of '(host () a b c)))))
    (is (equal (mapcar #'placement-form
                       (funcall 'share-v children '() *tile* (first children)))
               (mapcar #'placement-form
                       (funcall 'accordion children
                                (append '(:strip-height 0)
                                        (accordion-params (barred-style)))
                                *tile* (first children)))))
    (is (every (lambda (p) (null (placement-request p)))
               (funcall 'accordion children
                        (append '(:strip-height 0)
                                (accordion-params (barred-style)))
                        *tile* (first children))))))

(test accordion-gives-the-open-child-the-whole-tile-when-no-strip-paints
  ;; ten children of a 10 high tile: the share cap is 0, so the open child takes everything and asks for nothing
  (let* ((forms (loop for n from 1 to 10 collect (intern (format nil "W~D" n))))
         (children (container-children (tree-of (list* 'host nil forms))))
         (placed (funcall 'accordion children
                          (accordion-params (barred-style))
                          (rect 0 0 100 10) (third children))))
    (is (= 10 (length placed)))
    (is (equal '((0 0 100 10)) (mapcar #'placement-form (list (third placed)))))
    (is (every (lambda (p) (not (placement-visible-p p)))
               (append (subseq placed 0 2) (subseq placed 3))))
    (is (every (lambda (p) (null (placement-request p))) placed))))

(test accordion-one-child-takes-the-tile-and-a-title-when-it-fits
  ;; 60 high with a 20 strip: the title leaves 40
  (let* ((children (container-children (tree-of '(host () a))))
         (placed (funcall 'accordion children
                          (accordion-params (barred-style))
                          *tile* (first children))))
    (is (equal '((10 20 120 60)) (mapcar #'placement-form placed)))
    (is (eq :title (bar-request-kind (placement-request (first placed)))))
    (is (= 20 (bar-request-height (placement-request (first placed))))))
  ;; 20 high: the title would leave nothing
  (let* ((children (container-children (tree-of '(host () a))))
         (placed (funcall 'accordion children
                          (accordion-params (barred-style))
                          (rect 10 20 120 20) (first children))))
    (is (equal '((10 20 120 20)) (mapcar #'placement-form placed)))
    (is (null (placement-request (first placed))))))

(test accordion-move-edge-holds-a-fold-boundary-and-passes-an-outer-edge
  (let* ((container (tree-of '(host () a b c)))
         (children (container-children container)))
    ;; a fold boundary has no weight to trade
    (is (eq container (accordion-move-edge container (second children) :top 1/10)))
    (is (eq container (accordion-move-edge container (second children) :bottom 1/10)))
    ;; an outer edge belongs to the enclosing layout
    (is (null (accordion-move-edge container (first children) :top 1/10)))
    (is (null (accordion-move-edge container (third children) :bottom 1/10)))
    (is (null (accordion-move-edge container (first children) :left 1/10)))
    (is (null (accordion-move-edge container (second children) :right 1/10)))))

(test an-accordion-snaps-its-common-edges-before-allocating
  ;; the positive strip allocates in one tile snapped at its outer edges, so
  ;; the tiles partition that tile with no gap and no overlap
  (let* ((rect (rect 1/3 2/3 100/7 200/3))
         (tile (orrery.model::round-rect rect))
         (children (container-children (tree-of '(host () a b c))))
         (tiles (mapcar #'placement-rect
                        (funcall 'accordion children
                                 (accordion-params (barred-style))
                                 rect (second children)))))
    (is (= (rect-y tile) (rect-y (first tiles))))
    (is (= (+ (rect-y tile) (rect-height tile))
           (+ (rect-y (third tiles)) (rect-height (third tiles)))))
    (loop for (one two) on tiles
          while two
          do (is (= (+ (rect-y one) (rect-height one)) (rect-y two))
                 "~S and ~S do not meet" (rect-form one) (rect-form two)))
    (is (= (rect-height tile) (reduce #'+ tiles :key #'rect-height)))))

(test an-accordion-with-no-children-places-nothing
  (is (null (accordion nil (list :strip-height 9) (rect 0 0 200 101) nil))))

(test an-accordion-keeps-its-band-height-at-a-fractional-origin
  ;; The parent gives the accordion y 50.5 through 101. Its snapped tile
  ;; starts at 51, and the 3px ring takes the stack in to 54 through 98. Three
  ;; 9px bars leave 17 client rows with any child open.
  (dolist (scenario '((a ((3 54 194 9) (3 80 194 9) (3 89 194 9)) (3 63 194 17))
                      (b ((3 54 194 9) (3 63 194 9) (3 89 194 9)) (3 72 194 17))
                      (c ((3 54 194 9) (3 63 194 9) (3 72 194 9)) (3 81 194 17))))
    (destructuring-bind (focus rows client) scenario
      (let* ((plan (evaluated-plan '(share-v () (other 1) ((accordion () a b c) 1))
                                   :area (rect 0 0 200 101)
                                   :style (barred-style :inner-gap 0 :bar-height 9)
                                   :history (list focus)))
             (bars (plan-bars plan)))
        (is (equal '(a b c) (mapcar #'bar-subject bars)))
        (is (equal rows
                   (mapcar (lambda (bar) (rect-form (bar-reserve bar))) bars))
            "bar extents with ~S open" focus)
        (is (equal client (placement-form (plan-placement plan focus)))
            "client extent with ~S open" focus)))))

(test an-accordion-fits-the-worked-check-of-the-strip-height
  ;; 100 pixels, ten children, a 10px inner border: the smaller of
  ;; floor(100/11) = 9 and floor((100 - 21)/10) = 7, which leaves the open
  ;; child 37
  (let* ((forms (loop for n from 1 to 10 collect (intern (format nil "W~D" n))))
         (children (container-children (tree-of (list* 'host nil forms))))
         (params (accordion-params (test-style :bar-height 20
                                               :inner-border '(:width 10))))
         (placed (funcall 'accordion children params (rect 0 0 100 100)
                          (first children))))
    (is (equal '(:strip-height 20 :open-min 21) params))
    (is (equal '((0 0 100 37)) (mapcar #'placement-form (list (first placed)))))
    (is (= 7 (bar-request-height (placement-request (first placed)))))))

(test both-legacy-fold-values-read-as-bar-only-folding
  ;; a stored :fold param, :hide or the window-in-the-band it used to mean,
  ;; changes nothing now: a folded strip carries a bar and no client
  (let* ((children (container-children (tree-of '(host () a b c))))
         (params (accordion-params (barred-style)))
         (expected (mapcar #'placement-form
                           (funcall 'accordion children params *tile*
                                    (second children)))))
    (dolist (fold '((:fold :hide) (:fold :window) (:fold nil)))
      (is (equal expected
                 (mapcar #'placement-form
                         (funcall 'accordion children
                                  (append fold params) *tile*
                                  (second children))))
          "~S" fold))))

(test focus-next-reaches-a-folded-child-in-tree-order
  ;; folding hides a child's client but keeps it in the tree, so the tree-order
  ;; focus commands walk it after and before its siblings
  (is (eq 'b (focus-after #'focus-next '(accordion () a b c) 'a)))
  (is (eq 'c (focus-after #'focus-previous '(accordion () a b c) 'a))))

(test a-rule-outside-the-builtins-gets-the-style-resolved-params
  ;; the layout-param trait is a general extension point, not accordion's own,
  ;; and a stored param wins over the style default without being written back
  (let ((seen '()))
    (with-rules ((probe :style-params 'probe-layout-params))
      (with-rule-functions
          ((probe (lambda (children params rect active)
                    (declare (ignore rect active))
                    (push params seen)
                    (mapcar (lambda (child)
                              (declare (ignore child))
                              (placement (rect 0 0 10 10)))
                            children))))
        (let ((plan (evaluated-plan (list* probe nil '(a))
                                    :style (barred-style))))
          (is (equal '(:probe-bar 20 :probe-gap 10) (first seen)))
          (is (null (stored-rule-params (plan-tree plan)))))
        (setf seen nil)
        (let ((plan (evaluated-plan (list probe '(:probe-bar 7) 'a)
                                    :style (barred-style))))
          (is (equal '(:probe-bar 7 :probe-gap 10) (first seen)))
          ;; stored params stay as supplied: the style default is not written
          (is (equal '(:probe-bar 7)
                     (stored-rule-params (plan-tree plan)))))))))

(test normalise-keeps-a-one-child-accordion
  ;; the container is kept, so the rule and its identity survive a second child
  (is-tree '(outer () x (accordion () a))
           (normalise (tree-of '(outer () x (accordion () a))))))

(test accordion-is-external-in-both-packages
  ;; external in both packages, so restore's find-symbol reaches it and a config
  ;; rule can name it. The rule order the WM ships is config, not behaviour
  ;; (STD-001); cycle-rule's reach is tested in t/commands.lisp.
  (dolist (package '(:orrery.model :orrery))
    (multiple-value-bind (symbol status) (find-symbol "ACCORDION" package)
      (is (eq :external status) "~S is not external in ~S" 'accordion package)
      (is (eq 'orrery.model:accordion symbol) "~S names ~S" package symbol))))

;;;; Edge moves

(def-suite* edge-moves :in :unit)

;;; clamp-transfer

(test clamp-transfer-passes-a-delta-the-floor-allows
  (with-minimum-share
    (is (eql 1/10 (clamp-transfer 1/2 1/2 1/10)))
    (is (eql -1/10 (clamp-transfer 1/2 1/2 -1/10)))))

(test clamp-transfer-of-zero-is-zero
  (with-minimum-share
    (is (eql 0 (clamp-transfer 1/2 1/2 0)))))

(test clamp-transfer-growing-stops-at-the-givers-floor
  ;; giver 1/4 may lose what it holds above the floor
  (with-minimum-share
    (is (eql (- 1/4 *minimum-share*) (clamp-transfer 3/4 1/4 1/2)))))

(test clamp-transfer-shrinking-stops-at-the-growers-floor
  ;; grower 3/10 may lose what it holds above the floor
  (with-minimum-share
    (is (eql (- *minimum-share* 3/10) (clamp-transfer 3/10 7/10 -1/2)))))

(test clamp-transfer-never-shrinks-a-giver-at-or-below-the-floor
  ;; the giver is at the floor, then below it
  (with-minimum-share
    (is (eql 0 (clamp-transfer (- 1 *minimum-share*) *minimum-share* 1/10)))
    (is (eql 0 (clamp-transfer (- 1 (/ *minimum-share* 2))
                               (/ *minimum-share* 2) 1/10)))))

(test clamp-transfer-never-shrinks-a-grower-at-or-below-the-floor
  ;; the grower is at the floor, then below it
  (with-minimum-share
    (is (eql 0 (clamp-transfer *minimum-share* (- 1 *minimum-share*) -1/10)))
    (is (eql 0 (clamp-transfer (/ *minimum-share* 2)
                               (- 1 (/ *minimum-share* 2)) -1/10)))))

(test clamp-transfer-lets-a-side-at-or-below-the-floor-grow
  (with-minimum-share
    (is (eql 1/10 (clamp-transfer *minimum-share* (- 1 *minimum-share*) 1/10)))
    (is (eql 1/10 (clamp-transfer (/ *minimum-share* 2)
                                  (- 1 (/ *minimum-share* 2)) 1/10)))
    (is (eql -1/10 (clamp-transfer (- 1 *minimum-share*) *minimum-share* -1/10)))
    (is (eql -1/10 (clamp-transfer (- 1 (/ *minimum-share* 2))
                                   (/ *minimum-share* 2) -1/10)))))

(test clamp-transfer-follows-minimum-share
  ;; giver 1/5: the floor bound above leaves 1/5 - floor, and the floor bound
  ;; here, half of it, leaves more
  (with-minimum-share
    (is (eql (- 1/5 *minimum-share*) (clamp-transfer 4/5 1/5 1/2)))
    (is (eql (- *minimum-share* 1/5) (clamp-transfer 1/5 4/5 -1/2)))
    (let ((*minimum-share* (/ *minimum-share* 2)))
      (is (eql (- 1/5 *minimum-share*) (clamp-transfer 4/5 1/5 1/2)))
      (is (eql (- *minimum-share* 1/5) (clamp-transfer 1/5 4/5 -1/2))))))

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

;;; default handler: share-h and share-v, along their axes

(test share-rules-after-edge-grows-the-window-into-the-next-sibling
  ;; shares 1/3: 1/10 of the extent is 3/10
  (loop for (rule nil after) in *share-axes*
        do (is (equal `(,rule () a (b 13/10) (c 7/10))
                      (move-edge-form `(,rule () a b c) 'b after 1/10)))))

(test share-rules-before-edge-grows-the-window-into-the-previous-sibling
  (loop for (rule before) in *share-axes*
        do (is (equal `(,rule () (a 7/10) (b 13/10) c)
                      (move-edge-form `(,rule () a b c) 'b before 1/10)))))

(test share-rules-negative-delta-on-the-after-edge-shrinks-the-window
  (loop for (rule nil after) in *share-axes*
        do (is (equal `(,rule () a (b 7/10) (c 13/10))
                      (move-edge-form `(,rule () a b c) 'b after -1/10)))))

(test share-rules-negative-delta-on-the-before-edge-shrinks-the-window
  (loop for (rule before) in *share-axes*
        do (is (equal `(,rule () (a 13/10) (b 7/10) c)
                      (move-edge-form `(,rule () a b c) 'b before -1/10)))))

(test share-rules-edges-across-the-axis-do-nothing
  (loop for (rule nil nil . across) in *share-axes*
        do (dolist (edge across)
             (is-edge-move-noop `(,rule () a b c) 'b edge 1/10)
             (is-edge-move-noop `(,rule () a b c) 'b edge -1/10))))

(test share-rules-edges-at-the-ends-of-the-container-do-nothing
  (loop for (rule before after) in *share-axes*
        do (dolist (delta '(1/10 -1/10))
             (is-edge-move-noop `(,rule () a b c) 'a before delta)
             (is-edge-move-noop `(,rule () a b c) 'c after delta))))

(test share-rules-end-windows-move-their-inner-edges
  (loop for (rule before after) in *share-axes*
        do (is (equal `(,rule () (a 13/10) (b 7/10) c)
                      (move-edge-form `(,rule () a b c) 'a after 1/10)))
           (is (equal `(,rule () a (b 7/10) (c 13/10))
                      (move-edge-form `(,rule () a b c) 'c before 1/10)))))

;;; default handler: no axis, generally

(test a-rule-with-no-axis-does-nothing-for-every-edge
  (let ((rule (make-symbol "NO-AXIS")))
    (dolist (edge *sides*)
      (is-edge-move-noop (list rule () 'a 'b 'c) 'b edge 1/10))))

(test edge-move-of-an-unknown-window-changes-nothing
  (is-edge-move-noop '(share-h () a b c) 'absent :right 1/10))

(test edge-move-of-nil-is-a-type-error
  (let ((window nil))
    (signals type-error
      (tree-move-edge (tree-of '(share-h () a b c)) window :right 1/10))))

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
  (with-minimum-share
    (let* ((tree0 (tree-of '(share-h () a b c)))
           (tree1 (tree-move-edge tree0 'b :right 1/10))
           (tree2 (tree-move-edge tree1 'b :right 1/10)))
      (is (eql 1/10 (- (child-share tree1 'b) (child-share tree0 'b))))
      (is (eql 1/10 (- (child-share tree2 'b) (child-share tree1 'b)))))))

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

(defun divider-form (ratio)
  "A master-stack tree literal of a master m and one stack window a whose
divider ratio is RATIO."
  (list 'master-stack (list :ratio ratio) 'm 'a))

(test master-stack-divider-clamps-the-giver-at-the-floor
  ;; the stack may lose only what it holds above the floor: the master takes
  ;; the rest
  (with-minimum-share
    (is (equal `(master-stack (:ratio ,(- 1 *minimum-share*)) m a)
               (move-edge-form '(master-stack (:ratio 3/5) m a) 'm :right 1/2)))
    ;; the master may lose only what it holds above the floor: it keeps the floor
    (is (equal `(master-stack (:ratio ,*minimum-share*) m a)
               (move-edge-form '(master-stack (:ratio 2/5) m a) 'a :left 1/2)))))

(test master-stack-divider-clamps-the-shrinking-grower-at-the-floor
  ;; the master may lose only down to the floor
  (with-minimum-share
    (is (equal `(master-stack (:ratio ,*minimum-share*) m a)
               (move-edge-form '(master-stack (:ratio 3/5) m a) 'm :right -1)))))

(test master-stack-divider-clamps-the-stack-shrinking-at-the-floor
  ;; the stack may lose only down to the floor, leaving the master the rest
  (with-minimum-share
    (is (equal `(master-stack (:ratio ,(- 1 *minimum-share*)) m a)
               (move-edge-form '(master-stack (:ratio 3/5) m a) 'a :left -1)))))

(test master-stack-ratio-below-the-floor-cannot-shrink-the-master
  (with-minimum-share
    (let ((form (divider-form (/ *minimum-share* 10))))
      (is-edge-move-noop form 'm :right -1/10)
      (is-edge-move-noop form 'a :left 1/10))))

(test master-stack-ratio-below-the-floor-can-grow-the-master
  (with-minimum-share
    (let* ((ratio (/ *minimum-share* 10))
           (form (divider-form ratio)))
      (is (equal `(master-stack (:ratio ,(+ ratio 1/10)) m a)
                 (move-edge-form form 'm :right 1/10)))
      (is (equal `(master-stack (:ratio ,(+ ratio 1/10)) m a)
                 (move-edge-form form 'a :left -1/10))))))

(test master-stack-ratio-below-the-floor-grows-the-master-to-the-stacks-floor
  ;; the stack may lose only down to the floor, leaving the master the rest
  (with-minimum-share
    (is (equal `(master-stack (:ratio ,(- 1 *minimum-share*)) m a)
               (move-edge-form (divider-form (/ *minimum-share* 10))
                               'm :right 1)))))

(test master-stack-ratio-above-the-floor-complement-cannot-grow-the-master
  (with-minimum-share
    (let ((form (divider-form (- 1 (/ *minimum-share* 10)))))
      (is-edge-move-noop form 'm :right 1/10)
      (is-edge-move-noop form 'a :left -1/10))))

(test master-stack-ratio-above-the-floor-complement-can-shrink-the-master
  (with-minimum-share
    (let* ((ratio (- 1 (/ *minimum-share* 10)))
           (form (divider-form ratio)))
      (is (equal `(master-stack (:ratio ,(- ratio 1/10)) m a)
                 (move-edge-form form 'm :right -1/10)))
      (is (equal `(master-stack (:ratio ,(- ratio 1/10)) m a)
                 (move-edge-form form 'a :left 1/10))))))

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
  (is-edge-move-noop '(master-stack () m a b) 'a :top 1/10)
  (is-edge-move-noop '(master-stack () m a b) 'a :top -1/10))

(test master-stack-last-stack-window-bottom-edge-does-nothing
  (is-edge-move-noop '(master-stack () m a b) 'b :bottom 1/10)
  (is-edge-move-noop '(master-stack () m a b) 'b :bottom -1/10))

(test master-stack-stack-vertical-edges-leave-the-ratio-and-master-alone
  (is (equal '(master-stack (:ratio 1/3) (m 3) a (b 13/10) (c 7/10))
             (move-edge-form '(master-stack (:ratio 1/3) (m 3) a b c) 'b :bottom 1/10))))

(test master-stack-master-has-no-left-top-or-bottom-edge-move
  (dolist (edge '(:left :top :bottom))
    (is-edge-move-noop '(master-stack () m a b) 'm edge 1/10)
    (is-edge-move-noop '(master-stack () m a b) 'm edge -1/10)))

(test master-stack-stack-windows-have-no-right-edge-move
  (dolist (window '(a b))
    (is-edge-move-noop '(master-stack () m a b) window :right 1/10)
    (is-edge-move-noop '(master-stack () m a b) window :right -1/10)))

(test master-stack-one-child-every-edge-does-nothing
  (dolist (edge *sides*)
    (dolist (delta '(1/10 -1/10))
      (is-edge-move-noop '(master-stack () m) 'm edge delta)
      (is-edge-move-noop '(master-stack (:ratio 3/5) m) 'm edge delta))))

(test master-stack-one-child-adds-no-ratio-key
  (is (equal '(master-stack () m)
             (move-edge-form '(master-stack () m) 'm :right 1/10))))

;;; master-stack-move-edge: the columns

(test a-divider-that-does-not-move-stores-nothing
  (let ((tree (tree-of '(master-stack () m a))))
    (is (eq tree (tree-move-edge tree 'm :right 0)))))

(defun ratio-after (form window edge delta)
  "The master's :ratio of the tree FORM after moving WINDOW's EDGE by DELTA, under
WITH-MASTER-LEFT."
  (with-master-left
    (getf (rule-params (tree-move-edge (tree-of form) window edge delta))
          :ratio)))

(defun is-ratio-after (expected form window edge delta)
  "Check that moving WINDOW's EDGE by DELTA in FORM leaves the ratio EXPECTED."
  (is (= expected (ratio-after form window edge delta)) "~S ~S by ~S in ~S"
      window edge delta form))

(defun centred-form (ratio)
  "A centred master-stack literal of one window per column at RATIO."
  (columns '(a) 'm '(b) :params `(:ratio ,ratio)))

(test a-centred-masters-edge-moves-both-dividers
  ;; the master's width changes by twice delta; the side columns stay equal
  (with-minimum-share
    (let ((form (columns '(a) 'm '(b))))
      (is-ratio-after 3/5 form 'm :right 1/20)
      (is-ratio-after 3/5 form 'm :left 1/20)
      (is-ratio-after 2/5 form 'm :right -1/20)
      (is-ratio-after 2/5 form 'm :left -1/20)
      (dolist (edge '(:right :left))
        (let ((widths (mapcar #'third (root-placements
                                       (move-edge-form form 'm edge 1/20)))))
          ;; ratio 3/5 of 120: master 72, side columns 24
          (is (equal '(72 24 24) widths) "~S" edge))))))

(test a-centred-column-windows-inner-edge-moves-both-dividers
  (with-minimum-share
    (let ((form (columns '(a) 'm '(b))))
      (is-ratio-after 2/5 form 'a :right 1/20)
      (is-ratio-after 3/5 form 'a :right -1/20)
      (is-ratio-after 2/5 form 'b :left 1/20)
      (is-ratio-after 3/5 form 'b :left -1/20)
      (is (equal '(48 36 36)
                 (mapcar #'third (root-placements (move-edge-form form 'b :left 1/20))))))))

(test a-centred-move-keeps-the-cap-and-the-columns
  (with-minimum-share
    (let ((moved (move-edge-form (columns '(a b) 'm '(c)) 'm :right 1/20)))
      (is (equal '((a b) m (c)) (columns-of moved))))))

(test a-master-on-the-right-moves-the-divider-by-its-left-edge
  (with-minimum-share
    (let ((form (columns '(a b) 'm '())))
      (is-ratio-after 11/20 form 'm :left 1/20)
      (is-ratio-after 9/20 form 'a :right 1/20)
      (is-ratio-after 9/20 form 'b :right 1/20)
      (is (null (handler-result 'master-stack-move-edge form 'm :right 1/20))))))

(test a-master-with-an-empty-column-has-no-edge-towards-it
  (with-minimum-share
    ;; side layout, master left: no left column, so no :left edge to move
    (is (null (handler-result 'master-stack-move-edge '(master-stack () m a) 'm :left 1/20)))
    (is (null (handler-result 'master-stack-move-edge
                              (columns '(a) 'm '(b)) 'm :top 1/20)))))

(test a-centred-edge-move-stops-at-the-floor-of-the-master-or-a-side-column
  (with-minimum-share
    (let ((form (columns '(a) 'm '(b)))
          (m *minimum-share*))
      ;; the master grows until each side column is down to the floor
      (is-ratio-after (- 1 (* 2 m)) form 'm :right 1)
      (is-ratio-after (- 1 (* 2 m)) form 'a :right -1)
      ;; it shrinks until it is itself at the floor
      (is-ratio-after m form 'm :right -1)
      (is-ratio-after m form 'b :left 1))))

(test a-centred-edge-move-cannot-shrink-a-side-column-at-the-floor
  (with-minimum-share
    (let ((form (centred-form (- 1 (* 2 *minimum-share*)))))
      (is-edge-move-noop form 'm :right 1/20)
      (is-edge-move-noop form 'a :right -1/20)
      (is-edge-move-noop form 'b :left -1/20)
      (is (eq :same (handler-result 'master-stack-move-edge form 'm :right 1/20))))))

(test a-centred-edge-move-cannot-shrink-a-side-column-under-the-floor
  (with-minimum-share
    (let ((form (centred-form (- 1 *minimum-share*))))
      (is-edge-move-noop form 'm :right 1/20)
      (is-edge-move-noop form 'a :right -1/20))))

(test a-centred-edge-move-cannot-shrink-the-master-at-or-under-the-floor
  (with-minimum-share
    (dolist (ratio (list *minimum-share* (/ *minimum-share* 2)))
      (is-edge-move-noop (centred-form ratio) 'm :right -1/20)
      (is-edge-move-noop (centred-form ratio) 'a :right 1/20))))

(test a-centred-side-column-at-or-under-the-floor-may-grow
  (with-minimum-share
    (let ((m *minimum-share*))
      ;; at the floor: each side column grows by delta as the master shrinks by 2 delta
      (is-ratio-after (- (- 1 (* 2 m)) 1/10) (centred-form (- 1 (* 2 m))) 'm :right -1/20)
      ;; under it
      (is-ratio-after (- (- 1 m) 1/10) (centred-form (- 1 m)) 'm :right -1/20)
      (is-ratio-after (- (- 1 m) 1/10) (centred-form (- 1 m)) 'a :right 1/20)
      ;; the master under the floor grows too
      (is-ratio-after (+ (/ m 2) 1/10) (centred-form (/ m 2)) 'm :right 1/20))))

(test a-column-windows-outer-edge-is-not-its-edge
  (let ((form (columns '(a b) 'm '(c d))))
    (dolist (delta '(1/20 -1/20))
      (is (null (handler-result 'master-stack-move-edge form 'a :left delta)))
      (is (null (handler-result 'master-stack-move-edge form 'b :left delta)))
      (is (null (handler-result 'master-stack-move-edge form 'c :right delta)))
      (is (null (handler-result 'master-stack-move-edge form 'd :right delta))))))

(test a-weight-trade-stays-in-its-column
  ;; the bottom of the left column and the top of the right one have no neighbour
  ;; to trade with, though the next child in the list is in the other column
  (let ((form (columns '(a b) 'm '(c d))))
    (dolist (delta '(1/20 -1/20))
      (is (null (handler-result 'master-stack-move-edge form 'b :bottom delta)))
      (is (null (handler-result 'master-stack-move-edge form 'c :top delta)))
      (is (null (handler-result 'master-stack-move-edge form 'a :top delta)))
      (is (null (handler-result 'master-stack-move-edge form 'd :bottom delta))))))

(test a-weight-trade-changes-only-its-column
  ;; a column of two windows of weight 1: 1/10 of its height is 1/5
  (let ((form (columns '(a b) 'm '(c d))))
    (is (equal '(master-stack (:left-max 2) m (a 6/5) (b 4/5) c d)
               (move-edge-form form 'a :bottom 1/10)))
    (is (equal '(master-stack (:left-max 2) m a b (c 4/5) (d 6/5))
               (move-edge-form form 'd :top 1/10)))))

(test a-weight-trade-floor-is-a-share-of-the-column
  ;; a is 1/4 of its column, so it can give 1/20 whatever its share of the stack
  (with-minimum-share
    (let ((form (columns '(a (b 3)) 'm '((c 20)))))
      (is (equal '(master-stack (:left-max 2) m (a 4/5) (b 16/5) (c 20))
                 (move-edge-form form 'b :top 1/20))))))

;;; overlay

(test overlay-edge-moves-leave-the-tree-unchanged
  (dolist (edge *sides*)
    (is-edge-move-noop '(overlay () a b) 'a edge 1/10)
    (is-edge-move-noop '(overlay () a b) 'b edge -1/10)))

;;;; Rule axis, handler lookup, and the direction handlers' "not my edge"
;;;; answers. See design § Rules and direction.

(def-suite* rule-lookups :in :unit)

(test rule-axis-reads-the-axis-trait
  (is (eq :horizontal (rule-axis 'share-h)))
  (is (eq :vertical (rule-axis 'share-v)))
  (is (null (rule-axis 'master-stack)))
  (is (null (rule-axis 'overlay)))
  (is (null (rule-axis (make-symbol "UNTRAITED")))))

(test rule-handler-answers-an-override-for-its-question-only
  (with-rules ((rule :step 'my-step))
    (is (eq 'my-step (rule-handler rule :step)))
    (is (eq 'default-move-edge (rule-handler rule :move-edge)))
    (is (eq 'default-beside (rule-handler rule :beside)))
    (is (eq 'default-entry (rule-handler rule :entry)))))

(test rule-handler-of-an-unknown-question-signals
  (let ((question :bogus))
    ;; a known question answers, so the error is the lookup's own
    (is (eq 'default-move-edge (rule-handler 'share-h :move-edge)))
    (signals error (rule-handler 'share-h question))))

(test axis-step-along-an-axis-is-previous-or-next
  (loop for (axis side step) in '((:horizontal :left :previous)
                                  (:horizontal :right :next)
                                  (:horizontal :top nil)
                                  (:horizontal :bottom nil)
                                  (:vertical :top :previous)
                                  (:vertical :bottom :next)
                                  (:vertical :left nil)
                                  (:vertical :right nil))
        do (is (eq step (axis-step axis side)) "~S ~S" axis side)))

(test axis-step-without-an-axis-is-nil
  (dolist (side *sides*)
    (is (null (axis-step nil side)) "~S" side)))

;;; share-h and share-v place by their axis trait (DEC-021)

(test share-h-follows-a-changed-axis-trait-and-gets-it-back
  (with-rule-traits (('share-h :axis :vertical :transparent-p t))
    (is (equal (split-forms :vertical *tile* 0 1/2 1)
               (rule-placements 'share-h '(a b)))))
  (is (eq :horizontal (rule-axis 'share-h)))
  (is (equal (split-forms :horizontal *tile* 0 1/2 1)
             (rule-placements 'share-h '(a b)))))

(test share-v-follows-a-changed-axis-trait
  (with-rule-traits (('share-v :axis :horizontal :transparent-p t))
    (is (equal (split-forms :horizontal *tile* 0 1/2 1)
               (rule-placements 'share-v '(a b)))))
  (is (eq :vertical (rule-axis 'share-v))))

(test a-share-rule-with-no-axis-signals-and-so-does-evaluating-it
  (with-rule-traits (('share-h :transparent-p t))
    (signals error (rule-placements 'share-h '(a b)))
    (signals error (evaluate (tree-of '(share-h () a b)) *tile* '() (make-style)))))

;;; The handlers, called directly. HANDLER-RESULT reads their answer as NIL
;;; ("not my edge"), :SAME (the container itself: the edge cannot move) or the
;;; literal of the container answered.

(def-suite* direction-handlers :in :unit)

(defun handler-result (handler form window edge delta)
  "What HANDLER answers for the container FORM, WINDOW's EDGE and DELTA: NIL,
:SAME when it answers the container itself, else the literal of its answer.
Under WITH-MASTER-LEFT."
  (with-master-left
    (multiple-value-bind (answer container)
        (handler-answer handler form window edge delta)
      (cond ((null answer) nil)
            ((eq answer container) :same)
            (t (tree-form answer))))))

(test default-move-edge-answers-nil-across-the-axis
  (loop for (rule nil nil . across) in *share-axes*
        do (dolist (edge across)
             (is (null (handler-result 'default-move-edge `(,rule () a b c) 'b edge 1/10))
                 "~S ~S" rule edge))))

(test default-move-edge-answers-nil-at-each-end
  (loop for (rule before after) in *share-axes*
        do (is (null (handler-result 'default-move-edge `(,rule () a b c) 'a before 1/10)))
           (is (null (handler-result 'default-move-edge `(,rule () a b c) 'c after -1/10)))))

(test default-move-edge-answers-nil-for-a-rule-with-no-axis
  (dolist (edge *sides*)
    (is (null (handler-result 'default-move-edge '(overlay () a b c) 'b edge 1/10))
        "~S" edge)))

(test default-move-edge-answers-nil-for-a-lone-child
  (loop for (rule before after) in *share-axes*
        do (dolist (edge (list before after))
             (is (null (handler-result 'default-move-edge `(,rule () a) 'a edge 1/10))
                 "~S ~S" rule edge))))

(test default-move-edge-answers-the-container-itself-when-the-clamp-allows-nothing
  ;; a is at the floor, 1/20, so b cannot take from it
  (loop for (rule before) in *share-axes*
        do (is (eq :same (handler-result 'default-move-edge `(,rule () a (b 19))
                                         'b before 1/10))
               "~S" rule)))

(test default-move-edge-answers-the-container-with-every-child-otherwise
  (loop for (rule before after) in *share-axes*
        do (is (equal `(,rule () a (b 13/10) (c 7/10))
                      (handler-result 'default-move-edge `(,rule () a b c) 'b after 1/10)))
           (is (equal `(,rule () (a 7/10) (b 13/10) c)
                      (handler-result 'default-move-edge `(,rule () a b c) 'b before 1/10)))))

(test master-stack-move-edge-answers-nil-for-the-masters-other-edges
  (dolist (edge '(:left :top :bottom))
    (is (null (handler-result 'master-stack-move-edge '(master-stack () m a b) 'm edge 1/10))
        "~S" edge)))

(test master-stack-move-edge-answers-nil-for-a-stack-windows-right-edge
  (dolist (window '(a b))
    (is (null (handler-result 'master-stack-move-edge '(master-stack () m a b) window
                              :right 1/10))
        "~S" window)))

(test master-stack-move-edge-answers-nil-at-the-ends-of-the-stack
  (is (null (handler-result 'master-stack-move-edge '(master-stack () m a b) 'a :top 1/10)))
  (is (null (handler-result 'master-stack-move-edge '(master-stack () m a b) 'b :bottom 1/10))))

(test master-stack-move-edge-answers-nil-for-a-lone-child-on-every-edge
  (dolist (edge *sides*)
    (is (null (handler-result 'master-stack-move-edge '(master-stack () m) 'm edge 1/10))
        "~S" edge)))

(test master-stack-move-edge-answers-the-container-itself-when-nothing-can-move
  ;; the divider: the master is at the floor and cannot shrink
  (is (eq :same (handler-result 'master-stack-move-edge '(master-stack (:ratio 1/100) m a)
                                'm :right -1/10)))
  (is (eq :same (handler-result 'master-stack-move-edge '(master-stack (:ratio 1/100) m a)
                                'a :left 1/10)))
  ;; the stack: a is at the floor, 1/20, so b cannot take from it
  (is (eq :same (handler-result 'master-stack-move-edge '(master-stack () m a (b 19))
                                'b :top 1/10))))

(test master-stack-move-edge-answers-the-container-with-every-child-otherwise
  (is (equal '(master-stack (:ratio 3/5) m a b)
             (handler-result 'master-stack-move-edge '(master-stack () m a b) 'm :right 1/10)))
  (is (equal '(master-stack (:ratio 2/5) m a b)
             (handler-result 'master-stack-move-edge '(master-stack () m a b) 'b :left 1/10)))
  (is (equal '(master-stack () m a (b 13/10) (c 7/10))
             (handler-result 'master-stack-move-edge '(master-stack () m a b c) 'b :bottom 1/10))))

;;;; The resize climb. See design § Resize: the climb.

(def-suite* resize-climb :in :unit)

(test an-edge-the-container-lacks-is-traded-by-the-nearest-ancestor-that-has-it
  ;; share-h: a (share-h: b c) d, grow c :right: the inner row has no edge to
  ;; the right of c, so the root trades between the inner row and d
  (is (equal '(share-h () a ((share-h () b c) 13/10) (d 7/10))
             (move-edge-form (named-form :row-in-row) 'c :right 1/10))))

(test a-container-across-the-axis-passes-the-edge-up
  (is (equal '(share-h () a ((share-v () b c) 13/10) (d 7/10))
             (move-edge-form '(share-h () a (share-v () b c) d) 'b :right 1/10))))

(test an-overlay-passes-the-edge-up
  ;; grow c :left in the tabs: the overlay answers nil, the root trades
  ;; between the overlay and a
  (is (equal '(share-h () (a 7/10) ((overlay () b c) 13/10) d)
             (move-edge-form (named-form :tabs-in-row) 'c :left 1/10))))

(test an-edge-the-container-has-but-cannot-move-stops-the-climb
  ;; c is at the floor of the inner row: b's edge exists and cannot move, and
  ;; the root's edge is not tried
  (is-edge-move-noop '(share-h () a (share-h () (b 19) c) d) 'b :right 1/10))

(test an-edge-no-ancestor-has-changes-nothing
  (is-edge-move-noop (named-form :flat-row) 'b :top 1/10))

(test an-ancestors-trade-keeps-the-grown-subtree-as-it-was
  ;; the whole inner row grows; its own children keep their weights
  (let* ((tree (tree-of '(share-h () a (share-h () (b 2) c) d)))
         (inner (child-item (second (container-children tree))))
         (moved (tree-move-edge tree 'c :right 1/10)))
    (is (eq inner (child-item (second (container-children moved)))))))

(test the-climb-passes-more-than-one-level
  ;; three deep: d's right edge belongs to no container below the root
  (is (equal '(share-h () ((share-v () b (share-h () c d)) 6/5) (e 4/5))
             (move-edge-form '(share-h () (share-v () b (share-h () c d)) e) 'd :right 1/10))))

;;;; The run-h rule: a strip of columns, each its own width or the root's. See
;;;; design § The run-h rule. Every test passes the :width it relies on, never
;;;; the shipped default.

(def-suite* run-h-rule :in :unit)

(defparameter *strip-rect* (rect 100 50 900 300)
  "The rect the run-h tests lay out: 900 wide, so a :width of 1/3 is a column of 300.")

(defparameter *strip-params* '(:width 1/3)
  "A strip three columns to the rect, given explicitly by every run-h test.")

(defun strip-column-forms (count)
  "The placement forms, in *STRIP-RECT*, of COUNT columns one third of its width
wide and as high as it is, left to right from its left edge."
  (loop for i below count
        collect (list (+ 100 (* i 300)) 50 300 300)))

(test run-h-gives-every-child-an-equal-column-of-the-rects-full-height
  (is (equal (strip-column-forms 3)
             (rule-placements 'run-h '(a b c) :params *strip-params* :rect *strip-rect*)))
  (is (equal '((100 50 450 300) (550 50 450 300))
             (rule-placements 'run-h '(a b) :params '(:width 1/2) :rect *strip-rect*))))

(test run-h-ignores-weights
  (is (equal (strip-column-forms 3)
             (rule-placements 'run-h '((a 5) b (c 1/3))
                              :params *strip-params* :rect *strip-rect*))))

(test run-h-places-the-columns-past-the-rects-right-edge
  ;; five columns of 300 in a rect 900 wide: the last two start at 1000 and 1300
  (is (equal (strip-column-forms 5)
             (rule-placements 'run-h '(a b c d e)
                              :params *strip-params* :rect *strip-rect*))))

(test evaluation-accepts-the-columns-of-a-run-h-past-the-edge
  (is-plan '((a 100 50 300 300) (b 400 50 300 300) (c 700 50 300 300)
             (d 1000 50 300 300) (e 1300 50 300 300))
           (evaluated-plan `(run-h ,*strip-params* a b c d e) :area *strip-rect*)))

(defun strip-pair-moved (widths edge delta)
  "The tree of STRIP-PAIR of WIDTHS, b marked, before and after b's EDGE moves by
DELTA, under the tests' floor of 1/10."
  (with-minimum-share
    (let ((tree (tree-set-marks (tree-of (apply #'strip-pair widths)) 'b
                                (constantly '(:maximized :on)))))
      (values tree (tree-move-edge tree 'b edge delta)))))

(test a-right-edge-resizes-its-column-alone
  (loop for (what width delta expected) in
        '(("grows" 1/2 1/10 3/5)
          ("shrinks" 1/2 -1/10 2/5)
          ("grows from the root's width" nil 1/10 13/30)
          ("shrinks from the root's width" nil -1/10 7/30)
          ("grows to 2 and no further" 19/10 1/2 2)
          ("shrinks to the floor and no further" 1/5 -1/2 1/10)
          ("grows from below the floor" 1/20 1/10 3/20)
          ("stored at 3, shrinks from the 2 it is shown as" 3 -1/10 19/10))
        do (multiple-value-bind (before after)
               (strip-pair-moved (list nil width) :right delta)
             (is (equal (strip-pair nil expected) (tree-form after)) "~A" what)
             (is (equal '(:maximized :on) (child-marks (tree-child after 'b))) "~A" what)
             (dolist (other '(a c))
               (is (eq (tree-child before other) (tree-child after other))
                   "~A: ~A was rebuilt" what other)))))

(test a-left-edge-trades-with-the-previous-column
  (loop for (what widths delta expected) in
        '(("b grows" (1/2 1/2) 1/10 (2/5 3/5))
          ("a grows" (1/2 1/2) -1/10 (3/5 2/5))
          ("both from the root's width" (nil nil) 1/10 (7/30 13/30))
          ("a from the root's width" (nil 1/2) -1/10 (13/30 2/5))
          ("a gives down to the floor" (1/5 1/2) 1/2 (1/10 3/5))
          ("b gives down to the floor" (1/2 1/5) -1/2 (3/5 1/10))
          ("b grows to 2 and no further" (1 19/10) 1/2 (9/10 2))
          ("a grows to 2 and no further" (19/10 1) -1/2 (2 9/10))
          ("b grows from below the floor" (1/2 1/20) 1/10 (2/5 3/20))
          ("a grows from below the floor" (1/20 1/2) -1/10 (3/20 2/5))
          ("b, stored at 3, gives from the 2 it is shown as" (1/2 3) -1/4 (3/4 7/4))
          ("a, stored at 3, gives from the 2 it is shown as" (3 1/2) 1/4 (7/4 3/4)))
        do (flet ((shown-sum (widths)
                    (reduce #'+ widths :key (lambda (width) (min 2 (or width 1/3))))))
             (is (= (shown-sum widths) (shown-sum expected)) "~A: the table is wrong" what))
           (multiple-value-bind (before after) (strip-pair-moved widths :left delta)
             (is (equal (apply #'strip-pair expected) (tree-form after)) "~A" what)
             (is (equal '(:maximized :on) (child-marks (tree-child after 'b))) "~A" what)
             (is (eq (tree-child before 'c) (tree-child after 'c))
                 "~A: c was rebuilt" what))))

(test a-resize-of-no-effect-keeps-an-implicit-width
  (loop for (what widths edge delta) in
        '(("a right edge by 0" (nil nil) :right 0)
          ("a left edge by 0" (nil nil) :left 0)
          ("a shrink at the floor" (nil 1/10) :right -1/10)
          ("a shrink below the floor" (nil 1/20) :right -1/10)
          ("a growth at 2" (nil 2) :right 1/10)
          ("a growth stored at 3" (nil 3) :right 1/10)
          ("a trade whose giver, a, is at the floor" (1/10 nil) :left 1/10)
          ("a trade whose giver, b, is below the floor" (nil 1/20) :left -1/10)
          ("a trade whose taker, b, is stored at 3" (nil 3) :left 1/10)
          ("a trade whose taker, a, is stored at 3" (3 nil) :left -1/10))
        do (multiple-value-bind (before after) (strip-pair-moved widths edge delta)
             (is (eq before after) "~A gave ~S" what (tree-form after))))
  (dolist (a '(nil 1/2))
    (dolist (delta '(1/10 -1/10))
      (with-minimum-share
        (is-edge-move-noop (strip-pair a nil) 'a :left delta)))))

(test a-columns-edge-moves-by-a-fraction-of-the-viewport
  ;; a padding of 20 a side leaves 1200 of the area's 1240 pixels: 1/20 is 60,
  ;; whatever the columns add up to
  (flet ((widths (form)
           (let ((plan (evaluated-plan form :area (rect 10 20 1240 600)
                                            :style (test-style :padding '(5 20 5 20)))))
             (loop for window in '(a b)
                   collect (rect-width (placement-rect (plan-placement plan window)))))))
    (let ((form '(run-h (:width 1/2) (a 1 1/3) (b 1 1/4))))
      (with-minimum-share
        (is (equal '(400 300) (widths form)))
        (is (equal '(460 300) (widths (move-edge-form form 'a :right 1/20))))
        (is (equal '(340 360) (widths (move-edge-form form 'b :left 1/20))))))))

(test a-strip-answers-nil-for-top-and-bottom
  (with-minimum-share
    (dolist (edge '(:top :bottom))
      (dolist (delta '(0 1/10 -1/10))
        (is (null (handler-result 'run-move-edge (strip-pair nil nil) 'b edge delta))
            "~S by ~S" edge delta)))
    (dolist (edge '(:left :right))
      (is (eq :same (handler-result 'run-move-edge (strip-pair nil nil) 'b edge 0))
          "~S is the strip's, though it did not move" edge))
    (is (eq :same (handler-result 'run-move-edge (strip-pair nil nil) 'a :left 1/10)))))

(test a-share-v-in-a-column-of-a-run-h-still-trades-its-own-vertical-edges
  (with-minimum-share
    (is (equal `(run-h ,*strip-params* a (share-v () (b 6/5) (c 4/5)) d)
               (move-edge-form `(run-h ,*strip-params* a (share-v () b c) d)
                               'b :bottom 1/10)))))

(test a-share-h-in-a-column-trades-inside-and-resizes-the-column-at-its-outer-edge
  (with-minimum-share
    (let ((form `(run-h ,*strip-params* a (share-h () b c) d)))
      (is (equal `(run-h ,*strip-params* a (share-h () (b 6/5) (c 4/5)) d)
                 (move-edge-form form 'b :right 1/10))
          "the inner edge did not trade inside the row")
      (is (equal `(run-h ,*strip-params* a ((share-h () b c) 1 13/30) d)
                 (move-edge-form form 'c :right 1/10))
          "the outer right edge did not resize the whole column"))))

(test run-h-places-each-column-at-its-own-width
  ;; of 900: a is 300; b, by the root's :width of 1/4, 225; c, narrower than
  ;; that, 150; d 600 and e 1125, left to right from x 100
  (is (equal '((100 50 300 300) (400 50 225 300) (625 50 150 300)
               (775 50 600 300) (1375 50 1125 300))
             (rule-placements 'run-h
                              '((a 1 1/3) (b 2) (c 1 1/6) (d 3 2/3) (e 1 5/4))
                              :params '(:width 1/4) :rect *strip-rect*))))

(test run-h-shows-a-width-above-two-as-two
  ;; 900 wide: explicit 2, 3 and 21/10 are each capped at 2, so columns of
  ;; 1800 from x 100; a root :width of 3 is capped too, but run-width reads 3
  (is (equal '((100 50 1800 300) (1900 50 1800 300) (3700 50 1800 300))
             (rule-placements 'run-h '((a 1 2) (b 1 3) (c 1 21/10))
                              :params *strip-params* :rect *strip-rect*)))
  (is (equal '((100 50 1800 300) (1900 50 1800 300))
             (rule-placements 'run-h '(a b) :params '(:width 3)
                              :rect *strip-rect*)))
  (is (= 3 (run-width '(:width 3)))))

(test run-duration-and-run-easing-read-the-params
  (is (equal 180 (run-duration '(:duration 180))))
  (is (eq :linear (run-easing '(:easing :linear))))
  (let ((params '(:duration 1/2 :easing :cubic-out)))
    (is (equal 1/2 (run-duration params)))
    (is (eq :cubic-out (run-easing params)))))

(test invalid-motion-params-names-each-bad-setting
  ;; a bad :duration or :easing is named in that order; each row lies over valid
  ;; settings. A duration is a real 0 or more, an easing one of *EASINGS*.
  (dolist (row '((() nil)
                 ((:duration 0) nil) ((:duration 180) nil)
                 ((:duration 1/2) nil) ((:duration 90.5) nil)
                 ((:easing :cubic-out) nil) ((:easing :linear) nil)
                 ((:duration -1) (:duration -1))
                 ((:duration nil) (:duration nil))
                 ((:duration "180") (:duration "180"))
                 ((:duration :fast) (:duration :fast))
                 ((:easing :bounce) (:easing :bounce))
                 ((:easing nil) (:easing nil))
                 ((:easing "linear") (:easing "linear"))
                 ((:duration -1 :easing :bounce)
                  (:duration -1 :easing :bounce))))
    (destructuring-bind (params expected) row
      (is (equal expected
                 (invalid-motion-params (append params (fold-params))))
          "~S" params)))
  ;; a setting no source gives is as bad as any
  (is (equal '(:duration nil :easing nil) (invalid-motion-params '()))))

(test a-runs-extent-is-the-rect-its-columns-fill
  ;; 1/3, the root's 1/4, and 3 shown as 2, of 900: 300 + 225 + 1800
  (is (equal '(100 50 2325 300)
             (rect-form
              (run-extent (container-children (tree-of '(run-h () (a 1 1/3) (b 2) (c 1 3))))
                          '(:width 1/4) *strip-rect*)))))

(test run-h-columns-do-not-drift
  ;; seven explicit thirds of 100 wide from x 1/2 start at 1/2 + k*100/3:
  ;; 1/2, 203/6, 403/6, 201/2, 803/6, 1003/6 and 401/2; the root :width 1/4 is
  ;; ignored
  (is (equal '((1/2 0 100/3 300) (203/6 0 100/3 300) (403/6 0 100/3 300)
               (201/2 0 100/3 300) (803/6 0 100/3 300) (1003/6 0 100/3 300)
               (401/2 0 100/3 300))
             (rule-placements
              'run-h
              '((a 1 1/3) (b 1 1/3) (c 1 1/3) (d 1 1/3) (e 1 1/3)
                (f 1 1/3) (g 1 1/3))
              :params '(:width 1/4) :rect (rect 1/2 0 100 300))))
  ;; in (0 0 100 300) the tile edges round to round(100k/3): 0, 33, 67, 100,
  ;; 133, 167, 200 and 233, so adjacent tiles share an edge
  (is-plan '((a 0 0 33 300) (b 33 0 34 300) (c 67 0 33 300)
             (d 100 0 33 300) (e 133 0 34 300) (f 167 0 33 300)
             (g 200 0 33 300))
           (evaluated-plan
            '(run-h (:width 1/4)
              (a 1 1/3) (b 1 1/3) (c 1 1/3) (d 1 1/3) (e 1 1/3)
              (f 1 1/3) (g 1 1/3))
            :area (rect 0 0 100 300))))

(test share-rules-ignore-a-childs-width
  ;; the same weighted children, with widths on two of them, get the same rects
  (loop for (rule) in *share-axes*
        do (is (equal (rule-placements rule '(a (b 2) (c 3)))
                      (rule-placements rule '(a (b 2 1/3) (c 3 2))))
               "~S" rule)))

(in-suite built-in-rules)

;;; master-stack: mirror (SL-019 PHASE-04). A rule may own its mirror; the
;;; master-stack's swaps its columns and keeps the master.

(defun mirrored-form (form)
  "The literal for the container literal FORM mirrored as its rule says, under
WITH-MASTER-LEFT."
  (with-master-left
    (tree-form (rule-mirrored (tree-of form)))))

(test mirror-keeps-the-master-and-each-columns-order-and-swaps-the-counts
  ;; two windows left of the master, three right: after, three left and two right
  (let ((mirrored (mirrored-form (columns '(a b) 'm '(c d e)))))
    (is (equal '((c d e) m (a b)) (columns-of mirrored)))
    (is (= 3 (getf (second mirrored) :left-max)))))

(test mirror-swaps-master-left-and-master-right
  (is (equal '(master-stack (:left-max :all) m a b)
             (mirrored-form (columns '() 'm '(a b)))))
  (is (equal '(master-stack () m a b)
             (mirrored-form (columns '(a b) 'm '())))))

(test mirror-moves-the-weights-with-their-children
  (is (equal '(master-stack (:left-max 2) m (c 2) d a (b 3))
             (mirrored-form (columns '(a (b 3)) 'm '((c 2) d))))))

(test mirror-twice-restores-the-layout
  (with-master-left
    ;; the layout, not the stored cap: master-left, centred and master-right
    (dolist (form (list (columns '() 'm '(a b c)) (columns '(a b) 'm '(c d e))
                        (columns '(a b c) 'm '())
                        ;; a stale cap beyond the stack (C-131)
                        '(master-stack (:left-max 5) m a b)))
      (is (equal (columns-of form) (columns-of (mirrored-form (mirrored-form form))))
          "~S" form))))

(test mirror-of-a-rule-without-the-trait-reverses
  (dolist (rule '(share-h overlay))
    (let ((tree (tree-of `(,rule () a (b 2) c))))
      (is-tree `(,rule () c (b 2) a) (rule-mirrored tree))
      (is-tree `(,rule () c (b 2) a) (container-mirrored tree)))))

(test the-mirror-trait-names-the-master-stacks-function-and-defaults-to-reversing
  (is (eq 'master-stack-mirror (rule-mirror 'master-stack)))
  (dolist (rule '(share-h share-v overlay tabbed))
    (is (eq 'container-mirrored (rule-mirror rule)) "~S" rule)))

(test mirroring-an-empty-container-or-a-lone-master-answers-the-container
  (dolist (form '((master-stack ()) (master-stack () m)))
    (let ((tree (tree-of form)))
      (is (eq tree (rule-mirrored tree)) "~S" form)
      (is (eq tree (master-stack-mirror tree)) "~S" form))))

;;; a minimised child (SL-036)

(defun placements-with-requests (&rest arguments)
  "The PLACEMENTS-OF ARGUMENTS, each as (FORM KIND ORIENTATION), with KIND and
ORIENTATION NIL when the placement asks for no bar."
  (loop for placed in (apply #'placements-of arguments)
        for request = (placement-request placed)
        collect (list (placement-form placed)
                      (and request (bar-request-kind request))
                      (and request (bar-request-orientation request)))))

(test a-bar-lies-flat-unless-its-child-collapsed-sideways
  (loop for (request orientation) in (list (list (title-request 12) :horizontal)
                                           (list (folded-request) :horizontal)
                                           (list (folded-along :vertical) :horizontal)
                                           (list (folded-along :horizontal) :vertical))
        do (is (eq orientation (bar-request-orientation request)) "~S" request)))

(test a-copy-of-a-placement-keeps-that-its-window-is-suppressed
  (let ((placed (placement *tile* t nil '(0 0 0 0) t)))
    (is-true (placement-suppressed-p (placement-with placed :rect (rect 0 0 1 1))))
    (is-true (placement-suppressed-p (hidden-placement placed)))
    (is-false (placement-suppressed-p (placement *tile*)))))

(test the-collapses-trait-is-declared-by-every-built-in
  (dolist (rule '(share-h share-v master-stack run-h accordion tabbed overlay grid))
    (is-true (rule-collapses-p rule) "~S does not declare :collapses" rule))
  (is-false (rule-collapses-p (make-symbol "UNTRAITED")))
  (with-rules ((ruled :collapses t))
    (is-true (rule-collapses-p ruled) "a made rule with :collapses"))
  (loop for (rule params) in '((share-h bar-params) (share-v bar-params)
                               (run-h run-params) (accordion accordion-params)
                               (master-stack bar-params) (tabbed bar-params) (overlay nil)
                               (grid bar-params))
        do (is (eq params (rule-style-params rule))
               "~S style params" rule)))

(test bar-extent-is-the-bar-and-its-room-at-most-an-equal-share
  ;; extent 120 over 3 children caps a bar at 40
  (dolist (row '(((:bar-height 20 :bar-room 5) 120 3 25 "uncapped")
                 ((:bar-height 40 :bar-room 5) 120 3 40 "capped")
                 ((:bar-height 35 :bar-room 5) 120 3 40 "at the cap")
                 ((:bar-height 0 :bar-room 4) 120 3 0 "height 0")
                 (() 120 3 0 "no params")
                 ;; a bar thinner than the border it would share
                 ((:bar-height 2 :bar-room -3) 120 3 0 "less than no room")
                 ((:bar-height 20) 120 3 20 "no room")))
    (destructuring-bind (params extent count expected what) row
      (is (= expected (bar-extent params extent count)) "~A" what))))

(test bar-params-derive-the-bar-and-the-room-from-the-style
  ;; barred-style's gap 10 and rings 1+2 leave leaf insets of 5+3 = 8 each
  ;; side, 16 together; with no gap the inner border 3 makes boxes overlap by
  ;; 3 (seam-overlap), leaving leaf insets -3 and 0, so the room is -3.
  (is (equal '(:bar-height 12 :bar-room 0)
             (bar-params (test-style :bar-height 12))))
  (is (equal '(:bar-height 20 :bar-room 16)
             (bar-params (barred-style))))
  (is (equal '(:bar-height 12 :bar-room -3)
             (bar-params (test-style :bar-height 12 :inner-gap 0
                                     :inner-border '(:width 3))))))

(test share-rules-give-a-minimised-child-its-bar-and-the-open-ones-the-rest
  ;; *tile* is 120 by 60: a bar of 10+2=12 is under the cap 40 across or 20
  ;; down, and the open weights 1 and 2 split the rest, 36/72 and 16/32.
  (dolist (row
           '((share-h (((:minimised m) 9) a (b 2))
              (((10 20 12 60) :strip :vertical) ((22 20 36 60) nil nil)
               ((58 20 72 60) nil nil)))
             (share-h (a ((:minimised m) 9) (b 2))
              (((10 20 36 60) nil nil) ((46 20 12 60) :strip :vertical)
               ((58 20 72 60) nil nil)))
             (share-h (a (b 2) ((:minimised m) 9))
              (((10 20 36 60) nil nil) ((46 20 72 60) nil nil)
               ((118 20 12 60) :strip :vertical)))
             (share-v (((:minimised m) 9) a (b 2))
              (((10 20 120 12) :strip :horizontal) ((10 32 120 16) nil nil)
               ((10 48 120 32) nil nil)))
             (share-v (a ((:minimised m) 9) (b 2))
              (((10 20 120 16) nil nil) ((10 36 120 12) :strip :horizontal)
               ((10 48 120 32) nil nil)))
             (share-v (a (b 2) ((:minimised m) 9))
              (((10 20 120 16) nil nil) ((10 36 120 32) nil nil)
               ((10 68 120 12) :strip :horizontal)))))
    (destructuring-bind (rule children expected) row
      (is (equal expected
                 (placements-with-requests
                  rule children :params '(:bar-height 10 :bar-room 2)
                  :active 99))
          "~S ~S" rule children))))

(test every-child-minimised-packs-the-bars-at-the-start
  ;; bars of 10+2=12 sit at the start; under 50+10 the cap makes three bars
  ;; fill 120 across or 60 down exactly, with nothing after them.
  (loop for (rule first second orientation) in
        '((share-h (10 20 12 60) (22 20 12 60) :vertical)
          (share-v (10 20 120 12) (10 32 120 12) :horizontal)
          (run-h (10 20 12 60) (22 20 12 60) :vertical))
        do (is (equal (list (list first :strip orientation)
                            (list second :strip orientation))
                      (placements-with-requests
                       rule '((:minimised m) (:minimised n))
                       :params '(:bar-height 10 :bar-room 2) :active 99))))
  (loop for (rule orientation forms) in
        '((share-h :vertical ((10 20 40 60) (50 20 40 60) (90 20 40 60)))
          (share-v :horizontal ((10 20 120 20) (10 40 120 20) (10 60 120 20)))
          (run-h :vertical ((10 20 40 60) (50 20 40 60) (90 20 40 60))))
        do (is (equal (loop for form in forms
                            collect (list form :strip orientation))
                      (placements-with-requests
                       rule '((:minimised m) (:minimised n) (:minimised o))
                       :params '(:bar-height 50 :bar-room 10) :active 99)))))

(test a-grid-folds-a-minimised-child-inside-its-row
  ;; *tile* is 120 by 60 at 10 20, a bar 10+2=12. No window changes row.
  (dolist (row
           '(("a narrow column; the row's open cells share the rest evenly"
              (a ((:minimised m) 9) (b 5) c d)
              (((10 20 54 30) nil nil) ((64 20 12 30) :strip :vertical)
               ((76 20 54 30) nil nil)
               ((10 50 60 30) nil nil) ((70 50 60 30) nil nil)))
             ("a row of bars is a bar high; the other row takes its height"
              (a b c (:minimised m) (:minimised n))
              (((10 20 40 48) nil nil) ((50 20 40 48) nil nil)
               ((90 20 40 48) nil nil)
               ((10 68 60 12) :strip :horizontal)
               ((70 68 60 12) :strip :horizontal)))
             ("every child: rows of bars from the top"
              ((:minimised m) (:minimised n) (:minimised o))
              (((10 20 60 12) :strip :horizontal)
               ((70 20 60 12) :strip :horizontal)
               ((10 32 120 12) :strip :horizontal)))))
    (destructuring-bind (what children expected) row
      (is (equal expected
                 (placements-with-requests
                  'grid children :params '(:bar-height 10 :bar-room 2)
                  :active 99))
          "~A" what))))

(test a-grid-with-an-open-child-fills-its-rect-whatever-is-minimised
  ;; bars of 40 are above every share of *tile*, so the cap binds too
  (loop for count from 1 to 7
        do (loop for minimised below (1- (ash 1 count))
                 for children = (loop for i below count
                                      collect (if (logbitp i minimised)
                                                  (list :minimised i)
                                                  i))
                 do (dolist (bar '(0 10 40))
                      (let ((areas (loop for (nil nil width height)
                                           in (rule-placements
                                               'grid children
                                               :params (list :bar-height bar))
                                         collect (* width height))))
                        (is (= (* 120 60) (reduce #'+ areas))
                            "~S, bars ~D" children bar)
                        (is (loop for i below count
                                  for area in areas
                                  always (or (logbitp i minimised) (plusp area)))
                            "~S, bars ~D: an open child has no space"
                            children bar))))))

(test more-bars-than-fit-leave-every-open-child-some-space
  ;; 8 children of 120 across or 60 down share 1/8 each however much the bars
  ;; want: seven bars of 50+10 cap at 15 across and 15/2 down, and the one open
  ;; child, weight 2, gets the same 1/8.
  (loop for (rule before) in *share-axes*
        for axis = (edge-axis before)
        for orientation = (if (eq rule 'share-h) :vertical :horizontal)
        do (let* ((forms (split-forms axis *tile* 0 1/8 1/4 3/8 1/2
                                      5/8 3/4 7/8 1))
                  (expected (loop for form in forms
                                  for i from 0
                                  collect (list form (unless (= i 3) :strip)
                                                (when (/= i 3) orientation))))
                  (children '((:minimised m1) (:minimised m2) (:minimised m3)
                              (z 2) (:minimised m4) (:minimised m5)
                              (:minimised m6) (:minimised m7))))
             (is (equal expected
                        (placements-with-requests
                         rule children :params '(:bar-height 50 :bar-room 10)
                         :active 3))
                 "~S" rule))))

(test without-a-bar-height-a-minimised-child-takes-no-space
  ;; no bar or :bar-height 0: the minimised child takes no extent, so the open
  ;; children, weights 1 and 2, get the whole rect, 40/80 across, 20/40 down.
  (dolist (params '(() (:bar-height 0 :bar-room 4)))
    (dolist (row '((share-h ((10 20 0 60) (10 20 40 60) (50 20 80 60)))
                   (share-v ((10 20 120 0) (10 20 120 20) (10 40 120 40)))
                   ;; a run's columns are half its width
                   (run-h ((10 20 0 60) (10 20 60 60) (70 20 60 60)))))
      (destructuring-bind (rule expected) row
        (is (equal expected
                   (rule-placements rule '((:minimised m) a (b 2))
                                    :params (append params '(:width 1/2))
                                    :active 99))
            "~S ~S" rule params)))))

(test run-h-gives-a-minimised-column-a-bar-and-keeps-the-others-widths
  ;; *strip-rect* is 900 wide from x 100: an open column at :width 1/3 is 300;
  ;; a bar 20+4=24 ignores the minimised child's own 3/4 width, and 320+10
  ;; caps at 900/3=300, making every column 300.
  (dolist (row
           '(((a ((:minimised m) 1 3/4) (b 1 1/3))
              (:width 1/3 :bar-height 20 :bar-room 4)
              (((100 50 300 300) nil nil) ((400 50 24 300) :strip :vertical)
               ((424 50 300 300) nil nil)) (100 50 624 300))
             ((a (b 1 1/3) ((:minimised m) 1 3/4))
              (:width 1/3 :bar-height 20 :bar-room 4)
              (((100 50 300 300) nil nil) ((400 50 300 300) nil nil)
               ((700 50 24 300) :strip :vertical)) (100 50 624 300))
             ((a ((:minimised m) 1 3/4) (b 1 1/3))
              (:width 1/3 :bar-height 320 :bar-room 10)
              (((100 50 300 300) nil nil) ((400 50 300 300) :strip :vertical)
               ((700 50 300 300) nil nil)) (100 50 900 300))))
    (destructuring-bind (children params expected extent) row
      (let* ((tree (tree-of (list* 'host nil children)))
             (run (run-extent (container-children tree) params *strip-rect*))
             (last-form (first (car (last expected)))))
        (is (equal expected (placements-with-requests
                             'run-h children :params params
                             :rect *strip-rect* :active 99)))
        (is (equal extent (rect-form run)))
        (is (= (+ (rect-x run) (rect-width run))
               (+ (first last-form) (third last-form))))))))

(test an-accordion-never-opens-a-minimised-child
  ;; 3 children of 60: accordion-strip gives 15, so the open child keeps 30.
  (let ((params (accordion-params (barred-style))))
    (dolist (row '((first ((:minimised m) a b) 99
                     ((10 20 120 15) (10 35 120 30) (10 65 120 15))
                     (:strip :title :strip))
                   (between (a (:minimised m) b) 2
                     ((10 20 120 15) (10 35 120 15) (10 50 120 30))
                     (:strip :strip :title))
                   (last (a b (:minimised m)) 99
                     ((10 20 120 30) (10 50 120 15) (10 65 120 15))
                     (:title :strip :strip))
                   (all ((:minimised m) (:minimised n) (:minimised o)) 99
                     ((10 20 120 15) (10 35 120 15) (10 50 120 15))
                     (:strip :strip :strip))
                   (alone ((:minimised m)) 99 ((10 20 120 20)) (:strip))
                   ;; no room is kept for an open child there is not
                   (low ((:minimised m) (:minimised n)) 99
                     ((10 20 120 20) (10 40 120 20)) (:strip :strip) :open-min 60)))
      (destructuring-bind (what children active forms kinds &rest own) row
        (let ((placed (placements-with-requests
                       'accordion children :params (append own params) :active active)))
          (is (equal forms (mapcar #'first placed)) "~A forms" what)
          (is (equal kinds (mapcar #'second placed)) "~A kinds" what)
          (is (every (lambda (p) (eq :horizontal (third p))) placed)
              "~A orientations" what)))))
  (let ((params (accordion-params (barred-style))))
    (is (every (lambda (form) (member :hidden form))
               (rule-placements 'accordion
                                '((:minimised m) (:minimised n))
                                :params params :rect (rect 10 20 120 2)
                                :active 99))
        "a low rect hid no child")))

(test overlay-and-tabbed-hide-a-minimised-child
  (dolist (rule '(overlay tabbed))
    (is (equal '(((10 20 120 60) nil nil) ((10 20 120 60 :hidden) nil nil)
                 ((10 20 120 60 :hidden) nil nil))
               (placements-with-requests
                rule '(a (:minimised m) b) :params '() :active 0))
        "~S with an open active child" rule)
    (is (equal '(((10 20 120 60 :hidden) nil nil)
                 ((10 20 120 60 :hidden) nil nil))
               (placements-with-requests
                rule '((:minimised a) (:minimised b)) :params '() :active 99))
        "~S with every child minimised" rule)))

(test a-minimised-childs-bar-is-drawn-at-the-styles-bar-height
  ;; barred-style insets 8 a side (bar room 16): a strip tile is 36 across the
  ;; bar and the whole 600 or 1000 along it, so its reserve is 20 x 584 for
  ;; share-h and run-h and 984 x 20 for share-v. With gap 0 and a 3px inner
  ;; border the leaf insets are 3 (room 6): 20 x 594 and 994 x 20.
  ;; Without rings that border is shared: insets 0 and -3, room -3, so the first
  ;; tile, 17 across from 3, gives a box 20 across from 0.
  (let ((styles (list (barred-style)
                      (barred-style :inner-gap 0 :inner-border '(:width 3))
                      (flat-barred-style :inner-border '(:width 3))))
        (forms '((share-h () (:minimised a) b)
                 (share-v () (:minimised a) b)
                 (run-h (:width 1) (:minimised a) b)))
        (expected '(((8 8 20 584) (8 8 984 20) (8 8 20 584))
                    ((3 3 20 594) (3 3 994 20) (3 3 20 594))
                    ((0 0 20 600) (0 0 1000 20) (0 0 20 600)))))
    (loop for style in styles
          for row in expected
          do (loop for form in forms
                   for reserve in row
                   do (let ((plan (evaluated-plan form :area *wide-area*
                                                       :style style)))
                        (is (= 1 (length (plan-bars plan)))
                            "fixture: ~S publishes ~S" form (bar-forms plan))
                        (is (equal reserve
                                   (rect-form (bar-reserve
                                               (first (plan-bars plan)))))
                            "~S under ~S" form style))))))

;;; edges beside a bar

(defparameter *bar-edge-trades*
  '(("a's after edge trades over one bar" (a ((:minimised b) 9) c)
     a :after 1/10 ((a 6/5) ((:minimised b) 9) (c 4/5)))
    ("c's before edge trades over one bar" (a ((:minimised b) 9) c)
     c :before 1/10 ((a 4/5) ((:minimised b) 9) (c 6/5)))
    ("a's after edge skips two bars" (a (:minimised b) (:minimised c) d)
     a :after -1/10 ((a 4/5) (:minimised b) (:minimised c) (d 6/5)))
    ("a's after edge stops at the open share's floor"
     (a ((:minimised b) 6) (c 3))
     a :after 1 ((a 18/5) ((:minimised b) 6) (c 2/5))))
  "Each row: (NAME CHILDREN WINDOW EDGE DELTA EXPECTED-CHILDREN) for a share
rule R with :collapses; EDGE is :BEFORE or :AFTER R's edge along its axis.")

(defparameter *run-h-bar-edge-moves*
  '(("c's left edge trades with a"
     (run-h (:width 1/3) (a 1 1/4) ((:minimised b) 1 1/2) (c 1 1/5))
     c :left 1/20 (run-h (:width 1/3) (a 1 1/5) ((:minimised b) 1 1/2) (c 1 1/4)))
    ("a's right edge takes from no column"
     (run-h (:width 1/3) (a 1 1/4) ((:minimised b) 1 1/2) (c 1 1/5))
     a :right 1/20 (run-h (:width 1/3) (a 1 3/10) ((:minimised b) 1 1/2) (c 1 1/5))))
  "Each row: (NAME FORM WINDOW EDGE DELTA EXPECTED) for run-h beside a bar.")

(test an-edge-beside-a-bar-trades-with-the-nearest-open-child
  (with-minimum-share
    (loop for (rule before after) in *share-axes*
          do (dolist (row *bar-edge-trades*)
               (destructuring-bind (name children window edge delta expected) row
                 (is (equal `(,rule () ,@expected)
                            (move-edge-form `(,rule () ,@children) window
                                            (ecase edge (:before before)
                                                         (:after after))
                                            delta)) "~A: ~S" name rule)))))
  (loop for (rule nil after) in *share-axes*
        do (is (null (handler-result 'default-move-edge
                                     `(,rule () a (:minimised b)) 'a after 1/10))))
  (with-rules ((rule :axis :horizontal))
    (is (equal `(,rule () (a 7/5) ((:minimised b) 2) (c 3/5))
               (move-edge-form `(,rule () a ((:minimised b) 2) c)
                               'a :right 1/10))))
  (is (equal '(run-h (:width 1/2) ((share-h () a (:minimised b)) 1 3/5) c)
             (move-edge-form '(run-h (:width 1/2) (share-h () a (:minimised b)) c)
                             'a :right 1/10)))
  (loop for (name form window edge delta expected) in *run-h-bar-edge-moves*
        do (is (equal expected (move-edge-form form window edge delta)) "~A" name))
  (dolist (delta '(1/10 -1/10))
    (is-edge-move-noop '(run-h (:width 1/3) (:minimised a) b) 'b :left delta)))

(test a-minimised-childs-edges-do-not-move
  (dolist (delta '(1/10 -1/10))
    (loop for (rule before after) in *share-axes*
          do (dolist (edge (list before after))
               (is (eq :same (handler-result 'default-move-edge
                                             `(,rule () a (:minimised b) c)
                                             'b edge delta))
                   "~S ~S ~S" rule edge delta)))
    (with-rules ((rule :axis :horizontal))
      (dolist (edge '(:left :right))
        (is (eq :same (handler-result 'default-move-edge
                                      `(,rule () a (:minimised b) c)
                                      'b edge delta)))))
    (let ((form '(run-h (:width 1/2) a (:minimised b) c)))
      (dolist (edge '(:left :right))
        (is-edge-move-noop form 'b edge delta)))
    (let ((form '(run-h (:width 1/2) (share-h () a (:minimised b)) c)))
      (dolist (edge '(:left :right))
        (is-edge-move-noop form 'b edge delta))))
  ;; across its axis a bar is as long as its container, whose edge moves
  (is (equal '(share-v () ((share-h () a (:minimised b)) 6/5) (c 4/5))
             (move-edge-form '(share-v () (share-h () a (:minimised b)) c)
                             'b :bottom 1/10))))

;;; master-stack with bars

(defparameter *master-stack-column-cases*
  '((1 (a b c d)
     ((b) a (c d)) ((b) a (c d)))
    (1 (a (:minimised b) c d)
     ((b) a (c d)) (() a (b c d)))
    (1 (a b (:minimised c) (:minimised d))
     ((b) a (c d)) ((b c d) a ()))
    (1 (a (:minimised b) (:minimised c) (:minimised d))
     ((b) a (c d)) (() a ()))
    (1 ((:minimised a) b c d)
     ((a) b (c d)) (() b (a c d)))
    (2 (a (:minimised b) c d)
     ((b c) a (d)) ((b c) a (d)))
    (:all (a (:minimised b) c)
     ((b c) a ()) ((b c) a ()))
    (1 ((:minimised a) (:minimised b) (:minimised c))
     ((a) nil (b c)) (() nil ())))
  "Each row: (LEFT-MAX CHILDREN DEALT LAID), children in tree-literal form;
DEALT is MASTER-COLUMNS and LAID is MASTER-STACK-COLUMNS, both as items.")

(test master-stack-columns-are-those-laid-out
  (loop for (cap forms dealt laid) in *master-stack-column-cases*
        for container = (tree-of `(master-stack (:left-max ,cap) ,@forms))
        do (is (equal dealt (column-items #'master-columns container))
               "dealt ~S ~S" cap forms)
           (is (equal laid (shown-columns container)) "shown ~S ~S" cap forms)))

(defparameter *master-stack-bar-layouts*
  '((1 (a b c d)
     (((40 20 60 60) nil nil) ((10 20 30 60) nil nil)
      ((100 20 30 30) nil nil) ((100 50 30 30) nil nil)))
    (1 (a (:minimised b) c d)
     (((10 20 60 60) nil nil)
      ((70 20 60 12) :strip :horizontal)
      ((70 32 60 24) nil nil) ((70 56 60 24) nil nil)))
    (1 (a (:minimised b) (:minimised c) (:minimised d))
     (((10 20 120 24) nil nil)
      ((10 44 120 12) :strip :horizontal)
      ((10 56 120 12) :strip :horizontal)
      ((10 68 120 12) :strip :horizontal)))
    (1 (a b (:minimised c) (:minimised d))
     (((70 20 60 60) nil nil) ((10 20 60 36) nil nil)
      ((10 56 60 12) :strip :horizontal)
      ((10 68 60 12) :strip :horizontal)))
    (2 (a (:minimised b) c d)
     (((40 20 60 60) nil nil)
      ((10 20 30 12) :strip :horizontal)
      ((10 32 30 48) nil nil) ((100 20 30 60) nil nil)))
    (1 ((:minimised a) (:minimised b) (:minimised c) (:minimised d))
     (((10 20 120 12) :strip :horizontal)
      ((10 32 120 12) :strip :horizontal)
      ((10 44 120 12) :strip :horizontal)
      ((10 56 120 12) :strip :horizontal))))
  "Each row: (LEFT-MAX CHILDREN EXPECTED), placements with requests in child
order in *tile*, params :bar-height 10 :bar-room 2 and *MASTER-PARAMS*' :ratio.")

(test a-side-column-with-no-open-window-gives-up-its-width
  (loop for (cap children expected) in *master-stack-bar-layouts*
        do (is (equal expected
                      (placements-with-requests
                       'master-stack children
                       :params `(:left-max ,cap :bar-height 10 :bar-room 2)
                       :active 99))
               "~S ~S" cap children)))

(defparameter *master-stack-first-open*
  '((1 ((:minimised a) b c d)
     (((70 20 60 12) :strip :horizontal)
      ((10 20 60 60) nil nil)
      ((70 32 60 24) nil nil) ((70 56 60 24) nil nil)))
    (0 ((:minimised a) (:minimised b) c d)
     (((70 20 60 12) :strip :horizontal)
      ((70 32 60 12) :strip :horizontal)
      ((10 20 60 60) nil nil) ((70 44 60 36) nil nil))))
  "Each row: (LEFT-MAX CHILDREN EXPECTED) with the first open child as master,
params :ratio 1/2 :bar-height 10 :bar-room 2 in *tile*.")

(test the-first-open-child-is-the-master
  (loop for (cap children expected) in *master-stack-first-open*
        do (is (equal expected
                      (placements-with-requests
                       'master-stack children
                       :params `(:ratio 1/2 :left-max ,cap :bar-height 10 :bar-room 2)
                       :active 99))
               "~S ~S" cap children))
  (let ((plan (evaluated-plan
               '(master-stack (:ratio 1/2 :left-max 1) a (:minimised b) c)
               :style (test-style :bar-height 10))))
    (is (equal '(70 30 60 50) (window-form plan 'c))
        "the bar height comes from the style")))

(defparameter *with-master-cases*
  '((a ((:minimised b) c d) 0 (a b c d))
    (a ((:minimised b) c d) 1 (b a c d))
    (a ((:minimised b) c d) 2 (b a c d))
    (a ((:minimised b) (:minimised c)) 2 (b c a))
    (a ((:minimised b) (:minimised c)) 1 (b a c))
    (a (c d) 1 (a c d))
    (a () 0 (a)))
  "Each row: (MASTER OTHERS INDEX EXPECTED-ITEMS) for WITH-MASTER.")

(test with-master-puts-the-master-back-and-keeps-it-the-first-open-child
  (loop for (master others index items) in *with-master-cases*
        do (let ((result (with-master (child-of master)
                                     (mapcar #'child-of others)
                                     index)))
             (is (equal items (mapcar #'child-item result))
                 "~S ~S ~D" master others index))))

(defparameter *master-stack-resize-forms*
  '(((master-stack () (:minimised b) a c d)
     c :bottom 1/10
     (master-stack () (:minimised b) a (c 6/5) (d 4/5)))
    ((master-stack () (:minimised b) a c d)
     d :top 1/10
     (master-stack () (:minimised b) a (c 4/5) (d 6/5)))
    ((master-stack () (:minimised b) a c d)
     a :right 1/10
     (master-stack (:ratio 3/5) (:minimised b) a c d))
    ((master-stack () (:minimised b) a c d)
     c :left 1/10
     (master-stack (:ratio 2/5) (:minimised b) a c d))
    ((master-stack () a (b 1) (:minimised c) d)
     b :bottom 1/10
     (master-stack () a (b 6/5) (:minimised c) (d 4/5))))
  "Each row: (FORM WINDOW EDGE DELTA EXPECTED) for master-stack-move-edge.")

(test a-resize-keeps-the-children-and-the-master-in-their-places
  (loop for (form window edge delta expected) in *master-stack-resize-forms*
        do (is (equal expected (move-edge-form form window edge delta))
               "~S ~S ~S" form window edge))
  (let ((moved (move-edge-form
                '(master-stack (:left-max 1) (:minimised b) a c d)
                'a :right 1/20)))
    (destructuring-bind (rule params &rest children) moved
      (is (eq 'master-stack rule))
      (is (= 11/20 (getf params :ratio)))
      (is (equal '((:minimised b) a c d) children))))
  (is (null (handler-result
             'master-stack-move-edge
             '(master-stack (:left-max 1) (:minimised b) a c d)
             'a :left 1/10)))
  (let ((form '(master-stack (:left-max 1) a
                             (:minimised b) (:minimised c))))
    (dolist (edge *sides*)
      (is (null (handler-result 'master-stack-move-edge form 'a edge 1/10))
          "~S" edge))))

(test a-bars-edges-do-not-move-in-a-master-stack
  (dolist (delta '(1/10 -1/10))
    (let ((form '(master-stack (:left-max 1) a (:minimised b) c d)))
      (dolist (edge *sides*)
        (is-edge-move-noop form 'b edge delta)))
    (let ((form '(master-stack () (:minimised a) (:minimised b))))
      (dolist (window '(a b))
        (dolist (edge *sides*)
          (is-edge-move-noop form window edge delta))))))

(defparameter *master-stack-mirrors*
  '(((master-stack (:left-max 1) (:minimised b) a c d)
     (master-stack (:left-max 2) a c d (:minimised b)))
    ((master-stack (:left-max 1) (:minimised b) (:minimised e) a c d)
     (master-stack (:left-max 3) (:minimised e) a c d (:minimised b)))
    ((master-stack (:left-max 0) a (:minimised b) c)
     (master-stack (:left-max :all) a (:minimised b) c)))
  "Each row: (FORM MIRRORED) for master-stack-mirror.")

(test a-mirror-keeps-the-master-behind-a-bar-and-swaps-the-dealt-columns
  (loop for (form mirrored) in *master-stack-mirrors*
        do (is (equal mirrored (mirrored-form form)) "~S" form))
  (is (equal '(master-stack (:left-max 1) a (:minimised b) c d)
             (mirrored-form
              '(master-stack (:left-max 2) a c d (:minimised b))))
      "mirrored twice")
  (let ((tree (tree-of '(master-stack (:left-max 1)
                                      (:minimised a) (:minimised b)
                                      (:minimised c)))))
    (is (eq tree (master-stack-mirror tree)))
    (is (eq tree (rule-mirrored tree)))))

(test bars-of-a-master-stack-with-nothing-open-can-be-grouped
  ;; with nothing open there are no columns to keep, and :left-max stays
  (is-tree '(master-stack (:left-max 1)
             ((tabbed () (:minimised a) (:minimised b)) 2) (:minimised c))
           (tree-group (tree-of '(master-stack (:left-max 1) (:minimised a)
                                  (:minimised b) (:minimised c)))
                       'a '(a b) 'tabbed))
  ;; gathered for an edit of the run, which asks the rule to keep the columns
  (is-tree '(master-stack (:left-max 1)
             ((overlay () (:minimised a) (:minimised b)) 2) (:minimised c))
           (orrery.model::tree-gather
            (tree-of '(master-stack (:left-max 1) (:minimised a) (:minimised b)
                       (:minimised c)))
            'a '(a b))))
