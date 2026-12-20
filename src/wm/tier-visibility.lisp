(in-package #:orrery.wm)

;;; Showing and hiding a tier: the current context's floats, the pinned windows
;;; or the current pad. Each write runs the departures (DEC-284).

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
