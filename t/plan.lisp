;;;; The evaluator, the plan and the operations. See design § Evaluator and plan.

(in-package #:orrery/tests)

;;;; Windows are symbols. WITH-RULES, IS-PLAN, IS-OPERATIONS, *TILE* and the
;;;; plan literals come from t/tree-literal.lisp. *TILE* is (rect 10 20 120 60).

(def-suite* evaluation :in :unit)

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
    (evaluated-plan (list* rule nil windows))))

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

(defun whole-rect-placements (children rect)
  "One visible placement of all of RECT per child."
  (mapcar (lambda (child) (declare (ignore child)) (placement rect)) children))

;;; Evaluation

(test evaluation-places-a-flat-tree
  ;; share-h in (10 20 120 60): two children of width 60.
  (is-plan '((a 10 20 60 60) (b 70 20 60 60))
           (evaluated-plan '(share-h () a b))))

(test the-evaluator-calls-a-rule-with-the-params-its-style-derives
  ;; the accordion's strips take the style's bar height, and the open child's
  ;; title is theirs to match; *tile* is 120 by 60, and the gap and rings take
  ;; 8 from each side, so the strips are capped at 11
  (let* ((plan (evaluated-plan '(accordion () a b c) :style (barred-style)))
         (bars (plan-bars plan)))
    (is (equal '(:title :strip :strip) (mapcar #'bar-kind bars)))
    (is (equal '((18 28 104 11) (18 50 104 11) (18 61 104 11))
               (mapcar (lambda (bar) (rect-form (bar-reserve bar))) bars))))
  ;; a container's own :strip-height wins over the style's bar height
  (let* ((plan (evaluated-plan '(accordion (:strip-height 9) a b c)
                               :style (barred-style)))
         (bars (plan-bars plan)))
    (is (equal '(:title :strip :strip) (mapcar #'bar-kind bars)))
    (is (equal '((18 28 104 9) (18 54 104 9) (18 63 104 9))
               (mapcar (lambda (bar) (rect-form (bar-reserve bar))) bars)))))

(test evaluation-places-a-nested-tree
  ;; the inner share-v is the second child's tile (70 20 60 60), split in two
  ;; heights of 30.
  (is-plan '((a 10 20 60 60) (b 70 20 60 30) (c 70 50 60 30))
           (evaluated-plan '(share-h () a (share-v () b c)))))

(test evaluation-of-an-empty-tree-is-an-empty-plan
  (is (null (plan-windows (evaluated-plan '(share-h ())))))
  ;; an empty nested container contributes nothing but still holds a place
  (is-plan '((a 10 20 60 60)) (evaluated-plan '(share-h () a (share-v ())))))

(test evaluation-of-an-empty-container-contributes-nothing
  ;; whatever its rule: master-stack would place a child that is not there
  (is (null (plan-windows (evaluated-plan '(master-stack ())))))
  (is-plan '((a 10 20 60 60)) (evaluated-plan '(share-h () a (master-stack ())))))

(test evaluation-never-calls-the-rule-of-an-empty-container
  (with-rules ((spy))
    (let ((calls 0))
      (with-rule-functions ((spy (rule-function
                                  (lambda (children rect)
                                    (incf calls)
                                    (whole-rect-placements children rect)))))
        (is (null (plan-windows (evaluated-plan (list spy nil)))))
        (is-plan '((a 10 20 60 60)) (evaluated-plan (list 'share-h nil 'a (list spy nil)))))
      (is (zerop calls) "the rule was called ~D times" calls))))

(test evaluation-is-in-tree-order-with-one-entry-per-window
  (let* ((tree (tree-of '(share-h () a (share-v () b (share-h () c d)) e)))
         (plan (evaluate tree *tile* nil (make-style))))
    (is (equal (tree-windows tree) (mapcar #'car (plan-windows plan))))
    (is (= 5 (length (plan-windows plan))))))

(test evaluation-hides-the-windows-of-an-inactive-container
  ;; overlay: only the first child is active, so c and d inherit hidden and
  ;; keep the rects their share-h gives them in the full tile.
  (is-plan '((a 10 20 60 60) (b 70 20 60 60)
             (c 10 20 60 60 :hidden) (d 70 20 60 60 :hidden))
           (evaluated-plan '(overlay () (share-h () a b) (share-h () c d)))))

(test evaluation-shows-the-container-holding-the-newest-history-window
  ;; d lies inside the second container, so it is the active child.
  (is-plan '((a 10 20 60 60 :hidden) (b 70 20 60 60 :hidden)
             (c 10 20 60 60) (d 70 20 60 60))
           (evaluated-plan '(overlay () (share-h () a b) (share-h () c d))
                    :history '(d)))
  ;; a window of the first container, nested one level down
  (is-plan '((a 10 20 60 60) (b 70 20 60 60)
             (c 10 20 60 60 :hidden) (d 70 20 60 60 :hidden))
           (evaluated-plan '(overlay () (share-h () a b) (share-h () c d))
                    :history '(b))))

(test evaluation-keeps-the-rect-of-a-hidden-window
  (is-plan '((a 10 20 120 60) (b 10 20 120 60 :hidden) (c 10 20 120 60 :hidden))
           (evaluated-plan '(overlay () a b c))))

(test evaluation-hides-a-leaf-that-rounds-to-zero-area
  ;; share-h in (10 20 1 60), thirds: edges at 10, 31/3, 32/3 and 11 round to
  ;; 10, 10, 11 and 11. So a is 0 wide at 10, b is 1 wide at 10, c is 0 wide
  ;; at 11.
  (is-plan '((a 10 20 0 60 :hidden) (b 10 20 1 60) (c 11 20 0 60 :hidden))
           (evaluated-plan '(share-h () a b c) :area (rect 10 20 1 60))))

(test evaluation-rounds-share-h-into-an-exact-partition
  ;; share-h in (5 7 100 30), thirds: edges 5, 38 1/3, 71 2/3 and 105 round
  ;; to 5, 38, 72 and 105: widths 33, 34 and 33, with no gap or overlap.
  (is-plan '((a 5 7 33 30) (b 38 7 34 30) (c 72 7 33 30))
           (evaluated-plan '(share-h () a b c) :area (rect 5 7 100 30))))

(test evaluation-rounds-share-v-into-an-exact-partition
  ;; as above, down the height: edges 7, 40, 74 and 107.
  (is-plan '((a 5 7 30 33) (b 5 40 30 34) (c 5 74 30 33))
           (evaluated-plan '(share-v () a b c) :area (rect 5 7 30 100))))

;;; Leaf step

(test leaf-step-rounds-the-four-edges-not-the-size
  ;; (1/2 3/2 1 1): x 0 and 2 (round 1/2 = 0, round 3/2 = 2), y 2 and 2
  ;; (round 3/2 = 2, round 5/2 = 2): width 2, height 0, so hidden.
  (is (equal '(0 2 2 0 :hidden)
             (placement-form
              (leaf-placement (rect 1/2 3/2 1 1) t (test-style)))))
  ;; (5/2 7/2 2 2): x 2 and 4 (round 9/2 = 4), y 4 and 6 (round 7/2 = 4,
  ;; round 11/2 = 6): a 2 by 2 window, visible.
  (is (equal '(2 4 2 2)
             (placement-form
              (leaf-placement (rect 5/2 7/2 2 2) t (test-style))))))

(test leaf-step-keeps-the-rect-of-a-hidden-placement
  (is (equal '(1 2 3 4 :hidden)
             (placement-form
              (leaf-placement (rect 1 2 3 4) nil (test-style))))))

(test leaf-step-is-hidden-when-either-rounded-size-is-zero
  (is (equal '(1 2 0 4 :hidden)
             (placement-form (leaf-placement (rect 1 2 0 4) t (test-style)))))
  (is (equal '(1 2 3 0 :hidden)
             (placement-form (leaf-placement (rect 1 2 3 0) t (test-style))))))

;;; Leaf step with a style: gap shares, reserved rings, hidden when too small

(test leaf-placement-insets-by-the-gap-shares-floor-first
  ;; an even gap: 2 on every side
  (is (equal '(2 2 6 6)
             (placement-form (leaf-placement (rect 0 0 10 10) t
                                             (test-style :inner-gap 4)))))
  ;; an odd gap: floor 2 on the left and top, ceiling 3 on the right and bottom
  (is (equal '(2 2 5 5)
             (placement-form (leaf-placement (rect 0 0 10 10) t
                                             (test-style :inner-gap 5)))))
  ;; the origin of the tile counts
  (is (equal '(12 22 5 5)
             (placement-form (leaf-placement (rect 10 20 10 10) t
                                             (test-style :inner-gap 5))))))

(test leaf-placement-insets-by-the-reserved-rings-only
  ;; R = 3 on every side
  (is (equal '(3 3 4 4)
             (placement-form
              (leaf-placement (rect 0 0 10 10) t (ringed-style)))))
  ;; an unreserved ring takes nothing: R = 1
  (is (equal '(1 1 8 8)
             (placement-form (leaf-placement (rect 0 0 10 10) t
                                             (test-style
                                              :rings '((1 0 0) (5 0 0 nil)))))))
  ;; the gap share and R add: left and top 2 + 3, right and bottom 3 + 3
  (is (equal '(5 5 9 9)
             (placement-form (leaf-placement (rect 0 0 20 20) t
                                             (ringed-style :inner-gap 5))))))

(test leaf-placement-rounds-the-tile-before-insetting
  ;; (5/2 7/2 20 20) rounds edge by edge to (2 4 20 20); the insets 2 + 1 = 3
  ;; then apply whole: (5 7 14 14). Insetting before rounding would put x at 6.
  (is (equal '(5 7 14 14)
             (placement-form (leaf-placement (rect 5/2 7/2 20 20) t
                                             (test-style :inner-gap 4
                                                         :rings '((1 0 0))))))))

(test leaf-placement-does-not-read-the-padding
  (is (equal '(0 0 10 10)
             (placement-form (leaf-placement (rect 0 0 10 10) t
                                             (test-style
                                              :padding '(7 8 9 10)))))))

(test leaf-placement-keeps-the-inset-rect-of-a-hidden-placement
  (is (equal '(2 2 5 5 :hidden)
             (placement-form (leaf-placement (rect 0 0 10 10) nil
                                             (test-style :inner-gap 5))))))

(test leaf-placement-hides-a-window-whose-insets-exceed-its-tile
  ;; 4 wide, inset 5 + 5: no width
  (let ((placed (leaf-placement (rect 0 0 4 20) t (test-style :inner-gap 10))))
    (is-false (has-area-p (placement-rect placed)))
    (is-false (placement-visible-p placed)))
  ;; 10 high, inset 5 + 5: no height
  (let ((placed (leaf-placement (rect 0 0 20 10) t (test-style :inner-gap 10))))
    (is-false (has-area-p (placement-rect placed)))
    (is-false (placement-visible-p placed)))
  ;; one pixel left each way: visible
  (let ((placed (leaf-placement (rect 0 0 11 11) t (test-style :inner-gap 10))))
    (is-true (has-area-p (placement-rect placed)))
    (is-true (placement-visible-p placed))))

;;; A bar and its client share the box a plain window keeps

(defun mixed-sibling-plan (children style &key (area (rect 0 0 600 300)) titled)
  "The plan of CHILDREN as a mixed SHARE-H's children in AREA under STYLE.
Each child whose item is in TITLED asks for a title of STYLE's bar height; the
rest are plain. A child may be a container literal, so a tabbed child draws its
own bar."
  (let ((mixed (make-symbol "MIXED")))
    (with-rule-functions
        ((mixed (lambda (kids params rect active)
                  (loop for child in kids
                        for placed in (share-h kids params rect active)
                        collect (if (member (child-item child) titled
                                            :test #'eq)
                                    (placement-with
                                     placed
                                     :request (title-request
                                               (style-bar-height style)))
                                    placed)))))
      (evaluated-plan (list* mixed nil children) :area area :style style))))

(defun frame-rect-form (plan window)
  "WINDOW's frame in PLAN as data: its bar's bounds when a title or shared tab
bar frames it, else its placement."
  (let* ((placed (plan-placement plan window))
         (bar (orrery.model::frame-bar plan window placed (placed-bars plan))))
    (rect-form (if bar
                   (bar-bounds (placed-bar-bar bar))
                   (placement-rect placed)))))

(defun frame-border-box-form (plan window style)
  "The border box around WINDOW's frame in PLAN under STYLE, as data."
  (rect-form (border-box (apply #'rect (frame-rect-form plan window)) style)))

(defun window-tile-form (plan window)
  "The tile WINDOW's placement in PLAN was made from, as data."
  (rect-form (orrery.model::window-tile-rect
              plan window (plan-placement plan window)
              (placed-bars plan))))

(defun border-box-insets (box tile)
  "BOX's left, right and bottom edges as distances inside TILE."
  (list (- (first box) (first tile))
        (- (+ (first tile) (third tile)) (+ (first box) (third box)))
        (- (+ (second tile) (fourth tile)) (+ (second box) (fourth box)))))

(defun horizontal-gaps (boxes)
  "The gaps between adjacent BOXES, (x y width height) forms in a row."
  (loop for (left right) on boxes
        while right
        collect (- (first right) (+ (first left) (third left)))))

(test a-bar-and-its-client-occupy-the-plain-box-of-the-same-tile
  ;; Three siblings in one share-h under gap 20 and a 2px reserved ring: the
  ;; insets are 10 + 2 = 12 a side. A plain window, a titled window and a tabbed
  ;; container therefore all have the same item box (12 12 176 276) in their
  ;; 200-wide tiles. The title and tab bars are the top 20 rows of that box,
  ;; and the clients are flush below them, inset only on right, bottom and
  ;; left; the border boxes, what rings are drawn around, are exactly the 20px
  ;; gap apart with equal tops and bottoms.
  (let ((style (test-style :inner-gap 20 :rings '((2 0 0)) :bar-height 20)))
    (let* ((plan (mixed-sibling-plan '(a b (tabbed () c)) style :titled '(b)))
           (plain (window-form plan 'a))
           (title (find 'b (plan-bars plan) :key #'bar-subject :test #'eq))
           (tab (find :tab (plan-bars plan) :key #'bar-kind))
           (titled (rect-form (bar-bounds title)))
           (tabbed (rect-form (bar-bounds tab)))
           (clients (list (window-form plan 'a)
                          (window-form plan 'b)
                          (window-form plan 'c))))
      (is (equal '(12 12 176 276) plain))
      (is (equal '(212 12 176 20) (rect-form (bar-reserve title))))
      (is (equal '(412 12 176 20) (rect-form (bar-reserve tab))))
      (is (equal '(212 12 176 276) titled) "the title box")
      (is (equal '(412 12 176 276) tabbed) "the tab box")
      (is (equal '((12 12 176 276) (212 32 176 256)
                   (412 32 176 256))
                 clients)
          "the titled and tabbed clients are flush below their bars")
      (let* ((boxes (mapcar (lambda (form)
                              (rect-form
                               (border-box (apply #'rect form) style)))
                            (list plain titled tabbed)))
             (x (mapcar #'first boxes))
             (y (mapcar #'second boxes))
             (right (mapcar (lambda (box) (+ (first box) (third box)))
                            boxes)))
        (is (equal (list 10 210 410) x))
        (is (equal '((10 10 180 280) (210 10 180 280) (410 10 180 280))
                   boxes))
        (is (= 20 (- (second x) (first right))) "the first gap")
        (is (= 20 (- (third x) (second right))) "the second gap")
        (is (equal (list (first y) (first y) (first y)) y))))))

(test an-odd-gap-keeps-titled-tabbed-and-plain-siblings-aligned
  ;; A 7px gap splits as 3 before and 4 after, and the 2px ring is reserved
  ;; too. A plain window, a titled window and a tabbed container still have
  ;; border boxes with one top and one bottom, and their gaps are the 7px a
  ;; pair of plain siblings has under the same style.
  (let* ((style (test-style :inner-gap 7 :rings '((2 0 0)) :bar-height 20))
         (plan (mixed-sibling-plan '(a b (tabbed () c)) style :titled '(b)))
         (plain (mixed-sibling-plan '(a b) style))
         (boxes (loop for window in '(a b c)
                      collect (frame-border-box-form plan window style)))
         (plain-boxes (loop for window in '(a b)
                            collect (frame-border-box-form plain window style))))
    (is (= 1 (length (remove-duplicates
                      (mapcar (lambda (box) (second box)) boxes)))))
    (is (= 1 (length (remove-duplicates
                      (mapcar (lambda (box) (+ (second box) (fourth box)))
                              boxes)))))
    (is (equal '(7 7) (horizontal-gaps boxes)))
    (is (equal (horizontal-gaps boxes)
               (list (first (horizontal-gaps plain-boxes))
                     (first (horizontal-gaps plain-boxes)))))))

(test a-nested-share-v-under-a-tab-bar-keeps-the-plain-siblings-box
  ;; The plain sibling a and the tabbed container have equal tiles. Inside the
  ;; tabbed pane a share-v fills the content below the tab bar, so its leaves
  ;; b and c keep the plain sibling's left, right and bottom border-box insets;
  ;; b, the top leaf, keeps its ring below the bar but no gap share.
  (let* ((style (test-style :inner-gap 7 :rings '((2 0 0)) :bar-height 20))
         (plan (mixed-sibling-plan '(a (tabbed () (share-v () b c)))
                                   style))
         (boxes (loop for window in '(a b c)
                      collect (frame-border-box-form plan window style)))
         (tiles (loop for window in '(a b c)
                      collect (window-tile-form plan window)))
         (tab (find :tab (plan-bars plan) :key #'bar-kind))
         (reserve (bar-reserve tab))
         (seam (+ (rect-y reserve) (rect-height reserve))))
    (is (= (+ seam (reserved-width style))
           (second (window-item-form plan 'b))))
    (is (equal (border-box-insets (first boxes) (first tiles))
               (border-box-insets (second boxes) (second tiles))))
    (is (equal (border-box-insets (first boxes) (first tiles))
               (border-box-insets (third boxes) (third tiles))))))

(test a-maximised-titled-window-keeps-the-untitled-box
  ;; A maximised window's title, when a style titles it, is the top strip of
  ;; the same inset box: the bar bounds that same box, and the client fills it
  ;; below the title. The box equals the placement of a maximised untitled
  ;; window under the same geometry.
  (let* ((bounds (list :inner-gap 7 :rings '((2 0 0)) :bar-height 20))
         (titled-style (apply #'test-style :title-bars t bounds))
         (untitled-style (apply #'test-style bounds))
         (form '(share-h () a b))
         (marks '((a :maximized :on)))
         (titled (show-in-output
                  (marked-plan form marks :history '(a)
                               :area (rect 0 0 600 300) :style titled-style)))
         (untitled (show-in-output
                    (marked-plan form marks :history '(a)
                                 :area (rect 0 0 600 300)
                                 :style untitled-style)))
         (bar (find :title (plan-bars titled) :key #'bar-kind)))
    (is-true bar "fixture: the maximised titled window has a title")
    (is (equal (rect-form (bar-bounds bar))
               (window-form untitled 'a)))
    (is (equal (window-form titled 'a)
               (list (rect-x (bar-bounds bar))
                     (+ (rect-y (bar-bounds bar))
                        (rect-height (bar-reserve bar)))
                     (rect-width (bar-bounds bar))
                     (- (rect-height (bar-bounds bar))
                        (rect-height (bar-reserve bar)))))
        "the titled client is the box below the bar")))

(test window-tile-rect-recovers-the-tile-behind-a-plain-title-or-tab-bar
  ;; The three equal tiles behind a plain, a titled and a tabbed sibling: each
  ;; bar and client share the tile's inset box, so the shadow room is the whole
  ;; tile again, not the item box the bar publishes.
  (let* ((style (test-style :inner-gap 7 :rings '((2 0 0)) :bar-height 20))
         (plan (mixed-sibling-plan '(a b (tabbed () c)) style :titled '(b))))
    (is (equal '((0 0 200 300) (200 0 200 300) (400 0 200 300))
               (loop for window in '(a b c)
                     collect (window-tile-form plan window))))))

;;; border-box

(test border-box-grows-the-window-rect-by-the-reserved-ring-width
  (is (equal '(5 5 490 590)
             (rect-form (border-box (rect 8 8 484 584) (ringed-style)))))
  ;; an unreserved ring adds nothing
  (is (equal '(9 19 32 42)
             (rect-form (border-box (rect 10 20 30 40)
                                    (test-style
                                     :rings '((1 0 0) (4 0 0 nil)))))))
  (is (equal '(10 20 30 40)
             (rect-form (border-box (rect 10 20 30 40)
                                    (test-style :rings '((4 0 0 nil)))))))
  ;; the gap and the padding add nothing either
  (is (equal '(10 20 30 40)
             (rect-form (border-box (rect 10 20 30 40)
                                    (test-style :inner-gap 7
                                                :padding '(1 2 3 4)))))))

;;; evaluate with a style

(test evaluation-leaf-step-worked-case
  ;; design § The leaf step: i = 10, rings 1 and 2 (R = 3). a's tile is x 0-500
  ;; and its border box x 5-495; its window rect x 8-492, y 8-592 (tile y 0-600
  ;; less 5 + 3 either side). b's tile is x 500-1000, border box 505-995.
  (let* ((style (ringed-style :inner-gap 10))
         (plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                 :style style)))
    (is-plan '((a 8 8 484 584) (b 508 8 484 584)) plan)
    (is (equal '(5 5 490 590) (border-box-form plan 'a style)))
    (is (equal '(505 5 490 590) (border-box-form plan 'b style)))))

(test evaluation-leaf-step-odd-gap-variant-of-the-worked-case
  ;; i = 5: shares 2 and 3. a's window rect is x 5-494, y 5-594; its border
  ;; box ends at 497. b's window rect starts at 505; its border box at 502:
  ;; 5 apart.
  (let* ((style (ringed-style :inner-gap 5))
         (plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                 :style style)))
    (is-plan '((a 5 5 489 589) (b 505 5 489 589)) plan)
    (is (equal '(2 2 495 595) (border-box-form plan 'a style)))
    (is (equal '(502 2 495 595) (border-box-form plan 'b style)))))

(test evaluation-insets-the-area-by-the-padding-top-right-bottom-left
  ;; i = 5 (shares 2 and 3), one window. Its window rect lies padding + 2 from
  ;; the left and top and padding + 3 from the right and bottom of the area
  ;; 1000 x 600, the padding being (top right bottom left). The root's entry
  ;; is the padded area.
  (loop for (padding window-rect root-rect)
          in '(((7 11 13 17) (19 9 967 575) (17 7 972 580))
               ((0 0 0 0) (2 2 995 595) (0 0 1000 600))
               ((-1 -2 -3 -4) (-2 1 1001 599) (-4 -1 1006 604)))
        do (is-plan (list :windows (list (cons 'a window-rect))
                          :containers (list (append '(share-h) root-rect
                                                    '(:active a))))
                    (evaluated-plan '(share-h () a)
                                    :area *wide-area*
                                    :style (test-style :inner-gap 5
                                                       :padding padding))
                    (format nil "padding ~S" padding))))

(test evaluation-negative-padding-cancels-the-gap-share
  ;; i = 10, padding -5: the edge windows are flush with the area
  (let ((style (test-style :inner-gap 10 :padding '(-5 -5 -5 -5))))
    (is-plan '((a 0 0 495 600) (b 505 0 495 600))
             (evaluated-plan '(share-h () a b) :area *wide-area* :style style)))
  ;; with a reserved ring of 2 it is the border boxes that are flush
  (let* ((style (test-style :inner-gap 10 :padding '(-5 -5 -5 -5)
                            :rings '((2 0 0))))
         (plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                 :style style)))
    (is-plan '((a 2 2 491 596) (b 507 2 491 596)) plan)
    (is (equal '(0 0 495 600) (border-box-form plan 'a style)))
    (is (equal '(505 0 495 600) (border-box-form plan 'b style)))))

(test evaluation-reserved-rings-add-to-every-side-and-unreserved-ones-add-nothing
  (let ((area (rect 0 0 100 60)))
    ;; i = 0, rings 4 and 1 reserved: R = 5 all round
    (let ((style (test-style :rings '((4 0 0) (1 0 0)))))
      (is-plan '((a 5 5 90 50))
               (evaluated-plan '(share-h () a) :area area :style style)))
    ;; a trailing unreserved ring changes nothing
    (let ((style (test-style :rings '((4 0 0) (1 0 0) (7 0 0 nil)))))
      (is-plan '((a 5 5 90 50))
               (evaluated-plan '(share-h () a) :area area :style style)))
    ;; with i = 5, R = 5 adds to the shares 2 and 3: 7 and 8
    (let* ((style (test-style :inner-gap 5 :rings '((4 0 0) (1 0 0))))
           (plan (evaluated-plan '(share-h () a) :area area :style style)))
      (is-plan '((a 7 7 85 45)) plan)
      (is (equal '(2 2 95 55) (border-box-form plan 'a style))))))

(test evaluation-hides-a-window-whose-insets-exceed-its-tile
  (let ((area (rect 0 0 100 60)))
    ;; i = 60: both tiles, 50 wide, are consumed by 30 + 30
    (let ((plan (evaluated-plan '(share-h () a b) :area area
                                :style (test-style :inner-gap 60))))
      (dolist (window '(a b))
        (is-false (has-area-p (placement-rect (plan-placement plan window))))
        (is-false (placement-visible-p (plan-placement plan window)))))
    ;; i = 50 in a tile 40 wide: the width is gone, the height 60 - 50 = 10
    ;; is not
    (let ((plan (evaluated-plan '(share-h () a) :area (rect 0 0 40 60)
                                :style (test-style :inner-gap 50))))
      (is-false (has-area-p (placement-rect (plan-placement plan 'a))))
      (is-false (placement-visible-p (plan-placement plan 'a))))
    ;; i = 20: a's tile, 10 wide, hides; b's, 90 wide, keeps 90 - 20 by 60 - 20
    (let ((plan (evaluated-plan '(share-h () (a 1) (b 9)) :area area
                                :style (test-style :inner-gap 20))))
      (is-false (placement-visible-p (plan-placement plan 'a)))
      (is (equal '(20 10 70 40) (window-form plan 'b))))))

(test evaluation-gives-a-hidden-tab-the-rect-of-the-visible-one
  ;; overlay: b is hidden. Both tiles are *tile*, (10 20 120 60), inset 5 + 2.
  (is-plan '((a 17 27 106 46) (b 17 27 106 46 :hidden))
           (evaluated-plan '(overlay () a b)
                           :style (test-style :inner-gap 10
                                              :rings '((2 0 0))))))

(test evaluation-ignores-the-style-slots-outside-the-layout
  ;; same gap, padding and reserved rings; everything else differs
  (let* ((form '(share-h () a (overlay () b c) (share-v () d e)))
         (plain (test-style :inner-gap 6 :padding '(1 2 3 4) :rings '((2 0 0))))
         (dressed (test-style :inner-gap 6 :padding '(1 2 3 4)
                              :rings '((2 "#ff0000" "#00ff00")
                                       (9 1 2 nil)
                                       (3 "#0000ff80" "#abcdef" nil))
                              :tab-focused '("#111111" "#eeeeee")
                              :tab-active '("#222222" "#dddddd")
                              :tab-inactive '("#333333" "#cccccc")
                              :font-family "Serif" :font-size 20))
         (expected (windows-literal
                    (evaluated-plan form :area *wide-area* :style plain))))
    (is (= 5 (length expected)))
    (is (equal expected
               (windows-literal
                (evaluated-plan form :area *wide-area* :style dressed))))))

;;; Invalid rule results

(test evaluation-rejects-a-result-with-the-wrong-number-of-placements
  (with-rules ((too-few) (too-many))
    (is-rejected-naming
     too-few
     (evaluate-ruled-by too-few
                        (lambda (children rect)
                          (rest (whole-rect-placements children rect)))))
    (is-rejected-naming
     too-many
     (evaluate-ruled-by too-many
                        (lambda (children rect)
                          (cons (placement rect)
                                (whole-rect-placements children rect)))))))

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
       inner-bad (evaluated-plan (list 'share-h nil 'a (list inner-bad nil 'b 'c)))))))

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
                                 (whole-rect-placements children rect)))))
        (is-rejected-naming
         outer-bad (evaluated-plan (list outer-bad nil (list spy nil 'b) 'a))))
      (is (null spied)))))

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

;;; Recent window

(defun recent-window-of (form history)
  "The recent window of the root container of the tree literal FORM."
  (recent-window (tree-of form) history))

(test recent-window-of-a-window-is-the-window
  (is (eq 'a (recent-window 'a '(b a))))
  (is (eq 'a (recent-window 'a '())))
  (is (eq 'a (recent-window 'a '(b)))))

(test recent-window-of-a-container-is-the-most-recent-window-inside-it
  (is (eq 'c (recent-window-of '(share-h () a b c) '(c))))
  (is (eq 'b (recent-window-of '(share-h () a b c) '(b a))))
  ;; x is not inside, so the next of the history decides
  (is (eq 'd (recent-window-of '(share-h () a b d) '(x d a)))))

(test recent-window-finds-a-window-nested-at-any-depth
  (let ((form '(share-h () a (share-v () b (share-h () c d)))))
    (is (eq 'd (recent-window-of form '(d a))))
    (is (eq 'c (recent-window-of form '(x c d))))))

(test recent-window-without-history-is-the-first-window
  (let ((form '(share-h () (share-v () a b) c)))
    (is (eq 'a (recent-window-of form '())))
    (is (eq 'a (recent-window-of form '(x y))))))

(test recent-window-takes-the-first-window-not-the-first-child
  ;; the first child holds no window; the answer is b, as walking the windows
  ;; in order gives, not nil from stopping at the empty first child
  (is (eq 'b (recent-window-of '(tabbed () (overlay () (overlay ()) b) c)
                               '()))))

(test recent-window-of-an-empty-container-is-nil
  (is (null (recent-window-of '(share-h ()) '(a))))
  (is (null (recent-window-of '(share-h ()) '())))
  (is (null (recent-window-of '(share-h () (share-v ())) '(a)))))

;;; Rule redefinition

(test evaluation-follows-a-rule-redefined-through-its-symbol
  (with-rules ((live))
    (let ((tree (tree-of (list live nil 'a 'b))))
      (with-rule-functions ((live (rule-function #'whole-rect-placements)))
        (is-plan '((a 10 20 120 60) (b 10 20 120 60))
                 (evaluate tree *tile* nil (make-style)))
        ;; the same tree, the symbol redefined: the next plan differs
        (setf (fdefinition live)
              (rule-function
               (lambda (children rect)
                 (whole-rect-placements
                  children (rect (rect-x rect) (rect-y rect)
                                 (/ (rect-width rect) 2)
                                 (rect-height rect))))))
        (is-plan '((a 10 20 60 60) (b 10 20 60 60))
                 (evaluate tree *tile* nil (make-style)))))))

(test with-rule-functions-restores-a-global-rule-and-unbinds-a-fresh-one
  (let ((before (evaluated-plan '(share-h () a b))))
    (with-rules ((fresh))
      (with-rule-functions (('share-h (rule-function #'whole-rect-placements))
                            (fresh (rule-function #'whole-rect-placements)))
        (is-plan '((a 10 20 120 60) (b 10 20 120 60))
                 (evaluated-plan '(share-h () a b))))
      (is-false (fboundp fresh)))
    (is-plan (windows-literal before) (evaluated-plan '(share-h () a b)))))

;;; Round trip

(test evaluation-returns-the-same-plan-after-a-trip-through-overlay
  ;; ratio 3/5 of 120 = 72, so the master is (10 20 72 60). The stack is
  ;; (82 20 48 60) split 2:1 in height: b is 40 high, c 20.
  (let* ((tree (tree-of '(master-stack (:ratio 3/5 :left-max 0) a (b 2) c)))
         (style (make-style))
         (before (evaluate tree *tile* nil style))
         (overlaid (evaluate (tree-set-rule tree :root 'overlay) *tile* nil style))
         (after (evaluate (tree-set-rule (tree-set-rule tree :root 'overlay) :root
                                         'master-stack)
                          *tile* nil style)))
    (is-plan '((a 10 20 72 60) (b 82 20 48 40) (c 82 60 48 20)) before)
    ;; overlay: the whole tile, the first child active
    (is-plan '((a 10 20 120 60) (b 10 20 120 60 :hidden)
               (c 10 20 120 60 :hidden))
             overlaid)
    (is-plan (windows-literal before) after)))

;;; Plan lookup

(test plan-lookup-finds-a-windows-placement-or-nothing
  (let ((plan (evaluated-plan '(share-h () a b))))
    (is (eq (cdr (second (plan-windows plan))) (plan-placement plan 'b)))
    (is (equal '(10 20 60 60) (placement-form (plan-placement plan 'a))))
    (is (null (plan-placement plan 'z)))
    (is (null (plan-placement (make-plan) 'a)))))

;;; The plan struct

(test the-empty-plan-has-no-windows-containers-or-style
  (let ((plan (make-plan)))
    (is (plan-p plan))
    (is (null (plan-windows plan)))
    (is (null (plan-containers plan)))
    (is (null (plan-style plan)))
    (is (null (arrange-operations plan)))
    (is (null (render-operations plan nil (sizes-of))))))

(test plan-slots-have-no-writers
  (dolist (writer '((setf plan-windows) (setf plan-containers) (setf plan-style)
                    (setf plan-area) (setf plan-history) (setf plan-zooms)
                    (setf container-entry-container) (setf container-entry-rect)
                    (setf container-entry-content)
                    (setf container-entry-visible-p) (setf container-entry-active)))
    (is-false (fboundp writer) "~S exists" writer)))

;;; The bars a plan publishes. See design § Rules and published bars.

(test the-empty-plan-has-no-bars
  (is (null (plan-bars (make-plan))))
  (is-false (fboundp '(setf plan-bars))))

(test plan-with-keeps-the-bars
  ;; a slot added to PLAN is added to PLAN-WITH too, or a shown plan loses it
  (let* ((bars (list (orrery.model::bar :title 'a (rect 0 0 10 8)
                                          (rect 0 0 10 8) t)))
         (plan (make-plan :bars bars)))
    (is (eq bars (plan-bars plan)))
    (is (eq bars (plan-bars (orrery.model::plan-with
                             plan :zooms '((a . :maximized))))))))

(test plan-from-literal-and-plan-literal-are-inverse
  (let* ((style (make-style))
         (literal (list :windows '((a 0 0 50 50) (b 50 0 50 50 :hidden))
                        :containers '((overlay 0 0 100 50 :active a)
                                      (share-h 0 0 100 50 :hidden :active (share-v () b c)
                                       :reserve (0 0 100 8)))
                        :style style))
         (plan (plan-from-literal literal)))
    (is (plan-p plan))
    (is (eq style (plan-style plan)))
    (is (equal literal (plan-literal plan)))
    (is (equal '((a 0 0 50 50))
               (windows-literal (plan-from-literal '((a 0 0 50 50))))))
    (let ((shown (append literal '(:zooms ((a . :fullscreen))))))
      (is (equal shown (plan-literal (plan-from-literal shown)))))))

;;; Container entries

(defparameter *nested-form*
  '(share-h () a (share-v () b (share-h () c d)) (overlay () e f))
  "Four containers: the root, then a share-v holding a share-h, then an overlay.")

(test evaluation-makes-one-container-entry-per-container-in-tree-pre-order
  ;; *tile* is (10 20 120 60): thirds of width 40. The share-v's share-h is the
  ;; tile (50 50 40 30). Pre-order puts that before the overlay, which
  ;; level order would not.
  (is-plan (list :windows '((a 10 20 40 60) (b 50 20 40 30) (c 50 50 20 30)
                            (d 70 50 20 30) (e 90 20 40 60) (f 90 20 40 60 :hidden))
                 :containers '((share-h 10 20 120 60 :active a)
                               (share-v 50 20 40 60 :active b)
                               (share-h 50 50 40 30 :active c)
                               (overlay 90 20 40 60 :active e)))
           (evaluated-plan *nested-form*))
  (is (= 4 (length (plan-containers (evaluated-plan *nested-form*))))))

(test container-entries-hold-the-containers-of-the-tree
  (let* ((tree (tree-of *nested-form*))
         (plan (evaluate tree *tile* nil (make-style)))
         (entries (plan-containers plan)))
    (is (eq tree (container-entry-container (first entries))))
    (is (eq (child-item (second (container-children tree)))
            (container-entry-container (second entries))))))

(test container-entry-rects-are-the-rounded-container-rects
  ;; thirds of 1000 are fractional: edges 0, 1000/3, 2000/3 and 1000 round to
  ;; 0, 333, 667 and 1000.
  (let* ((plan (evaluated-plan '(share-h () (share-v () a b) (share-v () c d)
                                 (share-v () e f))
                               :area (rect 0 0 1000 600)))
         (rects (mapcar #'container-entry-rect (plan-containers plan))))
    (is (equalp (list (rect 0 0 1000 600)
                      (round-rect (rect 0 0 1000/3 600))
                      (round-rect (rect 1000/3 0 1000/3 600))
                      (round-rect (rect 2000/3 0 1000/3 600)))
                rects))
    (is (equal '((0 0 1000 600) (0 0 333 600) (333 0 334 600) (667 0 333 600))
               (mapcar #'rect-form rects)))))

;;; A centred master-stack rounds its exact placements to whole pixels. See
;;; design § The column model → Invariants.

(defun column-forms (plan)
  "The published rects of the windows a, m and b of PLAN, left to right,
as (x y width height) forms."
  (mapcar (lambda (window) (window-form plan window)) '(a m b)))

(defun is-columns-tile (area-x area-width forms)
  "Check that FORMS, the rects of a left column, a master and a right column,
tile the span from AREA-X of AREA-WIDTH, with side widths at most 2 apart."
  (destructuring-bind (left master right) forms
    (is (= area-x (first left)))
    (is (= (+ (first left) (third left)) (first master)) "~S" forms)
    (is (= (+ (first master) (third master)) (first right)) "~S" forms)
    (is (= (+ area-x area-width) (+ (first right) (third right))) "~S" forms)
    (is (<= (abs (- (third left) (third right))) 2) "~S" forms)))

(test centred-columns-publish-at-whole-pixels-at-an-integer-origin
  ;; 101 wide at ratio 50/101: exact 25 1/2, 50, 25 1/2 publish as 26, 50, 25
  (let ((plan (evaluated-plan (columns '(a) 'm '(b) :params '(:ratio 50/101))
                              :area (rect 0 0 101 60))))
    (is (equal '((0 0 26 60) (26 0 50 60) (76 0 25 60)) (column-forms plan)))))

(test centred-columns-publish-at-whole-pixels-at-a-half-pixel-origin
  ;; the master-stack spans 67 1/2 to 337 1/2 (270 wide) under weights 1 4 5 of
  ;; 675; ratio 28/45 gives the master 168: exact 51, 168, 51 publish as 50, 168, 52
  (let ((plan (evaluated-plan
               `(share-h () x (,(columns '(a) 'm '(b) :params '(:ratio 28/45)) 4) (z 5))
               :area (rect 0 0 675 60))))
    (is (equal '((68 0 50 60) (118 0 168 60) (286 0 52 60)) (column-forms plan)))))

(test centred-columns-tile-the-area-and-publish-sides-at-most-2-apart
  (dolist (ratio '(1/3 2/5 1/2 3/5 7/10 50/101))
    (dolist (width '(100 101 102 103 105))
      (is-columns-tile 0 width
                       (column-forms (evaluated-plan
                                      (columns '(a) 'm '(b) :params `(:ratio ,ratio))
                                      :area (rect 0 0 width 60)))))
    ;; nested at 67 1/2: the master-stack's span is 270 wide
    (is-columns-tile 68 270
                     (column-forms
                      (evaluated-plan
                       `(share-h () x (,(columns '(a) 'm '(b) :params `(:ratio ,ratio)) 4)
                                 (z 5))
                       :area (rect 0 0 675 60))))))

(test container-entries-inherit-visibility
  ;; the overlay shows only its first child; the second share-h, and the
  ;; share-v inside it, are hidden whatever their own rules say.
  (let ((plan (evaluated-plan
               '(overlay () (share-h () a b) (share-h () (share-v () c d) e)))))
    (is (equal '(t t nil nil)
               (mapcar #'container-entry-visible-p (plan-containers plan))))
    (is-plan (list :containers
                   '((overlay 10 20 120 60 :active (share-h () a b))
                     (share-h 10 20 120 60 :active a)
                     (share-h 10 20 120 60 :hidden :active (share-v () c d))
                     (share-v 10 20 60 60 :hidden :active c)))
             plan)))

(test the-root-entry-is-visible
  (is (container-entry-visible-p (first (plan-containers (evaluated-plan '(share-h () a))))))
  (is (container-entry-visible-p
       (first (plan-containers (evaluated-plan '(overlay () a b)))))))

(test the-active-child-of-a-container-entry-follows-the-history
  (let* ((tree (tree-of '(overlay () (share-h () a b) (share-h () c d))))
         (children (container-children tree)))
    (flet ((active-of-root (history)
             (container-entry-active
              (first (plan-containers (evaluate tree *tile* history (make-style)))))))
      (is (eq (first children) (active-of-root '())) "no history: the first child")
      (is (eq (first children) (active-of-root '(x))))
      (is (eq (second children) (active-of-root '(d))))
      (is (eq (first children) (active-of-root '(b d)))))))

(test an-empty-root-has-no-container-entry-and-its-rule-is-not-called
  (with-rules ((spy))
    (let ((calls 0))
      (with-rule-functions ((spy (rule-function
                                  (lambda (children rect)
                                    (incf calls)
                                    (whole-rect-placements children rect)))))
        (is (null (plan-containers (evaluated-plan (list spy nil)))))
        (is (null (plan-containers (evaluated-plan '(share-h ())))))
        ;; an empty child holds a place but has no entry; the root has one
        (is (= 1 (length (plan-containers
                          (evaluated-plan (list 'share-h nil 'a (list spy nil))))))))
      (is (zerop calls) "the rule was called ~D times" calls))))

(test the-active-child-of-an-entry-is-the-one-passed-to-the-rule
  (with-rules ((spy))
    (let ((received :never-called))
      (with-rule-functions ((spy (lambda (children params rect active)
                                   (declare (ignore params))
                                   (setf received active)
                                   (whole-rect-placements children rect))))
        (let* ((tree (tree-of (list spy nil 'a 'b)))
               (plan (evaluate tree *tile* '(b) (make-style)))
               (entry-active (container-entry-active (first (plan-containers plan)))))
          (is (eq (second (container-children tree)) received)
              "the rule got ~S, not the second child" received)
          (is (eq entry-active received)
              "the entry holds ~S, the rule got ~S" entry-active received))))))

(test evaluation-puts-the-style-it-was-given-in-the-plan
  (let ((style (test-style :inner-gap 2)))
    (is (eq style (plan-style (evaluated-plan '(share-h () a b) :style style))))
    (is (eq style (plan-style (evaluated-plan '(share-h ()) :style style))))
    (is-plan (list :style style) (evaluated-plan '(overlay () a) :style style))))

(test a-container-whose-rule-reserves-nothing-keeps-its-whole-tile
  (let* ((style (test-style :rings '((2 "#112233" "#445566"))))
         (plan (evaluated-plan *nested-form* :style style)))
    (is (plusp (length (plan-containers plan))))
    (is (every (lambda (entry)
                 (equal (rect-form (container-entry-rect entry))
                        (rect-form (container-entry-content entry))))
               (plan-containers plan)))
    (is (null (plan-bars plan)))))

;;; The reserve of a container entry. A rule's reserve function is written as
;;; data in the test, as a rule is above.

(defun evaluate-reserved-by (rule reserve reserve-fn
                             &key (area *tile*) (windows '(a b))
                               (rule-fn #'whole-rect-placements))
  "Evaluate a flat tree of WINDOWS in AREA, ruled by the symbol RULE, whose
reserve is the symbol RESERVE: both defined for the duration, RULE as the rule
function of RULE-FN (children rect), RESERVE as the reserve function that
returns (funcall RESERVE-FN rect), RECT the container's rect it was given.
The caller declares RESERVE as the reserve trait of RULE."
  (with-rule-functions ((rule (rule-function rule-fn))
                        (reserve (lambda (params rect style)
                                   (declare (ignore params style))
                                   (funcall reserve-fn rect))))
    (evaluated-plan (list* rule nil windows) :area area)))

(test evaluation-tabbed-worked-case
  ;; The shared 20px tab bar leaves the full remainder to both panes, so
  ;; activating b changes visibility without changing either proposal.
  (let* ((style (test-style :inner-gap 10 :rings '((1 0 0) (2 0 0))
                            :bar-height 20))
         (plan (evaluated-plan '(tabbed () a b) :history '(a) :area *wide-area*
                                                :style style)))
    (is-plan (list :windows '((a 8 28 984 564) (b 8 28 984 564 :hidden))
                   :containers '((tabbed 0 0 1000 600 :active a
                                  :reserve (8 8 984 20)))
                   :style style)
             plan)
    (is (equal '(5 25 990 570) (border-box-form plan 'a style)))
    (is (equal '(5 25 990 570) (border-box-form plan 'b style)))))

(test evaluation-reserves-exactly-the-bar-height-from-an-exact-rect-at-100-and-a-half
  ;; y = 201/2 rounds to 100 and its far edge 301/2 to 150 (CL rounds halves to
  ;; even): the rounded rect is y 100-150. Cut from the exact rect, a bar of 1
  ;; would span rows 100.5-101.5, which round to 100-102: 2 rows. Cut from the
  ;; rounded rect it is rows 100-101.
  (let ((area (rect 0 201/2 100 50)))
    (flet ((plan-with-bar (bar)
             (evaluated-plan '(tabbed () a b) :area area
                             :style (test-style :bar-height bar))))
      (is-plan (list :windows '((a 0 101 100 49) (b 0 101 100 49 :hidden))
                     :containers '((tabbed 0 100 100 50 :active a
                                    :reserve (0 100 100 1))))
               (plan-with-bar 1))
      (is-plan (list :windows '((a 0 107 100 43) (b 0 107 100 43 :hidden))
                     :containers '((tabbed 0 100 100 50 :active a
                                    :reserve (0 100 100 7))))
               (plan-with-bar 7)))))

(test evaluation-reserves-exactly-the-bar-height-from-an-exact-rect-at-101-and-a-half
  ;; y = 203/2 rounds to 102 and its far edge 303/2 to 152. Cut from the exact
  ;; rect, a bar of 1 would span rows 101.5-102.5, which round to 102-102: no
  ;; rows at all. Cut from the rounded rect it is rows 102-103.
  (let ((area (rect 0 203/2 100 50)))
    (flet ((plan-with-bar (bar)
             (evaluated-plan '(tabbed () a b) :area area
                             :style (test-style :bar-height bar))))
      (is-plan (list :windows '((a 0 103 100 49) (b 0 103 100 49 :hidden))
                     :containers '((tabbed 0 102 100 50 :active a
                                    :reserve (0 102 100 1))))
               (plan-with-bar 1))
      (is-plan (list :windows '((a 0 109 100 43) (b 0 109 100 43 :hidden))
                     :containers '((tabbed 0 102 100 50 :active a
                                    :reserve (0 102 100 7))))
               (plan-with-bar 7)))))

(test evaluation-tab-reserve-takes-the-bar-height-param-over-the-style-also-under-the-zero-style
  ;; the zero style: a param of 15 reserves 15; with no param, a reserve of no
  ;; height
  (is-plan (list :windows '((a 0 15 1000 585) (b 0 15 1000 585 :hidden))
                 :containers '((tabbed 0 0 1000 600 :active a
                                :reserve (0 0 1000 15))))
           (evaluated-plan '(tabbed (:bar-height 15) a b) :area *wide-area*
                           :style (test-style)))
  (is-plan (list :windows '((a 0 0 1000 600) (b 0 0 1000 600 :hidden))
                 :containers '((tabbed 0 0 1000 600 :active a)))
           (evaluated-plan '(tabbed () a b) :area *wide-area*
                           :style (test-style)))
  ;; the param wins over the style, in both directions
  (is-plan (list :containers '((tabbed 0 0 1000 600 :active a
                                :reserve (0 0 1000 15))))
           (evaluated-plan '(tabbed (:bar-height 15) a b) :area *wide-area*
                           :style (test-style :bar-height 40)))
  (is-plan (list :containers '((tabbed 0 0 1000 600 :active a)))
           (evaluated-plan '(tabbed (:bar-height 0) a b) :area *wide-area*
                           :style (test-style :bar-height 40)))
  (is-plan (list :containers '((tabbed 0 0 1000 600 :active a
                                :reserve (0 0 1000 40))))
           (evaluated-plan '(tabbed () a b) :area *wide-area*
                           :style (test-style :bar-height 40))))

(test evaluation-hides-the-children-of-a-tabbed-rect-lower-than-the-bar
  ;; all reserve: the content is 0 high at the rect's bottom edge, so neither
  ;; tab has area and nothing is proposed
  (let ((plan (evaluated-plan '(tabbed () a b) :area (rect 0 0 100 5)
                              :style (test-style :bar-height 20))))
    (is-plan (list :windows '((a 0 5 100 0 :hidden) (b 0 5 100 0 :hidden))
                   :containers '((tabbed 0 0 100 5 :active a
                                  :reserve (0 0 100 5))))
             plan)
    (is (null (arrange-operations plan)))))

;;; Invalid reserve results

(defmacro is-reserve-rejected (reserve-fn &key (area '*tile*))
  "Check that a rule whose reserve function returns (funcall RESERVE-FN rect)
signals invalid-placements naming the rule, and calls the rule never."
  `(with-rules ((ruled :reserve reserve) (reserve))
     (let ((rule-calls 0))
       (is-rejected-naming
        ruled
        (evaluate-reserved-by ruled reserve ,reserve-fn :area ,area
                              :rule-fn
                              (lambda (children rect)
                                (incf rule-calls)
                                (whole-rect-placements children rect))))
       (is (zerop rule-calls)
           "the rule was called ~D times after a bad reserve" rule-calls))))

(test evaluation-rejects-a-reserve-result-of-a-single-value
  (is-reserve-rejected (lambda (rect)
                         (values (rect (rect-x rect) (rect-y rect) 120 10)))))

(test evaluation-rejects-a-reserve-result-that-is-not-rects
  (is-reserve-rejected (lambda (rect)
                         (declare (ignore rect))
                         (values :reserve :content)))
  ;; a good reserve, a bad content
  (is-reserve-rejected (lambda (rect)
                         (values (rect (rect-x rect) (rect-y rect) 120 10)
                                 42))))

(test evaluation-rejects-a-reserve-result-with-a-non-integer-rect
  (is-reserve-rejected (lambda (rect)
                         (declare (ignore rect))
                         (values (rect 10 20 120 1/2)
                                 (rect 10 41/2 120 119/2))))
  (is-reserve-rejected (lambda (rect)
                         (declare (ignore rect))
                         (values (rect 10 20 120 10) (rect 10 30 241/2 50)))))

(test evaluation-rejects-a-reserve-result-sticking-out-of-the-rounded-rect
  ;; *tile* is (10 20 120 60): x 10-130, y 20-80
  (dolist (result '(((10 20 121 10) (10 30 120 50))   ; reserve too wide
                    ((9 20 120 10) (10 30 120 50))    ; reserve starts left of it
                    ((10 19 120 10) (10 30 120 50))   ; reserve starts above it
                    ((10 20 120 10) (10 30 120 51))   ; content ends below it
                    ((10 20 120 10) (10 30 121 50))   ; content ends right of it
                    ((10 20 120 10) (10 19 120 50))   ; content starts above it
                    ((10 20 120 10) (9 30 120 50))    ; content starts left of it
                    ((10 20 120 61) (10 30 120 50)))) ; reserve ends below it
    (is-reserve-rejected (lambda (rect)
                           (declare (ignore rect))
                           (values (apply #'rect (first result))
                                   (apply #'rect (second result)))))))

(test evaluation-rejects-an-unsendable-reserve-result
  ;; 2^31 does not fit a signed 32-bit integer; the rect is within the area's
  (let ((area (rect 0 0 (expt 2 31) 10)))
    (is-reserve-rejected (lambda (rect)
                           (values (rect (rect-x rect) (rect-y rect)
                                         (rect-width rect) 4)
                                   (rect (rect-x rect) 4 (rect-width rect) 6)))
                         :area area)))

(test evaluation-accepts-a-reserve-result-that-fills-the-rounded-rect
  ;; the edge case of the within check: all reserve, or all content. A reserve
  ;; of no height publishes no bar, so the container form gives none
  (with-rules ((ruled :reserve reserve) (reserve))
    (is-plan (list :containers (list (list ruled 10 20 120 60 :active 'a
                                           :reserve '(10 20 120 60))))
             (evaluate-reserved-by ruled reserve
                                   (lambda (rect)
                                     (values rect (rect 10 80 120 0)))))
    (is-plan (list :containers (list (list ruled 10 20 120 60 :active 'a)))
             (evaluate-reserved-by ruled reserve
                                   (lambda (rect)
                                     (values (rect 10 20 120 0) rect))))))

;;; What the reserve and the rule are given

(test the-reserve-function-gets-the-params-the-rounded-rect-and-the-style-and-the-rule-the-content
  ;; (1/2 1/2 99 51) rounds, edge by edge and halves to even, to x 0-100, y 0-52
  (with-rules ((ruled :reserve reserve) (reserve))
    (let ((reserve-args :never-called)
          (rule-rect :never-called)
          (style (test-style :inner-gap 2)))
      (with-rule-functions
          ((reserve (lambda (params rect style)
                      (setf reserve-args (list params (rect-form rect) style))
                      (values (rect 0 0 100 4) (rect 0 4 100 48))))
           (ruled (lambda (children params rect active)
                    (declare (ignore params active))
                    (setf rule-rect (rect-form rect))
                    (whole-rect-placements children rect))))
        (let ((plan (evaluate (tree-of (list ruled '(:k 1) 'a 'b))
                              (rect 1/2 1/2 99 51) '() style)))
          (is (equal '((:k 1) (0 0 100 52)) (subseq reserve-args 0 2)))
          (is (eq style (third reserve-args))
              "the reserve function got another style")
          (is (equal '(0 3 100 49) rule-rect)
              "the content, raised by its gap share, which a bar leaves no room for")
          (is (equal '((0 0 100 4)) (reserve-form plan)))
          (is (equal '((0 0 100 52))
                     (mapcar (lambda (entry)
                               (rect-form (container-entry-rect entry)))
                             (plan-containers plan)))))))))

(test an-empty-tabbed-root-calls-neither-its-reserve-nor-its-rule
  (with-rules ((ruled :reserve reserve) (reserve))
    (let ((calls 0))
      (with-rule-functions ((reserve (lambda (params rect style)
                                       (declare (ignore params style))
                                       (incf calls)
                                       (values rect rect)))
                            (ruled (lambda (children params rect active)
                                     (declare (ignore params active))
                                     (incf calls)
                                     (whole-rect-placements children rect))))
        (is (null (plan-containers (evaluated-plan (list ruled nil)))))
        ;; the empty child has no entry; only the root share-h has one
        (is (equal '(share-h)
                   (mapcar (lambda (entry)
                             (container-rule (container-entry-container entry)))
                           (plan-containers
                            (evaluated-plan
                             (list 'share-h nil 'a (list ruled nil))))))))
      (is (zerop calls) "reserve or rule called ~D times" calls))
    (is (null (plan-containers (evaluated-plan '(tabbed ())))))))

(test a-container-without-a-reserve-gets-its-exact-unrounded-rect
  (with-rules ((ruled))
    (let ((seen :never-called))
      (with-rule-functions ((ruled (lambda (children params rect active)
                                     (declare (ignore params active))
                                     (setf seen (rect-form rect))
                                     (whole-rect-placements children rect))))
        (evaluated-plan (list ruled nil 'a 'b) :area (rect 1/2 1/2 99 51))
        (is (equal '(1/2 1/2 99 51) seen))))))

(test reserves-are-recorded-rounded-and-nil-for-containers-without-one
  ;; thirds of 1000 round to 333 and 667: the tabbed panes are x 0-333 and
  ;; x 667-1000, the share-v between them x 333-667 with no reserve. A tabbed
  ;; pane's bar is 20 high; its tabs fill the rest.
  (let ((plan (evaluated-plan
               '(share-h () (tabbed () a b) (share-v () c d) (tabbed () e f))
               :area *wide-area* :style (test-style :bar-height 20))))
    (is-plan (list :windows '((a 0 20 333 580) (b 0 20 333 580 :hidden)
                              (c 333 0 334 300) (d 333 300 334 300)
                              (e 667 20 333 580) (f 667 20 333 580 :hidden))
                   :containers '((share-h 0 0 1000 600 :active (tabbed () a b))
                                 (tabbed 0 0 333 600 :active a
                                  :reserve (0 0 333 20))
                                 (share-v 333 0 334 600 :active c)
                                 (tabbed 667 0 333 600 :active e
                                  :reserve (667 0 333 20))))
             plan)
    (is (equal '(nil (0 0 333 20) nil (667 0 333 20)) (reserve-form plan)))))

;;; The bars evaluation publishes. See design § Rules and published bars.
;;;
;;; TITLED-PLACEMENTS, FOLDED-PLACEMENTS and BAR-RESERVING come from
;;; t/fixtures/rules.lisp: rules and a reserve written as data in the test.
;;; BAR-FORMS comes from t/fixtures/plans.lisp.

(test a-rule-that-asks-for-nothing-publishes-no-bars
  (is (null (plan-bars (evaluated-plan '(share-h () a b))))))

(test a-title-request-carves-its-height-off-the-top-of-the-tile
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 10)))
      (let ((plan (evaluated-plan (list titled nil 'a 'b) :style (test-style))))
        ;; the bar takes rows 20-30 of the tile (10 20 120 60); each leaf keeps
        ;; the rest, through the leaf step
        (is-plan '((a 10 30 120 50) (b 10 30 120 50)) plan)
        (is (equal '((:title a (10 20 120 60) (10 20 120 10) t)
                     (:title b (10 20 120 60) (10 20 120 10) nil))
                   (bar-forms plan)))))))

(test a-title-carves-from-the-rounded-tile-and-rounds-the-shared-edge-once
  ;; y 201/2 rounds to 100 and its far edge 301/2 to 150: cut from the exact
  ;; rect a bar of 1 would span rows 100.5-101.5, which round to 100-102, and
  ;; the leaf would start where the bar did not end. Cut from the rounded rect
  ;; it is rows 100-101 and the leaf starts at 101.
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 1)))
      (let ((plan (evaluated-plan (list titled nil 'a) :area (rect 0 201/2 100 50)
                                 :style (test-style))))
        (is-plan '((a 0 101 100 49)) plan)
        (is (equal '((:title a (0 100 100 50) (0 100 100 1) t))
                   (bar-forms plan)))))))

(test a-fractional-title-height-rounds-its-shared-edge
  ;; 15/2 rounds to 8 (halves to even): the bar is rows 20-27 of the tile
  ;; (10 20 120 60), and the leaf starts on the row after it, 28. The height is
  ;; rounded, not the edge, so the shared edge is an integer row in either case
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 15/2)))
      (is-plan '((a 10 28 120 52))
               (evaluated-plan (list titled nil 'a) :style (test-style))))))

(test a-title-request-on-a-container-child-carves-before-its-nested-rule
  ;; a request rides the placement of a container child too: the title takes the
  ;; top of the container's rounded tile before its rule runs, and the nested
  ;; share-h lays its leaves out in the remainder, rows 26-80
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 6 :containers t)))
      (let* ((plan (evaluated-plan (list titled nil (list 'share-h nil 'b 'c))
                                   :style (test-style)))
             (container (child-item (first (container-children (plan-tree plan))))))
        (is-plan '((b 10 26 60 54) (c 70 26 60 54)) plan)
        (is (equal (list (list :title container '(10 20 120 60)
                               '(10 20 120 6) t))
                   (bar-forms plan)))))))

(test tabbed-publishes-a-tab-bar-inside-the-containers-rect
  ;; PHASE-02 clips the painted box to a bar's bounds, so for a :tab the bounds
  ;; have to be the container's rounded rect and the reserve the strip removed
  ;; from it: one is not the other
  (let* ((plan (evaluated-plan '(tabbed () a b) :area *wide-area*
                               :style (test-style :bar-height 20)))
         (entry (first (plan-containers plan)))
         (tab (first (plan-bars plan))))
    (is (= 1 (length (plan-bars plan))) "~S" (bar-forms plan))
    (is (eq :tab (bar-kind tab)))
    (is (eq (plan-tree plan) (bar-subject tab)))
    (is (equal (rect-form (container-entry-rect entry))
               (rect-form (bar-bounds tab))))
    (is (equal '(0 0 1000 20) (rect-form (bar-reserve tab))))
    (is-false (equal (rect-form (bar-bounds tab)) (rect-form (bar-reserve tab)))
             "bounds and reserve are distinct rects for a tab bar")
    (is-false (bar-active-p tab) "the root is no one's active child")))

(test a-title-and-a-shared-tab-bar-coexist-for-the-same-subject
  ;; a container carries the title its placement requests and, from its own
  ;; rule, a shared tab bar: the title is carved first, so the tab bar's bounds
  ;; are the remainder and its reserve the strip cut from that, and the entry's
  ;; rect is the remainder too. A nested tab bar therefore cannot encroach on
  ;; its parent's title
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 6 :containers t)))
      (let* ((plan (evaluated-plan (list titled nil (list 'tabbed nil 'b 'c))
                                   :style (test-style :bar-height 20)))
             (subject (child-item (first (container-children (plan-tree plan)))))
             (entry (container-entry-of plan subject)))
        (is (equal (list (list :title subject '(10 20 120 60) '(10 20 120 6) t)
                         (list :tab subject '(10 26 120 54) '(10 26 120 20) t))
                   (bar-forms plan)))
        (is (equal '(10 26 120 54) (rect-form (container-entry-rect entry)))
            "the entry's rect is the carved remainder, not the outer tile")))))

(test a-folded-request-on-an-unshown-placement-publishes-no-bar
  ;; a placement's visible-p says whether its slot is shown at all; a strip
  ;; hides the child's own content, not the slot. Pinned so a rule cannot lose
  ;; every strip by writing (placement rect nil (folded-request))
  (with-rules ((folder))
    (with-rule-functions
        ((folder (lambda (children params rect active)
                   (declare (ignore params active))
                   (mapcar (lambda (child)
                             (declare (ignore child))
                             (placement rect nil (folded-request)))
                           children))))
      (let ((plan (evaluated-plan (list folder nil 'a 'b) :style (test-style))))
        (is (null (plan-bars plan)) "~S" (bar-forms plan))
        (is-plan '((a 10 80 120 0 :hidden) (b 10 80 120 0 :hidden)) plan)))))

(test a-shared-bar-is-active-when-its-container-is-its-parents-active-child
  (let* ((plan (evaluated-plan '(share-h () (tabbed () a b) c) :history '(b)
                               :area *wide-area*
                               :style (test-style :bar-height 20)))
         (tabbed (child-item (first (container-children (plan-tree plan)))))
         (bars (plan-bars plan)))
    (is (= 1 (length bars)) "~S" (bar-forms plan))
    (is (eq tabbed (bar-subject (first bars))))
    (is-true (bar-active-p (first bars)))))

(test a-tab-bar-of-no-painted-extent-is-not-published
  ;; the zero style's bar height is 0: the rule reserved nothing, the content is
  ;; the whole tile, and there is nothing for a bar to paint
  (let ((plan (evaluated-plan '(tabbed () a b) :style (test-style))))
    (is (equal '(10 20 120 60)
               (rect-form (container-entry-content
                           (first (plan-containers plan))))))
    (is (null (plan-bars plan)))))

(test a-shared-bar-comes-before-the-child-bars-in-child-order
  (with-rules ((ruled :reserve reserve) (reserve))
    (with-rule-functions ((ruled (titled-placements 6))
                          (reserve (bar-reserving 10)))
      (let ((plan (evaluated-plan (list ruled nil 'a 'b) :style (test-style))))
        ;; the shared bar is rows 20-30 of the tile (10 20 120 60); each leaf's
        ;; title is 6 high in the content the reserve left, rows 30-36, but a
        ;; bar's bounds are its subject's whole tile and its reserve the piece
        (is (equal (list (list :tab (plan-tree plan) '(10 20 120 60)
                               '(10 20 120 10) nil)
                         '(:title a (10 30 120 50) (10 30 120 6) t)
                         '(:title b (10 30 120 50) (10 30 120 6) nil))
                   (bar-forms plan)))))))

(test a-nested-containers-bars-come-after-its-parents-child-bars
  ;; the container child comes first, but its bars come last: the root titles
  ;; its leaf a, and a's title is published before evaluation descends into the
  ;; tabbed child, whose own shared bar follows. Depth-first would put the
  ;; shared bar before a's title, so the child order is what the bars witness.
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 6)))
      (let* ((plan (evaluated-plan (list titled nil (list 'tabbed nil 'b 'c) 'a)
                                   :area *wide-area*
                                   :style (test-style :bar-height 20)))
             (tabbed (child-item (first (container-children (plan-tree plan))))))
        (is (equal (list '(:title a (0 0 1000 600) (0 0 1000 6) nil)
                         (list :tab tabbed '(0 0 1000 600) '(0 0 1000 20) t))
                   (bar-forms plan)))))))

(test a-container-childs-bars-come-after-its-parents-own-child-bars
  ;; the container child precedes the leaf: the root publishes its own child
  ;; bars (a's title) before descending into the container child, whose titles
  ;; then follow in child order (EX-5). Depth-first would put b and c between the
  ;; shared bar and a's title.
  (with-rules ((ruled :reserve reserve) (reserve) (titled))
    (with-rule-functions ((ruled (titled-placements 6))
                          (reserve (bar-reserving 10))
                          (titled (titled-placements 6)))
      (let* ((plan (evaluated-plan (list ruled nil (list titled nil 'b 'c) 'a)
                                   :area *wide-area*
                                   :style (test-style :bar-height 20)))
             (root (plan-tree plan)))
        (is (equal (list (list :tab root) '(:title a)
                         '(:title b) '(:title c))
                   (mapcar (lambda (bar) (list (bar-kind bar) (bar-subject bar)))
                           (plan-bars plan))))))))

(test a-folded-request-publishes-the-tile-as-a-strip-and-hides-the-child
  (with-rules ((folder))
    (with-rule-functions ((folder (folded-placements)))
      (let* ((plan (evaluated-plan (list folder nil 'a 'b) :history '(b)
                                   :style (test-style)))
             (tree (plan-tree plan)))
        ;; the whole tile is the reserve; each child keeps its entry, hidden,
        ;; with no content left below the strip. Evaluation now says the leaf is
        ;; invisible rather than leaving the leaf step to hide a zero-area rect,
        ;; though this assertion cannot tell those apart: the container case is
        ;; the distinguishing one
        (is-plan '((a 10 80 120 0 :hidden) (b 10 80 120 0 :hidden)) plan)
        (is (equal '((:strip a (10 20 120 60) (10 20 120 60) nil)
                     (:strip b (10 20 120 60) (10 20 120 60) t))
                   (bar-forms plan)))
        ;; and the history still picks the fold's active child
        (is (eq (second (container-children tree))
                (container-entry-active (first (plan-containers plan)))))))))

(test a-folded-request-on-a-container-child-publishes-a-strip-and-hides-it
  ;; the strip's subject is the container child: the whole tile is its reserve,
  ;; and the nested rule runs on the zero-height content with its entries kept
  (with-rules ((folder))
    (with-rule-functions ((folder (folded-placements :containers t)))
      (let* ((plan (evaluated-plan (list folder nil (list 'share-h nil 'b 'c))
                                   :history '(b) :style (test-style)))
             (container (child-item (first (container-children (plan-tree plan))))))
        (is-plan (list :windows '((b 10 80 60 0 :hidden) (c 70 80 60 0 :hidden))
                       :containers (list (list folder 10 20 120 60
                                               :active '(share-h nil b c))
                                         (list 'share-h 10 80 120 0 :hidden
                                               :active 'b)))
                 plan)
        (is (equal (list (list :strip container '(10 20 120 60)
                               '(10 20 120 60) t))
                   (bar-forms plan)))))))

(test a-folded-request-on-a-tabbed-child-keeps-the-subtree-and-its-strip
  ;; PHASE-03's path: accordion folds a tabbed child. The strip is the tabbed
  ;; child's, and its own reserve then runs on the zero-height content the strip
  ;; leaves it, which only a reserve clamped to its rect survives: nothing
  ;; signals invalid-placements, and the hidden subtree keeps its entries.
  (with-rules ((folder))
    (with-rule-functions ((folder (folded-placements :containers t)))
      (let* ((plan nil)
             (condition
               (handler-case
                   (progn (setf plan
                                (evaluated-plan
                                 (list folder nil (list 'tabbed nil 'b 'c) 'a)
                                 :history '(b)
                                 :style (test-style :bar-height 20)))
                          nil)
                 (invalid-placements (condition) condition))))
        (is (null condition) "folding a tabbed child signalled ~A" condition)
        (when plan
          (let ((tabbed (child-item (first (container-children (plan-tree plan))))))
            ;; the entry keeps the reserve the tabbed rule clamped to no rows
            (is-plan (list :windows '((b 10 80 120 0 :hidden)
                                      (c 10 80 120 0 :hidden)
                                      (a 10 80 120 0 :hidden))
                           :containers (list (list folder 10 20 120 60
                                                   :active '(tabbed nil b c))
                                             (list 'tabbed 10 80 120 0 :hidden
                                                   :active 'b)))
                     plan)
            (is (equal (list (list :strip tabbed '(10 20 120 60)
                                   '(10 20 120 60) t)
                             '(:strip a (10 20 120 60) (10 20 120 60) nil))
                       (bar-forms plan)))))))))

(test a-title-of-no-painted-extent-makes-no-bar-record
  ;; a title of no height cuts nothing: the leaf keeps the whole tile and the
  ;; plan publishes no bar for it
  (with-rules ((titled))
    (with-rule-functions ((titled (titled-placements 0)))
      (let ((plan (evaluated-plan (list titled nil 'a 'b) :style (test-style))))
        (is (null (plan-bars plan)))
        (is-plan '((a 10 20 120 60) (b 10 20 120 60)) plan)))))

(test an-invisible-container-publishes-no-bars-inside-it
  ;; the overlay shows only its active child. The first child, a ruled
  ;; container with a reserve and two titled leaves, is invisible: neither its
  ;; shared bar nor its children's titles are published. The second child is
  ;; visible and folds both its leaves, whose strips it still publishes.
  (with-rules ((ruled :reserve reserve) (reserve) (folder))
    (with-rule-functions ((ruled (titled-placements 6))
                          (reserve (bar-reserving 10))
                          (folder (folded-placements)))
      (let ((plan (evaluated-plan (list 'overlay nil
                                        (list ruled nil 'a 'b)
                                        (list folder nil 'c 'd))
                                  :history '(c) :style (test-style))))
        (is-false (find-if (lambda (bar) (member (bar-subject bar) '(a b)))
                           (plan-bars plan))
                  "a bar was published inside the invisible container")
        (is (equal '((:strip c (10 20 120 60) (10 20 120 60) t)
                     (:strip d (10 20 120 60) (10 20 120 60) nil))
                   (bar-forms plan)))))))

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
             (arrange-operations (plan-from-literal *mixed-plan*)))))

(test arrange-never-proposes-a-zero-area-window
  (is (null (arrange-operations (plan-from-literal '((a 3 3 0 50 :hidden))))))
  (is (null (arrange-operations (plan-from-literal '((a 3 3 50 0 :hidden)))))))

(test arrange-and-render-make-nothing-of-an-empty-plan
  (is (null (arrange-operations (make-plan))))
  (is (null (render-operations (make-plan) nil (sizes-of))))
  (is (null (one-cell-raise (make-plan) nil 'a))))

(test render-shows-positions-and-clips-a-visible-window
  ;; a client that fits its tile is clipped to it as well: the clip is a
  ;; function of the placement, not of the client's compliance
  (is-operations '((:show a) (:position a 0 0) (:clip a 0 0 100 50))
                 (render-operations (plan-from-literal '((a 0 0 100 50))) nil
                                    (sizes-of '(a 100 50)))))

(test render-clips-a-client-that-outgrows-its-tile-to-the-tile
  ;; 200 by 20 reported in a 100 by 60 tile from (0 0): ALIGN centres only a
  ;; client smaller than its rect, so this one is drawn from the rect's left
  ;; edge, 20 down (a 20-high client is centred in 60). The clip is the rect in
  ;; the window's own frame: flush left, 20 above, and the rect's own size --
  ;; larger than the client vertically, which makes it a no-op on that axis.
  (is-operations '((:show a) (:position a 0 20) (:clip a 0 -20 100 60))
                 (render-operations (plan-from-literal '((a 0 0 100 60))) nil
                                    (sizes-of '(a 200 20)))))

(test render-clips-a-client-smaller-than-its-tile-to-the-whole-tile
  ;; 100 by 40 in a 100 by 60 tile from (0 0): centred at (0 10), so the tile
  ;; reaches 10 above the window. A box larger than the client is a no-op clip.
  (is-operations '((:show a) (:position a 0 10) (:clip a 0 -10 100 60))
                 (render-operations (plan-from-literal '((a 0 0 100 60))) nil
                                    (sizes-of '(a 100 40)))))

(test render-hides-a-hidden-window-whatever-size-its-client-reported
  ;; a hidden window draws nowhere, so it needs no clip, and the size its client
  ;; reported earlier is no reason to shape one
  (dolist (sizes (list (sizes-of '(b 300 300)) (sizes-of)))
    (is-operations '((:hide b))
                   (render-operations (plan-from-literal '((b 100 0 100 50 :hidden)))
                                      nil sizes))))

(test render-hides-a-zero-area-window
  (is-operations '((:hide c))
                 (render-operations (plan-from-literal '((c 7 7 0 50 :hidden))) nil
                                    (sizes-of))))

(test render-follows-plan-order
  (let ((plan (plan-from-literal *mixed-plan*)))
    (is (equal '((:show a) (:position a 0 0) (:clip a 0 0 100 50)
                 (:hide b) (:hide c))
               (render-operations plan nil (sizes-of '(a 100 50)))))
    (is (equal '((:top a)) (one-cell-raise plan nil 'a)))))

(defun position-of (rect-form size)
  "The (x y) of the :position that a lone visible window in RECT-FORM
(x y width height), reporting SIZE (width height), is given."
  (let ((operation
          (find :position
                (render-operations (plan-from-literal (list (cons 'a rect-form))) nil
                                   (sizes-of (cons 'a size)))
                :key #'first)))
    (rest (rest operation))))

(test render-positions-a-window-where-align-puts-it
  ;; t/geometry.lisp states where ALIGN puts a window; here, only that render
  ;; uses it. Wider than the rect and shorter: at the origin in x, centred in y.
  (is (equal (multiple-value-list (align (rect 10 20 100 60) 150 20))
             (position-of '(10 20 100 60) '(150 20))))
  (is (equal '(10 40) (position-of '(10 20 100 60) '(150 20)))))

(test the-focused-visible-window-is-raised-and-render-raises-nothing
  (let ((plan (plan-from-literal '((a 0 0 100 50) (b 100 0 100 50)))))
    (is-operations '((:show a) (:position a 0 0) (:clip a 0 0 100 50)
                     (:show b) (:position b 100 0) (:clip b 0 0 100 50))
                   (render-operations plan nil (sizes-of '(a 100 50) '(b 100 50))))
    (is (equal '((:top b)) (one-cell-raise plan nil 'b)))))

(test nothing-is-raised-that-is-not-visible-and-planned
  (let ((plan (plan-from-literal *mixed-plan*))
        (sizes (sizes-of '(a 100 50))))
    (is-operations '((:show a) (:position a 0 0) (:clip a 0 0 100 50)
                     (:hide b) (:hide c))
                   (render-operations plan nil sizes))
    ;; focused but hidden, positive area
    (is (null (one-cell-raise plan nil 'b)))
    ;; focused but hidden, zero area
    (is (null (one-cell-raise plan nil 'c)))
    ;; nothing focused
    (is (null (one-cell-raise plan nil nil)))
    ;; focused, but not in the plan
    (is (null (one-cell-raise plan nil 'z)))))

(test operations-refuse-a-non-integer-plan-rect
  ;; a plan is integer by construction (the leaf step rounds); one that is
  ;; not is refused where it turns into requests, visible or hidden
  (dolist (form '(((a 1/2 0 100 50))
                  ((a 0 0 201/2 50))
                  ((a 0 0 100 50) (b 0 0 100 101/2 :hidden))))
    (let ((plan (plan-from-literal form)))
      (signals type-error (arrange-operations plan))
      (signals type-error (render-operations plan nil (sizes-of))))))


;;; Render's live windows

(test render-hides-a-live-window-outside-the-plan-and-never-one-inside
  (let ((plan (plan-from-literal '((a 0 0 100 50))))
        (sizes (sizes-of '(a 100 50))))
    (is-operations '((:show a) (:position a 0 0) (:clip a 0 0 100 50) (:hide x))
                   (render-operations plan '(a x) sizes))
    (is (equal '((:show a) (:position a 0 0) (:clip a 0 0 100 50))
               (render-operations plan '(a) sizes)))))

(test render-hides-nothing-outside-both-the-plan-and-the-live-list
  (let ((plan (plan-from-literal '((a 0 0 100 50)))))
    (is (equal '((:show a) (:position a 0 0) (:clip a 0 0 100 50) (:hide x))
               (render-operations plan '(x) (sizes-of '(a 100 50)))))))

(test render-gives-a-plan-entry-its-operations-whether-or-not-it-is-live
  (let ((plan (plan-from-literal *mixed-plan*))
        (sizes (sizes-of '(a 100 50))))
    (is (equal (render-operations plan nil sizes)
               (render-operations plan '(a b c) sizes)))))

;;;; The pointer target: a plan records its inputs, says whether it is current,
;;;; and answers which window a point hits. See design § The pointer target.

(def-suite* pointer-target :in :unit)

;;; A plan records its inputs

(test evaluate-records-its-area-history-and-style
  (let* ((style (test-style))
         (plan (evaluated-plan '(share-h () a b) :history '(b a) :area *tile*
                                                 :style style)))
    (is (equalp *tile* (plan-area plan)))
    (is (equal '(b a) (plan-history plan)))
    (is (eq style (plan-style plan)))))

(test the-empty-plan-has-no-area-and-no-history
  (let ((plan (make-plan)))
    (is (null (plan-area plan)))
    (is (null (plan-history plan)))))

(test a-container-entrys-content-is-its-exact-tile-without-a-reserve
  (let ((plan (evaluated-plan '(share-h () a b) :style (test-style))))
    (is (equal '((10 20 120 60))
               (mapcar (lambda (entry) (rect-form (container-entry-content entry)))
                       (plan-containers plan))))))

(test a-container-entrys-content-is-what-its-reserve-leaves
  ;; a bar y 20-30 across the top; the rule's content is the rest
  (with-rules ((ruled :reserve reserve) (reserve))
    (let ((plan (evaluate-reserved-by ruled reserve
                                      (lambda (rect)
                                        (declare (ignore rect))
                                        (values (rect 10 20 120 10)
                                                (rect 10 30 120 50))))))
      (is (equal '((10 30 120 50))
                 (mapcar (lambda (entry) (rect-form (container-entry-content entry)))
                         (plan-containers plan)))))))

;;; evaluate does not move a pixel (SL-016 PHASE-01)

(defun regression-styles ()
  "The fixture styles of the regression table, by name; :negative has negative
padding."
  (list :zero (make-style)
        :ringed (ringed-style :inner-gap 6)
        :barred (barred-style)
        :padded (padded-style)
        :chrome (chrome-test-style)
        :negative (test-style :padding '(-5 3 -2 0) :inner-gap 4
                              :rings '((2 0 0)))))

(defun regression-plan (tree-name style-name area-name history-name)
  "The plan of the named tree (or :empty, an empty container) under the named
style (REGRESSION-STYLES), in *TILE* (:tile) or *WIDE-AREA* (:wide), with no
history (nil) or the tree's last window the most recent (:last). Under
WITH-MASTER-LEFT."
  (with-master-left
    (let* ((tree (stamped (if (eq tree-name :empty)
                              '(share-h ())
                              (named-form tree-name))))
           (last-window (car (last (tree-windows tree)))))
      (evaluate tree
                (ecase area-name (:tile *tile*) (:wide *wide-area*))
                (and (eq history-name :last) last-window (list last-window))
                (getf (regression-styles) style-name)))))

(defparameter *regression-plans*
  '(
   (:flat-row :zero :tile nil
    ((a 10 20 40 60) (b 50 20 40 60) (c 90 20 40 60))
    ((share-h 10 20 120 60 :active a)))
   (:flat-row :padded :wide :last
    ((a 16 10 315 576) (b 345 10 314 576) (c 673 10 315 576))
    ((share-h 9 3 986 590 :active c)))
   (:column-in-row :ringed :tile nil
    ((a 16 26 12 48) (b 40 26 60 28) (c 40 66 60 8) (d 112 26 12 48))
    ((share-h 10 20 120 60 :active a) (share-v 34 20 72 60 :active b)))
   (:column-in-row :chrome :wide :last
    ((a 6 6 188 588) (b 206 6 588 388) (c 206 406 588 188) (d 806 6 188 588))
    ((share-h 0 0 1000 600 :active d) (share-v 200 0 600 600 :active b)))
   (:row-in-row :barred :tile nil
    ((a 18 28 24 44) (b 58 28 4 44) (c 78 28 4 44) (d 98 28 24 44))
    ((share-h 10 20 120 60 :active a) (share-h 50 20 40 60 :active b)))
   (:row-in-row :negative :wide :last
    ((a 4 -1 324 599) (b 336 -1 158 599) (c 502 -1 159 599) (d 669 -1 324 599))
    ((share-h 0 -5 997 607 :active d) (share-h 332 -5 333 607 :active b)))
   (:tabs-in-row :padded :tile nil
    ((a 26 30 21 36) (b 61 30 22 36) (c 61 30 22 36 :hidden) (d 97 30 21 36))
    ((share-h 19 23 106 50 :active a) (overlay 54 23 36 50 :active b)))
   (:tabs-in-row :zero :wide :last
    ((a 0 0 333 600) (b 333 0 334 600) (c 333 0 334 600 :hidden) (d 667 0 333 600))
    ((share-h 0 0 1000 600 :active d) (overlay 333 0 334 600 :active b)))
   (:three-deep :chrome :tile nil
    ((a 16 26 48 48) (b 76 26 48 18) (c 76 56 18 18) (d 106 56 18 18))
    ((share-h 10 20 120 60 :active a) (share-v 70 20 60 60 :active b) (share-h 70 50 60 30 :active c)))
   (:three-deep :ringed :wide :last
    ((a 6 6 488 588) (b 506 6 488 288) (c 506 306 238 288) (d 756 306 238 288))
    ((share-h 0 0 1000 600 :active (share-v nil b (share-h nil c d))) (share-v 500 0 500 600 :active (share-h nil c d)) (share-h 500 300 500 300 :active d)))
   (:master-stack :negative :tile nil
    ((m 14 19 50 59) (s1 72 19 51 14) (s2 72 41 51 15) (s3 72 64 51 14))
    ((master-stack 10 15 117 67 :active m)))
   (:master-stack :barred :wide :last
    ((m 8 8 484 584) (s1 508 8 484 184) (s2 508 208 484 184) (s3 508 408 484 184))
    ((master-stack 0 0 1000 600 :active s3)))
   (:centred :zero :tile nil
    ((l1 10 20 40 30) (l2 10 50 40 30) (m 50 20 40 60) (r1 90 20 40 20) (r2 90 40 40 20) (r3 90 60 40 20))
    ((share-h 10 20 120 60 :active (share-v nil l1 l2)) (share-v 10 20 40 60 :active l1) (share-v 90 20 40 60 :active r1)))
   (:centred :padded :wide :last
    ((l1 16 10 315 281) (l2 16 305 315 281) (m 345 10 314 576) (r1 673 10 315 183) (r2 673 207 315 182) (r3 673 403 315 183))
    ((share-h 9 3 986 590 :active (share-v nil r1 r2 r3)) (share-v 9 3 329 590 :active l1) (share-v 666 3 329 590 :active r3)))
   (:empty :ringed :tile nil
    nil
    nil)
   (:empty :chrome :wide :last
    nil
    nil))
  "Each row: (TREE STYLE AREA HISTORY WINDOWS CONTAINERS), the arguments of
REGRESSION-PLAN, then the window entries and container entries it gave before
SL-016 PHASE-01 factored item-entries out of evaluate, in the literal forms of
WINDOWS-LITERAL and CONTAINER-ENTRY-FORM.")

(test evaluate-gives-the-same-plan-on-every-named-tree
  (loop for (tree style area history windows containers) in *regression-plans*
        for plan = (regression-plan tree style area history)
        do (is (equal windows (windows-literal plan))
               "window entries of ~S" (list tree style area history))
           (is (equal containers (container-entry-forms plan))
               "container entries of ~S" (list tree style area history))))

;;; plan-current-p

(defun plan-with-inputs ()
  "(values PLAN INPUTS): a rule plan and the plan inputs it was evaluated from, whose
area and history are fresh copies equal to what the plan holds. Their camera is nil, as
a rule plan's is."
  (let ((tree (stamped '(share-h () a b)))
        (style (test-style)))
    (values (evaluate tree (rect 10 20 120 60) '(b a) style)
            (make-plan-inputs :tree tree :area (rect 10 20 120 60)
                              :history (list 'b 'a) :style style :camera nil))))

(test a-plan-is-current-for-the-inputs-it-was-evaluated-from
  ;; the area and history are fresh and equal, not the same objects
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    (is-true (plan-current-p plan inputs))))

(test a-plan-is-not-current-for-a-tree-equal-in-shape-but-not-the-same
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    (is-false (plan-current-p plan (plan-inputs-with
                                    inputs :tree (stamped '(share-h () a b)))))))

(test a-plan-is-not-current-for-another-area
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    (dolist (other (list (rect 11 20 120 60) (rect 10 21 120 60)
                         (rect 10 20 121 60) (rect 10 20 120 61)))
      (is-false (plan-current-p plan (plan-inputs-with inputs :area other))
                "current for ~S" other))))

(test a-plan-is-not-current-for-another-focus-history
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    ;; (b) is a shorter tail, (b c) another tail
    (dolist (other '((a b) () (b) (b c)))
      (is-false (plan-current-p plan (plan-inputs-with inputs :history other))
                "current for ~S" other))))

(test a-plan-is-not-current-for-a-style-equal-in-value-but-not-the-same
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    (is-false (plan-current-p plan (plan-inputs-with inputs :style (test-style))))))

;;; plan-current-p with a floating list

(defun plan-with-floating ()
  "(values PLAN INPUTS): like PLAN-WITH-INPUTS, with the plan given a floating list of F
and G; that of INPUTS is a fresh list of the same children."
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    (let ((floating (boxed-floating-list '((f (1/4 1/4 1/2 1/2)) (g (0 0 1 1))))))
      (values (orrery.model::plan-with plan :floating floating)
              (plan-inputs-with inputs :floating (copy-list floating))))))

(defun current-for-floating-p (change)
  "True when the plan of PLAN-WITH-FLOATING is current for its inputs with their floating
list replaced by what CHANGE, a function, makes of it."
  (multiple-value-bind (plan inputs) (plan-with-floating)
    (plan-current-p plan (plan-inputs-with
                          inputs :floating (funcall change (plan-inputs-floating inputs))))))

(defun with-first-float (floating &rest changes)
  "FLOATING with CHANGES, keywords of CHILD-WITH, made to its first entry."
  (cons (apply #'child-with (first floating) changes) (rest floating)))

(test a-plan-is-current-for-the-floating-list-it-was-given
  (is-true (current-for-floating-p #'identity))
  (is-true (current-for-floating-p
            (lambda (floating)
              (with-first-float floating :box (rect 1/4 1/4 1/2 1/2))))
           "a float put in a fresh box equal to its own made the plan stale"))

(test a-plan-is-not-current-for-another-box
  (is-false (current-for-floating-p
             (lambda (floating)
               (with-first-float floating :box (rect 1/4 1/4 1/2 3/5))))))

(test a-plan-is-not-current-for-a-new-child-of-the-same-window
  ;; a changed mark makes a new child: it is a different occurrence
  (is-false (current-for-floating-p
             (lambda (floating)
               (with-first-float floating :marks '(:maximized :on))))))

(test a-plan-is-not-current-for-an-equal-but-different-child
  ;; an occurrence is its child, not the child's contents
  (is-false (current-for-floating-p
             (lambda (floating)
               (cons (copy-structure (first floating)) (rest floating))))))

(test a-plan-is-not-current-for-its-floating-list-reordered
  (is-false (current-for-floating-p #'reverse)))

(test a-plan-is-not-current-when-a-floating-entry-is-added-or-removed
  (is-false (current-for-floating-p
             (lambda (floating)
               (append floating (boxed-floating-list '((h (0 0 1 1))))))))
  (is-false (current-for-floating-p #'rest))
  (is-false (current-for-floating-p (constantly '()))))

(test a-plan-with-no-floating-list-is-not-current-for-one
  (multiple-value-bind (plan inputs) (plan-with-inputs)
    (is-false (plan-current-p plan (plan-inputs-with
                                    inputs
                                    :floating (boxed-floating-list '((f (0 0 1 1)))))))))

(defun stacked-plan (stacking &key (history '(f a b)))
  "A plan of the tiles A and B and the floats F, G and H, whose floats are
stacked by STACKING while HISTORY picks the active children."
  (evaluated-plan '(share-h () a b) :floating (floats-in-box 'f 'g 'h)
                                    :history history :stacking stacking))

(test a-plan-is-current-for-the-stacking-its-floats-were-stacked-by
  (let ((plan (stacked-plan '(f g a h b))))
    (flet ((current-p (stacking)
             (plan-current-p plan (plan-inputs-with (recorded-inputs plan)
                                                    :stacking stacking))))
      (is-true (current-p (list 'f 'g 'a 'h 'b)))
      (dolist (other '(() (f a b) (g f a h b) (f g a h)))
        (is-false (current-p other) "current for ~S" other)))))

(test every-copy-of-a-plan-keeps-its-stacking
  (let* ((stacking '(f g a h b))
         (plan (stacked-plan stacking)))
    (loop for (name copy)
            in (list (list "a camera's" (show-camera plan (origin-camera)))
                     (list "a moved" (orrery.model::moved-plan plan (camera-at 5)))
                     (list "a frame's" (frame-plan plan 5))
                     (list "the tiles'" (layer-plan plan :tiled))
                     (list "the floats'" (layer-plan plan :floating))
                     (list "a covered" (orrery.model::plan-without plan '(g)))
                     (list "a zoomed" (show-in-output plan (lambda (window zoom)
                                                             (declare (ignore zoom))
                                                             (eq 'f window)))))
          do (is-false (eq plan copy) "fixture: ~A plan is no copy" name)
             (is (equal stacking (plan-stacking copy)) "~A plan" name))))

;;; Taking windows out of a plan

(test plan-without-drops-the-zoom-of-a-removed-window
  (let ((both (two-zoom-plan)))
    (is (equal '((f . :maximized))
               (plan-zooms (orrery.model::plan-without both '(a))))
        "the removed window's zoom goes, the other stays"))
  (let ((bare (make-plan :zooms '((g . :maximized)))))
    (is (null (plan-zooms (orrery.model::plan-without bare '(g))))
        "a plan with no entry and no bar of the window")))

(test plan-with-keeps-the-tree-and-the-floating-list
  (multiple-value-bind (plan inputs) (plan-with-floating)
    (let ((zoomed (orrery.model::plan-with plan :zooms '((a . :maximized)))))
      (is (eq (plan-inputs-tree inputs) (plan-tree zoomed)))
      (is (eq (plan-floating plan) (plan-floating zoomed)))
      (is (equal '(:zooms) (differing-slots plan zoomed))))
    (is (equal '(:floating) (differing-slots plan (orrery.model::plan-with plan :floating '()))))
    (is (equal '(:tree) (differing-slots plan (orrery.model::plan-with plan :tree nil))))))

;;; padded-area and the plan's tree

(test padded-area-is-the-area-inset-by-the-padding
  ;; the padding is (top right bottom left)
  (is (equal '(4 34 1912 1042)
             (rect-form (padded-area (rect 0 30 1920 1050)
                                     (test-style :padding '(4 4 4 4))))))
  (is (equal '(19 23 106 50)
             (rect-form (padded-area *tile* (padded-style))))))

(test padded-area-grows-the-area-by-negative-padding
  (is (equal '(10 15 117 67)
             (rect-form (padded-area *tile*
                                     (test-style :padding '(-5 3 -2 0)))))))

(test padded-area-is-exact
  (is (equal '(1/3 0 7/3 10)
             (rect-form (padded-area (rect 1/3 0 10/3 10)
                                     (test-style :padding '(0 1 0 0)))))))

(test evaluate-lays-the-root-out-in-the-padded-area
  (let* ((style (test-style :padding '(3 5 7 9) :inner-gap 4))
         (plan (evaluated-plan '(share-h () a b) :area *wide-area* :style style)))
    (is (equal (rect-form (padded-area *wide-area* style))
               (rect-form (container-entry-content
                           (first (plan-containers plan))))))))

(test plan-tree-of-a-plan-of-an-empty-tree-is-that-tree
  ;; an empty tree has no container entry to read it from
  (let* ((tree (stamped '(share-h ())))
         (plan (evaluate tree *tile* '() (make-style))))
    (is (null (plan-containers plan)) "fixture: no container entry")
    (is (eq tree (plan-tree plan)))))

;;; item-entries

(defun entries-plan (windows containers &key bars)
  "A plan of the window entries WINDOWS and container entries CONTAINERS, with
BARS the bars the rule published, to read them with the plan literals."
  (make-plan :windows windows :containers containers :bars bars))

(test item-entries-places-a-window-through-the-leaf-step
  (let ((rect (rect 1/2 1/2 100 41))
        (style (padded-style)))
    (multiple-value-bind (windows containers)
        (item-entries 'a rect t '() style)
      (is (equal (list (cons 'a (placement-form (leaf-placement rect t style))))
                 (windows-literal (entries-plan windows containers))))
      (is (null containers)))))

(test item-entries-of-a-window-is-the-entry-evaluate-gives-a-lone-window
  (let* ((style (padded-style))
         (plan (evaluated-plan '(share-h () a) :area *wide-area* :style style)))
    (is (equal (windows-literal plan)
               (windows-literal
                (entries-plan (item-entries 'a (padded-area *wide-area* style)
                                            t '() style)
                              '()))))))

(test item-entries-of-a-container-is-what-evaluate-gives-for-it
  ;; the barred style has no padding, so the root is laid out in AREA itself
  (dolist (name '(:tabs-in-row :three-deep :master-stack))
    (let* ((tree (stamped (named-form name)))
           (history (last (tree-windows tree)))
           (style (barred-style))
           (plan (evaluate tree *wide-area* history style)))
      (multiple-value-bind (windows containers bars)
          (item-entries tree *wide-area* t history style)
        (let ((entries (entries-plan windows containers :bars bars)))
          (is (equal (windows-literal plan) (windows-literal entries))
              "window entries of ~S" name)
          (is (equal (container-entry-forms plan)
                     (container-entry-forms entries))
              "container entries of ~S" name))))))

(test item-entries-with-visible-p-nil-hides-every-entry
  (let ((style (barred-style)))
    (multiple-value-bind (windows containers)
        (item-entries 'a *tile* nil '() style)
      (is (equal '(nil) (mapcar (lambda (entry) (placement-visible-p (cdr entry)))
                                windows)))
      (is (null containers)))
    (multiple-value-bind (windows containers)
        (item-entries (stamped (named-form :tabs-in-row)) *wide-area* nil '()
                      style)
      (is (< 1 (length windows)) "fixture: several windows")
      (is (< 1 (length containers)) "fixture: several containers")
      (is (notany (lambda (entry) (placement-visible-p (cdr entry))) windows))
      (is (notany #'container-entry-visible-p containers)))))

;;; hit-tile

(defparameter *gapped-tiles*
  '((a 0 0 10 10) (b 20 0 10 10) (c 0 20 10 10 :hidden))
  "Two visible tiles with a gap between them, and a hidden one below a.")

(test a-point-in-a-tile-hits-its-window
  (let ((plan (tiled-plan *gapped-tiles*)))
    (is (eq 'a (hit-tile plan '(5 . 5))))
    (is (eq 'b (hit-tile plan '(25 . 5))))))

(test a-point-in-a-gap-hits-nothing
  (is (null (hit-tile (tiled-plan *gapped-tiles*) '(15 . 5)))))

(test a-point-in-a-hidden-entry-hits-nothing
  (is (null (hit-tile (tiled-plan *gapped-tiles*) '(5 . 25)))))

(test a-tile-is-half-open-its-left-and-top-edges-in-its-right-and-bottom-out
  (let ((plan (tiled-plan '((a 10 20 10 10)))))
    (is (eq 'a (hit-tile plan '(10 . 20))))
    (is (eq 'a (hit-tile plan '(19 . 29))))
    (is (null (hit-tile plan '(20 . 25))) "the right edge is outside")
    (is (null (hit-tile plan '(15 . 30))) "the bottom edge is outside")
    (is (null (hit-tile plan '(9 . 25))))
    (is (null (hit-tile plan '(15 . 19))))))

(test the-hit-tile-of-an-empty-plan-is-nothing
  (is (null (hit-tile (make-plan) '(0 . 0)))))

(test overlapping-tiles-go-to-the-earlier-in-plan-order-without-a-history
  (is (eq 'a (hit-tile (tiled-plan '((a 0 0 10 10) (b 5 0 10 10))) '(7 . 5)))))

(test overlapping-tiles-go-to-the-focused-window-of-the-plans-own-history
  (let ((tiles '((a 0 0 10 10) (b 5 0 10 10))))
    (is (eq 'b (hit-tile (tiled-plan tiles :history '(b a)) '(7 . 5))))
    (is (eq 'a (hit-tile (tiled-plan tiles :history '(a b)) '(7 . 5))))))

(test a-focused-window-whose-tile-misses-the-point-does-not-take-it
  ;; c is focused but lies elsewhere: plan order decides between a and b
  (is (eq 'a (hit-tile (tiled-plan '((a 0 0 10 10) (b 5 0 10 10) (c 30 0 10 10))
                                   :history '(c))
                       '(7 . 5)))))

(test a-hidden-focused-window-does-not-win-an-overlap
  (is (eq 'a (hit-tile (tiled-plan '((a 0 0 10 10) (b 0 0 10 10 :hidden))
                                   :history '(b))
                       '(5 . 5)))))

(test overlapping-visible-tiles-from-a-rule-resolve-by-the-plans-own-focus
  ;; the rule gives every child the whole rect; the test has no live focus at
  ;; all, so only the plan's own history can decide
  (with-rules ((ruled))
    (with-rule-functions ((ruled (rule-function #'whole-rect-placements)))
      (flet ((hit-with-history (history)
               (hit-tile (evaluated-plan (list ruled nil 'a 'b)
                                         :history history :style (test-style))
                         '(15 . 25))))
        (is (eq 'b (hit-with-history '(b a))))
        (is (eq 'a (hit-with-history '(a b))))
        (is (eq 'a (hit-with-history '())) "no history: plan order")))))

(test a-point-on-a-windows-drawn-border-hits-it
  ;; the rings are drawn outside the placement: with ringed-style reserving 3, a
  ;; tile (10 20 10 10) is drawn from (7 17) to (22 32), and pressable there
  (let ((plan (tiled-plan '((a 10 20 10 10)) :style (ringed-style))))
    (is (eq 'a (hit-tile plan '(7 . 17))) "the border box's own corner")
    (is (eq 'a (hit-tile plan '(8 . 25))) "in the ring")
    (is (eq 'a (hit-tile plan '(22 . 32))) "its far corner, included")
    (is (null (hit-tile plan '(23 . 25))) "past the outer ring")
    (is (null (hit-tile plan '(6 . 25))) "short of it")))

(test an-unreserved-ring-is-drawn-and-hit-outside-the-border-box
  ;; a ring not reserved is drawn outside the border box, over the shadow: the
  ;; window owns every pixel of its border, whichever rings it is made of
  (let ((plan (tiled-plan '((a 10 20 10 10))
                          :style (test-style :rings '((1 0 0) (2 0 0 nil))))))
    (is (eq 'a (hit-tile plan '(8 . 25))) "in the unreserved ring alone")
    (is (eq 'a (hit-tile plan '(9 . 25))))
    (is (null (hit-tile plan '(6 . 25))) "past the whole border")))

(test the-drawn-border-of-a-float-takes-the-press-not-what-it-covers
  (let ((plan (tiled-plan '((t 0 0 100 100) (f 40 40 20 20))
                          :style (ringed-style) :floating '(f))))
    (is (eq 'f (hit-tile plan '(38 . 50))) "two pixels left of the placement")
    (is (eq 't (hit-tile plan '(30 . 50))) "well outside it")))

(test a-tile-is-the-placement-rect-whatever-the-client
  ;; the plan knows no client sizes: the far corner of a 100x100 tile hits
  (let ((plan (evaluated-plan '(share-h () a) :area (rect 0 0 100 100)
                                              :style (test-style))))
    (is (eq 'a (hit-tile plan '(99 . 99))))))

(test a-press-where-a-client-outgrows-its-placement-goes-to-the-neighbour
  ;; a client that will not shrink below its own minimum is clipped to its
  ;; placement, and river's hit test follows the clip (QUE-011): a press on the
  ;; part clipped away belongs to whatever is drawn there. A 10 by 10 tile at (10
  ;; 20), ringed 3 wide, takes a press from (7 17) to (22 32), and the tile beside
  ;; it takes the rest, however large A's client
  (let ((plan (tiled-plan '((a 10 20 10 10) (b 30 20 50 10)) :style (ringed-style))))
    (is (eq 'a (hit-tile plan '(22 . 32))) "A's far corner, and its ring")
    (is (eq 'b (hit-tile plan '(50 . 25))) "where A's client would reach")
    (is (null (hit-tile plan '(23 . 50))) "past A's ring, over nothing")))

(test a-press-on-an-ordinarily-titled-tile-hits-its-window
  ;; barred-style: two 100x100 tiles in a 200x100 area, each with a 20px
  ;; ordinary title inside its placement and 3 pixels of reserved rings. The
  ;; placement alone starts below the title, so the old hit test missed it.
  (let ((plan (evaluated-plan '(share-h () a b)
                              :area (rect 0 0 200 100)
                              :style (barred-style))))
    (is (eq 'a (hit-tile plan '(50 . 10))) "in a's title")
    (is (eq 'b (hit-tile plan '(150 . 10))) "in b's title")))

(test a-press-on-a-shared-tab-pane-hits-its-active-window
  ;; the shared tab row is the full pane's top 20 pixels, above the active
  ;; window's placement, and the tab frame is the window's to press
  (let ((plan (evaluated-plan '(tabbed () a b)
                              :area (rect 0 0 200 100) :history '(a)
                              :style (barred-style))))
    (is (eq 'a (hit-tile plan '(50 . 10))) "in a's shared tab")))

(test a-press-on-a-folded-strip-still-hits-nothing
  ;; a is folded to its strip while b holds the focus: the strip is drawn (it
  ;; frames an item) but its client takes no press
  (let* ((plan (evaluated-plan '(accordion () a b)
                               :area (rect 0 0 200 100) :history '(b)
                               :style (barred-style)))
         (strip (find 'a (plan-bars plan) :key #'bar-subject :test #'eq))
         (rect (bar-bounds strip)))
    (is (eq :strip (bar-kind strip)) "fixture: a is folded")
    (is (null (hit-tile plan (cons (+ (rect-x rect)
                                      (floor (rect-width rect) 2))
                                   (+ (rect-y rect)
                                      (floor (rect-height rect) 2))))))))

;;; plan-tiles

(test plan-tiles-tell-layouts-apart-by-rect-and-by-visibility
  (let ((tiles (plan-tiles (tiled-plan '((a 0 0 10 10) (b 10 0 10 10))))))
    (is (equalp tiles (plan-tiles (tiled-plan '((a 0 0 10 10) (b 10 0 10 10))))))
    (is (not (equalp tiles (plan-tiles (tiled-plan '((a 0 0 10 10) (b 11 0 10 10)))))))
    (is (not (equalp tiles (plan-tiles (tiled-plan '((a 0 0 10 10) (b 10 0 10 10 :hidden)))))))))

(test plan-tiles-include-hidden-entries
  (is (not (equalp (plan-tiles (tiled-plan '((a 0 0 10 10))))
                   (plan-tiles (tiled-plan '((a 0 0 10 10) (b 0 0 10 10 :hidden))))))))

(test plan-tiles-of-an-evaluated-plan-equal-those-of-the-same-layout-by-hand
  (is (equalp (plan-tiles (evaluated-plan '(share-h () a b) :style (test-style)))
              (plan-tiles (tiled-plan '((a 10 20 60 60) (b 70 20 60 60)))))))

;;; shown plan (SL-013 PHASE-02)
;;;
;;; The zoom decisions, then SHOW-ZOOM. Windows are symbols. A test states
;;; what clients request with REQUESTING and what the user marked with
;;; MARKED-PLAN (t/fixtures/plans.lisp); the layout area is *WIDE-AREA* and the
;;; output *OUTPUT-RECT*.

(def-suite* shown-plans :in :unit)

;;; The decisions

(test marked-p-follows-the-request-unless-marked
  (is-false (marked-p nil nil))
  (is-true (marked-p nil t))
  (is-true (marked-p :on nil))
  (is-true (marked-p :on t))
  (is-false (marked-p :off nil))
  (is-false (marked-p :off t)))

(test requested-zoom-prefers-fullscreen-over-maximized
  (is (eq :fullscreen (requested-zoom t t)))
  (is (eq :fullscreen (requested-zoom t nil)))
  (is (eq :maximized (requested-zoom nil t)))
  (is (null (requested-zoom nil nil))))

(test an-unmarked-occurrence-shows-what-its-client-requests
  (is (null (occurrence-zoom 'a '() #'no-requests)))
  (is (eq :maximized
          (occurrence-zoom 'a '() (requesting '(a . :maximized)))))
  (is (eq :fullscreen
          (occurrence-zoom 'a '() (requesting '(a . :fullscreen)))))
  (is (eq :fullscreen
          (occurrence-zoom 'a '() (requesting '(a . :fullscreen)
                                              '(a . :maximized))))))

(test an-occurrence-asks-for-the-requests-of-its-own-window
  (let ((requests (requesting '(a . :fullscreen))))
    (is (eq :fullscreen (occurrence-zoom 'a '() requests)))
    (is (null (occurrence-zoom 'b '() requests)))))

(test fullscreen-off-shows-nothing-over-a-fullscreen-request
  (is (null (occurrence-zoom 'a '(:fullscreen :off)
                             (requesting '(a . :fullscreen)))))
  ;; it refuses one dimension: a maximise still shows
  (is (eq :maximized
          (occurrence-zoom 'a '(:fullscreen :off)
                           (requesting '(a . :fullscreen) '(a . :maximized))))))

(test maximize-on-shows-maximized-with-no-request-and-fullscreen-under-one
  (is (eq :maximized (occurrence-zoom 'a '(:maximized :on) #'no-requests)))
  (is (eq :fullscreen
          (occurrence-zoom 'a '(:maximized :on)
                           (requesting '(a . :fullscreen))))))

(test the-marks-of-one-dimension-leave-the-others-request-in-force
  ;; maximise :off does not cancel a fullscreen request
  (is (eq :fullscreen
          (occurrence-zoom 'a '(:maximized :off)
                           (requesting '(a . :fullscreen)))))
  ;; fullscreen :on does not cancel a maximise mark
  (is (eq :fullscreen
          (occurrence-zoom 'a '(:fullscreen :on :maximized :on)
                           #'no-requests)))
  ;; maximise :off cancels only a maximise request
  (is (null (occurrence-zoom 'a '(:maximized :off)
                             (requesting '(a . :maximized))))))

;;; toggled-marks, read back through occurrence-zoom

(defparameter *toggle-outcomes*
  '((nil :fullscreen :fullscreen)
    (:maximized :fullscreen :fullscreen)
    (:fullscreen :fullscreen nil)
    (nil :maximized :maximized)
    (:maximized :maximized nil)
    (:fullscreen :maximized :maximized))
  "(SHOWN TOGGLE THEN): the zoom an unmarked occurrence shows because its client
requests it, the toggle pressed, and the zoom it shows afterwards.")

(test each-toggle-cell-shows-what-the-table-says
  (loop for (shown toggle then) in *toggle-outcomes*
        for requested-p = (if shown (requesting (cons 'a shown)) #'no-requests)
        for marks = (toggled-marks '() shown toggle)
        do (is (eq shown (occurrence-zoom 'a '() requested-p)))
           (is (eq then (occurrence-zoom 'a marks requested-p))
               "~S then toggle ~S: expected ~S, marks ~S" shown toggle then
               marks)))

(test leaving-fullscreen-returns-to-a-maximise-still-marked
  (let* ((maximised (toggled-marks '() nil :maximized))
         (fullscreen (toggled-marks maximised :maximized :fullscreen))
         (left (toggled-marks fullscreen :fullscreen :fullscreen)))
    (is (eq :maximized (occurrence-zoom 'a maximised #'no-requests)))
    (is (eq :fullscreen (occurrence-zoom 'a fullscreen #'no-requests)))
    (is (eq :maximized (occurrence-zoom 'a left #'no-requests)))))

(test leaving-a-requested-fullscreen-returns-to-a-marked-maximise
  (let* ((requests (requesting '(a . :fullscreen)))
         (marks (toggled-marks '() nil :maximized))
         (left (toggled-marks marks :fullscreen :fullscreen)))
    (is (eq :fullscreen (occurrence-zoom 'a marks requests)))
    (is (eq :maximized (occurrence-zoom 'a left requests)))))

;;; The plan's zoom

(test a-rule-plan-shows-no-zoom
  (let ((plan (marked-plan '(share-h () a b) '((a :maximized :on))
                           :history '(a))))
    (is (null (plan-zooms plan)))
    (is (null (plan-zoom-of plan 'a)))
    (is (null (plan-zooms (make-plan))))
    (is (null (plan-zoom-of (make-plan) 'a)))))

;;; Hidden copies

(test hidden-placement-keeps-every-slot-but-visible-p
  ;; the slot-by-slot equality is the behaviour: it is what guarantees a slot
  ;; added later reaches the shown plan (EX-7)
  (let* ((visible (placement (rect 1 2 3 4)))
         (hidden (hidden-placement visible)))
    (is-false (placement-visible-p hidden))
    (is (equal '(:visible-p) (differing-slots visible hidden)))
    (is (null (differing-slots hidden (hidden-placement hidden))))
    (is (null (differing-slots (placement (rect 1 2 3 4) nil)
                               (hidden-placement visible))))))

(test hidden-entry-keeps-every-slot-but-visible-p
  ;; the slot-by-slot equality is the behaviour: it is what guarantees a slot
  ;; added later reaches the shown plan (EX-7)
  (let* ((entry (make-container-entry :container (container 'tabbed :id 1)
                                      :rect (rect 0 0 100 50)
                                      :content (rect 0 10 100 40)
                                      :visible-p t
                                      :active (child 'a)))
         (hidden (hidden-entry entry)))
    (is-false (container-entry-visible-p hidden))
    (is (equal '(:visible-p) (differing-slots entry hidden)))
    (is (null (differing-slots hidden (hidden-entry hidden))))))

;;; show-zoom: no zoom

(test show-zoom-returns-the-rule-plan-when-the-active-window-shows-no-zoom
  (let ((plan (marked-plan '(share-h () a b) '((b :maximized :on))
                           :history '(a) :area *wide-area*)))
    (is (eq plan (show-in-output plan)))
    (is (eq plan (show-in-output plan (requesting '(b . :fullscreen)))))))

(test show-zoom-returns-the-rule-plan-when-fullscreen-off-refuses-the-request
  (let ((plan (marked-plan '(share-h () a b) '((a :fullscreen :off))
                           :history '(a) :area *wide-area*)))
    (is (eq plan (show-in-output plan (requesting '(a . :fullscreen)))))))

(test show-zoom-returns-a-plan-with-no-window-itself
  (let ((empty (make-plan))
        (bare (evaluated-plan '(share-h ()))))
    (is (eq empty (show-in-output empty (requesting '(a . :fullscreen)))))
    (is (eq bare (show-in-output bare (requesting '(a . :fullscreen)))))))

(test a-marked-window-that-is-not-active-gives-the-rule-plan
  ;; a is marked and first in plan order; b is the active window
  (let ((plan (marked-plan '(share-h () a b)
                           '((a :maximized :on) (b))
                           :history '(b) :area *wide-area*)))
    (is (eq plan (show-in-output plan)))
    (is (eq plan (show-in-output plan (requesting '(a . :fullscreen)))))))

(test a-requested-zoom-of-a-window-that-is-not-active-is-not-shown
  (let ((plan (marked-plan '(share-h () a b) '() :history '(b)
                           :area *wide-area*)))
    (is (eq plan (show-in-output plan (requesting '(a . :fullscreen)))))))

;;; show-zoom: maximised

(test a-maximized-window-fills-the-rect-of-a-sole-tiled-window
  ;; padding, gap and a reserved ring are all non-zero, so a rect from the cell
  ;; area, or from the root rect without the leaf step, would differ
  (let* ((style (padded-style))
         (plan (marked-plan '(share-h () a b) '((a :maximized :on))
                            :history '(a) :area *wide-area* :style style))
         (alone (evaluated-plan '(share-h () a) :area *wide-area* :style style))
         (shown (show-in-output plan)))
    (is (equal (placement-form (plan-placement alone 'a))
               (placement-form (plan-placement shown 'a))))
    (is (placement-visible-p (plan-placement shown 'a)))
    (is (eq :maximized (plan-zoom-of shown 'a)))
    (is (null (plan-zoom-of shown 'b)))))

(test a-maximized-window-covers-a-tabbed-roots-reserve
  (let* ((style (barred-style :padding '(3 5 7 9)))
         (plan (marked-plan '(tabbed () a b) '((a :maximized :on))
                            :history '(a) :area *wide-area* :style style))
         (root (first (plan-containers plan)))
         (reserve (container-bar-reserve plan (container-entry-container root)))
         (shown (show-in-output plan))
         (shown-rect (placement-rect (plan-placement shown 'a)))
         (tiled-rect (placement-rect (plan-placement plan 'a))))
    (is-true reserve "the tabbed root has a reserve")
    (is (equal (placement-form (leaf-placement (container-entry-rect root) t
                                               style))
               (placement-form (plan-placement shown 'a))))
    ;; tiled, a lies below the bar; maximised, it covers it
    (is (>= (rect-y tiled-rect) (+ (rect-y reserve) (rect-height reserve))))
    (is (< (rect-y shown-rect) (+ (rect-y reserve) (rect-height reserve))))))

(test a-maximized-window-in-a-tabbed-container-in-a-split-covers-the-root
  ;; c comes first in plan order and is not active; b is the active child of
  ;; the tabbed container, itself the active child of the root
  (let* ((style (padded-style))
         (plan (marked-plan '(share-h () c (tabbed () a b))
                            '((b :maximized :on))
                            :history '(b) :area *wide-area* :style style))
         (alone (evaluated-plan '(share-h () b) :area *wide-area* :style style))
         (shown (show-in-output plan)))
    (is (equal (placement-form (plan-placement alone 'b))
               (placement-form (plan-placement shown 'b))))
    (is (eq :maximized (plan-zoom-of shown 'b)))
    (is (notany #'placement-visible-p
                (mapcar (lambda (window) (plan-placement shown window))
                        '(a c))))))

;;; show-zoom: fullscreen

(test a-fullscreen-window-takes-the-output-rect
  (let* ((plan (marked-plan '(share-h () a b) '((a :fullscreen :on))
                            :history '(a) :area *wide-area*
                            :style (padded-style)))
         (shown (show-in-output plan)))
    (is (equal (rect-form *output-rect*)
               (rect-form (placement-rect (plan-placement shown 'a)))))
    (is (placement-visible-p (plan-placement shown 'a)))
    (is (eq :fullscreen (plan-zoom-of shown 'a)))
    (is (null (plan-zoom-of shown 'b)))))

(test a-client-request-shows-a-zoom-with-no-marks
  (let* ((plan (marked-plan '(share-h () a b) '() :history '(a)
                            :area *wide-area*))
         (shown (show-in-output plan (requesting '(a . :fullscreen)))))
    (is (eq :fullscreen (plan-zoom-of shown 'a)))
    (is (equal (rect-form *output-rect*)
               (rect-form (placement-rect (plan-placement shown 'a)))))))

;;; show-zoom: the rest of the plan

(defparameter *shown-form* '(share-h () c (tabbed () a b))
  "A split whose second child is a tabbed container, b active in it.")

(defun rule-and-shown-plans (&key (form *shown-form*)
                                  (marks '((b :maximized :on)))
                                  (history '(b)) (style (barred-style)) floating)
  "(values rule-plan shown-plan): the rule plan of FORM, a tree literal, MARKed,
focused on HISTORY and floating FLOATING, in *WIDE-AREA* under STYLE, and SHOWN
in *OUTPUT-RECT*. By default: *SHOWN-FORM* with b, its active window,
maximised."
  (let ((plan (marked-plan form marks :history history :area *wide-area*
                           :style style :floating floating)))
    (values plan (show-in-output plan))))

(test every-hidden-entry-and-placement-of-a-shown-plan-is-the-rule-plans-hidden-copy
  (multiple-value-bind (plan shown) (rule-and-shown-plans)
    (is (/= 0 (length (plan-containers plan))))
    (is (equal (mapcar #'car (plan-windows plan))
               (mapcar #'car (plan-windows shown))))
    (loop for (window . placement) in (plan-windows plan)
          unless (eq window 'b)
            do (is (null (differing-slots (hidden-placement placement)
                                          (plan-placement shown window)))
                   "~S" window))
    (is (= (length (plan-containers plan)) (length (plan-containers shown))))
    (loop for entry in (plan-containers plan)
          for shown-entry in (plan-containers shown)
          do (is (null (differing-slots (hidden-entry entry) shown-entry))))
    (is-false (some #'container-entry-visible-p (plan-containers shown)))))

(test show-zoom-never-changes-which-window-is-active
  (multiple-value-bind (plan shown) (rule-and-shown-plans)
    (loop for entry in (plan-containers plan)
          for shown-entry in (plan-containers shown)
          do (is (eq (container-entry-active entry)
                     (container-entry-active shown-entry))))))

(test show-zoom-keeps-every-plan-slot-it-does-not-change
  ;; whatever slot another slice adds is kept: only these four may differ, the
  ;; bars with the maximal title a maximised plan publishes (SL-024)
  (multiple-value-bind (plan shown) (rule-and-shown-plans)
    (is (null (set-difference (differing-slots plan shown)
                              '(:windows :containers :zooms :bars))))
    (is (eq (plan-style plan) (plan-style shown)))))

(test show-zoom-does-not-touch-the-rule-plan
  (let* ((plan (marked-plan '(share-h () a b) '((a :fullscreen :on))
                            :history '(a) :area *wide-area*))
         (before (plan-literal plan)))
    (show-in-output plan)
    (is (equal before (plan-literal plan)))
    (is (null (plan-zooms plan)))))

;;; show-zoom: by layer (SL-029). A zoom hides its subject's layer only: a
;;; maximised tile keeps every float, a maximised float keeps every tile,
;;; container and bar, and a fullscreen window, of either layer, hides all.

(test show-zoom-of-a-maximised-tile-leaves-every-float-as-the-rule-plan-had-it
  ;; The titled style makes the maximised tile publish its own title,
  ;; which a leaf gets and a tabbed child does not: hence the leaf b.
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :form '(share-h () c (tabbed () a) b)
                            :style (barred-style :title-bars t)
                            :floating (floats-in-box 'f 'g))
    (dolist (float '(f g))
      (is (null (differing-slots (plan-placement plan float)
                                 (plan-placement shown float)))
          "~S keeps the placement the rule plan gave it" float))
    (dolist (tile '(a c))
      (is (null (differing-slots (hidden-placement (plan-placement plan tile))
                                 (plan-placement shown tile)))
          "~S is hidden" tile))
    (loop for entry in (plan-containers plan)
          for shown-entry in (plan-containers shown)
          do (is (null (differing-slots (hidden-entry entry) shown-entry))))
    (is (= 3 (length (bar-forms shown))) "the maximised title, and the floats' own")
    (is (equal '(:title b) (subseq (first (bar-forms shown)) 0 2)))))

(test show-zoom-a-maximised-float-keeps-every-tile-container-and-bar
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :marks '() :history '(f)
                            :floating (floats-in-box '(f :maximized :on) 'g))
    (dolist (tile '(a b c))
      (is (null (differing-slots (plan-placement plan tile)
                                 (plan-placement shown tile)))
          "~S keeps its tile" tile))
    (is (= (length (plan-containers plan)) (length (plan-containers shown))))
    (loop for entry in (plan-containers plan)
          for shown-entry in (plan-containers shown)
          do (is (null (differing-slots entry shown-entry))))
    (is (equal (plan-bars plan) (plan-bars shown)))
    (is (eq :maximized (plan-zoom-of shown 'f)))
    (is-true (placement-visible-p (plan-placement shown 'f)))
    (is (null (differing-slots (hidden-placement (plan-placement plan 'g))
                               (plan-placement shown 'g)))
        "the other float is hidden")))

(test a-zoom-hides-the-titles-of-its-own-layer-only
  ;; the maximised window's own title is carved from the maximised tile, a
  ;; float's as a tile's is; a fullscreen window leaves none
  (flet ((titled (history marks floats)
           (sort (mapcar #'second
                         (bar-forms (nth-value 1 (rule-and-shown-plans
                                                  :form '(share-h () a b) :marks marks
                                                  :history history
                                                  :style (barred-style :title-bars t)
                                                  :floating (apply #'floats-in-box
                                                                   floats)))))
                 #'string<)))
    (is (equal '(a f g) (titled '(a) '((a :maximized :on)) '(f g))))
    (is (equal '(a b f) (titled '(f) '() '((f :maximized :on) g))))
    (is (null (titled '(f) '() '((f :fullscreen :on) g))))))

(test a-maximised-float-is-placed-and-titled-as-a-maximised-tile-is
  (flet ((maximised (window &rest options)
           (let ((plan (nth-value 1 (apply #'rule-and-shown-plans
                                           :form '(share-h () a) :history (list window)
                                           :style (barred-style :title-bars t)
                                           options))))
             (list (window-form plan window)
                   (cddr (find window (bar-forms plan) :key #'second))))))
    (is (equal (maximised 'a :marks '((a :maximized :on)))
               (maximised 'f :marks '() :floating (floats-in-box '(f :maximized :on)))))))

(test show-zoom-of-a-fullscreen-tile-still-hides-the-floats
  ;; DEC-182: fullscreen hides the whole plan, whatever its layer.
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :marks '((b :fullscreen :on))
                            :floating (floats-in-box 'f))
    (is (eq :fullscreen (plan-zoom-of shown 'b)))
    (dolist (hidden '(a c f))
      (is (null (differing-slots (hidden-placement (plan-placement plan hidden))
                                 (plan-placement shown hidden)))
          "~S is hidden" hidden))
    (is-true (plan-containers plan) "fixture: the plan has container entries")
    (is-false (some #'container-entry-visible-p (plan-containers shown)))
    (is-true (plan-bars plan) "fixture: the rule plan publishes a bar")
    (is (null (plan-bars shown)))))

;;; show-zoom: the tiles' zoom persists (SL-029 PHASE-14). While the active
;;; occurrence is a float showing no zoom or a maximised one, the tiles' subject
;;; shows its maximised zoom, whatever its fullscreen says; the float's own
;;; fullscreen is never shown then, and a fullscreen float is the only subject.

(test a-maximised-tile-stays-maximised-under-a-focused-float
  ;; the padded style makes a rect laid out anywhere but the padded area and the
  ;; leaf step differ, and b, the other tile, keeps a's rule placement from
  ;; being a maximised one: the lone tile's placement is that
  ;; (a-maximized-window-fills-the-rect-of-a-sole-tiled-window)
  (let ((style (padded-style)))
    (multiple-value-bind (plan shown)
        (rule-and-shown-plans :form '(share-h () a b) :style style
                              :marks '((a :maximized :on)) :history '(f a)
                              :floating (floats-in-box 'f))
      (let ((alone (evaluated-plan '(share-h () a) :area *wide-area*
                                   :style style)))
        (is (eq :maximized (plan-zoom-of shown 'a)))
        (is (equal (placement-form (plan-placement alone 'a))
                   (placement-form (plan-placement shown 'a)))
            "a has the maximised placement"))
      (is (null (differing-slots (plan-placement plan 'f)
                                 (plan-placement shown 'f)))
          "f keeps the placement the rule plan gave it")
      (is-true (placement-visible-p (plan-placement shown 'f)))
      (is (null (plan-zoom-of shown 'f))))))

(test a-focused-tile-beneath-a-maximised-float-shows-no-float-zoom
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :form '(share-h () a) :marks '() :history '(a f)
                            :floating (floats-in-box '(f :maximized :on)))
    (is (null (plan-zoom-of shown 'f)))
    (is (null (differing-slots (plan-placement plan 'f)
                               (plan-placement shown 'f)))
        "f keeps the placement the rule plan gave it")
    (is-true (placement-visible-p (plan-placement shown 'f)))))

(test a-fullscreen-tile-beneath-a-focused-float-fullscreen-falls-back-to-its-maximised-mark
  (let ((style (padded-style)))
    (multiple-value-bind (plan shown)
        (rule-and-shown-plans :form '(share-h () a b) :style style
                              :marks '((a :fullscreen :on :maximized :on))
                              :history '(f a) :floating (floats-in-box 'f))
      (let ((alone (evaluated-plan '(share-h () a) :area *wide-area*
                                   :style style)))
        (is (eq :maximized (plan-zoom-of shown 'a)))
        (is (equal (placement-form (plan-placement alone 'a))
                   (placement-form (plan-placement shown 'a)))
            "maximised, not fullscreen"))
      (is (null (differing-slots (plan-placement plan 'f)
                                 (plan-placement shown 'f)))
          "f keeps the placement the rule plan gave it")
      (is-true (placement-visible-p (plan-placement shown 'f)))
      (is (null (plan-zoom-of shown 'f))))))

(test a-fullscreen-tile-beneath-a-focused-float-fullscreen-falls-back-to-a-requested-maximised
  (let* ((style (padded-style))
         (plan (marked-plan '(share-h () a b) '((a :fullscreen :on))
                            :history '(f a) :area *wide-area* :style style
                            :floating (floats-in-box 'f)))
         (shown (show-in-output plan (requesting '(a . :maximized))))
         (alone (evaluated-plan '(share-h () a) :area *wide-area* :style style)))
    (is (eq :maximized (plan-zoom-of shown 'a)))
    (is (equal (placement-form (plan-placement alone 'a))
               (placement-form (plan-placement shown 'a)))
        "maximised, not fullscreen")
    (is-true (placement-visible-p (plan-placement shown 'f)))))

(test a-fullscreen-tile-beneath-a-focused-float-fullscreen-falls-back-to-no-zoom-when-it-has-none
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :form '(share-h () a) :marks '((a :fullscreen :on))
                            :history '(f a) :floating (floats-in-box 'f))
    (is (null (plan-zoom-of shown 'a)))
    (is (null (differing-slots (plan-placement plan 'a)
                               (plan-placement shown 'a)))
        "a keeps its ordinary rule placement")
    (is-true (placement-visible-p (plan-placement shown 'f)))))

(test a-fullscreen-tile-with-the-focus-still-shows-fullscreen
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :form '(share-h () a) :marks '((a :fullscreen :on))
                            :history '(a f) :floating (floats-in-box 'f))
    (is (eq :fullscreen (plan-zoom-of shown 'a)))
    (is (equal (rect-form *output-rect*)
               (rect-form (placement-rect (plan-placement shown 'a)))))
    (is (null (differing-slots (hidden-placement (plan-placement plan 'f))
                               (plan-placement shown 'f)))
        "the fullscreen tile hides the float")))

(test a-cell-that-remembers-no-window-shows-its-active-leafs-zoom-fullscreen-included
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :form '(share-h () a) :marks '((a :fullscreen :on))
                            :history '() :floating (floats-in-box 'f))
    (is (null (plan-history plan)) "fixture: the cell remembers no window")
    (is (eq :fullscreen (plan-zoom-of shown 'a)))
    (is (equal (rect-form *output-rect*)
               (rect-form (placement-rect (plan-placement shown 'a)))))
    (is-false (placement-visible-p (plan-placement shown 'f))
              "fullscreen hides the float")))

(test a-maximised-float-above-a-maximised-tile-shows-both-zooms
  (let ((shown (nth-value 1
                  (rule-and-shown-plans :form '(share-h () a)
                                        :marks '((a :maximized :on))
                                        :history '(f a)
                                        :floating (floats-in-box
                                                   '(f :maximized :on))))))
    (is (= 2 (length (plan-zooms shown))))
    (is (eq :maximized (plan-zoom-of shown 'a)))
    (is (eq :maximized (plan-zoom-of shown 'f)))))

(test a-fullscreen-float-in-focus-shows-only-its-own-zoom-over-a-maximised-tile
  ;; only a float showing no zoom or a maximised one lets the tiles' zoom
  ;; persist: a fullscreen float is the only subject, and hides the tile.
  (multiple-value-bind (plan shown)
      (rule-and-shown-plans :form '(share-h () a b)
                            :marks '((a :maximized :on)) :history '(f a)
                            :floating (floats-in-box '(f :fullscreen :on)))
    (is (= 1 (length (plan-zooms shown))))
    (is (eq :fullscreen (plan-zoom-of shown 'f)))
    (is (null (plan-zoom-of shown 'a)))
    (is (null (differing-slots (hidden-placement (plan-placement plan 'a))
                               (plan-placement shown 'a)))
        "the fullscreen float hides the maximised tile")))

;;; The shown plan under the pointer and the stale-plan check

(defun zoom-plans (zoom)
  "(values rule-plan shown-plan): *SHOWN-FORM* in a padded style with b, the
active window, showing ZOOM."
  (let ((plan (marked-plan *shown-form* (list (list 'b zoom :on))
                           :history '(b) :area *wide-area*
                           :style (padded-style))))
    (values plan (show-in-output plan))))

(defun rect-centre (rect)
  "The point at the middle of RECT, (x . y)."
  (cons (+ (rect-x rect) (floor (rect-width rect) 2))
        (+ (rect-y rect) (floor (rect-height rect) 2))))

(defun inside-corners (rect)
  "The four points of RECT's own corner pixels."
  (let ((x1 (+ (rect-x rect) (rect-width rect) -1))
        (y1 (+ (rect-y rect) (rect-height rect) -1)))
    (list (cons (rect-x rect) (rect-y rect)) (cons x1 (rect-y rect))
          (cons (rect-x rect) y1) (cons x1 y1))))

(defun outside-edges (rect)
  "One point just beyond each edge of RECT."
  (let ((x1 (+ (rect-x rect) (rect-width rect)))
        (y1 (+ (rect-y rect) (rect-height rect)))
        (centre (rect-centre rect)))
    (list (cons (1- (rect-x rect)) (cdr centre)) (cons x1 (cdr centre))
          (cons (car centre) (1- (rect-y rect))) (cons (car centre) y1))))

(defun zoomed-b-rect (shown)
  "The rect b fills in SHOWN, its zoom rect."
  (placement-rect (plan-placement shown 'b)))

(test a-zoomed-window-is-hit-anywhere-in-its-zoom-rect
  (dolist (zoom '(:maximized :fullscreen))
    (multiple-value-bind (plan shown) (zoom-plans zoom)
      (let ((zoom-rect (zoomed-b-rect shown))
            (c-point (rect-centre (placement-rect (plan-placement plan 'c)))))
        ;; fixture: in the rule plan c, not b, held this point
        (is (eq 'c (hit-tile plan c-point)) "~a" zoom)
        (dolist (point (list* (rect-centre zoom-rect) c-point
                              (inside-corners zoom-rect)))
          (is (eq 'b (hit-tile shown point)) "~a at ~a" zoom point))))))

(test a-hidden-window-is-never-hit-under-a-zoom
  (dolist (zoom '(:maximized :fullscreen))
    (multiple-value-bind (plan shown) (zoom-plans zoom)
      (declare (ignore plan))
      (dolist (window '(a c))
        (is-false (placement-visible-p (plan-placement shown window)))
        (is (notany (lambda (point) (eq window (hit-tile shown point)))
                    (loop for x from -20 to 1260 by 40
                          append (loop for y from -10 to 700 by 40
                                       collect (cons x y)))))))))

(test a-point-beyond-the-zoomed-windows-drawn-border-hits-nothing
  ;; the rings around a zoom rect are drawn outside it, and are the window's own
  ;; to press: the boundary the pointer reads is the border box, and the clip
  ;; render sends does not reach the hit test
  (multiple-value-bind (plan shown) (zoom-plans :maximized)
    (let ((zoom-rect (zoomed-b-rect shown)))
      ;; fixture: the zoom rect's corner is a point the rule plan hits
      (is (eq 'c (hit-tile plan (first (inside-corners zoom-rect)))))
      (dolist (point (outside-edges zoom-rect))
        (is (eq 'b (hit-tile shown point)) "~a, in the border" point))
      (dolist (point (outside-edges (border-box zoom-rect (padded-style))))
        (is (null (hit-tile shown point)) "~a" point))))
  (multiple-value-bind (plan shown) (zoom-plans :fullscreen)
    (let ((corner (cons (rect-x *output-rect*) (rect-y *output-rect*))))
      (is (null (hit-tile plan corner)) "fixture: outside the rule plan")
      (is (eq 'b (hit-tile shown corner)))
      (dolist (point (outside-edges (border-box *output-rect* (padded-style))))
        (is (null (hit-tile shown point)) "~a" point)))))

(test a-shown-plan-is-current-for-the-inputs-its-rule-plan-was-evaluated-from
  (let* ((tree (tree-set-marks (stamped *shown-form*) 'b
                               (constantly '(:maximized :on))))
         (area (rect 0 0 1000 600))
         (style (padded-style))
         (plan (evaluate tree area (list 'b) style))
         (shown (show-in-output plan))
         (inputs (make-plan-inputs :tree tree :area (rect 0 0 1000 600)
                                   :history (list 'b) :style style :camera nil)))
    (is (eq :maximized (plan-zoom-of shown 'b)) "fixture: the plan shows a zoom")
    (is-true (plan-current-p shown inputs))
    (is-false (plan-current-p shown (plan-inputs-with inputs :history (list 'a))))
    (is-false (plan-current-p shown (plan-inputs-with inputs :area (rect 0 0 999 600))))))

;;; render-operations on a shown plan

(test render-shows-and-positions-the-zoomed-window-and-hides-the-others
  (let* ((plan (marked-plan '(share-h () a b c) '((a :fullscreen :on))
                            :history '(a) :area *wide-area*))
         (shown (show-in-output plan)))
    (is-operations (list '(:show a)
                         (list :position 'a (rect-x *output-rect*)
                               (rect-y *output-rect*))
                         ;; river ignores a clip box under fullscreen, and this
                         ;; plan reports each window at its placement's size
                         (list :clip 'a 0 0 (rect-width *output-rect*)
                               (rect-height *output-rect*))
                         '(:hide b) '(:hide c))
                   (render-operations shown '(a b c) (reported-sizes shown)))
    (is (equal '((:top a)) (one-cell-raise shown nil 'a)))))

;;; zoom operations (SL-013 PHASE-03)
;;;
;;; ZOOM-OPERATIONS is a pure diff between what each window of a plan was
;;; informed and what the plan shows. The plan is ZOOMED-PLAN: windows A and B,
;;; A active; the output is the opaque symbol OUT.

(def-suite* zoom-transitions :in :unit)

(defparameter *zoom-transitions*
  '((nil nil ())
    (nil :maximized ((:inform-maximized a)))
    (nil :fullscreen ((:inform-fullscreen a) (:fullscreen a out)))
    (:maximized nil ((:inform-unmaximized a)))
    (:maximized :maximized ())
    (:maximized :fullscreen ((:inform-unmaximized a) (:inform-fullscreen a)
                             (:fullscreen a out)))
    (:fullscreen nil ((:inform-not-fullscreen a) (:exit-fullscreen a)))
    (:fullscreen :maximized ((:inform-not-fullscreen a) (:exit-fullscreen a)
                             (:inform-maximized a)))
    (:fullscreen :fullscreen ())
    (:fullscreen-lost nil ((:inform-not-fullscreen a)))
    (:fullscreen-lost :maximized ((:inform-not-fullscreen a) (:inform-maximized a)))
    (:fullscreen-lost :fullscreen ((:inform-not-fullscreen a) (:inform-fullscreen a)
                                   (:fullscreen a out))))
  "(INFORMED DESIRED OPERATIONS): what a window of the plan A is informed, the
zoom the plan shows it in, and the operations for A in order.")

(test each-transition-ends-the-informed-zoom-then-starts-the-desired-one
  (loop for (informed desired operations) in *zoom-transitions*
        do (is (equal operations
                      (zoom-operations (zoomed-plan desired)
                                       (informing (cons 'a informed)) 'out))
               "informed ~S, shown ~S" informed desired)))

(test the-fullscreen-operation-names-the-output-it-is-given
  (is (equal '((:inform-fullscreen a) (:fullscreen a :the-output))
              (zoom-operations (zoomed-plan :fullscreen) (informing) :the-output)))
  (is (equal '((:inform-fullscreen a) (:fullscreen a "another"))
              (zoom-operations (zoomed-plan :fullscreen) (informing) "another"))))

(test a-window-informed-what-the-plan-shows-gets-no-operation
  (is (null (zoom-operations (zoomed-plan nil) (informing) 'out)))
  (is (null (zoom-operations (zoomed-plan :fullscreen)
                             (informing '(a . :fullscreen)) 'out))))

(test every-window-of-the-plan-is-brought-to-its-own-zoom
  ;; B was informed fullscreen and the plan now zooms A: B ends, A starts.
  (let ((operations (zoom-operations (zoomed-plan :maximized)
                                     (informing '(b . :fullscreen)) 'out)))
    (is (equal '((:inform-maximized a))
               (remove 'b operations :key #'second)))
    (is (equal '((:inform-not-fullscreen b) (:exit-fullscreen b))
               (remove 'a operations :key #'second)))
    (is (= 3 (length operations)))))

(test a-window-the-plan-does-not-hold-gets-no-operation
  (is (null (zoom-operations (zoomed-plan nil)
                             (informing '(elsewhere . :fullscreen)
                                        '(elsewhere-too . :maximized)
                                        '(lost . :fullscreen-lost))
                             'out))))

;;; The maximised title (SL-024): a title carved from the maximised tile

(def-suite* zoom-titles :in :unit)

(test a-maximised-window-carves-its-own-title-from-the-maximised-tile
  ;; the normal plan titles a 10 high; maximised, a's tile is the padded
  ;; maximised tile (the whole area: the style pads nothing), the title is split
  ;; from it before the leaf step, and the window takes the rows below
  (let* ((style (test-style :title-bars t :bar-height 10))
         (normal (marked-plan '(share-h () a b) '((a :maximized :on))
                              :area *wide-area* :history '(a) :style style))
         (maximised (show-in-output normal)))
    (is (equal '(:title a (0 0 500 600) (0 0 500 10) t)
               (bar-form (first (plan-bars normal))))
        "fixture: the normal plan titles a")
    (is (equal '((:title a (0 0 1000 600) (0 0 1000 10) nil))
               (bar-forms maximised))
        "one title, for the window, at the maximised bounds")
    (is (equal '(0 10 1000 590) (window-form maximised 'a)))
    (is (equal (append (subseq (window-form normal 'b) 0 4) '(:hidden))
               (window-form maximised 'b))
        "b is hidden where it was")))

(test a-maximised-window-with-no-title-of-its-own-takes-its-groups-title
  ;; the root titles its container child 6 high and leaves its leaves untitled:
  ;; the innermost group title that represents a supplies the height, and the
  ;; bar published is still a's own, for the window and not for its group
  (with-rules ((grouped))
    (with-rule-functions
        ((grouped (lambda (children params rect active)
                    (loop for child in children
                          for placed in (funcall #'share-h children params rect
                                                 active)
                          collect (if (container-p (child-item child))
                                      (placement-with placed
                                                      :request (title-request 6))
                                      placed)))))
      (let* ((normal (marked-plan (list grouped nil (list 'share-v nil 'a 'b))
                                  '((a :maximized :on)) :area *wide-area*
                                  :history '(a) :style (test-style)))
             (maximised (show-in-output normal))
             (group-bar (first (plan-bars normal))))
        (is (eq (child-item (first (container-children (plan-tree normal))))
                (bar-subject group-bar))
            "fixture: the only title is the group's")
        (is (equal '((:title a (0 0 1000 600) (0 0 1000 6) nil))
                   (bar-forms maximised)))
        (is (equal '(0 6 1000 594) (window-form maximised 'a)))))))

(test a-shared-tab-row-alone-supplies-no-maximised-title
  ;; a tabbed group's bar is a tab row, not a title: maximised, a has nothing
  ;; to carve and the plan publishes no bar at all
  (let* ((normal (marked-plan '(tabbed () a b) '((a :maximized :on))
                              :area *wide-area* :history '(a)
                              :style (barred-style)))
         (maximised (show-in-output normal)))
    (is (equal '(:tab) (mapcar #'bar-kind (plan-bars normal))))
    (is (null (plan-bars maximised)))
    (is (equal (append (subseq (window-form normal 'b) 0 4) '(:hidden))
               (window-form maximised 'b)))))

(test a-maximised-title-is-capped-leaving-one-client-row
  ;; a title taller than the maximised tile keeps one row for the client: the
  ;; normal plan's title takes the whole 600, the maximised one 599
  (let* ((style (test-style :title-bars t :bar-height 700))
         (normal (marked-plan '(share-h () a b) '((a :maximized :on))
                              :area *wide-area* :history '(a) :style style))
         (maximised (show-in-output normal)))
    (is (equal '(0 0 500 600) (rect-form (bar-reserve (first (plan-bars normal))))))
    (is (equal '((:title a (0 0 1000 600) (0 0 1000 599) nil))
               (bar-forms maximised)))
    (is (equal '(0 599 1000 1) (window-form maximised 'a)))))

;;; leaf-insets: the amounts the leaf step insets a tile by

(def-suite* floating-plans :in :unit)

(test leaf-insets-are-the-gap-shares-plus-the-reserved-rings-top-right-bottom-left
  ;; an odd gap gives the floor share before (top, left) and the ceiling after;
  ;; an unreserved ring adds nothing
  (is (equal '(6 7 7 6)
             (multiple-value-list
              (leaf-insets (test-style :inner-gap 7
                                       :rings '((3 0 0) (9 0 0 nil)))))))
  (is (equal '(7 7 7 7)
             (multiple-value-list
              (leaf-insets (test-style :inner-gap 8 :rings '((3 0 0)))))))
  (is (equal '(0 0 0 0) (multiple-value-list (leaf-insets (test-style))))))

;;; floating-tile and show-floating: the worked example. Usable area
;;; (0 30 1920 1050), padding 4, inner gap 8, one reserved ring of 3 (insets of
;;; 7), box (1/4 1/4 1/2 1/2): the padded area is (4 34 1912 1042), the scaled
;;; box (482 589/2 956 521), which rounds, y edges 294.5 and 815.5 going to the
;;; even 294 and 816, to the tile (482 294 956 522); less 7 on each side, the
;;; placement (489 301 942 508).

(defparameter *worked-area* (rect 0 30 1920 1050)
  "The usable area of the floating worked example.")

(test floating-tile-and-placement-of-the-worked-example
  (let ((style (worked-float-style)))
    (is (equal '(482 294 956 522)
               (floated-tile-form '(1/4 1/4 1/2 1/2) *worked-area* style)))
    (is (equal '(489 301 942 508)
               (window-form (evaluated-plan '(share-h ())
                                             :floating (floats-in-box 'f)
                                             :area *worked-area* :style style)
                             'f)))))

;;; Where a float opened from a float goes (IMP-204)

(defun opened-float-tile (tiles &key size dialogs (style (test-style :inner-gap 10 :bar-height 20
                                                             :float-margin 32)))
  "The tile, as (x y width height), of a float opened in 800 by 600 under STYLE from the
first of TILES, forms of the floats f, g and so on there, at SIZE, (width height), or that
one's. DIALOGS are those that are dialogs."
  (let ((area (rect 0 0 800 600)))
    (flet ((box (form) (rect-fraction (apply #'rect form) area)))
      (let ((floating (loop for tile in tiles
                            for name in '(f g h i j k l)
                            collect (child name 1 '() nil (box tile)))))
        (rect-form (floating-tile
                    (apply #'opened-float-box (first floating) floating area style
                           (style-inner-gap style) :dialogs dialogs
                           (and size (list :size (box (list* 0 0 size)))))
                    area (floating-style style)))))))

(test a-float-opened-from-a-float-takes-the-first-free-side
  (loop for (others expected) in '((() (510 200 200 150))
                                   (((720 200 50 50)) (510 200 200 150))
                                   (((715 200 50 50)) (300 360 200 150))
                                   (((600 200 50 50) (300 500 50 50)) (90 200 200 150))
                                   (((600 200 50 50) (300 500 50 50) (100 200 50 50))
                                    (300 40 200 150)))
        do (is (equal expected (opened-float-tile (cons '(300 200 200 150) others)))
               "beside ~S" others)))

(test a-float-opened-at-its-own-size-is-placed-by-that-size
  (is (equal '(510 200 100 50) (opened-float-tile '((300 200 200 150)) :size '(100 50))))
  (is (equal '(300 360 300 50) (opened-float-tile '((300 200 200 150)) :size '(300 50)))))

(test a-floats-title-takes-room-from-a-float-opened-by-it
  (let ((style (test-style :inner-gap 10 :bar-height 20 :title-bars t)))
    (loop for (others expected) in '((() (510 200 200 150))
                                     (((600 200 50 50)) (300 380 200 150))
                                     (((600 200 50 50) (300 450 50 50) (100 200 50 50))
                                      (300 20 200 150)))
          do (is (equal expected (opened-float-tile (cons '(300 200 200 150) others)
                                                    :style style))
                 "beside ~S" others))))

(test a-float-opened-by-an-untitled-dialog-has-room-for-its-own-title
  (let ((style (test-style :inner-gap 10 :bar-height 20 :title-bars t)))
    (is (equal '(510 220 200 150)
               (opened-float-tile '((300 200 200 150)) :style style :dialogs '(f)))
        "its title is level with the top of the dialog")
    (is (equal '(300 380 200 150)
               (opened-float-tile '((300 200 200 150) (600 200 50 50))
                                  :style style :dialogs '(f))))))

(test a-float-with-no-room-by-it-opens-a-title-bars-height-off-at-a-free-corner
  (flet ((taken (&rest corners)
           (opened-float-tile (loop for at in (cons 100 corners)
                                    collect (list at at 600 400)))))
    (is (equal '(120 120 600 400) (taken)))
    (is (equal '(140 140 600 400) (taken 120)))
    (is (equal '(120 120 600 400) (taken 140)) "a corner left free is used again")
    (is (equal '(80 80 600 400) (taken 120 140 160 180 200))
        "at the edge of the area it turns back")))

(test floats-as-large-as-the-area-still-open-apart
  (is (equal '(20 20 800 600) (opened-float-tile '((0 0 800 600)))))
  (is (equal '(40 40 800 600) (opened-float-tile '((0 0 800 600) (20 20 800 600))))))

(test a-float-opened-where-nothing-can-be-measured-takes-the-box-it-is-given
  (let ((entry (child 'f 1 '() nil (apply #'rect *float-box*))))
    (is (eq (child-box entry)
            (opened-float-box entry (list entry) nil (test-style) 0)))))

;;; Dialogs above their parents, and where one opens (IMP-260)

(test a-window-is-stacked-just-before-the-first-of-those-it-goes-above
  (loop for (above expected) in '((((d p)) (a d p b))
                                  (((d b p)) (a d p b))
                                  (((d a)) (d a p b))
                                  (((d z)) (a p b d))
                                  (((z p)) (a p b d))
                                  (((b a) (d b)) (d b a p))
                                  (((d b) (b a)) (d b a p)))
        do (is (equal expected (stacked-above '(a p b d) above)) "~S" above))
  (is (equal '(d a p) (stacked-above '(d a p) '((d p)))) "one already above stays there"))

(defun centred-tile (size around &key (least +no-least+) (style (test-style)))
  "The tile, as (x y width height), of a float that opens in 800 by 600 under STYLE at
SIZE, (width height), centred on AROUND, a rect's form or NIL, for a client that takes no
less than LEAST."
  (let ((area (rect 0 0 800 600)))
    (rect-form (floating-tile
                (centred-float-box (rect-fraction (apply #'rect 0 0 size) area)
                                   (and around (apply #'rect around))
                                   area style least)
                area (floating-style style)))))

(test a-dialog-is-centred-on-its-parent-else-on-the-area
  (is (equal '(450 250 100 100) (centred-tile '(100 100) '(400 200 200 200))))
  (is (equal '(300 200 200 200) (centred-tile '(200 200) nil))))

(test a-dialog-by-an-edge-is-moved-inside-the-area
  (is (equal '(0 0 400 300) (centred-tile '(400 300) '(0 0 100 100))))
  (is (equal '(400 300 400 300) (centred-tile '(400 300) '(700 500 100 100)))))

(test a-dialog-is-no-smaller-than-its-client-will-take
  (is (equal '(250 200 300 200)
             (centred-tile '(200 200) nil :least (rect 0 0 300 0)))))

(test a-dialog-opened-where-nothing-can-be-measured-takes-the-size-it-is-given
  (let ((box (apply #'rect *float-box*)))
    (is (eq box (centred-float-box box nil nil (test-style))))))

;;; A float's title (IMP-158): added above the box the float has without one, so
;;; switching titles on or off moves and resizes no client.

(test a-floats-title-sits-above-the-client-it-has-without-one
  ;; the worked placement is (489 301 942 508): the bar is the 20 rows above it,
  ;; as wide as its box. An inner border of 3 moves the client in by 3 on every
  ;; side, and the bar takes the place of the top one: 304 - 20 = 284.
  (loop for (border reserve bounds)
          in '((nil (489 281 942 20) (489 281 942 528))
               ((:width 3) (489 284 942 20) (489 284 942 525)))
        for (titled untitled)
          = (loop for title-bars in '(t nil)
                  collect (evaluated-plan '(share-h ()) :floating (floats-in-box 'f)
                                          :area *worked-area*
                                          :style (worked-float-style
                                                  :bar-height 20 :inner-border border
                                                  :title-bars title-bars)))
        do (is (equal (list (list :title 'f bounds reserve nil)) (bar-forms titled)))
           (is (null (bar-forms untitled)))
           (is (equal (window-form untitled 'f) (window-form titled 'f))
               "the title moved or resized the client")))

;;; A dialog's title (IMP-263)

(defun titled-with-dialogs (tree floating dialogs &rest style)
  "The plan of TREE and FLOATING, where the windows DIALOGS are dialogs, under a style that
gives windows titles, and STYLE, more keywords of it."
  (evaluated-plan tree :floating floating :dialogs dialogs :area *worked-area*
                       :style (apply #'worked-float-style
                                     (append style '(:bar-height 20 :title-bars t)))))

(test a-floating-dialog-has-a-title-only-when-the-style-says-dialogs-do
  (flet ((plan (&rest style)
           (apply #'titled-with-dialogs '(share-h ()) (floats-in-box 'd 'f) '(d) style)))
    (is (equal '(f) (mapcar #'second (bar-forms (plan)))))
    (is (equal '(d f) (mapcar #'second (bar-forms (plan :dialog-title-bars t)))))
    (is (null (bar-forms (plan :dialog-title-bars t :title-bars nil))))
    (is (equal (window-form (plan :dialog-title-bars t) 'd) (window-form (plan) 'd))
        "the title moved or resized the client")))

(test a-dialog-in-a-tile-or-in-a-floating-container-has-a-title
  (is (equal '(d) (mapcar #'second
                          (bar-forms (titled-with-dialogs '(share-h () d) '() '(d))))))
  (is (equal '(d a) (mapcar #'second
                            (bar-forms (titled-with-dialogs
                                        '(share-h ()) (list (list '(share-h () d a) *float-box*))
                                        '(d)))))))

(test a-minimised-dialog-keeps-its-strip
  (is (equal '((:strip d))
             (mapcar (lambda (form) (subseq form 0 2))
                     (bar-forms (titled-with-dialogs
                                 '(share-h ()) (floats-in-box '(d :minimised :on)) '(d)))))))

(test a-plan-is-not-current-once-a-window-is-or-stops-being-a-dialog
  (let* ((plan (titled-with-dialogs '(share-h ()) (floats-in-box 'd) '(d)))
         (inputs (recorded-inputs plan)))
    (is-true (plan-current-p plan inputs))
    (is-false (plan-current-p plan (plan-inputs-with inputs :dialogs '())))))

(test a-float-above-the-top-edge-keeps-its-place-when-titled
  ;; a bar may go off screen: the float is still there to be dragged (user,
  ;; 2026-12-15)
  (flet ((placed (title-bars)
           (window-form (evaluated-plan '(share-h ()) :floating '((f (1/4 -1/2 1/2 1/2) ()))
                                        :area *worked-area*
                                        :style (worked-float-style
                                                :bar-height 20 :title-bars title-bars))
                        'f)))
    (is (equal '(489 -445 942 507) (placed t)))
    (is (equal (placed nil) (placed t)))))

(test a-full-box-gives-the-placement-a-maximised-window-gets
  (dolist (padding '((4 4 4 4) (3 5 7 9)))
    (let* ((style (worked-float-style :padding padding))
           (floated (evaluated-plan '(share-h ()) :floating '((f (0 0 1 1) ()))
                                    :area *worked-area* :style style))
           (maximised (show-in-output
                       (marked-plan '(share-h () a) '((a :maximized :on))
                                    :history '(a) :area *worked-area*
                                    :style style))))
      (is (equal (window-form maximised 'a) (window-form floated 'f))
          "padding ~S" padding))))

(test a-full-box-under-padding-that-pushes-the-area-out-is-clamped-and-a-maximised-window-is-not
  ;; padding left 1500, right -1500: the padded area is (1500 0 1000 600), past
  ;; the usable area (0 0 1000 600). Placement x 1507 is moved to 968, 32 px
  ;; from the right edge; the maximised window keeps 1507.
  (let* ((area (rect 0 0 1000 600))
         (style (worked-float-style :padding '(0 -1500 0 1500)))
         (floated (evaluated-plan '(share-h ()) :floating '((f (0 0 1 1) ()))
                                  :area area :style style))
         (maximised (show-in-output
                     (marked-plan '(share-h () a) '((a :maximized :on))
                                  :history '(a) :area area :style style))))
    (is (equal '(968 7 986 586) (window-form floated 'f)))
    (is (equal '(1507 7 986 586) (window-form maximised 'a)))))

;;; The clamp. Style: the worked one (insets 7, float-margin 32). Each row is a
;;; box, its tile and placement before the clamp, and the tile after it.

(defun clamped-tile-and-placement (box area style)
  "(values TILE PLACEMENT), as (x y width height) each, of the float of BOX, a
list of fractions, in AREA with STYLE."
  (values (floated-tile-form box area style)
          (window-form (evaluated-plan '(share-h ()) :floating `((f ,box ()))
                                        :area area :style style)
                        'f)))

(test a-box-hanging-off-an-edge-keeps-float-margin-pixels-of-its-placement-inside
  ;; Area (0 30 1920 1050), padded (4 34 1912 1042). Per row: box, tile before
  ;; the clamp, the placement before it (the tile less 7), then the answer.
  (let ((style (worked-float-style)))
    (loop for (name box tile placement) in
          '(;; right: (1916 294 956 522), (1923 301 942 508); max placement x
            ;; 1920 - 32 = 1888, so dx = -35. Measured on the padded area it
            ;; would be 1884.
            ("right" (1 1/4 1/2 1/2) (1881 294 956 522) (1888 301 942 508))
            ;; left: (-952 294 956 522), (-945 301 942 508); min placement x
            ;; 0 - 942 + 32 = -910, so dx = +35
            ("left" (-1/2 1/4 1/2 1/2) (-917 294 956 522) (-910 301 942 508))
            ;; top: (482 -487 956 521), (489 -480 942 507); min placement y
            ;; 30 - 507 + 32 = -445, so dy = +35
            ("top" (1/4 -1/2 1/2 1/2) (482 -452 956 521) (489 -445 942 507))
            ;; bottom: (482 1076 956 521), (489 1083 942 507); max placement y
            ;; 30 + 1050 - 32 = 1048, so dy = -35
            ("bottom" (1/4 1 1/2 1/2) (482 1041 956 521) (489 1048 942 507)))
          do (multiple-value-bind (actual-tile actual-placement)
                 (clamped-tile-and-placement box *worked-area* style)
               (is (equal tile actual-tile) "~A: tile" name)
               (is (equal placement actual-placement) "~A: placement" name)))))

(test the-clamp-rounds-the-tile-first-and-measures-the-placement-not-the-tile
  ;; Area (0 0 1001 601), padded (4 4 993 593): fractional scaled rects.
  ;;
  ;; left, box (-1/2 1/4 1/2 1/2): scaled (-985/2 609/4 993/2 593/2), x edges
  ;; -492.5 and 4 round (half to even) to -492 and 4: tile (-492 152 496 297),
  ;; placement x -485 w 482, min placement x 0 - 482 + 32 = -450, dx = +35.
  ;;   answer                               (-457 152 496 297)
  ;;   clamp before rounding (x -485.5, w 482.5 -> dx 35, scaled x -457.5
  ;;   rounds to -458, w 497)               (-458 152 497 297)
  ;;   clamp measured on the tile (min x -464) (-464 152 496 297)
  ;;
  ;; bottom, box (1/4 1 1/2 1/2): scaled (1009/4 597 993/2 593/2), y edges 597
  ;; and 893.5 -> 597 and 894: tile (252 597 497 297), placement y 604 h 283,
  ;; max placement y 601 - 32 = 569, dy = -35.
  ;;   answer                               (252 562 497 297)
  ;;   clamp before rounding (scaled y 562, h 296.5: edges 562, 858.5 -> 858,
  ;;   h 296)                               (252 562 497 296)
  ;;   clamp measured on the tile (max y 569) (252 569 497 297)
  (let ((area (rect 0 0 1001 601))
        (style (worked-float-style)))
    (multiple-value-bind (tile placement)
        (clamped-tile-and-placement '(-1/2 1/4 1/2 1/2) area style)
      (is (equal '(-457 152 496 297) tile))
      (is (equal '(-450 159 482 283) placement)))
    (multiple-value-bind (tile placement)
        (clamped-tile-and-placement '(1/4 1 1/2 1/2) area style)
      (is (equal '(252 562 497 297) tile))
      (is (equal '(259 569 483 283) placement)))))

(test a-placement-narrower-than-the-margin-stays-wholly-inside
  ;; Area (0 0 1000 600), no padding, insets 7. Box (-1/10 1/4 3/125 1/2): tile
  ;; (-100 150 24 300), placement (-93 157 10 286). The margin is capped at the
  ;; placement's 10, so x moves to 0 (dx +93); uncapped it would stop at 22.
  (multiple-value-bind (tile placement)
      (clamped-tile-and-placement '(-1/10 1/4 3/125 1/2) (rect 0 0 1000 600)
                                  (worked-float-style :padding '(0 0 0 0)))
    (is (equal '(-7 150 24 300) tile))
    (is (equal '(0 157 10 286) placement))))

(test an-area-narrower-than-the-margin-caps-the-margin-and-stays-inside
  ;; Area (100 0 20 600), no padding. Box (2 1/4 3 1/2): tile (140 150 60 300),
  ;; placement (147 157 46 286). The margin is capped at the area's 20, so the
  ;; placement stops at x 100 (dx -47), with 20 px inside; uncapped it would
  ;; stop at 88.
  (multiple-value-bind (tile placement)
      (clamped-tile-and-placement '(2 1/4 3 1/2) (rect 100 0 20 600)
                                  (worked-float-style :padding '(0 0 0 0)))
    (is (equal '(93 150 60 300) tile))
    (is (equal '(100 157 46 286) placement))))

(test the-clamp-never-changes-a-tiles-size
  (let ((area (rect 0 0 1001 601))
        (style (worked-float-style)))
    (dolist (box '((-1/2 1/4 1/2 1/2) (1/4 1 1/2 1/2) (1 1 1/3 1/3) (-2 -2 1 1)))
      (let ((unclamped (round-rect (scale-rect (apply #'rect box)
                                               (padded-area area style))))
            (clamped (floating-tile (apply #'rect box) area style)))
        (is (equal (list (rect-width unclamped) (rect-height unclamped))
                   (list (rect-width clamped) (rect-height clamped)))
            "box ~S" box)))))

(test the-same-box-in-a-smaller-area-gives-a-proportionally-smaller-placement
  (let ((style (test-style :float-margin 32))
        (box '((f (1/4 1/4 1/2 1/2) ()))))
    (is (equal '(250 150 500 300)
               (window-form (evaluated-plan '(share-h ()) :floating box
                                             :area (rect 0 0 1000 600) :style style)
                             'f)))
    (is (equal '(125 75 250 150)
               (window-form (evaluated-plan '(share-h ()) :floating box
                                             :area (rect 0 0 500 300) :style style)
                             'f)))))

(test a-float-is-hidden-only-when-its-insets-leave-no-area
  ;; tile (0 0 10 6), the insets 7: no placement area. A float beside a hidden
  ;; tile of the tree is placed visible.
  (let ((style (worked-float-style :padding '(0 0 0 0))))
    (is (equal '(7 7 0 0 :hidden)
               (window-form (evaluated-plan '(share-h ())
                                             :floating '((f (0 0 1/100 1/100) ()))
                                             :area *wide-area* :style style)
                             'f))))
  (let ((plan (evaluated-plan '(overlay () (share-h () a b) (share-h () c d))
                              :floating (floats-in-box 'f) :area *wide-area*
                              :style (worked-float-style))))
    (is (not (placement-visible-p (plan-placement plan 'c))) "fixture: c hidden")
    (is (placement-visible-p (plan-placement plan 'f)))))

;;; resized-tile, resized-box and stretched-box (IMP-111): the float's box
;;; edited by a drag's pixels or a key's share. The worked example's tile in
;;; *worked-area* is (482 294 956 522) and FLOAT-ROOM is (32 62 1856 986), so the
;;; dragged edges stop at x 1888 and y 1048 and a squeezed side keeps the window
;;; its +FLOAT-MIN-SIDE+ pixels, the tile its FLOAT-MIN-TILE.

(defun resized-tile-form (box edges dx dy &optional (area *worked-area*)
                                                 (style (worked-float-style)))
  "The tile of BOX, a list of fractions, after RESIZED-BOX moved EDGES by DX and
DY in AREA with STYLE, as (x y width height): the box read back as a plan reads
it."
  (rect-form (floating-tile (resized-box (apply #'rect box) area style edges dx dy)
                            area style)))

(defparameter *worked-box* '(1/4 1/4 1/2 1/2)
  "The box of the floating worked example.")

(test a-dragged-right-edge-grows-the-float-and-leaves-the-left-edge-alone
  (is (equal '(482 294 956 522) (resized-tile-form *worked-box* '() 100 0))
      "fixture: no edge and no motion, the tile")
  (is (equal '(482 294 1056 522) (resized-tile-form *worked-box* '(:right) 100 0)))
  (is (equal '(482 294 856 522) (resized-tile-form *worked-box* '(:right) -100 0))))

(test a-dragged-left-edge-grows-the-float-leftwards-with-a-negative-motion
  (is (equal '(382 294 1056 522) (resized-tile-form *worked-box* '(:left) -100 0)))
  (is (equal '(582 294 856 522) (resized-tile-form *worked-box* '(:left) 100 0))))

(test a-dragged-corner-moves-both-its-edges
  (is (equal '(482 294 1006 552)
             (resized-tile-form *worked-box* '(:right :bottom) 50 30)))
  (is (equal '(432 244 1006 572)
             (resized-tile-form *worked-box* '(:left :top) -50 -50))))

(test a-dragged-edge-stops-at-the-float-margin
  (is (equal '(482 294 1406 522) (resized-tile-form *worked-box* '(:right) 1000 0))
      "the right edge stopped at 1888")
  (is (equal '(482 294 956 754) (resized-tile-form *worked-box* '(:bottom) 0 1000))
      "the bottom edge stopped at 1048")
  (is (equal '(32 294 1406 522) (resized-tile-form *worked-box* '(:left) -1000 0)))
  (is (equal '(482 62 956 754) (resized-tile-form *worked-box* '(:top) 0 -1000))))

(defun resized-worked-tile (edges dx dy)
  "The tile of the worked float's box after its EDGES moved by DX and DY."
  (floating-tile (resized-box (apply #'rect *worked-box*) *worked-area*
                              (worked-float-style) edges dx dy)
                 *worked-area* (worked-float-style)))

(defun placed-rect-form (edges dx dy)
  "The rect the worked float shows after its EDGES moved by DX and DY, as
(x y width height)."
  (rect-form (placement-rect
              (leaf-placement (resized-worked-tile edges dx dy) t
                              (worked-float-style)))))

(test a-dragged-edge-shrinks-the-float-no-further-than-the-floor
  ;; The floor is the window's, +FLOAT-MIN-SIDE+ pixels: the tile keeps those
  ;; hundred plus the leaf insets it spends around the window (7 a side), so a
  ;; squeezed tile is 114 wide or tall and the window it shows is 100. Less than
  ;; that and the float would show too little of itself to be its own focus
  ;; (RSK-001). The size a client happens to report is no floor of its own: a
  ;; window is not clipped to its placement, so a client that will not shrink
  ;; keeps drawing whatever it last took (IMP-111, IMP-091).
  (is (equal '(114 522) (let ((tile (resized-worked-tile '(:right) -1000 0)))
                          (list (rect-width tile) (rect-height tile))))
      "the right side is squeezed: the tile keeps 100 and 14")
  (is (equal '(489 301 100 508) (placed-rect-form '(:right) -1000 0)))
  (is (equal '(489 301 942 100) (placed-rect-form '(:bottom) 0 -1000)))
  (is (equal '(1331 301 100 508) (placed-rect-form '(:left) 1000 0))
      "the left side stops 114 short of the tile's right edge, 1438")
  (is (equal '(489 709 942 100) (placed-rect-form '(:top) 0 1000))))

(test a-least-float-tile-is-the-windows-floor-plus-the-insets-around-it
  (is (equal '(114 114)
             (multiple-value-list (float-min-tile (worked-float-style)))))
  (is (equal '(100 100)
             (multiple-value-list (float-min-tile (test-style :padding '(0 0 0 0)))))))

(test a-least-float-tile-takes-the-least-the-client-will-take
  ;; IMP-091: the client's own minimum, where it gives one, is the floor the
  ;; resize holds -- not +FLOAT-MIN-SIDE+, and not the size it happens to be
  ;; drawn at. An axis the client says nothing about (0) keeps the placeholder.
  (let ((style (worked-float-style)))
    (is (equal '(314 214) (multiple-value-list
                           (float-min-tile style (client-least 300 200)))))
    (is (equal '(314 114) (multiple-value-list
                           (float-min-tile style (client-least 300 0)))))
    (is (equal '(114 114) (multiple-value-list
                           (float-min-tile style (client-least 40 40))))
        "a floor below the placeholder's is raised to it")))

(test a-dragged-edge-shrinks-no-further-than-the-least-the-client-will-take
  ;; The same squeeze as above, with the client's own floor, on each of the four
  ;; sides. The right side stops 300 short of the left edge, not 100; the bottom
  ;; 200 short of its top; and the two sides that grow the opposite way stop at
  ;; the same extents, so a transposed width and height cannot pass.
  (let* ((style (worked-float-style))
         (tile (floating-tile (apply #'rect *worked-box*) *worked-area* style)))
    (is (equal '(482 294 314 522)
               (rect-form (resized-tile tile *worked-area* style '(:right) -1000 0
                                        (client-least 300 200)))))
    (is (equal '(482 294 956 214)
               (rect-form (resized-tile tile *worked-area* style '(:bottom) 0 -1000
                                        (client-least 300 200)))))
    (is (equal '(1124 294 314 522)
               (rect-form (resized-tile tile *worked-area* style '(:left) 1000 0
                                        (client-least 300 200)))))
    (is (equal '(482 602 956 214)
               (rect-form (resized-tile tile *worked-area* style '(:top) 0 1000
                                        (client-least 300 200)))))))

(test the-float-room-caps-the-margin-to-leave-a-least-tile
  ;; An area 150 by 150: the least tile is 114, so the margin caps at 18, not 32.
  ;; An area of 100 has no margin left to take.
  (is (equal '(18 18 114 114)
             (rect-form (float-room (rect 0 0 150 150) (worked-float-style)))))
  (is (equal '(0 0 100 100)
             (rect-form (float-room (rect 0 0 100 100) (worked-float-style))))))

(test a-motion-that-moves-no-edge-changes-no-tile
  ;; A drag's first step is often a motion of nothing, and a tile larger than
  ;; FLOAT-ROOM must not be pulled into it until the pointer moves.
  (let ((style (worked-float-style)))
    (is (equal '(482 294 956 522) (resized-tile-form *worked-box* '(:left :right) 0 0)))
    (is (equal '(4 34 1912 1042)
               (rect-form (resized-tile (padded-area *worked-area* style) *worked-area*
                                        style '(:left :top) 0 0))))))

(test a-key-moves-one-edge-by-a-share-of-the-floats-own-extent
  ;; The box read back as a tile: 1/20 of 956 is 48, and 1/3 of 522 is 174.
  (let ((style (worked-float-style)))
    (flet ((stretch (edge share)
             (rect-form (floating-tile
                         (stretched-box (rect 1/4 1/4 1/2 1/2) *worked-area* style
                                        edge share)
                         *worked-area* style))))
      (is (equal '(482 294 1004 522) (stretch :right 1/20)))
      (is (equal '(482 294 908 522) (stretch :right -1/20)))
      (is (equal '(434 294 1004 522) (stretch :left 1/20)))
      (is (equal '(482 120 956 696) (stretch :top 1/3)))
      (is (equal '(482 294 956 696) (stretch :bottom 1/3)))
      (is (equal '(482 294 414 522)
                 (rect-form (floating-tile
                             (stretched-box (rect 1/4 1/4 1/2 1/2) *worked-area* style
                                            :right -1 (client-least 400 0))
                             *worked-area* style)))
          "a squeeze out stops at the least the client will take (IMP-091)"))))

(test a-key-on-a-float-at-the-margin-moves-nothing
  ;; The tile's right edge is already where FLOAT-ROOM stops it.
  (let ((style (worked-float-style))
        (tile (rect 1000 300 888 400)))
    (is (equal '(1000 300 888 400)
               (rect-form (resized-tile tile *worked-area* style '(:right) 50 0))))))

(defun nudged-tile-form (box side share &optional (area *worked-area*)
                                                (style (worked-float-style)))
  "The tile of BOX, a list of fractions, after NUDGED-BOX moved it towards SIDE by
SHARE of its own extent in AREA with STYLE, as (x y width height)."
  (rect-form (floating-tile (nudged-box (apply #'rect box) area style side share)
                            area style)))

(test a-nudge-moves-the-float-a-share-of-its-own-extent-and-keeps-its-size
  ;; The tile is (482 294 956 522): a twentieth of 956 is 48, of 522 is 26.
  (is (equal '(530 294 956 522) (nudged-tile-form *worked-box* :right 1/20)))
  (is (equal '(434 294 956 522) (nudged-tile-form *worked-box* :left 1/20)))
  (is (equal '(482 268 956 522) (nudged-tile-form *worked-box* :top 1/20)))
  (is (equal '(482 320 956 522) (nudged-tile-form *worked-box* :bottom 1/20))))


;;; show-floating

(test show-floating-without-floating-list-changes-no-entry
  (let* ((style (worked-float-style))
         (plan (evaluated-plan '(share-h () a (share-v () b c)) :area *wide-area*
                                                                :history '(c)
                                                                :style style))
         (shown (show-floating plan '() '())))
    (is (equal (windows-literal plan) (windows-literal shown)))
    (is (equal (container-entry-forms plan)
               (container-entry-forms shown)))
    (is (null (plan-floating shown)))
    (is (eq (plan-tree plan) (plan-tree shown)))))

(test show-floating-records-its-input-in-stored-order-not-stacking-order
  ;; f was focused after g, so g stacks below f; the input is recorded as given
  (let* ((style (worked-float-style))
         (history '(f g))
         (tree (stamped '(share-h () a b)))
         (plan (evaluate tree *wide-area* history style))
         (input (boxed-floating-list (floats-in-box 'f 'g)))
         (shown (show-floating plan input history)))
    (is (equal '(a b g f) (mapcar #'car (plan-windows shown))) "fixture: stacked")
    (is (equal input (plan-floating shown)))
    (is (plan-current-p shown (make-plan-inputs :tree tree :floating input
                                                :area *wide-area* :history history
                                                :style style :camera nil
                                                :stacking history)))))

(test floats-follow-the-tiles-ordered-by-recency-never-focused-first-in-stored-order
  ;; f1 f3 f5 f6 f7 were never focused (five equal keys between focused ones,
  ;; for a sort that is not stable); f4 was focused after f2.
  (let* ((style (worked-float-style))
         (history '(f4 a f2))
         (order (lambda (windows)
                  (mapcar #'car
                          (plan-windows
                           (evaluated-plan '(share-h () a b)
                                           :floating (apply #'floats-in-box windows)
                                           :history history :area *wide-area*
                                           :style style))))))
    (is (equal '(a b f1 f3 f5 f6 f7 f2 f4)
               (funcall order '(f1 f2 f3 f4 f5 f6 f7))))
    (is (equal '(a b f7 f6 f5 f3 f1 f2 f4)
               (funcall order '(f7 f6 f5 f4 f3 f2 f1)))
        "stored order decides among the never-focused")))

(test a-plan-of-an-empty-tree-with-one-float-has-its-entry-tree-and-padded-area
  (let* ((style (worked-float-style))
         (plan (evaluated-plan '(share-h ()) :floating (floats-in-box 'f)
                                             :area *wide-area* :style style)))
    (is (null (plan-containers plan)) "fixture: no container entry")
    (is (equal '((f 259 159 482 282)) (windows-literal plan)))
    (is (container-p (plan-tree plan)))
    (is (equal '(4 4 992 592)
               (rect-form (padded-area (plan-area plan) (plan-style plan)))))))

(test show-floating-signals-unsendable-float-naming-the-window
  ;; box (1/4 1/4 1/2 1/2) in a 5e9 wide area: x edge 3.75e9 exceeds 2^31 - 1
  (let* ((style (test-style :float-margin 32))
         (plan (evaluate (stamped '(share-h ())) (rect 0 0 5000000000 600) '()
                         style)))
    (is (eq 'f (handler-case
                   (progn (show-floating plan (boxed-floating-list
                                               (floats-in-box 'f)) '())
                          :returned)
                 (unsendable-float (condition) (unsendable-float-window condition)))))
    (is (placement-visible-p
         (plan-placement (evaluated-plan '(share-h ()) :floating (floats-in-box 'f)
                                                       :area (rect 0 0 1000 600)
                                                       :style style)
                         'f))
        "the same box in an ordinary area is sendable")))

;;; floating-order (SL-030 PHASE-09): the sort SHOW-FLOATING stacks its floats
;;; by, named so that a pad's summon can pick the float that is drawn on top
;;; without reading a plan (design § Focus, "What a summon focuses").

(test floating-order-ranks-the-least-recently-focused-float-first
  ;; g was focused before f, so g stacks below f: least recent first, the front
  ;; float last.
  (let* ((floating (boxed-floating-list (floats-in-box 'f 'g)))
         (positions (history-positions '(a f g b))))
    (is (equal '(g f) (floating-order-windows floating positions))
        "floating-order did not put the less recently focused float first")
    (is (eq 'f (car (last (floating-order-windows floating positions))))
        "floating-order did not put the most recently focused float last")))

(test floating-order-ranks-a-container-by-its-most-recent-window
  (let ((floating (boxed-floating-list
                   (loop for item in '(f (share-h () c (share-v () d e)) g)
                         collect (list item *float-box*)))))
    (is (equal '(g f c d e)
               (floating-order-windows floating (history-positions '(e f g c)))))
    (is (equal '(c d e g f) (floating-order-windows floating (history-positions '(f g)))))))

(test floating-order-puts-the-never-focused-floats-first-in-their-stored-order
  ;; f2 was focused after f4, so f4 is the less recent of the two; the sort is
  ;; stable, so the never-focused floats keep the order they are stored in.
  (let ((positions (history-positions '(f2 a f4))))
    (is (equal '(f1 f3 f4 f2)
               (floating-order-windows
                (boxed-floating-list (floats-in-box 'f1 'f2 'f3 'f4)) positions))
        "the never-focused floats did not come first in their stored order")
    (is (equal '(f3 f1 f4 f2)
               (floating-order-windows
                (boxed-floating-list (floats-in-box 'f4 'f3 'f2 'f1)) positions))
        "the sort is not stable among floats of equal recency")))

(test floating-order-answers-a-new-list-and-leaves-its-input-in-stored-order
  (let* ((floating (boxed-floating-list (floats-in-box 'f 'g)))
         (ordered (floating-order floating
                                  (history-positions '(f g)))))
    (is-false (eq floating ordered) "floating-order answered its own input list")
    (is (equal '(g f) (floating-windows ordered))
        "floating-order did not order the list it answered")
    (is (equal '(f g) (floating-windows floating))
        "floating-order reordered its input")))

(test show-floating-draws-the-floats-in-floating-order
  ;; A summon focuses the float show-floating draws on top, so both read one
  ;; order: the plan's float entries come out as floating-order sorts them.
  (let* ((style (worked-float-style))
         (history '(f4 a f2))
         (plan (evaluate (stamped '(share-h () a b)) *wide-area* history style))
         (floating (boxed-floating-list (floats-in-box 'f1 'f2 'f3 'f4)))
         (positions (history-positions (plan-history plan)))
         (shown (show-floating plan floating history)))
    (is (equal (floating-order-windows floating positions) (drawn-floats shown))
        "show-floating does not draw its floats in floating-order's order")
    (is (eq 'f4 (car (last (drawn-floats shown))))
        "fixture: the most recently focused float is not the one drawn on top")))

;;; A shaded float: minimised, so its bar alone shows. *FLOAT-BOX* in *WIDE-AREA*
;;; under WORKED-FLOAT-STYLE is the tile (252 152 496 296), whose box, 7 less on
;;; every side, is (259 159 482 282). A bar is 20 high.

(defun shaded-plan (&key titles-p (marks '(:minimised :on)) (box *float-box*)
                         inner-border (bar-height 20))
  "The plan of the tile A and the float F in BOX with MARKS, shaded by default."
  (evaluated-plan '(share-h () a) :floating (list (list 'f box marks))
                                  :area *wide-area*
                                  :style (worked-float-style
                                          :title-bars titles-p
                                          :inner-border inner-border
                                          :bar-height bar-height)))

(defun float-bar-form (plan kind)
  "The rect of the one bar PLAN publishes for F, which is of KIND."
  (let ((bars (remove 'f (plan-bars plan) :key #'bar-subject :test-not #'eq)))
    (is (equal (list kind) (mapcar #'bar-kind bars)))
    (and bars (rect-form (bar-reserve (first bars))))))

(test a-shaded-float-is-its-title-where-the-title-was
  ;; with titles the bar ends where the box starts, at 159, or 2 below that where
  ;; the title takes the place of an inner border of 2; a box of 6, from a tile of
  ;; 592/30 = 20, has no room for more bar than that without titles
  (loop for (titles-p inner-border box expected)
          in '((t nil #1=(1/4 1/4 1/2 1/2) (259 139 482 20))
               (t #2=(:width 2) #1# (259 141 482 20))
               (nil nil #1# (259 159 482 20))
               (nil #2# #1# (259 159 482 20))
               (nil nil #3=(1/4 1/4 1/2 1/30) (259 159 482 6))
               (t nil #3# (259 139 482 20)))
        for arguments = (list :titles-p titles-p :box box :inner-border inner-border)
        for shaded = (apply #'shaded-plan arguments)
        for open = (apply #'shaded-plan :marks '() arguments)
        do (is (equal expected (float-bar-form shaded :strip)) "~S" arguments)
           (when titles-p
             (is (equal expected (float-bar-form open :title)) "open, ~S" arguments))
           (is (equal box (rect-form (plan-box shaded 'f))) "the box kept")
           (is-false (placement-visible-p (plan-placement shaded 'f)))
           (is (equal '(a) (mapcar #'second (arrange-operations shaded)))
               "a size was proposed"))
  (is (equal '(259 159 482 30) (float-bar-form (shaded-plan :bar-height 30) :strip)))
  (is (null (plan-bars (shaded-plan :bar-height 0))) "a bar of no height"))

(test a-shaded-float-is-hit-on-its-bar-alone
  ;; the ring of 7 round the bar is the float's too, as round a window
  (loop for (titles-p . rows) in '((nil ((300 . 157) f) ((300 . 178) f)
                                        ((300 . 187) a) ((300 . 300) a))
                                   (t ((300 . 137) f) ((300 . 158) f)
                                      ((300 . 167) a) ((300 . 300) a)))
        for plan = (shaded-plan :titles-p titles-p)
        do (is (eq 'f (hit-tile (shaded-plan :titles-p titles-p :marks '())
                                '(300 . 300)))
               "fixture: f lies there when open")
           (loop for (point window) in rows
                 do (is (eq window (hit-tile plan point))
                        "~S, titles ~S" point titles-p)))
  (let* ((above (a-tier (layer-plan (shaded-plan) :floating)))
         (tiles (tiled-plan '((a 0 0 100 600) (b 100 0 900 600)))))
    (is (eq 'f (drop-site (tier-plan above) '(300 . 165)))
        "the bar of the tier above shows the point, hiding the tile")
    (is (null (drop-site (tier-plan above) '(300 . 300)))
        "the shaded float's body shows nowhere")
    (is (eq 'b (hit-tile tiles '(300 . 300)))
        "the tile beneath the bar alone is what shows there")))

(test render-hides-a-shaded-floats-client
  (let ((plan (shaded-plan :titles-p t)))
    (is (equal '((:hide f))
               (remove 'f (render-operations plan nil (reported-sizes plan))
                       :key #'second :test-not #'eq)))))

(test a-shaded-float-keeps-its-place-among-the-floats
  ;; the history that picks the active children has lost g, which is minimised;
  ;; h was focused before g, and g before f
  (flet ((drawn (stacking)
           (drawn-floats (evaluated-plan
                          '(share-h () a)
                          :history '(f a h) :stacking stacking
                          :floating (floats-in-box 'f '(g :minimised :on) 'h)))))
    (is (equal '(h g f) (drawn '(f a g h))))
    (is (equal '(h f g) (drawn '(g f a h))) "the most recent float is shaded")))

;;; lifted-box and leaf-outset (SL-016 PHASE-05). The first box of a window
;;; that floats is its tile, moved by the float offset, as fractions of the
;;; padded area; placing it again gives the moved tile back.

(defun lifted-box-in-worked-area (placement-form offset)
  "The box LIFTED-BOX gives the visible placement PLACEMENT-FORM, (x y width
height), in *WORKED-AREA* under the worked float style with float offset OFFSET,
or NIL."
  (lifted-box (placement (apply #'rect placement-form)) *worked-area*
              (worked-float-style :float-offset offset)))

;;; Rows: the float offset, a placement, and the tile it comes back as, by hand:
;;; the placement grown by the inset of 7, moved by the offset. The area is
;;; (0 30 1920 1050), its padded area (4 34 1912 1042) and its far edges x 1916,
;;; y 1076; the float margin of 32 is kept by every row, so the clamp inside
;;; FLOATING-TILE moves none of them: the comparisons are before the clamp.
(defparameter *lifted-tile-rows*
  '(("an interior tile"       (16 16)  (111 141 200 150) (120 150 214 164))
    ("a negative offset"      (24 -12) (111 141 200 150) (128 122 214 164))
    ("the design example"     (16 16)  (11 41 942 1028)  (20 50 956 1042))
    ("a tile at the right edge" (16 16) (967 41 942 1028) (976 50 956 1042))
    ("a tile at the bottom edge" (16 16) (207 783 286 286) (216 792 300 300))
    ("a tile at the bottom right corner" (16 16) (967 783 942 286) (976 792 956 300)))
  "Rows (NAME OFFSET PLACEMENT TILE) of the round trip.")

(test lifted-box-placed-again-gives-the-tile-moved-by-the-float-offset
  (loop for (name offset placement-form tile-form) in *lifted-tile-rows*
        for style = (worked-float-style :float-offset offset)
        for box = (lifted-box-in-worked-area placement-form offset)
        do (is-true box "~A: no box" name)
           (when box
             (is (equal tile-form (rect-form (floating-tile box *worked-area* style)))
                 "~A" name))))

(test lifted-box-of-the-design-example-is-the-worked-fractions
  (is (equal '(2/239 8/521 1/2 1)
             (rect-form (lifted-box-in-worked-area '(11 41 942 1028) '(16 16))))))

(test lifted-box-is-nil-without-a-visible-placement-with-area-to-lift
  (let ((style (worked-float-style)))
    (is (null (lifted-box nil *worked-area* style)) "no placement")
    (is (null (lifted-box (placement (rect 11 41 942 1028) nil) *worked-area* style))
        "a hidden placement")
    (is (null (lifted-box (placement (rect 11 41 0 1028)) *worked-area* style))
        "no width")
    (is (null (lifted-box (placement (rect 11 41 942 0)) *worked-area* style))
        "no height")
    (is (null (lifted-box (placement (rect 11 41 942 1028)) nil style))
        "no area")))

(test lifted-box-is-nil-when-the-padded-area-has-no-width-or-no-height
  ;; a custom rule can place a window visibly there: the box would divide by 0
  (let ((visible (placement (rect 11 41 20 20)))
        (area (rect 0 0 20 20)))
    (is (null (lifted-box visible area (worked-float-style :padding '(0 10 0 10))))
        "no width")
    (is (null (lifted-box visible area (worked-float-style :padding '(10 0 10 0))))
        "no height")))

(test leaf-outset-undoes-the-leaf-steps-inset-for-odd-and-even-gaps-and-a-ring
  ;; gap 5 splits 2 before and 3 after, gap 8 splits 4 and 4; the ring adds 3
  ;; each side. By hand: tile (10 20 100 80) gives (15 25 89 69) under the odd
  ;; gap (insets 5 top left, 6 right bottom) and (17 27 86 66) under the even one.
  (dolist (row '((5 (15 25 89 69)) (8 (17 27 86 66)) (0 (13 23 94 74))))
    (destructuring-bind (gap placement-form) row
      (let ((style (test-style :inner-gap gap :rings '((3 0 0)))))
        (is (equal placement-form
                   (rect-form (placement-rect
                               (leaf-placement (rect 10 20 100 80) t style))))
            "fixture: gap ~D" gap)
        (is (equal '(10 20 100 80)
                   (rect-form (leaf-outset (apply #'rect placement-form) style)))
            "gap ~D" gap)))))

;;; show-camera (SL-020)

(def-suite* camera-plans :in :unit)

;;; The strip of these rows is *STRIP*, of *STRIP-AREA* under STRIP-STYLE: a
;;; run of columns wider than its viewport. See t/fixtures/plans.lisp.

(defun entry-rects (plan)
  "The rect, shared tab bar reserve and content of each container entry of PLAN,
as forms."
  (mapcar (lambda (entry)
            (mapcar (lambda (rect) (and rect (rect-form rect)))
                    (list (container-entry-rect entry)
                          (container-bar-reserve
                           plan (container-entry-container entry))
                          (container-entry-content entry))))
          (plan-containers plan)))

(defun slid-left (form dx)
  "FORM, (x y ...) or nil, with DX taken off its x."
  (and form (list* (- (first form) dx) (rest form))))

(test show-camera-on-a-strip-moves-tiles-and-container-entries-by-its-camera
  ;; d, the recent tile, is the window at 980..1300 (see *STRIP*), off the
  ;; right of the viewport 20..980. From the origin camera: inset =
  ;; min(16, (960 - 320)/2) = 16, camera = 1300 - (980 - 16) = 329
  (let* ((unshown (strip-plan *strip* '(d c)))
         (shown (show-camera unshown (camera-at 0))))
    (is (equalp (camera-at 329) (plan-camera shown)))
    ;; d shown at 987 - 329 = 658; c, hidden, goes with it; a at 27 - 329
    (is (equal '(658 37 306 546) (window-form shown 'd)))
    (is (equal '(658 37 306 546 :hidden) (window-form shown 'c)))
    (is (equal '(-302 17 306 566) (window-form shown 'a)))
    ;; the tab group: tile x 980 gives reserve (987 17 306 20), content (980 37
    ;; 320 553), shown 651, 658 and 651; the root's rect and content 20 - 329
    (is (equal '(((-309 10 960 580) nil (-309 10 960 580))
                 ((651 10 320 580) (658 17 306 20) (651 37 320 553)))
               (entry-rects shown)))
    ;; every window and every entry rect, reserve and content is the unshown
    ;; plan's, moved 329 left
    (is (equal (mapcar (lambda (entry) (cons (car entry) (slid-left (cdr entry) 329)))
                       (windows-literal unshown))
               (windows-literal shown)))
    (is (equal (mapcar (lambda (forms) (mapcar (lambda (form) (slid-left form 329)) forms))
                       (entry-rects unshown))
               (entry-rects shown)))))

(test show-camera-does-not-move-floats
  (let* ((floating (boxed-floating-list '((z (0 0 1/2 1/2)))))
         (unshown (strip-plan *strip* '(d c)))
         (shown (show-camera unshown (camera-at 0))))
    (is (equal (window-form (show-floating unshown floating '()) 'z)
               (window-form (show-floating shown floating '()) 'z)))
    (is (equalp (camera-at 329) (plan-camera (show-floating shown floating '()))))))

(test show-camera-on-a-root-that-is-not-a-strip-records-the-origin-camera
  ;; even from a camera at 77, a share-h root is not shown moved
  (let* ((unshown (strip-plan '(share-h () a b c) '(c)))
         (shown (show-camera unshown (camera-at 77))))
    (is (equalp (camera-at 0) (plan-camera shown)))
    (is (equal '(:camera) (differing-slots shown unshown)))))

(test show-camera-keeps-the-previous-camera-when-the-tree-holds-no-recent-window
  ;; no history, and a history of a window that is not in the tree (a float):
  ;; camera 100 stays, so a at 27 is shown at -73 and e at 667 at 567
  (dolist (history '(() (z)))
    (let ((shown (show-camera (strip-plan *strip* history) (camera-at 100))))
      (is (equalp (camera-at 100) (plan-camera shown)) "history ~S" history)
      (is (equal '(-73 17 306 566) (window-form shown 'a)) "history ~S" history)
      (is (equal '(567 17 306 566) (window-form shown 'e)) "history ~S" history))))

(test show-camera-follows-the-recent-tile-by-its-rect-after-the-leaf-step
  ;; e's window is 667..973 while its tile is 660..980. From camera 700 it
  ;; shows at -33, off the left of 20: camera = 667 - 20 - 16 = 631. The tile
  ;; would give 660 - 20 - 16 = 624.
  (let ((shown (show-camera (strip-plan *strip* '(e)) (camera-at 700))))
    (is (equalp (camera-at 631) (plan-camera shown)))
    (is (equal '(36 17 306 566) (window-form shown 'e)))))

(test show-camera-lands-by-the-root-margin
  ;; *STRIP* with :margin 0: d's window 987..1293 lands flush with the
  ;; viewport's right edge 980, camera = 1293 - 980 = 313, d at 674 (16 would
  ;; give 329 and 658)
  (let ((shown (show-camera (strip-plan (list* 'run-h '(:width 1/3 :margin 0)
                                               (cddr *strip*))
                                        '(d c))
                            (camera-at 0))))
    (is (equalp (camera-at 313) (plan-camera shown)))
    (is (equal '(674 37 306 546) (window-form shown 'd)))))

(test show-camera-follows-the-most-recent-window-the-tree-holds
  ;; z, a float, leads the history; d is the most recent tile and is followed
  ;; to 329 as when it leads
  (let ((shown (show-camera (strip-plan *strip* '(z d c)) (camera-at 0))))
    (is (equalp (camera-at 329) (plan-camera shown)))
    (is (equal '(658 37 306 546) (window-form shown 'd)))))

(test show-camera-follows-a-recent-tile-hidden-behind-a-tab
  ;; evaluated with d the active tab, then shown with c, hidden behind it, as
  ;; the history's only window: c's window 980..1300 is off the right of 980,
  ;; so camera = 1300 - (980 - 16) = 329, c shown at 644, still hidden
  (let* ((canvas (orrery.model::plan-with (strip-plan *strip* '(d c))
                                          :history '(c)))
         (shown (show-camera canvas (camera-at 0))))
    (is (equal '(987 37 306 546 :hidden) (window-form canvas 'c)))
    (is (equalp (camera-at 329) (plan-camera shown)))
    (is (equal '(658 37 306 546 :hidden) (window-form shown 'c)))))

(test plan-current-p-is-true-only-for-the-camera-the-plan-records
  ;; the strip of *STRIP* focused on d, its recent tile, shown from the origin
  ;; camera to 329 (see the first row above): its other inputs held equal, a
  ;; plan is current for the camera it records and for no other
  (let* ((style (strip-style))
         (history '(d c))
         (canvas (strip-plan *strip* history style))
         (tree (plan-tree canvas))
         (shown (show-camera canvas (origin-camera))))
    (is (equalp (camera-at 329) (plan-camera shown)))
    (flet ((current-p (camera)
             (plan-current-p shown (make-plan-inputs :tree tree :area *strip-area*
                                                     :history history :style style
                                                     :camera camera))))
      (is-true (current-p (camera-at 329)) "not current for the camera it records")
      (is-false (current-p (origin-camera)) "current for the origin camera")
      (is-false (current-p (camera-at 951)) "current for another camera"))))

;;; The camera stops at the strip's ends (RV-093 F-9). *STRIP-AREA*'s padded
;;; area is 20..980; columns of 1/2 are 480 wide, windows 7 inside their tiles.

(defparameter *two-columns* '(run-h (:width 1/2 :margin 32) a b)
  "Two columns that fit: 20..500 and 500..980.")

(defparameter *three-columns* '(run-h (:width 1/2 :margin 32) a b c)
  "Three columns, 20..1460: the camera ranges over 0..480.")

(test show-camera-keeps-a-strip-that-fits-still-whatever-the-focus
  (dolist (previous '(-25 0 25))
    (dolist (history '((a) (b)))
      (is (equalp (camera-at 0)
                  (plan-camera (show-camera (strip-plan *two-columns* history)
                                            (camera-at previous))))
          "from ~D, history ~S" previous history))))

(test show-camera-lands-a-strip-end-flush-with-the-viewport
  ;; c's window 987..1453 is off the right: following would land it at 948,
  ;; camera 505; the strip ends at 1460, so the camera stops at 480 (c at 507)
  (let ((shown (show-camera (strip-plan *three-columns* '(c)) (camera-at 0))))
    (is (equalp (camera-at 480) (plan-camera shown)))
    (is (equal '(507 17 466 566) (window-form shown 'c))))
  ;; back to a from there: following would give -25; the strip starts at 20
  (let ((shown (show-camera (strip-plan *three-columns* '(a)) (camera-at 480))))
    (is (equalp (camera-at 0) (plan-camera shown)))
    (is (equal '(27 17 466 566) (window-form shown 'a)))))

(test show-camera-follows-the-focus-along-a-mixed-strip
  ;; every window of *mixed-strip* unshown: a b e f g are 7 inside their tiles;
  ;; c and d share the tab group's content, 1787..2413, 626 wide
  (let ((unshown (strip-plan *mixed-strip* '(c))))
    (is (equal '((a 27 17 306 566)
                 (b 347 17 226 566)
                 (e 587 17 1186 566)
                 (c 1787 37 626 546)
                 (d 1787 37 626 546 :hidden)
                 (f 2427 17 1906 566)
                 (g 4347 17 306 566))
               (windows-literal unshown))))
  ;; c's window 1787..2413 lands 16 inside the viewport's 980: camera 1449
  (let ((shown (show-camera (strip-plan *mixed-strip* '(c)) (camera-at 0))))
    (is (equalp (camera-at 1449) (plan-camera shown)))
    (is (equal '(338 37 626 546) (window-form shown 'c))))
  ;; e's window 587..1773 is wider than the viewport, so its left edge lands at
  ;; 20 and the camera is 567
  (let ((shown (show-camera (strip-plan *mixed-strip* '(e)) (camera-at 0))))
    (is (equalp (camera-at 567) (plan-camera shown)))
    (is (equal '(20 17 1186 566) (window-form shown 'e)))))

(test show-camera-stops-at-both-ends-of-a-mixed-strip
  ;; g's window 4347..4653 from camera 0: following alone would give
  ;; 4653 - 964 = 3689, but the strip ends at 4660, so the camera stops at 3680
  (let ((shown (show-camera (strip-plan *mixed-strip* '(g)) (camera-at 0))))
    (is (equalp (camera-at 3680) (plan-camera shown)))
    (is (equal '(667 17 306 566) (window-form shown 'g))))
  ;; a's window 27..333 from 3680: following alone would give -9, but the strip
  ;; starts at 20, so the camera stops at 0
  (let ((shown (show-camera (strip-plan *mixed-strip* '(a)) (camera-at 3680))))
    (is (equalp (camera-at 0) (plan-camera shown)))
    (is (equal '(27 17 306 566) (window-form shown 'a)))))

(test show-camera-keeps-a-mixed-strip-that-fits-still
  ;; 1/4 + 1/2 of the 960 viewport is 720 from x 20, ending at 740: the strip
  ;; fits, though two columns at the root's 2/3 would be 1280 wide. Then
  ;; 1/3 + 2/3 fills the viewport exactly, 20..980.
  (dolist (form '((run-h (:width 2/3 :margin 32) (a 1 1/4) (b 1 1/2))
                  (run-h (:width 2/3 :margin 32) (a 1 1/3) (b 1 2/3))))
    (dolist (previous '(-25 0 25))
      (dolist (history '((a) (b)))
        (is (equalp (camera-at 0)
                    (plan-camera (show-camera (strip-plan form history)
                                             (camera-at previous))))
            "~S from ~D, history ~S" form previous history)))))

;;; Centring (IMP-163): the root's :centre and :centre-fitting. *STRIP*'s
;;; columns are 320 wide from 20; the padded viewport 20..980 has its centre at
;;; 500, so a column centred at C is centred by the camera at C - 500.

(defun with-root-params (form &rest params)
  "FORM, a strip literal, with PARAMS ahead of its root's own."
  (list* (first form) (append params (second form)) (cddr form)))

(defun strip-camera-from (form history previous &optional follow)
  "The camera SHOW-CAMERA gives FORM's strip plan for HISTORY from the camera
at PREVIOUS, following FOLLOW: an item, or a function of the plan's tree that
answers one."
  (let ((plan (strip-plan form history)))
    (plan-camera (show-camera plan (camera-at previous)
                              (if (functionp follow)
                                  (funcall follow (plan-tree plan))
                                  follow)))))

(defun shown-as-edge-follow (form history previous)
  "Check that FORM's camera for HISTORY from PREVIOUS is the one FORM gives
without centring."
  (let ((plain (with-root-params form :centre :never :centre-fitting nil)))
    (is (equalp (strip-camera-from plain history previous)
                (strip-camera-from form history previous))
        "~S, history ~S from ~D" (second form) history previous)))

(test show-camera-always-centres-the-focused-column-past-the-strips-ends
  ;; e's column 660..980 is centred at 820: camera 320, e's window 667 shown
  ;; at 347. a's 20..340 needs -320, before the strip's start; f's 1300..1620
  ;; needs 960, past the 640 its end allows edge-following.
  (let ((form (with-root-params *strip* :centre :always)))
    (dolist (row '(((e) 0 320) ((e) 700 320) ((a) 0 -320) ((f) 0 960)))
      (destructuring-bind (history previous expected) row
        (is (equalp (camera-at expected) (strip-camera-from form history previous))
            "history ~S from ~D" history previous)))
    (is (equal '(347 17 306 566)
               (window-form (show-camera (strip-plan form '(e)) (camera-at 0)) 'e)))))

(test show-camera-always-centres-the-column-not-the-window-in-it
  ;; the tab group's column 980..1300, centred at 1140, whichever tab leads
  (let ((form (with-root-params *strip* :centre :always)))
    (dolist (history '((c) (d) (d c) (c d)))
      (is (equalp (camera-at 640) (strip-camera-from form history 0))
          "history ~S" history))))

(test show-camera-always-follows-a-column-wider-than-the-viewport
  ;; *mixed-strip*'s e is 1200 wide and f 1920: each is edge-followed and kept
  ;; within the strip, as without centring
  (let ((form (with-root-params *mixed-strip* :centre :always)))
    (dolist (history '((e) (f)))
      (dolist (previous '(0 3680))
        (shown-as-edge-follow form history previous)))))

(test show-camera-on-overflow-keeps-the-column-focus-came-from-beside-it
  ;; the pair fits (640 of 960), so the camera follows it as one rect, a
  ;; margin of 16 inside the edge it crossed, and is kept within the strip.
  ;; From a, b is e's neighbour: pair 340..980, from 700 shown at -360, so
  ;; camera 340 - 20 - 16 = 304. From f, the tab group: pair 660..1300, from 0
  ;; it crosses 980, so camera 1300 - 964 = 336. Edge-following e alone would
  ;; give 631 and 0.
  (let ((form (with-root-params *strip* :centre :on-overflow)))
    (dolist (row '(((e a) 700 304) ((e f) 0 336) ((e b) 0 0)))
      (destructuring-bind (history previous expected) row
        (is (equalp (camera-at expected) (strip-camera-from form history previous))
            "history ~S from ~D" history previous)))))

(test show-camera-on-overflow-centres-a-column-that-cannot-share-the-viewport
  ;; columns of 3/5 are 576 wide: a 20..596, b 596..1172, c 1172..1748. b and
  ;; either neighbour are 1152 wide, more than 960, so b is centred at 884:
  ;; camera 384. From c, a is no neighbour of b's on that side.
  (let ((form '(run-h (:width 3/5 :margin 16 :centre :on-overflow) a b c)))
    (dolist (history '((b a) (b c) (b c a)))
      (is (equalp (camera-at 384) (strip-camera-from form history 0))
          "history ~S" history))))

(test show-camera-on-overflow-edge-follows-without-a-column-focus-came-from
  ;; no other window, or none in another column: d and c share the tab group
  (let ((form (with-root-params *strip* :centre :on-overflow)))
    (dolist (history '((e) (d c) (c d z)))
      (dolist (previous '(0 700))
        (shown-as-edge-follow form history previous)))))

(test show-camera-centres-a-strip-that-fits-under-centre-fitting
  ;; two columns of 1/3 are 20..660, centred at 340: camera -160 whatever the
  ;; focus and the camera before, and whatever :centre says
  (dolist (centre '(:never :always :on-overflow))
    (let ((form `(run-h (:width 1/3 :margin 16 :centre-fitting t :centre ,centre) a b)))
      (dolist (history '((a) (b) (b a) ()))
        (dolist (previous '(-25 0 400))
          (is (equalp (camera-at -160) (strip-camera-from form history previous))
              "~S, history ~S from ~D" centre history previous))))))

(test show-camera-centre-fitting-leaves-a-strip-wider-than-the-viewport
  (let ((form (with-root-params *strip* :centre-fitting t)))
    (dolist (history '((a) (e) (f)))
      (shown-as-edge-follow form history 0))))

(test show-camera-takes-centring-from-the-style-under-the-roots-own-params
  ;; the style's :strip-centre :always centres *STRIP*'s e at 320, unless the
  ;; root's own :centre :never wins; its :strip-centre-fitting centres two
  ;; columns of 1/3 at -160, unless the root's own :centre-fitting nil wins
  (flet ((camera (form history &rest style-changes)
           (plan-camera (show-camera (strip-plan form history
                                                 (apply #'style-with (strip-style)
                                                        style-changes))
                                     (camera-at 0)))))
    (let ((two '(run-h (:width 1/3 :margin 16) a b)))
      (is (equalp (camera-at 320) (camera *strip* '(e) :strip-centre :always)))
      (is (equalp (camera-at 0) (camera (with-root-params *strip* :centre :never) '(e)
                                        :strip-centre :always)))
      (is (equalp (camera-at -160) (camera two '(b) :strip-centre-fitting t)))
      (is (equalp (camera-at 0) (camera (with-root-params two :centre-fitting nil) '(b)
                                        :strip-centre-fitting t))))))

(test show-camera-reads-an-unknown-centre-as-never
  (let ((form (with-root-params *strip* :centre :middle)))
    (dolist (history '((a) (e a) (f)))
      (shown-as-edge-follow form history 700))))

;;; Following the selection (IMP-175): FOLLOW, the selection's far end, is
;;; edge-followed in place of the recent tile, whatever :centre says.

(test show-camera-edge-follows-the-item-it-follows-whatever-the-centre
  ;; the focus on a, the far end f off screen: shown as f focused is without
  ;; centring
  (let ((plain (with-root-params *strip* :centre :never)))
    (dolist (centre '(:never :always :on-overflow))
      (dolist (previous '(0 300))
        (is (equalp (strip-camera-from plain '(f) previous)
                    (strip-camera-from (with-root-params *strip* :centre centre)
                                       '(a) previous 'f))
            "~S from ~D" centre previous)))))

(test show-camera-keeps-still-for-a-followed-item-in-view
  ;; from 640, e's tile 660..980 shows at 20..340: in view, so the camera
  ;; stays, where centring e, focused, would move it to 320
  (let ((form (with-root-params *strip* :centre :always)))
    (is (equalp (camera-at 640) (strip-camera-from form '(f) 640 'e)))))

(test show-camera-follows-a-container-by-its-tile
  ;; the tab group's tile 980..1300 crosses 980, so it lands a margin of 16
  ;; inside: camera 1300 - 964 = 336, where its window c, inset 7, gives 329
  (is (equalp (camera-at 336)
              (strip-camera-from *strip* '(a) 0
                                 (lambda (tree)
                                   (child-item (fourth (container-children tree))))))))

(test show-camera-follows-a-fractional-rect-to-a-whole-pixel
  ;; columns of 2/7 of the 960 viewport are 274 2/7 wide, so a container's
  ;; tile and a pair of columns have fractional edges; the camera stays whole
  ;; (DEC-218), or no tile can be sent
  (let ((form '(run-h (:width 2/7 :margin 16) a b c (share-v () d e) f g)))
    (dolist (camera (list (strip-camera-from form '(a) 0
                                             (lambda (tree)
                                               (child-item (fourth (container-children tree)))))
                          (strip-camera-from (with-root-params form :centre :on-overflow)
                                             '(f d) 0)))
      (is (integerp (camera-slide camera)) "camera ~S" camera))))

(test show-camera-ignores-a-followed-item-it-cannot-show
  ;; *mixed-strip*'s e is wider than the viewport, the root is the whole strip,
  ;; and z is not in it: the camera is the one the focus alone gives
  (let ((form (with-root-params *mixed-strip* :centre :always)))
    (dolist (follow (list 'e #'identity 'z nil))
      (dolist (previous '(0 3680))
        (is (equalp (strip-camera-from form '(g) previous)
                    (strip-camera-from form '(g) previous follow))
            "following ~S from ~D" follow previous)))))

(test show-camera-centres-a-strip-that-fits-whatever-it-follows
  (let ((form '(run-h (:width 1/3 :margin 16 :centre-fitting t) a b)))
    (is (equalp (camera-at -160) (strip-camera-from form '(a) 0 'b)))))

(test plan-current-p-is-true-only-for-the-item-the-plan-follows
  ;; b is in view from the camera at 0, so following it moves no camera
  (let* ((style (strip-style))
         (history '(a))
         (tree (plan-tree (strip-plan *strip* history style)))
         (inputs (make-plan-inputs :tree tree :area *strip-area* :history history
                                   :style style :camera (camera-at 0)))
         (following (plan-inputs-with inputs :follow 'b)))
    (is-true (plan-current-p (shown-plan following) following))
    (is-false (plan-current-p (shown-plan inputs) following)
              "current though it follows nothing")
    (is-false (plan-current-p (shown-plan following) inputs)
              "current though it follows b")))

(test a-mixed-strip-is-shown-by-the-viewport-it-is-evaluated-in
  (let* ((form '(run-h (:width 1/4) (a 1 1/3) (b 1 2/3) (c 1 3) d))
         (tree (stamped form))
         (style (strip-style)))
    (flet ((shown (area)
             (show-camera (evaluate tree area '(a) style) (camera-at 0))))
      ;; viewport 1200 wide (padded from 1240): tiles 400, 800, 2400 and 300,
      ;; windows inset 7, c's 3 capped at 2
      (let ((wide (shown (rect 0 0 1240 600))))
        (is (equal '((a 27 17 386 566) (b 427 17 786 566)
                     (c 1227 17 2386 566) (d 3627 17 286 566))
                   (windows-literal wide)))
        (is (eq tree (plan-tree wide))))
      ;; viewport 600 wide (padded from 640 at 300 40): tiles 200, 400, 1200
      ;; and 150, windows inset 7 from padded x 320, y 50
      (let ((narrow (shown (rect 300 40 640 500))))
        (is (equal '((a 327 57 186 466) (b 527 57 386 466)
                     (c 927 57 1186 466) (d 2127 57 136 466))
                   (windows-literal narrow)))
        (is (eq tree (plan-tree narrow)))))
    (is (equal form (tree-form tree)))))

(test bar-camera-translation-moves-both-bar-rects-with-the-tiles
  ;; *STRIP*'s tab group publishes a shared bar at (987 17 306 20); the camera
  ;; moves that bar and its reserve by the same offset as the tiles, and the
  ;; bar keeps its kind and subject, which is what the chrome keys read, so
  ;; paint and input use the shown plan's coordinates
  (let* ((unshown (strip-plan *strip* '(d c)))
         (shown (show-camera unshown (camera-at 0))))
    (is-true (plan-bars unshown) "fixture: the strip publishes a bar")
    (is (equalp (camera-at 329) (plan-camera shown)))
    (is (equal (mapcar (lambda (form)
                         (list* (first form) (second form)
                                (slid-left (third form) 329)
                                (slid-left (fourth form) 329)
                                (cddddr form)))
                       (bar-forms unshown))
               (bar-forms shown))
        "a bar's bounds or reserve did not move with the tiles")
    (is (equal (mapcar (lambda (bar) (list (bar-kind bar) (bar-subject bar)))
                       (plan-bars unshown))
               (mapcar (lambda (bar) (list (bar-kind bar) (bar-subject bar)))
                       (plan-bars shown)))
        "the camera changed a bar's kind or subject")))

(defun slid-bar-left (form dx)
  "FORM, a BAR-FORM, with DX taken off the x of its bounds and its reserve."
  (destructuring-bind (kind subject bounds reserve active-p) form
    (list kind subject (slid-left bounds dx) (slid-left reserve dx) active-p)))

(test a-frame-plan-draws-the-tiles-its-offset-to-the-right
  ;; target shows d at 658 (camera 329): framed at 100 it is at 758, at -40
  ;; at 618. Every window, container entry and bar moves by the offset.
  (let ((target (show-camera (strip-plan *strip* '(d c)) (camera-at 0))))
    (is (eq target (frame-plan target 0)) "offset 0 was not the plan itself")
    (dolist (offset '(100 -40))
      (let* ((framed (frame-plan target offset)) (dx (- offset)))
        (flet ((moved (form) (slid-left form dx)))
          (is (equal (mapcar (lambda (e) (cons (car e) (moved (cdr e))))
                             (windows-literal target))
                     (windows-literal framed)) "windows at ~D" offset)
          (is (equal (mapcar (lambda (fs) (mapcar #'moved fs))
                             (entry-rects target))
                     (entry-rects framed)) "entries at ~D" offset)
          (is (equal (mapcar (lambda (form) (slid-bar-left form dx)) (bar-forms target))
                     (bar-forms framed)) "bars at ~D" offset))
        (is (equal '(:windows :containers :bars :camera)
                   (differing-slots framed target)) "slots at ~D" offset)))))

(test a-frame-plan-leaves-floats-and-their-titles
  ;; the float z and the tile a each wear a title: at 100 only a and its title
  ;; move
  (let* ((style (barred-style :title-bars t))
         (plan (show-camera (strip-plan *strip* '(d c) style) (camera-at 0)))
         (target (show-floating plan (boxed-floating-list '((z (0 0 1/2 1/2)))) '()))
         (framed (frame-plan target 100)))
    (flet ((bar-of (plan window)
             (find window (plan-bars plan) :key #'bar-subject :test #'eq)))
      (is (equal '(:title :title)
                 (mapcar (lambda (w) (bar-kind (bar-of target w))) '(z a)))
          "fixture: the float and the tile each wear a title bar")
      (is (equal (window-form target 'z) (window-form framed 'z))
          "the frame moved the float")
      (is (equal (bar-form (bar-of target 'z)) (bar-form (bar-of framed 'z)))
          "the frame moved the float's title bar")
      (is (equal (slid-left (window-form target 'a) -100)
                 (window-form framed 'a))
          "the frame did not move the tile 100 right")
      (is (equal (slid-bar-left (bar-form (bar-of target 'a)) -100)
                 (bar-form (bar-of framed 'a)))
          "the frame did not move the tile's title bar 100 right"))))

(test a-frame-plan-records-the-camera-its-tiles-are-seen-from
  ;; target's camera is 329: framing 100 right reads 329 - 100 = 229, framing
  ;; 100 left reads 329 + 100 = 429. A rule plan has no camera, the origin,
  ;; so 100 right reads -100.
  (let ((target (show-camera (strip-plan *strip* '(d c)) (camera-at 0)))
        (rule (strip-plan *strip* '(d c))))
    (is (equalp (camera-at 329) (plan-camera target))
        "fixture: the shown plan's camera is 329")
    (is (null (plan-camera rule)) "fixture: the rule plan has no camera")
    (dolist (row '((100 229) (-100 429)))
      (destructuring-bind (offset x) row
        (is (equalp (camera-at x) (plan-camera (frame-plan target offset)))
            "shown plan at offset ~D" offset)))
    (is (equalp (camera-at -100) (plan-camera (frame-plan rule 100)))
        "rule plan at offset 100")))

;;; minimised children (SL-036)

(defun column-slots (rect count &optional (height (rect-height rect)))
  "COUNT equal columns of RECT, each HEIGHT high from RECT's top: the slots a
rule without the collapses trait gives its children."
  (let ((width (/ (rect-width rect) count)))
    (loop for index below count
          collect (placement (rect (+ (rect-x rect) (* index width))
                                   (rect-y rect) width height)))))

(test a-rule-without-the-trait-gets-a-bar-for-a-minimised-child
  ;; barred-style insets a tile by 8 a side: a strip tile is 20 + 16 = 36 high
  ;; (flat-barred-style: 20), its bar box 20 high and the slot less 16 across.
  ;; The open child keeps its slot through the leaf step.
  (with-rules ((ruled))
    (with-rule-functions
        ((ruled (lambda (children params rect active)
                  (declare (ignore active))
                  (column-slots rect (length children)
                                (getf params :slot-height (rect-height rect))))))
      (flet ((check (form style bars open)
               (let ((plan (evaluated-plan form :style style)))
                 (is (equal bars (bar-forms plan)) "~S: bars" form)
                 (is (equal open (window-form plan 'b)) "~S: open b" form))))
        (check `(,ruled () (:minimised a) b) (barred-style)
               '((:strip a (18 28 44 20) (18 28 44 20) nil)) '(78 28 44 44))
        (check `(,ruled () (:minimised a) b) (flat-barred-style)
               '((:strip a (10 20 60 20) (10 20 60 20) nil)) '(70 20 60 60))
        (check `(,ruled () (:minimised a) b (:minimised c)) (barred-style)
               '((:strip a (18 28 24 20) (18 28 24 20) nil)
                 (:strip c (98 28 24 20) (98 28 24 20) nil)) '(58 28 24 44))
        (check `(,ruled () (:minimised a) b (:minimised c)) (flat-barred-style)
               '((:strip a (10 20 40 20) (10 20 40 20) nil)
                 (:strip c (90 20 40 20) (90 20 40 20) nil)) '(50 20 40 60))
        (check `(,ruled (:slot-height 10) (:minimised a) b) (flat-barred-style)
               '((:strip a (10 20 60 10) (10 20 60 10) nil)) '(70 20 60 10))
        (check `(,ruled (:bar-height 5) (:minimised a) b) (barred-style)
               '((:strip a (18 28 44 5) (18 28 44 5) nil)) '(78 28 44 44))
        ;; its own room: the tile is 20 + 6 high, its insets still 16
        (check `(,ruled (:bar-room 6) (:minimised a) b) (barred-style)
               '((:strip a (18 28 44 10) (18 28 44 10) nil)) '(78 28 44 44)))
      (let* ((plan (evaluated-plan
                    `(,ruled () (:minimised (share-h () a b)) c)
                    :style (flat-barred-style)))
             (inner (child-item (first (container-children (plan-tree plan))))))
        (is (equal (list (list :strip inner '(10 20 60 20) '(10 20 60 20) nil))
                   (bar-forms plan)))
        (is-false (some (lambda (window)
                          (placement-visible-p (plan-placement plan window)))
                        '(a b)))))))

(test a-rule-that-hides-a-minimised-child-still-gets-its-bar
  ;; the rule shows its active child alone; b's slot is hidden, yet the
  ;; evaluator folds it into a 20-high strip at the top of the whole tile
  (with-rules ((ruled))
    (with-rule-functions
        ((ruled (lambda (children params rect active)
                  (declare (ignore params))
                  (mapcar (lambda (child) (placement rect (eq child active)))
                          children))))
      (let ((plan (evaluated-plan `(,ruled () a (:minimised b))
                                  :history '(a) :style (flat-barred-style))))
        (is (equal '((:strip b (10 20 120 20) (10 20 120 20) nil))
                   (bar-forms plan)))
        (is (equal '(10 20 120 60) (window-form plan 'a)))
        (is (equal '(10 40 120 0 :hidden) (window-form plan 'b)))
        (is (equal '(nil :horizontal)
                   (mapcar (lambda (placed)
                             (let ((request (placement-request placed)))
                               (and request (bar-request-orientation request))))
                           (orrery.model::rule-placements
                            (plan-tree plan) *tile* nil (flat-barred-style)))))))))

(test a-rule-without-the-trait-is-given-a-child-when-nothing-is-open
  (with-rules ((spy) (folder :collapses t))
    (let ((seen :never-called))
      (flet ((record (children params rect active)
               (declare (ignore params))
               (setf seen active)
               (column-slots rect (length children)))
             (probe (rule)
               (setf seen :never-called)
               (let* ((tree (tree-of `(,rule () (:minimised a) (:minimised b))))
                      (plan (evaluate tree *tile* '() (make-style))))
                 (values (container-entry-active (first (plan-containers plan)))
                         (first (container-children tree))))))
        (with-rule-functions ((spy #'record) (folder #'record))
          (multiple-value-bind (active first) (probe spy)
            (is (null active) "the entry recorded ~S, not NIL" active)
            (is (eq first seen) "the rule got ~S, not the first child" seen))
          (multiple-value-bind (active first) (probe folder)
            (declare (ignore first))
            (is (null active))
            (is-false (eq :never-called seen) "the rule was not called")
            (is (null seen) "a collapsing rule got ~S, not NIL" seen)))))))

(test a-window-is-suppressed-under-any-minimised-container
  (let ((plan (evaluated-plan
               '(share-h () (:minimised a)
                 (:minimised (share-v () (share-h () b c))) d
                 (tabbed () t1 t2))
               :history '(t1 d g)
               :floating (list (list 'f *float-box* '(:minimised :on))
                               (list 'g *float-box* nil)))))
    (is-false (placement-visible-p (plan-placement plan 't2))
              "fixture: the hidden tab is shown")
    (dolist (row '((a t) (b t) (c t) (d nil) (t2 nil) (t1 nil) (f t) (g nil)))
      (destructuring-bind (window expected) row
        (is (eq expected
                (and (placement-suppressed-p (plan-placement plan window)) t))
            "~S: suppressed ~S" window
            (placement-suppressed-p (plan-placement plan window)))))))

(test a-minimised-window-is-proposed-no-size
  ;; flat-barred-style: bars 20 high, no insets. In *tile* (10 20 120 60),
  ;; share-h gives the two minimised children 20 wide each (cap 120/4 = 30);
  ;; the open o and the tabbed group share the 80 left equally: o 40 wide,
  ;; the group's content 40 high below its 20 bar, showing u. Nothing is
  ;; proposed for m, k (inside a minimised container) or the minimised tab t.
  (let ((plan (evaluated-plan
               '(share-h () (:minimised m) (:minimised (share-v () k)) o
                 (tabbed () (:minimised t) u))
               :style (flat-barred-style))))
    (is-operations '((:propose o 40 60) (:propose u 40 40))
                   (arrange-operations plan))))

(test a-hidden-tab-is-still-proposed-its-size
  ;; tabbed reserves its 20-high bar from *tile* (10 20 120 60), leaving each
  ;; pane (10 40 120 40): b is hidden behind a, yet still proposed that size
  (let ((plan (evaluated-plan '(tabbed () a b) :history '(a)
                              :style (flat-barred-style))))
    (is-false (placement-visible-p (plan-placement plan 'b))
              "fixture: b is not the hidden tab")
    (is-operations '((:propose a 120 40) (:propose b 120 40))
                   (arrange-operations plan))))

(test an-open-tab-shows-before-a-minimised-group
  ;; empty history: a minimised group, or an open group whose windows are all
  ;; minimised, must not hide an open tab. With only such a group and a
  ;; minimised tab left, the group is active; with all minimised, none is.
  (dolist (rule '(tabbed accordion))
    (loop for (children history index)
            in '((((:minimised (share-h () a)) b) () 1)
                 (((share-h () (:minimised a)) b) () 1)
                 (((share-h () (:minimised a)) (:minimised b)) () 0)
                 (((:minimised b) (share-h () (:minimised a))) () 1)
                 (((:minimised a) (:minimised b)) () nil)
                 (((share-h () (:minimised a) c) b) (b) 1)
                 ((c (share-h () (:minimised a) b)) (b) 1))
          for plan = (evaluated-plan `(,rule () ,@children) :history history
                                     :style (flat-barred-style))
          for active = (container-entry-active (first (plan-containers plan)))
          do (is (eql index (position active (container-children (plan-tree plan))))
                 "~S ~S, history ~S: active ~S" rule children history active)
             (when (and (eql 1 index) (placement-visible-p (plan-placement plan 'a)))
               (fail "~S ~S shows the minimised a" rule children)))))

(test a-tree-with-nothing-open-evaluates
  ;; every window minimised, by its own mark or its container's: every built-in
  ;; rule at the root still evaluates, with nothing shown or active
  (dolist (rule '(share-h share-v run-h master-stack accordion tabbed overlay))
    (dolist (form (list `(,rule () (:minimised a)
                                (:minimised (share-h () (:minimised b)
                                                      (:minimised c))))
                        `(,rule () (:minimised (share-h () a b c)))))
      (let* ((plan (evaluated-plan form :style (barred-style)))
             (windows (mapcar #'cdr (plan-windows plan))))
        (is-true windows "fixture: ~S holds no window" form)
        (is-false (some #'placement-visible-p windows) "~S shows a window" form)
        (is-true (every #'placement-suppressed-p windows) "~S unsuppressed" form)
        (is (null (container-entry-active (first (plan-containers plan))))
            "~S has an active child" form)
        (is (null (orrery.model::active-leaf (plan-tree plan) plan)))
        (is (null (active-occurrence plan)))
        (is (null (arrange-operations plan)) "~S proposes a size" form)
        (is (plan-p (show-zoom plan #'no-requests *output-rect*)))
        (is (plan-p (show-camera plan (camera-at 0))))
        (is (listp (render-operations plan nil (sizes-of))))
        (is (listp (plan-literal plan))))))
  (let ((marked (evaluated-plan '(share-h () (share-v () (:minimised a)
                                                      (:minimised b)) c)
                               :style (flat-barred-style)))
        (before (evaluated-plan '(share-h () (share-v () a b) c)
                                :style (flat-barred-style))))
    (is (equal (window-form before 'c) (window-form marked 'c))
        "a group whose windows are all minimised lost its space")))

(test with-no-open-tile-the-active-occurrence-is-the-topmost-open-float
  ;; no open tile; floats stack in stored order with no history, so g is
  ;; topmost: shading g leaves f, the topmost open float; shading both leaves nil
  (flet ((active (floats)
           (active-occurrence
            (evaluated-plan '(share-h () (:minimised t)) :floating floats))))
    (is (eq 'f (child-item
                (active (list (list 'f *float-box* nil)
                              (list 'g *float-box* '(:minimised :on)))))))
    (is (eq 'g (child-item (active (list (list 'f *float-box* nil)
                                         (list 'g *float-box* nil))))))
    (is (null (active (list (list 'f *float-box* '(:minimised :on))
                            (list 'g *float-box* '(:minimised :on))))))))

;;; A tabbed or overlay container with nothing open folds (IMP-187)

(test a-stacked-group-with-nothing-open-is-laid-out-as-a-minimised-one
  ;; the same plan but for the mark, and the sibling has the space
  (dolist (rule '(tabbed overlay))
    (loop for (parent orientation) in '((share-h :vertical) (share-v :horizontal)
                                        (master-stack :horizontal)
                                        (accordion :horizontal) (run-h :vertical))
          do (flet ((plan (marked-p)
                      (let ((group `(,rule () (:minimised a) (:minimised b))))
                        (evaluated-plan `(,parent () ,(if marked-p
                                                          `(:minimised ,group)
                                                          group)
                                                  c)
                                        :history '(c) :style (flat-barred-style)
                                        :area *wide-area*))))
               (let* ((folded (plan nil))
                      (marked (plan t))
                      (bar (find-if #'bar-minimised-p (plan-bars folded))))
                 (is (equal (window-form marked 'c) (window-form folded 'c))
                     "~S in ~S keeps its space" rule parent)
                 (is (eq :strip (and bar (bar-kind bar))) "~S in ~S" rule parent)
                 (is (eq orientation (and bar (bar-orientation bar)))
                     "~S in ~S" rule parent)
                 (is (notany (lambda (bar) (eq :tab (bar-kind bar))) (plan-bars folded))
                     "~S in ~S still shows tabs" rule parent))))))

(test a-tabbed-root-with-nothing-open-keeps-its-tab-bar
  (is (equal '(:tab)
             (mapcar #'bar-kind
                     (plan-bars (evaluated-plan '(tabbed () (:minimised a) (:minimised b))
                                                :style (flat-barred-style)))))))

;; The leaf insets are negative where boxes share a border: 3 pixels come back in
;; the inset box of a tile that has none.
(test a-bar-of-height-0-is-not-drawn-from-a-shared-border
  (with-rules ((ruled))
    (with-rule-functions
        ((ruled (lambda (children params rect active)
                  (declare (ignore params active))
                  (column-slots rect (length children)))))
      (dolist (rule (list 'share-h 'share-v 'run-h ruled))
        (let ((plan (evaluated-plan `(,rule () (:minimised a) b)
                                    :floating (floats-in-box '(f :minimised :on))
                                    :style (flat-barred-style
                                            :bar-height 0 :inner-border '(:width 3)))))
          (is (null (bar-forms plan)) "~S: ~S" rule (bar-forms plan)))))))

(test a-bar-with-no-room-left-is-not-drawn
  ;; barred-style's room around a bar is 16 (8 either side); five minimised
  ;; children share *tile*'s 60 rows, 12 each, less than that room: no strip
  (let ((plan (evaluated-plan
               '(share-v () (:minimised a) (:minimised b) (:minimised c)
                 (:minimised d) (:minimised e))
               :style (barred-style)))
        (flat (evaluated-plan '(share-v () (:minimised a) (:minimised b))
                              :style (barred-style :bar-height 0))))
    (is (null (plan-bars plan)) "a strip was drawn with less than its room")
    (is-false (some #'placement-visible-p (mapcar #'cdr (plan-windows plan))))
    (is (null (plan-bars flat)) "a bar was drawn with bar height 0")
    (is (plan-p (evaluated-plan '(share-h () (:minimised a) b)
                                :style (flat-barred-style
                                        :bar-height 2 :inner-border '(:width 3))))
        "a bar thinner than the border it shares")
    (is-false (some #'placement-visible-p (mapcar #'cdr (plan-windows flat))))))

;;; SL-040: evaluate-shown, shown-plan, floated-box

(test evaluate-shown-is-show-floating-of-show-camera-of-evaluate
  (let* ((tree (stamped '(share-h () a b)))
         (floating (boxed-floating-list '((f (1/4 1/4 1/2 1/2)))))
         (area (rect 0 0 200 100))
         (history '(a))
         (style (barred-style))
         (camera (origin-camera))
         (stacking '(a b f))
         (expected (show-floating
                    (show-camera (evaluate tree area history style) camera)
                    floating stacking))
         (shown (evaluate-shown
                 (make-plan-inputs :tree tree :floating floating :area area
                                   :history history :style style :camera camera
                                   :stacking stacking))))
    (is (equal (plan-literal expected) (plan-literal shown)))
    (is (eq style (plan-style shown)))
    (is (equalp area (plan-area shown)))
    (is (equal history (plan-history shown)))
    (is (equal stacking (plan-stacking shown)))))

(test shown-plan-with-no-zoom-equals-evaluate-shown
  (let ((inputs (make-plan-inputs :tree (stamped '(share-h () a b)) :area (rect 0 0 100 50)
                                  :history '(a) :style (test-style) :stacking '(a b))))
    (is (equal (plan-literal (evaluate-shown inputs))
               (plan-literal (shown-plan inputs))))))

(test shown-plan-with-a-requested-zoom-shows-it
  (flet ((shown (&rest owns-p)
           (shown-plan (make-plan-inputs
                        :tree (stamped '(share-h () a b)) :area *wide-area*
                        :history '(a) :style (padded-style) :stacking '(a)
                        :zoom (apply #'make-zoom-inputs (requesting '(a . :maximized))
                                     *output-rect* owns-p)))))
    (let ((shown (shown)))
      (is (eq :maximized (plan-zoom-of shown 'a)))
      (is-true (placement-visible-p (plan-placement shown 'a)))
      (is-false (placement-visible-p (plan-placement shown 'b))))
    (is (null (plan-zooms (shown (lambda (window) (not (eq window 'a))))))
        "a window not owned showed a zoom")))

(test shown-plan-of-a-cells-collections-equals-the-plan-replan-stores
  (let* ((cell (cell-with-floats '(share-h () a b)
                                 '((f (1/4 1/4 1/2 1/2)))))
         (inputs (cell-inputs cell (rect 0 0 200 100) :history '(a) :style (test-style)
                                                      :stacking '(a b f)))
         (expected (shown-plan inputs))
         (stored (replan cell inputs)))
    (is (eq stored (cell-plan cell)) "replan did not store what it answered")
    (is (equal (plan-literal expected) (plan-literal stored)))
    (is (equalp (plan-camera expected) (plan-camera stored)))
    (is-true (plan-current-p stored inputs)
             "the stored plan is not of the cell's collections")
    (is (equalp (plan-camera stored) (cell-camera cell)))))

(test floated-box-prefers-a-sole-windows-remembered-box
  (let* ((plan (evaluated-plan '(share-h () a b)
                               :area (rect 0 0 100 50)
                               :style (bare-float-style)))
         (remembered (rect 1/8 1/8 1/3 1/3)))
    (is (eq remembered (floated-box plan '(a) remembered)))
    (is (eq remembered (floated-box nil '(a) remembered))
        "the plan was read though the remembered box answered")))

(test floated-box-lifts-a-sole-window-without-a-remembered-box-and-a-run
  (let* ((plan (evaluated-plan '(share-h () a b)
                               :area (rect 0 0 100 50)
                               :style (bare-float-style)))
         (remembered (rect 1/8 1/8 1/3 1/3))
         (sole (lifted-run-box plan '(a)))
         (run (lifted-run-box plan '(a b))))
    (is-true sole "fixture: a has no lifted box")
    (is-true run "fixture: a and b have no lifted box")
    (is (equalp sole (floated-box plan '(a) nil)))
    (is (equalp run (floated-box plan '(a b) remembered))
        "a run took the remembered box")
    (is (equalp run (floated-box plan '(a b) nil)))))

;;; Classifications and subject styles (SL-056)

(def-suite* classified-plans :in :unit)

(defun subjects (plan)
  "The subjects PLAN gives a style of their own."
  (mapcar #'first (plan-subject-styles plan)))

(defun changes-of (plan subject)
  "The changes SUBJECT-STYLE answers for SUBJECT in PLAN."
  (nth-value 1 (subject-style plan subject)))

(defun same-subjects-p (expected plan)
  "True when the subjects of PLAN are those of EXPECTED, in any order."
  (and (= (length expected) (length (subjects plan)))
       (null (set-difference expected (subjects plan)))))

(test a-classified-window-takes-its-entries-in-list-order
  (let ((both (records '(a ("state" "blocked") ("kind" "agent"))))
        (blocked '((state "blocked") :bar-focused (1 2)))
        (agent '((kind "agent") :bar-focused (3 4)))
        (again '((state "blocked") :bar-focused (5 6))))
    (flet ((bar (&rest entries)
             (let ((plan (classified-shown-plan '(share-h () a) both
                                                (classified-style entries))))
               (multiple-value-bind (style changes) (subject-style plan 'a)
                 (is (equal (style-bar-focused style) (getf changes :bar-focused)))
                 (style-bar-focused style)))))
      (is (equal '(3 4) (bar blocked agent)))
      (is (equal '(1 2) (bar agent blocked)))
      (is (equal '(5 6) (bar blocked agent again))
          "entries of one classification are not one entry")))
  ;; leaf by leaf, each entry setting one side of one border
  (let ((plan (classified-shown-plan
               '(share-h () a) (records '(a ("state" "blocked") ("kind" "agent")))
               (classified-style '(((state "blocked") :inner-border (:focused 1))
                                   ((kind "agent") :inner-border (:unfocused 2)))))))
    (let ((border (style-inner-border (subject-style plan 'a))))
      (is (equal '(1 2 3) (list (ring-focused border) (ring-unfocused border)
                                (ring-width border)))))))

(test a-subject-style-differs-from-the-plans-in-colours-only
  (let* ((style (classified-style
                 '(((state "blocked")
                    :bar-focused (101 102) :bar-active (103 104)
                    :bar-inactive (105 106) :bar-minimised (107 108)
                    :tab-focused (109 110) :tab-active (111 112)
                    :tab-inactive (113 114)
                    :inner-border (:focused 115 :unfocused 116)
                    :outer-border (:focused 117 :unfocused 118)
                    :rings ((:focused 119 :unfocused 120) (:focused 121 :unfocused 122))
                    :float-shadow 123))))
         (plan (classified-shown-plan '(share-h () a)
                                      (records '(a ("state" "blocked"))) style))
         (own (subject-style plan 'a))
         (coloured '("BAR-FOCUSED" "BAR-ACTIVE" "BAR-INACTIVE" "BAR-MINIMISED"
                     "TAB-FOCUSED" "TAB-ACTIVE" "TAB-INACTIVE" "INNER-BORDER"
                     "OUTER-BORDER" "RINGS" "FLOAT-SHADOW")))
    (is (eq style (plan-style plan)))
    (dolist (slot (sb-mop:class-slots (class-of style)))
      (let ((name (sb-mop:slot-definition-name slot)))
        (if (member (symbol-name name) coloured :test #'string=)
            (is-false (equalp (slot-value style name) (slot-value own name))
                      "fixture: ~A was not recoloured" name)
            (is (equalp (slot-value style name) (slot-value own name))
                "~A differs" name))))
    (flet ((sizes (style)
             (list (mapcar (lambda (ring) (list (ring-width ring) (ring-reserved-p ring)))
                           (list* (style-inner-border style) (style-outer-border style)
                                  (style-rings style)))
                   (first (style-float-shadow style)))))
      (is (equal (sizes style) (sizes own))))))

(test a-rising-entry-colours-every-container-above-its-window
  (let ((entries '(((state "blocked") :rises t :bar-focused (1 2))))
        (blocked (records '(c ("state" "blocked")))))
    ;; two containers deep, and hidden behind a tab
    (let* ((tree (stamped '(share-h () a (share-v () b (tabbed () c d)) (share-v () e f))))
           (plan (classified-shown-plan tree blocked (classified-style entries)
                                        :history '(d))))
      (is-false (placement-visible-p (plan-placement plan 'c)) "fixture: c is shown")
      (is (same-subjects-p (list 'c (item-at tree 1 1) (item-at tree 1) tree) plan))
      (is (equal '(:bar-focused (1 2)) (changes-of plan tree))))
    ;; in a float that is a container: the tiled root is above nothing of it
    (let* ((tree (stamped '(share-h () a b)))
           (plan (classified-shown-plan
                  tree blocked (classified-style entries)
                  :floating (boxed-floating-list '(((share-v () c d) (0 0 1/2 1/2))))))
           (float (child-item (first (plan-floating plan)))))
      (is (same-subjects-p (list 'c float) plan)))
    ;; through an embed
    (let* ((tree (shown-tree (stamped (list 'share-h nil 'a (embed :k)))
                             '(a)
                             (constantly (stamped '(share-v () c d)
                                                  (counting-minter)))))
           (plan (classified-shown-plan tree blocked (classified-style entries)))
           (embedded (item-at tree 1)))
      (is (typep embedded 'orrery.model::embedded) "fixture: no embedded container")
      (is (same-subjects-p (list 'c embedded tree) plan)))))

(test an-entry-that-does-not-rise-stays-with-its-window
  (dolist (entry '(((state "blocked") :bar-focused (1 2))
                   ((state "blocked") :rises nil :bar-focused (1 2))))
    (let ((plan (classified-shown-plan '(share-h () (share-v () a b))
                                       (records '(a ("state" "blocked")))
                                       (classified-style (list entry)))))
      (is (equal '(a) (subjects plan)) "~S" entry)
      (is (equal '(:bar-focused (1 2)) (changes-of plan 'a)))))
  ;; beside an entry that does rise
  (let* ((tree (stamped '(share-h () a b)))
         (plan (classified-shown-plan
                tree (records '(a ("state" "blocked")))
                (classified-style '(((state "blocked") :bar-focused (1 2))
                                    ((state "blocked") :rises t :bar-active (3 4)))))))
    (is (equal '(:bar-active (3 4)) (changes-of plan tree)))))

(test a-container-takes-the-union-in-list-order
  (let ((entries '(((state "working") :rises t :bar-focused (1 1) :bar-active (2 2))
                   ((state "blocked") :rises t :bar-focused (3 3) :tab-active (4 4))))
        (classified (records '(a ("state" "blocked")) '(b ("state" "working")))))
    (dolist (form '((share-h () a b) (share-h () b a)))
      (let* ((tree (stamped form))
             (plan (classified-shown-plan tree classified (classified-style entries)))
             (changes (changes-of plan tree)))
        (is (equal '((3 3) (2 2) (4 4))
                   (list (getf changes :bar-focused) (getf changes :bar-active)
                         (getf changes :tab-active)))
            "~S" form))))
  ;; the first entry, reached by two windows, is still first
  (let* ((tree (stamped '(share-h () a b c)))
         (plan (classified-shown-plan
                tree (records '(a ("state" "blocked")) '(b ("state" "working"))
                              '(c ("state" "blocked")))
                (classified-style '(((state "blocked") :rises t :bar-focused (1 1))
                                    ((state "working") :rises t :bar-focused (2 2)))))))
    (is (equal '(2 2) (getf (changes-of plan tree) :bar-focused)))))

(test a-container-takes-bar-and-tab-pairs-only
  (let* ((entries '(((state "blocked") :rises t
                     :bar-focused (1 1) :bar-active (2 2) :bar-inactive (3 3)
                     :bar-minimised (4 4) :tab-focused (5 5) :tab-active (6 6)
                     :tab-inactive (7 7) :inner-border (:focused 8)
                     :outer-border (:focused 9) :rings ((:focused 10))
                     :float-shadow 11)))
         (tree (stamped '(share-h () a b)))
         (classified (records '(a ("state" "blocked"))))
         (plan (classified-shown-plan tree classified (classified-style entries))))
    (is (null (set-exclusive-or
               '(:bar-focused :bar-active :bar-inactive :bar-minimised
                 :tab-focused :tab-active :tab-inactive)
               (loop for key in (changes-of plan tree) by #'cddr collect key))))
    (is-true (getf (changes-of plan 'a) :float-shadow) "fixture: the window took less")
    (is (eq (style-inner-border (plan-style plan))
            (style-inner-border (subject-style plan tree))))
    ;; nothing left for a container: no style of its own
    (let ((plan (classified-shown-plan
                 tree classified
                 (classified-style
                  '(((state "blocked") :rises t :inner-border (:focused 8)))))))
      (is (equal '(a) (subjects plan)))
      (multiple-value-bind (style changes) (subject-style plan tree)
        (is (eq (plan-style plan) style))
        (is (null changes))))))

(test a-window-of-another-cell-is-passed-over
  (let ((plan (classified-shown-plan
               '(share-h () a b)
               (records '(z ("state" "blocked")) '(a ("state" "idle")))
               (classified-style '(((state "blocked") :rises t :bar-focused (1 2)))))))
    (is (null (plan-subject-styles plan)))
    (is (eq (plan-style plan) (subject-style plan 'z)))))

(test derived-plans-keep-the-classification-slots
  (let* ((classified (records '(a ("state" "blocked")) '(f ("state" "blocked"))))
         (style (classified-style '(((state "blocked") :rises t :bar-focused (1 2)
                                     :rings ((:focused 3))))))
         (inputs (classified-inputs
                  '(share-h () a b) classified style
                  :floating (boxed-floating-list '((f (1/4 1/4 1/2 1/2))))
                  :history '(a)))
         (plan (shown-plan inputs))
         (zoomed (shown-plan (plan-inputs-with
                              inputs :zoom (make-zoom-inputs
                                            (lambda (window zoom)
                                              (and (eq window 'a) (eq zoom :fullscreen)))
                                            *output-rect*)))))
    (is (same-subjects-p (list 'a 'f (plan-tree plan)) plan))
    (is (eq :fullscreen (plan-zoom-of zoomed 'a)) "fixture: no zoom")
    (is (eq classified (plan-classifications zoomed)))
    (is (equalp (plan-subject-styles plan) (plan-subject-styles zoomed)))
    (loop for (name copy)
            in (list (list "the tiles'" (layer-plan plan :tiled))
                     (list "the floats'" (layer-plan plan :floating))
                     (list "a float's picture"
                           (orrery.model::float-picture
                            plan (child-item (first (plan-floating plan)))))
                     (list "a covered" (orrery.model::plan-without plan '(b)))
                     (list "a frame's" (frame-plan plan 5)))
          do (is-false (eq plan copy) "fixture: ~A plan is no copy" name)
             (is (eq classified (plan-classifications copy)) "~A plan" name)
             (is (eq (plan-subject-styles plan) (plan-subject-styles copy))
                 "~A plan" name)))
  (dolist (bare (list (make-plan) (evaluated-plan '(share-h () a b))))
    (is (null (plan-classifications bare)))
    (is (null (plan-subject-styles bare)))))

(test plan-current-p-ignores-classifications
  (let* ((classified (records '(a ("state" "blocked"))))
         (inputs (classified-inputs '(share-h () a) classified
                                    (classified-style
                                     '(((state "blocked") :bar-focused (1 2))))))
         (plan (shown-plan inputs)))
    (is-true (plan-current-p plan inputs))
    (dolist (other (list '() (records '(a ("state" "idle")))))
      (is-true (plan-current-p plan (plan-inputs-with inputs :classifications other))
               "stale for ~S" other))))
