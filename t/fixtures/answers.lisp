;;;; A handler's answer read as data.

(in-package #:orrery/tests)

(defun answer-data (answer)
  "ANSWER, a handler's answer, as data: a position (:before CHILD) or (:after
CHILD) names the child's item in place of the child."
  (if (and (consp answer) (child-p (second answer)))
      (list (first answer) (child-item (second answer)))
      answer))
