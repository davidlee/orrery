;;;; What the user is told outside a reply: a line on stderr and, on screen, a
;;;; notification from noctalia or, when noctalia does not show it, orrery's own
;;;; message (SHOW-MESSAGE). See SL-057 design § First login with stock River, and
;;;; DEC-514.
;;;;
;;;;   any thread              notification thread          WM thread
;;;;   run noctalia ─────────► wait for it, for so long
;;;;                           not shown: post ───────────► SHOW-MESSAGE

(in-package #:orrery.session)

(defvar *notification-wait* 1
  "How many seconds noctalia has to show a notification before orrery shows the
message itself. Read at each report.")

(defun notified-p (exit-code)
  "True when noctalia has shown what it was run to show: it ended with EXIT-CODE, or
NIL when it was not run, or not watched. It exits 1 when no shell of its is running."
  (eql 0 exit-code))

(defun launch-notification (wm message)
  "Run noctalia to show MESSAGE: its process, or NIL when it is not on PATH or, after a
line on stderr, when it cannot be launched."
  (handler-case
      ;; launched by the path found: a second search could find another
      (let ((noctalia (program-on-path "noctalia")))
        (when noctalia
          (launch-client wm (list noctalia "msg" "notification-show"
                                  "orrery" message))))
    (serious-condition (condition)
      (say-guarded "no notification was sent: ~A" (condition-report condition))
      nil)))

(defun show-unless-notified (wm message exit-code)
  "Have WM show MESSAGE itself unless noctalia, by its EXIT-CODE, has (NOTIFIED-P).
Contained: when river has just gone, asking it for the sequence signals."
  (unless (notified-p exit-code)
    (call-contained "showing a message"
                    (lambda ()
                      (post-now wm (lambda () (show-message wm message)))))))

(defun watch-notification (wm message noctalia)
  "Give the process NOCTALIA *NOTIFICATION-WAIT* seconds to show MESSAGE, on a thread
of its own, and then have WM show it if need be. True when the thread has started.
NOCTALIA is ended when its time is up, so that MESSAGE is not shown twice."
  (let ((seconds *notification-wait*))
    (call-contained
     "watching a notification"
     (lambda ()
       (make-reporting-thread
        "orrery notification"
        (lambda ()
          (show-unless-notified
           wm message
           (call-contained "waiting for noctalia"
                           (lambda () (exit-code-within seconds noctalia))))))))))

(defun report-to-user (message &key (popup t) (wm *wm*))
  "Say MESSAGE, one line, on stderr and, with POPUP and a WM, on screen: in a
notification from noctalia, or by SHOW-MESSAGE when noctalia is missing, fails or
does not answer within *NOTIFICATION-WAIT* seconds. Waits for nothing, and signals
nothing. An immediate effect (ADR-006): a unit that fails after this does not take it
back. From any thread."
  (say-guarded "~A" message)
  (when (and popup wm)
    (let ((noctalia (launch-notification wm message)))
      (unless (and noctalia (watch-notification wm message noctalia))
        ;; unwatched, it could still show MESSAGE as well
        (when noctalia (uiop:terminate-process noctalia :urgent t))
        (show-unless-notified wm message nil))))
  nil)
