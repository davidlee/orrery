(in-package #:orrery.wm)

;;; Tiers: what the display shows, read when asked and never stored. A cell gives
;;; a tier for each layer it draws; the SHOWN-CELLS' tiers, stacked, are the
;;; display. The stacking itself is pure (src/model/display.lisp).

;;; What one cell shows

(defun shown-suppressed-windows (wm cell)
  "The windows suppressed as CELL of WM shows them (SUPPRESSED-WINDOWS of
SHOWN-FOREST), an embed's among them."
  (destructuring-bind (tree . floating) (shown-forest wm cell)
    (suppressed-windows tree floating)))

(defun cell-layer-windows (wm cell layer)
  "The windows CELL of WM shows in LAYER, as LAYER-WINDOWS answers them."
  (destructuring-bind (tree . floating) (shown-forest wm cell)
    (layer-windows tree floating layer)))

(defun cell-drawn-strip (wm cell)
  "CELL's strip as WM's last render drew it, or NIL when that render left none."
  (cdr (assoc cell (wm-drawn-strips wm) :test #'eq)))

(defun cell-offset (wm cell)
  "The whole pixels right of rest CELL's strip was last drawn at: 0 at rest, and
without a drawn strip."
  (let ((strip (cell-drawn-strip wm cell)))
    (if strip (drawn-strip-offset strip) 0)))

(defun cell-folded-plan (wm cell)
  "CELL's plan as its folds were last drawn: the frame plan while one moves, else
its target plan."
  (let ((folded (cdr (assoc cell (wm-drawn-folds wm) :test #'eq))))
    (if (and folded (folded-cell-moving-p folded))
        (folded-cell-plan folded)
        (cell-plan cell))))

(defun cell-frame-plan (wm cell)
  "CELL's plan as its folds were last drawn, shifted by the offset its strip was
last drawn at: what is on screen. Worked out when read, never stored."
  (frame-plan (cell-folded-plan wm cell) (cell-offset wm cell)))

(defun cell-target-plan (wm cell)
  "CELL's target plan, where its strip rests: the stored plan, in the form
CELL-TIERS takes a reader of plans."
  (declare (ignore wm))
  (cell-plan cell))

(defun cell-tiers (wm cell &key (plans #'cell-frame-plan))
  "The tiers CELL gives, bottom to top, each with the plan its layer draws, the
windows it holds and the suppressed among them. PLANS reads a cell's plan, given WM and the cell; NIL
builds membership-only tiers whose plan is NIL, for a reader that wants only the
windows."
  (loop with suppressed = (shown-suppressed-windows wm cell)
        for layer in (cell-layers wm cell)
        for windows = (cell-layer-windows wm cell layer)
        collect (make-tier :cell cell
                           :monitor (cell-monitor wm cell)
                           :layer layer
                           :plan (and plans
                                      (layer-plan (funcall plans wm cell) layer))
                           :windows windows
                           :suppressed (owned-only windows suppressed))))

(defun held-windows (wm cell)
  "The windows CELL's tiers hold, bottom to top: what SHOWING-CELL reads to
answer which cell holds a window. Composition reads each tier's own windows
(CELL-TIERS), not this. Builds no plan. A tile in a context that draws no tiles
is not held, nor is a float of a hidden tier (CONTEXT-SHOWN-LAYERS)."
  (loop for tier in (cell-tiers wm cell :plans nil)
        append (tier-windows tier)))

;;; The cells on display

(defvar *top-monitor* nil
  "A monitor SHOWN-CELLS reckons on top when it is given none, or NIL: bound to ask what a
display would show were it the one used last, through all that reads who owns a window.")

(defun shown-monitors (wm &optional also)
  "The monitors whose stacks make WM's display, least recently used first: the connected
ones, or the focused one when none is, and ALSO, a monitor, at its place in the order."
  (let ((standing (or (remove-if-not #'monitor-output (wm-monitors wm))
                      (list (focused-monitor wm)))))
    (remove-if-not (lambda (monitor)
                     (or (eq monitor also) (member monitor standing :test #'eq)))
                   (reverse (wm-monitors wm)))))

(defun display-cells (wm monitor &key (presented (presented-cell wm monitor))
                              (pad (shown-pad wm monitor)))
  "The cells MONITOR's stack of WM's display holds, bottom to top: PRESENTED, the
pinned context's cell, then the cell of PAD, by default the pad MONITOR shows, all for
MONITOR. The
pinned cell is there while the pins are hidden too, giving no tier: left out, it would be
reckoned in the presented position and own its windows (OWNED-WINDOWS)."
  (append (list presented (context-cell (pinned-context wm) monitor))
          (and pad (list (context-cell pad monitor)))))

(defun shown-cells (&optional (wm *wm*) top)
  "The cells on display, bottom to top: the stack (DISPLAY-CELLS) of each of
SHOWN-MONITORS, the one used last on top; TOP, a monitor, goes on top as if it were used
last; without TOP, *TOP-MONITOR* is."
  (loop for monitor in (let* ((top (or top *top-monitor*))
                              (monitors (shown-monitors wm top)))
                         (if top
                             (append (remove top monitors) (list top))
                             monitors))
        append (display-cells wm monitor)))

(defun layer-records (tiers)
  "TIERS, bottom to top, each as its layer is recorded: (CELL LAYER MONITOR .
WINDOWS), WINDOWS those the tier owns (OWNED-TIERS), so TIERS are a whole display's."
  (loop for (tier . owned) in (owned-tiers tiers)
        collect (list* (tier-cell tier) (tier-layer tier) (tier-monitor tier) owned)))

(defun shown-layers (&optional (wm *wm*))
  "The layers on display, bottom to top, each as LAYER-RECORDS gives it: what a
render now would record."
  (layer-records (display-tiers wm :plans nil)))

(defun showing-cell (window &optional (wm *wm*) top)
  "The first of the shown cells, top down and TOP, a monitor, on top (SHOWN-CELLS), whose
tiers hold WINDOW, or NIL when no shown cell holds it. A cell holds a window when one of
its tiers does: for a context outside the sequence, floating in it (HELD-WINDOWS). Reads no
plan: what a cell holds now, never the stored plan, which lags a drain. A NIL window
answers NIL. NIL means the caller does nothing. Called on another thread while
the WM runs, it signals the error PRESENTED-CELL raises — the same guard, taken
before the membership test — and names CALL-IN-WM."
  (let ((cells (reverse (shown-cells wm top))))
    (when window
      (find-if (lambda (cell)
                 (member window (held-windows wm cell) :test #'eq))
               cells))))

(defun window-outputs (wm)
  "A table from each window on WM's display to the connector of the monitor that shows it,
the one of its SHOWING-CELL: for all of them in one pass over SHOWN-CELLS, bottom to top, so
the topmost cell that holds a window has the last word. A window no shown cell holds has no
entry."
  (let ((outputs (make-hash-table :test #'eq)))
    (dolist (cell (shown-cells wm) outputs)
      (let ((connector (monitor-connector (cell-monitor wm cell))))
        (dolist (window (held-windows wm cell))
          (setf (gethash window outputs) connector))))))

(defun focusable-cell (window &optional (wm *wm*) top)
  "The cell where WINDOW may take the focus: the one that shows it (SHOWING-CELL),
unless WINDOW is suppressed there, when there is none, even if a cell beneath holds
it open."
  (let ((cell (showing-cell window wm top)))
    (and cell (not (suppressed-in-p window cell wm)) cell)))

(defun suppressed-in-p (window cell &optional (wm *wm*))
  "True when WINDOW is suppressed as CELL of WM shows it, by its stored marks:
minimised, or under a minimised container or embed."
  (member window (shown-suppressed-windows wm cell) :test #'eq))

;;; The display: its tiers, and the windows each cell owns there

(defun display-tiers (wm &key (cells (shown-cells wm)) (plans #'cell-frame-plan))
  "The tiers CELLS give in WM, bottom to top: theirs in order, each with the plan
its layer draws and the windows it holds. The SHOWN-CELLS' by default. PLANS is
as CELL-TIERS takes it."
  (mapcan (lambda (cell) (cell-tiers wm cell :plans plans)) cells))

(defun wm-tiers (wm)
  "The display of WM, bottom to top: the SHOWN-CELLS' tiers composed, each plan
less the windows a higher tier holds, a strip where it was last drawn. Composed
when read, never stored."
  (compose-display (display-tiers wm)))

(defun target-tiers (wm)
  "The display of WM as WM-TIERS composes it, with every strip and fold at rest: what
ARRANGE proposes sizes from, and what the step that works out the strips' offsets
reads (ADVANCE-STRIPS)."
  (compose-display (display-tiers wm :plans #'cell-target-plan)))

(defun cells-with (wm cell)
  "SHOWN-CELLS of WM as they would be with CELL, which they lack, among them: CELL takes
its place in its own monitor's stack, the pad position for a pad's cell and the presented
one for any other, and the other stacks stand as they are."
  (let ((context (cell-context wm cell))
        (its-own (cell-display-monitor wm cell)))
    (loop for monitor in (shown-monitors wm its-own)
          append (cond ((not (eq monitor its-own)) (display-cells wm monitor))
                       ((pad-context-p wm context)
                        (display-cells wm monitor :pad context))
                       (t (display-cells wm monitor :presented cell))))))

(defun owned-windows (wm cell)
  "The windows CELL owns on WM's display: those its tiers hold less those the
tiers of every cell above it hold (OWNED-TIERS), the calculation composition
makes (COVERING-WINDOWS), over the stacks of all monitors. A cell the display does not
show is reckoned where it would sit (CELLS-WITH): in its own monitor's stack, a pad's
cell in the pad position, in place of any pad that monitor shows, and any other cell in the
presented position, below the pinned cell. Builds
membership-only tiers and reads no
plan, so a higher tier whose plan is empty still wins the windows it holds: the
one rule ARRANGE gives REPLAN as :OWNED, so SHOW-ZOOM shows no zoom for a window
a higher tier holds, and SEAT-OWNED-HISTORY reads to leave out a window CELL
does not own. A suppressed window is owned like any other: CELL draws its bar and
takes the presses on it. FOCUSABLE-WINDOWS leaves it out."
  (let* ((shown (shown-cells wm))
         (cells (if (member cell shown :test #'eq) shown (cells-with wm cell)))
         (tiers (display-tiers wm :cells cells :plans nil)))
    (loop for (tier . owned) in (owned-tiers tiers)
          when (eq cell (tier-cell tier))
            append owned)))

(defun windows-in-sight (wm monitor)
  "(window . rect) for each window that MONITOR of WM, when focused, shows and that may
take the focus there, the top tier's first: RECT where the window rests on the screen, in
a plan of now (DISPLAY-PLAN). MONITOR's own stack alone decides, as for MONITOR-FOCUS, and
TIERS-IN-SIGHT what a zoom leaves of it; the plans are made with MONITOR on top
\(*TOP-MONITOR*), so a window another display holds too zooms and opens here as it will once
focused. A window wholly outside MONITOR's rect is here too: a column of a strip."
  (loop for tier in (reverse (tiers-in-sight
                              (let ((*top-monitor* monitor))
                                (compose-display
                                 (display-tiers wm :cells (display-cells wm monitor)
                                                   :plans #'display-plan)))))
        for plan = (tier-plan tier)
        append (plan-item-rects plan (placed-bars plan))))

(defun focusable-windows (wm cell)
  "The windows a seat may have in focus in CELL: those CELL owns that are not
suppressed there."
  (items-without (owned-windows wm cell) (shown-suppressed-windows wm cell)))
