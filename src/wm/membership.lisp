(in-package #:orrery.wm)

;;; Membership: what puts an item in a context's cell, takes it out, or changes
;;; how the cell holds it. PLACE-IN-CELL is the placement itself, without an
;;; eligibility check; ATTACH-TO-CELL, DETACH-FROM-CELLS and the MOVE-...-TO-CELL
;;; functions are what a command calls. An overlay, the pins or a pad, has a window in one
;;; of its cells at most (DEPARTURE-CELLS). See design § Memberships.

;;; Minimising

(defun shade-item (wm cell item mark)
  "Set the minimised mark of ITEM's occurrence, as CELL shows it, to MARK, :on or NIL,
where it is stored (ITEM-PLACE). Where that changes it, the press that a seat of WM holds
on ITEM's bar there is lost: its release is no click (DRAG-SHADE-CHANGED-P)."
  (multiple-value-bind (holder held) (item-place cell item wm)
    (let ((child (occurrence-child (cell-tree holder) (cell-floating holder) held)))
      (when (and child (not (eq (marked-minimised-p child) (eq :on mark))))
        (edit-marks holder held (lambda (marks) (with-mark marks :minimised mark)))
        (dolist (seat (wm-seats wm))
          (let ((drag (seat-drag seat)))
            (when (and (drag-p drag) (eq cell (drag-cell drag))
                       (or (same-item-p item (drag-item drag))
                           (eq item (drag-window drag))))
              (setf (seat-drag seat) (drag-updated drag :shade-changed-p t)))))))))

(defun minimise-item (wm cell item)
  "Minimise ITEM, a window or a container, in CELL, and settle every live seat of
WM: the one operation every caller that minimises goes through. Each seat's
keyboard falls to the next open window of its own history in CELL
\(SEAT-FOCUS-HISTORY), and no window is restored to fill a gap. A seat that
remembers no open window in CELL, an overlay's, forgets the cell
\(DEPARTED-CELL-P), so its keyboard returns to the base and the next window to be
pinned does not take it. A pending switch keeps the windows this suppresses: a
candidate stays, previewed restored (DEC-363). CELL's hint on a window that this
suppresses lapses, and stays so when the window is restored."
  (shade-item wm cell item :on)
  (let ((suppressed (shown-suppressed-windows wm cell)))
    (clear-hint (holding-cell cell item wm) suppressed)
    (dolist (seat (live-seats wm))
      (forget-active-cell seat (lambda (active)
                                 (and (eq active cell)
                                      (departed-cell-p wm seat cell)))))))

(defun restore-item (cell item &optional (wm *wm*))
  "Open ITEM, a window or a container, in CELL: clear the minimised mark of its
occurrence there and of each container above it. Other marks, its siblings' among
them, are kept, no hidden layer is shown and no focus moves. The one operation
every caller that restores goes through."
  (destructuring-bind (tree . floating) (shown-forest wm cell)
    (dolist (each (opening-lineage tree floating item))
      (shade-item wm cell each nil))))

(defun client-minimises (wm window)
  "Act on the request of WINDOW's client to be minimised: minimise the occurrence
in the cell that shows it (SHOWING-CELL), that one alone. Before WINDOW is first
placed there is none, and while it is new or waits to be claimed (PENDING-HOLD-P)
the request is kept for that placement (ADOPTION-MARKS). Otherwise it is ignored,
as for a window of another context or a float in a hidden layer, and never kept."
  (let ((cell (showing-cell window wm)))
    (cond (cell (minimise-item wm cell window))
          ((or (window-new-p window) (pending-hold-p wm window))
           (setf (window-minimize-requested-p window) t)))))

(defun adoption-marks (window)
  "The marks of the occurrence that WINDOW's adoption makes: minimised when its client
asked for that before."
  (and (window-minimize-requested-p window) '(:minimised :on)))

;;; Joining and leaving a context

(defun check-attachable (wm window)
  "True when WINDOW may take part in an operation on WM (see ATTACHABLE-P);
otherwise refuse and return NIL, so the caller changes nothing."
  (cond ((attachable-p wm window) t)
        (t
         (refuse "orrery: ~A is not an adopted, open window of this WM." window)
         nil)))

(defun cell-entry-site (context cell seat wm focus hint)
  "ENTRY-SITE's (values position site holder) for a window that enters CELL on WM by
CONTEXT's policy, SEAT's focus history there and HINT, with nothing stored. FOCUS is the
window it follows, as adoption and a paste ask, or NIL to enter the tiles. FOCUS is the
most recent, also where SEAT took it in a host of CELL."
  (entry-site (cell-tree cell)
              (cell-floating cell)
              focus
              (let ((history (seat-focus-history seat cell wm)))
                (if focus (cons focus history) history))
              (context-policy context)
              hint))

(defun entry-position (context cell seat &optional (wm *wm*) focus)
  "Where a window enters CELL now, as CELL-ENTRY-SITE answers with CELL's hint, which is
taken."
  (cell-entry-site context cell seat wm focus (take-hint cell)))

(defun pending-position (wm seat cell focus)
  "Where a window that follows FOCUS, SEAT's in CELL, would enter CELL, its hint left there
\(CELL-ENTRY-SITE)."
  (values (cell-entry-site (cell-context wm cell) cell seat wm focus (cell-hint cell))))

(defun overlay-joined-p (wm seat cell)
  "True when CELL is an overlay's, a pad's or the pins', where a window that follows SEAT's
focus joins the float that has it: a floating container, or a lone float with a split
pending."
  (and (overlay-cell-p wm cell)
       (let ((focus (seat-focus seat cell wm)))
         (and focus
              (not (eq :float (pending-position wm seat cell focus)))))))

(defun arrival-cell (wm seat)
  "The cell where a new window or a paste goes: the overlay's SEAT's keyboard is in, when
it is the focused monitor's and the window joins a float there (OVERLAY-JOINED-P;
RFC-003, R2), else the current context's LANDING-CELL."
  (let ((cell (nth-value 1 (keyboard-focus seat wm))))
    (if (and (eq (cell-monitor wm cell) (focused-monitor wm))
             (overlay-joined-p wm seat cell))
        cell
        (landing-cell wm (current-context wm)))))

(defun arrival-focused-p (wm seat cell)
  "True when what arrives in CELL may take SEAT's focus: CELL is the presented one, or has
SEAT's keyboard."
  (or (eq cell (presented-cell wm))
      (eq cell (nth-value 1 (keyboard-focus seat wm)))))

(defun pending-split (wm seat)
  "The insertion hint that a new window following SEAT's keyboard would take
\(CELL-ENTRY-SITE), and the cell that stores it, as (values hint cell); NIL when it
would take none."
  (multiple-value-bind (window host) (keyboard-focus seat wm)
    (when window
      (let* ((cell (holding-cell host window wm))
             (hint (cell-hint cell))
             (position (and hint (pending-position wm seat cell window))))
        (when (and (consp position) (eq :beside (first position)))
          (values hint cell))))))

(defun window-arrived (wm seat window cell &key (focus t))
  "Give SEAT the focus on WINDOW in CELL when FOCUS and ARRIVAL-FOCUSED-P,
else remember WINDOW last there; then TIDY-CONTEXTS. With no SEAT, only the tidy."
  (when seat
    (if (and focus (arrival-focused-p wm seat cell))
        (setf (seat-focus seat cell wm) window)
        (remember-window seat cell window)))
  (tidy-contexts wm))

(defun arrival-order (seat windows focused-p)
  "WINDOWS in the order WINDOW-ARRIVED takes them, so that the one SEAT focused
most recently, in any cell, is the first it returns to: that one first when each
is remembered, and last when each takes the focus, FOCUSED-P."
  (let ((recent (recent-first windows
                              (remove-duplicates
                               (mapcar #'occurrence-window (seat-history seat))
                               :from-end t))))
    (if focused-p (reverse recent) recent)))

(defun open-float (wm cell window from marks)
  "Float WINDOW, new to CELL, with MARKS by FROM, which floats alone there, where
OPENED-FLOAT-BOX puts it: as large as its last float, or as FROM when it remembers none,
and the global style's inner gap apart, which the context's toggle does not close (ISS-069)."
  (let* ((floating (cell-floating cell))
         (entry (floating-entry floating from)))
    (add-floating cell
                  (child window 1 marks nil
                         (opened-float-box entry floating (cell-area wm cell)
                                           (cell-style wm cell)
                                           (style-inner-gap *style*)
                                           :size (or (window-remembered-box window)
                                                     (child-box entry))
                                           :dialogs (wm-dialogs wm))))))

(defun place-in-cell (wm seat windows cell &key (focus t) marks follow)
  "Put WINDOWS in CELL at one ENTRY-POSITION, in their order and as
one run: in its tiles or, when FOLLOW, as adoption and a paste ask, in the tree SEAT's
focus there leads to (ENTRY-SITE; RFC-003, R2), in the home of the embed that shows that
focus. From a lone float each floats too, by the one before (OPEN-FLOAT). Then
WINDOW-ARRIVED for each, in ARRIVAL-ORDER, which takes the focus only when FOCUS is true: a quiet adoption places a
window without disturbing the restored focus. Each enters with MARKS. A window the cell
already holds is left alone. NIL when it holds them all:
nothing changes and the hint stays. The caller has checked eligibility
\(ATTACH-TO-CELL) or is adoption, which places a window no cell holds; true
when it placed any."
  (check-cell wm cell)
  (let* ((followed (and follow (seat-focus seat cell wm)))
         (home (holding-cell cell followed wm))
         (entering (remove-if (lambda (window) (cell-holds-window-p home window))
                              windows)))
    (when entering
      (multiple-value-bind (position site holder)
          (entry-position (cell-context wm home) home seat wm followed)
        (if (eq :float position)
            (loop for from = holder then window
                  for window in entering
                  do (open-float wm home window from marks))
            (edit-holding-tree home holder
                               (constantly
                                (tree-insert-run site
                                                 (mapcar (lambda (window)
                                                           (child window 1 marks))
                                                         entering)
                                                 position)))))
      (dolist (window (arrival-order seat entering
                                     (and focus (arrival-focused-p wm seat cell))))
        (window-arrived wm seat window cell :focus focus))
      t)))

(defun shown-window-rect (wm cell window)
  "Where a fresh plan of CELL shows WINDOW, or NIL when it does not, or cannot be made."
  (let* ((plan (call-contained "placing a dialog" (lambda () (fresh-plan wm cell))))
         (placement (and plan (plan-placement plan window))))
    (and placement
         (placement-visible-p placement)
         (placement-rect placement))))

(defun open-dialog (wm seat window cell &key (focus t) marks)
  "Float WINDOW, which no cell holds, with MARKS: in the cell that shows its parent open, a
pad's or the pinned one as readily, so that it is above it, else in CELL. It is centred on
the parent when that is in sight there
\(CENTRED-FLOAT-BOX): as large as its last float, else as its client chose to be, or half
the area each way with no area to measure in. SEAT remembers it. When FOCUS is true, the
hidden floats of the context its cell's display shows are shown if it floats there, as a
client may wait on its dialog; and SEAT focuses it when its cell is shown, which without a
parent there must be on the focused monitor."
  (let* ((parent (window-parent window))
         (parent-cell (and parent (focusable-cell parent wm)))
         (cell (or parent-cell cell))
         (area (cell-area wm cell))
         (style (cell-style wm cell)))
    (add-floating cell
                  (child window 1 marks nil
                         (centred-float-box (or (window-remembered-box window)
                                                (client-size-box (window-width window)
                                                                 (window-height window)
                                                                 area style)
                                                (rect 0 0 1/2 1/2))
                                            (and parent-cell
                                                 (shown-window-rect wm cell parent))
                                            area
                                            style
                                            (float-least window))))
    (window-arrived wm seat window cell :focus nil)
    (when focus
      (reveal-float window wm (presented-cell wm (cell-monitor wm cell)))
      (when (and seat (or parent-cell (eq (cell-monitor wm cell) (focused-monitor wm))))
        (take-focus seat window wm)))))

(defun cell-tile-p (cell item)
  "True when ITEM is in CELL's tree, its root included."
  (lineage (cell-tree cell) item))

(defun lift-box (wm cell items)
  "The box ITEMS, siblings CELL tiles, take when they float there as one
\(FLOATED-BOX): the one a sole window remembers from its last float, else one
lifted from a fresh plan of CELL, built only when no box is remembered. NIL
when none can be made. Nothing is written."
  (destructuring-bind (item &rest others) items
    (let ((remembered (and (null others)
                           (not (container-p item))
                           (window-remembered-box item))))
      (floated-box (unless remembered (fresh-plan wm cell)) items remembered))))

(defun toggle-floating-in-cell (wm seat items cell)
  "Float the tiled ones of ITEMS, siblings, windows and containers, in CELL as
one float (FLOATED) in their LIFT-BOX, or tile every floating one when none of them is
tiled. When no box can be made nothing changes. The cell's root leaves an empty one
behind; one of a root-only rule, which no float may have, is refused, and so is an embed or
an item that holds one. Any other item with no open window is passed over: out of the container that hides it it would open, and a bar's size is no
size for it. The items tile again at ENTRY-POSITION's place for SEAT. A window remembers
its box, and each item keeps its marks, the focus and the context. Whenever the cell
changed SEAT's selection is cleared, or stands for the container that moved when one did,
so that a second call moves it back. Nothing when the cell holds none of ITEMS.
Tiling a float in a context that draws no tiles refuses and changes nothing; floating a
tile there is allowed. True when it changed the cell."
  (let* ((context (check-cell wm cell))
         (suppressed (cell-suppressed-windows cell))
         (items (remove-if (lambda (item)
                             (and (null (item-embeds item))
                                  (subsetp (item-windows item) suppressed :test #'eq)))
                           items))
         (tiled (remove-if-not (lambda (item) (cell-tile-p cell item)) items)))
    (flet ((changed (moved)
             (when seat
               (setf (seat-selection seat)
                     (and (container-p moved)
                          (moved-container-selection seat cell moved))))
             t))
      (cond ((some (lambda (item)
                     (and (eq item (cell-tree cell))
                          (rule-root-only-p (container-rule item))))
                   tiled)
             (refuse "orrery: a root of rule ~(~A~) cannot float; nothing changed."
                     (container-rule (cell-tree cell))))
            ((some #'item-embeds tiled)
             (refuse "orrery: a float shows no embed; nothing changed."))
            (tiled
             (let ((box (lift-box wm cell tiled))
                   (windows (mapcan #'item-windows tiled)))
               (when box
                 (float-item cell tiled box)
                 (clear-hint cell windows)
                 (changed (cell-holding-tree cell (first windows))))))
            (t
             (let ((floating (remove-if-not
                              (lambda (item) (holding-entry (cell-floating cell) item))
                              items)))
               (when (and floating (check-tiles-drawn context))
                 (dolist (item floating)
                   (unfloat-item cell item (entry-position context cell seat wm)))
                 (changed (and (null (rest items)) (first items))))))))))

(defun float-from-embed (wm seat window cell)
  "Float WINDOW, which an embed in CELL shows, in that cell, in its LIFT-BOX: it
is attached there, and its home keeps it (RFC-003, R4). Clears SEAT's selection. True when
a box could be made; otherwise nothing changes."
  (check-cell wm cell)
  (let ((box (lift-box wm cell (list window))))
    (when box
      (add-floating cell (child window 1 '() nil box))
      (when seat (setf (seat-selection seat) nil))
      t)))

(defun attach-embed (wm seat home-cell cell)
  "Put an embed of HOME-CELL in CELL's tiles, where a window attached there goes
\(ENTRY-POSITION). True when it did. Refused, changing nothing, for a cell of CELL's own
context, on whichever monitor; for a home CELL embeds already; for a context without a
name, which goes when it empties; and where either draws no tiles. Warns when the embed
made shows nothing (CELL-SHOWN-EMBEDS)."
  (let* ((context (cell-context wm cell))
         (home (cell-context wm home-cell))
         (leaf (embed (context-id home) (monitor-id (cell-monitor wm home-cell)))))
    (cond ((eq home context)
           (refuse "orrery: a context cannot show itself; nothing changed."))
          ((not (and (check-tiles-drawn home) (check-tiles-drawn context))) nil)
          ((null (context-name home))
           (refuse "orrery: only a context with a name can be embedded; nothing changed."))
          ((find leaf (tree-embeds (cell-tree cell)) :test #'same-leaf-p)
           (refuse "orrery: context ~S is already shown here; nothing changed."
                   (context-name home)))
          (t
           (let ((position (entry-position context cell seat wm)))
             (edit-tree cell (lambda (tree) (tree-insert tree leaf position))))
           (unless (cdr (assoc leaf (cell-shown-embeds wm cell) :test #'eq))
             (warn "orrery: context ~S is embedded, but has no window that is not already here."
                   (context-name home)))
           t))))

(defun detach-embed (wm cell embed)
  "Take EMBED out of CELL's tree. The windows it shows stay in their home."
  (edit-tree cell (lambda (tree) (tree-remove-windows tree (list embed))))
  (tidy-contexts wm))

(defun moved-container-selection (seat cell container)
  "SEAT's selection of CONTAINER, which just floated or tiled in CELL: of CONTAINER where
the tree that holds the focus has it, else of that tree, the float a root became. NIL
when the focus is not in it."
  (let* ((focus (seat-focus seat cell))
         (tree (cell-holding-tree cell focus)))
    (selection-of (if (lineage tree container) container tree)
                  tree focus (seat-stored-history seat))))

(defmacro with-overlay-departures ((wm destination source) &body body)
  "Run BODY, which writes a move from the cell SOURCE to the cell DESTINATION, inside
WITH-DEPARTURES when either is an overlay's, the pins' or a pad's (DEC-284, DEC-363).
Answers BODY's values."
  (let ((w (gensym "WM"))
        (write (gensym "WRITE")))
    `(let ((,w ,wm))
       (flet ((,write () ,@body))
         (if (or (overlay-cell-p ,w ,destination) (overlay-cell-p ,w ,source))
             (with-departures (,w) (,write))
             (,write))))))

(defun departure-cells (wm destination &optional source)
  "The cells that a window leaves as it enters DESTINATION of WM: SOURCE, when given, and
each other cell of an overlay's DESTINATION, which holds a window in one cell at most."
  (let* ((context (cell-context wm destination))
         (others (and (overlay-context-p context)
                      (remove destination (cells-of context)))))
    (if source (adjoin source others) others)))

(defun attach-to-cell (wm seat windows cell &key follow)
  "Place WINDOWS in CELL, or where FOLLOW leads, and take them out of the other cells of an
overlay (DEPARTURE-CELLS); refuse and change nothing when CELL's context draws no tiles and
they join no float there (OVERLAY-JOINED-P), or one is not attachable. Otherwise what
PLACE-IN-CELL returns."
  (let ((context (check-cell wm cell)))
    (when (and (or (and follow (overlay-joined-p wm seat cell))
                   (check-tiles-drawn context))
               (every (lambda (window) (check-attachable wm window)) windows))
      (with-overlay-departures (wm cell cell)
        (prog1 (place-in-cell wm seat windows cell :follow follow)
          (detach-from-cells wm windows (departure-cells wm cell)))))))

(defun attach-to-context (wm seat windows context)
  "Place WINDOWS in CONTEXT's LANDING-CELL as ATTACH-TO-CELL does, leaving alone those that
another of its cells holds."
  (check-context-member wm context)
  (let ((cell (landing-cell wm context)))
    (flet ((elsewhere-p (window)
             (some (lambda (other)
                     (and (not (eq other cell)) (cell-holds-window-p other window)))
                   (cells-of context))))
      (attach-to-cell wm seat (remove-if #'elsewhere-p windows) cell))))

(defun orphaned-p (wm window)
  "True when no context of WM holds WINDOW."
  (null (window-contexts wm window)))

(defun forget-departed (wm cell &optional (departed-p (constantly t)))
  "Drop every seat's occurrences in CELL of the windows DEPARTED-P accepts, and in every
cell those of one that no context holds now: a host that showed it through an embed
remembers it too. One pass, so a seat's focus falls to a window that stays."
  (forget-occurrences wm (lambda (occurrence)
                           (let ((window (occurrence-window occurrence)))
                             (and (funcall departed-p window)
                                  (or (eq (occurrence-cell occurrence) cell)
                                      (orphaned-p wm window)))))))

(defun forget-cell-windows (wm cell windows)
  "Drop every seat's occurrences of WINDOWS, which left CELL (see FORGET-DEPARTED)."
  (forget-departed wm cell (lambda (window) (member window windows :test #'eq))))

(defun detach-from-cells (wm windows cells)
  "Remove WINDOWS from CELLS: their leaves or floating entries, the stale plans, the hints
when one was their target, and every seat's occurrences of them there, so a seat's focus
falls to a window that stays. Warn once, with how many are now in no context. An
unattachable window refuses the whole detach and changes nothing; a window no cell of CELLS
holds is passed over."
  (dolist (cell cells)
    (check-cell wm cell))
  (when (every (lambda (window) (check-attachable wm window)) windows)
    (let ((held (loop for cell in cells
                      for here = (remove-if-not (lambda (window)
                                                  (cell-holds-window-p cell window))
                                                windows)
                      when here collect (cons cell here))))
      (when held
        (loop for (cell . here) in held
              do (cell-remove-windows cell here))
        (loop for (cell . here) in held
              do (forget-cell-windows wm cell here))
        (let ((orphaned (count-if (lambda (window) (orphaned-p wm window))
                                  (reduce #'union (mapcar #'cdr held)))))
          (when (plusp orphaned)
            (warn "orrery: ~D window~:P now in no context." orphaned)))
        (tidy-contexts wm)))))

(defun detach-from-context (wm windows context)
  "Remove WINDOWS from every cell of CONTEXT (DETACH-FROM-CELLS)."
  (check-context-member wm context)
  (detach-from-cells wm windows (cells-of context)))

(defun departure-order (wm seat cell windows)
  "WINDOWS, which are about to leave CELL, most recently used by SEAT there
first (SEAT-OWNED-HISTORY), the rest after them in their own order."
  (recent-first windows (seat-owned-history seat cell wm)))

(defun remember-windows (seat cell windows)
  "Append WINDOWS to SEAT's history in CELL, in order. Nothing without SEAT."
  (when seat
    (dolist (window windows)
      (remember-window seat cell window))))

(defun leaving-box (wm cell window)
  "The box WINDOW, inside a floating container of CELL, takes as a plain float
elsewhere: the one it occupies in a fresh plan, or NIL (PLACEMENT-TILE-BOX)."
  (placement-tile-box (fresh-plan wm cell) window))

(defun detach-held (wm windows destination source)
  "Detach WINDOWS, all of which the cell DESTINATION holds, from the cell SOURCE, and
open each in DESTINATION (RESTORE-ITEM, DEC-399). Runs in WITH-OVERLAY-DEPARTURES
itself, so a caller adds none. Answers :DETACHED."
  (with-overlay-departures (wm destination source)
    (detach-from-cells wm windows (list source))
    (dolist (window windows)
      (restore-item destination window wm))
    :detached))

(defun move-float-to-cell (wm seat item destination source)
  "Move ITEM, a whole float of the cell SOURCE (a window floating alone or a
floating container), to the cell DESTINATION whole: its layout, its marks and its box.
It arrives open (OPENED-CHILD, DEC-326) and floating, whatever DESTINATION
draws (DEC-396). Answers :MOVED, :DETACHED, :UNCHANGED or NIL (DEC-269), and
after :MOVED, second, the item of the float that arrived, as DESTINATION stores it. It
leaves SOURCE and, for an overlay's DESTINATION, the overlay's other cells
\(DEPARTURE-CELLS)."
  (check-cell wm destination)
  (check-cell wm source)
  (let ((entry (floating-entry (cell-floating source) item))
        (windows (item-windows item)))
    (flet ((held-p (window) (cell-holds-window-p destination window)))
      (cond ((eq destination source) :unchanged)
            ((null entry)
             (refuse "orrery: ~A is not a whole float of the source context; nothing moved."
                     item))
            ((notevery (lambda (window) (check-attachable wm window)) windows) nil)
            ((every #'held-p windows) (detach-held wm windows destination source))
            (t
             (let* ((held (remove-if-not #'held-p windows))
                    (opened (fresh-child (opened-child entry)))
                    (arriving (if held
                                  (reitem opened
                                          (tree-remove-windows (child-item opened) held))
                                  opened))
                    ;; read before either cell is written: a shown pad owns a window as
                    ;; soon as its cell holds it
                    (ordered (departure-order wm seat source
                                              (item-windows (child-item arriving)))))
               (with-overlay-departures (wm destination source)
                 (let ((arrived (child-item
                                 (first (last (add-floating destination arriving))))))
                   (remember-windows seat destination ordered)
                   (when (and seat (not (container-p item))
                              (eq destination (presented-cell wm)))
                     (setf (seat-focus seat destination wm) item))
                   (dolist (window held)
                     (restore-item destination window wm))
                   (detach-from-cells wm windows
                                      (departure-cells wm destination source))
                   (values :moved arrived)))))))))

(defun move-window-to-cell (wm seat window destination source)
  "Move WINDOW from the cell SOURCE to the cell DESTINATION carrying its whole occurrence: its
zoom marks, whether it floats and the box it floats in. It lands open (OPENED-CHILD). When
DESTINATION already holds WINDOW, only detach from SOURCE; that occurrence keeps its
own layer and its other marks, and opens there as an arrival does (RESTORE-ITEM). A floating occurrence enters DESTINATION's floating list with
those marks, a tile enters its tree through ENTRY-POSITION and takes them; either
leaves SOURCE only after the arrival returns. Every check runs before either
cell changes: an unattachable window and one SOURCE does not hold change
nothing, each with a refusal, and the same cell twice changes nothing before
any check runs, so it never refuses. A tiled window arriving in a cell whose context
draws no tiles is refused too, leaving SOURCE untouched; a float arrives as a
float and is allowed there (MOVE-FLOAT-TO-CELL), a window of a floating container
as a plain float in the box it occupies there when DESTINATION draws no tiles, and as
a tile when it draws them. An arrival that signals leaves WINDOW in SOURCE alone.
Return what it did: :MOVED, and WINDOW second, when WINDOW left SOURCE and arrived in
DESTINATION;
:DETACHED when DESTINATION already held it, so only the departure happened
(DEC-255); :UNCHANGED when SOURCE and DESTINATION are one cell, which a
command acting on a pin meets (DEC-266); and NIL when a refusal changed
nothing (DEC-269). Every outcome is true and only a refusal answers NIL, so a
caller asking whether the window arrived tests for :MOVED, never for truth. With an
overlay at either end, the pins or a pad, the departures settle every seat when it did
:MOVED or :DETACHED, so a gesture that previews WINDOW in SOURCE ends; :UNCHANGED and
a refusal settle nothing (DEC-284, DEC-363). It leaves SOURCE and, for an overlay's
DESTINATION, the overlay's other cells (DEPARTURE-CELLS)."
  (check-cell wm destination)
  (check-cell wm source)
  (let* ((source-floating (cell-floating source))
         (in-container (holding-entry source-floating window))
         (to-overlay (and in-container (overlay-cell-p wm destination))))
    (cond ((floating-entry source-floating window)
           (move-float-to-cell wm seat window destination source))
          ;; DEC-104: attaching to and detaching from one context would remove WINDOW.
          ((eq destination source) :unchanged)
          ((not (check-attachable wm window)) nil)
          ((not (cell-holds-window-p source window))
           (refuse "orrery: ~A is not in the source context; nothing moved." window))
          ((cell-holds-window-p destination window)
           (detach-held wm (list window) destination source))
          ;; a tile needs a context that draws it
          ((not (or in-container (check-tiles-drawn (cell-context wm destination)))) nil)
          (t
           ;; DEC-153: the new occurrence carries the source's zoom marks; the arrival
           ;; leaves it unmarked.
           (let ((arriving (opened-child (occurrence-child (cell-tree source)
                                                           source-floating window)))
                 (box (and to-overlay (leaving-box wm source window))))
             (if (and to-overlay (null box))
                 (refuse "orrery: window ~A could not be floated; nothing moved."
                         (window-id window))
                 (with-overlay-departures (wm destination source)
                   (cond (to-overlay
                          (add-floating destination
                                        (child-with (fresh-child arriving) :box box))
                          (window-arrived wm seat window destination))
                         (t
                          (place-in-cell wm seat (list window) destination)
                          (edit-marks destination window
                                      (constantly (child-marks arriving)))))
                   (detach-from-cells wm (list window)
                                      (departure-cells wm destination source))
                   (values :moved window))))))))

(defun move-items-to-cell (wm seat items destination source &optional place)
  "Move ITEMS, siblings in the tree of the cell SOURCE, none its root, with every window in
them to the cell DESTINATION. Returns the windows that arrived there.

The arrivals enter DESTINATION's tree together, in their order, through
TREE-INSERT-RUN, at PLACE, a tree position, or without one where DESTINATION's hint and
policy say (ENTRY-POSITION), so their zoom marks survive, each at weight 1 and with nothing
in it minimised (OPENED-CHILD), a container under its own id unless a part of it, with an
embed, stays in SOURCE; a window DESTINATION already holds stays where it
is, and opens there (RESTORE-ITEM) unless its own occurrence in SOURCE is marked
minimised (DEC-210). SEAT is the commanding seat, or NIL; only its focus history gains the arrivals, and every seat loses its occurrences of the
moved windows in SOURCE. The destination's tree is stored, and the arrivals
remembered, before SOURCE's occurrences go, so a pending switch previewing one
of the moved windows keeps it. Moving to SOURCE itself, an item SOURCE does not
hold below its root, and a window that is not attachable all change nothing and
return NIL, the last with a refusal."
  (check-cell wm source)
  (let* ((context (check-cell wm destination))
         (source-tree (cell-tree source))
         (windows (mapcan #'item-windows items)))
    (when (and items
               (check-tiles-drawn context)
               (not (eq destination source))
               (every (lambda (item) (second (lineage source-tree item))) items)
               (every (lambda (window) (check-attachable wm window)) windows))
      (let* ((held (remove-if-not
                    (lambda (window) (cell-holds-window-p destination window))
                    windows))
             (arriving (remove-if (lambda (window)
                                    (member window held :test #'eq))
                                  windows))
             (opening (remove-if (lambda (window)
                                   (marked-minimised-p (tree-child source-tree window)))
                                 held))
             (ordered (departure-order wm seat source arriving))
             (departing (edited-tree
                         source
                         (lambda (tree)
                           (tree-remove-windows tree windows))))
             ;; the children SOURCE holds for ITEMS, less the windows
             ;; DESTINATION keeps and the embeds, which stay in SOURCE, opened: an
             ;; OVERLAY, which NORMALISE keeps whole. A container that stays there too,
             ;; for an embed in it, keeps the id, and what arrives takes a new one.
             (children (mapcar
                        (lambda (child)
                          (without-ids child
                                       (lambda (id) (find-container departing id))))
                        (container-children
                         (tree-remove-windows
                          (container 'overlay
                                     :children (mapcar (lambda (item)
                                                         (opened-child
                                                          (tree-child source-tree item)))
                                                       items))
                          (append held (mapcan #'item-embeds items))))))
             (destination-tree
               (if children
                   (let ((position (or place
                                       (entry-position context destination seat wm))))
                     (edited-tree
                      destination
                      (lambda (tree)
                        (tree-insert-run tree children position))))
                   (cell-tree destination))))
        (expect-departure source windows)
        (store-edited-trees destination destination-tree
                            source departing)
        (remember-windows seat destination ordered)
        (dolist (window opening)
          (restore-item destination window wm))
        (forget-cell-windows wm source windows)
        (tidy-contexts wm)
        arriving))))

(defun remove-context (wm context)
  "Remove CONTEXT from WM's sequence, and its embeds from every other context, orphan
the windows only it held and warn with their number; the windows it floats remember their boxes. Refused for the last context of the sequence, which is always
blank, and for a context outside the sequence. A monitor that held CONTEXT holds nothing
after; when one showed it, what is then current was last used on the focused monitor and
the seats settle. No client window is closed."
  (check-sequence-member wm context)
  (if (eq context (trailing-context wm))
      (refuse "orrery: the last context of the sequence cannot be removed.")
      (let ((shared-p (eq context (shared-context wm)))
            (shown-p (find context (shown-monitors wm)
                           :key (lambda (monitor) (monitor-context monitor wm))))
            ;; its windows that no other context holds
            (orphaned (count-if (lambda (window)
                                  (null (rest (window-contexts wm window))))
                                (context-windows context))))
        (setf (wm-contexts wm) (remove context (wm-contexts wm) :test #'eq))
        (dolist (monitor (wm-monitors wm))
          (when (eq context (monitor-held-context monitor))
            (setf (monitor-held-context monitor) nil)))
        (dolist (cell (cells-of context))
          (cell-remove-floats cell)
          (forget-departed wm cell))
        (when shared-p
          (setf (context-visited-p (shared-context wm)) t))
        (when shown-p
          (use-monitor wm (focused-monitor wm))
          (settle-seats wm))
        (tidy-contexts wm)
        (when (plusp orphaned)
          (warn "orrery: a context was removed; ~D window~:P now in no context."
                orphaned)))))
