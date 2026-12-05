(in-package #:orrery.commands)

;;; Commands: functions of no arguments that act on the current seat's focused
;;; window in the current cell, and the default root keymap that binds them.
;;; The directional functions (focus, move, split, group) take a side; each
;;; has four commands, one per side, for keys. Placement is decided in the
;;; model (ADR-003): these only gather the inputs and apply the result.
;;; See design § Commands and bindings.
;;;
;;; Commands run on the WM thread: bind one to a key, or call it through
;;; call-in-wm, as in (call-in-wm #'focus-next).

(defvar *resize-step* 1/20
  "The share of the extent of the container whose edge moves (the focused
window's container, or the ancestor the edge climbs to) that a grow-* or
shrink-* command moves one edge of the focused window by.")

(defvar *entry-policy* :after-recent
  "Where a window that MOVE carries into a container across its axis lands
among the container's children: :after-recent, after the child holding the
invoking seat's most recently focused window (the first child when it focused
none there), or :last, at the end. See ENTRY-ANCHOR.")

(defun focused-window ()
  "The current seat's focused window in the current cell, or nil, as without a
seat."
  (seat-focus (current-seat) (current-cell)))

(defun edit-focused-window (function &rest arguments)
  "When a window is focused, edit the current cell's tree to
\(FUNCTION tree window . ARGUMENTS)."
  (let ((window (focused-window)))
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
  (let ((window (focused-window)))
    (when window
      (let ((target (neighbour (tree-windows (cell-tree (current-cell)))
                               window direction :wrap t)))
        (when target
          (focus-window (current-seat) (current-cell) target))))))

(defun spawn-terminal ()
  "Start a terminal, foot. Safe to call from any thread."
  (spawn "foot"))

(defun toggle-bar ()
  "Hide noctalia's bar, or show it again. Hidden, it gives up its reserved
space, and windows take it. Safe to call from any thread."
  (spawn "noctalia msg bar-toggle"))

(defun focus-last ()
  "Focus the current seat's previously focused window, if it has one."
  (let ((seat (current-seat))
        (cell (current-cell)))
    (when seat
      (let ((window (previous-window seat cell)))
        (when window
          (focus-window seat cell window))))))

(defun enter-keymap (keymap-symbol)
  "Make KEYMAP-SYMBOL the current seat's mode; does nothing without a seat."
  (let ((seat (current-seat)))
    (when seat
      (enter-mode seat keymap-symbol))))

;; Keep the export in orrery.wm: seat-active-keymap names this symbol as data.
(defun leave-keymap ()
  "Return the current seat to root, discarding a pending switch."
  (let ((seat (current-seat)))
    (when seat
      (leave-mode seat))))

(defconstant +switch-window-keymap+ '*switcher-keymap*
  "The keymap SWITCH-WINDOW enters, by name.")

(defun switch-window ()
  "Start a pending switch on the current seat at its previous window, and
enter *SWITCHER-KEYMAP*. Does nothing with fewer than two windows."
  (let ((seat (current-seat)))
    (when seat
      (let ((switch (start-switch (history-in (seat-history seat)
                                              (current-cell)))))
        (when switch
          (enter-mode seat +switch-window-keymap+ switch))))))

(setf (entered-keymap 'switch-window) +switch-window-keymap+)

(defun switch-next ()
  "Move the current seat's pending switch to the next older window."
  (let ((seat (current-seat)))
    (when seat
      (step-switch seat :next))))

(defun switch-previous ()
  "Move the current seat's pending switch one place newer, wrapping."
  (let ((seat (current-seat)))
    (when seat
      (step-switch seat :previous))))

(defun focus-next ()
  "Focus the window after the focused one in tree order, wrapping."
  (focus-in-tree-order :next))

(defun focus-previous ()
  "Focus the window before the focused one in tree order, wrapping."
  (focus-in-tree-order :previous))

(defun close-window ()
  "Ask river to close the current seat's focused window, if it has one."
  (let ((window (focused-window)))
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

(defun change-selection (function)
  "Store in the current seat the selection FUNCTION returns from the seat's
selection, the current cell's tree, the seat's focus and its stored history.
Does nothing without a seat."
  (let ((seat (current-seat)))
    (when seat
      (setf (seat-selection seat)
            (funcall function (seat-selection seat) (cell-tree (current-cell))
                     (seat-focus seat (current-cell))
                     (seat-stored-history seat))))))

(defun select-parent ()
  "Select the container one level above the current seat's selection, stopping
at the root."
  (change-selection #'raise-selection))

(defun select-child ()
  "Select one level below the current seat's selection, stopping at the
focused window."
  (change-selection #'lower-selection))

(defun edit-selected-container (fn)
  "Apply FN, container to container, to the container the current seat's
selection stands for in the current cell, and keep the selection (DEC-073):
the new tree goes to the cell, the new selection to the seat. Without a seat,
edits the root."
  (let ((seat (current-seat))
        (cell (current-cell))
        (kept nil))
    (edit-tree cell
               (lambda (tree)
                 (multiple-value-bind (new-tree selection)
                     (edit-through-selection (seat-selection seat) tree
                                             (seat-focus seat cell)
                                             (seat-stored-history seat) fn)
                   (setf kept selection)
                   new-tree)))
    (when seat
      (setf (seat-selection seat) kept))))

(defun edit-command-container (fn target target-p)
  "With TARGET-P, apply FN to the container TARGET names (DEC-020); the edit
voids the selection. Otherwise apply it through the current seat's selection."
  (if target-p
      (edit-tree (current-cell) (lambda (tree) (edit-container tree target fn)))
      (edit-selected-container fn)))

(defun set-rule (rule &optional (target nil target-p))
  "Set the rule of a container to RULE, so the container takes the layout RULE
supplies: with TARGET, that of the container TARGET names (:root, or the
container holding a window); by default the container the current seat's
selection stands for: without one, the container holding the focused window,
or the root without a focus. Nothing changes when TARGET is a window not in
the tree."
  (check-type rule symbol)
  (edit-command-container (lambda (container)
                            (container-with-rule container rule))
                          target target-p))

(defun cycle-rule (&optional (target nil target-p))
  "Set the rule of a container, as for SET-RULE, to the one after its rule in
*RULES*: with TARGET the container TARGET names, by default the container the
current seat's selection stands for. Nothing changes when TARGET is a window
not in the tree."
  (edit-command-container (lambda (container)
                            (container-with-rule container
                                                 (next-rule
                                                  (container-rule container))))
                          target target-p))

(defun move-edge (edge delta)
  "Move EDGE (:left, :right, :top or :bottom) of the focused window by DELTA, a
share of the extent of the container whose edge moves; positive grows the
window."
  (edit-focused-window #'tree-move-edge edge delta))

(defun cycle-root-rule ()
  "Set the root container's rule to the one after it in *RULES*. Reaches the
root when it has no window child to focus."
  (cycle-rule :root))

;;; The style

(defun set-style (&rest changes)
  "Change the style by CHANGES, as for STYLE-WITH, and return the new style.
While orrery runs, the manage sequence carrying the call arranges with the new
style, so it shows at once. Before orrery runs it only stores the copy (an
init file uses the same call). A plain SETF of *STYLE* takes effect at the next
manage sequence. An invalid value signals here, and nothing is changed."
  ;; Validity depends on each value alone, so check it in the caller's thread.
  (apply #'style-with (make-style) changes)
  (flet ((update ()
           (setf *style* (apply #'style-with *style* changes))))
    ;; NOT-RUNNING means the WM thread will never run UPDATE, so it is safe
    ;; to run here.
    (handler-case (call-in-wm #'update)
      (not-running () (update)))))

;;; The directional functions: each takes a side, :left, :right, :top or
;;; :bottom, and acts in the current cell.

(defun focused-neighbour (side)
  "The window on SIDE of the focused window in the current cell's fresh plan,
or NIL, as without a focus."
  (let ((window (focused-window)))
    (and window (plan-neighbour (fresh-plan) window side))))

(defun focus (side)
  "Focus the window on SIDE of the focused one in the current cell's fresh
plan, if there is one."
  (let ((target (focused-neighbour side)))
    (when target
      (focus-window (current-seat) (current-cell) target))))

(defun move (side)
  "Move the focused window towards SIDE in the tree. A window carried into a
container across its axis lands where *ENTRY-POLICY* says, judged by the
invoking seat's focus history."
  (edit-focused-window #'tree-move side
                       :history (seat-focus-history (current-seat) (current-cell))
                       :entry-policy *entry-policy*))

(defun split (side)
  "Hint that the current cell's next new window goes on SIDE of the focused
window, if that window still has the primary seat's focus when the new one
arrives."
  (let ((window (focused-window)))
    (when window
      (set-hint (current-cell) window side))))

(defun group (side &optional (rule (side-rule side)))
  "Put the focused window and its neighbour on SIDE in the fresh plan into a new
container of RULE, in the order they lie on SIDE. RULE defaults to share-h for
:left and :right, share-v for :top and :bottom. Nothing changes without a
neighbour."
  (let ((partner (focused-neighbour side)))
    (when partner
      (edit-focused-window
       (lambda (tree window)
         (tree-group tree window (side-ordered side partner window) rule))))))

;;; Commands of no arguments, one per direction, so a key can bind them.

(defmacro define-side-commands (name (side) docstring &body body)
  "Define the commands NAME-left, NAME-right, NAME-up and NAME-down, of no
arguments, each running BODY with SIDE bound to :left, :right, :top or :bottom.
DOCSTRING describes the family in terms of SIDE."
  `(progn
     ,@(loop for (direction value) in '(("LEFT" :left) ("RIGHT" :right)
                                        ("UP" :top) ("DOWN" :bottom))
             collect `(defun ,(intern (concatenate 'string (symbol-name name) "-" direction)
                                      (symbol-package name))
                          ()
                        ,(format nil "~A~%~%SIDE is :~(~A~)." docstring
                                 (symbol-name value))
                        (let ((,side ,value))
                          ,@body)))))

(define-side-commands focus (side)
                      "Focus the window on SIDE of the focused one."
  (focus side))

(define-side-commands move (side)
                      "Move the focused window towards SIDE."
  (move side))

(define-side-commands split (side)
                      "Hint that the next new window goes on SIDE of the focused one."
  (split side))

(define-side-commands group (side)
                      "Group the focused window with its neighbour on SIDE."
  (group side))

(define-side-commands grow (side)
                      "Grow the focused window by moving its SIDE edge out by *RESIZE-STEP*."
  (move-edge side *resize-step*))

(define-side-commands shrink (side)
                      "Shrink the focused window by moving its SIDE edge in by *RESIZE-STEP*."
  (move-edge side (- *resize-step*)))

(defkeymap (*switcher-keymap* :exit (:release "Super"))
  ("Super+Tab" switch-next)
  ("Super+Shift+Tab" switch-previous))

(defkeymap (*passthrough-keymap* :exit :sticky :cancel nil :eat nil)
  ("Super+Escape" leave-keymap))

(defkeymap (split-mode)
  ("space" leave-keymap)
  ("Super+Left" split-left)
  ("Super+Down" split-down)
  ("Super+Up" split-up)
  ("Super+Right" split-right))

(defkeymap (group-mode)
  ("space" leave-keymap)
  ("Super+Left" group-left)
  ("Super+Down" group-down)
  ("Super+Up" group-up)
  ("Super+Right" group-right))

(defkeymap (resize-mode :exit :sticky :eat nil)
  ("space" leave-keymap)
  ("Left" grow-left)
  ("Down" grow-down)
  ("Up" grow-up)
  ("Right" grow-right)

  ("Shift+Left" shrink-left)
  ("Shift+Down" shrink-down)
  ("Shift+Up" shrink-up)
  ("Shift+Right" shrink-right)

  ;; hax - allow basic navigation
  ;; ideally we'd support 'transparency' for bind layers
  ("Super+Left" focus-left)
  ("Super+Right" focus-right)
  ("Super+Up" focus-up)
  ("Super+Down" focus-down)
  ("Super+Shift+Left" move-left)
  ("Super+Shift+Right" move-right)
  ("Super+Shift+Up" move-up)
  ("Super+Shift+Down" move-down))

(defkeymap *root-keymap*
  ("Super+Left" focus-left)
  ("Super+Right" focus-right)
  ("Super+Up" focus-up)
  ("Super+Down" focus-down)
  ("Super+Shift+Left" move-left)
  ("Super+Shift+Right" move-right)
  ("Super+Shift+Up" move-up)
  ("Super+Shift+Down" move-down)

  ("Super+s" split-mode)
  ("Super+g" group-mode)
  ("Super+r" resize-mode)
  ("Super+b" toggle-bar)

  ("Super+Next" focus-next)
  ("Super+Prior" focus-previous)
  ("Super+Shift+Next" swap-next)
  ("Super+Shift+Prior" swap-previous)
  ("Super+w" cycle-rule)
  ("Super+Shift+w" cycle-root-rule)
  ("Super+i" select-parent)
  ("Super+Shift+i" select-child)
  ("Super+Return" spawn-terminal)
  ("Super+Tab" switch-window)
  ("Super+Shift+q" close-window)
  ("Super+Shift+Return" promote)
  ("Super+Escape" *passthrough-keymap*))
