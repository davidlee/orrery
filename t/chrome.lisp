;;;; Desired chrome: chrome items, ring strips and tab bars.

(in-package #:orrery/tests)

(def-suite* chrome :in :unit)

;;; Helpers. Plans are built from literals; a window reports its planned size
;;; unless a test says the client took another.

(defun placed-plan (style &rest entries)
  "A plan under STYLE of ENTRIES, window literals (window x y width height
[:hidden])."
  (plan-from-literal (list :windows entries :style style)))

(test plan-from-literal-gives-the-nth-container-entry-the-id-n
  (let ((plan (plan-from-literal '(:containers ((overlay 0 0 10 10 :active a)
                                                (share-h 0 0 10 10 :active b)
                                                (tabbed 0 0 10 10 :active c))))))
    (is (equal '(1 2 3) (mapcar (lambda (entry)
                                  (container-id (container-entry-container entry)))
                                (plan-containers plan))))))

(defun strips-of (plan &key focused reports)
  "The ring strips of PLAN with FOCUSED focused, each window of REPORTS
\((window width height) ...) having taken that size."
  (chrome-of-kind :ring (desired-chrome plan (apply #'reported-sizes plan reports)
                                        #'title-of focused nil)))

(defun strip-picture (plan window edge &key focused)
  "The picture of the ring strip of WINDOW at EDGE in PLAN."
  (chrome-item-picture
   (find (list :ring window edge) (strips-of plan :focused focused)
         :key #'chrome-item-key :test #'equal)))

(defun one-ring-plan (&rest entries)
  "A plan of ENTRIES under one ring 2 wide: focused #xff0000ff, unfocused
#x00ff00ff."
  (apply #'placed-plan (test-style :rings '((2 #xff0000ff #x00ff00ff)))
         entries))

;;; Sizes, origins and pictures

(test one-ring-gives-four-strips
  ;; T = 2 around (10 20 100 50): the strips are planned at top (8 18 104 2),
  ;; bottom (8 70 104 2), left (8 20 2 50) and right (110 20 2 50). The window
  ;; sits where it was proposed, (10 20), so each origin is planned - (10 20).
  (is-chrome
   '(((:ring a :top) (:screen 8 18) 104 2 ((:fill 0 0 104 2 #x00ff00ff)))
     ((:ring a :bottom) (:screen 8 70) 104 2
      ((:fill 0 0 104 2 #x00ff00ff)))
     ((:ring a :left) (:screen 8 20) 2 50 ((:fill 0 0 2 50 #x00ff00ff)))
     ((:ring a :right) (:screen 110 20) 2 50 ((:fill 0 0 2 50 #x00ff00ff))))
   (strips-of (one-ring-plan '(a 10 20 100 50)))))

(test strips-come-in-plan-order-then-top-bottom-left-right
  (let ((plan (one-ring-plan '(b 200 20 100 50) '(a 10 20 100 50))))
    (is (equal '((:ring b :top) (:ring b :bottom) (:ring b :left)
                 (:ring b :right) (:ring a :top) (:ring a :bottom)
                 (:ring a :left) (:ring a :right))
               (mapcar #'chrome-item-key (strips-of plan))))))

(test two-rings-give-a-run-and-legs-per-ring
  ;; rings 1 (#x112233ff) and 2 (#x445566ff), T = 3 around (10 20 100 50):
  ;; the outer ring crosses the top and bottom strips as a run and two legs,
  ;; because those strips own the corners.
  (let ((plan (placed-plan (test-style :rings '((1 #xaa0000ff #x112233ff)
                                                (2 #x00bb00ff #x445566ff)))
                           '(a 10 20 100 50))))
    (is-chrome
     '(((:ring a :top) (:screen 7 17) 106 3
        ((:fill 2 2 102 1 #x112233ff) (:fill 0 0 106 2 #x445566ff)
         (:fill 0 2 2 1 #x445566ff) (:fill 104 2 2 1 #x445566ff)))
       ((:ring a :bottom) (:screen 7 70) 106 3
        ((:fill 2 0 102 1 #x112233ff) (:fill 0 1 106 2 #x445566ff)
         (:fill 0 0 2 1 #x445566ff) (:fill 104 0 2 1 #x445566ff)))
       ((:ring a :left) (:screen 7 20) 3 50
        ((:fill 2 0 1 50 #x112233ff) (:fill 0 0 2 50 #x445566ff)))
       ((:ring a :right) (:screen 110 20) 3 50
        ((:fill 0 0 1 50 #x112233ff) (:fill 1 0 2 50 #x445566ff))))
     (strips-of plan))))

(test three-rings-step-outwards-by-the-widths-inside-them
  ;; widths 1, 2, 3: T = 6, the strips 112 wide (top, bottom) or 6 wide.
  (let ((plan (placed-plan (test-style :rings '((1 0 #x110000ff)
                                                (2 0 #x220000ff)
                                                (3 0 #x330000ff)))
                           '(a 10 20 100 50))))
    (is (equal '((:fill 5 5 102 1 #x110000ff)
                 (:fill 3 3 106 2 #x220000ff) (:fill 3 5 2 1 #x220000ff)
                 (:fill 107 5 2 1 #x220000ff)
                 (:fill 0 0 112 3 #x330000ff) (:fill 0 3 3 3 #x330000ff)
                 (:fill 109 3 3 3 #x330000ff))
               (strip-picture plan 'a :top)))
    (is (equal '((:fill 5 0 1 50 #x110000ff) (:fill 3 0 2 50 #x220000ff)
                 (:fill 0 0 3 50 #x330000ff))
               (strip-picture plan 'a :left)))
    (is (equal '((:fill 0 0 1 50 #x110000ff) (:fill 1 0 2 50 #x220000ff)
                 (:fill 3 0 3 50 #x330000ff))
               (strip-picture plan 'a :right)))
    (is (equal '((:fill 5 0 102 1 #x110000ff)
                 (:fill 3 1 106 2 #x220000ff) (:fill 3 0 2 1 #x220000ff)
                 (:fill 107 0 2 1 #x220000ff)
                 (:fill 0 3 112 3 #x330000ff) (:fill 0 0 3 3 #x330000ff)
                 (:fill 109 0 3 3 #x330000ff))
               (strip-picture plan 'a :bottom)))))

;;; Colour

(test the-focused-window-takes-the-focused-colours
  (let ((plan (one-ring-plan '(a 10 20 100 50) '(b 200 20 100 50))))
    (flet ((top-colour (window focused)
             (sixth (first (strip-picture plan window :top
                                                       :focused focused))))
           (left-colour (window focused)
             (sixth (first (strip-picture plan window :left
                                                       :focused focused)))))
      (is (= #xff0000ff (top-colour 'a 'a)))
      (is (= #x00ff00ff (top-colour 'b 'a)))
      (is (= #xff0000ff (left-colour 'a 'a)))
      (is (= #xff0000ff (top-colour 'b 'b)))
      (is (= #x00ff00ff (top-colour 'a 'b)))
      ;; nobody, or a window not in the plan: all unfocused
      (is (= #x00ff00ff (top-colour 'a nil)))
      (is (= #x00ff00ff (top-colour 'b nil)))
      (is (= #x00ff00ff (top-colour 'a 'other))))))

;;; No step

(defun gapped-style ()
  "Rings 1 (opaque), 2 (transparent when unfocused), 0 wide, 3 (opaque): T = 6;
distances 0, 1, 3 and 3."
  (test-style :rings (list (make-ring :width 1 :focused #xaa0000ff
                                      :unfocused #x110000ff)
                           (make-ring :width 2 :focused #xbb0000ff
                                      :unfocused #x22222200)
                           (make-ring :width 0 :focused #xcc0000ff
                                      :unfocused #x330000ff)
                           (make-ring :width 3 :focused #xdd0000ff
                                      :unfocused #x440000ff))))

(test transparent-and-zero-width-rings-give-no-step
  ;; the outer ring still lies 3 out: the zero-width ring adds nothing to the
  ;; distance and the transparent one adds its 2
  (let ((plan (placed-plan (gapped-style) '(a 10 20 100 50))))
    (is (equal '((:fill 5 5 102 1 #x110000ff)
                 (:fill 0 0 112 3 #x440000ff) (:fill 0 3 3 3 #x440000ff)
                 (:fill 109 3 3 3 #x440000ff))
               (strip-picture plan 'a :top)))
    (is (equal '((:fill 5 0 1 50 #x110000ff) (:fill 0 0 3 50 #x440000ff))
               (strip-picture plan 'a :left)))
    ;; focused, the ring has an opaque colour and steps in; only the zero
    ;; width ring is still without
    (is (equal '((:fill 5 5 102 1 #xaa0000ff)
                 (:fill 3 3 106 2 #xbb0000ff) (:fill 3 5 2 1 #xbb0000ff)
                 (:fill 107 5 2 1 #xbb0000ff)
                 (:fill 0 0 112 3 #xdd0000ff) (:fill 0 3 3 3 #xdd0000ff)
                 (:fill 109 3 3 3 #xdd0000ff))
               (strip-picture plan 'a :top :focused 'a)))))

(test a-strip-whose-rings-give-no-step-is-still-a-strip-with-no-picture
  (let ((plan (placed-plan (test-style :rings '((2 #xff0000ff #x00ff0000)))
                           '(a 10 20 100 50))))
    (is-chrome
     '(((:ring a :top) (:screen 8 18) 104 2 ())
       ((:ring a :bottom) (:screen 8 70) 104 2 ())
       ((:ring a :left) (:screen 8 20) 2 50 ())
       ((:ring a :right) (:screen 110 20) 2 50 ()))
     (strips-of plan))))

;;; The focus ring

(defun focus-ringed-style ()
  "Reserved rings 1 and 2 (R = 3) and an unreserved focus ring 3 wide that is
transparent unfocused."
  (test-style :rings '((1 #xa1a1a1ff #x111111ff) (2 #xa2a2a2ff #x222222ff)
                       (3 #xffcc00ff #x00000000 nil))))

(test the-focus-ring-draws-only-for-the-focused-window-outside-the-border-box
  ;; in (share-h () a b) over 0 0 1000 600, a's window rect is (3 3 494 594)
  ;; and its border box (0 0 500 600). T = 6: the top strip is planned at
  ;; (-3 -3 506 6), the left at (-3 3 6 594), the right at (497 3 6 594).
  (let* ((style (focus-ringed-style))
         (plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                 :style style)))
    (is (equal '(0 0 500 600) (border-box-form plan 'a style)))
    ;; unfocused: reserved rings only
    (is (equal '((:fill 5 5 496 1 #x111111ff)
                 (:fill 3 3 500 2 #x222222ff) (:fill 3 5 2 1 #x222222ff)
                 (:fill 501 5 2 1 #x222222ff))
               (strip-picture plan 'a :top)))
    ;; focused: the focus ring too, its fills on screen y -3 to 0 (top), x -3
    ;; to 0 (left) and x 500 to 503 (right): outside the border box
    (is (equal '((:fill 5 5 496 1 #xa1a1a1ff)
                 (:fill 3 3 500 2 #xa2a2a2ff) (:fill 3 5 2 1 #xa2a2a2ff)
                 (:fill 501 5 2 1 #xa2a2a2ff)
                 (:fill 0 0 506 3 #xffcc00ff) (:fill 0 3 3 3 #xffcc00ff)
                 (:fill 503 3 3 3 #xffcc00ff))
               (strip-picture plan 'a :top :focused 'a)))
    (is (equal '((:fill 5 0 1 594 #xa1a1a1ff) (:fill 3 0 2 594 #xa2a2a2ff)
                 (:fill 0 0 3 594 #xffcc00ff))
               (strip-picture plan 'a :left :focused 'a)))
    (is (equal '((:fill 0 0 1 594 #xa1a1a1ff) (:fill 1 0 2 594 #xa2a2a2ff)
                 (:fill 3 0 3 594 #xffcc00ff))
               (strip-picture plan 'a :right :focused 'a)))
    ;; the other window is unfocused: no focus step
    (is (= 4 (length (strip-picture plan 'b :top :focused 'a))))))

;;; Which windows have strips

(test a-hidden-window-with-no-bar-of-its-own-has-no-strips
  ;; RV-113 F-1: a ring frames an item the picture shows. A hidden placement
  ;; that draws no bar of its own shows nothing, so it has no strips at all.
  (is (null (strips-of (one-ring-plan '(a 10 20 100 50 :hidden))))))

(test a-window-without-area-has-no-strips
  (is (null (strips-of (one-ring-plan '(a 10 20 0 50)))))
  (is (null (strips-of (one-ring-plan '(a 10 20 100 0)))))
  ;; only the window with area is dressed
  (is (equal '((:ring b :top) (:ring b :bottom) (:ring b :left)
               (:ring b :right))
             (mapcar #'chrome-item-key
                     (strips-of (one-ring-plan '(a 10 20 0 50)
                                               '(b 10 20 100 50)))))))

(test no-ring-width-means-no-strips
  (is (null (strips-of (placed-plan (test-style) '(a 10 20 100 50)))))
  (is (null (strips-of
             (placed-plan (test-style :rings '((0 #xff0000ff #x00ff00ff)))
                          '(a 10 20 100 50))))))

(test the-empty-plan-has-no-strips
  (is (null (strips-of (make-plan))))
  (is (null (strips-of (make-plan) :focused 'a))))

;;; The ring goes where the item is, not where the client sits (DEC-242)

(test a-ring-strip-keeps-its-place-whatever-size-the-client-took
  ;; One ring 2 wide on the item (10 20 100 50): the strips are planned at top
  ;; (8 18 104 2), bottom (8 70 104 2), left (8 20 2 50) and right (110 20 2 50).
  ;; A ring is screen chrome, so those are its origins whether the client took
  ;; the space proposed, took less and was aligned inside it, or drew past it
  ;; and was clipped back: the frame stays on the item.
  (let ((place '((:screen 8 18) (:screen 8 70) (:screen 8 20) (:screen 110 20))))
    (dolist (reports '(nil ((a 100 50)) ((a 91 41)) ((a 90 40)) ((a 91 40))
                       ((a 120 60)) ((a 100 90))))
      (let ((plan (one-ring-plan '(a 10 20 100 50))))
        (is (equal place
                   (mapcar #'chrome-item-origin
                           (if reports
                               (strips-of plan :reports reports)
                               (strips-of plan))))
            "~S" reports)))))

(test a-folded-window-keeps-the-strips-of-its-own-shown-bar
  ;; a folded window's client is not drawn, but its strip is a bar that shows,
  ;; so its ring frames the strip's item (RV-113 F-1; DEC-242).
  (let ((plan (barred-plan '(accordion () a b) :history '(b))))
    (is (equal '((:ring a :top) (:ring a :bottom) (:ring a :left)
                 (:ring a :right))
               (loop for strip in (strips-of plan :focused 'b)
                     for key = (chrome-item-key strip)
                     when (eq 'a (chrome-key-window key)) collect key)))))

(test a-larger-client-is-ringed-where-it-is-placed
  ;; A client that will not shrink below its own minimum draws past its
  ;; placement, and render clips it back to the placement: so the ring goes
  ;; round the space proposed, not the pixel the client kept. One axis wider
  ;; alone gives the same box: the ring does not read the client's size at all.
  (dolist (report '((120 60) (100 90) (120 90)))
    (let* ((plan (one-ring-plan '(a 10 20 100 50)))
           (strips (strips-of plan :reports (list (cons 'a report)))))
      (is (equal '(104 104 2 50)
                 (list (chrome-item-width (first strips))
                       (chrome-item-width (second strips))
                       (chrome-item-width (third strips))
                       (chrome-item-height (third strips))))
          "the top and bottom strips span the placement, the left its height")
      (is (equal '(2 50)
                 (list (chrome-item-width (fourth strips))
                       (chrome-item-height (fourth strips))))
          "and its right strip runs down it")
      (is (equal '(:top :bottom :left :right)
                 (mapcar (lambda (item) (third (chrome-item-key item))) strips))))))

;;; The style is the plan's

(test ring-strips-read-the-plans-style-not-the-global-one
  (let ((dressed (let ((*style* (test-style)))
                   (strips-of (placed-plan (ringed-style)
                                           '(a 10 20 100 50)))))
        (bare (let ((*style* (ringed-style)))
                (strips-of (placed-plan (test-style) '(a 10 20 100 50))))))
    (is (= 4 (length dressed)))
    (is (null bare))))

;;; The literals themselves

(test chrome-literal-reads-an-item-as-a-form
  (let ((item (make-chrome-item :key '(:ring a :top)
                                :origin '(:screen 8 18)
                                :width 104 :height 2
                                :picture '((:fill 0 0 104 2 255)))))
    (is (equal '(((:ring a :top) (:screen 8 18) 104 2
                  ((:fill 0 0 104 2 255))))
               (chrome-literal (list item))))
    (is-chrome (chrome-literal (list item)) (list item))
    ;; two items built alike read as equal forms (EQUAL on the structs
    ;; themselves would compare identity)
    (is (equal (chrome-item-form item)
               (chrome-item-form
                (make-chrome-item :key '(:ring a :top)
                                  :origin '(:screen 8 18)
                                  :width 104 :height 2
                                  :picture '((:fill 0 0 104 2 255))))))))

(test is-chrome-reports-the-first-difference
  (let* ((top (make-chrome-item :key '(:ring a :top) :origin '(:screen 8 18)
                                :width 4 :height 1 :picture '()))
         (left (make-chrome-item :key '(:ring a :left) :origin '(:screen 8 18)
                                 :width 1 :height 4 :picture '()))
         (forms (chrome-literal (list top left))))
    (is (null (chrome-difference forms (list top left))))
    ;; a differing second item: index, its key, the expected and actual forms
    (is (equal (list 1 '(:ring a :left) (second forms)
                     '((:ring a :left) (:screen 8 18) 2 4 ()))
               (chrome-difference forms
                                  (list top (make-chrome-item
                                             :key '(:ring a :left)
                                             :origin '(:screen 8 18)
                                             :width 2 :height 4
                                             :picture '())))))
    ;; a missing item, and an extra one
    (is (equal (list 1 '(:ring a :left) (second forms) nil)
               (chrome-difference forms (list top))))
    (is (equal (list 2 '(:ring a :left) nil (second forms))
               (chrome-difference (list (first forms) (second forms))
                                  (list top left left))))))

;;; Tab bars. One style throughout: gap 10 (shares 5 and 5), rings 1 and 2, bars
;;; 20 high, "Sans" 10 (text inset 5). A bar is its reserve: full tile width,
;;; bar height, with a 1px border inside its box in the style's :bar-border,
;;; drawn last; its tabs, too, are parted by a 1px line in that same colour.
;;; Colours, focused / unfocused: ring 1 #xa1a1a1ff / #x111111ff, ring 2
;;; #xa2a2a2ff / #x222222ff. Tabs, (fill text): focused (#xfa0000ff #xfb0000ff),
;;; active (#x00a000ff #x00b000ff), inactive (#x0000a0ff #x0000b0ff).

(defun title-of (window)
  "The label of WINDOW: \"title of \" and its name."
  (format nil "title of ~(~A~)" window))

(defun bars-of (plan &key focused (label-of #'title-of) cell)
  "The tab bars of PLAN with FOCUSED focused, drawn from CELL."
  (chrome-of-kind :bar (desired-chrome plan (reported-sizes plan) label-of
                                       focused nil :cell cell)))

(defun bar-keys (plan)
  "The chrome keys of the tab bars of PLAN, in plan order."
  (mapcar #'chrome-item-key (bars-of plan)))

(defun container-ids (plan)
  "The id of the container of each container entry of PLAN, in plan order."
  (mapcar (lambda (entry) (container-id (container-entry-container entry)))
          (plan-containers plan)))

(defun edited-trees (form edit)
  "(values TREE EDITED): the stamped tree of the literal FORM, and EDIT, a
function of the tree, applied to it and stamped with the same minter, as a cell
does."
  (let* ((mint (counting-minter))
         (tree (stamped form mint)))
    (values tree (stamp-ids (funcall edit tree) mint))))

(defun bar-picture (plan n &key focused)
  "The picture of the Nth tab bar of PLAN."
  (chrome-item-picture (nth n (bars-of plan :focused focused))))

(defun tab-steps (plan &key focused (bar 0) (label-of #'title-of))
  "The tab steps of the bar BAR of PLAN: separators, fills, texts, without the
ring fills. A bar is focused when its subject is FOCUSED or holds it."
  (let ((placed (nth bar (placed-bars plan))))
    (bar-tab-steps placed plan label-of
                   (orrery.model::bar-holds-p (placed-bar-bar placed) focused))))

(defun tab-texts (plan bar)
  "The strings of the :text steps of the bar BAR of PLAN."
  (loop for step in (bar-picture plan bar)
        when (eq :text (first step)) collect (second step)))

(defun chrome-geometry (items)
  "ITEMS as (key origin width height) forms, without their pictures."
  (mapcar (lambda (form) (subseq form 0 4)) (chrome-literal items)))

(defun rows-covered (rects column)
  "The sorted screen rows that some rect of RECTS, (x y width height), covers
in COLUMN."
  (sort (remove-duplicates
         (loop for (x y width height) in rects
               when (and (<= x column) (< column (+ x width)))
                 append (loop for row from y below (+ y height)
                              collect row)))
        #'<))

;;; The worked example (design § Desired chrome): area 1000 x 600, gap 10,
;;; rings 1 and 2, bar height 20, a focused.

(defparameter *worked-tree* '(tabbed () (share-h () a b) c))

(test worked-example-tab-bar-and-strips-value-for-value
  ;; The root tabbed's reserve is (0 0 1000 20): its tile's top band, at the
  ;; tile's full width. A bar paints that reserve, so the bar is (0 0) 1000 x
  ;; 20, 20 being the style's bar height. Its two tabs share the whole width.
  ;; The border, 1px inside the box in the style's :bar-border, set to
  ;; #x888888ff here so the picture shows the design's three parts (fill, label,
  ;; border), is drawn last and adds no size. c is hidden by the active tab, so it
  ;; has no strips. The bar ends at y 28, where both rings' first rows are.
  (let* ((style (barred-style :bar-border #x888888ff))
         (plan (barred-plan *worked-tree* :style style)))
    (is (equal '((8 8 984 20) nil) (reserve-form plan)))
    (is (equal '(5 28 490 567) (border-box-form plan 'a style)))
    (is (equal '(505 28 490 567) (border-box-form plan 'b style)))
    (is (equal '(5 25 990 570) (border-box-form plan 'c style)))
    ;; The bar shares the root's inset box (8 8 984 584): its reserve is
    ;; (8 8 984 20). Tabs, two children: spans floor(k * 984 / 2) = [0 492) and
    ;; [492 984). Tab 0 is the active child (no history names one) and holds the
    ;; focus (a is in it), so it takes tab-focused; tab 1 takes tab-inactive.
    ;; Text is inset floor(10 / 2) = 5 each side. Tab 1 gives its first column,
    ;; x 492, to the 1px separator in the bar border colour #x888888ff, so its
    ;; face starts at 493 and is 491 wide. Then the border over all of it: top
    ;; row 984 x 1 at y 0, left column 1 x 18 from y 1, bottom row 984 x 1 at
    ;; y 19, right column 1 x 18 at x 983.
    (is-chrome
     '(((:bar 1) (:screen 8 8) 984 20
        ((:fill 0 0 492 20 #xfa0000ff)
         (:text "title of a +1" 5 0 482 20 #xfb0000ff "Sans" 10)
         (:fill 492 0 1 20 #x888888ff) (:fill 493 0 491 20 #x0000a0ff)
         (:text "title of c" 498 0 481 20 #x0000b0ff "Sans" 10)
         (:fill 0 0 984 1 #x888888ff) (:fill 0 1 1 18 #x888888ff)
         (:fill 0 19 984 1 #x888888ff) (:fill 983 1 1 18 #x888888ff))))
     (bars-of plan :focused 'a))
    ;; With no border set, each shown item's strips frame its placement with the
    ;; three ring pixels: a's in the focused colours, b's in the unfocused.
    (is-chrome
     '(((:ring a :top) (:screen 5 28) 490 3
        ((:fill 2 2 486 1 #xa1a1a1ff) (:fill 0 0 490 2 #xa2a2a2ff)
         (:fill 0 2 2 1 #xa2a2a2ff) (:fill 488 2 2 1 #xa2a2a2ff)))
       ((:ring a :bottom) (:screen 5 592) 490 3
        ((:fill 2 0 486 1 #xa1a1a1ff) (:fill 0 1 490 2 #xa2a2a2ff)
         (:fill 0 0 2 1 #xa2a2a2ff) (:fill 488 0 2 1 #xa2a2a2ff)))
       ((:ring a :left) (:screen 5 31) 3 561
        ((:fill 2 0 1 561 #xa1a1a1ff) (:fill 0 0 2 561 #xa2a2a2ff)))
       ((:ring a :right) (:screen 492 31) 3 561
        ((:fill 0 0 1 561 #xa1a1a1ff) (:fill 1 0 2 561 #xa2a2a2ff)))
       ((:ring b :top) (:screen 505 28) 490 3
        ((:fill 2 2 486 1 #x111111ff) (:fill 0 0 490 2 #x222222ff)
         (:fill 0 2 2 1 #x222222ff) (:fill 488 2 2 1 #x222222ff)))
       ((:ring b :bottom) (:screen 505 592) 490 3
        ((:fill 2 0 486 1 #x111111ff) (:fill 0 1 490 2 #x222222ff)
         (:fill 0 0 2 1 #x222222ff) (:fill 488 0 2 1 #x222222ff)))
       ((:ring b :left) (:screen 505 31) 3 561
        ((:fill 2 0 1 561 #x111111ff) (:fill 0 0 2 561 #x222222ff)))
       ((:ring b :right) (:screen 992 31) 3 561
        ((:fill 0 0 1 561 #x111111ff) (:fill 1 0 2 561 #x222222ff))))
     (strips-of plan :focused 'a))))

(test worked-example-outline-is-continuous-on-the-left-edge
  ;; columns 5 and 6, the band of the ring left of a's item, whose left edge is
  ;; x 8: the bar now lies inside the inset box, from (8 8), so columns 5 and 6
  ;; are outside it. The first chrome that reaches them is a's top strip
  ;; (5 28 490 3), rows 28 to 30, then a's left strip (5 31 3 561), rows 31 to
  ;; 591, and a's bottom strip rows 592 to 594. The band is continuous from row
  ;; 28 through the ring's last row 594, with no gap share between them.
  (let* ((plan (barred-plan *worked-tree*))
         (rects (loop for item in (visible-chrome
                                   plan (desired-chrome
                                         plan (reported-sizes plan)
                                         #'title-of 'a nil))
                      append (screen-fill-rects plan item)))
         (rows (loop for row from 28 to 594 collect row)))
    (is (equal rows (rows-covered rects 5)))
    (is (equal rows (rows-covered rects 6)))))

;;; Nested bars

(test a-nested-bar-lies-a-ring-below-the-outer-bar
  ;; c is in a tabbed container and the active child (history c). The outer bar
  ;; is the root's inset box's top band, (8 8 984 20). The inner one starts a
  ;; reserved ring's width, 3, below it, with no gap share, and drops by nothing.
  (let* ((style (barred-style))
         (plan (barred-plan '(tabbed () (share-h () a b) (tabbed () c d))
                            :history '(c) :style style)))
    (is (equal '((8 8 984 20) nil (8 31 984 20)) (reserve-form plan)))
    (is (equal '(8 51 984 541) (window-item-form plan 'c)))
    (is (equal '(8 31 484 561) (window-item-form plan 'a)))
    ;; Both bars are focused (c is in both). Each holds two tabs sharing its
    ;; width, spans [0 500) and [500 1000); text is inset floor(10 / 2) = 5 and
    ;; fills the bar's height. The outer bar's tab 0 is the share-h, inactive;
    ;; its tab 1 the inner container, active and focused. The inner bar's tab 0
    ;; is c, active and focused; its tab 1 d, inactive. No border is drawn, so
    ;; no separator parts them either: the style's :bar-border is 0.
    (is-chrome
     '(((:bar 1) (:screen 8 8) 984 20
        ((:fill 0 0 492 20 #x0000a0ff)
         (:text "title of a +1" 5 0 482 20 #x0000b0ff "Sans" 10)
         (:fill 492 0 492 20 #xfa0000ff)
         (:text "title of c +1" 497 0 482 20 #xfb0000ff "Sans" 10)))
       ((:bar 3) (:screen 8 31) 984 20
        ((:fill 0 0 492 20 #xfa0000ff)
         (:text "title of c" 5 0 482 20 #xfb0000ff "Sans" 10)
         (:fill 492 0 492 20 #x0000a0ff)
         (:text "title of d" 497 0 482 20 #x0000b0ff "Sans" 10))))
     (bars-of plan :focused 'c))
    ;; c's top strip is (-3 17 1006 3), directly outside its own bar.
    ;; It paints two outer rows and one inner row, with the outer legs on the
    ;; inner row's sides. a is hidden and has no ring.
    (is (equal '((:fill 2 2 986 1 #xa1a1a1ff) (:fill 0 0 990 2 #xa2a2a2ff)
                 (:fill 0 2 2 1 #xa2a2a2ff) (:fill 988 2 2 1 #xa2a2a2ff))
               (strip-picture plan 'c :top :focused 'c)))
    (is (notany (lambda (strip) (eq 'a (chrome-key-window (chrome-item-key strip))))
                (strips-of plan :focused 'c))
        "a is hidden by the active tab, so it has no strips")))

;;; Giving way is for descendants that a bar holding them reaches below. A bar
;;; is flush with its tile, so its seam is the first row after its box, and the
;;; item a container hands down begins at that seam or below it: no bar cuts a
;;; descendant's rings. What the seam leaves is the gap share and the ring's
;;; width, the inset the rings paint over.

(test a-window-below-abutting-bars-keeps-its-rings-whole
  ;; The inner 1px tab bar starts a ring's width below the outer 20px bar, and
  ;; b's ring frames it as well.
  (let* ((style (barred-style))
         (plan (barred-plan *dropped-bar-tree* :history '(b) :style style))
         (bars (orrery.model::placed-bars plan)))
    (is (equal '(((:bar 1) (:screen 8 8) 984 20)
                 ((:bar 2) (:screen 8 31) 984 1))
               (chrome-geometry (bars-of plan))))
    (is (equal '(0 0) (mapcar #'orrery.model::placed-bar-drop bars))
        "both bars keep the rows their reserves give them")
    (is (equal '(8 32 984 560) (window-item-form plan 'b)))
    (is (equal '((:fill 2 2 986 1 #x111111ff) (:fill 0 0 990 2 #x222222ff)
                 (:fill 0 2 2 1 #x222222ff) (:fill 988 2 2 1 #x222222ff))
               (strip-picture plan 'b :top)))
    (is (equal '(((:ring b :top) (:screen 5 28) 990 3))
               (chrome-geometry (list (first (strips-of plan)))))
        "the top ring fills the room between the two bars")
    ;; and no two fills of different visible items share a pixel
    (is (null (fill-overlap-defect
               plan
               (visible-chrome
                plan (desired-chrome plan (reported-sizes plan)
                                     #'title-of nil nil)))))))

(test nested-bars-and-a-direct-tab-pane-stack-with-no-gap
  ;; Both tab bars abut and b's client starts immediately below the inner
  ;; bar at y 21. The ring frames that bar, leaving the client seam clear.
  (let* ((plan (barred-plan *dropped-bar-tree* :history '(b)
                            :style (flat-barred-style)))
         (chrome (desired-chrome plan (reported-sizes plan) #'title-of nil nil))
         (rects (loop for item in (visible-chrome plan chrome)
                      append (screen-fill-rects plan item)))
         (rows (rows-covered rects 500)))
    (is (equal (loop for row from 0 to 20 collect row)
               (subseq rows 0 21))
        "the bars stack with no row between them unpainted")
    (is (= 21 (second (window-item-form plan 'b))))
    (is (not (member 21 rows)) "no chrome strip crosses the top client row")))

(test a-window-outside-the-bars-container-does-not-give-way
  ;; The tabbed pane is (0 0 500 600): its reserve (0 0 500 20), so its bar is
  ;; (0 0) 500 x 20 and its seam is row 20. a fills the pane at (0 20 500 580); c's item starts at (508 28 484 564).
  ;; c is outside the tabbed pane, so that bar cannot make it give way.
  (let* ((style (barred-style))
         (plan (barred-plan '(share-h () (tabbed () a b)
                              (share-v () (x 1) (c 29)))
                            :style style))
         (bars (orrery.model::placed-bars plan)))
    (is (equal '(nil (8 8 484 20) nil) (reserve-form plan)))
    (is (equal '(508 28 484 564) (window-item-form plan 'c)))
    (is (equal '(8 28 484 564) (window-item-form plan 'a)))
    (is (equal '(((:bar 2) (:screen 8 8) 484 20)) (chrome-geometry
                                                   (bars-of plan))))
    (is (= 28 (orrery.model::giving-way-edge 'a 19 bars)))
    (is (null (orrery.model::giving-way-edge 'c 19 bars)))
    ;; both top strips are whole: 4 fills, ring 1's run on row 2 and ring 2's
    ;; rows 0-1 with a leg at each flank
    (is (equal '((:fill 2 2 486 1 #x111111ff) (:fill 0 0 490 2 #x222222ff)
                 (:fill 0 2 2 1 #x222222ff) (:fill 488 2 2 1 #x222222ff))
               (strip-picture plan 'c :top)))
    (is (equal '((:fill 2 2 486 1 #x111111ff) (:fill 0 0 490 2 #x222222ff)
                 (:fill 0 2 2 1 #x222222ff) (:fill 488 2 2 1 #x222222ff))
               (strip-picture plan 'a :top)))))

(test a-descendant-window-off-the-seam-does-not-give-way
  ;; a share-v in the tabbed pane: the bar's lower edge, row 28, is above both
  ;; items, a's by its ring, so neither gives way and both top strips keep every row.
  (let* ((style (barred-style))
         (plan (barred-plan '(tabbed () (share-v () a b)) :style style)))
    (is (equal '(8 320 984 272) (window-item-form plan 'b)))
    (is (equal '(8 31 984 273) (window-item-form plan 'a)))
    (is (equal '((:fill 2 2 986 1 #x111111ff) (:fill 0 0 990 2 #x222222ff)
                 (:fill 0 2 2 1 #x222222ff) (:fill 988 2 2 1 #x222222ff))
               (strip-picture plan 'b :top)))
    (is (equal '((:fill 2 2 986 1 #x111111ff) (:fill 0 0 990 2 #x222222ff)
                 (:fill 0 2 2 1 #x222222ff) (:fill 988 2 2 1 #x222222ff))
               (strip-picture plan 'a :top)))))

;;; ISS-006's sliver (a's tile rounds to 1 px and takes no area): what follows it
;;; starts a row below the bar's seam, inside the gap share and the ring's
;;; width, the inset the rings paint over. No bar reaches it, so the ring is
;;; whole; and a nested bar there keeps its full height rather than dropping.

(test a-descendant-window-below-the-seam-keeps-its-top-ring
  ;; The bar is (0 0) 1000 x 20, its seam row 20. a's tile is (0 20 1000 1) and
  ;; takes no area; b's starts a row below the bar's lower edge, 28, and its
  ;; ring. Nothing gives way, so the top strip keeps all three rows.
  (let* ((style (barred-style))
         (plan (barred-plan *sliver-tile-tree* :style style)))
    (is (equal '(8 32 984 560) (window-item-form plan 'b)))
    (is (null (orrery.model::giving-way-edge 'b 29 (orrery.model::placed-bars plan))))
    (is (equal '((:fill 2 2 986 1 #x111111ff) (:fill 0 0 990 2 #x222222ff)
                 (:fill 0 2 2 1 #x222222ff) (:fill 988 2 2 1 #x222222ff))
               (strip-picture plan 'b :top)))))

(test a-nested-bar-below-the-seam-starts-in-the-next-row-and-keeps-its-height
  ;; The root bar is (0 0) 1000 x 20, its seam row 20, and a's 1-px tile takes
  ;; row 20 without painting it. The nested container's tile begins at row 21,
  ;; so its reserve (0 21 1000 20) is its bar's box exactly: (0 21) 1000 x 20,
  ;; the style's bar height, starting a row below the bar above and dropping by
  ;; nothing. The inner bar's two tabs share 1000: spans [0 500) and [500 1000),
  ;; the style draws no border, so no separator parts them and each face is its
  ;; span; text is inset 5. b is the active child and is focused (history b).
  (let ((plan (barred-plan '(tabbed () (share-v () (a 1)
                                       ((tabbed () b c) 999)))
                           :history '(b) :style (flat-barred-style))))
    (is (equal '((0 0 1000 20) nil (0 21 1000 20)) (reserve-form plan)))
    (is (equal '(((:bar 1) (:screen 0 0) 1000 20)
                 ((:bar 3) (:screen 0 21) 1000 20))
               (chrome-geometry (bars-of plan))))
    (is-chrome
     '(((:bar 3) (:screen 0 21) 1000 20
        ((:fill 0 0 500 20 #xfa0000ff)
         (:text "title of b" 5 0 490 20 #xfb0000ff "Sans" 10)
         (:fill 500 0 500 20 #x0000a0ff)
         (:text "title of c" 505 0 490 20 #x0000b0ff "Sans" 10))))
     (rest (bars-of plan :focused 'b)))))

(test a-bar-outside-the-earlier-bars-container-does-not-give-way
  ;; the first tabbed pane is (0 0 500 600): its reserve (0 0 500 20), its bar
  ;; (0 0) 500 x 20, its seam row 20. The second is the share-v's lower child:
  ;; x takes 1/30 of 600 = 20 rows, so that child's tile is (500 20 500 580),
  ;; its reserve (500 20 500 20) beginning on the seam of the bar above but
  ;; outside its container, so it keeps every row: (500 20) 500 x 20. Neither
  ;; bar has a ring inside it: a bar is a fill, its texts, then its border, and
  ;; the style draws no border.
  (let ((plan (barred-plan '(share-h () (tabbed () a)
                             (share-v () (x 1) ((tabbed () c) 29)))
                            :style (flat-barred-style))))
    (is (equal '(((:bar 2) (:screen 0 0) 500 20)
                 ((:bar 4) (:screen 500 20) 500 20))
               (chrome-geometry (bars-of plan))))
    (is (equal '((:fill 0 0 500 20 #x00a000ff)
                 (:text "title of a" 5 0 490 20 #x00b000ff "Sans" 10))
               (bar-picture plan 0)))
    (is (equal '((:fill 0 0 500 20 #x00a000ff)
                 (:text "title of c" 5 0 490 20 #x00b000ff "Sans" 10))
               (bar-picture plan 1)))))

;;; A float is the one item a bar outside it can reach below: it is placed by its
;;; box, not handed down by the container whose bar it sits over, so its first
;;; row can fall inside that bar's band. Then the bar cuts its ring.

(test a-bars-lower-edge-below-a-floats-first-row-cuts-its-top-ring
  ;; f is in the tabbed container and also floats at (1/10 1/60 1/5 1/6) of the
  ;; area, its tile (100 10 200 100). The container's bar is 20 high below the
  ;; gap share 5 and the ring 3, its seam row 28. f's float placement is the tile inset by the ring 3, (103 13 194 94):
  ;; first row 13, above the seam, so the bar holds f and reaches below its first row
  ;; (28 > 13) and the top strip gives way. That strip is planned (100 10 200 3), rows
  ;; 10 to 12, cut above row 28: it keeps nothing. Moved down to (1/10 1/24 ...) the
  ;; tile is (100 25 200 100) and the placement's first row 28 the seam itself, which no
  ;; bar reaches below: the strip, planned (100 25 200 3), then keeps all three rows.
  (labels ((plan (box)
             (evaluated-plan '(tabbed () (share-v () (f 1) (a 999)))
                             :area *wide-area* :style (barred-style)
                             :floating (list (list 'f box nil))))
           (float-rect (plan)
             (cdr (car (last (remove-if-not (lambda (entry) (eq 'f (car entry)))
                                            (plan-windows plan))))))
           (strip (plan)
             (find '(:ring f :top) (strips-of plan)
                   :key #'chrome-item-key :test #'equal)))
    (let ((cut (plan '(1/10 1/60 1/5 1/6))))
      (is (equal '(103 13 194 94) (rect-form (placement-rect (float-rect cut)))))
      (is (equal '(((:ring f :top) (:screen 100 10) 200 3))
                 (chrome-geometry (list (strip cut))))
          "the strip lies 3 outside the item: screen (100 10) 200 x 3")
      (is (null (chrome-item-picture (strip cut)))
          "a strip whose every row is above the bar's seam keeps none")
      (is (equal '((:fill 2 0 196 1 #x111111ff) (:fill 0 1 200 2 #x222222ff)
                   (:fill 0 0 2 1 #x222222ff) (:fill 198 0 2 1 #x222222ff))
                 (strip-picture cut 'f :bottom))
          "the strips below the seam are untouched"))
    (let ((touch (plan '(1/10 1/24 1/5 1/6))))
      (is (equal '(103 28 194 94) (rect-form (placement-rect (float-rect touch)))))
      (is (equal '((:fill 2 2 196 1 #x111111ff) (:fill 0 0 200 2 #x222222ff)
                   (:fill 0 2 2 1 #x222222ff) (:fill 198 2 2 1 #x222222ff))
                 (strip-picture touch 'f :top))
          "a first row on the seam gives way to nothing"))))

;;; A pane only as high as its reserve

(test a-bar-in-a-pane-as-high-as-its-reserve-stays-inside-its-container
  ;; the tabbed pane is (0 0 1000 20) — 1/30 of 600 — and its reserve is
  ;; (0 0 1000 20): the bar is the pane, its whole band at full width, with no
  ;; content below it. A bar takes no gap share and paints nothing past its
  ;; seam, row 20, so it fills the pane rather than insetting itself. Its two
  ;; tabs share 1000: spans [0 500) and [500 1000); the style draws no border,
  ;; so no separator parts them and each face is its span, with text inset 5
  ;; filling the bar's 20 rows. The sibling c's tile is (0 20 1000 580)
  ;; and its item (8 28 984 564), below the seam: its top strip is whole.
  (let ((plan (barred-plan '(share-v () ((tabbed () a b) 1) (c 29))
                           :style (flat-barred-style))))
    (is (equal '(nil (0 0 1000 20)) (reserve-form plan)))
    (is (equal '(0 20 1000 580) (window-item-form plan 'c)))
    (is-chrome
     '(((:bar 2) (:screen 0 0) 1000 20
        ((:fill 0 0 500 20 #x00a000ff)
         (:text "title of a" 5 0 490 20 #x00b000ff "Sans" 10)
         (:fill 500 0 500 20 #x0000a0ff)
         (:text "title of b" 505 0 490 20 #x0000b0ff "Sans" 10))))
     (bars-of plan))
    (is (null (strips-of plan))
        "the flat style draws no ring strips")))

;;; The bars a placement requests (SL-024): titles and folded strips

(defun request-plan (form-of-rule request &key containers history
                                            (layout #'share-v)
                                            (area *wide-area*)
                                            (style (barred-style)))
  "The plan of the tree FORM-OF-RULE builds around the rule symbol REQUESTED,
a rule laying its children out by LAYOUT and giving each leaf child a bar
request from (FUNCALL REQUEST), and each container child one too when
CONTAINERS."
  (with-rules ((requested))
    (with-rule-functions ((requested (requesting-bars
                                      layout request :containers containers)))
      (evaluated-plan (funcall form-of-rule requested)
                      :area area :history history :style style))))

(test a-title-on-a-leaf-is-a-bar-inside-its-bounds-and-above-the-clip
  ;; the whole 1000 x 600 tile, a title 10 high: the bar reserves the top 10
  ;; rows of the child's tile at its full width and is that band — (0 0) 1000 x
  ;; 10, one bar height — with its label inset 5 and no ring inside it. The
  ;; client below takes the content: (0 10 1000 590) inset by the gap share 5
  ;; and the ring 3, (8 18 984 574), so the bar ends at its seam, row 10, above
  ;; the client's first row and clear of the ring that frames them both.
  (let* ((plan (request-plan (lambda (rule) (list rule nil 'a))
                             (lambda () (title-request 10))))
         (bar (first (plan-bars plan))))
    (is (equal (rect-form (bar-reserve bar)) '(8 8 984 10)))
    (is (equal (rect-form (bar-bounds bar)) '(8 8 984 584))
        "a title's tile is the child's, not the container's")
    (is (equal (chrome-geometry (bars-of plan))
               '(((:bar :child a) (:screen 8 8) 984 10))))
    (is (equal (bar-picture plan 0)
               '((:fill 0 0 984 10 #x00f100ff)
                 (:text "title of a" 5 0 974 10 #x00f200ff "Sans" 10))))
    (is (equal (window-form plan 'a) '(8 18 984 574))
        "a window with a bar of its own is flush: the client fills the content")
    (is (equal '(8 8 984 584) (window-item-form plan 'a))
        "the item is the bar's tile: the client with the bar it owns")
    (is (<= (orrery.model::bar-lower-edge (first (orrery.model::placed-bars plan)))
            (second (window-form plan 'a)))
        "the bar ends at its seam, above the client's clip")))

(test a-folding-bar-keeps-the-key-its-title-had-and-never-the-tab-key
  (let ((title (request-plan (lambda (rule) (list rule nil 'a))
                             (lambda () (title-request 10))))
        (strip (request-plan (lambda (rule) (list rule nil 'a))
                             #'folded-request)))
    (is (equal (bar-keys title) '((:bar :child a))))
    (is (equal (bar-keys title) (bar-keys strip)))
    (is (equal (mapcar (lambda (bar) (rect-form (bar-reserve bar)))
                       (plan-bars strip))
               '((8 8 984 584)))
        "a folded strip is its whole box")
    (let* ((tabs (barred-plan '(tabbed () a b)))
           (tab-key (list :bar (first (container-ids tabs)))))
      (is (equal (bar-keys tabs) (list tab-key)))
      (is (not (equal (first (bar-keys title)) tab-key))))))

(test a-parents-title-and-a-nested-tab-bar-coexist-and-do-not-overlap
  ;; a rule placing a tabbed container in the whole tile and asking for a title
  ;; 10 high: the title reserves the tile's top 10 rows, (0 0 1000 10), and the
  ;; container gets the content below it, (0 10 1000 590), where its own reserve
  ;; (0 10 1000 20) begins on the title's seam: the two boxes meet at row 10 and
  ;; do not cross.
  (let ((plan (request-plan (lambda (rule) (list rule nil '(tabbed () a b)))
                            (lambda () (title-request 10))
                            :containers t)))
    (is (equal (chrome-geometry (bars-of plan))
               '(((:bar :child 2) (:screen 8 8) 984 10)
                 ((:bar 2) (:screen 8 21) 984 20))))))

(test folding-a-container-removes-its-nested-tab-bar-and-keeps-one-strip-each
  ;; side by side, both folded: a strip over the tabbed container's whole box
  ;; and one over c, and no tab bar inside the folded container
  (let* ((plan (request-plan (lambda (rule)
                               (list rule nil '(tabbed () a b) 'c))
                             #'folded-request :containers t
                             :layout #'share-h))
         (tabbed (second (container-ids plan))))
    (is (equal (bar-keys plan)
               (list (list :bar :child tabbed) '(:bar :child c))))
    (is (equal (mapcar (lambda (bar) (rect-form (bar-reserve bar)))
                       (plan-bars plan))
               '((8 8 484 584) (508 8 484 584))))))

(test a-folded-sibling-above-leaves-the-open-childs-rings-whole
  ;; a strip over the top half and an open child below asking for a title 10
  ;; high: the strip is a's whole box, (8 8 984 284), and b's title is its own
  ;; box's top band, (8 308 984 10), and keeps all ten rows, the strip's subject
  ;; being the sibling that does not hold b. b's rings frame its box from
  ;; outside: no bar cuts them.
  (with-rules ((asked))
    (with-rule-functions ((asked (lambda (children params rect active)
                                   (loop for child in children
                                         for placed in (funcall #'share-v
                                                                children params
                                                                rect active)
                                         collect (placement-with
                                                  placed
                                                  :request (if (eq (child-item child) 'a)
                                                               (folded-request)
                                                               (title-request 10)))))))
      (let ((plan (evaluated-plan (list asked nil 'a 'b)
                                  :area *wide-area* :style (barred-style))))
        (is (equal (chrome-geometry (bars-of plan))
                   '(((:bar :child a) (:screen 8 8) 984 284)
                     ((:bar :child b) (:screen 8 308) 984 10))))
        (is (equal '(8 308 984 284) (window-item-form plan 'b)))
        (is (equal '((:fill 2 2 986 1 #x111111ff) (:fill 0 0 990 2 #x222222ff)
                     (:fill 0 2 2 1 #x222222ff) (:fill 988 2 2 1 #x222222ff))
                   (strip-picture plan 'b :top)))))))

(test a-bar-box-with-no-area-draws-nothing
  (is (null (bars-of (request-plan (lambda (rule) (list rule nil 'a))
                                   (lambda () (title-request 0)))))))

(test a-bar-whose-lower-edge-touches-a-row-cuts-nothing-from-it
  ;; the tab bar's box is (0 0 1000 20), so its seam is row 20: an item whose
  ;; first painted row is 20 keeps it whole, one at 19 gives way to it
  (let* ((plan (barred-plan '(tabbed () a b) :history '(a)
                                     :style (flat-barred-style)))
         (bars (orrery.model::placed-bars plan)))
    (is (= 20 (orrery.model::bar-lower-edge (first bars))))
    (is (null (orrery.model::giving-way-edge 'a 20 bars)))
    (is (= 20 (orrery.model::giving-way-edge 'a 19 bars)))))

;;; Which containers get a bar

(test no-bar-for-a-reserve-without-area
  (is (null (bars-of (barred-plan '(tabbed () a b)
                                  :style (barred-style :bar-height 0)))))
  (is (null (bars-of (barred-plan '(tabbed (:bar-height 0) a b))))))

(test a-bars-key-is-bar-and-the-id-of-its-container
  (let* ((plan (barred-plan '(share-h () a (tabbed () b c))))
         (tabbed (container-entry-container (second (plan-containers plan)))))
    (is (container-id tabbed))
    (is (equal (list (list :bar (container-id tabbed))) (bar-keys plan)))))

(test bar-key-signals-on-nil-and-gives-bar-and-the-id-otherwise
  (signals type-error (orrery.model::bar-key nil))
  (is (equal '(:bar "k7") (orrery.model::bar-key "k7"))))

(test no-bar-for-a-hidden-container-and-the-visible-ones-key-is-its-id
  ;; overlay (no reserve) over two tabbed containers, each reserving
  ;; (0 0 1000 20); with the history c only the second is visible. The hidden
  ;; one comes first in the container entries and draws no bar. The visible
  ;; bar is its reserve, full tile width and bar height: 1000 x 20 at (0 0).
  (let* ((form '(overlay () (tabbed () a b) (tabbed () c d)))
         (tree (stamped form))
         (plan (barred-plan tree :history '(c)
                            :style (flat-barred-style)))
         (entries (plan-containers plan)))
    (is (equal '(t nil t) (mapcar #'container-entry-visible-p entries)))
    (is (equal '(nil nil (0 0 1000 20)) (reserve-form plan)))
    (is (equal (list (list :bar (third (container-ids plan)))) (bar-keys plan)))
    (is (equal '(((:bar 3) (:screen 0 0) 1000 20))
               (chrome-geometry (bars-of plan))))
    (is (equal '("title of c" "title of d") (tab-texts plan 0)))
    ;; by default the first child is active: its bar is the first one's
    (is (equal '("title of a" "title of b")
               (tab-texts (barred-plan tree) 0)))
    (is (equal '((:bar 2)) (bar-keys (barred-plan tree))))))

(test bar-keys-are-the-ids-of-the-containers-with-a-bar-in-entry-order
  ;; two sibling tabbed panes (0 0 500 600) and (500 0 500 600), each reserving
  ;; its own top bar height 20: the bars are (0 0) 500 x 20 and (500 0) 500 x
  ;; 20, each the full width of its pane and abutting at the column x 500
  (let ((plan (barred-plan '(share-h () (tabbed () a b) (tabbed () c d))
                            :style (flat-barred-style))))
    (is (equal (mapcar (lambda (id) (list :bar id)) (rest (container-ids plan)))
               (bar-keys plan)))
    (is (equal '(((:bar 2) (:screen 0 0) 500 20)
                 ((:bar 3) (:screen 500 0) 500 20))
               (chrome-geometry (bars-of plan))))
    (is (equal '("title of a" "title of b") (tab-texts plan 0)))
    (is (equal '("title of c" "title of d") (tab-texts plan 1)))))

(test an-edit-that-keeps-a-tabbed-container-keeps-its-bars-key
  (multiple-value-bind (tree edited)
      (edited-trees '(share-h () a (tabbed () b c) d)
                    (lambda (tree) (tree-insert tree 'e '(:after b))))
    (is (not (eq tree edited)))
    (is (equal '((:bar 2)) (bar-keys (barred-plan tree))))
    (is (equal '((:bar 2)) (bar-keys (barred-plan edited))))))

(test grouping-makes-one-new-bar-key-and-changes-no-other
  (multiple-value-bind (tree edited)
      (edited-trees '(share-h () a (tabbed () b c) (tabbed () d e))
                    (lambda (tree) (tree-group tree 'a '(a) 'tabbed)))
    (let ((before (bar-keys (barred-plan tree)))
          (after (bar-keys (barred-plan edited))))
      (is (= 2 (length before)))
      (is (subsetp before after :test #'equal))
      (is (= 1 (length (set-difference after before :test #'equal)))))))

;;; Tabs: spans, separators, states, labels

(defparameter *odd-area* (rect 0 0 1001 600)
  "An area whose bar's tab width, 985, no tab count here divides.")

(test one-tab-has-a-bar-and-no-separator
  ;; area 1001: the reserve is the tile's top band, so the bar is (0 0) 1001 x
  ;; 20, its bar height. One tab spans the whole box, [0 1001), and has no
  ;; separator, so its face is the box. An empty label still has its text step.
  ;; Size 13: inset floor(13 / 2) = 6 a side, so x 6, 1001 - 12 = 989 wide.
  (let ((plan (barred-plan '(tabbed () a) :area *odd-area*
                                          :style (flat-barred-style :font-size 13))))
    (is (equal '(((:bar 1) (:screen 0 0) 1001 20))
               (chrome-geometry (bars-of plan :label-of (constantly "")))))
    (is (equal '((:fill 0 0 1001 20 #x00a000ff)
                 (:text "" 6 0 989 20 #x00b000ff "Sans" 13))
               (tab-steps plan :label-of (constantly ""))))))

(test two-tabs-share-the-width-and-the-second-has-a-separator
  ;; the bar is (0 0) 1001 x 20 and its two tabs share all of it: spans
  ;; floor(k * 1001 / 2) = [0 500) and [500 1001). The second gives its first
  ;; column, x 500, to the 1px separator in the bar border colour #x888888ff,
  ;; so its face is x 501, 1001 - 500 - 1 = 500 wide; texts inset 5.
  (let ((plan (barred-plan '(tabbed () a b) :area *odd-area*
                                          :style (flat-parted-style))))
    (is (equal '((:fill 0 0 500 20 #x00a000ff)
                 (:text "title of a" 5 0 490 20 #x00b000ff "Sans" 10)
                 (:fill 500 0 1 20 #x888888ff)
                 (:fill 501 0 500 20 #x0000a0ff)
                 (:text "title of b" 506 0 490 20 #x0000b0ff "Sans" 10))
               (tab-steps plan)))))

(test three-tabs-share-the-width-by-floors
  ;; the bar is (0 0) 1001 x 20: tab edges floor(1001 k / 3) = 0, 333, 667,
  ;; 1001. Separators at x 333 and x 667 take each following tab's first
  ;; column, so the faces are x 334 (333 wide) and x 668 (1001 - 667 - 1 = 333
  ;; wide), the first one 333 wide too.
  (let ((plan (barred-plan '(tabbed () a b c) :area *odd-area*
                                          :style (flat-parted-style))))
    (is (equal '((:fill 0 0 333 20 #x00a000ff)
                 (:text "title of a" 5 0 323 20 #x00b000ff "Sans" 10)
                 (:fill 333 0 1 20 #x888888ff)
                 (:fill 334 0 333 20 #x0000a0ff)
                 (:text "title of b" 339 0 323 20 #x0000b0ff "Sans" 10)
                 (:fill 667 0 1 20 #x888888ff)
                 (:fill 668 0 333 20 #x0000a0ff)
                 (:text "title of c" 673 0 323 20 #x0000b0ff "Sans" 10))
               (tab-steps plan)))))

(test tab-states-follow-the-active-child-and-the-focus
  ;; b is active (history b); area 1001, three tabs as above: spans [0 333),
  ;; [333 667) and [667 1001), the tabs after the first losing their first
  ;; column to a separator, so faces at x 0 (333 wide), x 334 (333) and x 668
  ;; (333). Focus changes the tab pairs only: the separators keep the bar
  ;; border's colour.
  (let ((plan (barred-plan '(tabbed () a b c) :area *odd-area*
                           :history '(b) :style (flat-parted-style))))
    ;; focused: b takes tab-focused, the separators the border colour
    (is (equal '((:fill 0 0 333 20 #x0000a0ff)
                 (:text "title of a" 5 0 323 20 #x0000b0ff "Sans" 10)
                 (:fill 333 0 1 20 #x888888ff)
                 (:fill 334 0 333 20 #xfa0000ff)
                 (:text "title of b" 339 0 323 20 #xfb0000ff "Sans" 10)
                 (:fill 667 0 1 20 #x888888ff)
                 (:fill 668 0 333 20 #x0000a0ff)
                 (:text "title of c" 673 0 323 20 #x0000b0ff "Sans" 10))
               (tab-steps plan :focused 'b)))
    ;; the container holds no focus (nobody, or a window outside): active
    (dolist (focused '(nil outside))
      (is (equal '((:fill 0 0 333 20 #x0000a0ff)
                   (:text "title of a" 5 0 323 20 #x0000b0ff "Sans" 10)
                   (:fill 333 0 1 20 #x888888ff)
                   (:fill 334 0 333 20 #x00a000ff)
                   (:text "title of b" 339 0 323 20 #x00b000ff "Sans" 10)
                   (:fill 667 0 1 20 #x888888ff)
                   (:fill 668 0 333 20 #x0000a0ff)
                   (:text "title of c" 673 0 323 20 #x0000b0ff "Sans" 10))
                 (tab-steps plan :focused focused))))))

(test a-missing-tab-colour-or-font-leaves-out-its-steps
  ;; two tabs, area 1000: the bar is (0 0) 1000 x 20, spans [0 500) and
  ;; [500 1000). Tab 0 (active) fills x 0, 500 wide; the separator is x 500, 1
  ;; wide in the bar border colour; tab 1 (inactive) fills x 501,
  ;; 1000 - 500 - 1 = 499 wide.
  (is (equal '((:fill 0 0 500 20 #x00a000ff)
               (:text "title of a" 5 0 490 20 #x00b000ff "Sans" 10)
               (:fill 500 0 1 20 #x888888ff))
             (tab-steps (barred-plan '(tabbed () a b)
                                     :style (flat-parted-style :tab-inactive nil)))))
  ;; no family, or a size of 0: fills only
  (dolist (style (list (flat-parted-style :font-family nil)
                       (flat-parted-style :font-size 0)))
    (is (equal '((:fill 0 0 500 20 #x00a000ff)
                 (:fill 500 0 1 20 #x888888ff)
                 (:fill 501 0 499 20 #x0000a0ff))
               (tab-steps (barred-plan '(tabbed () a b) :style style))))))

(test tab-labels-name-windows-and-the-active-descendant-of-containers
  (flet ((labels-for (history)
           (tab-texts (barred-plan '(tabbed () a (share-h () b c d) (share-v () e)
                                     (tabbed () (share-h () f g) h)
                                     (share-v ()))
                                   :history history)
                      0)))
    ;; a window; a container's first window and the other windows; one window,
    ;; no suffix; descent through the tabbed's active child (share-h f g); an
    ;; empty container
    (is (equal '("title of a" "title of b +2" "title of e" "title of f +2" "")
               (labels-for '())))
    ;; the history picks the active child at each level: c, then g
    (is (equal '("title of a" "title of c +2" "title of e" "title of g +2" "")
               (labels-for '(c g))))
    ;; h is the tabbed's active child
    (is (equal '("title of a" "title of b +2" "title of e" "title of h +2" "")
               (labels-for '(h))))))

(test a-title-badge-goes-before-every-label-but-an-empty-one
  (is (equal '("p title of a" "p title of b +1" "")
             (tab-texts (barred-plan '(tabbed () a (share-h () b c) (share-v ()))
                                     :style (barred-style :title-badge "p "))
                        0))))

;;; Layout icons (IMP-217, IMP-218): a bar or tab ends in the icon of the
;;; innermost container's rule: its subject's own for a container, else its
;;; parent's. An icon is a glyph, a string, or drawn.

(defparameter *glyphs* '(share-h "H" share-v "V" tabbed "T")
  "A :layout-icons plist: one letter per rule, so a glyph names its rule.")

(defun glyphs-of (steps)
  "The strings of the :glyph steps of STEPS."
  (loop for step in steps when (eq :glyph (first step)) collect (second step)))

(test a-tab-ends-in-the-glyph-of-the-innermost-container
  ;; a window's tab names the tabbed it is in; a container's tab names its own
  ;; rule, the empty share-v's too
  (let ((plan (barred-plan '(tabbed () a (share-h () b c) (share-v ()))
                           :style (barred-style :layout-icons *glyphs*))))
    (is (equal '("T" "H" "V") (glyphs-of (bar-picture plan 0))))))

(test a-windows-title-ends-in-its-containers-glyph
  ;; with siblings or alone, at the root or nested
  (let ((plan (barred-plan '(share-h () a (share-v () b))
                           :style (barred-style :title-bars t
                                                :layout-icons *glyphs*))))
    (is (equal '("H") (glyphs-of (personal-steps-of plan 'a nil))))
    (is (equal '("V") (glyphs-of (personal-steps-of plan 'b nil))))))

(test a-rule-without-a-glyph-shows-none
  (let ((plan (barred-plan '(master-stack () a b)
                           :style (barred-style :title-bars t
                                                :layout-icons *glyphs*))))
    (is (null (glyphs-of (personal-steps-of plan 'a nil))))))

(test a-glyph-takes-a-cell-of-one-font-size-at-the-right-of-its-label
  ;; the worked example's tab 0, (share-h a b), spans [0 492): its text is
  ;; inset 5 each side, so the glyph cell is 10 wide at 492 - 5 - 10 = 477 and
  ;; the label, which stops 5 short of it, is 482 - 10 - 5 = 467 wide. The
  ;; glyph is in the fill #fa0000 shaded: #940000
  (let ((plan (barred-plan *worked-tree*
                           :style (barred-style :layout-icons *glyphs*))))
    (is (equal '((:fill 0 0 492 20 #xfa0000ff)
                 (:text "title of a +1" 5 0 467 20 #xfb0000ff "Sans" 10)
                 (:glyph "H" 477 0 10 20 #x940000ff "Sans" 10))
               (subseq (tab-steps plan :focused 'a) 0 3)))))

(test an-icon-size-sizes-the-glyph-and-its-cell
  ;; icon size 14 in the same tab: the cell is 14 wide at 492 - 5 - 14 = 473,
  ;; the label 482 - 14 - 5 = 463
  (let ((plan (barred-plan *worked-tree*
                           :style (barred-style :layout-icons *glyphs*
                                                :icon-size 14))))
    (is (equal '((:text "title of a +1" 5 0 463 20 #xfb0000ff "Sans" 10)
                 (:glyph "H" 473 0 14 20 #x940000ff "Sans" 14))
               (subseq (tab-steps plan :focused 'a) 1 3)))))

(test a-drawn-icon-takes-the-glyphs-cell
  ;; the same tab, share-h drawn as a full square: the cell is 10 wide at 477
  ;; in a bar 20 high, so the square is 10 from y 5, in the fill shaded
  (let ((plan (barred-plan *worked-tree*
                           :style (barred-style
                                   :layout-icons '(share-h (:grid 2 (:rect 0 0 2 2)))))))
    (is (equal '((:shape ((477 5 487 5 487 15 477 15)) #x940000ff))
               (subseq (tab-steps plan :focused 'a) 2 3)))))

(test without-layout-icons-no-bar-has-one
  (let ((plan (barred-plan '(tabbed () (share-h () a b) (share-v () c)))))
    (is (null (glyphs-of (bar-picture plan 0))))))

;;; Narrow bars

;;; Where chrome takes a press (SL-024, CHR-036). River hit tests the frame on
;;; screen, so an item that takes a press carries its regions: where each lies,
;;; the window it focuses, the subject the WM checks still holds that window, and
;;; the cell it was drawn from. A title or folded strip takes one over its whole
;;; box and a shared tab bar one per tab; everything else orrery draws is passive.

(defun folded-strip-regions (tree &key history (cell :cell))
  "The press regions of the folded strip of TREE's item, drawn from CELL."
  (chrome-item-press-regions
   (first (bars-of (request-plan (lambda (rule) (list rule nil tree))
                                 #'folded-request :containers t :history history)
                   :cell cell))))

(test a-folded-strip-takes-a-press-on-the-window-it-captions
  (let* ((plan (request-plan (lambda (rule) (list rule nil 'a)) #'folded-request))
         (item (first (bars-of plan :cell :cell)))
         (regions (chrome-item-press-regions item))
         (region (first regions)))
    (is (= 1 (length regions)))
    (is (equal (list 0 0 (chrome-item-width item) (chrome-item-height item))
               (press-region-box region)))
    (is (eq 'a (press-region-window region)))
    (is (eq 'a (press-region-subject region)))
    (is (eq :cell (press-region-cell region)))))

(test a-folded-containers-press-names-the-window-its-caption-comes-from
  ;; the caption of a folded container names its active window, so the press
  ;; follows the history through the container's own actives
  (flet ((region-of (history)
           (first (folded-strip-regions '(tabbed () a b) :history history))))
    (is (eq 'a (press-region-window (region-of '()))))
    (is (container-p (press-region-subject (region-of '())))
        "the subject is the container, not the window it names")
    (is (eq 'b (press-region-window (region-of '(b)))))))

(test a-strip-drawn-with-no-cell-takes-no-press
  ;; a plan no cell owns names no cell a press could still be current for
  (is (null (folded-strip-regions 'a :cell nil))))

(defun tab-bar-item (tree &rest options)
  "The chrome item of the shared tab bar at the root of TREE, its plan made with
OPTIONS, BARRED-PLAN's, and drawn from :CELL."
  (first (bars-of (apply #'barred-plan tree options) :cell :cell)))

(test a-tab-bar-takes-a-press-on-each-tab
  ;; a bar 1001 x 20: the tabs' edges are at 0, 333, 667 and 1001
  (let* ((item (tab-bar-item '(tabbed () a (share-v () b c) d) :history '(d c)
                             :area (rect 0 0 1001 600) :style (flat-parted-style)))
         (regions (chrome-item-press-regions item)))
    (is (equal '(a c d) (mapcar #'press-region-window regions))
        "a container's tab names the window its label does")
    (is (container-p (press-region-subject (second regions))))
    (is (equal '((0 0 333 20) (333 0 334 20) (667 0 334 20))
               (mapcar #'press-region-box regions))
        "the regions are the tabs as drawn")))

(test a-tab-of-an-empty-container-takes-no-press
  (is (equal '(a) (mapcar #'press-region-window
                          (chrome-item-press-regions
                           (tab-bar-item '(tabbed () a (share-v ()))))))))

(test a-tab-with-no-column-takes-no-press
  ;; two tabs on a bar one column wide: the first tab spans none
  (is (equal '(b) (mapcar #'press-region-window
                          (chrome-item-press-regions
                           (tab-bar-item '(tabbed () a b) :area (rect 0 0 1 600)
                                         :style (flat-parted-style)))))))

(test a-title-takes-a-press-on-the-window-it-captions
  ;; a window's title, then a container's, over its whole box
  (loop for (tree window) in '((a a) ((share-v () b c) c))
        for item = (first (bars-of (request-plan
                                    (lambda (rule) (list rule nil tree))
                                    (lambda () (title-request 10))
                                    :containers t :history '(c))
                                   :cell :cell))
        for regions = (chrome-item-press-regions item)
        do (is (equal (list window) (mapcar #'press-region-window regions)))
           (is (equal (list (list 0 0 (chrome-item-width item)
                                  (chrome-item-height item)))
                      (mapcar #'press-region-box regions)))))

(test a-floats-title-captions-it-and-takes-a-press-for-it
  (let* ((plan (evaluated-plan '(share-h () a) :area *wide-area*
                               :floating (floats-in-box 'f)
                               :style (flat-barred-style :title-bars t)))
         (item (bar-item-of plan 'f :cell :cell)))
    (is (equal "title of f" (second (find :text (chrome-item-picture item)
                                          :key #'first))))
    (is (equal '(f) (mapcar #'press-region-window
                            (chrome-item-press-regions item))))))

(test a-shadow-takes-no-press
  (is (null (chrome-item-press-regions
             (first (shadow-strips-of (shadowed-plan '(3 6))))))))

(defun item-with-regions (&rest boxes)
  "An item at (100 50) with a press region over each of BOXES, its window the
box's index."
  (make-chrome-item :key '(:bar 0) :origin (list :screen 100 50)
                    :width 30 :height 8 :picture '()
                    :press-regions (loop for box in boxes
                                         for k from 0
                                         collect (make-press-region
                                                  :box box :window k))))

(test a-press-resolves-to-the-region-under-the-pointer
  (let ((item (item-with-regions '(0 0 10 8) '(10 0 10 8))))
    (flet ((pressed (point)
             (let ((region (pressed-region item point)))
               (and region (press-region-window region)))))
      (is (eql 0 (pressed '(100 . 50))))
      (is (eql 0 (pressed '(109 . 57))))
      (is (eql 1 (pressed '(110 . 50))))
      (is (null (pressed '(120 . 50))) "past the last region")
      (is (null (pressed '(5 . 5))) "a point in item coordinates is off the item")
      (is (null (pressed nil)) "no pointer position"))))

(test a-press-on-an-item-with-one-region-needs-no-pointer
  ;; river's hit test has settled it, and a touch leaves the pointer elsewhere
  ;; (DEC-234)
  (let ((item (item-with-regions '(0 0 30 8))))
    (is (eql 0 (press-region-window (pressed-region item nil))))
    (is (eql 0 (press-region-window (pressed-region item '(5 . 5)))))
    (is (null (pressed-region (item-with-regions) '(100 . 50))))))

;;; Bar faces. A shared tab bar takes the TAB-* pairs, a title or folded strip
;;; the BAR-* pairs, and each state its own pair. BARRED-STYLE's bar pairs are
;;; never its tab pairs, so a bar taking the wrong palette reads as a failure.

(defun placed-bar-of (plan window)
  "The placed bar of WINDOW in PLAN: a title or folded strip of its own, never a
shared tab bar."
  (find window (placed-bars plan)
        :key (lambda (placed) (bar-subject (placed-bar-bar placed)))
        :test #'eq))

(defun bar-item-of (plan window &key focused cell)
  "The chrome item of WINDOW's bar in PLAN under FOCUSED, drawn from CELL."
  (find (orrery.model::child-bar-key window) (bars-of plan :focused focused :cell cell)
        :key #'chrome-item-key :test #'equal))

(defun personal-steps-of (plan window focused)
  "The face steps of WINDOW's bar in PLAN, as the chrome builds them when
FOCUSED holds the focus."
  (let* ((placed (placed-bar-of plan window))
         (bar (placed-bar-bar placed)))
    (orrery.model::bar-personal-steps placed plan #'title-of
                                      (orrery.model::bar-holds-p bar focused))))

(defun tab-palette (style)
  "Every colour of STYLE's tab pairs."
  (append (style-tab-focused style) (style-tab-active style)
          (style-tab-inactive style)))

(defun bar-palette (style)
  "Every colour of STYLE's bar pairs."
  (append (style-bar-focused style) (style-bar-active style)
          (style-bar-inactive style)))

(test a-shared-tab-bar-paints-from-the-tab-pairs-and-never-the-bar-pairs
  (let* ((style (barred-style))
         (plan (barred-plan '(tabbed () a b) :history '(a) :style style))
         (colours (step-colours
                   (chrome-item-picture (first (bars-of plan :focused 'a))))))
    (is (intersection colours (tab-palette style))
        "the tabs paint from the tab pairs")
    (is (null (intersection colours (bar-palette style)))
        "and never the bar pairs: ~S" colours)))

(test a-title-takes-the-bar-pair-of-its-state
  ;; a holds the focus below its bar, so its title is focused; b is neither
  ;; focused nor its container's active child, so its title is inactive
  (let* ((style (barred-style :title-bars t))
         (plan (barred-plan '(share-h () a b) :history '(a) :style style))
         (focused-face (step-colours (personal-steps-of plan 'a 'a)))
         (inactive-face (step-colours (personal-steps-of plan 'b 'a))))
    (is (equal (style-bar-focused style) focused-face)
        "the focused title's face: ~S" focused-face)
    (is (equal (style-bar-inactive style) inactive-face))
    (is (notany (lambda (colour) (member colour (tab-palette style)))
                (append focused-face inactive-face))
        "a title never takes the tab palette")))

(test a-title-of-the-active-child-is-active-while-the-focus-is-elsewhere
  ;; the focus is on a window of another container: a, its container's active
  ;; child, is active; b is inactive. Three states, three pairs.
  (let* ((style (barred-style :title-bars t))
         (plan (barred-plan '(share-h () a b) :history '(a) :style style)))
    (is (equal (style-bar-active style)
               (step-colours (personal-steps-of plan 'a 'elsewhere))))
    (is (equal (style-bar-inactive style)
               (step-colours (personal-steps-of plan 'b 'elsewhere))))))

(test a-folded-strip-takes-the-inactive-bar-pair
  ;; a folded strip is inactive however the focus falls, so a focus change never
  ;; redraws it for its state
  (let* ((style (barred-style))
         (plan (request-plan (lambda (rule) (list rule nil 'a))
                             #'folded-request :history '(a) :style style)))
    (is (equal (style-bar-inactive style)
               (step-colours (personal-steps-of plan 'a 'a))))
    (is (equal (style-bar-inactive style)
               (step-colours (personal-steps-of plan 'a nil))))))

(test a-bar-whose-state-pair-has-no-colour-paints-its-border-only
  ;; A bar paints no rings: its picture is the face, then a 1px border in the
  ;; one :bar-border colour, #x888888ff here, drawn last inside its box. A title
  ;; with no bar pair for its state has no face, so the border is all of it.
  ;; share-h gives a the tile (0 0 500 600) and b (500 0 500 600); each title is
  ;; its tile's top band, so the boxes are (0 0) 500 x 20 and (500 0) 500 x 20,
  ;; abutting on the column 500. b, which follows a to the right, draws the seam
  ;; line: a leaves it its right column, and its border is the top row (500 x
  ;; 1), the left column (1 x 18, rows 1-18) and the bottom row (at y 19).
  (let* ((style (flat-barred-style :title-bars t :bar-focused nil
                              :bar-active nil :bar-inactive nil
                              :bar-border #x888888ff))
         (plan (barred-plan '(share-h () a b) :history '(a) :style style)))
    (is (null (personal-steps-of plan 'a 'a))
        "no face at all, and so no text: the border is the whole bar")
    (is (equal '(((:bar :child a) (:screen 0 0) 500 20)
                 ((:bar :child b) (:screen 500 0) 500 20))
               (chrome-geometry (chrome-of-kind :bar (bars-of plan
                                                             :focused 'a)))))
    (let ((picture (chrome-item-picture (bar-item-of plan 'a :focused 'a))))
      (is (plusp (length picture)) "the border still paints")
      (is (equal '((:fill 0 0 500 1 #x888888ff) (:fill 0 1 1 18 #x888888ff)
                   (:fill 0 19 500 1 #x888888ff))
                 picture))
      (is (= (length picture) (count :fill picture :key #'first))
          "every step of the picture is a border fill"))
    (is (equal '((:fill 0 0 500 1 #x888888ff) (:fill 0 1 1 18 #x888888ff)
                 (:fill 0 19 500 1 #x888888ff) (:fill 499 1 1 18 #x888888ff))
               (chrome-item-picture (bar-item-of plan 'b :focused 'a)))
        "b, the bar that follows, draws the seam in its own left column")))

(test a-focus-change-repaints-both-title-bars
  ;; the same keys, the same boxes: a's title loses the focus and turns active,
  ;; b's gains it. Each face repaints its own surface, and nothing is created
  ;; or destroyed.
  (let* ((style (barred-style :title-bars t))
         (plan (barred-plan '(share-h () a b) :history '(a) :style style))
         (before (chrome-of plan :focused 'a))
         (after (chrome-of plan :focused 'b))
         (operations (chrome-operations before after)))
    (is (equal '((:draw (:bar :child a)) (:draw (:bar :child b)))
               (remove-if-not (lambda (operation)
                                (eq :bar (first (second operation))))
                              (operation-keys operations))))
    (is (notany (lambda (operation) (member (first operation)
                                            '(:create :destroy)))
                operations))))

(test a-bar-colour-change-alone-draws-the-bar-that-shows-it
  ;; the same tree, history and keys: only the style's colours change, so the
  ;; bar's existing surface is drawn again (EX-5)
  (let* ((form '(share-h () a b))
         (base (barred-plan form :history '(a) :style (barred-style :title-bars t)))
         (changed (barred-plan form :history '(a)
                               :style (barred-style :title-bars t
                                                    :bar-focused '(#x010203ff #x040506ff))))
         (before (chrome-of base :focused 'a))
         (after (chrome-of changed :focused 'a)))
    (is (equal '((:draw (:bar :child a)))
               (operation-keys (chrome-operations before after)))
        "one draw, on the key that already exists")))

(test a-narrow-bar-takes-its-tabs-from-the-whole-band
  ;; A bar is its reserve, which always has area, and its tabs start at column
  ;; 0: nothing is spent on a ring inset first, however narrow the bar. Area 16
  ;; wide: the box is (0 0) 16 x 20, its bar height. Two tabs share all 16
  ;; columns: spans [0 8) and [8 16); the style draws no border, so no
  ;; separator is drawn and each face is its span. No tab is as wide as the
  ;; 5 + 5 text inset, so each draws its fill and no text.
  (let ((plan (barred-plan '(tabbed () a b) :area (rect 0 0 16 600)
                                      :style (flat-barred-style))))
    (is (equal '(((:bar 1) (:screen 0 0) 16 20))
               (chrome-geometry (bars-of plan))))
    (is (equal '((:fill 0 0 8 20 #x00a000ff) (:fill 8 0 8 20 #x0000a0ff))
               (bar-picture plan 0)))))

(test a-separator-is-no-wider-than-its-tab
  ;; The separator is 1px, in the bar border colour, and never wider than the
  ;; tab it starts. The bar is the reserve, 20 high and as wide as the pane.
  ;; Two tabs on a bar W wide: spans [0 floor(W / 2)) and that edge to W. Area
  ;; 7: tab 0 is 3 columns, 0-2, and has no separator, its face x 0, 3 wide and
  ;; too narrow for the 5 + 5 text inset; tab 1 is 4 columns, 3-6, gives its
  ;; first column to the separator at x 3 and keeps a 3-wide face at x 4.
  (let* ((style (flat-parted-style))
         (plan (barred-plan '(tabbed () a b) :area (rect 0 0 7 600)
                            :style style)))
    (is (equal '(((:bar 1) (:screen 0 0) 7 20))
               (chrome-geometry (bars-of plan))))
    (is (equal '((:fill 0 0 3 20 #x00a000ff) (:fill 3 0 1 20 #x888888ff)
                 (:fill 4 0 3 20 #x0000a0ff))
               (tab-steps plan)))
    ;; area 1: tab 1 is one column, exactly the separator's width, so it is all
    ;; separator and keeps no face; nothing leaves the tab
    (is (equal '((:fill 0 0 1 20 #x888888ff))
               (tab-steps (barred-plan '(tabbed () a b)
                                       :area (rect 0 0 1 600) :style style))))))

(test a-bar-narrower-than-its-font-inset-paints-inside-its-box-only
  ;; A bar is its reserve, its tile's full width, and paints nothing past it: no
  ;; ring is drawn inside a bar, so there is nothing to cross. Width W: the box
  ;; is (0 0) W x 20; two tabs span [0 floor(W / 2)) and that edge to W, the
  ;; second losing its first column to the 1px separator, so the faces are x
  ;; 0 (floor(W / 2) wide), the separator, then x (edge + 1) (W - edge - 1
  ;; wide). Neither face is as wide as the 5 + 5 text inset, so no text step.
  ;; The border is drawn last, inside the box: top row W x 1, left column 1 x
  ;; 18, bottom row at y 19 and the right column at x W - 1.
  (labels ((outside-box-p (step width height)
             ;; a step's rect: (:fill x y w h colour) or (:text label x y w h ...)
             (destructuring-bind (x y w h &rest colours)
                 (if (eq :text (first step)) (cddr step) (rest step))
               (declare (ignore colours))
               (or (minusp x) (minusp y) (< width (+ x w)) (< height (+ y h)))))
           (check (width expected)
             (let ((plan (barred-plan '(tabbed () a b)
                                      :area (rect 0 0 width 600)
                                      :style (flat-barred-style
                                              :bar-border #x888888ff))))
               (is (equal (list (list (list :bar 1) (list :screen 0 0) width 20))
                          (chrome-geometry (bars-of plan))))
               (is (equal expected (bar-picture plan 0)))
               (is (notany (lambda (step) (outside-box-p step width 20))
                           (bar-picture plan 0))
                   "no step of the picture leaves the box ~D x 20" width))))
    (check 14 '((:fill 0 0 7 20 #x00a000ff) (:fill 7 0 1 20 #x888888ff)
                (:fill 8 0 6 20 #x0000a0ff)
                (:fill 0 0 14 1 #x888888ff) (:fill 0 1 1 18 #x888888ff)
                (:fill 0 19 14 1 #x888888ff) (:fill 13 1 1 18 #x888888ff)))
    (check 15 '((:fill 0 0 7 20 #x00a000ff) (:fill 7 0 1 20 #x888888ff)
                (:fill 8 0 7 20 #x0000a0ff)
                (:fill 0 0 15 1 #x888888ff) (:fill 0 1 1 18 #x888888ff)
                (:fill 0 19 15 1 #x888888ff) (:fill 14 1 1 18 #x888888ff)))))

;;; Colours follow the focus

(test a-tab-bars-tabs-follow-the-focus-while-its-border-does-not
  ;; A bar paints no rings, and its border and its tab separator are the single
  ;; :bar-border colour, so a focus change cannot change either. Two sibling tab
  ;; bars, each its pane's reserve at full width: (0 0) 500 x 20 and (500 0)
  ;; 500 x 20.
  (let* ((border #x888888ff)
         (style (flat-barred-style :bar-border border))
         (plan (barred-plan '(share-h () (tabbed () a b) (tabbed () c d))
                            :style style)))
    (flet ((border-steps (picture)
             (remove-if-not (lambda (step)
                              (and (eq :fill (first step))
                                   (eql border (sixth step))))
                            picture))
           (fills (picture)
             (loop for step in picture
                   when (eq :fill (first step)) collect (sixth step))))
      (is (equal '(((:bar 2) (:screen 0 0) 500 20)
                   ((:bar 3) (:screen 500 0) 500 20))
                 (chrome-geometry (bars-of plan))))
      (let ((focused (bar-picture plan 1 :focused 'c))
            (elsewhere (bar-picture plan 1 :focused 'a)))
        (is (= 5 (length (border-steps focused)))
            "the separator at the tabs' split, then the four edges, which are
all the bar's own: nothing abuts it on its right")
        (is (equal '((:fill 250 0 1 20 #x888888ff)
                     (:fill 0 0 500 1 #x888888ff) (:fill 0 1 1 18 #x888888ff)
                     (:fill 0 19 500 1 #x888888ff)
                     (:fill 499 1 1 18 #x888888ff))
                   (border-steps focused)))
        (is (equal (border-steps focused) (border-steps elsewhere))
            "neither the border nor the separator follows the focus")
        (is (member #xfa0000ff (fills focused))
            "c, the active tab, takes tab-focused while its container holds it")
        (is (not (member #xfa0000ff (fills elsewhere)))
            "and tab-active once the focus is outside: the tabs do follow")
        (is (not (equal focused elsewhere)) "a focus change repaints the tabs")))))

;;; Minimised children: turned bars, their colours, captions and presses. Under
;;; FLAT-PARTED-STYLE a bar is 20 thick with a border of 1 in #x888888ff, and
;;; b's in *WIDE-AREA* is (980 0 20 600): lying down, a picture 600 by 20.

(defun framed (width height &key (left 1) (bottom 1))
  "The border steps of a picture WIDTH by HEIGHT, without its LEFT or its BOTTOM
line where that is 0."
  (append (list (list :fill 0 0 width 1 #x888888ff))
          (when (= left 1) (list (list :fill 0 1 1 (- height 1 bottom) #x888888ff)))
          (when (= bottom 1) (list (list :fill 0 (1- height) width 1 #x888888ff)))
          (list (list :fill (1- width) 1 1 (- height 1 bottom) #x888888ff))))

(test a-vertical-bar-holds-the-picture-of-one-lying-down
  (flet ((item (rule width height)
           (bar-item-of (barred-plan `(,rule () a (:minimised b))
                                     :style (flat-parted-style)
                                     :area (rect 0 0 width height))
                        'b)))
    (let ((standing (item 'share-h 1000 600))
          (lying (item 'share-v 600 1000)))
      (is (equal '(((:bar :child b) (:screen 980 0) 20 600)
                   ((:bar :child b) (:screen 0 980) 600 20))
                 (chrome-geometry (list standing lying))))
      (is (equal '(:vertical :horizontal)
                 (mapcar #'chrome-item-orientation (list standing lying))))
      (is (equal (append '((:fill 0 0 600 20 #x0000f1ff)
                           (:text "title of b" 5 0 590 20 #x0000f2ff "Sans" 10))
                         (framed 600 20))
                 (chrome-item-picture standing)))
      (is (equal (chrome-item-picture lying) (chrome-item-picture standing))))))

(test a-turned-bar-leaves-out-the-border-it-shares
  ;; the right edge on screen is the picture's bottom, the bottom edge its left
  (flet ((border (plan window)
           (nthcdr 2 (chrome-item-picture (bar-item-of plan window)))))
    (let ((beside (barred-plan '(share-h () a (:minimised b) (:minimised c))
                               :style (flat-parted-style)))
          (below (barred-plan '(share-v () (share-h () (:minimised b) x)
                                (share-h () (:minimised c) y))
                              :style (flat-parted-style))))
      (is (equal '((:screen 960 0) (:screen 980 0) (:screen 0 0) (:screen 0 300))
                 (loop for plan in (list beside below)
                       append (loop for window in '(b c)
                                    collect (chrome-item-origin
                                             (bar-item-of plan window)))))
          "fixture: c follows b, to the right and then below")
      (is (equal (framed 600 20 :bottom 0) (border beside 'b)))
      (is (equal (framed 600 20) (border beside 'c)))
      (is (equal (framed 300 20 :left 0) (border below 'b)))
      (is (equal (framed 300 20) (border below 'c))))))

(test shaded-floats-that-line-up-keep-their-whole-borders
  ;; g's bar starts where f's ends, and h's lies just below it
  (let* ((plan (evaluated-plan '(share-h () a)
                               :floating (loop for (window x y) in '((f 1/10 1/6) (g 3/10 1/6)
                                                                     (h 1/10 1/5))
                                               collect `(,window (,x ,y 1/5 1/4)
                                                                 (:minimised :on)))
                               :area *wide-area* :style (flat-parted-style)))
         (items (loop for window in '(f g h) collect (bar-item-of plan window))))
    (is (equal '((:screen 100 100) (:screen 300 100) (:screen 100 120))
               (mapcar #'chrome-item-origin items))
        "fixture: the bars touch")
    (dolist (item items)
      (is (equal (framed 200 20) (nthcdr 2 (chrome-item-picture item)))))))

(test a-tiled-bar-keeps-its-whole-border-where-a-floats-bar-lines-up
  ;; b's title is (0 0 980 20); f, a shaded float, has its bar just below it, then
  ;; just right of it (a float's title lies above its box)
  (loop for (box geometry) in '(((0 1/15 49/50 1/4) ((:screen 0 20) 980 20))
                                ((49/50 1/30 1/50 1/4) ((:screen 980 0) 20 20)))
        for plan = (evaluated-plan '(share-h () b (:minimised a))
                                   :floating `((f ,box (:minimised :on)))
                                   :area *wide-area*
                                   :style (flat-parted-style :title-bars t))
        for items = (loop for window in '(b f) collect (bar-item-of plan window))
        do (is (equal `(((:screen 0 0) 980 20) ,geometry)
                      (mapcar #'rest (chrome-geometry items)))
               "fixture: the bars touch")
           (loop for item in items
                 for (nil width height) in (list '(nil 980 20) geometry)
                 do (is (equal (framed width height)
                               (nthcdr 2 (chrome-item-picture item)))))))

(test a-minimised-bar-and-tab-take-the-minimised-pair-or-their-inactive-one
  (dolist (pair '((#x010101ff #x020202ff) nil))
    (let* ((style (flat-barred-style :bar-minimised pair))
           (bar (or pair (style-bar-inactive style))))
      (flet ((plan (form &rest options)
               (apply #'barred-plan form :history '(a) :style style options))
             (face (plan window) (step-colours (personal-steps-of plan window 'a))))
        (is (equal bar (face (plan '(share-h () a (:minimised b))) 'b)) "a tile's")
        (is (equal bar (face (evaluated-plan '(share-h () a) :style style
                                             :floating (floats-in-box '(f :minimised :on)))
                             'f))
            "a shaded float's")
        (let ((stack (plan '(accordion () a b (:minimised c)))))
          (is (equal (style-bar-inactive style) (face stack 'b))
              "b is folded, not minimised")
          (is (equal bar (face stack 'c))))
        (is (equal (append (style-tab-focused style)
                           (or pair (style-tab-inactive style))
                           (style-tab-inactive style))
                   (step-colours (tab-steps (plan '(tabbed () a (:minimised b) c))
                                            :focused 'a)))
            "tabs")
        (flet ((second-child (plan) (second (container-children (plan-tree plan)))))
          (let ((group (plan '(share-h () a (:minimised (share-v () b c))))))
            (is (equal bar (face group (child-item (second-child group)))) "a group's"))
          (let ((tab (second-child (plan '(tabbed () a (:minimised b))))))
            (is (equal (or pair (style-tab-inactive style))
                       (orrery.model::tab-colours tab tab style t))
                "the tab of an active child")))))))

(test bar-caption-window-prefers-an-open-window-then-the-stacking-then-the-first
  (loop for (item history stacking expected)
          in '(((share-h () x y z) (f y x) (f y x) y)
               ((share-h () x y z) () () x)
               ((share-h () x y z) () (y x) y)
               ((share-h () (:minimised x) y z) (z) (x z) z)
               ((share-h () (:minimised x) y z) () (x) y)
               ((share-h () (:minimised (share-v () x y)) z) () (y) z)
               ((share-h () (:minimised x) (:minimised y) (:minimised z)) (a) (a z y) z)
               ((share-h () (:minimised x) (:minimised y) (:minimised z)) () (a) x)
               ((share-h () (:minimised (share-v () x y)) (:minimised z)) () (y z) y)
               (x (y) (y) x))
        for plan = (evaluated-plan `(share-h () a (:minimised ,item))
                                   :floating (floats-in-box 'f)
                                   :history history :stacking stacking)
        for subject = (child-item (second (container-children (plan-tree plan))))
        do (is (eq expected (bar-caption-window subject plan)) "~S, ~S, ~S"
               item history stacking))
  (is (null (bar-caption-window (stamped '(share-h ())) (make-plan)))))

(test a-group-with-nothing-open-has-a-label-and-a-press-region
  ;; c was used after b; the history without minimised windows has neither
  (loop for (name form) in '(("a minimised group's bar"
                              (share-h () a (:minimised #1=(share-v () (:minimised b)
                                                                    (:minimised c)))))
                             ("its tab" (tabbed () a (:minimised #1#)))
                             ("an open group's tab" (tabbed () a #1#)))
        for plan = (evaluated-plan form :style (flat-barred-style) :area *wide-area*
                                        :history '(a) :stacking '(a c b)
                                        :floating (floats-in-box 'f))
        for item = (first (bars-of plan :cell :cell))
        for region = (first (last (chrome-item-press-regions item)))
        do (is (equal "title of c +1"
                      (second (find :text (chrome-item-picture item)
                                    :key #'first :from-end t)))
               "~A" name)
           (is (eq 'c (and region (press-region-window region))) "~A" name)
           (is-true (and region (container-p (press-region-subject region))) "~A" name)))

(test a-vertical-strip-is-pressed-over-its-whole-box
  (let ((item (bar-item-of (barred-plan '(share-h () a (:minimised b))
                                        :style (flat-parted-style))
                           'b :cell :cell)))
    (is (equal '((0 0 20 600)) (press-boxes item)))
    (is (equal '(b) (mapcar #'press-region-window (chrome-item-press-regions item))))))

(test a-vertical-bar-moves-with-its-tile
  ;; columns of 500, a bar of 20 and 500: showing c scrolls by 20, so b's bar, at
  ;; 500, shows at 480, and at 487 in a frame 7 right of rest
  (let ((shown (show-camera (barred-plan '(run-h (:width 1/2 :margin 0)
                                           a (:minimised b) c)
                                         :history '(c) :style (flat-parted-style))
                            (origin-camera))))
    (loop for (plan x) in (list (list shown 480) (list (frame-plan shown 7) 487))
          for bar = (first (plan-bars plan))
          do (is (equal (list x 0 20 600) (rect-form (bar-reserve bar))))
             (is (eq :vertical (bar-orientation bar)))
             (is-true (bar-minimised-p bar)))))

;;; desired-chrome

(test desired-chrome-is-the-strips-then-the-bars
  (let* ((plan (barred-plan *worked-tree*))
         (size-of (reported-sizes plan))
         (chrome (desired-chrome plan size-of #'title-of 'a nil)))
    (is (equal '((:ring a :top) (:ring a :bottom) (:ring a :left) (:ring a :right)
                 (:ring b :top) (:ring b :bottom) (:ring b :left) (:ring b :right)
                 (:bar 1))
               (mapcar #'chrome-item-key chrome)))))

(test desired-chrome-of-the-empty-plan-is-nothing
  (let ((size-of (lambda (window) (declare (ignore window)) (values 0 0))))
    (is (null (desired-chrome (make-plan) size-of #'title-of nil nil)))))

(test desired-chrome-reads-the-plans-style-not-the-global-one
  (let* ((plan (barred-plan *worked-tree*))
         (size-of (reported-sizes plan))
         (expected (chrome-literal (desired-chrome plan size-of #'title-of 'a
                                                    nil)))
         (other (test-style :inner-gap 99 :rings '((9 1 1)) :bar-height 3)))
    (is-chrome expected (let ((*style* other))
                          (desired-chrome plan size-of #'title-of 'a nil)))))

(test desired-chrome-appends-the-selection-outline-after-the-bars
  (let* ((plan (barred-plan *worked-tree*
                            :style (barred-style
                                    :selection-width 2
                                    :selection-colour #x83a598ff)))
         (size-of (reported-sizes plan))
         (root (container-entry-container (first (plan-containers plan))))
         (without (desired-chrome plan size-of #'title-of 'a nil))
         (with (desired-chrome plan size-of #'title-of 'a (list root))))
    (is (= 4 (- (length with) (length without))))
    (is (equal (chrome-literal without)
               (chrome-literal (subseq with 0 (length without)))))
    (is (equal '((:selection 0 :top) (:selection 0 :bottom) (:selection 0 :left)
                 (:selection 0 :right))
               (mapcar #'chrome-item-key (last with 4))))
    (is (equal '((:bar 1)) (mapcar #'chrome-item-key
                                   (chrome-of-kind :bar with))))
    (is (null (chrome-of-kind :selection without)))))

;;; The selection outline (SL-008). A plan of one visible container entry,
;;; (10 20 100 60), under a style with the selection width 3 and colour
;;; #x83a598ff: the inset rect is (13 23 94 54), so the strips are the border of
;;; width 3 just inside the entry, the top and bottom strips owning the corners.

(defun outlined-plan (&key (style (outline-style)) (rect '(10 20 100 60)))
  "A plan under STYLE of one container entry at RECT, (x y width height)."
  (plan-from-literal (list :windows '()
                           :containers (list (append '(overlay) rect
                                                     '(:active a)))
                           :style style)))

(defun the-container (plan)
  "The container of PLAN's first container entry."
  (container-entry-container (first (plan-containers plan))))

(defun outline-of (plan container)
  "The selection outline of CONTAINER in PLAN."
  (orrery.model::selection-outline plan (placed-bars plan)
                                   (and container (list container))))

(test the-outline-is-four-strips-inside-the-entry-rect
  (let ((plan (outlined-plan)))
    (is-chrome
     `(((:selection 0 :top) (:screen 10 20) 100 3
        ((:fill 0 0 100 3 ,*outline-colour*)))
       ((:selection 0 :bottom) (:screen 10 77) 100 3
        ((:fill 0 0 100 3 ,*outline-colour*)))
       ((:selection 0 :left) (:screen 10 23) 3 54
        ((:fill 0 0 3 54 ,*outline-colour*)))
       ((:selection 0 :right) (:screen 107 23) 3 54
        ((:fill 0 0 3 54 ,*outline-colour*))))
     (outline-of plan (the-container plan)))))

(test a-different-width-moves-the-strips-in-step
  (let ((plan (outlined-plan :style (outline-style 1))))
    (is (equal '(((:selection 0 :top) (:screen 10 20) 100 1)
                 ((:selection 0 :bottom) (:screen 10 79) 100 1)
                 ((:selection 0 :left) (:screen 10 21) 1 58)
                 ((:selection 0 :right) (:screen 109 21) 1 58))
               (chrome-geometry (outline-of plan (the-container plan)))))))

(test an-inset-rect-of-one-pixel-still-has-four-strips
  ;; (10 20 7 7) inset by 3 is (13 23 1 1): the smallest outline
  (let ((plan (outlined-plan :rect '(10 20 7 7))))
    (is (equal '(((:selection 0 :top) (:screen 10 20) 7 3)
                 ((:selection 0 :bottom) (:screen 10 24) 7 3)
                 ((:selection 0 :left) (:screen 10 23) 3 1)
                 ((:selection 0 :right) (:screen 14 23) 3 1))
               (chrome-geometry (outline-of plan (the-container plan)))))))

(test no-outline-for-no-container
  (is (null (outline-of (outlined-plan) nil))))

(test no-outline-for-a-container-without-an-entry-in-the-plan
  (let ((other-tree (container 'overlay)))
    (is (null (outline-of (outlined-plan) other-tree)))))

(test no-outline-for-a-hidden-entry-with-area
  ;; overlay (a, share-v (b, c)) with a active: the share-v entry is hidden
  (let* ((plan (evaluated-plan '(overlay () a (share-v () b c)) :history '(a)
                               :style (outline-style)))
         (hidden (second (plan-containers plan))))
    (is (not (container-entry-visible-p hidden)))
    (is (has-area-p (container-entry-rect hidden)))
    (is (null (outline-of plan (container-entry-container hidden))))
    (is (= 4 (length (outline-of plan (the-container plan)))))))

(test no-outline-for-a-zero-width
  (let ((plan (outlined-plan :style (outline-style 0))))
    (is (null (outline-of plan (the-container plan))))))

(test no-outline-for-an-inset-rect-without-area
  ;; (10 20 6 60) inset by 3 is 0 wide; so is a width of 3 in a 5 wide rect
  (dolist (rect '((10 20 6 60) (10 20 100 6) (10 20 5 60)))
    (let ((plan (outlined-plan :rect rect)))
      (is (null (outline-of plan (the-container plan))) "rect ~S" rect))))

(test no-outline-for-a-plan-without-a-style
  (let ((plan (outlined-plan :style nil)))
    (is (null (outline-of plan (the-container plan))))))

(test a-transparent-selection-colour-gives-pictureless-strips
  (let* ((plan (outlined-plan :style (test-style :selection-width 3)))
         (items (outline-of plan (the-container plan))))
    (is (= 4 (length items)))
    (is (every (lambda (item) (null (chrome-item-picture item))) items))))

;;; The stale plan: unedited subtrees are shared between trees, so only
;;; PLAN-TREE through OUTLINED-CONTAINER voids a selection made in another tree.

(test the-selection-of-a-stale-plan-draws-no-outline
  (let* ((tree-0 (tree-of '(share-h () (share-v () w y) z)))
         (inner (second (lineage tree-0 'w)))
         ;; tree-1 is tree-0 edited elsewhere: its root is new, inner is shared
         (tree-1 (container 'share-h :params '(:share-h (:marker t))
                                     :children (container-children tree-0)))
         (history (mru-raise nil 'w))
         (plan (evaluate tree-0 *wide-area* '(w) (outline-style))))
    (is (eq inner (outlined-container (raise-selection nil tree-1 'w history)
                                      tree-1 'w history))
        "the selection stands for the shared container in tree-1")
    (is (null (outline-of
               plan (outlined-container (raise-selection nil tree-1 'w history)
                                        (plan-tree plan) 'w history)))
        "made in tree-1, voided against the plan's tree-0")
    (is (= 4 (length
              (outline-of
               plan (outlined-container (raise-selection nil tree-0 'w history)
                                        (plan-tree plan) 'w history))))
        "made in tree-0, it outlines the container")))

;;; visible-entries and plan-tree

(test visible-entries-are-the-visible-container-entries-in-plan-order
  ;; history c: of the overlay's tabbed children only the second is visible
  (let* ((plan (barred-plan '(overlay () (tabbed () a b) (tabbed () c d))
                            :history '(c)))
         (entries (plan-containers plan)))
    (is (equal '(t nil t) (mapcar #'container-entry-visible-p entries)))
    (is (equal (list (first entries) (third entries))
               (orrery.model::visible-entries plan)))))

(test visible-entries-of-the-empty-plan-is-nothing
  (is (null (orrery.model::visible-entries (make-plan)))))

(test plan-tree-is-the-root-the-plan-was-evaluated-from
  (let* ((tree (tree-of '(share-h () (tabbed () a b) c)))
         (plan (evaluate tree *wide-area* '() (make-style))))
    (is (eq tree (plan-tree plan)))))

(test plan-tree-of-the-empty-plan-is-nil
  (is (null (plan-tree (make-plan)))))

;;; The shadow (SL-016 PHASE-08, design § The shadow): strips below a float's
;;; border box, one fill each. Plans are TILED-PLAN literals; each test names
;;; its style's offsets and the colour.

(defparameter *shadow-colour* #x112233aa)

(defun shadow-style (offsets &rest keys)
  "A style whose float shadow is OFFSETS in *SHADOW-COLOUR*; KEYS, test-style
keywords, give the rest."
  (apply #'test-style :float-shadow (list offsets *shadow-colour*) keys))

(defun shadow-strips-of (plan &key reports)
  "The shadow strips of PLAN, each window of REPORTS, ((window width height) ...),
having taken that size."
  (shadow-strips plan (apply #'reported-sizes plan reports)))

(defun shadow-chrome-keys (plan)
  "The keys of PLAN's shadow strips, in order."
  (mapcar #'chrome-item-key (shadow-strips-of plan)))

(defun box-pixels (x y width height)
  "The (x . y) of each pixel of the box."
  (loop for i below width
        append (loop for j below height collect (cons (+ x i) (+ y j)))))

(defun sorted-pixels (pixels)
  (sort (copy-list pixels) (lambda (a b)
                             (or (< (car a) (car b))
                                 (and (= (car a) (car b)) (< (cdr a) (cdr b)))))))

(defun shadow-pixels (border-box d &optional offset)
  "The (x . y) of each pixel the strips of BORDER-BOX at D, thrown by OFFSET,
draw."
  (loop for (nil x y width height) in (shadow-strip-rects border-box d
                                                           :offset offset)
        append (box-pixels x y width height)))

(defun shadow-item-pixels (plan item)
  "(values FILLED UNFILLED): the (x . y) of each pixel ITEM's picture fills in
PLAN, and of each pixel of its rect that no fill covers."
  (multiple-value-bind (x0 y0) (item-position plan item)
    (let ((rect (box-pixels x0 y0 (chrome-item-width item)
                            (chrome-item-height item)))
          (filled (loop for (x y width height) in (screen-fill-rects plan item)
                        append (box-pixels x y width height))))
      (values filled (set-difference rect filled :test #'equal)))))

(defun check-strips-cover-the-grown-box-less-the-border-box (border-box d
                                                            &optional offset)
  "Check that the strips of BORDER-BOX at D, thrown by OFFSET, together, are the
pixels of the box thrown by OFFSET and grown by D to the right and D down that
the border box itself does not cover, each pixel once. The box is taken to be
at least as big as the throw."
  (destructuring-bind (ox oy) (or offset '(0 0))
    (destructuring-bind (x y width height) (rect-form border-box)
      (let ((expected (set-difference (box-pixels (+ x ox) (+ y oy)
                                                     (+ width d) (+ height d))
                                      (box-pixels x y width height)
                                      :test #'equal)))
        (is (equal (sorted-pixels expected)
                   (sorted-pixels (shadow-pixels border-box d offset)))
            "the strips of ~S at ~D thrown by ~S are not the thrown, grown box less the box"
            (rect-form border-box) d offset)))))

(test a-shadow-layer-is-the-box-grown-by-d-right-and-down-less-the-box
  (let ((box (rect 7 11 100 50)))
    (is (equal '((:right 107 11 6 56) (:bottom 7 61 100 6))
               (shadow-strip-rects box 6)))
    (check-strips-cover-the-grown-box-less-the-border-box box 6)))

(test a-box-smaller-than-d-has-both-strips-whole
  (dolist (box (list (rect 7 11 4 10) (rect 7 11 10 4) (rect 7 11 1 1)))
    (check-strips-cover-the-grown-box-less-the-border-box box 6)))

(test each-shadow-layer-lies-inside-the-next-larger-one
  (let ((box (rect 7 11 100 50)))
    (loop for (smaller larger) in '((3 6) (2 5) (1 4))
          do (is (null (set-difference (shadow-pixels box smaller)
                                       (shadow-pixels box larger) :test #'equal))
                 "the layer at ~D sticks out past the layer at ~D" smaller larger))))

(test a-shadow-thrown-by-an-offset-keeps-to-the-box-and-starts-that-far-in
  ;; Thrown 2 right and 4 down, a layer of 6 lies against the box's right and
  ;; bottom edges, starts 4 in from its top edge and 2 in from its left one,
  ;; and reaches 8 right and 10 down of it.
  (let ((box (rect 7 11 100 50)))
    (is (equal '((:right 107 15 8 56) (:bottom 9 61 98 10))
               (shadow-strip-rects box 6 :offset '(2 4))))
    (check-strips-cover-the-grown-box-less-the-border-box box 6 '(2 4))))

(test a-box-narrower-than-the-throw-casts-only-its-right-strip
  (is (equal '((:right 8 15 8 7))
             (shadow-strip-rects (rect 7 11 1 1) 6 :offset '(2 4)))))

(test a-strip-is-dropped-for-want-of-area-and-not-for-where-it-lies
  ;; A strip goes when it has no area, wherever it is: a box at the top of the
  ;; area has its right strip start at 0, and a box wholly above the area has
  ;; both strips start below 0.
  (is (equal '((:right 107 0 6 56) (:bottom 7 50 100 6))
             (shadow-strip-rects (rect 7 0 100 50) 6)))
  (is (equal '((:right 107 -60 6 56) (:bottom 7 -10 100 6))
             (shadow-strip-rects (rect 7 -60 100 50) 6)))
  ;; and a plan's tile at the very top casts both of its strips, cut at its
  ;; tile as any other: a's border box is (-2 -2 104 54), its tile (-6 -6 112 62)
  (is (equal '((102 -2 4 58) (-2 52 104 4))
             (strips-of-window (gapped-shadow-plan '(6) :tiles '((a 0 0 100 50)))
                              'a))))

(test a-throw-outside-its-domain-is-refused
  ;; (0 -3) would plan a strip of negative height and (-2 4) one that starts
  ;; left of the box: neither is a shadow, so the model refuses the throw.
  (let ((box (rect 7 11 100 50)))
    (dolist (offset '((0 -3) (-2 4) (0) (0 1 2) ("0" 1)))
      (signals error (shadow-strip-rects box 6 :offset offset)))
    (signals error (let ((orrery.model::*shadow-offset* nil))
                     (shadow-strip-rects box 6)))))

(test the-two-strips-of-one-shadow-layer-must-not-share-a-pixel
  ;; The overlap oracle exempts different layers of one window's shadow, which
  ;; stack by design, and never the two strips of a single layer.
  (let* ((plan (gapped-shadow-plan '(3 6)))
         (fill (list (list :fill 0 0 10 10 *shadow-colour*)))
         (layer-strip (lambda (layer edge x y)
                        (make-chrome-item :key (shadow-key 'a layer edge)
                                          :origin (list :screen x y)
                                          :width 10 :height 10 :picture fill)))
         (right (funcall layer-strip 0 :right 0 0))
         (bottom (funcall layer-strip 0 :bottom 5 5)))
    (is (equal (list (shadow-key 'a 0 :right) '(0 0 10 10)
                     (shadow-key 'a 0 :bottom) '(5 5 10 10))
               (fill-overlap-defect plan (list right bottom))))
    (is (null (fill-overlap-defect
               plan (list right (funcall layer-strip 1 :bottom 5 5)))))))

(test box-minus-and-cut-box-leave-the-box-less-the-cuts-and-nothing-else
  ;; Every piece lies in the box, no two pieces share a pixel, and together
  ;; they are each pixel of the box that no cut covers.
  (dolist (box '((0 0 10 10) (2 3 4 5) (0 0 1 1)))
    (dolist (cuts '(((4 4 3 3)) ((0 0 10 10)) ((20 20 1 1)) ((1 1 8 8))
                    ((0 4 10 1) (4 0 1 10)) ((3 0 1 10) (0 3 10 1))))
      (let* ((expected (set-difference
                        (apply #'box-pixels box)
                        (loop for cut in cuts append (apply #'box-pixels cut))
                        :test #'equal))
             (drawn (loop for piece in (orrery.model::cut-box box cuts)
                          append (apply #'box-pixels piece))))
        (is (= (length expected) (length drawn))
            "a pixel of ~S less ~S is drawn twice or not at all" box cuts)
        (is (equal (sorted-pixels expected) (sorted-pixels drawn))
            "~S less ~S is not drawn whole" box cuts)))))

(test each-thrown-shadow-layer-lies-inside-the-next-larger-one
  (let ((box (rect 7 11 100 50)))
    (loop for (smaller larger) in '((3 6) (2 5) (1 4))
          do (is (null (set-difference (shadow-pixels box smaller '(2 4))
                                       (shadow-pixels box larger '(2 4))
                                       :test #'equal))
                 "the layer at ~D sticks out past the layer at ~D" smaller larger))))

(defparameter *shadowed-float* '((a 0 0 5 5) (f 10 20 100 50))
  "A tile a and a float f, whose border box, under a ring of 2, is (8 18 104 54).")

(defun ringed-shadow-style (offsets)
  (shadow-style offsets :rings '((2 0 0))))

(defun shadowed-plan (offsets &key (tiles *shadowed-float*) (floating '(f)) zoom)
  "A TILED-PLAN of TILES, FLOATING floating, under a ringed style whose shadow
has OFFSETS, showing ZOOM."
  (tiled-plan tiles :floating floating :zoom zoom :style (ringed-shadow-style offsets)))

(test a-float-has-a-right-and-a-bottom-strip-per-layer-measured-from-its-border-box
  ;; The style has no gap, so the float's tile is its border box and these
  ;; strips are the shadow whole: a float's is never cut.
  (let ((plan (shadowed-plan '(3 6)))
        (fill (lambda (width height) (list (list :fill 0 0 width height *shadow-colour*)))))
    (is-chrome
     `(((:shadow f 0 :right) (:window-below f 102 -2) 3 57 ,(funcall fill 3 57))
       ((:shadow f 0 :bottom) (:window-below f -2 52) 104 3 ,(funcall fill 104 3))
       ((:shadow f 1 :right) (:window-below f 102 -2) 6 60 ,(funcall fill 6 60))
       ((:shadow f 1 :bottom) (:window-below f -2 52) 104 6 ,(funcall fill 104 6)))
     (shadow-strips-of plan))
    (is (equal '((112 18 3 57) (8 72 104 3) (112 18 6 60) (8 72 104 6))
               (loop for item in (shadow-strips-of plan)
                     append (screen-fill-rects plan item))))))

(test the-model-throws-a-shadow-by-its-own-offset
  ;; The style has no room for a throw yet (SL-023's D3), so the model holds it.
  (let ((plan (shadowed-plan '(3 6))))
    (is (equal '((112 18 3 57) (8 72 104 3) (112 18 6 60) (8 72 104 6))
               (loop for item in (shadow-strips-of plan)
                     append (screen-fill-rects plan item)))
        "fixture: unthrown")
    (let ((orrery.model::*shadow-offset* '(2 4)))
      (is (equal '((112 22 5 57) (10 72 102 7) (112 22 8 60) (10 72 102 10))
                 (loop for item in (shadow-strips-of plan)
                       append (screen-fill-rects plan item)))))))

(test shadows-come-per-float-in-plan-order-then-per-layer-right-then-bottom
  (let ((plan (shadowed-plan '(3 6)
                             :tiles '((a 0 0 5 5) (g 200 20 40 40) (f 10 20 100 50))
                             :floating '(f g))))
    (is (equal '((:shadow g 0 :right) (:shadow g 0 :bottom)
                 (:shadow g 1 :right) (:shadow g 1 :bottom)
                 (:shadow f 0 :right) (:shadow f 0 :bottom)
                 (:shadow f 1 :right) (:shadow f 1 :bottom))
               (shadow-chrome-keys plan)))))

(defparameter *shadow-tiles* '((a 10 20 100 50) (b 130 20 100 50))
  "Two tiles a and b side by side: under an inner gap of 8 and a reserved ring of
2, a's border box is (8 18 104 54) and its tile (4 14 112 62).")

(defun gapped-shadow-plan (offsets &key (inner-gap 8) (tiles *shadow-tiles*)
                                        (floating '()) zoom)
  "A TILED-PLAN of TILES, FLOATING floating, showing ZOOM, under a style of
INNER-GAP and a reserved ring of 2 whose shadow has OFFSETS."
  (tiled-plan tiles :floating floating :zoom zoom
               :style (shadow-style offsets :inner-gap inner-gap
                                              :rings '((2 0 0)))))

(defun strips-of-window (plan window)
  "The screen rects of PLAN's shadow strips of WINDOW."
  (loop for item in (shadow-strips-of plan)
        when (eq window (chrome-key-window (chrome-item-key item)))
          append (screen-fill-rects plan item)))

(test a-gapped-tile-casts-a-right-and-a-bottom-strip-per-layer
  (is (equal '((:shadow a 0 :right) (:shadow a 0 :bottom)
               (:shadow a 1 :right) (:shadow a 1 :bottom)
               (:shadow b 0 :right) (:shadow b 0 :bottom)
               (:shadow b 1 :right) (:shadow b 1 :bottom))
             (shadow-chrome-keys (gapped-shadow-plan '(3 6))))))

(test every-pixel-of-a-tiles-shadow-lies-in-its-own-tile
  (let ((plan (gapped-shadow-plan '(3 6 40))))
    (loop for (window . placed) in (plan-windows plan)
          for tile = (rect-form (leaf-outset (placement-rect placed)
                                             (plan-style plan)))
          for drawn = (loop for (x y width height) in (strips-of-window plan window)
                            append (box-pixels x y width height))
          do (is (null (set-difference drawn (apply #'box-pixels tile) :test #'equal))
                 "~S's shadow leaves its tile ~S" window tile))))

(test a-tile-without-a-gap-casts-no-shadow
  (is (null (shadow-strips-of (gapped-shadow-plan '(3 6) :inner-gap 0)))))

(test a-tiles-shadow-is-cut-at-the-edge-of-its-tile
  ;; a's border box ends at x 112 and y 72, its tile at 116 and 76: a layer of
  ;; 6 shows 4 px.
  (is (equal '((112 18 4 58) (8 72 104 4))
             (strips-of-window (gapped-shadow-plan '(6)) 'a))))

(test a-thrown-tiles-shadow-is-still-cut-at-the-edge-of-its-tile
  ;; Thrown 2 right and 4 down, a's layer of 6 lies against its border box and
  ;; reaches past its tile on both sides: 4 px show of each, the gap share.
  (let ((orrery.model::*shadow-offset* '(2 4)))
    (is (equal '((112 22 4 54) (10 72 102 4))
               (strips-of-window (gapped-shadow-plan '(6)) 'a)))))

(test a-titled-windows-shadow-is-thrown-by-its-bar-and-client-together
  ;; the shadow starts 2 below the top of the bar, not of the client, for a tile
  ;; and for a float (IMP-158)
  (let* ((plan (evaluated-plan '(share-h () a) :area *wide-area*
                               :floating (floats-in-box 'f)
                               :style (test-style :title-bars t :bar-height 20
                                                  :inner-gap 20
                                                  :float-shadow
                                                  (list '(4) *shadow-colour*))))
         (orrery.model::*shadow-offset* '(2 2)))
    (dolist (window '(a f))
      (destructuring-bind (x y width height)
          (third (find window (bar-forms plan) :key #'second))
        (is (equal (list (+ x width) (+ y 2) 6 (+ height 4))
                   (first (strips-of-window plan window)))
            "~S" window)))))

(test a-tiles-shadow-never-paints-over-a-tab-bar
  ;; Two columns, each under a sliver (a's tile takes no area): b's border
  ;; box is (5 29 490 566), a row of a's below the bar's lower edge, 28. The two
  ;; layers of its shadow, 3 and 6 thick, are the right and bottom strips, the
  ;; second of each clipped to the tile. No strip meets a bar, and none loses a
  ;; pixel to one.
  (let* ((plan (barred-plan '(tabbed () (share-h () (share-v () (a 1) (b 999))
                                                 (share-v () (c 1) (d 999))))
                            :history '(b)
                            :style (barred-style :float-shadow
                                                 (list '(3 6) *shadow-colour*))))
         (bars (mapcar #'placed-bar-box (placed-bars plan)))
         (in-bar-p (lambda (point)
                     (some (lambda (bar)
                             (rects-intersect-p (list (car point) (cdr point) 1 1)
                                                bar))
                           bars))))
    (is (equal '((8 8 984 20))
               (mapcar #'orrery.model::placed-bar-box
                       (orrery.model::placed-bars plan))))
    (is (equal '((495 29 3 569) (5 595 490 3)
                 (495 29 5 571) (5 595 490 5))
               (strips-of-window plan 'b)))
    (is (null (loop for item in (shadow-strips-of plan)
                    when (some in-bar-p (shadow-item-pixels plan item))
                      collect (chrome-item-key item)))
        "no shadow strip reaches a bar: every band begins below its seam")
    (loop for item in (shadow-strips-of plan)
          do (multiple-value-bind (filled unfilled) (shadow-item-pixels plan item)
               (is (null (remove-if-not in-bar-p filled))
                   "~S paints over a bar" (chrome-item-key item))
               (is (null (remove-if in-bar-p unfilled))
                   "~S lost a pixel no bar covers" (chrome-item-key item))))))

(test a-floats-shadow-is-whole-under-a-tab-bar
  ;; f floats over the bar: its right strip crosses the bar's box and stays whole.
  (let* ((plan (evaluated-plan '(tabbed () a b) :area *wide-area*
                               :style (barred-style :float-shadow
                                                    (list '(3 6) *shadow-colour*))
                               :floating (list (list 'f '(1/10 1/60 1/5 1/6)
                                                    nil))))
         (bars (mapcar #'placed-bar-box (placed-bars plan))))
    (is (loop for item in (shadow-strips-of plan)
              thereis (and (null (nth-value 1 (shadow-item-pixels plan item)))
                           (some (lambda (point)
                                   (some (lambda (bar)
                                           (rects-intersect-p
                                            (list (car point) (cdr point) 1 1) bar))
                                         bars))
                                 (shadow-item-pixels plan item))))
        "fixture: no float's strip crosses a bar")
    (loop for item in (shadow-strips-of plan)
          when (eq 'f (chrome-key-window (chrome-item-key item)))
            do (is (null (nth-value 1 (shadow-item-pixels plan item)))
                   "~S lost a pixel to a bar" (chrome-item-key item)))))

(test a-hidden-tile-casts-no-shadow
  (is (equal '((:shadow b 0 :right) (:shadow b 0 :bottom))
             (shadow-chrome-keys
              (gapped-shadow-plan '(3) :tiles '((a 10 20 100 50 :hidden)
                                               (b 130 20 100 50)))))))

(test a-tile-without-area-casts-no-shadow
  (is (equal '((:shadow b 0 :right) (:shadow b 0 :bottom))
             (shadow-chrome-keys
              (gapped-shadow-plan '(3) :tiles '((a 10 20 0 50)
                                               (b 130 20 100 50)))))))

(test no-pixel-of-a-tiles-shadow-is-hit
  (let ((plan (gapped-shadow-plan '(3 6))))
    (loop for item in (shadow-strips-of plan)
          do (loop for (x y width height) in (screen-fill-rects plan item)
                   do (loop for point in (box-pixels x y width height)
                            do (is (null (hit-tile plan point))
                                   "~S's shadow pixel ~S is hit"
                                   (chrome-item-key item) point))))))

(test a-hidden-float-casts-no-shadow
  (is (null (shadow-strips-of
             (shadowed-plan '(3) :tiles '((a 0 0 5 5) (f 10 20 100 50 :hidden)))))))

(test a-shaded-float-casts-no-shadow
  (flet ((shadowed (&rest marks)
           (shadow-chrome-keys
            (evaluated-plan '(share-h () a) :floating (floats-in-box (cons 'f marks))
                                            :style (shadow-style '(3) :bar-height 20)))))
    (is (equal '((:shadow f 0 :right) (:shadow f 0 :bottom)) (shadowed)) "fixture: open")
    (is (null (shadowed :minimised :on)))))

(test a-float-without-area-casts-no-shadow
  (is (null (shadow-strips-of
             (shadowed-plan '(3) :tiles '((a 0 0 5 5) (f 10 20 0 50)))))))

(test a-style-without-a-float-shadow-gives-no-shadow
  (is (null (shadow-strips-of
             (tiled-plan *shadowed-float* :floating '(f)
                                          :style (test-style :float-shadow nil
                                                             :rings '((2 0 0))))))))

(test a-plan-without-a-style-gives-no-shadow
  (is (null (shadow-strips-of (tiled-plan *shadowed-float* :floating '(f))))))

(test a-plan-showing-a-zoom-gives-no-shadow-whichever-window-shows-it
  (let ((tiles '((a 0 0 5 5) (f 10 20 100 50) (g 200 20 40 40))))
    (is (shadow-strips-of (shadowed-plan '(3) :tiles tiles :floating '(f g)))
        "fixture: without a zoom the floats cast shadows")
    (dolist (zoomed '(f g a))
      (is (null (shadow-strips-of
                 (shadowed-plan '(3) :tiles tiles :floating '(f g)
                                     :zoom (cons zoomed :maximized))))
          "a zoom on ~S left a shadow" zoomed))))

(test a-shadow-follows-the-clients-reported-size-as-its-rings-do
  ;; 90 by 40 in (10 20 100 50): spare 10 and 10, the window sits at (15 25);
  ;; the strips are planned at (112 18) and (8 72).
  (is (equal '((:window-below f 97 -7) (:window-below f -7 47))
             (mapcar #'chrome-item-origin
                     (shadow-strips-of (shadowed-plan '(3)) :reports '((f 90 40)))))))

(test desired-chrome-puts-the-shadows-after-the-rings-and-before-the-bars
  (let* ((plan (evaluated-plan '(tabbed () a b) :area *wide-area*
                               :style (barred-style :float-shadow (list '(3 6) *shadow-colour*))
                               :floating (floats-in-box 'f)))
         (kinds (mapcar (lambda (item) (chrome-key-kind (chrome-item-key item)))
                        (desired-chrome plan (reported-sizes plan) #'title-of nil nil))))
    (is (equal '(:ring :shadow :bar)
               (loop for (kind . later) on kinds
                     unless (eq kind (first later)) collect kind))
        "the kinds, in runs: ~S" kinds)))

(test a-shadow-key-is-of-the-shadow-kind-and-names-its-window
  (let ((key (shadow-key 'w 1 :bottom)))
    (is (eq :shadow (chrome-key-kind key)))
    (is (eq 'w (chrome-key-window key)))))

;;; Reconcile (design § Reconcile)

(defun sample-item (key &key (origin (list :screen 0 0)) (width 10) (height 4)
                          (picture (list (list :fill 0 0 10 4 #xff0000ff)))
                          press-regions)
  "A chrome item of KEY whose other parts are fresh values unless given, taking a
press in PRESS-REGIONS."
  (make-chrome-item :key key :origin origin :width width :height height
                    :picture picture :press-regions press-regions))

(test a-live-item-that-is-not-desired-is-destroyed
  (let ((old (sample-item '(:bar 0))))
    (is-chrome-operations '((:destroy (:bar 0)))
                          (chrome-operations (list old) '()))))

(test a-desired-item-that-is-not-live-is-created
  (let ((new (sample-item '(:bar 0))))
    (is-chrome-operations `((:create ,(chrome-item-form new)))
                          (chrome-operations '() (list new)))))

(test a-differing-width-height-or-picture-gives-a-draw
  ;; each of the three on its own, the origin the same
  (let ((live (sample-item '(:bar 0))))
    (dolist (desired (list (sample-item '(:bar 0) :width 11)
                           (sample-item '(:bar 0) :height 5)
                           (sample-item '(:bar 0)
                                        :picture (list (list :fill 0 0 10 4
                                                             #x00ff00ff)))))
      (is-chrome-operations `((:draw ,(chrome-item-form desired)))
                            (chrome-operations (list live) (list desired))))))

(test a-draw-carries-the-desired-origin-when-origin-and-content-differ
  (let ((live (sample-item '(:bar 0)))
        (desired (sample-item '(:bar 0) :origin (list :screen 7 9) :width 11)))
    (is-chrome-operations `((:draw ((:bar 0) (:screen 7 9) 11 4
                                    ((:fill 0 0 10 4 #xff0000ff)))))
                          (chrome-operations (list live) (list desired)))))

(test a-differing-origin-alone-gives-a-move
  (let ((live (sample-item '(:ring 5 :top) :origin (list :screen 5 3)))
        (desired (sample-item '(:ring 5 :top)
                              :origin (list :screen 5 4))))
    (is-chrome-operations `((:move ((:ring 5 :top) (:screen 5 4) 10 4
                                    ((:fill 0 0 10 4 #xff0000ff)))))
                          (chrome-operations (list live) (list desired)))))

(test a-changed-press-is-content-the-surface-must-draw
  ;; the same picture, the same place, a different cell: the region the old
  ;; surface carries no longer answers the press, so the surface draws
  (let* ((live (sample-item '(:bar :child a)
                            :press-regions (list (a-region :cell :before))))
         (desired (sample-item '(:bar :child a)
                               :press-regions (list (a-region :cell :now)))))
    (is-chrome-operations `((:draw ,(chrome-item-form desired)))
                          (chrome-operations (list live) (list desired)))))

(test a-bar-that-turns-without-changing-size-is-drawn-again
  (flet ((item (orientation)
           (make-chrome-item :key '(:bar :child b) :origin '(:screen 0 0)
                             :width 20 :height 20 :orientation orientation
                             :picture '((:fill 0 0 20 1 #xff0000ff)))))
    (is (equal '((:draw (:bar :child b)))
               (operation-keys (chrome-operations (list (item :horizontal))
                                                  (list (item :vertical))))))
    (is (null (chrome-operations (list (item :vertical)) (list (item :vertical)))))))

(test a-gained-or-lost-press-region-is-content-the-surface-must-draw
  (let ((one (sample-item '(:bar 0) :press-regions (list (a-region :cell :now))))
        (two (sample-item '(:bar 0) :press-regions (list (a-region :cell :now)
                                                         (a-region :cell :now)))))
    (loop for (live desired) in (list (list one two) (list two one))
          do (is-chrome-operations `((:draw ,(chrome-item-form desired)))
                                   (chrome-operations (list live) (list desired))))))

(test a-press-region-that-moves-within-its-item-is-content-the-surface-must-draw
  (let ((live (sample-item '(:bar 0)
                           :press-regions (list (a-region :box '(0 0 4 4)))))
        (desired (sample-item '(:bar 0)
                              :press-regions (list (a-region :box '(4 0 4 4))))))
    (is-chrome-operations `((:draw ,(chrome-item-form desired)))
                          (chrome-operations (list live) (list desired)))))

(test an-unchanged-press-on-a-moved-surface-is-still-a-move
  ;; equal regions, built apart, at another place: a move, and the region stays
  (let* ((live (sample-item '(:bar :child a) :origin (list :screen 0 0)
                            :press-regions (list (a-region :cell :now))))
         (desired (sample-item '(:bar :child a) :origin (list :screen 7 9)
                               :press-regions (list (a-region :cell :now)))))
    (is-chrome-operations `((:move ,(chrome-item-form desired)))
                          (chrome-operations (list live) (list desired)))))

(test distinct-items-equal-by-parts-give-nothing
  (let ((live (sample-item '(:ring 5 :top)
                           :origin (list :window 5 -3 -3)
                           :picture (list (list :fill 0 0 10 4 #xff0000ff)
                                          (list :text (copy-seq "abc") 0 0 10 4
                                                #x000000ff "Sans" 10))))
        (desired (sample-item '(:ring 5 :top)
                              :origin (list :window 5 -3 -3)
                              :picture (list (list :fill 0 0 10 4 #xff0000ff)
                                             (list :text (copy-seq "abc") 0 0
                                                   10 4 #x000000ff "Sans"
                                                   10)))))
    (is (not (eq live desired)))
    (is (null (chrome-operations (list live) (list desired))))
    (is (null (chrome-operations '() '())))))

(test operations-order-destroys-then-creates-moves-draws
  ;; live order: dead-b, moves-1, draws-1, moves-2, dead-a, draws-2.
  ;; desired order: draws-2, new-b, moves-2, new-a, draws-1, moves-1. Each
  ;; kind keeps its own order and the kinds come in the order of the design;
  ;; the same-kind items are in the opposite order in live and in desired.
  (flet ((item (name &rest keys)
           (apply #'sample-item (list :bar name) keys)))
    (let* ((live (list (item 'dead-b) (item 'moves-1) (item 'draws-1)
                       (item 'moves-2) (item 'dead-a) (item 'draws-2)))
           (draws-2 (item 'draws-2 :width 99))
           (new-b (item 'new-b))
           (moves-2 (item 'moves-2 :origin (list :screen 1 1)))
           (new-a (item 'new-a))
           (draws-1 (item 'draws-1 :height 99))
           (moves-1 (item 'moves-1 :origin (list :screen 2 2)))
           (desired (list draws-2 new-b moves-2 new-a draws-1 moves-1))
           (operations (chrome-operations live desired)))
      (is (equal '((:destroy (:bar dead-b)) (:destroy (:bar dead-a))
                   (:create (:bar new-b)) (:create (:bar new-a))
                   (:move (:bar moves-2)) (:move (:bar moves-1))
                   (:draw (:bar draws-2)) (:draw (:bar draws-1)))
                 (operation-keys operations)))
      ;; the item of a create, move or draw is the desired item itself
      (is (every #'eq
                 (list new-b new-a moves-2 moves-1 draws-2 draws-1)
                 (mapcar #'second (remove :destroy operations
                                          :key #'first)))))))

(test chrome-operations-modifies-neither-argument
  (let* ((live (list (sample-item '(:bar 0)) (sample-item '(:bar 1))
                     (sample-item '(:bar 2))))
         (desired (list (sample-item '(:bar 2) :width 20)
                        (sample-item '(:bar 1) :origin (list :screen 1 1))
                        (sample-item '(:bar 3))))
         (live-before (copy-list live))
         (desired-before (copy-list desired))
         (live-forms (chrome-literal live))
         (desired-forms (chrome-literal desired)))
    (chrome-operations live desired)
    (is (and (= (length live-before) (length live))
             (every #'eq live-before live)))
    (is (and (= (length desired-before) (length desired))
             (every #'eq desired-before desired)))
    (is (equal live-forms (chrome-literal live)))
    (is (equal desired-forms (chrome-literal desired)))))

;;; What common changes cost (design § Reconcile). Barred style, area 1000 x
;;; 600: gap 10, rings 1 and 2 (T = 3), bars 20 high. Chrome is computed by
;;; DESIRED-CHROME from real plans; the assertions name operation and key only.

(defun chrome-of (plan &key focused (label-of #'title-of) reports)
  "The desired chrome of PLAN with FOCUSED focused, each window of REPORTS
\((window width height) ...) having taken that size."
  (desired-chrome plan (apply #'reported-sizes plan reports) label-of focused nil))

(defun strip-keys (window &optional (kind :draw))
  "The four (KIND key) pairs for the ring strips of WINDOW, in strip order."
  (loop for edge in '(:top :bottom :left :right)
        collect (list kind (list :ring window edge))))

(test focus-moving-draws-both-windows-strips-and-the-bars-whose-state-changed
  ;; three tabbed panes: bars 0 (a c), 1 (b d) and 2 (e f), the first window
  ;; of each active, every rect the same either way. Focus a to b:
  ;; a's and b's four strips change colour (a loses, b gains); bar 0 loses the
  ;; focus (rings and tab 0 turn unfocused / active), bar 1 gains
  ;; it. Bar 2 is unchanged. Strips come before bars in chrome operation
  ;; order.
  (let* ((style (barred-style))
         (form '(share-h () (tabbed () a c) (tabbed () b d) (tabbed () e f)))
         (before (chrome-of (barred-plan form :history '(a) :style style)
                            :focused 'a))
         (after (chrome-of (barred-plan form :history '(b) :style style)
                           :focused 'b)))
    (is (equal (append (strip-keys 'a) (strip-keys 'b)
                       '((:draw (:bar 2)) (:draw (:bar 3))))
               (operation-keys (chrome-operations before after))))))

(test a-tab-switch-replaces-the-shown-rings-and-redraws-the-bar
  ;; (tabbed () a b c): history (a) to (b). Focus follows the tab, and only the
  ;; active tab's window is shown: a's four strips go and b's four come, and
  ;; the bar's tab 0 and tab 1 change state, so one draw of it.
  (let* ((style (barred-style))
         (form '(tabbed () a b c))
         (before (chrome-of (barred-plan form :history '(a) :style style)
                            :focused 'a))
         (after (chrome-of (barred-plan form :history '(b) :style style)
                           :focused 'b))
         (operations (chrome-operations before after)))
    (is (equal (append (strip-keys 'a :destroy) (strip-keys 'b :create)
                       '((:draw (:bar 1))))
               (operation-keys operations)))))

(test a-client-taking-another-size-moves-no-ring-strip
  ;; (share-h () a b): a's window rect is 484 x 584 at (8 8). a reports 400 x
  ;; 500, so align moves the client by (42 42) within that rect. A ring is
  ;; screen chrome on the item's rect (DEC-242), so no strip changes: render
  ;; moves the window and nothing else.
  (let* ((plan (barred-plan '(share-h () a b)))
         (before (chrome-of plan :focused 'a))
         (after (chrome-of plan :focused 'a :reports '((a 400 500)))))
    (is (equal (chrome-literal before) (chrome-literal after))
        "a strip changed with the client's size")
    (is (null (chrome-operations before after)) "an operation on a strip was planned")))

(test a-title-change-draws-each-bar-that-shows-it
  ;; (tabbed () (tabbed () a b) c): the outer bar is bar 0, its tab 0 reads
  ;; the label of a, its active descendant, "... +1"; the inner bar is bar 1
  ;; and its tab 0 reads a's label. A new label for a changes both pictures
  ;; and nothing else: the strips do not show titles.
  (let* ((plan (barred-plan '(tabbed () (tabbed () a b) c)))
         (before (chrome-of plan :focused 'a))
         (after (chrome-of plan :focused 'a
                                :label-of (lambda (window)
                                            (if (eq window 'a)
                                                "renamed"
                                                (title-of window))))))
    (is (equal '((:bar 1) (:bar 2))
               (mapcar #'chrome-item-key (chrome-of-kind :bar before))))
    (is (equal '((:draw (:bar 1)) (:draw (:bar 2)))
               (operation-keys (chrome-operations before after))))))

(test a-title-differing-only-in-case-gives-a-draw
  ;; the strings are not equal, so the one bar that shows a's title is drawn
  (let* ((plan (barred-plan '(tabbed () a b)))
         (before (chrome-of plan :focused 'a))
         (after (chrome-of plan :focused 'a
                                :label-of (lambda (window)
                                            (if (eq window 'a)
                                                "Title of a"
                                                (title-of window))))))
    (is (equal '((:draw (:bar 1)))
               (operation-keys (chrome-operations before after))))))

(test a-closing-window-destroys-its-four-strips
  ;; (share-h () a (tabbed () b c)) to (share-h () a (tabbed () c)), a focused:
  ;; a keeps its rect and stays shown, so its strips stay. b's four strips go
  ;; in strip order; c, now the active tab and shown, gets four; the bar has
  ;; one tab fewer, so it is redrawn.
  (let* ((style (barred-style))
         (before (chrome-of (barred-plan '(share-h () a (tabbed () b c))
                                         :style style)
                            :focused 'a))
         (after (chrome-of (barred-plan '(share-h () a (tabbed () c))
                                        :style style)
                           :focused 'a)))
    (is (equal (append (strip-keys 'b :destroy) (strip-keys 'c :create)
                       '((:draw (:bar 2))))
               (operation-keys (chrome-operations before after))))))

(defun chrome-across-edit (form edit &key focused)
  "(values BEFORE AFTER): the desired chrome of the tree literal FORM and of the
tree EDIT makes of it (see EDITED-TREES), under the barred style."
  (multiple-value-bind (tree edited) (edited-trees form edit)
    (flet ((chrome (tree)
             (chrome-of (barred-plan tree) :focused focused)))
      (values (chrome tree) (chrome edited)))))

(defun bar-operation-keys (before after)
  "The (kind key) pairs of the operations from BEFORE to AFTER, chrome item
lists, that concern a tab bar."
  (remove-if-not (lambda (operation)
                   (eq :bar (chrome-key-kind (second operation))))
                 (operation-keys (chrome-operations before after))))

(test a-bar-appearing-earlier-in-plan-order-leaves-the-later-bars-alone
  ;; wrapping a gives a new first bar, id 4; the bars of ids 2 and 3 keep their
  ;; surfaces and are not redrawn or moved. (a's own strips change: the new bar
  ;; takes from a's rect.)
  (multiple-value-bind (before after)
      (chrome-across-edit '(share-h () a (tabbed () b c) (tabbed () d e))
                          (lambda (tree) (tree-group tree 'a '(a) 'tabbed))
                          :focused 'a)
    (is (equal '((:create (:bar 4))) (bar-operation-keys before after)))))

(test focus-between-two-tabbed-overlay-children-destroys-one-bar-and-creates-one
  (let* ((tree (stamped '(overlay () (tabbed () a b) (tabbed () c d))))
         (before (chrome-of (barred-plan tree :history '(a)) :focused 'a))
         (after (chrome-of (barred-plan tree :history '(c)) :focused 'c)))
    (is (equal '((:destroy (:bar 2)) (:create (:bar 3)))
               (bar-operation-keys before after)))))

(test a-plan-evaluated-at-zero-width-has-no-bar-item
  (let ((plan (barred-plan '(tabbed () a b) :area (rect 0 0 0 600))))
    (is (null (bars-of plan)))))

(test an-edit-that-moves-a-bar-between-containers-destroys-and-creates-one-each
  ;; the bar of container 2 goes and the bar of container 3 comes
  (multiple-value-bind (before after)
      (chrome-across-edit '(share-h () (tabbed () a b) (share-v () c d))
                          (lambda (tree)
                            (tree-set-rule (tree-set-rule tree 'a 'share-v)
                                           'c 'tabbed)))
    (is (= 1 (length (chrome-of-kind :bar before))))
    (is (= 1 (length (chrome-of-kind :bar after))))
    (is (equal '((:destroy (:bar 2)) (:create (:bar 3)))
               (bar-operation-keys before after)))))

(test a-bar-that-loses-its-area-is-destroyed-and-created-when-it-regains-it
  (let* ((tree (stamped '(tabbed () a b)))
         (chrome (lambda (area)
                   (chrome-of (barred-plan tree :area area)))))
    (let ((full (funcall chrome *wide-area*))
          (none (funcall chrome (rect 0 0 0 600))))
      (is (equal '((:destroy (:bar 1))) (bar-operation-keys full none)))
      (is (equal '((:create (:bar 1))) (bar-operation-keys none full))))))

(test the-same-tree-in-an-area-that-keeps-each-bars-area-keeps-its-keys
  (let* ((tree (stamped '(share-h () (tabbed () a b) (tabbed () c d))))
         (small (chrome-of (barred-plan tree :area *wide-area*)))
         (tall (chrome-of (barred-plan tree :area (rect 0 0 1000 800)))))
    (is (equal (mapcar #'chrome-item-key (chrome-of-kind :bar small))
               (mapcar #'chrome-item-key (chrome-of-kind :bar tall))))
    (is (notany (lambda (operation)
                  (member (first operation) '(:create :destroy)))
                (operation-keys (chrome-operations small tall))))))

(test nothing-changed-gives-no-operations
  ;; two plans of the same tree: fresh items, equal parts
  (let* ((before (chrome-of (barred-plan *worked-tree*) :focused 'a))
         (after (chrome-of (barred-plan *worked-tree*) :focused 'a)))
    (is (= 9 (length after)))
    (is (not (eq (first before) (first after))))
    (is (null (chrome-operations before after)))))

;;; The primary seat's selection outline in a WM (SL-008, DEC-077, DEC-081).
;;; desired-chrome-of reads the cell's stored plan and draws the primary seat's
;;; selected container resolved in the plan's tree.

(test the-primary-seats-container-selection-draws-four-outline-strips
  (let ((wm (outline-wm)))
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (is (equal '((0 :top) (0 :bottom) (0 :left) (0 :right)) (outline-strips wm)))))

(test a-non-primary-seats-selection-draws-no-outline
  (let* ((other (make-seat :other))
         (wm (outline-wm :seats (list (make-seat :primary) other))))
    (focus-in-order other (presented-cell wm) '(c))
    (run-command-as wm other #'select-parent)
    (is (null (outline-strips wm)))))

(test no-selection-and-level-zero-draw-no-outline
  (let ((wm (outline-wm)))
    (is (null (outline-strips wm)) "no selection")
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (run-command-as wm (first (wm-seats wm)) #'select-child)
    (is (null (outline-strips wm)) "level 0 after select-child")))

(test a-tree-edited-after-the-plan-draws-no-outline
  (let ((wm (outline-wm :stale t)))
    (run-command-as wm (first (wm-seats wm)) #'select-parent)
    (is (null (outline-strips wm)))))

;;; The shared outline and the swap outlines (SL-012 PHASE-07). RECT-OUTLINE
;;; draws a frame of the stroke it can afford inside a tile rect, so a tile too
;;; small for the selection outline still shows a swap outline.

(defparameter *test-outline-colour* #x112233ff
  "The colour the RECT-OUTLINE tests draw in.")

(defun test-outline (rect width &rest options)
  "The items RECT-OUTLINE draws for RECT, (x y width height), keyed (:test edge)."
  (apply #'orrery.model::rect-outline (apply #'rect rect) width *test-outline-colour*
         (lambda (edge) (list :test edge))
         options))

(defun selection-draws-nothing-p (rect width)
  "True when the selection outline of WIDTH on a tile at RECT, (x y width
height), draws nothing: the tile is too small to hold a hollow frame."
  (let ((plan (outlined-plan :style (outline-style width) :rect rect)))
    (null (outline-of plan (the-container plan)))))

(test rect-outline-frames-a-five-pixel-tile-where-the-selection-outline-draws-nothing
  ;; stroke min(3, floor(5 / 2)) = 2: four strips cut from the rect itself
  (is (selection-draws-nothing-p '(10 20 5 5) 3))
  (is (equal `(((:test :top) (:screen 10 20) 5 2)
               ((:test :bottom) (:screen 10 23) 5 2)
               ((:test :left) (:screen 10 22) 2 1)
               ((:test :right) (:screen 13 22) 2 1))
             (chrome-geometry (test-outline '(10 20 5 5) 3)))))

(test rect-outline-fills-a-one-pixel-tile-where-the-selection-outline-draws-nothing
  (is (selection-draws-nothing-p '(10 20 1 1) 3))
  (is-chrome `(((:test :top) (:screen 10 20) 1 1 ((:fill 0 0 1 1 ,*test-outline-colour*))))
             (test-outline '(10 20 1 1) 3)))

(test rect-outline-omits-a-strip-with-no-area
  ;; a 4 by 4 tile takes stroke 2: the side strips would be 2 by 0
  (is (equal '((:test :top) (:test :bottom))
             (mapcar #'chrome-item-key (test-outline '(10 20 4 4) 3)))))

(test rect-outline-of-width-zero-fills-the-tile-unless-hollow-only
  (is (equal `(((:test :top) (:screen 10 20) 30 20 ((:fill 0 0 30 20 ,*test-outline-colour*))))
             (chrome-literal (test-outline '(10 20 30 20) 0))))
  (is (null (test-outline '(10 20 30 20) 0 :hollow-only t))))


(defparameter *swap-grab* '(100 . 300) "A point in a's tile.")

(defun swap-drag-at (point &key (style (make-style)) (kind :swap))
  "A KIND drag of a in the tree (share-h () a b), grabbed at *SWAP-GRAB* and moved
to POINT, evaluated under STYLE."
  (drag-moved-to (grabbed-drag kind '(share-h () a b) 'a *swap-grab* :style style)
                 point))



;;; Drop outlines (SL-040 PHASE-06): the pure chrome for a carried item's
;;; grabbed outline and its landing hint. Every test that draws binds all three
;;; outline parameters to its own values (STD-001).

(defun drop-drag-state (item plan &key (kind :move) proposal hint
                                    (past-threshold-p t))
  "A KIND drag of ITEM in PLAN carrying PROPOSAL and HINT, past its threshold
when PAST-THRESHOLD-P."
  (let ((drag (if (eq kind :move)
                  (drop-drag item '(0 . 0) plan)
                  (make-drag :kind kind :cell :cell
                             :window (first (item-windows item))
                             :start '(0 . 0) :plan plan :item item))))
    (drag-updated drag :proposal proposal :hint hint
                       :past-threshold-p past-threshold-p)))

(defun drop-outlines-of (drag plan)
  "DROP-OUTLINES of DRAG in PLAN with PLAN's placed bars."
  (drop-outlines drag plan (placed-bars plan)))

(defun drop-frame (role colour x y width height)
  "The four outline items of a ROLE (:grabbed or :hint) frame of the rect at
X Y WIDTH HEIGHT in COLOUR, at the bound *DROP-OUTLINE-WIDTH*."
  (let ((stroke *drop-outline-width*))
    (flet ((strip (edge sx sy sw sh)
             `((:drop ,role ,edge) (:screen ,sx ,sy) ,sw ,sh
               ((:fill 0 0 ,sw ,sh ,colour)))))
      (list (strip :top x y width stroke)
            (strip :bottom x (+ y (- height stroke)) width stroke)
            (strip :left x (+ y stroke) stroke (- height (* 2 stroke)))
            (strip :right (+ x (- width stroke)) (+ y stroke) stroke
                   (- height (* 2 stroke)))))))

(test drop-outlines-draw-nothing-except-the-grabbed-frame-when-placing-refused
  (with-drop-outline-style ()
    (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                 :style (test-style)))
           (tile (rect-form (placement-rect (plan-placement plan 'a))))
           (hint (rect 20 30 100 50))
           (proposal (proposal :beside :target 'b :where :right))
           (grabbed (apply #'drop-frame :grabbed *test-drop-grabbed-colour* tile)))
      (is-false (drop-outlines-of nil plan) "a NIL drag")
      (dolist (kind '(:resize :swap))
        (is-false (drop-outlines-of
                   (drop-drag-state 'a plan :kind kind
                                    :proposal proposal :hint hint)
                   plan)
                  "a ~S drag" kind))
      (is-false (drop-outlines-of
                 (drop-drag-state 'a plan :proposal proposal :hint hint
                                  :past-threshold-p nil)
                 plan)
                "a :move below the threshold")
      (is-false (drop-outlines-of
                 (drop-drag-state 'a plan :proposal (proposal :box) :hint hint)
                 plan)
                "a live box")
      (is-chrome grabbed
                 (drop-outlines-of
                  (drop-drag-state 'a plan :proposal nil :hint hint) plan)
                 "placing with a refused proposal")
      (is-chrome (append grabbed
                         (drop-frame :hint
                                     (getf *test-drop-hint-colours* :beside)
                                     20 30 100 50))
                 (drop-outlines-of
                  (drop-drag-state 'a plan :proposal proposal :hint hint) plan)
                 "placing beside with a hint"))))

(test drop-outlines-colour-each-hint-by-the-proposals-operation
  (with-drop-outline-style ()
    (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                 :style (test-style)))
           (tile (rect-form (placement-rect (plan-placement plan 'a))))
           (hint (rect 10 20 30 40))
           (grabbed (apply #'drop-frame :grabbed *test-drop-grabbed-colour* tile)))
      (dolist (spec '((:beside #x0a0a0aff) (:band #x0b0b0bff)
                      (:join #x0c0c0cff) (:swap #x0d0d0dff)
                      (:float #x0e0e0eff)))
        (destructuring-bind (operation colour) spec
          (is-chrome (append grabbed
                             (drop-frame :hint colour 10 20 30 40))
                     (drop-outlines-of
                      (drop-drag-state 'a plan :proposal (proposal operation)
                                            :hint hint)
                      plan)
                     (format nil "~S" operation)))))))

(test drop-outlines-frame-a-window-tile
  (with-drop-outline-style ()
    (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                 :style (test-style)))
           (tile (rect-form (placement-rect (plan-placement plan 'a)))))
      (is-chrome (apply #'drop-frame :grabbed *test-drop-grabbed-colour* tile)
                 (drop-outlines-of
                  (drop-drag-state 'a plan :proposal nil) plan)))))

(test drop-outlines-frame-a-containers-rect
  (with-drop-outline-style ()
    (let* ((plan (evaluated-plan '(share-h () a (share-v () b c))
                                 :history '(b) :area *wide-area*
                                 :style (test-style)))
           (container (tree-container-of (plan-tree plan) 'b))
           (rect (rect-form (container-entry-rect
                             (container-entry-of plan container)))))
      (is-chrome (apply #'drop-frame :grabbed *test-drop-grabbed-colour* rect)
                 (drop-outlines-of
                  (drop-drag-state container plan :proposal nil) plan)))))

(test drop-outlines-frame-a-whole-float
  (with-drop-outline-style ()
    (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                 :style (test-style)
                                 :floating (floats-in-box 'f)))
           (rect (rect-form (placement-rect (plan-placement plan 'f)))))
      (is (eq :floating (plan-layer plan 'f)) "fixture: f is a float")
      (is-chrome (apply #'drop-frame :grabbed *test-drop-grabbed-colour* rect)
                 (drop-outlines-of
                  (drop-drag-state 'f plan :proposal nil) plan)))))

(test drop-outlines-resolve-a-container-rebuilt-under-the-same-id
  (with-drop-outline-style ()
    (let* ((old-tree (stamped '(share-h () a (share-v () b c))))
           (old (tree-container-of old-tree 'b))
           (id (container-id old))
           (new-tree (tree-set-weight (tree-set-weight old-tree 'b 2) 'a 2))
           (new (tree-container-of new-tree 'b))
           (plan (evaluated-plan new-tree :area *wide-area*
                                            :style (test-style)))
           (rect (rect-form (container-entry-rect
                             (container-entry-of plan new)))))
      (is (equal id (container-id new)) "fixture: the id is kept")
      (is (not (eq old new)) "fixture: the drag item is an older container")
      (is-chrome (apply #'drop-frame :grabbed *test-drop-grabbed-colour* rect)
                 (drop-outlines-of
                  (drop-drag-state old plan :proposal nil) plan)))))

(test drop-outlines-draw-only-the-hint-for-a-hidden-tab
  (with-drop-outline-style ()
    (let* ((plan (evaluated-plan '(tabbed () a b) :history '(b)
                                 :area *wide-area* :style (test-style)))
           (hint (rect 20 30 100 50)))
      (is-chrome (drop-frame :hint (getf *test-drop-hint-colours* :beside)
                             20 30 100 50)
                 (drop-outlines-of
                  (drop-drag-state 'a plan :proposal (proposal :beside) :hint hint)
                  plan)))))

(test drop-outlines-give-a-small-hint-rect-the-thinner-stroke
  (with-drop-outline-style (:width 3)
    (let* ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                 :style (test-style)))
           (tile (rect-form (placement-rect (plan-placement plan 'a))))
           (hint (rect 10 20 4 4))
           (colour (getf *test-drop-hint-colours* :beside)))
      (is-chrome
       (append (apply #'drop-frame :grabbed *test-drop-grabbed-colour* tile)
               `(((:drop :hint :top) (:screen 10 20) 4 2
                  ((:fill 0 0 4 2 ,colour)))
                 ((:drop :hint :bottom) (:screen 10 22) 4 2
                  ((:fill 0 0 4 2 ,colour)))))
       (drop-outlines-of
        (drop-drag-state 'a plan :proposal (proposal :beside) :hint hint)
        plan)))))

(test drop-key-names-the-drop-role-and-edge
  (is (equal '(:drop :grabbed :top) (drop-key :grabbed :top)))
  (is (equal '(:drop :hint :left) (drop-key :hint :left))))

;;; shown plan (SL-013 PHASE-02): chrome under a shown zoom. A tabbed root
;;; holding a and b, a active and selected, under the chrome test style (a
;;; reserved ring, tab bars, a selection outline).

(defun zoom-chrome (marks &key shown-p)
  "The desired chrome of the tabbed root (a b), a active, focused and
selected, with MARKS (a's) given to a; of the shown plan when SHOWN-P."
  (let* ((rule (marked-plan '(tabbed () a b) (list (cons 'a marks))
                            :history '(a) :area *wide-area*
                            :style (chrome-test-style)))
         (plan (if shown-p (show-zoom rule #'no-requests *output-rect*) rule)))
    (desired-chrome plan (reported-sizes plan) #'title-of 'a
                    (list (the-container plan)))))

(defun ring-edges-of (window items)
  "The edges of the ring strips of WINDOW among ITEMS."
  (loop for item in (chrome-of-kind :ring items)
        for key = (chrome-item-key item)
        when (eq window (chrome-key-window key))
          collect (third key)))

(test a-tiled-window-has-bar-outline-and-rings
  ;; the baseline the zoom tests below take chrome away from
  (let ((items (zoom-chrome '(:fullscreen :on))))
    (is (equal '((:bar 1)) (mapcar #'chrome-item-key (chrome-of-kind :bar items))))
    (is (= 4 (length (chrome-of-kind :selection items))))
    (is (equal '(:top :bottom :left :right) (ring-edges-of 'a items)))))

(test under-a-shown-fullscreen-zoom-there-is-no-bar-outline-or-ring-for-it
  (let ((items (zoom-chrome '(:fullscreen :on) :shown-p t)))
    (is (null (chrome-of-kind :bar items)))
    (is (null (chrome-of-kind :selection items)))
    (is (null (ring-edges-of 'a items)))
    ;; b is hidden under the zoom and draws no bar of its own, so it shows no
    ;; ring either (RV-113 F-1)
    (is (null (ring-edges-of 'b items)))))

(test under-a-shown-maximized-zoom-the-window-keeps-its-rings
  (let ((items (zoom-chrome '(:maximized :on) :shown-p t)))
    (is (equal '(:top :bottom :left :right) (ring-edges-of 'a items)))
    ;; the container is hidden: no bar and no outline
    (is (null (chrome-of-kind :bar items)))
    (is (null (chrome-of-kind :selection items)))))

;;; The raise list (SL-016 PHASE-07, design § Stacking and render): one pure
;;; function decides the stack, bottom to top. Plans and chrome items are
;;; literals; a float is a window of TILED-PLAN's :FLOATING.

(defparameter *stacked-plan*
  '((a 0 0 10 10) (b 10 0 10 10) (c 2 2 5 5) (d 4 4 5 5))
  "Tiles a and b side by side and floats c and d lying over them, d last in plan
order: the order a render raises them in.")

(defun floats-over-tiles (&key history (tiles *stacked-plan*) (floating '(c d)))
  "TILED-PLAN of TILES, the windows FLOATING floating."
  (tiled-plan tiles :history history :floating floating))

(defun raised (plan keys focused)
  "RAISE-OPERATIONS of one cell's display of PLAN, a SAMPLE-ITEM per key of KEYS
in that order, and FOCUSED. A shadow's item sits below its window, as desired
chrome puts it, and any other on the screen."
  (one-cell-raise plan
                  (mapcar (lambda (key)
                            (sample-item key :origin
                                         (if (eq :shadow (chrome-key-kind key))
                                             (list :window-below (chrome-key-window key) 0 0)
                                             (list :screen 0 0))))
                          keys)
                  focused))

(defparameter *all-chrome-keys*
  `((:ring a :top) (:shadow c 0 :right) (:bar 7) (:selection 0 :top) (:selection 0 :left)
    ,(drop-key :grabbed :top) ,(drop-key :hint :top))
  "Chrome of every kind, in DESIRED-CHROME's order: rings, shadows, bars, the
selection outline, the drop outlines.")

(test with-a-tile-focused-it-is-raised-then-the-bars-the-rings-the-floats-and-the-outlines
  (is (equal `((:top a) (:raise-chrome (:bar 7)) (:raise-chrome (:ring a :top))
               (:top c) (:top d)
               (:raise-chrome (:selection 0 :top)) (:raise-chrome (:selection 0 :left))
               (:raise-chrome ,(drop-key :grabbed :top))
               (:raise-chrome ,(drop-key :hint :top)))
             (raised (floats-over-tiles) *all-chrome-keys* 'a))))

(test with-a-float-focused-no-tile-is-raised-and-the-float-is-raised-last-of-the-windows
  (let ((operations (raised (floats-over-tiles) '((:bar 7) (:selection 0 :top)) 'd)))
    (is (equal '((:raise-chrome (:bar 7)) (:top c) (:top d)
                 (:raise-chrome (:selection 0 :top)))
               operations))
    (is (equal '(:top d) (car (last (remove :raise-chrome operations :key #'first))))
        "the focused float is not the last window raised")
    (is (null (intersection '((:top a) (:top b)) operations :test #'equal))
        "a tile was raised")))

(test floats-are-raised-in-plan-order-after-the-focused-tile
  (let ((plan (floats-over-tiles :tiles '((a 0 0 10 10) (d 4 4 5 5) (c 2 2 5 5)))))
    (is (equal '((:top d) (:top c)) (raised plan '() nil)) "no focus")
    (is (equal '((:top a) (:top d) (:top c)) (raised plan '() 'a)) "a tile focused")))

(test a-hidden-float-and-a-hidden-focused-tile-are-not-raised
  (let ((plan (floats-over-tiles
               :tiles '((a 0 0 10 10 :hidden) (b 10 0 10 10) (c 2 2 5 5 :hidden)
                        (d 4 4 5 5)))))
    (is (equal '((:top d)) (raised plan '() 'a)) "a hidden focused tile")
    (is (equal '((:top d)) (raised plan '() 'c)) "a hidden focused float")
    (is (equal '((:top b) (:top d)) (raised plan '() 'b)) "fixture: a visible tile is")))

(test a-focused-window-the-plan-lacks-is-not-raised
  (is (equal '((:top c) (:top d)) (raised (floats-over-tiles) '() 'z))))

(test outline-operations-raise-drop-keys-and-selection-in-desired-order
  (let* ((keys (list (drop-key :hint :left) '(:selection 0 :top)
                     (drop-key :hint :top) (drop-key :grabbed :top)
                     '(:selection 0 :left) (drop-key :grabbed :bottom)))
         (others '((:ring a :top) (:bar 7)))
         (desired (mapcar #'sample-item (append others keys others)))
         (operations (outline-operations desired)))
    (is (equal (mapcar (lambda (key) (list :raise-chrome key)) keys)
               operations)
        "outline raises: ~S" operations)))

(test drop-outlines-are-raised-after-the-floats
  (is (equal '((:top a) (:top c) (:top d)
               (:raise-chrome (:drop :grabbed :top))
               (:raise-chrome (:drop :hint :left)))
             (raised (floats-over-tiles)
                     '((:drop :grabbed :top) (:drop :hint :left)) 'a))))

(test rings-are-raised-after-the-bars-and-before-the-floats
  ;; DEC-242: a ring band that a bar abuts must paint over that bar, so every
  ;; ring is raised above every bar; a float still paints over a tile's ring,
  ;; and a ring is raised with no window focused too, a folded strip's ring
  ;; having no drawn window of its own.
  (is (equal '((:top a) (:raise-chrome (:bar 7)) (:raise-chrome (:ring a :top))
               (:top c) (:top d))
             (raised (floats-over-tiles) '((:ring a :top) (:bar 7)) 'a)))
  (is (equal '((:raise-chrome (:ring a :top)) (:raise-chrome (:ring b :left)))
             (raised (floats-over-tiles :floating '())
                     '((:ring a :top) (:ring b :left)) nil))))

(test each-float-raises-its-own-rings-before-its-client
  ;; ISS-032: c and d overlap. The front ring must cover the rear client,
  ;; and the front client must still cover the rear ring.
  (is (equal '((:top a) (:raise-chrome (:ring c :top)) (:raise-chrome (:ring c :right))
               (:top c) (:raise-chrome (:ring d :top)) (:top d)
               (:raise-chrome (:selection 0 :top)))
             (raised (floats-over-tiles)
                     '((:ring c :top) (:ring d :top) (:ring c :right) (:selection 0 :top))
                     'a)))
  (is (equal '((:raise-chrome (:ring d :top)) (:top d))
             (raised (floats-over-tiles :tiles '((c 2 2 5 5 :hidden) (d 4 4 5 5)))
                     '((:ring c :top) (:ring d :top)) 'd))
      "a hidden float cannot contribute a ring raise"))

(test each-float-raises-its-own-title-with-its-rings
  ;; IMP-158: the front float covers the rear one's title, and no title is
  ;; raised with the tiles' bars
  (is (equal '((:top a) (:raise-chrome (:bar :child a)) (:raise-chrome (:ring a :top))
               (:raise-chrome (:ring c :top)) (:raise-chrome (:bar :child c)) (:top c)
               (:raise-chrome (:bar :child d)) (:top d))
             (raised (floats-over-tiles)
                     '((:ring a :top) (:ring c :top)
                       (:bar :child a) (:bar :child d) (:bar :child c))
                     'a))))

(test a-shaded-floats-bar-is-raised-above-the-tiles
  ;; b is a minimised tile, f a shaded float, g an open one
  (flet ((raised (stacking)
           (let ((plan (evaluated-plan '(share-h () a (:minimised b))
                                       :stacking stacking :style (flat-barred-style)
                                       :floating (floats-in-box '(f :minimised :on) 'g))))
             (one-cell-raise plan (desired-chrome plan (reported-sizes plan)
                                                  #'string 'a '())
                             'a))))
    (is (equal '((:top a) (:raise-chrome (:bar :child b))
                 (:raise-chrome (:bar :child f)) (:top g))
               (raised '(g f))))
    (is (equal '((:top a) (:raise-chrome (:bar :child b)) (:top g)
                 (:raise-chrome (:bar :child f)))
               (raised '(f g))))))

(test shadow-strips-are-never-raised
  (let ((keys '((:shadow c 0 :right) (:shadow c 0 :bottom) (:shadow d 1 :right))))
    (is (equal (raised (floats-over-tiles) '() nil)
               (raised (floats-over-tiles) keys nil))
        "shadow items added to the raise list")
    (is (equal (raised (floats-over-tiles) *all-chrome-keys* 'a)
               (raised (floats-over-tiles)
                       (remove :shadow *all-chrome-keys* :key #'first) 'a))
        "a shadow among the other chrome changed the raise list")))

(test with-no-floats-and-a-tile-focused-the-list-is-the-order-before-floats
  ;; the tile, every bar in desired order, the rings, the selection strips, the
  ;; drop strips: what render-operations' last :top and the screen-chrome loop
  ;; made
  (is (equal `((:top b) (:raise-chrome (:bar 9)) (:raise-chrome (:bar 7))
               (:raise-chrome (:ring b :top))
               (:raise-chrome (:selection 0 :top)) (:raise-chrome (:selection 0 :left))
               (:raise-chrome ,(drop-key :grabbed :top)))
             (raised (floats-over-tiles :floating '())
                     `((:ring b :top) (:bar 9) (:bar 7) (:selection 0 :top)
                       (:selection 0 :left) ,(drop-key :grabbed :top))
                     'b))
      "the bars keep desired order, not their keys' order"))

(defun shown-float-plan (zoom)
  "The shown plan of the tile a with the float f, f focused and showing ZOOM."
  (show-in-output (marked-plan '(share-h () a) '()
                               :history '(f) :area *wide-area*
                               :floating (floats-in-box (list 'f zoom :on)))))

(test under-a-zoom-at-most-the-zoom-window-and-the-outlines-are-raised
  (let ((outline '((:selection 0 :top))))
    (is (equal '((:top a) (:raise-chrome (:selection 0 :top)))
               (raised (zoomed-plan :fullscreen) outline 'a))
        "a zoomed tile")
    (is (equal '((:top f) (:raise-chrome (:selection 0 :top)))
               (raised (shown-float-plan :fullscreen) outline 'a))
        "a tile the float's zoom hides is not raised, though it is focused")
    (is (equal '((:top f) (:raise-chrome (:selection 0 :top)))
               (raised (shown-float-plan :fullscreen) outline 'f))
        "a zoomed float, the only float shown")
    (is (equal '((:top f) (:raise-chrome (:selection 0 :top)))
               (raised (shown-float-plan :maximized) outline 'f)))))

(test render-operations-raises-nothing
  (let ((plan (floats-over-tiles)))
    (is (render-operations plan '(a b c d) (reported-sizes plan))
        "fixture: the plan shows windows")
    (is (null (find :top (render-operations plan '(a b c d) (reported-sizes plan))
                    :key #'first)))))

;;; Bars under a zoom (SL-024): a fullscreen plan publishes none, and a
;;; maximised window's title is the window's own, active while the seat's focus
;;; is elsewhere

(test fullscreen-publishes-no-bars-and-leaving-the-zoom-restores-them
  ;; the same tree, unzoomed and fullscreen: the shared tab bar is there and
  ;; then gone, with no other bar to take its place; the plan with no zoom is
  ;; the rule plan itself, so leaving the zoom restores the bar untouched
  (let* ((style (barred-style))
         (unzoomed (marked-plan '(tabbed () a b) nil :area *wide-area*
                                :history '(a) :style style))
         (zoomed (marked-plan '(tabbed () a b) '((a :fullscreen :on))
                              :area *wide-area* :history '(a) :style style)))
    (is (equal '(:tab) (mapcar #'bar-kind (plan-bars unzoomed)))
        "fixture: the group's tab row is a bar")
    (is (null (bars-of (show-in-output zoomed))))
    (is (eq unzoomed (show-in-output unzoomed))
        "with no zoom the shown plan is the rule plan itself")))

(test fullscreen-publishes-no-title-bar-even-where-the-style-gives-titles
  ;; share-h and accordion under title bars: both publish titles unzoomed, and a
  ;; fullscreen window publishes none of them -- not in the plan's bars, and so
  ;; not in the bars drawn from them
  (dolist (form '((share-h () a b) (accordion () a b c)))
    (let* ((style (barred-style :title-bars t))
           (unzoomed (marked-plan form nil :area *wide-area*
                                  :history '(a) :style style))
           (fullscreen (show-in-output
                        (marked-plan form '((a :fullscreen :on))
                                     :area *wide-area* :history '(a)
                                     :style style))))
      (is (find :title (plan-bars unzoomed) :key #'bar-kind)
          "fixture: ~S publishes a title" form)
      (is (member '(:bar :child a) (bar-keys unzoomed) :test #'equal)
          "fixture: ~S draws a's bar" form)
      (is (null (plan-bars fullscreen)) "~S" form)
      (is (null (bar-keys fullscreen)) "~S" form))))

(test a-maximised-title-paints-the-active-face-while-the-focus-is-elsewhere
  ;; a is maximised and its title is a's own: the seat's focus on b leaves a's
  ;; title active, the focus on a makes it focused, and neither takes the tab
  ;; palette
  (let* ((style (barred-style :title-bars t))
         (maximised (show-in-output
                     (marked-plan '(share-h () a b) '((a :maximized :on))
                                  :area *wide-area* :history '(a) :style style))))
    (is (equal '((:bar :child a)) (bar-keys maximised)))
    (is (equal (style-bar-active style)
               (step-colours (personal-steps-of maximised 'a 'elsewhere))))
    (is (equal (style-bar-focused style)
               (step-colours (personal-steps-of maximised 'a 'a))))))

;;; What the pixel ends as (SL-024 RV-113 F-13, F-14, F-15). A ring frames its
;;; item from outside and is raised after every bar (DEC-242), so where a
;;; focused frame meets a bar, or another item's frame, the pixel is the focused
;;; band's or the focused item's own: never a sibling's unfocused band. The frame
;;; is two bands over three pixels, 1px inner and 2px outer, bright over the
;;; focused item and dark over any other; a bar draws its 1px border in tan.

(defparameter *seam-inner-focused* #xff0000ff)
(defparameter *seam-outer-focused* #xff1111ff)
(defparameter *seam-inner-unfocused* #x00ff00ff)
(defparameter *seam-outer-unfocused* #x002200ff)
(defparameter *seam-border* #xa89984ff)

(defun seam-style (&rest keys)
  "BARRED-STYLE with the frame above, unreserved as the shipped style's rings
are, its 1px bar border in *SEAM-BORDER*, and KEYS."
  (apply #'barred-style
         :rings (list (list 1 *seam-inner-focused* *seam-inner-unfocused* nil)
                      (list 2 *seam-outer-focused* *seam-outer-unfocused* nil))
         :bar-border *seam-border*
         keys))

(defun pixel-in-p (rect x y)
  "True when the (x y width height) RECT covers the pixel (X Y)."
  (destructuring-bind (rx ry width height) rect
    (and (<= rx x) (< x (+ rx width)) (<= ry y) (< y (+ ry height)))))

(defun final-colour-at (plan items focused x y)
  "The colour the pixel (X Y) ends as when ITEMS are raised in RAISE-OPERATIONS
order over PLAN's windows: the last opaque :fill covering it, else :client where
a window does, else :background."
  (let ((colour :background))
    (dolist (operation (one-cell-raise plan items focused) colour)
      (ecase (first operation)
        (:top
         (let ((rect (rect-form (placement-rect
                                 (plan-placement plan (second operation))))))
           (when (pixel-in-p rect x y) (setf colour :client))))
        (:raise-chrome
         (let ((item (find (second operation) items
                           :key #'chrome-item-key :test #'equal)))
           (when item
             (multiple-value-bind (x0 y0) (item-position plan item)
               (dolist (step (chrome-item-picture item))
                 (when (eq :fill (first step))
                   (destructuring-bind (sx sy width height step-colour)
                       (rest step)
                     (when (pixel-in-p (list (+ x0 sx) (+ y0 sy) width height)
                                       x y)
                       (setf colour step-colour)))))))))))))

(defun seam-row (plan items focused form row)
  "The final colours across FORM, an item's (x y width height), at ROW: just
inside its left edge, at its middle and just inside its right edge."
  (destructuring-bind (x y width height) form
    (declare (ignore y height))
    (loop for column in (list (+ x 2) (+ x (floor width 2)) (- (+ x width) 3))
          collect (final-colour-at plan items focused column row))))

(defun seam-band (plan items focused form row &rest colours)
  "Whether each row from ROW down, taking a colour from COLOURS in order, reads
uniformly across FORM's width."
  (loop for colour in colours
        for offset from 0
        always (equal (list colour colour colour)
                      (seam-row plan items focused form (+ row offset)))))

(defun seam-edge (plan items focused form row)
  "The final colours of ROW either side of FORM's frame: its left flank's inner
pixel then its two outer pixels, and the same outside its right edge."
  (destructuring-bind (x y width height) form
    (declare (ignore y height))
    (loop for column in (list (- x 1) (- x 2) (- x 3)
                              (+ x width) (+ x width 1) (+ x width 2))
          collect (final-colour-at plan items focused column row))))

(test a-folded-strips-bottom-ring-does-not-cover-the-focused-childs-bar-seam
  ;; A tabbed root over an accordion, focused on the open b with a folded above
  ;; it: a's strip ends on b's item top, where b's own title begins. The focused
  ;; top ring's three pixels are a's strip's last rows, then b's bar: its 1px
  ;; tan border on the seam row and its focused face below. a's unfocused bottom
  ;; ring, raised with the rings and so after b's bar, must not reach into it.
  (let* ((style (seam-style :title-bars t :inner-gap 0))
         (plan (barred-plan '(tabbed () (accordion () a b c) d)
                            :history '(b) :style style))
         (items (chrome-of plan :focused 'b))
         (form (window-item-form plan 'b))
         (above (window-item-form plan 'a))
         (face (first (style-bar-focused style)))
         (y (second form)))
    (is (= (+ (second above) (fourth above)) y)
        "fixture: the folded strip above ends where b's item begins")
    (is (seam-band plan items 'b form (- y 3)
                   *seam-outer-focused* *seam-outer-focused*
                   *seam-inner-focused*)
        "the focused ring's three pixels cover the shared boundary")
    (is (seam-band plan items 'b form y *seam-border*)
        "b's own 1px tan border, directly below the focus ring")
    (is (seam-band plan items 'b form (1+ y) face face)
        "and b's focused face directly below its border")))

(test the-focused-items-bottom-corner-joins-its-side-over-a-lower-strip
  ;; A plain accordion, b open and focused, a folded above and c below: c's strip
  ;; begins on b's item's lower edge, so c's unfocused frame starts on the rows
  ;; of b's focused bottom ring. The corner is b's: the ring's inner pixel runs
  ;; to both ends and the outer 2px wraps outside them.
  (let* ((style (seam-style :title-bars t :inner-gap 0))
         (plan (barred-plan '(accordion () a b c) :history '(b) :style style))
         (items (chrome-of plan :focused 'b))
         (form (window-item-form plan 'b))
         (bottom (+ (second form) (fourth form))))
    (is (= (second (window-item-form plan 'c)) bottom)
        "fixture: the folded strip below begins on b's lower edge")
    (is (seam-band plan items 'b form bottom
                   *seam-inner-focused* *seam-outer-focused*
                   *seam-outer-focused*)
        "the focused bottom band runs whole across the shared bar edge")
    (is (equal (list *seam-inner-focused* *seam-outer-focused*
                     *seam-outer-focused* *seam-inner-focused*
                     *seam-outer-focused* *seam-outer-focused*)
               (seam-edge plan items 'b form bottom))
        "the inner pixel reaches both corners and the outer 2px wraps them")))

(test the-focused-items-bottom-ring-keeps-both-outer-rows-over-a-lower-client
  ;; share-v with a 4px gap and a 3px frame, neither window barred: a's item ends
  ;; 4 rows above b's, so b's unfocused top ring, 3 rows, would cover the last
  ;; two rows of a's bottom band. Those rows are a's: the focused frame reads
  ;; whole, its inner pixel nearest the item and both outer rows outside it,
  ;; across the full width and round both corners; b keeps the last row of its
  ;; own top ring.
  (let* ((style (seam-style :inner-gap 4))
         (plan (barred-plan '(share-v () a b) :history '(a) :style style))
         (items (chrome-of plan :focused 'a))
         (form (window-item-form plan 'a))
         (bottom (+ (second form) (fourth form))))
    (is (= 4 (- (second (window-item-form plan 'b)) bottom))
        "fixture: the items are one ring width and a row apart")
    (is (seam-band plan items 'a form bottom
                   *seam-inner-focused* *seam-outer-focused*
                   *seam-outer-focused*)
        "the focused bottom band runs whole above the window below")
    (is (equal (list *seam-inner-focused* *seam-outer-focused*
                     *seam-outer-focused* *seam-inner-focused*
                     *seam-outer-focused* *seam-outer-focused*)
               (seam-edge plan items 'a form bottom))
        "the inner pixel reaches both corners and the outer 2px wraps them")
    (is (seam-band plan items 'a form (+ bottom 3) *seam-inner-unfocused*)
        "and the lower window keeps the last row of its own top ring")))

(test a-shared-tab-focus-frame-wraps-the-whole-bar-and-content
  (let* ((style (seam-style :inner-gap 8
                            :inner-border (list :width 1
                                                :focused *seam-border*
                                                :unfocused *seam-border*)))
         (plan (barred-plan '(tabbed () a b) :history '(a) :style style))
         (items (chrome-of plan :focused 'a))
         (frame '(4 4 992 592)))
    (is (equal '(5 24 990 571) (window-form plan 'a))
        "the client fills the pane below its 20px bar, inside its border")
    (is (equal (window-item-form plan 'a) (window-item-form plan 'b))
        "both tabs keep the same proposal when visibility changes")
    (is (seam-band plan items 'a frame (- (second frame) 3)
                   *seam-outer-focused* *seam-outer-focused*
                   *seam-inner-focused* *seam-border*)
        "the focus stroke runs directly outside the whole tab bar")
    (is (seam-band plan items 'a frame (+ (second frame) 19) *seam-border* :client)
        "the bar's bottom border meets the client with no intervening ring")
    (loop for x in (list (first frame) (1- (+ (first frame) (third frame))))
          do (is (equal *seam-border* (final-colour-at plan items 'a x (+ (second frame) 10))))
             (is (equal *seam-border* (final-colour-at plan items 'a x (+ (second frame) 30)))))))

(test a-nested-tab-child-keeps-its-own-ring-below-the-shared-bar
  (let* ((style (seam-style :inner-gap 8))
         (plan (barred-plan '(tabbed () (share-h () a b) c)
                            :history '(a) :style style))
         (items (chrome-of plan :focused 'a))
         (frame (window-item-form plan 'a))
         (y (second frame)))
    (is (= 24 y) "the split leaf lies against the shared bar")
    (is (seam-band plan items 'a frame (- y 3)
                   *seam-outer-focused* *seam-outer-focused*
                   *seam-inner-focused*))
    (is (equal :background (final-colour-at plan items 'a 500 -1))
        "no focus frame across the parent bar")))

(test an-unfocused-stack-bar-shares-its-seam-with-the-strip-below
  ;; An accordion focused on a with c and d folded below it: d's folded strip
  ;; begins where c's bar ends, so the two unfocused bars share one seam row.
  ;; Deriving the seam from d's item, the seam row must read the bars' 1px tan
  ;; border to both extreme columns and in the middle, with their inactive faces
  ;; either side, and neither neighbour may lose its edge.
  (let* ((style (seam-style :title-bars t))
         (plan (barred-plan '(accordion () a b c d e) :history '(a) :style style))
         (items (chrome-of plan :focused 'a))
         (c (window-item-form plan 'c))
         (d (window-item-form plan 'd))
         (seam (second d))
         (face (first (style-bar-inactive style)))
         (left (first d))
         (right (1- (+ (first d) (third d)))))
    (is (= (+ (second c) (fourth c)) seam)
        "fixture: d's strip begins on c's bar's lower edge")
    (dolist (x (list left right))
      (is (equal *seam-border* (final-colour-at plan items 'a x seam))
          "the seam row keeps its border at x ~D" x)
      (is (equal *seam-border* (final-colour-at plan items 'a x (1- seam)))
          "c's side border reaches the seam at x ~D" x)
      (is (equal *seam-border* (final-colour-at plan items 'a x (1+ seam)))
          "d's side border continues below the seam at x ~D" x))
    (is (equal *seam-border* (final-colour-at plan items 'a (floor (+ left right) 2)
                                              seam))
        "the seam's border runs unbroken through the middle")
    (is (equal face (final-colour-at plan items 'a (floor (+ left right) 2)
                                     (1- seam)))
        "with c's face above, not c's ring")
    (is (equal face (final-colour-at plan items 'a (floor (+ left right) 2)
                                     (1+ seam)))
        "and d's face below, not d's ring")))

(test a-tabs-face-follows-its-entrys-active-child-not-a-synthetic-history
  ;; the plan's own history can differ from the one its entries were evaluated
  ;; with (SL-024): the tab face keeps the entry's active child, so falling
  ;; back to a synthetic history must not repaint a different tab as active
  (let* ((plan (barred-plan '(tabbed () a b) :history '(a)))
         (synthetic (orrery.model::plan-with plan :history '(b))))
    (is (equalp (tab-steps plan) (tab-steps synthetic)))))

;;; Borders (ISS-035). The inner border lies inside the edge of the box a window
;;; and its bar share, and the bar lies over it. With no gap neighbouring boxes
;;; overlap by the border and so share one line: a bar's colour wins it, then the
;;; focused window's. The outer border lies just outside the box.

(defparameter *inner-focused* #xff0000ff)
(defparameter *inner-unfocused* #x00ff00ff)
(defparameter *outer-unfocused* #x0000ffff)

(defun bordered-style (&rest keys)
  "BARRED-STYLE with a bar border and an inner border, no gap and no rings, and
KEYS."
  (apply #'barred-style
         (append keys
                 (list :inner-gap 0 :rings '() :bar-border *seam-border*
                       :inner-border (inner-border 1)))))

(defun inner-border (width)
  "An inner border WIDTH wide, in the colours above."
  (list :width width :focused *inner-focused* :unfocused *inner-unfocused*))

(defun bordered-plan (form style)
  "FORM in an area whose tiles fill 1000x600 under STYLE, beside the border its
boxes share: (0 0 1001 601) for a 1px one."
  (let ((overlap (orrery.model::seam-overlap style)))
    (barred-plan form :area (rect 0 0 (+ 1000 overlap) (+ 600 overlap))
                      :style style)))

(defun row-colours (plan focused row &rest columns)
  "The final colours of COLUMNS of ROW in PLAN with FOCUSED focused, nil where no
chrome paints."
  (let ((items (chrome-of plan :focused focused)))
    (loop for column in columns
          for colour = (final-colour-at plan items focused column row)
          collect (and (integerp colour) colour))))

(test an-inner-border-continues-its-bars-border-exactly
  ;; with a 10px gap each tile is 500 wide (from 0.5 rounded): the tab pane's
  ;; box and the plain window's both show one line, at the box's first and last
  ;; column, beside the bar and below it alike, and focus moves no line
  (let* ((plan (barred-plan '(share-h () (tabbed () a b) c)
                            :style (bordered-style :inner-gap 10))))
    (is (equal '(6 25 488 569) (window-form plan 'a)))
    (is (equal '(506 6 488 588) (window-form plan 'c)))
    (loop for (focused a-colour c-colour)
            in (list (list 'a *inner-focused* *inner-unfocused*)
                     (list 'c *inner-unfocused* *inner-focused*))
          do (is (equal (list nil *seam-border* *seam-border* nil)
                        (row-colours plan focused 10 4 5 494 495))
                 "the bar's rows")
             (is (equal (list nil a-colour nil nil a-colour
                              nil c-colour nil)
                        (row-colours plan focused 300 4 5 6 493 494 495 505 506))
                 "the rows below the bar")
             (is (equal (list *seam-border*) (row-colours plan focused 24 250))
                 "the one line between the bar and its client is the bar's"))))

(test a-wide-inner-border-continues-its-bars-border-exactly
  ;; 3px: the bar's outline, the line under it and the sides below are all 3px,
  ;; and the client starts just inside
  (let ((plan (barred-plan '(share-h () (tabbed () a b) c)
                           :style (bordered-style :inner-gap 10
                                                  :inner-border (inner-border 3))))
        (bar (make-list 6 :initial-element *seam-border*))
        (pane (make-list 6 :initial-element *inner-focused*)))
    (is (equal '(8 25 484 567) (window-form plan 'a)))
    (is (equal `(nil ,@bar nil)
               (row-colours plan 'a 10 4 5 6 7 492 493 494 495)))
    (is (equal `(nil ,@pane nil nil nil)
               (row-colours plan 'a 300 4 5 6 7 492 493 494 495 8 491)))
    (dolist (row '(5 6 7 22 23 24))
      (is (equal (list *seam-border*) (row-colours plan 'a row 100))
          "row ~D of the bar's outline" row))
    (is (notany (lambda (row) (equal (list *seam-border*)
                                     (row-colours plan 'a row 100)))
                '(8 21 25))
        "and no more than 3 rows")))

(test abutting-windows-share-one-wide-line
  ;; 3px: one line over columns 500 to 502, a bar's beside the bar and the
  ;; focused window's below it; a's two tabs are parted by the same width
  (let ((plan (bordered-plan '(share-h () (tabbed () a b) c)
                             (bordered-style :inner-border (inner-border 3))))
        (bar (make-list 3 :initial-element *seam-border*))
        (pane (make-list 3 :initial-element *inner-focused*)))
    (dolist (focused '(a c))
      (is (equal `(,@bar nil) (row-colours plan focused 10 500 501 502 503)))
      (is (equal `(nil ,@pane nil)
                 (row-colours plan focused 300 499 500 501 502 503))))
    (is (equal bar (row-colours plan nil 10 251 252 253)) "the tab divider")
    (is (notany (lambda (colour) (eql colour *seam-border*))
                (row-colours plan nil 10 250 254)))))

(test a-wide-outer-border-shows-around-abutting-windows-not-between
  (let ((plan (bordered-plan '(share-h () a b)
                             (bordered-style
                              :padding '(5 5 5 5)
                              :outer-border (list :width 3 :reserved-p nil
                                                  :focused *outer-unfocused*
                                                  :unfocused *outer-unfocused*)))))
    (is (equal (list nil *outer-unfocused* *outer-unfocused* *outer-unfocused*
                     *inner-unfocused*)
               (row-colours plan nil 300 1 2 3 4 5)))
    (is (notany (lambda (colour) (eql colour *outer-unfocused*))
                (apply #'row-colours plan nil 300
                       (loop for x from 5 to 995 collect x))))))

(test abutting-plain-windows-share-one-line-in-the-focused-colour
  (let ((plan (bordered-plan '(share-h () a b) (bordered-style))))
    (loop for (focused colour) in (list (list 'a *inner-focused*)
                                        (list 'b *inner-focused*)
                                        (list nil *inner-unfocused*))
          do (is (equal (list nil colour nil)
                        (row-colours plan focused 300 499 500 501))))
    (is (equal (list *inner-unfocused* *inner-unfocused*)
               (row-colours plan nil 300 0 1000))
        "the group's own edges keep a whole line inside the area")))

(test a-bar-wins-the-line-it-shares-with-a-window-whatever-the-focus
  (let ((plan (bordered-plan '(share-h () (tabbed () a b) c) (bordered-style))))
    (dolist (focused '(a c))
      (is (equal (list *seam-border* nil)
                 (row-colours plan focused 10 500 501))
          "beside the bar")
      (is (equal (list nil *inner-focused* nil)
                 (row-colours plan focused 300 499 500 501))
          "below it, between two panes"))))

(test a-nested-bar-shares-the-line-of-the-bar-above-and-covers-no-client
  (let* ((plan (bordered-plan '(tabbed () (tabbed () a b) c) (bordered-style)))
         (boxes (mapcar #'placed-bar-box (placed-bars plan))))
    (is (equal '((0 0 1001 20) (0 19 1001 20)) boxes))
    (is (= 39 (second (window-form plan 'a))))))

(test an-unreserved-outer-border-shows-around-abutting-windows-not-between
  (let ((plan (bordered-plan '(share-h () a b)
                             (bordered-style
                              :padding '(5 5 5 5)
                              :outer-border (list :width 1 :reserved-p nil
                                                  :focused *outer-unfocused*
                                                  :unfocused *outer-unfocused*)))))
    (is (equal (list nil *outer-unfocused* *inner-unfocused* nil)
               (row-colours plan nil 300 3 4 5 6)))
    (is (equal (list *inner-unfocused* *outer-unfocused* nil)
               (row-colours plan nil 300 995 996 997)))
    (is (notany (lambda (colour) (eql colour *outer-unfocused*))
                (apply #'row-colours plan nil 300
                       (loop for x from 5 to 995 collect x))))))

(test an-outer-border-wraps-every-nested-tab-bar
  ;; three rows of tabs: the box of each bar's container starts at column 5 and
  ;; ends at 995, and the topmost bar at row 5; the border runs the group's
  ;; whole height, in the focused colour where the bar's container holds focus
  (let ((plan (bordered-plan '(tabbed () (tabbed () (tabbed () a b) c) d)
                             (bordered-style
                              :padding '(5 5 5 5)
                              :outer-border (list :width 1 :reserved-p nil
                                                  :focused *inner-focused*
                                                  :unfocused *outer-unfocused*)))))
    (loop for (focused colour) in (list (list 'a *inner-focused*)
                                        (list nil *outer-unfocused*))
          do (is (equal (list colour) (row-colours plan focused 4 300)) "the top")
             (dolist (row '(5 10 30 50 300))
               (is (equal (list nil colour colour nil)
                          (row-colours plan focused row 3 4 996 997))
                   "row ~D" row)))))

(test a-reserved-outer-border-is-one-shared-line-between-abutting-windows
  (let* ((plan (bordered-plan '(share-h () a b)
                              (bordered-style
                               :outer-border (list :width 1 :focused *outer-unfocused*
                                                   :unfocused *outer-unfocused*))))
         (columns (loop for x from 490 to 510 collect x))
         (colours (apply #'row-colours plan nil 300 columns)))
    (is (equal (list *inner-unfocused* *outer-unfocused* *inner-unfocused*)
               (remove nil colours)))))

(test an-accordion-with-a-gap-is-one-stack-in-the-box-a-window-would-fill
  ;; box (5 5 490 590), as d's is: the strips and the open child run its whole
  ;; width, each sharing one line with the next
  (let ((plan (barred-plan '(share-h () (accordion () a b c) d)
                           :history '(b)
                           :style (bordered-style :inner-gap 10))))
    (loop for (window form) in '((a (5 5 490 21)) (b (5 25 490 550))
                                 (c (5 574 490 21)) (d (505 5 490 590)))
          do (is (equal form (window-item-form plan window)) "~S" window))
    (is (equal '(6 45 488 529) (window-form plan 'b)))
    (loop for (row colour) in (list (list 4 nil) (list 5 *seam-border*)
                                    (list 25 *seam-border*)
                                    (list 573 nil) (list 574 *seam-border*)
                                    (list 594 *seam-border*) (list 595 nil))
          do (is (equal (list colour) (row-colours plan 'b row 250))
                 "row ~D" row))))

(test a-split-open-in-an-accordion-lines-up-with-its-strips
  (let ((plan (barred-plan '(accordion () (share-h () a b) c)
                           :history '(a) :style (bordered-style :inner-gap 10))))
    (destructuring-bind (x y width height) (window-item-form plan 'c)
      (declare (ignore height))
      (is (equal '(5 990) (list x width)))
      (dolist (window '(a b))
        (destructuring-bind (wx wy wwidth wheight) (window-item-form plan window)
          (is (= (1+ y) (+ wy wheight)) "~S meets the strip below" window)
          (is (<= x wx (+ wx wwidth) (+ x width))))))))

(test focus-reaches-the-nearest-of-windows-that-share-their-borders
  (let ((plan (bordered-plan '(share-h () a b c) (bordered-style))))
    (is (eq 'b (plan-neighbour plan (list 'a) :right)))
    (is (eq 'b (plan-neighbour plan (list 'c) :left)))))

(test a-container-border-frames-nested-containers-only
  (let ((plan (barred-plan '(share-h () (share-v () a b) c)
                           :style (bordered-style :inner-gap 10
                                                  :container-border 1))))
    (is (equal '(:top :bottom :left :right)
               (mapcar (lambda (item) (third (chrome-item-key item)))
                       (chrome-of-kind :container (chrome-of plan)))))
    (is (equal (list nil *inner-unfocused* nil *inner-unfocused* nil)
               (row-colours plan nil 300 4 5 250 494 495))
        "along the edge of its box, across the gap between its windows")
    (is (equal (list *inner-unfocused* *inner-unfocused* nil
                     nil *inner-unfocused* *inner-unfocused*)
               (row-colours plan nil 100 5 6 7 492 493 494))
        "with its windows' borders just inside")
    (is (equal '(506 6 488 588) (window-form plan 'c)))))

(test a-container-border-leaves-the-bars-in-it-level-with-its-neighbours
  ;; titled windows a and c side by side, a in a nested split: the bars meet in
  ;; one line and end on one row, and only a's client is inset
  (let* ((line *inner-unfocused*)
         (plan (bordered-plan '(share-h () (share-v () a b) c)
                              (bordered-style :container-border 1
                                              :title-bars t)))
         (bar (lambda (window)
                (placed-bar-box (find window (placed-bars plan)
                                      :key (lambda (placed)
                                             (bar-subject
                                              (orrery.model::placed-bar-bar
                                               placed))))))))
    (is (equal '(0 0 501 20) (funcall bar 'a)))
    (is (equal '(500 0 501 20) (funcall bar 'c)))
    (is (equal '(2 20 497 280) (window-form plan 'a)))
    (is (equal (list *seam-border* *seam-border*)
               (list (first (row-colours plan nil 10 0))
                     (first (row-colours plan nil 10 500)))))
    (is (equal (list line *inner-unfocused* nil nil *inner-unfocused* line nil)
               (row-colours plan nil 100 0 1 2 498 499 500 501)))))

(test container-borders-stack-a-line-for-each-level-of-nesting
  ;; the bars of every level share both edges; below them the lines lie side by
  ;; side, then the window's own border
  (loop for (form depth width)
          in '(((tabbed () (tabbed () (tabbed () a b) c) d) 3 1)
               ((tabbed () (tabbed () (tabbed () a b) c) d) 3 2)
               ((tabbed () (accordion () a b) c) 2 1)
               ((accordion () (tabbed () a c) b) 2 1))
        do (let* ((plan (bordered-plan `(share-h () ,form z)
                                       (bordered-style :container-border width)))
                  (lines (* depth width))
                  (columns (loop for x to (1+ lines) collect x)))
             (is (every (lambda (placed)
                          (destructuring-bind (x y width height)
                              (placed-bar-box placed)
                            (declare (ignore y height))
                            (equal '(0 501) (list x width))))
                        (placed-bars plan))
                 "~S: bars" form)
             (loop for (focused colour) in (list (list 'a *inner-focused*)
                                                 (list nil *inner-unfocused*))
                   for side = (append (make-list (1+ lines)
                                                 :initial-element colour)
                                      '(nil))
                   do (is (equal side (apply #'row-colours plan focused 300
                                             columns))
                          "~S: the left" form)
                      (is (equal side (apply #'row-colours plan focused 300
                                             (mapcar (lambda (x) (- 500 x))
                                                     columns)))
                          "~S: the right" form)))))

(test the-focused-container-wins-the-line-it-shares-with-another
  (let ((plan (bordered-plan '(share-h () (share-v () a b) (share-v () c d))
                             (bordered-style :container-border 1))))
    (dolist (focused '(a c))
      (is (equal (list *inner-focused*) (row-colours plan focused 100 500))))))

(test a-container-border-takes-its-own-pixel-between-abutting-windows
  ;; the container's line lies on the seam it shares with c, and its own
  ;; windows' borders one pixel inside that; two windows in it still share one
  ;; line. Only the focused window's border takes the seam from it.
  (let* ((line *inner-unfocused*)
         (plan (bordered-plan '(share-h () (share-v () a b) c)
                              (bordered-style :container-border 1))))
    (is (equal (list line *inner-unfocused* nil nil *inner-unfocused* line nil)
               (row-colours plan nil 100 0 1 2 498 499 500 501)))
    (is (equal (list *inner-focused*) (row-colours plan 'c 100 500)))
    (is (equal (list *inner-focused* *inner-unfocused* nil)
               (row-colours plan 'b 100 0 1 2))
        "the line takes the focused colour for a window anywhere inside")
    (loop for (row colour) in (list (list 0 line) (list 1 *inner-unfocused*)
                                    (list 300 *inner-unfocused*)
                                    (list 301 nil) (list 600 line))
          do (is (equal (list colour) (row-colours plan nil row 250))
                 "row ~D" row))))

(test a-container-border-lies-inside-the-outer-border-of-the-group
  (let* ((line *inner-unfocused*)
         (plan (bordered-plan '(share-h () (share-v () a b) c)
                              (bordered-style
                               :container-border 1 :padding '(5 5 5 5)
                               :outer-border (list :width 1 :reserved-p nil
                                                   :focused *outer-unfocused*
                                                   :unfocused *outer-unfocused*)))))
    (is (equal (list nil *outer-unfocused* line *inner-unfocused*)
               (row-colours plan nil 100 3 4 5 6)))))

(test a-bar-wins-the-line-a-container-below-it-starts-on
  (let* ((line *inner-unfocused*)
         (plan (bordered-plan '(tabbed () (share-v () a b) c)
                              (bordered-style :container-border 1))))
    (is (equal (list *seam-border* line)
               (append (row-colours plan nil 19 250)
                       (row-colours plan nil 100 0))))))

;;; The gap in nested containers (ISS-035, IMP-137). What a bar titles lies
;;; against it, and the windows of a nested container lie :nested-gap apart.

(test a-container-lies-against-the-bar-above-it-whatever-the-gap
  ;; the nested bar, or the split, starts on the last line of the bar above
  (loop for (form first-window boxes)
          in '(((tabbed () (tabbed () a b) c) a
                ((5 5 990 20) (5 24 990 20)))
               ((tabbed () (share-h () a b) c) a
                ((5 5 990 20)))
               ((accordion () (share-h () a b) c) a
                ((5 5 990 20) (5 574 990 21)))
               ((accordion () (tabbed () a b) c) a
                ((5 5 990 20) (5 574 990 21) (5 24 990 20))))
        do (let ((plan (barred-plan form :history (list first-window)
                                         :style (bordered-style :inner-gap 10))))
             (is (equal boxes (mapcar #'placed-bar-box (placed-bars plan)))
                 "~S" form)
             (is (= (1+ (if (= 24 (second (car (last boxes)))) 43 24))
                    (second (window-form plan first-window)))
                 "~S: the client" form))))

(test a-nested-gap-parts-the-windows-of-nested-containers-only
  ;; c and the nested container keep the gap of 10 between them, and the
  ;; container's windows fill its box, (5 5 490 590), whatever their own gap
  (loop for (gap a b) in '((nil (5 5 490 290) (5 305 490 290))
                           (4 (5 5 490 293) (5 302 490 293))
                           (0 (5 5 490 296) (5 300 490 295)))
        do (let ((plan (barred-plan '(share-h () (share-v () a b) c)
                                    :style (bordered-style :inner-gap 10
                                                           :nested-gap gap))))
             (loop for (window form) in (list (list 'a a) (list 'b b)
                                              '(c (505 5 490 590)))
                   do (is (equal form (window-item-form plan window))
                          "~S at ~S" window gap)))))

(test focus-crosses-the-borders-shared-inside-a-gapped-layout
  (let ((nested (barred-plan '(share-h () (share-v () a b) c)
                             :style (bordered-style :inner-gap 10
                                                    :nested-gap 0)))
        (accordion (barred-plan '(accordion () a b c) :history '(b)
                                :style (bordered-style :inner-gap 10))))
    (is (eq 'b (plan-neighbour nested (list 'a) :bottom)))
    (is (eq 'a (plan-neighbour nested (list 'b) :top)))
    (is (eq 'c (plan-neighbour nested (list 'b) :right)))
    (is (eq 'c (plan-neighbour accordion (list 'b) :bottom)))
    (is (eq 'a (plan-neighbour accordion (list 'b) :top)))))

(test a-folded-container-is-a-candidate-for-directional-focus-alone
  ;; The strip of a folded container stands for the window a press on it would
  ;; focus, from the plan's own history (IMP-135, SL-027). Every other caller
  ;; still steps over the fold: grouping through a strip is its own work.
  (let ((plan (barred-plan *fold-beside-an-open-child* :history '(a c))))
    (is (eq 'c (plan-neighbour plan (list 'a) :bottom :into-folds t)))
    (is (eq 'c (plan-neighbour plan (list 'd) :top :into-folds t)))
    (is (eq 'd (plan-neighbour plan (list 'a) :bottom)))
    (is (eq 'a (plan-neighbour plan (list 'd) :top)))))

(test a-fold-adds-an-entry-only-for-what-shows-nowhere-else
  ;; The cut is a :strip whose subject is a container. A container the accordion
  ;; shows carries a :title bar instead, and its windows are already items, so
  ;; that bar must add nothing: a second entry would let a window be measured
  ;; from its parent's title row. A folded leaf's own strip names the leaf,
  ;; which shows through that strip and is already an item, so it adds nothing
  ;; either. Folding this case short (either half of the cut) is otherwise
  ;; silent, because the duplicate loses to the window's own entry.
  (let ((plan (barred-plan '(accordion () (share-h () a b) c) :history '(a))))
    (is (null (orrery.model::folded-container-rects
               plan (orrery.model::placed-bars plan))))))

(test direction-from-a-window-folded-in-the-plan-measures-from-its-placement
  ;; A strip is a destination, never an origin: a seat can start from a window
  ;; the primary seat's plan folds away (IMP-075), and its own placement is
  ;; where the direction is measured from.
  (let ((plan (barred-plan '(accordion () a (share-h () b c) d) :history '(a))))
    (is (eq 'd (plan-neighbour plan (list 'b) :right :into-folds t)))))

(test nothing-is-reachable-inside-a-hidden-tab
  ;; A fold inside a hidden tab publishes no bar at all, so it offers no
  ;; candidate: direction on a tab bar keeps skipping up and over.
  (let ((plan (barred-plan '(tabbed () a (accordion () b c) d) :history '(a))))
    (is (null (plan-neighbour plan (list 'a) :bottom :into-folds t)))
    (is (null (plan-neighbour plan (list 'a) :right :into-folds t)))))

(test a-nested-windows-shadow-stays-in-its-own-tile
  (let ((plan (barred-plan '(share-h () (share-v () a b) c)
                           :style (bordered-style :inner-gap 20 :nested-gap 0
                                                  :float-shadow
                                                  '((6) #x00000014)))))
    (is (null (remove-if-not (lambda (item)
                               (eq 'a (chrome-key-window (chrome-item-key item))))
                             (remove-if-not (lambda (item)
                                              (eq :bottom (car (last (chrome-item-key item)))))
                                            (chrome-of-kind :shadow
                                                            (chrome-of plan)))))
        "a casts nothing on b, which it abuts")))

;;; Chrome and the raise order by tier (SL-029 PHASE-04, DEC-260). A cell draws
;;; two tiers, its tiles then its floats; a display draws the shown cells' tiers
;;; bottom to top. Each tier asks for the chrome of its own plan and is raised
;;; as one plan was, and the interaction outlines are raised once, above every
;;; tier. See design § The consumers.

(defun raise-operation-key (operation)
  "The window a :top OPERATION names, or the chrome key a :raise-chrome one
does."
  (second operation))

(defun outline-operation-p (operation)
  "True when OPERATION raises a selection or drop outline."
  (and (eq :raise-chrome (first operation))
       (member (chrome-key-kind (second operation)) '(:selection :drop))))

(test a-one-cell-display-raises-what-one-plan-raised
  ;; A plan of a focused tile a, its tab group and neighbour, and two floats
  ;; with rings and a selection outline: the display of its one cell, its tiles
  ;; tier and its floats tier, raises exactly what the plan raised (SL-016).
  (let* ((style (barred-style :selection-width 3 :selection-colour #x83a598ff))
         (plan (evaluated-plan '(share-h () a (tabbed () b d) c)
                               :history '(a b) :style style
                               :floating (floats-in-box 'f 'g)))
         (items (desired-chrome plan (reported-sizes plan) #'title-of 'a
                                (list (the-container plan)))))
    (is (equal '((:top a)
                 (:raise-chrome (:ring b :top))
                 (:raise-chrome (:ring b :bottom))
                 (:raise-chrome (:ring b :left))
                 (:raise-chrome (:ring b :right))
                 (:raise-chrome (:ring c :top))
                 (:raise-chrome (:ring c :bottom))
                 (:raise-chrome (:ring c :left))
                 (:raise-chrome (:ring c :right))
                 (:raise-chrome (:bar 2))
                 (:raise-chrome (:ring a :top))
                 (:raise-chrome (:ring a :bottom))
                 (:raise-chrome (:ring a :left))
                 (:raise-chrome (:ring a :right))
                 (:raise-chrome (:ring f :top))
                 (:raise-chrome (:ring f :bottom))
                 (:raise-chrome (:ring f :left))
                 (:raise-chrome (:ring f :right))
                 (:top f)
                 (:raise-chrome (:ring g :top))
                 (:raise-chrome (:ring g :bottom))
                 (:raise-chrome (:ring g :left))
                 (:raise-chrome (:ring g :right))
                 (:top g)
                 (:raise-chrome (:selection 0 :top))
                 (:raise-chrome (:selection 0 :bottom))
                 (:raise-chrome (:selection 0 :left))
                 (:raise-chrome (:selection 0 :right)))
               (one-cell-raise plan items 'a)))))

(test a-tier-that-asks-for-no-chrome-still-raises-its-windows
  ;; A tier above a fullscreen window draws no chrome (TIER-CHROME gives it
  ;; NIL), but its floats are still raised in their order.
  (let* ((pin (evaluated-plan '(share-h () q) :history '(q)
                              :floating (floats-in-box 'e 'd)))
         (tiers (list (a-tier (layer-plan pin :floating) :cell pin :layer :floating))))
    (is (equal '((:top e) (:top d))
               (raise-operations tiers (list nil) nil pin)))))

(test two-cells-raise-every-tier-bottom-to-top-and-the-outlines-once
  ;; The base shows tile a and its tab bar, and floats e; the pin, above,
  ;; floats e and d, and e has the keyboard. Only the pin's windows are raised:
  ;; the base holds no focused tile and its float e is the pin's. They come after
  ;; every bar; the base's selection outline is raised once, after them.
  (let* ((style (barred-style :selection-width 3 :selection-colour #x83a598ff))
         (base (evaluated-plan '(share-h () a (tabbed () b c))
                               :history '(a b) :style style
                               :floating (floats-in-box 'e)))
         (pin (evaluated-plan '(share-h () q) :history '(q) :style style
                              :floating (floats-in-box 'e 'd)))
         (tiers (compose-display
                 (list (a-tier (layer-plan base :tiled) :cell base)
                       (a-tier (layer-plan base :floating) :cell base :layer :floating)
                       (a-tier (layer-plan pin :floating) :cell pin :layer :floating))))
         (plans (mapcar #'tier-plan tiers))
         (chrome (list (chrome-parts (first plans) (reported-sizes (first plans))
                                     #'title-of nil
                                     (list (the-container (first plans))))
                       (chrome-parts (second plans) (reported-sizes (second plans))
                                     #'title-of nil nil)
                       (chrome-parts (third plans) (reported-sizes (third plans))
                                     #'title-of 'e nil)))
         (operations (raise-operations tiers chrome 'e pin))
         (keys (mapcar #'raise-operation-key operations))
         (last-other (position-if-not #'outline-operation-p operations :from-end t)))
    (is (equal '(:tiled :floating :floating) (mapcar #'tier-layer tiers))
        "fixture: the display is not the base's two tiers then the pin's")
    (is (equal '(e d)
               (loop for operation in operations
                     when (eq :top (first operation))
                       collect (raise-operation-key operation)))
        "a window is raised out of order, or twice")
    (let ((first-float (position 'e keys))
          (last-bar (position-if (lambda (key)
                                   (and (consp key)
                                        (eq :bar (chrome-key-kind key))))
                                 keys :from-end t)))
      (is-true last-bar "fixture: the base's tab bar is not raised")
      (is (and first-float last-bar (< last-bar first-float))
          "a bar is raised after a float"))
    (is (position-if #'outline-operation-p operations) "fixture: no outline is raised")
    (is (> (position-if #'outline-operation-p operations) last-other)
        "an outline is raised below a tier above its own")
    (is (equal keys (remove-duplicates keys :test #'equal))
        "a chrome key is raised twice")))

(test a-floats-tier-raises-its-floats-and-their-rings-and-a-tiles-tier-no-float
  ;; STACK-OPERATIONS of one tier: the floats tier raises its floats with
  ;; their rings and nothing else; the tiles tier raises the focused tile and
  ;; no float.
  (let* ((plan (tiled-plan *stacked-plan* :floating '(c d)
                           :style (test-style :rings '((1 #xff0000ff #x00ff00ff)))))
         (floats (layer-plan plan :floating))
         (tiles (layer-plan plan :tiled))
         (float-ops (stack-operations
                     floats
                     (chrome-parts floats (reported-sizes floats) #'title-of nil nil)
                     nil))
         ;; The tiles tier's chrome is P1's: here it raises the focused tile
         ;; and nothing more, so no float of the plan reaches its stack.
         (tile-ops (stack-operations tiles (list '() '()) 'a)))
    (is (equal '((:raise-chrome (:ring c :top)) (:raise-chrome (:ring c :bottom))
                 (:raise-chrome (:ring c :left)) (:raise-chrome (:ring c :right))
                 (:top c)
                 (:raise-chrome (:ring d :top)) (:raise-chrome (:ring d :bottom))
                 (:raise-chrome (:ring d :left)) (:raise-chrome (:ring d :right))
                 (:top d))
               float-ops))
    (is (equal '((:top a)) tile-ops)
        "the tiles tier raised something besides the focused tile")))

(test plan-fullscreen-p-answers-a-fullscreen-zoom-alone
  (is (not (plan-fullscreen-p (tiled-plan '((a 0 0 10 10)))))
      "a plan with no zoom is fullscreen")
  (is (not (plan-fullscreen-p
            (tiled-plan '((a 0 0 10 10)) :zoom (cons 'a :maximized))))
      "a maximised plan is fullscreen")
  (is (plan-fullscreen-p
       (tiled-plan '((a 0 0 10 10)) :zoom (cons 'a :fullscreen)))
      "a fullscreen plan is not fullscreen"))

(test a-tier-casts-the-shadows-of-its-own-zoom
  ;; P5 (EX-4): shadows read the tier's own plan, so the floats above a
  ;; maximised tile keep their shadows, and the tiles beneath a maximised float
  ;; keep theirs, while the tier that shows the zoom casts none.
  (let* ((style (test-style :inner-gap 10 :rings '((1 #xff0000ff #x00ff00ff))
                            :float-shadow '((4) #x00000044)))
         (maximised-tile (show-in-output
                          (marked-plan '(share-h () a b) '((a :maximized :on))
                                       :history '(a) :style style
                                       :floating (floats-in-box 'f))))
         (maximised-float (show-in-output
                           (evaluated-plan '(share-h () a b) :history '(f)
                                           :style style
                                           :floating
                                           (list (list 'f *float-box*
                                                       '(:maximized :on))))))
         (tile-floats (layer-plan maximised-tile :floating))
         (tile-tiles (layer-plan maximised-tile :tiled))
         (float-floats (layer-plan maximised-float :floating))
         (float-tiles (layer-plan maximised-float :tiled))
         (float-items (desired-chrome tile-floats (reported-sizes tile-floats)
                                      #'title-of nil nil))
         (tile-items (desired-chrome tile-tiles (reported-sizes tile-tiles)
                                     #'title-of 'a nil))
         (zoomed-float-items (desired-chrome float-floats
                                             (reported-sizes float-floats)
                                             #'title-of 'f nil))
         (zoomed-tile-items (desired-chrome float-tiles
                                            (reported-sizes float-tiles)
                                            #'title-of 'a nil)))
    (is (eq :maximized (plan-zoom-of tile-tiles 'a))
        "fixture: the tiles tier does not show a's maximised zoom")
    (is (shadow-keys-of float-items 'f)
        "the floats above a maximised tile cast no shadow")
    (is (null (chrome-of-kind :shadow tile-items))
        "the tiles tier of the maximised tile casts a shadow")
    (is (eq :maximized (plan-zoom-of float-floats 'f))
        "fixture: the floats tier does not show f's maximised zoom")
    (is (null (chrome-of-kind :shadow zoomed-float-items))
        "the maximised float casts a shadow")
    (is (shadow-keys-of zoomed-tile-items 'a)
        "the tiles beneath a maximised float cast no shadow")))

(test tier-focus-answers-only-the-owning-tiers-window
  (let ((tile-tier (a-tier (make-plan) :cell :cell :windows '(a b)))
        (float-tier (a-tier (make-plan) :cell :cell :layer :floating
                               :windows '(f)))
        (base-tier (a-tier (make-plan) :cell :base :layer :floating
                              :windows '(a))))
    (is (eq 'a (tier-focus tile-tier 'a :cell)))
    (is (eq 'f (tier-focus float-tier 'f :cell)))
    (is (null (tier-focus tile-tier 'f :cell))
        "a tier answered a window it does not hold")
    (is (null (tier-focus tile-tier 'a :pin))
        "a tier of another cell answered the window")
    (is (null (tier-focus tile-tier 'a nil))
        "a tier answered with no cell")
    (is (null (tier-focus base-tier 'a :pin))
        "a covered base tier answered for the window a higher cell holds")))

(test outline-operations-raise-the-selection-outline-and-nothing-else
  ;; A plan with rings, a tab bar, a container and a selected container: the
  ;; outline raises are the selection's four strips, and no ring, bar or
  ;; container line is among them.
  (let* ((style (barred-style :selection-width 3 :selection-colour #x83a598ff))
         (plan (evaluated-plan '(share-h () a (tabbed () b c))
                               :history '(a b) :style style))
         (desired (desired-chrome plan (reported-sizes plan) #'title-of 'a
                                  (list (the-container plan))))
         (operations (outline-operations desired)))
    (is (= 4 (length operations))
        "the selection outline's four strips are not all raised: ~S" operations)
    (is (every (lambda (operation)
                 (eq :selection (chrome-key-kind (second operation))))
               operations)
        "an outline raise names something other than the selection: ~S"
        operations)))

;;; The pad dim (SL-030 PHASE-06): the style key's item and where it stacks.
;;; Each test builds its own style with its own :pad-dim colour (STD-001).

(test pad-dim-key-is-one-key-kind-and-its-item-fills-the-rect
  (let* ((colour #x11223344)
         (key (pad-dim-key))
         (item (pad-dim-item (rect 5 7 100 80) colour)))
    (is (equal '(:pad-dim) key))
    (is (eq :pad-dim (chrome-key-kind key)))
    (is (equal '(:screen 5 7) (chrome-item-origin item)))
    (is (= 100 (chrome-item-width item)))
    (is (= 80 (chrome-item-height item)))
    (is (equal (list (list :fill 0 0 100 80 colour))
               (chrome-item-picture item)))
    (is (null (chrome-item-press-regions item)))))

(test a-shown-pad-with-a-visible-float-asks-for-one-pad-dim-item-at-the-output
  (let* ((colour #x11223344)
         (style (test-style :pad-dim colour)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a p) (adopted-windows :a :p)
        (multiple-value-bind (wm pad seat) (base-pad-wm (list a) (list p))
          (declare (ignore seat))
          (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
          (arranged wm)
          (let* ((tiers (wm-tiers wm))
                 (chrome (tier-chromes-of wm))
                 (pad-cell (cell-of wm pad))
                 (index (position pad-cell tiers :key #'tier-cell :test #'eq))
                 (output-rect (orrery.wm::output-rect (orrery.wm::laid-out-output wm))))
            (is (integerp index) "fixture: no tier for the pad's cell")
            (when (integerp index)
              (let* ((pad-chrome (nth index chrome))
                     (dim-items (chrome-of-kind :pad-dim pad-chrome)))
                (is (= 1 (length dim-items))
                    "the pad tier asks for ~D pad dim items" (length dim-items))
                (when dim-items
                  (let ((item (first dim-items)))
                    (is (eq item (first pad-chrome))
                        "the pad dim is not first in the pad tier's chrome")
                    (is (equal (list :screen (rect-x output-rect)
                                     (rect-y output-rect))
                               (chrome-item-origin item))
                        "the pad dim is not at the output's origin")
                    (is (= (rect-width output-rect) (chrome-item-width item))
                        "the pad dim is not the output's width")
                    (is (= (rect-height output-rect) (chrome-item-height item))
                        "the pad dim is not the output's height")
                    (is (equal (list (list :fill 0 0
                                           (rect-width output-rect)
                                           (rect-height output-rect)
                                           colour))
                               (chrome-item-picture item))
                        "the pad dim is not one fill in the style's colour"))))
              (loop for tier in tiers
                    for items in chrome
                    unless (eq pad-cell (tier-cell tier))
                      do (is (null (chrome-of-kind :pad-dim items))
                             "a non-pad tier asks for a pad dim")))))))))

(test two-displays-that-each-show-a-pad-each-have-their-own-dim
  (let ((colour #x11223344))
    (with-saved-style
      (setf *style* (test-style :pad-dim colour))
      (destructuring-bind (p q) (adopted-windows :p :q)
        (let* ((wm (register-windows
                    (make-test-wm :outputs '(("DP-1" (0 0 100 100))
                                             ("DP-2" (100 0 200 100))))
                    p q))
               (pad (ensure-pad "notes" wm)))
          (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
          (add-floats (cell-of wm pad "DP-2") (floats-in-box q))
          (summon-pad pad (first (wm-seats wm)) wm)
          (summon-pad pad nil wm nil (monitor-on wm "DP-2"))
          (arranged wm)
          (let ((dims (chrome-of-kind :pad-dim (desired-chrome-of wm))))
            (is (equal '((:screen 0 0 100 100) (:screen 100 0 200 100))
                       (sort (loop for dim in dims
                                   collect (append (chrome-item-origin dim)
                                                   (list (chrome-item-width dim)
                                                         (chrome-item-height dim))))
                             #'< :key #'second))
                "the dims do not cover each display once")
            (is (= 2 (length (remove-duplicates (mapcar #'chrome-item-key dims)
                                                :test #'equal)))
                "the two dims have one key")))))))

(test an-empty-shown-pad-asks-for-no-pad-dim
  (let ((style (test-style :pad-dim #x11223344)))
    (with-saved-style
      (setf *style* style)
      (multiple-value-bind (wm pad seat) (base-pad-wm nil '())
        (declare (ignore seat))
        (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
        (arranged wm)
        (is (null (plan-windows (cell-plan (cell-of wm pad))))
            "fixture: the empty pad places a window")
        (is (null (chrome-of-kind :pad-dim (apply #'append (tier-chromes-of wm))))
            "the empty shown pad asks for a pad dim")))))

(test a-pad-window-placed-but-invisible-asks-for-no-pad-dim
  ;; RV-156 F-4: a float too small for its style's ring has a placement in the
  ;; plan but no area, so placement-visible-p is false and no dim is asked for.
  (let* ((colour #x11223344)
         (style (test-style :rings '((15 0 0)) :pad-dim colour))
         (tiny-box '(0 0 1/50 1/50)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (p) (adopted-windows :p)
        (let* ((wm (make-pad-wm :pinned '()
                                :pads (list (list p tiny-box nil))
                                :area '(0 0 1000 600)))
               (pad (find-context wm "pad"))
               (seat (wm-seat wm)))
          (summon-pad pad seat wm)
          (is (eq pad (shown-pad wm)) "fixture: the pad is not shown")
          (arranged wm)
          (let ((placement (plan-placement (cell-plan (cell-of wm pad)) p)))
            (is (not (null placement))
                "fixture: the pad's window is not in the pad's plan")
            (is (and placement (not (placement-visible-p placement)))
                "fixture: the pad's window is visible")
            (is (null (chrome-of-kind :pad-dim
                                      (apply #'append (tier-chromes-of wm))))
                "a pad whose only window is placed but invisible asks for a pad dim")))))))

(test a-shown-pad-above-a-fullscreen-window-asks-for-no-pad-dim
  (let* ((colour #x11223344)
         (style (test-style :pad-dim colour)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a p) (adopted-windows :a :p)
        (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                                :pinned '() :pads (floats-in-box p)
                                :area '(0 0 1000 600)))
               (pad (find-context wm "pad"))
               (seat (wm-seat wm))
               (base (presented-cell wm)))
          (summon-pad pad seat wm)
          (mark-in-cell base a :fullscreen :on)
          (arranged wm)
          (let* ((tiers (wm-tiers wm))
                 (base-tiles (find-if (lambda (tier)
                                        (and (eq base (tier-cell tier))
                                             (eq :tiled (tier-layer tier))))
                                      tiers))
                 (pad-tier (find (cell-of wm pad) tiers
                                 :key #'tier-cell :test #'eq)))
            (is-true base-tiles "fixture: the base has no tiles tier")
            (is-true pad-tier "fixture: no tier for the pad's cell")
            (is-true (plan-fullscreen-p (tier-plan base-tiles))
                     "fixture: the lower tier's plan is not fullscreen")
            (is-true (placement-visible-p (plan-placement (tier-plan pad-tier) p))
                     "fixture: the pad's window is not placed visibly")
            (is (null (chrome-of-kind :pad-dim
                                      (apply #'append (tier-chromes-of wm))))
                "a shown pad above a fullscreen window asks for a pad dim")))))))

(test a-hidden-pad-holding-a-visible-window-asks-for-no-pad-dim
  (let* ((colour #x11223344)
         (style (test-style :pad-dim colour)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (p) (adopted-windows :p)
        (let* ((wm (make-pad-wm :pinned '() :pads (floats-in-box p)
                                :area '(0 0 1000 600)))
               (pad (find-context wm "pad")))
          (is (null (shown-pad wm)) "fixture: the pad is shown")
          (is (floating-in-p wm pad p) "fixture: the pad does not hold its window")
          (is-true (placement-visible-p
                    (plan-placement (fresh-plan wm (cell-of wm pad)) p))
                   "fixture: the hidden pad's window is not visibly placed")
          (arranged wm)
          (is (null (chrome-of-kind :pad-dim
                                    (apply #'append (tier-chromes-of wm))))
              "a hidden pad holding a visible window asks for a pad dim"))))))

(test a-pad-dim-raises-after-the-pin-and-before-pad-rings-and-outline
  ;; EX-4: over a display of base tiles, base floats, pin and pad, the pad dim
  ;; raises after every base and pin operation, before the pad's first float
  ;; ring and top, and before every selection and drop outline raise.
  (with-drop-outline-style ()
    (let* ((colour #x11223344)
           (style (test-style :pad-dim colour :inner-gap 10
                              :rings '((1 #xff0000ff #x00ff00ff))
                              :selection-width 3
                              :selection-colour *outline-colour*))
           (base (evaluated-plan '(share-h () a (tabbed () b c))
                                 :history '(a b) :style style
                                 :floating (floats-in-box 'e)))
           (pin (evaluated-plan '(share-h () q) :history '(q) :style style
                                :floating (floats-in-box 'd)))
           (pad (evaluated-plan '(share-h ()) :history '(p) :style style
                                :floating (floats-in-box 'p)))
           (tiers (compose-display
                   (list (a-tier (layer-plan base :tiled) :cell base)
                         (a-tier (layer-plan base :floating) :cell base
                                 :layer :floating)
                         (a-tier (layer-plan pin :floating) :cell pin
                                 :layer :floating)
                         (a-tier (layer-plan pad :floating) :cell pad
                                 :layer :floating))))
           (base-tiles (first tiers))
           (base-floats (second tiers))
           (pin-tier (third tiers))
           (pad-tier (fourth tiers))
           (base-tiles-items
            (chrome-parts (tier-plan base-tiles)
                          (reported-sizes (tier-plan base-tiles))
                          #'title-of 'a
                          (list (the-container (tier-plan base-tiles)))
                          :drag (drop-drag-state 'a (tier-plan base-tiles)
                                                      :proposal nil)))
           (base-floats-items
            (chrome-parts (tier-plan base-floats)
                          (reported-sizes (tier-plan base-floats))
                          #'title-of nil nil))
           (pin-items
            (chrome-parts (tier-plan pin-tier)
                          (reported-sizes (tier-plan pin-tier))
                          #'title-of 'd nil))
           (pad-items
            (list (cons (pad-dim-item (rect 0 0 1000 600) colour)
                        (desired-chrome (tier-plan pad-tier)
                                        (reported-sizes (tier-plan pad-tier))
                                        #'title-of 'p nil))
                  '()))
           (operations (raise-operations
                        tiers
                        (list base-tiles-items base-floats-items
                              pin-items pad-items)
                        'a base))
           (dim (position '(:raise-chrome (:pad-dim)) operations :test #'equal))
           (base-float-top (position '(:top e) operations :test #'equal))
           (pin-top (position '(:top d) operations :test #'equal))
           (pad-ring-top (position '(:raise-chrome (:ring p :top))
                                   operations :test #'equal))
           (pad-top (position '(:top p) operations :test #'equal))
           (outlines (loop for operation in operations
                           for index from 0
                           when (outline-operation-p operation) collect index)))
      (is (integerp dim) "no pad dim raise in ~S" operations)
      (is (integerp base-float-top) "fixture: the base float is not raised")
      (is (integerp pin-top) "fixture: the pin float is not raised")
      (is (integerp pad-ring-top) "fixture: the pad float's ring is not raised")
      (is (integerp pad-top) "fixture: the pad float is not raised")
      (when (every #'integerp (list dim base-float-top pin-top pad-ring-top pad-top))
        (is (< base-float-top dim) "the pad dim is raised before the base's stack")
        (is (< pin-top dim) "the pad dim is raised before the pin's stack")
        (is (= (1+ pin-top) dim)
            "the pad dim is not raised first, right after the pin's stack")
        (is (< dim pad-ring-top) "the pad dim is raised after a pad float ring")
        (is (< dim pad-top) "the pad dim is raised after the pad float"))
      (is (not (null outlines)) "fixture: no selection or drop outline is raised")
      (is (some (lambda (operation)
                  (and (eq :raise-chrome (first operation))
                       (eq :selection (chrome-key-kind (second operation)))))
                operations)
          "fixture: no selection outline is raised")
      (is (some (lambda (operation)
                  (and (eq :raise-chrome (first operation))
                       (eq :drop (chrome-key-kind (second operation)))))
                operations)
          "fixture: no drop outline is raised")
      (when (integerp dim)
        (is (every (lambda (index) (< dim index)) outlines)
            "an outline is raised below the pad dim: ~S" outlines)))))

(test stack-operations-raises-a-pad-dim-item-first-in-its-tier
  (let* ((colour #x11223344)
         (style (test-style :pad-dim colour
                            :rings '((1 #xff0000ff #x00ff00ff))))
         (plan (evaluated-plan '(share-h ()) :history '(p) :style style
                               :floating (floats-in-box 'p)))
         (floats (layer-plan plan :floating))
         (dim (pad-dim-item (rect 0 0 1000 600) colour))
         (parts (chrome-parts floats (reported-sizes floats) #'title-of 'p nil))
         (operations (stack-operations floats (cons (cons dim (first parts)) (rest parts))
                                       'p)))
    (is (null (chrome-of-kind :pad-dim (joined-chrome parts)))
        "fixture: the plan's own chrome holds a pad dim")
    (is (equal (list (list :raise-chrome '(:pad-dim))
                     (list :raise-chrome '(:ring p :top))
                     (list :raise-chrome '(:ring p :bottom))
                     (list :raise-chrome '(:ring p :left))
                     (list :raise-chrome '(:ring p :right))
                     (list :top 'p))
               operations)
        "the pad dim is not raised first in its tier")))

(test a-tree-with-nothing-open-is-drawn-hit-and-searched
  ;; every window minimised under barred-style, one nested group: the bars are
  ;; still drawn, a press on one hits no window, and nothing is active
  (dolist (rule '(tabbed accordion share-h master-stack))
    (let* ((style (barred-style))
           (form `(,rule () (:minimised a)
                         (:minimised (share-h () (:minimised b)
                                               (:minimised c)))))
           (plan (barred-plan form :style style))
           (bars (plan-bars plan)))
      (is-true bars "fixture: ~A draws no bar" rule)
      (is-true (chrome-of-kind :bar (chrome-of plan))
               "desired-chrome draws no bar under ~A" rule)
      (dolist (bar bars)
        (let* ((reserve (bar-reserve bar))
               (point (cons (+ (rect-x reserve) (floor (rect-width reserve) 2))
                            (+ (rect-y reserve) (floor (rect-height reserve) 2)))))
          (is (null (hit-tile plan point)) "~A: a bar press hit a window" rule)))
      (dolist (folds '(nil t))
        (is (= 2 (length (multiple-value-list
                          (plan-neighbour plan '(a) :right :into-folds folds))))))
      (is (notany (lambda (bar) (orrery.model::bar-destination plan bar)) bars)
          "~A: a bar leads to a window, though none is open" rule)
      (when (eq rule 'tabbed)
        (is (equal (list (style-tab-inactive style) (style-tab-inactive style))
                   (loop for (fill text) on (step-colours (tab-steps plan))
                         by #'cddr collect (list fill text)))
            "a tab bar of a tree with nothing open is not all inactive")))))
;;; A press region says whether its bar is a window's own title (SL-036 PHASE-10)

(test a-press-region-knows-a-title-from-a-tab-and-a-strip
  (flet ((titles (form history)
           (loop for item in (desired-chrome (evaluated-plan form :history history
                                                             :style (barred-style :title-bars t))
                                             (constantly nil) #'princ-to-string
                                             (first history) '() :cell :cell)
                 append (loop for region in (chrome-item-press-regions item)
                              when (press-region-title-p region)
                                collect (let ((subject (press-region-subject region)))
                                          (if (container-p subject) :container subject))))))
    (is (equal '(a b) (titles '(share-h () a b) '(a))) "two tiles")
    (is (equal '(b) (titles '(accordion () a b c) '(b))) "an accordion's open child")
    (is (equal '(:container) (titles '(accordion () a (share-v () b c)) '(b)))
        "a title of a container's own (DEC-433)")
    (is (equal '(a b) (titles '(tabbed () a b) '(a))) "tabs (DEC-433)")
    (is (equal '(a) (titles '(accordion () (share-v () b c) a) '(a)))
        "a folded strip is no title")
    (is (equal '(a) (titles '(share-h () a (:minimised b)) '(a))) "a minimised tile")))

(test a-bar-that-becomes-a-title-is-content-the-surface-must-draw
  (flet ((item (title-p)
           (sample-item '(:bar :child a)
                        :press-regions (list (make-press-region
                                              :box '(0 0 4 4) :window 'a :subject 'a
                                              :cell :cell :title-p title-p)))))
    (is (equal '((:draw (:bar :child a)))
               (operation-keys (chrome-operations (list (item nil)) (list (item t))))))))

;;; A subject's own colours (SL-056). Classifications are hand-made; every
;;; colour of an entry is one no style of these tests gives.

(defparameter *blocked-colours*
  '(:bar-focused (#xb10000ff #xb20000ff)
    :tab-active (#xb30000ff #xb40000ff)
    :inner-border (:focused #xb50000ff :unfocused #xb60000ff)
    :outer-border (:focused #xb70000ff :unfocused #xb80000ff)
    :rings ((:focused #xb90000ff :unfocused #xba0000ff)
            (:focused #xbb0000ff :unfocused #xbc0000ff))
    :float-shadow #xbd0000ff)
  "Changes to every part of a window a test here reads.")

(defun blocked-entry (&rest changes)
  "The :classified entry that makes CHANGES to a blocked window."
  (list* '(state "blocked") changes))

(defun blocked-records (&rest windows)
  "Classifications that find each of WINDOWS blocked."
  (apply #'records (loop for window in windows
                         collect (list window '("state" "blocked")))))

(defun bar-face (plan item focused)
  "The (fill text) colours of the title or folded strip of ITEM in PLAN."
  (subseq (step-colours (chrome-item-picture (bar-item-of plan item :focused focused)))
          0 2))

(defun tab-bar-colours (plan container focused)
  "The colours of the shared tab bar of CONTAINER in PLAN, in step order."
  (step-colours
   (chrome-item-picture
    (find (orrery.model::bar-key (container-id container))
          (bars-of plan :focused focused)
          :key #'chrome-item-key :test #'equal))))

(defun first-tab-face (plan container focused)
  "The (fill text) colours of the first tab of CONTAINER's bar in PLAN."
  (subseq (tab-bar-colours plan container focused) 0 2))

(defun kind-colours (items kind subject)
  "The colours of the pictures of the items of KIND among ITEMS whose key names
SUBJECT, as CHROME-KEY-WINDOW reads it, each once."
  (remove-duplicates
   (loop for item in (chrome-of-kind kind items)
         when (equal subject (chrome-key-window (chrome-item-key item)))
           append (step-colours (chrome-item-picture item)))))

(test a-classified-bar-tab-border-ring-and-shadow-take-their-colours
  (let* ((tree (stamped '(share-h () a b (tabbed () c d)
                          (accordion () g (share-v () e f)))))
         (style (classified-style
                 (list (apply #'blocked-entry :rises t *blocked-colours*))))
         (plan (classified-shown-plan
                tree (blocked-records 'a 'c 'e 'h) style
                :history '(a c g)
                :floating (boxed-floating-list
                           '(((share-v () h i) (0 0 1/2 1/2))))))
         (items (chrome-of plan :focused 'a))
         (rings (ring-colours-of items 'a))
         (tabbed (item-at tree 2))
         (strip (item-at tree 3 1)))
    (is (equal '(#xb10000ff #xb20000ff) (bar-face plan 'a 'a)) "title bar")
    (is (equal (append '(#xb30000ff #xb40000ff 18) (style-tab-inactive style) '(18))
               (subseq (tab-bar-colours plan tabbed 'a) 0 6))
        "the tab, the separator, the unclassified tab and the bar border")
    (is (member #xb50000ff rings) "inner border")
    (is (member #xb70000ff rings) "outer border")
    (is (subsetp '(#xb90000ff #xbb0000ff) rings) "rings")
    (is (equal '(#xbd0000ff) (kind-colours items :shadow 'a)) "shadow")
    ;; the neighbour, and what takes no classification
    (is (equal (style-bar-inactive style) (bar-face plan 'b 'a)))
    (is (same-set-p '(12 14 #x111111ff #x222222ff)
                    (remove-duplicates (ring-colours-of items 'b))))
    (is (equal '(15) (kind-colours items :shadow 'b)))
    (is (equal '(14) (kind-colours items :frame (orrery.model::child-bar-key strip)))
        "the container's frame")
    ;; in a float that is a container, whose picture is a plan of its own
    (is (subsetp '(#xb60000ff #xb80000ff #xba0000ff #xbc0000ff)
                 (ring-colours-of items 'h)))
    (is (equal '(#xb10000ff #xb20000ff) (bar-face plan 'h 'h)))))

(defun minimised-faces (changes &rest keys)
  "The faces of a minimised title bar and of a minimised tab, their windows
blocked, under an entry making CHANGES and the CLASSIFIED-STYLE of KEYS."
  (let* ((tree (stamped '(share-h () (:minimised a) (tabbed () (:minimised c) d))))
         (plan (classified-shown-plan
                tree (blocked-records 'a 'c)
                (apply #'classified-style (list (apply #'blocked-entry changes)) keys))))
    (list (bar-face plan 'a nil) (first-tab-face plan (item-at tree 1) nil))))

(test a-minimised-bar-falls-back-to-the-classified-inactive-pair
  (let ((changes '(:bar-inactive (#xc10000ff #xc20000ff)
                   :tab-inactive (#xc30000ff #xc40000ff))))
    (is (equal '((#xc10000ff #xc20000ff) (#xc30000ff #xc40000ff))
               (minimised-faces changes :bar-minimised nil)))
    (is (equal '((16 17) (16 17)) (minimised-faces changes))
        "a style's own minimised pair is not fallen past")))

(test a-classified-minimised-pair-wins
  (let ((changes '(:bar-minimised (#xc50000ff #xc60000ff)
                   :bar-inactive (#xc10000ff #xc20000ff)
                   :tab-inactive (#xc30000ff #xc40000ff))))
    (dolist (keys '(() (:bar-minimised nil)))
      (is (equal '((#xc50000ff #xc60000ff) (#xc50000ff #xc60000ff))
                 (apply #'minimised-faces changes keys))
          "~S" keys))))

(defun embed-faces (embed-form history bar-focus tab-focus changes &rest keys)
  "The faces of the bar and of the tab of an embed, written EMBED-FORM, whose
home holds a blocked window x, under an entry that rises with CHANGES and the
CLASSIFIED-STYLE of KEYS. The bar is that of a tile, the tab that of a tabbed
child; each is read with its own focus."
  (flet ((face (rule face focus)
           (let ((tree (shown-host (list rule '() embed-form 'a)
                                   '(share-v () x y) :owned '(a))))
             (funcall face
                      (classified-shown-plan
                       tree (blocked-records 'x)
                       (apply #'classified-style
                              (list (apply #'blocked-entry :rises t changes))
                              keys)
                       :history history)
                      tree focus))))
    (list (face 'share-h (lambda (plan tree focus) (bar-face plan (item-at tree 0) focus))
                bar-focus)
          (face 'tabbed #'first-tab-face tab-focus))))

(test an-embeds-bar-takes-a-risen-pair-then-its-frame-then-the-style
  (let ((risen '((#xd10000ff #xd20000ff) (#xd30000ff #xd40000ff)))
        (frame (embed-frame 3))
        (style (classified-style '())))
    (flet ((framed (fill) (list fill (orrery.model::legible-on fill))))
      (loop for (state history bar-focus tab-focus keys other-key expected)
              in (list (list :focused '(x a) 'x 'x '(:bar-focused :tab-focused) :bar-active
                             (list (framed *embed-focused*) (framed *embed-focused*)))
                       (list :active '(x a) 'a nil '(:bar-active :tab-active) :bar-inactive
                             (list (framed *embed-unfocused*) (framed *embed-unfocused*)))
                       (list :inactive '(a x) 'a 'a '(:bar-inactive :tab-inactive) :bar-focused
                             (list (framed *embed-unfocused*)
                                   (list (first (style-tab-inactive style))
                                         *embed-unfocused*))))
            for set = (loop for key in keys for pair in risen
                            append (list key pair))
            for unset = (list other-key (first risen))
            for plain = (ecase state
                          (:focused (list (style-bar-focused style)
                                          (style-tab-focused style)))
                          (:active (list (style-bar-active style)
                                         (style-tab-active style)))
                          (:inactive (list (style-bar-inactive style)
                                           (style-tab-inactive style))))
            do (flet ((faces (changes border)
                        (embed-faces (embed "k" "m") history bar-focus tab-focus changes
                                     :embed-border border)))
                 (is (equal risen (faces set frame)) "~A: a risen pair" state)
                 (is (equal expected (faces unset frame)) "~A: the frame" state)
                 (is (equal plain (faces unset nil)) "~A: the style" state))))
    (is (equal '((16 17) (16 17))
               (embed-faces (list :minimised (embed "k" "m")) '(a x) 'a 'a
                            '(:bar-inactive (#xd10000ff #xd20000ff))
                            :embed-border frame))
        "a minimised embed has no frame")))

(test a-changed-classification-repaints-and-moves-nothing
  (let* ((tree (stamped '(share-h () a (accordion () (share-v () b c) d))))
         (strip (container-id (item-at tree 1 0)))
         (style (classified-style
                 (list (apply #'blocked-entry *blocked-colours*)
                       '((state "waiting") :rises t
                         :bar-inactive (#xe10000ff #xe20000ff)))))
         (inputs (classified-inputs tree '() style :history '(a d)))
         (bare (shown-plan inputs))
         (classified (shown-plan
                      (plan-inputs-with
                       inputs :classifications
                       (records '(a ("state" "blocked")) '(b ("state" "waiting"))))))
         (repainted `((:draw (:ring a :top)) (:draw (:ring a :bottom))
                      (:draw (:ring a :left)) (:draw (:ring a :right))
                      (:draw (:shadow a 0 :right)) (:draw (:shadow a 0 :bottom))
                      (:draw (:shadow a 1 :right)) (:draw (:shadow a 1 :bottom))
                      (:draw (:bar :child a))
                      (:draw (:bar :child ,strip)))))
    (flet ((chrome (plan) (chrome-of plan :focused 'a)))
      (loop for (from to) in (list (list bare classified) (list classified bare))
            do (is (equal repainted
                          (operation-keys (chrome-operations (chrome from) (chrome to)))))
               (is (equal (arrange-operations from) (arrange-operations to)))
               (is (equal (chrome-geometry (chrome from))
                          (chrome-geometry (chrome to))))))))

(test the-last-match-leaving-a-container-reverts-its-bar
  (let* ((tree (stamped '(accordion () (tabbed () a b) c)))
         (tabbed (item-at tree 0))
         (style (classified-style
                 (list (blocked-entry :rises t :bar-inactive '(#xe10000ff #xe20000ff))))))
    (flet ((plan (&rest blocked)
             (classified-shown-plan tree (apply #'blocked-records blocked) style
                                    :history '(c a))))
      (let ((both (plan 'a 'b))
            (one (plan 'b))
            (none (plan)))
        (flet ((operations (from to)
                 (chrome-operations (chrome-of from :focused 'c)
                                    (chrome-of to :focused 'c))))
          (is (null (operations both one)))
          (is (equal '(#xe10000ff #xe20000ff) (bar-face one tabbed 'c)))
          (is (equal `((:draw (:bar :child ,(container-id tabbed))))
                     (operation-keys (operations one none))))
          (is (equal (style-bar-inactive style) (bar-face none tabbed 'c))))))))

;;; The message (SL-057): orrery's own line of text near the top of the output.
;;; Times are stated and text is measured at ten pixels a character (STD-004).

(defun ten-a-character (text family size)
  "A text measure: ten pixels a character, whatever the font."
  (declare (ignore family size))
  (* 10 (length text)))

(defun message-shown (text &key (end 100) (now 0) (area (rect 0 0 800 600))
                             (style (barred-style)))
  "MESSAGE-ITEM of TEXT under STYLE in AREA at NOW, ending at END."
  (message-item text end now area style #'ten-a-character))

(test a-message-is-shown-until-its-time-and-the-newest-wins
  (let ((first (message-shown "one" :now 99))
        (second (message-shown "another" :now 99)))
    (is (equal '("one") (mapcar #'second (steps-of :text first))))
    (is (equal '("another") (mapcar #'second (steps-of :text second))))
    (is (equal `((:draw ,second)) (chrome-operations (list first) (list second)))
        "a newer message takes the older one's place")
    (is (null (chrome-item-press-regions first)) "a message takes a press")
    (is (null (message-shown "one" :now 100)) "shown at its end")
    (is (null (message-shown "one" :now 101)) "shown after its end")
    (is (null (message-shown "one" :area nil)) "shown with no output")))

(test a-message-lies-centred-near-the-top-of-its-area
  (let* ((area (rect 100 40 801 600))
         (item (message-shown "0123456789" :area area)))
    (destructuring-bind (x y) (rest (chrome-item-origin item))
      (is (< 40 y (+ 40 (* 2 (chrome-item-height item)))) "not a little below the top")
      (is (<= (abs (- (- x 100) (- 901 (+ x (chrome-item-width item))))) 1)
          "not centred: x ~D, width ~D" x (chrome-item-width item)))
    (is (< 100 (chrome-item-width item) 801)
        "not as wide as its text and an inset each side")))

(test a-long-message-is-clipped-inside-its-area
  (let* ((item (message-shown (make-string 200 :initial-element #\a)
                              :area (rect 100 40 800 600)))
         (x (second (chrome-item-origin item)))
         (width (chrome-item-width item)))
    (is (< 100 x (+ x width) 900) "no margin at the sides: ~D wide at ~D" width x)
    (destructuring-bind (x y text-width &rest more)
        (cddr (first (steps-of :text item)))
      (declare (ignore y more))
      (is (< (+ x text-width) width) "the text is not clipped within the box"))
    (is (null (message-shown "one" :area (rect 0 0 10 600)))
        "shown in an area with no room for it")))

(test a-message-takes-the-focused-bar-colours-where-they-can-be-read
  (is (equal '(#xfc0000ff #xfd0000ff)
             (step-colours
              (chrome-item-picture
               (message-shown "one" :style (barred-style :bar-focused '(#xfc0000ff #xfd0000ff)
                                                         :bar-border 0
                                                         :inner-border nil)))))
      "not the style's focused bar pair"))

(test a-message-is-legible-under-any-style
  (dolist (style (list (make-style)
                       (barred-style :bar-focused nil)
                       (barred-style :bar-focused '(#xfc000080 #xfd0000ff))
                       (barred-style :bar-focused '(#xfc0000ff #xfd000000))))
    (let* ((item (message-shown "one" :style style))
           (fill (sixth (first (steps-of :fill item))))
           (text (first (steps-of :text item))))
      (is (eql #xff (ldb (byte 8 0) fill)) "the fill is not opaque: ~8,'0X" fill)
      (destructuring-bind (label x y width height colour family size) (rest text)
        (declare (ignore label x y))
        (is (and (plusp width) (plusp height) (plusp size) family))
        (is (eql #xff (ldb (byte 8 0) colour)))
        (is (/= fill colour))))))

(test chrome-that-is-no-tiers-is-raised-last-of-all
  (let ((plan (floats-over-tiles)))
    (multiple-value-bind (tiers chrome)
        (one-cell-display plan (list (sample-item '(:selection 0 :top))))
      (is (equal '(:raise-chrome (:message))
                 (car (last (raise-operations
                             tiers (mapcar (lambda (items) (list items '())) chrome)
                             'a plan (list (message-shown "one"))))))))))

;;; The keys that two displays could ask for at once (SL-058 PHASE-04). A monitor's
;;; id is in the pad dim's key and in the keys of a container's chrome, and no other.

(defun container-chrome (items)
  "The ITEMS that are a container's chrome: its bar, shared or not, its border and
its frame."
  (remove-if-not (lambda (item)
                   (let ((key (chrome-item-key item)))
                     (or (member (chrome-key-kind key) '(:container :frame))
                         (and (eq :bar (chrome-key-kind key))
                              (not (orrery.wm::window-p (chrome-key-window key)))))))
                 items))

(test a-container-shown-on-two-displays-is-drawn-by-its-windows-owner-under-that-displays-key
  ;; DP-1 shows the context, DP-2 a host that embeds it: the one used last has the windows,
  ;; and draws the containers.
  (with-saved-style
    (setf *style* (classified-style '()))
    (destructuring-bind (c d g e f) (adopted-windows :c :d :g :e :f)
      (let* ((wm (register-windows
                  (make-test-wm :outputs '(("DP-1" (0 0 1000 600))
                                           ("DP-2" (1000 0 1000 600)))
                                :tree (list 'share-h nil (list 'tabbed nil c d)
                                            (list 'accordion nil g
                                                  (list 'share-v nil e f)))
                                :focus (list c))
                  c d g e f))
             (home (current-context wm))
             (host (add-context wm))
             (dp-2 (monitor-on wm "DP-2")))
        (tile-last (cell-of wm host "DP-2") (embed-of wm home "DP-1"))
        (setf (monitor-held-context dp-2) host)
        (flet ((drawn-containers (connector)
                 (container-chrome
                  (loop for tier in (wm-tiers wm)
                        for items in (tier-chromes-of wm)
                        when (eq (monitor-on wm connector) (tier-monitor tier))
                          append items)))
               (kinds (items)
                 (mapcar (lambda (item) (chrome-key-kind (chrome-item-key item))) items)))
          (arranged wm)
          (let ((on-dp-1 (drawn-containers "DP-1")))
            (is (subsetp '(:bar :container :frame) (kinds on-dp-1))
                "DP-1 does not draw the containers: ~S" (kinds on-dp-1))
            (is (null (drawn-containers "DP-2")) "DP-2 draws them round no window")
            (use-other-display wm)
            (arranged wm)
            (let ((on-dp-2 (drawn-containers "DP-2")))
              (is (subsetp '(:bar :container :frame) (kinds on-dp-2))
                  "DP-2 does not draw the containers: ~S" (kinds on-dp-2))
              (is (null (drawn-containers "DP-1")) "DP-1 draws them round no window")
              (is (null (intersection on-dp-1 on-dp-2 :key #'chrome-item-key :test #'equal))
                  "a key names a container on both displays"))))))))

(test a-monitor-is-named-by-the-keys-of-container-chrome-alone
  ;; The rings, shadow and title of a window are drawn once, and the selection
  ;; outline, split strip and drop outlines are one for all displays.
  (let* ((plan (evaluated-plan '(share-h () a (tabbed () b c))
                               :history '(a b) :style (classified-style '())))
         (drag (drop-drag-state 'a plan)))
    (flet ((keys (monitor)
             (mapcar #'chrome-item-key
                     (joined-chrome
                      (chrome-parts plan (reported-sizes plan) #'title-of 'a '(a)
                                    :split (hint 'a :right) :drag drag
                                    :monitor monitor)))))
      (let* ((one (keys "m1"))
             (other (keys "m2"))
             (common (intersection one other :test #'equal)))
        (is (subsetp '(:ring :shadow :bar :selection :split :drop)
                     (mapcar #'chrome-key-kind common))
            "fixture: a kind is missing from ~S" common)
        (is (equal '(:bar :container)
                   (sort (remove-duplicates
                          (mapcar #'chrome-key-kind
                                  (set-difference one other :test #'equal)))
                         #'string<)))
        (is (every (lambda (key) (member "m1" key :test #'equal))
                   (set-difference one other :test #'equal)))))))

;;; Cutting at a display's edge

(defun boxed-item (x y width height &rest press-boxes)
  "A SAMPLE-ITEM of WIDTH by HEIGHT on screen at (X Y), taking a press in each of
PRESS-BOXES, in item coordinates."
  (sample-item '(:bar 0) :origin (list :screen x y) :width width :height height
                         :press-regions (loop for box in press-boxes
                                              collect (a-region :box box))))

(defun shown-of (rect x y width height)
  "What CUT-CHROME to RECT leaves of a BOXED-ITEM of WIDTH by HEIGHT at (X Y): its
shown box, :WHOLE when it is the item itself, or :GONE."
  (let* ((item (boxed-item x y width height))
         (cut (cut-chrome (list item) rect)))
    (cond ((null cut) :gone)
          ((eq item (first cut)) :whole)
          (t (chrome-item-shown (first cut))))))

(test cut-chrome-leaves-an-item-inside-the-rect-as-it-is
  (is (eq :whole (shown-of (rect 0 0 100 100) 10 10 20 5)))
  (is (eq :whole (shown-of (rect 0 0 100 100) 0 0 100 100)) "it fills the rect"))

(test cut-chrome-shows-the-part-inside-across-each-edge-and-a-corner
  (let ((rect (rect 100 50 200 100)))
    (is (equal '(10 0 20 8) (shown-of rect 90 60 30 8)) "left")
    (is (equal '(0 0 10 8) (shown-of rect 290 60 30 8)) "right")
    (is (equal '(0 3 30 5) (shown-of rect 120 47 30 8)) "top")
    (is (equal '(0 0 30 6) (shown-of rect 120 144 30 8)) "bottom")
    (is (equal '(10 3 20 5) (shown-of rect 90 47 30 8)) "corner")))

(test cut-chrome-leaves-out-an-item-that-shares-no-pixel-with-the-rect
  (let ((rect (rect 100 50 200 100)))
    (is (eq :gone (shown-of rect 0 0 30 8)) "far outside")
    (is (eq :gone (shown-of rect 70 60 30 8)) "touching the left edge")
    (is (eq :gone (shown-of rect 300 60 30 8)) "touching the right edge")
    (is (eq :gone (shown-of rect 120 42 30 8)) "touching the top edge")
    (is (eq :gone (shown-of rect 120 150 30 8)) "touching the bottom edge")))

(test cut-chrome-passes-a-shadow-over
  ;; river cuts a shadow with its window
  (let ((shadow (sample-item '(:shadow w 0 :right)
                             :origin (list :window-below 'w 500 500))))
    (is (eq shadow (first (cut-chrome (list shadow) (rect 0 0 10 10)))))))

(test cut-chrome-with-no-rect-answers-the-items
  (let ((items (list (boxed-item 90 0 30 8))))
    (is (eq items (cut-chrome items nil)))))

(test cut-chrome-keeps-the-item-it-cuts
  (let* ((item (boxed-item 90 10 30 8 '(0 0 30 8)))
         (cut (first (cut-chrome (list item) (rect 0 0 100 100)))))
    (is (equal (chrome-item-form item) (chrome-item-form cut))
        "size, origin and picture are the whole item's")
    (is (equal (chrome-item-press-regions item) (chrome-item-press-regions cut)))
    (is (equal '(0 0 10 8) (chrome-item-shown-box cut)))
    (is (equal '(0 0 30 8) (chrome-item-shown-box item)) "the whole of it")))

(defun operations-between (rect old new)
  "The kinds of the operations CHROME-OPERATIONS gives from the items of the boxes
OLD to that of NEW, both cut to RECT: each a list (X Y WIDTH HEIGHT)."
  (flet ((items (box) (cut-chrome (list (apply #'boxed-item box)) rect)))
    (kinds (chrome-operations (items old) (items new)))))

(test cut-chrome-has-an-item-that-slides-across-the-edge-drawn-again
  (let ((rect (rect 0 0 100 100)))
    (is (equal '(:draw) (operations-between rect '(60 10 40 8) '(70 10 40 8)))
        "it leaves the rect")
    (is (equal '(:draw) (operations-between rect '(70 10 40 8) '(80 10 40 8)))
        "its cut changes")
    (is (equal '(:move) (operations-between rect '(10 10 40 8) '(20 10 40 8)))
        "it stays inside")
    (is (equal '(:move) (operations-between rect '(70 10 40 8) '(70 20 40 8)))
        "its cut does not change")))

(test cut-chrome-leaves-the-press-boxes-inside-what-is-shown-in-the-surfaces-coordinates
  (let ((cut (first (cut-chrome (list (boxed-item 90 10 30 8
                                                  '(0 0 5 8) '(5 0 10 8) '(15 0 15 8)))
                                (rect 100 0 100 100)))))
    (is (equal '((0 0 5 8) (5 0 15 8)) (press-boxes cut)))))

(test cut-chrome-leaves-a-press-to-be-answered-by-the-whole-item
  ;; the pointer is on screen, and the second tab's box lies in the item
  (let ((cut (first (cut-chrome (list (boxed-item 90 10 30 8 '(0 0 15 8) '(15 0 15 8)))
                                (rect 100 0 100 100)))))
    (is (equal '(15 0 15 8)
               (press-region-box (pressed-region cut '(110 . 12)))))))
