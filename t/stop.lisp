;;;; The stop's re-request decision (SL-049): once, and only from :requested.

(in-package #:orrery/tests)

(def-suite* stop :in :unit)

(test a-stop-re-requests-once-from-requested
  (dolist (phase '(nil :requested :leaving :stopped))
    (dolist (re-requested-p '(nil t))
      (is (eq (and (eq phase :requested) (not re-requested-p))
              (and (re-request-stop-p phase re-requested-p) t))
          "phase ~S, re-requested ~S" phase re-requested-p))))

;;; A stop requested in a unit takes effect only if the unit commits.

(defun call-after-unit-requesting (request failp function)
  "Run a unit on a fresh WM that calls REQUEST, END-SESSION or REQUEST-EXIT, on it
and then fails when FAILP; call FUNCTION on the WM, under the configuration a
MANAGE of it reads, with *WM* bound."
  (with-test-root ((test-keymap))
    (with-manage-config
      (let* ((wm (make-test-wm))
             (*wm* wm))
        (call-unit "a unit" (lambda ()
                              (funcall request wm)
                              (when failp (error "boom"))))
        (funcall function wm)))))

(test a-stop-in-a-failed-unit-does-not-end-the-session
  (call-after-unit-requesting
   #'end-session t
   (lambda (wm)
     (is (null (wm-stopping wm)))
     (is (not (member :stop (append (kinds (manage-sent wm)) (kinds (manage-sent wm)))))))))

(test a-stop-in-a-committed-unit-ends-the-session-in-two-sequences
  (call-after-unit-requesting
   #'end-session nil
   (lambda (wm)
     (is (eq :requested (wm-stopping wm)))
     (is (not (member :stop (kinds (manage-sent wm)))))
     (is (equal '(:stop) (kinds (manage-sent wm))))
     (is (eq :stopped (wm-stopping wm))))))

(test an-exit-in-a-failed-unit-is-not-requested-and-in-a-committed-one-is
  (call-after-unit-requesting #'request-exit t
                              (lambda (wm) (is (null (wm-exit-requested wm)))))
  (call-after-unit-requesting #'request-exit nil
                              (lambda (wm) (is-true (wm-exit-requested wm)))))
