(in-package #:orrery.wm)

;;; Showing and hiding a tier: the current context's floats, the pinned windows
;;; or the focused monitor's current pad. Each write runs the departures (DEC-284).

(defun tier-shown-p (tier-name &optional (wm *wm*))
  "True when WM shows the tier TIER-NAME names: :FLOATS, the current context's own
floats, :PINNED, the pinned windows, or :PAD, the focused monitor's current pad (PAD-SHOWN-P). It
takes a name, not a TIER value, which is one layer of one cell. Any other name is
an error."
  (ecase tier-name
    (:floats (context-floats-shown-p (current-context wm)))
    (:pinned (context-floats-shown-p (pinned-context wm)))
    (:pad (pad-shown-p wm))))

(defun show-floats (wm context shown-p)
  "Show CONTEXT's floats when SHOWN-P is true, or hide them, and settle the seats
\(WITH-DEPARTURES); return the value stored, T or NIL."
  (with-departures (wm)
    (setf (context-floats-shown-p context) (and shown-p t))))

(defun (setf tier-shown-p) (shown-p tier-name &optional (wm *wm*))
  "Show the tier TIER-NAME names, as TIER-SHOWN-P takes it and not a TIER value,
when SHOWN-P is true, or hide it, and return the value stored, T or NIL. Its
windows stay in their cell. The seats are settled whether or not the value changes
\(WITH-DEPARTURES). :PAD is (SETF PAD-SHOWN-P): showing with no current pad is
refused, returns NIL and changes nothing."
  (ecase tier-name
    (:floats (show-floats wm (current-context wm) shown-p))
    (:pinned (show-floats wm (pinned-context wm) shown-p))
    (:pad (setf (pad-shown-p wm) shown-p))))

(defun reveal-float (window &optional (wm *wm*) cell)
  "Show the floats of the context of CELL, by default WM's presented one, when CELL floats
WINDOW, whatever other cell shows it. Write nothing when they are shown. Answer T when
CELL floats WINDOW, else NIL."
  (let ((cell (or cell (presented-cell wm))))
    (when (holding-entry (cell-floating cell) window)
      (let ((context (cell-context wm cell)))
        (unless (context-floats-shown-p context)
          (show-floats wm context t)))
      t)))
