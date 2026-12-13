(in-package #:orrery.model)

;;;; The display: a stack of tiers, bottom to top, each pairing a cell with one
;;;; of its layers and carrying the plan that layer draws and the windows it
;;;; holds. A display is composed from the cells' stored plans whenever it is
;;;; read; it is never stored. See design § The display.

(defstruct tier
  "One cell's layer on display: its CELL (opaque here, compared with EQ only),
its LAYER (:TILED or :FLOATING), the PLAN that layer draws, and the WINDOWS it
holds, drawn or not. A tier's plan is its cell's plan restricted to its layer
(LAYER-PLAN) and, once composed, less the windows a higher tier holds."
  cell
  layer
  plan
  windows)

(defun tier-focus (tier window cell)
  "WINDOW when TIER's cell is CELL and TIER's windows include WINDOW, else NIL:
the one tier that holds WINDOW and is the tier of CELL, and so the only one that
paints it in the focus colour or gives it the focused raise. CELL and WINDOW are
the pair KEYBOARD-FOCUS answers."
  (when (and window
             (eq cell (tier-cell tier))
             (member window (tier-windows tier) :test #'eq))
    window))

(defun plan-without (plan windows)
  "PLAN less WINDOWS: each entry for a window of WINDOWS removed, and each bar
whose subject is one of them. Every other slot is kept, so a plan still names
its tree, history, floating input and zooms. PLAN itself when nothing is
removed: no window entry and no bar."
  (flet ((excluded-p (subject) (member subject windows :test #'eq)))
    (let ((entries (remove-if (lambda (entry) (excluded-p (car entry)))
                              (plan-windows plan)))
          (bars (remove-if (lambda (bar) (excluded-p (bar-subject bar)))
                           (plan-bars plan))))
      (if (and (= (length entries) (length (plan-windows plan)))
               (= (length bars) (length (plan-bars plan))))
          plan
          (plan-with plan :windows entries :bars bars)))))

(defun owned-only (windows owned)
  "The windows of WINDOWS that OWNED holds, in WINDOWS' order."
  (remove-if-not (lambda (window) (member window owned :test #'eq)) windows))

(defun owned-plan (plan owned)
  "PLAN less the windows OWNED does not hold: each entry for a window not in
OWNED, and each bar whose subject is a container with no window of OWNED under
it (ITEM-WINDOWS). Every other slot is kept, and PLAN itself when nothing is
removed: no window entry and no bar."
  (let ((covered (remove-if (lambda (window) (member window owned :test #'eq))
                            (mapcar #'car (plan-windows plan))))
        (empty (loop for bar in (plan-bars plan)
                     for subject = (bar-subject bar)
                     when (and (container-p subject)
                               (null (intersection (item-windows subject) owned
                                                   :test #'eq)))
                       collect subject)))
    (plan-without plan (append covered empty))))

(defun layer-plan (plan layer)
  "PLAN restricted to LAYER: :TILED keeps the tiled entries, every container and
every bar; :FLOATING keeps the floating entries and no container or bar. Each
keeps only the zooms whose window is of LAYER, so a tier shows a zoom only when
it holds the zoom's subject. Every other slot is kept."
  (let ((tiled-p (ecase layer (:tiled t) (:floating nil))))
    (flet ((of-layer-p (window)
             (eq tiled-p (eq :tiled (plan-layer plan window)))))
      (plan-with plan
                 :windows (remove-if-not (lambda (entry)
                                           (of-layer-p (car entry)))
                                         (plan-windows plan))
                 :containers (if tiled-p (plan-containers plan) '())
                 :bars (if tiled-p (plan-bars plan) '())
                 :zooms (remove-if-not (lambda (zoom)
                                         (of-layer-p (car zoom)))
                                       (plan-zooms plan))))))

(defun covering-windows (tiers)
  "For each of TIERS, bottom to top, the windows the tiers above it hold: one
list per tier, the topmost tier's empty. Ownership is by a tier's WINDOWS,
never by what its plan draws, so a higher tier whose plan is empty still wins
the windows it holds. The one calculation composition and the zoom's ownership
make (ARRANGE's :OWNED), so drawing and zooming cannot disagree."
  (loop for higher on tiers
        collect (loop for tier in (rest higher)
                      append (tier-windows tier))))

(defun compose-display (tiers)
  "TIERS, bottom to top, each with a new plan less the windows every higher
tier holds (COVERING-WINDOWS); the cell, layer and windows are kept, and a plan
with nothing omitted is the plan itself."
  (loop for tier in tiers
        for covered in (covering-windows tiers)
        collect (make-tier :cell (tier-cell tier)
                           :layer (tier-layer tier)
                           :windows (tier-windows tier)
                           :plan (plan-without (tier-plan tier) covered))))

(defun tiers-above (tiers cell layer)
  "The tiers of TIERS, bottom to top, above the one of CELL and LAYER, the first
such tier being left out; NIL when TIERS holds no tier of CELL and LAYER."
  (rest (member-if (lambda (tier)
                     (and (eq cell (tier-cell tier))
                          (eq layer (tier-layer tier))))
                   tiers)))

(defun display-render-operations (tiers live size-of)
  "Operations that put TIERS, bottom to top, on screen: each tier's plan in
order, then a :hide for each window of LIVE no tier's plan places. SIZE-OF maps
a window to the (values width height) it reported."
  (plans-render-operations (mapcar #'tier-plan tiers) live size-of))
