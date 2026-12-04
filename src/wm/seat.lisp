(in-package #:orrery.wm)

;;; Seats: river keyboards, their keymaps and their focus histories. Focus is
;;; per seat, each an MRU list of windows (DEC-008). See design § Seats,
;;; reconciliation and dispatch and § Focus.

(defstruct (seat (:constructor make-seat (proxy)))
  "A river seat and what orrery knows about it."
  proxy                                       ; river-seat-v1
  (keymap '*root-keymap*)                     ; active keymap symbol; NIL once removed
  (switch nil)                                ; the pending switch, or NIL
  (modifiers 0)                               ; last modifier bits river reported
  (watched 0)                                 ; the mask last sent with modifiers_watch
  (known 0)                                   ; the bits MODIFIERS can vouch for
  (eating-p nil)                              ; whether the last eat request was ensure
  (xkb-seat nil)                              ; river_xkb_bindings_seat_v1, or NIL
  (bindings (make-hash-table :test 'equalp))  ; key -> river-xkb-binding-v1
  (%focus-history '() :type list)             ; read with SEAT-FOCUS-HISTORY
  (removed-p nil))

(defvar *root-keymap* (empty-keymap)
  "The keymap a seat uses at root (DEC-005). defkeymap fills it.")

(defvar *seat* nil
  "The seat the running binding is for, or NIL outside a press.")

(defun seat-focus-history (seat)
  "The windows SEAT has focused, most recent first; '() when SEAT is NIL. While
a switch is pending, the stored history with its candidate raised (DEC-058);
writers keep writing the stored history."
  (and seat (effective-history (seat-%focus-history seat) (seat-switch seat))))

(defun seat-focus (seat)
  "The window SEAT has in focus, or NIL, as when SEAT is NIL."
  (first (seat-focus-history seat)))

(defun focus-window (seat window)
  "Give SEAT the focus on WINDOW. Returns WINDOW."
  (setf (seat-%focus-history seat)
        (history-raise (seat-%focus-history seat) window))
  window)

(defun previous-window (seat)
  "The window SEAT had in focus before its focus, or NIL."
  (second (seat-focus-history seat)))

(defun forget-window (wm window)
  "Drop WINDOW from every seat in WM, removed seats included. A seat that had
it in focus falls back to the next window in its own history. A pending switch
forgets it too."
  (dolist (seat (wm-seats wm))
    (setf (seat-%focus-history seat)
          (history-remove (seat-%focus-history seat) window)
          (seat-switch seat)
          (and (seat-switch seat) (switch-forget (seat-switch seat) window)))))

(defun mark-seat-removed (seat)
  "Record that river removed SEAT: no keymap and no pending switch. Reconcile
destroys its bindings and REAP-REMOVED-SEATS its proxy (DEC-007)."
  (setf (seat-removed-p seat) t
        (seat-keymap seat) nil
        (seat-switch seat) nil))

(defun primary-seat (wm)
  "The first seat in WM that river has not removed, or NIL."
  (find-if-not #'seat-removed-p (wm-seats wm)))

(defun current-seat (&optional (wm *wm*))
  "*SEAT* when a binding is running, else the primary seat: the first seat
in WM that is not removed, or NIL. On the WM thread only."
  (or *seat*
      (progn (check-wm-thread wm)
             (primary-seat wm))))

(defun reap-removed-seats (wm)
  "Destroy each removed seat's bindings-seat, then its seat proxy, and drop its
record. Its bindings went earlier, when the keymap was reconciled (DEC-007). No
cancel is sent: the eat flag goes with river's seat."
  (let ((live '()))
    (dolist (seat (wm-seats wm))
      (cond ((seat-removed-p seat)
             (when (seat-xkb-seat seat)
               (river-xkb-bindings-seat-v1-destroy (seat-xkb-seat seat))
               (setf (seat-xkb-seat seat) nil))
             (river-seat-v1-destroy (seat-proxy seat)))
            (t (push seat live))))
    (setf (wm-seats wm) (nreverse live))))

(defun send-focus (wm)
  "Tell river the focus of every seat that has one. The manage sequence runs
this last, so a command's focus change and the fallback after a closed window
are both sent (DEC-008)."
  (dolist (seat (wm-seats wm))
    (let ((focus (seat-focus seat)))
      (when focus
        (river-seat-v1-focus-window (seat-proxy seat) (window-proxy focus))))))

(defun request-close (window)
  "Ask river to close WINDOW. A client may ignore or delay the request; the
window leaves orrery's state only when river reports it closed."
  (river-window-v1-close (window-proxy window)))
