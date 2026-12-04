(in-package #:orrery.wm)

;;; Modes on seats: the effective keymap, the transitions between root and a
;;; mode, and the pending switch's steps. A mode is a keymap symbol in the
;;; seat's KEYMAP slot (DEC-053); every way out goes through LEAVE-MODE, which
;;; settles the pending switch (DEC-058). See design § Mode transitions.

(defvar *cancel-keys* (list (parse-key "Escape") (parse-key "Ctrl+g"))
  "Keys injected into every mode that does not opt out; each leaves the mode.")

(defun seat-mode-keymap (seat)
  "The keymap value of SEAT's mode, or NIL at root or once removed."
  (let ((symbol (seat-keymap seat)))
    (and symbol (not (eq symbol '*root-keymap*)) (symbol-value symbol))))

(defun seat-active-keymap (seat)
  "The keymap SEAT's keys are looked up in now: the root keymap at root, the
mode keymap with cancel keys injected in a mode, the empty keymap once
removed."
  (let ((mode (seat-mode-keymap seat)))
    (cond (mode (keymap-with-cancel-keys mode *cancel-keys* 'leave-keymap))
          ((seat-keymap seat) *root-keymap*)
          (t (empty-keymap)))))

(defun leave-mode (seat &key commit)
  "Return SEAT to root. With COMMIT, store SEAT's effective history; otherwise
drop the pending switch. Does nothing at root or once removed."
  (when (seat-mode-keymap seat)
    (when commit
      (setf (seat-%focus-history seat) (seat-focus-history seat)))
    (setf (seat-keymap seat) '*root-keymap*
          (seat-switch seat) nil)))

(defun enter-mode (seat keymap-symbol &optional switch)
  "Make KEYMAP-SYMBOL SEAT's mode. Signal an error, changing nothing, when
KEYMAP-SYMBOL is not a symbol whose value is a keymap. A pending switch is
discarded first; SWITCH, when given, becomes the new one. Entering
*ROOT-KEYMAP* is an exit: SEAT leaves its mode, discarding, and SWITCH is
ignored. When the new mode exits on release of modifiers SEAT knows are up,
leave at once, committing. Does nothing once SEAT is removed."
  (unless (seat-removed-p seat)
    (unless (eq :keymap (target-kind keymap-symbol))
      (error "orrery: ~S is not a symbol whose value is a keymap." keymap-symbol))
    (if (eq keymap-symbol '*root-keymap*)
        (leave-mode seat)
        (progn
          (setf (seat-keymap seat) keymap-symbol
                (seat-switch seat) switch)
          (when (released-p (seat-mode-keymap seat) (seat-modifiers seat) (seat-known seat))
            (leave-mode seat :commit t))))))

(defun leave-every-mode (wm)
  "Return every seat of WM to root, discarding pending switches."
  (dolist (seat (wm-seats wm))
    (leave-mode seat)))

(defun unbound-key (seat)
  "River ate a key no binding matched: a one-shot mode ends, any other stays."
  (when (leaves-on-unbound-p (seat-mode-keymap seat))
    (leave-mode seat)))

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

(defun step-switch (seat direction)
  "Move SEAT's pending switch one place, :NEXT (older) or :PREVIOUS. Does
nothing without a pending switch."
  (when (seat-switch seat)
    (setf (seat-switch seat) (switch-step (seat-switch seat) direction))))

(defun enter-keymap (keymap-symbol)
  "Make KEYMAP-SYMBOL the current seat's mode; does nothing without a seat."
  (let ((seat (current-seat)))
    (when seat
      (enter-mode seat keymap-symbol))))

(defun leave-keymap ()
  "Return the current seat to root, discarding a pending switch."
  (let ((seat (current-seat)))
    (when seat
      (leave-mode seat))))
