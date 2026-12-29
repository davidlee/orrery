;;;; Locking: noctalia is asked, then swaylock is started once, and only river's
;;;; session_locked says that it worked. See SL-057 design § Missing programs and
;;;; DEC-514.
;;;;
;;;;   WM thread                                    lock watcher thread
;;;;   press ──────► noctalia msg session lock ───► wait for it, for so long
;;;;   phase over ◄──── post ─────────────────────── it failed
;;;;   phase over ◄──── CALL-AT, at its deadline
;;;;                 └► swaylock ... or a message

(in-package #:orrery.session)

(defvar *lock-wait* 2
  "How many seconds each locker has to lock the session before the next is tried, or
the user is told. Read at each event.")

(defun launch-locker (wm locker over)
  "Run the program LOCKER names, to lock the session. OVER ends its phase, and is
posted when noctalia has failed: its success means nothing, and swaylock is not
watched."
  (if (equal locker "noctalia")
      (let ((noctalia (launch-found wm "noctalia was not asked to lock"
                                    locker "msg" "session" "lock")))
        (if noctalia
            (watch-program wm noctalia *lock-wait* "orrery lock" over)
            (post-if-failed wm nil over)))
      (launch-found wm "swaylock was not started" locker)))

(defun apply-lock-event (wm event)
  "Move WM's lock attempt on by EVENT (LOCK-ATTEMPT-AFTER): set up the phase a new
attempt starts, and say what failed. On the WM thread."
  (check-wm-thread wm)
  (let ((attempt (wm-lock-attempt wm)))
    (multiple-value-bind (next message)
        (lock-attempt-after attempt event
                            :locked-p (wm-river-locked-p wm)
                            :now (get-internal-real-time)
                            :seconds *lock-wait*
                            :installed-p #'program-on-path)
      (setf (wm-lock-attempt wm) next)
      (unless (or (null next) (eq next attempt))
        (let ((over (lambda () (apply-lock-event wm next))))
          (call-at wm (lock-attempt-deadline next) over)
          (launch-locker wm (lock-attempt-locker next) over)))
      (when message
        ;; not by REPORT-TO-USER: noctalia has just failed to lock
        (say-guarded "~A" message)
        (show-message wm message)))))

(defun request-lock ()
  "Lock the session, or go on with the attempt already pending. From any thread."
  (call-in-wm (lambda () (apply-lock-event (running-wm) :press))))
