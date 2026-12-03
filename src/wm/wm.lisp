(in-package #:orrery.wm)

;;; WM state and the two protocol steps that act on it. Everything here runs
;;; on the WM thread; other threads reach it only through the mailbox.

(defstruct (window (:constructor make-window (proxy node)))
  "A river window and what orrery knows about it."
  proxy
  node
  (width 0 :type integer)          ; the size it actually took
  (height 0 :type integer)
  (new-p t)
  (closed-p nil))

(defstruct (output (:constructor make-output (proxy)))
  proxy
  (x 0 :type integer)
  (y 0 :type integer)
  (width 0 :type integer)
  (height 0 :type integer))

(defclass wm ()
  ((display :initarg :display :reader wm-display)
   (display-name :initarg :display-name :reader wm-display-name)
   (manager :initarg :manager :accessor wm-manager)
   (thread :accessor wm-thread)
   (mailbox :initform (make-mailbox) :reader wm-mailbox)
   (gate :initform (make-gate) :reader wm-gate
         :documentation "Other threads send requests through it; it closes
before the WM thread destroys the proxies and the display.")
   (finished-p :initform nil :accessor wm-finished-p)
   (stopping-p :initform nil :accessor wm-stopping-p
               :documentation "True once END-SESSION has asked river to stop.")
   (outputs :initform '() :accessor wm-outputs)
   (windows :initform '() :accessor wm-windows
            :documentation "Every window river has announced and not yet
reported closed, in arrival order. Where each one goes is the cell's business.")
   (cell :initarg :cell :initform (make-cell) :reader wm-cell
         :documentation "The layout tree and its plan. Find it with CURRENT-CELL.")
   (seats :initform '() :accessor wm-seats
          :documentation "Seat records in arrival order: the first live one
is the primary seat.")
   (xkb-bindings :initarg :xkb-bindings :reader wm-xkb-bindings
                 :documentation "The river_xkb_bindings_v1 global proxy.")))

(defun wm-area (wm)
  "The area to lay windows out in: the first output river has sized."
  (let ((output (find-if #'plusp (wm-outputs wm) :key #'output-width)))
    (when output
      (rect (output-x output) (output-y output)
            (output-width output) (output-height output)))))

;;; Manage sequence: window management state.

(defun end-session (wm)
  "Ask river to end window management. Call it only in a manage sequence:
MANAGE then sends nothing more in that sequence, since river leaves objects
created after the stop uncreated, and using them is a protocol error (ISS-005).
A second call, say from two concurrent STOPs, sends nothing."
  (unless (wm-stopping-p wm)
    (river-window-manager-v1-stop (wm-manager wm))
    (setf (wm-stopping-p wm) t)))

(defun manage (wm)
  (run-contained (take-all (wm-mailbox wm)))
  (unless (wm-stopping-p wm)
    (reap-closed-windows wm)
    (adopt-new-windows wm)
    (reconcile-bindings wm)
    (reap-removed-seats wm)
    (arrange wm)
    (send-focus wm)))

;;; Reap and adopt: the windows river closed leave the tree, new ones enter it.

(defun reap-closed-windows (wm)
  "Drop every window river reported closed: first from the tree (and the stale
plan with it), then destroy its proxies and forget it in every seat."
  (let ((closed (remove-if-not #'window-closed-p (wm-windows wm))))
    (when closed
      (cell-remove-windows (current-cell wm) closed)
      (dolist (window closed)
        (river-node-v1-destroy (window-node window))
        (river-window-v1-destroy (window-proxy window))
        ;; Each seat falls back to the next window in its own history.
        (forget-window wm window))
      (setf (wm-windows wm) (remove-if #'window-closed-p (wm-windows wm))))))

(defun primary-focus (wm)
  "The window the primary seat of WM has in focus, or NIL."
  (first (primary-focus-history wm)))

(defun primary-focus-history (wm)
  "The focus history of the primary seat of WM, most recent first; '() without
a seat."
  ;; The seat struct is defined later, in seat.lisp.
  (declare (notinline seat-focus-history))
  (let ((seat (primary-seat wm)))
    (and seat (seat-focus-history seat))))

(defun adopt-window (wm window)
  "Insert WINDOW into the current cell's tree where *NEW-WINDOW-POSITION* puts
it relative to the primary seat's focus, then give that seat the focus on it.
Sends nothing and leaves the window struct alone."
  (let ((position (insert-position *new-window-position* (primary-focus wm)))
        (seat (primary-seat wm)))
    (edit-tree (current-cell wm)
               (lambda (tree) (tree-insert tree window position)))
    (when seat (focus-window seat window))))

(defun adopt-new-windows (wm)
  "Adopt each window river announced since the last manage sequence, and tile
it."
  (dolist (window (wm-windows wm))
    (when (window-new-p window)
      (adopt-window wm window)
      ;; Tiled windows fill the size proposed, rather than snapping to
      ;; their own increments (a terminal's cell grid, say).
      (river-window-v1-set-tiled (window-proxy window) '(:top :bottom :left :right))
      (setf (window-new-p window) nil))))

;;; Arrange and render: evaluate the tree once per manage sequence, then send
;;; the operations the plan implies. The appliers make no decisions.

(defun evaluate-or-warn (cell area history)
  "The plan of CELL's tree in AREA, or '() after warning when evaluation fails."
  (handler-case (evaluate (cell-tree cell) area history)
    (error (condition)
      (warn "orrery: arrange failed: ~A" condition)
      '())))

(defun arrange (wm)
  "Re-evaluate the current cell's plan in WM's area and propose each window's
size. Without an area, or when evaluation fails, the plan is empty."
  (let ((cell (current-cell wm))
        (area (wm-area wm)))
    (setf (cell-%plan cell) '())
    (when area
      (setf (cell-%plan cell)
            (evaluate-or-warn cell area (primary-focus-history wm))))
    (mapc #'send-operation (arrange-operations (cell-plan cell)))))

;;; Appliers: the river requests a plan's operations stand for.

(defun send-operation (operation)
  "Send the river request for OPERATION, a plan operation."
  (destructuring-bind (kind window &rest arguments) operation
    (ecase kind
      (:propose (apply #'river-window-v1-propose-dimensions (window-proxy window) arguments))
      (:show (river-window-v1-show (window-proxy window)))
      (:hide (river-window-v1-hide (window-proxy window)))
      (:position (apply #'river-node-v1-set-position (window-node window) arguments))
      (:top (river-node-v1-place-top (window-node window))))))

;;; Render sequence: rendering state.

(defun window-size (window)
  "The size WINDOW last reported: (values width height)."
  (values (window-width window) (window-height window)))

(defun render (wm)
  "Put the current cell's plan on screen."
  (mapc #'send-operation
        (render-operations (cell-plan (current-cell wm)) #'window-size
                           (primary-focus wm))))
