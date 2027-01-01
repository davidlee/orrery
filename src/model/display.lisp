(in-package #:orrery.model)

;;;; The display: a stack of tiers for each monitor, the stacks joined bottom to
;;;; top, each tier pairing a cell with one of its layers and carrying the plan
;;;; that layer draws and the windows it holds. A display is composed from the
;;;; cells' stored plans whenever it is read; it is never stored. See design § The display.

(defstruct tier
  "One cell's layer on display: its CELL and the MONITOR the cell is for (both opaque
here, compared with EQ only), its LAYER (:TILED or :FLOATING), the PLAN that layer
draws, the WINDOWS it holds, drawn or not, and the SUPPRESSED among them (SUPPRESSED-WINDOWS), which
take no focus. A tier's plan is its cell's plan restricted to its layer
(LAYER-PLAN) and, once composed, less the windows a higher tier holds."
  cell
  monitor
  layer
  plan
  windows
  (suppressed '()))

(defun tier-with-plan (tier plan)
  "TIER drawing PLAN; every other slot is kept."
  (let ((new (copy-tier tier)))
    (setf (tier-plan new) plan)
    new))

(defun tier-focus (tier window cell)
  "WINDOW when TIER's cell is CELL and TIER's windows include WINDOW, else NIL:
the one tier that holds WINDOW and is the tier of CELL, and so the only one that
paints it in the focus colour or gives it the focused raise. CELL and WINDOW are
the pair SHOWN-FOCUS answers."
  (when (and window
             (eq cell (tier-cell tier))
             (member window (tier-windows tier) :test #'eq))
    window))

(defun plan-without (plan windows &optional containers)
  "PLAN less WINDOWS and CONTAINERS: each entry and zoom for a window of WINDOWS removed,
each entry for a container of CONTAINERS, and each bar whose subject is one of either.
Every other slot is kept, so a plan still names its tree, history and floating list. PLAN
itself when nothing is removed: no window entry, no container entry, no bar and no zoom."
  (flet ((excluded-p (subject)
           (or (member subject windows :test #'eq)
               (member subject containers :test #'eq))))
    (let ((entries (remove-if #'excluded-p (plan-windows plan) :key #'car))
          (kept (remove-if #'excluded-p (plan-containers plan)
                           :key #'container-entry-container))
          (bars (remove-if #'excluded-p (plan-bars plan) :key #'bar-subject))
          (zooms (remove-if #'excluded-p (plan-zooms plan) :key #'car)))
      (if (and (= (length entries) (length (plan-windows plan)))
               (= (length kept) (length (plan-containers plan)))
               (= (length bars) (length (plan-bars plan)))
               (= (length zooms) (length (plan-zooms plan))))
          plan
          (plan-with plan :windows entries :containers kept :bars bars :zooms zooms)))))

(defun owned-only (windows owned)
  "The windows of WINDOWS that OWNED holds, in WINDOWS' order."
  (remove-if-not (lambda (window) (member window owned :test #'eq)) windows))

(defun owned-plan (plan owned)
  "PLAN less the windows OWNED does not hold: each entry for a window not in
OWNED, and each bar whose subject is a container with no window of OWNED under
it (ITEM-WINDOWS). Every other slot is kept, and PLAN itself when nothing is
removed: no window entry and no bar."
  (let ((covered (items-without (mapcar #'car (plan-windows plan)) owned))
        (empty (loop for bar in (plan-bars plan)
                     for subject = (bar-subject bar)
                     when (and (container-p subject)
                               (null (intersection (item-windows subject) owned
                                                   :test #'eq)))
                       collect subject)))
    (plan-without plan (append covered empty))))

(defun layer-plan (plan layer)
  "PLAN restricted to LAYER: the window and container entries of that layer, and the
bars of both. Each keeps only the zooms whose window is of LAYER, so a tier shows a
zoom only when it holds the zoom's subject. Every other slot is kept."
  (check-type layer (member :tiled :floating))
  (flet ((of-layer (entries subject)
           (remove-if-not (lambda (entry)
                            (eq layer (plan-layer plan (funcall subject entry))))
                          entries)))
    (plan-with plan
               :windows (of-layer (plan-windows plan) #'car)
               :containers (of-layer (plan-containers plan) #'container-entry-container)
               :bars (of-layer (plan-bars plan) #'bar-subject)
               :zooms (of-layer (plan-zooms plan) #'car))))

(defun covering-windows (tiers)
  "For each of TIERS, bottom to top, the windows the tiers above it hold: one
list per tier, the topmost tier's empty. Ownership is by a tier's WINDOWS,
never by what its plan draws, so a higher tier whose plan is empty still wins
the windows it holds. The one calculation composition and the zoom's ownership
make (ARRANGE's :OWNED), so drawing and zooming cannot disagree."
  (loop for higher on tiers
        collect (loop for tier in (rest higher)
                      append (tier-windows tier))))

(defun ceded-containers (plan covered elsewhere)
  "The containers of PLAN that another monitor draws instead: those with every window in
COVERED, what the tiers above PLAN's hold, and one in ELSEWHERE, what those of them that
are other monitors' hold."
  (loop for entry in (plan-containers plan)
        for container = (container-entry-container entry)
        for windows = (item-windows container)
        when (and (intersection windows elsewhere) (subsetp windows covered))
          collect container))

(defun compose-display (tiers)
  "TIERS, bottom to top, each with a new plan less the windows every higher
tier holds (COVERING-WINDOWS), and less the containers a higher tier of another monitor
draws (CEDED-CONTAINERS); the cell, layer and windows are kept, and a plan
with nothing omitted is the plan itself."
  (loop for (tier . higher) on tiers
        for covered in (covering-windows tiers)
        for elsewhere = (loop for other in higher
                              unless (eq (tier-monitor other) (tier-monitor tier))
                                append (tier-windows other))
        for plan = (tier-plan tier)
        collect (tier-with-plan
                 tier
                 (plan-without plan covered (ceded-containers plan covered elsewhere)))))

(defun tiers-above (tiers cell layer)
  "The tiers of TIERS, bottom to top, above the one of CELL and LAYER, the first
such tier being left out; NIL when TIERS holds no tier of CELL and LAYER."
  (rest (member-if (lambda (tier)
                     (and (eq cell (tier-cell tier))
                          (eq layer (tier-layer tier))))
                   tiers)))

(defun monitor-tiers (tiers monitor &key (key #'identity))
  "The elements of TIERS whose tier, which KEY reads, is of MONITOR: its stack, in
their order."
  (remove-if-not (lambda (tier) (eq monitor (tier-monitor tier))) tiers :key key))

(defun drawn-tiers (tiers)
  "The tiers of TIERS, bottom to top, each monitor's stack up to and including the
first whose plan shows a fullscreen window (PLAN-FULLSCREEN-P), else all of it: river
draws a fullscreen window over every other of its output, so the chrome of a tier
above it would stay on screen without it."
  (loop for monitor in (remove-duplicates (mapcar #'tier-monitor tiers) :from-end t)
        append (let* ((stack (monitor-tiers tiers monitor))
                      (fullscreen (position-if (lambda (tier)
                                                 (plan-fullscreen-p (tier-plan tier)))
                                               stack)))
                 (if fullscreen (subseq stack 0 (1+ fullscreen)) stack))))

(defun zoomed-float-drawn-p (tiers)
  "True when a zoomed float of TIERS, one monitor's stack, bottom to top, is drawn
over its tiles: the topmost fullscreen window is a float or, with none fullscreen, a float is
maximised. River shows only the topmost fullscreen window, where DRAWN-TIERS
stops at the lowest."
  (let ((fullscreen (find-if #'plan-fullscreen-p tiers
                             :key #'tier-plan :from-end t)))
    (if fullscreen
        (eq :floating (tier-layer fullscreen))
        (some (lambda (tier)
                (and (eq :floating (tier-layer tier))
                     (plan-zooms (tier-plan tier))))
              tiers))))

(defun tiers-in-sight (tiers)
  "The tiers of TIERS, one monitor's stack, bottom to top, that no zoom covers: that of the
topmost fullscreen window alone, else the topmost that shows a maximised window and those
above it, else all."
  (let ((fullscreen (find-if #'plan-fullscreen-p tiers :key #'tier-plan :from-end t)))
    (if fullscreen
        (list fullscreen)
        (nthcdr (or (position-if #'plan-zooms tiers :key #'tier-plan :from-end t) 0)
                tiers))))

(defun owned-tiers (tiers)
  "Each of TIERS, bottom to top, paired with the windows it owns, in its order:
its windows less those COVERING-WINDOWS gives, (TIER . OWNED) each."
  (loop for tier in tiers
        for covered in (covering-windows tiers)
        collect (cons tier (items-without (tier-windows tier) covered))))

(defun focusable-tiers (tiers)
  "Each of TIERS, bottom to top, paired with the windows it owns that may take the
focus: OWNED-TIERS less the suppressed."
  (loop for (tier . owned) in (owned-tiers tiers)
        collect (cons tier (items-without owned (tier-suppressed tier)))))

(defun recent-owned-window (owned history)
  "(values window cell): the first occurrence of HISTORY, most recent first, whose window
OWNED, pairs of (TIER . WINDOWS), lists for a tier of its cell; NIL when none does."
  (loop for occurrence in history
        for window = (occurrence-window occurrence)
        for cell = (occurrence-cell occurrence)
        when (loop for (tier . owned) in owned
                   thereis (and (eq cell (tier-cell tier))
                                (member window owned :test #'eq)))
          return (values window cell)))

(defun active-item (item plan)
  "ITEM itself when it is a window; else what its active leaf in PLAN holds, or
NIL without one."
  (if (container-p item)
      (let ((leaf (active-leaf item plan)))
        (and leaf (child-item leaf)))
      item))

(defun float-window (float plan owned)
  "The window of OWNED that FLOAT, a float's item in PLAN, shows: its active one,
else the first of it that PLAN shows visible; NIL when there is neither."
  (flet ((owned-p (window) (member window owned :test #'eq)))
    (let ((active (active-item float plan)))
      (if (owned-p active)
          active
          (find-if (lambda (window)
                     (let ((placement (plan-placement plan window)))
                       (and (owned-p window)
                            placement
                            (placement-visible-p placement))))
                   (item-windows float))))))

(defun layout-window (tier owned)
  "The window TIER's layout shows of OWNED, the windows it owns that may take the
focus, in its order: for :TILED the active leaf of its plan when OWNED holds it,
else the first of OWNED, as when the plan has no entry for its tree or is older
than a minimise; for :FLOATING the window of the topmost float, as the plan draws
them, that shows one of OWNED (FLOAT-WINDOW), else the last of OWNED, as without
a plan. NIL when OWNED is empty."
  (let ((plan (tier-plan tier)))
    (ecase (tier-layer tier)
      (:tiled
       (let ((window (and plan (active-item (plan-tree plan) plan))))
         (if (member window owned :test #'eq)
             window
             (first owned))))
      (:floating
       (or (and plan
                (some (lambda (float) (float-window float plan owned))
                      (reverse (drawn-floats plan))))
           (car (last owned)))))))

(defun tier-window (pair history)
  "The window PAIR, of FOCUSABLE-TIERS, answers for HISTORY, most recent first: its
most recent window, else the one its layout shows."
  (or (recent-owned-window (list pair) history)
      (layout-window (car pair) (cdr pair))))

(defun next-tier-window (tiers history window)
  "The window of the tier after WINDOW's, going round the tiers of TIERS, bottom to
top, that are of its tier's monitor, and back to the first, the first such tier with a
window answering: each TIER-WINDOW of HISTORY, most recent first, a suppressed window
never one. WINDOW's own tier is left out. NIL without WINDOW, when no tier owns it, or when
no other tier has a window."
  (let* ((owned (focusable-tiers tiers))
         (own (and window
                   (find-if (lambda (pair) (member window (cdr pair) :test #'eq))
                            owned))))
    (when own
      (let* ((stack (monitor-tiers owned (tier-monitor (car own)) :key #'car))
             (start (position own stack)))
        (loop for step from 1 below (length stack)
              for pair = (nth (mod (+ start step) (length stack)) stack)
              thereis (tier-window pair history))))))

(defun cell-window (tiers cell history)
  "The window of CELL among TIERS: the most recent owned window over all of
CELL's tiers, else the first window their layouts show, bottom to top, a
suppressed window never one. NIL when no tier of CELL owns another."
  (let ((owned (remove-if-not (lambda (pair) (eq cell (tier-cell (car pair))))
                              (focusable-tiers tiers))))
    (or (recent-owned-window owned history)
        (loop for (tier . windows) in owned
              thereis (layout-window tier windows)))))

(defun display-render-operations (tiers live size-of
                                  &optional (cut-of (constantly nil))
                                            (clipped-p (constantly nil)))
  "Operations that put TIERS, bottom to top, on screen: each tier's plan in
order, then a :hide for each window of LIVE no tier's plan places. SIZE-OF maps
a window to the (values width height) it reported, CUT-OF a tier to the rect its
display cuts to, or NIL, and CLIPPED-P says whether a window has a clip."
  (plans-render-operations (mapcar #'tier-plan tiers) live size-of
                           (mapcar cut-of tiers) clipped-p))
