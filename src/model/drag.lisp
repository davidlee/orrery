(in-package #:orrery.model)

;;;; The drag value and the resize edits. See design § The drag session and
;;;; § Drag resize. This file is pure: it names no WM, seat, cell, session or
;;;; river symbol; a drag is a value the WM holds and replaces.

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
                           (last-tree (plan-holding-tree plan window)) (point start)
                           (past-threshold-p t) shade-changed-p
                           item floating-p proposal hint)))
  "One pointer drag. KIND is :resize, :swap, :move or :grow; CELL is the cell it
acts on, compared with EQ only; WINDOW is the grabbed window; START is where the
button went down, (x . y); PLAN is the plan of the state the grab leaves: the one
it found, re-evaluated after the press took the focus the drag must survive;
EDGES are the resize edges (see RESIZE-EDGES), or, for a :grow, those GROW-EDGES
gives: drag-edges inside the float and plain SIDE keywords of its box; LAST-TREE is
the tree that holds WINDOW as the drag last wrote it, initially the plan's; POINT is
START plus the latest delta; PAST-THRESHOLD-P, true but for a drag begun on a float's bar, says whether the motion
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
  (last-tree nil :read-only t)
  (point nil :read-only t)
  (past-threshold-p t :read-only t)
  (shade-changed-p nil :read-only t)
  (item nil :read-only t)
  (floating-p nil :read-only t)
  (proposal nil :read-only t)
  (hint nil :read-only t))

(defstruct (drag-edge (:copier nil))
  "One edge a resize moves: EDGE, :left, :right, :top or :bottom, and the
EXTENT of its owner's content along that edge's axis, fixed at the grab."
  (edge nil :read-only t)
  (extent 0 :read-only t))

(defun drag-updated (drag &key (point (drag-point drag))
                                (last-tree (drag-last-tree drag))
                                (past-threshold-p (drag-past-threshold-p drag))
                                (shade-changed-p (drag-shade-changed-p drag))
                                (item (drag-item drag))
                                (floating-p (drag-floating-p drag))
                                (proposal (drag-proposal drag))
                                (hint (drag-hint drag)))
  "DRAG with POINT, LAST-TREE, PAST-THRESHOLD-P, SHADE-CHANGED-P, ITEM,
FLOATING-P, PROPOSAL and HINT replaced; every other slot is shared."
  (make-drag :kind (drag-kind drag) :cell (drag-cell drag)
             :window (drag-window drag) :start (drag-start drag)
             :plan (drag-plan drag) :edges (drag-edges drag)
             :point point :last-tree last-tree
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

(defun drag-wrote (drag tree)
  "DRAG after writing TREE: a new drag whose last tree is TREE."
  (drag-updated drag :last-tree tree))

(defun drag-flipped (drag)
  "DRAG with its destination FLOATING-P inverted."
  (drag-updated drag :floating-p (not (drag-floating-p drag))))

(defun drag-proposed (drag proposal hint)
  "DRAG with PROPOSAL and HINT replaced together, as one frame's result."
  (drag-updated drag :proposal proposal :hint hint))

(defun placing-p (drag alt-p)
  "True when DRAG's drop writes: every :move except the live box, a whole float
with FLOATING-P true and Alt up."
  (and (eq :move (drag-kind drag))
       (not (and (drag-floating-p drag)
                 (not alt-p)
                 (entry-of (plan-floating (drag-plan drag))
                           (drag-item drag))))))

(defun drag-watched-modifiers (drag)
  "Alt's bits for a running :move, held or carried, else 0."
  (if (and (drag-p drag) (eq :move (drag-kind drag)))
      (modifier-bits "Alt")
      0))

(defun drag-tree-edges (drag)
  "The DRAG-EDGEs among DRAG's edges: those a container moves."
  (remove-if-not #'drag-edge-p (drag-edges drag)))

(defun drag-box-sides (drag)
  "The sides of its float's box DRAG moves: the plain SIDE keywords among its edges."
  (remove-if-not #'keywordp (drag-edges drag)))

(defun tile-drag-p (drag)
  "True when DRAG acts on a tile, as a :swap and a :resize do, and not on a float."
  (and (member (drag-kind drag) '(:swap :resize)) t))

(defun shade-kept-p (drag floating)
  "True when DRAG's float, which FLOATING, a floating list, holds, has been neither
opened nor minimised since the grab, nor replaced by an occurrence of the other shade."
  (flet ((shadedp (floating)
           (minimised-p (holding-entry floating (drag-window drag)))))
    (and (not (drag-shade-changed-p drag))
         (eq (shadedp floating) (shadedp (plan-floating (drag-plan drag)))))))

(defun drag-live-p (drag &key cell owned tree floating area history style camera
                                 locked-p window-closed-p)
  "True when DRAG may still act: CELL is DRAG's cell, the WM is not LOCKED-P and
its window is not WINDOW-CLOSED-P and is in OWNED, the windows the cell owns on
the display. A move's and a grow's premise is their float, whose box they rewrite
on every step, so beyond that they read FLOATING alone. Below its threshold a move's
premise is also the shade its float was pressed in, which a click obeys: nothing has
changed it since (SHADE-KEPT-P). A grow that moves edges inside its float
also needs the tree of FLOATING that holds its window to be EQ the one it last
wrote: an edit by anything else ends it. A resize's and a swap's
is the plan they were evaluated with: TREE is EQ the tree they last wrote and
holds their window; FLOATING, AREA and STYLE equal the plan's; and HISTORY names
the tiles of TREE in the plan's order, whatever floats are among them, nor does
it matter how those are stacked. A swap
needs CAMERA to equal the plan's too, since it hit-tests tiles where the user saw
them; a resize ignores it, since its own step may scroll the camera."
  (and (not locked-p)
       (not window-closed-p)
       (eq cell (drag-cell drag))
       (member (drag-window drag) owned :test #'eq)
       (ecase (drag-kind drag)
         ((:move :grow) (and (holding-entry floating (drag-window drag))
                             (or (drag-past-threshold-p drag)
                                 (shade-kept-p drag floating))
                             (or (null (drag-tree-edges drag))
                                 (eq (holding-tree tree floating (drag-window drag))
                                     (drag-last-tree drag)))))
         ((:resize :swap)
          (let ((plan (drag-plan drag))
                (tiles (tree-windows tree)))
            (and (eq tree (drag-last-tree drag))
                 (equal (owned-only (plan-history plan) tiles)
                        (owned-only history tiles))
                 (plan-current-p plan (plan-tree plan) floating area
                                 (plan-history plan) style
                                 (if (eq :swap (drag-kind drag))
                                     camera
                                     (plan-camera plan))
                                 (plan-stacking plan))
                 (lineage tree (drag-window drag))))))))

(defun drag-target (drag plan &optional above)
  "The tile HIT-TILE finds at DRAG's point in the tiled layer of PLAN, unless it
is the grabbed window: NIL for a gap, the grabbed window, a point outside the
plan, or a drag that is no swap. PLAN is the drag's cell's plan as last drawn, not
the one the grab made: the tiles are the same (SAME-TILES-P), but the focus,
which picks between two tiles whose rings overlap, may have moved since. A float
of PLAN is neither a target nor in the way. ABOVE, the composed tiers now over
the drag's tiles tier, says what is in the way: a point in a hit rect of one of
their plans (PLAN-HIT-RECTS) is no target, and PLAN is read less every window
they hold (PLAN-WITHOUT), so a tile drawn nowhere is none either. The one
reading the outlines and the drop share."
  (when (eq :swap (drag-kind drag))
    (let ((point (drag-point drag)))
      (when (notany (lambda (tier)
                      (some (lambda (rect)
                              (rect-holds-point-p (second rect) point))
                            (plan-hit-rects (tier-plan tier))))
                    above)
        (let ((target (hit-tile (plan-without (layer-plan plan :tiled)
                                              (loop for tier in above
                                                    append (tier-windows tier)))
                                point)))
          (unless (eq target (drag-window drag))
            target))))))

;;; Choosing the edges at the grab

(defun third-cell (position start size)
  "Which third of the span from START of SIZE holds POSITION: 0, 1 or 2. A
point on a third's line belongs to the later cell."
  (cond ((< position (+ start (/ size 3))) 0)
        ((< position (+ start (/ (* 2 size) 3))) 1)
        (t 2)))

(defun nearest-edge (point rect)
  "The edge of RECT nearest POINT; ties go to the first of :left :right :top
:bottom."
  (let* ((px (car point))
         (py (cdr point))
         (x (rect-x rect))
         (y (rect-y rect))
         (distances (list (cons :left (- px x))
                          (cons :right (- (+ x (rect-width rect)) px))
                          (cons :top (- py y))
                          (cons :bottom (- (+ y (rect-height rect)) py))))
         (least (reduce #'min distances :key #'cdr)))
    (first (find least distances :key #'cdr))))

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
          (make-drag-edge :edge owned :extent extent))))))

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

(defun resize-tree (drag dx dy)
  "The tree of DRAG-PLAN that holds DRAG's window with each of DRAG's drag-edges
moved by the total delta DX DY; the sides of a float's box are not its to move."
  (reduce (lambda (tree edge)
            (tree-move-edge tree (drag-window drag) (drag-edge-edge edge)
                            (edge-fraction edge dx dy)))
          (drag-tree-edges drag)
          :initial-value (plan-holding-tree (drag-plan drag) (drag-window drag))))
