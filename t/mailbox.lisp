(in-package #:orrery/tests)

(def-suite* mailbox :in :unit)

(test take-all-returns-posts-in-order
  (let ((box (make-mailbox)))
    (post box 1)
    (post box 2)
    (is (equal '(1 2) (take-all box)))
    (is (null (take-all box)))))

(test concurrent-posts-are-not-lost
  (let ((box (make-mailbox)))
    (mapc #'sb-thread:join-thread
          (loop repeat 4
                collect (sb-thread:make-thread
                         (lambda () (dotimes (i 1000) (post box i))))))
    (is (= 4000 (length (take-all box))))))
