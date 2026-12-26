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
    (tree-form (resized-tree (grabbed-drag :resize rule-form window '(500 . 300)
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
      (evaluate (resized-tree drag dx dy) area nil (make-style)))))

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
                        (resized-tree drag pixels 0)
                        (resized-tree drag 0 pixels))))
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
  (with-master-left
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
                                     :axis axis))))

;;; A step is a function of the start tree and the total delta

(defun row-drag ()
  "A resize of b's right edge in a row of three, 1000 wide."
  (grabbed-drag :resize '(share-h () a b c) 'b '(650 . 300)
                :edges '((:right 1000))))

(defun steps-tree-form (drag steps)
  "The form of the tree DRAG holds after STEPS, under the test's minimum share."
  (with-minimum-share
    (tree-form (last-tree (drag-through drag steps)))))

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
               (id-form (last-tree (drag-through drag '((900 0) (0 0)))))))))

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
               (resized-tree drag 60 0))
      (is-tree '(run-h (:width 1/3) (a 1 1/4) (b 1 1/10) (c 1 1/5))
               (resized-tree drag -300 0))
      (is (eq start (resized-tree drag 0 0)) "zero delta changed the tree"))))

(test a-strip-columns-left-edge-trades-width-with-the-column-before
  ;; 60 of 1000 pixels moves between a's 1/4 and b's 1/3, both staying above
  ;; the floor
  (with-minimum-share
    (flet ((traded (dx)
             (let* ((start (stamped *strip-form*))
                    (plan (evaluated-plan start :area *wide-area*))
                    (drag (grabbed-drag :resize start 'b (grid-point plan 'b 0 1))))
               (is (equal '((:left 1000)) (drag-edge-forms (drag-edges drag))))
               (resized-tree drag dx 0))))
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
    (is (eq start (resized-tree drag -60 0)))
    (is (eq start (resized-tree drag 60 0)))))

(test a-strip-column-drag-is-a-function-of-the-total-delta
  (with-minimum-share
    (let* ((start (stamped *strip-form*))
           (plan (evaluated-plan start :area *wide-area*))
           (drag (grabbed-drag :resize start 'b (grid-point plan 'b 2 1)))
           (direct (tree-form (resized-tree drag 60 0))))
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
             (moved (resized-tree drag 60 60)))
        (is-tree *split-strip-resized* moved)
        (is (eql (container-id start) (container-id moved)))
        (dolist (window '(a d))
          (is (eq (tree-child start window) (tree-child moved window))
              "the column of ~A was rebuilt" window))
        (is (eq start (resized-tree drag 60 0)) "dx moved something")
        (is (eq start (resized-tree drag 0 -60)) "b shrank below the floor")))))

(test a-corner-of-a-split-column-drag-moves-the-split-and-the-column
  ;; the split column's right edge grows it by 60 of 1000 pixels: 1/2 to 14/25
  (with-minimum-share
    (let* ((start (stamped *split-strip-form*))
           (plan (evaluated-plan start :area *wide-area*))
           (drag (grabbed-drag :resize start 'b (grid-point plan 'b 2 2))))
      (is-tree '(run-h (:width 1/3) (a 1 1/4)
                       ((share-v () (b 2) (c 8)) 1 14/25)
                       (d 2 1/5))
               (resized-tree drag 60 60)))))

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
          (is (equal (tree-form start) (tree-form (resized-tree drag 0 0))))
          (is (equal (id-form start) (id-form (resized-tree drag 0 0))))
          ;; a function of the start tree and the total delta alone
          (let ((direct (tree-form (resized-tree drag 100 40))))
            (is (not (equal direct (tree-form start))))
            (is (equal direct (tree-form (resized-tree (grab) 100 40))))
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
  (let ((resize (row-drag-of :resize)))
    (is-true (drag-live-under resize))
    (is-true (drag-live-under (move-drag 'a (drag-plan resize))))))

(test a-drag-is-not-live-in-another-cell
  (is-false (drag-live-under (row-drag-of :resize) :cell :another-cell)))

(test a-drag-is-not-live-once-another-edit-replaced-the-tree
  (let ((drag (row-drag-of :resize)))
    (is-false (drag-live-under drag :tree (stamped '(share-h () a b))))
    (is-true (drag-live-under (drag-wrote drag (list (stamped '(share-h () a b)))))
             "the tree the drag itself wrote is live")))

(test a-drag-is-not-live-when-the-area-or-style-changed
  (let ((drag (row-drag-of :resize)))
    (is-false (drag-live-under drag :area (rect 0 0 999 600)))
    (is-true (drag-live-under drag :area (rect 0 0 1000 600))
             "an equal area, freshly made, is the same area")
    (is-false (drag-live-under drag :style (test-style :inner-gap 3)))))

(test a-resize-lives-without-a-camera-premise
  ;; DRAG-LIVE-P reads no camera premise: a resize is live under its premises
  ;; whatever its plan records as the camera it was shown from.
  (is-true (drag-live-under (row-drag-of :resize))))

(test a-drag-is-not-live-while-locked-or-once-its-window-closed
  (let ((drag (row-drag-of :swap)))
    (is-false (drag-live-under drag :locked-p t))
    (is-false (drag-live-under drag :window-closed-p t))))

(test a-drag-is-not-live-when-its-window-left-the-tree
  (let ((drag (drag-wrote (row-drag-of :resize) (list (stamped '(share-h () b c))))))
    (is-false (drag-live-under drag))))

(test a-carry-lives-when-the-focus-history-reveals-another-tab
  (let* ((plan (evaluated-plan '(tabbed () a b) :area *wide-area* :history '(a)))
         (drag (move-drag 'a plan :window 'a :floating-p nil))
         (revealed (evaluated-plan (plan-tree plan) :history '(b))))
    (is-false (placement-visible-p (plan-placement plan 'b)))
    (is-true (placement-visible-p (plan-placement revealed 'b)))
    (is-true (drag-live-under drag :history '(b))
             "the carry ended when the focus history revealed another tab")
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
  (let ((drag (row-drag-of :resize :history '(a b) :floating *middle-float*)))
    (dolist (history '((f a b) (a f b) (a b f) (z a b) (a z b)))
      (is-true (drag-live-under drag :history history)
               "a resize ended on history ~S" history))
    (is-true (drag-live-under (row-drag-of :resize :history '(f a z b)
                                                 :floating *middle-float*)
                              :history '(a b))
             "a resize ended when the windows that are no tiles left its history")))

(test a-tile-drag-outlives-a-change-of-the-floats-stacking
  ;; the plan's stacking is not its history: s is shaded, and only the one has it
  (let ((drag (grabbed-drag :resize '(share-h () a b) 'a *grab-point*
                            :history '(f g a b) :stacking '(f s g a b)
                            :floating (floats-in-box 'f 'g '(s :minimised :on)))))
    (dolist (history '((f g a b) (g f a b)))
      (is-true (drag-live-under drag :history history)
               "a resize ended on history ~S" history))))

(test a-drag-ends-when-a-tile-enters-or-leaves-its-history
  (loop for (grabbed . later) in '(((a b) (b a) (a) (b) (a f) (f b a))
                                   ((a) (a b) (f a b)))
        do (dolist (history later)
             (is-false (drag-live-under (row-drag-of :resize :history grabbed
                                                           :floating *middle-float*)
                                        :history history)
                       "a resize from ~S stayed live on ~S" grabbed history))))

(test a-drag-ends-when-its-cell-no-longer-owns-the-window
  (let* ((plan (drag-plan (row-drag-of :resize :floating *middle-float*)))
         (windows (mapcar #'car (plan-windows plan))))
    (loop for (kind window) in '((:resize a) (:move a) (:move f) (:grow f))
          for drag = (if (eq kind :move)
                         (move-drag window plan :window window
                                    :floating-p (eq window 'f))
                         (make-drag :kind kind :cell :cell :window window
                                    :start '(100 . 100) :plan plan))
          do (is-true (drag-live-under drag :owned (list window))
                      "~A ended though its window is owned" kind)
             (is-false (drag-live-under drag :owned (remove window windows))
                       "~A stayed live though its window is not owned" kind))))

(test a-move-of-a-whole-float-lives-while-its-float-holds-it-in-its-shade
  (let* ((container (stamped '(share-h () f g)))
         (held (boxed-floating-list (list (list container *float-box*))))
         (plan (make-plan :floating held))
         (entry (first held))
         (drag (move-drag container plan :window 'f :floating-p t
                                       :past-threshold-p nil))
         (rebuilt (boxed-floating-list
                   (list (list (tree-set-marks container 'g
                                               (constantly '(:maximized :on)))
                               *float-box*)))))
    (is-true (drag-live-under drag :floating held :owned '(f)))
    (is-true (drag-live-under drag :floating rebuilt :owned '(f))
             "a container rebuilt under the same id is still its float")
    (is-false (drag-live-under
               drag :floating (boxed-floating-list
                               (list (list '(share-h () g h) *float-box*)))
               :owned '(f))
              "its float was replaced by another")
    (is-false (drag-live-under drag :floating
                               (list (child-with entry :marks '(:minimised :on)))
                               :owned '(f))
              "its float was folded since the grab")))

;;; SL-040 PHASE-05: the carry's premises

(test drag-live-p-move-carry-lives-through-edits-by-others
  (let* ((plan (evaluated-plan '(share-h () a b c)))
         (drag (move-drag 'a plan))
         (closed (evaluated-plan '(share-h () a c)))
         (more (evaluated-plan '(share-h () a b c d))))
    (is-true (drag-live-under drag) "the carry starts live")
    (is-true (drag-live-under drag :tree (plan-tree closed))
             "a sibling closed")
    (is-true (drag-live-under drag :history '(c b))
             "the focus changed")
    (is-true (drag-live-under drag :tree (plan-tree more))
             "a new window arrived")))

(test drag-live-p-move-carry-lives-when-its-container-is-rebuilt-under-the-same-id
  (let* ((plan (evaluated-plan '(share-h () a (share-v () b c))))
         (tree (plan-tree plan))
         (container (tree-container-of tree 'b))
         (rebuilt (tree-set-marks tree 'c (constantly '(:maximized :on))))
         (new-container (tree-container-of rebuilt 'b))
         (drag (move-drag container plan :window 'b :floating-p nil)))
    (is (not (eq container new-container))
        "fixture: the edit rebuilt the carried container")
    (is (equal (container-id container) (container-id new-container))
        "fixture: the rebuilt container keeps its id")
    (is-true (drag-live-under drag :tree rebuilt)
             "a container rebuilt under the same id ended the carry")))

(test drag-live-p-move-carry-ends-when-the-place-kind-changes
  (let* ((plan (evaluated-plan '(share-h () a b) :floating *middle-float*))
         (whole (move-drag 'f plan :floating-p t))
         (moved-tree (evaluated-plan '(share-h () a b f))))
    (is-true (drag-live-under whole) "fixture: a whole float is live")
    (is-false (drag-live-under whole
                               :tree (plan-tree moved-tree) :floating nil)
              "a whole float that became a tree item kept the carry")
    (let* ((container (stamped '(share-h () f g)))
           (held (evaluated-plan '(share-h () a b)
                                 :floating (list (list container *float-box*))))
           (tab (move-drag 'f held :floating-p nil)))
      (is-true (drag-live-under tab :tree (plan-tree held)
                                     :floating (plan-floating held))
               "fixture: a tab of a floating container is live")
      (is-false (drag-live-under
                 tab :tree (plan-tree held)
                 :floating (boxed-floating-list (list (list 'f *float-box*))))
                "a tab pulled from a floating container that became a plain float"))))

(test drag-live-p-move-carry-ends-when-its-layer-is-not-drawn
  (let* ((plan (evaluated-plan '(share-h () a b) :floating *middle-float*))
         (tile (move-drag 'a plan))
         (whole (move-drag 'f plan :floating-p t))
         (container (stamped '(share-h () f g)))
         (held (evaluated-plan '(share-h () a b)
                               :floating (list (list container *float-box*)))))
    (is-true (drag-live-under tile :drawn-layers '(:tiled))
             "a tile is drawn in the tiled layer")
    (is-false (drag-live-under tile :drawn-layers '(:floating))
              "a tile carried with its tiled layer undrawn")
    (is-true (drag-live-under whole :drawn-layers '(:floating))
             "a whole float is drawn in the floating layer")
    (is-false (drag-live-under whole :drawn-layers '(:tiled))
              "a whole float carried with its floating layer undrawn")
    (let ((tab (move-drag 'f held :floating-p nil)))
      (is-true (drag-live-under tab :tree (plan-tree held)
                                     :floating (plan-floating held)
                                     :drawn-layers '(:floating))
               "a window inside a floating container is drawn in the floating layer")
      (is-false (drag-live-under tab :tree (plan-tree held)
                                      :floating (plan-floating held)
                                      :drawn-layers '(:tiled))
                "a window in a floating container carried with floats undrawn"))))

(test drag-live-p-move-below-threshold-reads-shade-kept-p
  (let* ((plan (evaluated-plan '(share-h () a b)))
         (drag (move-drag 'a plan :past-threshold-p nil))
         (minimised (tree-set-marks (plan-tree plan) 'a
                                    (constantly '(:minimised :on)))))
    (is-true (drag-live-under drag)
             "a hold whose tile keeps its shade is live")
    (is-false (drag-live-under drag :tree minimised)
              "a hold ended when its tile was minimised since the grab")
    (is-true (drag-live-under (drag-updated drag :past-threshold-p t)
                              :tree minimised)
             "past the threshold the shade is no longer a premise")))

(test shade-kept-p-keeps-a-tile-s-occurrence-mark
  (let* ((plan (evaluated-plan '(share-h () a b)))
         (drag (move-drag 'a plan :past-threshold-p nil))
         (minimised (tree-set-marks (plan-tree plan) 'a
                                    (constantly '(:minimised :on)))))
    (is-true (orrery.model::shade-kept-p drag (plan-tree plan) (plan-floating plan)))
    (is-false (orrery.model::shade-kept-p drag minimised (plan-floating plan))
              "a tile minimised since the grab")
    (is-false (orrery.model::shade-kept-p (drag-updated drag :shade-changed-p t)
                            (plan-tree plan) (plan-floating plan))
              "the shade-changed-p latch ended the hold")))

(test shade-kept-p-keeps-a-whole-float-s-entry-mark
  (let* ((plan (evaluated-plan
                '(share-h () a b)
                :floating '((f (1/4 1/4 1/2 1/2) (:minimised :on)))))
         (entry (first (plan-floating plan)))
         (drag (move-drag 'f plan :floating-p t :past-threshold-p nil))
         (opened (list (child-with entry :marks nil)))
         (moved (list (child-with entry :box (rect 1/5 1/5 1/2 1/2)))))
    (is-true (orrery.model::shade-kept-p drag (plan-tree plan) (plan-floating plan)))
    (is-true (orrery.model::shade-kept-p drag (plan-tree plan) moved)
             "a move of the box is no shade change")
    (is-false (orrery.model::shade-kept-p drag (plan-tree plan) opened)
              "a whole float opened since the grab")
    (is-false (orrery.model::shade-kept-p (drag-updated drag :shade-changed-p t)
                            (plan-tree plan) (plan-floating plan))
              "the shade-changed-p latch ended the hold")))

(test shade-kept-p-keeps-a-folded-container-s-occurrence-mark-and-latch
  (let* ((tree (stamped '(share-h () a (share-v () c d))))
         (container (tree-container-of tree 'c))
         (folded (tree-set-marks tree container (constantly '(:minimised :on))))
         (plan (evaluated-plan folded :area *wide-area*))
         (drag (move-drag container plan :window 'c :past-threshold-p nil))
         (opened (tree-set-marks folded container (constantly nil)))
         (folded-again (tree-set-marks opened container
                                       (constantly '(:minimised :on)))))
    (is (not (eq folded tree)))
    (is (equal (container-id (tree-container-of folded-again 'c))
               (container-id container)))
    (is-true (orrery.model::shade-kept-p drag folded nil)
             "the folded container's mark is its own occurrence")
    (is-false (orrery.model::shade-kept-p drag opened nil)
              "the folded container was opened since the grab")
    (is-true (orrery.model::shade-kept-p drag folded-again nil)
             "an open and fold leaves the final mark the same")
    (is-false (orrery.model::shade-kept-p (drag-updated drag :shade-changed-p t)
                            folded-again nil)
              "the shade-changed-p latch catches the open and fold")
    (is-false (drag-live-under (drag-updated drag :shade-changed-p t)
                               :tree folded-again)
              "the latch ends a hold below the threshold")))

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

;;; A resize grabbed at a strip in a float takes the float's own sides

(defun float-strip-edges (float &key history marks x)
  "FLOAT-EDGES for a press on the strip of the group of g and h in FLOAT, floated
with MARKS over (250 150 500 300) of *WIDE-AREA*: at the strip's middle, or at X."
  (let* ((plan (float-over-tiles-plan (list (list float marks)) :history history))
         (point (bar-press-point plan (tree-container-of (bottom-float plan) 'g))))
    (float-edges plan 'g (cons (or x (car point)) (cdr point)))))

(test float-edges-takes-the-sides-of-the-float-at-a-strip-in-it
  (let* ((tree (stamped '(share-v () e (share-v () g h))))
         (folded (tree-set-marks tree (tree-container-of tree 'g)
                                 (constantly '(:minimised :on)))))
    (loop for (case expected float . keys)
            in `(("along the top" (:top) (accordion () (tabbed () g h) e)
                  :history (e))
                 ("along the bottom" (:bottom) (accordion () e (tabbed () g h))
                  :history (e))
                 ("a corner" (:left :top) (accordion () (tabbed () g h) e)
                  :history (e) :x 255)
                 ("a minimised group nested in an open float" (:bottom) ,folded)
                 ("a minimised float" nil (share-v () g h)
                  :marks (:minimised :on)))
          do (is (equal expected (apply #'float-strip-edges float keys))
                 "~A" case))))

(test a-grow-of-inner-edges-lives-while-its-float-holds-the-tree-it-last-wrote
  (let* ((plan (floating-pair-plan))
         (drag (make-drag :kind :grow :cell :cell :window 'f :start '(450 . 300)
                          :plan plan :edges (grow-edges plan 'f '(450 . 300))))
         (other (boxed-floating-list '(((share-h () f g h) (1/4 1/4 1/2 1/2))))))
    (is (eq (child-item (first (plan-floating plan))) (last-tree drag))
        "a grow starts from its float's tree")
    (is-true (drag-live-under drag))
    (is-false (drag-live-under drag :floating other :owned '(f g h))
              "its float's tree was edited by something else")
    (is-true (drag-live-under (make-drag :kind :grow :cell :cell :window 'f
                                         :start '(260 . 300) :plan plan
                                         :edges '(:left))
                              :floating other :owned '(f g h))
             "a grow of the box alone reads no tree")))

(test tile-drag-p-with-alt-p-is-true-for-a-resize-and-a-placing-move
  (let* ((plan (evaluated-plan '(share-h () a b) :floating *middle-float*))
         (resize (make-drag :kind :resize :plan plan))
         (grow (make-drag :kind :grow :plan plan))
         (swap (make-drag :kind :swap :plan plan)))
    (flet ((move (item floating-p past-threshold-p)
             (move-drag item plan :floating-p floating-p
                               :past-threshold-p past-threshold-p)))
      (loop for (label drag alt-p expected) in
            (list (list "a resize with Alt" resize t t)
                  (list "a resize without Alt" resize nil t)
                  (list "a :grow with Alt" grow t nil)
                  (list "a :swap with Alt" swap t nil)
                  (list "a tiled move past the threshold, Alt up"
                        (move 'a nil t) nil t)
                  (list "a tiled move past the threshold with Alt"
                        (move 'a nil t) t t)
                  (list "a whole-float move past the threshold with Alt"
                        (move 'f t t) t t)
                  (list "a whole-float move past the threshold, Alt up"
                        (move 'f t t) nil nil)
                  (list "a tiled move below the threshold with Alt"
                        (move 'a nil nil) t nil)
                  (list "a whole-float move below the threshold with Alt"
                        (move 'f t nil) t nil))
            do (is (eq expected (tile-drag-p drag alt-p)) "~A" label)))))

(test a-tile-of-a-moving-strip-starts-no-drag
  "A move or a resize of the tile a, at its right edge, is refused just when MOVING-P. A
float's move and its grow are the same either way."
  (let ((plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                :floating *middle-float*)))
    (flet ((site (window request moving-p)
             (multiple-value-list
              (orrery.wm::site-drag plan window *grab-point* request moving-p))))
      (loop for (window request kind tile-p) in '((a :move :move t) (a :resize :resize t)
                                                  (f :move :move nil) (f :resize :grow nil))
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
    (is (eq (plan-tree (drag-plan drag)) (last-tree drag)))
    (is (equal (drag-start drag) (drag-point drag)))
    (is (eq :resize (drag-kind drag)))
    (is (eq :cell (drag-cell drag)))
    (is (eq 'a (drag-window drag)))))

(test writing-a-tree-records-it-as-the-last-without-changing-the-original
  (let* ((drag (row-drag-of :resize))
         (tree (stamped '(share-h () a (b 2))))
         (wrote (drag-wrote drag (list tree))))
    (is (eq tree (last-tree wrote)))
    (is (eq (plan-tree (drag-plan drag)) (last-tree drag)))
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

(test a-drag-ends-when-a-float-is-added-removed-or-moved
  (let* ((drag (grabbed-drag :resize '(share-h () a b) 'a '(100 . 100)
                             :floating '((f (1/4 1/4 1/2 1/2)))))
         (entry (first (plan-floating (drag-plan drag)))))
    (flet ((floating (box) (list (child-with entry :box box))))
      (is-true (drag-live-under drag :floating
                                (floating (rect 1/4 1/4 1/2 1/2)))
               "an equal fresh float ended the resize")
      (is-false (drag-live-under drag :floating
                                 (append (floating (rect 1/4 1/4 1/2 1/2))
                                         (boxed-floating-list '((g (0 0 1 1))))))
                "an added float left the resize live")
      (is-false (drag-live-under drag :floating nil)
                "a removed float left the resize live")
      (is-false (drag-live-under drag :floating
                                 (floating (rect 1/4 1/4 1/2 3/5)))
                "a moved float left the resize live"))))

;;; The pointer across tiers (SL-029 PHASE-06, design § The consumers): a higher
;;; tier's windows are hit where they are drawn, frame and rings included, and a
;;; tile a higher tier holds is no target at all.

(defparameter *higher-tier-tiles* '((p 200 100 100 100))
  "The tiles of a higher tier in the tests below: one window p, (200 100) 100 by
100, whose ring band lies over the tiles of the tier below.")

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

(test drag-as-held-inverts-the-destination-while-shift-is-held
  (dolist (floating-p '(nil t))
    (let ((drag (make-drag :kind :move :cell :cell :window 'a :start '(10 . 20)
                           :plan (make-plan) :floating-p floating-p)))
      (flet ((floats-p (&rest names)
               (drag-floating-p
                (drag-as-held drag (reduce #'logior names :key #'modifier-bits)))))
        (is (eq floating-p (floats-p)) "nothing held")
        (is (eq floating-p (floats-p "Super" "Alt")) "other modifiers held")
        (is (eq (not floating-p) (floats-p "Super" "Shift")) "Shift held")))))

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

(test drag-watched-modifiers-is-alt-and-shift-for-a-running-move-and-zero-otherwise
  (let ((watched (logior (modifier-bits "Alt") (modifier-bits "Shift")))
        (move (make-drag :kind :move :cell :cell :window 'a :start '(0 . 0)
                         :plan (make-plan))))
    (is (eql watched (drag-watched-modifiers move)) "a carried :move")
    (is (eql watched (drag-watched-modifiers
                      (drag-updated move :past-threshold-p nil)))
        "a :move held below the threshold")
    (is (zerop (drag-watched-modifiers
                (make-drag :kind :resize :cell :cell :window 'a :start '(0 . 0)
                           :plan (make-plan))))
        "a :resize")
    (is (zerop (drag-watched-modifiers nil)) "no drag")))
