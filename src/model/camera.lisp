(in-package #:orrery.model)

;;;; The camera: where a strip is seen from. See design § The camera.

(defstruct (camera (:constructor camera (x)) (:copier nil) (:predicate nil))
  "Where a strip is seen from: X, the integer pixels the canvas slides left.
Read only through this file's functions; compare cameras with EQUALP."
  (x 0 :read-only t))

(defun origin-camera ()
  "The camera that moves nothing."
  (camera 0))

(defun camera-rect (camera rect)
  "RECT, in canvas coordinates, where CAMERA shows it."
  (rect-moved rect (- (camera-x camera)) 0))

(defun camera-then (first then)
  "The one camera that shows a rect where THEN shows what FIRST shows."
  (camera (+ (camera-x first) (camera-x then))))

(defun offset-camera (offset)
  "The camera that shows a rect OFFSET pixels right of where it is."
  (camera (- offset)))

(defun viewport-edges (viewport)
  "VIEWPORT's left and right edges, rounded inward to whole pixels."
  (values (ceiling (rect-x viewport))
          (floor (+ (rect-x viewport) (rect-width viewport)))))

(defun camera-following (camera rect viewport margin)
  "CAMERA itself when it shows RECT, a canvas rect, wholly inside VIEWPORT.
Otherwise the camera that lands RECT MARGIN pixels inside the edge it crossed,
the margin capped at half the room RECT leaves and never below 0, so a rect
that fits lands wholly inside; a rect wider than VIEWPORT lands with its left
edge at VIEWPORT's. The viewport's edges are rounded inward and the margin
floored, so an integer CAMERA and RECT give an integer camera."
  (multiple-value-bind (start end) (viewport-edges viewport)
    (let* ((x (camera-x camera))
           (left (rect-x rect))
           (width (rect-width rect))
           (inset (max 0 (floor (min margin (/ (- end start width) 2))))))
      (camera (cond ((and (<= start (- left x)) (<= (+ left width (- x)) end))
                     x)
                    ((or (< (- left x) start) (> width (- end start)))
                     (- left start inset))
                    (t (- (+ left width) (- end inset))))))))

(defun camera-centring (rect viewport)
  "The camera that shows RECT, a canvas rect, with its centre at VIEWPORT's,
rounded to a whole pixel."
  (camera (round (- (+ (rect-x rect) (/ (rect-width rect) 2))
                    (+ (rect-x viewport) (/ (rect-width viewport) 2))))))

(defun camera-within (camera extent viewport)
  "CAMERA moved the least that shows no space before EXTENT, a canvas rect,
nor after it while EXTENT is wider than VIEWPORT: an extent that fits is seen
from its left edge. The viewport's edges are rounded inward and the bounds
outward, so a tile rounded past a half-pixel end of EXTENT stays in reach, and
an integer CAMERA gives an integer camera."
  (multiple-value-bind (start end) (viewport-edges viewport)
    (let* ((low (floor (- (rect-x extent) start)))
           (high (max low (ceiling (- (+ (rect-x extent) (rect-width extent)) end)))))
      (camera (max low (min (camera-x camera) high))))))
