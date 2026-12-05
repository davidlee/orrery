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
