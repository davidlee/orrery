;;;; Minters the tests can count.

(in-package #:orrery/tests)

(defun counting-minter ()
  "A minter that returns 1, 2, 3, …; not built with MAKE-MINTER, so it says
nothing about collision handling."
  (let ((count 0))
    (lambda () (incf count))))

(defun string-minter (&key issued)
  "A minter built with MAKE-MINTER whose ids are strings, as in production, each
a fresh string: \"id1\", \"id2\", … ISSUED, ids it must not return, is passed to
MAKE-MINTER: seed it with ids of this shape and an unseeded minter would issue
them."
  (let ((count 0))
    (make-minter :generate (lambda () (format nil "id~D" (incf count)))
                 :issued issued)))

(defun alphabet-minter ()
  "A minter whose ids are valid minted ids (three symbols of +ID-ALPHABET+),
counting up from \"222\": the n-th call gives the n-th id in alphabet order.
Predictable, so a test can state the ids a tree is stamped with."
  (let ((count -1)
        (base (length +id-alphabet+)))
    (lambda ()
      (let ((id (make-string 3))
            (rest (incf count)))
        (loop for position from 2 downto 0
              do (multiple-value-bind (quotient remainder) (floor rest base)
                   (setf (char id position) (char +id-alphabet+ remainder)
                         rest quotient)))
        id))))
