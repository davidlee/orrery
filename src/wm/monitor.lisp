(in-package #:orrery.wm)

;;; Monitors: a display as the user knows it, which outlives its cable. The WM holds
;;; them last used first and always has one. Which is focused and what each shows are
;;; worked out when asked, by the pure rules of src/model/monitor.lisp. Every context
;;; has a cell for each (context.lisp). See SL-058's design § Monitors, contexts and
;;; cells.

(defstruct (monitor (:constructor make-monitor (id)) (:copier nil))
  "A display, connected or not. The WM's first has no identity until an output takes it."
  (id nil :read-only t)  ; minted by the WM's minter
  (description nil)      ; as river gives it, or nil
  (connector nil)        ; the socket it is on, or was last, or nil
  (output nil)           ; its live OUTPUT while connected, or nil
  (held-context nil)     ; the context it keeps showing, or nil: it follows the shared one
  (host nil))            ; the monitor that has its windows while it is not connected, or nil

(define-owned-slots monitor
  :owned (description connector output held-context host))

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

;;; Worked out, never stored

(defun focused-monitor (&optional (wm *wm*))
  "The monitor of WM the user is on (FOCUSED-AMONG): the connected one used last. On the
WM thread only."
  (check-wm-thread wm)
  (focused-among (wm-monitors wm) :connected-p #'monitor-output :host #'monitor-host))

(defun monitor-context (monitor &optional (wm *wm*))
  "The context MONITOR of WM shows: the one it holds, else the shared one."
  (shown-context (monitor-held-context monitor) (shared-context wm)))

(defun drawn-output (monitor &optional (wm *wm*))
  "The output MONITOR of WM is drawn on, or NIL: its own, else, for the only monitor of
WM, the first output river has sized. Interim: until PHASE-13 of SL-058 no output is given
to a monitor, and that phase removes this. Only here is a sized output looked for."
  (or (monitor-output monitor)
      (when (null (rest (wm-monitors wm)))
        (find-if #'plusp (wm-outputs wm) :key #'output-width))))

(defun monitor-area (monitor &optional (wm *wm*))
  "The area to lay MONITOR's windows out in: its output's non-exclusive area, or the whole
output until river sends one. NIL when it is not connected."
  (let ((output (drawn-output monitor wm)))
    (when output
      (or (output-non-exclusive-area output) (output-rect output)))))
