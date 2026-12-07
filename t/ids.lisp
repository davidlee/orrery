;;;; Minted ids: nanoid draws them, the minter issues each one once.

(in-package #:orrery/tests)

(def-suite* ids :in :unit)

(defvar *id-seed* (make-random-state t)
  "A random state the id tests copy, so each copy draws the same sequence.")

(defun seeded-state ()
  "A fresh copy of *ID-SEED*."
  (make-random-state *id-seed*))

;;; nanoid

(test nanoid-has-size-symbols-from-the-alphabet
  (let ((id (nanoid :random-state (seeded-state))))
    (is (= 7 (length id)))
    (is (every (lambda (c) (find c +id-alphabet+)) id)))
  (let ((id (nanoid :size 3 :alphabet "ab" :random-state (seeded-state))))
    (is (= 3 (length id)))
    (is (every (lambda (c) (find c "ab")) id))))

(test nanoid-repeats-for-the-same-random-state
  (is (string= (nanoid :random-state (seeded-state))
               (nanoid :random-state (seeded-state)))))

(test nanoid-draws-every-symbol-of-the-alphabet
  (let ((sample (nanoid :size 10000 :random-state (seeded-state))))
    (is (every (lambda (c) (find c sample)) +id-alphabet+))))

(test id-alphabet-has-no-look-alikes
  (is (= 32 (length +id-alphabet+)))
  (is (notany (lambda (c) (find c +id-alphabet+)) "01loO")))

;;; the minter

(defun scripted-generator (ids)
  "A generator of no arguments that returns successive elements of IDS."
  (lambda () (pop ids)))

(test minter-issues-distinct-ids
  (let ((minter (make-minter)))
    (is (= 5 (length (remove-duplicates
                      (loop repeat 5 collect (funcall minter))
                      :test #'equal))))))

(test minter-skips-ids-it-has-issued
  (let ((minter (make-minter :generate (scripted-generator (list "a" "a" "b")))))
    (is (string= "a" (funcall minter)))
    (is (string= "b" (funcall minter)))))

(test minter-skips-ids-it-was-seeded-with
  ;; Ids kept across a restart (IMP-059, IDE-014) count as issued.
  (let ((minter (make-minter :generate (scripted-generator (list "a" "b" "c"))
                             :issued (list "a" "b"))))
    (is (string= "c" (funcall minter)))))

(test random-id-generators-differ
  (is (not (string= (funcall (orrery.model::random-id-generator))
                    (funcall (orrery.model::random-id-generator))))))

(test counting-minter-counts
  (let ((minter (counting-minter)))
    (is (= 1 (funcall minter)))
    (is (= 2 (funcall minter)))
    (is (= 3 (funcall minter)))))
