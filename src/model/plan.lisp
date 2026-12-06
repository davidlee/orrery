(in-package #:orrery.model)

;;;; The evaluator, the plan and the operations. See design § Evaluator and
;;;; plan.
;;;;
;;;; A plan has five parts: its window entries, an alist
;;;; ((window . placement) ...) in tree order, each placement's rect its tile
;;;; rounded to integers, then inset by the gap share and reserved rings; its
;;;; container entries, one per container with children, in tree pre-order,
;;;; each with the rect its rule laid out and the content left after its
;;;; reserve; the style it was evaluated with; the area it was evaluated in;
;;;; and the focus history that picked each container's active child.
;;;;
;;;; Operations are what an applier sends to put a plan on screen: pure data,
;;;; each a proper list headed by its kind.
;;;;
;;;;   (:propose window width height)  propose the window's size
;;;;   (:show window)                  show the window
;;;;   (:hide window)                  hide the window
;;;;   (:position window x y)          put the window's origin at x, y
;;;;   (:top window)                   raise the window above the others

;;; The plan

(defstruct (plan (:copier nil))
  "What evaluating a tree answers. WINDOWS: ((window . placement) ...) in tree
order. CONTAINERS: one container-entry per container with children, in tree
pre-order. STYLE: the style the plan was evaluated with. AREA: the rect it was
evaluated in. HISTORY: the focus history that picked each container's active
child. `(make-plan)` is the empty plan: no entries, no style, no area and no
history, so it is current for no real layout. Readers return the stored
values, which are shared with the plan and must not be modified."
  (windows '() :read-only t)
  (containers '() :read-only t)
  (style nil :read-only t)
  (area nil :read-only t)
  (history nil :read-only t))

(defstruct (container-entry (:copier nil))
  "A container as evaluated: CONTAINER, good for reading this plan's tree and
for nothing across plans; its RECT, rounded edge by edge like a tile; its
RESERVE, rounded, or nil; its CONTENT, the rect its rule laid out, the rect
left after the reserve when it has one and its exact tile otherwise; VISIBLE-P,
inherited from its parent's entry and its parent's rule; and ACTIVE, the child
the evaluator passed to its rule."
  (container nil :read-only t)
  (rect nil :read-only t)
  (reserve nil :read-only t)
  (content nil :read-only t)
  (visible-p nil :read-only t)
  (active nil :read-only t))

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
of CHILDREN."
  (and (listp placements)
       (handler-case (eql (list-length placements) (length children))
         (type-error () nil))
       (every (lambda (placed)
                (and (placement-p placed)
                     (sendable-rect-p (placement-rect placed))))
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
first) found among them, at any depth, else the first child; nil when
CHILDREN is empty."
  (let ((positions (history-positions history)))
    (or (and positions (most-recent-child children positions))
        (first children))))

(defun active-child (container history)
  "The child of CONTAINER the focus history points at (see RECENT-CHILD)."
  (recent-child (container-children container) history))

;;; Leaf step

(defun leaf-placement (rect visible-p style)
  "The placement of a window given its tile RECT: rounded by round-rect, then
inset by STYLE's gap share plus reserved ring width, whole pixels (the floor
share left and top, the ceiling share right and bottom). Visible when VISIBLE-P
and the result has area; a hidden placement keeps the inset rect."
  (multiple-value-bind (before after) (gap-shares style)
    (let* ((ring (reserved-width style))
           (inset (inset-rect (round-rect rect)
                              (+ before ring) (+ after ring)
                              (+ after ring) (+ before ring))))
      (placement inset (and visible-p (has-area-p inset))))))

(defun border-box (window-rect style)
  "WINDOW-RECT grown by STYLE's reserved ring width on every side. A window
without area has no border box; callers decide what that means."
  (let ((ring (reserved-width style)))
    (inset-rect window-rect (- ring) (- ring) (- ring) (- ring))))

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

(defun container-reserve (container rounded style)
  "Apply the reserve function of CONTAINER's rule, if it has one, to its
ROUNDED rect. Answers (values reserve content), both nil when the rule has no
reserve; invalid-placements when the result cannot be used."
  (let ((reserve-function (rule-reserve (container-rule container))))
    (when reserve-function
      (multiple-value-bind (reserve content)
          (funcall reserve-function (container-params container)
                   rounded style)
        (unless (valid-reserve-p reserve content rounded)
          (error 'invalid-placements :rule (container-rule container)))
        (values reserve content)))))

(defun rule-placements (container rect active)
  "The rule of CONTAINER applied to its children in RECT with ACTIVE as the
active child, checked as a whole: one sendable placement per child, else
invalid-placements."
  (let* ((children (container-children container))
         (placements (funcall (container-rule container) children
                              (container-params container) rect active)))
    (unless (valid-placements-p placements children)
      (error 'invalid-placements :rule (container-rule container)))
    placements))

(defun evaluate (tree area history style)
  "The plan of TREE in AREA, a rect, evaluated with STYLE: the root is laid out
in AREA inset by STYLE's padding (top right bottom left). HISTORY lists
windows, most recent first, and picks each container's active child. An empty
container has no container entry and its rule is not called. The plan records
STYLE, AREA and HISTORY. A rule with a reserve function lays out the content
left after the reserve, which its container entry records; without one an
entry's content is its exact tile. Signals invalid-placements when a rule's or
a reserve's result cannot be used."
  (let ((windows '())
        (containers '()))
    (labels ((visit (container rect visible-p)
               (when (container-children container)
                 (let ((active (active-child container history))
                       (rounded (round-rect rect)))
                   (multiple-value-bind (reserve content)
                       (container-reserve container rounded style)
                     (push (make-container-entry :container container
                                                 :rect rounded
                                                 :reserve reserve
                                                 :content (or content rect)
                                                 :visible-p visible-p
                                                 :active active)
                           containers)
                     (let ((layout-rect (or content rect)))
                       (loop for child in (container-children container)
                             for placed in (rule-placements container
                                                            layout-rect active)
                             for item = (child-item child)
                             for tile = (placement-rect placed)
                             for visible = (and visible-p
                                                (placement-visible-p placed))
                             do (if (container-p item)
                                    (visit item tile visible)
                                    (push (cons item
                                                (leaf-placement tile visible
                                                                style))
                                          windows)))))))))
      (visit tree (apply #'inset-rect area (style-padding style)) t))
    (make-plan :windows (nreverse windows)
               :containers (nreverse containers)
               :style style
               :area area
               :history history)))

(defun plan-placement (plan window)
  "The placement of WINDOW in PLAN, or nil."
  (cdr (assoc window (plan-windows plan) :test #'eq)))

(defun plan-container-entry (plan container)
  "The container entry of CONTAINER in PLAN, or nil."
  (find container (plan-containers plan) :key #'container-entry-container :test #'eq))

(defun plan-tree (plan)
  "The tree PLAN was evaluated from: its first container entry's container;
nil for a plan with no container entries."
  (let ((entry (first (plan-containers plan))))
    (when entry
      (container-entry-container entry))))

(defun plan-current-p (plan tree area history style)
  "True when PLAN was evaluated from TREE in AREA with HISTORY and STYLE:
PLAN-TREE is EQ TREE, PLAN-STYLE is EQ STYLE, and PLAN-AREA and PLAN-HISTORY
are EQUAL to AREA and HISTORY (EQUALP for the area)."
  (and (eq (plan-tree plan) tree)
       (eq (plan-style plan) style)
       (equalp (plan-area plan) area)
       (equal (plan-history plan) history)))

;;; Tiles: what the pointer reads

(defun plan-tiles (plan)
  "The tiles of PLAN: a list of (window rect visible-p), one per window entry,
in plan order. A tile is the window's placement rect, hidden
entries included; visible-p is the placement's. The rects are the plan's own,
already global logical coordinates."
  (loop for (window . placed) in (plan-windows plan)
        collect (list window (placement-rect placed)
                      (placement-visible-p placed))))

(defun hit-tile (plan point)
  "The window whose visible tile in PLAN holds POINT, (x . y), or nil. A tile
is the window's placement rect, the space around a smaller client included.
Hidden entries never hit. Where tiles overlap, the focused window of PLAN's own
history wins, then the earlier in plan order."
  (let* ((focused (first (plan-history plan)))
         (hits (loop for (window rect visible-p) in (plan-tiles plan)
                     when (and visible-p (rect-holds-point-p rect point))
                       collect window)))
    (if (member focused hits :test #'eq) focused (first hits))))

(defun same-tiles-p (plan other)
  "True when PLAN and OTHER give the same tiles: the same windows in the same
order (EQ), each with a rect that is EQUALP and the same visibility."
  (let ((tiles (plan-tiles plan))
        (others (plan-tiles other)))
    (and (= (length tiles) (length others))
         (every (lambda (tile other-tile)
                  (destructuring-bind (window rect visible-p) tile
                    (destructuring-bind (other-window other-rect other-visible-p)
                        other-tile
                      (and (eq window other-window)
                           (equalp rect other-rect)
                           (eq (not visible-p) (not other-visible-p))))))
                tiles others))))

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
plan order, for every entry with area, visible or not."
  (loop for (window . placed) in (plan-windows plan)
        for rect = (sendable-rect placed)
        when (has-area-p rect)
          collect (list :propose window (rect-width rect) (rect-height rect))))

(defun window-render-operations (window placed size-of)
  "The operations that show WINDOW at PLACED, or hide it. SIZE-OF maps a window
to the (values width height) it reported."
  (let ((rect (sendable-rect placed)))
    (if (placement-visible-p placed)
        (multiple-value-bind (width height) (funcall size-of window)
          (multiple-value-bind (x y) (align rect width height)
            (list (list :show window) (list :position window x y))))
        (list (list :hide window)))))

(defun render-operations (plan live size-of focused)
  "Operations that put PLAN on screen: in plan order, :show and :position for
a visible window, :hide for a hidden one; then :hide for each window of LIVE
that PLAN does not mention; then (:top FOCUSED) when FOCUSED has a visible
entry."
  (let ((focused-placement (plan-placement plan focused)))
    (append (loop for (window . placement) in (plan-windows plan)
                  append (window-render-operations window placement size-of))
            (loop for window in live
                  unless (plan-placement plan window)
                    collect (list :hide window))
            (when (and focused-placement
                       (placement-visible-p focused-placement))
              (list (list :top focused))))))
