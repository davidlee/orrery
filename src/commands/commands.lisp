(in-package #:orrery.commands)

;;; Commands: functions of no arguments that act on the current seat's selected
;;; item in the focused cell (its focused window, or the container its selection
;;; outlines), and the default root keymap that binds them.
;;; The directional functions (focus, move, split, group) take a side; each
;;; has four commands, one per side, for keys. Placement is decided in the
;;; model (ADR-003): these only gather the inputs and apply the result.
;;; See design § Commands and bindings.
;;;
;;; Commands run on the WM thread: bind one to a key, or call it through
;;; call-in-wm, as in (call-in-wm #'focus-next).

(defvar *resize-step* 1/20
  "The share of an extent that one press of a step command moves: a grow-*,
shrink-* or move-* on a float moves the float's box by this share of the box's
own extent, and on a tiled item by this share of the extent of the container
whose edge moves (the selected item's container, or the ancestor the edge
climbs to; for a strip, the viewport).")

(defvar *column-width-presets* '(1/5 1/4 1/3 1/2 2/3)
  "The widths CYCLE-COLUMN-WIDTH steps a column through, in order, as fractions
of the viewport: distinct rationals above 0 and at most 2, or nil to turn the
command off. A strip whose root has a :widths param uses that list instead, nil
included. Read when the command runs.")

(defvar *share-presets* '(1/3 1/2 2/3)
  "The shares CYCLE-SHARE steps the selection through, in order, as fractions of
its container's extent along the container's axis: distinct rationals above 0
and below 1, or nil to turn the command off. Read when the command runs.")

(defvar *entry-policy* :last
  "Where a window that JOIN carries into a container across its axis lands
among the container's open children: :last, after the last one, or :after-recent,
after the one holding the invoking seat's most recently focused window (the first
when it focused none there). Tabs, an overlay and a master-stack do not ask. See
ENTRY-PREDECESSOR.")

(defvar *jump-behind-hold* :release
  "What a jump to a window does when its display holds another context than the window's
(TOGGLE-HOLD), so that no display shows the window: :release, end that hold and go there;
:bring, move the window to a display that shows its context, or would once it is switched
to, and keep the hold, the jump being refused when there is none; :refuse, change nothing
and say which display is held. A window that some display shows is focused there, and a jump
takes a display that is not so held first. Read when the command runs. See SHOW-CELL.")

(defun focused-window ()
  "The window the current seat's keyboard is on, or nil, as without a seat: the
pin as readily as a tile (KEYBOARD-FOCUS)."
  (nth-value 0 (keyboard-focus (current-seat))))

(defun focusing-seat ()
  "The current seat, or NIL, its pending switch or step discarded. A command that moves
the focus binds its seat with this before it reads the focused window, so it measures
from the committed focus, not the preview (DEC-463)."
  (let ((seat (current-seat)))
    (discard-pending seat)
    seat))

(defun focused-cell ()
  "The cell the current seat's keyboard is in, or the presented cell without a
seat: where the focus and the selection are (KEYBOARD-FOCUS)."
  (or (nth-value 1 (keyboard-focus (current-seat)))
      (presented-cell)))

(defun shown-holder (window)
  "The cell a command that moves WINDOW takes it from: the one that shows it, or the home
of the embed that does there (HOLDING-CELL). NIL when no shown cell shows it."
  (when-let ((cell (showing-cell window)))
    (holding-cell cell window)))

(defun focus-holder ()
  "The cell that holds the window the keyboard is on: the one the keyboard is in, or the
home of the embed that shows the window there (HOLDING-CELL)."
  (holding-cell (focused-cell) (focused-window)))

(defun holding-context (window)
  "The context of WINDOW's SHOWN-HOLDER, or NIL when no shown cell shows it."
  (when-let ((cell (shown-holder window)))
    (cell-context *wm* cell)))

(defun focused-context ()
  "The context of the FOCUS-HOLDER: the one that holds the window the keyboard is on."
  (cell-context *wm* (focus-holder)))

(defun source-cell (window context)
  "The cell of CONTEXT, a source a command was given, that it takes WINDOW from: the
SHOWN-HOLDER when that is CONTEXT's, else the one where WINDOW can be drawn
\(CELL-WITH-WINDOW), else CONTEXT's for the focused monitor, from which the move is
refused."
  (let ((shown (shown-holder window)))
    (cond ((and shown (eq context (cell-context *wm* shown))) shown)
          ((cell-with-window *wm* context window))
          (t (context-cell context (focused-monitor))))))

(defun keyboard-on-overlay-p ()
  "True when the current seat's keyboard is in an overlay cell: the pinned
cell's or a pad's (OVERLAY-CELL-P)."
  (overlay-cell-p *wm* (focused-cell)))

(defun follow-out-of-overlay (window cell)
  "Give the current seat's keyboard back to WINDOW, which it had in the overlay CELL, when
the display of CELL shows it: in CELL still, or in a cell that is not an overlay's. Not to
a different overlay, which would take the keyboard into another tier, nor on another
display, where the user is not."
  (let* ((monitor (cell-monitor *wm* cell))
         (showing (showing-cell window *wm* monitor)))
    (when (and showing
               (eq monitor (cell-monitor *wm* showing))
               (or (eq cell showing) (not (overlay-cell-p *wm* showing))))
      (take-focus (current-seat) window *wm* monitor))))

(defmacro with-overlay-focus (&body body)
  "Run BODY and answer what it answers. When the keyboard was in an overlay
before, and BODY took it away, give it back to that window on the same display
\(FOLLOW-OUT-OF-OVERLAY): the keyboard follows the window out of an overlay into the base.
It never acts when the keyboard was in the base before: re-taking focus there would
replace the stored history and void a selected run (DEC-083)."
  (let ((window (gensym "WINDOW"))
        (cell (gensym "CELL")))
    `(let* ((,window (and (keyboard-on-overlay-p) (focused-window)))
            (,cell (and ,window (focused-cell))))
       (multiple-value-prog1 (progn ,@body)
         (when (and ,window (not (eq ,window (focused-window))))
           (follow-out-of-overlay ,window ,cell))))))

(defun other-overlay-holding (window)
  "The overlay other than the keyboard's whose cell on the keyboard's display holds
WINDOW, or NIL. Moving the keyboard's occurrence would leave this one, which covers the
arrival while its tier is shown, and would cover it as soon as a hidden one is (F-14)."
  (let ((here (focused-context))
        (monitor (cell-monitor *wm* (focused-cell))))
    (find-if (lambda (context)
               (and (not (eq context here))
                    (cell-holds-window-p (context-cell context monitor) window)))
             (wm-overlays *wm*))))

(defun whole-float-p (cell item)
  "True when ITEM is a float's whole item in CELL: a plain float or a floating
container, not a window inside one."
  (and cell (floating-entry (cell-floating cell) item)))

(defun plain-float-focused-p (&optional (cell (showing-cell (focused-window))))
  "True when the current seat's focus, effective while a switch previews, is a plain
float of CELL, by default the cell that shows the focus, and not a window in a
floating container. Reads the cell, never the plan."
  (whole-float-p cell (focused-window)))

(defun selected-unit-in (cell)
  "The one item the current seat's selection acts as in CELL (SELECTED-UNIT), or NIL."
  (call-with-selection #'selected-unit (current-seat) cell))

(defun whole-float-selected-p (&optional (cell (focused-cell)))
  "True when the current seat's selection in CELL is a whole float: a plain float, which
its focus alone selects, or a floating container."
  (whole-float-p cell (selected-unit-in cell)))

(defun focused-embed ()
  "The embed of the focused cell that shows the focused window, or NIL."
  (showing-embed (focused-cell) (focused-window)))

(defun focused-root ()
  "The root of the cell that holds the focus: the focused cell's or, through an embed, its
home's."
  (cell-tree (holding-cell (focused-cell) (focused-window))))

(defun root-selected-p ()
  "True when the current seat's selection stands for the FOCUSED-ROOT, a whole context, as
a run of all its items does."
  (eq (focused-root) (selected-unit-in (focused-cell))))

(defun selected-embed ()
  "The embed of the focused cell that the current seat's selection stands for as a whole,
or NIL: a command that places an item acts on it, in the focused cell's own tree
\(RFC-003)."
  (and (root-selected-p) (focused-embed)))

(defun edit-with-embed (embed function &rest arguments)
  "Edit the focused cell's own tiles to (FUNCTION tree EMBED . ARGUMENTS), and return
FUNCTION's second value. The selection in what EMBED shows is untouched."
  (multiple-value-bind (tree result)
      (apply function (cell-tree (focused-cell)) embed arguments)
    (edit-tree (focused-cell) (constantly tree))
    result))

(defun selected-run ()
  "The items the current seat's selection covers in the focused cell: its run,
the outlined container or the focused window."
  (call-with-selection #'selected-items (current-seat) (focused-cell)))

(defun selected-run-windows ()
  "The windows of the items the current seat's selection covers in the focused
cell (SELECTED-RUN), less, in an embed, those that cell holds itself, which the embed
does not show."
  (owned-only (call-with-selection #'selected-windows (current-seat) (focused-cell))
              (fellow-windows (focused-cell) (focused-window))))

(defun edit-focused-window (function &rest arguments)
  "When a window is focused, edit the tree that holds it, in the cell that shows it, to
\(FUNCTION tree window . ARGUMENTS). Nothing while a plain float has the focus."
  (when-let* ((window (focused-window))
              (cell (showing-cell window)))
    (unless (plain-float-focused-p cell)
      (edit-holding-tree cell window
                         (lambda (tree) (apply function tree window arguments))))))

(defun refuse-root-only (rule)
  "Refuse: RULE is allowed only at a cell's root, and nothing changed."
  (refuse "orrery: ~(~A~) is allowed only at a cell's root; nothing changed." rule))

(defun root-only-refused-p (rule root-p)
  "True, after a refusal, when RULE is root-only and the container it is aimed
at is not a cell's root (ROOT-P false)."
  (when (and (rule-root-only-p rule) (not root-p))
    (refuse-root-only rule)
    t))

(defun next-rule (rule root-p rules)
  "The rule after RULE among RULES, wrapping; the first when RULE is not
listed. Below the root (ROOT-P false), root-only rules are not offered."
  (cycle-after (if root-p rules (remove-if #'rule-root-only-p rules))
               rule))

(defun windows-in-layer-of (window cell)
  "The windows CELL holds in the layer WINDOW, one of them, is in: its tiles, or its
floats."
  (cell-layer-windows *wm* cell (window-layer (cell-floating cell) window)))

(defun focus-in-layer-order (direction)
  "Focus the window DIRECTION (:next or :previous) of the focused one in its
layer's order, wrapping: the tree's order for a tile, the floating list's stored
order for a float, less the windows that may not take the focus in that cell
\(FOCUSABLE-WINDOWS). Does nothing
without a focus in its layer."
  (when-let* ((seat (focusing-seat))
              (window (focused-window))
              (cell (showing-cell window))
              (target (neighbour (owned-only (windows-in-layer-of window cell)
                                             (focusable-windows *wm* cell))
                                 window direction :wrap t)))
    (take-focus seat target)))

;;; Families of commands: one command of no arguments per value, so a key can
;;; bind each.

(defmacro define-command-family ((variable &rest commands) docstring &body body)
  "Define each of COMMANDS, (NAME VALUE), as a command of no arguments that runs
BODY with VARIABLE bound to VALUE, a keyword. DOCSTRING is a format control: ~A
in it is the value's name, \"next\" for :next. Its first line is what a picker
shows."
  `(progn
     ,@(loop for (name value) in commands
             collect `(defcommand ,name ()
                        ,(format nil docstring (string-downcase value))
                        (let ((,variable ,value))
                          ,@body)))))

(defmacro define-side-commands (name (side) docstring &body body)
  "Define NAME-left, NAME-right, NAME-up and NAME-down as a family
\(DEFINE-COMMAND-FAMILY), SIDE being :left, :right, :top or :bottom."
  `(define-command-family
       (,side ,@(loop for (direction value) in '(("LEFT" :left) ("RIGHT" :right)
                                                 ("UP" :top) ("DOWN" :bottom))
                      collect (list (intern (concatenate 'string (symbol-name name)
                                                         "-" direction)
                                            (symbol-package name))
                                    value)))
       ,docstring
     ,@body))

;;; Programs a command runs

(defun call-with-programs (action programs function)
  "Call FUNCTION once each of PROGRAMS is found on PATH. When one is not, or
FUNCTION signals PROGRAM-UNUSABLE, tell the user on screen that ACTION, a command
or what it was asked to do, needs it, and refuse, for a caller that reads only
the reply; NIL. A string ACTION is said as written, a symbol in lower case."
  (handler-case (progn (require-programs programs)
                       (funcall function))
    (program-unusable (condition)
      (let ((said (format nil "~A needs ~A, which ~A"
                          (if (symbolp action) (string-downcase action) action)
                          (unusable-program condition) (unusable-why condition))))
        (report-to-user said)
        (refuse "orrery: ~A." said)))))

(defmacro with-programs ((action &rest programs) &body body)
  "Run BODY as CALL-WITH-PROGRAMS describes."
  `(call-with-programs ,action (list ,@programs) (lambda () ,@body)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun line-commands (commands run)
    "The form that defines each of COMMANDS, (NAME COMMAND-LINE DOCSTRING), as a
command of no arguments, RUN giving its body for NAME and COMMAND-LINE."
    `(progn
       ,@(loop for (name command-line docstring) in commands
               collect `(defcommand ,name ()
                          ,docstring
                          ,(funcall run name command-line))))))

(defmacro define-shell-commands (&body commands)
  "Define each of COMMANDS, (NAME COMMAND-LINE DOCSTRING), as a command of no
arguments that runs the shell COMMAND-LINE through SPAWN. Each is safe to call
from any thread."
  (line-commands commands (lambda (name command-line)
                            (declare (ignore name))
                            `(spawn ,command-line))))

(defmacro define-tool-commands (programs &body commands)
  "As DEFINE-SHELL-COMMANDS, for commands orrery ships, whose lines need each of
PROGRAMS, names: a command says which one is missing (WITH-PROGRAMS) and runs
nothing, and else runs its line on the PATH they were found on."
  (line-commands commands (lambda (name command-line)
                            `(with-programs (',name ,@programs)
                               (spawn-on-own-path ,command-line)))))

(defun picker-panel-line (kind)
  "The shell line that opens orrery's noctalia picker, with its preview, on KIND:
\"window\", \"context\", \"send\", \"embed\" or \"tree\"."
  ;; OPEN-PICKER (projects.lisp) opens the same panels with a request of its own.
  (format nil "noctalia msg panel-open orrery/picker:pick-preview '{\"kind\":\"~a\",\"preview\":true}'"
          kind))

;;; The shipped shell commands drive noctalia, the shell the default keymap is
;;; written for, and a few Wayland tools (IMP-070).
(define-tool-commands ("noctalia")
  (toggle-bar "noctalia msg bar-toggle"
              "Hide noctalia's bar, or show it again. Hidden, it gives up its
reserved space, and windows take it.")
  (raise-volume "noctalia msg volume-up" "Raise the output volume.")
  (lower-volume "noctalia msg volume-down" "Lower the output volume.")
  (toggle-mute "noctalia msg volume-mute" "Mute the output, or unmute it.")
  (toggle-mic-mute "noctalia msg mic-mute" "Mute the microphone, or unmute it.")
  (toggle-playback "noctalia msg media toggle" "Play or pause the active player.")
  (previous-track "noctalia msg media previous" "Skip to the previous track.")
  (next-track "noctalia msg media next" "Skip to the next track.")
  (raise-brightness "noctalia msg brightness-up 5" "Raise the display brightness.")
  (lower-brightness "noctalia msg brightness-down 5" "Lower the display brightness.")
  (toggle-control-center "noctalia msg panel-toggle control-center"
                         "Show noctalia's control centre, or hide it.")
  (toggle-notifications "noctalia msg panel-toggle control-center notifications"
                        "Show noctalia's notifications, or hide them.")
  (toggle-dnd "noctalia msg notification-dnd-toggle"
              "Turn noctalia's do-not-disturb on, or off.")
  (toggle-clipboard "noctalia msg panel-toggle clipboard"
                    "Show noctalia's clipboard history, or hide it.")
  (toggle-settings "noctalia msg settings-toggle"
                   "Show noctalia's settings, or hide them.")
  (toggle-wallpaper "noctalia msg panel-toggle wallpaper"
                    "Show noctalia's wallpaper panel, or hide it.")
  (reset-mic-volume "noctalia msg mic-volume-set 100"
                    "Set the microphone volume to 100%.")
  (toggle-launcher "noctalia msg panel-toggle launcher"
                   "Show noctalia's launcher, or hide it.")
  (open-session-panel "noctalia msg panel-open session"
                      "Open noctalia's session panel.")
  (pick-window-panel (picker-panel-line "window")
                     "Choose a window in orrery's noctalia picker.
It is attached to the current context, or just focused when the context already
holds it. Needs the orrery/picker plugin (contrib/noctalia).")
  (pick-context-panel (picker-panel-line "context")
                      "Choose a context in orrery's noctalia picker, and switch to it.
Needs the orrery/picker plugin (contrib/noctalia).")
  (pick-send-panel (picker-panel-line "send")
                   "Choose a context or a pad in orrery's noctalia picker, and send the
selection there: Enter moves it and the user stays (MOVE-TO-CONTEXT), Shift+Enter
carries it and the user follows (CARRY-TO-CONTEXT). A pad takes it as one float
\(SEND-TO-PAD, CARRY-TO-PAD). A name nothing has makes a context or a pad of it. Needs
the orrery/picker plugin (contrib/noctalia).")
  (pick-embed-panel (picker-panel-line "embed")
                    "Choose a named context in orrery's noctalia picker, and embed it here.
See EMBED-CONTEXT. Needs the orrery/picker plugin (contrib/noctalia).")
  (pick-tree-panel (picker-panel-line "tree")
                   "Show the current context's tree in orrery's noctalia picker.
Choose a window to focus it, or press Delete to detach it from the context.
Needs the orrery/picker plugin (contrib/noctalia)."))

(defcommand lock-session ()
  "Lock the session: ask noctalia to, and start swaylock when river has not said
that it is locked in time, or noctalia has failed."
  (request-lock))

(define-tool-commands ("wlopm")
  (toggle-display-power "wlopm --toggle '*'"
                        "Turn every output off, or on again. No other input
wakes them (IDE-018)."))

(define-tool-commands ("grim" "slurp")
  (screenshot-area "grim -g \"$(slurp)\""
                   "Capture a region chosen with the pointer, with grim."))

(define-tool-commands ("grim")
  (screenshot "grim" "Capture every output, with grim."))

(defcommand quit ()
  "End window management: orrery leaves every mode, sends river stop and exits.
A session script that runs orrery in a loop starts it again, restoring the saved
state, so this is the way back from bindings gone wrong: `orrery quit` from a
terminal. River and its clients stay; EXIT-SESSION ends those. Posted, so the
stop starts at the next manage sequence whether a key or the control socket
asks."
  (let ((wm *wm*))
    (post-to-manage wm (lambda () (end-session wm)))))

(defcommand exit-session ()
  "End the Wayland session: river exits, and every client with it. The protocol
asks a window manager to ask for this only when the user explicitly asks, so no
default keymap binds it: bind it yourself, ideally behind a confirming chord.
The request goes at the end of the manage sequence, so nothing follows it.
Refused when river's window manager global is too old to offer exit_session."
  (if (exit-session-supported-p *wm*)
      (request-exit *wm*)
      (refuse "~A" (exit-session-unsupported-text *wm*))))

(defun call-with-previous-window (function)
  "Call FUNCTION with the cell that shows the focus and the window the current
seat focused there before, when there is one."
  (when-let* ((cell (showing-cell (focused-window)))
              (window (previous-window (current-seat) cell)))
    (funcall function cell window)))

(defcommand focus-last ()
  "Focus the current seat's previously focused window, if it has one: the second
window SWITCH-WINDOW would offer that may take the focus in its cell
\(FOCUSABLE-CELL), so a minimised offer is passed over."
  (when-let* ((seat (focusing-seat))
              (occurrence (second (remove-if-not
                                   (lambda (occurrence)
                                     (eq (occurrence-cell occurrence)
                                         (focusable-cell (occurrence-window occurrence))))
                                   (switch-occurrences seat)))))
    (take-focus seat (occurrence-window occurrence))))

(defcommand swap-last ()
  "Swap the focused window with the current seat's previous window, as
FOCUS-LAST reads it. Focus stays on the window that moved. Nothing unless both
windows are tiles."
  (call-with-previous-window
   (lambda (cell window)
     (declare (ignore cell))
     (edit-focused-window #'tree-swap-items window))))

(defun enter-keymap (keymap-symbol)
  "Make KEYMAP-SYMBOL the current seat's mode; does nothing without a seat."
  (when-let ((seat (current-seat)))
    (enter-mode seat keymap-symbol)))

;; Keep the export in orrery.wm: seat-active-keymap names this symbol as data.
(defcommand leave-keymap ()
  "Return the current seat to root, discarding a pending switch and keeping the
selection's run."
  (when-let ((seat (current-seat)))
    (leave-mode seat)))

(defconstant +switch-window-keymap+ '*switcher-keymap*
  "The keymap SWITCH-WINDOW enters, by name.")

(defcommand switch-window ()
  "Start a pending switch on the current seat at its previous window, over the
windows the shown cells draw, and enter *SWITCHER-KEYMAP*. Does nothing with
fewer than two windows."
  (when-let* ((seat (current-seat))
              (switch (start-switch (switch-occurrences seat))))
    (enter-mode seat +switch-window-keymap+ switch)))

(setf (entered-keymap 'switch-window) +switch-window-keymap+)

(define-command-family (direction (switch-next :next)
                                  (switch-previous :previous))
                       "Move the current seat's pending switch to the ~A window, wrapping.

The windows go from the most recently used to the least: the next is older."
  (when-let ((seat (current-seat)))
    (step-switch seat direction)))

(define-command-family (direction (focus-next :next)
                                  (focus-previous :previous))
                       "Focus the ~A window in the focused one's layer's order, wrapping."
  (focus-in-layer-order direction))

(defcommand focus-other-layer ()
  "Focus the window the next tier of the display answers, going round the tiers
of the shown cells on the focused window's display, bottom to top: each its most
recent window of the focus history, else the window its layout shows, the tiles'
active leaf or the topmost uncovered float. Nothing without a focus, or when no other tier has a window.
Ends a pending switch or step first (FOCUSING-SEAT). Selection-mode stays up within the
focus's cell; crossing to another cell ends it, as TAKE-FOCUS does."
  (when-let* ((seat (focusing-seat))
              (target (next-tier-window (wm-tiers *wm*) (seat-history seat)
                                        (focused-window))))
    (take-focus seat target)))

(defcommand toggle-pinned-focus ()
  "Take the keyboard across to the pins or back (CELL-WINDOW): from a pin to the
base's focus, its most recent window, else the window its layout shows; from the
base to the most recent pin, else the topmost. Reaches a pin the seat does not
remember. Nothing without a seat, or when the cell it goes to owns no window.
Unbound by default."
  (when-let* ((seat (focusing-seat))
              (pinned (context-cell (pinned-context *wm*) (focused-monitor)))
              (target (cell-window (wm-tiers *wm*)
                                   (if (eq pinned (nth-value 1 (keyboard-focus seat)))
                                       (presented-cell *wm*)
                                       pinned)
                                   (seat-history seat))))
    (take-focus seat target)))

(defcommand close-window ()
  "Ask river to close every window selected in the focused cell. Nothing with
the root of a cell selected, its own or an embed's: that would close every window of a
context."
  (unless (root-selected-p)
    (mapc #'request-close (selected-run-windows))))

(defun toggle-zoom (zoom)
  "Show the focused window's ZOOM (:fullscreen or :maximized) where it lives,
a tile or a float, or end it: one edit of the occurrence's marks, over what
the window shows now. Nothing when no window is focused."
  (when-let* ((window (focused-window))
              (cell (showing-cell window)))
    (edit-marks (holding-cell cell window) window
                (lambda (marks)
                  (toggled-marks
                   marks
                   (occurrence-zoom window marks #'window-zoom-requested-p)
                   zoom)))))

(defcommand toggle-fullscreen ()
  "Show the focused window fullscreen, above everything else, or return it to
its tile or its box."
  (toggle-zoom :fullscreen))

(defcommand toggle-maximized ()
  "Maximise the focused window within the bar and the gaps, or return it to its
tile or its box."
  (toggle-zoom :maximized))

(defun toggle-selection-floating ()
  "Float what is selected as one, or tile it again, and show no tier: the first call
of TOGGLE-FLOATING, to bind where the floats are to stay as they are. A change ends
selection-mode. One window of an embed floats in the current context and stays in its
home (FLOAT-FROM-EMBED); more than one is refused. An overlay's press moves its window into the current context, open
there (MOVE-WINDOW-TO-CELL), tiles it and focuses it (DEC-278): a pad's window as a pin's.
A window another overlay also holds on the same display is refused, naming that overlay,
and nothing changes (OTHER-OVERLAY-HOLDING). A refused move changes nothing else."
  (if (not (keyboard-on-overlay-p))
      (let ((seat (current-seat))
            (items (selected-run)))
        (when (cond ((not (focused-embed))
                     (toggle-floating-in-cell *wm* seat items (presented-cell)))
                    ((one-window-p items)
                     (float-from-embed *wm* seat (first items) (presented-cell)))
                    (t (refuse "orrery: an embed's windows float one at a time; nothing changed.")))
          (when seat (end-gesture seat))
          t))
      (let* ((seat (current-seat))
             (window (focused-window))
             (current (presented-cell))
             (also (other-overlay-holding window)))
        (cond (also
               (refuse "orrery: window ~A is also in ~A; nothing changed."
                       (window-id window) (overlay-description also)))
              ((transfer-between window current (shown-holder window))
               (when (floating-entry (cell-floating current) window)
                 (toggle-floating-in-cell *wm* seat (list window) current))
               (take-focus seat window))))))

(defcommand toggle-floating ()
  "Float what is selected, showing the current context's floats, or tile it
again. A run or a container floats as one, and a window in a floating container tiles by
itself. With the keyboard on a pin or a pad's window, tile that window in the
current context and focus it, and show nothing more (TOGGLE-SELECTION-FLOATING)."
  (let ((windows (unless (keyboard-on-overlay-p) (selected-run-windows))))
    (prog1 (toggle-selection-floating)
      (mapc #'reveal-float windows))))

(defun change-selection (function &rest arguments)
  "Store in the current seat the selection FUNCTION returns from what
CALL-WITH-SELECTION gives it in the focused cell, passing ARGUMENTS on. Does
nothing without a seat. Nothing while a float has the focus."
  (unless (plain-float-focused-p)
    (when-let ((seat (current-seat)))
      (setf (seat-selection seat)
            (apply #'call-with-selection function seat (focused-cell)
                   arguments)))))

(defcommand select-parent ()
  "Select the container one level above the current seat's selection, or the one
holding its run, stopping at the root."
  (change-selection #'raise-selection))

(defcommand select-child ()
  "Shrink the current seat's run of several to the item it started from;
otherwise select one level below the selection, stopping at the focused window."
  (change-selection #'lower-selection))

(defun focus-sibling (direction)
  "Focus the DIRECTION sibling of the current seat's selected item in the focused
cell and select it, passing over a sibling with no window that may take the focus
there (FOCUSABLE-WINDOWS) as one of the same tree (FELLOW-WINDOWS).
Nothing without a focus, at the root, or for an only child. A pending switch or step
ends first (FOCUSING-SEAT). Nothing more while a float has the focus: that test comes
before END-GESTURE, so selection-mode ends only from a tile.
SIBLING-STEP holds every decision."
  (when-let ((seat (focusing-seat)))
    (unless (plain-float-focused-p)
      (end-gesture seat)
      (let* ((cell (focused-cell))
             (focusable (owned-only (focusable-windows *wm* cell)
                                    (fellow-windows cell (seat-focus seat cell))))
             (history (owned-only (seat-focus-history seat cell) focusable)))
        (multiple-value-bind (sibling window)
            (call-with-selection #'sibling-step seat cell history direction
                                 focusable)
          (when sibling
            (take-focus seat window)
            ;; TAKE-FOCUS replaced the focus and the stored history: read them now.
            (setf (seat-selection seat)
                  (selection-of sibling (cell-holding-tree cell window) window
                                (seat-stored-history seat)))))))))

(define-command-family (direction (focus-next-sibling :next)
                                  (focus-previous-sibling :previous))
                       "Focus the ~A sibling of the selected item, wrapping, and select it.

A container sibling is outlined, with the focus on its most recent window."
  (focus-sibling direction))

(defun edit-through-seat-selection (edit)
  "Edit the tree that holds the focus in the focused cell by EDIT, a function of what
CALL-WITH-SELECTION gives it that returns (values new-tree kept-selection result). The
new tree goes where the old one came from (EDIT-HOLDING-TREE); the kept selection,
standing against the tree the cell stored \(RSK-011), to the seat; RESULT is returned.
Nothing while a plain float has the focus."
  (unless (plain-float-focused-p)
    (let ((seat (current-seat))
          (cell (focused-cell)))
      (multiple-value-bind (new-tree kept result)
          (call-with-selection edit seat cell)
        (let ((tree (edit-holding-tree cell (seat-focus seat cell) (constantly new-tree))))
          (when seat
            (setf (seat-selection seat) (selection-in-tree kept new-tree tree))))
        result))))

(defun edit-selected-container (fn &optional predicate)
  "Apply FN, container to container, to the container the current seat's
selection stands for in the current cell, or the one holding its run, and keep the selection (DEC-073):
the new tree goes to the cell, the new selection to the seat. With PREDICATE,
a container predicate, applies FN to the first container of the selection's
lineage that satisfies it, and changes nothing when none does (see
EDIT-THROUGH-SELECTION).
Without a seat, edits the root."
  (edit-through-seat-selection
   (lambda (selection tree focus history)
     (edit-through-selection selection tree focus history fn predicate))))

(defun edit-selected-item (function &rest arguments)
  "Edit the tree to (FUNCTION tree item . ARGUMENTS), ITEM being what the current
seat's selection covers, a run as one item (EDIT-RUN), and keep the selection on
it (DEC-158, DEC-176); a whole embed is an item of the focused cell's tree
\(SELECTED-EMBED). Return FUNCTION's second value, or nil without an item."
  (if-let ((embed (selected-embed)))
    (apply #'edit-with-embed embed function arguments)
    (edit-through-seat-selection
     (lambda (selection tree focus history)
       (edit-run selection tree focus history
                 (lambda (tree item) (apply function tree item arguments)))))))

(defun edit-target-container (fn target)
  "Apply FN to the container TARGET names and whether it is that cell's root.
TARGET is :selection, for the container the current seat's selection stands for
in the focused cell (EDIT-SELECTED-CONTAINER); or :root, for the presented
cell's root, or a window, for the root-relative container EDIT-CONTAINER takes
it to name (DEC-020) in the cell that shows the window, an edit that voids the
selection. Nothing when no shown cell holds a window TARGET."
  (let* ((item (case target (:selection (focused-window)) (:root nil) (t target)))
         (cell (cond ((eq :selection target) (focused-cell))
                     ((eq :root target) (presented-cell))
                     (t (showing-cell target))))
         (root (and cell (cell-tree (holding-cell cell item))))
         (edit (lambda (container) (funcall fn container (eq container root)))))
    (if (eq :selection target)
        (edit-selected-container edit)
        (when cell
          (edit-holding-tree cell target
                             (lambda (tree) (edit-container tree target edit)))))))

(defun set-rule (rule &optional (target :selection))
  "Set the rule of a container to RULE, so the container takes the layout RULE
supplies. TARGET names the container: :root; a window, for the one holding it;
or :selection, the default, for the one the current seat's selection stands for:
without one, the container holding the focused window, or the root without a
focus. A root-only rule is refused, with a warning, below the root. Nothing
changes when TARGET is a window not in the tree."
  (check-type rule symbol)
  (edit-target-container
   (lambda (container root-p)
     (if (root-only-refused-p rule root-p)
         container
         (container-with-rule container rule)))
   target))

(defun cycle-rule (&optional (target :selection) (rules *rules*))
  "Set the rule of the container TARGET names, as for SET-RULE, to the one after
its rule in RULES, by default *RULES*. Below the root, root-only rules are skipped."
  (edit-target-container
   (lambda (container root-p)
     (container-with-rule container
                          (next-rule (container-rule container) root-p rules)))
   target))

(define-command-family (direction (rotate-next :next)
                                  (rotate-previous :previous))
                       "Move each child of the selection's container to the ~A child's place.

The container is as for SET-RULE; the child at the end goes round to the other."
  (edit-selected-container (lambda (container)
                             (container-rotated container direction))))

(defcommand mirror ()
  "Mirror the container the current seat's selection stands for, as for
SET-RULE, the way its rule says (DEC-209): reversed, or, for a master-stack,
with its columns swapped and the master kept."
  (edit-selected-container #'rule-mirrored))

(defcommand equalise ()
  "Give every child of the container the current seat's selection stands for,
as for SET-RULE, weight 1."
  (edit-selected-container #'container-equalised))

;;; The delta of a command that moves in steps: a whole number, counted from
;;; the keymap's literal or the socket's number.

(defun parse-delta-argument (value)
  "VALUE, a whole number of steps, or nil."
  (and (integerp value) value))

(define-parameter-type delta :parse #'parse-delta-argument)

(defun master-stack-container-p (container)
  "True when CONTAINER's rule is master-stack."
  (eq 'master-stack (container-rule container)))

(defcommand adjust-left-max ((delta delta))
  "Move the master of the nearest master-stack at or above the container the
current seat's selection stands for one column-step (DEC-208): DELTA more stack
windows to its left, so the master moves rightwards, or, negative, that many
fewer. Nothing when no master-stack is at or above the selection."
  (edit-selected-container (lambda (container)
                             (left-max-adjusted container delta))
                           #'master-stack-container-p))

(defun edit-float-box (window edit)
  "Set WINDOW's float box in the cell that shows it to (EDIT BOX AREA STYLE), BOX
being the box the edit starts from: what a command that resizes or moves a float
writes through. Nothing when no shown cell holds WINDOW."
  (when-let ((cell (showing-cell window)))
    (write-float-box *wm* cell window (floating-box cell window) edit)))

(defun stretch-float (window edge share)
  "Move EDGE (:left, :right, :top or :bottom) of the tile of WINDOW's float out by
SHARE of that tile's own extent on the edge's axis; positive grows the window and
the edge opposite stays, and a side being squeezed stops at the float's floor.
The key twin of a resize drag (CON-001)."
  (when-let ((cell (showing-cell window)))
    (edit-float-box window
                    (lambda (box area style)
                      (stretched-float-box (cell-holding-tree cell window)
                                           box area style edge share)))))

(defun nudge-float (window side share)
  "Move WINDOW's float box towards SIDE (:left, :right, :top or :bottom) by SHARE
of its tile's own extent on that axis; the size is unchanged. The key twin of a
move drag (CON-001), as a float has no container a move could step in."
  (edit-float-box window
                  (lambda (box area style)
                    (nudged-box box area style side share))))

(defun stretch-focused-float (edge delta)
  "Move EDGE of the focused window's float box by DELTA (STRETCH-FLOAT), when a
float of the focused cell holds it."
  (when-let* ((window (focused-window))
              (cell (focused-cell)))
    (when (holding-entry (cell-floating cell) window)
      (stretch-float window edge delta))))

(defun move-edge (edge delta)
  "Move EDGE (:left, :right, :top or :bottom) of the selection by DELTA, a
share of the extent of the container whose edge moves; positive grows the
selection, a run as one item. In a float, where no container moves that edge, as none
does for a whole float, it is the float's own: the box's EDGE moves out, and DELTA is a
share of the float's extent. In an embed it is likewise the embed's, in the focused
cell's tiles."
  (when (or (plain-float-focused-p)
            (selected-embed)
            (eq :no-edge-moved
                (edit-through-seat-selection
                 (lambda (selection tree focus history)
                   (resize-selection selection tree focus history edge delta)))))
    (if-let ((embed (focused-embed)))
      (edit-with-embed embed #'tree-move-edge edge delta)
      (stretch-focused-float edge delta))))

(define-command-family (direction (swap-next :next)
                                  (swap-previous :previous))
                       "Exchange the selection with its ~A sibling.

At the end of its container it goes to the other end."
  (edit-selected-item #'tree-swap direction))

(define-command-family (end (promote :first)
                            (demote :last))
                       "Move the selection to ~A place among its siblings.

Already there, it is exchanged with the one beside it."
  (edit-selected-item #'tree-to-end end))

(defcommand unwrap ()
  "Replace the outlined container with its children and select its parent.
In a run, every container is replaced and the windows stay. Does nothing
without a container selected. Refuses to unwrap the root container."
  (edit-through-seat-selection
   (lambda (selection tree focus history)
     (multiple-value-bind (new-tree kept stop)
         (unwrap-selection selection tree focus history)
       (when (eq stop :root)
         (refuse "orrery: Cannot unwrap the root container."))
       (values new-tree kept nil)))))

(defcommand cycle-root-rule ()
  "Set the root container's rule to the one after it in *RULES*. Reaches the
root when it has no window child to focus."
  (cycle-rule :root))

(defcommand toggle-share ()
  "Turn the selection's container between side by side (share-h) and stacked
(share-v). One under any other rule goes side by side."
  (cycle-rule :selection '(share-h share-v)))

(defcommand strip ()
  "Make the root of the current context a scrolling strip (run-h), whatever is
selected. Its columns keep the widths they last had as a strip."
  (set-rule 'run-h :root))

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
           (own-global '*style*)
           (setf *style* (apply #'style-with *style* changes))))
    (call-in-wm-if-running #'update)))

(defun edit-context-style (function)
  "Set the style changes of the context the toggles act on, that of the cell the keyboard
is in (FOCUSED-CELL), to (FUNCTION CHANGES STYLE), STYLE the global one they go over,
and return the style then in force there."
  (let ((context (cell-context *wm* (focused-cell))))
    (setf (context-style-changes context)
          (funcall function (context-style-changes context) *style*))
    (context-style context)))

(defcommand toggle-gaps ()
  "Close the gaps between the current context's windows, or open them again as wide
as the style has them; with the keyboard in the pinned context or a pad, that
context's. The padding stays. A restart keeps the choice. Answers whether
gaps are shown, which they are not when the style has none."
  (gaps-shown-p (edit-context-style #'toggled-gaps)))

(defcommand toggle-title-bars ()
  "Give the current context's windows title bars, or take them away; with the
keyboard in the pinned context or a pad, that context's. The context
keeps the choice when the style changes, and a restart keeps it. Answers whether
title bars are shown."
  (style-title-bars (edit-context-style #'toggled-title-bars)))

;;; The directional functions: each takes a side, :left, :right, :top or
;;; :bottom, and acts in the cell of the focus.

(defun neighbour-on (side cell windows &optional (among (focusable-windows *wm* cell)))
  "The window on SIDE of WINDOWS, in their layer, in CELL's fresh plan less the
windows that may not take the focus there (FOCUSABLE-WINDOWS) and those not AMONG the
ones given, and the folded container it was reached through, if any (PLAN-NEIGHBOUR); NIL without WINDOWS,
and for a window CELL does not own. A folded container answers the window a press
on its strip would take (SUBJECT-WINDOW, by the invoking seat's history) of those
that may take the focus, and is passed over when it holds none."
  (when windows
    (let* ((focusable (owned-only (focusable-windows *wm* cell) among))
           (plan (owned-plan (fresh-plan *wm* cell) focusable)))
      (multiple-value-bind (window folded)
          (plan-neighbour plan windows side :into-folds t)
        (values (if folded
                    (subject-window folded focusable
                                    (seat-owned-history (current-seat) cell))
                    window)
                folded)))))

(defun focus (side)
  "Focus the window on SIDE of the focused one in the fresh plan of the cell
that shows the focus. A folded container is entered through the window a press on its
strip would focus. With none there, a strip's columns off screen among them, or no window
focused, go to the display next on that side, if there is one (FOCUS-ACROSS)."
  (when-let ((seat (focusing-seat)))
    (let* ((window (focused-window))
           (cell (showing-cell window)))
      (if-let ((target (and cell (neighbour-on side cell (list window)))))
        (take-focus seat target)
        (focus-across seat side window cell)))))

(defun move-out-of-embed (embed side)
  "Attach the windows selected in EMBED to the focused cell's tiles, beside it on SIDE:
their home keeps them (RFC-003 section 2.7). Those the cell holds already stay."
  (let ((children (mapcar #'child (selected-run-windows))))
    (edit-with-embed embed (lambda (tree embed)
                             (tree-insert-run tree children (list :beside embed side))))))

(defun travel (side edit &optional (across (constantly nil)))
  "Take the selection, a run as one item, towards SIDE by EDIT, TREE-MOVE or
TREE-JOIN, which differ where it is next to a sibling. With no sibling there it climbs
to the nearest ancestor with a place beside the subtree it left, or, with no place,
wraps the root. A run that leaves its container stays together, under that container's
rule (TRAVEL-SELECTION). EDIT has the invoking seat's focus history and *ENTRY-POLICY*.
A whole float has no tree to travel in, so with one selected SIDE is the
direction its box moves, by *RESIZE-STEP* of its own extent (NUDGE-FLOAT). A whole
embed travels in the focused cell's tiles; what is selected inside one travels there, and
at its edge is attached beside it (MOVE-OUT-OF-EMBED).
Where it stops for want of a place, ACROSS, a function of SIDE, may take the selection
on, and answers true when it did.
Return EDIT's stop: nil when an outcome was taken, else (:no-subject),
\(:no-candidate) or (:inadmissible CONSTRAINT RULE). Only a root-only refusal
says so, as a refusal; the others are silent, so a held key does not speak."
  (if (whole-float-selected-p)
      (progn (nudge-float (focused-window) side *resize-step*)
             nil)
      (let* ((inputs (list :history (seat-focus-history (current-seat) (focused-cell))
                           :entry-policy *entry-policy*))
             (embed (focused-embed))
             (stop (if (selected-embed)
                       (apply #'edit-with-embed embed edit side inputs)
                       (edit-through-seat-selection
                        (lambda (selection tree focus history)
                          (apply #'travel-selection selection tree focus history side
                                 edit :wrap (null embed) inputs))))))
        (case (first stop)
          (:edge (move-out-of-embed embed side))
          ((:no-candidate :inadmissible)
           (unless (funcall across side)
             (when (eq :root-only (second stop))
               (refuse-root-only (third stop)))
             stop))
          (t stop)))))

(defun move (side)
  "Move the selection past whatever is next to it on SIDE (TRAVEL, TREE-MOVE), and from
the end of a display that has another on SIDE to that one (CARRY-ACROSS)."
  (travel side #'tree-move #'carry-across))

(defun join (side)
  "Put the selection together with what is next to it on SIDE: into an open container
there, where *ENTRY-POLICY* says when that is across its axis, or stacked with a window
in a new one, by *COLUMN-RULE* in a strip (TRAVEL, TREE-JOIN)."
  (travel side #'tree-join))

(defun split (side)
  "Hint that the focused cell's next new window goes on SIDE of the focused
window, if that window still has the primary seat's focus when the new one
arrives. A float then holds both in its box, one in a pad or among the pins too."
  (when-let ((window (focused-window)))
    (set-hint (holding-cell (focused-cell) window) window side)))

(defun toggle-split (side)
  "SPLIT towards SIDE, or cancel the pending split when it is already that one."
  (multiple-value-bind (hint cell) (pending-split *wm* (current-seat))
    (if (and hint (eq side (hint-side hint)))
        (clear-hint cell (list (hint-target hint)))
        (split side))))

(defun group (side &optional (rule (side-rule side)))
  "Put the selection, a run as one item, and its neighbour on SIDE in the focused
cell's fresh plan into a new container of RULE, in the order they lie on SIDE. A
neighbour in a container that is folded, or shows one child at a time, brings
the whole container (GROUP-PARTNER). In a float, only its own windows are neighbours.
RULE defaults to share-h for
:left and :right, share-v for :top and :bottom; a root-only rule is refused,
with a warning, since the new container is never the root. Nothing changes
without a neighbour, or when it is a folded container that holds the
selection."
  (let* ((cell (focused-cell))
         (windows (selected-run-windows))
         ;; a whole embed groups with the cell's own tiles, as a leaf of their tree
         (embed (selected-embed))
         (inside (unless embed (first windows)))
         (tree (cell-holding-tree cell inside)))
    (multiple-value-bind (window folded)
        (neighbour-on side cell windows (append windows (fellow-windows cell inside)))
      (let ((partner (group-partner tree window folded
                                    (if embed (list embed) windows))))
        (unless (or (null partner) (root-only-refused-p rule nil))
          (edit-selected-item
           (lambda (tree item)
             (values (tree-group tree item (side-ordered side partner item)
                                 rule)))))))))

;;; Reach (SL-041): a pending step over the tabs, the minimised bars and the
;;; windows of the cell, previewed while Super or Alt is held, committed on release.

(defun reach (side)
  "Step the current seat's reach towards SIDE: from the pending step's subject
when it resolves, else from the focused window. Start a pending step and enter
*REACH-KEYMAP* when none is pending; else move the pending step. Nothing when no
stop lies that way."
  (when-let ((seat (current-seat)))
    (multiple-value-bind (subject window cell) (reach-origin seat)
      (when cell
        (let* ((owned (owned-windows *wm* cell))
               (plan (owned-plan (fresh-plan *wm* cell nil) owned))
               (pool (reach-pool plan owned (seat-owned-history seat cell *wm*
                                                                (seat-stored-history seat))))
               (stop (reach-step plan pool subject window side)))
          (when stop
            (let ((step (step-onto (focus-stop-subject stop) cell)))
              (if (pending-step-p (seat-pending seat))
                  (setf (seat-gesture seat) step)
                  (enter-mode seat '*reach-keymap* step)))))))))

;;; Their commands, one per side.

(define-side-commands focus (side)
                      "Focus the window on the ~A side of the focused one.

With none there, go to the next display on that side, if there is one."
  (focus side))

(define-side-commands move (side)
                      "Move the selection towards the ~A; with no place, wrap the root.

Where it has no place at all, it goes to the next display on that side, if there is
one. A float's box moves instead of an item among its siblings, and stays on its
display."
  (move side))

(define-side-commands join (side)
                      "Join the selection with what is on its ~A side; with nothing there, move it.

It goes into an open container, is stacked with a window, and goes past a minimised
window or an embedded context."
  (join side))

(define-side-commands split (side)
                      "Put the next new window on the ~A side of the focused one; again, cancel it."
  (toggle-split side))

(define-side-commands group (side)
                      "Group the selection with its neighbour on the ~A side."
  (group side))

(define-side-commands reach (side)
                      "Reach the tab, bar or window on the ~A side, restoring on release."
  (reach side))

(dolist (command '(reach-left reach-right reach-up reach-down))
  (setf (entered-keymap command) '*reach-keymap*))

(define-side-commands grow (side)
                      "Grow the selection by moving its ~A edge out by *RESIZE-STEP*."
  (move-edge side *resize-step*))

(define-side-commands shrink (side)
                      "Shrink the selection by moving its ~A edge in by *RESIZE-STEP*."
  (move-edge side (- *resize-step*)))

(defcommand cycle-column-width ()
  "Step the focused tile's column of a strip to its next preset width: the root's
:widths param, else *COLUMN-WIDTH-PRESETS*, in order and round again. The column
is the root's child, however deep the focus and whatever is selected; for a window in
an embed, the one that holds the embed. Refuses a
malformed list; does nothing outside a strip or without presets."
  (flet ((cycled (tree item)
           (multiple-value-bind (new status)
               (tree-cycle-column-width tree item *column-width-presets*)
             (when (eq status :invalid-presets)
               ;; the list is not shown: it may be circular
               (refuse "orrery: the preset widths, the root's :widths or else ~
                        *column-width-presets*, are not a list of distinct rationals ~
                        above 0 and at most 2; nothing changed."))
             new)))
    (if-let ((embed (focused-embed)))
      (edit-with-embed embed #'cycled)
      (edit-focused-window #'cycled))))

(defcommand cycle-share ()
  "Step the selection's share of its container to the next of *SHARE-PRESETS*,
in order and round again; from a share not listed, to the first. Only the
selection's weight changes, so its open siblings keep their proportions. A run is
one item. Refuses a malformed list; does nothing in a container whose weights do
not divide it (a strip, tabs, an accordion, master-stack), for an item with no open
sibling, or without presets."
  (when (eq :invalid-presets (edit-selected-item #'tree-cycle-share *share-presets*))
    ;; the list is not shown: it may be circular
    (refuse "orrery: *share-presets* is not a list of distinct rationals above 0 ~
             and below 1; nothing changed.")))

;;; The selection's run: its siblings, extended and grouped under a rule.

(defcommand start-span ()
  "Enter selection-mode to make a run of the selection's siblings: the arrows
move the run's far end, a rule key groups it, space leaves keeping the run, and
Escape or Ctrl+g leaves shrinking it to its anchor. Without a selection the run
starts at the focused window, and a raised selection runs among its own
siblings, so Super+i followed by Super+/ spans containers. A run already made is
carried on. Nothing while a float has the focus or without a focused window."
  (unless (plain-float-focused-p)
    (when-let ((seat (current-seat)))
      (when (focused-window)
        (enter-mode seat 'selection-mode :selecting)))))

(define-command-family (direction (span-forward :next)
                                  (span-backward :previous))
                       "Move the run's far end to the ~A of its siblings.

The run grows away from its anchor, or narrows back towards it, and stops where
the container ends: a run does not wrap."
  (change-selection #'extended-selection direction))

(defcommand cancel-span ()
  "Shrink the selection's run to its anchor and leave selection-mode."
  (change-selection #'shrunk-selection)
  (leave-keymap))

(defun group-span (rule)
  "Group the selection's run in a new container of RULE, select it and leave the
mode. One container selected takes RULE itself, one window changes nothing, and
a run already grouped under RULE in its own container leaves the tree as it is.
A root-only rule is refused below the root, with a warning, and the mode and
run stay."
  (when-let ((seat (current-seat)))
    (destructuring-bind (&optional item &rest others) (selected-run)
      (let ((container (and (null others) (container-p item) item)))
        (unless (root-only-refused-p rule (and container (root-selected-p)))
          (if container
              (set-rule rule)
              (edit-through-seat-selection
               (lambda (selection tree focus history)
                 (group-selection selection tree focus history rule))))
          (end-gesture seat))))))

(defun apply-rule (rule)
  "Give the selection RULE: group its run under RULE when it spans several items, as
GROUP-SPAN does, else set the rule of the container it stands for, as SET-RULE
does."
  (if (rest (selected-run))
      (group-span rule)
      (set-rule rule)))

(defcommand drag-resize ()
  "Resize the window under the pointer by dragging, when a button press began this
call and the pointer is over a window of the layout on screen."
  (start-drag (current-seat) :resize))

(defcommand drag-under-pointer ()
  "Drag what is under the pointer, when a button press began this call: a whole
float, whichever of its windows is pressed, moves as a free box; a tile is placed
where it is released. Shift held does the other of the two, and Alt held swaps
either with what is under the pointer. DRAG-RESIZE pressed meanwhile switches
between placing and floating. No drag starts without such a press, or over no window of the layout on screen."
  (start-drag (current-seat) :move))

;;; The context and window parameter types. A parsed (:id ID) resolves to the
;;; live object the WM holds under that id, and a parsed (:attribute KEY OP
;;; VALUE) to the one window it matches; a designator that names nothing, or
;;; several windows, is refused. Anything else (a position, a name, a live
;;; object) passes through unchanged.

(defun id-resolver (lookup noun)
  "A type's :resolve function. An (:id ID) value becomes (funcall LOOKUP *WM* ID);
when that finds nothing, refuse (\"orrery: no NOUN has id ID.\") and return NIL.
Any other parsed value (a position, a name) passes through unchanged."
  (lambda (value)
    (if (and (consp value) (eq :id (first value)))
        (or (funcall lookup *wm* (second value))
            (refuse "orrery: no ~A has id ~A." noun (second value)))
        value)))

(defun the-one-window (matches property)
  "The one window of MATCHES, or NIL after a refusal that names PROPERTY, the
text of what they were to have, when there are none or several."
  (cond ((null matches) (refuse "orrery: no window has ~A." property))
        ((rest matches)
         (refuse "orrery: ~D windows have ~A." (length matches) property))
        (t (first matches))))

(defun window-by-attribute (key operator value)
  "The one window whose attribute KEY passes OPERATOR's test against VALUE, or
NIL after a refusal when none or several do."
  (the-one-window (windows-with-attribute
                   key value
                   :test (cdr (assoc operator *attribute-operators*
                                     :test #'string=)))
                  (format nil "~A~A~A" key operator value)))

(defun window-by-process (pid)
  "The one window that process PID is in (WINDOWS-OF-PROCESS, by /proc), or NIL
after a refusal when it is in none or its client has several."
  (the-one-window (windows-of-process pid #'proc-parent)
                  (format nil "process ~D" pid)))

(defun window-resolver ()
  "The window type's :resolve function: an (:attribute KEY OP VALUE) value
becomes WINDOW-BY-ATTRIBUTE's answer, a (:process PID) value
WINDOW-BY-PROCESS's, and any other is as ID-RESOLVER takes it."
  (let ((by-id (id-resolver #'window-by-id "window")))
    (lambda (value)
      (case (and (consp value) (first value))
        (:attribute (apply #'window-by-attribute (rest value)))
        (:process (window-by-process (second value)))
        (t (funcall by-id value))))))

(define-parameter-type context
  :parse #'parse-context-designator
  :resolve (id-resolver #'context-by-id "context"))

(define-parameter-type window
  :parse #'parse-window-designator
  :resolve (window-resolver))

(define-parameter-type attributes :parse #'parse-attributes)

;;; The context commands. A context argument is a designator: a context, a
;;; string (its name) or a positive integer (its place in the sequence). These
;;; decide nothing: they resolve a designator and call the WM's own operation,
;;; which refuses when it must. See design § Commands.

(defun unresolved-context (designator)
  "Refuse DESIGNATOR, which names no context of the current WM, and return NIL."
  (refuse "orrery: ~S names no context of this WM." designator)
  nil)

(defun resolve-context (designator)
  "The context of the current WM that DESIGNATOR names, or NIL after a refusal."
  (or (find-context *wm* designator) (unresolved-context designator)))

(defun steppable-context (context)
  "CONTEXT when it is in the current WM's sequence, else NIL after a refusal: the
commands that step through or reorder the sequence take none outside it, and
say so rather than reach the WM's error."
  (if (sequence-context-p *wm* context)
      context
      (refuse "orrery: a context outside the sequence cannot be stepped to; nothing changed.")))

(defun resolve-sequence-context (designator)
  "The sequence context of the current WM that DESIGNATOR names, or NIL after a
refusal (see STEPPABLE-CONTEXT)."
  (when-let ((context (resolve-context designator)))
    (steppable-context context)))

(defun context-named-or-new (designator)
  "The context of the current WM that DESIGNATOR names, or NIL after a refusal. A
string no context has names the trailing context first, so a new name makes a
new context; NAME-CONTEXT refuses the empty string."
  (cond ((find-context *wm* designator))
        ((stringp designator)
         (name-context *wm* (trailing-context *wm*) designator)
         (find-context *wm* designator))
        (t (unresolved-context designator))))

(defmacro with-resolved-contexts ((resolver &rest bindings) &body body)
  "Run BODY with each VARIABLE of BINDINGS bound to the context RESOLVER makes of
its DESIGNATOR: each binding is (VARIABLE DESIGNATOR), and they are resolved in
order, so every one that names no context refuses. Do nothing when any of them
names none."
  `(let* ,(loop for (variable designator) in bindings
                collect `(,variable (,resolver ,designator)))
     (when (and ,@(loop for (variable) in bindings collect variable))
       ,@body)))

(defmacro with-contexts (bindings &body body)
  "Run BODY with each VARIABLE of BINDINGS bound to the context its DESIGNATOR
names (see WITH-RESOLVED-CONTEXTS)."
  `(with-resolved-contexts (resolve-context ,@bindings) ,@body))

(defmacro with-sequence-contexts (bindings &body body)
  "Run BODY with each VARIABLE of BINDINGS bound to the sequence context its
DESIGNATOR names, refusing one outside the sequence (see WITH-RESOLVED-CONTEXTS)."
  `(with-resolved-contexts (resolve-sequence-context ,@bindings) ,@body))

(defcommand switch-context ((designator context))
  "Switch to the context DESIGNATOR names, on a display that holds none; refused when
every display holds one. A string no context has names the trailing context, then switches
to it: so a new name makes a new context. A context outside the sequence, or any other
designator that names no context, warns, and nothing changes."
  (when (check-switch *wm*)
    (with-resolved-contexts (context-named-or-new (context designator))
      (when (steppable-context context)
        (switch-to-context *wm* context)))))

(defcommand rename-context ((name string)
                            &optional (context context (current-context)))
  "Name the context CONTEXT NAME, a non-empty string; by default the current
one. A name another context has, and a context outside the sequence, are
refused with a warning."
  (with-sequence-contexts ((target context))
    (name-context *wm* target name)))

(defcommand close-context (&optional (context context (current-context)))
  "Remove the context CONTEXT, orphaning the windows only it holds; by default
the current one. A context outside the sequence is refused. No window is
closed."
  (with-sequence-contexts ((target context))
    (remove-context *wm* target)))

(defcommand attach-window (&optional (window window (focused-window))
                                     (context context (current-context)))
  "Put WINDOW in the context CONTEXT as well: by default the focused window and
the current context. Without a focused window it does nothing, silently. An
overlay keeps the keyboard when it still shows the window, and the keyboard
follows the window out into the base when the overlay no longer does. A window
the current context already holds is focused instead, where FOCUS-WINDOW
focuses it (DEC-179), and opened when it is minimised (DEC-380); a context
other than the current one that holds it is left alone."
  (when window
    (with-contexts ((target context))
      (if (and (eq target (current-context))
               (context-holds-window-p target window))
          (focus-window window)
          (with-overlay-focus
            (attach-to-context *wm* (current-seat) (list window) target))))))

(defcommand detach-window (&optional (window window nil)
                                     (context context
                                              (or (if window
                                                      (holding-context window)
                                                      (focused-context))
                                                  (current-context))))
  "Remove WINDOW from the context CONTEXT: by default every window selected, from
the context that shows it, or the one the keyboard is in for a selection, else
from the current context; for a window in an embed, from the embed's home. With a whole
embed selected, remove the embed alone. An overlay keeps the keyboard when it still shows the
window, and the keyboard follows the window out into the base when the overlay no
longer does."
  (if-let ((embed (and (null window) (selected-embed))))
    (detach-embed *wm* (focused-cell) embed)
    (when-let ((windows (if window (list window) (selected-run-windows))))
      (with-contexts ((target context))
        (with-overlay-focus
          (detach-from-context *wm* windows target))))))

(defcommand copy-windows ()
  "Copy every window selected, for PASTE-WINDOWS, replacing the last copy. With the root
of a context selected, or a whole embed of one, the context is copied too, for
PASTE-EMBED."
  (let ((holder (and (root-selected-p) (focus-holder))))
    (setf (wm-copied-windows *wm*) (selected-run-windows)
          (wm-copied-context-id *wm*) (and holder
                                           (context-id (cell-context *wm* holder)))
          (wm-copied-monitor-id *wm*) (and holder
                                           (monitor-id (cell-monitor *wm* holder))))))

(defcommand cut-windows ()
  "Copy every window selected and detach it from its context, for PASTE-WINDOWS."
  (copy-windows)
  (detach-window))

(defcommand paste-windows ()
  "Attach the copied windows where new windows would go, and focus the first: to the current
context, to the one an embed with the focus shows, or to the pad or the pins, when the
keyboard is on a floating container or a split float there. They arrive in the order
they were copied, side by side, or from a lone float as a float each, and the clipboard
is then empty. A window that context already holds stays where it is, and one closed since
the copy is dropped. With nothing to paste, runs PICK-WINDOW-PANEL."
  (let ((windows (remove-if-not (lambda (window) (attachable-p *wm* window))
                                (wm-copied-windows *wm*))))
    (setf (wm-copied-windows *wm*) '())
    (cond (windows
           (attach-to-cell *wm* (current-seat) windows
                           (arrival-cell *wm* (current-seat)) :follow t)
           (focus-window (first windows)))
          (t (pick-window-panel)))))

(defun embed-here (context &optional monitor-id)
  "Embed in the presented cell the cell of CONTEXT that CELL-TO-EMBED chooses for
MONITOR-ID, as ATTACH-EMBED does."
  (attach-embed *wm* (current-seat) (cell-to-embed *wm* context monitor-id)
                (presented-cell *wm*)))

(defcommand embed-context ((context context) &optional (output output nil))
  "Show the tiles of CONTEXT in the current context, as one tile: an embed, of its cell on
the display OUTPUT names, as `focus-output` takes it, or without one on the display it
was last used on, when that is connected, else on this one. Its windows stay in their
own context, and an edit made through either shows in both. Refused when no connected
display is so named, and refused or made with a warning as ATTACH-EMBED says."
  (with-contexts ((home context))
    (let ((monitor (and output (designated-monitor output))))
      (when (or monitor (not output))
        (embed-here home (and monitor (monitor-id monitor)))))))

(defcommand paste-embed ()
  "Embed the copied context in the current one, as EMBED-CONTEXT does, but of the cell
whose root was copied while its display is known. To copy a context, select its root
\(SELECT-PARENT) and COPY-WINDOWS. Refused with no context copied. Unbound by default."
  (let ((home (context-by-id *wm* (wm-copied-context-id *wm*))))
    (if home
        (embed-here home (wm-copied-monitor-id *wm*))
        (refuse "orrery: no context is copied: select its root, then copy-windows."))))

(defun transfer-between (window destination source)
  "Move WINDOW from the cell SOURCE to the cell DESTINATION and show no tier. Answers
what MOVE-WINDOW-TO-CELL did. An overlay keeps the keyboard when it still shows the
window, and the keyboard follows the window out into the base when the overlay no longer
does (WITH-OVERLAY-FOCUS)."
  (with-overlay-focus
    (move-window-to-cell *wm* (current-seat) window destination source)))

(defun call-with-move-cells (function window destination source)
  "Call FUNCTION on WINDOW and the two cells a move of it from the context SOURCE to the
context DESTINATION is between: the one it enters (ENTRY-CELL), and the one it leaves
\(SOURCE-CELL). A landing display is reckoned from the display that shows WINDOW leaving,
which for a window in an embed is the host's and not the home's."
  (let* ((from (source-cell window source))
         (seen (if (eq from (shown-holder window)) (showing-cell window) from)))
    (funcall function window
             (entry-cell destination (cell-monitor *wm* seen))
             from)))

(defun transfer-window (window destination source)
  "Move WINDOW from the context SOURCE to the context DESTINATION and show no tier:
the first call of MOVE-WINDOW. Answers and leaves the keyboard as TRANSFER-BETWEEN does."
  (call-with-move-cells #'transfer-between window destination source))

(defun reveal-arrived (windows cell)
  "Show the floats of CELL, when it is one of the current context's, for those of
WINDOWS it floats (REVEAL-FLOAT)."
  (when (eq (cell-context *wm* cell) (current-context))
    (some (lambda (window) (reveal-float window *wm* cell)) windows)))

(defun move-window-to (window destination source)
  "Move WINDOW from the cell SOURCE to the cell DESTINATION (TRANSFER-BETWEEN), and bring
into view a float that a cell of the current context then has, or already had
\(REVEAL-ARRIVED). Answers as TRANSFER-BETWEEN does."
  ;; TRANSFER-BETWEEN looks for the keyboard's window before the floats are
  ;; shown; this one looks after.
  (with-overlay-focus
    (multiple-value-bind (outcome arrived) (transfer-between window destination source)
      (when outcome
        (reveal-arrived (list window) destination))
      (values outcome arrived))))

(defcommand move-window (&optional (window window (focused-window))
                                   (destination context (current-context))
                                   (source context
                                           (or (holding-context window)
                                               (current-context))))
  "Move WINDOW from the context SOURCE to the context DESTINATION: by default
the focused window, out of the context that shows it, into the current one; a
window no shown cell holds falls back to the current context, which then refuses
it. It leaves the cell of SOURCE that shows it, or holds it (SOURCE-CELL), and enters
DESTINATION's ENTRY-CELL, reckoned from the display it is seen to leave
\(CALL-WITH-MOVE-CELLS).
A float that moves into the current context, or that it already held, is brought into
view: its floats are shown (REVEAL-FLOAT). Answers what TRANSFER-WINDOW did, and leaves the
keyboard as it does."
  (when window
    (with-contexts ((to destination) (from source))
      (call-with-move-cells #'move-window-to window to from))))

(defun open-and-focus (window &optional top)
  "Open WINDOW, with each container it is in, in the cell that shows it, the monitor TOP
reckoned on top (SHOWING-CELL), then focus it there: the end of every route of
FOCUS-WINDOW, so that none focuses a window still minimised. Nothing without a seat or a
shown cell that holds WINDOW: a focus refused changes no mark."
  (when-let ((seat (current-seat))
             (cell (showing-cell window *wm* top)))
    (restore-item cell window)
    (user-focus seat window *wm* top)))

(defun on-display-p (cell)
  "True when CELL is one of the cells on display (SHOWN-CELLS)."
  (and (member cell (shown-cells *wm*) :test #'eq) t))

(defun window-place (window)
  "The cell where WINDOW would be focused: the one that shows it, else one to show
first. That is where it can be drawn (CELL-WITH-WINDOW) in the most recently used context
of the sequence that holds it, else in the pinned context, else in a pad. NIL when there
is none."
  (or (showing-cell window)
      (let ((contexts (window-contexts *wm* window)))
        (some (lambda (role)
                (some (lambda (context)
                        (and (eq role (context-role context))
                             (cell-with-window *wm* context window)))
                      contexts))
              '(:sequence :pinned :pad)))))

(defun hidden-pad-p (cell)
  "True when CELL, NIL being none, is a pad's and is not on display."
  (and cell
       (pad-context-p *wm* (cell-context *wm* cell))
       (not (on-display-p cell))))

(defun bring-cell (context from)
  "The cell of CONTEXT to bring a window to from the monitor FROM, which holds another: its
landing monitor's (LANDING-MONITOR). NIL after a refusal when that is FROM again, as when no
connected monitor would show CONTEXT."
  (let ((landing (landing-monitor context from *wm*)))
    (if (would-show-p landing context)
        (context-cell context landing)
        (refuse-switch))))

(defun refuse-held (monitor)
  "Refuse because MONITOR holds a context, naming both; NIL."
  (let ((held (monitor-held-context monitor)))
    (refuse "orrery: ~:[The display~;~:*~A~] is held on context ~A; nothing changed."
            (monitor-connector monitor)
            (context-label (context-name held) (context-position *wm* held)))))

(defun cell-to-show (cell)
  "The cell for SHOW-CELL to show for a jump to CELL: CELL itself, unless it is not on
display and its monitor holds another context, when *JUMP-BEHIND-HOLD*, which nothing else
reads, says which: CELL, whose hold is then to be released, or the cell a window is brought
to (BRING-CELL). NIL after a refusal. Writes nothing."
  (let ((context (cell-context *wm* cell))
        (monitor (cell-monitor *wm* cell)))
    (cond ((not (would-show-p monitor context))
           (ecase *jump-behind-hold*
             (:release cell)
             (:bring (bring-cell context monitor))
             (:refuse (refuse-held monitor))))
          ((or (overlay-context-p context) (on-display-p cell) (check-switch *wm*))
           cell))))

(defun show-cell (cell window &optional (before (constantly nil)))
  "Show CELL, which holds WINDOW, for a jump there, and the floats WINDOW is among in it.
The cell where WINDOW then is, or NIL when refused, when nothing is written. BEFORE, a
function, is called before the first write, once the jump is sure to go through, with the
cell CELL-TO-SHOW answers: for a pad that travels, the one it comes from.

The pins are shown when hidden, and a pad is summoned: a pad that travels and is not on
display there is brought to the focused monitor. A cell of the sequence that is not on
display has its context switched to on its monitor. When that monitor holds another
context, CELL-TO-SHOW says which cell is shown: CELL, the hold released (RELEASE-HOLD), or
another, WINDOW moved to it; or the jump is refused."
  (let ((context (cell-context *wm* cell))
        (place (cell-to-show cell)))
    (when place
      (funcall before place)
      (ecase (context-role context)
        (:sequence
         (unless (eq place cell)
           (transfer-between window place cell))
         (let ((monitor (cell-monitor *wm* place)))
           (cond ((on-display-p place))
                 ((would-show-p monitor context)
                  (switch-to-context *wm* context :monitor monitor))
                 (t (release-hold *wm* monitor context)))))
        ;; The pins float what they hold, so showing the float shows them.
        (:pinned)
        (:pad (let* ((travel (and (pad-travels-p (context-name context))
                                  (not (on-display-p cell))))
                     (monitor (if travel (focused-monitor) (cell-monitor *wm* cell))))
                ;; Opened first: a summon focuses only an open window.
                (restore-item cell window)
                (summon-pad context (current-seat) *wm* window monitor travel)
                (setf place (context-cell context monitor)))))
      (reveal-float window *wm* place)
      place)))

(defcommand focus-window ((window window) &optional (context context nil))
  "Focus WINDOW in CONTEXT, or where it is found when CONTEXT is left out.
Told a CONTEXT, show its cell as FOCUS-AT does, a pad's included, and focus
WINDOW there, on that cell's display. Refused when CONTEXT does not hold WINDOW itself: a
window it shows through an embed is the embed's home's. No tier is hidden for it, so a
shown pin or pad that also holds WINDOW covers it and takes the keyboard.
When the cell to show is behind a display's hold, *JUMP-BEHIND-HOLD* says whether the hold
is released, WINDOW is moved to another display's cell, or the jump is refused.
Without one, focus WINDOW where a shown cell shows it, on whichever display, the pinned
cell as readily as the base, so nothing is switched: the focus a pin takes without
entering its context. Otherwise in the most recently used context of the sequence that
holds it, which becomes current unless its cell is on display (DEC-179) and shows its
floats when WINDOW is one. Otherwise, when the hidden pins float it, show them and focus
it there (DEC-322). A window in no context is refused, and so is one only a pad holds:
this does not summon the pad, which is the user's act.
Refused either way: a tile of the pinned context, which draws none, and a window
river has closed and orrery has not yet removed. Where it is focused, a minimised
WINDOW opens, with each container it is in (OPEN-AND-FOCUS). Discards a pending
switch, as a click does."
  (cond ((window-closed-p window)
         (refuse "orrery: window ~A has closed." (window-id window)))
        (context
         (with-contexts ((target context))
           (if-let ((cell (cell-with-window *wm* target window)))
             (focus-at window cell)
             (refuse "orrery: that context does not hold window ~A; nothing changed."
                     (window-id window)))))
        ((showing-cell window) (open-and-focus window))
        (t
         (let ((place (window-place window)))
           (cond ((null (window-contexts *wm* window))
                  (refuse "orrery: window ~A is in no context." (window-id window)))
                 ((or (null place) (hidden-pad-p place))
                  (refuse "orrery: window ~A is only in a context outside the sequence; nothing changed."
                          (window-id window)))
                 (t (focus-at window place)))))))

(defun focus-at (window cell &rest before)
  "Jump to WINDOW in CELL, where it can be drawn: show CELL (SHOW-CELL, which takes BEFORE),
then open and focus it where it is then. Nothing without a seat, or when showing CELL is
refused."
  (when-let ((shown (and (current-seat) (apply #'show-cell cell window before))))
    (open-and-focus window (cell-monitor *wm* shown))))

;;; Raise or run (IMP-071)

(define-parameter-type pad-mode :parse #'parse-pad-mode)

(defun app-windows (wm app-id pads)
  "WM's attachable windows of APP-ID (WINDOW-OF-APP-P) that can be focused, in
WM's order: those WINDOW-PLACE finds a place for, less the ones in a hidden pad
when PADS, one of *PAD-MODES*, is :SKIP."
  (let ((skip-p (ecase pads (:skip t) (:show nil))))
    (remove-if-not (lambda (window)
                     (and (attachable-p wm window)
                          (window-of-app-p window app-id)
                          (let ((place (window-place window)))
                            (and place (not (and skip-p (hidden-pad-p place)))))))
                   (wm-windows wm))))

(defun leave-pad-for (window destination)
  "Hide the pad that shows the keyboard's window when WINDOW is to be focused in the cell
DESTINATION, on the same display, and the pad does not hold it, so that the pad does not
cover WINDOW."
  (let* ((monitor (keyboard-monitor))
         (pad (shown-pad *wm* monitor)))
    (when (and pad
               (eq pad (holding-context (focused-window)))
               (eq monitor (cell-monitor *wm* destination))
               (not (cell-holds-window-p (context-cell pad monitor) window)))
      (setf (pad-shown-p *wm* monitor) nil))))

(defun raise-through-pads (window)
  "Focus WINDOW as FOCUS-WINDOW does, or in the hidden pad that alone holds it,
which is shown. A pad the keyboard leaves for a window on its display is hidden
\(LEAVE-PAD-FOR), unless the jump is refused."
  (when (current-seat)
    (let ((place (window-place window))
          (shown (showing-cell window)))
      (cond ((hidden-pad-p place) (focus-at window place))
            (shown (leave-pad-for window shown) (open-and-focus window))
            (t (focus-at window place (alexandria:curry #'leave-pad-for window)))))))

(defcommand raise-or-run ((app-id string) (command string)
                          &optional (pads pad-mode :skip))
  "Focus the window with APP-ID, ignoring case, after the focused one, in a
stable order and wrapping, as FOCUS-WINDOW does; start the shell COMMAND when
there is none to focus. PADS says what to do with a window only a hidden pad
holds: skip, the default, passes over it; show shows the pad and focuses the
window there, and hides the pad again when the next window is outside it and is focused on
the pad's display; on another display the pad stays. A window behind a display's hold is
reached as *JUMP-BEHIND-HOLD* says."
  (let ((windows (app-windows *wm* app-id pads)))
    (if windows
        (let ((window (cycle-after windows (focused-window))))
          (ecase pads
            (:skip (focus-window window))
            (:show (raise-through-pads window))))
        (spawn command))))

(defun adjacent-context (direction &optional (sequence (context-sequence *wm*)))
  "The context DIRECTION (:next or :previous) of the current one in SEQUENCE,
by default the whole sequence, or NIL at either end or when SEQUENCE lacks it."
  (neighbour sequence (current-context) direction))

(defun to-adjacent (direction function &rest arguments)
  "Call FUNCTION with ARGUMENTS, then the adjacent context DIRECTION of the
current one, if there is one."
  (when-let ((context (adjacent-context direction)))
    (apply function (append arguments (list context)))))

(define-command-family (direction (previous-context :previous)
                                  (next-context :next))
                       "Switch to the ~A context in the sequence."
  (to-adjacent direction #'switch-context))

(defun movable-run ()
  "The items the current seat's selection covers in the focused cell
(SELECTED-RUN), or NIL when that is a root, which no context gives up: the cell's, or an
embed's."
  (let ((items (selected-run)))
    (unless (eq (first items) (focused-root))
      items)))

(defun run-to-cell (destination function &optional check)
  "Call FUNCTION with the items of the MOVABLE-RUN and the cell DESTINATION, if there
are items, and CHECK, when given, allows that cell's context and the cell."
  (when-let ((items (movable-run)))
    (when (or (null check) (funcall check (cell-context *wm* destination) destination))
      (funcall function items destination))))

(defun run-to-adjacent (direction function &optional check)
  "RUN-TO-CELL with the landing cell of the adjacent context DIRECTION of the current
one, if there is a context."
  (when-let ((context (adjacent-context direction)))
    (run-to-cell (landing-cell *wm* context) function check)))

(defun one-window-p (items)
  "True when ITEMS is one window."
  (and (null (rest items)) (not (container-p (first items)))))

(defun items-windows (items)
  "The windows of ITEMS, in order."
  (mapcan #'item-windows items))

(defun cell-holds-all-p (cell items)
  "True when CELL, NIL holding nothing, holds every window of ITEMS."
  (and cell
       (every (lambda (window) (cell-holds-window-p cell window))
              (items-windows items))))

(defun whole-float-of (cell items)
  "The item of CELL's float that ITEMS, siblings, are the whole of: the container
itself, or a run of two or more that is all its children; a container that is a
float's only child is part of that float. NIL for anything else."
  (when-let ((entry (holding-entry (cell-floating cell) (first items))))
    (let ((item (child-item entry)))
      (and (eq item (run-unit item items)) item))))

(defun check-float-shape (items source destination)
  "True when ITEMS do not float in the cell SOURCE, or are one window or a whole float
there, or the cell DESTINATION, NIL being one not yet made, holds every window of
theirs. Otherwise refuse."
  (or (not (holding-entry (cell-floating source) (first items)))
      (one-window-p items)
      (whole-float-of source items)
      (cell-holds-all-p destination items)
      (refuse "orrery: only a whole floating container, or one window of it, ~
can change context; nothing moved.")))

(defun check-movable (items source destination)
  "True when the cell DESTINATION is SOURCE, or every window of ITEMS is attachable and
CHECK-FLOAT-SHAPE allows them. Otherwise refuse."
  (or (eq destination source)
      (and (every (lambda (window) (check-attachable *wm* window))
                  (items-windows items))
           (check-float-shape items source destination))))

(defun move-floating-items (items destination source)
  "Move ITEMS, one window of the cell SOURCE or siblings floating there, to the cell
DESTINATION: one window by MOVE-WINDOW-TO, a whole float whole, and any other part of a
float only out of SOURCE, when DESTINATION holds it all; otherwise it is refused. The
outcome and what arrived, as MOVE-FLOAT-TO-CELL answers. Floats that went to a
current context's cell are shown (REVEAL-ARRIVED), and the keyboard follows them out of
an overlay."
  (if (one-window-p items)
      (move-window-to (first items) destination source)
      (with-overlay-focus
        (multiple-value-bind (outcome arrived)
            (cond ((eq destination source) :unchanged)
                  ((not (check-movable items source destination)) nil)
                  (t (let ((whole (whole-float-of source items)))
                       (if whole
                           (move-float-to-cell *wm* (current-seat) whole destination source)
                           (detach-held *wm* (items-windows items) destination source)))))
          (when (member outcome '(:moved :detached))
            (reveal-arrived (items-windows items) destination))
          (values outcome arrived)))))

(defun move-items (items destination &optional (source (focus-holder)) place)
  "Move ITEMS, siblings, from the cell SOURCE, which the keyboard's window is taken from,
to the cell DESTINATION: one window, which may float, by MOVE-WINDOW-TO; floating items by
MOVE-FLOATING-ITEMS; anything else, and tiles told a PLACE in DESTINATION's tree, by
MOVE-ITEMS-TO-CELL. Answers the windows that arrived."
  (cond ((and (one-window-p items) (not place))
         (when (eq :moved (move-window-to (first items) destination source))
           (list (first items))))
        ((holding-entry (cell-floating source) (first items))
         (multiple-value-bind (outcome arrived)
             (move-floating-items items destination source)
           (and (eq outcome :moved) (item-windows arrived))))
        (t (move-items-to-cell *wm* (current-seat) items destination source place))))

(defun carry-items (items destination &optional place)
  "Move ITEMS to the cell DESTINATION, at PLACE (MOVE-ITEMS), from the cell that holds the
focus, follow them there with the focus on the window that was focused, and keep a moved
container or run selected (DEC-214)."
  (let* ((focus (focused-window))
         (source (focus-holder))
         (arrived (move-items items destination source place)))
    (unless (cell-holds-window-p source focus)
      (follow-items items arrived focus destination))))

(defun follow-items (items arrived focus destination)
  "Take the keyboard to FOCUS in the cell DESTINATION (FOCUS-AT), and keep selected there
the container or run that ITEMS are, ARRIVED their windows."
  (focus-at focus destination)
  (unless (one-window-p items)
    (select-arrived arrived focus destination)))

(defun select-arrived (windows window cell)
  "Make the current seat's selection stand for what WINDOWS arrived in CELL as,
through WINDOW: the run in its tiles (ARRIVED-SELECTION), or the floating container
that holds WINDOW, when all of its windows are among WINDOWS. Otherwise no
selection, and none when a pin or a pad covers WINDOW there. Nothing without a seat."
  (when-let ((seat (current-seat)))
    (setf (seat-selection seat)
          (when (eq cell (focused-cell))
            (let ((tree (cell-holding-tree cell window))
                  (history (seat-stored-history seat)))
              (cond ((eq tree (cell-tree cell))
                     (arrived-selection windows tree window history))
                    ((and (container-p tree)
                          (subsetp (item-windows tree) windows :test #'eq))
                     (moved-container-selection seat cell tree))))))))

(define-command-family (direction (move-to-previous-context :previous)
                                  (move-to-next-context :next))
                       "Move the selection to the ~A context; the user stays.

It is the run, else the outlined container, else the focused window. A pin
unpins when it moves out."
  (run-to-adjacent direction #'move-items))

(defun run-to-context (designator function &optional check)
  "Call FUNCTION with the items of the MOVABLE-RUN and the ENTRY-CELL of the context
DESIGNATOR names, made when DESIGNATOR is a new name (CONTEXT-NAMED-OR-NEW), unless there
are no items or that cell is the one the keyboard's window is taken from. Nothing is made
or moved unless CHECK, when given, allows the context DESIGNATOR names already, or NIL for
a new name, and that context's cell, and then CHECK-MOVABLE the items."
  (let* ((known (find-context *wm* designator))
         (cell (and known (entry-cell known)))
         (source (focus-holder))
         (items (movable-run)))
    (when (and (not (eq cell source))
               (or known (stringp designator) (unresolved-context designator))
               (or (null check) (funcall check known cell))
               (or (null items) (check-movable items source cell)))
      (with-resolved-contexts (context-named-or-new (destination designator))
        (when items
          (funcall function items (or cell (entry-cell destination))))))))

(defun check-carry-destination (context cell)
  "True when a carry can follow the selection to CONTEXT, NIL for a name not yet used,
whose landing cell is CELL: one of the sequence, on display already or with a display that
can show it (CHECK-SWITCH). A pad and the pins are refused."
  (cond ((or (null context) (sequence-context-p *wm* context))
         (or (on-display-p cell) (check-switch *wm*)))
        ((pad-context-p *wm* context)
         (refuse "orrery: context ~S is a pad; carry-to-pad carries there; nothing moved."
                 (context-name context)))
        (t
         (refuse "orrery: the pins show in every context; pin sends there; nothing moved."))))

(defcommand move-to-context ((designator context))
  "Move the selection to the context DESIGNATOR names; the user stays. A string
no context has makes a new context of that name, as SWITCH-CONTEXT does.

It is the run, else the outlined container, else the focused window. A pin
unpins when it moves out. A pad that travels takes it where the pad is. Nothing happens
when the selection is already in the cell it would land in."
  (run-to-context designator #'move-items))

(defcommand carry-to-context ((designator context))
  "Move the selection to the context DESIGNATOR names; the user follows it there.
A string no context has makes a new context of that name, as SWITCH-CONTEXT
does.

It is the run, else the outlined container, else the focused window. Nothing happens
when the selection is already in the cell it would land in. A pad and the pins are
refused."
  (run-to-context designator #'carry-items #'check-carry-destination))

(define-command-family (direction (carry-to-previous-context :previous)
                                  (carry-to-next-context :next))
                       "Move the selection to the ~A context; the user follows it there.

It is the run, else the outlined container, else the focused window."
  (run-to-adjacent direction #'carry-items #'check-carry-destination))

(define-command-family (direction (attach-to-previous-context :previous)
                                  (attach-to-next-context :next))
                       "Attach every window selected to the ~A context as well."
  (when-let ((windows (selected-run-windows)))
    (with-overlay-focus
      (to-adjacent direction #'attach-to-context *wm* (current-seat) windows))))

(define-command-family (direction (swap-context-previous :previous)
                                  (swap-context-next :next))
                       "Exchange the current context with the ~A one in the sequence.

The trailing context stays last: it neither moves nor is passed."
  (when-let ((context (adjacent-context direction
                                        (butlast (context-sequence *wm*)))))
    (swap-contexts *wm* (current-context) context)))

(defcommand last-context ()
  "Switch to the first visited context after the current one, most recently used first,
if there is one: back to where the user was."
  (when-let ((context (last-visited-context *wm*)))
    (switch-context context)))

(defcommand attach-orphans ()
  "Attach every orphan, a window in no context, to the current context."
  (let ((seat (current-seat))
        (context (current-context)))
    (dolist (window (orrery.wm:orphans *wm*))
      (attach-to-context *wm* seat (list window) context))))

(defun showing-errors (command-line)
  "The shell text that runs COMMAND-LINE, the last stage of a picker's pipeline, and
shows what it prints to stderr, a refusal or a warning, as a noctalia notification."
  (format nil "{ said=$(~A 2>&1 >/dev/null); [ -z \"$said\" ] || noctalia msg notification-show orrery \"$said\"; }"
          command-line))

(defcommand pick-orphan ()
  "Choose an orphan, a window in no context, in noctalia's picker, and attach it
to the current context (IMP-057). Leaves any mode first, so the picker gets the
keys a mode would eat. Needs the orrery CLI on PATH."
  (with-programs ('pick-orphan "orrery" "noctalia")
    (leave-keymap)
    (spawn-on-own-path (format nil "orrery orphans | noctalia dmenu | ~A"
                               (showing-errors "orrery attach-window -")))))

(defcommand pick-command ()
  "Choose a command in noctalia's picker by name and run it, as Emacs's M-x does.
The list is the socket's own: `orrery commands`, kept to commands, labelled with
each one's summary and without EXIT-SESSION. The chosen name goes back through
the orrery CLI, so a command that needs arguments is offered but answers with
the argument error (IDE-022 defers prompting for them), shown as a refusal is
\(SHOWING-ERRORS). Leaves any mode first,
as PICK-ORPHAN does. Needs the orrery CLI and jq on PATH."
  (with-programs ('pick-command "orrery" "jq" "noctalia")
    (leave-keymap)
    (spawn-on-own-path
     (concatenate
      'string
      "orrery --json commands | jq -r '.[] | select(.kind == \"command\" and .name != \"exit-session\") | \"\\(.name)\\t\\(.summary)\"' | noctalia dmenu | cut -f1 | "
      (showing-errors "xargs -r orrery")))))

(defcommand prompt-rename-context ()
  "Ask for a new name for the current context in noctalia's launcher, then
rename it. Typed text is the answer: the launcher lists nothing. Escape changes
nothing. Leaves any mode first, as PICK-ORPHAN does. Needs the orrery CLI on
PATH."
  (with-programs ('prompt-rename-context "orrery" "noctalia")
    (leave-keymap)
    (spawn-on-own-path (format nil "noctalia dmenu -p 'Rename context' </dev/null | ~A"
                               (showing-errors "orrery rename-context -")))))

(defcommand set-window-attributes ((window window) (attributes attributes))
  "Merge ATTRIBUTES into WINDOW's record.
ATTRIBUTES is JSON text: an object of key to a string, or to an array of
strings. A key sets its value and a null value deletes the key. Keys are
1-64 characters from A-Za-z0-9._-/; strings are 1-256 characters, arrays
contain 1-16 strings. Each payload and resulting record has at most
32 keys and 8192 UTF-8 bytes of compact serialized JSON."
  (write-window-attributes window attributes))

(defcommand set-context-attributes ((context context) (attributes attributes))
  "Merge ATTRIBUTES into CONTEXT's record. CONTEXT is a context, its name or
its position in the sequence; a pinned context or a pad is named by its object
or, for a pad, its name. Return T when the merge succeeds, also when it changes
nothing, and NIL after a refusal.
Over the socket ATTRIBUTES is JSON text: an object of key to a string, or to an
array of strings. Natively it is also an alist of key to a string, a list of
strings, or NIL to delete the key. A key sets its value and a null value
deletes the key. Keys are 1-64 characters from A-Za-z0-9._-/; strings are
1-256 characters, arrays contain 1-16 strings. Each payload and resulting
record has at most 32 keys and 8192 UTF-8 bytes of compact serialized JSON.
On the WM thread only."
  (check-wm-thread *wm*)
  (with-contexts ((target context))
    (merge-context-attributes
     *wm* target
     (if (attribute-payload-p attributes)
         (attribute-payload-map attributes)
         attributes))))
