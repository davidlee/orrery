;;;; The tier commands (SL-035): show, hide or toggle one tier of the display, the
;;;; current context's floats, the pinned windows or the current pad; send a window
;;;; into an overlay; pin and unpin. All are unbound by default. See design
;;;; §§ The tier commands, pin and unpin.

(in-package #:orrery.commands)

(define-parameter-type tier-name :parse #'parse-tier-name)

(defcommand show-tier ((tier tier-name))
  "Show TIER: floats, the current context's floating windows; pinned, the pinned
windows; or pad, the current pad, refused when there is none. Makes no focus
request. Answers whether TIER is shown."
  (setf (tier-shown-p tier) t))

(defcommand hide-tier ((tier tier-name))
  "Hide TIER, as SHOW-TIER takes it. Its windows stay where they are, unseen; one
that has the keyboard gives it up. Nothing when TIER is hidden already. Answers
whether TIER is shown."
  ;; The setter settles the seats even when the value does not change.
  (when (tier-shown-p tier)
    (setf (tier-shown-p tier) nil)))

(defcommand toggle-show-tier ((tier tier-name))
  "Hide TIER, as SHOW-TIER takes it, when it is shown, otherwise show it. Answers
whether TIER is shown."
  (if (tier-shown-p tier)
      (hide-tier tier)
      (show-tier tier)))

;;; A stand-in: remove these three when a key can bind a command with its
;;; arguments (DEC-320, IMP-019). Until then a key binds one by name, so
;;; on-screen help can say what the key does; of a closure it can say nothing.
(define-command-family (tier (toggle-show-floats :floats)
                             (toggle-show-pinned :pinned)
                             (toggle-show-pad-tier :pad))
                       "Hide the ~A tier, or show it when it is hidden."
  (toggle-show-tier tier))

;;; Sending a window into an overlay, the pins or a pad, which draws no tiles.
;;; Nothing here shows a tier.

(defun send-float-first-p (window source overlay)
  "True when sending WINDOW, which SOURCE shows, into OVERLAY must float it in SOURCE
first: it tiles there, and OVERLAY is another context that does not hold it
yet. OVERLAY NIL, a pad not yet made, holds nothing. A window in a floating
container is already floating."
  (and (not (eq overlay source))
       (cell-tile-p (context-cell source) window)
       (or (null overlay)
           (not (cell-holds-window-p (context-cell overlay) window)))))

(defun check-sendable (window source overlay)
  "True when WINDOW, which SOURCE shows, can go into OVERLAY, NIL being a pad not
yet made: it is attachable and, when it must float first (SEND-FLOAT-FIRST-P), it is
not suppressed, so that it does, and a box can be lifted for it. Otherwise refuse and return NIL, so nothing half
happens (RV-164 F-4)."
  (cond ((not (and source (attachable-p *wm* window)))
         (refuse "orrery: window ~A cannot be sent now; nothing moved."
                 (window-id window)))
        ((and (send-float-first-p window source overlay)
              (or (member window (cell-suppressed-windows (context-cell source)))
                  (null (lift-box *wm* (context-cell source) (list window)))))
         (refuse "orrery: window ~A could not be floated; nothing moved."
                 (window-id window)))
        (t t)))

(defun send-to-overlay (window source overlay)
  "Send WINDOW, which SOURCE shows, into OVERLAY, the pinned context or a pad, for
the current seat: float it first when SEND-FLOAT-FIRST-P says so, then move it
with the box it was lifted with. Answers MOVE-TO-CONTEXT's outcome, NIL after a
refusal, which changes nothing (CHECK-SENDABLE)."
  (when (check-sendable window source overlay)
    (let ((seat (current-seat)))
      (when (send-float-first-p window source overlay)
        (toggle-floating-in-context *wm* seat (list window) source))
      (move-to-context *wm* seat window overlay source))))

;;; pin and unpin (DEC-318)

(defun pin-window (&optional (window (focused-window)))
  "Move WINDOW, by default the focused one, into the pinned context, floating it
first when it is a tile, and show no tier: the first call of PIN. Answers what
SEND-TO-OVERLAY did, or NIL, silently, without a window or when no shown cell
holds it."
  (when-let* ((window window)
              (source (showing-context window)))
    (send-to-overlay window source (pinned-context *wm*))))

(defcommand pin ()
  "Pin the focused window, so that it stays in view in every context, floating it
first when it is a tile, and show the pins. Answers what PIN-WINDOW did; after a
refusal, or without a window, the pins stay as they were. Unbound by default."
  (let ((outcome (pin-window)))
    (when outcome
      (show-tier :pinned))
    outcome))

(defcommand unpin ()
  "Move the focused window out of the pinned context into the current one, as
MOVE-WINDOW does: the keyboard follows it, and a float is brought into view. Says
whether the window moved or the current context held it already, and answers what
MOVE-WINDOW did. Nothing without a focused window; one that is not pinned is
refused. Unbound by default."
  (when-let ((window (focused-window)))
    (let ((outcome (move-window window (current-context) (pinned-context *wm*))))
      (case outcome
        (:moved
         (warn "unpin: moved window ~A into the current context."
               (window-id window)))
        (:detached
         (warn "unpin: the current context already held window ~A; only unpinned it."
               (window-id window))))
      outcome)))
