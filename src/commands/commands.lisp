(in-package #:orrery.commands)

;;; Commands: functions of no arguments that act on the current seat's focused
;;; window in the current cell, and the default root keymap that binds them.
;;; See design § Commands.
;;;
;;; Commands run on the WM thread: bind one to a key, or call it through
;;; call-in-wm, as in (call-in-wm #'focus-next).

(defvar *resize-step* 1/20
  "The share of its container's extent that a grow-* or shrink-* command moves
one edge of the focused window by.")

(defun edit-focused-window (function &rest arguments)
  "When a window is focused, edit the current cell's tree to
\(FUNCTION tree window . ARGUMENTS)."
  (let ((window (seat-focus (current-seat))))
    (when window
      (edit-tree (current-cell)
                 (lambda (tree) (apply function tree window arguments))))))

(defun next-rule (rule)
  "The rule after RULE in *RULES*, wrapping; the first when RULE is not listed."
  (or (neighbour *rules* rule :next :wrap t)
      (first *rules*)))

(defun focus-in-tree-order (direction)
  "Focus the window DIRECTION (:next or :previous) of the focused one in the
current cell's tree order, wrapping. Does nothing without a focus in the tree."
  (let ((window (seat-focus (current-seat))))
    (when window
      (let ((target (neighbour (tree-windows (cell-tree (current-cell)))
                               window direction :wrap t)))
        (when target
          (focus-window (current-seat) target))))))

(defun spawn-terminal ()
  "Start a terminal, foot. Safe to call from any thread."
  (spawn "foot"))

(defun focus-last ()
  "Focus the current seat's previously focused window, if it has one."
  (let ((seat (current-seat)))
    (when seat
      (let ((window (previous-window seat)))
        (when window
          (focus-window seat window))))))

(defun focus-next ()
  "Focus the window after the focused one in tree order, wrapping."
  (focus-in-tree-order :next))

(defun focus-previous ()
  "Focus the window before the focused one in tree order, wrapping."
  (focus-in-tree-order :previous))

(defun close-window ()
  "Ask river to close the current seat's focused window, if it has one."
  (let ((window (seat-focus (current-seat))))
    (when window
      (request-close window))))

(defun swap-next ()
  "Exchange the focused window with its next sibling, without wrapping."
  (edit-focused-window #'tree-swap :next))

(defun swap-previous ()
  "Exchange the focused window with its previous sibling, without wrapping."
  (edit-focused-window #'tree-swap :previous))

(defun promote ()
  "Move the focused window to first place among its siblings."
  (edit-focused-window #'tree-promote))

(defun focused-target ()
  "The focused window, or :root without a focus."
  (or (seat-focus (current-seat)) :root))

(defun set-rule (rule &optional (target (focused-target)))
  "Set the rule of the container TARGET names (:root, or the container holding
a window; by default the focused window, or :root without a focus) to RULE, so
the container takes the layout RULE supplies. Nothing changes when TARGET is a
window not in the tree."
  (edit-tree (current-cell)
             (lambda (tree) (tree-set-rule tree target rule))))

(defun cycle-rule (&optional (target (focused-target)))
  "Set the rule of the container TARGET names, as for SET-RULE, to the one after
its rule in *RULES*. Nothing changes when TARGET is a window not in the tree."
  (let ((container (tree-container-of (cell-tree (current-cell)) target)))
    (when container
      (set-rule (next-rule (container-rule container)) target))))

(defun move-edge (edge delta)
  "Move EDGE (:left, :right, :top or :bottom) of the focused window by DELTA, a
share of its container; positive grows the window."
  (edit-focused-window #'tree-move-edge edge delta))

(defmacro define-resize-command (name edge sign)
  "Define the command NAME, which moves EDGE of the focused window by SIGN
\(1 or -1) times *RESIZE-STEP*."
  `(defun ,name ()
     "Move one edge of the focused window by *RESIZE-STEP*: the command's name
says which edge, and whether the window grows or shrinks."
     (move-edge ,edge ,(if (plusp sign) '*resize-step* '(- *resize-step*)))))

(define-resize-command grow-left :left 1)
(define-resize-command grow-right :right 1)
(define-resize-command grow-up :top 1)
(define-resize-command grow-down :bottom 1)
(define-resize-command shrink-left :left -1)
(define-resize-command shrink-right :right -1)
(define-resize-command shrink-up :top -1)
(define-resize-command shrink-down :bottom -1)

;; Super+Tab is a placeholder: IMP-006's MRU switcher takes it over.
(defkeymap *root-keymap*
  ("Super+Return" spawn-terminal)
  ("Super+Tab" focus-last)
  ("Super+Shift+q" close-window)
  ("Super+Right" focus-next)
  ("Super+Left" focus-previous)
  ("Super+Shift+Right" swap-next)
  ("Super+Shift+Left" swap-previous)
  ("Super+Shift+Return" promote)
  ("Super+w" cycle-rule)
  ("Super+Ctrl+Left" grow-left)
  ("Super+Ctrl+Right" grow-right)
  ("Super+Ctrl+Up" grow-up)
  ("Super+Ctrl+Down" grow-down)
  ("Super+Ctrl+Shift+Left" shrink-left)
  ("Super+Ctrl+Shift+Right" shrink-right)
  ("Super+Ctrl+Shift+Up" shrink-up)
  ("Super+Ctrl+Shift+Down" shrink-down))
