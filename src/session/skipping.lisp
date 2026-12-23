(in-package #:orrery.session)

;;; The session debugger hook. As the session's window manager, the WM thread
;;; must never wait in the debugger: river stalls until the handler returns,
;;; and every client with it, the Emacs one would debug from included
;;; (QUE-001). So an error with a SKIP-EVENT restart in reach is recorded and
;;; the event skipped. Any other ends the WM thread (END-WM-THREAD). The hook
;;; is bound on the WM thread only: other threads, the REPL's included, get the
;;; debugger as usual.

;;; The error log holds every failure the session stopped, not only the ones its
;;; hook skipped: KIND says which point stopped it, and REPORT is the text
;;; CONDITION-REPORT made when it happened, so reading the log runs no
;;; report code.

(defstruct (skipped-error (:constructor make-skipped-error (condition backtrace report kind)))
  (condition nil :read-only t)
  (backtrace "" :read-only t)
  (report "" :read-only t)
  (kind :skipped :read-only t :type (member :skipped :contained :effect))
  (time (get-universal-time) :read-only t))

(defstruct (error-log (:constructor make-error-log (&key (capacity 32))))
  "The newest CAPACITY skipped errors, safe to read from any thread."
  (lock (sb-thread:make-mutex :name "orrery error log") :read-only t)
  (capacity 32 :type (integer 1) :read-only t)
  (entries '() :type list))

(defvar *error-log* (make-error-log)
  "Where the session debugger hook records the errors it skips.")

(defun log-error (log entry)
  (sb-thread:with-mutex ((error-log-lock log))
    (let ((entries (cons entry (error-log-entries log))))
      (setf (error-log-entries log)
            (subseq entries 0 (min (length entries) (error-log-capacity log)))))))

(defun recent-errors (&optional (log *error-log*))
  "The skipped errors LOG still holds, oldest first."
  (sb-thread:with-mutex ((error-log-lock log))
    (reverse (error-log-entries log))))

(defun log-failure (kind condition frames)
  "Log an entry of KIND for CONDITION and FRAMES, the names of the frames it
was signalled in, one per line in the entry's backtrace. Answers the entry's
report."
  (let ((report (condition-report condition)))
    (log-error *error-log* (make-skipped-error condition
                                               (format nil "~{~A~^~%~}" frames)
                                               report
                                               kind))
    report))

(defun session-report (kind what condition frames)
  "The session's sink for *REPORT-CONTAINED*: log the failure and say on stderr
that WHAT failed."
  (say-guarded "~A failed: ~A" what (log-failure kind condition frames)))

(defun skipping-debugger-hook (fallback)
  "A hook for SB-EXT:*INVOKE-DEBUGGER-HOOK*: when a SKIP-EVENT restart is in
reach, record the condition and a backtrace in *ERROR-LOG*, report it on
*ERROR-OUTPUT*, and skip the event; else call FALLBACK, if any."
  (lambda (condition hook)
    (let ((restart (find-restart 'skip-event condition)))
      (cond (restart
             ;; Recording or reporting must not stop the skip: whatever they
             ;; signal, ERROR or not, would reach the debugger this hook
             ;; exists to keep away from (SBCL binds the hook to NIL while it
             ;; runs).
             (handler-case
                 (let ((report (log-failure :skipped condition (frame-names condition))))
                   (format *error-output* "~&orrery: skipped an event: ~A~%" report))
               (serious-condition () nil))
             (invoke-restart restart))
            (fallback (funcall fallback condition hook))))))

(defvar *skip-wm-errors* nil
  "True when the WM thread skips errors in event handlers instead of entering
the debugger: MAIN sets it for the session WM. A developer's REPL session leaves
it NIL, and its WM thread gets the debugger.")

(defun end-wm-thread (condition hook)
  "The session's last resort, for an error with no event to skip, such as
dispatch failing once river is gone: report it and end the WM thread, and with
it MAIN, so river's init can start a fresh orrery. A debugger would stall river,
or wait for good, SLY's with no Emacs attached included."
  (declare (ignore hook))
  (ignore-errors
   (format *error-output* "~&orrery: the WM thread failed: ~A~%" condition))
  (sb-thread:abort-thread))

(defun call-with-wm-errors-skipped (function)
  "Call FUNCTION, the WM thread's work. When *SKIP-WM-ERRORS*, bind the session
debugger hook on this thread: it skips an error in an event handler and ends
the thread on any other. Bound, not set: slynk sets the global hook on each
connection (SLY 20261028), which must not displace this one."
  (if *skip-wm-errors*
      (let ((sb-ext:*invoke-debugger-hook* (skipping-debugger-hook #'end-wm-thread)))
        (funcall function))
      (funcall function)))
