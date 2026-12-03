(in-package #:orrery.model)

(defstruct (rect (:constructor rect (x y width height)))
  "An axis-aligned rectangle in the compositor's logical coordinates.

Rules work in exact rationals; the leaf step rounds to integers. A negative
width or height is a type error, so a rule that computes one fails at once."
  (x 0 :type rational)
  (y 0 :type rational)
  (width 0 :type (rational 0))
  (height 0 :type (rational 0)))

(defun split-evenly (start length count)
  "Divide the span [START, START+LENGTH) into COUNT adjacent (offset . size)
pieces. The last piece takes the remainder."
  (let ((size (floor length count)))
    (loop for i below count
          for offset = (+ start (* i size))
          collect (cons offset (if (= i (1- count))
                                   (- (+ start length) offset)
                                   size)))))

(defun split-weighted (start length weights)
  "Divide the span [START, START+LENGTH) into adjacent (offset . size) pieces
sized in proportion to WEIGHTS, positive rationals. Exact: no rounding, so the
sizes sum to LENGTH and each piece starts where the previous one ends."
  (let ((total (reduce #'+ weights))
        (offset start))
    (loop for weight in weights
          for size = (* length (/ weight total))
          collect (cons offset size)
          do (incf offset size))))

(defun centred-offset (extent size)
  "The integer offset that centres SIZE in EXTENT, the spare unit after.
Zero when SIZE is unknown (0) or does not fit."
  (let ((spare (- extent size)))
    (if (or (zerop size) (minusp spare))
        0
        (floor spare 2))))

(defun align (rect width height)
  "The integer (values x y) at which a WIDTH by HEIGHT window sits in RECT:
centred on each axis where it is smaller than RECT, else at RECT's origin."
  (values (+ (rect-x rect) (centred-offset (rect-width rect) width))
          (+ (rect-y rect) (centred-offset (rect-height rect) height))))

(defun round-rect (rect)
  "RECT with integer slots, rounded edge by edge (CL ROUND: halves to even) so
neighbouring rects stay an exact partition. The one rounding both the leaf step
and sendable-rect-p use."
  (let ((x0 (round (rect-x rect)))
        (y0 (round (rect-y rect)))
        (x1 (round (+ (rect-x rect) (rect-width rect))))
        (y1 (round (+ (rect-y rect) (rect-height rect)))))
    (rect x0 y0 (- x1 x0) (- y1 y0))))

(defun sendable-rect-p (rect)
  "True when RECT, rounded by round-rect, can be sent to river: its position,
size and far edges each fit a signed 32-bit integer."
  (let ((rounded (round-rect rect)))
    (every (lambda (n) (typep n '(signed-byte 32)))
           (list (rect-x rounded) (rect-y rounded)
                 (+ (rect-x rounded) (rect-width rounded))
                 (+ (rect-y rounded) (rect-height rounded))
                 (rect-width rounded) (rect-height rounded)))))
