(in-package #:orrery.model)

;;;; The drag value and the resize edits. See design § The drag session and
;;;; § Drag resize. This file is pure: it names no WM, seat, cell, session or
;;;; river symbol; a drag is a value the WM holds and replaces.

;;; The drag

(defstruct (drag (:copier nil)
                 (:constructor make-drag
                     (&key kind cell window start plan edges
                           (last-tree (plan-tree plan)) (point start))))
  "One pointer drag. KIND is :resize, :swap, :move or :grow; CELL is the cell it
acts on, compared with EQ only; WINDOW is the grabbed window; START is where the
button went down, (x . y); PLAN is the plan of the state the grab leaves: the one
it found, re-evaluated after the press took the focus the drag must survive;
EDGES are the resize edges (see RESIZE-EDGES), or, for a :grow, the sides of the
float's box the grab took, which are plain SIDE keywords; LAST-TREE is the tree the drag
last wrote, initially the plan's; POINT is START plus the latest delta."
  (kind nil :read-only t)
  (cell nil :read-only t)
  (window nil :read-only t)
  (start nil :read-only t)
  (plan nil :read-only t)
  (edges '() :read-only t)
  (last-tree nil :read-only t)
  (point nil :read-only t))

(defstruct (drag-edge (:copier nil))
  "One edge a resize moves: EDGE, :left, :right, :top or :bottom, and the
EXTENT of its owner's content along that edge's axis, fixed at the grab."
  (edge nil :read-only t)
  (extent 0 :read-only t))

(defun drag-updated (drag &key (point (drag-point drag))
                                (last-tree (drag-last-tree drag)))
  "DRAG with POINT and LAST-TREE replaced; every other slot is shared."
  (make-drag :kind (drag-kind drag) :cell (drag-cell drag)
             :window (drag-window drag) :start (drag-start drag)
             :plan (drag-plan drag) :edges (drag-edges drag)
             :point point :last-tree last-tree))

(defun drag-moved (drag dx dy)
  "DRAG after the total motion DX DY since its start: a new drag whose point
is its start plus that delta."
  (drag-updated drag
                :point (cons (+ (car (drag-start drag)) dx)
                             (+ (cdr (drag-start drag)) dy))))

(defun drag-wrote (drag tree)
  "DRAG after writing TREE: a new drag whose last tree is TREE."
  (drag-updated drag :last-tree tree))

(defun drag-live-p (drag &key cell tree floating area history style camera
                                 locked-p window-closed-p)
  "True when DRAG may still act: CELL is DRAG's cell, the WM is not LOCKED-P and
its window is neither WINDOW-CLOSED-P nor gone. A move's and a grow's premise is
their float, whose box they rewrite on every step, so they read FLOATING alone; a
resize's and a swap's is the plan they were evaluated with: TREE is EQ the tree
they last wrote, FLOATING, AREA, HISTORY, STYLE and CAMERA equal the plan's, and
its window is in that tree."
  (and (not locked-p)
       (not window-closed-p)
       (eq cell (drag-cell drag))
       (ecase (drag-kind drag)
         ((:move :grow) (and (floating-input-entry floating (drag-window drag)) t))
         ((:resize :swap)
          (let ((plan (drag-plan drag)))
            (and (eq tree (drag-last-tree drag))
                 (plan-current-p plan (plan-tree plan) floating area history
                                 style camera)
                 (lineage tree (drag-window drag))))))))

(defun drag-target (drag &optional above)
  "The window HIT-TILE finds at DRAG's point, unless it is the grabbed window or
a float: NIL for a gap, no window, the grabbed window, a float, a point outside
the plan, or a drag that is no swap. A move targets nothing and a float is never
a target. ABOVE is a list of composed tiers over the drag's tiles tier: a point
in a hit rect of one of their plans (PLAN-HIT-RECTS) is no target, and the plan
is read less every window they hold (PLAN-WITHOUT), so a tile drawn nowhere is
none either. With ABOVE NIL it answers as it does alone. The one reading the
outlines and the drop share."
  (when (eq :swap (drag-kind drag))
    (let ((point (drag-point drag)))
      (when (notany (lambda (tier)
                      (some (lambda (rect)
                              (rect-holds-point-p (second rect) point))
                            (plan-hit-rects (tier-plan tier))))
                    above)
        (let* ((plan (plan-without (drag-plan drag)
                                   (loop for tier in above
                                         append (tier-windows tier))))
               (target (hit-tile plan point)))
          (unless (or (eq target (drag-window drag))
                      (and target (eq :floating (plan-layer plan target))))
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

(defun pointer-resizable-p (container)
  "True when a pointer drag may move an edge CONTAINER owns: not a strip, whose
columns only a command resizes (DEC-311)."
  (not (eq 'run-h (container-rule container))))

(defun edge-owner (lineage edge)
  "The container that owns EDGE on LINEAGE at zero delta, of those a pointer may
resize, or NIL."
  (second (nth-value 1 (climb-answer-if #'pointer-resizable-p lineage
                                        :move-edge edge 0))))

(defun owned-edge (lineage edge opposite)
  "The edge among EDGE and its OPPOSITE that a container owns on LINEAGE, and
its owner."
  (let ((owner (edge-owner lineage edge)))
    (if owner
        (values edge owner)
        (let ((other (edge-owner lineage opposite)))
          (when other
            (values opposite other))))))

(defun owner-extent (plan owner edge)
  "The extent of OWNER's content in PLAN along EDGE's axis: its width for
:left and :right, its height for :top and :bottom; NIL when PLAN has no entry
for OWNER."
  (let ((entry (plan-container-entry plan owner)))
    (when entry
      (let ((content (container-entry-content entry)))
        (ecase edge
          ((:left :right) (rect-width content))
          ((:top :bottom) (rect-height content)))))))

(defun resize-edges (plan window point)
  "The DRAG-EDGEs a resize of WINDOW grabbed at POINT moves in PLAN: the grid
choice with the opposite-edge fallback; NIL when no edge can move."
  (let ((placed (plan-placement plan window)))
    (when placed
      (let ((rect (placement-rect placed))
            (path (lineage (plan-tree plan) window))
            (edges '()))
        (dolist (edge (grid-edges point rect) (nreverse edges))
          (multiple-value-bind (owned owner)
              (owned-edge path edge (opposite-side edge))
            (when owner
              (let ((extent (owner-extent plan owner owned)))
                (when (and extent (plusp extent))
                  (push (make-drag-edge :edge owned :extent extent)
                        edges))))))))))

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
  "DRAG-PLAN's tree with each of DRAG's edges moved by the total delta DX DY, by
the containers a pointer may resize."
  (reduce (lambda (tree edge)
            (tree-move-edge tree (drag-window drag) (drag-edge-edge edge)
                            (edge-fraction edge dx dy)
                            :eligible-p #'pointer-resizable-p))
          (drag-edges drag)
          :initial-value (plan-tree (drag-plan drag))))
