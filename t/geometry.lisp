;;;; Exact rational geometry: has-area-p, rect-extent, rect-slice,
;;;; split-weighted, align, sendable-rect-p, scale-rect, rect-fraction,
;;;; clamp-offset, and the rect type. See design § Exact arithmetic, § Rects
;;;; that can be sent, and (SL-016) § The plan.

(in-package #:orrery/tests)

(def-suite* geometry :in :unit)

(defparameter *int32-max* (1- (expt 2 31)))
(defparameter *int32-min* (- (expt 2 31)))

;;; the rect type

(test rect-slots-have-no-writer
  ;; a rect is a value: no (setf rect-x) and the like
  (dolist (writer '((setf rect-x) (setf rect-y)
                    (setf rect-width) (setf rect-height)))
    (is-false (fboundp writer) "~S exists" writer)))

;;; has-area-p

(test has-area-p-needs-a-positive-width-and-height
  (is-true (has-area-p (rect 0 0 1 1)))
  (is-true (has-area-p (rect -5 -5 1/2 3)))
  (is-false (has-area-p (rect 0 0 0 10)))
  (is-false (has-area-p (rect 0 0 10 0))))

;;; extents and slices along an axis

(test rect-extent-is-the-length-along-the-axis
  "A rect's extent is its width along :horizontal, its height along :vertical."
  (let ((rect (rect 1 2 30 40)))
    (is (= 30 (rect-extent rect :horizontal)))
    (is (= 40 (rect-extent rect :vertical)))))

(test rect-slice-cuts-along-the-axis-and-keeps-the-other
  "A slice starts at its offset from the rect's start along the axis, with the
length asked for, and spans the rect across it, exactly."
  (let ((rect (rect 1 2 30 40)))
    (is (equalp (rect 11/2 2 10/3 40) (rect-slice rect :horizontal 9/2 10/3)))
    (is (equalp (rect 1 13/2 30 10/3) (rect-slice rect :vertical 9/2 10/3)))))

;;; split-weighted

(test split-weighted-divides-by-weight
  ;; unequal integer weights: sizes 2, 4, 6 of 12, chained from the start
  (is (equal '((100 . 2) (102 . 4) (106 . 6))
             (split-weighted 100 12 '(1 2 3))))
  ;; rational weights 1/2 : 3/2 = 1 : 3 of 8
  (is (equal '((0 . 2) (2 . 6)) (split-weighted 0 8 '(1/2 3/2))))
  ;; a single weight takes the whole span
  (is (equal '((5 . 9)) (split-weighted 5 9 '(3)))))

(test split-weighted-keeps-exact-fractions
  ;; no rounding: a third of 10 stays 10/3, and the offsets are exact too
  (is (equal '((0 . 10/3) (10/3 . 10/3) (20/3 . 10/3))
             (split-weighted 0 10 '(1 1 1)))))

(test split-weighted-sizes-sum-and-chain
  (let* ((pieces (split-weighted 7 100 '(1 2 3 5/2)))
         (offsets (mapcar #'car pieces))
         (sizes (mapcar #'cdr pieces)))
    (is (= 100 (reduce #'+ sizes)))
    (is (= 7 (first offsets)))
    ;; each piece starts exactly where the previous one ends
    (is (every #'= (rest offsets) (mapcar #'+ offsets sizes)))
    ;; the last piece ends at start + length
    (is (= 107 (+ (car (car (last pieces))) (cdr (car (last pieces))))))))

;;; align

(test align-centres-a-smaller-window
  ;; even differences: 100-40 = 60 -> 30, 50-20 = 30 -> 15
  (is (equal '(40 35) (multiple-value-list (align (rect 10 20 100 50) 40 20)))))

(test align-odd-difference-gives-integers-with-spare-pixel-after
  ;; 11-4 = 7 -> 3 (spare pixel right); 11-6 = 5 -> 2 (spare pixel bottom)
  (multiple-value-bind (x y) (align (rect 100 200 11 11) 4 6)
    (is (integerp x))
    (is (integerp y))
    (is (= 103 x))
    (is (= 202 y))))

(test align-equal-size-sits-at-the-origin
  (is (equal '(5 6) (multiple-value-list (align (rect 5 6 10 10) 10 10)))))

(test align-larger-window-sits-at-the-origin
  (is (equal '(5 6) (multiple-value-list (align (rect 5 6 10 10) 20 30)))))

(test align-zero-size-window-sits-at-the-origin
  ;; an unknown size (0) is not centred
  (is (equal '(3 4) (multiple-value-list (align (rect 3 4 10 10) 0 0)))))

(test align-refuses-a-non-integer-rect
  (signals type-error (align (rect 1/2 0 10 10) 4 4))
  (signals type-error (align (rect 0 0 10 21/2) 4 4)))

(test align-decides-each-axis-separately
  ;; narrower than the rect, taller than it: centred in x, at the top in y
  (is (equal '(103 200) (multiple-value-list (align (rect 100 200 10 10) 4 20))))
  ;; wider, shorter: at the left in x, centred in y
  (is (equal '(100 203) (multiple-value-list (align (rect 100 200 10 10) 20 4))))
  ;; known width, unknown height
  (is (equal '(103 200) (multiple-value-list (align (rect 100 200 10 10) 4 0)))))

;;; sendable-rect-p

(defun rect-along (axis start extent)
  "A rect spanning START and EXTENT on AXIS, and [0, 0) on the other."
  (ecase axis
    (:x (rect start 0 extent 0))
    (:y (rect 0 start 0 extent))))

(test sendable-rect-p-accepts-both-ends-of-the-32-bit-range
  (dolist (axis '(:x :y))
    ;; position at the minimum and at the maximum
    (is-true (sendable-rect-p (rect-along axis *int32-min* 10)))
    (is-true (sendable-rect-p (rect-along axis *int32-max* 0)))
    ;; size at the maximum
    (is-true (sendable-rect-p (rect-along axis 0 *int32-max*)))
    ;; far edge at the maximum
    (is-true (sendable-rect-p (rect-along axis (- *int32-max* 10) 10)))
    ;; the widest span: minimum position to a far edge of -1
    (is-true (sendable-rect-p (rect-along axis *int32-min* *int32-max*)))))

(test sendable-rect-p-rejects-position-below-the-minimum
  (dolist (axis '(:x :y))
    (is-false (sendable-rect-p (rect-along axis (1- *int32-min*) 0)))))

(test sendable-rect-p-rejects-size-above-the-maximum
  ;; far edge stays in range, so only the size is out
  (dolist (axis '(:x :y))
    (is-false (sendable-rect-p (rect-along axis -10 (+ *int32-max* 1))))))

(test sendable-rect-p-rejects-far-edge-above-the-maximum
  ;; position and size are in range, only the far edge is out
  (dolist (axis '(:x :y))
    (is-false (sendable-rect-p (rect-along axis *int32-max* 1)))))

(test sendable-rect-p-judges-rounded-values
  (dolist (axis '(:x :y))
    ;; max + 1/3 rounds down to max: in range
    (is-true (sendable-rect-p (rect-along axis (+ *int32-max* 1/3) 0)))
    ;; max + 1/2 = 2^31 - 1/2 rounds up to 2^31: out of range
    (is-false (sendable-rect-p (rect-along axis (+ *int32-max* 1/2) 0)))
    ;; min - 1/3 rounds up to min: in range; min - 2/3 rounds to min - 1
    (is-true (sendable-rect-p (rect-along axis (- *int32-min* 1/3) 0)))
    (is-false (sendable-rect-p (rect-along axis (- *int32-min* 2/3) 0)))
    ;; the far edge and the size round too
    (is-true (sendable-rect-p (rect-along axis 0 (+ *int32-max* 1/3))))
    (is-false (sendable-rect-p (rect-along axis 0 (+ *int32-max* 1/2))))))

;;; rect

(test rect-accepts-rationals
  (let ((r (funcall 'rect 1/2 -1/3 5/2 7/3)))
    (is (= 1/2 (rect-x r)))
    (is (= -1/3 (rect-y r)))
    (is (= 5/2 (rect-width r)))
    (is (= 7/3 (rect-height r)))))

(test rect-rejects-negative-size
  ;; built through FUNCALL so the compiler does not fold the bad constant
  (signals type-error (funcall 'rect 0 0 -1 5))
  (signals type-error (funcall 'rect 0 0 5 -1))
  (signals type-error (funcall 'rect 0 0 -1/2 5)))

;;; inset-rect

(defun inset-form (rect top right bottom left)
  "(inset-rect RECT TOP RIGHT BOTTOM LEFT) as (x y width height)."
  (rect-form (inset-rect rect top right bottom left)))

(test inset-rect-shrinks-each-side-by-its-own-amount
  ;; distinct amounts, so a swapped pair of sides fails: x moves by left (4),
  ;; y by top (1); width loses right 2 and left 4, height bottom 3 and top 1
  (is (equal '(14 21 94 46) (inset-form (rect 10 20 100 50) 1 2 3 4)))
  ;; one side at a time
  (is (equal '(10 21 100 49) (inset-form (rect 10 20 100 50) 1 0 0 0)))
  (is (equal '(10 20 98 50) (inset-form (rect 10 20 100 50) 0 2 0 0)))
  (is (equal '(10 20 100 47) (inset-form (rect 10 20 100 50) 0 0 3 0)))
  (is (equal '(14 20 96 50) (inset-form (rect 10 20 100 50) 0 0 0 4))))

(test inset-rect-by-nothing-is-the-same-rect
  (is (equal '(10 20 100 50) (inset-form (rect 10 20 100 50) 0 0 0 0))))

(test inset-rect-grows-by-a-negative-amount
  (is (equal '(6 19 106 54) (inset-form (rect 10 20 100 50) -1 -2 -3 -4)))
  ;; mixed: shrink at the top and right, grow at the bottom and left
  (is (equal '(11 21 97 52) (inset-form (rect 10 20 100 50) 1 2 -3 1))))

(test inset-rect-clamps-a-size-that-would-be-negative-to-zero
  ;; the width: 10 - 6 - 6 < 0
  (is (zerop (rect-width (inset-rect (rect 0 0 10 10) 0 6 0 6))))
  ;; the height: 10 - 20 - 0 < 0
  (is (zerop (rect-height (inset-rect (rect 0 0 10 10) 20 0 0 0))))
  ;; an exact fit is zero too, and the other size is kept
  (is (equal '(5 0 0 10) (inset-form (rect 0 0 10 10) 0 5 0 5)))
  ;; the origin still moves by left and top
  (is (equal '(6 20 0 0) (inset-form (rect 0 0 10 10) 20 6 0 6))))

(test inset-rect-is-exact-in-rationals
  (is (equal '(1 1 3/2 3/2) (inset-form (rect 1/2 1/2 5/2 5/2) 1/2 1/2 1/2 1/2)))
  (is (equal '(1/3 2/3 1/3 1/3) (inset-form (rect 0 0 1 1) 2/3 1/3 0 1/3))))

;;; scale-rect and rect-fraction

(defun scaled-form (fraction onto)
  "(scale-rect FRACTION ONTO) as (x y width height), both given as such forms."
  (rect-form (scale-rect (apply #'rect fraction) (apply #'rect onto))))

(defun fraction-form (rect of)
  "(rect-fraction RECT OF) as (x y width height), both given as such forms."
  (rect-form (rect-fraction (apply #'rect rect) (apply #'rect of))))

(test scale-rect-maps-a-rect-of-fractions-onto-a-rect
  ;; the design's worked example: the padded area of a 1920x1080 output
  (is (equal '(482 589/2 956 521)
             (scaled-form '(1/4 1/4 1/2 1/2) '(4 34 1912 1042))))
  ;; distinct fractions per slot, so swapped slots fail
  (is (equal '(110 70 20 10) (scaled-form '(1/10 1/5 1/5 1/10) '(100 50 100 100)))))

(test scale-rect-of-the-whole-fraction-is-the-rect-itself
  (is (equal '(4 34 1912 1042) (scaled-form '(0 0 1 1) '(4 34 1912 1042)))))

(test scale-rect-does-not-round
  (is (equal '(10/3 5 1 2/3) (scaled-form '(1/3 1/2 1/10 1/15) '(0 0 10 10)))))

(test rect-fraction-gives-the-fraction-of-a-rect-in-another
  ;; the design's worked example: the lifted first box
  (is (equal '(2/239 8/521 1/2 1)
             (fraction-form '(20 50 956 1042) '(4 34 1912 1042)))))

(test rect-fraction-inverts-scale-rect
  (dolist (fraction '((1/4 1/4 1/2 1/2) (0 0 1 1) (-1/3 5/7 4/3 1/9)))
    (dolist (onto '((4 34 1912 1042) (-20 -10 1280 720) (1/3 2/3 10 7)))
      (is (equal fraction (fraction-form (scaled-form fraction onto) onto))
          "~S onto ~S" fraction onto))))

;;; clamp-offset

(defun clamp-form (rect area margin)
  "(dx dy) of (clamp-offset RECT AREA MARGIN), the rects given as forms."
  (multiple-value-list
   (clamp-offset (apply #'rect rect) (apply #'rect area) margin)))

(defun clamped-overlap (rect area margin)
  "(x y): how many pixels of RECT, moved by the clamp's offset, lie inside AREA
on each axis. RECT and AREA are (x y width height) forms."
  (destructuring-bind (dx dy) (clamp-form rect area margin)
    (flet ((inside (start length area-start area-length)
             (max 0 (- (min (+ start length) (+ area-start area-length))
                       (max start area-start)))))
      (destructuring-bind (x y width height) rect
        (destructuring-bind (ax ay area-width area-height) area
          (list (inside (+ x dx) width ax area-width)
                (inside (+ y dy) height ay area-height)))))))

(defparameter *clamp-area* '(0 0 1000 600))

(test clamp-offset-leaves-a-rect-with-enough-inside-where-it-is
  (is (equal '(0 0) (clamp-form '(100 100 200 100) *clamp-area* 32)))
  ;; hanging off the left, but with 100 px inside
  (is (equal '(0 0) (clamp-form '(-100 100 200 100) *clamp-area* 32)))
  ;; exactly the margin inside
  (is (equal '(0 0) (clamp-form '(-168 100 200 100) *clamp-area* 32))))

(test clamp-offset-moves-a-rect-off-each-edge-until-the-margin-is-inside
  (loop for (rect offset) in '(((-300 100 200 100) (132 0))   ; left
                               ((990 100 200 100) (-22 0))    ; right
                               ((100 -400 200 300) (0 132))   ; top
                               ((100 700 200 300) (0 -132))   ; bottom
                               ((-300 -400 200 300) (132 132)))
        do (is (equal offset (clamp-form rect *clamp-area* 32))
               "offset of ~S" rect)))

(test clamp-offset-keeps-exactly-the-margin-inside-after-moving
  ;; the offset only moves the rect: moved by it, margin pixels lie inside on
  ;; the axis it hung off
  (loop for (rect axis) in '(((-300 100 200 100) :x) ((990 100 200 100) :x)
                             ((100 -400 200 300) :y) ((100 700 200 300) :y))
        do (is (= 32 (ecase axis
                       (:x (first (clamped-overlap rect *clamp-area* 32)))
                       (:y (second (clamped-overlap rect *clamp-area* 32)))))
               "~S" rect)))

(test clamp-offset-reads-the-area-origin
  ;; area (100 50 800 400): left edge 100, right 900, top 50, bottom 450
  (let ((area '(100 50 800 400)))
    (is (equal '(232 0) (clamp-form '(-200 60 100 100) area 32)))
    (is (equal '(-22 0) (clamp-form '(890 60 100 100) area 32)))
    (is (equal '(0 32) (clamp-form '(120 -50 100 100) area 32)))
    (is (equal '(0 -32) (clamp-form '(120 450 100 100) area 32)))))

(test clamp-offset-caps-the-margin-by-the-rect
  ;; a rect narrower than the margin is wholly brought inside
  (is (equal '(300 0) (clamp-form '(-300 100 20 100) *clamp-area* 32)))
  (is (equal '(-10 0) (clamp-form '(990 100 20 100) *clamp-area* 32)))
  (is (equal '(0 200) (clamp-form '(100 -200 100 20) *clamp-area* 32))))

(test clamp-offset-caps-the-margin-by-the-area
  ;; an area narrower than the margin: the rect stays across the whole area
  (let ((area '(0 0 10 600)))
    (is (equal '(0 0) (clamp-form '(-100 100 200 100) area 32)))
    (is (equal '(-50 0) (clamp-form '(50 100 200 100) area 32)))
    (is (equal '(20 0) (clamp-form '(-210 100 200 100) area 32)))))

(test clamp-offset-with-no-margin-lets-a-rect-touch-the-edge
  (is (equal '(100 0) (clamp-form '(-300 100 200 100) *clamp-area* 0)))
  (is (equal '(-100 0) (clamp-form '(1100 100 200 100) *clamp-area* 0))))

(test clamp-offset-gives-integers-for-integer-inputs
  (dolist (rect '((100 100 200 100) (-300 -400 200 300) (990 700 200 300)))
    (is (every #'integerp (clamp-form rect *clamp-area* 32)) "~S" rect)))

;;; rect-intersection

(test rect-intersection-is-what-both-rects-hold
  (is (equalp (rect 5 5 5 15)
              (rect-intersection (rect 0 0 10 20) (rect 5 5 30 30))))
  (is (equalp (rect 2 3 1/2 1) (rect-intersection (rect 2 3 1/2 1) (rect 0 0 9 9)))))

(test rect-intersection-is-nothing-without-an-area
  (is (null (rect-intersection (rect 0 0 10 10) (rect 10 0 10 10))))
  (is (null (rect-intersection (rect 0 0 10 10) (rect 0 20 10 10))))
  (is (null (rect-intersection (rect 0 0 10 10) (rect 5 5 0 10)))))
