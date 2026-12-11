(in-package #:orrery.wm)

;;; Seats: river keyboards, their keymaps and their focus histories. Focus is
;;; per seat, each an MRU list of occurrences: one window in one cell
;;; (DEC-008, DEC-095). A seat does not know which cell is current. Each reader
;;; that depends on it takes the cell as an argument and passes it on unread.
;;; See design § Seats, reconciliation and dispatch and § Focus.

(defstruct (seat (:constructor make-seat (proxy)))
  "A river seat and what orrery knows about it."
  proxy                                       ; river-seat-v1
  (keymap '*root-keymap*)                     ; active keymap symbol; NIL once removed
  (gesture nil)                               ; what its mode is doing: a pending
                                              ; switch, a span, or NIL
  (modifiers 0)                               ; last modifier bits river reported
  (watched 0)                                 ; the mask last sent with modifiers_watch
  (known 0)                                   ; the bits MODIFIERS can vouch for
  (pointer-position nil)                      ; (x . y) global logical, or NIL
  (shell-interaction nil)                     ; the shell surface river named last, or NIL
  (drag nil)                                  ; a drag, :ending, or NIL
  (eating-p nil)                              ; whether the last eat request was ensure
  (xkb-seat nil)                              ; river_xkb_bindings_seat_v1, or NIL
  (layer-seat nil)                            ; river_layer_shell_seat_v1, or NIL
  (sent-focus nil)                            ; the window last sent focus_window, NIL,
                                              ; or :RESTORED after a restore (sends at once)
  (sent-cursor-theme nil)                     ; the theme last sent set_xcursor_theme, or NIL
  (bindings (make-hash-table :test 'equalp))  ; designator -> binding object
  (%focus-history '() :type list)             ; occurrences; read with SEAT-HISTORY
  ;; the seat selection, or NIL; opaque here (src/model/selection.lisp); read
  ;; with SEAT-SELECTION
  (%selection nil)
  (removed-p nil))

(defvar *root-keymap* (empty-keymap)
  "The keymap a seat uses at root (DEC-005). defkeymap fills it.")

(defvar *seat* nil
  "The seat the running binding is for, or NIL outside a press.")

(defun seat-history (seat)
  "SEAT's occurrences, most recent first; NIL when SEAT is NIL. While a switch
is pending, the stored history with its candidate raised (DEC-058); writers
keep writing the stored history."
  (and seat (effective-history (seat-%focus-history seat) (seat-switch seat))))

(defun commit-switch (seat)
  "Store SEAT's pending switch as its focus history, the candidate raised, so
no other cell's occurrences are lost (DEC-104). NIL when SEAT is NIL or nothing
is pending, else the history it stored. Leaves the switch in place: the caller
ends it (LEAVE-MODE)."
  (when (and seat (seat-switch seat))
    (setf (seat-%focus-history seat) (seat-history seat))))

(defun seat-selection (seat)
  "The selection SEAT has made, or NIL, as when SEAT is NIL; opaque here
(src/model/selection.lisp)."
  (and seat (seat-%selection seat)))

(defun (setf seat-selection) (selection seat)
  "Make SELECTION SEAT's selection, replacing any; return SELECTION."
  (setf (seat-%selection seat) selection))

(defun seat-switch (seat)
  "SEAT's pending switch, or NIL."
  (let ((gesture (seat-gesture seat)))
    (and (pending-switch-p gesture) gesture)))

(defun seat-span (seat)
  "The span SEAT is making with its selection, or NIL, as when SEAT is NIL."
  (let ((gesture (and seat (seat-gesture seat))))
    (and (seat-span-p gesture) gesture)))

(defun seat-stored-history (seat)
  "SEAT's stored focus history, ignoring a pending switch; NIL when SEAT is
NIL. For identity checks only (DEC-083): compare it with EQ."
  (and seat (seat-%focus-history seat)))

(defun seat-focus-history (seat cell)
  "The windows SEAT has focused in CELL, most recent first; '() when SEAT is
NIL. What the plan and the commands read."
  (history-windows (seat-history seat) cell))

(defun seat-focus (seat cell)
  "The window SEAT has in focus in CELL, or NIL, as when SEAT is NIL."
  (first (seat-focus-history seat cell)))

(defun call-with-selection (function seat cell &rest arguments)
  "Call FUNCTION with what the model resolves a selection from, SEAT's in CELL:
the selection, CELL's tree, SEAT's focus in CELL and its stored history, then
ARGUMENTS. Return its values. Without a SEAT all but the tree are NIL."
  (apply function (seat-selection seat) (cell-tree cell) (seat-focus seat cell)
         (seat-stored-history seat) arguments))

(defun previous-window (seat cell)
  "The window SEAT had in focus in CELL before its focus, or NIL."
  (second (seat-focus-history seat cell)))

(defun (setf seat-focus) (window seat cell)
  "Give SEAT the focus on WINDOW in CELL: raise the occurrence in the stored
history. While a switch is pending, SEAT-FOCUS still reads its candidate.
Returns WINDOW."
  (setf (seat-%focus-history seat)
        (mru-raise (seat-%focus-history seat) (occurrence cell window)))
  window)

(defun take-focus (seat cell window)
  "Focus WINDOW for SEAT in CELL as the user asked: (SETF SEAT-FOCUS), then
FORGET-SENT-FOCUS, so SEND-FOCUS sends it even when it is unchanged."
  (setf (seat-focus seat cell) window)
  (forget-sent-focus seat))

(defun user-focus (seat cell window)
  "Focus WINDOW for SEAT in CELL as the user chose it directly: END-GESTURE,
then TAKE-FOCUS."
  (end-gesture seat)
  (take-focus seat cell window))

(defun click-focus (seat window)
  "Focus WINDOW for SEAT when a presented cell holds it, tiled or floating, by
USER-FOCUS. Otherwise nothing (DEC-020)."
  (let ((cell (showing-cell window)))
    (when (and cell (not (seat-removed-p seat)))
      (user-focus seat cell window))))

;;; A press on a strip. River hit tests the frame it has on screen, so a press
;;; names a shell surface of that frame and nothing else: the live table is what
;;; resolves it (design § Act on River's chosen surface).

(defun named-chrome-surface (wm role)
  "The live chrome-surface whose river role is ROLE, or nil: a surface river has
unmapped takes no press by name."
  (loop for chrome-surface being the hash-values of (wm-chrome wm)
        when (eq role (chrome-surface-role chrome-surface))
          return chrome-surface))

(defun strip-activation-holds-p (activation cell)
  "Whether ACTIVATION, read off a plan of CELL, still holds in CELL: the window
it names is its subject or inside it, and that subject is still in the cell's
tree. A window gone, moved out of its subject or moved out of the cell leaves
the strip stale."
  (let ((window (strip-activation-window activation))
        (subject (strip-activation-subject activation)))
    (and (or (eq subject window) (inside-p window subject))
         (inside-p subject (cell-tree cell)))))

(defun press-strip (wm seat role)
  "Act on a press river reported on ROLE for SEAT: focus the window the strip
names, by CLICK-FOCUS. An item taking no press, one whose cell is no longer the
current one and one that no longer holds its window give no focus action."
  (let* ((chrome-surface (named-chrome-surface wm role))
         (activation (and chrome-surface
                          (chrome-item-activation (chrome-surface-item chrome-surface))))
         (cell (presented-cell wm)))
    (when (and activation
               (eq cell (strip-activation-cell activation))
               (strip-activation-holds-p activation cell))
      (click-focus seat (strip-activation-window activation)))))

(defun press-strips (wm)
  "Act on the shell surface interactions river reported since the last manage
sequence: the primary seat's press on a strip focuses what it stands for. A
press another seat holds is dropped, its own focus being none of orrery's
business, and the recording is consumed either way, so no press is acted on
twice."
  (dolist (seat (wm-seats wm))
    (let ((role (shiftf (seat-shell-interaction seat) nil)))
      (when (and role (eq seat (primary-seat wm)))
        (press-strip wm seat role)))))

(defun remember-window (seat cell window)
  "Add WINDOW in CELL to SEAT's history last when it is not there already,
leaving the focus alone: an attach to a cell that is not current. Returns
WINDOW."
  (setf (seat-%focus-history seat)
        (history-append (seat-%focus-history seat) (occurrence cell window)))
  window)

(defun replace-stored-history (seat occurrences)
  "Make OCCURRENCES, most recent first, the whole of SEAT's stored focus
history, replacing what it held: the one writer a restore maps a saved focus
through, since the history of the process a restore follows is not this one's.
Returns OCCURRENCES."
  (setf (seat-%focus-history seat) occurrences))

(defun forget-occurrences (wm predicate)
  "Drop the occurrences PREDICATE accepts from every seat in WM, removed seats
included, and from each pending switch. A seat whose focus went falls back to
the next window of its own history in that cell."
  (dolist (seat (wm-seats wm))
    (setf (seat-%focus-history seat)
          (history-drop (seat-%focus-history seat) predicate))
    (when (seat-switch seat)
      (setf (seat-gesture seat) (switch-drop (seat-switch seat) predicate)))))

(defun mark-seat-removed (seat)
  "Record that river removed SEAT: no keymap, no gesture, no drag and no
press on a strip still to act on. The drag slot goes with the seat it would be
ended on, so no op_end is sent (DEC-120). Reconcile destroys its bindings and
REAP-REMOVED-SEATS its proxy (DEC-007)."
  (setf (seat-removed-p seat) t
        (seat-keymap seat) nil
        (seat-gesture seat) nil
        (seat-drag seat) nil
        (seat-shell-interaction seat) nil))

(defun primary-seat (wm)
  "The first seat in WM that river has not removed, or NIL."
  (first (live-seats wm)))

(defun live-seats (wm)
  "The seats of WM that river has not removed. A removed seat gets no per-seat
object: anything made for it is inert, and REAP-REMOVED-SEATS destroys what it
has."
  (remove-if #'seat-removed-p (wm-seats wm)))

(defun current-seat (&optional (wm *wm*))
  "*SEAT* when a binding is running, else the primary seat: the first seat
in WM that is not removed, or NIL. On the WM thread only."
  (or *seat*
      (progn (check-wm-thread wm)
             (primary-seat wm))))

(defun reap-removed-seats (wm)
  "Destroy each removed seat's bindings-seat and layer-shell seat, then its seat
proxy, and drop its record. Its bindings went earlier, when the keymap was
reconciled (DEC-007). No cancel is sent: the eat flag goes with river's seat."
  (let ((live '()))
    (dolist (seat (wm-seats wm))
      (cond ((seat-removed-p seat)
             (when (seat-xkb-seat seat)
               (river-xkb-bindings-seat-v1-destroy (seat-xkb-seat seat))
               (setf (seat-xkb-seat seat) nil))
             (when (seat-layer-seat seat)
               (river-layer-shell-seat-v1-destroy (seat-layer-seat seat))
               (setf (seat-layer-seat seat) nil))
             (river-seat-v1-destroy (seat-proxy seat)))
            (t (push seat live))))
    (setf (wm-seats wm) (nreverse live))))

(defun send-focus (wm)
  "Tell river the focus of each seat whose focus in the current cell differs
from what was last sent to it: focus_window for a window, clear_focus when the
seat has none. The manage sequence runs this last, so a command's focus change,
the fallback after a closed window and an emptied cell are all sent (DEC-008).
Unchanged focus is not sent again: in the manage sequence that gives a layer
surface non-exclusive focus, a focus_window would take the keyboard back from
it. A seat that has never had a focus has NIL in both and sends nothing.
SENT-FOCUS is written after the request succeeds: focus_window is idempotent, so
a failed send is tried again."
  (let ((cell (presented-cell wm)))
    (dolist (seat (wm-seats wm))
      (let ((focus (seat-focus seat cell)))
        (unless (eq focus (seat-sent-focus seat))
          (if focus
              (river-seat-v1-focus-window (seat-proxy seat)
                                          (window-proxy focus))
              (river-seat-v1-clear-focus (seat-proxy seat)))
          (setf (seat-sent-focus seat) focus))))))

(defun forget-sent-focus (seat)
  "Make the next SEND-FOCUS send SEAT's focus, whatever was last sent: river
reported that no layer surface holds the keyboard, so orrery's window takes it
back."
  (setf (seat-sent-focus seat) nil))

;;; The per-seat objects: one river_layer_shell_seat_v1 and one
;;; river_xkb_bindings_seat_v1 per live seat, each made by a get_seat request.

(defmacro ensure-seat-object (place class (object) &body get-seat)
  "PLACE's object; when PLACE is NIL, a new object of CLASS, bound to OBJECT for
GET-SEAT, which sends the get_seat request. The object is stored before
get_seat is sent, so a failed send is never followed by a second get_seat on a
live seat, a protocol error. PLACE's subforms are evaluated more than once."
  `(or ,place
       (let ((,object (make-instance ,class)))
         (setf ,place ,object)
         ,@get-seat
         ,object)))

;;; The layer-shell seat: one river_layer_shell_seat_v1 per live seat while the
;;; layer-shell global is bound. Its events say when a layer surface holds the
;;; keyboard (IMP-039).

(defun reconcile-layer-seats (wm)
  "Give each live seat of WM a layer-shell seat if it has none, when WM has the
layer-shell global."
  (let ((layer-shell (wm-layer-shell wm)))
    (when layer-shell
      (dolist (seat (live-seats wm))
        (ensure-seat-object (seat-layer-seat seat) 'river-layer-shell-seat-v1 (layer-seat)
          (river-layer-shell-v1-get-seat layer-shell layer-seat (seat-proxy seat)))))))

(defun request-close (window)
  "Ask river to close WINDOW. A client may ignore or delay the request; the
window leaves orrery's state only when river reports it closed."
  (river-window-v1-close (window-proxy window)))
