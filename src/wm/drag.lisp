(in-package #:orrery.wm)

;;; The drag session over manage: the press that starts a drag, the steps river's
;;; op_delta reports, the release that finishes it, and the endings that no event
;;; asks for. The drag itself is an L1 value (src/model/drag.lisp); this file
;;; holds one in a seat, replaces it as it moves, and sends river the
;;; pointer-operation requests. See design § The drag session.

;;; What the session reads

(defun drag-live-in-p (wm drag)
  "True when DRAG may still act in WM: its cell is one of SHOWN-CELLS, the WM is
unlocked, its window is open and the cell owns it (OWNED-WINDOWS), and its kind's
premise holds (DRAG-LIVE-P), read with the PLAN-INPUTS of the drag's own cell and
not the presented one. A :swap drag also needs the cell's stored plan to give the
tiles its plan gave: its outlines and its drop may act only on what the user saw."
  (let ((cell (drag-cell drag)))
    (and (member cell (shown-cells wm) :test #'eq)
         (multiple-value-bind (area history style camera) (plan-inputs wm cell)
           (and (drag-live-p drag
                             :cell cell
                             :owned (owned-windows wm cell)
                             :tree (cell-tree cell)
                             :floating (cell-floating cell)
                             :area area
                             :history history
                             :style style
                             :camera camera
                             :locked-p (wm-locked-p wm)
                             :window-closed-p (window-closed-p
                                               (drag-window drag)))
                (or (not (eq :swap (drag-kind drag)))
                    (same-tiles-p (drag-plan drag) (cell-plan cell))))))))

(defun drag-running-p (seat)
  "True when SEAT's slot holds a running drag, a DRAG value: not NIL and not
:ENDING."
  (drag-p (seat-drag seat)))

(defun running-drags (wm)
  "The running drags of WM's seats."
  (remove-if-not #'drag-p (mapcar #'seat-drag (wm-seats wm))))

(defun running-swap-drag (wm)
  "The one running :swap drag of WM's seats, or NIL: whichever seat holds it."
  (find :swap (running-drags wm) :key #'drag-kind))

(defun tile-drag-running-p (wm)
  "True when a seat of WM holds a running drag of a tile (TILE-DRAG-P)."
  (some #'tile-drag-p (running-drags wm)))

(defun cell-plan-current-p (wm cell)
  "True when CELL's stored plan was evaluated and shown from CELL as it is now:
its forest, area, focus history, style, camera and stacking, the inputs
PLAN-INPUTS answers for CELL."
  (multiple-value-bind (area history style camera stacking forest)
      (plan-inputs wm cell)
    (plan-current-p (cell-plan cell) (car forest) (cdr forest)
                    area history style camera stacking)))

(defun display-as-rendered-p (wm)
  "True when the layers shown are those the last render drew: WM-RENDERED-LAYERS
EQUAL to SHOWN-LAYERS. A summon or a hide since then makes it false."
  (equal (wm-rendered-layers wm) (shown-layers wm)))

(defun open-plan (plan)
  "PLAN less its closed windows (PLAN-WITHOUT). A stored plan keeps a window that
closed until REAP-CLOSED-WINDOWS, after the presses and the releases of the same
manage sequence."
  (plan-without plan (remove-if-not #'window-closed-p
                                    (mapcar #'car (plan-windows plan)))))

(defun pointer-tiers (wm)
  "WM's tiers as the pointer hits them: each with its OPEN-PLAN, so that a press or
a drop goes through a closed window to the open one beneath."
  (loop for tier in (wm-tiers wm)
        collect (tier-with-plan tier (open-plan (tier-plan tier)))))

(defun drag-start-site (wm seat)
  "Where a press of SEAT could start a drag in WM: (values WINDOW CELL PLAN
POSITION) of the topmost tier of the display whose plan's HIT-TILE holds SEAT's
pointer, walking WM's POINTER-TIERS top down. NIL when the seat has no pointer
position; when the display is not as the last render drew it
(DISPLAY-AS-RENDERED-P); when a shown cell's stored plan shows a fullscreen
window; when a tier looked through, the one hit included, has a stale stored plan
(CELL-PLAN-CURRENT-P); when the cell whose tier was hit shows a zoom (QUE-009:
no drag under a zoom); or when no tile is under the pointer."
  (let ((position (seat-pointer-position seat)))
    (when (and position
               (display-as-rendered-p wm)
               (notany (lambda (cell) (plan-fullscreen-p (cell-plan cell)))
                       (shown-cells wm)))
      (loop for tier in (reverse (pointer-tiers wm))
            for cell = (tier-cell tier)
            do (unless (cell-plan-current-p wm cell)
                 (return nil))
               (let* ((plan (tier-plan tier))
                      (window (hit-tile plan position)))
                 (when window
                   (return (unless (plan-zooms (cell-plan cell))
                             (values window cell plan position)))))))))

;;; Starting

(defun site-drag (plan window position request moving-p)
  "The KIND and EDGES of the drag a REQUEST, :resize or :swap, makes at the site
of WINDOW, grabbed at POSITION in PLAN, or NIL when the site has nothing for the
request. A float is dragged, so a :swap request over one gives a :move, and a
:resize over one gives a :grow of what GROW-EDGES picks from POSITION: an edge inside
a floating container moves there, any other the float's box. A shaded float gives no
:grow, since its box is out of sight and would change unseen; a tiled window gives
whichever drag the plan has something for, an edge for a resize and the window
alone for a swap. A tiled window gives none while MOVING-P, when its strip is drawn
off its rest: a tile drag acts on tiles that stay where the user sees them."
  (cond ((null window) nil)
        ((eq :floating (plan-layer plan window))
         (ecase request
           (:swap (values :move nil))
           (:resize (unless (placement-suppressed-p (plan-placement plan window))
                      (values :grow (grow-edges plan window position))))))
        (moving-p nil)
        (t
         (let ((edges (and (eq :resize request)
                           (resize-edges plan window position))))
           (when (or edges (eq :swap request))
             (values request edges))))))

(defun start-drag (seat request)
  "Start a drag of REQUEST, :resize or :swap, for SEAT from the button press that
runs (*PRESS*), by GRAB-SITE. A call no button press began, from a key or the
control socket, can never start one: it is refused."
  (if (button-p *press*)
      (let ((drag (grab-site seat request)))
        (when drag
          (setf (seat-pressed-modifiers seat) (button-modifiers *press*)))
        drag)
      (refuse "orrery: a ~(~A~) drag starts only from a button binding." request)))

(defun grab-site (seat request &optional pressed)
  "Start the drag REQUEST, :resize or :swap, makes under SEAT's pointer, a button
being down: set the seat's slot to the fresh drag, then send river
op_start_pointer for it, as SEND-FOCUS writes state before its request. Return the
drag. Every guard must hold, else NIL and nothing sent: the WM is unlocked,
SEAT's slot is NIL and no seat of the WM holds a running drag, and SEAT's pointer
is over a window a tier of the display draws, as DRAG-START-SITE finds it: over
PRESSED, when river has said which window's bar the press was on, and the drag then
starts below its threshold (DRAG-PAST-THRESHOLD-P). What the site gives
the gesture is SITE-DRAG's. The press is a press on that window, so it takes the
focus, as a click does, whether or not a drag follows it: a float comes to the
front, since floats stack by focus recency, and a press the gesture has nothing
for, as one on a tile of a moving strip, is not a dead one. The start of a tile drag
is recorded for the next render (WM-TILE-DRAG-SINCE-RENDER-P), which may never see
the drag."
  (let ((wm *wm*))
    (when (and (not (wm-locked-p wm))
               (null (seat-drag seat))
               (null (running-drags wm)))
      (multiple-value-bind (window cell plan position) (drag-start-site wm seat)
        (when (or (null pressed) (eq pressed window))
          (multiple-value-bind (kind edges)
              (site-drag plan window position request (/= 0 (cell-offset wm cell)))
            (click-focus seat window wm)
            (when kind
              (setf (seat-drag seat)
                    (make-drag :kind kind :cell cell :window window :start position
                               ;; The press took the focus, so the rendered
                               ;; plan is stale in the way this grab made it: the
                               ;; drag holds a fresh plan of the state it leaves,
                               ;; which ARRANGE stores later in this sequence.
                               :plan (fresh-plan wm cell)
                               :edges edges
                               ;; Only a press on a float's bar names what it
                               ;; pressed, and may yet be a click.
                               :past-threshold-p (null pressed)))
              (when (tile-drag-p (seat-drag seat))
                (setf (wm-tile-drag-since-render-p wm) t))
              (river-seat-v1-op-start-pointer (seat-proxy seat))
              (seat-drag seat))))))))

;;; Each step

(defun drag-step-live (seat drag dx dy)
  "SEAT's DRAG after a live step by DX DY, the total motion since the grab: a
resize writes RESIZE-TREE where the tree that holds its window is stored unless
that tree equals the one the drag last wrote, and records the tree stored; a
move rewrites its float's box from the box the grab found, and a :grow its box's
sides, if it has any, then its tree, as a resize does, so that each is a
function of the total motion; then the drag's point moves, for every kind. A
step that changes nothing leaves the tree EQ, so the drag stays live. Below its
threshold a drag writes nothing; past it, no press before it counts for a double-click
\(CLICKS-DRAGGED)."
  (flet ((write-box (function)
           (write-float-box *wm* (drag-cell drag) (drag-window drag)
                            (plan-box (drag-plan drag) (drag-window drag))
                            function))
         (write-tree ()
           (let ((tree (resize-tree drag dx dy)))
             (unless (tree-equal-p tree (drag-last-tree drag))
               (setf drag (drag-wrote drag (edit-holding-tree (drag-cell drag)
                                                              (drag-window drag)
                                                              (constantly tree))))))))
    (setf drag (drag-moved drag dx dy))
    (when (drag-past-threshold-p drag)
      (setf (seat-clicks seat) (clicks-dragged (seat-clicks seat)))
      (ecase (drag-kind drag)
        (:resize (write-tree))
        (:move
         (write-box (lambda (box area style) (moved-box box area style dx dy))))
        (:grow
         (when (drag-box-sides drag)
           (write-box (lambda (box area style)
                        (resized-float-box (cell-holding-tree (drag-cell drag)
                                                              (drag-window drag))
                                           box area style
                                           (drag-box-sides drag) dx dy))))
         (write-tree))
        (:swap nil))))
  (setf (seat-drag seat) drag))

(defun drag-step (seat dx dy)
  "Step SEAT's drag by DX DY, river's total motion since the grab: a live drag
steps, a resize writing its tree and a move or a grow the float's box; a drag
that is no longer live ends. A slot holding no drag becomes :ending, so that a
press river schedules in this sequence starts nothing, and nothing is sent; a
slot already :ending changes nothing."
  (let ((drag (seat-drag seat)))
    (cond ((null drag) (setf (seat-drag seat) :ending))
          ((eq :ending drag))
          ((not (drag-live-in-p *wm* drag)) (end-drag seat))
          (t (drag-step-live seat drag dx dy)))))

;;; Ending

(defun end-drag (seat)
  "End SEAT's drag: make the slot :ending, then send river op_end. The slot stays
:ending until the next manage sequence begins, so a start in this one cannot
replace an op_end river is still to apply."
  (setf (seat-drag seat) :ending)
  (river-seat-v1-op-end (seat-proxy seat)))

(defun click-of-drag-p (drag)
  "True when the release of DRAG is a click: it never passed its threshold, and it is
live, as the release may come in one drain with what ends it."
  (and (not (drag-past-threshold-p drag))
       (drag-live-in-p *wm* drag)))

(defun drag-finish (seat &optional instant)
  "Finish SEAT's drag on river's op_release, which arrived at INSTANT: a running drag
that is still a click (CLICK-OF-DRAG-P) acts as one first (FINISH-CLICK), but not
without an INSTANT, and a running :swap drag drops; then any running drag ends, so
river is sent op_end and the slot becomes :ending; nothing otherwise. A resize has written its last step already, so ending needs
no liveness check (C-150); a swap drops only when the display is as the last
render drew it (DISPLAY-AS-RENDERED-P, so a summon or a hide in the same drain
abandons the drop), when it is live against the plan of the tree as it is now,
exchanging its window and the target with TREE-SWAP-ITEMS. The target is
DRAG-TARGET's in the cell's stored plan, the one last drawn, with the tiers above
the drag's tiles tier, as the outlines' is, so it is none the user cannot see.
Both are read less their closed windows (OPEN-PLAN, POINTER-TIERS). An abandoned
drop ends the drag all the same. A drop leaves the focus where it was."
  (let ((drag (seat-drag seat)))
    (when (drag-p drag)
      (when (and instant (click-of-drag-p drag))
        (finish-click *wm* seat instant))
      (when (and (eq :swap (drag-kind drag))
                 (display-as-rendered-p *wm*)
                 (drag-live-in-p *wm* drag)
                 (same-tiles-p (drag-plan drag)
                               (fresh-plan *wm* (drag-cell drag))))
        (let ((target (drag-target drag (open-plan (cell-plan (drag-cell drag)))
                                   (tiers-above (pointer-tiers *wm*)
                                                (drag-cell drag) :tiled))))
          (when target
            (edit-tree (drag-cell drag)
                       (lambda (tree)
                         (tree-swap-items tree (drag-window drag) target))))))
      (end-drag seat))))

(defun settle-drags (wm)
  "End each running drag of WM whose premises no longer hold, and each :resize
and :swap while a zoomed float is drawn over the tiles (ZOOMED-FLOAT-DRAWN-P),
where none could start (QUE-009). MANAGE runs it right after ARRANGE, so a drag
ends in the sequence that broke it: a context switch, a lock, a closed window or
any other edit of its tree. The zoom is asked about only here, where every plan is
current: a step or a drop earlier in the sequence acts on the tiles the user saw."
  (dolist (seat (wm-seats wm))
    (when (drag-running-p seat)
      (let ((drag (seat-drag seat)))
        (unless (and (drag-live-in-p wm drag)
                     (not (and (tile-drag-p drag)
                               (zoomed-float-drawn-p (wm-tiers wm)))))
          (end-drag seat))))))

(defun clear-ended-drags (wm)
  "Give each seat of WM whose slot holds :ending a NIL slot. MANAGE runs it before
its mailbox drains: river applied the op_end when the last sequence finished."
  (dolist (seat (wm-seats wm))
    (when (eq :ending (seat-drag seat))
      (setf (seat-drag seat) nil))))
