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
none, on screen for a moment, and a display that is held or let go shows that and the
context's. Read at each change.")

(defun context-name-subscriber (wm)
  "A state subscriber of WM that shows what CONTEXT-CHANGE-MESSAGE says of each change, a
context switched to or a hold begun or ended, while *SHOW-CONTEXT-NAME* is true, by
whatever route it came about. In noctalia's OSD each message replaces the last."
  (lambda (old new)
    (when *show-context-name*
      (let ((message (context-change-message old new)))
        (when message
          (show-to-user wm message "osd-show" "stack-2" message))))))

;;; Passthrough: with no binding firing, orrery looks dead

(defun passthrough-message (keymap)
  "What the user is told when KEYMAP, a passthrough keymap, comes up: which of its keys
leave it, if any."
  (format nil "passthrough on: every key goes to the window~@[; ~{~A~^ or ~} leaves~]"
          (loop for key in (keymap-keys keymap)
                when (eq 'leave-keymap (keymap-lookup keymap key))
                  collect (key-string key))))

(defun snapshot-passthrough (snapshot)
  "The passthrough keymap that is up in SNAPSHOT, or NIL."
  (let ((name (getf (snapshot-keymap snapshot) :name)))
    ;; the variable can hold anything by now
    (when (and (keymap-target-p name)
               (keymap-passthrough-p (symbol-value name)))
      (symbol-value name))))

(defun passthrough-subscriber (wm)
  "A state subscriber of WM that says on stderr and shows each time a passthrough keymap
comes up or ends, by whatever route. noctalia's OSD, which Do Not Disturb does not hide,
has room for two words; what leaves the keymap is in the line and in orrery's own message."
  (flet ((tell (message shown)
           (say-guarded "~A" message)
           (show-to-user wm message "osd-show" "keyboard" shown)))
    (lambda (old new)
      (when (and old (not (eq (getf (snapshot-keymap old) :name)
                              (getf (snapshot-keymap new) :name))))
        (let ((keymap (snapshot-passthrough new)))
          (cond (keymap (tell (passthrough-message keymap) "passthrough on"))
                ((snapshot-passthrough old)
                 (tell "passthrough off" "passthrough off"))))))))
