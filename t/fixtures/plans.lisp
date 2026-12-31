;;;; Plans evaluated from tree literals, and plan readers for tests.

(in-package #:orrery/tests)

(defun boxed-floating-list (specs)
  "The floating list of SPECS, (ITEM BOX [MARKS]) each as MAKE-TEST-WM's
:FLOATING takes them, ITEM a window or the literal of a container, BOX a list of fractions (x y width height): each child at
weight 1 carrying its marks and its box."
  (loop for (item box marks) in specs
        collect (child (item-of item) 1 marks nil (apply #'rect box))))

(defun floating-order-windows (floating positions)
  "The windows FLOATING-ORDER puts FLOATING, a floating list, in: bottom to top,
so the last is the float drawn on top, the front float."
  (floating-windows (floating-order floating positions)))

(defun drawn-floats (plan)
  "The windows PLAN draws as floats, bottom to top: the order they stack in."
  (let ((floats (floating-windows (plan-floating plan))))
    (remove-if-not (lambda (window) (member window floats :test #'eq))
                   (mapcar #'car (plan-windows plan)))))

(defun evaluated-plan (form &key history (area *tile*) (style (make-style))
                              floating (stacking history) dialogs)
  "The plan EVALUATE builds in AREA, with STYLE, from FORM: a tree, or a tree
literal that is stamped first, so its containers have ids. With FLOATING, specs
as for BOXED-FLOATING-LIST, the plan SHOW-FLOATING makes of it, the floats
stacked by STACKING, by default the HISTORY, and DIALOGS the windows that are dialogs."
  (let ((plan (evaluate (if (container-p form) form (stamped form))
                        area history style)))
    (if floating
        (show-floating plan (boxed-floating-list floating) stacking dialogs)
        plan)))

(defun cell-inputs (cell area &rest inputs)
  "The plan inputs of CELL's own tree and floating list in AREA, under a zero style
unless INPUTS, keywords of MAKE-PLAN-INPUTS that come first, say otherwise."
  (apply #'make-plan-inputs
         (append inputs (list :tree (cell-tree cell) :floating (cell-floating cell)
                              :area area :style (make-style)))))

(defun window-form (plan window)
  "The placement of WINDOW in PLAN as (x y width height [:hidden])."
  (placement-form (plan-placement plan window)))

(defun floated-tile-form (box area style)
  "The tile FLOATING-TILE gives BOX, a list of fractions (x y width height), in
AREA with STYLE, as (x y width height)."
  (rect-form (floating-tile (apply #'rect box) area style)))

(defun client-least (width height)
  "The least extent a float's geometry threads for a client that will take no
less than WIDTH by HEIGHT: a zero origin and that extent (IMP-091)."
  (rect 0 0 width height))

(defparameter *wide-area* (rect 0 0 1000 600)
  "The area of the leaf step's worked case.")

(defun barred-plan (form &key history (area *wide-area*)
                           (style (barred-style)))
  "The plan of the tree literal FORM in AREA under STYLE."
  (evaluated-plan form :area area :history history :style style))

(defun shown-host (host home &key (owned '(a b c)))
  "The tree a host that holds OWNED shows: that of the literal HOST, each embed
in it showing the literal HOME."
  (let ((mint (counting-minter)))
    (shown-tree (stamped host mint) owned (constantly (stamped home mint)))))

(defun classified-inputs (tree classifications style &rest inputs)
  "Plan inputs of TREE, a tree or a literal to stamp, in *WIDE-AREA* under STYLE,
with CLASSIFICATIONS; INPUTS, keywords of MAKE-PLAN-INPUTS, come first."
  (plan-inputs-with (apply #'make-plan-inputs
                           (append inputs
                                   (list :tree (if (container-p tree) tree (stamped tree))
                                         :area *wide-area* :style style)))
                    :classifications classifications))

(defun classified-shown-plan (&rest arguments)
  "The shown plan of CLASSIFIED-INPUTS of ARGUMENTS."
  (shown-plan (apply #'classified-inputs arguments)))

(defun item-at (tree &rest path)
  "The item of TREE reached by the child indices of PATH."
  (reduce (lambda (item index) (child-item (nth index (container-children item))))
          path :initial-value tree))

(defun records (&rest specs)
  "Classifications from SPECS, (WINDOW (NAME VALUE) ...) each."
  (loop for (window . pairs) in specs
        collect (cons window (loop for (name value) in pairs
                                   collect (cons name value)))))

(defun float-over-tiles-plan (floats &key history (style (barred-style)))
  "The plan of a beside b in *WIDE-AREA* under STYLE, with each of FLOATS, a list
\(ITEM [MARKS]), floated over the middle of it."
  (evaluated-plan '(share-h () a b)
                  :area *wide-area* :history history :style style
                  :floating (loop for (item marks) in floats
                                  collect (list item '(1/4 1/4 1/2 1/2) marks))))

(defun bottom-float (plan)
  "The item of the bottom float of PLAN."
  (child-item (first (plan-floating plan))))

(defparameter *fold-beside-an-open-child* '(accordion () a (tabbed () b c) d)
  "A container folded between two windows: a is the accordion's open child and
 the tab group below it is a strip standing for its active window (DEC-250).
 The tree alone: the history decides whether the strip names c or b. Read by
the picker tests and by the focus and group pins, so the boundary between them
is given once.")

;;; The give-way exemplars (DEC-224, DEC-225, ASM-005): named once, read by the
;;; pure chrome tests and by the overlap property.

(defparameter *dropped-bar-tree* '(tabbed () (tabbed (:bar-height 1) b c))
  "Two bars that meet on one row: the outer reserve is 20 high and the inner
one 1, and the inner container's tile begins at the outer bar's lower edge, so
its bar is that lower edge's row itself. Neither bar drops: flush chrome makes
such bars abut, the outer's last row above the inner's first (DEC-240), and b,
the active window, has every ring row.")

(defparameter *sliver-tile-tree* '(tabbed () (share-v () (a 1) (b 999)))
  "ISS-006's 1-px tile: a's tile takes no area, so b's first row starts a row
below the bar's lower edge, inside the gap share and ring width the rings paint
over. The bar reaches above it, so b's top ring is whole.")

(defparameter *float-over-bar-tree* '(tabbed () (share-v () (f 1) (a 999)))
  "A float over a tab bar: f's box is *float-over-bar*, and a float is placed by
that box rather than handed down from the container whose bar it sits over, so
f's first row can fall inside the bar's band. Then the bar cuts f's top ring.")

(defparameter *float-over-bar* '(1/10 1/60 1/5 1/6)
  "f's box in *float-over-bar-tree*: the tile (100 10 200 100), whose first row
10 is above the bar's lower edge, 20.")

(defun give-way-exemplar-plans (&key (style (barred-style))
                                     (float-style style))
  "The plans of the give-way exemplars under STYLE: bars that abut, a window
under a bar whose rings are whole, and a float whose top ring a bar cuts. The
float uses FLOAT-STYLE, STYLE by default."
  (list (barred-plan *dropped-bar-tree* :history '(b) :style style)
        (barred-plan *sliver-tile-tree* :history '(b) :style style)
        (evaluated-plan *float-over-bar-tree* :area *wide-area* :history '(f)
                        :style float-style
                        :floating (list (list 'f *float-over-bar* nil)))))

(defun border-box-form (plan window style)
  "The border box of WINDOW in PLAN under STYLE as (x y width height)."
  (rect-form (border-box (orrery.model::client-box (plan-placement plan window) style)
                         style)))

(defun window-item-form (plan window)
  "The item of WINDOW in PLAN as (x y width height): the rect the style's rings
frame from outside, the window's own bar's published tile bounds when it
publishes one, else its placement."
  (rect-form (orrery.model::window-item-rect
              window (plan-placement plan window)
              (placed-bars plan) (plan-style plan))))

(defun reserve-form (plan)
  "The reserve of the shared tab bar drawn for each container entry of PLAN, as
(x y width height) or nil, in container order: a hidden entry draws no bar."
  (mapcar (lambda (entry)
            (let ((reserve (and (container-entry-visible-p entry)
                                (container-bar-reserve
                                 plan (container-entry-container entry)))))
              (and reserve (rect-form reserve))))
          (plan-containers plan)))

(defun container-entry-of (plan item)
  "The container entry PLAN records for ITEM, a container of its tree."
  (find item (plan-containers plan) :key #'container-entry-container))

(defun bar-form (bar)
  "BAR as data: (kind subject (x y width height) (x y width height) active-p)."
  (list (bar-kind bar) (bar-subject bar)
        (rect-form (bar-bounds bar)) (rect-form (bar-reserve bar))
        (bar-active-p bar)))

(defun bar-forms (plan)
  "The bars PLAN publishes, as BAR-FORMs, in plan order."
  (mapcar #'bar-form (plan-bars plan)))

(defun reported-sizes (plan &rest reports)
  "A size-of function for PLAN. Each window answers its entry in REPORTS,
\((window width height) ...), else the size of its planned rect."
  (lambda (window)
    (let ((report (assoc window reports)))
      (if report
          (values-list (rest report))
          (let ((rect (placement-rect (plan-placement plan window))))
            (values (rect-width rect) (rect-height rect)))))))

(defun visible-chrome (plan items)
  "ITEMS without the ring strips of the hidden windows of PLAN."
  (remove-if (lambda (item)
               (let ((key (chrome-item-key item)))
                 (and (eq :ring (chrome-key-kind key))
                      (not (placement-visible-p
                            (plan-placement plan (chrome-key-window key)))))))
             items))

(defun item-position (plan item)
  "(values X Y): the screen position of ITEM's origin in PLAN, its client
having taken the proposed size."
  (let ((origin (chrome-item-origin item)))
    (ecase (first origin)
      (:screen (values (second origin) (third origin)))
      ((:window :window-below)
       (destructuring-bind (window dx dy) (rest origin)
         (let ((rect (placement-rect (plan-placement plan window))))
           (values (+ (rect-x rect) dx) (+ (rect-y rect) dy))))))))

(defun screen-fill-rects (plan item)
  "The (x y width height) screen rect of each :fill step of ITEM in PLAN."
  (multiple-value-bind (x0 y0) (item-position plan item)
    (loop for step in (chrome-item-picture item)
          when (eq :fill (first step))
            collect (destructuring-bind (x y width height colour) (rest step)
                      (declare (ignore colour))
                      (list (+ x0 x) (+ y0 y) width height)))))

(defun tiled-plan (tiles &key history floating style zoom)
  "A plan of TILES, (window x y width height [:hidden]) each, in plan order,
with focus HISTORY as its own recorded history: tiles of known rects, gaps
between them, overlaps and hidden entries, with no evaluation. The windows
named in FLOATING, of TILES, are the floats of its floating list, in
*FLOAT-BOX*: PLAN-LAYER answers :floating for them. It carries STYLE, and
shows ZOOM, (window . zoom), when given."
  (make-plan
   :windows (loop for (window x y width height hidden) in tiles
                  collect (cons window (placement (rect x y width height)
                                                  (null hidden))))
   :floating (boxed-floating-list
              (mapcar (lambda (window) (list window *float-box*)) floating))
   :history history
   :style style
   :zooms (and zoom (list zoom))))

(defun gap-point (plan window)
  "A point (x . y) on the right edge of WINDOW's tile in PLAN, at its middle
height: outside the tile, in the gap to the next one when the layout leaves a
gap, which the caller checks with HIT-TILE."
  (let ((rect (placement-rect (plan-placement plan window))))
    (cons (+ (rect-x rect) (rect-width rect))
          (+ (rect-y rect) (floor (rect-height rect) 2)))))

;;; Plans under a zoom (SL-013): marks, requests and the output

(defparameter *output-rect* (rect -20 -10 1280 720)
  "The whole output of the zoom tests: offset and larger than *WIDE-AREA*, so a
fullscreen rect cannot be mistaken for a layout area.")

(defun no-requests (window zoom)
  "A requested-p function: no client requests anything."
  (declare (ignore window zoom))
  nil)

(defun requesting (&rest requests)
  "A requested-p function: true for each (window . zoom) of REQUESTS."
  (lambda (window zoom)
    (and (member (cons window zoom) requests :test #'equal) t)))

(defun marked-plan (form marks &key history (area *tile*) (style (make-style)) floating)
  "The rule plan of the tree literal FORM, stamped, with each window of MARKS,
\((window . marks) ...), marked as given. FLOATING, specs as for
EVALUATED-PLAN, is floated over it, each float carrying its own marks."
  (let ((tree (stamped form)))
    (loop for (window . window-marks) in marks
          do (setf tree (tree-set-marks tree window (constantly window-marks))))
    (evaluated-plan tree :history history :area area :style style
                         :floating floating)))

(defun show-in-output (plan &optional (requested-p #'no-requests))
  "PLAN with its active window's zoom applied in *OUTPUT-RECT*."
  (show-zoom plan requested-p *output-rect*))

(defun zoomed-plan (zoom)
  "A shown plan of the windows A and B in which A, the active window, shows
ZOOM (nil: the rule plan itself), on *OUTPUT-RECT*."
  (show-in-output (marked-plan '(share-h () a b)
                               (and zoom (list (list 'a zoom :on)))
                               :history '(a) :area *wide-area*)))

(defun split-layer-plan (&key (style (barred-style :title-bars t)) (history '(b)))
  "A plan with both layers to split (SL-029): A and a tabbed group of B and C
are tiled, and F floats in *FLOAT-BOX*. HISTORY picks the containers' active
children."
  (evaluated-plan '(share-h () a (tabbed () b c))
                  :history history :style style
                  :floating (floats-in-box 'f)))

;;; A hand-built tier, for the tests that read one tier against another.

(defun a-tier (plan &key (cell :cell) monitor (layer :tiled) windows suppressed)
  "One tier of a hand-built display, bottom to top: CELL, of MONITOR, and LAYER
drawing PLAN and holding WINDOWS, the windows PLAN places by default, of which SUPPRESSED
take no focus."
  (make-tier :cell cell :monitor monitor :layer layer :plan plan
             :suppressed suppressed
             :windows (or windows (mapcar #'car (plan-windows plan)))))

;;; A display of one cell (SL-029 PHASE-04): a plan as the two tiers a cell
;;; draws and the chrome each tier asks for.

(defun one-cell-display (plan items)
  "PLAN as the display of one cell and ITEMS, that cell's desired chrome, as two
values: the tiers bottom to top, the tiles then the floats, each of the plan its
layer draws (LAYER-PLAN) and the windows it holds; and the chrome parallel to
them, each strip and title in the tier of the window it names and every other item
— a tab bar, a container's line, an outline — in the tiles tier, whose plan draws
it.
The tier's cell is PLAN itself: opaque here, compared with EQ only."
  (let ((tiers (loop for layer in '(:tiled :floating)
                     collect (make-tier
                              :cell plan
                              :layer layer
                              :plan (layer-plan plan layer)
                              :windows (loop for entry in (plan-windows plan)
                                             for window = (car entry)
                                             when (eq layer (plan-layer plan window))
                                               collect window)))))
    (values tiers
            (loop for tier in tiers
                  collect (remove-if-not
                           (lambda (item)
                             (let* ((key (chrome-item-key item))
                                    (floating-p (and (member (chrome-key-kind key)
                                                             '(:ring :shadow :bar))
                                                     (eq :floating (plan-layer
                                                                    plan
                                                                    (chrome-key-window key))))))
                               (eq (if floating-p :floating :tiled) (tier-layer tier))))
                           items)))))

(defun one-cell-raise (plan items focused)
  "RAISE-OPERATIONS of the one-cell display of PLAN and ITEMS, that cell's
desired chrome, with FOCUSED, a window of PLAN, as the window the keyboard is
on and PLAN as its cell: what one plan's raise answered before the display
split it into tiers. ITEMS are each tier's one picture, so PLAN floats no
container."
  (multiple-value-bind (tiers chrome) (one-cell-display plan items)
    (raise-operations tiers (mapcar (lambda (items) (list items '())) chrome)
                      focused plan)))

(defun two-zoom-plan (&key (shown-p t))
  "A plan with one zoom per layer: tile A is maximised, and float F, the active
occurrence, is maximised too. SHOWN-P applies them, as SHOW-IN-OUTPUT does;
without it this is the rule plan whose marks resolve the same two zooms."
  (let ((plan (marked-plan '(share-h () a b)
                           '((a :maximized :on))
                           :history '(f) :area *wide-area*
                           :floating (floats-in-box '(f :maximized :on)))))
    (if shown-p (show-in-output plan) plan)))

(defun informing (&rest informed)
  "An informed-zoom function: the zoom of each (window . zoom) of INFORMED,
nil for any other window."
  (lambda (window) (cdr (assoc window informed))))

(defun differing-slots (a b)
  "The slots, as keywords, whose values are not EQUALP in the structures A and
B, which are of one type."
  (loop for slot in (sb-mop:class-slots (class-of a))
        for name = (sb-mop:slot-definition-name slot)
        unless (equalp (slot-value a name) (slot-value b name))
          collect (intern (symbol-name name) :keyword)))

;;; Cameras (SL-020)

(defun camera-at (x)
  "The camera that has slid the canvas X pixels left. The camera constructor is
not exported, so tests build one here; they compare cameras with EQUALP, or
read one through CAMERA-SLIDE."
  (orrery.model::camera x))

(defun camera-slide (camera)
  "The pixels CAMERA slides the canvas left, read through what it does to a
rect: the inverse of CAMERA-AT."
  (- (rect-x (camera-rect camera (rect 0 0 1 1)))))

;;; The strip of the camera rows: a run of columns wider than its viewport, so
;;; the camera has somewhere to slide. A 1000x600 area padded (top right bottom
;;; left) by 10 20 10 20 is the viewport x 20..980 (960 wide), y 10..590. Columns
;;; are a third of it, 320 wide, from x 20. A gap of 10 (5 each side) and a
;;; reserved ring of 2 inset every window by 7, so a window of the column at x is
;;; at x+7, 306 wide, and of height 566 from y 17. A tabbed column draws its
;;; shared bar flush: its windows take the whole tile the bar leaves, 320 wide
;;; from y 30 (560 high) under a 20 px bar (SL-024).

(defparameter *strip-area* (rect 0 0 1000 600))

(defun strip-style ()
  "Padding, an inner gap and a reserved ring, all non-zero: see above."
  (test-style :padding '(10 20 10 20) :inner-gap 10 :rings '((2 0 0))))

(defparameter *strip*
  '(run-h (:width 1/3 :margin 16) a b e (tabbed (:bar-height 20) c d) f)
  "Five columns, the fourth a tab group: tiles at x 20, 340, 660, 980 and 1300.
The windows a b e f are at x 27, 347, 667 and 1307; c and d are at x 980, y 30,
320 by 560.
The strip ends at 1620, so the camera ranges over 0..640.")

(defparameter *mixed-strip*
  '(run-h (:width 1/4 :margin 16)
          (a 1 1/3) (b 2) (e 1 5/4)
          ((tabbed (:bar-height 20) c d) 1 2/3) (f 1 3) (g 1 1/3))
  "The tiles: a 20..340; b, by the root's :width, 340..580; e, wider than
the viewport, 580..1780; the tab group 1780..2420; f, 3 shown as 2,
2420..4340; g 4340..4660; the strip ends at 4660, so the camera ranges over
0..3680.")

(defun strip-pair (a b &rest params)
  "The literal of a strip of a and b, A and B wide or the root's :width for nil,
and a bare c. No weight of the pair is 1. PARAMS are the root's, a :width of 1/3
when none are given."
  `(run-h ,(or params '(:width 1/3))
          (a 3 ,@(and a (list a))) (b 2 ,@(and b (list b))) c))

(defun circular-list-of (item)
  "A list that holds ITEM for ever."
  (let ((list (list item)))
    (setf (cdr list) list)))

(defun strip-plan (&optional (form *strip*) history (style (strip-style)))
  "The rule plan of FORM in *STRIP-AREA* under STYLE, STRIP-STYLE by default."
  (evaluated-plan form :history history :area *strip-area* :style style))

(defun slide-params (&key (duration 100) (easing :linear))
  "A strip's params: half-width columns, and a slide of DURATION and EASING."
  (list :width 1/2 :margin 16 :duration duration :easing easing))

(defun rects-intersect-p (one other)
  "True when the (x y width height) rects ONE and OTHER share a pixel."
  (destructuring-bind (x y width height) one
    (destructuring-bind (other-x other-y other-width other-height) other
      (and (< x (+ other-x other-width)) (< other-x (+ x width))
           (< y (+ other-y other-height)) (< other-y (+ y height))))))

(defun ring-drawn-outside-p (one other)
  "True when ONE or OTHER is a window's ring. A ring is drawn round its item
from outside, so it paints over what lies beyond it: a bar outside the item's
tile, a float's ring under the bar it lies over, another ring at the corner
where both bands leave their items, a neighbour's shadow in the neighbour's tile
(DEC-241). A bar never shares a pixel with a bar or a shadow, which is what this
property is left to guard; a ring's own placement is pinned value for value in
the chrome suite."
  (let ((one-key (chrome-item-key one)) (other-key (chrome-item-key other)))
    (or (eq :ring (chrome-key-kind one-key))
        (eq :ring (chrome-key-kind other-key)))))

(defun stacked-shadow-layers-p (one other)
  "True when ONE and OTHER are different layers of one window's shadow, which
stack by design: a smaller layer darkens the inner band of a larger one. The
two strips of one layer are not exempt: they must not share a pixel."
  (let ((key (chrome-item-key one)) (other-key (chrome-item-key other)))
    (and (eq :shadow (chrome-key-kind key))
         (eq :shadow (chrome-key-kind other-key))
         (eq (chrome-key-window key) (chrome-key-window other-key))
         (not (= (third key) (third other-key))))))

(defun fill-overlap-defect (plan items)
  "NIL, or (KEY RECT OTHER-KEY OTHER-RECT) for the first two :fill steps of
different ITEMS in PLAN, in screen coordinates, that share a pixel, layers of
one window's shadow and a ring's paint beyond its item excepted."
  (let ((fills (loop for item in items
                     append (loop for rect in (screen-fill-rects plan item)
                                  collect (cons item rect)))))
    (loop for (one . later) on fills
          thereis (loop for other in later
                        when (and (not (eq (car one) (car other)))
                                  (not (stacked-shadow-layers-p (car one)
                                                                (car other)))
                                  (not (ring-drawn-outside-p (car one)
                                                             (car other)))
                                  (rects-intersect-p (cdr one) (cdr other)))
                          return (list (chrome-item-key (car one)) (cdr one)
                                       (chrome-item-key (car other))
                                       (cdr other))))))

;;; Two shown cells with stale plans: a strip over the pin (SL-051 PHASE-06;
;;; shared by t/cell.lisp and t/restore.lisp, RV-298 F-6)

(defun strip-over-pin-wm (&optional (root '(run-h (:width 1/3 :margin 16))))
  "A WM whose base cell is the six columns of STRIP-WM, real windows, under
ROOT, a rule and its params, focused on g, over the pinned cell that floats :p: two
shown cells, the base first. Read under STRIP-STYLE: bind *STYLE* to it.
\(values WM F G)."
  (destructuring-bind (a b e f g h) (adopted-windows :a :b :e :f :g :h)
    (values (make-pinned-wm :tree (append root (list a b e f g h))
                            :focus (list g) :area (rect-form *strip-area*))
            f g)))

(defun stale-the-pin-and-the-focus (wm f)
  "Make the plans WM last stored stale for the next arrange: move the pinned
cell's float, and focus F in the base cell, which the sequence must tell river."
  (let ((seat (first (wm-seats wm))))
    (move-float wm (pinned-context wm) (pinned-window wm) '(1/10 1/10 1/2 1/2))
    (setf (seat-focus seat (presented-cell wm)) f)))

(defun call-with-strip-over-pin-stale (thunk)
  "Call THUNK with WM, F and the pinned cell's plan before, for a WM as
STRIP-OVER-PIN-WM makes it, its camera followed to g and then made stale."
  (let ((*style* (strip-style)))
    (multiple-value-bind (wm f) (strip-over-pin-wm)
      (arranged wm)
      (is (equalp (camera-at 649) (cell-camera (presented-cell wm)))
          "fixture: the base camera did not follow g")
      (let ((pinned-before (cell-plan (pinned-cell wm))))
        (stale-the-pin-and-the-focus wm f)
        (funcall thunk wm f pinned-before)))))

;;; An accordion that folds

(defparameter *fold-area* (rect 0 0 400 300)
  "An area an accordion of three has room to fold in.")

(defun folding-evaluation (tree history folds instant)
  "The plan of TREE in *FOLD-AREA* with HISTORY, drawn at INSTANT from FOLDS, the
folds last drawn, and the folds drawn (CALL-WITH-FOLDS)."
  (call-with-folds folds instant
                   (lambda ()
                     (evaluate tree *fold-area* history (barred-style)))))

(defun turned-folds (tree)
  "The folds of TREE, an accordion of a to c, as its open child moves from a to c
at 0."
  (flet ((folds (history before)
           (nth-value 1 (folding-evaluation tree history before 0))))
    (folds '(c) (folds '(a) '()))))
