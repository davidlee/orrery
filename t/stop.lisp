;;;; The stop's re-request decision (SL-049): once, and only from :requested.

(in-package #:orrery/tests)

(def-suite* stop :in :unit)

(test a-stop-re-requests-once-from-requested
  (dolist (phase '(nil :requested :leaving :stopped))
    (dolist (re-requested-p '(nil t))
      (is (eq (and (eq phase :requested) (not re-requested-p))
              (and (re-request-stop-p phase re-requested-p) t))
          "phase ~S, re-requested ~S" phase re-requested-p))))
