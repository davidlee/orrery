(in-package #:orrery.model)

;;;; The evaluator, the plan and the operations. See design § Evaluator and
;;;; plan.
;;;;
;;;; A plan has thirteen parts: its window entries, an alist
;;;; ((window . placement) ...) in tree order for the tiles, then the floats
;;;; bottom to top, each placement's rect its tile rounded to integers, then
;;;; inset by the gap share and reserved rings; its
;;;; container entries, one per container with children, in tree pre-order,
;;;; each with the rect its rule laid out and the content left after its
;;;; reserve; its bars, the one flat list evaluation publishes, a container's
;;;; shared bar and its children's bars before the bars inside those children,
;;;; each a bar record; the tree it was evaluated from; the floating
;;;; list it was shown with; the style it was evaluated
;;;; with; the area it was evaluated in; the focus history that picked each
;;;; container's active child; the stacking, the windows its floats were stacked
;;;; by; the zoom it shows, nil in a rule plan; and the camera its tiles and
;;;; container entries are moved by, nil until SHOW-CAMERA records one; the
;;;; classifications it was shown with; and the style each subject they change
;;;; is drawn with.
;;;;
;;;; Operations are what an applier sends to put a plan on screen: pure data,
;;;; each a proper list headed by its kind.
;;;;
;;;;   (:propose window width height)  propose the window's size
;;;;   (:show window)                  show the window
;;;;   (:hide window)                  hide the window
;;;;   (:position window x y)          put the window's origin at x, y
;;;;   (:top window)                   raise the window above the others, as
;;;;                                   RAISE-OPERATIONS asks

;;; The plan

(defstruct (plan (:copier nil))
  "What evaluating a tree answers. WINDOWS: ((window . placement) ...), the
tiles in tree order then the floats bottom to top. CONTAINERS: one
container-entry per container with children, in tree
pre-order. BARS: the bars evaluation publishes, one flat list: a container's
shared bar and its children's bars, in child order, before the bars inside
those children (see BAR). TREE: the tree EVALUATE was given. FLOATING: the
floating list the plan was shown with. STYLE: the style the
plan was evaluated with. AREA: the rect it was evaluated in. HISTORY: the
focus history that picked each container's active child. STACKING: the windows
its floats are stacked by, most recent first, minimised ones included, which
HISTORY may leave out; nil in a rule plan from EVALUATE. DIALOGS: the windows that were
dialogs, nil there too. ZOOMS: an alist
((window . zoom) ...) of the zooms the plan shows, at most one per layer, the
tiles' first, or nil when it shows none; a rule plan from EVALUATE always has
nil, a shown plan names each window that shows a zoom. CAMERA: the camera its
tiles and container entries are shown from, nil in a rule plan from EVALUATE
and in the empty plan. FOLLOW: the item its camera was asked to keep in view in
place of the recent tile (SHOW-CAMERA), or nil. CLASSIFICATIONS: the latest
derivation, ((window . ((name . value) ...)) ...), not filtered to the plan's
windows. SUBJECT-STYLES: ((subject style . changes) ...), one for each window
or container the classifications change (see SUBJECT-STYLE). A rule plan from
EVALUATE and the empty plan have neither. `(make-plan)` is the empty plan: no entries, no tree,
no floating list, no style, no area and no history, so it is current for no
real layout. Readers return the stored values, which are shared with the
plan and must not be modified. A slot added here is added to PLAN-WITH too,
or a shown plan loses it."
  (windows '() :read-only t)
  (containers '() :read-only t)
  (bars '() :read-only t)
  (tree nil :read-only t)
  (floating nil :read-only t)
  (style nil :read-only t)
  (area nil :read-only t)
  (history nil :read-only t)
  (stacking '() :read-only t)
  (dialogs '() :read-only t)
  (zooms '() :read-only t)
  (camera nil :read-only t)
  (follow nil :read-only t)
  (classifications '() :read-only t)
  (subject-styles '() :read-only t))

(defun plan-with (plan &rest changes)
  "A plan like PLAN with the slots named in the keyword plist CHANGES replaced.
The one place, with PLAN, that names the plan's slots for a copy."
  (apply #'make-plan
         (append changes
                 (list :windows (plan-windows plan)
                       :containers (plan-containers plan)
                       :bars (plan-bars plan)
                       :tree (plan-tree plan)
                       :floating (plan-floating plan)
                       :style (plan-style plan)
                       :area (plan-area plan)
                       :history (plan-history plan)
                       :stacking (plan-stacking plan)
                       :dialogs (plan-dialogs plan)
                       :zooms (plan-zooms plan)
                       :camera (plan-camera plan)
                       :follow (plan-follow plan)
                       :classifications (plan-classifications plan)
                       :subject-styles (plan-subject-styles plan)))))

;;; What a plan is evaluated from

(defstruct (zoom-inputs (:constructor make-zoom-inputs
                            (requested-p output-rect &optional (owns-p (constantly t))))
                        (:copier nil))
  "What a plan's zoom is resolved from: REQUESTED-P answers whether a window's
client requests a zoom, OUTPUT-RECT is the whole of the output the plan is
shown on, which a fullscreen window covers, and OWNS-P answers whether a window may show a zoom:
every window by default."
  (requested-p nil :read-only t)
  (output-rect nil :read-only t)
  (owns-p nil :read-only t))

(defstruct (plan-inputs (:copier nil))
  "What a shown plan is evaluated from. TREE and FLOATING: the tree and the
floating list laid out. AREA: the rect they are laid out in, or NIL while there is
none. HISTORY: the focus history, most recent first, that picks each container's
active child. STYLE: the style. CAMERA: the camera the tiles are shown from (see
SHOW-CAMERA). STACKING: the windows the floats are stacked by, most recent first
\(see SHOW-FLOATING). DIALOGS: the windows that are dialogs (see SHOWN-FLOAT). ZOOM: a ZOOM-INPUTS, or NIL for a plan that shows no zoom.
FOLLOW: the item the camera keeps in view in place of the recent tile, as a
selection's far end while it is extended, or NIL (see STRIP-CAMERA).
CLASSIFICATIONS: the latest derivation, ((window . ((name . value) ...)) ...),
the same for every cell. A slot added
here is added to PLAN-INPUTS-WITH too."
  (tree nil :read-only t)
  (floating '() :read-only t)
  (area nil :read-only t)
  (history '() :read-only t)
  (style nil :read-only t)
  (camera (origin-camera) :read-only t)
  (stacking '() :read-only t)
  (dialogs '() :read-only t)
  (zoom nil :read-only t)
  (follow nil :read-only t)
  (classifications '() :read-only t))

(defun plan-inputs-with (inputs &rest changes)
  "Plan inputs like INPUTS with the slots named in the keyword plist CHANGES
replaced. The one place, with PLAN-INPUTS, that names the slots for a copy."
  (apply #'make-plan-inputs
         (append changes
                 (list :tree (plan-inputs-tree inputs)
                       :floating (plan-inputs-floating inputs)
                       :area (plan-inputs-area inputs)
                       :history (plan-inputs-history inputs)
                       :style (plan-inputs-style inputs)
                       :camera (plan-inputs-camera inputs)
                       :stacking (plan-inputs-stacking inputs)
                       :dialogs (plan-inputs-dialogs inputs)
                       :zoom (plan-inputs-zoom inputs)
                       :follow (plan-inputs-follow inputs)
                       :classifications (plan-inputs-classifications inputs)))))

;;; The bars a plan publishes

(defstruct (bar (:constructor bar (kind subject bounds reserve active-p
                                   &key (orientation :horizontal) minimised-p))
                (:copier nil))
  "A bar evaluation publishes: its KIND, :tab for a container's shared tab bar,
:title for a bar a placement requested, or :strip for a folded strip; its
SUBJECT, the container of a :tab bar and the item the bar was placed for of any
other, a container when the request rode a container child; its BOUNDS, the
rect its RESERVE was cut from: the subject's rounded tile, or for a shared tab
bar the rounded rect its rule laid out in a tile a title or strip on the
container's own placement has already carved; its RESERVE, the rectangle removed
from that rect; ACTIVE-P, whether the subject is its parent layout's active
child; ORIENTATION, which way it lies, :horizontal or :vertical; and MINIMISED-P,
whether the subject is minimised: for a :tab bar each child says so of its own
tab. A painted box is clipped to BOUNDS. Bounds and reserve coincide for a
folded strip and differ for a title and a shared tab bar. See design § Rules and
published bars."
  (kind nil :read-only t)
  (subject nil :read-only t)
  (bounds nil :read-only t)
  (reserve nil :read-only t)
  (active-p nil :read-only t)
  (orientation :horizontal :read-only t)
  (minimised-p nil :read-only t))

(defun bar-with (bar &key (bounds (bar-bounds bar)) (reserve (bar-reserve bar)))
  "BAR with its BOUNDS and RESERVE replaced, and every other slot kept."
  (bar (bar-kind bar) (bar-subject bar) bounds reserve (bar-active-p bar)
       :orientation (bar-orientation bar) :minimised-p (bar-minimised-p bar)))

(defun plan-zoom-of (plan window)
  "The zoom PLAN shows WINDOW in, or nil."
  (cdr (assoc window (plan-zooms plan) :test #'eq)))

(defun plan-fullscreen-p (plan)
  "True when one of PLAN's zooms is :FULLSCREEN: a window river draws over every
other, so no tier above that plan's draws chrome."
  (some (lambda (zoom) (eq :fullscreen (cdr zoom))) (plan-zooms plan)))

(defun plan-places-visible-window-p (plan)
  "True when PLAN places at least one window visibly: some entry of
PLAN-WINDOWS has a visible placement."
  (some (lambda (entry) (placement-visible-p (cdr entry)))
        (plan-windows plan)))

(defun zoom-ending-operations (window zoom)
  "The operations that end ZOOM, the zoom WINDOW's client was informed it is in:
None when it was informed of no zoom."
  (ecase (alexandria:ensure-car zoom)
    ((nil) '())
    (:maximized (list (list :inform-unmaximized window)))
    (:fullscreen (list (list :inform-not-fullscreen window)
                       (list :exit-fullscreen window)))
    (:fullscreen-lost (list (list :inform-not-fullscreen window)))))

(defun zoom-starting-operations (window zoom)
  "The operations that start ZOOM, as TOLD-ZOOM gives it, in WINDOW: none for no zoom."
  (ecase (alexandria:ensure-car zoom)
    ((nil) '())
    (:maximized (list (list :inform-maximized window)))
    (:fullscreen (list (list :inform-fullscreen window)
                       (list :fullscreen window (cdr zoom))))))

(defun told-zoom (plan window output)
  "The zoom WINDOW's client is told of when PLAN is shown on OUTPUT, opaque here: NIL,
:MAXIMIZED or (:FULLSCREEN . OUTPUT)."
  (let ((zoom (plan-zoom-of plan window)))
    (if (eq zoom :fullscreen)
        (cons zoom output)
        zoom)))

(defun zoom-operations (plan informed output)
  "The operations that bring each window of PLAN from the zoom INFORMED maps
it to, to the zoom PLAN shows it in on OUTPUT (TOLD-ZOOM): none for a window
already there. A window fullscreen on another output is moved by the fullscreen
operation alone, since its client is fullscreen all along."
  (loop for entry in (plan-windows plan)
        for window = (car entry)
        for desired = (told-zoom plan window output)
        for was = (funcall informed window)
        unless (equal desired was)
          append (if (and (consp desired) (consp was))
                     (list (list :fullscreen window output))
                     (append (zoom-ending-operations window was)
                             (zoom-starting-operations window desired)))))

(defstruct (container-entry (:copier nil))
  "A container as evaluated: CONTAINER, good for reading this plan's tree and
for nothing across plans; its RECT, rounded edge by edge like a tile; its
CONTENT, the rect its rule laid out, the rect left after the reserve when it
has one and its exact tile otherwise; VISIBLE-P, inherited from its parent's
entry and its parent's rule; and ACTIVE, the child the evaluator passed to its
rule. What its rule reserved lives in the plan's bar list, not here. OUTLINE is
the rect its border runs inside the edge of, nil for the root and in a style
with no container border."
  (container nil :read-only t)
  (rect nil :read-only t)
  (content nil :read-only t)
  (visible-p nil :read-only t)
  (active nil :read-only t)
  (outline nil :read-only t))

(defun container-entry-with (entry &key (container (container-entry-container entry))
                                   (rect (container-entry-rect entry))
                                   (content (container-entry-content entry))
                                   (visible-p (container-entry-visible-p entry))
                                   (active (container-entry-active entry))
                                   (outline (container-entry-outline entry)))
  "ENTRY, a container entry, with the slots named in the keyword arguments
replaced. The one place, with CONTAINER-ENTRY, that names a container entry's
slots for a copy."
  (make-container-entry :container container
                        :rect rect
                        :content content
                        :visible-p visible-p
                        :active active
                        :outline outline))

(defun hidden-entry (entry)
  "ENTRY, a container entry, with its visible-p nil and every other slot kept."
  (container-entry-with entry :visible-p nil))

;;; Zoom: what an occurrence shows

(defun requested-zoom (fullscreen-p maximize-p)
  "The zoom two flags ask for: fullscreen over maximised."
  (cond (fullscreen-p :fullscreen) (maximize-p :maximized)))

(defun marked-p (mark requested-p)
  "Whether one dimension is on: true for MARK :on, false for :off, else
REQUESTED-P."
  (ecase mark ((nil) requested-p) (:on t) (:off nil)))

(defun zoom-on-p (window marks requested-p zoom)
  "Whether ZOOM, one of a plan's zooms, is on for WINDOW's occurrence with
MARKS: MARKED-P over its mark, a zoom-mark, and whether its client REQUESTED-P
asks for it."
  (marked-p (getf marks zoom) (funcall requested-p window zoom)))

(defun occurrence-zoom (window marks requested-p)
  "The zoom WINDOW shows, with an occurrence's MARKS, while it is active: each
dimension resolved by ZOOM-ON-P from its mark and (REQUESTED-P WINDOW zoom),
then combined by REQUESTED-ZOOM."
  (requested-zoom (zoom-on-p window marks requested-p :fullscreen)
                  (zoom-on-p window marks requested-p :maximized)))

(defun held-zoom (tree floating window requested-p)
  "The zoom WINDOW's occurrence in TREE or FLOATING resolves to, by its marks
and REQUESTED-P (OCCURRENCE-ZOOM): :fullscreen, :maximized or :none; NIL when
neither holds WINDOW."
  (let ((child (occurrence-child tree floating window)))
    (and child (or (occurrence-zoom window (child-marks child) requested-p) :none))))

(defun tile-maximised-zoom (window marks requested-p)
  "The zoom a tile WINDOW shows while it is not the active occurrence:
:maximized when its maximised dimension is on, whatever its fullscreen says;
nil otherwise."
  (and (zoom-on-p window marks requested-p :maximized) :maximized))

;;; Invalid rule results

(define-condition invalid-placements (error)
  ((rule :initarg :rule :reader invalid-placements-rule))
  (:report (lambda (condition stream)
             (format stream "The rule ~S returned something other than one ~
sendable placement per child, or a reserve that does not fit its rect."
                     (invalid-placements-rule condition))))
  (:documentation "A rule's placements, or its reserve, could not be used."))

(defun valid-placements-p (placements children)
  "True when PLACEMENTS is a proper list with one sendable placement per child
of CHILDREN, each carrying a usable bar request or none."
  (and (listp placements)
       (handler-case (eql (list-length placements) (length children))
         (type-error () nil))
       (every (lambda (placed)
                (and (placement-p placed)
                     (sendable-rect-p (placement-rect placed))
                     (valid-request-p (placement-request placed))))
              placements)))

;;; Active child

(defun history-positions (history)
  "A table from each window of HISTORY to its first position in it; nil when
HISTORY is empty."
  (when history
    (let ((positions (make-hash-table :test #'eq)))
      (loop for window in history
            for position from 0
            unless (nth-value 1 (gethash window positions))
              do (setf (gethash window positions) position))
      positions)))

(defun most-recent-child (children positions)
  "The child of CHILDREN holding, at any depth, the window with the smallest
position in POSITIONS, and that position; nil when none holds one."
  (let ((best nil)
        (best-position nil))
    (dolist (child children (values best best-position))
      (let ((position (held-position (child-item child) positions)))
        (when (and position
                   (or (null best-position) (< position best-position)))
          (setf best child
                best-position position))))))

(defun held-position (item positions)
  "The smallest position in POSITIONS of ITEM, a window, or of any window
ITEM, a container, holds at any depth; nil when there is none."
  (if (container-p item)
      (nth-value 1 (most-recent-child (container-children item) positions))
      (values (gethash item positions))))

(defun recent-child (children history)
  "The child of CHILDREN holding the first window of HISTORY (most recent
first) found among them, at any depth; else the first that is not minimised,
passing over a group whose windows all are (ALL-MINIMISED-P) while there is
another; nil when every child is minimised and when CHILDREN is empty."
  (let ((positions (history-positions history)))
    (or (and positions (most-recent-child children positions))
        (let ((open (remove-if #'minimised-p children)))
          (or (find-if-not #'all-minimised-p open :key #'child-item)
              (first open))))))

(defun active-child (container history)
  "The child of CONTAINER the focus history points at, or nil when all are
minimised (see RECENT-CHILD)."
  (recent-child (container-children container) history))

(defun recent-window (item history)
  "The window HISTORY points at in ITEM: ITEM itself when it is a window;
otherwise the most recent window of HISTORY inside ITEM, else ITEM's first
window. Nil for an empty container."
  (if (container-p item)
      (or (recent-tile history item)
          (first (tree-windows item)))
      item))

(defun bar-caption-window (item plan)
  "The window that a bar or a tab of ITEM, a window or a container, is labelled
with in PLAN: the most recent of its OPEN-WINDOWS, or of all its windows when none
is open, else the first of them in tree order. Nil when ITEM holds none. Read in
PLAN's stacking, since its history leaves out what a minimised ITEM holds; a plan
of EVALUATE alone has the history only."
  (let ((windows (or (open-windows item) (item-windows item))))
    (or (find-if (lambda (window) (member window windows :test #'eq))
                 (or (plan-stacking plan) (plan-history plan)))
        (first windows))))

(defun active-leaf (container plan)
  "The child, at any depth, that holds the window reached from CONTAINER by
following each container's active child through PLAN's container entries; nil
when CONTAINER has no entry in PLAN, and where a container has no active child."
  (let ((entry (plan-container-entry plan container)))
    (when entry
      (let* ((child (container-entry-active entry))
             (item (and child (child-item child))))
        (if (container-p item) (active-leaf item plan) child)))))

(defun recent-entry-window (plan &optional (predicate (constantly t)))
  "The most recent window of PLAN's history that PLAN shows, an entry of
PLAN-PLACEMENT, and that satisfies PREDICATE; nil when none does. A window the
plan does not show, or one PREDICATE refuses, is skipped."
  (loop for window in (plan-history plan)
        when (and (plan-placement plan window) (funcall predicate window))
          return window))

(defun active-occurrence (plan)
  "The child whose zoom PLAN shows, or nil when PLAN has no window: the child of
the first window of PLAN's history with an entry in it, whichever layer holds
it; else the tree's active leaf; else the child of the topmost window a float shows,
the last such window entry, since floats follow the tiles. Reads no
container entry but through ACTIVE-LEAF, so it answers for a plan of an empty
tree. It reads PLAN-TREE: a hand-built plan with no tree has no tiled
occurrence."
  (let* ((floats (plan-floating plan))
         (window (recent-entry-window plan)))
    (flet ((occurrence (window) (occurrence-child (plan-tree plan) floats window)))
      (or (and window (occurrence window))
          (active-leaf (plan-tree plan) plan)
          (loop for (window . placed) in (reverse (plan-windows plan))
                when (and (placement-visible-p placed) (holding-entry floats window))
                  return (occurrence window))))))

;;; Leaf step

(defun leaf-insets (style)
  "The (values top right bottom left) STYLE insets a tile by to leave its box:
the gap share before (top, left) or after (right, bottom), plus the reserved
width. The top and left amounts give up the seam overlap, so with no gap a box
reaches over the border of the box before it; they can be negative."
  (multiple-value-bind (before after) (gap-shares style)
    (let* ((ring (reserved-width style))
           (first (- (+ before ring) (seam-overlap style)))
           (last (+ after ring)))
      (values first last last first))))

(defun inset-tile (rect style &key (top t) (right t) (bottom t) (left t))
  "RECT inset by the selected edges of STYLE's LEAF-INSETS: all four by
default. The one expression of what a tile's gap share and reserved ring take
from it; a bar and the client under it are laid out inside this box, and the
inner border is drawn inside it."
  (multiple-value-bind (top-inset right-inset bottom-inset left-inset)
      (leaf-insets style)
    (inset-rect rect (if top top-inset 0) (if right right-inset 0)
                (if bottom bottom-inset 0) (if left left-inset 0))))

(defun drawn-box (tile style)
  "The box an item in TILE is drawn in, its bar and all: its INSET-TILE, or TILE itself
when it has no area, of which STYLE's negative insets, a shared border's, would make a
box."
  (if (has-area-p tile) (inset-tile tile style) tile))

(defun seam-box (tile style)
  "TILE and the seam it shares with the tiles before it under STYLE: the most
room a box in it takes."
  (let ((overlap (seam-overlap style)))
    (inset-rect tile (- overlap) 0 0 (- overlap))))

(defun tile-below (tile style)
  "TILE, whose top edge is the lower edge of a bar, raised by what STYLE's gap
would take there: its box then lies against the bar, sharing a border with it."
  (inset-rect tile
              (if (plusp (style-inner-gap style))
                  (- (+ (gap-shares style) (shared-border style)))
                  0)
              0 0 0))

(defun rect-edges (rect)
  "RECT's edges, (top right bottom left)."
  (list (rect-y rect) (+ (rect-x rect) (rect-width rect))
        (+ (rect-y rect) (rect-height rect)) (rect-x rect)))

(defun lines-within (lines outer inner)
  "LINES, (top right bottom left), along the edges of the rect OUTER, as they
pass inside the rect INNER in it: those on the edges the two share, else 0."
  (mapcar (lambda (line outer-edge inner-edge)
            (if (= outer-edge inner-edge) line 0))
          lines (rect-edges outer) (rect-edges inner)))

(defun client-in-tile (tile style &key (top t) (right t) (bottom t) (left t)
                                    (lines '(0 0 0 0)))
  "The client's rect in TILE under STYLE: the selected edges of its inset box,
then, inside that, of the container borders' LINES and the inner border."
  (let ((border (inner-border-width style)))
    (apply #'inset-rect
           (inset-tile tile style :top top :right right :bottom bottom
                                  :left left)
           (mapcar (lambda (edge line) (if edge (+ line border) 0))
                   (list top right bottom left) lines))))

(defun grown-rect (rect width)
  "RECT grown by WIDTH on every side."
  (inset-rect rect (- width) (- width) (- width) (- width)))

(defun leaf-placement (rect visible-p style &key (top t) (right t) (bottom t)
                                        (left t) (lines '(0 0 0 0)) suppressed-p)
  "The placement of a window given its tile RECT: rounded by round-rect, then
inset by the selected edges of CLIENT-IN-TILE, with LINES as there, whole pixels (the floor share left
and top, the ceiling share right and bottom). A client directly under a bar is
inset on its right, bottom and left but not its top: the bar already holds it
below the tile's top edge. The client is visible when VISIBLE-P and its
placement has area. A hidden client keeps the same rect. SUPPRESSED-P is the placement's."
  (let ((inset (client-in-tile (round-rect rect) style
                               :top top :right right :bottom bottom :left left
                               :lines lines)))
    (placement inset (and visible-p (has-area-p inset)) nil lines suppressed-p)))

(defun box-outset (box style)
  "BOX grown by the four amounts of LEAF-INSETS: the tile an inset BOX was made
from, the inverse of INSET-TILE."
  (multiple-value-bind (top right bottom left) (leaf-insets style)
    (inset-rect box (- top) (- right) (- bottom) (- left))))

(defun leaf-outset (rect style)
  "The tile a placement RECT was made from, the inverse of the full inset inside
LEAF-PLACEMENT. Whole pixels for an integer placement."
  (box-outset (grown-rect rect (inner-border-width style)) style))

(defun client-box (placed style)
  "The box around the client of PLACED, a placement, under STYLE: its rect, the
inner border and the container borders' lines."
  (apply #'inset-rect
         (grown-rect (placement-rect placed)
                     (if style (inner-border-width style) 0))
         (mapcar #'- (placement-lines placed))))

(defun border-box (box style)
  "BOX, an item's, grown by STYLE's reserved width on every side: the box and the
rings drawn around it. An item without area has none; callers decide what that
means."
  (grown-rect box (reserved-width style)))

;;; Evaluation

(defun valid-reserve-p (reserve content rounded)
  "True when RESERVE and CONTENT are integer, sendable rects lying within the
rect ROUNDED."
  (flet ((fits-p (rect)
           (and (rect-p rect)
                (integer-rect-p rect)
                (sendable-rect-p rect)
                (>= (rect-x rect) (rect-x rounded))
                (>= (rect-y rect) (rect-y rounded))
                (<= (+ (rect-x rect) (rect-width rect))
                    (+ (rect-x rounded) (rect-width rounded)))
                (<= (+ (rect-y rect) (rect-height rect))
                    (+ (rect-y rounded) (rect-height rounded))))))
    (and (fits-p reserve) (fits-p content))))

(defun rule-call-params (container style)
  "The params CONTAINER's rule is called with: its own, over those its rule
derives from the effective STYLE, over its rule's defaults (PARAMS-IN-EFFECT).
The container's stored params are never changed."
  (let ((derived (rule-style-params (container-rule container))))
    (params-in-effect container (and derived (funcall derived style)))))

(defun container-reserve (container rounded style)
  "Apply the reserve function of CONTAINER's rule, if it has one, to its
ROUNDED rect. Answers (values reserve content), both nil when the rule has no
reserve, or declines one for a rect too small to hold it; invalid-placements
when the result cannot be used."
  (let ((reserve-function (rule-reserve (container-rule container))))
    (when reserve-function
      (multiple-value-bind (reserve content)
          (funcall reserve-function (rule-call-params container style)
                   rounded style)
        (cond ((and (null reserve) (null content)) (values nil nil))
              ((valid-reserve-p reserve content (seam-box rounded style))
               (values reserve content))
              (t (error 'invalid-placements
                        :rule (container-rule container))))))))

(defun bar-atop (placed params)
  "A bar at the top of the slot of PLACED, the placement a rule that knows
nothing of bars gave a minimised child, shown or not: as high as PARAMS ask
\(BAR-EXTENT)."
  (let ((slot (placement-rect placed)))
    (placement (rect (rect-x slot) (rect-y slot) (rect-width slot)
                     (bar-extent params (rect-height slot) 1))
               t (folded-request))))

(defvar *frame-placements* nil
  "Nil, or a function of a container and the placements its rule gave its
children, in the rule's own space, that answers the placements a frame draws:
what CALL-WITH-FOLDS binds. A reach into evaluation: the fold belongs in the plan
inputs (IMP-103).")

(defun rule-placements (container rect active style)
  "The rule of CONTAINER applied to its children in RECT with ACTIVE as the
active child, checked as a whole: one sendable placement per child, else
invalid-placements. The rule is called with the params the evaluator derives for
it from STYLE, which the container's own override. A rule with child insets is
given RECT, rounded, less them, and each placement grown by them, so that the leaf step,
which takes them again, leaves the children as the rule laid them out. A rule
without the :collapses trait needs to know nothing of minimised children: ACTIVE
nil is the first child to it, and each minimised child's slot then holds a bar
\(BAR-ATOP)."
  (let* ((children (container-children container))
         (rule (container-rule container))
         (collapses (rule-collapses-p rule))
         (params (rule-call-params container style))
         (insets (and (rule-child-insets rule)
                      (funcall (rule-child-insets rule) params style)))
         (placements (funcall rule children params
                              (if insets
                                  (apply #'inset-rect (round-rect rect) insets)
                                  rect)
                              (or active
                                  (and (not collapses) (first children))))))
    (unless (valid-placements-p placements children)
      (error 'invalid-placements :rule rule))
    (when *frame-placements*
      (setf placements (funcall *frame-placements* container placements)))
    (when insets
      (setf placements
            (loop with outsets = (mapcar #'- insets)
                  for placed in placements
                  collect (placement-with
                           placed :rect (apply #'inset-rect (placement-rect placed)
                                               outsets)))))
    (if collapses
        placements
        (loop with bar-params = (params-in-effect container (bar-params style))
              for child in children
              for placed in placements
              collect (if (minimised-p child)
                          (bar-atop placed bar-params)
                          placed)))))

(defun padded-area (area style)
  "AREA inset by STYLE's padding (top right bottom left), and by the overlap
its first boxes reach back over. Exact: no rounding."
  (let ((overlap (seam-overlap style)))
    (inset-rect (apply #'inset-rect area (style-padding style))
                overlap 0 0 overlap)))

(defun top-of-box (box height)
  "The rect a title HEIGHT high takes at the top of BOX, the inset box it shares
with its client: BOX's left and width, and HEIGHT rounded, no more than BOX's."
  (rect (rect-x box) (rect-y box) (rect-width box)
        (min (round height) (rect-height box))))

(defun request-reserve (request rounded style)
  "The reserve a placement's bar REQUEST cuts from its rounded tile ROUNDED
under STYLE, and the rect evaluation takes in its place: (values reserve
content), nil when no request was made. A request whose bar would paint nothing
cuts nothing: the reserve is nil and evaluation keeps the tile, except that a
folded strip still visits the child with visibility false and zero-height
content. A title takes a top reserve as high as its request, its height rounded
and capped by the tile's inset box, at the inset box's left and width; the
content is the tile's full width below it, so the leaf step insets a window's
left, right and bottom once and a container's rule lays its children out from
directly. A folded strip takes the whole inset box and leaves the child a
zero-height rect at the tile's bottom edge. See design § Rules and published
bars."
  (when request
    (ecase (bar-request-kind request)
      (:title
       (let* ((box (drawn-box rounded style))
              (reserve (top-of-box box (bar-request-height request)))
              (height (rect-height reserve)))
         (when (has-area-p reserve)
           (values reserve
                   (rect (rect-x rounded) (+ (rect-y box) height)
                         (rect-width rounded)
                         (- (rect-height rounded)
                            (- (rect-y box) (rect-y rounded)) height))))))
      (:strip
       (values (let ((box (drawn-box rounded style)))
                 (and (has-area-p box) box))
               (rect (rect-x rounded)
                     (+ (rect-y rounded) (rect-height rounded))
                     (rect-width rounded) 0))))))

(defun strip-request-p (request)
  "True when REQUEST asks for a folded strip rather than a title."
  (and request (eq (bar-request-kind request) :strip)))

(defun ordinary-title-request (item placement visible-p titled-p style)
  "The bar PLACEMENT of ITEM asks for when STYLE's :title-bars gives every
visible window, tiled or floating, an ordinary title: a title of the style's bar
height. An embed has one whatever :title-bars says, for the name of its home. NIL
when that height is nothing; for any other container, whose own leaves are
titled at their own level; when the placement asks for a bar itself, which wins; when it is not shown (VISIBLE-P);
or when TITLED-P says a shared tab row already supplies the title."
  (when (and (if (container-p item) (embedded-p item) (style-title-bars style))
             (plusp (style-bar-height style))
             visible-p
             (not titled-p)
             (null (placement-request placement)))
    (title-request (style-bar-height style))))

(defun content-visible-p (visible-p request)
  "Whether the child REQUEST places shows its own content: not when its slot is
unshown, and not when the request folds it into a strip, which hides the child
whatever it would have shown. One rule for the leaf step and the nested run."
  (and visible-p (not (strip-request-p request))))

(defun content-tile (tile box carved carved-content style child-style)
  "The tile a container lays its children out in, inset by CHILD-STYLE, so that
their boxes fill BOX, the container's inset TILE under STYLE: below CARVED, the
reserve of the container's own title, when it has one. A folded strip has
CARVED-CONTENT without area, and that is all there is."
  (cond ((and carved-content (not (has-area-p carved-content))) carved-content)
        (carved
         (let ((outer (box-outset box child-style)))
           (tile-below (inset-rect outer
                                   (- (rect-y carved-content) (rect-y outer))
                                   0 0 0)
                       child-style)))
        ((eq style child-style) tile)
        (t (box-outset box child-style))))

(defun nested-line (container style)
  "The ring STYLE draws round CONTAINER, a nested one: an embed's frame, else the line
of any container. NIL for none."
  (or (and (embedded-p container) (embed-frame style))
      (container-line style)))

(defun framed-tile (outline frame reserve style)
  "The tile an embed lays its tiles out in: their boxes, inset by STYLE, and the bands
drawn outside them lie clear inside FRAME, the ring in the edge of OUTLINE, and below
RESERVE, the embed's own title, when it has one. The bands are the outer border: a ring
beyond it is the focus's glow, and may fall on the frame."
  (let* ((outer (style-outer-border style))
         (bands (if (and outer (not (ring-reserved-p outer))) (ring-width outer) 0))
         (side (+ (ring-width frame) bands))
         (title (if reserve
                    (- (third (rect-edges reserve)) (rect-y outline))
                    0)))
    (box-outset (inset-rect outline (+ bands (max title (ring-width frame))) side side side)
                style)))

(defun holding-style (plan tree)
  "The style a rule is called with at the top of TREE, a holding tree of PLAN:
PLAN's own for its tiled tree, the FLOATING-STYLE for a float's."
  (if (eq tree (plan-tree plan))
      (plan-style plan)
      (floating-style (plan-style plan))))

(defun owner-style (plan owner)
  "The style OWNER, a container, has its rule called with in PLAN: that of the
tree of PLAN holding it (HOLDING-STYLE), and the NESTED-STYLE of that for any
container below the holding tree's root."
  (let* ((tree (plan-holding-tree plan owner))
         (style (holding-style plan tree)))
    (if (eq owner tree)
        style
        (nested-style style))))

(defun item-style (plan item)
  "The style ITEM, a window or a container, has its tile inset by in PLAN: the
NESTED-STYLE when the container around it is nested, and the FLOATING-STYLE in a float."
  (let* ((tree (plan-holding-tree plan item))
         (path (lineage tree item)))
    (if (rest path)
        (owner-style plan (second path))
        (holding-style plan tree))))

(defun rect-below-reserve-p (rect reserve)
  "Whether RECT starts on RESERVE's lower edge."
  (= (rect-y rect) (+ (rect-y reserve) (rect-height reserve))))

;;; The walk: what each item of a tree contributes to a plan

(defstruct (allotment
            (:constructor allotment
                (item rect style
                 &key around around-lines visible-p active-p minimised-p request titled-p
                 &aux (tile (round-rect rect))
                      (box (drawn-box tile style))
                      (nested-p (and around t))
                      (lines (if around
                                 (lines-within around-lines around box)
                                 '(0 0 0 0)))))
            (:copier nil) (:predicate nil))
  "What a layout gives one ITEM: its RECT, and that rounded, its TILE; its BOX, what
STYLE leaves of the tile (DRAWN-BOX); LINES, how far the borders around the box reach into it, a width an
edge; NESTED-P, whether a container is around it; VISIBLE-P, ACTIVE-P, its layout's
active child, and MINIMISED-P; REQUEST, the bar asked for it, or NIL; and TITLED-P,
whether the tab row above already titles it."
  (item nil :read-only t)
  (rect nil :read-only t)
  (tile nil :read-only t)
  (box nil :read-only t)
  (style nil :read-only t)
  (lines nil :read-only t)
  (nested-p nil :read-only t)
  (visible-p nil :read-only t)
  (active-p nil :read-only t)
  (minimised-p nil :read-only t)
  (request nil :read-only t)
  (titled-p nil :read-only t))

(defun allotment-bar (allotment reserve)
  "The bar ALLOTMENT's request publishes in RESERVE, what it cut; NIL when it cut
nothing, or the item is not visible."
  (let ((request (allotment-request allotment)))
    (and (allotment-visible-p allotment)
         reserve
         (bar (bar-request-kind request) (allotment-item allotment)
              (allotment-box allotment) reserve (allotment-active-p allotment)
              :orientation (bar-request-orientation request)
              :minimised-p (allotment-minimised-p allotment)))))

(defun window-entry (allotment suppressed)
  "What a window contributes: (values entry bar), (window . PLACEMENT), its rect through
the leaf step below the title its request cuts, and the bar of that request. The
placement of a window of SUPPRESSED is marked so (PLACEMENT-SUPPRESSED-P). A title, its
own or a tab row's, takes the place of the top inset and of the line above."
  (let ((window (allotment-item allotment))
        (request (allotment-request allotment))
        (style (allotment-style allotment))
        (lines (allotment-lines allotment)))
    (multiple-value-bind (reserve content)
        (request-reserve request (allotment-tile allotment) style)
      (let ((titled-p (or reserve (allotment-titled-p allotment))))
        (values (cons window
                      (leaf-placement
                       (or content (allotment-rect allotment))
                       (content-visible-p (allotment-visible-p allotment) request)
                       style
                       :suppressed-p (and (member window suppressed :test #'eq) t)
                       :top (not (or titled-p (strip-request-p request)))
                       :lines (if titled-p (cons 0 (rest lines)) lines)))
                (allotment-bar allotment reserve))))))

(defstruct (interior (:copier nil) (:predicate nil))
  "What CONTAINER leaves for its children. STYLE is the one they are inset by, and LINES
the borders inside the container's box, its own among them; OUTLINE is the box its own
line is drawn round, or NIL. TITLE is what its own bar cut, or NIL. RECT is the rounded
rect left for its rule, TAB-ROW what the rule's reserve takes of that, NIL for nothing
with an area, and CONTENT what remains. ACTIVE is its active child, and VISIBLE-P whether
its children can show."
  (container nil :read-only t)
  (style nil :read-only t)
  (lines nil :read-only t)
  (outline nil :read-only t)
  (title nil :read-only t)
  (rect nil :read-only t)
  (tab-row nil :read-only t)
  (content nil :read-only t)
  (active nil :read-only t)
  (visible-p nil :read-only t))

(defun untitled-tile (allotment child-style outline lines)
  "The tile the container of ALLOTMENT leaves its rule, to be inset by CHILD-STYLE, and
what its own bar cut first: (values tile title). A title leaves the remainder, inside an
embed's frame, which LINES and OUTLINE place (FRAMED-TILE); a strip leaves nothing."
  (let* ((request (allotment-request allotment))
         (style (allotment-style allotment))
         (tile (allotment-tile allotment))
         (frame (and (allotment-nested-p allotment)
                     (embedded-p (allotment-item allotment))
                     (not (strip-request-p request))
                     (embed-frame style))))
    (multiple-value-bind (title below)
        (request-reserve request (if frame (apply #'inset-rect tile lines) tile) style)
      (values (if frame
                  (framed-tile outline frame title child-style)
                  (content-tile (allotment-rect allotment) (allotment-box allotment)
                                title below style child-style))
              title))))

(defun container-interior (allotment history nested-style)
  "The INTERIOR of the container of ALLOTMENT, its active child picked by HISTORY. The
children of a nested container are inset by NESTED-STYLE, those of any other by the
container's own style."
  (let* ((container (allotment-item allotment))
         (style (allotment-style allotment))
         (nested-p (allotment-nested-p allotment))
         (child-style (if nested-p nested-style style))
         (line (and nested-p (nested-line container style)))
         (around (allotment-lines allotment))
         (outline (and line (apply #'inset-rect (allotment-box allotment) around)))
         (lines (if line
                    (mapcar (lambda (width) (+ width (ring-width line))) around)
                    around)))
    (multiple-value-bind (tile title)
        (untitled-tile allotment child-style outline lines)
      (let ((rounded (round-rect tile)))
        (multiple-value-bind (reserve content)
            (container-reserve container rounded child-style)
          (make-interior :container container
                         :style child-style
                         :lines lines
                         :outline outline
                         :title title
                         :rect rounded
                         :tab-row (and reserve (has-area-p reserve) reserve)
                         :content (or content tile)
                         :active (active-child container history)
                         :visible-p (content-visible-p (allotment-visible-p allotment)
                                                       (allotment-request allotment))))))))

(defun interior-entry (interior)
  "The CONTAINER-ENTRY of INTERIOR's container."
  (make-container-entry :container (interior-container interior)
                        :rect (interior-rect interior)
                        :content (interior-content interior)
                        :visible-p (interior-visible-p interior)
                        :active (interior-active interior)
                        :outline (interior-outline interior)))

(defun shared-title-p (interior)
  "True when INTERIOR's tab row shows, and so titles the active child."
  (and (interior-visible-p interior) (interior-tab-row interior) t))

(defun child-allotments (allotment interior)
  "What the rule of INTERIOR's container gives each child, in child order, as
ALLOTMENTs; ALLOTMENT is the container's own. A child's request is its placement's, else
an ordinary title (ORDINARY-TITLE-REQUEST). A window that fills the room below a tab row
has the row for its title."
  (let* ((container (interior-container interior))
         (style (interior-style interior))
         (active (interior-active interior))
         (content (interior-content interior))
         (row (interior-tab-row interior))
         (below-p (and row (rect-below-reserve-p (round-rect content) (round-rect row))))
         (room (if below-p (tile-below content style) content))
         (rounded-room (round-rect room)))
    (loop for child in (container-children container)
          for placed in (rule-placements container room active style)
          for item = (child-item child)
          for rect = (placement-rect placed)
          for active-p = (eq child active)
          for visible-p = (and (interior-visible-p interior) (placement-visible-p placed))
          for request = (or (placement-request placed)
                            (ordinary-title-request
                             item placed visible-p
                             (and active-p (shared-title-p interior))
                             (allotment-style allotment)))
          for titled-p = (and below-p
                              (not (container-p item))
                              (null request)
                              (equalp rounded-room (round-rect rect)))
          collect (allotment item (if titled-p content rect) style
                             :visible-p visible-p :active-p active-p
                             :minimised-p (minimised-p child)
                             :request request :titled-p titled-p
                             :around (allotment-box allotment)
                             :around-lines (interior-lines interior)))))

(defun container-bars (interior active-p child-bars inside-bars)
  "The bars inside INTERIOR's container, itself its layout's active child when ACTIVE-P:
its tab row, then CHILD-BARS, the bars its children asked for, then INSIDE-BARS, a list
for each child of the bars inside it."
  (append (when (shared-title-p interior)
            (list (bar :tab (interior-container interior)
                       (inset-tile (interior-rect interior) (interior-style interior))
                       (interior-tab-row interior) active-p)))
          child-bars
          (loop for bars in inside-bars append bars)))

(defun item-entries (item rect visible-p history style
                     &key request suppressed minimised-p)
  "The plan entries ITEM contributes when laid out in RECT under STYLE. Answers (values
WINDOW-ENTRIES CONTAINER-ENTRIES BARS), the windows in tree order and the containers in
tree pre-order. A window gives one entry (WINDOW-ENTRY), an empty container none, and a
container with children its own (INTERIOR-ENTRY) and then theirs. BARS is the one flat
list the plan publishes: the bar of REQUEST, what ITEM itself asks for, if any, which
says whether ITEM is MINIMISED-P, then the bars inside ITEM (CONTAINER-BARS).
VISIBLE-P is inherited by a container's children and combined with each placement's own.
A hidden item keeps its entries and publishes no bar. HISTORY picks each container's
active child, and SUPPRESSED lists the windows marked so. Signals invalid-placements when
a rule's or a reserve's result cannot be used."
  (let ((windows '())
        (containers '())
        (nested-style (nested-style style)))
    ;; each answers (values the bar the item asks for, the bars inside it)
    (labels ((visit (allotment)
               (let ((item (allotment-item allotment)))
                 (cond ((not (container-p item))
                        (multiple-value-bind (entry bar) (window-entry allotment suppressed)
                          (push entry windows)
                          (values bar '())))
                       ((container-children item) (visit-container allotment))
                       (t (values nil '())))))
             (visit-container (allotment)
               (let ((interior (container-interior allotment history nested-style))
                     (child-bars '())
                     (inside-bars '()))
                 (push (interior-entry interior) containers)
                 (dolist (child (child-allotments allotment interior))
                   (multiple-value-bind (bar inside) (visit child)
                     (when bar (push bar child-bars))
                     (push inside inside-bars)))
                 (values (allotment-bar allotment (interior-title interior))
                         (container-bars interior (allotment-active-p allotment)
                                         (nreverse child-bars) (nreverse inside-bars))))))
      (multiple-value-bind (own inside)
          (visit (allotment item rect style :visible-p visible-p :request request
                                            :minimised-p minimised-p))
        (values (nreverse windows) (nreverse containers)
                (if own (cons own inside) inside))))))

(defun evaluate (tree area history style)
  "The plan of TREE in AREA, a rect, evaluated with STYLE: the root is laid out
in AREA inset by STYLE's padding (top right bottom left). HISTORY lists
windows, most recent first, and picks each container's active child: the caller
leaves out the suppressed ones, as SEAT-FOCUS-HISTORY does, or a minimised child is
taken for the open one. An empty
container has no container entry and its rule is not called. The plan records
its TREE, STYLE, AREA and HISTORY, with no floating list. A rule with a reserve
function lays out the content left after the reserve, which the plan's bar list
records; without one an entry's content is its exact tile. The plan's BARS are
the ones ITEM-ENTRIES publishes. Signals invalid-placements when a rule's or a
reserve's result cannot be used."
  (multiple-value-bind (windows containers bars)
      (item-entries tree (padded-area area style) t history style
                    :suppressed (suppressed-windows tree '()))
    (make-plan :windows windows
               :containers containers
               :bars bars
               :tree tree
               :floating '()
               :style style
               :area area
               :history history)))

;;; The camera: the step after evaluation

(defun moved-rect (camera rect)
  "RECT where CAMERA shows it; nil for no rect."
  (and rect (camera-rect camera rect)))

(defun moved-window-entry (camera entry)
  "ENTRY, (window . placement), with its rect where CAMERA shows it."
  (destructuring-bind (window . placed) entry
    (cons window (placement-with placed :rect (camera-rect camera (placement-rect placed))))))

(defun moved-container-entry (camera entry)
  "ENTRY, a container entry, with its rects where CAMERA shows them."
  (container-entry-with entry
                        :rect (camera-rect camera
                                           (container-entry-rect entry))
                        :content (moved-rect camera
                                             (container-entry-content entry))
                        :outline (moved-rect camera
                                             (container-entry-outline entry))))

(defun moved-bar (camera bar)
  "BAR with its bounds and its reserve where CAMERA shows them."
  (bar-with bar :bounds (camera-rect camera (bar-bounds bar))
                 :reserve (camera-rect camera (bar-reserve bar))))

(defun moved-plan (plan camera)
  "PLAN with its tiled layer where CAMERA shows it: its tiles, every container
entry, and the bars of both (PLAN-LAYER). A float and its title stay. The camera
recorded is PLAN's own, none counting as the origin, then CAMERA (CAMERA-THEN)."
  (flet ((moved (entries subject move)
           (loop for entry in entries
                 collect (if (eq :tiled (plan-layer plan (funcall subject entry)))
                             (funcall move camera entry)
                             entry))))
    (plan-with plan
               :windows (moved (plan-windows plan) #'car #'moved-window-entry)
               :containers (moved (plan-containers plan) #'container-entry-container
                                  #'moved-container-entry)
               :bars (moved (plan-bars plan) #'bar-subject #'moved-bar)
               :camera (camera-then (or (plan-camera plan) (origin-camera))
                                    camera))))

(defun frame-plan (plan offset)
  "PLAN, a target plan, drawn OFFSET whole pixels right of rest (MOVED-PLAN), so
it records the camera its tiles are seen from. PLAN itself at offset 0."
  (if (zerop offset)
      plan
      (moved-plan plan (offset-camera offset))))

(defun column-index (root window)
  "The position among ROOT's children of the column, the root's child, holding
WINDOW; nil when ROOT does not hold it."
  (position (first (last (lineage root window) 2)) (container-children root)
            :key #'child-item :test #'eq))

(defun came-from-column (root history column)
  "The column of ROOT the focus came to COLUMN from: that of the most recent
window of HISTORY in a column of ROOT's other than COLUMN; nil when there is
none."
  (loop for window in history
        for index = (column-index root window)
        when (and index (/= index column))
          return index))

(defun plan-item-rect (plan item)
  "The rect of ITEM, a window or a container, in PLAN: a window's placement rect,
else a container's entry rect; nil when PLAN has neither."
  (let ((placement (plan-placement plan item))
        (entry (plan-container-entry plan item)))
    (cond (placement (placement-rect placement))
          (entry (container-entry-rect entry)))))

(defun strip-camera (plan previous &optional follow)
  "The camera PLAN, a rule plan of a strip in canvas coordinates, is shown from,
having been shown from PREVIOUS; in the padded area, by the root's params under
the params its rule was called with. The camera follows the recent tile of PLAN's
history (CAMERA-FOLLOWING, with the root's RUN-MARGIN) and stops at the strip's
ends (CAMERA-WITHIN the RUN-EXTENT), so a strip that fits never scrolls; it is
PREVIOUS, kept within, when the tree holds no window of the history. Its
RUN-CENTRE changes that for a focused column that fits the viewport: :always
centres it (CAMERA-CENTRING); :on-overflow follows it and its neighbour on the
side the focus came from (CAME-FROM-COLUMN) as one rect when the two fit, and
centres it when they do not. A centred column may show space beyond the strip's
ends. With RUN-CENTRE-FITTING, a strip that fits is centred whatever the focus.
Otherwise FOLLOW, an item below the root whose rect fits the viewport, is
followed in place of the recent tile whatever RUN-CENTRE says (IMP-175)."
  (let* ((root (plan-tree plan))
         (params (rule-call-params root (plan-style plan)))
         (viewport (padded-area (plan-area plan) (plan-style plan)))
         (children (container-children root))
         (extent (run-extent children params viewport))
         (history (plan-history plan))
         (recent (recent-tile history root))
         (far (and follow (not (eq follow root)) (plan-item-rect plan follow))))
    (flet ((fits-p (rect) (<= (rect-width rect) (rect-width viewport)))
           (centred (rect) (camera-centring rect viewport))
           (followed (rect)
             ;; a column's or a container's rect may be fractional; the camera
             ;; is whole (DEC-218)
             (camera-within (camera-following previous (round-rect rect) viewport
                                              (run-margin params))
                            extent viewport)))
      (cond
        ((and (run-centre-fitting params) (fits-p extent)) (centred extent))
        ((and far (fits-p far)) (followed far))
        (t
         (let* ((focused (and recent (column-index root recent)))
                (columns (run-columns children params viewport))
                (column (and focused (nth focused columns)))
                (from (and focused (came-from-column root history focused)))
                (tile (and recent (placement-rect (plan-placement plan recent)))))
           (cond ((null column) (camera-within previous extent viewport))
                 ((not (fits-p column)) (followed tile))
                 ((eq :always (run-centre params)) (centred column))
                 ((and from (eq :on-overflow (run-centre params)))
                  (let ((pair (rect-union column
                                          (nth (if (< from focused) (1- focused) (1+ focused))
                                               columns))))
                    (if (fits-p pair) (followed pair) (centred column))))
                 (t (followed tile)))))))))

(defun show-camera (plan previous &optional follow)
  "PLAN, a rule plan in canvas coordinates, with its tiles and container
entries moved by its camera, and the camera and FOLLOW recorded. On a root whose
rule is root-only, a strip, the camera is its STRIP-CAMERA from PREVIOUS,
following FOLLOW. On any other root it is the origin camera, and no entry moves."
  (plan-with (if (rule-root-only-p (container-rule (plan-tree plan)))
                 (moved-plan plan (strip-camera plan previous follow))
                 (plan-with plan :camera (origin-camera)))
             :follow follow))

;;; Floating: a box placed as a tile

(define-condition unsendable-float (error)
  ((window :initarg :window :reader unsendable-float-window))
  (:report (lambda (condition stream)
             (format stream "The floating tile of ~S cannot be sent to river."
                     (unsendable-float-window condition))))
  (:documentation "A float's tile is outside river's signed 32-bit range."))

(defun offset-tile (tile style)
  "TILE moved by STYLE's float offset."
  (destructuring-bind (dx dy) (style-float-offset style)
    (rect-moved tile dx dy)))

(defun box-of-placement (placement area style &key (visible t) (offset t))
  "PLACEMENT's tile as a box of fractions of the padded AREA under STYLE:
LEAF-OUTSET of its rect, moved by STYLE's float offset when OFFSET. NIL when
PLACEMENT is nil, VISIBLE and it is hidden, its rect has no area, or the padded
area is empty."
  (and placement
       (or (not visible) (placement-visible-p placement))
       (has-area-p (placement-rect placement))
       (box-of-tile (let ((tile (leaf-outset (placement-rect placement) style)))
                      (if offset (offset-tile tile style) tile))
                    area style)))

(defun lifted-box (placement area style)
  "The first box of a window floating with PLACEMENT in AREA under STYLE:
BOX-OF-PLACEMENT of it, moved by STYLE's float offset. NIL when no box can be
made: no placement, one not visible or without area, or as BOX-OF-TILE answers."
  (box-of-placement placement area style))

(defun tile-box (tile area style)
  "The first box of what floats out of TILE in AREA under STYLE: TILE moved by
STYLE's float offset and read as BOX-OF-TILE reads it. NIL when the padded area
has no width or height, which no fraction could be taken of. The box is as
computed, so a tile at the area's edge overhangs, as the placement clamp expects."
  (box-of-tile (offset-tile tile style) area style))

(defun lifted-item-box (plan item)
  "The first box of ITEM, a window or a container, floating out of PLAN's tiles: a
container's own tile moved as TILE-BOX moves it, unless it is folded or the tile is all
gap; else LIFTED-BOX of its LIFT-PLACEMENT. In the FLOATING-STYLE, so it keeps its size and
the tile's gap stays behind. NIL when no box can be made."
  (let* ((entry (and (container-p item) (plan-container-entry plan item)))
         (area (plan-area plan))
         (style (floating-style (plan-style plan)))
         (tile (and entry (leaf-outset (inset-tile (container-entry-rect entry)
                                                   (plan-style plan))
                                       style))))
    (if (and entry (has-area-p (container-entry-content entry)) (has-area-p tile))
        (tile-box tile area style)
        (lifted-box (lift-placement plan item) area style))))

(defun lifted-run-box (plan items)
  "The first box of ITEMS, siblings in PLAN's tiles, floating as one: round the
LIFTED-ITEM-BOX of each, and no larger than the area, which a strip's columns can pass.
NIL when one has none."
  (flet ((fitted (start extent)
           (if (> extent 1) (list 0 1) (list start extent))))
    (let ((boxes (mapcar (lambda (item) (lifted-item-box plan item)) items)))
      (when (every #'identity boxes)
        (let ((box (reduce #'rect-union boxes)))
          (destructuring-bind ((x width) (y height))
              (list (fitted (rect-x box) (rect-width box))
                    (fitted (rect-y box) (rect-height box)))
            (rect x y width height)))))))

(defun floated-box (plan items remembered)
  "The box ITEMS, siblings in PLAN's tiles, take when they float there as one:
REMEMBERED when ITEMS is a sole window and REMEMBERED is non-NIL, else
LIFTED-RUN-BOX of PLAN for ITEMS. NIL when none can be made; PLAN is not read
when REMEMBERED answers."
  (if (and remembered (null (rest items)) (not (container-p (first items))))
      remembered
      (lifted-run-box plan items)))

(defun lift-placement (plan window)
  "The placement WINDOW, an item, lifts from when it floats out of PLAN's tiles, shown
there or not: its own when that has area, else, as for a folded window, that of
the first window shown in the nearest container holding one, itself included. Nil when
there is none."
  (flet ((placed (window)
           (let ((placement (plan-placement plan window)))
             (and placement
                  (has-area-p (placement-rect placement))
                  placement))))
    (let ((own (placed window)))
      (if own
          (placement-with own :visible-p t)
          (loop for container in (remove-if-not #'container-p
                                                (lineage (plan-tree plan) window))
                thereis (loop for other in (tree-windows container)
                              for placement = (placed other)
                              when (and placement (placement-visible-p placement))
                                return placement))))))

(defun clamped-tile (tile area style)
  "TILE, a float's tile in AREA with STYLE, moved so that its placement keeps
STYLE's float margin inside AREA: the clamp only moves it, never resizes it."
  (multiple-value-bind (dx dy)
      (clamp-offset (multiple-value-call #'inset-rect tile (leaf-insets style))
                    area (style-float-margin style))
    (rect-moved tile dx dy)))

(defun floating-tile (box area style)
  "The tile of BOX, a rect of fractions, in AREA with STYLE: BOX scaled onto the
padded area, rounded, then clamped to keep STYLE's float margin inside AREA.
Integer for an integer AREA. BOX is not modified."
  (clamped-tile (round-rect (scale-rect box (padded-area area style))) area style))

(defun box-of-tile (tile area style)
  "TILE read back as a box of fractions of the padded AREA it is shown in: what
every edit of a float's box returns, a move and a resize alike. NIL when the
padded area has no width or height, which no fraction could be taken of."
  (let ((padded (and area (padded-area area style))))
    (and padded (has-area-p padded) (rect-fraction tile padded))))

(defun moved-box (box area style dx dy)
  "The box a float lands in when the pointer moved its tile from BOX's by DX and
DY: the tile, moved and clamped as AREA and STYLE display it, read back as
fractions of the padded area. Its size is unchanged, and a move the clamp held
back leaves the box where the float was shown. A motion of nothing answers BOX
itself, neither rounded nor clamped."
  (if (and (zerop dx) (zerop dy))
      box
      (box-of-tile (clamped-tile (rect-moved (floating-tile box area style) dx dy)
                                 area style)
                   area style)))

(defparameter +no-least+ (rect 0 0 0 0)
  "The least extent of a client that has hinted none: what every function that
takes a LEAST reads until a window hands it something (IMP-091).")

(defparameter +float-min-side+ 100
  "The least extent, in pixels, that a float's window keeps on each axis: a
window sized to nothing can hold the focus while nothing of it shows (RSK-001).
A placeholder, deliberately generous, for the least extent a client will take:
where a client has not said, or says nothing on an axis, a float stops well short
of no window there rather than at the size one client happens to be drawn at.
The size a client reports is not a floor to hold it to: it is whatever the
client last committed, so a pane popped to floating at near fullscreen would pin
the floor there. The least a client will take of its own arrives in
river_window_v1's dimensions_hint (IMP-091).")

(defun float-min-tile (style &optional (least +no-least+))
  "The least extent, in pixels, of a float's tile on each axis under STYLE, as
(values width height): the leaf insets the tile spends on the gap and the
reserved ring, plus the window's floor, LEAST being the least extent that
window's client will take -- 0 on an axis it has no preference on. Where LEAST
gives nothing on an axis, or less than +FLOAT-MIN-SIDE+, that placeholder stands
there: a window narrower than the ring around it is not one to show. The tile is
the outer box a resize moves, so this, and not the floor alone, is what it keeps."
  (let ((tile (leaf-outset (rect 0 0 (max +float-min-side+ (rect-width least))
                                  (max +float-min-side+ (rect-height least)))
                           style)))
    (values (rect-width tile) (rect-height tile))))

(defun float-room (area style &optional (least +no-least+))
  "The rect a float's edges are held inside when it is resized under STYLE: AREA
inset by STYLE's float margin, that margin capped on each axis so an AREA too
small for it still leaves room for a tile at its least extent (FLOAT-MIN-TILE,
LEAST that window's own)."
  (multiple-value-bind (least-width least-height) (float-min-tile style least)
    (flet ((capped (extent least)
             (max 0 (min (style-float-margin style)
                         (floor (- extent least) 2)))))
      (let ((x (capped (rect-width area) least-width))
            (y (capped (rect-height area) least-height)))
        (inset-rect area y x y x)))))

(defun resized-tile (tile area style edges dx dy &optional (least +no-least+))
  "TILE, a float's tile in AREA with STYLE, with each edge in EDGES moved by the
total motion DX DY: a moved edge stops where FLOAT-ROOM does, and no side the
motion shortens falls below FLOAT-MIN-TILE, so the side keeps a window -- LEAST
being the least extent that window's client will take. An edge not in EDGES stays
where it is, so the side opposite a dragged one never moves, and a motion of
nothing changes nothing."
  (if (and (zerop dx) (zerop dy))
      tile
      (multiple-value-bind (least-width least-height) (float-min-tile style least)
        (let* ((room (float-room area style least))
               (x0 (rect-x tile))
               (y0 (rect-y tile))
               (x1 (+ x0 (rect-width tile)))
               (y1 (+ y0 (rect-height tile))))
          (when (member :left edges)
            (setf x0 (min (max (+ x0 dx) (rect-x room))
                          (max x0 (- x1 least-width)))))
          (when (member :right edges)
            (setf x1 (max (min (+ x1 dx) (+ (rect-x room) (rect-width room)))
                          (min x1 (+ x0 least-width)))))
          (when (member :top edges)
            (setf y0 (min (max (+ y0 dy) (rect-y room))
                          (max y0 (- y1 least-height)))))
          (when (member :bottom edges)
            (setf y1 (max (min (+ y1 dy) (+ (rect-y room) (rect-height room)))
                          (min y1 (+ y0 least-height)))))
          (rect x0 y0 (- x1 x0) (- y1 y0))))))

(defun resized-box (box area style edges dx dy &optional (least +no-least+))
  "The box a float lands in when the pointer moved the edges EDGES of its tile
from BOX's by DX and DY, as MOVED-BOX reads a move back: the tile AREA and STYLE
display, resized by RESIZED-TILE -- LEAST being the least extent that window's
client will take -- as fractions of the padded area."
  (box-of-tile (resized-tile (floating-tile box area style)
                             area style edges dx dy least)
               area style))

(defun side-extent (tile side)
  "The length of TILE along SIDE's axis: its width for :left and :right, its
height for :top and :bottom."
  (ecase side
    ((:left :right) (rect-width tile))
    ((:top :bottom) (rect-height tile))))

(defun side-offset (side extent share)
  "The motion, as (values DX DY), that moves towards SIDE by SHARE of EXTENT: the
side of a rect whose length is EXTENT, rounded, positive out that way."
  (let ((delta (round (* share extent))))
    (ecase side
      (:left (values (- delta) 0))
      (:right (values delta 0))
      (:top (values 0 (- delta)))
      (:bottom (values 0 delta)))))

(defun stretched-box (box area style edge share &optional (least +no-least+))
  "The box a float lands in when EDGE of its tile, from BOX's, moves out by SHARE
of that tile's own extent on the edge's axis: positive grows the float, and the
edge opposite stays where it is. The key twin of RESIZED-BOX, sharing its geometry
and its LEAST -- the least extent that window's client will take."
  (let ((tile (floating-tile box area style)))
    (multiple-value-bind (dx dy)
        (side-offset edge (side-extent tile edge) share)
      (box-of-tile (resized-tile tile area style (list edge) dx dy least)
                   area style))))

(defun nudged-box (box area style side share)
  "The box a float lands in when it is moved towards SIDE by SHARE of its own
extent on that axis: the move twin of STRETCHED-BOX, a float having no
container whose extent a step could be a share of. The tile keeps its size, and
a step the position clamp holds back moves nothing."
  (let ((tile (floating-tile box area style)))
    (multiple-value-bind (dx dy)
        (side-offset side (side-extent tile side) share)
      (moved-box box area style dx dy))))

(defun floating-order (floating positions)
  "FLOATING, a floating list, bottom to top: by focus recency in POSITIONS
\(HISTORY-POSITIONS), least recent first, a container by its most recent window;
never-focused entries first in stored order; the sort stable. A new list; FLOATING is
unchanged."
  (stable-sort (copy-list floating) #'>
               :key (lambda (entry)
                      (or (and positions
                               (held-position (child-item entry) positions))
                          most-positive-fixnum))))

(defun stacked-above (stacking above)
  "STACKING, windows most recent first, with each WINDOW it holds of ABOVE, a list of
\(WINDOW . OTHERS), just before the first of its OTHERS there unless it is before them
already. One may be among the OTHERS of the next, but no two among each other's."
  (loop repeat (length above) ; a round settles every window above the settled ones
        do (loop for (window . others) in above
                 for start = (position-if (lambda (other) (member other others)) stacking)
                 for from = (position window stacking)
                 when (and start from (< start from))
                   do (setf stacking (append (subseq stacking 0 start)
                                             (list window)
                                             (remove window (nthcdr start stacking))))))
  stacking)

(defun tile-under-title (tile title style)
  "TILE, a float's, grown upwards to hold TITLE, a title request or nil, as well:
the title carved from it leaves the client where TILE alone places it under
STYLE, and takes the place of the top inner border."
  (if title
      (inset-rect tile (- (inner-border-width style) (bar-request-height title))
                  0 0 0)
      tile))

(defun shaded-tile (tile style)
  "The tile whose box is the place a title has in TILE, a float's, under STYLE:
where the float's bar lies while it is minimised."
  (box-outset (top-of-box (inset-tile tile style) (style-bar-height style)) style))

(defun shown-float (child area style dialogs)
  "The tile CHILD, a float, is shown in, in AREA under STYLE, the FLOATING-STYLE, and the
title it wears or NIL, as (values tile title): FLOATING-TILE of its box, grown to hold
the title (TILE-UNDER-TITLE), or the folded strip of a minimised one (SHADED-TILE). One of
DIALOGS wears a title only under STYLE's :dialog-title-bars."
  (let* ((item (child-item child))
         (bare (floating-tile (child-box child) area style))
         (title (and (or (style-dialog-title-bars style) (not (member item dialogs)))
                     (ordinary-title-request item (placement bare) t nil style)))
         (open (tile-under-title bare title style)))
    (values (if (minimised-p child) (shaded-tile open style) open)
            title)))

;;; Where a float that opens from another float goes (IMP-204)

(defun rect-within-p (rect area)
  "True when no part of RECT lies outside AREA."
  (equalp area (rect-union rect area)))

(defun rects-apart-p (a b gap)
  "True when A and B are at least GAP apart on one axis."
  (flet ((apart-p (start extent other-start other-extent)
           (or (<= (+ start extent gap) other-start)
               (<= (+ other-start other-extent gap) start))))
    (or (apart-p (rect-x a) (rect-width a) (rect-x b) (rect-width b))
        (apart-p (rect-y a) (rect-height a) (rect-y b) (rect-height b)))))

(defun rects-beside (rect width height gap)
  "The rects of WIDTH by HEIGHT that lie GAP from RECT, aligned with its left or top
edge: right of it, below, left and above."
  (let ((x (rect-x rect))
        (y (rect-y rect)))
    (list (rect (+ x (rect-width rect) gap) y width height)
          (rect x (+ y (rect-height rect) gap) width height)
          (rect (- x gap width) y width height)
          (rect x (- y gap height) width height))))

(defun stepped-rect (rect step taken-p within-p)
  "RECT moved by the fewest STEPs in both x and y that leave it not TAKEN-P: down and
right while it is WITHIN-P, then up and left. NIL when there are none."
  (loop for each in (list step (- step))
        thereis (loop for moved = (rect-moved rect each each)
                        then (rect-moved moved each each)
                      while (funcall within-p moved)
                      unless (funcall taken-p moved) return moved)))

(defun opened-float-box (entry floating area style gap
                         &key (size (child-box entry)) dialogs)
  "The box of a window that opens as a float from ENTRY, one of FLOATING, a floating
list, in AREA under STYLE, the context's own: as large as SIZE, a box, and at the first of
RECTS-BESIDE ENTRY that is in the padded area and GAP clear of every float. With
none, a STEPPED-RECT from ENTRY by STYLE's bar height, titles or not, to a corner no float
has: in the padded area, else wherever CLAMPED-TILE would not move it. A title counts as
part of its float, one of DIALOGS having its own rule for that (SHOWN-FLOAT). SIZE itself when there is no area to measure in."
  (let* ((style (floating-style style))
         (padded (and area (padded-area area style))))
    (if (and padded (has-area-p padded))
        (let* ((shown (mapcar (lambda (child) (shown-float child area style dialogs))
                              floating))
               (from (shown-float entry area style dialogs))
               ;; the new window's, so ENTRY's as if it were no dialog
               (title-height (- (rect-y (floating-tile (child-box entry) area style))
                                (rect-y (shown-float entry area style '()))))
               (tile (floating-tile size area style))
               (width (rect-width tile))
               (height (+ (rect-height tile) title-height))
               (start (rect (rect-x from) (rect-y from) width height))
               (step (max 1 (style-bar-height style))))
          (labels ((bare (rect) (inset-rect rect title-height 0 0 0))
                   (inside-p (rect) (rect-within-p rect padded))
                   (clear-p (rect)
                     (every (lambda (other) (rects-apart-p rect other gap)) shown))
                   (unclamped-p (rect)
                     (equalp (bare rect) (clamped-tile (bare rect) area style)))
                   (taken-p (rect)
                     (some (lambda (other)
                             (and (= (rect-x rect) (rect-x other))
                                  (= (rect-y rect) (rect-y other))))
                           shown)))
            (box-of-tile
             (bare (or (find-if (lambda (rect) (and (inside-p rect) (clear-p rect)))
                                (rects-beside from width height gap))
                       (stepped-rect start step #'taken-p #'inside-p)
                       (stepped-rect start step #'taken-p #'unclamped-p)
                       (rect-moved start step step)))
             area style)))
        size)))

;;; Where a dialog opens (IMP-260)

(defun client-size-box (width height area style)
  "The box, at the origin, of a float whose client is WIDTH by HEIGHT in AREA under STYLE, the
context's own, its frame added: at most as large as the padded area. NIL when there is no
area to measure in."
  (let* ((style (floating-style style))
         (padded (and area (padded-area area style)))
         (tile (leaf-outset (rect 0 0 width height) style)))
    (and padded
         (box-of-tile (rect (rect-x padded) (rect-y padded)
                            (min (rect-width tile) (rect-width padded))
                            (min (rect-height tile) (rect-height padded)))
                      area style))))

(defun centred-float-box (size around area style &optional (least +no-least+))
  "The box of a float as large as SIZE, a box, but no smaller than its client takes, LEAST
\(FLOAT-MIN-TILE), in AREA under STYLE, the context's own: centred on AROUND, a rect, or on
the padded area for NIL, then moved inside the padded area as far as it fits. A title is not
counted. SIZE itself when there is no area to measure in."
  (let* ((style (floating-style style))
         (padded (and area (padded-area area style))))
    (if (and padded (has-area-p padded))
        (multiple-value-bind (least-width least-height) (float-min-tile style least)
          (let* ((tile (floating-tile size area style))
                 (width (max least-width (rect-width tile)))
                 (height (max least-height (rect-height tile)))
                 (around (or around padded))
                 (centred (rect (+ (rect-x around) (floor (- (rect-width around) width) 2))
                                (+ (rect-y around) (floor (- (rect-height around) height) 2))
                                width height)))
            (multiple-value-bind (dx dy) (clamp-offset centred padded (max width height))
              (box-of-tile (rect-moved centred dx dy) area style))))
        size)))

(defun show-floating (plan floating stacking &optional dialogs)
  "PLAN with the entries of each float of FLOATING, a floating list,
appended after the tiles, bottom to top in the FLOATING-ORDER of STACKING,
windows most recent first, and both recorded, as are DIALOGS. A window gives one window entry, and a
container what ITEM-ENTRIES gives for it, its active children by PLAN's history. Each float is placed by
FLOATING-TILE in PLAN's area with the FLOATING-STYLE of PLAN's, always visible. Under the
style's :title-bars each wears a title above that tile's box, one of DIALOGS by a rule
of its own (SHOWN-FLOAT), published after PLAN's bars: the title moves no float, so it can lie off the screen. A minimised
float, a container whole, is a folded strip where its title would be, at the top of its box without
titles (SHADED-TILE); its box is recorded as it was. Signals unsendable-float when
a float's tile, title included, cannot be sent. An empty FLOATING changes no
entry."
  (let ((style (floating-style (plan-style plan)))
        (suppressed (suppressed-windows (plan-tree plan) floating))
        (windows '())
        (containers '())
        (bars '()))
    (loop for child in (floating-order floating (history-positions stacking))
          for item = (child-item child)
          for shaded-p = (minimised-p child)
          for (tile title) = (multiple-value-list
                              (shown-float child (plan-area plan) style dialogs))
          do (unless (sendable-rect-p tile)
               (error 'unsendable-float :window (first (item-windows item))))
             (multiple-value-bind (window-entries container-entries item-bars)
                 (item-entries item tile t (plan-history plan) style
                               :request (if shaded-p (folded-request) title)
                               :minimised-p shaded-p
                               :suppressed suppressed)
               (push window-entries windows)
               (push container-entries containers)
               (push item-bars bars)))
    (flet ((after (entries added)
             (append entries (apply #'append (reverse added)))))
      (plan-with plan :windows (after (plan-windows plan) windows)
                 :containers (after (plan-containers plan) containers)
                 :bars (after (plan-bars plan) bars)
                 :floating floating
                 :stacking stacking
                 :dialogs dialogs))))

(defun evaluate-shown (inputs)
  "The rule plan of INPUTS, a PLAN-INPUTS, whose zoom is not read: SHOW-FLOATING of
SHOW-CAMERA of EVALUATE."
  (show-floating (show-camera (evaluate (plan-inputs-tree inputs)
                                        (plan-inputs-area inputs)
                                        (plan-inputs-history inputs)
                                        (plan-inputs-style inputs))
                              (plan-inputs-camera inputs)
                              (plan-inputs-follow inputs))
                 (plan-inputs-floating inputs)
                 (plan-inputs-stacking inputs)
                 (plan-inputs-dialogs inputs)))

(defun plan-placement (plan window)
  "The placement of WINDOW in PLAN, or nil."
  (cdr (assoc window (plan-windows plan) :test #'eq)))

(defun plan-layer (plan window)
  "WINDOW's layer in PLAN: :floating when PLAN's floating list
holds it, and :tiled otherwise, as for a container: the layer of a bar is its
subject's."
  (window-layer (plan-floating plan) window))

(defun plan-box (plan window)
  "The box WINDOW floats in PLAN at, a rect of fractions, or NIL when PLAN does
not float it."
  (floating-window-box (plan-floating plan) window))

(defun plan-holding-tree (plan item)
  "The tree of PLAN that holds ITEM, a window or a container: its float's item when
it floats, else PLAN's tree (HOLDING-TREE)."
  (holding-tree (plan-tree plan) (plan-floating plan) item))

(defun placement-tile-box (plan window)
  "The box WINDOW occupies in PLAN as a plain float keeps it: LEAF-OUTSET of its
placement rect, as fractions of PLAN's padded area under its floating style. It
takes no float offset, because the window keeps its geometry. NIL when PLAN does
not place WINDOW with area, or its padded area is empty."
  (box-of-placement (plan-placement plan window)
                    (plan-area plan)
                    (floating-style (plan-style plan))
                    :visible nil :offset nil))

(defun plan-container-entry (plan container)
  "The container entry of CONTAINER in PLAN, or nil."
  (find container (plan-containers plan) :key #'container-entry-container :test #'eq))

(defun plan-setting-current-p (plan floating area style)
  "True when PLAN was evaluated in AREA with STYLE and shown with the floating list
FLOATING: PLAN-STYLE is EQ STYLE, PLAN-AREA is EQUALP AREA, and PLAN-FLOATING holds
the same children as FLOATING (SAME-MEMBERS-P), their boxes with them."
  (and (eq (plan-style plan) style)
       (equalp (plan-area plan) area)
       (same-members-p (plan-floating plan) floating)))

(defun plan-current-p (plan inputs)
  "True when PLAN was evaluated and shown from INPUTS, a PLAN-INPUTS, whose zoom is
not compared: its setting is theirs (PLAN-SETTING-CURRENT-P), PLAN-TREE is EQ their
tree, PLAN-HISTORY, PLAN-STACKING and PLAN-DIALOGS are EQUAL to theirs,
PLAN-CAMERA is EQUALP their camera, and PLAN-FOLLOW is EQ the item they follow.
Neither classifications nor subject styles are compared: they change colours
only, so they are no geometry input."
  (and (plan-setting-current-p plan
                               (plan-inputs-floating inputs)
                               (plan-inputs-area inputs)
                               (plan-inputs-style inputs))
       (eq (plan-tree plan) (plan-inputs-tree inputs))
       (equal (plan-history plan) (plan-inputs-history inputs))
       (equal (plan-stacking plan) (plan-inputs-stacking inputs))
       (equal (plan-dialogs plan) (plan-inputs-dialogs inputs))
       (equalp (plan-camera plan) (plan-inputs-camera inputs))
       (eq (plan-follow plan) (plan-inputs-follow inputs))))

;;; Tiles: what the pointer reads

(defun plan-tiles (plan)
  "The tiles of PLAN: a list of (window rect visible-p), one per window entry,
in plan order. A tile is the window's placement rect, hidden
entries included; visible-p is the placement's. The rects are the plan's own,
already global logical coordinates."
  (loop for (window . placed) in (plan-windows plan)
        collect (list window (placement-rect placed)
                      (placement-visible-p placed))))

(defun hit-rect (rect style)
  "The rect a window drawn at RECT under STYLE is hit in: RECT grown by the rings
STYLE draws around it, reserved or not, or RECT itself under no style. The space
between it and its tile's edge is drawn by nothing, and hits nothing."
  (let ((ring (if style (rings-width style) 0)))
    (if (zerop ring)
        rect
        (grown-rect rect ring))))

;; chrome.lisp and display.lisp, compiled after this file, own the frame, bar and
;; layer readers used here; declare them so the forward calls compile without a
;; warning.
(declaim (ftype (function (t) list) placed-bars)
         (ftype (function (t t) t) layer-plan)
         (ftype (function (t t) list) plan-item-frames))

(defun plan-hit-rects (plan)
  "The rects HIT-TILE hits PLAN's items in, in plan order: (window rect) for each
visible window and each float that shows by its bar alone, as a shaded one does,
rect being the window's shown frame (PLAN-ITEM-FRAMES), the bar there, grown by
the rings STYLE draws around it (HIT-RECT)."
  (let ((style (plan-style plan)))
    (loop for (window frame nil visible-p) in (plan-item-frames
                                               plan (placed-bars plan))
          when (or visible-p (eq :floating (plan-layer plan window)))
            collect (list window (hit-rect frame style)))))

(defun hit-tile (plan point)
  "The window under POINT, (x . y), in PLAN, or nil: the float, shaded or not, whose
HIT-RECT holds POINT that is last in plan order, the topmost; else, of the
shown tiles holding POINT, the focused window of PLAN's own history, then the
earlier in plan order. A window is hit in its shown frame (see
PLAN-ITEM-FRAMES: its title or shared tab bar included) grown by the rings drawn
around it, so that a press on a window's own border or title is a press on the
window. A tile's folded strip has its own activation path. A client larger than its
placement is clipped to it, and river's hit test follows the clip (QUE-011), so
the part clipped away takes no press. Never on a shadow, which lies outside.
Hidden entries never hit."
  (let ((focused (first (plan-history plan)))
        (floats '())                   ; reversed: the first is the topmost
        (tiles '()))                   ; reversed: the first is the earliest
    (loop for (window drawn) in (plan-hit-rects plan)
          when (rect-holds-point-p drawn point)
            do (if (eq :floating (plan-layer plan window))
                   (push window floats)
                   (push window tiles)))
    (or (first floats)
        (let ((tiles (nreverse tiles)))
          (if (member focused tiles :test #'eq) focused (first tiles))))))

;;; The shown plan

;;; The shown plan: bars under a zoom

(defun title-bars (plan)
  "PLAN's title bars, in publication order: a rule's or the style's title for a
leaf or a container. A shared tab row and a folded strip are not titles."
  (remove-if-not (lambda (bar) (eq :title (bar-kind bar))) (plan-bars plan)))

(defun bar-holds-p (bar item)
  "Whether BAR's subject is ITEM or holds it at any depth: the one relation a
bar gives way to, in rings and in bars alike (DEC-233)."
  (let ((subject (bar-subject bar)))
    (or (eq subject item) (inside-p item subject))))

(defun maximised-title (plan window)
  "The bar of PLAN whose title a maximised WINDOW takes its height from: the
window's own title when it has one, else the innermost group title that
represents it (the last in publication order, which runs outermost first), and
NIL when no title represents it -- a shared tab row alone included."
  (let ((titles (title-bars plan)))
    (or (find window titles :key #'bar-subject :test #'eq)
        (car (last (remove-if-not (lambda (bar) (bar-holds-p bar window))
                                  titles))))))

(defun maximised-title-height (title tile)
  "The height a maximised title TITLE takes from TILE: its own reserve's height,
but no more than TILE less one client row."
  (min (rect-height (bar-reserve title)) (max 0 (1- (rect-height tile)))))

(defun maximised-title-bar (window title tile style)
  "The title bar WINDOW shows when maximised in TILE under STYLE: as high as
TITLE is, at the top of TILE's inset box, and for the window itself
rather than for the group whose title gave the height. Its bounds are the inset
box the bar and client share. NIL when no bar would paint."
  (let* ((box (inset-tile tile style))
         (reserve (top-of-box box (maximised-title-height title box))))
    (when (has-area-p reserve)
      (bar :title window box reserve nil))))

(defun zoom-placement (zoom padded-rect output-rect style bar)
  "The placement of a window showing ZOOM: the whole OUTPUT-RECT when
:fullscreen, else PADDED-RECT below BAR's reserve -- the maximised tile with its
title carved -- through the leaf step with STYLE, so a maximised window covers
any reserve. A title follows the bar rule: the client is the inset box below
the bar, flush with it and inset on its other sides."
  (if (eq zoom :fullscreen)
      (placement output-rect)
      (if bar
          (let ((border (inner-border-width style))
                (height (rect-height (bar-reserve bar))))
            (placement (inset-rect (inset-tile padded-rect style)
                                   height border border border)))
          (leaf-placement padded-rect t style))))

(defun zoom-hides-p (zoom subject-layer layer)
  "True for every entry of LAYER under a :fullscreen ZOOM, and for LAYER EQUAL
to SUBJECT-LAYER, the layer of the zoom's own window, under a :maximized one.
The zoom's subject is placed by the caller before this is asked. A container entry is
of its container's layer, and a bar is of its subject's."
  (or (eq zoom :fullscreen) (eq layer subject-layer)))

(defun subject-tile (plan)
  "The tiles' subject in PLAN, as a window: the most recent window of its
history that PLAN shows and that is a tile, else its tree's active leaf; nil
when PLAN has no tile. A float is not in the tree, so it is never the tiles'
subject."
  (or (recent-entry-window plan
                           (lambda (window)
                             (tree-child (plan-tree plan) window)))
      (let ((child (active-leaf (plan-tree plan) plan)))
        (and child (child-item child)))))

(defun show-subject-zoom (plan window zoom output-rect)
  "PLAN with WINDOW's ZOOM applied: WINDOW placed by it, every entry ZOOM hides
hidden, a maximised WINDOW's title bar published, and (WINDOW . ZOOM) recorded in
PLAN-ZOOMS after the zooms already there. OUTPUT-RECT is the whole output.

A zoom hides by layer. A maximised tile hides the other tiles, their container
entries and bars; every float keeps its bars and the placement the rule
plan gave it. A maximised window of a float hides the rest of the floats, and
keeps every tile entry, container entry and bar of the tiles. Either shows one
title for the window, carved from the padded maximised tile, when a title
represented it before (MAXIMISED-TITLE). A fullscreen window, of either layer,
hides every other entry, every container entry and every bar."
  (let* ((style (plan-style plan))
         (layer (plan-layer plan window))
         (maximised (eq zoom :maximized))
         (padded (and maximised (padded-area (plan-area plan) style)))
         (title (and maximised (maximised-title plan window)))
         (bar (and title (maximised-title-bar window title padded style))))
    (plan-with plan
               :windows (loop for (entry-window . placed)
                                 in (plan-windows plan)
                               collect (cons entry-window
                                             (cond ((eq entry-window window)
                                                    (zoom-placement
                                                     zoom padded output-rect
                                                     style bar))
                                                   ((zoom-hides-p
                                                     zoom layer
                                                     (plan-layer plan entry-window))
                                                    (hidden-placement placed))
                                                   (t placed))))
               :containers (loop for entry in (plan-containers plan)
                                 for container = (container-entry-container entry)
                                 collect (if (zoom-hides-p zoom layer
                                                           (plan-layer plan container))
                                             (hidden-entry entry)
                                             entry))
               :bars (append (and bar (list bar))
                             (remove-if (lambda (bar)
                                          (zoom-hides-p
                                           zoom layer
                                           (plan-layer plan (bar-subject bar))))
                                        (plan-bars plan)))
               :zooms (append (plan-zooms plan) (list (cons window zoom))))))

(defun zoom-subjects (plan requested-p)
  "The zooms PLAN shows, ((window . zoom) ...), the tiles' first; REQUESTED-P
answers whether a window's client requests a zoom. The zoom starts from the
plan's active occurrence, a tile or a float, which shows the zoom it resolves
to (OCCURRENCE-ZOOM). One more zoom persists: while the active occurrence is a
float showing no zoom or a maximised one, the tiles' subject (SUBJECT-TILE)
shows the maximised zoom it resolves to, whatever its fullscreen says. No other
zoom persists: a maximised float or a fullscreen window shows its zoom only
while it is the active occurrence."
  (let* ((child (active-occurrence plan))
         (window (and child (child-item child)))
         (zoom (and window (occurrence-zoom window (child-marks child)
                                            requested-p)))
         (tile (and window
                    (eq :floating (plan-layer plan window))
                    (not (eq zoom :fullscreen))
                    (subject-tile plan)))
         (tile-zoom (and tile
                         (tile-maximised-zoom
                          tile (child-marks (tree-child (plan-tree plan) tile))
                          requested-p))))
    (append (and tile-zoom (list (cons tile tile-zoom)))
            (and zoom (list (cons window zoom))))))

(defun show-zoom (plan requested-p output-rect &optional (owns-p (constantly t)))
  "PLAN, a rule plan, with each of its ZOOM-SUBJECTS applied in turn by
SHOW-SUBJECT-ZOOM: PLAN itself when it shows none. REQUESTED-P answers whether
a window's client requests a zoom; OUTPUT-RECT is the whole output. OWNS-P
answers whether a window is one the cell's tiers own: a subject it does not
own shows no zoom, while the plan's other subject still does. Applying a
float's zoom after the tile's keeps the tiles, containers and bars as the
tile's zoom left them."
  (reduce (lambda (shown subject)
            (show-subject-zoom shown (car subject) (cdr subject) output-rect))
          (remove-if-not (lambda (subject) (funcall owns-p (car subject)))
                         (zoom-subjects plan requested-p))
          :initial-value plan))

;;; Subject styles: the colours classifications give a plan's windows and the
;;; containers above them

(defun entry-matches-p (entry record)
  "True when RECORD, ((name . value) ...), has ENTRY's name and value."
  (destructuring-bind (name value) (first entry)
    (member (cons name value) record :test #'equal)))

(defun entry-rises-p (entry)
  "True when the :classified ENTRY reaches the containers above a window."
  (getf (rest entry) :rises))

(defun taken-entries (plan entries classifications)
  "((subject . entries) ...) for each window PLAN places that matches some of
ENTRIES by its record in CLASSIFICATIONS, and each container above one that
matches an entry that rises. A subject's entries are in no order."
  (let ((taken '()))
    (flet ((take (subject matched)
             (dolist (entry matched)
               (pushnew entry (alexandria:assoc-value taken subject)))))
      (loop for (window) in (plan-windows plan)
            for record = (cdr (assoc window classifications :test #'eq))
            for matched = (remove-if-not (lambda (entry) (entry-matches-p entry record))
                                         entries)
            for rising = (remove-if-not #'entry-rises-p matched)
            do (take window matched)
               (when rising
                 (dolist (container (rest (lineage (plan-holding-tree plan window) window)))
                   (take container rising)))))
    taken))

(defun subject-styles (plan entries classifications)
  "PLAN's SUBJECT-STYLES for ENTRIES, its style's :classified, and
CLASSIFICATIONS. Each subject takes its entries once each, in the order of
ENTRIES, whatever order its windows come in."
  (let ((style (plan-style plan)))
    (loop for (subject . taken) in (taken-entries plan entries classifications)
          for merged = (merged-classified-changes
                        (loop for entry in entries
                              when (member entry taken) collect (rest entry)))
          for changes = (classified-settings
                         (if (container-p subject) (pair-changes merged) merged)
                         style)
          when changes
            collect (list* subject (apply #'style-with style changes) changes))))

(defun classified-plan (plan classifications)
  "PLAN with CLASSIFICATIONS and the subject styles they give it under its
style's :classified entries. PLAN itself with no classifications."
  (if classifications
      (let ((entries (style-classified (plan-style plan))))
        (plan-with plan
                   :classifications classifications
                   :subject-styles (and entries
                                        (subject-styles plan entries classifications))))
      plan))

(defun subject-style (plan subject)
  "The style SUBJECT's chrome is drawn with in PLAN, and as a second value
the plist of the settings its matching :CLASSIFIED entries set. PLAN's own
style and NIL for a subject no entry changes."
  (destructuring-bind (&optional style &rest changes)
      (cdr (assoc subject (plan-subject-styles plan) :test #'eq))
    (values (or style (plan-style plan)) changes)))

(defun shown-plan (inputs)
  "The plan of INPUTS, a PLAN-INPUTS: EVALUATE-SHOWN of them, then SHOW-ZOOM by
their zoom when they have one, then CLASSIFIED-PLAN by their classifications."
  (let ((plan (evaluate-shown inputs))
        (zoom (plan-inputs-zoom inputs)))
    (classified-plan (if zoom
                         (show-zoom plan (zoom-inputs-requested-p zoom)
                                    (zoom-inputs-output-rect zoom)
                                    (zoom-inputs-owns-p zoom))
                         plan)
                     (plan-inputs-classifications inputs))))

;;; Operations

(defun sendable-rect (placed)
  "The rect of the plan entry PLACED, which must be an integer rect: a type
error otherwise. A plan is integer by construction; this checks it where it
turns into requests."
  (let ((rect (placement-rect placed)))
    (check-type rect (satisfies integer-rect-p))
    rect))

(defun arrange-operations (plan)
  "Operations proposing each window's size: (:propose window width height) in
plan order, for every entry with area, visible or not, but a suppressed one: its
slot is a bar's and no size for the client."
  (loop for (window . placed) in (plan-windows plan)
        for rect = (sendable-rect placed)
        when (and (has-area-p rect) (not (placement-suppressed-p placed)))
          collect (list :propose window (rect-width rect) (rect-height rect))))

(defun client-origin (window rect size-of)
  "The (values x y) at which WINDOW's client sits in RECT, its placement: the
size SIZE-OF reports for it, aligned in RECT. Its :position, and the origin the
clip box is measured from."
  (multiple-value-call #'align rect (funcall size-of window)))

(defun window-render-operations (window placed size-of &optional cut clipped-p)
  "The operations that show WINDOW at PLACED, or hide it: :show, the :position
its client is drawn at, and the :clip that trims the client's content back to
PLACED. SIZE-OF maps a window to the (values width height) it reported. CUT, a
rect or NIL, is what its display cuts to (design § Cutting at the edge): a window
wholly outside it is hidden, and any other is also given a :window-clip to it.
Without CUT, a window CLIPPED-P says has one is given an empty :window-clip,
which turns it off.

The clip is needed because river draws a window at the size its client
committed, whatever size was proposed, and masks nothing of itself. Its box is
the placement in the window's own frame -- negative where a smaller client is
centred in its tile -- and is sent with every visible placement, so it is
recomputed from the plan each render and cannot go stale. A box with no area
would disable the clip, and no visible placement gives one: a fullscreen zoom's
could, on an output of no height, and river ignores the clip for a fullscreen
window anyway.

The content clip, not the window clip, trims to PLACED: river trims a window's
decoration surfaces by its window clip box, and the shadows drawn below a
placement are decorations, which a clip to PLACED would cut away. At a display's
edge that is wanted, so CUT is the window clip."
  (let ((rect (sendable-rect placed)))
    (if (and (placement-visible-p placed)
             (or (null cut) (rect-intersection rect cut)))
        (multiple-value-bind (x y) (client-origin window rect size-of)
          (flet ((in-frame (operation rect)
                   (list operation window (- (rect-x rect) x) (- (rect-y rect) y)
                         (rect-width rect) (rect-height rect))))
            (list* (list :show window)
                   (list :position window x y)
                   (in-frame :clip rect)
                   (cond (cut (list (in-frame :window-clip cut)))
                         (clipped-p (list (list :window-clip window 0 0 0 0)))))))
        (list (list :hide window)))))

(defun plans-render-operations (plans live size-of
                                &optional cuts (clipped-p (constantly nil)))
  "Operations that put PLANS, bottom to top, on screen: each plan in order,
:show and :position for a visible window, :hide for a hidden one; then :hide
for each window of LIVE no plan places. CUTS is a list parallel to PLANS of the
rect each is cut to, or NIL; CLIPPED-P says whether a window has a clip
\(WINDOW-RENDER-OPERATIONS). It says nothing about the stack: RAISE-OPERATIONS
answers that."
  (append (loop for plan in plans
                for cut = (pop cuts)
                append (loop for (window . placement) in (plan-windows plan)
                             append (window-render-operations
                                     window placement size-of cut
                                     (funcall clipped-p window))))
          (loop for window in live
                unless (some (lambda (plan) (plan-placement plan window)) plans)
                  collect (list :hide window))))

(defun render-operations (plan live size-of)
  "Operations that put PLAN on screen, the one-plan form of
PLANS-RENDER-OPERATIONS: in plan order, :show and :position for a visible
window, :hide for a hidden one; then :hide for each window of LIVE that PLAN
does not mention. The plan tests read this; RENDER sends
DISPLAY-RENDER-OPERATIONS. It says nothing about the stack: RAISE-OPERATIONS
answers that."
  (plans-render-operations (list plan) live size-of))
