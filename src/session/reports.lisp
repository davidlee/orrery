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

(defun report-to-user (message &key (popup t) (wm *wm*))
  "Say MESSAGE, one line, on stderr and, with POPUP and a WM, on screen: in a
notification from noctalia, or by SHOW-MESSAGE when noctalia is missing, fails or
does not answer within *NOTIFICATION-WAIT* seconds. Waits for nothing, and signals
nothing. An immediate effect (ADR-006): a unit that fails after this does not take it
back. From any thread."
  (say-guarded "~A" message)
  (when (and popup wm)
    (let ((noctalia (launch-found wm "no notification was sent"
                                  "noctalia" "msg" "notification-show" "orrery" message))
          (show (lambda () (show-message wm message))))
      ;; noctalia exits 1 when no shell of its is running, and is killed when its
      ;; time is up, so that MESSAGE is not shown twice
      (unless (and noctalia (watch-program wm noctalia *notification-wait*
                                           "orrery notification" show))
        ;; unwatched, it could still show MESSAGE as well
        (when noctalia (uiop:terminate-process noctalia :urgent t))
        (post-if-failed wm nil show))))
  nil)
