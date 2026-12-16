;;;; Running a suite, in this process or split over several, and reporting it.

(in-package #:orrery/tests)

(defparameter *suite-budgets* '((:unit . 5) (:integration . 25))
  "Seconds of wall time each suite may take (IMP-087). A run over budget is
reported, not failed: a loaded machine runs slower. To find the tests that
pushed a run over: scripts/time-tests.lisp.")

(defparameter *suite-workers* '((:integration . 6))
  "How many processes each suite's tests are split over (CHR-028); one, when a
suite has no entry. The integration tests mostly wait, each on its own river.")

(defun suite-time-line (suite seconds budget)
  "The line that reports SUITE's run of SECONDS against its BUDGET."
  (format nil "~(~A~): ~,1F s, ~:[within~;over~] its ~A s budget"
          suite seconds (> seconds budget) budget))

(defun suite-tests (suite)
  "Every test below SUITE, a FiveAM suite's name, as (PARENT . TEST), PARENT being
the suite that holds it."
  (loop for name being the hash-keys of (fiveam::%tests (fiveam::tests (get-test suite)))
          using (hash-value test)
        if (typep test 'fiveam::test-suite)
          append (suite-tests name)
        else collect (cons suite name)))

(defun check-counts (test)
  "Run TEST, explaining a failure at once, and answer the numbers of its checks
that passed and that failed."
  (let* ((results (run test))
         (failed (count-if (lambda (result) (typep result 'fiveam::test-failure)) results)))
    (when (plusp failed)
      (explain! results))
    (list (count-if (lambda (result) (typep result 'fiveam::test-passed)) results)
          failed)))

(defun split-run-report (suite tests counts)
  "The report on a run of SUITE's TESTS that answered COUNTS, (TEST PASSED FAILED)
entries, and whether it passed: no check failed, and every test has an entry."
  (let ((failed (mapcar #'first (remove-if #'zerop counts :key #'third)))
        (lost (set-difference tests (mapcar #'first counts))))
    (values (format nil "~(~A~): ~D tests, ~D checks passed, ~D failed~
                         ~@[~%  failed: ~{~A~^, ~}~]~@[~%  no result: ~{~A~^, ~}~]"
                    suite (length counts) (reduce #'+ counts :key #'second)
                    (reduce #'+ counts :key #'third) failed lost)
            (not (or failed lost)))))

(defun run-split (suite workers)
  "Run SUITE's tests split over WORKERS processes, and report; true when it passed."
  (let ((tests (mapcar #'cdr (suite-tests suite))))
    (multiple-value-bind (report passed)
        (split-run-report suite tests (run-in-workers tests #'check-counts workers))
      (format t "~&~A~%" report)
      passed)))

(defun run-suite (suite)
  "Run SUITE, split as *SUITE-WORKERS* says when this image can fork, and report
its wall time against its budget; signal an error when any check fails, so
scripts exit non-zero."
  (let* ((start (get-internal-real-time))
         (workers (cdr (assoc suite *suite-workers*)))
         (passed (if (and workers (forkable-p))
                     (run-split suite workers)
                     (run! suite)))
         (seconds (/ (- (get-internal-real-time) start)
                     internal-time-units-per-second)))
    (format t "~&~A~%" (suite-time-line suite seconds
                                         (cdr (assoc suite *suite-budgets*))))
    (unless passed
      (error "Test suite ~S failed." suite))))
