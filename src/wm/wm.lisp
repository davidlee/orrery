(in-package #:orrery.wm)

;;; WM state and the two protocol steps that act on it. Everything here runs
;;; on the WM thread; other threads reach it only through the mailbox.

(defstruct (window (:constructor make-window (proxy node)))
  "A river window and what orrery knows about it."
  proxy
  node
  (rect nil :type (or null rect))  ; where the layout put it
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
   (finished-p :initform nil :accessor wm-finished-p)
   (seat :initform nil :accessor wm-seat)
   (outputs :initform '() :accessor wm-outputs)
   (windows :initform '() :accessor wm-windows
            :documentation "In arrival order: the first is the master.")
   (focus :initform nil :accessor wm-focus)))

(defvar *wm* nil
  "The running WM, or NIL.")

(defun wm-area (wm)
  "The area to lay windows out in: the first output river has sized."
  (let ((output (find-if #'plusp (wm-outputs wm) :key #'output-width)))
    (when output
      (rect (output-x output) (output-y output)
            (output-width output) (output-height output)))))

;;; Manage sequence: window management state.

(defun manage (wm)
  (mapc #'funcall (take-all (wm-mailbox wm)))
  (reap-closed-windows wm)
  (adopt-new-windows wm)
  (arrange wm)
  (when (and (wm-seat wm) (wm-focus wm))
    (river-seat-v1-focus-window (wm-seat wm) (window-proxy (wm-focus wm)))))

(defun reap-closed-windows (wm)
  (let ((closed (remove-if-not #'window-closed-p (wm-windows wm))))
    (when closed
      (dolist (window closed)
        (river-node-v1-destroy (window-node window))
        (river-window-v1-destroy (window-proxy window)))
      (setf (wm-windows wm) (set-difference (wm-windows wm) closed))
      (when (member (wm-focus wm) closed)
        (setf (wm-focus wm) (car (last (wm-windows wm))))))))

(defun adopt-new-windows (wm)
  (dolist (window (wm-windows wm))
    (when (window-new-p window)
      (setf (window-new-p window) nil
            (wm-focus wm) window)
      ;; Tiled windows fill the size proposed, rather than snapping to
      ;; their own increments (a terminal's cell grid, say).
      (river-window-v1-set-tiled (window-proxy window) '(:top :bottom :left :right)))))

(defun arrange (wm)
  (let ((area (wm-area wm))
        (windows (wm-windows wm)))
    (when area
      (loop for window in windows
            for rect in (funcall *layout* (length windows) area)
            do (setf (window-rect window) rect)
               (river-window-v1-propose-dimensions
                (window-proxy window) (rect-width rect) (rect-height rect))))))

;;; Render sequence: rendering state.

(defun render (wm)
  (dolist (window (wm-windows wm))
    (let ((rect (window-rect window)))
      (when rect
        (river-node-v1-set-position (window-node window) (rect-x rect) (rect-y rect))))))
