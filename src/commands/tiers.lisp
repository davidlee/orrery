;;;; The tier commands (SL-035): show, hide or toggle one tier of the display, the
;;;; current context's floats, the pinned windows or the current pad; send a
;;;; selection into an overlay; pin and unpin. See design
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

;;; Sending a selection into an overlay, the pins or a pad, which draws no tiles.
;;; Nothing here shows a tier.

(defun send-float-first-p (items source overlay)
  "True when sending ITEMS must float them in SOURCE first: they tile there, and
OVERLAY, NIL being a pad not yet made, is another context that lacks some
window of theirs."
  (and (cell-tile-p (context-cell source (focused-monitor)) (first items))
       (not (context-holds-all-p overlay items))))

(defun sendable-box (window source)
  "The box WINDOW, which SOURCE holds, would float in elsewhere: its own for a
plain float, LIFT-BOX's for a tile, LEAVING-BOX's for a window in a floating
container. NIL when there is none, as for one that is minimised."
  (let* ((cell (context-cell source (focused-monitor)))
         (own (floating-entry (cell-floating cell) window)))
    (cond (own (child-box own))
          ((cell-tile-p cell window)
           (and (not (member window (cell-suppressed-windows cell)))
                (lift-box *wm* cell (list window))))
          (t (leaving-box *wm* cell window)))))

(defun check-sendable (items source overlay)
  "True when ITEMS can go into OVERLAY whole; otherwise refuse, return NIL."
  (let ((cell (and source (context-cell source (focused-monitor))))
        (unattachable (find-if-not (lambda (window)
                                     (and source (attachable-p *wm* window)))
                                   (items-windows items))))
    (cond (unattachable
           (refuse "orrery: window ~A cannot be sent now; nothing moved."
                   (window-id unattachable)))
          ((context-holds-all-p overlay items) t)
          ((one-window-p items)
           (or (and (sendable-box (first items) source) t)
               (refuse "orrery: window ~A could not be floated; nothing moved."
                       (window-id (first items)))))
          ((not (cell-tile-p cell (first items)))
           (check-float-shape items source overlay))
          ((some #'item-embeds items)
           (refuse "orrery: a float shows no embed; nothing moved."))
          ((some (lambda (item)
                   (subsetp (item-windows item) (cell-suppressed-windows cell) :test #'eq))
                 items)
           (refuse "orrery: a minimised item cannot float; nothing moved."))
          ((null (lift-box *wm* cell items))
           (refuse "orrery: the selection could not be floated; nothing moved."))
          (t t))))

(defun send-to-overlay (items source overlay)
  "Send ITEMS into OVERLAY as one float. The outcome and what arrived, as
MOVE-FLOAT-TO-CELL answers; NIL after a refusal."
  (when (check-sendable items source overlay)
    (let ((seat (current-seat)))
      (cond ((eq overlay source) :unchanged)
            ((context-holds-all-p overlay items)
             (detach-held *wm* (items-windows items)
                          (context-cell overlay (focused-monitor))
                          (context-cell source (focused-monitor))))
            (t
             (when (send-float-first-p items source overlay)
               (toggle-floating-in-cell *wm* seat items
                                        (context-cell source (focused-monitor))))
             (if (one-window-p items)
                 (move-window-to-cell *wm* seat (first items)
                                      (context-cell overlay (focused-monitor))
                                      (context-cell source (focused-monitor)))
                 (move-float-to-cell
                  *wm* seat
                  (child-item (holding-entry
                               (cell-floating (context-cell source (focused-monitor)))
                               (first (items-windows items))))
                  (context-cell overlay (focused-monitor))
                  (context-cell source (focused-monitor)))))))))

;;; pin and unpin (DEC-318)

(defun pin-window (&optional (window (focused-window)))
  "Move WINDOW, by default the focused one, into the pinned context, floating it
first when it is a tile, and show no tier: the first call of PIN. Answers what
SEND-TO-OVERLAY did, or NIL, silently, without a window or when no shown cell
holds it."
  (when-let* ((window window)
              (source (holding-context window)))
    (send-to-overlay (list window) source (pinned-context *wm*))))

(defcommand pin ()
  "Pin the selection, so that it stays in view in every context, floating it as
one first when it tiles, and show the pins.

It is the run, else the outlined container, else the focused window. Answers what
SEND-TO-OVERLAY did; after a refusal, or without a window, the pins stay as they
were."
  (when-let ((items (movable-run)))
    (let ((outcome (send-to-overlay items (focused-context) (pinned-context *wm*))))
      (when outcome
        (show-tier :pinned))
      outcome)))

(defun warn-move-outcome (outcome command windows arrived destination verb)
  "Say what moving WINDOWS to DESTINATION, a phrase, did, as COMMAND: :MOVED,
naming the item ARRIVED, or :DETACHED when DESTINATION held them already and
the move only VERB them, VERB a past participle. Answers OUTCOME."
  (case outcome
    (:moved
     (if (container-p arrived)
         (warn "~A: moved container ~A (~D windows) into ~A."
               command (container-id arrived) (length (item-windows arrived))
               destination)
         (warn "~A: moved window ~A into ~A."
               command (window-id arrived) destination)))
    (:detached
     (if (rest windows)
         (warn "~A: ~A already held the ~D windows; only ~A them."
               command destination (length windows) verb)
         (warn "~A: ~A already held window ~A; only ~A it."
               command destination (window-id (first windows)) verb))))
  outcome)

(defcommand unpin ()
  "Move the selection out of the pinned context into the current one: one window
as MOVE-WINDOW does, a floating container whole and still floating. The keyboard
follows it, and a float is brought into view.

It is the run, else the outlined container, else the focused window. Says what
moved, or that the current context held it already, and answers the outcome of the
move. Nothing without a focused window; a selection that is not pinned is refused.
Unbound by default."
  (when-let ((items (movable-run)))
    (let ((source (pinned-context *wm*)))
      (if (or (one-window-p items)
              (eq (focused-context) source))
          (multiple-value-bind (outcome arrived)
              (move-floating-items items (current-context) source)
            (warn-move-outcome outcome "unpin" (items-windows items) arrived
                               "the current context" "unpinned"))
          (refuse "orrery: the selection is not pinned; nothing moved.")))))
