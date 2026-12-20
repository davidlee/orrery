(in-package #:orrery.wm)

;;; Pads: a named context outside the sequence, one of which the display may
;;; show in its pad position. The two fields the display reads are
;;; WM-CURRENT-PAD and WM-PAD-SHOWN-P, and this file is their only writer
;;; but one: INSTALL-RESTORE writes the saved ones (DEC-295; design § Pads and
;;; the shown pad).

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

;;; Every pad operation is a departure (DEC-284): what follows is the one place
;;; that settles seats after a write to what the display shows. A seat whose
;;; focus left what the display draws drops its stored pointer, and a preview of
;;; a window the write moved or hid is discarded. The writers below run inside
;;; WITH-DEPARTURES, and MOVE-WINDOW-TO-CONTEXT runs it for a pad at either end.
;;; LEAVE-MODE is defined in mode.lisp, after this file; declaring it here keeps
;;; the calls below free of undefined-function warnings.
(declaim (ftype (function (t &key (:commit t)) t) leave-mode))

(defmacro with-departures ((wm) &body body)
  "Run BODY, a write to what WM's display shows, then settle every live
seat against the stack BODY left (DEC-284). Each seat's pending candidate, its
window and the cell that window resolves to, is captured before BODY and
compared after it."
  (let ((w (gensym "WM"))
        (captured (gensym "CAPTURED")))
    `(let* ((,w ,wm)
            (,captured (capture-departures ,w)))
       (multiple-value-prog1 (progn ,@body)
         (settle-departures ,w ,captured)))))

(defun capture-departures (wm)
  "What every live seat of WM previews now, for SETTLE-DEPARTURES to compare
with what it previews once the display has been written: an alist of (SEAT
CANDIDATE), CANDIDATE being its PENDING-CANDIDATE. A pending switch is captured
even when its candidate does not resolve, NIL then, so that any write ends it; a
step that does not resolve previews nothing and captures nothing, so a write
leaves it pending (design § Discard and mid-gesture changes). A seat with no
pending gesture captures nothing (DEC-284)."
  (loop for seat in (live-seats wm)
        for candidate = (pending-candidate seat wm)
        when (or candidate (seat-switch seat))
          collect (list seat candidate)))

(defun departed-cell-p (wm seat cell)
  "True when SEAT's stored pointer to CELL must go after a write to the display
\(DEC-284): WM no longer shows CELL, or CELL is an overlay cell where none of the
windows SEAT's stored history remembers may take the focus (FOCUSABLE-WINDOWS).
Membership and marks only,
read against no plan, so a fullscreen window drawn over an overlay leaves the
pointer; the history is kept."
  (or (not (member cell (shown-cells wm) :test #'eq))
      (and (overlay-cell-p wm cell)
           (not (intersection (history-windows (seat-stored-history seat) cell)
                              (focusable-windows wm cell)
                              :test #'eq)))))

(defun settle-departures (wm captured)
  "Settle every live seat of WM against the display a write left
\(DEC-284). Each seat drops its stored pointer when DEPARTED-CELL-P holds of
the cell it names: the pointer rule. A seat in CAPTURED, the alist
CAPTURE-DEPARTURES returned, also ends its gesture uncommitted unless it previews
the captured candidate still, the same window in the same cell: the preview rule.
So a gesture gone, another window, another cell or none ends it, and a preview
whose window survives where it was is kept. Returns NIL."
  (dolist (seat (live-seats wm))
    (forget-active-cell seat (lambda (cell) (departed-cell-p wm seat cell)))
    (let ((preview (assoc seat captured)))
      (when preview
        (let ((before (second preview)))
          (unless (and before (equal before (pending-candidate seat wm)))
            (leave-mode seat)))))))

;;; Summoning a pad

(defun summonable-p (wm cell window)
  "True when a summon may give the keyboard to WINDOW in CELL, a pad's: it is an
open float there, neither shaded nor closed by river before the next reap
\(ATTACHABLE-P)."
  (let ((entry (floating-entry (cell-floating cell) window)))
    (and entry
         (not (minimised-p entry))
         (attachable-p wm window))))

(defun front-float (cell wm)
  "The window of the float CELL draws on top, among those SUMMONABLE-P allows:
the last such entry of FLOATING-ORDER over CELL's floating list, ordered by the
stacking CELL's plan is built from (PLAN-INPUTS). NIL when there is none (design
§ Focus, DEC-283)."
  (loop for entry in (reverse (floating-order
                               (cell-floating cell)
                               (history-positions
                                (plan-inputs-stacking (plan-inputs wm cell)))))
        for window = (child-item entry)
        when (summonable-p wm cell window)
          return window))

(defun summon-target (pad seat wm)
  "The window a summon of PAD gives the keyboard to SEAT, or NIL: the first of
SEAT's stored history in PAD's cell, else PAD's front float (FRONT-FLOAT), that
SUMMONABLE-P allows. NIL when neither names one: a pad that is empty, or whose
floats are all closed or shaded, makes no request (design § Focus, DEC-283). Stored history, not SEAT-HISTORY: a pending switch's window
is only previewed."
  (let ((cell (context-cell pad)))
    (or (find-if (lambda (window) (summonable-p wm cell window))
                 (history-windows (seat-stored-history seat) cell))
        (front-float cell wm))))

(defun summon-pad (pad seat &optional (wm *wm*))
  "Make PAD, a :PAD member of WM's overlays, WM's current pad and show it, and
return PAD, running the departures over the display the summon leaves
\(design § Focus, DEC-284). After them, focus PAD's window for SEAT, one request
for that seat only, and record the seat and where its keyboard then is in
WM-PAD-SUMMONER (DEC-283). Summoning the pad already shown focuses it again.
Signals an error, changing nothing, for a context that is not a pad of WM
\(design § The shown pad)."
  (check-pad-context wm pad)
  (with-departures (wm)
    (setf (wm-current-pad wm) pad
          (wm-pad-shown-p wm) t))
  (let ((target (and seat (summon-target pad seat wm))))
    (when target
      (user-focus seat target wm))
    (setf (wm-pad-summoner wm)
          (and seat (multiple-value-call #'list seat (keyboard-focus seat wm)))))
  pad)

;;; Showing and hiding a pad or a tier

(defun pad-shown-p (&optional (wm *wm*))
  "True when WM's current pad is in the display stack, empty or covered."
  (and (wm-current-pad wm) (wm-pad-shown-p wm)))

(defun (setf pad-shown-p) (shown-p &optional (wm *wm*))
  "Show WM's current pad when SHOWN-P is true, without a focus request, or hide
it, keeping it current and clearing WM-PAD-SUMMONER; either way run the
departures over the display the write leaves (DEC-284, DEC-283). Showing with no
current pad is refused."
  (if (or (not shown-p) (wm-current-pad wm))
      (with-departures (wm)
        (unless shown-p
          (setf (wm-pad-summoner wm) nil))
        (setf (wm-pad-shown-p wm) (and shown-p t)))
      (refuse "orrery: no pad is current; nothing to show.")))

(defun shown-pad (&optional (wm *wm*))
  "WM's current pad when it is shown (PAD-SHOWN-P), else NIL: the query a toggle
reads."
  (and (pad-shown-p wm) (wm-current-pad wm)))

(defun tier-shown-p (tier-name &optional (wm *wm*))
  "True when WM shows the tier TIER-NAME names: :FLOATS, the current context's own
floats, :PINNED, the pinned windows, or :PAD, the current pad (PAD-SHOWN-P). It
takes a name, not a TIER value, which is one layer of one cell. Any other name is
an error."
  (ecase tier-name
    (:floats (context-floats-shown-p (current-context wm)))
    (:pinned (context-floats-shown-p (pinned-context wm)))
    (:pad (pad-shown-p wm))))

(defun (setf tier-shown-p) (shown-p tier-name &optional (wm *wm*))
  "Show the tier TIER-NAME names, as TIER-SHOWN-P takes it and not a TIER value,
when SHOWN-P is true, or hide it, and return the value stored, T or NIL. Its
windows stay in their cell. The seats are settled whether or not the value changes
\(WITH-DEPARTURES). :PAD is (SETF PAD-SHOWN-P): showing with no current pad is
refused, returns NIL and changes nothing."
  (flet ((show-floats (context)
           (with-departures (wm)
             (setf (context-floats-shown-p context) (and shown-p t)))))
    (ecase tier-name
      (:floats (show-floats (current-context wm)))
      (:pinned (show-floats (pinned-context wm)))
      (:pad (setf (pad-shown-p wm) shown-p)))))

(defun reveal-float (window &optional (wm *wm*))
  "Show the current context's floats when one of them holds WINDOW, whatever
other cell shows it. Write nothing when they are shown. Answer T when the
context floats WINDOW, else NIL."
  (when (holding-entry (cell-floating (presented-cell wm)) window)
    (unless (tier-shown-p :floats wm)
      (setf (tier-shown-p :floats wm) t))
    t))

(defun pad-arrival (pad window &optional (wm *wm*))
  "Settle WINDOW's arrival in PAD as a pad operation (WITH-DEPARTURES): when
PAD is still the shown pad, WM-PAD-SUMMONER's seat is live, and that seat's
keyboard is still on the window and cell the summon left it on, focus WINDOW
for that seat; otherwise request nothing. The claim records the launch and the
focus belongs to the latest summon, so a late window takes no keyboard the user
has moved or hidden away (design § A pad's claim, DEC-283). Returns NIL."
  (with-departures (wm)
    (let* ((summoner (wm-pad-summoner wm))
           (seat (first summoner))
           (summoned-window (second summoner))
           (summoned-cell (third summoner)))
      (when (and (eq pad (shown-pad wm))
                 (member seat (live-seats wm) :test #'eq)
                 (multiple-value-bind (focused where) (keyboard-focus seat wm)
                   (and (eq summoned-window focused)
                        (eq summoned-cell where)))
                 (attachable-p wm window)
                 (cell-holds-window-p (context-cell pad) window))
        (user-focus seat window wm))))
  nil)
