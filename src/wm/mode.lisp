(in-package #:orrery.wm)

;;; Modes on seats: the effective keymap, the transitions between root and a
;;; mode, and the steps of the gesture a mode serves. A mode is a keymap symbol in the
;;; seat's KEYMAP slot (DEC-053); every way out goes through LEAVE-MODE, which
;;; ends the gesture (DEC-058). See design § Mode transitions.

(defvar *cancel-keys* (mapcar #'parse-key '("Escape" "Ctrl+g" "space"))
  "Keys and buttons injected into every mode that does not opt out; each leaves
the mode.")

(defun seat-mode-keymap (seat)
  "The keymap value of SEAT's mode, or NIL at root or once removed."
  (let ((symbol (seat-keymap seat)))
    (and symbol (not (eq symbol '*root-keymap*)) (symbol-value symbol))))

(defun seat-active-keymap (seat)
  "The keymap SEAT's keys are looked up in now: the root keymap at root, the
mode keymap with cancel keys injected in a mode, then the root keymap's other keys
when the mode falls through, and the empty keymap once removed."
  (let ((mode (seat-mode-keymap seat)))
    (cond (mode (keymap-with-fallthrough
                 (keymap-with-cancel-keys mode *cancel-keys* 'leave-keymap)
                 *root-keymap*))
          ((seat-keymap seat) *root-keymap*)
          (t (empty-keymap)))))

(defun leave-mode (seat &key commit)
  "Return SEAT to root, ending the gesture its mode serves. With COMMIT, commit
the pending gesture (COMMIT-PENDING: a suppressed candidate restored, then the
history raised), and forget what was sent, so the next SEND-FOCUS sends the
focus: the switcher commit takes the keyboard back (DEC-129). Does nothing at
root or once removed."
  (when (seat-mode-keymap seat)
    (when commit
      (commit-pending seat)
      (forget-sent-focus seat))
    (setf (seat-keymap seat) '*root-keymap*
          (seat-gesture seat) nil)))

(defun end-gesture (seat)
  "Leave SEAT's mode when it serves a gesture, a pending switch or step or
:SELECTING, discarding a pending gesture uncommitted (DEC-132); leave any other
mode up. For what the user does in place of finishing the gesture."
  (when (seat-gesture seat)
    (leave-mode seat)))

(defun discard-pending (seat)
  "Leave SEAT's mode when it serves a pending switch or step, uncommitted; leave
selection-mode and any other mode up. Nothing when SEAT is NIL."
  (when (seat-pending seat)
    (leave-mode seat)))

(defun enter-mode (seat keymap-symbol &optional gesture)
  "Make KEYMAP-SYMBOL SEAT's mode, serving GESTURE, a pending switch or step
or :SELECTING, when given. Signal an error, changing nothing, when KEYMAP-SYMBOL is
not a symbol whose value is a keymap. A mode already up is left first (DEC-058).
Entering *ROOT-KEYMAP* is an exit: SEAT leaves its mode, discarding, and GESTURE is
ignored. When the new mode exits on release of modifiers SEAT knows are up, leave
at once, committing. Does nothing once SEAT is removed."
  (unless (seat-removed-p seat)
    (unless (eq :keymap (target-kind keymap-symbol))
      (error "orrery: ~S is not a symbol whose value is a keymap." keymap-symbol))
    (leave-mode seat)
    (unless (eq keymap-symbol '*root-keymap*)
      (setf (seat-keymap seat) keymap-symbol
            (seat-gesture seat) gesture)
      (when (released-p (seat-mode-keymap seat) (seat-modifiers seat) (seat-known seat))
        (leave-mode seat :commit t)))))

(defun leave-every-mode (wm)
  "Return every seat of WM to root, discarding pending switches."
  (dolist (seat (wm-seats wm))
    (leave-mode seat)))

(defun unbound-key (seat)
  "River ate a key no binding matched: a one-shot mode ends, any other stays."
  (when (leaves-on-unbound-p (seat-mode-keymap seat))
    (leave-mode seat)))

(defun held-modifiers (seat)
  "The modifier bits known and down on SEAT; an unknown bit reads as up, unlike
RELEASED-P."
  (logand (seat-known seat) (seat-modifiers seat)))

(defun alt-held-p (seat)
  "True when Alt is among SEAT's HELD-MODIFIERS."
  (logtest (modifier-bits "Alt") (held-modifiers seat)))

(defun modifiers-changed (seat new)
  "Record NEW, the modifier bits of river's latest update for SEAT, and end an
on-release mode whose held modifiers are now up, committing its switch. The
update is a sample of every watched bit, so KNOWN becomes the mask watched.
The last update is the seat's state: orrery supports one keyboard group per
seat. A modifier held on one keyboard and pressed and released on another ends
the mode and commits. This is documented, not detected."
  (setf (seat-modifiers seat) new
        (seat-known seat) (seat-watched seat))
  (when (released-p (seat-mode-keymap seat) new (seat-known seat))
    (leave-mode seat :commit t)))

(defun step-switch (seat direction &optional (wm *wm*))
  "Move SEAT's pending switch, :NEXT (older) or :PREVIOUS, to the next candidate that
a shown cell of WM holds (DEC-479). One that closed is passed over too: its cell holds
it until it is reaped. Without a WM every candidate is offered. Does nothing without a
pending switch."
  (when (seat-switch seat)
    (setf (seat-gesture seat)
          (switch-step (seat-switch seat) direction
                       (lambda (occurrence)
                         (let ((window (occurrence-window occurrence)))
                           (or (null wm)
                               (and (not (window-closed-p window))
                                    (showing-cell window wm)))))))))
