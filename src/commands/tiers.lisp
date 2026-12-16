;;;; The tier commands (SL-035): show, hide or toggle one tier of the display: the
;;;; current context's floats, the pinned windows or the current pad. All are
;;;; unbound by default. See design § The tier commands.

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
