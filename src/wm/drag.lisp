(in-package #:orrery.wm)

;;; The drag session over manage: the press that starts a drag, the steps river's
;;; op_delta reports, the release that finishes it, and the endings that no event
;;; asks for. The drag itself is an L1 value (src/model/drag.lisp); this file
;;; holds one in a seat, replaces it as it moves, and sends river the
;;; pointer-operation requests. See design § The drag session.

;;; What the session reads

(defun drag-live-in-p (wm drag)
  "True when DRAG may still act in WM: its cell is the current one, that cell
holds the tree the drag last wrote and the floating input its plan was shown
with, the plan inputs, the cell's camera among them, are the ones its plan
was evaluated with, the WM is unlocked, and its window is open and in the
tree. A :swap drag also needs the cell's stored plan to give the tiles its
plan gave: its outlines and its drop may act only on what the user saw."
  (let ((cell (current-cell wm)))
    (multiple-value-bind (area history style camera) (plan-inputs wm)
      (and (drag-live-p drag
                        :cell cell
                        :tree (cell-tree cell)
                        :floating (floating-input cell)
                        :area area
                        :history history
                        :style style
                        :camera camera
                        :locked-p (wm-locked-p wm)
                        :window-closed-p (window-closed-p (drag-window drag)))
           (or (eq :resize (drag-kind drag))
               (same-tiles-p (drag-plan drag) (cell-plan cell)))))))

(defun drag-running-p (seat)
  "True when SEAT's slot holds a running drag, a DRAG value: not NIL and not
:ENDING."
  (drag-p (seat-drag seat)))

(defun running-swap-drag (wm)
  "The one running :swap drag of WM's seats, or NIL: whichever seat holds it."
  (some (lambda (seat)
          (let ((drag (seat-drag seat)))
            (when (and (drag-p drag) (eq :swap (drag-kind drag)))
              drag)))
        (wm-seats wm)))

(defun drag-start-site (wm seat)
  "Where a press of SEAT could start a drag in WM: (values WINDOW CELL PLAN
POSITION), the window whose visible tile holds SEAT's pointer in the current
cell's plan, which RENDER last drew and which is current for the cell's tree,
floating list and camera. NIL when the seat has no pointer position, the
rendered cell is not the current one, the stored plan is stale or shows a zoom
(QUE-009: no drag under a zoom), or no tile is under the pointer."
  (let ((cell (current-cell wm))
        (position (seat-pointer-position seat)))
    (when (and position (eq cell (wm-rendered-cell wm)))
      (multiple-value-bind (area history style camera) (plan-inputs wm)
        (let ((plan (cell-plan cell)))
          (when (and (plan-current-p plan (cell-tree cell) (floating-input cell)
                                     area history style camera)
                     (null (plan-zoom plan)))
            (let ((window (hit-tile plan position)))
              (when window
                (values window cell plan position)))))))))

;;; Starting

(defun start-drag (seat kind)
  "Start a drag of KIND for SEAT from the button press that runs (*PRESS*): set
the seat's slot to the fresh drag, then send river op_start_pointer for it, as
SEND-FOCUS writes state before its request. Every guard must hold, else NIL and
nothing sent: the press is a button, the WM is unlocked, SEAT's slot is NIL and
no seat of the WM holds a running drag, and SEAT's pointer is over a tiled
window of the current rendered plan, with an edge a KIND :RESIZE drag can move;
a :swap drag needs the window alone. A float under the pointer is no site: no
drag moves or resizes one until the slice that adds them. A call no button press
began, from a key or the control socket, can never start one: it is refused."
  (let ((wm *wm*))
    (when (and (or (button-p *press*)
                   (refuse "orrery: a ~(~A~) drag starts only from a button binding."
                           kind))
               (not (wm-locked-p wm))
               (null (seat-drag seat))
               (notany #'drag-running-p (wm-seats wm)))
      (multiple-value-bind (window cell plan position) (drag-start-site wm seat)
        ;; The float blocks the tile beneath it: no drag starts on one.
        (when (and window (eq :floating (plan-layer plan window)))
          (setf window nil))
        (let ((edges (ecase kind
                       (:resize (and window (resize-edges plan window position)))
                       (:swap nil))))
          (when (if (eq kind :swap) window edges)
            (setf (seat-drag seat)
                  (make-drag :kind kind :cell cell :window window
                             :start position :plan plan :edges edges))
            (river-seat-v1-op-start-pointer (seat-proxy seat))
            (seat-drag seat)))))))

;;; Each step

(defun drag-step-live (seat drag dx dy)
  "SEAT's DRAG after a live step by DX DY, the total motion since the grab: a
resize writes RESIZE-TREE through the drag's cell unless that tree equals the one
the drag last wrote, and records the tree stored; then the drag's point moves, for
every kind. A step that changes nothing leaves the tree EQ, so the drag stays
live."
  (when (eq :resize (drag-kind drag))
    (let ((tree (resize-tree drag dx dy)))
      (unless (tree-equal-p tree (drag-last-tree drag))
        (setf drag (drag-wrote drag
                               (edit-tree (drag-cell drag) (constantly tree)))))))
  (setf (seat-drag seat) (drag-moved drag dx dy)))

(defun drag-step (seat dx dy)
  "Step SEAT's drag by DX DY, river's total motion since the grab: a live drag
moves and, a resize, writes its tree; a drag that is no longer live ends. A slot
holding no drag becomes :ending, so that a press river schedules in this sequence
starts nothing, and nothing is sent; a slot already :ending changes nothing."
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

(defun drag-finish (seat)
  "Finish SEAT's drag on river's op_release: a running :swap drag first drops, then
any running drag ends, so river is sent op_end and the slot becomes :ending;
nothing otherwise. A resize has written its last step already, so ending needs
no liveness check (C-150); a swap drops only when it is live against the plan of
the tree as it is now, onto a target that is open, exchanging the two with
TREE-SWAP-ITEMS. Focus stays where it was."
  (let ((drag (seat-drag seat)))
    (when (drag-p drag)
      (when (and (eq :swap (drag-kind drag))
                 (drag-live-in-p *wm* drag)
                 (same-tiles-p (drag-plan drag) (fresh-plan)))
        (let ((target (drag-target drag)))
          (when (and target (not (window-closed-p target)))
            (edit-tree (drag-cell drag)
                       (lambda (tree)
                         (tree-swap-items tree (drag-window drag) target))))))
      (end-drag seat))))

(defun settle-drags (wm)
  "End each running drag of WM whose premises no longer hold. MANAGE runs it right
after ARRANGE, so a drag ends in the sequence that broke it: a context switch, a
lock, a closed window or any other edit of its tree."
  (dolist (seat (wm-seats wm))
    (when (and (drag-running-p seat)
               (not (drag-live-in-p wm (seat-drag seat))))
      (end-drag seat))))

(defun clear-ended-drags (wm)
  "Give each seat of WM whose slot holds :ending a NIL slot. MANAGE runs it before
its mailbox drains: river applied the op_end when the last sequence finished."
  (dolist (seat (wm-seats wm))
    (when (eq :ending (seat-drag seat))
      (setf (seat-drag seat) nil))))
