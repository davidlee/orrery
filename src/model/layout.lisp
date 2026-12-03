(in-package #:orrery.model)

;;; A layout is a function (COUNT AREA) -> list of COUNT rects, one per window
;;; in stacking order. It must be pure: the WM calls it on every manage
;;; sequence, so redefining it from the REPL takes effect on the next refresh.

(defvar *layout* 'spike-master-stack
  "The current layout: a function designator. Name a symbol, not a function
object, so that redefining the function changes the running layout.")

(defun spike-master-stack (count area)
  "The first window fills the left half; the rest share the right half."
  (case count
    (0 '())
    (1 (list area))
    (t (destructuring-bind ((master-x . master-width) (stack-x . stack-width))
           (split-evenly (rect-x area) (rect-width area) 2)
         (cons (rect master-x (rect-y area) master-width (rect-height area))
               (loop for (y . height) in (split-evenly (rect-y area) (rect-height area) (1- count))
                     collect (rect stack-x y stack-width height)))))))
