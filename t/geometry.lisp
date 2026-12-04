;;;; Exact rational geometry: has-area-p, split-weighted, align,
;;;; sendable-rect-p, and the rect type. See design § Exact arithmetic, § Rects that can be sent.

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
    ;; max + 1/2 = 2^31 - 1/2 rounds to the even 2^31: out of range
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
