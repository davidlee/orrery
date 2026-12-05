;;;; Minters the tests can count.

(in-package #:orrery/tests)

(defun counting-minter ()
  "A minter that returns 1, 2, 3, …; not built with MAKE-MINTER, so it says
nothing about collision handling."
  (let ((count 0))
    (lambda () (incf count))))
