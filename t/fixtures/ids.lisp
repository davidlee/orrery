;;;; Minters the tests can count.

(in-package #:orrery/tests)

(defun counting-minter ()
  "A minter that returns 1, 2, 3, …; not built with MAKE-MINTER, so it says
nothing about collision handling."
  (let ((count 0))
    (lambda () (incf count))))

(defun string-minter ()
  "A minter built with MAKE-MINTER whose ids are strings, as in production, each
a fresh string: \"id1\", \"id2\", …"
  (let ((count 0))
    (make-minter :generate (lambda () (format nil "id~D" (incf count))))))
