;;;; The drag value and the resize edits. See design § The drag session and
;;;; § Drag resize.

(in-package #:orrery/tests)

(def-suite* drag-value :in :unit)

;;; Rules written as data in the test

(defmacro with-reserving-rule ((rule axis size-fn) &body body)
  "Run BODY with the symbol RULE bound to a fresh rule that lays out its
children by weight along AXIS, :horizontal or :vertical, after reserving a strip
at the start of that axis, (funcall SIZE-FN rect) pixels deep, of the rect it is
given."
  (let ((reserve (gensym "RESERVE")))
    `(with-rules ((,rule :axis ,axis :reserve ,reserve) (,reserve))
       (with-rule-functions
           ((,rule (lambda (children params rect active)
                     (funcall (ecase ,axis
                                (:horizontal #'share-h)
                                (:vertical #'share-v))
                              children params rect active)))
            (,reserve (lambda (params rect style)
                        (declare (ignore params style))
                        (let ((size (funcall ,size-fn rect)))
                          (ecase ,axis
                            (:horizontal
                             (values (rect (rect-x rect) (rect-y rect)
                                           size (rect-height rect))
                                     (rect (+ (rect-x rect) size) (rect-y rect)
                                           (- (rect-width rect) size)
                                           (rect-height rect))))
                            (:vertical
                             (values (rect (rect-x rect) (rect-y rect)
                                           (rect-width rect) size)
                                     (rect (rect-x rect) (+ (rect-y rect) size)
                                           (rect-width rect)
                                           (- (rect-height rect) size)))))))))
         ,@body))))

(defun focus-wide-rule (children params rect active)
  "A rule laying CHILDREN side by side in RECT, the ACTIVE child three
quarters of the width and each other child a quarter: the layout follows the
focus history."
  (declare (ignore params))
  (loop with x = (rect-x rect)
        for child in children
        for width = (* (rect-width rect) (if (eq child active) 3/4 1/4))
        collect (placement (rect x (rect-y rect) width (rect-height rect)))
        do (incf x width)))

(defun tile-form (plan window)
  "The (x y width height) of WINDOW's tile in PLAN."
  (rect-form (placement-rect (plan-placement plan window))))

;;; Choosing the edges

(defparameter *grid-form*
  '(share-h () l (share-v () t1 (w 3) b1) r)
  "A window, w, with a neighbour on each side. In (0 0 900 600) its tile is
(300 120 300 360): the thirds of x are 400 and 500, of y 240 and 360. Left and
right belong to the outer row, 900 wide, top and bottom to the column, 600
high.")

(defun grid-plan ()
  "The plan of *GRID-FORM* in (0 0 900 600)."
  (evaluated-plan *grid-form* :area (rect 0 0 900 600)))

(defun edges-at (plan window x y)
  "The edge specs of RESIZE-EDGES for WINDOW in PLAN grabbed at (X . Y)."
  (drag-edge-forms (resize-edges plan window (cons x y))))

(test the-grid-fixture-has-the-tile-its-comments-say
  (is (equal '(300 120 300 360) (tile-form (grid-plan) 'w))))

(test each-grid-cell-picks-its-edges
  (loop with plan = (grid-plan)
        for (x y expected) in '((350 180 ((:left 900) (:top 600)))
                                (450 180 ((:top 600)))
                                (550 180 ((:right 900) (:top 600)))
                                (350 300 ((:left 900)))
                                (550 300 ((:right 900)))
                                (350 420 ((:left 900) (:bottom 600)))
                                (450 420 ((:bottom 600)))
                                (550 420 ((:right 900) (:bottom 600))))
        do (is (equal expected (edges-at plan 'w x y)) "at ~D ~D" x y)))

(test the-centre-picks-the-nearest-edge
  (loop with plan = (grid-plan)
        for (x y expected) in '((410 300 ((:left 900)))
                                (490 300 ((:right 900)))
                                (450 250 ((:top 600)))
                                (450 350 ((:bottom 600))))
        do (is (equal expected (edges-at plan 'w x y)) "at ~D ~D" x y)))

(test a-tie-at-the-centre-goes-to-the-first-of-left-right-top-bottom
  (loop with plan = (grid-plan)
        for (x y expected) in '((450 300 ((:left 900)))    ; left = right
                                (420 240 ((:left 900)))    ; left = top
                                (480 240 ((:right 900))))  ; right = top
        do (is (equal expected (edges-at plan 'w x y)) "at ~D ~D" x y)))

(test a-point-on-a-third-s-line-belongs-to-the-later-cell
  (let ((plan (grid-plan)))
    (is (equal '((:top 600)) (edges-at plan 'w 400 180)))
    (is (equal '((:left 900) (:top 600)) (edges-at plan 'w 399 180)))
    (is (equal '((:left 900) (:bottom 600)) (edges-at plan 'w 350 360)))
    (is (equal '((:left 900)) (edges-at plan 'w 350 359)))))

(defun edges-in (form window x y &optional (area (rect 0 0 800 600)))
  "The edge specs of the resize of WINDOW at (X . Y) in the tree of FORM in AREA."
  (edges-at (evaluated-plan form :area area) window x y))

(test a-side-against-the-screen-falls-back-to-the-opposite-edge
  ;; w's left is the screen's edge; no top or bottom is owned in a row, so
  ;; that axis is dropped
  (is (equal '((:right 800)) (edges-in '(share-h () w r) 'w 50 50)))
  (is (equal '((:right 800)) (edges-in '(share-h () w r) 'w 50 550)))
  (is (equal '((:left 800)) (edges-in '(share-h () l w) 'w 750 300)))
  (is (equal '((:bottom 600)) (edges-in '(share-v () w b) 'w 400 50)))
  (is (equal '((:top 600)) (edges-in '(share-v () a w) 'w 400 550))))

(test a-lone-window-has-no-edges
  (is (null (edges-in '(share-h () a) 'a 400 300)))
  (is (null (edges-in '(share-h () (share-v () a)) 'a 10 10))))

(test an-edge-extent-is-the-owner-s-content-not-the-rect
  ;; the owner reserves 100 pixels on its axis: content 900 of 1000
  (with-reserving-rule (rsv :horizontal (constantly 100))
    (is (equal '((:left 900))
               (edges-in (list rsv nil 'a 'b 'c) 'b 550 300 (rect 0 0 1000 600)))))
  (with-reserving-rule (rsv :vertical (constantly 40))
    (is (equal '((:top 560))
               (edges-in (list rsv nil 'a 'b 'c) 'b 500 250 (rect 0 0 1000 600))))
    (is (equal '((:bottom 560))
               (edges-in (list rsv nil 'a 'b 'c) 'a 500 200 (rect 0 0 1000 600)))))
  ;; the same owner without a reserve
  (is (equal '((:left 1000))
             (edges-in '(share-h () a b c) 'b 450 300 (rect 0 0 1000 600)))))

;;; Each step

(defun resized-forms (rule-form window edges dx dy)
  "The tree form of the resize of WINDOW in the tree of RULE-FORM, with EDGES
\(edge extent specs), by the total delta DX DY, under the test's minimum share."
  (with-minimum-share
    (tree-form (resize-tree (grabbed-drag :resize rule-form window '(500 . 300)
                                          :edges edges)
                            dx dy))))

(test a-right-edge-grows-the-window-with-the-pointer-moving-right
  ;; 100 of 1000 pixels is 1/10 of the extent: of three weights, 3/10
  (is (equal '(share-h () a (b 13/10) (c 7/10))
             (resized-forms '(share-h () a b c) 'b '((:right 1000)) 100 0))))

(test a-left-edge-grows-the-window-with-the-pointer-moving-left
  (is (equal '(share-h () (a 7/10) (b 13/10) c)
             (resized-forms '(share-h () a b c) 'b '((:left 1000)) -100 0)))
  (is (equal '(share-h () (a 13/10) (b 7/10) c)
             (resized-forms '(share-h () a b c) 'b '((:left 1000)) 100 0))))

(test a-bottom-edge-follows-dy-and-a-top-edge-follows-minus-dy
  (is (equal '(share-v () a (b 13/10) (c 7/10))
             (resized-forms '(share-v () a b c) 'b '((:bottom 600)) 0 60)))
  (is (equal '(share-v () (a 7/10) (b 13/10) c)
             (resized-forms '(share-v () a b c) 'b '((:top 600)) 0 -60)))
  (is (equal '(share-v () a (b 13/10) (c 7/10))
             (resized-forms '(share-v () a b c) 'b '((:bottom 600)) 500 60))
      "an edge on the vertical axis ignores dx"))

(test a-corner-drag-moves-both-its-edges
  ;; d's right edge is the column's, in the row: 1/10 of 3 weights moves from f
  ;; to the column; its bottom edge is shared with e in the column
  (is (equal '(share-h () a ((share-v () c (d 13/10) (e 7/10)) 13/10) (f 7/10))
             (resized-forms '(share-h () a (share-v () c d e) f) 'd
                            '((:right 1000) (:bottom 600)) 100 60))))

;;; The same pixels, whatever the owner's reserve

(defun divider-after (plan window)
  "The x of the left side of WINDOW's tile in PLAN."
  (first (tile-form plan window)))

(defun resized-plan (tree-form window point dx dy area)
  "The plan, in AREA, of the tree of TREE-FORM after the resize of WINDOW,
grabbed at POINT, by the total delta DX DY."
  (let ((drag (grabbed-drag :resize tree-form window point :area area)))
    (with-minimum-share
      (evaluate (resize-tree drag dx dy) area nil (make-style)))))

(test a-drag-of-n-pixels-moves-the-divider-n-pixels-in-an-owner-with-a-reserve
  ;; a's tile is 100-400 and b's 400-700 under a 100-pixel reserve
  (with-reserving-rule (rsv :horizontal (constantly 100))
    (let ((form (list rsv nil 'a 'b 'c)) (area (rect 0 0 1000 600)))
      (is (= 400 (divider-after (evaluated-plan form :area area) 'b)))
      (is (= 310 (divider-after (resized-plan form 'b '(550 . 300) -90 0 area) 'b)))
      (is (= 490 (divider-after (resized-plan form 'b '(550 . 300) 90 0 area) 'b))))))

(test a-drag-of-n-pixels-moves-the-divider-n-pixels-in-an-owner-without-one
  (let ((form '(share-h () a b c)) (area (rect 0 0 900 600)))
    (is (= 300 (divider-after (evaluated-plan form :area area) 'b)))
    (is (= 210 (divider-after (resized-plan form 'b '(450 . 300) -90 0 area) 'b)))))

(test weight-sharers-are-the-children-that-trade-weight-at-the-edge
  (flet ((sharers (form window edge)
           (mapcar #'child-item
                   (handler-answer #'weight-sharers form window edge))))
    (let ((form '(share-h () a (:minimised b) c)))
      (is (equal '(a b c) (sharers form 'a :left)))
      (is (equal '(a b c) (sharers form 'a :right)))
      (is (null (sharers form 'a :top))))
    (is (null (sharers '(run-h () a b) 'a :right)))
    (with-rules ((plain :axis :horizontal)
                 (custom :axis :horizontal :move-edge 'some-name))
      (is (equal '(a b) (sharers `(,plain () a b) 'a :right)))
      (is (null (sharers `(,custom () a b) 'a :right))))
    (let ((form '(master-stack (:left-max 1) m a b (:minimised c))))
      (is (equal '(b c) (sharers form 'b :top)))
      (is (equal '(b c) (sharers form 'b :bottom)))
      (is (equal '(a) (sharers form 'a :top)))
      (is (null (sharers form 'b :left)))
      (is (null (sharers form 'm :right))))))

(defun check-boundary-follows (form before after grabbed pixels
                               &key (axis :horizontal)
                                 (style (test-style :bar-height 20)))
  "Check that a pointer moving PIXELS along AXIS, with the side of GRABBED that
faces the other window, moves the end of window BEFORE and the start of window
AFTER, the open windows on either side of some bars in FORM, by as many pixels."
  (flet ((boundary (plan)
           (destructuring-bind ((x y width height) (next-x next-y next-width next-height))
               (list (tile-form plan before) (tile-form plan after))
             (declare (ignore next-width next-height))
             (if (eq axis :horizontal)
                 (list (+ x width) next-x)
                 (list (+ y height) next-y)))))
    (with-minimum-share
      (let* ((area (rect 0 0 1000 620))
             (plan (evaluated-plan form :area area :style style))
             (third (if (eq grabbed before) 2 0))
             (point (if (eq axis :horizontal)
                        (grid-point plan grabbed third 1)
                        (grid-point plan grabbed 1 third)))
             (drag (grabbed-drag :resize (plan-tree plan) grabbed point
                                 :area area :style style))
             (moved (if (eq axis :horizontal)
                        (resize-tree drag pixels 0)
                        (resize-tree drag 0 pixels))))
        (is (equal (mapcar (lambda (side) (+ side pixels)) (boundary plan))
                   (boundary (evaluated-plan moved :area area :style style)))
            "~S, ~S grabbed, ~S pixels" form grabbed pixels)))))

(test a-resize-beside-a-bar-follows-the-pointer
  (let ((plan (evaluated-plan '(share-h () a (:minimised b) c)
                              :area (rect 0 0 1000 620)
                              :style (test-style :bar-height 20))))
    (is (equal '((0 0 490 620) (510 0 490 620))
               (list (tile-form plan 'a) (tile-form plan 'c)))
        "fixture: the bar is 20 wide"))
  (check-boundary-follows '(share-h () a (:minimised b) c) 'a 'c 'a 90)
  (check-boundary-follows '(share-h () a (:minimised b) c) 'a 'c 'a -90)
  (check-boundary-follows '(share-h () a (:minimised b) c) 'a 'c 'c -90)
  (check-boundary-follows '(share-h () a (:minimised b) (:minimised d) c) 'a 'c 'a 90)
  (check-boundary-follows '(share-v () a (:minimised b) c) 'a 'c 'a 60 :axis :vertical)
  (check-boundary-follows '(share-v () a (:minimised b) c) 'a 'c 'c -60 :axis :vertical)
  (check-boundary-follows '(run-h (:width 1/2) a (:minimised b) c) 'a 'c 'a 60)
  (check-boundary-follows '(run-h (:width 1/2) a (:minimised b) c) 'a 'c 'c -60)
  ;; a nested container's gap, and so the room around its bars, is not the root's
  (let ((style (test-style :bar-height 20 :inner-gap 4 :nested-gap 10)))
    (check-boundary-follows '(share-h () a (:minimised b) c) 'a 'c 'a 90 :style style)
    (check-boundary-follows '(share-h () x (share-v () a (:minimised b) c)) 'a 'c 'a 60
                            :axis :vertical :style style))
  ;; a rule that knows nothing of bars: b keeps its slot, so the two sides of the
  ;; boundary are the slot apart, and still move together
  (with-rules ((plain :axis :horizontal :style-params 'bar-params))
    (with-rule-functions
        ((plain (lambda (children params rect active)
                  (share-h (mapcar #'opened-child children) params rect active))))
      (check-boundary-follows `(,plain () a ((:minimised b) 2) c) 'a 'c 'a 90)
      (check-boundary-follows `(,plain () a ((:minimised b) 2) c) 'a 'c 'c -90))))

(defparameter *master-stack-resize-moves*
  '(((master-stack () m a (:minimised b) c) a c a 60 :vertical)
    ((master-stack () m a (:minimised b) c) a c c -60 :vertical)
    ((master-stack (:left-max 1) m (:minimised b) a c)
     a c a 60 :vertical)
    ((master-stack (:left-max 2) m a c d (:minimised b))
     a c a 60 :vertical)
    ((master-stack () (:minimised b) m a c) a c a 60 :vertical)
    ((master-stack () m a (:minimised b)) m a m 60 :horizontal)
    ((master-stack (:left-max 1) m (:minimised b) a c)
     m a m 60 :horizontal)
    ((master-stack (:left-max 1) m a c) m c m 60 :horizontal)
    ((master-stack (:left-max 1) m a c) a m a -60 :horizontal)
    ((master-stack () (:minimised b) m a) m a m 60 :horizontal))
  "Each row: (FORM BEFORE AFTER GRABBED PIXELS AXIS) for check-boundary-follows.")

(test a-resize-in-a-side-column-follows-the-pointer
  (let ((plan (evaluated-plan '(master-stack () m a (:minimised b) c)
                              :area (rect 0 0 1000 620)
                              :style (test-style :bar-height 20))))
    (is (equal '((0 0 500 620) (500 0 500 300) (500 320 500 300))
               (list (tile-form plan 'm) (tile-form plan 'a)
                     (tile-form plan 'c)))
        "fixture: the side column's bar is 20 high"))
  (loop for (form before after grabbed pixels axis)
          in *master-stack-resize-moves*
        do (check-boundary-follows form before after grabbed pixels
                                   :axis axis)))

;;; A step is a function of the start tree and the total delta

(defun row-drag ()
  "A resize of b's right edge in a row of three, 1000 wide."
  (grabbed-drag :resize '(share-h () a b c) 'b '(650 . 300)
                :edges '((:right 1000))))

(defun steps-tree-form (drag steps)
  "The form of the tree DRAG holds after STEPS, under the test's minimum share."
  (with-minimum-share
    (tree-form (drag-last-tree (drag-through drag steps)))))

(test the-same-total-delta-gives-the-same-tree-from-any-sequence-of-steps
  (let* ((drag (row-drag))
         (direct (steps-tree-form drag '((100 0)))))
    (is (equal '(share-h () a (b 13/10) (c 7/10)) direct))
    (is (equal direct (steps-tree-form drag '((40 0) (100 0)))))
    (is (equal direct (steps-tree-form drag '((250 0) (-30 0) (100 0)))))
    (is (equal direct (steps-tree-form drag '((0 0) (100 7) (100 0)))) "dy is ignored")))

(test a-drag-past-the-minimum-share-and-back-restores-the-start-tree
  (let* ((drag (row-drag))
         (start (plan-tree (drag-plan drag))))
    ;; c keeps its floor, 1/10 of the extent: b takes 7/30 of 3 weights
    (is (equal '(share-h () a (b 17/10) (c 3/10))
               (steps-tree-form drag '((900 0)))))
    (is (equal (steps-tree-form drag '((100 0)))
               (steps-tree-form drag '((900 0) (100 0)))))
    (is (equal (tree-form start) (steps-tree-form drag '((900 0) (0 0)))))
    (is (equal (id-form start)
               (id-form (drag-last-tree (drag-through drag '((900 0) (0 0)))))))))

;;; A pointer drag resizes a strip's columns

(defparameter *strip-form*
  '(run-h (:width 1/3) (a 1 1/4) b (c 1 1/5))
  "Three bare columns: a and c have their own width, b the root's.")

(defparameter *split-strip-form*
  '(run-h (:width 1/3) (a 1 1/4) ((share-v () b (c 9)) 1 1/2) (d 2 1/5))
  "A strip whose middle column is a split, with b at the test's minimum share.")

(defparameter *split-strip-resized*
  '(run-h (:width 1/3) (a 1 1/4) ((share-v () (b 2) (c 8)) 1 1/2) (d 2 1/5))
  "*SPLIT-STRIP-FORM* after b's bottom edge moves down by 1/10 of the split.")

(defun grid-point (plan window column row)
  "The middle of cell COLUMN, ROW, each 0, 1 or 2, of the 3x3 grid over WINDOW's
tile in PLAN."
  (destructuring-bind (x y width height) (tile-form plan window)
    (cons (+ x (* width (+ column 1/2) 1/3))
          (+ y (* height (+ row 1/2) 1/3)))))

(defun grid-edge-forms (plan window column row)
  "The edge specs of a resize of WINDOW grabbed at its GRID-POINT in PLAN."
  (drag-edge-forms (resize-edges plan window (grid-point plan window column row))))

(test a-strip-column-picks-its-own-edges
  (let ((plan (evaluated-plan *strip-form* :area *wide-area*)))
    (dolist (window '(a b c))
      (dotimes (row 3)
        (is (equal '((:left 1000)) (grid-edge-forms plan window 0 row))
            "~A's left third, row ~D" window row)
        (is (equal '((:right 1000)) (grid-edge-forms plan window 2 row))
            "~A's right third, row ~D" window row)))))

(test a-strip-columns-right-edge-resizes-that-column-alone
  ;; 60 of 1000 pixels is 3/50 of the viewport: of b's 1/3, 59/150
  (with-minimum-share
    (let* ((start (stamped *strip-form*))
           (plan (evaluated-plan start :area *wide-area*))
           (drag (grabbed-drag :resize start 'b (grid-point plan 'b 2 1))))
      (is (equal '((:right 1000)) (drag-edge-forms (drag-edges drag))))
      (is-tree '(run-h (:width 1/3) (a 1 1/4) (b 1 59/150) (c 1 1/5))
               (resize-tree drag 60 0))
      (is-tree '(run-h (:width 1/3) (a 1 1/4) (b 1 1/10) (c 1 1/5))
               (resize-tree drag -300 0))
      (is (eq start (resize-tree drag 0 0)) "zero delta changed the tree"))))

(test a-strip-columns-left-edge-trades-width-with-the-column-before
  ;; 60 of 1000 pixels moves between a's 1/4 and b's 1/3, both staying above
  ;; the floor
  (with-minimum-share
    (flet ((traded (dx)
             (let* ((start (stamped *strip-form*))
                    (plan (evaluated-plan start :area *wide-area*))
                    (drag (grabbed-drag :resize start 'b (grid-point plan 'b 0 1))))
               (is (equal '((:left 1000)) (drag-edge-forms (drag-edges drag))))
               (resize-tree drag dx 0))))
      (is-tree '(run-h (:width 1/3) (a 1 19/100) (b 1 59/150) (c 1 1/5))
               (traded -60))
      (is-tree '(run-h (:width 1/3) (a 1 31/100) (b 1 41/150) (c 1 1/5))
               (traded 60)))))

(test a-strips-first-column-left-edge-is-a-no-op
  ;; the first column claims its left edge and keeps it where it is
  (let* ((start (stamped *strip-form*))
         (plan (evaluated-plan start :area *wide-area*))
         (drag (grabbed-drag :resize start 'a (grid-point plan 'a 0 1))))
    (is (equal '((:left 1000)) (drag-edge-forms (drag-edges drag))))
    (is (eq start (resize-tree drag -60 0)))
    (is (eq start (resize-tree drag 60 0)))))

(test a-strip-column-drag-is-a-function-of-the-total-delta
  (with-minimum-share
    (let* ((start (stamped *strip-form*))
           (plan (evaluated-plan start :area *wide-area*))
           (drag (grabbed-drag :resize start 'b (grid-point plan 'b 2 1)))
           (direct (tree-form (resize-tree drag 60 0))))
      (is (equal direct (steps-tree-form drag '((60 0)))))
      (is (equal direct (steps-tree-form drag '((250 0) (60 0)))))
      (is (equal (tree-form start) (steps-tree-form drag '((60 0) (0 0))))))))

(test a-split-in-a-strip-keeps-the-edges-it-faces
  ;; b and c are the windows of the middle column's split: their divider is the
  ;; split's, and the column's sides are the strip's
  (let* ((start (stamped *split-strip-form*))
         (plan (evaluated-plan start :area *wide-area*)))
    (is (equal '((:left 1000) (:top 600)) (grid-edge-forms plan 'c 0 0)))
    (is (equal '((:right 1000) (:bottom 600)) (grid-edge-forms plan 'b 2 2)))
    (is (equal '((:bottom 600)) (grid-edge-forms plan 'b 1 2)))
    (is (equal '((:top 600)) (grid-edge-forms plan 'c 1 0)))))

(test a-split-in-a-strip-moves-alone-from-its-own-edges
  (let* ((start (stamped *split-strip-form*))
         (plan (evaluated-plan start :area *wide-area*)))
    (with-minimum-share
      (let* ((drag (grabbed-drag :resize start 'b (grid-point plan 'b 1 2)))
             (moved (resize-tree drag 60 60)))
        (is-tree *split-strip-resized* moved)
        (is (eql (container-id start) (container-id moved)))
        (dolist (window '(a d))
          (is (eq (tree-child start window) (tree-child moved window))
              "the column of ~A was rebuilt" window))
        (is (eq start (resize-tree drag 60 0)) "dx moved something")
        (is (eq start (resize-tree drag 0 -60)) "b shrank below the floor")))))

(test a-corner-of-a-split-column-drag-moves-the-split-and-the-column
  ;; the split column's right edge grows it by 60 of 1000 pixels: 1/2 to 14/25
  (with-minimum-share
    (let* ((start (stamped *split-strip-form*))
           (plan (evaluated-plan start :area *wide-area*))
           (drag (grabbed-drag :resize start 'b (grid-point plan 'b 2 2))))
      (is-tree '(run-h (:width 1/3) (a 1 1/4)
                       ((share-v () (b 2) (c 8)) 1 14/25)
                       (d 2 1/5))
               (resize-tree drag 60 60)))))

(test a-row-in-a-column-of-a-strip-keeps-the-edges-it-faces
  ;; the row's divider is the row's; the column's sides are the strip's, and
  ;; the row is 500 wide, the viewport 1000
  (let ((plan (evaluated-plan '(run-h (:width 1/3) (a 1 1/3) ((share-h () b c) 1 1/2))
                              :area *wide-area*)))
    (is (equal '((:left 1000)) (grid-edge-forms plan 'b 0 1)))
    (is (equal '((:right 500)) (grid-edge-forms plan 'b 2 1)))
    (is (equal '((:left 500)) (grid-edge-forms plan 'c 0 1)))
    (is (equal '((:right 1000)) (grid-edge-forms plan 'c 2 1)))))

;;; A corner under a reserve that couples its edges

(test a-corner-drag-under-a-coupling-reserve-is-a-function-of-the-total-delta
  (with-reserving-rule (col :vertical (lambda (rect) (floor (rect-width rect) 10)))
    (flet ((grab ()
             (grabbed-drag :resize (list 'share-h nil (list col nil 'w 'b) 'r)
                           'w '(480 . 300))))
      (let* ((drag (grab))
             (start (plan-tree (drag-plan drag))))
        (is (equal '((:right 1000) (:bottom 550))
                   (drag-edge-forms (drag-edges drag)))
            "the bottom edge divides by the content under the reserve")
        (with-minimum-share
          ;; zero delta is the start tree exactly
          (is (equal (tree-form start) (tree-form (resize-tree drag 0 0))))
          (is (equal (id-form start) (id-form (resize-tree drag 0 0))))
          ;; a function of the start tree and the total delta alone
          (let ((direct (tree-form (resize-tree drag 100 40))))
            (is (not (equal direct (tree-form start))))
            (is (equal direct (tree-form (resize-tree (grab) 100 40))))
            (is (equal direct (steps-tree-form drag '((60 10) (100 40)))))
            (is (equal direct (steps-tree-form drag '((100 40) (250 -20) (100 40)))))
            (is (equal (tree-form start)
                       (steps-tree-form drag '((100 40) (0 0)))))))))))

;;; Liveness

(defun row-drag-of (kind &key history floating)
  "A drag of KIND on a in a row of a and b, with HISTORY and FLOATING."
  (grabbed-drag kind '(share-h () a b) 'a '(100 . 100)
                :history history :floating floating))

(test a-drag-is-live-under-the-premises-it-was-made-in
  (is-true (drag-live-under (row-drag-of :resize)))
  (is-true (drag-live-under (row-drag-of :swap))))

(test a-drag-is-not-live-in-another-cell
  (is-false (drag-live-under (row-drag-of :resize) :cell :another-cell)))

(test a-drag-is-not-live-once-another-edit-replaced-the-tree
  (let ((drag (row-drag-of :resize)))
    (is-false (drag-live-under drag :tree (stamped '(share-h () a b))))
    (is-true (drag-live-under (drag-wrote drag (stamped '(share-h () a b))))
             "the tree the drag itself wrote is live")))

(test a-drag-is-not-live-when-the-area-or-style-changed
  (let ((drag (row-drag-of :resize)))
    (is-false (drag-live-under drag :area (rect 0 0 999 600)))
    (is-true (drag-live-under drag :area (rect 0 0 1000 600))
             "an equal area, freshly made, is the same area")
    (is-false (drag-live-under drag :style (test-style :inner-gap 3)))))

(test a-moved-camera-ends-a-swap-and-leaves-a-resize-live
  ;; the drag's plan records no camera (it was never shown by SHOW-CAMERA)
  (is-false (drag-live-under (row-drag-of :swap) :camera (camera-at 1)))
  (is-true (drag-live-under (row-drag-of :resize) :camera (camera-at 1))))

(test a-drag-is-not-live-while-locked-or-once-its-window-closed
  (let ((drag (row-drag-of :swap)))
    (is-false (drag-live-under drag :locked-p t))
    (is-false (drag-live-under drag :window-closed-p t))))

(test a-drag-is-not-live-when-its-window-left-the-tree
  (let ((drag (drag-wrote (row-drag-of :resize) (stamped '(share-h () b c)))))
    (is-false (drag-live-under drag))))

(test a-swap-ends-when-the-focus-history-reveals-another-tab
  (let* ((drag (grabbed-drag :swap '(tabbed () a b) 'a '(100 . 100)
                             :history '(a)))
         (revealed (evaluated-plan (plan-tree (drag-plan drag)) :history '(b))))
    (is-false (placement-visible-p (plan-placement (drag-plan drag) 'b)))
    (is-true (placement-visible-p (plan-placement revealed 'b)))
    (is-false (drag-live-under drag :history '(b)))
    (is-true (drag-live-under drag :history (list 'a))
             "an equal history, freshly made, is the same history")))

(test a-resize-ends-when-the-focus-history-resizes-its-owner
  (with-rules ((wide))
    (with-rule-functions ((wide #'focus-wide-rule))
      (let* ((form (list wide nil '(share-h () a b) 'c))
             (drag (grabbed-drag :resize form 'a '(100 . 100) :history '(a)))
             (refocused (evaluated-plan (plan-tree (drag-plan drag))
                                        :history '(c))))
        (is-true (drag-edges drag) "the grab picked an owned edge")
        (is (not (equal (tile-form (drag-plan drag) 'a)
                        (tile-form refocused 'a)))
            "the history alone resizes the owner of the edge")
        (is-false (drag-live-under drag :history '(c)))
        (is-true (drag-live-under drag :history (list 'a)))))))

(test a-tile-drag-outlives-a-history-that-differs-by-floats
  ;; f floats; z is in no layer of the cell, as a window no cell holds any more.
  (dolist (kind '(:resize :swap))
    (let ((drag (row-drag-of kind :history '(a b) :floating *middle-float*)))
      (dolist (history '((f a b) (a f b) (a b f) (z a b) (a z b)))
        (is-true (drag-live-under drag :history history)
                 "~A ended on history ~S" kind history)))
    (is-true (drag-live-under (row-drag-of kind :history '(f a z b)
                                                :floating *middle-float*)
                              :history '(a b))
             "~A ended when the windows that are no tiles left its history" kind)))

(test a-tile-drag-outlives-a-change-of-the-floats-stacking
  ;; the plan's stacking is not its history: s is shaded, and only the one has it
  (dolist (kind '(:resize :swap))
    (let ((drag (grabbed-drag kind '(share-h () a b) 'a *grab-point*
                              :history '(f g a b) :stacking '(f s g a b)
                              :floating (floats-in-box 'f 'g '(s :minimised :on)))))
      (dolist (history '((f g a b) (g f a b)))
        (is-true (drag-live-under drag :history history)
                 "~A ended on history ~S" kind history)))))

(test a-drag-ends-when-a-tile-enters-or-leaves-its-history
  (loop for (grabbed . later) in '(((a b) (b a) (a) (b) (a f) (f b a))
                                   ((a) (a b) (f a b)))
        do (dolist (kind '(:resize :swap))
             (dolist (history later)
               (is-false (drag-live-under (row-drag-of kind :history grabbed
                                                            :floating *middle-float*)
                                          :history history)
                         "~A from ~S stayed live on ~S" kind grabbed history)))))

(test a-drag-ends-when-its-cell-no-longer-owns-the-window
  (let* ((plan (drag-plan (row-drag-of :swap :floating *middle-float*)))
         (windows (mapcar #'car (plan-windows plan))))
    (loop for (kind window) in '((:resize a) (:swap a) (:move f) (:grow f))
          for drag = (make-drag :kind kind :cell :cell :window window
                                :start '(100 . 100) :plan plan)
          do (is-true (drag-live-under drag :owned (list window))
                      "~A ended though its window is owned" kind)
             (is-false (drag-live-under drag :owned (remove window windows))
                       "~A stayed live though its window is not owned" kind))))

(test a-move-of-a-window-in-a-floating-container-lives-while-its-float-holds-it-in-its-shade
  (flet ((floating (form &rest marks)
           (boxed-floating-list (list (list form *float-box* marks)))))
    (let* ((held (floating '(share-h () f g)))
           (drag (make-drag :kind :move :cell :cell :window 'f :start '(100 . 100)
                            :past-threshold-p nil
                            :plan (make-plan :floating held))))
      (is-true (drag-live-under drag :floating held :owned '(f)))
      (is-true (drag-live-under drag :floating (floating '(share-h () g f)) :owned '(f)))
      (is-false (drag-live-under drag :floating (floating '(share-h () g h)) :owned '(f)))
      (is-false (drag-live-under drag :floating (floating '(share-h () f g) :minimised :on)
                                      :owned '(f))
                "its float was folded since the grab"))))

;;; Resizing inside a floating container (RFC-003, drag-resize): an inner edge
;;; resizes the children, an outer edge the box.

(defparameter *floating-pair* '(((share-h () f g) (1/4 1/4 1/2 1/2)))
  "f and g side by side in one float over (250 150 500 300) of *WIDE-AREA*: f's
tile is (250 150 250 300), g's (500 150 250 300).")

(defun floating-pair-plan ()
  "The plan of a tiled a beside b under *FLOATING-PAIR*."
  (evaluated-plan '(share-h () a b) :area *wide-area* :floating *floating-pair*))

(defun grow-edge-forms (plan window column row)
  "What a resize of WINDOW, floating in PLAN, grabbed at the GRID-POINT COLUMN, ROW
moves: an (edge extent) spec for an inner edge, a bare side for the box's."
  (mapcar (lambda (edge)
            (if (drag-edge-p edge)
                (list (drag-edge-edge edge) (drag-edge-extent edge))
                edge))
          (grow-edges plan window (grid-point plan window column row))))

(test the-floating-pair-fixture-has-the-tiles-its-comment-says
  (let ((plan (floating-pair-plan)))
    (is (equal '(250 150 250 300) (tile-form plan 'f)))
    (is (equal '(500 150 250 300) (tile-form plan 'g)))))

(test a-resize-in-a-floating-container-takes-inner-edges-and-the-box-s-sides
  (loop with plan = (floating-pair-plan)
        for (window column row expected) in '((f 2 1 ((:right 500)))
                                              (f 0 1 (:left))
                                              (f 2 0 ((:right 500) :top))
                                              (g 0 2 ((:left 500) :bottom))
                                              (g 2 1 (:right)))
        do (is (equal expected (grow-edge-forms plan window column row))
               "~A at ~D, ~D" window column row)))

(test a-resize-of-a-plain-float-takes-the-box-s-sides
  (let ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                :floating *middle-float*)))
    (is (equal '(:right) (grow-edge-forms plan 'f 2 1)))))

(test a-grow-of-inner-edges-lives-while-its-float-holds-the-tree-it-last-wrote
  (let* ((plan (floating-pair-plan))
         (drag (make-drag :kind :grow :cell :cell :window 'f :start '(450 . 300)
                          :plan plan :edges (grow-edges plan 'f '(450 . 300))))
         (other (boxed-floating-list '(((share-h () f g h) (1/4 1/4 1/2 1/2))))))
    (is (eq (child-item (first (plan-floating plan))) (drag-last-tree drag))
        "a grow starts from its float's tree")
    (is-true (drag-live-under drag))
    (is-false (drag-live-under drag :floating other :owned '(f g h))
              "its float's tree was edited by something else")
    (is-true (drag-live-under (make-drag :kind :grow :cell :cell :window 'f
                                         :start '(260 . 300) :plan plan
                                         :edges '(:left))
                              :floating other :owned '(f g h))
             "a grow of the box alone reads no tree")))

(test tile-drag-p-is-true-for-a-swap-and-a-resize-only
  (loop for (kind tile-p) in '((:swap t) (:resize t) (:move nil) (:grow nil))
        do (is (eq tile-p (tile-drag-p (make-drag :kind kind :plan (make-plan))))
               "~S" kind)))

(test a-tile-of-a-moving-strip-starts-no-drag
  "A swap or a resize of the tile a, at its right edge, is refused just when MOVING-P. A
float's move and its grow are the same either way."
  (let ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                :floating *middle-float*)))
    (flet ((site (window request moving-p)
             (multiple-value-list
              (orrery.wm::site-drag plan window *grab-point* request moving-p))))
      (loop for (window request kind tile-p) in '((a :swap :swap t) (a :resize :resize t)
                                                  (f :swap :move nil) (f :resize :grow nil))
            for at-rest = (site window request nil)
            do (is (eq kind (first at-rest)) "~S of ~S" request window)
               (is (equalp (if tile-p '(nil) at-rest) (site window request t))
                   "~S of ~S while its strip moves" request window)))))

;;; Updates return new values

(test moving-a-drag-sets-its-point-to-the-start-plus-the-latest-delta
  (let* ((drag (row-drag-of :swap))
         (moved (drag-moved drag 5 -3)))
    (is (equal '(105 . 97) (drag-point moved)))
    (is (equal '(100 . 100) (drag-point drag)) "the original is unchanged")
    (is (equal '(107 . 93) (drag-point (drag-moved moved 7 -7)))
        "a delta is the total since the grab, not an increment")
    (is (equal '(100 . 100) (drag-start moved)))
    (is (eq (drag-plan drag) (drag-plan moved)))
    (is (eq (drag-window drag) (drag-window moved)))))

(test a-drag-starts-with-the-plan-s-tree-as-its-last-and-the-start-as-its-point
  (let ((drag (row-drag-of :resize)))
    (is (eq (plan-tree (drag-plan drag)) (drag-last-tree drag)))
    (is (equal (drag-start drag) (drag-point drag)))
    (is (eq :resize (drag-kind drag)))
    (is (eq :cell (drag-cell drag)))
    (is (eq 'a (drag-window drag)))))

(test writing-a-tree-records-it-as-the-last-without-changing-the-original
  (let* ((drag (row-drag-of :resize))
         (tree (stamped '(share-h () a (b 2))))
         (wrote (drag-wrote drag tree)))
    (is (eq tree (drag-last-tree wrote)))
    (is (eq (plan-tree (drag-plan drag)) (drag-last-tree drag)))
    (is (eq (drag-plan drag) (drag-plan wrote)))
    (is (equal (drag-edges drag) (drag-edges wrote)))))

;;; Floats on the pointer (SL-016 PHASE-07, design § The pointer): a visible
;;; float is hit before any tile, over its planned rect and nowhere else.

(defparameter *tiles-with-float*
  '((a 0 0 10 10) (b 10 0 10 10) (f 12 2 5 5))
  "Tiles a and b side by side and the float f lying over b.")

(defun plan-with-float (&optional (entries *tiles-with-float*) history)
  "TILED-PLAN of ENTRIES with f and g floating, and HISTORY."
  (tiled-plan entries :floating '(f g) :history history))

(defun swap-target-at (plan point &optional (grabbed 'a))
  "DRAG-TARGET of a swap drag of GRABBED in PLAN whose pointer is at POINT."
  (drag-target (make-drag :kind :swap :window grabbed :start point :plan plan) plan))

(test a-point-over-a-float-that-lies-over-a-tile-hits-the-float
  (let ((plan (plan-with-float)))
    (is (eq 'f (hit-tile plan '(14 . 4))))
    (is (eq 'b (hit-tile plan '(11 . 4))) "beside the float, the tile beneath")))

(test of-two-overlapping-floats-the-later-in-plan-order-is-hit
  (let ((entries '((a 0 0 20 10) (f 2 2 6 6) (g 4 4 6 6))))
    (is (eq 'g (hit-tile (plan-with-float entries) '(5 . 5))) "both hold it")
    (is (eq 'f (hit-tile (plan-with-float entries) '(3 . 3))) "only the earlier does")
    (is (eq 'f (hit-tile (plan-with-float '((a 0 0 20 10) (g 4 4 6 6) (f 2 2 6 6)))
                         '(5 . 5)))
        "plan order decides, not the names")))

(test a-hidden-float-is-never-hit
  (let ((plan (plan-with-float '((a 0 0 10 10) (b 10 0 10 10) (f 12 2 5 5 :hidden)))))
    (is (eq 'b (hit-tile plan '(14 . 4))))))

(test a-point-outside-a-floats-planned-rect-hits-the-tile-beneath
  ;; the boundary is the rect the plan gave: hit-tile reads no client size, so
  ;; a client overflowing its rect is not hit beyond the rect's edges
  (let ((plan (plan-with-float)))
    (is (eq 'b (hit-tile plan '(17 . 4))) "the right edge is outside")
    (is (eq 'b (hit-tile plan '(14 . 7))) "the bottom edge is outside")
    (is (eq 'f (hit-tile plan '(12 . 2))) "the origin is inside")
    (is (eq 'f (hit-tile plan '(16 . 6))) "the last pixel is inside")))

(test overlapping-tiles-go-to-the-focused-window-then-the-earlier-with-a-float-in-the-plan
  (let ((entries '((a 0 0 10 10) (b 5 0 10 10) (f 30 0 5 5))))
    (is (eq 'a (hit-tile (plan-with-float entries) '(7 . 5))) "the earlier")
    (is (eq 'b (hit-tile (plan-with-float entries '(b a)) '(7 . 5)))
        "the focused one")
    (is (eq 'f (hit-tile (plan-with-float entries '(b a)) '(31 . 1)))
        "the float is still hit")))

(test a-swap-targets-the-tile-under-a-float-of-its-own-plan
  (let* ((plan (plan-with-float '((a 0 0 10 10) (b 10 0 10 10) (f 12 2 5 5)
                                  (g 30 0 5 5))))
         (above (list (a-tier (plan-with-float '((f 12 2 5 5)))
                              :layer :floating))))
    (is (eq 'b (swap-target-at plan '(11 . 4))) "beside the float")
    (is (eq 'b (swap-target-at plan '(14 . 4))) "over the float, b beneath")
    (is (null (swap-target-at plan '(31 . 1))) "over the float with no tile beneath")
    (is (null (drag-target (a-swap-drag-to plan '(14 . 4)) plan above))
        "over a float in a tier above")))

(test a-swap-targets-the-focused-of-two-overlapping-tiles-in-the-plan-it-is-given
  ;; The grab's own plan, whose focus has moved since, has no say.
  (flet ((focused (window)
           (tiled-plan '((a 0 0 10 10) (b 20 0 10 10) (c 25 0 10 10))
                       :history (list window))))
    (loop for (then now) in '((b c) (c b) (f c) (c f))
          for expected = (if (eq now 'c) 'c 'b)
          do (is (eq expected (drag-target (a-swap-drag-to (focused then) '(27 . 5))
                                           (focused now)))
                 "~A focused at the grab, ~A now" then now))))

(test a-tile-cannot-be-dropped-on-a-bar
  (let* ((area (rect 0 0 1000 620))
         (style (test-style :bar-height 20))
         (row (evaluated-plan '(share-h () a (:minimised b) c)
                              :area area :style style))
         (container (evaluated-plan
                     '(share-h () a (:minimised (share-v () x y)) c)
                     :area area :style style))
         (column (evaluated-plan '(share-v () a (:minimised b) c)
                                 :area area :style style)))
    (is (null (swap-target-at row '(500 . 300))) "on the bar")
    (is (eq 'c (swap-target-at row '(900 . 300))) "fixture: c is under 900")
    (is (null (swap-target-at container '(500 . 300)))
        "on a minimised container's bar")
    (is (null (swap-target-at column '(500 . 310))) "on a bar between rows")
    (is (eq 'c (swap-target-at column '(500 . 600))) "fixture: c is under 600")))

(test a-drag-ends-when-a-float-is-added-removed-or-moved
  (let ((form '(share-h () a b)))
    (dolist (kind '(:resize :swap))
      (let* ((drag (grabbed-drag kind form 'a '(100 . 100)
                                 :floating '((f (1/4 1/4 1/2 1/2)))))
             (entry (first (plan-floating (drag-plan drag)))))
        (flet ((floating (box) (list (child-with entry :box box))))
          (is-true (drag-live-under drag :floating
                                    (floating (rect 1/4 1/4 1/2 1/2)))
                   "~A: an equal fresh float ended the drag" kind)
          (is-false (drag-live-under drag :floating
                                     (append (floating (rect 1/4 1/4 1/2 1/2))
                                             (boxed-floating-list '((g (0 0 1 1))))))
                    "~A: an added float left the drag live" kind)
          (is-false (drag-live-under drag :floating nil)
                    "~A: a removed float left the drag live" kind)
          (is-false (drag-live-under drag :floating
                                     (floating (rect 1/4 1/4 1/2 3/5)))
                    "~A: a moved float left the drag live" kind))))))

;;; The pointer across tiers (SL-029 PHASE-06, design § The consumers): a higher
;;; tier's windows are hit where they are drawn, frame and rings included, and a
;;; tile a higher tier holds is no target at all. The swap outline and the drop
;;; both read DRAG-TARGET with the tiers above the drag's tiles tier.

(defparameter *higher-tier-tiles* '((p 200 100 100 100))
  "The tiles of a higher tier in the tests below: one window p, (200 100) 100 by
100, whose ring band lies over the tiles of the tier below.")

(test drag-target-answers-none-in-a-higher-tiers-hit-rect
  ;; VT-1: the higher-tier hit rects, the ring band included.
  (let* ((style (ringed-style))
         (base (tiled-plan '((a 0 0 100 600) (b 100 0 400 600)) :style style))
         (pin (tiled-plan *higher-tier-tiles* :style style))
         (tiers (list (a-tier base :cell :base :layer :tiled)
                      (a-tier pin :cell :pin :layer :floating)))
         (above (tiers-above tiers :base :tiled))
         (frame (item-frame pin 'p))
         (hits (orrery.model::hit-rect frame style))
         (band (a-ring-only-point pin 'p)))
    (is (equal (list (second tiers)) above)
        "tiers-above did not answer the tiers above the base's tiles tier")
    (is (plusp (- (rect-x frame) (rect-x hits)))
        "fixture: the style draws no ring outside the frame")
    (is (not (orrery.model::rect-holds-point-p frame band))
        "fixture: the band point is outside the frame")
    (is (eq 'p (hit-tile pin band)) "fixture: the band point is in p's ring")
    (is (eq 'p (hit-tile pin '(250 . 150))) "fixture: p's frame holds its centre")
    (is (eq 'b (drag-target (a-swap-drag-to base band) base))
        "fixture: without the higher tier the tile beneath is the target")
    (is (eq 'b (drag-target (a-swap-drag-to base '(250 . 150)) base))
        "fixture: without the higher tier the frame's point is over b")
    (is (null (drag-target (a-swap-drag-to base band) base above))
        "a point in the higher tier's ring band was a target")
    (is (null (drag-target (a-swap-drag-to base '(250 . 150)) base above))
        "a point in the higher tier's frame was a target")
    (is (eq 'b (drag-target (a-swap-drag-to base '(450 . 300)) base above))
        "a point outside every higher rect lost its target")))

(test drag-target-answers-none-over-a-tiles-place-a-higher-tier-covers
  ;; A tile a higher tier holds is drawn nowhere, so its base place is no
  ;; target, wherever its pin floats.
  (let* ((base (tiled-plan '((a 0 0 100 600) (b 100 0 100 600) (c 200 0 200 600))))
         (pin (tiled-plan '((b 600 400 100 100)))) ; the pin floats elsewhere
         (tiers (list (a-tier base :cell :base :layer :tiled)
                      (a-tier pin :cell :pin :layer :floating)))
         (above (tiers-above tiers :base :tiled))
         (covered '(150 . 300))
         (drawn '(250 . 300)))
    (is (eq 'b (hit-tile base covered)) "fixture: the point is over b's base tile")
    (is (null (hit-tile pin covered)) "fixture: the pin floats elsewhere")
    (is (eq 'b (drag-target (a-swap-drag-to base covered) base))
        "fixture: without the higher tier b is the target")
    (is (null (drag-target (a-swap-drag-to base covered) base above))
        "the place of a tile a higher tier holds was a target")
    (is (eq 'c (drag-target (a-swap-drag-to base drawn) base above))
        "a tile no higher tier holds lost its target")))

(test drag-target-with-no-higher-tier-answers-what-it-answers-alone
  ;; ABOVE NIL is the rule alone. A-SWAP-TARGETS-THE-TILE-UNDER-A-
  ;; FLOAT-OF-ITS-OWN-PLAN and the drop tests in t/drag-session.lisp guard the
  ;; answer without ABOVE.
  (let* ((plan (plan-with-float))
         (over-b (a-swap-drag-to plan '(11 . 4) :start '(0 . 0)))
         (over-float (a-swap-drag-to plan '(14 . 4) :start '(0 . 0))))
    (is (eq 'b (drag-target over-b plan)) "fixture: b is the target under the point")
    (is (eq 'b (drag-target over-b plan nil)) "ABOVE NIL lost the target")
    (is (eq 'b (drag-target over-float plan)) "fixture: the tile under the float is the target")
    (is (eq 'b (drag-target over-float plan nil)) "ABOVE NIL lost the tile under the float")))

(test plan-hit-rects-and-hit-tile-agree-on-the-ring-band
  ;; PHASE-06 T-geom: one geometry, shared: the rects are the frames HIT-TILE
  ;; grows by the style's rings.
  (let* ((style (ringed-style))
         (plan (tiled-plan '((a 0 0 10 10) (b 10 0 10 10) (h 40 0 10 10 :hidden))
                           :style style))
         (rects (orrery.model::plan-hit-rects plan))
         (band (a-ring-only-point plan 'a))
         (drawn (second (assoc 'a rects))))
    (is (equal '(a b) (mapcar #'first rects))
        "the rects are not the visible items hit-tile considers")
    (is (equalp (orrery.model::hit-rect (item-frame plan 'a) style) drawn)
        "the rect is not the item's frame grown by the rings")
    (is (not (orrery.model::rect-holds-point-p (item-frame plan 'a) band))
        "fixture: the band point is outside the frame")
    (is (orrery.model::rect-holds-point-p drawn band) "the ring band is outside the rect")
    (is (eq 'a (hit-tile plan band)) "hit-tile does not answer the rect's window")
    (is (null (hit-tile plan (cons (1- (rect-x drawn)) (cdr band))))
        "hit-tile answers a point outside the rect")))

;;; SL-040: the carried item and the proposal

(test a-proposal-holds-its-operation-and-fields
  (let* ((box (rect 1/4 1/4 1/2 1/2))
         (p (proposal :beside :target 'b :where :left :box box :window 'w)))
    (is (eq :beside (proposal-operation p)))
    (is (eq 'b (proposal-target p)))
    (is (eq :left (proposal-where p)))
    (is (eq box (proposal-box p)))
    (is (eq 'w (proposal-window p))))
  (let ((p (proposal :box)))
    (is (eq :box (proposal-operation p)))
    (is (null (proposal-target p)))
    (is (null (proposal-where p)))
    (is (null (proposal-box p)))
    (is (null (proposal-window p)))))

(test drag-updated-and-drag-moved-keep-the-item-floating-proposal-and-hint
  (let* ((hint (list 1 2 3 4))
         (drag (make-drag
                :kind :move :cell :cell :window 'a :start '(100 . 100)
                :plan (make-plan) :item 'c :floating-p t
                :proposal :p1 :hint hint))
         (moved (drag-moved drag 5 -3))
         (updated (drag-updated drag :point '(7 . 8)))
         (replaced (drag-updated drag
                                 :item 'd :floating-p nil :proposal :p2 :hint nil)))
    (dolist (same (list drag moved updated))
      (is (eq 'c (drag-item same)))
      (is-true (drag-floating-p same))
      (is (eq :p1 (drag-proposal same)))
      (is (eq hint (drag-hint same))))
    (is (eq 'd (drag-item replaced)))
    (is-false (drag-floating-p replaced))
    (is (eq :p2 (drag-proposal replaced)))
    (is (null (drag-hint replaced)))))

(test drag-flipped-inverts-the-destination-and-keeps-the-rest
  (let* ((drag (make-drag :kind :move :cell :cell :window 'a :start '(10 . 20)
                          :plan (make-plan)))
         (flipped (drag-flipped drag)))
    (is-false (drag-floating-p drag))
    (is-true (drag-floating-p flipped))
    (is-false (drag-floating-p (drag-flipped flipped)))
    (is (eq 'a (drag-window flipped)))
    (is (eq :move (drag-kind flipped)))
    (is (equal '(10 . 20) (drag-point flipped)))))

(test drag-proposed-replaces-both-slots-together
  (let* ((drag (make-drag :kind :move :cell :cell :window 'a :start '(10 . 20)
                          :plan (make-plan)))
         (proposed (drag-proposed drag :p1 '(1 2 3 4)))
         (cleared (drag-proposed proposed :p2 nil)))
    (is (eq :p1 (drag-proposal proposed)))
    (is (equal '(1 2 3 4) (drag-hint proposed)))
    (is (eq :p2 (drag-proposal cleared)))
    (is (null (drag-hint cleared))
        "a later proposal with NIL hint clears the earlier hint")
    (is (eq 'a (drag-window cleared)))
    (is (equal '(10 . 20) (drag-point cleared)))
    (is (null (drag-proposal drag)) "the original is unchanged")
    (is (null (drag-hint drag)))))

(test placing-p-is-true-for-every-move-except-a-whole-float-live-box
  (let* ((plan (evaluated-plan '(share-h () a b)
                               :floating '((f (1/4 1/4 1/2 1/2)))))
         (drag-of (lambda (kind item floating-p)
                    (make-drag
                     :kind kind :cell :cell :window item :start '(0 . 0)
                     :plan plan :item item :floating-p floating-p))))
    (flet ((placing (kind item floating-p alt-p)
             (placing-p (funcall drag-of kind item floating-p) alt-p)))
      (is-true (placing :move 'a nil nil) "a tile")
      (is-true (placing :move 'a t nil) "a tile flipped to float")
      (is-true (placing :move 'f t t) "a whole float with Alt held")
      (is-true (placing :move 'f nil nil) "a whole float flipped to tiled")
      (is-false (placing :move 'f t nil)
                "a whole float with FLOATING-P true and Alt up is the live box")
      (is-false (placing :resize 'a nil nil) "a resize")
      (is-false (placing :resize 'f t nil) "a resize is never placing"))))

(test drag-watched-modifiers-is-alts-bits-for-a-running-move-and-zero-otherwise
  (let ((alt (orrery.model::modifier-bits "Alt"))
        (move (make-drag :kind :move :cell :cell :window 'a :start '(0 . 0)
                         :plan (make-plan))))
    (is (eql alt (drag-watched-modifiers move)) "a carried :move")
    (is (eql alt (drag-watched-modifiers
                  (drag-updated move :past-threshold-p nil)))
        "a :move held below the threshold")
    (is (zerop (drag-watched-modifiers
                (make-drag :kind :resize :cell :cell :window 'a :start '(0 . 0)
                           :plan (make-plan))))
        "a :resize")
    (is (zerop (drag-watched-modifiers nil)) "no drag")))
