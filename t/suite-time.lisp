(in-package #:orrery/tests)

;;; The line RUN-SUITE prints after a run: its wall time against its budget
;;; (IMP-087).

(def-suite* suite-time :in :unit)

(test a-run-within-its-budget-reports-its-time-and-budget
  (let ((line (suite-time-line :integration 68.24 75)))
    (is (search "68.2 s" line) "no time in ~S" line)
    (is (search "75 s" line) "no budget in ~S" line)
    (is-false (search "over" line) "a run within budget is called over: ~S" line)))

(test a-run-over-its-budget-says-so
  (let ((line (suite-time-line :integration 80 75)))
    (is (search "over" line) "an over-budget run is not called over: ~S" line)))
