;;;; Desired chrome: chrome items, ring and shadow strips and tab bars, decided
;;;; from a plan. See design § Desired chrome.

(in-package #:orrery.model)

;;; Items

(defstruct (chrome-item (:copier nil))
  "One piece of chrome as a plain value. KEY identifies it across plans, built
by RING-KEY, SHADOW-KEY, BAR-KEY (a shared tab bar, from the id of its
container), CHILD-BAR-KEY (a title or folded strip, from its subject) or
SELECTION-KEY. ORIGIN is where it sits: (:window-below window dx dy) for a
shadow strip, relative to its window's client, the client being the window as
sized by the client itself, or (:screen x y) for the rest. WIDTH and HEIGHT are
its planned size. PICTURE is the list of its drawing steps, painted in order, in item coordinates or, when ORIENTATION is
:vertical, in those of the item lying down, HEIGHT wide and WIDTH high, which the
painter turns: (:fill x y width height colour), and (:text string x y width height
colour family size), STRING on one line from the left of its rect, centred
vertically and clipped to it; :glyph is as :text, but its ink is centred
across its rect too; (:shape rings colour) fills RINGS, flat x y lists of
whole pixels, as one path, even-odd (ICON-STEPS). Colours are integers #xRRGGBBAA. PRESS-REGIONS are
the parts of it that take a press, PRESS-REGIONs that do not overlap, left to
right; nil for chrome that takes none. SHOWN is the box, in item coordinates, that the
item shows where it is cut at a display's edge (CUT-CHROME), or NIL for the whole of it;
only the applier, and what compares content, reads it."
  (key nil :read-only t)
  (origin nil :read-only t)
  (width 0 :read-only t)
  (height 0 :read-only t)
  (orientation :horizontal :read-only t)
  (picture '() :read-only t)
  (press-regions '() :read-only t)
  (shown nil :read-only t))

(defstruct (press-region (:copier nil))
  "A part of a chrome item that takes a press, and what the press focuses. BOX:
where it lies, in item coordinates. WINDOW: the window its caption names, the one
the press focuses. SUBJECT: the window or container WINDOW must still belong to,
what the WM checks. CELL: the cell the plan it was derived from is of, opaque
here, so a press is acted on only while that cell is shown. TITLE-P: whether it is
SUBJECT's own title or tab, the bars a double-click acts on (DEC-433), and not a
folded strip."
  (box nil :read-only t)
  (window nil :read-only t)
  (subject nil :read-only t)
  (cell nil :read-only t)
  (title-p nil :read-only t))

(defun same-press-region-p (a b)
  "Whether press regions A and B lie in the same box and name the same window,
subject and cell, and are both a title or neither: the same press, so a surface that
carries one needs no new one."
  (and (equal (press-region-box a) (press-region-box b))
       (eq (press-region-window a) (press-region-window b))
       (eq (press-region-subject a) (press-region-subject b))
       (eq (press-region-cell a) (press-region-cell b))
       (eq (press-region-title-p a) (press-region-title-p b))))

(defun chrome-item-shown-box (item)
  "The box of ITEM, in its own coordinates, that it shows: its SHOWN box, or the whole of
it."
  (or (chrome-item-shown item)
      (list 0 0 (chrome-item-width item) (chrome-item-height item))))

(defun press-boxes (item)
  "The input region ITEM's surface asks for: the boxes of its press regions, and of a cut
item their parts inside its shown box, in the surface's coordinates."
  (let ((boxes (mapcar #'press-region-box (chrome-item-press-regions item)))
        (shown (chrome-item-shown item)))
    (if shown
        (destructuring-bind (x y width height) shown
          (declare (ignore width height))
          (loop for box in boxes
                for part = (box-overlap box shown)
                when part collect (local-box part x y)))
        boxes)))

(defun pressed-region (item point)
  "The press region of ITEM, a chrome item with a :screen origin, that a press
river reported on its surface landed in, the seat's pointer being at POINT, (x .
y) on screen or nil; nil when none holds it. River has hit tested the surface,
so a lone region took the press wherever the pointer is: a touch moves no
pointer (DEC-234)."
  (let ((regions (chrome-item-press-regions item)))
    (if (rest regions)
        (when point
          (destructuring-bind (x y) (rest (chrome-item-origin item))
            (let ((local (cons (- (car point) x) (- (cdr point) y))))
              (find-if (lambda (region)
                         (rect-holds-point-p (box-rect (press-region-box region))
                                             local))
                       regions))))
        (first regions))))

;;; Keys. A key stays a list; read it only through the readers. Chrome that two displays
;;; could ask for at once names the MONITOR that draws it, last: the pad dim, and a
;;; container's bar, border and frame. The id is opaque here, and a key made without
;;; one names no monitor.

(defun named-by-monitor (key monitor)
  "KEY with MONITOR, an id or nil, last."
  (if monitor (append key (list monitor)) key))

(defun ring-key (window edge)
  "The key of WINDOW's ring strip on EDGE, one of :top :bottom :left :right."
  (list :ring window edge))

(defun shadow-key (window layer edge)
  "The key of LAYER of WINDOW's shadow on EDGE, one of :right :bottom. LAYER
counts from 0 in the order of the style's shadow offsets."
  (list :shadow window layer edge))

(defun bar-key (id &optional monitor)
  "The chrome key of the shared tab bar of the container with ID, as MONITOR draws it.
An error for nil ID: a bar belongs to a container of a stamped tree."
  (check-type id (not null))
  (named-by-monitor (list :bar id) monitor))

(defun child-bar-key (item &optional monitor)
  "The chrome key of the title or folded strip of ITEM, a window or a container:
its live identity for a window, which is drawn once, and for a container its stamped
ID and MONITOR, which draws it. The same key whichever of the two the bar is, and
never BAR-KEY's shared tab key, so a parent title and a nested tab bar live and die
apart (DEC-232)."
  (if (container-p item)
      (named-by-monitor (list :bar :child (container-id item)) monitor)
      (list :bar :child item)))

(defun selection-key (index edge)
  "The key of the strip on EDGE of the selection outline's box around the item
at INDEX of those it outlines, EDGE one of :top :bottom :left :right: one for all
displays."
  (list :selection index edge))

(defun container-border-key (id edge &optional monitor)
  "The key of the strip at EDGE of the border of the container with ID, as MONITOR
draws it."
  (named-by-monitor (list :container id edge) monitor))

(defun frame-key (framed edge)
  "The key of the strip at EDGE of the frame of what FRAMED, a bar's key, names: it
names a monitor when FRAMED does."
  (list :frame framed edge))

(defun drop-key (role edge)
  "The key of a drop outline's strip on EDGE, one of :top :bottom :left :right;
ROLE is :grabbed, the carried item, or :hint, where it lands: one for all displays."
  (list :drop role edge))

(defun split-key (edge)
  "The key of the strip that marks a pending split on EDGE, one of :top :bottom :left
:right: one for all displays."
  (list :split edge))

(defun pad-dim-key (&optional monitor)
  "The key of the pad dim over MONITOR."
  (named-by-monitor (list :pad-dim) monitor))

(defun message-key ()
  "The key of orrery's own message: one for all displays."
  (list :message))

(defun chrome-key-kind (key)
  "KEY's kind: :ring, :shadow, :frame, :container, :bar, :selection, :split, :drop,
:pad-dim or :message."
  (first key))

(defun chrome-key-window (key)
  "The window of the ring or shadow key KEY, or of the CHILD-BAR-KEY of one; for a
container's child bar its id, and nil for a shared tab bar's BAR-KEY."
  (if (eq :bar (chrome-key-kind key))
      (and (eq :child (second key)) (third key))
      (second key)))

(defun pad-dim-item (rect colour &optional monitor)
  "The chrome item of the pad dim of MONITOR over RECT in COLOUR: one fill covering RECT,
at its screen origin, taking no press."
  (let ((width (rect-width rect))
        (height (rect-height rect)))
    (make-chrome-item
     :key (pad-dim-key monitor)
     :origin (list :screen (rect-x rect) (rect-y rect))
     :width width :height height
     :picture (list (list :fill 0 0 width height colour)))))

;;; Boxes: integer (x y width height) lists, in screen or item coordinates.

(defun rect-box (rect)
  "The box (x y width height) of RECT."
  (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect)))

(defun box-rect (box)
  "The rect BOX, an (x y width height) list, names."
  (destructuring-bind (x y width height) box
    (rect x y width height)))

(defun box-overlap (box bounds)
  "The part of BOX inside BOUNDS, both boxes, or nil when they share no pixel.
A box with a negative width or height shares none."
  (destructuring-bind (x y width height) box
    (destructuring-bind (bx by bwidth bheight) bounds
      (let ((x0 (max x bx))
            (y0 (max y by))
            (x1 (min (+ x width) (+ bx bwidth)))
            (y1 (min (+ y height) (+ by bheight))))
        (when (and (< x0 x1) (< y0 y1))
          (list x0 y0 (- x1 x0) (- y1 y0)))))))

(defun box-minus (box cut)
  "BOX less the part of it inside CUT, both boxes, as a list of boxes: the bands
above and below the cut, and the parts beside it between them. BOX itself when
they share no pixel; none when CUT covers it."
  (let ((part (box-overlap box cut)))
    (if (null part)
        (list box)
        (destructuring-bind (x y width height) box
          (destructuring-bind (px py pw ph) part
            (remove nil
                    (list (when (< y py)
                            (list x y width (- py y)))
                          (when (< (+ py ph) (+ y height))
                            (list x (+ py ph) width (- (+ y height) (+ py ph))))
                          (when (< x px)
                            (list x py (- px x) ph))
                          (when (< (+ px pw) (+ x width))
                            (list (+ px pw) py (- (+ x width) (+ px pw)) ph)))))))))

(defun cut-box (box cuts)
  "BOX less each of the boxes CUTS, as a list of the boxes left; none when
together they cover it."
  (loop with parts = (list box)
        for cut in cuts
        do (setf parts (loop for part in parts append (box-minus part cut)))
        finally (return parts)))

(defun opaque-p (colour)
  "True when COLOUR, #xRRGGBBAA, has a non-zero alpha."
  (plusp (ldb (byte 8 0) colour)))

(defun fill-steps (box colour &optional (bounds box))
  "A list of the :fill step of the part of BOX inside BOUNDS, in COLOUR; empty
when no part is, or COLOUR is transparent."
  (let ((part (box-overlap box bounds)))
    (when (and part (opaque-p colour))
      (list (append (list :fill) part (list colour))))))

(defun local-box (box x y)
  "BOX moved to the coordinates of a strip at screen X Y."
  (destructuring-bind (bx by width height) box
    (list (- bx x) (- by y) width height)))

;;; Cutting at a display's edge (design § Cutting at the edge): orrery cuts the chrome
;;; river does not, which is every item but a shadow.

(defun showing (item box)
  "ITEM, showing only BOX of itself."
  (make-chrome-item :key (chrome-item-key item) :origin (chrome-item-origin item)
                    :width (chrome-item-width item) :height (chrome-item-height item)
                    :orientation (chrome-item-orientation item)
                    :picture (chrome-item-picture item)
                    :press-regions (chrome-item-press-regions item)
                    :shown box))

(defun cut-item (item bounds)
  "ITEM cut to BOUNDS, a screen box: ITEM itself when inside them or a shadow, which
river cuts with its window; NIL when outside them; else showing its part inside."
  (destructuring-bind (kind &rest arguments) (chrome-item-origin item)
    (if (eq :window-below kind)
        item
        (destructuring-bind (x y) arguments
          (let* ((box (list x y (chrome-item-width item) (chrome-item-height item)))
                 (part (box-overlap box bounds)))
            (cond ((equal part box) item)
                  (part (showing item (local-box part x y)))))))))

(defun cut-chrome (items rect)
  "ITEMS as they show on a display cut to RECT: each as CUT-ITEM leaves it, those outside
left out. ITEMS themselves for a NIL RECT, which cuts nothing."
  (if rect
      (loop with bounds = (rect-box rect)
            for item in items
            for cut = (cut-item item bounds)
            when cut collect cut)
      items))

;;; Rings: their colours, and the bands they paint.

(defun ring-colour (ring focused-p)
  "RING's focused colour when FOCUSED-P, else its unfocused colour."
  (if focused-p (ring-focused ring) (ring-unfocused ring)))

(defun ring-bands (style focused-p)
  "The outer bands of STYLE as (distance width colour), innermost first: DISTANCE is
the summed widths of the rings inside it, COLOUR its focused colour when
FOCUSED-P. Rings with no width or no colour are left out; they still count in
the distances."
  (loop with distance = 0
        for ring in (outer-bands style)
        for width = (ring-width ring)
        for colour = (ring-colour ring focused-p)
        when (and (plusp width) (opaque-p colour))
          collect (list distance width colour)
        do (incf distance width)))

;;; Placed bars: where each bar of a plan lies, and what gives way to it. A bar
;;; paints its box, whose lower edge is the row just below it. A window, or a
;;; bar, that a bar's subject holds and that starts painting above that edge
;;; gives way: it starts at the lowest lower edge among the bars that hold it
;;; and reach below its first row (DEC-224, DEC-233, ISS-006).

(defstruct (placed-bar (:copier nil))
  "A bar where the plan places it. BAR: the published bar record it draws. BOX:
its screen box. DROP: how far below its reserve's top it starts: down to the
lowest lower edge among the bars above it that hold it and reach below its
first row, else 0."
  (bar nil :read-only t)
  (box nil :read-only t)
  (drop 0 :read-only t))

(defun bar-lower-edge (placed)
  "The row just below the last row PLACED, a placed bar, paints."
  (destructuring-bind (x y width height) (placed-bar-box placed)
    (declare (ignore x width))
    (+ y height)))

(defun giving-way-edge (item top bars &optional (overlap 0))
  "The row from which ITEM starts painting, or nil when it does not give way:
the lowest lower edge among BARS, placed bars, that hold ITEM and whose box
reaches below TOP, ITEM's first painted row. A bar whose lower edge touches
TOP does not cut it, nor one that reaches past it by the seam OVERLAP: they
share that border."
  (let ((edges (loop for placed in bars
                     for edge = (bar-lower-edge placed)
                     when (and (< (+ top overlap) edge)
                               (bar-holds-p (placed-bar-bar placed) item))
                       collect edge)))
    (when edges (reduce #'max edges))))

(defun bar-drop (bar bars overlap)
  "The drop of BAR under BARS, the placed bars drawn before it: down to the
lowest lower edge among those that hold its subject and reach below its first
row by more than the seam OVERLAP, else 0."
  (let* ((reserve (bar-reserve bar))
         (top (rect-y reserve))
         (edge (giving-way-edge (bar-subject bar) top bars overlap)))
    (if edge (- edge top) 0)))

(defun bar-box (bar drop)
  "The screen box of BAR starting DROP lower, or nil when the bar has no area.
The bar is its reserve, at the tile's full width and the reserve's height,
moved down by DROP and kept inside its bounds: a bar takes no gap share from
its band and paints nothing past its seam."
  (when (has-area-p (bar-reserve bar))
    (box-overlap (rect-box (rect-moved (bar-reserve bar) 0 drop))
                 (rect-box (bar-bounds bar)))))

(defun bar-entry (plan bar)
  "The container entry of PLAN that decides whether BAR is drawn: a shared tab
bar's subject's own entry, else the deepest, in pre-order, whose container
holds a title's or strip's subject; nil when no container holds the subject, as
for a float. A folded container's own entry is hidden and its strip still
shows, so a child bar hangs on the entry that holds it."
  (let ((subject (bar-subject bar))
        (deepest nil))
    (if (eq :tab (bar-kind bar))
        (plan-container-entry plan subject)
        (dolist (entry (plan-containers plan) deepest)
          (when (inside-p subject (container-entry-container entry))
            (setf deepest entry))))))

(defun maximised-title-p (plan bar)
  "Whether BAR is the maximised title a zoom has PLAN draw: a :title bar whose
subject, a tile or a float, the plan shows :maximized."
  (and (eq :title (bar-kind bar))
       (eq :maximized (plan-zoom-of plan (bar-subject bar)))))

(defun bar-shown-p (plan bar)
  "Whether PLAN draws BAR: the entry BAR-ENTRY finds is visible, or there is
none. A zoom hides every container entry, and so every bar but the maximised
title it publishes for the zoomed tile."
  (let ((entry (bar-entry plan bar)))
    (or (null entry)
        (container-entry-visible-p entry)
        (maximised-title-p plan bar))))

(defun visible-entries (plan)
  "PLAN's visible container entries, in plan order."
  (remove-if-not #'container-entry-visible-p (plan-containers plan)))

(defun placed-bars (plan)
  "The bars PLAN draws, as placed bars in bar-list order; none when PLAN has no
style. Bars come in plan order, so a bar is known before the bars drawn after
it, and a bar with no area draws none."
  (let ((style (plan-style plan))
        (bars '()))
    (when style
      (dolist (bar (plan-bars plan))
        (when (bar-shown-p plan bar)
          (let* ((drop (bar-drop bar bars (overlap-allowance style)))
                 (box (bar-box bar drop)))
            (when box
              (push (make-placed-bar :bar bar :box box :drop drop) bars))))))
    (nreverse bars)))

;;; Pictures. In a floating container a window looks as a tile does, and nothing in one
;;; float cuts or covers what another draws. So each float is drawn as a plan of its own
;;; whose tree is that container, every window in it a tile there, and a plain float
;;; keeps only its own entry and windows.

(defun plan-pictures (plan)
  "PLAN as the pictures its chrome is derived from and stacked by, bottom to top, each
\(FLOAT . PICTURE), PICTURE a plan: the tiles first, under NIL, then each float, a window
or a container, in the order drawn, each a picture of that float alone (FLOAT-PICTURE).
PLAN alone, under NIL, when it floats no container."
  (if (notany #'container-p (mapcar #'child-item (plan-floating plan)))
      (list (cons nil plan))
      (cons (cons nil (layer-plan plan :tiled))
            (mapcar (lambda (float) (cons float (float-picture plan float)))
                    (drawn-floats plan)))))

(defun drawn-floats (plan)
  "The items of PLAN's floats, windows and containers, in the order drawn, the
topmost last."
  (remove-duplicates
   (loop for (window) in (plan-windows plan)
         for entry = (holding-entry (plan-floating plan) window)
         when entry collect (child-item entry))
   :from-end t))

(defun float-picture (plan float)
  "The plan of FLOAT, a float's item in PLAN, alone: PLAN with the windows, containers and
bars of FLOAT, their zooms, history and stacking alone, and its style the floating style.
Its tree is FLOAT and it floats nothing when FLOAT is a container; for a plain window its
tree is NIL and it floats that window's own entry alone."
  (flet ((of-float (entries subject)
           (remove-if-not (lambda (entry) (lineage float (funcall subject entry)))
                          entries)))
    (plan-with plan
               :windows (of-float (plan-windows plan) #'car)
               :containers (of-float (plan-containers plan) #'container-entry-container)
               :bars (of-float (plan-bars plan) #'bar-subject)
               :style (floating-style (plan-style plan))
               :tree (and (container-p float) float)
               :floating (unless (container-p float)
                           (list (floating-entry (plan-floating plan) float)))
               :zooms (of-float (plan-zooms plan) #'car)
               :history (of-float (plan-history plan) #'identity)
               :stacking (of-float (plan-stacking plan) #'identity))))

;;; Frames. A frame is the part of one rect outside another rect within it, as
;;; four strips: the top and bottom ones run its whole width and own the
;;; corners, and the left and right ones lie between them.

(defun frame-strips (outer inner)
  "The frame of the rect OUTER around the rect INNER, as (edge box) strips,
those with area, in the order :top :bottom :left :right."
  (destructuring-bind (x y width height) (rect-box outer)
    (destructuring-bind (ix iy iwidth iheight) (rect-box inner)
      (remove-if-not (lambda (box) (and (plusp (third box)) (plusp (fourth box))))
                     (list (list :top (list x y width (- iy y)))
                           (list :bottom (list x (+ iy iheight) width
                                               (- (+ y height) (+ iy iheight))))
                           (list :left (list x iy (- ix x) iheight))
                           (list :right (list (+ ix iwidth) iy
                                              (- (+ x width) (+ ix iwidth))
                                              iheight)))
                     :key #'second))))

(defun frame-fills (bands room cuts)
  "The :fill steps of BANDS, (outer inner colour) frames, in the box ROOM less
the boxes CUTS, all in screen coordinates."
  (loop for (outer inner colour) in bands
        append (loop for (nil box) in (frame-strips outer inner)
                     for part = (box-overlap box room)
                     when part
                       append (loop for piece in (cut-box part cuts)
                                    append (fill-steps piece colour)))))

(defun local-fills (fills x y)
  "FILLS, :fill steps on the screen, in the coordinates of a strip at X Y."
  (loop for (nil fx fy width height colour) in fills
        collect (list :fill (- fx x) (- fy y) width height colour)))

(defun window-ring-strips (window item lines style focused-p bar-edge
                           &key protect-box inner-cuts outer-cuts
                                (key #'ring-key))
  "The screen strips framing WINDOW's shown ITEM, its box: the inner border
inside it, within the container borders' LINES, and the rings outside it. When
BAR-EDGE is set the top strip gives way to a containing bar. PROTECT-BOX, the
focused item's, takes no paint. INNER-CUTS, boxes, are cut from the inner
border: the bars, which lie over it. OUTER-CUTS are cut from an unreserved
outer border: the other items. Each strip is keyed (funcall KEY WINDOW edge)."
  (let* ((inner (style-inner-border style))
         (border-box (apply #'inset-rect item lines))
         (client (grown-rect border-box (- (inner-border-width style))))
         (outer-p (and (style-outer-border style)
                       (not (ring-reserved-p (style-outer-border style)))))
         (border-bands (when inner
                         (list (list border-box client
                                     (ring-colour inner focused-p)))))
         (bands (ring-bands style focused-p)))
    (flet ((ring-frames (bands)
             (loop for (distance width colour) in bands
                   collect (list (grown-rect item (+ distance width))
                                 (grown-rect item distance)
                                 colour)))
           (outer-band-p (band) (zerop (first band))))
      (when (has-area-p item)
        (loop for (edge (x y width height))
                in (frame-strips (grown-rect item (rings-width style)) client)
              for room = (if (and bar-edge (eq edge :top))
                             (list x bar-edge width (- (+ y height) bar-edge))
                             (list x y width height))
              collect
              (flet ((fills (bands cuts)
                       (frame-fills bands room
                                    (if protect-box
                                        (cons protect-box cuts)
                                        cuts))))
                (make-chrome-item
                 :key (funcall key window edge)
                 :origin (list :screen x y)
                 :width width :height height
                 :picture (local-fills
                           (append
                            (fills border-bands inner-cuts)
                            (fills (ring-frames
                                    (when outer-p
                                      (remove-if-not #'outer-band-p bands)))
                                   outer-cuts)
                            (fills (ring-frames
                                    (if outer-p
                                        (remove-if #'outer-band-p bands)
                                        bands))
                                   '()))
                           x y))))))))

(defun subject-bar (subject bars)
  "The placed bar of BARS whose subject is SUBJECT, a window or a container, else
nil: the title or folded strip it publishes for itself."
  (find-if (lambda (placed) (eq subject (bar-subject (placed-bar-bar placed))))
           bars))

(defun window-item-rect (window placed bars style)
  "The item of WINDOW with the placement PLACED: its own bar's published bounds
when BARS has one for it, else the box around its client. The bar and the client
are one item, so this is the rect the style's rings frame from outside."
  (let ((own (subject-bar window bars)))
    (if own
        (bar-bounds (placed-bar-bar own))
        (client-box placed style))))

(defun plan-suppressed-windows (plan)
  "The windows PLAN's tree and floating list suppress (SUPPRESSED-WINDOWS): a bar
that stands for one is no destination. None in a plan without a tree, the empty
one's."
  (when (plan-tree plan)
    (suppressed-windows (plan-tree plan) (plan-floating plan))))

(defun plan-item-rects (plan bars)
  "The items of PLAN a directional move may go to, as (window . rect) in plan order:
the frames PLAN-ITEM-FRAMES gives — what the picture shows — less the bars of
suppressed windows. A window whose own bar BARS has
is visible through that bar — a folded strip shows while its client does not —
and its item is its frame, the bar's bounds; a shared tab pane is the whole tab
frame. Else it shows only when its placement does."
  (loop with suppressed = (plan-suppressed-windows plan)
        for (window rect) in (plan-item-frames plan bars)
        unless (member window suppressed :test #'eq)
          collect (cons window rect)))

(defun bar-destination (plan bar)
  "The window BAR of PLAN stands for as a destination of a directional move, when
its subject is a container: the container's active window, for a folded strip, or
for another bar when that window has no entry of its own, its active child being
covered. NIL for any other bar."
  (let ((subject (bar-subject bar)))
    (when (container-p subject)
      (let ((window (active-window subject plan)))
        (and window
             (or (eq :strip (bar-kind bar))
                 (null (assoc window (plan-windows plan) :test #'eq)))
             window)))))

(defun folded-container-bars (plan bars)
  "The (subject window box) entries a container's bar adds to PLAN's items: for
each placed bar of BARS that stands for a window (BAR-DESTINATION), the bar's
container subject, that window, in the box the bar is painted in, unless the
container is suppressed, as that window then is."
  (loop with suppressed = (plan-suppressed-windows plan)
        for placed in bars
        for bar = (placed-bar-bar placed)
        for window = (bar-destination plan bar)
        when (and window (not (member window suppressed :test #'eq)))
          collect (list (bar-subject bar) window (placed-bar-box placed))))

(defun folded-container-rects (plan bars)
  "The (window . rect) entries a container's bar adds to PLAN's items
(FOLDED-CONTAINER-BARS): that window in the box the bar is painted in. An entry
is a destination only, so it joins neither PLAN-ITEM-RECTS nor PLAN-ITEM-FRAMES:
nothing draws it, nothing hit-tests it, and no direction is measured from it."
  (loop for (nil window box) in (folded-container-bars plan bars)
        collect (cons window (box-rect box))))

(defun shown-item-rect (plan bars item)
  "The rect ITEM, a window or a container, shows as in PLAN's picture, whose BARS
are placed: a container's visible entry, a window's item, or the strip ITEM is
folded to. Nil when the picture shows no part of it."
  (or (visible-container-rect plan item)
      (second (assoc item (plan-item-frames plan bars) :test #'eq))
      (let ((strip (subject-bar item bars)))
        (and strip (box-rect (placed-bar-box strip))))))

(defun shared-title-bar (plan window placed bars)
  "The shown shared tab bar that directly titles the full pane of WINDOW, whose
placement is PLACED: WINDOW is the bar entry's active child, directly under the
bar, and its rect is the pane inset on its right, bottom and left but not its
top."
  (let ((style (item-style plan window)))
    (find-if (lambda (candidate)
               (let ((bar (placed-bar-bar candidate)))
                 (when (eq :tab (bar-kind bar))
                   (let* ((entry (bar-entry plan bar))
                          (active (and entry (container-entry-active entry)))
                          (content (and entry (container-entry-content entry)))
                          (reserve (bar-reserve bar)))
                     (and active (eq window (child-item active))
                          content
                          (rect-below-reserve-p content reserve)
                          (equalp (placement-rect placed)
                                  (client-in-tile (round-rect content) style
                                                  :top nil
                                                  :lines (placement-lines placed)))
                          (equal (placed-bar-box candidate)
                                 (rect-box reserve)))))))
             bars)))

(defun frame-bar (plan window placed bars)
  "The title or folded strip of WINDOW, whose placement is PLACED, or the shared
tab bar of its full pane."
  (or (subject-bar window bars)
      (shared-title-bar plan window placed bars)))

(defun plan-item-frames (plan bars)
  "PLAN's displayed items as (window rect bar client-visible-p) in plan order:
what the picture frames. RECT is BAR's bounds when a bar frames the item, else
the box around the placement; BAR is FRAME-BAR of the item, a directly owned title or folded
strip, or the shared tab bar of its full pane. A window shows through its own
bar even when its client is hidden, as a folded strip does; a window with a
hidden client and no bar of its own shows nothing, so a hidden tab or the
target of a folded container is never an item. CLIENT-VISIBLE-P is the
placement's and determines whether the frame is a drop target."
  (loop for (window . placement) in (plan-windows plan)
        for visible-p = (placement-visible-p placement)
        for bar = (if visible-p
                      (frame-bar plan window placement bars)
                      (subject-bar window bars))
        when (or visible-p bar)
          collect (list window
                        (if bar
                            (bar-bounds (placed-bar-bar bar))
                            (client-box placement (plan-style plan)))
                        bar
                        visible-p)))

(defun window-tile-rect (plan window placed bars)
  "The tile of WINDOW with the placement PLACED: the room the shadow can fill. A bar's
bounds are the inset box it shares with its client, so grow that box back
through the leaf step, else the client's box the same way."
  (let ((bar (frame-bar plan window placed bars)))
    (if bar
        (box-outset (bar-bounds (placed-bar-bar bar))
                    (item-style plan (bar-subject (placed-bar-bar bar))))
        (let ((style (item-style plan window)))
          (box-outset (client-box placed style) style)))))

(defun ring-strips (plan focused bars)
  "Frame each shown item of PLAN, including folded strips and shared tab panes.
An unfocused tiled frame leaves the focused item clear. Upper bars can cut the
rings that give way, and the focused tiled rings paint over those bars; every
bar lies over a tile's inner border."
  (let* ((style (plan-style plan))
         (items (and style (plan-item-frames plan bars)))
         (focus-rect (second (assoc focused items :test #'eq)))
         (focus-box (and focus-rect
                         (rect-box (border-box focus-rect style))))
         (bar-boxes (mapcar #'placed-bar-box bars))
         (covers (and style (seam-covers plan items bars))))
    (flet ((tiled-p (window) (eq :tiled (plan-layer plan window))))
      (loop for (window rect bar) in items
            for focused-p = (eq window focused)
            for tiled-p = (tiled-p window)
            unless (eq :fullscreen (plan-zoom-of plan window))
              append (window-ring-strips
                      window rect
                      (placement-lines (plan-placement plan window))
                      (subject-style plan window) focused-p
                      (unless (and focused-p tiled-p)
                        (giving-way-edge window (rect-y rect)
                                         (remove bar bars :test #'eq)
                                         (overlap-allowance style)))
                      :protect-box (and tiled-p (not focused-p) focus-box)
                      :inner-cuts (cond (tiled-p bar-boxes)
                                        (bar (list (placed-bar-box bar))))
                      :outer-cuts (when tiled-p covers))))))

(defun seam-covers (plan items bars)
  "The boxes of PLAN an unreserved outer border is hidden under: its tiled
ITEMS and its BARS."
  (append (mapcar #'placed-bar-box bars)
          (loop for (window rect) in items
                when (eq :tiled (plan-layer plan window))
                  collect (rect-box rect))))

(defun container-frames (plan focused bars monitor)
  "The outer border around the box of each bar of BARS that titles a container,
and so frames no window of PLAN. The rings and inner border are left to the
windows inside. A framed embed has none: its frame is the outermost line. MONITOR is
as for CHROME-PARTS."
  (let ((style (plan-style plan)))
    (when (and style (style-outer-border style))
      (loop with items = (plan-item-frames plan bars)
            with bare = (style-with style :rings '() :inner-border nil)
            with covers = (seam-covers plan items bars)
            for placed in (set-difference bars (mapcar #'third items))
            for bar = (placed-bar-bar placed)
            for box = (bar-bounds bar)
            unless (and (embedded-p (bar-subject bar)) (embed-frame style))
            append (window-ring-strips
                    (bar-item-key bar monitor) box '(0 0 0 0) bare (bar-holds-p bar focused)
                    (giving-way-edge (bar-subject bar) (rect-y box)
                                     (remove placed bars) (overlap-allowance style))
                    :outer-cuts covers :key #'frame-key)))))

;;; Shadows. A window casts a shadow down and to the right, so that it reads as
;;; lying above what is beneath it: a float above the tiles even when its rings
;;; match theirs, a tile above its own half of the gap. A shadow layer at offset
;;; D is the border box thrown by *SHADOW-OFFSET*, then grown by D to the right
;;; and D down, less the box itself: a strip down the right side, which owns
;;; the corner, and the rest of it along the bottom. Each strip lies against
;;; the box along one edge, so a throw never opens a gap between the box and
;;; its shadow, and starts the throw in from the box's far corner, so a layer
;;; lies inside every larger one and the shadow's ends stand in from the box's
;;; left and top edges by the throw.

(defparameter *shadow-offset* '(0 0)
  "PROTOTYPE (SL-023's D3): the (x y) pixels a shadow is thrown right and down
from its border box before its layers grow it, both non-negative integers. The
style value has no room for it yet, so the config sets this.")

(defun shadow-strip-rects (border-box d &key offset)
  "The (edge x y width height) strips of BORDER-BOX's shadow at offset D, a
positive integer, thrown by OFFSET, or by *SHADOW-OFFSET* when that is nil:
:right first, then :bottom, the latter absent when the box is narrower than
the throw, and only those with area. The throw is two non-negative integers,
or an error."
  (destructuring-bind (bx by bw bh) (rect-box border-box)
    (destructuring-bind (ox oy) (or offset *shadow-offset*)
      (unless (and (integerp ox) (integerp oy) (<= 0 ox) (<= 0 oy))
        (error "orrery: a shadow is thrown by two non-negative integers, not ~S."
               (or offset *shadow-offset*)))
      (remove-if-not (lambda (strip) (and (plusp (fourth strip))
                                          (plusp (fifth strip))))
                     (list (list :right (+ bx bw) (+ by oy) (+ ox d) (+ bh d))
                           (list :bottom (+ bx ox) (+ by bh)
                                 (max 0 (- bw ox)) (+ oy d)))))))

(defun window-shadow-strips (window placed box style size-of &key bounds cuts)
  "The shadow strips BOX casts for WINDOW with the placement PLACED under STYLE, as
chrome items: per layer of the style's float shadow, in order, its right then its
bottom strip. BOX is the BORDER-BOX of the window's item. The origins follow the
size the client reports through SIZE-OF. BOUNDS, a box, keeps only the part of
each strip inside it; CUTS, boxes, take their parts out of what is left. Each item keeps its strip's rect and its picture holds the
fills of the shadow's colour that remain."
  (destructuring-bind (offsets colour) (style-float-shadow style)
    (multiple-value-bind (ax ay)
        (client-origin window (placement-rect placed) size-of)
      (loop for d in offsets
            for layer from 0
            append (loop for (edge x y width height)
                           in (shadow-strip-rects box d)
                         for part = (if bounds
                                        (box-overlap (list x y width height)
                                                     bounds)
                                        (list x y width height))
                         for pieces = (when part (cut-box part cuts))
                         when pieces
                           collect (destructuring-bind (px py pw ph) part
                                     (make-chrome-item
                                      :key (shadow-key window layer edge)
                                      :origin (list :window-below window
                                                    (- px ax) (- py ay))
                                      :width pw :height ph
                                      :picture (loop for (fx fy fw fh) in pieces
                                                     collect (list :fill
                                                                   (- fx px)
                                                                   (- fy py)
                                                                   fw fh
                                                                   colour)))))))))

(defun shadow-strips (plan size-of &optional (bars (placed-bars plan))
                                            (zooms (plan-zooms plan)))
  "The shadow strips of PLAN's floats and visible tiles, in plan order, as chrome
items: per window, per layer, the strips of its border box, its title or folded
strip included. A tile's strips are cut to its own tile, the room its gap share
gives, and by the tab bars BARS, so that no shadow reaches a neighbour or paints over a bar; a float's are whole.
SIZE-OF maps a window to the (values width height) its client reports. None
when PLAN has no style, its style has no float shadow, or ZOOMS, PLAN's own by
default, is non-empty. A tier's plan carries its own layer's zoom alone, so the
floats above a maximised tile keep their shadows and the tiles beneath a maximised
float keep theirs. A float's picture is passed the zooms of the plan it is of
\(CHROME-PARTS): one zoomed float leaves every float of its tier shadowless."
  (let ((style (plan-style plan)))
    (when (and style (style-float-shadow style) (null zooms))
      (let ((bar-boxes (mapcar #'placed-bar-box bars)))
        (loop for (window . placed) in (plan-windows plan)
              for rect = (placement-rect placed)
              for floating-p = (eq :floating (plan-layer plan window))
              when (and (placement-visible-p placed) (has-area-p rect))
                append (window-shadow-strips
                        window placed
                        (border-box (window-item-rect window placed bars style)
                                    style)
                        (subject-style plan window) size-of
                        :bounds (unless floating-p
                                  (rect-box (window-tile-rect plan window placed bars)))
                        :cuts (unless floating-p bar-boxes)))))))

(defun container-shadow-strips (picture container size-of zooms)
  "The shadow strips of CONTAINER, a floating container whose picture is PICTURE: one
shadow round its whole box, as a plain float has (SHADOW-STRIPS), which the first window
shown in it carries. None where SHADOW-STRIPS gives none, when ZOOMS, the tier's zooms,
is non-empty, and for a folded float."
  (let ((style (plan-style picture))
        (entry (plan-container-entry picture container))
        (carrier (find-if #'placement-visible-p (plan-windows picture) :key #'cdr)))
    (when (and carrier entry (container-entry-visible-p entry)
               style (style-float-shadow style) (null zooms))
      (window-shadow-strips (car carrier) (cdr carrier)
                            (border-box (inset-tile (container-entry-rect entry) style)
                                        style)
                            style size-of))))

;;; Tab bar pictures, in bar coordinates. A bar is its band, so its tabs share
;;; the whole of its width; its edge is a border drawn after them.

(defun border-steps (width height line colour
                     &key (bottom-p t) (right-p t) (left-p t))
  "A border LINE wide inside a bar WIDTH by HEIGHT, cut short where the bar has
no room for it. A bar that follows on one of these sides supplies the shared
line. The side columns still reach the last row when the bottom line belongs to
the bar below."
  (let* ((top (min line height))
         (bottom (if bottom-p (min line (- height top)) 0))
         (left (if left-p (min line width) 0))
         (right (if right-p (min line (- width left)) 0))
         (side (- height top bottom)))
    (append (fill-steps (list 0 0 width top) colour)
            (fill-steps (list 0 top left side) colour)
            (fill-steps (list 0 (- height bottom) width bottom) colour)
            (fill-steps (list (- width right) top right side) colour))))

(defun tab-spans (width count)
  "The (start . end) columns of COUNT tabs sharing WIDTH: tab k spans
⌊k·WIDTH/COUNT⌋ to ⌊(k+1)·WIDTH/COUNT⌋."
  (loop for k below count
        collect (cons (floor (* k width) count)
                      (floor (* (1+ k) width) count))))

(defconstant +tab-bar-axis+ :horizontal
  "The axis a tab bar's tabs run along: TAB-SPANS shares the bar's width
among them. Read by tabbed's step and entry handlers (DEC-392) and by a reach
step from a tab along its bar (DEC-391); nothing else. RULE-AXIS, nil for
tabbed, stays what placement, beside, move-edge and the wrap read.")

(defun text-steps (label box colour style
                   &key (kind :text) (size (style-font-size style)))
  "A list of the KIND step of LABEL in BOX in COLOUR, STYLE's font family and
SIZE: :text, drawn from the left, or :glyph, centred; empty when BOX has no
area, COLOUR is transparent or the font has no family or no size."
  (let ((family (style-font-family style)))
    (when (and (plusp (third box)) (plusp (fourth box)) (opaque-p colour)
               family (plusp size))
      (list (append (list kind label) box (list colour family size))))))

(defun layout-icon-steps (icon box colour style size)
  "The steps of ICON in BOX in COLOUR: a string as a :glyph of STYLE's font at
SIZE, a drawn icon as its :shape steps (IMP-218); empty when COLOUR is clear."
  (cond ((stringp icon)
         (text-steps icon box colour style :kind :glyph :size size))
        ((opaque-p colour) (icon-steps icon box colour))))

(defun tab-face-steps (label box colours style &optional icon)
  "The :fill of BOX and the :text of LABEL in it, in COLOURS, a (fill text)
pair, or nothing when COLOURS is nil. The text is inset by half the font
size on the left and right. ICON, when given and there is room, is drawn by
LAYOUT-ICON-STEPS in a cell STYLE's icon size wide at the right end of the
text, and the label stops an inset short of it. The icon is in the fill
SHADED, or the text colour on a clear fill."
  (when colours
    (destructuring-bind (fill text) colours
      (destructuring-bind (x y width height) box
        (let* ((inset (floor (style-font-size style) 2))
               (icon-size (or (style-icon-size style) (style-font-size style)))
               (text-width (- width (* 2 inset)))
               (cell (if (and icon (<= (+ icon-size inset) text-width))
                         icon-size
                         0))
               (label-width (- text-width (if (plusp cell) (+ cell inset) 0))))
          (append (fill-steps box fill)
                  (text-steps label (list (+ x inset) y label-width height)
                              text style)
                  (when (plusp cell)
                    (layout-icon-steps icon
                                       (list (- (+ x width) inset cell) y cell height)
                                       (if (opaque-p fill) (shaded fill) text)
                                       style icon-size))))))))

(defun tab-colours (child active style focused-p &optional changes)
  "The (fill text) colours of the tab of CHILD in a shared tab bar, ACTIVE being
its container's active child, or nil: STYLE's minimised bar colours for a
minimised child, or its inactive ones when it has none; its focused colours for
the active child when the container holds the focus (FOCUSED-P), its active
colours otherwise, its inactive colours for every other child. A framed embed's tab is
of its frame's colours (FRAME-COLOURS): whole when active, else its text alone.
STYLE and CHANGES are SUBJECT-STYLE's two values for the child's item: a tab pair
that CHANGES set wins over the frame (DEC-492)."
  (let ((inactive (style-tab-inactive style)))
    (flet ((framed (state key)
             (unless (getf changes key)
               (frame-colours (child-item child) state style))))
      (cond ((minimised-p child) (or (style-bar-minimised style) inactive))
            ((not (eq child active))
             (let ((frame (framed :inactive :tab-inactive)))
               (if (and inactive frame)
                   (list (first inactive) (first frame))
                   inactive)))
            (focused-p (or (framed :focused :tab-focused) (style-tab-focused style)))
            (t (or (framed :active :tab-active) (style-tab-active style)))))))

(defun bar-tab-steps (placed plan label-of focused-p)
  "The tab steps of PLACED, a shared tab bar of PLAN: per child of its subject,
in order, a separator in the style's bar border colour for each tab but the
first, then the tab's fill and text, in the child's own style (SUBJECT-STYLE).
The separator is as wide as that border, and there is none, nor any column
reserved for one, when the colour is not opaque; it is no wider than its tab.
The steps cover the whole bar, which is its band; the border is drawn over them."
  (destructuring-bind (x y width height) (placed-bar-box placed)
    (declare (ignore x y))
    (let* ((bar (placed-bar-bar placed))
           (container (bar-subject bar))
           (style (plan-style plan))
           (border (bar-line-colour style))
           (separator-width (if (opaque-p border) (bar-line-width style) 0))
           (entry (bar-entry plan bar))
           (active (if entry
                       (container-entry-active entry)
                       (active-child container (plan-history plan))))
           (children (container-children container)))
      (when (plusp width)
        (loop for child in children
              for (start . end) in (tab-spans width (length children))
              for k from 0
              for gap = (if (zerop k) 0 (min separator-width (- end start)))
              append (append
                      (when (plusp gap)
                        (fill-steps (list start 0 gap height) border))
                      (multiple-value-bind (own changes)
                          (subject-style plan (child-item child))
                        (tab-face-steps (tab-label child plan label-of)
                                        (list (+ start gap) 0
                                              (- end start gap) height)
                                        (tab-colours child active own focused-p
                                                     changes)
                                        own
                                        (bar-icon (child-item child) plan)))))))))

(defun child-bar-state (bar focused-p active-p)
  "The state BAR's face takes: :minimised when its subject is, :inactive for any
other folded strip, else :focused when its subject is or holds the focused window
(FOCUSED-P), :active when its subject is its parent layout's active child
(ACTIVE-P), and :inactive otherwise."
  (cond ((bar-minimised-p bar) :minimised)
        ((eq :strip (bar-kind bar)) :inactive)
        (focused-p :focused)
        (active-p :active)
        (t :inactive)))

(defun bar-subject-active-p (plan bar)
  "Whether BAR's subject is the active child of its parent layout in PLAN: its
own flag, or the maximised title the plan draws, which is the layout the zoom
flattened, so its title stays active while the seat's focus is elsewhere."
  (or (bar-active-p bar)
      (maximised-title-p plan bar)))

(defun state-colours (state style)
  "STYLE's (fill text) bar pair for STATE: :focused, :active, :inactive or
:minimised, the inactive pair when the style has no minimised one. The bar pairs,
not the tab's: a title or folded strip is a bar of its own, and its palette
answers to its subject's state."
  (ecase state
    (:focused (style-bar-focused style))
    (:active (style-bar-active style))
    (:inactive (style-bar-inactive style))
    (:minimised (or (style-bar-minimised style) (style-bar-inactive style)))))

(defun frame-colours (subject state style)
  "The (fill text) pair of a bar of SUBJECT in STATE that continues the frame STYLE puts
round an embed. NIL for any other subject, without a frame, and for a minimised embed,
whose bar says so as any other's does."
  (let ((frame (and (embedded-p subject)
                    (not (eq :minimised state))
                    (embed-frame style))))
    (when frame
      (let ((fill (ring-colour frame (eq :focused state))))
        (list fill (legible-on fill))))))

(defun lying-size (placed)
  "The (values width height) of the picture of PLACED, a bar: its box's, exchanged
for a vertical bar, whose picture is composed lying down."
  (destructuring-bind (width height) (cddr (placed-bar-box placed))
    (if (eq :vertical (bar-orientation (placed-bar-bar placed)))
        (values height width)
        (values width height))))

(defun child-bar-steps (placed plan label-of state)
  "The face steps of PLACED, a title or folded strip of PLAN: its subject's label,
inset as a tab's is, in STATE's pair of the subject's own style (SUBJECT-STYLE),
or a framed embed's (FRAME-COLOURS) unless an entry set that pair (DEC-492)."
  (let ((subject (bar-subject (placed-bar-bar placed))))
    (multiple-value-bind (style changes) (subject-style plan subject)
      (multiple-value-bind (width height) (lying-size placed)
        (tab-face-steps (item-label subject plan label-of)
                        (list 0 0 width height)
                        (or (unless (getf changes (ecase state
                                                    (:focused :bar-focused)
                                                    (:active :bar-active)
                                                    (:inactive :bar-inactive)
                                                    (:minimised :bar-minimised)))
                              (frame-colours subject state style))
                            (state-colours state style))
                        style
                        (bar-icon subject plan))))))

(defun bar-personal-steps (placed plan label-of focused-p)
  "The face steps of PLACED inside its rings: the tabs of a shared tab bar, whose
per-child state BAR-TAB-STEPS reads, or the label of a title or folded strip in
one pair."
  (if (eq :tab (bar-kind (placed-bar-bar placed)))
      (bar-tab-steps placed plan label-of focused-p)
      (child-bar-steps placed plan label-of
                       (child-bar-state (placed-bar-bar placed) focused-p
                                        (bar-subject-active-p
                                         plan (placed-bar-bar placed))))))

(defun bar-item-key (bar monitor)
  "The chrome key of BAR as MONITOR draws it: BAR-KEY of its subject's id for a shared
tab bar, CHILD-BAR-KEY of its subject for a title or folded strip."
  (if (eq :tab (bar-kind bar))
      (bar-key (container-id (bar-subject bar)) monitor)
      (child-bar-key (bar-subject bar) monitor)))

(defun following-bar-p (placed bars edge)
  "Whether a bar of BARS starts on EDGE of PLACED, :below or :right, over the
same span: the two boxes share a seam, and the bar that follows draws the one
line between them."
  (destructuring-bind (x y width height) (placed-bar-box placed)
    (flet ((follows (other)
             (destructuring-bind (ox oy ow oh) (placed-bar-box other)
               (ecase edge
                 (:below (and (= ox x) (= ow width) (= oy (+ y height))))
                 (:right (and (= oy y) (= oh height) (= ox (+ x width))))))))
      (loop for other in bars
            when (and (not (eq other placed)) (follows other)) return t))))

(defun bar-item (placed plan label-of focused press-regions
                 &key follow-bottom-p follow-right-p monitor)
  "The chrome item of PLACED, a bar of PLAN: keyed by what it is a bar of,
focused where its subject is or holds the focused window, and taking a press in
PRESS-REGIONS. FOLLOW-BOTTOM-P and FOLLOW-RIGHT-P: another bar follows it
below or to the right, so it leaves that edge to the line the following bar
draws. The turn that stands a vertical bar up makes its picture's left edge the
bottom one on screen, and its bottom edge the right one. MONITOR is as for
CHROME-PARTS."
  (let* ((bar (placed-bar-bar placed))
         (sides (if (eq :vertical (bar-orientation bar))
                    (list :left-p (not follow-bottom-p) :bottom-p (not follow-right-p))
                    (list :bottom-p (not follow-bottom-p) :right-p (not follow-right-p))))
         (border (multiple-value-bind (width height) (lying-size placed)
                   (apply #'border-steps width height
                          (bar-line-width (plan-style plan))
                          (bar-line-colour (plan-style plan)) sides))))
    (destructuring-bind (x y width height) (placed-bar-box placed)
      (make-chrome-item
       :key (bar-item-key bar monitor)
       :origin (list :screen x y)
       :width width :height height
       :orientation (bar-orientation bar)
       :picture (append (bar-personal-steps placed plan label-of
                                            (bar-holds-p bar focused))
                        border)
       :press-regions press-regions))))

;;; The selection outline, the pending split's strip and the drop outlines. One outline is a frame of
;;; strips cut from a tile rect, each strip of the frame's width, so on the rect
;;; inset by the stroke the strips lie inside the tile.

(defparameter *drop-hint-colours*
  '(:beside #x8ec07cff :band #x8ec07cff :join #x8ec07cff
    :swap #x83a598ff
    :float #xd3869bff)
  "The colour of a drop's hint, by the proposal's operation: one for a move
\(:beside, :band, :join), one for :swap, one for a floating destination.")

(defparameter *drop-grabbed-colour* #xfabd2fff
  "The colour of the outline of the item a drag carries.")

(declaim (type (integer 1) *drop-outline-width*))

(defparameter *drop-outline-width* 3
  "The width, in pixels, of the strips of the grabbed outline and the hint: at
least 1, since RECT-OUTLINE fills the rect at width 0.")

(defun affordable-stroke (rect width)
  "The width of a strip inside RECT that wants WIDTH: at most half RECT's lesser side."
  (min width (floor (min (rect-width rect) (rect-height rect)) 2)))

(defun strip-item (key box colour)
  "The chrome item KEY that fills BOX, (x y width height) on the screen, with COLOUR."
  (destructuring-bind (x y width height) box
    (make-chrome-item :key key
                      :origin (list :screen x y)
                      :width width :height height
                      :picture (fill-steps (list 0 0 width height) colour))))

(defun rect-outline (rect width colour key &key hollow-only)
  "Chrome items framing RECT, (x y width height), in COLOUR: four strips, keyed
\(funcall KEY edge) for :top :bottom :left :right, each the stroke RECT can
afford, (min WIDTH (floor (min w h) 2)) wide, cut from RECT inset by the
stroke; a strip with no area is left out. A stroke of 0, from WIDTH 0 or a
tile one pixel across, gives one item filling RECT, keyed (funcall KEY :top).
HOLLOW-ONLY leaves that item out and draws nothing when RECT inset by WIDTH has
no area: the selection's rule, its frame needing room inside it."
  (let ((stroke (affordable-stroke rect width)))
    (flet ((strip (edge box) (strip-item (funcall key edge) box colour)))
      (when (or (not hollow-only)
                (and (plusp width)
                     (has-area-p (inset-rect rect width width width width))))
        (if (plusp stroke)
            (loop for (edge box)
                    in (frame-strips rect (grown-rect rect (- stroke)))
                  collect (strip edge box))
            (list (strip :top (rect-box rect))))))))

(defun visible-container-entry (plan container)
  "CONTAINER's entry in PLAN; nil when it has none or it is hidden."
  (let ((entry (plan-container-entry plan container)))
    (and entry (container-entry-visible-p entry) entry)))

(defun visible-container-rect (plan container)
  "The rect of CONTAINER's VISIBLE-CONTAINER-ENTRY in PLAN, or nil."
  (let ((entry (visible-container-entry plan container)))
    (and entry (container-entry-rect entry))))

(defun rect-short-of (rect bar)
  "RECT stopped at BAR, a rect, on the side where that takes least of it; RECT itself when
the two share no pixel."
  (if (box-overlap (rect-box rect) (rect-box bar))
      (destructuring-bind (top right bottom left) (rect-edges rect)
        (destructuring-bind (bar-top bar-right bar-bottom bar-left) (rect-edges bar)
          (let* ((cuts (list (- bar-bottom top) (- right bar-left)
                             (- bottom bar-top) (- bar-right left)))
                 (side (position (reduce #'min cuts) cuts)))
            (apply #'inset-rect rect (loop for cut in cuts
                                           for index from 0
                                           collect (if (= index side) cut 0))))))
      rect))

(defun outlined-rect (plan bars item)
  "The rect the selection outline of ITEM is drawn inside of: the one ITEM shows as
\(SHOWN-ITEM-RECT), but for an embed that shows its tiles the room round its frame, as far
as PLAN's area goes, so that the outline leaves the frame in view. Where a bar of BARS that
is not of ITEM lies against the frame, the outline covers the frame there, and not the bar
\(RECT-SHORT-OF)."
  (let* ((entry (and (embedded-p item) (visible-container-entry plan item)))
         (frame (and entry (container-entry-outline entry))))
    (if frame
        (reduce #'rect-short-of
                (loop for placed in bars
                      unless (lineage item (bar-subject (placed-bar-bar placed)))
                        collect (box-rect (placed-bar-box placed)))
                :initial-value
                (box-rect (box-overlap (rect-box (grown-rect frame (style-selection-width
                                                                    (plan-style plan))))
                                       (rect-box (plan-area plan)))))
        (shown-item-rect plan bars item))))

(defun selection-outline (plan bars items)
  "The selection outline of ITEMS, windows and containers, in PLAN, whose BARS
are placed: round each, inside its OUTLINED-RECT, four
strips of the style's selection width and colour, keyed (SELECTION-KEY index
edge). A box per item, so a run that does not fill one rectangle claims only the
area it covers. None for an item PLAN does not show or with no room inside the
strips, nor when PLAN has no style or the width is 0."
  (let ((style (plan-style plan)))
    (when style
      (loop for item in items
            for index from 0
            for rect = (outlined-rect plan bars item)
            when rect
              append (rect-outline rect (style-selection-width style)
                                   (style-selection-colour style)
                                   (lambda (edge) (selection-key index edge))
                                   :hollow-only t)))))

(defun split-strip (plan bars hint)
  "The strip that marks HINT, the insertion hint the next new window takes, in PLAN, whose
BARS are placed: a list of one chrome item along the hint's side, the whole length of
it, just inside the rect its target shows as. Its width and colour are the style's. NIL
for no HINT, a target PLAN does not show, no style or a width of 0."
  (let* ((style (plan-style plan))
         (rect (and hint style (shown-item-rect plan bars (hint-target hint)))))
    (when rect
      (let ((stroke (affordable-stroke rect (style-split-width style))))
        (loop for (edge box)
                in (frame-strips rect
                                 (apply #'inset-rect rect
                                        (loop for side in '(:top :right :bottom :left)
                                              collect (if (eq side (hint-side hint))
                                                          stroke
                                                          0))))
              collect (strip-item (split-key edge) box (style-split-colour style)))))))

(defun container-borders (plan focused monitor)
  "The border of each visible nested container of PLAN, as chrome items: inside
the edge of its outline, which the bars on it cover, the ring its style gives it
\(NESTED-LINE). Nested containers that share an edge show their lines side
by side, the outermost first. Those that hold FOCUSED, a window or nil, come last, so
each wins the line it shares with a neighbour. MONITOR is as for CHROME-PARTS."
  (let ((style (plan-style plan)))
    (labels ((border (entry)
               (let* ((outline (container-entry-outline entry))
                      (container (container-entry-container entry))
                      (line (nested-line container style))
                      (id (container-id container)))
                 (when (has-area-p outline)
                   (rect-outline outline
                                 (ring-width line)
                                 (ring-colour line (focused-p entry))
                                 (lambda (edge) (container-border-key id edge monitor))))))
             (focused-p (entry)
               (inside-p focused (container-entry-container entry))))
      (loop with bordered = (remove nil (visible-entries plan)
                                    :key #'container-entry-outline)
            for entry in (append (remove-if #'focused-p bordered)
                                 (remove-if-not #'focused-p bordered))
            append (border entry)))))

(defun drop-outlines (drag plan bars)
  "Chrome items for DRAG, a running drag or NIL, in PLAN, the tier plan that
holds its item, whose BARS are placed: for a :move past its threshold that
places, the outline of its item as PLAN shows it, then, unless the frame refused
a drop, its stored hint in the colour of the stored proposal's operation; nothing
for any other drag or a live box. The item is resolved in PLAN's collections,
since other edits may rebuild a container under its id; one that shows nowhere has
no outline, and the hint still draws. Nothing is hit-tested: the stored proposal
and hint are what the drop will do."
  (let ((proposal (and drag (drag-proposal drag))))
    (when (and drag
               (eq :move (drag-kind drag))
               (drag-past-threshold-p drag)
               (not (and proposal (eq :box (proposal-operation proposal)))))
      (flet ((outline (rect role colour)
               (and rect
                    (rect-outline rect *drop-outline-width* colour
                                  (lambda (edge) (drop-key role edge))))))
        (let ((item (resolved-item (plan-tree plan) (plan-floating plan)
                                   (drag-item drag))))
          (append (outline (and item (shown-item-rect plan bars item))
                           :grabbed *drop-grabbed-colour*)
                  (and proposal
                       (outline (drag-hint drag) :hint
                                (getf *drop-hint-colours*
                                      (proposal-operation proposal))))))))))

;;; Labels

(defun active-window (container plan)
  "The window reached from CONTAINER by following each container's active
child through PLAN's container entries; nil when there is none."
  (let ((child (active-leaf container plan)))
    (when child (child-item child))))

(defun item-label (item plan label-of)
  "The label of ITEM in PLAN's bar: the LABEL-OF of its BAR-CAPTION-WINDOW,
followed by \" +N\" when it holds N other windows, or \"\" when it has none. An
embed's is its own LABEL-OF. A label that is not \"\" follows the title badge of
PLAN's style, if it has one."
  (let* ((embed-p (embedded-p item))
         (labelled (if embed-p item (bar-caption-window item plan)))
         (others (if embed-p 0 (1- (length (item-windows item))))))
    (if labelled
        (format nil "~@[~A~]~A~@[ +~D~]" (style-title-badge (plan-style plan))
                (funcall label-of labelled) (and (plusp others) others))
        "")))

(defun innermost-container (item plan)
  "ITEM, a container, or the container of PLAN that holds ITEM, a window,
directly; nil for a window no container holds."
  (if (container-p item)
      item
      (second (lineage (plan-holding-tree plan item) item))))

(defun bar-icon (item plan)
  "The icon a bar or tab whose subject is ITEM ends in: the :layout-icons
entry of PLAN's style for the rule of its INNERMOST-CONTAINER, or nil
(IMP-217, IMP-218)."
  (let ((icons (style-layout-icons (plan-style plan))))
    (when icons
      (let ((container (innermost-container item plan)))
        (and container (getf icons (container-rule container)))))))

(defun tab-label (child plan label-of)
  "The label of the tab of CHILD, a child of a container of PLAN."
  (item-label (child-item child) plan label-of))

;;; Desired chrome

(defun bar-press-spans (bar width)
  "What of BAR, WIDTH wide, takes a press: (item start . end) per item, the
columns it holds. A title or folded strip is its subject's whole, and a shared
tab bar is each child's tab."
  (let ((subject (bar-subject bar)))
    (ecase (bar-kind bar)
      ((:title :strip) (list (list* subject 0 width)))
      (:tab (let ((children (container-children subject)))
              (mapcar (lambda (child span) (cons (child-item child) span))
                      children (tab-spans width (length children))))))))

(defun bar-item-rects (placed)
  "(item . rect) for each item of PLACED, a placed bar, that holds a column: a
title or strip's subject over the whole bar, a tab bar's children over their
tabs (TAB-SPANS). Screen coordinates."
  (destructuring-bind (x y width height) (placed-bar-box placed)
    (loop for (item start . end) in (bar-press-spans (placed-bar-bar placed) width)
          when (< start end)
            collect (cons item (rect (+ x start) y (- end start) height)))))

(defun bar-press-regions (placed plan cell)
  "The press regions of PLACED, a bar of PLAN drawn from CELL: one for each of its
BAR-ITEM-RECTS whose item's caption names a window (BAR-CAPTION-WINDOW), in the
bar's coordinates. None without a CELL."
  (when cell
    (destructuring-bind (x y width height) (placed-bar-box placed)
      (declare (ignore width height))
      (loop with bar = (placed-bar-bar placed)
            for (item . rect) in (bar-item-rects placed)
            for window = (bar-caption-window item plan)
            when window
              collect (make-press-region :box (local-box (rect-box rect) x y)
                                         :window window :subject item :cell cell
                                         :title-p (not (eq :strip (bar-kind bar))))))))

(defun bar-items (plan label-of focused bars cell monitor)
  "The bars of PLAN as chrome items, in bar-list order: one per placed bar in
BARS, those whose reserve has area. LABEL-OF maps a window to its label; FOCUSED
is the focused window or nil. The style is the plan's, CELL is the cell the plan
is of, which a press region carries, and MONITOR is as for CHROME-PARTS."
  ;; only tiles share a seam: a float does not, however its bar happens to line up
  (let ((tiled (remove :floating bars
                       :key (lambda (placed)
                              (plan-layer plan (bar-subject (placed-bar-bar placed)))))))
    (flet ((followed-p (placed edge)
             (and (member placed tiled) (following-bar-p placed tiled edge))))
      (loop for placed in bars
            collect (bar-item placed plan label-of focused
                              (bar-press-regions placed plan cell)
                              :follow-bottom-p (followed-p placed :below)
                              :follow-right-p (followed-p placed :right)
                              :monitor monitor)))))

(defun picture-chrome (picture float size-of label-of focused cell monitor zooms)
  "The chrome of PICTURE, one of PLAN-PICTURES, of the float FLOAT or NIL: its container
borders and frames, its ring strips, its shadow strips, then its bars. ZOOMS are the
tier's zooms, which decide whether any shadow is cast. The other arguments are as for
CHROME-PARTS."
  (let ((bars (placed-bars picture)))
    (append (container-borders picture focused monitor)
            (container-frames picture focused bars monitor)
            (ring-strips picture focused bars)
            (if (container-p float)
                (container-shadow-strips picture float size-of zooms)
                (shadow-strips picture size-of bars zooms))
            (bar-items picture label-of focused bars cell monitor))))

(defun chrome-parts (plan size-of label-of focused outlined
                     &key split drag cell monitor)
  "The chrome PLAN asks for, parted bottom to top: one list per picture of
PLAN-PICTURES in its order (PICTURE-CHROME), then one last list holding the
interaction outlines: the selection outline of OUTLINED, items of PLAN's tree or
of one float, then the strip of SPLIT, the insertion hint to mark or nil
\(SPLIT-STRIP), then the drop outlines in PLAN of DRAG, a running carry or nil.
SIZE-OF maps a window to the (values width height) its client reports, LABEL-OF
to its label; FOCUSED is the focused window or nil. CELL, the cell PLAN is of,
opaque here, lets its bars take a press; without it none does. MONITOR, the id of
the monitor that draws PLAN, opaque here too, names it in the keys of a container's
chrome. The tiles picture casts shadows by its own zooms, a float's by PLAN's."
  (let ((zooms (plan-zooms plan)))
    (append (loop for (float . picture) in (plan-pictures plan)
                  collect (picture-chrome picture float size-of label-of focused
                                         cell monitor
                                         (if float zooms (plan-zooms picture))))
            (list (append
                   (and outlined (selection-outline plan (placed-bars plan) outlined))
                   (split-strip plan (placed-bars plan) split)
                   (drop-outlines drag plan (placed-bars plan)))))))

(defun joined-chrome (parts)
  "The chrome items of PARTS, parted as CHROME-PARTS parts them, joined in order."
  (apply #'append parts))

;;; The message: orrery's own line of text, shown when nothing else can say it
;;; (DEC-514). It is no tier's chrome.

(defun message-style (style)
  "STYLE as the message is drawn in: its :bar-focused pair where the fill is opaque
and the text shows, else light text on plain dark; its font, else a plain one."
  (destructuring-bind (&optional (fill 0) (text 0)) (style-bar-focused style)
    (style-with style
                :bar-focused (if (and (= #xff (ldb (byte 8 0) fill)) (opaque-p text))
                                 (list fill text)
                                 (list #x202020ff #xf0f0f0ff))
                :font-family (or (style-font-family style) "sans-serif")
                :font-size (if (plusp (style-font-size style))
                               (style-font-size style)
                               14))))

(defun message-item (text end now area style measure)
  "The chrome item of the message TEXT at NOW, or NIL from END on, both internal
real times, or without room in AREA, a rect or NIL. It lies centred a font size
below the top of AREA, as wide as TEXT and an inset each side but a font size clear
of AREA's sides, a longer TEXT clipped. STYLE gives MESSAGE-STYLE's colours and
font and a bar's border; MEASURE, a function of text, family and size, gives the
width of TEXT in pixels. It takes no press."
  (when (and area (< now end))
    (let* ((style (message-style style))
           (size (style-font-size style))
           (width (min (+ (funcall measure text (style-font-family style) size)
                          (* 2 (floor size 2)))
                       (- (rect-width area) (* 2 size))))
           (height (* 2 size)))
      (when (plusp width)
        (make-chrome-item
         :key (message-key)
         :origin (list :screen
                       (+ (rect-x area) (floor (- (rect-width area) width) 2))
                       (+ (rect-y area) size))
         :width width :height height
         :picture (append (tab-face-steps text (list 0 0 width height)
                                          (style-bar-focused style) style)
                          (border-steps width height (bar-line-width style)
                                        (bar-line-colour style))))))))

;;; The stack

(defun floating-chrome-p (plan key)
  "Whether KEY is the key of a ring strip or the title of one of PLAN's floating
windows."
  (and (member (chrome-key-kind key) '(:ring :bar))
       (eq :floating (plan-layer plan (chrome-key-window key)))))

(defun floating-raise-operations (plan desired)
  "Raise each visible float in plan order, with its ring strips and title just
below it. A shaded float has its bar and rings raised in its place, and no
window."
  (when (plan-floating plan)
    (let ((chrome (make-hash-table :test #'eq)))
      (dolist (item desired)
        (let ((key (chrome-item-key item)))
          (when (floating-chrome-p plan key)
            (push (list :raise-chrome key) (gethash (chrome-key-window key) chrome)))))
      (loop for (window . placement) in (plan-windows plan)
            for visible-p = (placement-visible-p placement)
            when (and (or visible-p (placement-suppressed-p placement))
                      (eq :floating (plan-layer plan window)))
              nconc (nreconc (gethash window chrome)
                             (and visible-p (list (list :top window))))))))

(defun raises-of-kinds (desired kinds &optional (keep #'identity))
  "The raise of each item of DESIRED whose key is of KINDS and that KEEP
accepts, in desired order."
  (loop for item in desired
        for key = (chrome-item-key item)
        when (and (member (chrome-key-kind key) kinds) (funcall keep key))
          collect (list :raise-chrome key)))

(defun stack-operations (plan parts focused)
  "Raise one tier's windows and chrome, picture by picture, bottom to top
\(PLAN-PICTURES, PICTURE-STACK-OPERATIONS). PARTS is the tier's chrome parted as
CHROME-PARTS: one list per picture, then the outlines, which are raised once by
OUTLINE-OPERATIONS and not here; NIL for a tier that asks for none, whose windows
are raised all the same. Nothing raises the tiles, which lie at the bottom, but a
floating container has all its visible windows raised, so that it lies whole above
what is under it."
  (loop for (float . picture) in (plan-pictures plan)
        for tail = parts then (rest tail)
        for items = (first tail)
        append (append (when (container-p float)
                         (loop for (window . placed) in (plan-windows picture)
                               when (and (placement-visible-p placed)
                                         (not (eq window focused)))
                                 collect (list :top window)))
                       (picture-stack-operations picture items focused))))

(defun picture-stack-operations (plan desired focused)
  "Raise the windows and chrome of PLAN, a picture, by layer, bottom to top: first the dim,
when the tier asks for one, then FOCUSED's tile when PLAN places it visible and
tiled, then the frames, the unfocused tiled rings, the container borders, the
tiles' bars and the focused tiled ring, then each visible float of PLAN bottom to
top, its own ring strips and title in desired order and then the float itself, so
a rear float's ring and title stay below a front float's client. DESIRED is the
picture's own chrome. This lets the bars own their seams
under unfocused rings while the focus ring can overlay neighbouring bars."
  (let ((placed (and focused (plan-placement plan focused))))
    (append (raises-of-kinds desired '(:pad-dim))
            (when (and placed
                       (placement-visible-p placed)
                       (eq :tiled (plan-layer plan focused)))
              (list (list :top focused)))
            (raises-of-kinds desired '(:frame))
            (raises-of-kinds desired '(:ring)
                             (lambda (key)
                               (and (not (eq focused (chrome-key-window key)))
                                    (not (floating-chrome-p plan key)))))
            (raises-of-kinds desired '(:container))
            (raises-of-kinds desired '(:bar)
                             (lambda (key) (not (floating-chrome-p plan key))))
            (raises-of-kinds desired '(:ring)
                             (lambda (key)
                               (and (eq focused (chrome-key-window key))
                                    (not (floating-chrome-p plan key)))))
            (floating-raise-operations plan desired))))

(defun outline-operations (desired)
  "The raises of the interaction outlines of DESIRED, in desired order: the
selection outline's strips, a pending split's and the drop outlines. They are raised once for the
whole display, above every tier, so no tier's bar, ring or container line cuts
them."
  (raises-of-kinds desired '(:selection :split :drop)))

(defun raise-operations (tiers parts focused-window focused-cell &optional over)
  "Raise a display: the stack of each of TIERS, bottom to top, then the
interaction outlines once, above them all, and last of all OVER, the chrome that
is no tier's. PARTS is each tier's desired chrome
parted as CHROME-PARTS, a list parallel to TIERS, NIL for a tier that asks for
none, and FOCUSED-WINDOW and
FOCUSED-CELL are the pair SHOWN-FOCUS answers; only the tier TIER-FOCUS names
raises its focused tile and ring as focused, since only it draws them in the
focus colour. A display of one cell raises what one plan raised."
  (append (loop for tier in tiers
                for its-parts in parts
                append (stack-operations (tier-plan tier) its-parts
                                         (tier-focus tier focused-window
                                                     focused-cell)))
          (outline-operations
           (loop for its-parts in parts append (joined-chrome its-parts)))
          (loop for item in over
                collect (list :raise-chrome (chrome-item-key item)))))

;;; Reconcile

(defun chrome-item-in (key items)
  "The item of ITEMS keyed KEY, or nil."
  (find key items :key #'chrome-item-key :test #'equal))

(defun same-chrome-content-p (a b)
  "Whether chrome items A and B show the same picture at the same size and turned
the same way, cut the same, and what a press on each would do. The input region follows the
press regions, so a press that changes without the picture changing is a change of
content: the surface must commit to carry the new region."
  (and (equal (chrome-item-width a) (chrome-item-width b))
       (equal (chrome-item-height a) (chrome-item-height b))
       (eq (chrome-item-orientation a) (chrome-item-orientation b))
       (equal (chrome-item-shown a) (chrome-item-shown b))
       (equal (chrome-item-picture a) (chrome-item-picture b))
       (let ((regions (chrome-item-press-regions a))
             (others (chrome-item-press-regions b)))
         (and (= (length regions) (length others))
              (every #'same-press-region-p regions others)))))

(defun chrome-operations (live desired)
  "Operations that turn the LIVE chrome items into the DESIRED ones, matched by
key: (:destroy key) for each live key not desired, in LIVE's order; then
(:create item) for each desired key not live; then (:move item) for each item
whose origin alone differs; then (:draw item) for each whose content differs
\(SAME-CHROME-CONTENT-P), a draw carrying the origin too. The last three are in
DESIRED's order, ITEM being the desired item. An item that matches needs no
operation."
  (let ((moves '()) (draws '()) (creates '()))
    (dolist (item desired)
      (let ((old (chrome-item-in (chrome-item-key item) live)))
        (cond ((null old) (push (list :create item) creates))
              ((not (same-chrome-content-p old item))
               (push (list :draw item) draws))
              ((not (equal (chrome-item-origin old) (chrome-item-origin item)))
               (push (list :move item) moves)))))
    (append (loop for old in live
                  unless (chrome-item-in (chrome-item-key old) desired)
                    collect (list :destroy (chrome-item-key old)))
            (nreverse creates) (nreverse moves) (nreverse draws))))
