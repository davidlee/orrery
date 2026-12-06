(in-package #:orrery.model)

(defstruct (rect (:constructor rect (x y width height)))
  "An axis-aligned rectangle in the compositor's logical coordinates.

Rules work in exact rationals; the leaf step rounds to integers. A negative
width or height is a type error, so a rule that computes one fails at once. A
rect is a value: its slots have no writers."
  (x 0 :type rational :read-only t)
  (y 0 :type rational :read-only t)
  (width 0 :type (rational 0) :read-only t)
  (height 0 :type (rational 0) :read-only t))

(defun integer-rect-p (rect)
  "True when every slot of RECT is an integer, as in a plan."
  (every #'integerp (list (rect-x rect) (rect-y rect)
                          (rect-width rect) (rect-height rect))))

(defun has-area-p (rect)
  "True when RECT has a positive width and height."
  (and (plusp (rect-width rect)) (plusp (rect-height rect))))

(defun rect-holds-point-p (rect point)
  "True when POINT, (x . y), lies in RECT, half-open: x <= px < x + width, and
the same on y, so the left and top edges are inside and the right and bottom
are out."
  (destructuring-bind (x . y) point
    (and (<= (rect-x rect) x)
         (< x (+ (rect-x rect) (rect-width rect)))
         (<= (rect-y rect) y)
         (< y (+ (rect-y rect) (rect-height rect))))))

(defun inset-rect (rect top right bottom left)
  "RECT smaller by each amount on its side; a negative amount grows it. The
origin moves by LEFT and TOP; a size that would be negative becomes zero. Exact:
no rounding."
  (rect (+ (rect-x rect) left)
        (+ (rect-y rect) top)
        (max 0 (- (rect-width rect) left right))
        (max 0 (- (rect-height rect) top bottom))))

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
  "The integer (values x y) at which a WIDTH by HEIGHT window sits in RECT, an
integer rect (a type error otherwise): centred on each axis where it is smaller
than RECT, else at RECT's origin."
  (check-type rect (satisfies integer-rect-p))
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
