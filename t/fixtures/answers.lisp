;;;; A handler's answer read as data.

(in-package #:orrery/tests)

(defun handler-answer (handler form window &rest arguments)
  "What HANDLER answers for the container of the tree literal FORM, about
WINDOW's child, with ARGUMENTS; with WINDOW nil (the entry question) the
child is left out. Returns the answer and the container."
  (let ((container (tree-of form)))
    (values (if window
                (apply handler container
                       (find window (container-children container) :key #'child-item)
                       arguments)
                (apply handler container arguments))
            container)))

(defun answer-data (answer)
  "ANSWER, a handler's answer, as data: a position (:before CHILD) or (:after
CHILD) names the child's item in place of the child; (:replace CHILDREN . CHANGES)
reads as (:replace ITEMS . CHANGES), ITEMS the items of CHILDREN."
  (cond ((and (consp answer) (eq :replace (first answer)))
         (list* :replace (mapcar #'child-item (second answer)) (cddr answer)))
        ((and (consp answer) (child-p (second answer)))
         (list (first answer) (child-item (second answer))))
        (t answer)))
