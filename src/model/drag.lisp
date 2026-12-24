(in-package #:orrery.model)

;;;; The drag value and the resize edits. See design § The drag session and
;;;; § Drag resize. This file is pure: it names no WM, seat, cell, session or
;;;; river symbol; a drag is a value the WM holds and replaces.

;;; The trees a drag resizes

(defstruct (drag-edge (:copier nil))
  "One edge a resize moves: EDGE, :left, :right, :top or :bottom, its OWNER, the
container of the grab's plan that moves it, and the EXTENT of OWNER's content along
that edge's axis, fixed at the grab."
  (edge nil :read-only t)
  (owner nil :read-only t)
  (extent 0 :read-only t))

(defstruct (grip (:copier nil)
                 (:constructor make-grip (&key cell item tree (last tree) edges)))
  "One stored tree whose edges a drag moves: ITEM, held in a tree of CELL, the TREE it was
at the grab, the one the drag LAST wrote, and the DRAG-EDGEs of ITEM that tree moves. CELL
is compared with EQ only. One drag has several when a corner joins edges that two cells
store, as an embed's and its home's."
  (cell nil :read-only t)
  (item nil :read-only t)
  (tree nil :read-only t)
  (last nil :read-only t)
  (edges '() :read-only t))

(defun grip-wrote (grip tree)
  "GRIP after writing TREE."
  (make-grip :cell (grip-cell grip) :item (grip-item grip) :tree (grip-tree grip)
             :last tree :edges (grip-edges grip)))

(defun grip-resized (grip dx dy)
  "GRIP's tree with each of its edges moved by the total delta DX DY."
  (reduce (lambda (tree edge)
            (tree-move-edge tree (grip-item grip) (drag-edge-edge edge)
                            (edge-fraction edge dx dy)))
          (grip-edges grip)
          :initial-value (grip-tree grip)))

(defun plan-grips (kind cell window plan edges)
  "The grips of a drag of KIND on WINDOW when CELL stores the tree PLAN shows it in: one, of
the DRAG-EDGEs among EDGES. A :resize has it whatever its edges, since it lives by its tree."
  (let ((edges (remove-if-not #'drag-edge-p edges)))
    (when (or edges (eq :resize kind))
      (list (make-grip :cell cell :item window :edges edges
                       :tree (plan-holding-tree plan window))))))

;;; The drag and its proposal

(defstruct (proposal (:copier nil)
                     (:constructor proposal (operation &key target where box window)))
  "What a release would do: OPERATION is :beside, :band, :join, :swap, :float
or :box; TARGET is :beside the window under the pointer, :swap the item under
the pointer, :join the bar's item (a title's subject, or a tabbed group), :band
the ancestor, :float and :box NIL; WHERE is :beside or :band a SIDE, :join
\(:before tab), (:after tab) or NIL (the group under tabbed); BOX is :float the
box the item floats in, else NIL; WINDOW is the window under the pointer that
justified the proposal (the hit window, or a bar's caption window), a release
dependency, and NIL for :float and :box."
  (operation nil :read-only t)
  (target nil :read-only t)
  (where nil :read-only t)
  (box nil :read-only t)
  (window nil :read-only t))

(defstruct (drag (:copier nil)
                 (:constructor make-drag
                     (&key kind cell window start plan edges
                           (grips (plan-grips kind cell window plan edges)) (point start)
                           (past-threshold-p t) shade-changed-p
                           item floating-p proposal hint)))
  "One pointer drag. KIND is :resize, :move or :grow; CELL is the cell it
acts on, compared with EQ only; WINDOW is the grabbed window; START is where the
button went down, (x . y); PLAN is the plan of the state the grab leaves: the one
it found, re-evaluated after the press took the focus the drag must survive;
EDGES are the resize edges (see RESIZE-EDGES), or, for a :grow, those GROW-EDGES
gives: drag-edges inside the float and plain SIDE keywords of its box; GRIPS are
the stored trees those edges are written to; POINT is
START plus the latest delta; PAST-THRESHOLD-P, true but for a drag begun on a bar, says whether the motion
has made it a drag (PASSES-THRESHOLD-P): until then it moves nothing, and its release
is a click. SHADE-CHANGED-P says whether its float was opened or minimised since the
grab, which ends it below the threshold and is no matter past it. ITEM is what a
:move carries; FLOATING-P is its destination, true for a free box; PROPOSAL and
HINT are the last frame's proposal and its box."
  (kind nil :read-only t)
  (cell nil :read-only t)
  (window nil :read-only t)
  (start nil :read-only t)
  (plan nil :read-only t)
  (edges '() :read-only t)
  (grips '() :read-only t)
  (point nil :read-only t)
  (past-threshold-p t :read-only t)
  (shade-changed-p nil :read-only t)
  (item nil :read-only t)
  (floating-p nil :read-only t)
  (proposal nil :read-only t)
  (hint nil :read-only t))

(defun drag-updated (drag &key (point (drag-point drag))
                                (grips (drag-grips drag))
                                (past-threshold-p (drag-past-threshold-p drag))
                                (shade-changed-p (drag-shade-changed-p drag))
                                (item (drag-item drag))
                                (floating-p (drag-floating-p drag))
                                (proposal (drag-proposal drag))
                                (hint (drag-hint drag)))
  "DRAG with POINT, GRIPS, PAST-THRESHOLD-P, SHADE-CHANGED-P, ITEM,
FLOATING-P, PROPOSAL and HINT replaced; every other slot is shared."
  (make-drag :kind (drag-kind drag) :cell (drag-cell drag)
             :window (drag-window drag) :start (drag-start drag)
             :plan (drag-plan drag) :edges (drag-edges drag)
             :point point :grips grips
             :past-threshold-p past-threshold-p
             :shade-changed-p shade-changed-p
             :item item :floating-p floating-p
             :proposal proposal :hint hint))

(defun drag-moved (drag dx dy)
  "DRAG after the total motion DX DY since its start: a new drag whose point
is its start plus that delta."
  (drag-updated drag
                :point (cons (+ (car (drag-start drag)) dx)
                             (+ (cdr (drag-start drag)) dy))
                :past-threshold-p (or (drag-past-threshold-p drag)
                                      (passes-threshold-p dx dy))))

(defun drag-wrote (drag trees)
  "DRAG after writing TREES, one for each of its grips, in their order."
  (drag-updated drag :grips (mapcar #'grip-wrote (drag-grips drag) trees)))

(defun drag-flipped (drag)
  "DRAG with its destination FLOATING-P inverted."
  (drag-updated drag :floating-p (not (drag-floating-p drag))))

(defun drag-as-held (drag modifiers)
  "DRAG as MODIFIERS, the bits held down, make it: DRAG-FLIPPED while Shift is among
them. For a reader to act on; the drag stored is never this one."
  (if (logtest (modifier-bits "Shift") modifiers)
      (drag-flipped drag)
      drag))

(defun drag-proposed (drag proposal hint)
  "DRAG with PROPOSAL and HINT replaced together, as one frame's result."
  (drag-updated drag :proposal proposal :hint hint))

(defun carries-whole-float-p (drag)
  "True when DRAG's ITEM is the item of an entry of its grab plan's floating
list: a whole float, not an item inside one."
  (and (entry-of (plan-floating (drag-plan drag)) (drag-item drag)) t))

(defun carry-layer (drag tree floating)
  "The layer that holds DRAG's ITEM, resolved in TREE and FLOATING, when ITEM still
holds the kind of place the grab found: :floating for a whole float still an
entry's item; for any other item not an entry's own, :tiled in TREE and :floating
inside a floating container. NIL when ITEM is gone or its place kind changed."
  (let ((resolved (resolved-item tree floating (drag-item drag))))
    (cond ((null resolved) nil)
          ((carries-whole-float-p drag)
           (and (entry-of floating resolved) :floating))
          ((entry-of floating resolved) nil)
          ((item-in-tree tree resolved) :tiled)
          (t :floating))))

(defun placing-p (drag alt-p)
  "True when DRAG's drop writes: every :move except the live box, a whole float
with FLOATING-P true and Alt up."
  (and (eq :move (drag-kind drag))
       (not (and (drag-floating-p drag)
                 (not alt-p)
                 (carries-whole-float-p drag)))))

(defun drag-watched-modifiers (drag)
  "Alt's and Shift's bits for a running :move, held or carried, else 0."
  (if (and (drag-p drag) (eq :move (drag-kind drag)))
      (logior (modifier-bits "Alt") (modifier-bits "Shift"))
      0))

(defun drag-box-sides (drag)
  "The sides of its float's box DRAG moves: the plain SIDE keywords among its edges."
  (remove-if-not #'keywordp (drag-edges drag)))

(defun tile-drag-p (drag alt-p)
  "True when DRAG's strip motion acts on tiles now: a :resize, or a :move past
its threshold with ALT-P or FLOATING-P false."
  (or (eq :resize (drag-kind drag))
      (and (eq :move (drag-kind drag))
           (drag-past-threshold-p drag)
           (or alt-p (not (drag-floating-p drag))))))

(defun shade-kept-p (drag tree floating)
  "True when DRAG's ITEM's occurrence in TREE and FLOATING keeps the shade it was
grabbed in (SHADE-CHANGED-P aside): its item, resolved in either collection, is
minimised in the current occurrence exactly as in the grab plan's."
  (flet ((shadedp (tree floating item)
           (let ((child (occurrence-child tree floating
                                         (resolved-item tree floating item))))
             (and child (minimised-p child)))))
    (and (not (drag-shade-changed-p drag))
         (let ((item (drag-item drag))
               (plan (drag-plan drag)))
           (eq (shadedp tree floating item)
               (shadedp (plan-tree plan) (plan-floating plan) item))))))

(defun drag-live-p (drag &key cell owned tree floating held area history style
                                 drawn-layers locked-p window-closed-p)
  "True when DRAG may still act: CELL is DRAG's cell, the WM is not LOCKED-P and
its window is not WINDOW-CLOSED-P and is in OWNED, the windows the cell owns on
the display. A :move needs ITEM, resolved in TREE and FLOATING: a whole float
still an entry's item in FLOATING with :floating drawn, or any other item not an
entry's own and its layer (:tiled in TREE, :floating in a floating container)
drawn among DRAWN-LAYERS; below its threshold its shade must also be kept
(SHADE-KEPT-P). A :grow's premise is its float entry, whose box it rewrites, and
its float's tree EQ the one it last wrote when it moves
inner edges. A :resize's is the plan it was evaluated with: TREE, the one the cell shows,
holds its window, and the trees it moves are those it last wrote; FLOATING, AREA and STYLE equal the plan's; and HISTORY
names the tiles of TREE in the plan's order, whatever floats are among them, nor
does it matter how those are stacked, nor where the camera is. HELD are the trees stored now for DRAG's
grips, in their order."
  (and (not locked-p)
       (not window-closed-p)
       (eq cell (drag-cell drag))
       (member (drag-window drag) owned :test #'eq)
       (every #'eq (mapcar #'grip-last (drag-grips drag)) held)
       (ecase (drag-kind drag)
         (:move (and (member (carry-layer drag tree floating) drawn-layers)
                     (or (drag-past-threshold-p drag)
                         (shade-kept-p drag tree floating))))
         (:grow (holding-entry floating (drag-window drag)))
         (:resize
          (let ((plan (drag-plan drag))
                (tiles (tree-windows tree)))
            (and (equal (owned-only (plan-history plan) tiles)
                        (owned-only history tiles))
                 (plan-setting-current-p plan floating area style)
                 (lineage tree (drag-window drag))))))))

;;; Choosing the edges at the grab

(defun third-cell (position start size)
  "Which third of the span from START of SIZE holds POSITION: 0, 1 or 2. A
point on a third's line belongs to the later cell."
  (cond ((< position (+ start (/ size 3))) 0)
        ((< position (+ start (/ (* 2 size) 3))) 1)
        (t 2)))

(defun side-distance (side rect point)
  "The distance from POINT, inside RECT, to SIDE of RECT: equal for two rects
exactly when that side of both lies on one line."
  (ecase side
    (:left (- (car point) (rect-x rect)))
    (:right (- (+ (rect-x rect) (rect-width rect)) (car point)))
    (:top (- (cdr point) (rect-y rect)))
    (:bottom (- (+ (rect-y rect) (rect-height rect)) (cdr point)))))

(defun nearest-edge (point rect)
  "The edge of RECT nearest POINT; ties go to the first of :left :right :top
:bottom."
  (first (stable-sort (list :left :right :top :bottom) #'<
                      :key (lambda (side) (side-distance side rect point)))))

(defun grid-edges (point rect)
  "The edges the 3x3 grid over RECT picks for POINT: a corner's two, a side's
one, or the centre's nearest edge."
  (let ((column (third-cell (car point) (rect-x rect) (rect-width rect)))
        (row (third-cell (cdr point) (rect-y rect) (rect-height rect))))
    (if (and (= column 1) (= row 1))
        (list (nearest-edge point rect))
        (remove nil (list (case column (0 :left) (2 :right))
                          (case row (0 :top) (2 :bottom)))))))

(defun owned-edge (lineage edges)
  "The first of EDGES that a container owns on LINEAGE at zero delta, that owner,
and its child on LINEAGE."
  (dolist (edge edges)
    (destructuring-bind (&optional item owner &rest above)
        (nth-value 1 (climb-answer lineage :move-edge edge 0))
      (declare (ignore above))
      (when owner
        (return (values edge owner
                        (find-child (container-children owner) item)))))))

(defun owner-extent (plan owner child edge)
  "The extent in PLAN that an edge move's fraction is of when OWNER moves EDGE of
its open CHILD: OWNER's content along EDGE's axis, less the bars among the
WEIGHT-SHARERS there when its rule gives them space of their own; NIL when PLAN
has no entry for OWNER."
  (let ((entry (plan-container-entry plan owner)))
    (when entry
      (let* ((content (container-entry-content entry))
             (extent (ecase edge
                       ((:left :right) (rect-width content))
                       ((:top :bottom) (rect-height content))))
             (sharers (and (rule-collapses-p (container-rule owner))
                           (weight-sharers owner child edge)))
             (params (rule-call-params owner (owner-style plan owner))))
        (if sharers
            (loop for sharer in sharers
                  for taken in (shared-extents sharers params extent)
                  unless (minimised-p sharer) sum taken)
            extent)))))

(defun owned-drag-edge (plan window edges)
  "The DRAG-EDGE that moves the first of EDGES a container in PLAN's tree that
holds WINDOW owns for it; NIL when none owns one or its extent is nothing."
  (multiple-value-bind (owned owner child)
      (owned-edge (lineage (plan-holding-tree plan window) window) edges)
    (when owner
      (let ((extent (owner-extent plan owner child owned)))
        (when (and extent (plusp extent))
          (make-drag-edge :edge owned :owner owner :extent extent))))))

(defun window-grid-edges (plan window point)
  "The edges GRID-EDGES picks at POINT over WINDOW's rect in PLAN; NIL when
PLAN does not place WINDOW."
  (let ((placed (plan-placement plan window)))
    (and placed (grid-edges point (placement-rect placed)))))

(defun resize-edges (plan window point)
  "The DRAG-EDGEs a resize of WINDOW, a tile, grabbed at POINT moves in PLAN: the
grid choice with the opposite-edge fallback; NIL when no edge can move."
  (loop for edge in (window-grid-edges plan window point)
        for owned = (owned-drag-edge plan window (list edge (opposite-side edge)))
        when owned collect owned))

(defun grow-edges (plan window point)
  "What a resize of WINDOW, which floats in PLAN, grabbed at POINT moves: for each
edge the grid picks, the DRAG-EDGE of the container in its float that owns it, an
inner edge, else that side of the float's box, a plain SIDE keyword (RFC-003). An
outer edge has no opposite-edge fallback: the box's side moves instead."
  (loop for edge in (window-grid-edges plan window point)
        collect (or (owned-drag-edge plan window (list edge)) edge)))

(defun float-edges (plan window point)
  "The sides of the box of the float that holds WINDOW which a resize grabbed at
POINT, on a strip in it, moves (GRID-EDGES over the float's outline); NIL when the
float is minimised."
  (let* ((entry (holding-entry (plan-floating plan) window))
         (outline (and (not (minimised-p entry))
                       (plan-container-entry plan (child-item entry)))))
    (and outline (grid-edges point (container-entry-rect outline)))))

;;; Each step

(defun edge-fraction (drag-edge dx dy)
  "The fraction TREE-MOVE-EDGE takes for DRAG-EDGE when the total delta is DX
DY; positive grows the window."
  (/ (ecase (drag-edge-edge drag-edge)
       (:right dx)
       (:left (- dx))
       (:bottom dy)
       (:top (- dy)))
     (drag-edge-extent drag-edge)))

(defun resized-trees (drag dx dy)
  "The trees of DRAG's grips, in their order, after the total delta DX DY; the sides of a
float's box are not theirs to move."
  (mapcar (lambda (grip) (grip-resized grip dx dy)) (drag-grips drag)))
