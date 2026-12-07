(in-package #:orrery.model)

;;;; Minted ids: short random strings that name things no underlying entity
;;;; names (IMP-029). Typed in commands and read in the feed, so the alphabet
;;;; is lower case and drops the look-alikes 0, 1, l and o. nanoid draws them;
;;;; the minter keeps the set of every id it has issued, so uniqueness comes
;;;; from that set, not from length.

(alexandria:define-constant +id-alphabet+ "23456789abcdefghijkmnpqrstuvwxyz"
  :test #'string=
  :documentation "The 32 symbols of a minted id.")

(defun nanoid (&key (size 7) (alphabet +id-alphabet+)
                 (random-state *random-state*))
  "A string of SIZE symbols drawn uniformly from ALPHABET with RANDOM-STATE."
  (let ((id (make-string size)))
    (dotimes (i size id)
      (setf (char id i)
            (char alphabet (random (length alphabet) random-state))))))

(defun make-minter (&key (generate (random-id-generator)) issued)
  "A function of no arguments. Each call returns an id made by GENERATE, a
function of no arguments, that this minter has not returned before and that is
not in ISSUED, the ids issued before it was made (IMP-059)."
  (let ((taken (make-hash-table :test 'equal)))
    (dolist (id issued)
      (setf (gethash id taken) t))
    (lambda ()
      (loop for id = (funcall generate)
            unless (gethash id taken)
              do (setf (gethash id taken) t)
                 (return id)))))

(defun random-id-generator ()
  "A function of no arguments that returns a nanoid, drawn with a random
state seeded from the system."
  (let ((state (make-random-state t)))
    (lambda () (nanoid :random-state state))))
