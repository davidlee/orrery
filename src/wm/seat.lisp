(in-package #:orrery.wm)

;;; Seats: river keyboards, their keymaps and their focus histories. Focus is
;;; per seat, each an MRU list of occurrences: one window in one cell
;;; (DEC-008, DEC-095). A seat knows the cell it last took the focus in; every
;;; other reader that depends on which cell is current takes the cell as an
;;; argument and passes it on unread. See design § Seats, reconciliation and
;;; dispatch and § Focus.

(defstruct (seat (:constructor make-seat (proxy)))
  "A river seat and what orrery knows about it."
  proxy                                       ; river-seat-v1
  (keymap '*root-keymap*)                     ; active keymap symbol; NIL once removed
  (gesture nil)                               ; what its mode is doing: a pending
                                              ; switch or step, :SELECTING, or NIL
  (modifiers 0)                               ; last modifier bits river reported
  (watched 0)                                 ; the mask last sent with modifiers_watch
  (known 0)                                   ; the bits MODIFIERS can vouch for
  (pointer-position nil)                      ; (x . y) global logical, or NIL
  (shell-interaction nil)                     ; the shell surface river named last, or NIL
  (interaction-instant 0)                     ; when that press arrived, by MOTION-INSTANT
  (clicks (make-clicks))                      ; the last press on a bar, and until when
                                              ; presses are ignored (src/model/gesture.lisp)
  (drag nil)                                  ; a drag, :ending, or NIL
  (pressed-modifiers nil)                     ; modifier bits of the press that started a drag, or NIL
  (wl-seat nil)                               ; the core wl_seat bound for this seat, or NIL
  (wl-pointer nil)                            ; the chrome pointer, a chrome-pointer, or NIL
  (chrome-buttons '())                        ; button codes the chrome pointer holds now
  (chrome-press nil)                          ; a chrome-press, or NIL
  (eating-p nil)                              ; whether the last eat request was ensure
  (xkb-seat nil)                              ; river_xkb_bindings_seat_v1, or NIL
  (idle-notification nil)                     ; an idle-notification, or NIL
  (idleness nil)                              ; (:idle BOOLEAN :since INSTANT), or NIL
                                              ; while river is not asked
  (layer-seat nil)                            ; river_layer_shell_seat_v1, or NIL
  (layer-focus nil)                           ; :exclusive, :non-exclusive, or NIL
  (sent-focus nil)                            ; the window last sent focus_window, NIL
                                              ; for no window, :FORGOTTEN, or
                                              ; :RESTORED after a restore (sends at once)
  (requested-focus :none)                     ; the focus sent river and not yet settled: a
                                              ; window, NIL for clear_focus, or :none
  (keyboard-window nil)                       ; the window river last gave its keyboard,
                                              ; as far as orrery knows, or NIL
  (sent-cursor-theme nil)                     ; the theme last sent set_xcursor_theme, or NIL
  (bindings (make-hash-table :test 'equalp))  ; trigger -> binding object
  (%active-cell nil)                          ; the cell it last took the focus
                                              ; in; read with ACTIVE-CELL
  (%focus-history '() :type list)             ; occurrences; read with SEAT-HISTORY
  ;; the seat selection, or NIL; opaque here (src/model/selection.lisp); read
  ;; with SEAT-SELECTION
  (%selection nil)
  (removed-p nil))

(define-owned-slots seat
  :owned (keymap gesture %focus-history %active-cell %selection drag
          pressed-modifiers clicks)
  :excluded ((proxy :e1) (wl-seat :e1) (wl-pointer :e1) (xkb-seat :e1)
             (layer-seat :e1) (idle-notification :e1)
             (idleness :e2)
             (modifiers :e2) (known :e2) (pointer-position :e2)
             (chrome-buttons :e2) (layer-focus :e2) (keyboard-window :e2)
             (removed-p :e2)
             (watched :e3) (eating-p :e3) (sent-focus :e3) (requested-focus :e3)
             (sent-cursor-theme :e3) (bindings :e3)
             (shell-interaction :e6) (interaction-instant :e6) (chrome-press :e6)))

(defvar *root-keymap* (empty-keymap)
  "The keymap a seat uses at root (DEC-005). defkeymap fills it.")

(defvar *seat* nil
  "The seat the running binding is for, or NIL outside a press.")

(defun step-resolution (step seat wm)
  "(values subject window): STEP's subject as it stands in its cell of WM now,
the window itself or the container its id names in the trees the cell shows
\(FOREST-CONTAINER of SHOWN-FOREST), and that subject's window (SUBJECT-WINDOW) among
those the cell owns (OWNED-WINDOWS) while WM shows it, chosen by SEAT's stored history:
never SEAT-HISTORY, which reads PENDING-CANDIDATE. NIL when it does not resolve:
the cell not shown, the window closed or covered, the container gone or with no
such window. So hiding the step's cell ends a previewing step (DEC-284). Derived
at every read, nothing kept (DEC-364)."
  (let* ((cell (pending-step-cell step))
         (held (pending-step-subject step))
         (owned (and (member cell (shown-cells wm) :test #'eq)
                     (owned-windows wm cell)))
         (subject (if (window-p held)
                      (and (member held owned :test #'eq) held)
                      (destructuring-bind (tree . floating) (shown-forest wm cell)
                        (forest-container tree floating held))))
         (window (and subject
                      (subject-window subject owned
                                      (seat-owned-history seat cell wm
                                                          (seat-stored-history seat))))))
    (when window
      (values subject window))))

(defun reach-origin (seat &optional (wm *wm*))
  "(values subject window cell): where SEAT's next reach step measures from. The
pending step's subject, its window and its cell while the step resolves
\(STEP-RESOLUTION); else, as with nothing pending, SEAT's focused window as both,
in the cell that shows it (DEC-360). NIL without a focused window there."
  (let ((step (seat-pending seat)))
    (multiple-value-bind (subject window)
        (and (pending-step-p step) (step-resolution step seat wm))
      (if window
          (values subject window (pending-step-cell step))
          (let* ((focus (keyboard-focus seat wm))
                 (cell (showing-cell focus wm)))
            (and cell (values focus focus cell)))))))

(defun pending-candidate (seat &optional (wm *wm*))
  "The occurrence SEAT's pending gesture previews, resolved at every read, or
NIL. A switch's: the window of its candidate in the cell of WM that shows it
\(SHOWING-CELL), suppressed there or not, so a minimised candidate is previewed
restored (DEC-357, DEC-358); without a WM, the candidate as the snapshot stores
it, as SEAT-FOCUS-HISTORY is unfiltered without one. A step's: its subject's
window in its cell (STEP-RESOLUTION); none without a WM. NIL when SEAT is NIL,
nothing is pending, or the gesture's window no longer resolves. Focus elsewhere
keeps FOCUSABLE-CELL (TAKE-FOCUS, DEC-328)."
  (let ((gesture (seat-pending seat)))
    (etypecase gesture
      (null nil)
      (pending-switch
       (let ((candidate (switch-candidate gesture)))
         (if wm
             (let* ((window (occurrence-window candidate))
                    (cell (showing-cell window wm)))
               (and cell (occurrence cell window)))
             candidate)))
      (pending-step
       (let ((window (and wm (nth-value 1 (step-resolution gesture seat wm)))))
         (and window (occurrence (pending-step-cell gesture) window)))))))

(defun seat-monitor (seat wm)
  "The monitor of WM that SEAT is on: the focused one for the primary seat. For another, the
one of the cell it last took the focus in, while that monitor's stack is shown
\(SHOWN-MONITORS), else the focused one."
  (or (and (not (eq seat (primary-seat wm)))
           (find (cell-monitor wm (seat-stored-cell seat)) (shown-monitors wm)))
      (focused-monitor wm)))

(defun seat-history (seat &optional (wm *wm*))
  "SEAT's occurrences, most recent first; NIL when SEAT is NIL. While a switch
is pending, the stored history with the occurrence its candidate is shown in now
raised (DEC-058, DEC-264); writers keep writing the stored history."
  (and seat (effective-history (seat-%focus-history seat)
                               (pending-candidate seat wm))))

(defun remembered-occurrences (seat wm)
  "SEAT's history (SEAT-HISTORY), then, in each shown cell of WM, the windows of its embeds
the history does not have there, as their homes remember them (EMBEDS-FOCUS-ORDER). NIL
when SEAT is NIL."
  (let ((history (seat-history seat wm)))
    (and seat
         (remove-duplicates
          (append history
                  (loop for cell in (shown-cells wm)
                        append (loop for window in (embeds-focus-order wm cell history)
                                     collect (occurrence cell window))))
          :test #'equal :from-end t))))

(defun switch-occurrences (seat &optional (wm *wm*))
  "The occurrences SEAT's switcher offers, most recent first: those whose cell is
the one the display shows their window in, so the current cell, the pinned cell
and the shown pad all contribute and a window in two of them appears once.
SHOWING-CELL reads what a cell holds, not its plan, so a folded or zoomed window
is held and the first branch offers it. The fallback keeps the occurrences of a
stale window, one no cell of WM holds any more, in the cells it is remembered
in, when the display shows one of them. A live window no shown cell can show,
held only by a background context, by a hidden pad, or by the pinned cell in a
layer it does not draw, is not offered. One suppressed in the cell that shows it
is offered there, to be restored on commit (DEC-358). The windows of a shown cell's
embeds that SEAT has not focused there yet come last (EMBEDS-FOCUS-ORDER). The seat's present
KEYBOARD-FOCUS comes first, since after a fallback it may not be the most recent."
  (let* ((occurrences
           (remove-if-not (lambda (occurrence)
                            (let* ((window (occurrence-window occurrence))
                                   (shown (showing-cell window wm)))
                              (if shown
                                  (eq (occurrence-cell occurrence) shown)
                                  (and (member (occurrence-cell occurrence)
                                               (shown-cells wm) :test #'eq)
                                       (null (window-cells wm window))))))
                          (remembered-occurrences seat wm)))
         (focus (keyboard-focus seat wm))
         (first (find focus occurrences :key #'occurrence-window :test #'eq)))
    (if first
        (cons first (remove first occurrences :test #'equal))
        occurrences)))

(defun pending-subject (seat &optional (wm *wm*))
  "What committing SEAT's pending gesture restores, and what its preview shows
open: a switch's candidate window, or what opens a step's subject as it resolves in
its cell (STEP-RESOLUTION, ITEM-TO-OPEN), a window or a container. NIL when nothing is
pending or the step does not resolve."
  (let ((gesture (seat-pending seat)))
    (etypecase gesture
      (null nil)
      (pending-switch (occurrence-window (switch-candidate gesture)))
      (pending-step (and wm (multiple-value-call #'item-to-open
                             (step-resolution gesture seat wm)))))))

(defun occurrence-suppressed-p (occurrence)
  "True when OCCURRENCE's window is suppressed in its cell (SUPPRESSED-IN-P)."
  (suppressed-in-p (occurrence-window occurrence) (occurrence-cell occurrence)))

(defun commit-pending (seat &optional (wm *wm*))
  "Commit SEAT's pending gesture: when its candidate (PENDING-CANDIDATE) is
suppressed in its cell, first restore the subject (PENDING-SUBJECT, RESTORE-ITEM)
and show the floats that hold it of the context its cell's display shows
\(REVEAL-FLOAT), as RESTORE-LAST does (DEC-345);
then store the focus history with the candidate raised, so no other cell's
occurrences are lost (DEC-104), and the candidate's cell as the one SEAT last
took the focus in (STORE-ACTIVE-CELL), so the keyboard stays there (RV-133). The
history raise is the focus write: no USER-FOCUS. Without a WM it writes the
history alone. A candidate that does not resolve commits nothing. NIL then, else
the history it stored. Leaves the gesture in place: the caller ends it (LEAVE-MODE)."
  (let ((candidate (pending-candidate seat wm)))
    (when candidate
      (when (and wm (occurrence-suppressed-p candidate))
        (restore-item (occurrence-cell candidate) (pending-subject seat wm) wm)
        (reveal-float (occurrence-window candidate) wm
                      (presented-cell wm (cell-monitor wm (occurrence-cell candidate)))))
      (setf (seat-%focus-history seat)
            (effective-history (seat-%focus-history seat) candidate))
      (store-active-cell seat (occurrence-cell candidate) wm)
      (seat-%focus-history seat))))

(defun seat-selection (seat)
  "The selection SEAT has made, or NIL, as when SEAT is NIL; opaque here
(src/model/selection.lisp)."
  (and seat (seat-%selection seat)))

(defun (setf seat-selection) (selection seat)
  "Make SELECTION SEAT's selection, replacing any; return SELECTION."
  (setf (seat-%selection seat) selection))

(defun seat-switch (seat)
  "SEAT's pending switch, or NIL."
  (let ((gesture (seat-gesture seat)))
    (and (pending-switch-p gesture) gesture)))

(defun seat-pending (seat)
  "SEAT's pending gesture, a switch or a step, or NIL, as when SEAT is NIL."
  (let ((gesture (and seat (seat-gesture seat))))
    (and (or (pending-switch-p gesture) (pending-step-p gesture)) gesture)))

(defun seat-selecting-p (seat)
  "True when SEAT's mode changes its selection's run; NIL when SEAT is NIL."
  (eq :selecting (and seat (seat-gesture seat))))

(defun seat-stored-history (seat)
  "SEAT's stored focus history, ignoring a pending switch; NIL when SEAT is
NIL. For identity checks only (DEC-083): compare it with EQ."
  (and seat (seat-%focus-history seat)))

(defun seat-stored-cell (seat)
  "The cell SEAT last took the focus in, or NIL, as when SEAT is NIL. The pointer
alone: ACTIVE-CELL also follows a pending switch's preview and falls back when
the cell is not shown."
  (and seat (seat-%active-cell seat)))

(defun seat-owned-history (seat cell &optional (wm *wm*) (history (seat-history seat wm)))
  "The windows of HISTORY, SEAT's by default (SEAT-HISTORY), that SEAT has focused
in CELL and CELL owns, the suppressed among them, most recent first: what CELL's floats are stacked by (PLAN-INPUTS), so that a
shaded float keeps its place. '() when SEAT is NIL, and unfiltered when WM is NIL or CELL is no cell of WM. A
window a cell of WM holds is left out when CELL does not own it, whether a
shown cell above holds it or no tier of CELL holds it. A window no cell holds any
more is a stale occurrence and stays, as it does today. The stored history keeps
everything, so unpinning brings the old order back (design § Focus)."
  (let ((windows (history-windows history cell)))
    (if (and wm (cell-context wm cell))
        (let ((owned (owned-windows wm cell)))
          (remove-if (lambda (window)
                       (and (window-cells wm window)
                            (not (member window owned :test #'eq))))
                     windows))
        windows)))

(defun seat-focus-history (seat cell &optional (wm *wm*) (history (seat-history seat wm))
                                               forest)
  "The windows SEAT may have in focus in CELL, most recent first: SEAT-OWNED-HISTORY
of HISTORY less the windows FOREST, CELL's as shown when NIL (SHOWN-FOREST), suppresses,
so that none is ever CELL's focus, its fallback after a departure, or what its
layout opens. The stored history keeps them, so a restored window takes its old
place. With none left, those of CELL's embeds that it owns, as their homes remember
them (EMBEDS-FOCUS-ORDER): a host remembers an embed's window only once SEAT focuses it
there. Unfiltered where SEAT-OWNED-HISTORY is."
  (let ((windows (seat-owned-history seat cell wm history)))
    (if (and seat wm (cell-context wm cell))
        (destructuring-bind (tree . floating) (or forest (shown-forest wm cell))
          (let ((suppressed (suppressed-windows tree floating)))
            (or (items-without windows suppressed)
                (items-without (owned-only (embeds-focus-order wm cell history)
                                           (owned-windows wm cell))
                               suppressed))))
        windows)))

(defun seat-focus (seat cell &optional (wm *wm*))
  "The window SEAT has in focus in CELL, or NIL, as when SEAT is NIL. WM, the
seat's by default, is what SEAT-FOCUS-HISTORY filters CELL's windows by."
  (first (seat-focus-history seat cell wm)))

(defun active-cell (seat &optional (wm *wm*))
  "The shown cell that has SEAT's keyboard: the one a pending switch's candidate
is shown in, unless it is suppressed there, else the one it last took the focus
in, else, when that one is not shown, the presented cell of SEAT's monitor
\(SEAT-MONITOR); NIL when SEAT is NIL (DEC-264). A suppressed candidate leaves
the keyboard on the committed focus until commit restores it (design § The keyboard while pending)."
  (when seat
    (let* ((candidate (pending-candidate seat wm))
           (cell (if (and candidate (not (occurrence-suppressed-p candidate)))
                     (occurrence-cell candidate)
                     (seat-%active-cell seat))))
      (if (member cell (shown-cells wm) :test #'eq)
          cell
          (presented-cell wm (seat-monitor seat wm))))))

(defun keyboard-focus (seat &optional (wm *wm*))
  "SEAT's focus and the cell it is in, as (values window cell): the focus in its
ACTIVE-CELL, else, when that cell is an overlay's (the pinned cell's or a
shown pad's) and has none, the focus in the presented cell of SEAT's monitor
\(SEAT-MONITOR). So a pin or a pad
the seat focused keeps the keyboard, and an overlay it did not leaves it in the
base (design § Focus). NIL and NIL when SEAT is NIL."
  (when seat
    (let* ((presented (presented-cell wm (seat-monitor seat wm)))
           (cell (active-cell seat wm))
           (window (seat-focus seat cell wm)))
      (if (or window (not (overlay-cell-p wm cell)))
          (values window cell)
          (values (seat-focus seat presented wm) presented)))))

(defun shown-focus (seat &optional (wm *wm*))
  "(values window cell): SEAT's pending candidate when it resolves, else its
KEYBOARD-FOCUS. What the focus colour and the focused raise paint; sending the
keyboard focus reads KEYBOARD-FOCUS. The two part only while a suppressed
candidate is previewed."
  (let ((candidate (pending-candidate seat wm)))
    (if candidate
        (values (occurrence-window candidate) (occurrence-cell candidate))
        (keyboard-focus seat wm))))

(defun above-focus-p (cell seat &optional (wm *wm*))
  "Whether CELL is shown above the cell SEAT has in focus on CELL's monitor: that of its
SHOWN-FOCUS when it is on that monitor, else the one MONITOR-FOCUS answers there. False
without a SEAT."
  (when seat
    (let* ((monitor (cell-display-monitor wm cell))
           (focused (nth-value 1 (shown-focus seat wm)))
           (base (if (eq monitor (cell-monitor wm focused))
                     focused
                     (nth-value 1 (monitor-focus seat monitor wm)))))
      (member cell (rest (member base (display-cells wm monitor) :test #'eq)) :test #'eq))))

(defun monitor-focus (seat monitor &optional (wm *wm*))
  "(values window cell) SEAT gets when MONITOR of WM is focused: the window it used last
there, by its stored history, in whichever cell of MONITOR's stack that was; else the one
the layout of the presented cell shows (CELL-WINDOW), and that cell, the window NIL when it
shows none. Ownership is reckoned with MONITOR on top, as once focused: its own stack alone
decides it."
  (let ((tiers (display-tiers wm :cells (display-cells wm monitor)))
        (history (seat-stored-history seat)))
    (multiple-value-bind (window cell)
        (recent-owned-window (focusable-tiers tiers) history)
      (if window
          (values window cell)
          (let ((presented (presented-cell wm monitor)))
            (values (cell-window tiers presented history) presented))))))

(defun focus-monitor (seat monitor &optional (wm *wm*))
  "Give SEAT the keyboard on MONITOR of WM, on what MONITOR-FOCUS answers: end its
gesture, store the focus, or the cell alone where there is no window (FOCUS-OR-STORE), and
forget the focus last sent (FORGET-SENT-FOCUS)."
  (end-gesture seat)
  (multiple-value-bind (window cell) (monitor-focus seat monitor wm)
    (focus-or-store seat window cell wm))
  (forget-sent-focus seat))

(defun call-with-selection (function seat cell &rest arguments)
  "Call FUNCTION with what the model resolves a selection from, SEAT's in CELL:
the selection, the stored tree that holds SEAT's focus there (CELL-HOLDING-TREE),
that focus and SEAT's stored history, then ARGUMENTS. Return its values. Without a
SEAT all but the tree are NIL."
  (let ((focus (seat-focus seat cell)))
    (apply function (seat-selection seat) (cell-holding-tree cell focus) focus
           (seat-stored-history seat) arguments)))

(defun selecting-far-end (seat cell &optional (wm *wm*))
  "The far end of SEAT's run (SELECTION-FAR-END) while SEAT is selecting and CELL
has its keyboard (KEYBOARD-FOCUS), where its selection is made; else NIL. What
CELL's camera follows in place of the focus (IMP-175)."
  (when (and (seat-selecting-p seat)
             (eq cell (nth-value 1 (keyboard-focus seat wm))))
    (call-with-selection #'selection-far-end seat cell)))

(defun previous-window (seat cell)
  "The window SEAT had in focus in CELL before its focus, or NIL."
  (second (seat-focus-history seat cell)))

(defun store-active-cell (seat cell wm)
  "Store CELL as the one SEAT last took the focus in; return it. For the primary seat of
WM, CELL's monitor becomes the focused one (USE-MONITOR). Without a WM, or for a cell of
none of its monitors, only the cell is stored."
  (setf (seat-%active-cell seat) cell)
  (when (and wm (eq seat (primary-seat wm)))
    (let ((monitor (cell-monitor wm cell)))
      (when monitor
        (use-monitor wm monitor))))
  cell)

(defun focus-or-store (seat window cell wm)
  "Give SEAT the focus on WINDOW in CELL of WM, or with no WINDOW store the cell alone
\(STORE-ACTIVE-CELL)."
  (if window
      (setf (seat-focus seat cell wm) window)
      (setf (seat-stored-cell seat wm) cell)))

(defun (setf seat-focus) (window seat cell &optional (wm *wm*))
  "Give SEAT the focus on WINDOW in CELL: raise the occurrence in the stored
history, and record CELL as the cell it last took the focus in
\(STORE-ACTIVE-CELL, which WM is for). While a switch
is pending, SEAT-FOCUS still reads its candidate. Returns WINDOW."
  (setf (seat-%focus-history seat)
        (mru-raise (seat-%focus-history seat) (occurrence cell window)))
  (store-active-cell seat cell wm)
  window)

(defun take-focus (seat window &optional (wm *wm*) top)
  "Focus WINDOW for SEAT as the user asked, in the cell of WM that shows it
\(FOCUSABLE-CELL, with the monitor TOP reckoned on top): (SETF SEAT-FOCUS), then
FORGET-SENT-FOCUS, so SEND-FOCUS sends it even when it is unchanged. A window no shown
cell holds, and one suppressed where it is shown, change nothing: the window is not
restored.
Moving the keyboard to a cell other than SEAT's ACTIVE-CELL ends its gesture, a
pending switch or a span being selected, as switching context does."
  (let ((cell (and wm window (focusable-cell window wm top))))
    (when cell
      (unless (eq cell (active-cell seat wm))
        (end-gesture seat))
      (setf (seat-focus seat cell wm) window)
      (forget-sent-focus seat))))

(defun user-focus (seat window &optional (wm *wm*) top)
  "Focus WINDOW for SEAT as the user chose it directly: END-GESTURE, then
TAKE-FOCUS in WM's display, TOP as it takes it. A window TAKE-FOCUS refuses changes
nothing, the gesture included (design § Focus)."
  (when (and wm window (focusable-cell window wm top))
    (end-gesture seat)
    (take-focus seat window wm top)))

(defun click-focus (seat window &optional (wm *wm*))
  "Focus WINDOW for SEAT when a shown cell of WM holds it, tiled or floating, by
USER-FOCUS. A removed seat changes nothing (DEC-020)."
  (unless (seat-removed-p seat)
    (user-focus seat window wm)))

;;; A press on chrome. River hit tests the frame it has on screen, so a press
;;; names a shell surface of that frame and nothing else: the live table is what
;;; resolves it (design § Act on River's chosen surface), and the seat's pointer
;;; picks the region of it (CHR-036).

(defun record-press (seat surface instant)
  "Record a press of SEAT on SURFACE, a shell surface river named at INSTANT, for the
next ACT-ON-PRESSES. A later press replaces it."
  (setf (seat-shell-interaction seat) surface
        (seat-interaction-instant seat) instant))

(defun named-chrome-surface (wm role)
  "The live chrome-surface whose river role is ROLE, or nil: a surface river has
unmapped takes no press by name."
  (loop for chrome-surface being the hash-values of (wm-chrome wm)
        when (eq role (chrome-surface-role chrome-surface))
          return chrome-surface))

(defun press-region-holds-p (wm region)
  "Whether REGION still holds in what WM shows of its cell (SHOWN-FOREST): the window it
names is its subject or is inside it, a container; the subject is still in the tree or
in a float; and no container around its subject is minimised. A window gone,
moved out of its subject or moved out of the cell leaves the region stale, and so
does a bar folded away with the container it is in."
  (let ((window (press-region-window region))
        (subject (press-region-subject region)))
    (destructuring-bind (tree . floating) (shown-forest wm (press-region-cell region))
      (and (or (eq subject window) (inside-p window subject))
           (lineage (holding-tree tree floating subject) subject)
           (not (folded-away-p tree floating subject))))))

(defstruct chrome-press
  "A left-button press on a chrome surface: its SURFACE and POSITION, the
INSTANT it arrived, the RELEASE-INSTANT its release did, NIL until it is seen,
and CONSUMED-P once a hold has taken it."
  surface position instant release-instant consumed-p)

;; A press on a bar takes hold of its item; the drag session is in drag.lisp.
;; What opens and minimises an item is in membership.lisp.
(declaim (ftype (function (t t) t) grab-bar)
         (ftype (function (t t t) t) minimise-item)
         (ftype (function (t t &optional t) t) restore-item))

(defun bar-focus (wm seat press)
  "The window that PRESS, SEAT's on the bar of an open subject or of one just opened,
focuses: the subject, a window; or the window SEAT focused last of those open in the
subject, a container, that its cell owns (OWNED-WINDOWS), else the first; or, where none
need be open, of all in it (SUBJECT-WINDOW). NIL when
there is none: no other window will do, since a pad may show it."
  (let ((subject (press-subject press))
        (cell (press-cell press)))
    (subject-window subject (owned-windows wm cell)
                    (seat-owned-history seat cell wm))))

(defvar *double-click-interval* 300
  "Milliseconds: the longest time between the two presses of a double-click on a
title, and how long after a click opens something presses on bars are ignored.")

(defun finish-click (wm seat instant)
  "End SEAT's last press on a bar as a click, at INSTANT, when a hold is released
or any other bar is pressed: do what CLICKS-RELEASED says. What it restores
\(ITEM-TO-OPEN) is focused, by BAR-FOCUS."
  (let ((press (clicks-press (seat-clicks seat))))
    (multiple-value-bind (clicks outcome) (clicks-released (seat-clicks seat) instant
                                                         *double-click-interval*)
      (setf (seat-clicks seat) clicks)
      (ecase outcome
        (:minimise (minimise-item wm (press-cell press) (press-subject press)))
        (:restore
         (let ((window (bar-focus wm seat press)))
           (restore-item (press-cell press)
                         (item-to-open (press-subject press) window) wm)
           (click-focus seat window wm)))
        ((nil))))))

(defun press-bar-region (wm seat region instant &optional surface)
  "Act on SEAT's press, at INSTANT, in REGION, which WM still shows, on SURFACE.
When CLICKS-PRESSED does not ignore it and HELD-CHROME-PRESS answers an
unreleased press whose GRAB-BAR hold starts, the hold owns the click and its
release ends it, after focusing REGION's window. Otherwise the click path runs at
the press: an open subject is focused (BAR-FOCUS, or the window REGION names when
a higher tier covers every window open in the subject), and any bar, including
one that can take no hold or whose release was already seen, ends its click
here."
  (let* ((subject (press-region-subject region))
         (cell (press-region-cell region))
         (child (destructuring-bind (tree . floating) (shown-forest wm cell)
                  (occurrence-child tree floating subject)))
         (press (make-press :subject subject :cell cell :time instant
                            :shaded-p (minimised-p child)
                            :title-p (press-region-title-p region))))
    (multiple-value-bind (clicks outcome) (clicks-pressed (seat-clicks seat) press
                                                        *double-click-interval*)
      (setf (seat-clicks seat) clicks)
      (unless (or (eq :ignored outcome)
                  (let ((chrome-press (held-chrome-press seat surface)))
                    (and chrome-press
                         (null (chrome-press-release-instant chrome-press))
                         (grab-bar seat region))))
        (when (eq :focus outcome)
          (click-focus seat
                       (or (bar-focus wm seat press)
                           (and (open-windows subject) (press-region-window region)))
                       wm))
        (finish-click wm seat instant)))))

(defun press-chrome (wm seat role instant)
  "Act on a press river reported on ROLE for SEAT at INSTANT, in the region of it that
holds the pointer (PRESSED-REGION), by PRESS-BAR-REGION, passing the chrome
surface the region lies on. A press in no region, one whose cell is not one of
SHOWN-CELLS or no longer draws its window (HELD-WINDOWS), and one that no longer
holds its window do nothing. A press acted on, on a monitor the seat is not on, focuses that
monitor first (FOCUS-MONITOR)."
  (let* ((chrome-surface (named-chrome-surface wm role))
         (region (and chrome-surface
                      (pressed-region (chrome-surface-item chrome-surface)
                                      (seat-pointer-position seat)))))
    (when (and region
               (member (press-region-cell region) (shown-cells wm) :test #'eq)
               (member (press-region-window region)
                       (held-windows wm (press-region-cell region)) :test #'eq)
               (press-region-holds-p wm region))
      (let ((monitor (cell-monitor wm (press-region-cell region))))
        (unless (eq monitor (seat-monitor seat wm))
          (focus-monitor seat monitor wm)))
      (press-bar-region wm seat region instant (chrome-surface-surface chrome-surface)))))

(defun act-on-presses (wm)
  "Act on the shell surface interactions river reported since the last manage
sequence: the primary seat's press on chrome does what its bar says. A
press another seat holds is dropped, its own focus being none of orrery's
business, and the recording is consumed either way, so no press is acted on
twice. Each press is one CALL-UNIT: one that fails is reported and rolled back,
and the others still run."
  (dolist (seat (wm-seats wm))
    (let ((role (shiftf (seat-shell-interaction seat) nil)))
      (when (and role (eq seat (primary-seat wm)))
        (call-unit "a press on chrome"
                   (lambda ()
                     (press-chrome wm seat role (seat-interaction-instant seat)))
                   :actor :user)))))

(defun remember-window (seat cell window)
  "Add WINDOW in CELL to SEAT's history last when it is not there already,
leaving the focus alone: an attach to a cell that is not current. Returns
WINDOW."
  (setf (seat-%focus-history seat)
        (history-append (seat-%focus-history seat) (occurrence cell window)))
  window)

(defun fallback-focus (seat wm)
  "(values window cell): the window the presented cell of SEAT's monitor (SEAT-MONITOR)
shows it (CELL-WINDOW), or NIL, and that cell."
  (let ((cell (presented-cell wm (seat-monitor seat wm))))
    (values (cell-window (wm-tiers wm) cell (seat-history seat wm)) cell)))

(defun remember-fallbacks (wm)
  "Give each live seat of WM that has no keyboard focus its FALLBACK-FOCUS, last in its
history: KEYBOARD-FOCUS finds it, and a window the seat used before still comes first
once it is shown again (DEC-472)."
  (dolist (seat (live-seats wm))
    (unless (keyboard-focus seat wm)
      (multiple-value-bind (window cell) (fallback-focus seat wm)
        (when window
          (remember-window seat cell window))))))

(defun replace-stored-history (seat occurrences)
  "Make OCCURRENCES, most recent first, the whole of SEAT's stored focus
history, replacing what it held: the one writer a restore maps a saved focus
through, since the history of the process a restore follows is not this one's.
Returns OCCURRENCES."
  (setf (seat-%focus-history seat) occurrences))

(defun (setf seat-stored-cell) (cell seat &optional (wm *wm*))
  "Make CELL the cell SEAT last took the focus in, leaving its history as it is;
return CELL. For a restore and for a cell with nothing to focus: (SETF SEAT-FOCUS)
would also raise a window in the history (DEC-296)."
  (store-active-cell seat cell wm))

(defun forget-active-cell (seat test)
  "Clear SEAT's stored pointer, SEAT-%ACTIVE-CELL, when TEST holds of the cell
it names, and answer true when it did. A cleared pointer reads as the presented
cell, so the keyboard returns to the base (design § Focus). A seat with no
pointer, or one TEST keeps, is left alone."
  (let ((cell (seat-%active-cell seat)))
    (when (and cell (funcall test cell))
      (setf (seat-%active-cell seat) nil)
      t)))

(defun drop-from-switch (seat predicate)
  "Take the occurrences PREDICATE accepts from SEAT's pending switch, if any; the
switch goes with the last of them."
  (when (seat-switch seat)
    (setf (seat-gesture seat) (switch-drop (seat-switch seat) predicate))))

(defun move-occurrences (wm from to &key (going-p (constantly t)) (staying-p (constantly nil)))
  "Make every seat of WM, removed seats included, remember in the cell TO what its stored
history has in the cell FROM of the windows GOING-P accepts, each in its place; one
STAYING-P accepts too is remembered in both. Of two that are then the same, the more recent
stays."
  (dolist (seat (wm-seats wm))
    (setf (seat-%focus-history seat)
          (remove-duplicates
           (loop for entry in (seat-%focus-history seat)
                 for window = (occurrence-window entry)
                 for going = (and (eq (occurrence-cell entry) from) (funcall going-p window))
                 when (or (not going) (funcall staying-p window))
                   collect entry
                 when going
                   collect (occurrence to window))
           :test #'equal :from-end t))))

(defun forget-cells (wm cells)
  "Leave nothing in any seat of WM, removed seats included, that names one of CELLS, which
are about to go."
  (flet ((gone-p (occurrence) (member (occurrence-cell occurrence) cells :test #'eq)))
    (dolist (seat (wm-seats wm))
      (setf (seat-%focus-history seat) (history-drop (seat-%focus-history seat) #'gone-p))
      (drop-from-switch seat #'gone-p)
      (forget-active-cell seat (lambda (cell) (member cell cells :test #'eq))))))

(defun forget-occurrences (wm predicate)
  "Drop the occurrences PREDICATE accepts from every seat in WM, removed seats
included, and from each pending switch, which keeps an entry whose window a
shown cell still shows: a window moved to another cell keeps its place in the
switch, while one no cell holds any more goes, as a closed window does. A seat
whose focus went falls back to the next window of its own history in that cell;
one that remembers nothing more in its ACTIVE-CELL forgets that cell, so the
keyboard returns to the base and the next window to be pinned does not take it
\(design § Focus; RV-134)."
  (dolist (seat (wm-seats wm))
    (setf (seat-%focus-history seat)
          (history-drop (seat-%focus-history seat) predicate))
    (drop-from-switch seat (lambda (occurrence)
                             (and (funcall predicate occurrence)
                                  (null (showing-cell
                                         (occurrence-window occurrence) wm)))))
    (forget-active-cell
     seat (lambda (cell) (null (seat-focus-history seat cell wm))))))

(defun mark-seat-removed (seat &optional (wm *wm*))
  "Record that river removed SEAT: no keymap, no gesture, no drag and no
press on chrome still to act on. The drag slot goes with the seat it would be
ended on, so no op_end is sent (DEC-120). Reconcile destroys its bindings and
REAP-REMOVED-SEATS its proxy (DEC-007). When SEAT was the primary seat of WM, the monitor
of the next one's cell, if it has one, becomes the focused one."
  (let ((primary-p (and wm (eq seat (primary-seat wm)))))
    (setf (seat-removed-p seat) t
          (seat-keymap seat) nil
          (seat-gesture seat) nil
          (seat-drag seat) nil
          (seat-shell-interaction seat) nil)
    (retire-chrome-pointer seat)
    (let ((next (and primary-p (primary-seat wm))))
      (when next
        (store-active-cell next (seat-stored-cell next) wm)))))

(defun primary-seat (wm)
  "The first seat in WM that river has not removed, or NIL."
  (first (live-seats wm)))

(defun live-seats (wm)
  "The seats of WM that river has not removed. A removed seat gets no per-seat
object: anything made for it is inert, and REAP-REMOVED-SEATS destroys what it
has."
  (remove-if #'seat-removed-p (wm-seats wm)))

(defun current-seat (&optional (wm *wm*))
  "*SEAT* when a binding is running, else the primary seat: the first seat
in WM that is not removed, or NIL. On the WM thread only."
  (or *seat*
      (progn (check-wm-thread wm)
             (primary-seat wm))))

(defun reap-removed-seats (wm)
  "Destroy each removed seat's bindings-seat, layer-shell seat and idle
notification, then its seat proxy, and drop its record. Its bindings went earlier, when the keymap was
reconciled (DEC-007). No cancel is sent: the eat flag goes with river's seat."
  (let ((live '()))
    (dolist (seat (wm-seats wm))
      (cond ((seat-removed-p seat)
             (when (seat-xkb-seat seat)
               (river-xkb-bindings-seat-v1-destroy (seat-xkb-seat seat))
               (setf (seat-xkb-seat seat) nil))
             (when (seat-layer-seat seat)
               (river-layer-shell-seat-v1-destroy (seat-layer-seat seat))
               (setf (seat-layer-seat seat) nil))
             (forget-idle-notification seat)
             (release-chrome-pointer seat)
             (when (seat-wl-seat seat)
               (release-proxy (seat-wl-seat seat) 5 #'wl-seat-release)
               (setf (seat-wl-seat seat) nil))
             (river-seat-v1-destroy (seat-proxy seat)))
            (t (push seat live))))
    (setf (wm-seats wm) (nreverse live))))

(defun keyboard-window-after (window requested layer-focus locked-p)
  "As two values, the window that has a seat's keyboard once river has finished
a sequence, or NIL, and the request still held: what river's manageFinish
\(Seat.zig) does. WINDOW had the keyboard before; REQUESTED is the focus sent
and not yet settled, a window, NIL for clear_focus or :NONE; LAYER-FOCUS is
what river last said of its layer surfaces. Under a lock nothing is taken back:
the request is held for the unlock. An exclusive surface keeps the keyboard and
drops a request. A non-exclusive one gives it to a request, and takes it back,
with no event, in a sequence that sends none."
  (cond (locked-p (values window requested))
        ((eq layer-focus :exclusive) (values nil :none))
        ((not (eq requested :none)) (values requested :none))
        (layer-focus (values nil :none))
        (t (values window :none))))

(defun keyboard-on-window-p (seat)
  "True when a window has SEAT's keyboard, or river holds a request that gives it
to one."
  (or (seat-keyboard-window seat)
      (window-p (seat-requested-focus seat))))

(defun send-focus (wm)
  "Tell river the focus (KEYBOARD-FOCUS) of each seat where it differs from
SENT-FOCUS: focus_window for a window, clear_focus when the seat has none, so
river's keyboard is on the pin when orrery's is. The manage sequence runs this
last, so a command's focus change, the fallback after a closed window and an
emptied cell are all sent (DEC-008). Unchanged focus is not sent again: in the
manage sequence that gives a layer surface non-exclusive focus, a focus_window
would take the keyboard back from it. A new seat with no focus sends nothing. A
forgotten focus (FORGET-SENT-FOCUS) equals no focus, not even NIL, so a wanted
window is always sent; with none wanted, clear_focus is sent only when
KEYBOARD-ON-WINDOW-P, as otherwise it would take the keyboard from a launcher
that has it, and SENT-FOCUS becomes NIL unsent. A request writes SENT-FOCUS once
it succeeds: focus_window is idempotent, so a failed send is tried again.
REQUESTED-FOCUS is written then too, for SETTLE-KEYBOARDS."
  (dolist (seat (wm-seats wm))
    (let ((focus (keyboard-focus seat wm))
          (sent (seat-sent-focus seat)))
      (cond ((eq focus sent))
            ((and (null focus) (eq sent :forgotten)
                  (not (keyboard-on-window-p seat)))
             (setf (seat-sent-focus seat) nil))
            (t
             (if focus
                 (river-seat-v1-focus-window (seat-proxy seat)
                                             (window-proxy focus))
                 (river-seat-v1-clear-focus (seat-proxy seat)))
             (setf (seat-sent-focus seat) focus
                   (seat-requested-focus seat) focus))))))

(defun settle-keyboards (wm)
  "Do to what orrery knows of each seat's keyboard what river is about to do to
the keyboard, by KEYBOARD-WINDOW-AFTER. MANAGE runs this once however the sequence
ends, as river's manageFinish runs on every manage_finish. In a cleanup: it must not
signal, wait or recurse."
  (dolist (seat (wm-seats wm))
    (multiple-value-bind (window requested)
        (keyboard-window-after (seat-keyboard-window seat)
                               (seat-requested-focus seat)
                               (seat-layer-focus seat)
                               (wm-river-locked-p wm))
      (setf (seat-keyboard-window seat) window
            (seat-requested-focus seat) requested))))

(defun forget-sent-focus (seat)
  "Forget what SEAT last told river, so the next SEND-FOCUS acts even on an
unchanged focus: river reported that no layer surface holds the keyboard, or an
unlock cleared it, or the user asked for the focus again. :FORGOTTEN is not NIL,
which says river was asked for no window.
KEYBOARD-WINDOW stays: forgetting moves no keyboard."
  (setf (seat-sent-focus seat) :forgotten))

;;; The chrome pointer: one wl_pointer per seat while the seat has the pointer
;;; capability, and the chrome state its own events write.

(defclass chrome-pointer (wl-pointer)
  ((surface :initform nil :accessor chrome-pointer-surface)
   (position :initform nil :accessor chrome-pointer-position))
  (:documentation "A wl_pointer a seat holds for chrome input: the surface it is
over and the surface-local position (x . y), written by its own events."))

(defun held-chrome-press (seat surface)
  "SEAT's recorded CHROME-PRESS when it is on SURFACE and not yet consumed: mark
it consumed and answer it; else NIL."
  (let ((press (seat-chrome-press seat)))
    (when (and press
               (eq (chrome-press-surface press) surface)
               (not (chrome-press-consumed-p press)))
      (setf (chrome-press-consumed-p press) t)
      press)))

(defun chrome-button (seat button pressed-p surface position instant)
  "Record a chrome pointer BUTTON event on SEAT, PRESSED-P or released, at
SURFACE and POSITION at INSTANT. A press adds BUTTON to CHROME-BUTTONS and, for
the left button with no other button held and a non-NIL SURFACE, starts a fresh
CHROME-PRESS; a release removes BUTTON and gives the left press its
RELEASE-INSTANT."
  (let ((left-p (eql button (button-code (parse-key "MouseLeft")))))
    (cond (pressed-p
           (when (and left-p surface (null (remove button (seat-chrome-buttons seat))))
             (setf (seat-chrome-press seat)
                   (make-chrome-press :surface surface :position position :instant instant)))
           (pushnew button (seat-chrome-buttons seat)))
          (t
           (setf (seat-chrome-buttons seat) (remove button (seat-chrome-buttons seat)))
           (when (and left-p (seat-chrome-press seat))
             (setf (chrome-press-release-instant (seat-chrome-press seat)) instant))))))

(defun retire-chrome-pointer (seat)
  "Clear SEAT's held chrome buttons and its recorded chrome press."
  (setf (seat-chrome-buttons seat) '()
        (seat-chrome-press seat) nil))

(defun release-chrome-pointer (seat)
  "Release SEAT's chrome pointer when it has one, by its release request at
version 3 or later and by destroying it in the client before that; clear the
slot. Answers true when it released one."
  (let ((pointer (seat-wl-pointer seat)))
    (when pointer
      (release-proxy pointer 3 #'wl-pointer-release)
      (setf (seat-wl-pointer seat) nil)
      t)))

(defun take-chrome-pointer (seat)
  "Give SEAT a chrome pointer when it has a wl_seat and none yet, by
wl_seat.get_pointer; the slot holds the pointer before the request is sent.
Answers the pointer, or NIL without a wl_seat."
  (when (seat-wl-seat seat)
    (ensure-protocol-object (seat-wl-pointer seat) (pointer (make-instance 'chrome-pointer))
      (wl-seat-get-pointer (seat-wl-seat seat) pointer))))

;;; The layer-shell seat: one river_layer_shell_seat_v1 per live seat while the
;;; layer-shell global is bound. Its events say when a layer surface holds the
;;; keyboard (IMP-039).

(defun reconcile-layer-seats (wm)
  "Give each live seat of WM a layer-shell seat if it has none, when WM has the
layer-shell global."
  (let ((layer-shell (wm-layer-shell wm)))
    (when layer-shell
      (dolist (seat (live-seats wm))
        (ensure-protocol-object (seat-layer-seat seat)
            (layer-seat (make-instance 'river-layer-shell-seat-v1))
          (river-layer-shell-v1-get-seat layer-shell layer-seat (seat-proxy seat)))))))

;;; Idleness: one idle notification per live seat while the notifier global is
;;; bound. River says when the seat has had no input for the timeout, and when
;;; input comes back; an idle inhibitor, such as a video playing, counts as input
;;; (IMP-251).

(defvar *idle-timeout* 120000
  "Milliseconds without input after which the feed says the user is idle. A new
value takes effect at the next manage sequence.")

(defclass idle-notification (ext-idle-notification-v1)
  ((timeout :initarg :timeout :reader idle-notification-timeout))
  (:documentation "What a seat holds to hear of its idleness, and the timeout, in
milliseconds, it was asked for with."))

(defun record-idleness (seat idle-p instant)
  "Record that SEAT is idle, when IDLE-P, or not, since INSTANT; change nothing
when that is what it was."
  (let ((idleness (seat-idleness seat)))
    (unless (and idleness (eq idle-p (getf idleness :idle)))
      (setf (seat-idleness seat) (list :idle idle-p :since instant)))))

(defun forget-idle-notification (seat)
  "Destroy SEAT's idle notification, if it has one."
  (let ((notification (seat-idle-notification seat)))
    (when notification
      (ext-idle-notification-v1-destroy notification)
      (setf (seat-idle-notification seat) nil))))

(defun reconcile-idle-notifications (wm)
  "Give each live seat of WM that has a wl_seat an idle notification of
*IDLE-TIMEOUT*, in place of one with another timeout, when WM has the notifier
global. River takes a seat for active when it is asked, and so does the seat."
  (let ((notifier (wm-idle-notifier wm))
        (timeout *idle-timeout*))
    (when notifier
      (dolist (seat (live-seats wm))
        (let ((notification (seat-idle-notification seat)))
          (when (and notification
                     (/= timeout (idle-notification-timeout notification)))
            (forget-idle-notification seat)))
        (when (seat-wl-seat seat)
          (ensure-protocol-object (seat-idle-notification seat)
              (notification (make-instance 'idle-notification :timeout timeout))
            (record-idleness seat nil (clock-instant))
            (ext-idle-notifier-v1-get-idle-notification
             notifier notification timeout (seat-wl-seat seat))))))))

(defun request-close (window)
  "Ask river to close WINDOW. A client may ignore or delay the request; the
window leaves orrery's state only when river reports it closed. In a unit the
request goes out at its commit (AT-COMMIT)."
  (at-commit "close request"
             (lambda () (river-window-v1-close (window-proxy window)))))
