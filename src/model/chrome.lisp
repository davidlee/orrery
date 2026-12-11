;;;; Desired chrome: chrome items, ring and shadow strips and tab bars, decided
;;;; from a plan. See design § Desired chrome.

(in-package #:orrery.model)

;;; Items

(defstruct (chrome-item (:copier nil))
  "One piece of chrome as a plain value. KEY identifies it across plans, built
by RING-KEY, SHADOW-KEY, BAR-KEY (a shared tab bar, from the id of its
container), CHILD-BAR-KEY (a title or folded strip, from its subject) or
SELECTION-KEY. ORIGIN is where it sits: (:window window dx dy), or
\(:window-below window dx dy) for a shadow strip, relative to its window's
client, the client being the window as sized by the client itself, or
\(:screen x y). WIDTH and HEIGHT are its planned size. PICTURE is the list of
its drawing steps in item coordinates, painted in order: (:fill x y width
height colour), and (:text string x y width height colour family size),
STRING on one line from the left of its rect, centred vertically and clipped
to it. Colours are integers #xRRGGBBAA. ACTIVATION is what a press on it does,
a STRIP-ACTIVATION, or nil for chrome that takes no press."
  (key nil :read-only t)
  (origin nil :read-only t)
  (width 0 :read-only t)
  (height 0 :read-only t)
  (picture '() :read-only t)
  (activation nil :read-only t))

(defstruct (strip-activation (:copier nil))
  "What a press on a folded strip does. WINDOW: the representative window its
caption names, the one the press focuses. SUBJECT: the window or container
WINDOW must still belong to, what the WM checks. CELL: the cell the plan it was
derived from is of, opaque here, so a press is acted on only while that cell is
the current one."
  (window nil :read-only t)
  (subject nil :read-only t)
  (cell nil :read-only t))

(defun same-strip-activation-p (a b)
  "Whether strip activations A and B name the same window, subject and cell: the
same press, so a surface that carries one needs no new one."
  (or (eq a b)
      (and a b
           (eq (strip-activation-window a) (strip-activation-window b))
           (eq (strip-activation-subject a) (strip-activation-subject b))
           (eq (strip-activation-cell a) (strip-activation-cell b)))))

;;; Keys. A key stays a list; read it only through the readers.

(defun ring-key (window edge)
  "The key of WINDOW's ring strip on EDGE, one of :top :bottom :left :right."
  (list :ring window edge))

(defun shadow-key (window layer edge)
  "The key of LAYER of WINDOW's shadow on EDGE, one of :right :bottom. LAYER
counts from 0 in the order of the style's shadow offsets."
  (list :shadow window layer edge))

(defun bar-key (id)
  "The chrome key of the shared tab bar of the container with ID. An error for
nil: a bar belongs to a container of a stamped tree."
  (check-type id (not null))
  (list :bar id))

(defun child-bar-key (item)
  "The chrome key of the title or folded strip of ITEM, a window or a container:
its live identity for a window, its stamped ID for a container. The same key
whichever of the two the bar is, and never BAR-KEY's shared tab key, so a
parent title and a nested tab bar live and die apart (DEC-232)."
  (list :bar :child (if (container-p item) (container-id item) item)))

(defun selection-key (edge)
  "The key of the selection outline's strip on EDGE, one of :top :bottom :left
:right."
  (list :selection edge))

(defun container-border-key (id edge)
  "The key of the strip at EDGE of the border of the container with ID."
  (list :container id edge))

(defun frame-key (framed edge)
  "The key of the strip at EDGE of the frame of what FRAMED names."
  (list :frame framed edge))

(defun swap-key (role edge)
  "The key of a swap outline's strip on EDGE, one of :top :bottom :left
:right; ROLE is :grabbed or :target."
  (list :swap role edge))

(defun chrome-key-kind (key)
  "KEY's kind: :ring, :shadow, :bar, :selection or :swap."
  (first key))

(defun chrome-key-window (key)
  "The window of the ring or shadow key KEY."
  (second key))

;;; Boxes: integer (x y width height) lists, in screen or item coordinates.

(defun rect-box (rect)
  "The box (x y width height) of RECT."
  (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect)))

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

(defun clip-fills (fills bounds)
  "FILLS, :fill steps, each cut to the box BOUNDS; those left without area are
dropped."
  (loop for (nil x y width height colour) in fills
        append (fill-steps (list x y width height) colour bounds)))

(defun cut-fills (fills cut)
  "FILLS, :fill steps, less the box CUT, in the fills' coordinates; each part
left is a step. CUT nil leaves FILLS."
  (if (null cut)
      fills
      (loop for (nil x y width height colour) in fills
            append (loop for (cx cy cw ch)
                           in (box-minus (list x y width height) cut)
                         collect (list :fill cx cy cw ch colour)))))

(defun local-box (box x y)
  "BOX moved to the coordinates of a strip at screen X Y."
  (destructuring-bind (bx by width height) box
    (list (- bx x) (- by y) width height)))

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

(defun inside-p (item container)
  "True when ITEM, a window or a container, lies inside CONTAINER at any
depth. CONTAINER is not inside itself."
  (rest (lineage container item)))

(defun bar-lower-edge (placed)
  "The row just below the last row PLACED, a placed bar, paints."
  (destructuring-bind (x y width height) (placed-bar-box placed)
    (declare (ignore x width))
    (+ y height)))

(defun bar-holds-p (bar item)
  "Whether BAR's subject is ITEM or holds it at any depth: the one relation a
bar gives way to, in rings and in bars alike (DEC-233)."
  (let ((subject (bar-subject bar)))
    (or (eq subject item) (inside-p item subject))))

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
        (find subject (plan-containers plan)
              :key #'container-entry-container)
        (dolist (entry (plan-containers plan) deepest)
          (when (inside-p subject (container-entry-container entry))
            (setf deepest entry))))))

(defun bar-shown-p (plan bar)
  "Whether PLAN draws BAR: the entry BAR-ENTRY finds is visible, or there is
none. A zoom hides every container entry, and so every bar but the title it
publishes for the zoomed window."
  (let ((entry (bar-entry plan bar)))
    (or (null entry)
        (container-entry-visible-p entry)
        (eq (bar-subject bar) (car (plan-zoom plan))))))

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
          (let* ((drop (bar-drop bar bars (seam-overlap style)))
                 (box (bar-box bar drop)))
            (when box
              (push (make-placed-bar :bar bar :box box :drop drop) bars))))))
    (nreverse bars)))

;;; Ring strips. Rings lie innermost first around the window rect; T is their
;;; total width. The top and bottom strips are T tall and span the window
;;; plus T either side (they own the corners); the left and right strips are T
;;; wide and as tall as the window.

(defun ring-band-fills (edge total size band)
  "The :fill steps of the BAND (distance width colour) in the strip at EDGE, in
strip coordinates. TOTAL is the width of all rings, SIZE a (width height) list
of the window rect. The top and bottom strips take the band's run and, when it
lies off the window's flank, a leg down each side."
  (destructuring-bind (width height) size
    (destructuring-bind (d w colour) band
      (let ((outer (- total d w))
            (span (+ width (* 2 d) (* 2 w))))
        (flet ((fills (run-y leg-y)
                 (cons (list :fill outer run-y span w colour)
                       (when (plusp d)
                         (list (list :fill outer leg-y w d colour)
                               (list :fill (+ total width d) leg-y w d
                                     colour))))))
          (ecase edge
            (:top (fills outer (- total d)))
            (:bottom (fills d 0))
            (:left (list (list :fill outer 0 w height colour)))
            (:right (list (list :fill d 0 w height colour)))))))))

(defun strip-rect (edge rect total)
  "The planned (x y width height) of the ring strip at EDGE of RECT, TOTAL the
width of all rings."
  (destructuring-bind (x y width height) (rect-box rect)
    (let ((flank (- x total)) (across (+ width (* 2 total))))
      (ecase edge
        (:top (list flank (- y total) across total))
        (:bottom (list flank (+ y height) across total))
        (:left (list flank y total height))
        (:right (list (+ x width) y total height))))))

(defun strip-fills (edge total size bands giving-way-box cuts)
  "The fills of BANDS for EDGE, clipped below GIVING-WAY-BOX on the top strip
when supplied, less the boxes CUTS. All boxes use strip coordinates."
  (loop for band in bands
        for fills = (ring-band-fills edge total size band)
        for kept = (if (and giving-way-box (eq edge :top))
                       (clip-fills fills giving-way-box)
                       fills)
        append (reduce #'cut-fills cuts :initial-value kept)))

(defun window-ring-strips (window item style focused-p bar-edge &key
                                                       protect-box
                                                       inner-cuts outer-cuts
                                                       (key #'ring-key))
  "The screen strips framing WINDOW's shown ITEM, its box: the inner border
inside it, the rings outside it. When BAR-EDGE is set the top strip gives way
to a containing bar. PROTECT-BOX, the focused item's, takes no paint.
INNER-CUTS, boxes, are cut from the inner border: the bars, which lie over it.
OUTER-CUTS are cut from an unreserved outer border: the other items. Each
strip is keyed (funcall KEY WINDOW edge).

The inner border is the first band of a frame inset by its width, so the rings
lie that much further out from the frame."
  (let* ((inner (style-inner-border style))
         (inset (inner-border-width style))
         (outer-p (and (style-outer-border style)
                       (not (ring-reserved-p (style-outer-border style)))))
         (frame (grown-rect item (- inset)))
         (total (+ (rings-width style) inset))
         (border-bands (when inner
                         (let ((colour (ring-colour inner focused-p)))
                           (when (and (plusp inset) (opaque-p colour))
                             (list (list 0 inset colour))))))
         (bands (loop for (distance width colour) in (ring-bands style focused-p)
                      collect (list (+ distance inset) width colour))))
    (when (and (plusp total) (has-area-p item))
      (let ((size (list (rect-width frame) (rect-height frame))))
        (loop for edge in '(:top :bottom :left :right)
              for (x y width height) = (strip-rect edge frame total)
              when (and (plusp width) (plusp height))
                collect
                (flet ((fills (bands cuts)
                         (strip-fills edge total size bands
                                      (when bar-edge
                                        (let ((row (- bar-edge y)))
                                          (list 0 row width (- height row))))
                                      (loop for cut in (if protect-box
                                                           (cons protect-box cuts)
                                                           cuts)
                                            collect (local-box cut x y))))
                       (outer-band-p (band) (= inset (first band))))
                  (make-chrome-item
                   :key (funcall key window edge)
                   :origin (list :screen x y)
                   :width width :height height
                   :picture (append
                             (fills border-bands inner-cuts)
                             (fills (when outer-p (remove-if-not #'outer-band-p bands))
                                    outer-cuts)
                             (fills (if outer-p (remove-if #'outer-band-p bands) bands)
                                    '())))))))))

(defun window-bar (window bars)
  "The placed bar of BARS whose subject is WINDOW, else nil: the title or folded
strip the window publishes for itself."
  (find-if (lambda (placed) (eq window (bar-subject (placed-bar-bar placed))))
           bars))

(defun client-box (rect style)
  "The box around the client's RECT under STYLE: RECT and the inner border."
  (grown-rect rect (if style (inner-border-width style) 0)))

(defun window-item-rect (window rect bars style)
  "The item of WINDOW placed at RECT: its own bar's published tile bounds when
BARS has one for it, else the box around RECT, the placement. The bar and the client
are one item, so this is the rect the style's rings frame from outside."
  (let ((own (window-bar window bars)))
    (if own
        (bar-bounds (placed-bar-bar own))
        (client-box rect style))))

(defun plan-item-rects (plan bars)
  "PLAN's displayed items as (window . rect) in plan order: the frames
PLAN-ITEM-FRAMES gives — what the picture shows. A window whose own bar BARS has
is visible through that bar — a folded strip shows while its client does not —
and its item is its frame, the bar's bounds; a shared tab pane is the whole tab
frame. Else it shows only when its placement does."
  (loop for (window rect) in (plan-item-frames plan bars)
        collect (cons window rect)))

(defun shared-title-bar (plan window rect bars)
  "The shown shared tab bar that directly titles WINDOW's full pane RECT: WINDOW
is the bar entry's active child, directly under the bar, and RECT is the pane
inset on its right, bottom and left but not its top."
  (let ((style (plan-style plan)))
    (find-if (lambda (placed)
               (let ((bar (placed-bar-bar placed)))
                 (when (eq :tab (bar-kind bar))
                   (let* ((entry (bar-entry plan bar))
                          (active (and entry (container-entry-active entry)))
                          (content (and entry (container-entry-content entry)))
                          (reserve (bar-reserve bar)))
                     (and active (eq window (child-item active))
                          content
                          (rect-below-reserve-p content reserve)
                          (equalp rect (client-in-tile (round-rect content)
                                                       style :top nil))
                          (equal (placed-bar-box placed) (rect-box reserve)))))))
             bars)))

(defun frame-bar (plan window rect bars)
  "WINDOW's own title or folded strip, or the shared tab bar of its full pane."
  (or (window-bar window bars)
      (when (eq :tiled (plan-layer plan window))
        (shared-title-bar plan window rect bars))))

(defun plan-item-frames (plan bars)
  "PLAN's displayed items as (window rect bar client-visible-p) in plan order:
what the picture frames. RECT is BAR's bounds when a bar frames the item, else
the box around the placement; BAR is FRAME-BAR of the item, a directly owned title or folded
strip, or the shared tab bar of its full pane. A window shows through its own
bar even when its client is hidden, as a folded strip does; a window with a
hidden client and no bar of its own shows nothing, so a hidden tab or the
target of a folded container is never an item. CLIENT-VISIBLE-P is the
placement's and determines whether the frame is a swap-drag target."
  (loop for (window . placement) in (plan-windows plan)
        for rect = (placement-rect placement)
        for visible-p = (placement-visible-p placement)
        for bar = (if visible-p
                      (frame-bar plan window rect bars)
                      (window-bar window bars))
        when (or visible-p bar)
          collect (list window
                        (if bar
                            (bar-bounds (placed-bar-bar bar))
                            (client-box rect (plan-style plan)))
                        bar
                        visible-p)))

(defun window-tile-rect (plan window rect style bars)
  "The tile of WINDOW placed at RECT: the room the shadow can fill. A title or
shared tab bar bounds the bar and client together, so grow that inset box back
through the leaf step; a folded strip is already its whole tile. Otherwise grow
the client rect back the same way."
  (let ((bar (frame-bar plan window rect bars)))
    (cond ((null bar) (leaf-outset rect style))
          ((eq :strip (bar-kind (placed-bar-bar bar)))
           (bar-bounds (placed-bar-bar bar)))
          (t (box-outset (bar-bounds (placed-bar-bar bar)) style)))))

(defun ring-strips (plan focused bars)
  "Frame each shown item of PLAN, including folded strips and shared tab panes.
An unfocused tiled frame leaves the focused item clear. Upper bars can cut the
rings that give way, and the focused tiled rings paint over those bars; every
bar lies over a tile's inner border."
  (let* ((style (plan-style plan))
         (items (and style (plan-item-frames plan bars)))
         (focus-rect (second (assoc focused items :test #'eq)))
         (focus-box (and focus-rect
                         (rect-box (grown-rect focus-rect
                                               (reserved-width style)))))
         (bar-boxes (mapcar #'placed-bar-box bars))
         (covers (and style (seam-covers plan items bars))))
    (flet ((tiled-p (window) (eq :tiled (plan-layer plan window))))
      (loop for (window rect bar) in items
            for focused-p = (eq window focused)
            for tiled-p = (tiled-p window)
            unless (eq :fullscreen (plan-zoom-of plan window))
              append (window-ring-strips
                      window rect style focused-p
                      (unless (and focused-p tiled-p)
                        (giving-way-edge window (rect-y rect)
                                         (remove bar bars :test #'eq)
                                         (seam-overlap style)))
                      :protect-box (and tiled-p (not focused-p) focus-box)
                      :inner-cuts (cond (tiled-p bar-boxes)
                                        (bar (list (placed-bar-box bar))))
                      :outer-cuts (when tiled-p covers))))))

(defun seam-covers (plan items bars)
  "The boxes of PLAN an unreserved outer border is hidden under: its tiled
ITEMS, its BARS and, where boxes share seams, its bordered containers."
  (append (mapcar #'placed-bar-box bars)
          (loop for (window rect) in items
                when (eq :tiled (plan-layer plan window))
                  collect (rect-box rect))
          (when (plusp (seam-overlap (plan-style plan)))
            (mapcar (lambda (bordered) (rect-box (second bordered)))
                    (container-border-boxes plan)))))

(defun container-frames (plan focused bars)
  "The outer border around each box of PLAN that is no window's own: that of a
bar of BARS that titles a container, and, where boxes share seams, a container's
border. The rings and inner border are left to the windows inside."
  (let* ((style (plan-style plan))
         (items (and style (plan-item-frames plan bars)))
         (bare (and style (style-with style :rings '() :inner-border nil)))
         (covers (and style (seam-covers plan items bars))))
    (flet ((frame (key subject box focused-p bars)
             (window-ring-strips key box bare focused-p
                                 (giving-way-edge subject (rect-y box) bars
                                                  (seam-overlap style))
                                 :outer-cuts covers :key #'frame-key)))
      (when (and style (style-outer-border style))
        (append
         (loop for placed in (set-difference bars (mapcar #'third items))
               for bar = (placed-bar-bar placed)
               append (frame (bar-item-key bar) (bar-subject bar)
                             (bar-bounds bar) (bar-holds-p bar focused)
                             (remove placed bars)))
         (when (plusp (seam-overlap style))
           (loop for (container rect) in (container-border-boxes plan)
                 append (frame (list :container (container-id container))
                               container rect (inside-p focused container)
                               ;; its own tab bar lies inside its border
                               (remove container bars
                                       :key (lambda (placed)
                                              (bar-subject (placed-bar-bar placed)))
                                       :test #'eq)))))))))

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

(defun window-shadow-strips (window rect style size-of &key bounds cuts)
  "The shadow strips of WINDOW placed at RECT under STYLE, as chrome items: per
layer of the style's float shadow, in order, its right then its bottom strip.
The shadow goes round RECT, the placement render clips the window to, and the
origins follow the size the client reports through SIZE-OF. BOUNDS, a box,
keeps only the part of each strip inside it; CUTS, boxes, take their parts out
of what is left. Each item keeps its strip's rect and its picture holds the
fills of the shadow's colour that remain."
  (destructuring-bind (offsets colour) (style-float-shadow style)
    (multiple-value-bind (ax ay) (client-origin window rect size-of)
      (loop with box = (border-box rect style)
            for d in offsets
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

(defun shadow-strips (plan size-of &optional (bars (placed-bars plan)))
  "The shadow strips of PLAN's floats and visible tiles, in plan order, as chrome
items: per window, per layer, the strips of its border box. A tile's strips are
cut to its own tile, the room its gap share gives, and by the tab bars BARS, so
that no shadow reaches a neighbour or paints over a bar; a float's are whole.
SIZE-OF maps a window to the (values width height) its client reports. None
when PLAN has no style, its style has no float shadow, or PLAN shows a zoom:
under any zoom every other entry is hidden, so no window casts one."
  (let ((style (plan-style plan)))
    (when (and style (style-float-shadow style) (null (plan-zoom plan)))
      (let ((bar-boxes (mapcar #'placed-bar-box bars)))
        (loop for (window . placed) in (plan-windows plan)
              for rect = (placement-rect placed)
              for floating-p = (eq :floating (plan-layer plan window))
              when (and (placement-visible-p placed) (has-area-p rect))
                append (window-shadow-strips
                        window rect style size-of
                        :bounds (unless floating-p
                                  (rect-box (window-tile-rect plan window rect style
                                                              bars)))
                        :cuts (unless floating-p bar-boxes)))))))

;;; Tab bar pictures, in bar coordinates. A bar is its band, so its tabs share
;;; the whole of its width; its edge is a border drawn after them.

(defun border-steps (width height line colour &key (bottom-p t) (right-p t))
  "A border LINE wide inside a bar WIDTH by HEIGHT, cut short where the bar has
no room for it. A bar that follows below or to the right supplies the shared
line. The side columns still reach the last row when the bottom line belongs to
the bar below."
  (let* ((top (min line height))
         (bottom (if bottom-p (min line (- height top)) 0))
         (left (min line width))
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

(defun text-steps (label box colour style)
  "A list of the :text step of LABEL in BOX in COLOUR and STYLE's font; empty
when BOX has no area, COLOUR is transparent or the font has no family or no
size."
  (let ((family (style-font-family style))
        (size (style-font-size style)))
    (when (and (plusp (third box)) (plusp (fourth box)) (opaque-p colour)
               family (plusp size))
      (list (append (list :text label) box (list colour family size))))))

(defun tab-face-steps (label box colours style)
  "The :fill of BOX and the :text of LABEL in it, in COLOURS, a (fill text)
pair, or nothing when COLOURS is nil. The text is inset by half the font
size on the left and right."
  (when colours
    (destructuring-bind (fill text) colours
      (destructuring-bind (x y width height) box
        (let ((inset (floor (style-font-size style) 2)))
          (append (fill-steps box fill)
                  (text-steps label
                              (list (+ x inset) y (- width (* 2 inset)) height)
                              text style)))))))

(defun tab-colours (child active style focused-p)
  "The (fill text) colours of the tab of CHILD in a shared tab bar, ACTIVE being
its container's active child, or nil: STYLE's focused colours for the active
child when the container holds the focus (FOCUSED-P), its active colours
otherwise, its inactive colours for every other child."
  (cond ((not (eq child active))
         (style-tab-inactive style))
        (focused-p (style-tab-focused style))
        (t (style-tab-active style))))

(defun bar-tab-steps (placed plan label-of focused-p)
  "The tab steps of PLACED, a shared tab bar of PLAN: per child of its subject,
in order, a separator in the style's bar border colour for each tab but the
first, then the tab's fill and text. The separator is as wide as that
border, and there is none, nor any column reserved for one, when the colour is
not opaque; it is no wider than its tab. The steps cover the whole bar, which is its band; the border is
drawn over them."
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
                      (tab-face-steps (tab-label child plan label-of)
                                      (list (+ start gap) 0
                                            (- end start gap) height)
                                      (tab-colours child active style focused-p)
                                      style)))))))

(defun child-bar-state (bar focused-p active-p)
  "The state BAR's face takes: :inactive for a folded strip, else :focused when
its subject is or holds the focused window (FOCUSED-P), :active when its
subject is its parent layout's active child (ACTIVE-P), and :inactive
otherwise."
  (cond ((eq :strip (bar-kind bar)) :inactive)
        (focused-p :focused)
        (active-p :active)
        (t :inactive)))

(defun bar-subject-active-p (plan bar)
  "Whether BAR's subject is the active child of its parent layout in PLAN: its
own flag, or the window a maximised plan draws, which is the layout the zoom
flattened, so its title stays active while the seat's focus is elsewhere."
  (or (bar-active-p bar)
      (and (eq :title (bar-kind bar))
           (eq (bar-subject bar) (car (plan-zoom plan))))))

(defun state-colours (state style)
  "STYLE's (fill text) bar pair for STATE: :focused, :active or :inactive. The
bar pairs, not the tab's: a title or folded strip is a bar of its own, and its
palette answers to its subject's state."
  (ecase state
    (:focused (style-bar-focused style))
    (:active (style-bar-active style))
    (:inactive (style-bar-inactive style))))

(defun child-bar-steps (placed plan label-of state)
  "The face steps of PLACED, a title or folded strip of PLAN: its subject's label,
inset as a tab's is, in STATE's pair."
  (let ((style (plan-style plan)))
    (destructuring-bind (x y width height) (placed-bar-box placed)
      (declare (ignore x y))
      (tab-face-steps (item-label (bar-subject (placed-bar-bar placed))
                                  plan label-of)
                      (list 0 0 width height)
                      (state-colours state style)
                      style))))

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

(defun bar-item-key (bar)
  "The chrome key of BAR: BAR-KEY of its subject's id for a shared tab bar,
CHILD-BAR-KEY of its subject for a title or folded strip."
  (if (eq :tab (bar-kind bar))
      (bar-key (container-id (bar-subject bar)))
      (child-bar-key (bar-subject bar))))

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

(defun bar-item (placed plan label-of focused activation &key follow-bottom-p
                 follow-right-p)
  "The chrome item of PLACED, a bar of PLAN: keyed by what it is a bar of,
focused where its subject is or holds the focused window, and taking the press
ACTIVATION names. FOLLOW-BOTTOM-P and FOLLOW-RIGHT-P: another bar follows it
below or to the right, so it leaves that edge to the line the following bar
draws."
  (let ((bar (placed-bar-bar placed)))
    (destructuring-bind (x y width height) (placed-bar-box placed)
      (make-chrome-item
       :key (bar-item-key bar)
       :origin (list :screen x y)
       :width width :height height
       :picture (append (bar-personal-steps placed plan label-of
                                            (bar-holds-p bar focused))
                        (border-steps width height
                                      (bar-line-width (plan-style plan))
                                      (bar-line-colour (plan-style plan))
                                      :bottom-p (not follow-bottom-p)
                                      :right-p (not follow-right-p)))
       :activation activation))))

;;; The selection outline and the swap outlines. One outline is a frame of
;;; strips cut from a tile rect, each strip of the frame's width, so on the rect
;;; inset by the stroke the strips lie inside the tile.

(defconstant +swap-outline-width+ 3
  "The width, in pixels, of the strips of a drag swap's outline: a hardcoded
placeholder until chrome is styled (DEC-122). It is not the selection's width,
because a style with no selection outline must still show a drag.")

(defconstant +swap-grabbed-colour+ #xfabd2fff
  "The colour of the outline of the window a swap drag grabbed.")

(defconstant +swap-target-colour+ #x8ec07cff
  "The colour of the outline of the window a swap drag is over.")

(defun rect-outline (rect width colour key &key hollow-only)
  "Chrome items framing RECT, (x y width height), in COLOUR: four strips, keyed
\(funcall KEY edge) for :top :bottom :left :right, each the stroke RECT can
afford, (min WIDTH (floor (min w h) 2)) wide, cut from RECT inset by the
stroke; a strip with no area is left out. A stroke of 0, from WIDTH 0 or a
tile one pixel across, gives one item filling RECT, keyed (funcall KEY :top).
HOLLOW-ONLY leaves that item out and draws nothing when RECT inset by WIDTH has
no area: the selection's rule, its frame needing room inside it."
  (let ((stroke (min width (floor (min (rect-width rect) (rect-height rect)) 2))))
    (flet ((strip (edge box)
             (destructuring-bind (x y w h) box
               (make-chrome-item :key (funcall key edge)
                                 :origin (list :screen x y)
                                 :width w :height h
                                 :picture (fill-steps (list 0 0 w h) colour)))))
      (when (or (not hollow-only)
                (and (plusp width)
                     (has-area-p (inset-rect rect width width width width))))
        (if (plusp stroke)
            (loop with inset = (inset-rect rect stroke stroke stroke stroke)
                  for edge in '(:top :bottom :left :right)
                  for box = (strip-rect edge inset stroke)
                  when (every #'plusp (cddr box))
                    collect (strip edge box))
            (list (strip :top (rect-box rect))))))))

(defun selection-outline (plan container)
  "The selection outline of CONTAINER in PLAN: four chrome items keyed
\(:selection edge), :top :bottom :left :right, each a strip of the style's
selection width inside CONTAINER's entry rect, filled with its selection
colour, at a (:screen x y) origin. None when CONTAINER is nil or has no entry
in PLAN, or its entry is hidden, PLAN has no style, the width is 0, or the
rect inset by the width has no area."
  (let ((style (plan-style plan))
        (entry (and container
                    (find container (visible-entries plan)
                          :key #'container-entry-container :test #'eq))))
    (when (and style entry)
      (let ((width (style-selection-width style)))
        (when (plusp width)
          (rect-outline (container-entry-rect entry) width
                        (style-selection-colour style) #'selection-key
                        :hollow-only t))))))

(defun container-border-boxes (plan)
  "The visible nested containers of PLAN as (container rect): the rect its
style's container border runs inside the edge of, one pixel outside the boxes
in it; none when the style has no such border."
  (let ((style (plan-style plan)))
    (when (and style (plusp (container-border-width style)))
      (loop with before = (1+ (seam-overlap style))
            for entry in (visible-entries plan)
            for container = (container-entry-container entry)
            for rect = (container-entry-rect entry)
            when (and (not (eq container (plan-tree plan))) (has-area-p rect))
              collect (list container
                            (inset-rect rect (- before) -1 -1 (- before)))))))

(defun container-borders (plan)
  "The border of each visible nested container of PLAN, as chrome items. Two
containers that abut, or a container and a window that share a seam, show one
line there."
  (loop for (container rect) in (container-border-boxes plan)
        append (let ((container container))
                 (rect-outline rect 1 (style-container-border (plan-style plan))
                               (lambda (edge)
                                 (container-border-key (container-id container)
                                                       edge))))))

(defun swap-tile-outline (plan window role)
  "The frame of WINDOW's tile in PLAN, keyed (:swap ROLE edge) in ROLE's colour:
the tile itself, where render clips the window. NIL when PLAN has no placement
for WINDOW."
  (let ((placed (plan-placement plan window)))
    (when placed
      (rect-outline (placement-rect placed)
                    +swap-outline-width+
                    (ecase role
                      (:grabbed +swap-grabbed-colour+)
                      (:target +swap-target-colour+))
                    (lambda (edge) (swap-key role edge))))))

(defun swap-outlines (drag)
  "Chrome items outlining DRAG's window and the window HIT-TILE finds at
DRAG-POINT, in two colours; NIL for no drag or a :resize drag. The target
outline is absent on a gap, on no window and on the grabbed window itself."
  (when (and drag (eq :swap (drag-kind drag)))
    (let ((plan (drag-plan drag))
          (target (drag-target drag)))
      (append (swap-tile-outline plan (drag-window drag) :grabbed)
              (and target (swap-tile-outline plan target :target))))))

;;; Labels

(defun active-window (container plan)
  "The window reached from CONTAINER by following each container's active
child through PLAN's container entries; nil when there is none."
  (let ((child (active-leaf container plan)))
    (when child (child-item child))))

(defun item-label (item plan label-of)
  "The label of ITEM in PLAN's bar: a window's LABEL-OF; for a container, the
label of its active window followed by \" +N\" when it holds N other windows,
or \"\" when it has none."
  (if (container-p item)
      (let ((window (active-window item plan))
            (others (1- (length (tree-windows item)))))
        (cond ((null window) "")
              ((plusp others)
               (format nil "~A +~D" (funcall label-of window) others))
              (t (funcall label-of window))))
      (funcall label-of item)))

(defun tab-label (child plan label-of)
  "The label of the tab of CHILD, a child of a container of PLAN."
  (item-label (child-item child) plan label-of))

;;; Desired chrome

(defun bar-activation (plan bar cell)
  "The activation of BAR, a bar of PLAN drawn from CELL, or nil: a folded strip
takes a press and nothing else does, and only for a window its caption names --
a container's active window through PLAN's own actives -- so a container that
holds no window takes none."
  (when (and cell (eq :strip (bar-kind bar)))
    (let* ((subject (bar-subject bar))
           (window (if (container-p subject)
                       (active-window subject plan)
                       subject)))
      (when window
        (make-strip-activation :window window :subject subject :cell cell)))))

(defun bar-items (plan label-of focused bars cell)
  "The bars of PLAN as chrome items, in bar-list order: one per placed bar in
BARS, those whose reserve has area. LABEL-OF maps a window to its label; FOCUSED
is the focused window or nil. The style is the plan's, and CELL is the cell the
plan is of, which a strip's activation carries."
  (loop for placed in bars
        collect (bar-item placed plan label-of focused
                          (bar-activation plan (placed-bar-bar placed) cell)
                          :follow-bottom-p (following-bar-p placed bars :below)
                          :follow-right-p (following-bar-p placed bars :right))))

(defun desired-chrome (plan size-of label-of focused selected &key drag cell)
  "The chrome PLAN asks for: its ring strips, then its shadow strips, then its
bars, then the selection outline of SELECTED, a container of PLAN's tree or
nil, then the swap outlines of DRAG, a running swap drag or nil. SIZE-OF maps a
window to the (values width height) its client reports, LABEL-OF to its label;
FOCUSED is the focused window or nil. CELL, the cell PLAN is of, opaque here,
lets a folded strip take a press; without it no bar does."
  (let ((bars (placed-bars plan)))
    (append (container-borders plan)
            (container-frames plan focused bars)
            (ring-strips plan focused bars)
            (shadow-strips plan size-of bars)
            (bar-items plan label-of focused bars cell)
            (selection-outline plan selected)
            (swap-outlines drag))))

;;; The stack

(defun floating-ring-p (plan key)
  "Whether KEY is the key of a ring strip of one of PLAN's floating windows."
  (and (eq :ring (chrome-key-kind key))
       (eq :floating (plan-layer plan (chrome-key-window key)))))

(defun floating-raise-operations (plan desired)
  "Raise each visible float in plan order, with its ring strips just below it."
  (when (plan-floating plan)
    (let ((rings (make-hash-table :test #'eq)))
      (dolist (item desired)
        (let ((key (chrome-item-key item)))
          (when (floating-ring-p plan key)
            (push (list :raise-chrome key) (gethash (chrome-key-window key) rings)))))
      (loop for (window . placement) in (plan-windows plan)
            when (and (placement-visible-p placement)
                      (eq :floating (plan-layer plan window)))
              nconc (nreconc (gethash window rings) (list (list :top window)))))))

(defun raise-operations (plan desired focused)
  "Raise the focused tile, its neighbours' unfocused tiled rings, the bars, the
focused tiled ring, then each visible float bottom to top: its own ring strips
in desired order, then the float itself, so a rear float's ring stays below a
front float's client. Then the interaction outlines. This lets the bars own
their seams under unfocused rings while the focus ring can overlay
neighbouring bars."
  (flet ((raised (kinds &optional (keep #'identity))
           (loop for item in desired
                 for key = (chrome-item-key item)
                 when (and (member (chrome-key-kind key) kinds) (funcall keep key))
                   collect (list :raise-chrome key))))
    (let ((placed (and focused (plan-placement plan focused))))
      (append (when (and placed
                         (placement-visible-p placed)
                         (eq :tiled (plan-layer plan focused)))
                (list (list :top focused)))
              (raised '(:frame))
              (raised '(:ring)
                      (lambda (key)
                        (and (not (eq focused (chrome-key-window key)))
                             (not (floating-ring-p plan key)))))
              (raised '(:container))
              (raised '(:bar))
              (raised '(:ring)
                      (lambda (key)
                        (and (eq focused (chrome-key-window key))
                             (not (floating-ring-p plan key)))))
              (floating-raise-operations plan desired)
              (raised '(:selection :swap))))))

;;; Reconcile

(defun chrome-item-in (key items)
  "The item of ITEMS keyed KEY, or nil."
  (find key items :key #'chrome-item-key :test #'equal))

(defun same-chrome-content-p (a b)
  "Whether chrome items A and B show the same picture at the same size, and
what a press on each would do. A strip's input region follows its activation,
so a press that changes without the picture changing is a change of content:
the surface must commit to carry the new region."
  (and (equal (chrome-item-width a) (chrome-item-width b))
       (equal (chrome-item-height a) (chrome-item-height b))
       (equal (chrome-item-picture a) (chrome-item-picture b))
       (same-strip-activation-p (chrome-item-activation a)
                                (chrome-item-activation b))))

(defun chrome-operations (live desired)
  "Operations that turn the LIVE chrome items into the DESIRED ones, matched by
key: (:destroy key) for each live key not desired, in LIVE's order; then
(:create item) for each desired key not live; then (:move item) for each item
whose origin alone differs; then (:draw item) for each whose width, height or
picture differs, a draw carrying the origin too. The last three are in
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
