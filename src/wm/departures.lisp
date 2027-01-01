(in-package #:orrery.wm)

;;; Departures (DEC-284): the one place that settles seats after a write to what
;;; the display shows. Every pad operation is one. A seat whose focus left what
;;; the display draws drops its stored pointer, and a preview of a window the
;;; write moved or hid is discarded. The pad and tier writers (pads.lisp,
;;; tier-visibility.lisp) run inside WITH-DEPARTURES, WITH-OVERLAY-DEPARTURES
;;; (membership.lisp) runs a move with an overlay at either end inside it, and
;;; SETTLE-MONITORS (displacement.lisp) a display that comes or goes. LEAVE-MODE is
;;; defined in mode.lisp, after this file; declaring it here keeps the calls below free of
;;; undefined-function warnings.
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
\(DEC-284): WM no longer shows CELL (POINTER-SHOWN-P), or CELL is an overlay cell where
none of the windows SEAT's stored history remembers may take the focus
\(FOCUSABLE-WINDOWS). Membership and marks only,
read against no plan, so a fullscreen window drawn over an overlay leaves the
pointer; the history is kept."
  (or (not (pointer-shown-p wm seat cell))
      (and (overlay-cell-p wm cell)
           (not (intersection (history-windows (seat-stored-history seat) cell)
                              (focusable-windows wm cell)
                              :test #'eq)))))

(defun pointer-shown-p (wm seat cell)
  "True when WM shows CELL, where SEAT's stored pointer is, or would on a display that may
yet come: any while none is connected, and for the primary seat any until it is known which
display each output is (DISPLAYS-KNOWN-P), so that a restart gives the keyboard back."
  (let ((monitor (cell-monitor wm cell)))
    (and monitor
         (member cell (display-cells wm monitor) :test #'eq)
         (or (member monitor (shown-monitors wm) :test #'eq)
             (notany #'monitor-output (wm-monitors wm))
             (and (eq seat (primary-seat wm))
                  (not (displays-known-p wm)))))))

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
