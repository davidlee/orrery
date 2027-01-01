(in-package #:orrery.wm)

;;; Monitors: a display as the user knows it, which outlives its cable, and which another
;;; display can take over. The WM holds them last used first and always has one. Which is
;;; focused and what each shows are worked out when asked, by the pure rules of
;;; src/model/monitor.lisp. Every context has a cell for each (context.lisp). See SL-058's
;;; design § Monitors, contexts and cells.

(defstruct (monitor (:constructor make-monitor (id)) (:copier nil))
  "A display, connected or not. The WM's first has no identity until an output takes it."
  (id nil :read-only t)  ; minted by the WM's minter
  (description nil)      ; as river gives it, or nil
  (connector nil)        ; the socket it is on, or was last, or nil
  (output nil)           ; its live OUTPUT while connected, or nil
  (held-context nil)     ; the context it keeps showing, or nil: it follows the shared one
  (host nil)             ; the monitor that has its windows while it is not connected, or nil
  ;; Its pad position (design § Pads), written only by pads.lisp and restore.
  ;; The current pad: a context of role :PAD out of WM-OVERLAYS, or nil.
  (current-pad nil)
  ;; True while the current pad is drawn here (SHOWN-PAD). True only with one.
  (pad-shown-p nil)
  ;; The last summon here: (SEAT WINDOW CELL), the seat that asked and both values of
  ;; KEYBOARD-FOCUS read after the summon settled, WINDOW nil while its keyboard is on
  ;; none; nil before any summon and after a hide.
  (pad-summoner nil))

(define-owned-slots monitor
  :owned (description connector output held-context host current-pad pad-shown-p
          pad-summoner))

(defmethod print-object ((monitor monitor) stream)
  ;; Short: a monitor and the context it holds each lead to the other.
  (print-unreadable-object (monitor stream :type t)
    (format stream "~A~@[ on ~A~]" (monitor-id monitor) (monitor-connector monitor))))

(defun add-monitor (wm)
  "Add to WM a monitor with no identity, last in order of use, and to every context a cell
for it; return it. The monitor's id is drawn from WM's minter before the cells' roots'. On a
held WM those roots follow the default rule until the release (FOLLOW-DEFAULT-RULE)."
  (let ((monitor (make-monitor (funcall (wm-minter wm)))))
    (setf (wm-monitors wm) (append (wm-monitors wm) (list monitor)))
    (dolist (context (all-contexts wm) monitor)
      (setf (context-cells context)
            (append (context-cells context) (new-cells wm (list monitor))))
      (when (wm-held-p wm)
        (follow-default-rule (context-cell context monitor))))))

(defun monitor-by-id (wm id)
  "The monitor of WM whose id is ID (compared with EQUAL), or NIL."
  (find id (wm-monitors wm) :key #'monitor-id :test #'equal))

(defun standing-monitor (monitor)
  "The monitor that stands for MONITOR: itself while it is connected or has no host, else the
one that stands for its host."
  (let ((host (and (not (monitor-output monitor)) (monitor-host monitor))))
    (if host
        (standing-monitor host)
        monitor)))

(defun several-connected-p (wm)
  "True when more than one display of WM is connected: a display is then named where a
context or an embed is."
  (and (rest (remove-if-not #'monitor-output (wm-monitors wm))) t))

;;; The order of use

(defun use-monitor (wm monitor)
  "Make MONITOR of WM the one used last, and the last-monitor of the context then current.
With ADD-MONITOR, which adds last, and FORGET-MONITOR, the one writer of the order."
  (setf (wm-monitors wm) (mru-raise (wm-monitors wm) monitor)
        (context-last-monitor (current-context wm)) monitor))

;;; Worked out, never stored

(defun preferred-monitor (wm test &rest preferred)
  "The first of PREFERRED, monitors or NILs, and then of WM's in order of use, that is
connected and TEST accepts, or NIL."
  (find-if (lambda (monitor)
             (and monitor (monitor-output monitor) (funcall test monitor)))
           (append preferred (wm-monitors wm))))

(defun focused-monitor (&optional (wm *wm*))
  "The monitor of WM the user is on (FOCUSED-AMONG): the connected one used last. On the
WM thread only."
  (check-wm-thread wm)
  (focused-among (wm-monitors wm) :connected-p #'monitor-output :host #'monitor-host))

(defun unmatched-outputs (wm)
  "The outputs of WM that no monitor has."
  (only-in (wm-outputs wm) (mapcar #'monitor-output (wm-monitors wm)) :test #'eq))

(defun displays-known-p (wm)
  "True when WM knows which displays it has: some monitor is connected, and each output is a
monitor's. Until then an output may be that of a monitor that is not connected, as after a
restart, so nothing is done for want of one."
  (and (some #'monitor-output (wm-monitors wm))
       (null (unmatched-outputs wm))))

(defun monitor-context (monitor &optional (wm *wm*))
  "The context MONITOR of WM shows: the one it holds, else the shared one."
  (shown-context (monitor-held-context monitor) (shared-context wm)))

(defun monitor-rect (monitor)
  "The whole rect of the output of MONITOR, or NIL when it is not connected."
  (let ((output (monitor-output monitor)))
    (when output
      (output-rect output))))

(defun monitor-rects (wm)
  "(monitor . rect) of each connected monitor of WM, in order of use, as MONITORS-BY-POSITION and
MONITOR-TOWARDS take them."
  (loop for monitor in (wm-monitors wm)
        when (monitor-output monitor)
          collect (cons monitor (monitor-rect monitor))))

(defun cut-rect (monitor &optional (wm *wm*))
  "The rect to cut what MONITOR of WM shows to: its MONITOR-RECT, or NIL, when nothing is
cut, while WM has no second output. Outputs count, not monitors: one no monitor has yet
is on the screen too."
  (when (rest (wm-outputs wm))
    (monitor-rect monitor)))

(defun monitor-area (monitor)
  "The area to lay MONITOR's windows out in: its output's non-exclusive area, or the whole
output until river sends one. NIL when it is not connected."
  (let ((output (monitor-output monitor)))
    (or (and output (output-non-exclusive-area output))
        (monitor-rect monitor))))

(defun cell-display-monitor (wm cell)
  "The monitor of WM that CELL is laid out for: its own (CELL-MONITOR), or the focused one
for a cell no context of WM has."
  (or (cell-monitor wm cell) (focused-monitor wm)))

(defun cell-area (wm cell)
  "The area to lay CELL of WM out in: its monitor's (MONITOR-AREA), or NIL."
  (monitor-area (cell-display-monitor wm cell)))
