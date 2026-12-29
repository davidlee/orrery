(in-package #:orrery/tests)

;;; The line RUN-SUITE prints after a run: its wall time against its budget
;;; (IMP-087).

(def-suite* suite-time :in :unit)

(test a-run-within-its-budget-reports-its-time-and-budget
  (let ((line (suite-time-line :integration 68.24 75)))
    (is (search "68.2 s" line) "no time in ~S" line)
    (is (search "75 s" line) "no budget in ~S" line)
    (is-false (search "over" line) "a run within budget is called over: ~S" line)))

(test a-run-without-a-budget-reports-its-time-alone
  (is (string= "external: 3.0 s" (suite-time-line :external 3 nil))))

(test a-run-over-its-budget-says-so
  (let ((line (suite-time-line :integration 80 75)))
    (is (search "over" line) "an over-budget run is not called over: ~S" line)))

;;; The report on a suite's run.

(test a-split-run-reports-every-test-and-check
  (multiple-value-bind (text passed)
      (split-run-report :integration '(a b) '((b 3 0 ()) (a 2 0 ())))
    (is-true passed)
    (is (search "2 tests, 5 checks passed, 0 failed, 0 tests skipped" text)
        "the counts are wrong in ~S" text)))

(test a-split-run-with-a-failed-check-fails-and-names-its-test
  (multiple-value-bind (text passed)
      (split-run-report :integration '(a b) '((a 2 0 ()) (b 1 2 ())))
    (is-false passed)
    (is (search "3 checks passed, 2 failed" text) "the counts are wrong in ~S" text)
    (is (search "failed: B" text) "the failed test is not named in ~S" text)))

(test a-split-run-missing-a-result-fails-and-names-the-test
  (multiple-value-bind (text passed) (split-run-report :integration '(a b) '((a 2 0 ())))
    (is-false passed)
    (is (search "no result: B" text) "the lost test is not named in ~S" text)))

(test a-run-of-no-tests-fails
  (is-false (nth-value 1 (split-run-report :external '() '()))))

(test a-test-that-checked-nothing-is-not-a-pass
  (multiple-value-bind (text passed) (split-run-report :unit '(a) '((a 0 0 ())))
    (is-false passed)
    (is (search "no checks: A" text) "the idle test is not named in ~S" text)))
