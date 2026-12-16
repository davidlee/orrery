;;;; Work split over forked processes: every item is done once, and a worker
;;;; that dies loses only the item it was on.

(in-package #:orrery/tests)

(def-suite* workers :in :unit)

(defun worked (items function)
  "The results of RUN-IN-WORKERS over two workers for ITEMS and FUNCTION, in the
order of the items."
  (let ((*standard-output* (make-broadcast-stream)))
    (sort (run-in-workers items function 2) #'< :key #'first)))

(test each-item-is-done-once
  (is (equal '((1 1) (2 4) (3 9) (4 16) (5 25))
             (worked '(1 2 3 4 5) (lambda (n) (list (* n n)))))))

(test a-worker-that-dies-loses-only-its-item
  (is (equal '((1 1) (3 3) (4 4))
             (worked '(1 2 3 4) (lambda (n)
                                  (when (= n 2) (sb-ext:exit :code 1 :abort t))
                                  (list n))))))

(test workers-draw-different-random-numbers
  ;; A forked image inherits its parent's random states: workers that kept them
  ;; would name the same temporary directories. Each item waits for the other's
  ;; file, so that two workers take one each.
  (let ((meeting (fresh-temporary-directory "orrery-test")))
    (unwind-protect
         (let ((drawn (worked '(1 2)
                              (lambda (n)
                                (flet ((mark (k) (merge-pathnames (format nil "~D" k) meeting)))
                                  (alexandria:write-string-into-file "" (mark n))
                                  (wait-for (lambda () (probe-file (mark (- 3 n)))))
                                  (list (random most-positive-fixnum)
                                        (random most-positive-fixnum
                                                *directory-random-state*)))))))
           (is (= 2 (length drawn)))
           (is (= 4 (length (remove-duplicates (mapcan #'rest drawn))))))
      (uiop:delete-directory-tree meeting :validate t))))
