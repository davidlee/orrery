(in-package #:orrery.commands)

;;; Commands: functions of no arguments that act on the current seat's focused
;;; window in the current cell, and the default root keymap that binds them.
;;; See design § Commands.

(defvar *resize-step* 1/20
  "The share of its container's extent that a grow-* or shrink-* command moves
one edge of the focused window by.")

(defun focused-window ()
  "The current seat's focused window, or NIL when there is no seat or no focus."
  (let ((seat (current-seat)))
    (and seat (seat-focus seat))))

(defun edit-focused-window (function &rest arguments)
  "When a window is focused, edit the current cell's tree to
\(FUNCTION tree window . ARGUMENTS)."
  (let ((window (focused-window)))
    (when window
      (edit-tree (current-cell)
                 (lambda (tree) (apply function tree window arguments))))))

(defun next-layout (rule)
  "The rule after RULE in *LAYOUTS*, wrapping; the first when RULE is not listed."
  (or (neighbour *layouts* rule :next :wrap t)
      (first *layouts*)))

(defun focus-in-tree-order (direction)
  "Focus the window DIRECTION (:next or :previous) of the focused one in the
current cell's tree order, wrapping. Does nothing without a focus in the tree."
  (let ((window (focused-window)))
    (when window
      (let ((target (neighbour (tree-windows (cell-tree (current-cell)))
                               window direction :wrap t)))
        (when target
          (focus-window (current-seat) target))))))

(defun spawn-terminal ()
  "Start a terminal, foot. Safe to call from any thread."
  (spawn "foot"))

(defun focus-last ()
  "Focus the current seat's previously focused window, if it has one. Runs on
the WM thread: bind it to a key, or call (call-in-wm #'focus-last)."
  (let ((seat (current-seat)))
    (when seat
      (let ((window (previous-window seat)))
        (when window
          (focus-window seat window))))))

(defun focus-next ()
  "Focus the window after the focused one in tree order, wrapping. Runs on the
WM thread: bind it to a key, or call (call-in-wm #'focus-next)."
  (focus-in-tree-order :next))

(defun focus-previous ()
  "Focus the window before the focused one in tree order, wrapping. Runs on the
WM thread: bind it to a key, or call (call-in-wm #'focus-previous)."
  (focus-in-tree-order :previous))

(defun close-window ()
  "Ask river to close the current seat's focused window, if it has one. Runs
on the WM thread: bind it to a key, or call
(call-in-wm #'close-window)."
  (let ((window (focused-window)))
    (when window
      (request-close window))))

(defun swap-next ()
  "Exchange the focused window with its next sibling, without wrapping. Runs on
the WM thread: bind it to a key, or call (call-in-wm #'swap-next)."
  (edit-focused-window #'tree-swap :next))

(defun swap-previous ()
  "Exchange the focused window with its previous sibling, without wrapping.
Runs on the WM thread: bind it to a key, or call
\(call-in-wm #'swap-previous)."
  (edit-focused-window #'tree-swap :previous))

(defun promote ()
  "Move the focused window to first place among its siblings. Runs on the WM
thread: bind it to a key, or call (call-in-wm #'promote)."
  (edit-focused-window #'tree-promote))

(defun set-layout (rule)
  "Set the rule of the container holding the focused window (the root without
a focus) to RULE. Runs on the WM thread: bind it to a key, or call
\(call-in-wm (lambda () (set-layout rule)))."
  (let ((window (focused-window)))
    (edit-tree (current-cell)
               (lambda (tree) (tree-set-rule tree window rule)))))

(defun cycle-layout ()
  "Set the rule of the container holding the focused window (the root without a
focus) to the next in *LAYOUTS*. Runs on the WM thread: bind it to a key, or
call (call-in-wm #'cycle-layout)."
  (let ((window (focused-window)))
    (edit-tree (current-cell)
               (lambda (tree)
                 (tree-set-rule tree window
                                (next-layout (container-rule
                                              (tree-container-of tree window))))))))

(defun move-edge (edge delta)
  "Move EDGE (:left, :right, :top or :bottom) of the focused window by DELTA, a
share of its container; positive grows the window. Runs on the WM thread: bind
it to a key, or call (call-in-wm (lambda () (move-edge edge delta)))."
  (edit-focused-window #'tree-move-edge edge delta))

(defmacro define-resize-command (name edge sign)
  "Define the command NAME, which moves EDGE of the focused window by SIGN
\(1 or -1) times *RESIZE-STEP*."
  `(defun ,name ()
     ,(format nil "~:[Shrink~;Grow~] the focused window by one *RESIZE-STEP* at ~
its ~(~A~) edge. Runs on the WM thread: bind it to a key, or call ~
\(call-in-wm #'~(~A~))."
              (plusp sign) edge name)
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
  ("Super+w" cycle-layout)
  ("Super+Ctrl+Left" grow-left)
  ("Super+Ctrl+Right" grow-right)
  ("Super+Ctrl+Up" grow-up)
  ("Super+Ctrl+Down" grow-down)
  ("Super+Ctrl+Shift+Left" shrink-left)
  ("Super+Ctrl+Shift+Right" shrink-right)
  ("Super+Ctrl+Shift+Up" shrink-up)
  ("Super+Ctrl+Shift+Down" shrink-down))
