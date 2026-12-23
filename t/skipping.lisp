(in-package #:orrery/tests)

;;;; The session debugger hook: an error with a SKIP-EVENT restart in reach is
;;;; recorded and skipped, so the WM thread never waits in the debugger
;;;; (QUE-001); any other goes to the hook's fallback.

(def-suite* wm-error-skipping :in :unit)

(defun call-unhandled (thunk &key (log (make-error-log)) fallback
                                  (output (make-broadcast-stream)))
  "Call THUNK inside a SKIP-EVENT restart, with the session debugger hook over
FALLBACK, *ERROR-LOG* bound to LOG and *ERROR-OUTPUT* to OUTPUT. What THUNK
signals goes straight to the debugger, as if unhandled: FiveAM would handle it
first. Return :SKIPPED if the event was skipped, else THUNK's value."
  (let ((sb-ext:*invoke-debugger-hook* (skipping-debugger-hook fallback))
        (*error-log* log)
        (*error-output* output))
    (restart-case (handler-bind ((serious-condition #'invoke-debugger))
                    (funcall thunk))
      (skip-event () :skipped))))

(defun logged-messages (log)
  (mapcar (lambda (entry) (princ-to-string (skipped-error-condition entry)))
          (recent-errors log)))

(test skips-and-records-an-error
  (let ((log (make-error-log)))
    (is (eq :skipped (call-unhandled (lambda () (error "boom")) :log log)))
    (is (equal '("boom") (logged-messages log)))
    (is (plusp (length (skipped-error-backtrace (first (recent-errors log)))))
        "no backtrace was recorded")))

(test a-skipped-error-is-logged-as-skipped-with-its-report-and-frames
  (let* ((log (make-error-log))
         (entry (progn (call-unhandled (lambda () (error "boom ~A" 1)) :log log)
                       (first (recent-errors log)))))
    (is (eq :skipped (skipped-error-kind entry)))
    (is (equal "boom 1" (skipped-error-report entry)))
    (is (search "CALL-UNHANDLED" (skipped-error-backtrace entry))
        "the backtrace names no frame of the failing call")))

(defun contained-into (log thunk &key (kind :contained))
  "Call THUNK containing what it signals as a failure of KIND, with the session's
sink logging into LOG, and what that wrote on stderr as a second value."
  (let* ((*error-log* log)
         (*report-contained* #'session-report)
         (output (make-string-output-stream))
         (value (let ((*error-output* output))
                  (call-contained "a step" thunk :kind kind))))
    (values value (get-output-stream-string output))))

(test a-contained-failure-is-logged-once-and-said-once
  (let ((log (make-error-log)))
    (multiple-value-bind (value said)
        (contained-into log (lambda () (error 'type-error :datum 1 :expected-type 'string)))
      (is (null value))
      (is (= 1 (length (recent-errors log))))
      (let ((entry (first (recent-errors log))))
        (is (eq :contained (skipped-error-kind entry)))
        (is (typep (skipped-error-condition entry) 'type-error))
        (is (search "not of type" (skipped-error-report entry)))
        (is (plusp (length (skipped-error-backtrace entry)))))
      (is (= 1 (count #\Newline said)) "~S" said)
      (is (search "a step failed" said)))))

(test every-kind-of-contained-failure-is-logged-with-its-kind
  ;; :EFFECT from a commit action, :RESTORE-FAILED from a rollback (RV-298)
  (dolist (kind '(:contained :effect :restore-failed))
    (let ((log (make-error-log)))
      (contained-into log (lambda () (error "boom")) :kind kind)
      (is (equal (list kind) (mapcar #'skipped-error-kind (recent-errors log)))
          "a ~S failure was logged as ~S" kind (recent-errors log)))))

(test a-report-that-cannot-be-printed-is-logged-as-its-type
  (let ((log (make-error-log)))
    (contained-into log (lambda () (error 'failing-report)))
    (is (equal '("FAILING-REPORT") (mapcar #'skipped-error-report (recent-errors log))))))

(test a-stack-exhaustion-is-logged-without-frames
  (let ((log (make-error-log)))
    (contained-into log (lambda () (recurse-forever 0)))
    (let ((entry (first (recent-errors log))))
      (is (typep (skipped-error-condition entry) 'storage-condition))
      (is (equal "" (skipped-error-backtrace entry))))))

(test reports-a-skipped-error
  (let ((report (with-output-to-string (stream)
                  (call-unhandled (lambda () (error "a distinctive failure"))
                                  :output stream))))
    (is (search "a distinctive failure" report)
        "the report does not name the error: ~S" report)))

(test skips-when-reporting-fails
  ;; While the hook runs, SBCL binds it to NIL: what escapes the hook goes to
  ;; *DEBUGGER-HOOK*, then the debugger.
  (is (eq :skipped
          (catch 'debugger
            (let ((*debugger-hook* (lambda (condition hook)
                                     (declare (ignore condition hook))
                                     (throw 'debugger :debugger))))
              (call-unhandled (lambda () (error "boom"))
                              :output (make-instance 'exhausted-stream)))))))

(test skips-stack-exhaustion
  (let ((log (make-error-log)))
    (is (eq :skipped (call-unhandled (lambda () (recurse-forever 0)) :log log)))
    (is (typep (skipped-error-condition (first (recent-errors log)))
               'storage-condition))))

(test calls-the-fallback-on-what-it-cannot-skip
  (let ((log (make-error-log)))
    (is (eq :fallback
            (catch 'fallback
              (let ((sb-ext:*invoke-debugger-hook*
                      (skipping-debugger-hook
                       (lambda (condition hook)
                         (declare (ignore condition hook))
                         (throw 'fallback :fallback))))
                    (*error-log* log))
                (invoke-debugger (make-condition 'simple-error
                                                 :format-control "no restart in reach"))))))
    (is (null (recent-errors log)) "an error it could not skip was recorded")))

(test keeps-only-the-newest-errors
  (let ((log (make-error-log :capacity 2)))
    (dolist (message '("one" "two" "three"))
      (call-unhandled (lambda () (error message)) :log log))
    (is (equal '("two" "three") (logged-messages log)))))

;;; slynk sets the global debugger hook on each connection (SLY 20261028), so
;;; the session's hook is bound on the WM thread, where no other thread can
;;; displace it. A developer's REPL session does not skip: its WM thread gets
;;; whatever debugger is global, SLY's included.

(defun wm-thread-outcome (skip-errors)
  "What becomes of an error with a SKIP-EVENT restart on the WM thread, when
*SKIP-WM-ERRORS* is SKIP-ERRORS and another thread has set the global debugger
hook, as slynk does: :SKIPPED, or :DEBUGGER if the global hook got it."
  (let ((global (sb-ext:symbol-global-value 'sb-ext:*invoke-debugger-hook*))
        (*skip-wm-errors* skip-errors)
        (*error-log* (make-error-log))
        (*error-output* (make-broadcast-stream)))
    (unwind-protect
         (catch 'debugger
           (call-with-wm-errors-skipped
            (lambda ()
              (sb-thread:join-thread
               (sb-thread:make-thread
                (lambda ()
                  (setf sb-ext:*invoke-debugger-hook*
                        (lambda (condition hook)
                          (declare (ignore condition hook))
                          (throw 'debugger :debugger))))))
              (restart-case (handler-bind ((serious-condition #'invoke-debugger))
                              (error "boom"))
                (skip-event () :skipped)))))
      (setf (sb-ext:symbol-global-value 'sb-ext:*invoke-debugger-hook*) global))))

(test session-wm-thread-skips-despite-a-new-global-hook
  (is (eq :skipped (wm-thread-outcome t))))

(test developer-wm-thread-gets-the-global-debugger
  (is (eq :debugger (wm-thread-outcome nil))))

(test session-wm-thread-ends-on-an-error-with-no-event-to-skip
  ;; River gone, dispatch fails outside any event: a debugger would wait
  ;; forever, SLY's with no Emacs attached included.
  (is (eq :ended
          (sb-thread:join-thread
           (sb-thread:make-thread
            (lambda ()
              (let ((*skip-wm-errors* t)
                    (*error-output* (make-broadcast-stream)))
                (call-with-wm-errors-skipped (lambda () (error "no event to skip"))))))
           :default :ended))))

;;; The skipped-errors query (IMP-179): what the hook skipped, over the socket,
;;; so a process outside orrery can tell a session that skips from one that does
;;; not.

(test the-skipped-errors-query-lists-the-log-oldest-first
  (let ((log (make-error-log)))
    (call-unhandled (lambda () (error "first")) :log log)
    (call-unhandled (lambda () (error "second")) :log log)
    (let* ((items (let ((*error-log* log)) (served-items (make-test-wm) "skipped-errors"))))
      (is (equal '("first" "second")
                 (mapcar (lambda (item) (item-field item "condition")) items)))
      (is (every #'integerp (mapcar (lambda (item) (item-field item "time")) items)))
      (is (equal '("skipped" "skipped")
                 (mapcar (lambda (item) (item-field item "kind")) items))))
    (is (null (let ((*error-log* (make-error-log)))
                (served-items (make-test-wm) "skipped-errors")))
        "a session that skipped nothing listed errors")))

(test the-skipped-errors-query-serves-the-stored-report-and-kind
  ;; VT-2: no report code runs when the query is read
  (let ((log (make-error-log))
        (*counted-reports* 0))
    (contained-into log (lambda () (error 'counted-report)))
    (let* ((rendered-when-logged *counted-reports*)
           (items (let ((*error-log* log)) (served-items (make-test-wm) "skipped-errors"))))
      (is (equal '(("contained" "counted text"))
                 (mapcar (lambda (item) (list (item-field item "kind")
                                              (item-field item "condition")))
                         items)))
      (is (plusp rendered-when-logged))
      (is (= rendered-when-logged *counted-reports*)
          "the query ran the report ~D more times"
          (- *counted-reports* rendered-when-logged)))))

(test the-run-query-says-whether-the-init-file-has-loaded
  "IMP-179: a check outside orrery waits on CONFIG-LOADED."
  (let ((wm (make-test-wm)))
    (flet ((run-item () (first (served-items wm "run"))))
      (is (eq 'null (item-field (run-item) "config_loaded")))
      (is (integerp (item-field (run-item) "started")))
      (setf (wm-config-loaded wm) 1234)
      (is (eql 1234 (item-field (run-item) "config_loaded"))))))
