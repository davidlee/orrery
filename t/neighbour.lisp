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

;;; Reaching another tier (SL-029 PHASE-10): NEXT-TIER-WINDOW goes round a
;;; display's tiers, CELL-WINDOW stays in one cell's. A tier answers with the
;;; window its layout shows only when the history remembers none of its own.

(defun a-display (&key (tiles '(a b c)) (tile-history '(a)) (floats '(f g))
                       (pins '(p q)) (tile-windows tiles) (float-windows floats)
                       (pin-windows pins) (tile-plan :own))
  "The tiers, bottom to top, of a display of two cells: the base's tiles, the
base's floats, then the pinned cell's floats. The tiles tier draws TILE-PLAN,
:OWN for the plan of TILES under TILE-HISTORY, and holds TILE-WINDOWS; each
floating tier draws the floats it holds and holds FLOAT-WINDOWS or PIN-WINDOWS.
A window a tier holds and a tier above it holds too is covered."
  (flet ((floating-plan (windows)
           (evaluated-plan '(share-h ()) :floating
                           (mapcar (lambda (window) (list window *float-box* nil))
                                   windows))))
    (list (a-tier (if (eq :own tile-plan)
                      (evaluated-plan (list* 'share-h nil tiles)
                                      :history tile-history)
                      tile-plan)
                  :cell :base :layer :tiled :windows tile-windows)
          (a-tier (floating-plan float-windows) :cell :base :layer :floating
                  :windows float-windows)
          (a-tier (floating-plan pin-windows) :cell :pinned :layer :floating
                  :windows pin-windows))))

(test next-tier-window-goes-round-the-tiles-the-floats-the-pins-and-back
  (let ((tiers (a-display)))
    (is (eq 'g (next-tier-window tiers (window-occurrences '(a) :base) 'a))
        "a tile reaches the topmost own float")
    (is (eq 'q (next-tier-window tiers (window-occurrences '(a g) :base) 'g))
        "a float reaches the topmost pin")
    (is (eq 'a (next-tier-window tiers (list (occurrence :pinned 'q)
                                             (occurrence :base 'g)
                                             (occurrence :base 'a))
                                 'q))
        "a pin wraps round to the tiles")))

(test next-tier-window-skips-a-tier-that-owns-nothing
  ;; f still floats in the base and is pinned too, so that floating tier of the
  ;; base owns nothing: the keyboard passes it by
  (let ((tiers (a-display :floats '(f) :float-windows '(f) :pins '(f p)
                          :pin-windows '(f p))))
    (is (eq 'p (next-tier-window tiers '() 'a))
        "the keyboard did not pass the covered float's tier")
    (is (eq 'f (next-tier-window tiers (window-occurrences '(f) :pinned) 'a))
        "the float the pins own is not the one the pins answer")))

(test next-tier-window-takes-the-most-recent-window-a-tier-owns
  (let ((tiers (a-display)))
    (is (eq 'f (next-tier-window tiers (window-occurrences '(f g) :base) 'a))
        "the most recent float, not the topmost")
    (is (eq 'g (next-tier-window tiers (window-occurrences '(g f) :base) 'a)))
    (is (eq 'p (next-tier-window tiers (window-occurrences '(p q) :pinned) 'g))
        "the most recent pin, not the topmost")))

(test next-tier-window-without-a-remembered-window-takes-what-the-layout-shows
  (let ((tiers (a-display :tile-history '(b))))
    (is (eq 'g (next-tier-window tiers '() 'a)) "the floats: the topmost uncovered")
    (is (eq 'q (next-tier-window tiers '() 'g)) "the pins: the topmost uncovered")
    (is (eq 'b (next-tier-window tiers '() 'q)) "the tiles: the plan's active leaf")))

(test next-tier-window-answers-the-first-tile-when-the-active-leaf-is-covered
  ;; F-6: b is the leaf the tiles' plan opens on, and its pin covers it, so the
  ;; tiles own it no longer
  (let ((tiers (a-display :tile-history '(b) :floats '() :float-windows '()
                          :pins '(b) :pin-windows '(b))))
    (is (eq 'b (next-tier-window tiers '() 'a)) "fixture: a tile reaches the pin")
    (is (eq 'a (next-tier-window tiers '() 'b))
        "the first tile the tiles own, not the covered active leaf")))

(test next-tier-window-answers-the-second-tile-when-the-first-is-covered
  ;; the tiles' plan opens on a and its pin covers it, so the tiles own neither
  ;; the active leaf nor the first window of their order: b, the first they own
  (let ((tiers (a-display :tile-history '(a) :floats '() :float-windows '()
                          :pins '(a) :pin-windows '(a))))
    (is (equal '(a) (first (covering-windows tiers))) "fixture: the pins cover a")
    (is (eq 'b (next-tier-window tiers '() 'a))
        "the covered active leaf a, not b, the first tile the tiles own")))

(test next-tier-window-answers-the-first-tile-without-a-plan-for-its-tree
  (dolist (plan (list (make-plan) nil))
    (let ((tiers (a-display :tile-plan plan)))
      (is (eq 'a (next-tier-window tiers '() 'q))
          "~S: no active leaf, so the first tile in the tree's order" plan))))

(test next-tier-window-passes-over-a-remembered-window-a-higher-tier-holds
  (let ((tiers (a-display :pins '(f q) :pin-windows '(f q))))
    (is (eq 'g (next-tier-window tiers (window-occurrences '(f) :base) 'a))
        "f is remembered, and the pins hold it: the base's own float g")
    (is (eq 'f (next-tier-window tiers (window-occurrences '(f) :pinned) 'g))
        "and f, once it is the pins' own"))
  ;; the topmost float covered leaves the float below it as the tier's choice
  (let ((tiers (a-display :pins '(g) :pin-windows '(g))))
    (is (eq 'f (next-tier-window tiers '() 'a)) "the covered topmost float answered")))

(test next-tier-window-is-nil-without-a-window-or-a-tier-that-owns-one
  (let ((tiers (a-display)))
    (is (null (next-tier-window tiers (window-occurrences '(a f) :base) nil)) "no window")
    (is (null (next-tier-window tiers (window-occurrences '(a f) :base) 'absent))
        "a window no tier owns")
    (is (null (next-tier-window (list (first tiers)) '() 'a))
        "no other tier draws a window")))

(test cell-window-takes-the-most-recent-window-of-the-cells-own-tiers
  (let ((tiers (a-display :tile-history '(c))))
    (is (eq 'g (cell-window tiers :base (window-occurrences '(g f c) :base)))
        "the most recent of the base's windows")
    (is (eq 'c (cell-window tiers :base (window-occurrences '(c g) :base)))
        "a tile can be the most recent")
    (is (eq 'q (cell-window tiers :pinned (window-occurrences '(g c) :base)))
        "the base's windows are no pin's")
    (is (eq 'c (cell-window tiers :base '())) "the tiles' layout, bottom to top")
    (is (eq 'q (cell-window tiers :pinned '())) "the pinned cell's topmost float")))

(test cell-window-passes-over-a-window-of-the-cell-a-higher-tier-holds
  (let ((tiers (a-display :tile-history '(b) :pins '(b) :pin-windows '(b))))
    (is (eq 'a (cell-window tiers :base (window-occurrences '(b) :base)))
        "the covered active leaf, not the first window the cell owns")
    (is (eq 'a (cell-window tiers :base '()))
        "the plan's covered active leaf, not the first window the cell owns")))

(test cell-window-is-nil-for-a-cell-that-shows-nothing
  (let ((tiers (a-display :floats '() :float-windows '() :pins '() :pin-windows '())))
    (is (null (cell-window tiers :pinned (window-occurrences '(a f) :base)))
        "a cell whose tiers hold nothing")
    (is (null (cell-window tiers :elsewhere (window-occurrences '(a f) :base)))
        "a cell no tier names")))

(test a-tiers-layout-never-answers-a-minimised-window
  ;; the base tiles a b c, their plan's active leaf a, and floats f g; the pins
  ;; float p q. Each row: the suppressed windows, the history in the base, then
  ;; what comes after the pin p, what after the tile c, and the base's window.
  (loop for (suppressed history after-pin after-tile base)
          in '((() () a g a)
               ((a) () b g b)
               ((a b) () c g c)
               ((g) () a f a)
               ((a) (a b) b g b)
               ((g a) (g a) b f b)
               ((f g) () a q a)
               ((f g q) () a p a)
               ((f g p q) () a nil a)
               ((a b c) () g nil g))
        for tiers = (loop for tier in (a-display)
                          collect (let ((windows (tier-windows tier)))
                                    (a-tier (tier-plan tier)
                                            :cell (tier-cell tier) :layer (tier-layer tier)
                                            :windows windows
                                            :suppressed (owned-only suppressed windows))))
        for occurrences = (window-occurrences history :base)
        do (is (eq after-tile (next-tier-window tiers occurrences 'c))
               "after c with ~S suppressed, remembering ~S" suppressed history)
           (unless (member 'p suppressed)
             (is (eq after-pin (next-tier-window tiers occurrences 'p))
                 "after p with ~S suppressed, remembering ~S" suppressed history))
           (is (eq base (cell-window tiers :base occurrences))
               "the base with ~S suppressed, remembering ~S" suppressed history)))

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

;;; Directional focus past a bar (SL-036 PHASE-07)

(test a-direction-passes-a-minimised-bar
  ;; a minimised window or container, or one inside a minimised container, is no
  ;; destination; an accordion's other strips are
  (loop for (form history window side expected)
          in '(((share-h () a (:minimised b) c) (a) a :right c)
               ((share-h () a (:minimised b) c) (c) c :left a)
               ((share-h () a (:minimised (share-v () b d)) c) (a) a :right c)
               ((share-h () a (:minimised (share-v () (share-h () b d) e)) c) (a) a :right c)
               ((share-h () a (:minimised b)) (a) a :right nil)
               ((share-h () a (:minimised (tabbed () b c))) (a) a :right nil)
               ((accordion () a (:minimised b) c) (a) a :bottom c)
               ((accordion () a (:minimised b) c) (c) c :top a)
               ((accordion () a (:minimised (tabbed () b d)) (tabbed () c e)) (a)
                a :bottom c)
               ((accordion () a (tabbed () (:minimised b) d)) (a) a :bottom d)
               ((accordion () a (tabbed () (:minimised b))) (a) a :bottom nil))
        do (is (eq expected (plan-neighbour (barred-plan form :history history)
                                            (list window) side :into-folds t))
               "~S of ~S in ~S" side window form))
  ;; f, g and h stand left to right, g shaded
  (let ((plan (evaluated-plan '(share-h ()) :style (barred-style) :area *wide-area*
                              :floating '((f (0 1/4 1/8 1/2) ())
                                          (g (3/8 1/4 1/8 1/2) (:minimised :on))
                                          (h (3/4 1/4 1/8 1/2) ())))))
    (is (eq 'h (plan-neighbour plan '(f) :right :into-folds t)))
    (is (eq 'f (plan-neighbour plan '(h) :left :into-folds t)))))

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

;;; Stops and one step (SL-041 PHASE-01)

(test step-towards-chooses-the-strict-then-beyond-nearest-stop
  (let* ((stops (loop for (name x y width height) in *figure*
                      unless (eq name 'a)
                        collect (focus-stop name name (rect x y width height))))
         (origin (rect 0 0 100 50))
         (b (find 'b stops :key #'focus-stop-subject))
         (c (find 'c stops :key #'focus-stop-subject))
         (d (find 'd stops :key #'focus-stop-subject)))
    (is (eq b (step-towards stops origin :right nil))
        "b and d are strict; b has the nearer centre")
    (is (eq d (step-towards (remove b stops :test #'eq) origin :right nil))
        "with b gone the strict d beats the merely beyond c")
    (is (eq c (step-towards (remove-if (lambda (stop)
                                         (member stop (list b d) :test #'eq))
                                       stops)
                            origin :right nil))
        "with b and d gone c is not strict: the beyond fallback")
    (is (null (step-towards (list (focus-stop 'behind 'behind (rect -200 0 100 50)))
                            origin :right nil))
        "no stop is past the origin")))

(test a-step-ties-go-to-the-earlier-stop
  ;; origin's centre is (50 150); above is centred (250 50) and below (250 250),
  ;; so their squared gaps are both 200^2 + 100^2: the tie is exact
  (let* ((origin (rect 0 100 100 100))
         (above (focus-stop 'above 'above (rect 200 0 100 100)))
         (below (focus-stop 'below 'below (rect 200 200 100 100))))
    (is (eq above (step-towards (list above below) origin :right nil)))
    (is (eq below (step-towards (list below above) origin :right nil)))))

(test a-step-shrinks-the-origin-by-the-styles-overlap
  ;; the style's overlap allowance is 2: the shrunk origin's right edge is 98.
  ;; overlapping (near edge 98) is strict with the style, nearer (near edge 90)
  ;; is not, and nearer's centre 96 is nearer the origin's 50 than 103.
  (let* ((style (test-style :inner-border (make-ring :width 2)))
         (origin (rect 0 0 100 100))
         (overlapping (focus-stop 'overlapping 'overlapping (rect 98 0 10 100)))
         (nearer (focus-stop 'nearer 'nearer (rect 90 0 12 100))))
    (is (= 2 (orrery.model::overlap-allowance style)))
    (is (eq overlapping (step-towards (list overlapping nearer) origin :right style)))
    (is (eq nearer (step-towards (list overlapping nearer) origin :right nil)))))

(test a-strip-stop-answers-its-container-as-folded
  (let* ((plan (barred-plan *fold-beside-an-open-child* :history '(a c)))
         (folded (second (lineage (plan-tree plan) 'c))))
    (multiple-value-bind (answer container)
        (plan-neighbour plan '(a) :bottom :into-folds t)
      (is (eq 'c answer) "the strip below a names c")
      (is (eq folded container) "and its container"))
    (multiple-value-bind (answer container)
        (plan-neighbour plan '(d) :top :into-folds t)
      (is (eq 'c answer) "the strip above d names c")
      (is (eq folded container) "and the same container"))
    (multiple-value-bind (answer container)
        (plan-neighbour plan '(c) :top :into-folds t)
      (is (eq 'a answer) "the open child a is a window stop")
      (is (null container) "a window stop has no folded container"))))

(test a-containers-window-is-its-most-recent-owned-open-one
  (let* ((tree (stamped '(share-h () a (tabbed () b c d))))
         (container (second (lineage tree 'c))))
    (is (eq 'a (subject-window 'a '(b c) '(c b)))
        "a window subject answers itself whatever OWNED and HISTORY say")
    (is (eq 'c (subject-window container '(b c d) '(c b d)))
        "the most recent of its open windows that OWNED holds")
    (is (eq 'd (subject-window container '(b d) '(c d b)))
        "the most recent in HISTORY is not owned: the next owned one")
    (is (eq 'b (subject-window container '(d b) '()))
        "empty HISTORY answers the first owned in tree order")
    (let* ((marked (tree-set-marks tree 'c (constantly '(:minimised :on))))
           (marked-container (second (lineage marked 'c))))
      (is (eq 'd (subject-window marked-container '(b c d) '(c d b)))
          "a window minimised in its own right is skipped even if most recent"))))

(test a-container-with-every-window-minimised-has-no-window
  (let* ((tree (stamped '(share-h () a (tabbed () b c))))
         (container (second (lineage tree 'b)))
         (closed (tree-set-marks
                  (tree-set-marks tree 'b (constantly '(:minimised :on)))
                  'c (constantly '(:minimised :on))))
         (closed-container (second (lineage closed 'b)))
         (minimised-tree (tree-set-marks tree container
                                         (constantly '(:minimised :on))))
         (minimised-container (second (lineage minimised-tree 'b))))
    (is (null (subject-window closed-container '(b c) '(c b)))
        "every window under the container is minimised in its own right")
    (is (null (subject-window container '(a) '(a)))
        "OWNED holds none of its windows")
    (is (eq 'c (subject-window minimised-container '(b c) '(c b)))
        "the container's own minimised mark leaves its open windows")))
