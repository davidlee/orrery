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

(defun camera-following (camera rect viewport margin)
  "CAMERA itself when it shows RECT, a canvas rect, wholly inside VIEWPORT.
Otherwise the camera that lands RECT MARGIN pixels inside the edge it crossed,
the margin capped at half the room RECT leaves and never below 0, so a rect
that fits lands wholly inside; a rect wider than VIEWPORT lands with its left
edge at VIEWPORT's. The viewport's edges are rounded inward and the margin
floored, so an integer CAMERA and RECT give an integer camera."
  (let* ((x (camera-x camera))
         (start (ceiling (rect-x viewport)))
         (end (floor (+ (rect-x viewport) (rect-width viewport))))
         (left (rect-x rect))
         (width (rect-width rect))
         (inset (max 0 (floor (min margin (/ (- end start width) 2))))))
    (camera (cond ((and (<= start (- left x)) (<= (+ left width (- x)) end))
                   x)
                  ((or (< (- left x) start) (> width (- end start)))
                   (- left start inset))
                  (t (- (+ left width) (- end inset)))))))
