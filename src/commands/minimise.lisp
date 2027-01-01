;;;; The commands that put windows aside and bring them back (SL-036): minimise what
;;;; is selected or a whole layer, restore the window used last, detach all that are
;;;; minimised. There is no toggle: a minimised window never has the focus. See design
;;;; § Commands.

(in-package #:orrery.commands)

(defcommand minimise ()
  "Shrink every item selected to its bar, where it is: the selected container, each
item of a run by itself, or the focused window, in the cell the keyboard is in. The
root has no place for a bar and is refused."
  (let ((cell (focused-cell))
        (items (selected-run)))
    (if (eq (first items) (cell-tree cell))
        (refuse "orrery: the root container cannot be minimised.")
        (dolist (item items)
          (minimise-item *wm* cell item)))))

(define-parameter-type minimise-scope :parse #'parse-minimise-scope)

(defcommand minimise-tier ((scope minimise-scope))
  "Minimise the windows of the layer the keyboard is in: the tiles, the floats, the
pins or the shown pad's. SCOPE others leaves the focused window open; all minimises
it too, and the keyboard falls to the next open window."
  (when-let ((window (focused-window)))
    (let* ((cell (focused-cell))
           (windows (windows-in-layer-of window cell)))
      (dolist (each (ecase scope
                      (:others (remove window windows))
                      (:all windows)))
        (minimise-item *wm* cell each)))))

(defun restorable-windows (cell)
  "The windows CELL shows minimised, or in a minimised container, an embed's among
them, and that river has not closed (ATTACHABLE-P): tiles, then floats. Those of a
hidden layer count in the current context's cell alone."
  (let ((windows (remove-if-not (lambda (window) (attachable-p *wm* window))
                                (shown-suppressed-windows *wm* cell))))
    (if (eq cell (presented-cell))
        windows
        (owned-only windows (held-windows *wm* cell)))))

(defun restorable-occurrences ()
  "The occurrences of the RESTORABLE-WINDOWS of each shown cell of the focused display,
bottom to top: its context's, its pins' and its shown pad's."
  (loop for cell in (remove (focused-monitor) (shown-cells)
                            :key (lambda (cell) (cell-monitor *wm* cell)) :test-not #'eq)
        append (loop for window in (restorable-windows cell)
                     collect (occurrence cell window))))

(defcommand restore-last ()
  "Open the minimised window that was used last on the focused display, of the current
context, the shown pins and the shown pad, with each container it is in, and focus it, showing the
context's floats when it is one. The windows never used come last. Where a layer
above holds it too, it stays covered, and is focused there if it is open there; a
mark there stays."
  (when-let* ((seat (current-seat))
              (found (first (recent-first (restorable-occurrences)
                                          (seat-stored-history seat)))))
    (let ((cell (occurrence-cell found))
          (window (occurrence-window found)))
      ;; Not by FOCUS-WINDOW: it would open the occurrence a pad shows, leave this
      ;; one, and choose the same window each time.
      (restore-item cell window)
      (reveal-float window *wm* cell)
      (user-focus seat window))))

(defcommand detach-minimised ()
  "Take every window minimised on this display out of the current context, whatever is
selected, those in a minimised container included; one minimised in an embed leaves the embed's
home. No client is closed, and the pins, the pads and other contexts keep theirs."
  ;; Every holder is read before the first detach: out of this context, a window
  ;; that an embed's home holds too would show through the embed.
  (loop with cell = (presented-cell)
        with held = (mapcar (lambda (window) (cons (holding-cell cell window) window))
                            (restorable-windows cell))
        for holder in (remove-duplicates (mapcar #'car held))
        do (detach-from-cells *wm*
                              (loop for (cell . window) in held
                                    when (eq cell holder) collect window)
                              (list holder))))
