(in-package #:orrery.model)

(defstruct (rect (:constructor rect (x y width height)))
  "An axis-aligned rectangle in the compositor's logical coordinates."
  (x 0 :type integer)
  (y 0 :type integer)
  (width 0 :type (integer 0))
  (height 0 :type (integer 0)))

(defun split-evenly (start length count)
  "Divide the span [START, START+LENGTH) into COUNT adjacent (offset . size)
pieces. The last piece takes the remainder."
  (let ((size (floor length count)))
    (loop for i below count
          for offset = (+ start (* i size))
          collect (cons offset (if (= i (1- count))
                                   (- (+ start length) offset)
                                   size)))))
