;;;; Running a suite, in this process or split over several, and reporting it.

(in-package #:orrery/tests)

(defparameter *suite-budgets* '((:unit . 5) (:integration . 25))
  "Seconds of wall time each suite may take (IMP-087). A run over budget is
reported, not failed: a loaded machine runs slower. To find the tests that
pushed a run over: scripts/time-tests.lisp.")

(defparameter *suite-workers* '((:unit . 8) (:integration . 6) (:external . 6))
  "How many processes each suite's tests are split over (CHR-028); one, when a
suite has no entry. The unit tests are many and short; the integration tests mostly wait,
each on its own river.")

(defgeneric suite-heading (suite)
  (:documentation "The line that says what a run of SUITE exercises, or NIL.")
  (:method (suite) nil))

(defun suite-time-line (suite seconds budget)
  "The line that reports SUITE's run of SECONDS, against its BUDGET if it has one."
  (format nil "~(~A~): ~,1F s~@[, ~{~:[within~;over~] its ~A s budget~}~]"
          suite seconds (and budget (list (> seconds budget) budget))))

(defun lacking (capability)
  "Skip the running test for want of CAPABILITY, which the report names. The only
way to skip."
  (skip "~A" capability))

(defun suite-tests (suite)
  "Every test below SUITE, a FiveAM suite's name, as (PARENT . TEST), PARENT being
the suite that holds it."
  (loop for name being the hash-keys of (fiveam::%tests (fiveam::tests (get-test suite)))
          using (hash-value test)
        if (typep test 'fiveam::test-suite)
          append (suite-tests name)
        else collect (cons suite name)))

(defvar *running-test* nil
  "The name of the test a suite's run is at, or NIL for one run by hand.")

(defun check-counts (test)
  "Run TEST, explaining a failure at once, and answer the numbers of its checks
that passed and that failed, and the reasons it was skipped for."
  (let ((results (let ((*running-test* test)) (run test))))
    (flet ((of-type (type)
             (remove-if-not (lambda (result) (typep result type)) results)))
      (when (of-type 'fiveam::test-failure)
        (explain! results))
      (list (length (of-type 'fiveam::test-passed))
            (length (of-type 'fiveam::test-failure))
            (mapcar #'fiveam::reason (of-type 'fiveam::test-skipped))))))

(defun split-run-report (suite tests counts)
  "The report on a run of SUITE's TESTS that answered COUNTS, (TEST PASSED FAILED
SKIPS) entries, SKIPS the reasons it was skipped for, and whether it passed: there
are tests, no check failed, every test has an entry, and every entry has a check
or a skip."
  (let ((failed (loop for (test nil failures) in counts
                      when (plusp failures) collect test))
        (skipped (loop for (test nil nil skips) in counts
                       when skips collect (format nil "~A (~{~A~^, ~})" test skips)))
        (idle (loop for (test passed failures skips) in counts
                    when (and (zerop passed) (zerop failures) (null skips))
                      collect test))
        (lost (set-difference tests (mapcar #'first counts))))
    (values (format nil "~(~A~): ~D tests, ~D checks passed, ~D failed, ~D tests skipped~
                         ~@[~%  skipped: ~{~A~^, ~}~]~@[~%  failed: ~{~A~^, ~}~]~
                         ~@[~%  no checks: ~{~A~^, ~}~]~@[~%  no result: ~{~A~^, ~}~]"
                    suite (length counts) (reduce #'+ counts :key #'second)
                    (reduce #'+ counts :key #'third) (length skipped)
                    skipped failed idle lost)
            (and tests (not (or failed idle lost))))))

(defun suite-counts (tests workers)
  "A (TEST . CHECK-COUNTS) entry for each of TESTS, run in WORKERS processes when
given and this image can fork, else in this one."
  (if (and workers (forkable-p))
      (run-in-workers tests #'check-counts workers)
      (mapcar (lambda (test) (cons test (check-counts test))) tests)))

(defun run-suite (suite)
  "Say what a run of SUITE exercises, run it, split as *SUITE-WORKERS* says, and
report it and its wall time against its budget; signal an error when it did not
pass, so scripts exit non-zero."
  (alexandria:when-let ((heading (suite-heading suite)))
    (format t "~&~A~%" heading))
  (let ((start (get-internal-real-time))
        (tests (mapcar #'cdr (suite-tests suite))))
    (multiple-value-bind (report passed)
        (split-run-report
         suite tests (suite-counts tests (cdr (assoc suite *suite-workers*))))
      (format t "~&~A~%~A~%" report
              (suite-time-line suite
                               (/ (- (get-internal-real-time) start)
                                  internal-time-units-per-second)
                               (cdr (assoc suite *suite-budgets*))))
      (unless passed
        (error "Test suite ~S failed." suite)))))
