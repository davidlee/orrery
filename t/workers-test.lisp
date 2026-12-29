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

;;; The report on real tests run so. The samples are in a suite of their own,
;;; which no run takes up.

(def-suite samples :description "Small tests that the report's tests run.")

(test (sample-passes :suite samples)
  (is (= 1 1)))

(test (sample-fails :suite samples)
  (is (= 1 2)))

(test (sample-is-skipped :suite samples)
  (lacking "river_made_up_v1"))

(test (sample-lacks-its-executable :suite samples)
  (uiop:wait-process (uiop:launch-program '("/nonexistent/orrery-wm")))
  (is-true t))

(test (sample-has-a-broken-fixture :suite samples)
  (funcall (lambda () (error "The fixture broke.")))
  (is-true t))

(test (sample-waits-too-long :suite samples)
  (is-true (wait-for (constantly nil) :timeout 0.05)))

(defun sample-report (tests expected)
  "Run TESTS split over workers and report on them as a run of EXPECTED: the
report, its verdict and the run's entries."
  (let ((counts (let ((*standard-output* (make-broadcast-stream)))
                  (run-in-workers tests #'check-counts 2))))
    (multiple-value-bind (text passed) (split-run-report :sample expected counts)
      (values text passed counts))))

(test a-skipped-test-is-named-with-what-it-lacks
  (multiple-value-bind (text passed)
      (sample-report '(sample-passes sample-fails sample-is-skipped)
                     '(sample-passes sample-fails sample-is-skipped sample-lost))
    (is-false passed)
    (dolist (part '("1 checks passed, 1 failed, 1 tests skipped"
                    "skipped: SAMPLE-IS-SKIPPED (river_made_up_v1)"
                    "failed: SAMPLE-FAILS"
                    "no result: SAMPLE-LOST"))
      (is (search part text) "~S is not in ~S" part text)))
  (multiple-value-bind (text passed)
      (sample-report '(sample-passes sample-is-skipped) '(sample-passes sample-is-skipped))
    (is-true passed "a skip alone failed the run: ~S" text)))

(test a-missing-executable-is-a-failure-not-a-skip
  (let ((tests '(sample-lacks-its-executable sample-has-a-broken-fixture
                 sample-waits-too-long)))
    (multiple-value-bind (text passed counts) (sample-report tests tests)
      (is-false passed "the run passed: ~S" text)
      (is (= 3 (length counts)))
      (loop for (test nil failures skips) in counts
            do (is (plusp failures) "~A did not fail" test)
               (is (null skips) "~A was skipped" test)))))
