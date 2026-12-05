(in-package #:orrery.session)

;;; The session debugger hook. As the session's window manager, the WM thread
;;; must never wait in the debugger: river stalls until the handler returns,
;;; and every client with it, the Emacs one would debug from included
;;; (QUE-001). So an error with a SKIP-EVENT restart in reach is recorded and
;;; the event skipped. Any other, for example one in a REPL thread, goes to
;;; the hook this one replaced.

(defstruct (skipped-error (:constructor make-skipped-error (condition backtrace)))
  (condition nil :read-only t)
  (backtrace "" :read-only t)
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

(defun backtrace-string ()
  (with-output-to-string (stream)
    (sb-debug:print-backtrace :stream stream :count 40)))

(defun skipping-debugger-hook (previous)
  "A hook for SB-EXT:*INVOKE-DEBUGGER-HOOK*: when a SKIP-EVENT restart is in
reach, record the condition and a backtrace in *ERROR-LOG*, report it on
*ERROR-OUTPUT*, and skip the event; else call PREVIOUS, if any."
  (lambda (condition hook)
    (let ((restart (find-restart 'skip-event condition)))
      (cond (restart
             ;; Recording or reporting must not stop the skip: an error here
             ;; would reach the debugger this hook exists to keep away from.
             (ignore-errors
              (log-error *error-log* (make-skipped-error condition (backtrace-string)))
              (format *error-output* "~&orrery: skipped an event: ~A~%" condition))
             (invoke-restart restart))
            (previous (funcall previous condition hook))))))

(defvar *skip-wm-errors* nil
  "True when the WM thread skips errors in event handlers instead of entering
the debugger: MAIN sets it for the session WM. A developer's REPL session leaves
it NIL, and its WM thread gets the debugger.")

(defun global-debugger-hook (condition hook)
  "Pass CONDITION to the global debugger hook as it is now: SLY's, once Emacs
has connected."
  (let ((global (sb-ext:symbol-global-value 'sb-ext:*invoke-debugger-hook*)))
    (when global
      (funcall global condition hook))))

(defun call-with-wm-errors-skipped (function)
  "Call FUNCTION, the WM thread's work, with the session debugger hook bound
on this thread when *SKIP-WM-ERRORS*. Bound, not set: slynk sets the global
hook on each connection (SLY 20261028), which must not displace this one."
  (if *skip-wm-errors*
      (let ((sb-ext:*invoke-debugger-hook*
              (skipping-debugger-hook #'global-debugger-hook)))
        (funcall function))
      (funcall function)))
