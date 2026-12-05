(in-package #:orrery/tests)

;;;; The session debugger hook: an error with a SKIP-EVENT restart in reach is
;;;; recorded and skipped, so the WM thread never waits in the debugger
;;;; (QUE-001); any other goes to the hook it replaced.

(def-suite* wm-error-skipping :in :unit)

(defun call-unhandled (thunk &key (log (make-error-log)) previous
                                  (output (make-broadcast-stream)))
  "Call THUNK inside a SKIP-EVENT restart, with the session debugger hook over
PREVIOUS, *ERROR-LOG* bound to LOG and *ERROR-OUTPUT* to OUTPUT. What THUNK
signals goes straight to the debugger, as if unhandled: FiveAM would handle it
first. Return :SKIPPED if the event was skipped, else THUNK's value."
  (let ((sb-ext:*invoke-debugger-hook* (skipping-debugger-hook previous))
        (*error-log* log)
        (*error-output* output))
    (restart-case (handler-bind ((serious-condition #'invoke-debugger))
                    (funcall thunk))
      (skip-event () :skipped))))

(defun recurse-forever (depth)
  "Exhaust the control stack: not a tail call, so every frame stays."
  (1+ (recurse-forever (1+ depth))))

(defun logged-messages (log)
  (mapcar (lambda (entry) (princ-to-string (skipped-error-condition entry)))
          (recent-errors log)))

(test skips-and-records-an-error
  (let ((log (make-error-log)))
    (is (eq :skipped (call-unhandled (lambda () (error "boom")) :log log)))
    (is (equal '("boom") (logged-messages log)))
    (is (plusp (length (skipped-error-backtrace (first (recent-errors log)))))
        "no backtrace was recorded")))

(test reports-a-skipped-error
  (let ((report (with-output-to-string (stream)
                  (call-unhandled (lambda () (error "a distinctive failure"))
                                  :output stream))))
    (is (search "a distinctive failure" report)
        "the report does not name the error: ~S" report)))

(test skips-stack-exhaustion
  (let ((log (make-error-log)))
    (is (eq :skipped (call-unhandled (lambda () (recurse-forever 0)) :log log)))
    (is (typep (skipped-error-condition (first (recent-errors log)))
               'storage-condition))))

(test passes-on-what-it-cannot-skip
  (let ((log (make-error-log)))
    (is (eq :previous
            (catch 'previous
              (let ((sb-ext:*invoke-debugger-hook*
                      (skipping-debugger-hook
                       (lambda (condition hook)
                         (declare (ignore condition hook))
                         (throw 'previous :previous))))
                    (*error-log* log))
                (invoke-debugger (make-condition 'simple-error
                                                 :format-control "no restart in reach"))))))
    (is (null (recent-errors log)) "an error it could not skip was recorded")))

(test keeps-only-the-newest-errors
  (let ((log (make-error-log :capacity 2)))
    (dolist (message '("one" "two" "three"))
      (call-unhandled (lambda () (error message)) :log log))
    (is (equal '("two" "three") (logged-messages log)))))
