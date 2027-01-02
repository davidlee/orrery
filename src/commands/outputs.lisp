;;;; The commands that name a display (SL-058, DEC-529): which monitor a designator
;;;; is, and focus-output, move-to-output and carry-to-output; toggle-hold; and how focus
;;;; and move go from one display to the next. Which items move and how is the context commands'
;;;; (commands.lisp); this says only where. See design §§ Moves name cells, Direction,
;;;; Commands.

(in-package #:orrery.commands)

(define-parameter-type output :parse #'parse-output-designator)

(defun keyboard-monitor ()
  "The monitor of the cell the keyboard is in (FOCUSED-CELL), so that of a window a
switch or step previews; without a seat the focused one."
  (cell-monitor *wm* (focused-cell)))

(defun monitor-beside (side &key (from (keyboard-monitor)) window)
  "The connected monitor next to FROM on SIDE, from where WINDOW, a rect or NIL, lies
there (MONITOR-TOWARDS), or NIL, as when FROM is not connected."
  (let ((monitors (monitor-rects *wm*)))
    (and (assoc from monitors)
         (monitor-towards monitors from side window))))

(defun designated-monitor (designator &optional (from (keyboard-monitor)))
  "The connected monitor that DESIGNATOR, an output designator, names, reckoned from
the monitor FROM: :next and :previous go round the connected ones by position, a side
is the one next to it there (:up and :down being :top and :bottom), and a string is a
connector. NIL after a refusal, as with nothing connected."
  (let ((monitors (monitor-rects *wm*)))
    (or (case designator
          ((:next :previous)
           (neighbour (monitors-by-position monitors) from designator :wrap t))
          ((:left :right) (monitor-beside designator :from from))
          (:up (monitor-beside :top :from from))
          (:down (monitor-beside :bottom :from from))
          (t (find designator (mapcar #'car monitors)
                   :key #'monitor-connector :test #'equal)))
        (refuse "orrery: there is no output ~A; nothing changed."
                (if (keywordp designator) (wire-name designator) designator)))))

(defun output-cell (monitor)
  "The cell of MONITOR that the selection enters when sent there: the pinned context's
for a pin, which so stays one, else the presented cell, held or not."
  (if (eq (focused-context) (pinned-context *wm*))
      (context-cell (pinned-context *wm*) monitor)
      (presented-cell *wm* monitor)))

(defun run-to-output (designator function)
  "Call FUNCTION with the selection and the OUTPUT-CELL of the monitor DESIGNATOR names
\(RUN-TO-CELL), unless it is refused or the one the keyboard is on."
  (when-let ((monitor (designated-monitor designator)))
    (unless (eq monitor (keyboard-monitor))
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
is on; refused when no connected display is so named. Unless it
is refused a pending switch or step is dropped, and the display the keyboard is on is
the one of the focus before it."
  (when-let* ((seat (current-seat))
              (from (seat-monitor seat *wm*))
              (monitor (designated-monitor output from)))
    (discard-pending seat)
    (unless (eq monitor from)
      (focus-monitor seat monitor *wm*))))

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

;;; A display that keeps its context

(defcommand toggle-hold ()
  "Keep the context the focused display shows there while the other displays switch, or
end that, when it is so held already. Held, nothing in sight changes, and a switch passes
the display by. Released, it shows at once the context the displays that are not held
show; the keyboard goes to the window used last there, or stays in a pin or a shown pad."
  (let ((monitor (focused-monitor)))
    (if (monitor-held-context monitor)
        (release-hold *wm* monitor)
        (setf (monitor-held-context monitor) (current-context)))))

;;; From one display to the next by direction: what FOCUS and MOVE do at the edge of a
;;; display (commands.lisp).

(defun rect-in-cell (cell windows)
  "Where a step from WINDOWS of CELL starts in its fresh plan (STEP-ORIGIN), or NIL."
  (step-origin (fresh-plan *wm* cell) windows))

(defun focus-across (seat side window cell)
  "Give SEAT the keyboard on the display next to its own on SIDE, if there is one, from
WINDOW in CELL (MONITOR-BESIDE), or from an empty display when CELL is NIL: on the window
in sight there nearest the edge it came over and level with WINDOW (CROSSING), or with
none in sight on what FOCUS-MONITOR finds."
  (let ((rect (and cell (rect-in-cell cell (list window)))))
    (when-let ((monitor (monitor-beside side :window rect)))
      (let ((stop (multiple-value-bind (origin stops)
                      (crossing side
                                (monitor-rect (keyboard-monitor))
                                rect
                                (monitor-rect monitor)
                                (windows-in-sight *wm* monitor))
                    (step-towards stops origin side nil))))
        (if stop
            (take-focus seat (focus-stop-window stop) *wm* monitor)
            (focus-monitor seat monitor *wm*))))))

(defun carry-across (side)
  "Carry the selection to the display next to its own on SIDE, from where the whole of it
lies (MONITOR-BESIDE): into the root of the cell presented there, first when it comes from
the left or from above, else last. True when it went. Only what the focused cell itself
tiles goes: not a float or what is in one, an embed, or the root."
  (let ((cell (focused-cell)))
    (when-let* ((items (and (cell-tile-p cell (focused-window)) (movable-run)))
                (monitor (monitor-beside
                          side :window (rect-in-cell cell (items-windows items)))))
      (carry-items items (presented-cell *wm* monitor)
                   (if (member side '(:right :bottom)) :first :last))
      t)))
