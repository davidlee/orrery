;;;; Rule traits read across the whole test suite.

(in-package #:orrery/tests)

(defparameter *built-in-rules* '(share-h share-v master-stack overlay tabbed)
  "All five built-in rules. Subsets are functions of it, so a new rule reaches
them all.")

(defun rules-without-reserve ()
  "The built-in rules that declare no reserve."
  (remove-if #'rule-reserve *built-in-rules*))

(defparameter *share-axes*
  '((share-h :left :right :top :bottom)
    (share-v :top :bottom :left :right))
  "Each share rule, the edges before and after a window along its axis, and
the two edges across it.")

(defmacro with-minimum-share (&body body)
  "Run BODY with *MINIMUM-SHARE* bound to the tests' own floor, 1/10. Edge-move
tests read it back through *MINIMUM-SHARE* to say what the floor leaves, so no
expectation is written down from the shipped floor."
  `(let ((*minimum-share* 1/10))
     ,@body))

(defun columns (left master right &key params)
  "The master-stack tree literal that shows the forms LEFT in the column left
of MASTER and the forms RIGHT in the column right of it. PARAMS, a flat plist
such as (:ratio 2/5), is kept; the :left-max that gives those columns is added:
none when LEFT is empty (the default layout), (length LEFT) when RIGHT holds a
window, :all when only LEFT does (the master on the right)."
  (let ((cap (cond ((null left) '())
                   (right (list :left-max (length left)))
                   (t (list :left-max :all)))))
    `(master-stack (,@params ,@cap) ,master ,@left ,@right)))

(defun columns-of (form)
  "The columns the master-stack literal FORM shows, as (LEFT MASTER RIGHT): the
items of its left column, its master item, and the items of its right column."
  (let ((container (tree-of form)))
    (multiple-value-bind (left master right)
        (master-columns (container-children container) (rule-params container))
      (list (mapcar #'child-item left) (and master (child-item master))
            (mapcar #'child-item right)))))
