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

(defun rect-union (a b)
  "The smallest rect holding both A and B: their bounding box. Exact: no
rounding."
  (let* ((x (min (rect-x a) (rect-x b)))
         (y (min (rect-y a) (rect-y b)))
         (right (max (+ (rect-x a) (rect-width a)) (+ (rect-x b) (rect-width b))))
         (bottom (max (+ (rect-y a) (rect-height a))
                      (+ (rect-y b) (rect-height b)))))
    (rect x y (- right x) (- bottom y))))

(defun rect-intersection (a b)
  "The rect both A and B hold, or NIL when they share nothing with an area."
  (let ((part (box-overlap (rect-box a) (rect-box b))))
    (and part (box-rect part))))

(defun inset-rect (rect top right bottom left)
  "RECT smaller by each amount on its side; a negative amount grows it. The
origin moves by LEFT and TOP; a size that would be negative becomes zero. Exact:
no rounding."
  (rect (+ (rect-x rect) left)
        (+ (rect-y rect) top)
        (max 0 (- (rect-width rect) left right))
        (max 0 (- (rect-height rect) top bottom))))

(defun rect-middle (rect)
  "The point in the middle of RECT, as a rect of no size. Exact: no rounding."
  (rect (+ (rect-x rect) (/ (rect-width rect) 2))
        (+ (rect-y rect) (/ (rect-height rect) 2))
        0 0))

(defun rect-extent (rect axis)
  "The length of RECT along AXIS: its width for :horizontal, its height for
:vertical."
  (ecase axis
    (:horizontal (rect-width rect))
    (:vertical (rect-height rect))))

(defun rect-slice (rect axis offset extent)
  "The piece of RECT that starts OFFSET from its start along AXIS and is EXTENT
long, as wide across as RECT. Exact: no rounding, and not clipped to RECT."
  (ecase axis
    (:horizontal (rect (+ (rect-x rect) offset) (rect-y rect)
                       extent (rect-height rect)))
    (:vertical (rect (rect-x rect) (+ (rect-y rect) offset)
                     (rect-width rect) extent))))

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

(defun round-half-up (n)
  "The integer nearest N, a half going up. Not CL ROUND, whose halves to even do
not commute with a whole shift: rounding this way, a whole extent stays whole
wherever it starts."
  (floor (+ n 1/2)))

(defun round-rect (rect)
  "RECT with integer slots, rounded edge by edge, halves up (ROUND-HALF-UP), so
neighbouring rects stay an exact partition. The one rounding both the leaf step
and sendable-rect-p use."
  (let ((x0 (round-half-up (rect-x rect)))
        (y0 (round-half-up (rect-y rect)))
        (x1 (round-half-up (+ (rect-x rect) (rect-width rect))))
        (y1 (round-half-up (+ (rect-y rect) (rect-height rect)))))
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

(defun scale-rect (fraction-rect onto)
  "The rect FRACTION-RECT, whose slots are fractions of ONTO's width and
height, mapped onto ONTO: x is ONTO's x plus the fraction's x times ONTO's
width, and likewise for y, width and height. Exact: no rounding."
  (rect (+ (rect-x onto) (* (rect-x fraction-rect) (rect-width onto)))
        (+ (rect-y onto) (* (rect-y fraction-rect) (rect-height onto)))
        (* (rect-width fraction-rect) (rect-width onto))
        (* (rect-height fraction-rect) (rect-height onto))))

(defun rect-moved (rect dx dy)
  "RECT moved by DX and DY: its origin shifted, its size unchanged."
  (rect (+ (rect-x rect) dx) (+ (rect-y rect) dy)
        (rect-width rect) (rect-height rect)))

(defun rect-fraction (rect of)
  "RECT as fractions of the rect OF: the exact inverse of SCALE-RECT. Every
slot divides by OF's width or height."
  (rect (/ (- (rect-x rect) (rect-x of)) (rect-width of))
        (/ (- (rect-y rect) (rect-y of)) (rect-height of))
        (/ (rect-width rect) (rect-width of))
        (/ (rect-height rect) (rect-height of))))

(defun clamp-offset (rect area margin)
  "The (values dx dy), integers for an integer RECT and AREA, that moves RECT
until each axis has MARGIN pixels inside AREA, or RECT's whole extent when that
is smaller than MARGIN, or AREA's whole extent when that is. The margin is capped by the rect's and the area's
extent on the axis, so a rect narrower than the margin stays wholly inside and
an area narrower than the margin keeps the rect across it. Never resizes."
  (flet ((axis-offset (position size area-position area-size)
           (let* ((cap (min margin size area-size))
                  (low (+ (- area-position size) cap))
                  (high (- (+ area-position area-size) cap)))
             (- (max low (min position high)) position))))
    (values (axis-offset (rect-x rect) (rect-width rect)
                         (rect-x area) (rect-width area))
            (axis-offset (rect-y rect) (rect-height rect)
                         (rect-y area) (rect-height area)))))

;;; Boxes: integer (x y width height) lists, in screen or item coordinates.

(defun rect-box (rect)
  "The box (x y width height) of RECT."
  (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect)))

(defun box-rect (box)
  "The rect BOX, an (x y width height) list, names."
  (destructuring-bind (x y width height) box
    (rect x y width height)))

(defun box-overlap (box bounds)
  "The part of BOX inside BOUNDS, both boxes, or nil when they share no pixel.
A box with a negative width or height shares none."
  (destructuring-bind (x y width height) box
    (destructuring-bind (bx by bwidth bheight) bounds
      (let ((x0 (max x bx))
            (y0 (max y by))
            (x1 (min (+ x width) (+ bx bwidth)))
            (y1 (min (+ y height) (+ by bheight))))
        (when (and (< x0 x1) (< y0 y1))
          (list x0 y0 (- x1 x0) (- y1 y0)))))))
