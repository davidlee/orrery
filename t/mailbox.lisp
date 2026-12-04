(in-package #:orrery/tests)

(def-suite* mailbox :in :unit)

(test take-all-returns-posts-in-order
  (let ((box (make-mailbox)))
    (post box 1)
    (post box 2)
    (is (equal '(1 2) (take-all box)))
    (is (null (take-all box)))))

(test run-contained-continues-after-error
  ;; An error in one item is reported as a warning and the rest still run
  ;; (DEC-009): the WM thread must not lose the later work.
  (let ((ran '())
        (warnings '()))
    (flet ((record (item) (push item ran)))
      (handler-bind ((warning (lambda (condition)
                                (push condition warnings)
                                (muffle-warning condition))))
        (run-contained
         (list (lambda () (record :one))
               (lambda () (error "boom"))
               (lambda () (record :three))))))
    ;; the earlier and later items ran, in order; the failing one did not stop them
    (is (equal '(:one :three) (reverse ran)))
    ;; exactly one warning, and it names the condition
    (is (= 1 (length warnings)))
    (is (search "boom" (princ-to-string (first warnings))))
    ;; it reads "<thunk> failed: boom": the thunks are not only mailbox items
    (is (search "failed: boom" (princ-to-string (first warnings))))
    (is (not (search "mailbox item" (princ-to-string (first warnings)))))))

(test concurrent-posts-are-not-lost
  (let ((box (make-mailbox)))
    (mapc #'sb-thread:join-thread
          (loop repeat 4
                collect (sb-thread:make-thread
                         (lambda () (dotimes (i 1000) (post box i))))))
    (is (= 4000 (length (take-all box))))))
