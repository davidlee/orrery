;;;; The commands that name a display (SL-058, DEC-529): which monitor a designator
;;;; is, and focus-output, move-to-output and carry-to-output. Which items move and
;;;; how is the context commands' (commands.lisp); this says only where. See design
;;;; §§ Moves name cells, Commands.

(in-package #:orrery.commands)

(define-parameter-type output :parse #'parse-output-designator)

(defun keyboard-monitor ()
  "The monitor the current seat's keyboard is on (SEAT-MONITOR), or without a seat
the focused one."
  (if-let ((seat (current-seat)))
    (seat-monitor seat *wm*)
    (focused-monitor)))

(defun designated-monitor (designator)
  "The connected monitor that DESIGNATOR, an output designator, names, reckoned from
KEYBOARD-MONITOR: :next and :previous go round the connected ones by position, a side
is the one next to it there (:up and :down being :top and :bottom), and a string is a
connector. NIL after a refusal, as with nothing connected."
  (let ((monitors (monitor-rects *wm*))
        (from (keyboard-monitor)))
    (or (case designator
          ((:next :previous)
           (neighbour (monitors-by-position monitors) from designator :wrap t))
          ((:left :right :up :down)
           (and (assoc from monitors)
                (monitor-towards monitors from
                                 (case designator
                                   (:up :top)
                                   (:down :bottom)
                                   (t designator)))))
          (t (find designator (mapcar #'car monitors)
                   :key #'monitor-connector :test #'equal)))
        (refuse "orrery: there is no output ~A; nothing changed."
                (if (keywordp designator) (wire-name designator) designator)))))

(defun call-with-other-monitor (designator function)
  "Call FUNCTION on the monitor DESIGNATOR names (DESIGNATED-MONITOR), unless it is
refused or the one the keyboard is on."
  (when-let ((monitor (designated-monitor designator)))
    (unless (eq monitor (keyboard-monitor))
      (funcall function monitor))))

(defun output-cell (monitor)
  "The cell of MONITOR that the selection enters when sent there: the pinned context's
for a pin, which so stays one, else the presented cell, held or not."
  (if (eq (focused-context) (pinned-context *wm*))
      (context-cell (pinned-context *wm*) monitor)
      (presented-cell *wm* monitor)))

(defun run-to-output (designator function)
  "Call FUNCTION with the selection and the OUTPUT-CELL of the other monitor
DESIGNATOR names (RUN-TO-CELL)."
  (call-with-other-monitor designator
                           (lambda (monitor)
                             (run-to-cell (output-cell monitor) function))))

(defcommand focus-output ((output output))
  "Take the keyboard to the display OUTPUT names: next, previous, left, right, up,
down or a connector. It goes to the window used last there, or to none on an empty
display, where new windows then open. Nothing when it is the display the keyboard
is on; refused when no connected display is so named."
  (call-with-other-monitor output
                           (lambda (monitor)
                             (when-let ((seat (focusing-seat)))
                               (focus-monitor seat monitor *wm*)))))

(defcommand move-to-output ((output output))
  "Move the selection to the display OUTPUT names, as `focus-output` takes it; the
user stays. It enters the context that display shows.

It is the run, else the outlined container, else the focused window. A pin stays
a pin, on that display; a window of a pad goes there floating and leaves the pad.
Nothing when it is the display the keyboard is on."
  (run-to-output output #'move-items))

(defcommand carry-to-output ((output output))
  "Move the selection to the display OUTPUT names, as `move-to-output` does; the
user follows it there, and a moved container or run stays selected.

It is the run, else the outlined container, else the focused window. A pin stays
a pin, on that display, and keeps the keyboard."
  (run-to-output output #'carry-items))
