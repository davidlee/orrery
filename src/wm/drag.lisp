(in-package #:orrery.wm)

;;; The drag session over manage: the press that starts a drag, the steps river's
;;; op_delta reports, the release that finishes it, and the endings that no event
;;; asks for. The drag itself is an L1 value (src/model/drag.lisp); this file
;;; holds one in a seat, replaces it as it moves, and sends river the
;;; pointer-operation requests. See design § The drag session.

;;; What the session reads
;;;
;;; A drag's cell is the one whose plan was grabbed. What it carries or resizes may be
;;; stored in another, as an embed's windows are in its home, so each edit asks for the
;;; cell of what it changes: ITEM-PLACE for a :move, the drag's grips for a resize.

(defun held-trees (wm drag)
  "The trees stored now for DRAG's grips, in their order."
  (mapcar (lambda (grip) (cell-holding-tree (grip-cell grip) (grip-item grip) wm))
          (drag-grips drag)))

(defun cell-stack (wm cell)
  "The tiers of WM's display that are of CELL's monitor, bottom to top."
  (monitor-tiers (wm-tiers wm) (cell-monitor wm cell)))

(defun drawn-layers (wm cell)
  "The layers of CELL drawn now, bottom to top: the TIER-LAYERs of WM-TIERS'
drawn tiers whose TIER-CELL is CELL. WM-TIERS composes CELL-LAYERS' tiers, so a
layer the cell does not give is never among them."
  (loop for tier in (drawn-tiers (wm-tiers wm))
        when (eq cell (tier-cell tier))
          collect (tier-layer tier)))

(defun drag-live-in-p (wm drag)
  "True when DRAG may still act in WM: its cell is one of SHOWN-CELLS, the WM is
unlocked, its window is open and the cell owns it (OWNED-WINDOWS), and its kind's
premise holds (DRAG-LIVE-P), read with the PLAN-INPUTS of the drag's own cell and
not the presented one, its DRAWN-LAYERS the layers of that cell drawn now."
  (let ((cell (drag-cell drag)))
    (and (member cell (shown-cells wm) :test #'eq)
         (let ((inputs (plan-inputs wm cell)))
           (drag-live-p drag
                        :cell cell
                        :owned (owned-windows wm cell)
                        :tree (plan-inputs-tree inputs)
                        :floating (plan-inputs-floating inputs)
                        :held (held-trees wm drag)
                        :area (plan-inputs-area inputs)
                        :history (plan-inputs-history inputs)
                        :style (plan-inputs-style inputs)
                        :drawn-layers (drawn-layers wm cell)
                        :locked-p (wm-locked-p wm)
                        :window-closed-p (window-closed-p
                                          (drag-window drag)))))))

(defun drag-running-p (seat)
  "True when SEAT's slot holds a running drag, a DRAG value: not NIL and not
:ENDING."
  (drag-p (seat-drag seat)))

(defun running-drags (wm)
  "The running drags of WM's seats."
  (remove-if-not #'drag-p (mapcar #'seat-drag (wm-seats wm))))

(defun running-carry (wm)
  "The running :move past its threshold of WM's seats, or NIL: whichever seat
holds one."
  (find-if (lambda (drag)
             (and (eq :move (drag-kind drag))
                  (drag-past-threshold-p drag)))
           (running-drags wm)))

(defun held-drag (seat)
  "(values drag alt-p), what a question about SEAT's running drag is asked of: the
drag as the modifiers the seat holds make it (DRAG-AS-HELD), and whether Alt is held."
  (values (drag-as-held (seat-drag seat) (held-modifiers seat))
          (alt-held-p seat)))

(defun tile-drag-running-p (wm)
  "True when a seat of WM holds a running drag of a tile (TILE-DRAG-P of its
HELD-DRAG)."
  (some (lambda (seat)
          (and (drag-running-p seat)
               (multiple-value-call #'tile-drag-p (held-drag seat))))
        (wm-seats wm)))

(defun cell-plan-current-p (wm cell)
  "True when CELL's stored plan was evaluated and shown from CELL as it is now:
the inputs PLAN-INPUTS answers for CELL."
  (plan-current-p (cell-plan cell) (plan-inputs wm cell)))

(defun pointer-monitor (wm point)
  "The monitor of WM that the pointer at POINT, (x . y) or NIL, is on: the shown
one whose output's whole rect holds POINT, else the focused one, which is also the
answer without a point and without a connected monitor."
  (or (and point
           (find-if (lambda (monitor)
                      (let ((rect (monitor-rect monitor)))
                        (and rect (rect-holds-point-p rect point))))
                    (shown-monitors wm) :from-end t))
      (focused-monitor wm)))

(defun display-as-rendered-p (wm point)
  "True when the display under the pointer at POINT (POINTER-MONITOR) is as the
last render drew it: of that monitor, WM-RENDERED-LAYERS and SHOWN-LAYERS name the
same layers in the same order, each with the same open windows. A summon or a
hide since then makes it false, and so does a window that has come to or left a
layer, as one that moved between displays has. A window that closed does not (the
pointer goes through it, OPEN-PLAN), nor does a change in the order of the
monitors alone."
  (let ((monitor (pointer-monitor wm point)))
    (flet ((its (records)
             (remove monitor records :key #'third :test-not #'eq))
           (agree-p (drawn shown)
             (destructuring-bind (cell layer drawn-on . windows) drawn
               (declare (ignore drawn-on))
               (and (eq cell (first shown))
                    (eq layer (second shown))
                    (null (remove-if #'window-closed-p
                                     (set-exclusive-or windows (cdddr shown))))))))
      (let ((drawn (its (wm-rendered-layers wm)))
            (shown (its (shown-layers wm))))
        (and (= (length drawn) (length shown))
             (every #'agree-p drawn shown))))))

(defun open-plan (plan)
  "PLAN less its closed windows (PLAN-WITHOUT). A stored plan keeps a window that
closed until REAP-CLOSED-WINDOWS, after the presses and the releases of the same
manage sequence."
  (plan-without plan (remove-if-not #'window-closed-p
                                    (mapcar #'car (plan-windows plan)))))

(defun pointer-tiers (wm point)
  "The tiers of the monitor the pointer at POINT is on (POINTER-MONITOR), as it
hits them: WM-TIERS', whose ownership is worked out over all monitors, each with
its OPEN-PLAN, so that a press or a drop goes through a closed window to the open
one beneath."
  (loop for tier in (monitor-tiers (wm-tiers wm) (pointer-monitor wm point))
        collect (tier-with-plan tier (open-plan (tier-plan tier)))))

(defun drag-start-guards-p (wm seat)
  "True when SEAT may start a drag in WM: WM is unlocked, SEAT's slot is NIL,
no seat holds a running drag, SEAT has a pointer position, the display there is as
the last render drew it (DISPLAY-AS-RENDERED-P), and no shown cell of the
pointer's monitor has a stored plan that shows a fullscreen window."
  (let ((point (seat-pointer-position seat)))
    (and (not (wm-locked-p wm))
         (null (seat-drag seat))
         (null (running-drags wm))
         (not (null point))
         (display-as-rendered-p wm point)
         (notany (lambda (cell) (plan-fullscreen-p (cell-plan cell)))
                 (display-cells wm (pointer-monitor wm point))))))

(defun tiers-current-to-p (wm point cell layer)
  "True when every tier under the pointer at POINT (POINTER-TIERS), from the top
down to and including the tier of CELL and LAYER, has a current stored plan
(CELL-PLAN-CURRENT-P); NIL when a tier passed is stale or there is no such tier."
  (loop for tier in (reverse (pointer-tiers wm point))
        do (unless (cell-plan-current-p wm (tier-cell tier))
             (return nil))
           (when (and (eq cell (tier-cell tier))
                      (eq layer (tier-layer tier)))
             (return t))
        finally (return nil)))

(defun drag-start-site (wm seat)
  "Where a press of SEAT could start a drag in WM: (values WINDOW CELL PLAN
POSITION STRIP) of the topmost tier under SEAT's pointer whose plan's PRESS-SITE
answers a window there, walking WM's POINTER-TIERS top down; STRIP
is PRESS-SITE's. NIL when DRAG-START-GUARDS-P is false; when a tier from the top
down to the hit tier has a stale stored plan (TIERS-CURRENT-TO-P); when the cell
whose tier was hit shows a zoom of an open window (QUE-009: no drag under a
zoom); or when no tier answers a window."
  (when (drag-start-guards-p wm seat)
    (let ((position (seat-pointer-position seat)))
      (loop for tier in (reverse (pointer-tiers wm position))
            for cell = (tier-cell tier)
            for plan = (tier-plan tier)
            do (multiple-value-bind (window strip) (press-site plan position)
                 (when window
                   (return
                     (when (and (tiers-current-to-p wm position cell (tier-layer tier))
                                (not (plan-zooms (open-plan (cell-plan cell)))))
                       (values window cell plan position strip)))))))))

;;; Starting

(defun edge-grips (wm cell window edges)
  "The grips of a resize of WINDOW, which CELL shows, by EDGES: one for each cell that
stores an owner of the DRAG-EDGEs among them. What moves is WINDOW where it is held, and,
by an edge the host of an embed moves, the embed."
  (flet ((edge-cell (edge) (holding-cell cell (drag-edge-owner edge) wm)))
    (loop with edges = (remove-if-not #'drag-edge-p edges)
          for holder in (remove-duplicates (mapcar #'edge-cell edges))
          for item = (or (and (eq holder cell) (showing-embed cell window wm)) window)
          collect (make-grip :cell holder :item item
                             :tree (cell-holding-tree holder item wm)
                             :edges (remove holder edges :key #'edge-cell
                                                         :test-not #'eq)))))

(defun site-drag (plan window position request moving-p &optional strip)
  "The drag a REQUEST, :resize or :move, makes at the site of WINDOW, grabbed at
POSITION in PLAN, on STRIP when PRESS-SITE answers one: (values kind edges item
floating-p), or NIL when the site has nothing for the request. A :move carries
CARRIED-ITEM's ITEM and FLOATING-P for any window, a whole float even while
MOVING-P, and a tile gives none while MOVING-P. A :resize on STRIP gives a :grow
of FLOAT-EDGES, or nothing when the float is minimised. Any other :resize over a
float gives a :grow of what GROW-EDGES picks from POSITION: an edge inside a
floating container moves there, any other the float's box; a shaded float gives no
:grow, since its box is out of sight and would change unseen; a tiled window gives
its edges, or none while MOVING-P."
  (cond
    ((null window) nil)
    ((eq :move request)
     (multiple-value-bind (item floating-p)
         (carried-item (plan-floating plan) window)
       (cond (floating-p (values :move nil item t))
             ((not moving-p) (values :move nil window nil)))))
    ((eq :resize request)
     (cond (strip
            (let ((edges (float-edges plan window position)))
              (when edges (values :grow edges))))
           ((eq :floating (plan-layer plan window))
            (unless (placement-suppressed-p (plan-placement plan window))
              (values :grow (grow-edges plan window position))))
           ((not moving-p)
            (let ((edges (resize-edges plan window position)))
              (when edges (values :resize edges))))))
    (t nil)))

(defun start-drag (seat request)
  "Start a drag of REQUEST, :resize or :move, for SEAT from the button press that
runs (*PRESS*), by GRAB-SITE. A running :move is flipped, not replaced, when the
request is :resize (DRAG-FLIPPED), storing no pressed modifiers. A call no button
press began, from a key or the control socket, can never start one: it is refused."
  (if (button-p *press*)
      (let ((drag (seat-drag seat))
            (held (button-modifiers *press*)))
        (if (and (drag-p drag) (eq :move (drag-kind drag)) (eq :resize request))
            (setf (seat-drag seat) (drag-flipped drag))
            (let ((drag (grab-site seat request held)))
              (when drag
                (setf (seat-pressed-modifiers seat) held))
              drag)))
      (refuse "orrery: a ~(~A~) drag starts only from a button binding." request)))

;; END-DRAG, below.
(declaim (ftype function end-drag))

(defun send-op-start (seat drag)
  "Send river op_start_pointer for DRAG, which SEAT holds. If the send signals and
SEAT still holds DRAG, retire it (END-DRAG, whose op_end is best effort, a failure
of it reported on its own) and let the failure go on: river never began the
operation, so nothing is left to end it. Runs as a commit action (INSTALL-DRAG)
with no scope open, where END-DRAG may send."
  (let ((sent nil))
    (unwind-protect
         (progn (river-seat-v1-op-start-pointer (seat-proxy seat))
                (setf sent t))
      (when (and (not sent) (eq (seat-drag seat) drag))
        (call-contained "op_end after a failed op_start_pointer"
                        (lambda () (end-drag seat)))))))

(defun install-drag (wm seat held kind cell window &rest slots &key edges &allow-other-keys)
  "Start a drag of KIND on WINDOW in CELL for SEAT, whose press has just given
WINDOW the focus: make it at SEAT's pointer with SLOTS, MAKE-DRAG's other
keywords, put it in SEAT's slot, latch WM-TILE-DRAG-SINCE-RENDER-P when it is a
tile drag with HELD, the modifier bits held at the grab, send river
op_start_pointer and answer it. NIL, and nothing sent, when that focus makes CELL
show a zoom: none starts under one (QUE-009)."
  (unless (plan-zooms (display-plan wm cell))
    ;; The press took the focus, so the rendered plan is stale in the way this
    ;; grab made it: the drag holds a fresh plan of the state it leaves, which
    ;; ARRANGE stores later in this sequence.
    (let ((drag (apply #'make-drag :kind kind :cell cell :window window
                                   :start (seat-pointer-position seat)
                                   :plan (fresh-plan wm cell)
                                   :grips (edge-grips wm cell window edges)
                                   slots)))
      (setf (seat-drag seat) drag)
      (when (tile-drag-p (drag-as-held drag held)
                         (logtest (modifier-bits "Alt") held))
        (setf (wm-tile-drag-since-render-p wm) t))
      (at-commit "op_start_pointer" (lambda () (send-op-start seat drag)))
      drag)))

(defun grab-site (seat request held)
  "Start the drag REQUEST, :resize or :move, makes under SEAT's pointer, a button
being down: set the seat's slot to the fresh drag, then send river
op_start_pointer for it (INSTALL-DRAG). Return the drag, or NIL and nothing sent
when DRAG-START-SITE finds no site the guards allow, or the focus zooms it. The binding's drag starts
past its threshold. What the site gives the gesture is SITE-DRAG's. HELD is
the modifier bits held at the grab. The press is a press on that window, so it takes the
focus, as a click does, whether or not a drag follows it: a float comes to the
front, since floats stack by focus recency, and a press the gesture has nothing
for, as one on a tile of a moving strip, is not a dead one."
  (let ((wm *wm*))
    (multiple-value-bind (window cell plan position strip) (drag-start-site wm seat)
      (when window
        (multiple-value-bind (kind edges item floating-p)
            (site-drag plan window position request (/= 0 (cell-offset wm cell))
                       strip)
          (click-focus seat window wm)
          (when kind
            (install-drag wm seat held kind cell window
                          :edges edges :item item :floating-p floating-p
                          :past-threshold-p t)))))))

(defun grab-bar (seat region)
  "Start a hold for the bar press REGION names under SEAT's pointer, or NIL and
nothing sent: DRAG-START-GUARDS-P holds, the plans from the top tier down to
REGION's cell and layer are current (TIERS-CURRENT-TO-P), the cell's stored plan
has no zoom, and a tiled strip is not moving (CELL-OFFSET zero). The held drag
is a fresh :move below its threshold, carrying BAR-CARRIED-ITEM's item for the
cell's floating list and REGION's subject; it focuses REGION's window at once,
and sends river op_start_pointer (INSTALL-DRAG, NIL when the focus zooms it)."
  (let* ((wm *wm*)
         (cell (press-region-cell region))
         (window (press-region-window region)))
    (when (drag-start-guards-p wm seat)
      (let ((layer (plan-layer (cell-plan cell) window)))
        (when (and (tiers-current-to-p wm (seat-pointer-position seat) cell layer)
                   (not (plan-zooms (cell-plan cell)))
                   (or (not (eq :tiled layer))
                       (zerop (cell-offset wm cell))))
          (multiple-value-bind (item floating-p)
              (bar-carried-item (cell-floating cell)
                                (press-region-subject region))
            (click-focus seat window wm)
            (install-drag wm seat (held-modifiers seat) :move cell window
                          :item item :floating-p floating-p
                          :past-threshold-p nil)))))))

;;; Each step

(defun drag-step-live (seat drag dx dy)
  "SEAT's DRAG after a live step by DX DY, the total motion since the grab: a
resize writes each of RESIZED-TREES where its grip's tree is stored, unless it equals
the one the drag last wrote there, and records the trees stored; a
:grow writes its box's sides, if it has any, then its trees, as a resize does, so
that each is a function of the total motion; a :move writes no collection (the
frame writes its float box in WRITE-CARRIED-BOXES); then the drag's point moves,
for every kind. A step that changes nothing leaves the tree EQ, so the drag stays
live. Below its threshold a drag writes nothing; past it, no press before it counts
for a double-click (CLICKS-DRAGGED)."
  (flet ((write-box (function)
           (write-float-box *wm* (drag-cell drag) (drag-window drag)
                            (plan-box (drag-plan drag) (drag-window drag))
                            function))
         (write-trees ()
           (flet ((written (grip tree)
                    (if (tree-equal-p tree (grip-last grip))
                        (grip-last grip)
                        (edit-holding-tree (grip-cell grip) (grip-item grip)
                                           (constantly tree)))))
             (setf drag (drag-wrote drag (mapcar #'written (drag-grips drag)
                                                 (resized-trees drag dx dy)))))))
    (setf drag (drag-moved drag dx dy))
    (when (drag-past-threshold-p drag)
      (setf (seat-clicks seat) (clicks-dragged (seat-clicks seat)))
      (ecase (drag-kind drag)
        (:resize (write-trees))
        (:move nil)
        (:grow
         (when (drag-box-sides drag)
           (write-box (lambda (box area style)
                        (resized-float-box (cell-holding-tree (drag-cell drag)
                                                              (drag-window drag))
                                           box area style
                                           (drag-box-sides drag) dx dy))))
         (write-trees)))))
  (setf (seat-drag seat) drag))

(defun drag-step (seat dx dy)
  "Step SEAT's drag by DX DY, river's total motion since the grab. A hold whose
release the chrome pointer already saw finishes first, as op_release would, at
that release's instant (DRAG-FINISH). Otherwise a live drag steps, a resize
writing its tree and a :grow the float's box; a :move records its point for the
frame's carried box and proposal; a drag that is no longer live ends. A slot
holding no drag becomes :ending, so that a press river schedules in this sequence
starts nothing, and nothing is sent; a slot already :ending changes nothing."
  (let ((drag (seat-drag seat)))
    (cond ((released-hold-p seat drag)
           (drag-finish seat (chrome-press-release-instant (seat-chrome-press seat))))
          ((null drag) (setf (seat-drag seat) :ending))
          ((eq :ending drag))
          ((not (drag-live-in-p *wm* drag)) (end-drag seat))
          (t (drag-step-live seat drag dx dy)))))

(defun released-hold-p (seat drag)
  "True when DRAG, SEAT's, is a bar hold below its threshold whose release the
chrome pointer has seen: its chrome press is consumed and released."
  (let ((press (seat-chrome-press seat)))
    (and press
         (chrome-press-consumed-p press)
         (chrome-press-release-instant press)
         (drag-p drag)
         (eq :move (drag-kind drag))
         (not (drag-past-threshold-p drag)))))

(defun write-carried-box (wm seat drag)
  "Write DRAG's whole-float entry box in its cell, when ITEM still floats there:
the grab plan's entry box moved by the total motion in the live box
\(PLACING-P of SEAT's HELD-DRAG), else the grab plan's entry box. Through
WRITE-FLOAT-BOX, and only when it differs; DRAWN as WRITE-FLOAT-BOX reads it."
  (let* ((cell (drag-cell drag))
         (item (drag-item drag))
         (resolved (resolved-item (cell-tree cell) (cell-floating cell) item))
         (start-entry (entry-of (plan-floating (drag-plan drag)) item)))
    (when (and resolved start-entry (entry-of (cell-floating cell) resolved))
      (let* ((start-box (child-box start-entry))
             (live-box-p (not (multiple-value-call #'placing-p (held-drag seat))))
             (dx (- (car (drag-point drag)) (car (drag-start drag))))
             (dy (- (cdr (drag-point drag)) (cdr (drag-start drag)))))
        (write-float-box wm cell resolved start-box
                         (if live-box-p
                             (lambda (box area style)
                               (moved-box box area style dx dy))
                             (constantly start-box)))))))

(defun write-carried-boxes (wm)
  "Write each running whole-float :move of WM past its threshold that is still
live (DRAG-LIVE-IN-P): its entry's box before ARRANGE draws it."
  (dolist (seat (wm-seats wm))
    (let ((drag (seat-drag seat)))
      (when (and (drag-p drag)
                 (eq :move (drag-kind drag))
                 (carries-whole-float-p drag)
                 (drag-past-threshold-p drag)
                 (drag-live-in-p wm drag))
        (write-carried-box wm seat drag)))))

;;; Where a drop lands

(defun landing-place (wm cell proposal)
  "Where PROPOSAL, made on what CELL shows, lands: (values CELL PROPOSAL), the cell that
stores its target, or the tab it joins beside, and the proposal as that cell has them
\(ITEM-PLACE). A target CELL itself gives, as a float's box does, lands in CELL."
  (let* ((target (proposal-target proposal))
         (where (proposal-where proposal))
         (tab (and (consp where) (second where))))
    (if (null target)
        (values cell proposal)
        (multiple-value-bind (holder item) (item-place cell (or tab target) wm)
          (values holder (if tab
                             (proposal-onto proposal target (list (first where) item))
                             (proposal-onto proposal item)))))))

(defun floats-embed-p (floating)
  "True when an entry of FLOATING is or holds an embed, which a float cannot show."
  (some (lambda (entry) (item-embeds (child-item entry))) floating))

(defun collections-edit (cell function &rest arguments)
  "The edit of CELL that FUNCTION, as DROPPED, makes of its tree and floats with ARGUMENTS:
\(cell . forest); NIL when it applies nothing or an embed would float."
  (multiple-value-bind (tree floating applied-p)
      (apply function (cell-tree cell) (cell-floating cell) arguments)
    (and applied-p
         (not (floats-embed-p floating))
         (list* cell tree floating))))

(defun entry-edits (holder home item proposal)
  "The edits that move ITEM, which HOLDER stores, into HOME, whose tiles an embed shows, by
PROPOSAL, as HOME has it. HOLDER is the host of that embed, or the home of another in the
same host. One window HOME tiles already moves there instead. NIL, for what would then be
missing from the host's view, when HOME floats the window, or holds some window of a
container, and for an ITEM with an embed, which an embed does not show (RFC-003
section 2.7)."
  (let ((arrival (cond ((item-embeds item) nil)
                       ((notany (lambda (window) (cell-holds-window-p home window))
                                (item-windows item))
                        (collections-edit home #'attached
                                          (occurrence-child (cell-tree holder)
                                                            (cell-floating holder) item)
                                          proposal))
                       ((item-in-tree (cell-tree home) item)
                        (collections-edit home #'dropped item proposal)))))
    (and arrival (list arrival (collections-edit holder #'detached item)))))

(defun drop-edits (wm drag proposal)
  "What dropping DRAG's item by PROPOSAL stores: the edits, each (cell . forest), or NIL when
it may not be dropped so. The release and the hint both read them. An item that lands in the
cell that stores it is DROPPED there. Out of an embed, a window is ATTACHED in the host, and
its home keeps it; into one, from the host or from another embed, ENTRY-EDITS (RFC-003
section 2.7). Refused: a swap across an embed's edge, and a container out of one."
  (let ((cell (drag-cell drag)))
    (multiple-value-bind (holder item) (item-place cell (drag-item drag) wm)
      (multiple-value-bind (landing proposal) (landing-place wm cell proposal)
        (remove nil
                (cond ((null item) '())
                      ((eq holder landing)
                       (list (collections-edit landing #'dropped item proposal)))
                      ((eq :swap (proposal-operation proposal)) '())
                      ((and (not (eq cell holder)) (container-p item)) '())
                      ((eq cell landing)
                       (list (collections-edit cell #'attached (child item) proposal)))
                      (t (entry-edits holder landing item proposal))))))))

(defun store-drop (wm edits)
  "Store EDITS, a drop's (DROP-EDITS). A window that leaves a cell takes its insertion hint
along, and the seats' memory of it there unless an embed of that cell shows it still; a
context it leaves blank is tidied away."
  (let ((departures
          (loop for (cell . forest) in edits
                for leaving = (set-difference (cell-windows cell) (forest-windows forest)
                                              :test #'eq)
                when leaving
                  do (expect-departure cell leaving)
                  and collect (cons cell leaving)
                do (store-collections cell (car forest) (cdr forest)))))
    (loop for (cell . leaving) in departures
          for gone = (set-difference leaving (forest-windows (shown-forest wm cell)) :test #'eq)
          when gone
            do (forget-cell-windows wm cell gone))
    (when departures (tidy-contexts wm))))

;;; Ending

(defun end-drag (seat)
  "End SEAT's drag: retire its recorded chrome press, make the slot :ending, then
send river op_end. The slot stays :ending until the next manage sequence begins,
so a start in this one cannot replace an op_end river is still to apply. Never
called inside a unit: it would send op_end before a possible rollback."
  (setf (seat-chrome-press seat) nil
        (seat-drag seat) :ending)
  (river-seat-v1-op-end (seat-proxy seat)))

(defun click-of-drag-p (drag)
  "True when the release of DRAG is a click: it never passed its threshold, and it is
live, as the release may come in one drain with what ends it."
  (and (not (drag-past-threshold-p drag))
       (drag-live-in-p *wm* drag)))

(defun release-windows-open-p (drag proposal)
  "True when no window PROPOSAL depends on, nor any window ITEM currently holds,
has closed (WINDOW-CLOSED-P)."
  (let ((resolved (destructuring-bind (tree . floating)
                      (shown-forest *wm* (drag-cell drag))
                    (resolved-item tree floating (drag-item drag)))))
    (notany #'window-closed-p
            (append (proposal-windows proposal)
                    (and resolved (item-windows resolved))))))

(defun release-drag-edits (seat drag instant)
  "The edits SEAT's DRAG makes on its release at INSTANT: the click, or the drop
or box write, as DRAG-FINISH describes. Run as one unit."
  (when (and instant (click-of-drag-p drag))
    (finish-click *wm* seat instant))
  (when (drag-past-threshold-p drag)
    (let ((proposal (drag-proposal drag))
          (cell (drag-cell drag)))
      (cond
        ((null proposal))
        ((eq :box (proposal-operation proposal))
         (when (and (not (multiple-value-call #'placing-p (held-drag seat)))
                    (drag-live-in-p *wm* drag))
           (write-carried-box *wm* seat drag)))
        ;; The proposal is the last frame's; the pointer may have left since.
        ((and (eq (cell-monitor *wm* cell) (pointer-monitor *wm* (drag-point drag)))
              (display-as-rendered-p *wm* (drag-point drag))
              (cell-plan-current-p *wm* cell)
              (drag-live-in-p *wm* drag)
              (release-windows-open-p drag proposal))
         (store-drop *wm* (drop-edits *wm* drag proposal)))))))

(defun drag-finish (seat &optional instant)
  "Finish SEAT's drag on river's op_release, which arrived at INSTANT: a running
drag still a click (CLICK-OF-DRAG-P) acts as one first (FINISH-CLICK), but not
without an INSTANT. Past its threshold a :move is decided by its stored
proposal: NIL ends; :box writes its whole float's box from the total motion when
it is still the live box and live; a placing proposal stores its DROP-EDITS (STORE-DROP) when the
release guards hold (the pointer at the drag's point still on the monitor of the
drag's cell, as a drop onto another output is refused, DISPLAY-AS-RENDERED-P there,
CELL-PLAN-CURRENT-P of the drag's cell, DRAG-LIVE-IN-P, and no closed window among
the proposal's dependency windows or ITEM's current windows). A drop leaves the focus and selection where they were.
The click and drop edit are one CALL-UNIT; every path retires the seat's
recorded chrome press and ends the drag, sending op_end, outside the unit and
whether or not it failed."
  (setf (seat-chrome-press seat) nil)
  (let ((drag (seat-drag seat)))
    (when (drag-p drag)
      (unwind-protect
           (call-unit "a drag's release" (lambda () (release-drag-edits seat drag instant))
                      :actor :user)
        (end-drag seat)))))

(defun settle-drags (wm)
  "End each running drag of WM whose premises no longer hold, and each :resize
while a zoomed float is drawn over the tiles (ZOOMED-FLOAT-DRAWN-P), where none
could start (QUE-009). MANAGE runs it right after ARRANGE, so a drag ends in the
sequence that broke it: a context switch, a lock, a closed window or any other
edit of its tree. The zoom is asked about only here, where every plan is
current: a step or a drop earlier in the sequence acts on the tiles the user
saw. A placing :move under a zoom runs on; its proposal is refused, not the
carry."
  (dolist (seat (wm-seats wm))
    (when (drag-running-p seat)
      (let ((drag (seat-drag seat)))
        (unless (and (drag-live-in-p wm drag)
                     (not (and (eq :resize (drag-kind drag))
                               (zoomed-float-drawn-p
                                (cell-stack wm (drag-cell drag))))))
          (end-drag seat))))))

(defun drop-plan (wm cell drawn)
  "The plan a carry in CELL of WM proposes on: CELL's stored plan less its closed
windows (OPEN-PLAN), less the windows CELL does not own (OWNED-WINDOWS), as a
higher tier or another display shows them, and less any layer not among DRAWN, the
cell's drawn layers."
  (let* ((open (open-plan (cell-plan cell)))
         (plan (plan-without open (items-without (mapcar #'car (plan-windows open))
                                                 (owned-windows wm cell)))))
    (if (rest drawn) plan (layer-plan plan (first drawn)))))

(defun drop-hint (wm drag proposal)
  "The HINT-BOX of DRAG's item dropped by PROPOSAL, in the cell of DRAG as it would be shown
after the DROP-EDITS, or NIL without any."
  (let ((cell (drag-cell drag))
        (edits (drop-edits wm drag proposal)))
    (when edits
      (destructuring-bind (tree . floating) (shown-forest-after wm cell edits)
        (hint-box drag
                  (plan-inputs-with (shown-plan-inputs wm cell)
                                    :tree tree :floating floating))))))

(defun placing-proposal (wm drag alt-p)
  "(values proposal hint) of DRAG, a placing :move past its threshold, with Alt
ALT-P: DROP-PROPOSAL over DROP-PLAN, with ABOVE the tiers of the pointer's display
over the cell's topmost drawn layer, then HINT-BOX over what CELL would show after its DROP-EDITS and the inputs
SHOWN-PLAN-INPUTS gathers; NIL NIL when any of the three is NIL."
  (let* ((cell (drag-cell drag))
         (drawn (drawn-layers wm cell))
         (above (tiers-above (pointer-tiers wm (drag-point drag)) cell
                             (car (last drawn))))
         (proposal (drop-proposal drag (drop-plan wm cell drawn) above alt-p
                                  :remembered (window-remembered-box
                                               (drag-window drag))
                                  :floating-drawn-p (and (member :floating drawn) t)))
         (hint (and proposal (drop-hint wm drag proposal))))
    (if hint (values proposal hint) (values nil nil))))

(defun frame-proposal (wm drag alt-p)
  "(values proposal hint) one frame stores for DRAG, a running :move, with Alt
ALT-P: (proposal :box) and no hint for a hold below the threshold that would be
a live box, and for a live box (PLACING-P false); nothing for any other hold, or
for a placing carry while a zoomed float is drawn over the tiles; else
PLACING-PROPOSAL."
  (cond ((not (drag-past-threshold-p drag))
         (values (and (carries-whole-float-p drag) (drag-floating-p drag) (not alt-p)
                      (proposal :box))
                 nil))
        ((not (placing-p drag alt-p)) (values (proposal :box) nil))
        ((zoomed-float-drawn-p (cell-stack wm (drag-cell drag))) (values nil nil))
        (t (placing-proposal wm drag alt-p))))

(defun propose-drops (wm)
  "Store in each running :move of WM's seats the proposal and hint its frame
prepares (FRAME-PROPOSAL of its HELD-DRAG), together (DRAG-PROPOSED). MANAGE
runs it right after SETTLE-DRAGS, so each is read against the plan ARRANGE
stored in this sequence. A carry that is a tile drag latches
WM-TILE-DRAG-SINCE-RENDER-P, so the render under way holds strips at rest."
  (dolist (seat (wm-seats wm))
    (let ((drag (seat-drag seat)))
      (when (and (drag-p drag) (eq :move (drag-kind drag)))
        (setf (seat-drag seat)
              (multiple-value-call #'drag-proposed drag
                (multiple-value-call #'frame-proposal wm (held-drag seat))))
        (when (multiple-value-call #'tile-drag-p (held-drag seat))
          (setf (wm-tile-drag-since-render-p wm) t))))))

(defun clear-ended-drags (wm)
  "Give each seat of WM whose slot holds :ending a NIL slot. MANAGE runs it before
its mailbox drains: river applied the op_end when the last sequence finished."
  (dolist (seat (wm-seats wm))
    (when (eq :ending (seat-drag seat))
      (setf (seat-drag seat) nil))))
