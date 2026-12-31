;;;; What the user is told outside a reply, on screen by noctalia or, when noctalia
;;;; does not show it, by orrery's own message (SHOW-MESSAGE): a report, which is
;;;; a line on stderr too, and the name of the context switched to. See SL-057 design § First login with stock River, and
;;;; DEC-514.
;;;;
;;;;   any thread              notification thread          WM thread
;;;;   run noctalia ─────────► wait for it, for so long
;;;;                           not shown: post ───────────► SHOW-MESSAGE

(in-package #:orrery.session)

(defvar *notification-wait* 1
  "How many seconds noctalia has to show a notification before orrery shows the
message itself. Read at each report.")

(defun show-to-user (wm message &rest arguments)
  "Show MESSAGE, one line, on WM's screen: by noctalia, whose client is run with
ARGUMENTS, or by SHOW-MESSAGE when noctalia is missing, fails or does not answer
within *NOTIFICATION-WAIT* seconds. Waits for nothing. From any thread."
  (let ((noctalia (apply #'launch-found wm "no notification was sent"
                         "noctalia" "msg" arguments))
        (show (lambda () (show-message wm message))))
    ;; noctalia exits 1 when no shell of its is running, and is killed when its
    ;; time is up, so that MESSAGE is not shown twice
    (unless (and noctalia (watch-program wm noctalia *notification-wait*
                                         "orrery notification" show))
      ;; unwatched, it could still show MESSAGE as well
      (when noctalia (uiop:terminate-process noctalia :urgent t))
      (post-if-failed wm nil show))))

(defun report-to-user (message &key (popup t) (wm *wm*))
  "Say MESSAGE, one line, on stderr and, with POPUP and a WM, on screen, in a
notification (SHOW-TO-USER). Waits for nothing, and signals nothing. An immediate
effect (ADR-006): a unit that fails after this does not take it back. From any
thread."
  (say-guarded "~A" message)
  (when (and popup wm)
    (show-to-user wm message "notification-show" "orrery" message))
  nil)

;;; The name of the context switched to

(defvar *show-context-name* nil
  "Whether a switch to another context shows its name, or its position when it has
none, on screen for a moment. Read at each switch.")

(defun context-name-subscriber (wm)
  "A state subscriber of WM that shows the label of each context switched to
\(SWITCHED-CONTEXT-LABEL) while *SHOW-CONTEXT-NAME* is true, by whatever route the
user went there. In noctalia's OSD each label replaces the last."
  (lambda (old new)
    (when *show-context-name*
      (let ((label (switched-context-label old new)))
        (when label
          (show-to-user wm label "osd-show" "stack-2" label))))))
