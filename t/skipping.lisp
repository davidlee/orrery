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

(defclass exhausted-stream (sb-gray:fundamental-character-output-stream) ()
  (:documentation "An output stream whose every write signals stack
exhaustion: a serious condition that is not an ERROR."))

(defmethod sb-gray:stream-write-char ((stream exhausted-stream) char)
  (declare (ignore char))
  (error 'storage-condition))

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
