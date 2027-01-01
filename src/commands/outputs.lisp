;;;; The commands that name a display (SL-058, DEC-529): which monitor a designator
;;;; is, and focus-output, move-to-output and carry-to-output; and how focus and move go
;;;; from one display to the next. Which items move and how is the context commands'
;;;; (commands.lisp); this says only where. See design §§ Moves name cells, Direction,
;;;; Commands.

(in-package #:orrery.commands)

(define-parameter-type output :parse #'parse-output-designator)

(defun keyboard-monitor ()
  "The monitor of the cell the keyboard is in (FOCUSED-CELL), so that of a window a
switch or step previews; without a seat the focused one."
  (cell-monitor *wm* (focused-cell)))

(defun monitor-beside (side)
  "The connected monitor next to the KEYBOARD-MONITOR on SIDE (MONITOR-TOWARDS), or NIL,
as when that one is not connected."
  (let ((monitors (monitor-rects *wm*))
        (from (keyboard-monitor)))
    (and (assoc from monitors)
         (monitor-towards monitors from side))))

(defun designated-monitor (designator)
  "The connected monitor that DESIGNATOR, an output designator, names, reckoned from
KEYBOARD-MONITOR: :next and :previous go round the connected ones by position, a side
is the one next to it there (:up and :down being :top and :bottom), and a string is a
connector. NIL after a refusal, as with nothing connected."
  (let ((monitors (monitor-rects *wm*)))
    (or (case designator
          ((:next :previous)
           (neighbour (monitors-by-position monitors) (keyboard-monitor) designator :wrap t))
          ((:left :right) (monitor-beside designator))
          (:up (monitor-beside :top))
          (:down (monitor-beside :bottom))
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

(defun carry-or-follow (items destination)
  "CARRY-ITEMS of ITEMS to DESTINATION, unless that is the FOCUS-HOLDER, as it is when an
embed shows ITEMS from it: then FOLLOW-ITEMS alone."
  (if (eq destination (focus-holder))
      (follow-items items (items-windows items) (focused-window) destination)
      (carry-items items destination)))

(defcommand focus-output ((output output))
  "Take the keyboard to the display OUTPUT names: next, previous, left, right, up,
down or a connector. It goes to the window used last there, or to none on an empty
display, where new windows then open. Nothing when it is the display the keyboard
is on; refused when no connected display is so named. A pending switch or step is
dropped first, and the display the keyboard is on is then the committed focus's."
  (let ((seat (focusing-seat)))
    (call-with-other-monitor output
                             (lambda (monitor)
                               (when seat
                                 (focus-monitor seat monitor *wm*))))))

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
a pin, on that display, and keeps the keyboard. What an embed shows from the cell
it would enter is there already, and the keyboard alone goes to it."
  (run-to-output output #'carry-or-follow))

;;; From one display to the next by direction: what FOCUS and MOVE do at the edge of a
;;; display (commands.lisp).

(defun focus-across (seat side window cell)
  "Give SEAT the keyboard on the display next to its own on SIDE, if there is one, from
WINDOW in CELL, or from an empty display when CELL is NIL: on the window in sight there
nearest the edge it came over and level with WINDOW (CROSSING), or with none in sight on
what FOCUS-MONITOR finds."
  (when-let ((monitor (monitor-beside side)))
    (let ((stop (multiple-value-bind (origin stops)
                    (crossing side
                              (monitor-rect (keyboard-monitor))
                              (and cell
                                   (step-origin (fresh-plan *wm* cell) (list window)))
                              (monitor-rect monitor)
                              (windows-in-sight *wm* monitor))
                  (step-towards stops origin side nil))))
      (if stop
          (take-focus seat (focus-stop-window stop) *wm* monitor)
          (focus-monitor seat monitor *wm*)))))

(defun carry-across (side)
  "Carry the selection to the display next to its own on SIDE: into the root of the cell
presented there, first when it comes from the left or from above, else last. True when it
went. Only what the focused cell itself tiles goes: not a float or what is in one, an
embed, or the root."
  (let ((cell (focused-cell)))
    (when-let ((monitor (monitor-beside side))
               (items (and (cell-tile-p cell (focused-window)) (movable-run))))
      (carry-items items (presented-cell *wm* monitor)
                   (if (member side '(:right :bottom)) :first :last))
      t)))
