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

(defparameter *unless-in-dnd*
  "[ \"$(\"$0\" msg notification-dnd-status)\" != on ] && exec \"$0\" \"$@\""
  "A shell line that runs noctalia, its path $0, with the arguments after, and fails
in noctalia's Do Not Disturb, which hides a notification and answers that it is shown.")

(defun launch-noctalia (wm arguments urgent)
  "Run noctalia's client with ARGUMENTS, or, when URGENT, *UNLESS-IN-DND*: its process,
or NIL as LAUNCH-FOUND says."
  (flet ((launch (&rest command)
           (apply #'launch-found wm "no notification was sent" command)))
    (if urgent
        (alexandria:when-let ((noctalia (program-on-path "noctalia")))
          (apply #'launch "sh" "-c" *unless-in-dnd* noctalia "msg" arguments))
        (apply #'launch "noctalia" "msg" arguments))))

(defun show-to-user (wm message arguments &key urgent)
  "Show MESSAGE, one line, on WM's screen: by noctalia, whose client is run with
ARGUMENTS, or by SHOW-MESSAGE when noctalia is missing, fails, does not answer within
*NOTIFICATION-WAIT* seconds or, for what is URGENT, is in Do Not Disturb. Waits for
nothing. From any thread."
  (let ((noctalia (launch-noctalia wm arguments urgent))
        (show (lambda () (show-message wm message))))
    ;; noctalia exits 1 when no shell of its is running, and is killed when its
    ;; time is up, so that MESSAGE is not shown twice
    (unless (and noctalia (watch-program wm noctalia *notification-wait*
                                         "orrery notification" show))
      ;; unwatched, it could still show MESSAGE as well
      (when noctalia (uiop:terminate-process noctalia :urgent t))
      (post-if-failed wm nil show))))

(defun report-to-user (message &key (popup t) urgent (wm *wm*))
  "Say MESSAGE, one line, on stderr and, with POPUP and a WM, on screen, in a
notification (SHOW-TO-USER). URGENT is for what the user must see even in Do Not
Disturb. Waits for nothing, and signals nothing. An immediate
effect (ADR-006): a unit that fails after this does not take it back. From any
thread."
  (say-guarded "~A" message)
  (when (and popup wm)
    (show-to-user wm message (list "notification-show" "orrery" message)
                  :urgent urgent))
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
          (show-to-user wm message (list "osd-show" "stack-2" message)))))))

;;; Passthrough: with no binding firing, orrery looks dead

(defun passthrough-message (keymap)
  "What the user is told when KEYMAP, a passthrough keymap, comes up: which of its keys
leave it, if any."
  (format nil "passthrough: every key goes to the window~@[; ~{~A~^ or ~} leaves~]"
          (loop for key in (keymap-keys keymap)
                when (eq 'leave-keymap (keymap-lookup keymap key))
                  collect (key-string key))))

(defun passthrough-subscriber (wm)
  "A state subscriber of WM that reports to the user each time a passthrough keymap
comes up, by whatever route."
  (lambda (old new)
    (let ((name (getf (snapshot-keymap new) :name)))
      (when (and old
                 (not (eq name (getf (snapshot-keymap old) :name)))
                 ;; the variable can hold anything by now
                 (keymap-target-p name)
                 (keymap-passthrough-p (symbol-value name)))
        (report-to-user (passthrough-message (symbol-value name)) :urgent t :wm wm)))))
