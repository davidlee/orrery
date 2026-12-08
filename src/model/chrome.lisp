;;;; Desired chrome: chrome items, ring and shadow strips and tab bars, decided
;;;; from a plan. See design § Desired chrome.

(in-package #:orrery.model)

;;; Items

(defstruct (chrome-item (:copier nil))
  "One piece of chrome as a plain value. KEY identifies it across plans, built
by RING-KEY, SHADOW-KEY, BAR-KEY (from the id of the bar's container) or
SELECTION-KEY. ORIGIN is where it sits: (:window window dx dy), or
\(:window-below window dx dy) for a shadow strip, relative to its window's
client, the client being the window as sized by the client itself, or
\(:screen x y). WIDTH and HEIGHT are its planned size. PICTURE is the list of
its drawing steps in item coordinates, painted in order: (:fill x y width
height colour), and (:text string x y width height colour family size),
STRING on one line from the left of its rect, centred vertically and clipped
to it. Colours are integers #xRRGGBBAA."
  (key nil :read-only t)
  (origin nil :read-only t)
  (width 0 :read-only t)
  (height 0 :read-only t)
  (picture '() :read-only t))

;;; Keys. A key stays a list; read it only through the readers.

(defun ring-key (window edge)
  "The key of WINDOW's ring strip on EDGE, one of :top :bottom :left :right."
  (list :ring window edge))

(defun shadow-key (window layer edge)
  "The key of LAYER of WINDOW's shadow on EDGE, one of :right :bottom. LAYER
counts from 0 in the order of the style's shadow offsets."
  (list :shadow window layer edge))

(defun bar-key (id)
  "The chrome key of the tab bar of the container with ID. An error for nil:
a bar belongs to a container of a stamped tree."
  (check-type id (not null))
  (list :bar id))

(defun selection-key (edge)
  "The key of the selection outline's strip on EDGE, one of :top :bottom :left
:right."
  (list :selection edge))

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

;;; Rings. The inner ring is a style's first ring when it is reserved; the outer
;;; band is the reserved width outside it.

(defun ring-colour (ring focused-p)
  "RING's focused colour when FOCUSED-P, else its unfocused colour."
  (if focused-p (ring-focused ring) (ring-unfocused ring)))

(defun ring-bands (style focused-p)
  "The rings of STYLE as (distance width colour), innermost first: DISTANCE is
the summed widths of the rings inside it, COLOUR its focused colour when
FOCUSED-P. Rings with no width or no colour are left out; they still count in
the distances."
  (loop with distance = 0
        for ring in (style-rings style)
        for width = (ring-width ring)
        for colour = (ring-colour ring focused-p)
        when (and (plusp width) (opaque-p colour))
          collect (list distance width colour)
        do (incf distance width)))

(defun inner-ring (style)
  "STYLE's inner ring: its first ring when that is reserved, else nil."
  (let ((ring (first (style-rings style))))
    (when (and ring (ring-reserved-p ring))
      ring)))

(defun inner-ring-width (style)
  "The width of STYLE's inner ring; 0 when it has none."
  (let ((ring (inner-ring style)))
    (if ring (ring-width ring) 0)))

(defun outer-band (style)
  "The width of STYLE's outer band: its reserved rings outside the inner ring."
  (- (reserved-width style) (inner-ring-width style)))

(defun outer-band-p (band style)
  "True when BAND, (distance width colour) from ring-bands, is a ring of
STYLE's outer band."
  (let ((distance (first band)))
    (and (<= (inner-ring-width style) distance)
         (< distance (reserved-width style)))))

;;; Placed bars: where each tab bar of a plan lies, and what gives way to it.
;;; A bar's seam is its reserve bottom plus the first gap share; it reaches
;;; the outer band below it, to its lower edge. A window or a bar inside the
;;; bar's container whose top lies in that band gives way: the bar paints the
;;; band, and what gives way starts showing at the lower edge (ISS-006).

(defstruct (placed-bar (:copier nil))
  "Where a tab bar lies. ENTRY: the container entry it is drawn for. BOX: its
screen box. DROP: how far below its reserve's top plus the first gap share it
starts: down to the lower edge of a bar above it that it gives way to (the
outer band when its top is on that bar's seam), else 0."
  (entry nil :read-only t)
  (box nil :read-only t)
  (drop 0 :read-only t))

(defun inside-p (item container)
  "True when ITEM, a window or a container, lies inside CONTAINER at any
depth. CONTAINER is not inside itself."
  (rest (lineage container item)))

(defun bar-seam (entry style)
  "The seam of the bar of ENTRY, a container entry with a reserve."
  (let ((reserve (container-entry-reserve entry)))
    (+ (rect-y reserve) (rect-height reserve) (gap-shares style))))

(defun giving-way-edge (item top bars style)
  "The lower edge of the bar of BARS, placed bars, that ITEM gives way to, or
nil. ITEM, a window or a container whose top is on row TOP, gives way to a bar
when it lies inside the bar's container and TOP lies in the bar's outer band:
from its seam to its lower edge, the seam plus STYLE's outer band."
  (loop with band = (outer-band style)
        for bar in bars
        for entry = (placed-bar-entry bar)
        for seam = (bar-seam entry style)
        when (and (<= seam top) (< top (+ seam band))
                  (inside-p item (container-entry-container entry)))
          return (+ seam band)))

(defun bar-drop (entry bars style)
  "The drop of the bar of ENTRY under BARS, the placed bars drawn before it:
down to the lower edge of the one it gives way to, else 0."
  (let* ((reserve (container-entry-reserve entry))
         (top (and reserve (+ (rect-y reserve) (gap-shares style))))
         (edge (and top (giving-way-edge (container-entry-container entry)
                                         top bars style))))
    (if edge (- edge top) 0)))

(defun bar-box (entry style drop)
  "The screen box of the bar of ENTRY starting DROP lower, or nil when there is
no bar: ENTRY has no reserve with area, or the bar has no area. The bar is the
reserve moved in by the gap shares on its left, top and right and reaching the
outer band below its seam, within its container's rect inset by the gap shares."
  (let ((reserve (container-entry-reserve entry)))
    (when (and reserve (has-area-p reserve))
      (multiple-value-bind (before after) (gap-shares style)
        (box-overlap
         (rect-box (inset-rect reserve (+ before drop) after
                               (- (+ before (outer-band style))) before))
         (rect-box (inset-rect (container-entry-rect entry)
                               before after after before)))))))

(defun visible-entries (plan)
  "PLAN's visible container entries, in plan order."
  (remove-if-not #'container-entry-visible-p (plan-containers plan)))

(defun placed-bars (plan)
  "The bars PLAN draws, as placed bars in container-entry order; none when PLAN
has no style. Entries come in pre-order, so a bar is known before the bars
inside its container."
  (let ((style (plan-style plan))
        (bars '()))
    (when style
      (dolist (entry (visible-entries plan))
        (let* ((drop (bar-drop entry bars style))
               (box (bar-box entry style drop)))
          (when box
            (push (make-placed-bar :entry entry :box box :drop drop) bars)))))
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

(defun strip-fills (edge total size bands style giving-way-box)
  "The picture of the strip at EDGE: the fills of each of BANDS. GIVING-WAY-BOX
is nil, or the box of the top strip left below a tab bar, to which the top
strip cuts each band of STYLE's outer band."
  (loop for band in bands
        for fills = (ring-band-fills edge total size band)
        append (if (and giving-way-box (eq edge :top)
                        (outer-band-p band style))
                   (clip-fills fills giving-way-box)
                   fills)))

(defun client-origin (window rect size-of)
  "The (values x y) at which WINDOW's client sits in RECT, the rect it draws in:
the size SIZE-OF reports for it, aligned in RECT. A strip offsets its origin
from it."
  (multiple-value-call #'align rect (funcall size-of window)))

(defun window-ring-strips (window rect style focused-p size-of bar-edge)
  "The ring strips of WINDOW placed at RECT under STYLE, as chrome items. The
strips go round the rect the window draws in, WINDOW-DRAWN-RECT of RECT, and
their origins follow the size the client reports through SIZE-OF. BAR-EDGE is
nil, or the lower edge of the tab bar above that the window gives way to: its
top strip keeps, of the outer band, only the rows from that edge down."
  (let ((total (rings-width style))
        (bands (ring-bands style focused-p)))
    (when (and (plusp total) (has-area-p rect))
      (let* ((rect (window-drawn-rect window rect size-of))
             (size (list (rect-width rect) (rect-height rect))))
        (multiple-value-bind (ax ay) (client-origin window rect size-of)
          (loop for edge in '(:top :bottom :left :right)
                for (x y width height) = (strip-rect edge rect total)
                collect (make-chrome-item
                         :key (ring-key window edge)
                         :origin (list :window window (- x ax) (- y ay))
                         :width width :height height
                         :picture (strip-fills
                                   edge total size bands style
                                   (when bar-edge
                                     (let ((row (- bar-edge y)))
                                       (list 0 row width (- height row))))))))))))

(defun ring-strips (plan size-of focused bars)
  "The ring strips of every window of PLAN with area, hidden or not, as chrome
items: per window, in plan order, the :top, :bottom, :left and :right strips.
SIZE-OF maps a window to the (values width height) its client reports; FOCUSED
is the focused window or nil; BARS are the placed bars of PLAN. The style is
the plan's. A window whose border box top lies in the outer band below a tab
bar of a container holding it gives way. The window PLAN-ZOOM-OF calls
fullscreen has none."
  (let ((style (plan-style plan)))
    (when style
      (loop for (window . placement) in (plan-windows plan)
            for rect = (placement-rect placement)
            unless (eq :fullscreen (plan-zoom-of plan window))
              append (window-ring-strips
                      window rect style (eq window focused) size-of
                      (giving-way-edge window (rect-y (border-box rect style))
                                       bars style))))))

;;; Shadows. A float casts a shadow down and to the right, so it reads as lying
;;; above the tiles even when its rings match theirs. A shadow layer at offset
;;; D shows where the float's border box, moved D right and D down, is not
;;; covered by the border box itself: a strip down the right side, which owns
;;; the corner, and the rest of it along the bottom.

(defun shadow-strip-rects (border-box d)
  "The (edge x y width height) strips of BORDER-BOX's shadow at offset D, a
positive integer: :right first, then :bottom, only those with area."
  (destructuring-bind (bx by bw bh) (rect-box border-box)
    (loop for (edge x y width height)
            in (list (list :right (+ bx (max bw d)) (+ by d) (min bw d) bh)
                     (list :bottom (+ bx d) (+ by (max bh d)) (- bw d)
                           (min bh d)))
          when (and (plusp width) (plusp height))
            collect (list edge x y width height))))

(defun window-shadow-strips (window rect style size-of)
  "The shadow strips of WINDOW placed at RECT under STYLE, as chrome items: per
layer of the style's float shadow, in order, its right then its bottom strip,
one fill of the shadow's colour. The shadow goes round the rect the window
draws in, WINDOW-DRAWN-RECT of RECT, and the origins follow the size the client
reports through SIZE-OF."
  (destructuring-bind (offsets colour) (style-float-shadow style)
    (let ((rect (window-drawn-rect window rect size-of)))
      (multiple-value-bind (ax ay) (client-origin window rect size-of)
        (loop with box = (border-box rect style)
              for d in offsets
              for layer from 0
              append (loop for (edge x y width height)
                             in (shadow-strip-rects box d)
                           collect (make-chrome-item
                                    :key (shadow-key window layer edge)
                                    :origin (list :window-below window
                                                  (- x ax) (- y ay))
                                    :width width :height height
                                    :picture (list (list :fill 0 0 width height
                                                         colour)))))))))

(defun shadow-strips (plan size-of)
  "The shadow strips of PLAN's floats, in plan order, as chrome items: per
float, per layer, the strips of its border box. SIZE-OF maps a window to the
\(values width height) its client reports. None when PLAN has no style, its
style has no float shadow, or PLAN shows a zoom: under any zoom every other
entry is hidden, so no float casts one."
  (let ((style (plan-style plan)))
    (when (and style (style-float-shadow style) (null (plan-zoom plan)))
      (loop for (window . placed) in (plan-windows plan)
            for rect = (placement-rect placed)
            when (and (eq :floating (plan-layer plan window))
                      (placement-visible-p placed)
                      (has-area-p rect))
              append (window-shadow-strips window rect style size-of)))))

;;; Tab bar pictures, in bar coordinates. A bar's own rings run along its top,
;;; left and right, outermost first; it has no bottom edge. Its tabs share the
;;; width inside the reserved rings.

(defun bar-ring-fills (bar style focused-p)
  "The ring steps of the placed bar BAR under STYLE: per reserved ring,
outermost first, a top run, less the rows of the band the bar dropped over,
then a column down each side. In a bar too narrow for its rings the
left columns stay left of the middle and the right ones right of it."
  (destructuring-bind (x y width height) (placed-bar-box bar)
    (declare (ignore x y))
    (loop with drop = (placed-bar-drop bar)
          with reserved = (reserved-width style)
          with bounds = (list 0 0 width height)
          with middle = (floor width 2)
          with left-bounds = (list 0 0 middle height)
          with right-bounds = (list middle 0 (- width middle) height)
          for (distance w colour) in (reverse (ring-bands style focused-p))
          for e = (- reserved distance w)
          for top = (max 0 (+ (- e drop) w))
          when (< distance reserved)
            append (append
                    (fill-steps (list e (- e drop) (- width (* 2 e)) w)
                                colour bounds)
                    (fill-steps (list e top w (- height top))
                                colour left-bounds)
                    (fill-steps (list (- width e w) top w (- height top))
                                colour right-bounds)))))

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

(defun tab-colours (child entry style focused-p)
  "The (fill text) colours of the tab of CHILD in the bar of ENTRY, or nil:
STYLE's focused colours for the active child when the container holds the
focus (FOCUSED-P), its active colours otherwise, its inactive colours for
every other child."
  (cond ((not (eq child (container-entry-active entry)))
         (style-tab-inactive style))
        (focused-p (style-tab-focused style))
        (t (style-tab-active style))))

(defun bar-tab-steps (bar plan label-of focused-p)
  "The tab steps of the placed bar BAR of PLAN: per child of its container, in
order, a separator in the inner ring's colour for each tab but the first, then
the tab's fill and text. The separator is no wider than its tab. The steps lie
inside the tab area, the bar inside its rings; a bar with none has no tabs."
  (destructuring-bind (x y width height) (placed-bar-box bar)
    (declare (ignore x y))
    (let* ((entry (placed-bar-entry bar))
           (style (plan-style plan))
           (reserved (reserved-width style))
           (area-width (- width (* 2 reserved)))
           (separator (inner-ring-width style))
           (children (container-children (container-entry-container entry)))
           (y (- reserved (placed-bar-drop bar)))
           (tab-height (- height y)))
      (when (plusp area-width)
        (loop for child in children
              for (start . end) in (tab-spans area-width (length children))
              for k from 0
              for x = (+ reserved start)
              for gap = (if (zerop k) 0 (min separator (- end start)))
              append (append
                      (when (plusp gap)
                        (fill-steps (list x y gap tab-height)
                                    (ring-colour (inner-ring style) focused-p)))
                      (tab-face-steps (tab-label child plan label-of)
                                      (list (+ x gap) y (- end start gap)
                                            tab-height)
                                      (tab-colours child entry style focused-p)
                                      style)))))))

(defun bar-item (bar plan label-of focused)
  "The chrome item of the placed bar BAR of PLAN, keyed by the id of the bar's
container."
  (let* ((container (container-entry-container (placed-bar-entry bar)))
         (focused-p (inside-p focused container)))
    (destructuring-bind (x y width height) (placed-bar-box bar)
      (make-chrome-item
       :key (bar-key (container-id container))
       :origin (list :screen x y)
       :width width :height height
       :picture (append (bar-ring-fills bar (plan-style plan) focused-p)
                        (bar-tab-steps bar plan label-of focused-p))))))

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

(defun swap-tile-outline (plan window role size-of)
  "The frame of WINDOW's tile in PLAN, keyed (:swap ROLE edge) in ROLE's colour,
following the window SIZE-OF reports; NIL when PLAN has no placement for
WINDOW."
  (let ((placed (plan-placement plan window)))
    (when placed
      (rect-outline (window-drawn-rect window (placement-rect placed) size-of)
                    +swap-outline-width+
                    (ecase role
                      (:grabbed +swap-grabbed-colour+)
                      (:target +swap-target-colour+))
                    (lambda (edge) (swap-key role edge))))))

(defun swap-outlines (drag &optional size-of)
  "Chrome items outlining DRAG's window and the window HIT-TILE finds at
DRAG-POINT for the size SIZE-OF reports, in two colours; NIL for no drag or a
:resize drag. The target outline is absent on a gap, on no window and on the
grabbed window itself."
  (when (and drag (eq :swap (drag-kind drag)))
    (let ((plan (drag-plan drag))
          (target (drag-target drag size-of)))
      (append (swap-tile-outline plan (drag-window drag) :grabbed size-of)
              (and target (swap-tile-outline plan target :target size-of))))))

;;; Labels

(defun active-window (container plan)
  "The window reached from CONTAINER by following each container's active
child through PLAN's container entries; nil when there is none."
  (let ((child (active-leaf container plan)))
    (when child (child-item child))))

(defun tab-label (child plan label-of)
  "The label of the tab of CHILD, a child of a container of PLAN: a window's
LABEL-OF; for a container, the label of its active window followed by \" +N\"
when it holds N other windows, or \"\" when it has none."
  (let ((item (child-item child)))
    (if (container-p item)
        (let ((window (active-window item plan))
              (others (1- (length (tree-windows item)))))
          (cond ((null window) "")
                ((plusp others)
                 (format nil "~A +~D" (funcall label-of window) others))
                (t (funcall label-of window))))
        (funcall label-of item))))

;;; Desired chrome

(defun tab-bars (plan label-of focused bars)
  "The tab bars of PLAN as chrome items keyed by the id of their container, in
container-entry order: one per placed bar in BARS, the visible container
entries with a reserve with area. LABEL-OF maps a window to its label; FOCUSED
is the focused window or nil. The style is the plan's."
  (loop for bar in bars
        collect (bar-item bar plan label-of focused)))

(defun desired-chrome (plan size-of label-of focused selected &optional drag)
  "The chrome PLAN asks for: its ring strips, then its shadow strips, then its
tab bars, then the selection outline of SELECTED, a container of PLAN's tree or
nil, then the swap outlines of DRAG, a running swap drag or nil. SIZE-OF maps a
window to the (values width height) its client reports, LABEL-OF to its label;
FOCUSED is the focused window or nil."
  (let ((bars (placed-bars plan)))
    (append (ring-strips plan size-of focused bars)
            (shadow-strips plan size-of)
            (tab-bars plan label-of focused bars)
            (selection-outline plan selected)
            (swap-outlines drag size-of))))

;;; The stack

(defun raise-operations (plan desired focused)
  "Operations raising what a render shows, bottom to top: (:top FOCUSED) when
FOCUSED has a visible entry in PLAN and its layer is :tiled; then
\(:raise-chrome key) per :bar item of DESIRED, in DESIRED's order; then
\(:top window) per visible float of PLAN, in plan order; then (:raise-chrome
key) per :selection and :swap item of DESIRED, in its order. Rings and shadows
are never raised: a decoration moves with its window."
  (flet ((raised (kinds)
           (loop for item in desired
                 for key = (chrome-item-key item)
                 when (member (chrome-key-kind key) kinds)
                   collect (list :raise-chrome key))))
    (let ((placed (and focused (plan-placement plan focused))))
      (append (when (and placed
                         (placement-visible-p placed)
                         (eq :tiled (plan-layer plan focused)))
                (list (list :top focused)))
              (raised '(:bar))
              (loop for (window . entry) in (plan-windows plan)
                    when (and (placement-visible-p entry)
                              (eq :floating (plan-layer plan window)))
                      collect (list :top window))
              (raised '(:selection :swap))))))

;;; Reconcile

(defun chrome-item-in (key items)
  "The item of ITEMS keyed KEY, or nil."
  (find key items :key #'chrome-item-key :test #'equal))

(defun same-chrome-content-p (a b)
  "Whether chrome items A and B show the same picture at the same size."
  (and (equal (chrome-item-width a) (chrome-item-width b))
       (equal (chrome-item-height a) (chrome-item-height b))
       (equal (chrome-item-picture a) (chrome-item-picture b))))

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
