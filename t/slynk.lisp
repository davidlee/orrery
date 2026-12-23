(in-package #:orrery/tests)

;;;; slynk for the session WM: started first, when river configures a port
;;;; (QUE-001, IMP-061). A failure is reported, not fatal: river's restart
;;;; loop would otherwise run an orrery that dies before it manages anything.

(def-suite* slynk :in :unit)

(test slynk-port-unset-or-empty-means-no-slynk
  (is (null (slynk-port nil)))
  (is (null (slynk-port ""))))

(test slynk-port-is-the-configured-number
  (is (= 4008 (slynk-port "4008"))))

(test slynk-port-rejects-what-is-not-a-tcp-port
  (dolist (value '("slynk" "4008x" "0" "65536" "-1"))
    (signals error (slynk-port value) "~S was taken as a port" value)))

(defun start-slynk-reporting (&rest arguments)
  "Call START-SLYNK with ARGUMENTS; return what it reported on *ERROR-OUTPUT*."
  (with-output-to-string (*error-output*)
    (apply #'start-slynk arguments)))

(test no-port-starts-nothing-and-reports-nothing
  (is (string= "" (start-slynk-reporting :port-value nil
                                         :asd #p"/nonexistent/slynk.asd"))))

(test slynk-failure-is-reported-not-signalled
  (dolist (case '(("4008" "/nonexistent/slynk.asd") ; slynk not installed
                  ("slynk" "/nonexistent/slynk.asd"))) ; port misconfigured
    (destructuring-bind (port asd) case
      (let ((report (start-slynk-reporting :port-value port :asd (pathname asd))))
        (is (search "slynk" report)
            "port ~S: the report does not name slynk: ~S" port report)))))

(test slynk-failure-is-reported-once-to-the-sink
  (let ((reports (nth-value 1 (contained-reports
                               (lambda ()
                                 (start-slynk-reporting :port-value "4008"
                                                        :asd #p"/nonexistent/slynk.asd"))))))
    (is (= 1 (length reports)) "reports: ~S" reports)
    (is (equal '(:contained "starting slynk") (subseq (first reports) 0 2)))))
