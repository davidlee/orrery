;;;; Directional focus over a plan. See design § Directional focus and the
;;;; fresh plan.
;;;;
;;;; PLAN-FROM-LITERAL comes from the tree-literal file.

(in-package #:orrery/tests)

(def-suite* directional-focus :in :unit)

(defun neighbour-in (literal window side)
  "The window PLAN-NEIGHBOUR answers for WINDOW towards SIDE in the plan of the
literal LITERAL ((window x y width height [:hidden]) ...), in plan order."
  (plan-neighbour (plan-from-literal literal) (list window) side))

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
  (is (null (plan-neighbour (make-plan) (list 'a) :right))))

(test plan-neighbour-never-answers-the-window-itself
  (is (null (neighbour-in '((me 0 0 100 100)) 'me :right))))

(test plan-neighbour-tie-goes-to-the-earlier-entry
  ;; above and below are mirrored about me's centre line
  (let ((me '(me 0 100 100 100))
        (above '(above 200 0 100 100))
        (below '(below 200 200 100 100)))
    (is (eq 'above (neighbour-in (list me above below) 'me :right)))
    (is (eq 'below (neighbour-in (list below me above) 'me :right)))))

;;; Layers (SL-016 PHASE-06): a window's layer is the collection that holds it,
;;; and directional focus stays inside it. The plans are evaluated from a tree
;;; and floats under the zero style, in *TILE* (10 20 120 60), so a float's
;;; fractions give its rect: x = 10 + 120 fx, y = 20 + 60 fy.

(defun floated-plan (form floats)
  "The plan of the tree literal FORM in *TILE* under the zero style, with
FLOATS, (WINDOW BOX) each, floating over it."
  (evaluated-plan form :style (test-style)
                       :floating (mapcar (lambda (spec) (append spec '(()))) floats)))

(defparameter *tiles-under-a-float*
  '((a c) ((f (11/20 1/4 1/10 1/2)) (g (17/20 1/4 1/10 1/2))))
  "The tree windows and floats of a plan whose float f lies between its tiles a
\(10 to 70) and c (70 to 130), nearer a than c is, and whose float g lies past f.")

(defun tiles-under-a-float-plan ()
  "The plan of *TILES-UNDER-A-FLOAT*."
  (destructuring-bind (tiles floats) *tiles-under-a-float*
    (floated-plan (list* 'share-h nil tiles) floats)))

(test plan-neighbour-from-a-tile-ignores-a-float-lying-between-two-tiles
  (let ((plan (tiles-under-a-float-plan)))
    (is (equal '(76 35 12 30) (window-form plan 'f)) "fixture: f is in front of c")
    (is (eq 'c (plan-neighbour plan (list 'a) :right)))
    (is (eq 'a (plan-neighbour plan (list 'c) :left)))))

(test plan-neighbour-from-a-float-ignores-the-tiles-beneath-it
  (let ((plan (tiles-under-a-float-plan)))
    (is (null (plan-neighbour plan (list 'f) :left)) "a lies beneath and to its left")
    (is (null (plan-neighbour plan (list 'g) :right)))
    (is (eq 'g (plan-neighbour plan (list 'f) :right)) "a float is still found")
    (is (eq 'f (plan-neighbour plan (list 'g) :left)))))

(test plan-neighbour-among-overlapping-floats-answers-the-nearest-centre
  ;; f1 spans 10 to 30; f2, 50 to 80, and f3, 60 to 110, overlap each other and
  ;; lie strictly past f1; f2's centre is the nearer
  (let ((floats '((f3 (5/12 1/4 5/12 1/2)) (f1 (0 1/4 1/6 1/2)) (f2 (1/3 1/4 1/4 1/2)))))
    (let ((plan (floated-plan '(share-h ()) floats)))
      (is (equal '(60 35 50 30) (window-form plan 'f3)) "fixture: f3's rect")
      (is (equal '(50 35 30 30) (window-form plan 'f2)) "fixture: f2's rect")
      (is (eq 'f2 (plan-neighbour plan (list 'f1) :right)))
      (is (eq 'f1 (plan-neighbour plan (list 'f2) :left))))))

(test window-layer-names-the-collection-that-holds-the-window
  (let ((floating (floating-list-of '((f) (g)))))
    (is (eq :floating (window-layer floating 'f)))
    (is (eq :floating (window-layer floating 'g)))
    (is (eq :tiled (window-layer floating 'a)))
    (is (eq :tiled (window-layer '() 'f)))))

(test plan-layer-answers-per-collection
  (let ((plan (tiles-under-a-float-plan)))
    (is (eq :tiled (plan-layer plan 'a)))
    (is (eq :tiled (plan-layer plan 'c)))
    (is (eq :floating (plan-layer plan 'f)))
    (is (eq :floating (plan-layer plan 'g)))
    (is (eq :tiled (plan-layer plan 'absent)))))

(test the-layer-order-of-floats-is-the-stored-order-whatever-the-stacking
  (let* ((tree (tree-of '(share-h () a b c)))
         (floating (floating-list-of '((g) (f) (h))))
         (plan (evaluated-plan '(share-h () a b c) :style (test-style)
                               :history '(f g h)
                               :floating (list (list 'g *float-box* '())
                                               (list 'f *float-box* '())
                                               (list 'h *float-box* '())))))
    (is (equal '(g f h) (layer-windows (tree-of '(share-h ())) floating :floating)))
    (is (equal '(g f h) (layer-windows tree floating :floating)))
    (is (equal '(a b c) (layer-windows tree floating :tiled)))
    (is (not (equal '(g f h)
                    (remove-if-not (lambda (window) (member window '(f g h)))
                                   (mapcar #'car (plan-windows plan)))))
        "fixture: the plan stacks the floats in another order")))

(defun other-layer-after (history window &key (tiles '(a b c)) (floats '(f g)))
  "OTHER-LAYER-WINDOW for WINDOW and HISTORY, most recent first, over a tree
with the windows TILES and a floating list of FLOATS."
  (other-layer-window (tree-of (list* 'share-h nil tiles)) (floating-list-of (mapcar #'list floats))
                      history window))

(test other-layer-window-is-the-most-recent-window-of-the-other-layer
  (is (eq 'g (other-layer-after '(a b g f) 'a)))
  (is (eq 'c (other-layer-after '(g c b a f) 'g)))
  (is (eq 'f (other-layer-after '(a f g) 'a))))

(test other-layer-window-with-none-in-the-history-is-the-first-of-the-layers-order
  (is (eq 'f (other-layer-after '(a b) 'a)))
  (is (eq 'a (other-layer-after '(f g) 'f)))
  (is (eq 'c (other-layer-after '(g) 'g :tiles '(c b a))) "the tree's order, not the name's"))

(test other-layer-window-is-nil-for-an-empty-other-layer-and-for-no-window
  (is (null (other-layer-after '(a b) 'a :floats '())))
  (is (null (other-layer-after '(f g) 'f :tiles '())))
  (is (null (other-layer-after '(a g) nil)))
  (is (null (other-layer-after '() nil)))
  (is (null (other-layer-after '() nil :floats '()))))

;;; Off-screen neighbours of a strip (SL-020)

(defun shown-strip (history)
  "The plan of four columns, each half of a 1000 px wide viewport, under the zero
style, shown from the origin camera with HISTORY: columns a b c d at canvas x 0,
500, 1000 and 1500."
  (show-camera (evaluated-plan '(run-h (:width 1/2 :margin 16) a b c d)
                               :history history :area (rect 0 0 1000 800)
                               :style (test-style))
               (camera-at 0)))

(test the-neighbour-to-the-right-is-reached-when-it-lies-off-screen
  ;; focus b, at 500..1000, fits: the camera stays at the origin, and c, at
  ;; 1000..1500, is wholly off screen, yet the neighbour
  (let ((plan (shown-strip '(b))))
    (is (equal '(1000 0 500 800) (rect-form (placement-rect (plan-placement plan 'c)))))
    (is (eq 'c (plan-neighbour plan (list 'b) :right))))
  ;; focus c, at 1000..1500, lands 16 inside the right edge: camera = 1500 - 984
  ;; = 516. d is at 1500 - 516 = 984, mostly off screen, and is the neighbour
  (let ((plan (shown-strip '(c))))
    (is (equal '(984 0 500 800) (rect-form (placement-rect (plan-placement plan 'd)))))
    (is (eq 'd (plan-neighbour plan (list 'c) :right)))))

;;; Directional focus across an accordion (SL-024 PHASE-07 EX-6)

(test directional-focus-crosses-an-accordions-items
  ;; with a open, b and c are folded: each publishes no client, only the strip
  ;; that is the whole of its tile, so the picture shows three items down the
  ;; column — a under its title bar, then b's strip, then c's. Focus crosses
  ;; them in that order, and a folded item is reachable like any other.
  (let ((plan (barred-plan '(accordion () a b c))))
    (is (eq 'b (plan-neighbour plan (list 'a) :bottom)))
    (is (eq 'c (plan-neighbour plan (list 'b) :bottom)))
    (is (eq 'b (plan-neighbour plan (list 'c) :top)))
    (is (eq 'a (plan-neighbour plan (list 'b) :top)))
    (is (null (plan-neighbour plan (list 'c) :bottom)))
    (is (null (plan-neighbour plan (list 'a) :top)))))

(test directional-focus-does-not-reach-a-window-inside-a-folded-container
  ;; the accordion folds the container, so its strip is the only thing the
  ;; picture shows of d and e: neither is an item, however near it lies, so
  ;; there is nothing below a and nothing below or above d
  (let ((plan (barred-plan '(accordion () a (share-v () d e)))))
    (is (null (plan-neighbour plan (list 'a) :bottom)))
    (is (null (plan-neighbour plan (list 'd) :bottom)))
    ;; a hidden window may still be where a query starts
    (is (eq 'a (plan-neighbour plan (list 'e) :top)))))

;;; A run (IMP-141): the direction is measured from the union of the items the
;;; selection covers, and no window it covers is a candidate.

(test plan-neighbour-measures-from-the-union-of-the-run
  ;; inside lies within the run's span, so with me2 in the run it is no strict
  ;; candidate and the farther far wins; alone, me reaches the nearer inside
  (let ((run '((me 0 0 100 100) (me2 100 0 50 100)
               (inside 120 0 20 100) (far 300 0 100 100)))
        (alone '((me 0 0 100 100) (inside 120 0 20 100) (far 300 0 100 100))))
    (is (eq 'far (plan-neighbour (plan-from-literal run) '(me me2) :right)))
    (is (eq 'inside (plan-neighbour (plan-from-literal alone) '(me) :right)))))

(test plan-neighbour-never-answers-a-window-of-the-run
  (let ((plan (plan-from-literal '((me 0 0 100 100) (me2 100 0 100 100)
                                   (far 300 0 100 100)))))
    (is (eq 'far (plan-neighbour plan '(me me2) :right)))
    (is (eq 'me2 (plan-neighbour plan '(me) :right)))))

(test plan-neighbour-measures-from-the-first-windows-placement-when-none-shows
  (let ((plan (plan-from-literal '((me 0 0 100 100 :hidden)
                                   (me2 100 0 100 100 :hidden)
                                   (far 300 0 100 100)))))
    (is (eq 'far (plan-neighbour plan '(me me2) :right))
        "both hidden: the first one's placement")
    (is (null (plan-neighbour plan '(absent me) :right))
        "the first has no placement to measure from")))

(test plan-neighbour-answers-the-folded-container-its-strip-stands-for
  (let* ((plan (barred-plan *fold-beside-an-open-child* :history '(a c)))
         (folded (second (lineage (plan-tree plan) 'c))))
    (multiple-value-bind (answer container)
        (plan-neighbour plan '(a) :bottom :into-folds t)
      (is (eq 'c answer) "the window a press on the strip focuses")
      (is (eq folded container) "and the container the strip folds"))
    (multiple-value-bind (answer container)
        (plan-neighbour plan '(a) :bottom)
      (is (eq 'd answer))
      (is (null container) "a window the picture shows is no fold"))))

;;; group-partner: what a window found on a side stands for in a grouping

(defun partner-form (form window folded windows)
  "The literal of GROUP-PARTNER's answer in the tree of FORM: FOLDED, when true,
makes the container holding WINDOW the folded one."
  (let ((tree (tree-of form)))
    (item-form (group-partner tree window
                              (and folded (tree-container-of tree window))
                              windows))))

(test a-partner-in-a-stack-is-the-outermost-stack-apart-from-the-selection
  (is (equal '(tabbed () b c)
             (partner-form '(share-h () a (tabbed () b c)) 'b nil '(a))))
  (is (equal '(tabbed () (overlay () b c) d)
             (partner-form '(share-h () a (tabbed () (overlay () b c) d)) 'b nil '(a))))
  (is (eq 'b (partner-form '(share-h () x (tabbed () (share-h () a b) d)) 'b nil '(a)))
      "the stack holds the selection too"))

(test a-partner-in-a-split-is-the-window
  (is (eq 'b (partner-form '(share-h () a (share-v () b c)) 'b nil '(a)))))

(test a-partner-in-a-folded-container-is-that-container
  (is (equal '(share-v () b c)
             (partner-form '(accordion () a (share-v () b c)) 'b t '(a)))))

(test there-is-no-partner-in-a-folded-container-holding-the-selection
  (is (null (partner-form '(accordion () x (share-v () b c)) 'b t '(c)))))

(test a-floating-partner-is-the-window-and-no-neighbour-is-none
  (is (eq 'f (partner-form '(share-h () a b) 'f nil '(a))))
  (is (null (partner-form '(share-h () a b) nil nil '(a)))))
