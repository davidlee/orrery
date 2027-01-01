(in-package #:orrery.wm)

;;; Pads: a named context outside the sequence, one of which each monitor may
;;; show in its pad position. The two fields the display reads are the monitor's
;;; CURRENT-PAD and PAD-SHOWN-P, and this file is their only writer but one:
;;; INSTALL-RESTORE writes the saved ones (DEC-295; design § Pads).

(defun check-pad-name (wm name)
  "True when NAME may name a pad of WM: a non-empty string no context of WM
holds, or one held by a pad. Otherwise refuse with ENSURE-PAD's message and
return NIL. Changes nothing."
  (if (not (and (stringp name) (plusp (length name))))
      (refuse "orrery: a pad's name is a non-empty string, not ~S." name)
      (let ((holder (find-context wm name)))
        (or (null holder)
            (pad-context-p wm holder)
            (refuse "orrery: ~S is already the name of a context that is not a pad."
                    name)))))

(defun ensure-pad (name &optional (wm *wm*))
  "The pad of WM named NAME, made if there is none: a context of role :PAD
outside the sequence. Refuse, and return NIL, when CHECK-PAD-NAME refuses NAME.
The check comes before ADD-OVERLAY, which writes WM-OVERLAYS at once, so a
refusal leaves no unnamed pad behind."
  (when (check-pad-name wm name)
    (or (find-context wm name)
        (let ((pad (add-overlay wm :pad)))
          (name-context wm pad name)
          pad))))

;;; Where a pad is, and bringing it (design § Pads)

(defun bring-pad (pad monitor &optional (wm *wm*))
  "Bring PAD, a :PAD member of WM's overlays, to MONITOR, and return it: every float of its
other cells goes last into its cell on MONITOR, the child itself, one closed and not yet
reaped included, and each seat remembers it there, in the same place of its history;
every other monitor whose current pad is PAD, connected or not, stops showing it; no cell
of PAD, MONITOR's own included, keeps a guest, so no display takes back a float it had; and
a claim waiting under the key PAD now enters MONITOR's cell. Writes only: the caller
settles the seats (WITH-DEPARTURES). The one place a pad travels."
  (check-pad-context wm pad)
  (let ((here (context-cell pad monitor)))
    (loop for (other . there) in (context-cells pad)
          do (setf (cell-guests there) '())
          unless (eq other monitor)
            do (dolist (child (cell-floating there))
                 (add-floating here child))
               (cell-remove-floats there)
               (move-occurrences wm there here))
    (dolist (other (wm-monitors wm))
      (when (and (not (eq other monitor)) (eq pad (monitor-current-pad other)))
        (setf (monitor-pad-shown-p other) nil
              (monitor-pad-summoner other) nil)))
    (move-window-claim pad monitor wm))
  pad)

(defun pad-monitor (pad &optional (wm *wm*))
  "The monitor of WM where PAD is: the focused one when it shows it, else the connected one
used last that does, else the one used last whose cell of PAD holds a window, else the
focused one."
  (let ((focused (focused-monitor wm)))
    (flet ((shows-p (monitor) (eq pad (shown-pad wm monitor))))
      ;; The focused one is asked first by itself: with nothing connected it is not.
      (or (and (shows-p focused) focused)
          (preferred-monitor wm #'shows-p)
          (find-if (lambda (monitor) (cell-windows (context-cell pad monitor)))
                   (wm-monitors wm))
          focused))))

;;; Summoning a pad

(defun summonable-p (wm cell window)
  "True when a summon may give the keyboard to WINDOW in CELL, a pad's: CELL floats it,
alone or in a floating container, nothing minimises it, and river has not closed it
before the next reap (ATTACHABLE-P)."
  (and (holding-entry (cell-floating cell) window)
       (not (member window (cell-suppressed-windows cell) :test #'eq))
       (attachable-p wm window)))

(defun front-float (cell wm)
  "The first window, in tree order, that SUMMONABLE-P allows in the topmost float of
CELL that has one: the last such entry of FLOATING-ORDER over CELL's floating list,
ordered by the stacking CELL's plan is built from (PLAN-INPUTS). NIL when there is none
\(design § Focus, DEC-283)."
  (some (lambda (entry)
          (find-if (lambda (window) (summonable-p wm cell window))
                   (item-windows (child-item entry))))
        (reverse (floating-order (cell-floating cell)
                                 (history-positions
                                  (plan-inputs-stacking (plan-inputs wm cell)))))))

(defun summon-target (cell seat wm)
  "The window a summon of the pad whose cell is CELL gives the keyboard to SEAT, or NIL:
the first of SEAT's stored history in CELL, else CELL's front float (FRONT-FLOAT), that
SUMMONABLE-P allows. NIL when neither names one: a cell that is empty, or whose
floats are all closed or shaded, makes no request (design § Focus, DEC-283). Stored
history, not SEAT-HISTORY: a pending switch's window is only previewed."
  (or (find-if (lambda (window) (summonable-p wm cell window))
               (history-windows (seat-stored-history seat) cell))
      (front-float cell wm)))

(defun summon-pad (pad seat &optional (wm *wm*) target monitor travel)
  "Make PAD, a :PAD member of WM's overlays, the current pad of MONITOR, by default the
focused one, show it there and return PAD, first bringing it there when TRAVEL
\(BRING-PAD), running the departures over the display the summon leaves (design § Focus,
DEC-284). After them, focus TARGET for SEAT when SUMMONABLE-P allows it in PAD's cell on
MONITOR, else that cell's own window (SUMMON-TARGET), with MONITOR on top: one request,
for that seat only. Record the seat and where its keyboard then is in MONITOR's summoner
\(DEC-283). Summoning the pad already shown focuses it again. Signals an error, changing
nothing, for a context that is not a pad of WM (design § Pads)."
  (check-pad-context wm pad)
  (let ((monitor (or monitor (focused-monitor wm))))
    (with-departures (wm)
      (when travel
        (bring-pad pad monitor wm))
      (setf (monitor-current-pad monitor) pad
            (monitor-pad-shown-p monitor) t))
    (let* ((cell (context-cell pad monitor))
           (window (cond ((null seat) nil)
                         ((and target (summonable-p wm cell target)) target)
                         (t (summon-target cell seat wm)))))
      (when window
        (user-focus seat window wm monitor))
      (setf (monitor-pad-summoner monitor)
            (and seat (multiple-value-call #'list seat (keyboard-focus seat wm))))))
  pad)

;;; Showing and hiding a pad

(defun pad-shown-p (&optional (wm *wm*) (monitor (focused-monitor wm)))
  "True when the current pad of MONITOR of WM, by default the focused one, is in its
stack, empty or covered."
  (and (monitor-current-pad monitor) (monitor-pad-shown-p monitor)))

(defun (setf pad-shown-p) (shown-p &optional (wm *wm*) (monitor (focused-monitor wm)))
  "Show the current pad of MONITOR of WM, by default the focused one, when SHOWN-P is
true, without a focus request, or hide it, keeping it current and clearing the monitor's
summoner; either way run the departures over the display the write leaves (DEC-284,
DEC-283). Showing with no current pad is refused."
  (if (or (not shown-p) (monitor-current-pad monitor))
      (with-departures (wm)
        (unless shown-p
          (setf (monitor-pad-summoner monitor) nil))
        (setf (monitor-pad-shown-p monitor) (and shown-p t)))
      (refuse "orrery: no pad is current; nothing to show.")))

(defun shown-pad (&optional (wm *wm*) (monitor (focused-monitor wm)))
  "The current pad of MONITOR of WM, by default the focused one, when it is shown there
\(PAD-SHOWN-P), else NIL: the query a toggle reads."
  (and (pad-shown-p wm monitor) (monitor-current-pad monitor)))

;;; A window arriving in a pad

(defun pad-arrival (pad window &optional (wm *wm*))
  "Settle WINDOW's arrival in PAD as a pad operation (WITH-DEPARTURES): when PAD is
still shown on the monitor whose cell of it WINDOW landed in, that monitor's summoner's
seat is live, and that seat's keyboard is still on the window and cell the summon left it
on, focus WINDOW for that seat; otherwise request nothing. The claim records the launch
and the focus belongs to the latest summon, so a late window takes no keyboard the user
has moved or hidden away (design § A pad's claim, DEC-283). Returns NIL."
  (with-departures (wm)
    (alexandria:when-let
        (monitor (find-if (lambda (monitor)
                            (cell-holds-window-p (context-cell pad monitor) window))
                          (wm-monitors wm)))
      (destructuring-bind (&optional seat summoned-window summoned-cell)
          (monitor-pad-summoner monitor)
        (when (and (eq pad (shown-pad wm monitor))
                   (member seat (live-seats wm) :test #'eq)
                   (multiple-value-bind (focused where) (keyboard-focus seat wm)
                     (and (eq summoned-window focused)
                          (eq summoned-cell where)))
                   (attachable-p wm window))
          (user-focus seat window wm)))))
  nil)
