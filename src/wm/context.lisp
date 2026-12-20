(in-package #:orrery.wm)

;;; Contexts: a named place for one task's windows. Exactly one is current,
;;; and only its cell is planned and shown. The WM holds them most recently
;;; used first; the first is current. The sequence, a second order of the same
;;; contexts, is their ordinal; SWAP-CONTEXTS is the one way to change it.
;;;
;;; Two rules hold after every operation that writes contexts: the last
;;; context of the sequence is blank, and no other blank context exists unless
;;; it is current. TIDY-CONTEXTS applies them through TIDY-SEQUENCE. A removed
;;; context is blank, so taking it out of the sequence's list is the whole removal.
;;;
;;; Every operation taking a context checks first that it is one of the WM's
;;; contexts: MRU-RAISE puts an absent item first, so without the check a switch
;;; to a removed context would restore it and its stale cell. See design §
;;; Contexts and the sequence (DEC-091, DEC-099, DEC-104).
;;;
;;; Not every context is in the sequence. A context whose role is not :SEQUENCE
;;; is an overlay, and lives in WM-OVERLAYS beside the sequence: the pinned
;;; context, with no ordinal and no name, and the pads, each named. No reader
;;; that asks where the user can step sees them. Two checks divide the
;;; operations: CHECK-CONTEXT-MEMBER takes every context, CHECK-SEQUENCE-MEMBER
;;; only the sequence's, and CHECK-TILES-DRAWN refuses to place a tile in a
;;; context that draws no tree (DEC-252, DEC-257, DEC-265).
;;;
;;; A window is in a context when it is a member of that context's cell: a leaf
;;; of its tree or an entry of its floating list (DEC-096): there is no join
;;; table. CELL-WINDOWS reads that and ORPHANS lists the windows it finds
;;; nowhere. ATTACHABLE-P is the one test of whether a window may take part:
;;; adopted, open and one of the WM's windows. PLACE-IN-CONTEXT is the
;;; placement itself, without an eligibility check; ATTACH-TO-CONTEXT,
;;; DETACH-FROM-CONTEXT and MOVE-WINDOW-TO-CONTEXT are what a command calls. See
;;; design § Memberships.

(defstruct (context (:constructor make-context (id ordinal cell &optional (role :sequence))))
  "A context: a place for one task's windows."
  (id nil :read-only t)         ; minted by the WM's minter (DEC-085)
  (ordinal 0)                   ; its place in the sequence; see SWAP-CONTEXTS
  (name nil)                    ; nil, or a string no other context has
  (new-window-policy nil)       ; nil: use *new-window-policy* (DEC-097)
  (visited-p nil)               ; true once it has been current; never reset
  (floats-shown-p t)            ; whether its floats are drawn; a pad's is always true
  (style-changes nil)           ; its own style settings (+CONTEXT-STYLE-KEYS+)
  (derived-style nil)           ; CONTEXT-STYLE's last answer: (global changes style)
  (cell nil :read-only t)       ; its one cell (DEC-093)
  (role :sequence :read-only t)) ; :SEQUENCE, or :PINNED or :PAD outside it

(defun context-policy (context)
  "The new-window policy in force in CONTEXT: its own, or *NEW-WINDOW-POLICY*
when it has none. The one reader of the policy."
  (or (context-new-window-policy context) *new-window-policy*))

(defun context-style (context)
  "The style in force in CONTEXT: *STYLE* itself, or with CONTEXT's own changes
over it. The same object until either is replaced, since plans and drags compare
styles with EQ. On the WM thread only."
  (let ((global *style*)
        (changes (context-style-changes context)))
    (if (null changes)
        global
        (destructuring-bind (&optional old-global old-changes style)
            (context-derived-style context)
          (if (and (eq global old-global) (eq changes old-changes))
              style
              (let ((style (apply #'style-with global changes)))
                (setf (context-derived-style context) (list global changes style))
                style))))))

(defun context-blank-p (context)
  "True when CONTEXT has no name and nothing in its cell: no window, tiled or
floating, and no embed. The only test the sequence rules need."
  (let ((cell (context-cell context)))
    (and (null (context-name context))
         (null (cell-windows cell))
         (null (tree-embeds (cell-tree cell))))))

;;; The WM's contexts: the sequence and the overlays

(defun all-contexts (wm)
  "Every context of WM: the sequence, most recently used first, then the overlays."
  (append (wm-contexts wm) (wm-overlays wm)))

(defun pinned-context (&optional (wm *wm*))
  "WM's context of role :PINNED. Always there."
  (find :pinned (wm-overlays wm) :key #'context-role))

(defun current-context (&optional (wm *wm*))
  "The first of WM's contexts: the current one. On the WM thread only."
  (check-wm-thread wm)
  (first (wm-contexts wm)))

(defun presented-cell (&optional (wm *wm*))
  "The cell the coming pass is for: the cell of WM's current context. Not the
cell that shows a given window — that is SHOWING-CELL — and not the cell the
last render drew — that is WM-RENDERED-LAYERS. On the WM thread only."
  (context-cell (current-context wm)))

(defun showing-cell (window &optional (wm *wm*))
  "The first of the shown cells, top down, whose tiers hold WINDOW, or NIL when
no shown cell holds it. A cell holds a window when one of its tiers does: for a
context outside the sequence, floating in it (HELD-WINDOWS). Reads no plan: what
a cell holds now, never the stored plan, which lags a drain. A NIL window
answers NIL. NIL means the caller does nothing. Called on another thread while
the WM runs, it signals the error PRESENTED-CELL raises — the same guard, taken
before the membership test — and names CALL-IN-WM."
  (let ((cells (reverse (shown-cells wm))))
    (when window
      (find-if (lambda (cell)
                 (member window (held-windows wm cell) :test #'eq))
               cells))))

(defun focusable-cell (window &optional (wm *wm*))
  "The cell where WINDOW may take the focus: the one that shows it (SHOWING-CELL),
unless WINDOW is suppressed there, when there is none, even if a cell beneath holds
it open."
  (let ((cell (showing-cell window wm)))
    (and cell (not (suppressed-in-p window cell wm)) cell)))

(defun suppressed-in-p (window cell &optional (wm *wm*))
  "True when WINDOW is suppressed as CELL of WM shows it, by its stored marks:
minimised, or under a minimised container or embed."
  (member window (shown-suppressed-windows wm cell) :test #'eq))

(defun context-sequence (wm)
  "WM's contexts sorted by ordinal, as a new list: the order the user steps
along."
  (sort (copy-list (wm-contexts wm)) #'< :key #'context-ordinal))

(defun recent-contexts (&optional (wm *wm*))
  "WM's contexts of the sequence, most recently used first, as a new list. A
context never made current follows every visited one, in the order the contexts
were made: ADD-CONTEXT appends, MRU-RAISE moves to the front, and neither
TIDY-CONTEXTS nor SWAP-CONTEXTS reorders the list."
  (copy-list (wm-contexts wm)))

(defun trailing-context (wm)
  "The last context of WM's sequence: the blank one the sequence rules keep at
the end."
  (car (last (context-sequence wm))))

(defun last-visited-context (wm)
  "The first of WM's contexts, after the current one in its most recently used
list, that has been visited, or NIL: where the command LAST-CONTEXT goes. A
context the user never entered is not one, and a collected one is gone."
  (find-if #'context-visited-p (rest (wm-contexts wm))))

(defun context-cells (wm)
  "The cell of each context of WM, the sequence's most recently used first,
then the overlays', as a new list. There is no other list of cells."
  (mapcar #'context-cell (all-contexts wm)))

(defun find-context (wm designator)
  "The context of WM that DESIGNATOR names, or NIL: any context of the WM (looked
up by identity), a string (the context with that name) or a positive integer (its
1-based position in the sequence, read now, so never an overlay). A context kept
after it was removed or collected names nothing."
  (cond ((context-p designator)
         (find designator (all-contexts wm) :test #'eq))
        ((stringp designator)
         (find designator (all-contexts wm) :key #'context-name :test #'equal))
        ((and (integerp designator) (plusp designator))
         (nth (1- designator) (context-sequence wm)))))

(defun context-by-id (wm id)
  "The context of WM, in the sequence or outside it, whose id is ID (compared
with EQUAL, DEC-090), or NIL."
  (find id (all-contexts wm) :key #'context-id :test #'equal))

;;; Memberships: which contexts hold a window

(defun window-contexts (wm window)
  "The contexts of WM, in the sequence or outside it, whose cell holds WINDOW,
tiled or floating. No recursion: STATE-SNAPSHOT calls it in MANAGE's cleanup."
  (remove-if-not (lambda (context)
                   (cell-holds-window-p (context-cell context) window))
                 (all-contexts wm)))

(defun window-cells (wm window)
  "The cells of WM that hold WINDOW, tiled or floating, in most recently used
order. Not SHOWING-CELL: that asks the shown cells top down, so its answer is
the first of them that holds WINDOW, or NIL."
  (remove-if-not (lambda (cell) (cell-holds-window-p cell window)) (context-cells wm)))

(defun cell-context (wm cell)
  "The context of WM, in the sequence or outside it, whose cell is CELL (compared
with EQ), or NIL: the inverse of WINDOW-CONTEXTS, which finds the contexts that
hold a window."
  (find cell (all-contexts wm) :key #'context-cell :test #'eq))

(defun cell-style (wm cell)
  "The style a plan of CELL in WM reads: its context's (CONTEXT-STYLE), or *STYLE*
for a cell no context of WM holds."
  (let ((context (cell-context wm cell)))
    (if context (context-style context) *style*)))

(defun attachable-p (wm window)
  "True when WINDOW may take part in an operation on WM: one of its windows,
adopted (not marked new) and not marked closed. A window river announced and
orrery has not yet adopted is not attachable, and neither is one river closed
before the next reap."
  (and (member window (wm-windows wm) :test #'eq)
       (not (window-new-p window))
       (not (window-closed-p window))))

(defun orphans (wm)
  "WM's windows that are attachable and in no context: alive and hidden until
an attach. A window river announced and orrery has not yet adopted is not an
orphan."
  (remove-if-not (lambda (window)
                   (and (attachable-p wm window)
                        (null (window-contexts wm window))))
                 (wm-windows wm)))

;;; Writing the list

(defun check-context-member (wm context)
  "Signal an error unless CONTEXT is one of WM's contexts, in the sequence or
outside it: the shared precondition of every operation taking a context."
  (unless (member context (all-contexts wm) :test #'eq)
    (error "orrery: ~A names no context of this WM." context)))

(defun pad-context-p (wm context)
  "True when CONTEXT is one of WM's overlays and of role :PAD: the kind of
context WM-CURRENT-PAD holds (design § The shown pad)."
  (and (member context (wm-overlays wm) :test #'eq)
       (eq :pad (context-role context))))

(defun check-pad-context (wm context)
  "Signal an error unless CONTEXT is one of WM's overlays of role :PAD: the
shared precondition of every operation that shows or hides a pad. NIL, a
workspace and another WM's pad name no pad of WM."
  (unless (pad-context-p wm context)
    (error "orrery: ~A is not a pad of this WM." context)))

(defun sequence-context-p (wm context)
  "True when CONTEXT is one of WM's sequence, the list the user steps along:
false for an overlay, which no sequence operation takes."
  (and (member context (wm-contexts wm) :test #'eq) t))

(defun overlay-context-p (context)
  "True when CONTEXT is outside the sequence, an overlay: the pinned context or
one of the pads (DEC-257)."
  (not (eq :sequence (context-role context))))

(defun overlay-description (context)
  "What a message calls the overlay CONTEXT: the pinned context, or a pad by
its name."
  (if (eq :pinned (context-role context))
      "the pinned context"
      (format nil "pad ~S" (context-name context))))

(defun context-layers (context)
  "The layers CONTEXT draws, bottom to top: :TILED then :FLOATING for a context
of the sequence, :FLOATING alone otherwise (DEC-257). The one place that says
which layers a role has and where a tile may be placed; what is drawn now is
CONTEXT-SHOWN-LAYERS."
  (if (eq :sequence (context-role context))
      '(:tiled :floating)
      '(:floating)))

(defun context-shown-layers (context)
  "The layers CONTEXT draws now: CONTEXT-LAYERS less :FLOATING while its floats
are hidden."
  (if (context-floats-shown-p context)
      (context-layers context)
      (remove :floating (context-layers context))))

(defun cell-layers (wm cell)
  "The layers CELL gives in WM, bottom to top: its context's (CONTEXT-SHOWN-LAYERS),
or :FLOATING alone for a cell no context of WM holds."
  (let ((context (cell-context wm cell)))
    (if context (context-shown-layers context) '(:floating))))

(defun embed-home (wm cell embed)
  "The home of EMBED, a leaf of CELL's tree: the cell of WM whose tree it shows. NIL when
its context is gone or is CELL's own."
  (let* ((context (context-by-id wm (embed-context-id embed)))
         (home (and context (context-cell context))))
    (and (not (eq home cell)) home)))

(defun item-caption (wm item)
  "What WM calls ITEM on a bar: a window's label, or for an embed the name of its home."
  (if (embedded-p item)
      (let ((home (context-by-id wm (embedded-context-id item))))
        (or (and home (context-name home)) ""))
      (window-label item)))

(defun composed-tree (wm cell forest-of)
  "The tree CELL would show (SHOWN-TREE), were each cell's forest what FOREST-OF answers
for it."
  (let ((forest (funcall forest-of cell)))
    (shown-tree (car forest)
                (forest-windows forest)
                (lambda (embed)
                  (let ((home (embed-home wm cell embed)))
                    (and home (car (funcall forest-of home))))))))

(defun shown-forest (wm cell)
  "CELL's forest as WM shows it, what a plan of CELL is evaluated from: (tree .
floating), the tree with each embed replaced by what it shows of its home (SHOWN-TREE).
The same tree, EQ, until CELL's tree, its windows or a home's tree changes
\(REMEMBERED-TREE). Membership and edits read CELL-FOREST."
  (let* ((tree (cell-tree cell))
         (floating (cell-floating cell))
         (embeds (tree-embeds tree)))
    (flet ((target (embed)
             (let ((home (embed-home wm cell embed)))
               (and home (cell-tree home)))))
      (cons (if embeds
                (remembered-tree cell
                                 (list* tree
                                        (append (mapcar #'target embeds)
                                                (floating-windows floating)))
                                 (lambda () (composed-tree wm cell #'cell-forest)))
                tree)
            floating))))

(defun shown-forest-after (wm cell edits)
  "CELL's SHOWN-FOREST as it would be with each of EDITS, (cell . forest), stored."
  (flet ((forest-of (each)
           (or (cdr (assoc each edits :test #'eq)) (cell-forest each))))
    (cons (composed-tree wm cell #'forest-of)
          (cdr (forest-of cell)))))

(defun showing-embed (cell item &optional (wm *wm*))
  "The embed of CELL that shows ITEM, a window or container, or NIL for one CELL holds
itself, whatever its embeds hold, and for an ITEM of NIL."
  (and item
       (not (resolved-item (cell-tree cell) (cell-floating cell) item))
       (find-if (lambda (embed)
                  (let ((home (embed-home wm cell embed)))
                    (and home (item-in-tree (cell-tree home) item))))
                (tree-embeds (cell-tree cell)))))

(defun holding-cell (cell item &optional (wm *wm*))
  "The cell of WM whose stored trees hold ITEM, a window or container CELL shows: the home
of the embed that shows it (SHOWING-EMBED), else CELL."
  (let ((embed (showing-embed cell item wm)))
    (if embed (embed-home wm cell embed) cell)))

(defun embeds-focus-order (wm cell history)
  "The windows CELL's embeds hold at home, embed by embed, each home's by when HISTORY
last has them focused there, then in its tree's order."
  (loop for embed in (tree-embeds (cell-tree cell))
        for home = (embed-home wm cell embed)
        when home
          append (recent-first (tree-windows (cell-tree home))
                               (history-windows history home))))

(defun item-place (cell item &optional (wm *wm*))
  "Where the child that holds ITEM, an item CELL shows, is stored: (values cell item), the
item as that cell has it. What an embed shows is in its home, but for the target's root,
whose place is the embed's, in CELL."
  (let* ((embed (showing-embed cell item wm))
         (holder (if embed (embed-home wm cell embed) cell))
         (tree (cell-tree holder)))
    (if (and embed (same-item-p item tree))
        (values cell embed)
        (values holder (resolved-item tree (cell-floating holder) item)))))

(defun cell-holding-tree (cell item &optional (wm *wm*))
  "The stored tree that holds ITEM, which CELL shows (HOLDING-TREE): its float's item, a
container or ITEM itself, else the tree of its HOLDING-CELL, as for an ITEM of NIL."
  (let ((holder (holding-cell cell item wm)))
    (holding-tree (cell-tree holder) (cell-floating holder) item)))

(defun edit-holding-tree (cell item function &optional (wm *wm*))
  "Replace the tree that holds ITEM, which CELL shows (CELL-HOLDING-TREE), with the result
of calling FUNCTION on it, where it is stored; return the tree that holds ITEM then."
  (let ((holder (holding-cell cell item wm)))
    (if (holding-entry (cell-floating holder) item)
        (edit-floating holder (lambda (floating)
                                (with-entry floating item
                                  (lambda (entry)
                                    (reitem entry (funcall function (child-item entry)))))))
        (edit-tree holder function))
    (cell-holding-tree holder item wm)))

(defun fellow-windows (cell item &optional (wm *wm*))
  "The windows CELL shows of the tree that holds ITEM (CELL-HOLDING-TREE), ITEM's own
among them: an embed's less those CELL holds itself."
  (let ((holder (holding-cell cell item wm)))
    (remove-if-not (lambda (window) (eq holder (holding-cell cell window wm)))
                   (item-windows (cell-holding-tree cell item wm)))))

(defun shown-suppressed-windows (wm cell)
  "The windows suppressed as CELL of WM shows them (SUPPRESSED-WINDOWS of
SHOWN-FOREST), an embed's among them."
  (destructuring-bind (tree . floating) (shown-forest wm cell)
    (suppressed-windows tree floating)))

(defun cell-layer-windows (wm cell layer)
  "The windows CELL of WM shows in LAYER, as LAYER-WINDOWS answers them."
  (destructuring-bind (tree . floating) (shown-forest wm cell)
    (layer-windows tree floating layer)))

(defun cell-drawn-strip (wm cell)
  "CELL's strip as WM's last render drew it, or NIL when that render left none."
  (cdr (assoc cell (wm-drawn-strips wm) :test #'eq)))

(defun cell-offset (wm cell)
  "The whole pixels right of rest CELL's strip was last drawn at: 0 at rest, and
without a drawn strip."
  (let ((strip (cell-drawn-strip wm cell)))
    (if strip (drawn-strip-offset strip) 0)))

(defun cell-frame-plan (wm cell)
  "CELL's target plan shifted by the offset its strip was last drawn at: what is on
screen. Worked out when read, never stored."
  (frame-plan (cell-plan cell) (cell-offset wm cell)))

(defun cell-target-plan (wm cell)
  "CELL's target plan, where its strip rests: the stored plan, in the form
CELL-TIERS takes a reader of plans."
  (declare (ignore wm))
  (cell-plan cell))

(defun cell-tiers (wm cell &key (plans #'cell-frame-plan))
  "The tiers CELL gives, bottom to top, each with the plan its layer draws, the
windows it holds and the suppressed among them. PLANS reads a cell's plan, given WM and the cell; NIL
builds membership-only tiers whose plan is NIL, for a reader that wants only the
windows."
  (loop with suppressed = (shown-suppressed-windows wm cell)
        for layer in (cell-layers wm cell)
        for windows = (cell-layer-windows wm cell layer)
        collect (make-tier :cell cell
                           :layer layer
                           :plan (and plans
                                      (layer-plan (funcall plans wm cell) layer))
                           :windows windows
                           :suppressed (owned-only windows suppressed))))

(defun held-windows (wm cell)
  "The windows CELL's tiers hold, bottom to top: what SHOWING-CELL reads to
answer which cell holds a window. Composition reads each tier's own windows
(CELL-TIERS), not this. Builds no plan. A tile in a context that draws no tiles
is not held, nor is a float of a hidden tier (CONTEXT-SHOWN-LAYERS)."
  (loop for tier in (cell-tiers wm cell :plans nil)
        append (tier-windows tier)))

(defun display-tiers (wm &key (cells (shown-cells wm)) (plans #'cell-frame-plan))
  "The tiers CELLS give in WM, bottom to top: theirs in order, each with the plan
its layer draws and the windows it holds. The SHOWN-CELLS' by default. PLANS is
as CELL-TIERS takes it."
  (mapcan (lambda (cell) (cell-tiers wm cell :plans plans)) cells))

(defun owned-windows (wm cell)
  "The windows CELL owns on WM's display: those its tiers hold less those the
tiers of every cell above it hold (OWNED-TIERS), the calculation composition
makes (COVERING-WINDOWS). A cell the display does not show is reckoned where it
would sit: a pad's cell in the pad position, in place of any shown pad, and any
other cell in the presented position, below the pinned cell. Builds
membership-only tiers and reads no
plan, so a higher tier whose plan is empty still wins the windows it holds: the
one rule ARRANGE gives REPLAN as :OWNED, so SHOW-ZOOM shows no zoom for a window
a higher tier holds, and SEAT-OWNED-HISTORY reads to leave out a window CELL
does not own. A suppressed window is owned like any other: CELL draws its bar and
takes the presses on it. FOCUSABLE-WINDOWS leaves it out."
  (let* ((shown (shown-cells wm))
         (context (cell-context wm cell))
         (cells (cond ((member cell shown :test #'eq) shown)
                      ((pad-context-p wm context)
                       (display-cells wm :pad context))
                      (t (display-cells wm :presented cell))))
         (tiers (display-tiers wm :cells cells :plans nil)))
    (loop for (tier . owned) in (owned-tiers tiers)
          when (eq cell (tier-cell tier))
            append owned)))

(defun focusable-windows (wm cell)
  "The windows a seat may have in focus in CELL: those CELL owns that are not
suppressed there."
  (items-without (owned-windows wm cell) (shown-suppressed-windows wm cell)))

(defun overlay-cell-p (wm cell)
  "True when CELL is the cell of a context outside the sequence, an overlay:
the kind of cell whose having no focus of its own leaves the keyboard in the
base."
  (let ((context (cell-context wm cell)))
    (and context (overlay-context-p context))))

(defun display-cells (wm &key (presented (presented-cell wm))
                              (pad (and (wm-pad-shown-p wm) (wm-current-pad wm))))
  "The cells WM's display stacks, bottom to top: PRESENTED, the pinned
context's cell, then PAD's cell when PAD is given. The pinned cell is there while
the pins are hidden too, giving no tier: left out, it would be reckoned in the
presented position and own its windows (OWNED-WINDOWS)."
  (append (list presented (context-cell (pinned-context wm)))
          (and pad (list (context-cell pad)))))

(defun shown-cells (&optional (wm *wm*))
  "The cells on display, bottom to top: DISPLAY-CELLS of WM as it stands."
  (display-cells wm))

(defun shown-layers (&optional (wm *wm*))
  "The layers on display, bottom to top, as (CELL . LAYER) pairs: each of the
SHOWN-CELLS with each of its CELL-LAYERS."
  (loop for cell in (shown-cells wm)
        append (loop for layer in (cell-layers wm cell)
                     collect (cons cell layer))))

;;; Pads: a named context outside the sequence, one of which the display may
;;; show in its pad position. The two fields the display reads are
;;; WM-CURRENT-PAD and WM-PAD-SHOWN-P, and what follows is their only writer
;;; but one: INSTALL-RESTORE writes the saved ones (DEC-295; design § Pads and
;;; the shown pad).

(defun check-pad-name (wm name)
  "True when NAME may name a pad of WM: a non-empty string no context of WM
holds, or one held by a pad. Otherwise refuse with ENSURE-PAD's message and
return NIL. Changes nothing."
  (if (not (and (stringp name) (plusp (length name))))
      (refuse "orrery: a pad's name is a non-empty string, not ~S." name)
      (let ((holder (find-context wm name)))
        (or (null holder)
            (pad-context-p wm holder)
            (refuse "orrery: ~S is already the name of a context that is not a pad."
                    name)))))

(defun ensure-pad (name &optional (wm *wm*))
  "The pad of WM named NAME, made if there is none: a context of role :PAD
outside the sequence. Refuse, and return NIL, when CHECK-PAD-NAME refuses NAME.
The check comes before ADD-OVERLAY, which writes WM-OVERLAYS at once, so a
refusal leaves no unnamed pad behind."
  (when (check-pad-name wm name)
    (or (find-context wm name)
        (let ((pad (add-overlay wm :pad)))
          (name-context wm pad name)
          pad))))

;;; Every pad operation is a departure (DEC-284): what follows is the one place
;;; that settles seats after a write to what the display shows. A seat whose
;;; focus left what the display draws drops its stored pointer, and a preview of
;;; a window the write moved or hid is discarded. The writers below run inside
;;; WITH-DEPARTURES, and MOVE-WINDOW-TO-CONTEXT runs it for a pad at either end.
;;; LEAVE-MODE is defined in mode.lisp, after this file; declaring it here keeps
;;; the calls below free of undefined-function warnings.
(declaim (ftype (function (t &key (:commit t)) t) leave-mode))

(defmacro with-departures ((wm) &body body)
  "Run BODY, a write to what WM's display shows, then settle every live
seat against the stack BODY left (DEC-284). Each seat's pending candidate, its
window and the cell that window resolves to, is captured before BODY and
compared after it."
  (let ((w (gensym "WM"))
        (captured (gensym "CAPTURED")))
    `(let* ((,w ,wm)
            (,captured (capture-departures ,w)))
       (multiple-value-prog1 (progn ,@body)
         (settle-departures ,w ,captured)))))

(defun capture-departures (wm)
  "What every live seat of WM previews now, for SETTLE-DEPARTURES to compare
with what it previews once the display has been written: an alist of (SEAT
CANDIDATE), CANDIDATE being its PENDING-CANDIDATE. A pending switch is captured
even when its candidate does not resolve, NIL then, so that any write ends it; a
step that does not resolve previews nothing and captures nothing, so a write
leaves it pending (design § Discard and mid-gesture changes). A seat with no
pending gesture captures nothing (DEC-284)."
  (loop for seat in (live-seats wm)
        for candidate = (pending-candidate seat wm)
        when (or candidate (seat-switch seat))
          collect (list seat candidate)))

(defun departed-cell-p (wm seat cell)
  "True when SEAT's stored pointer to CELL must go after a write to the display
\(DEC-284): WM no longer shows CELL, or CELL is an overlay cell where none of the
windows SEAT's stored history remembers may take the focus (FOCUSABLE-WINDOWS).
Membership and marks only,
read against no plan, so a fullscreen window drawn over an overlay leaves the
pointer; the history is kept."
  (or (not (member cell (shown-cells wm) :test #'eq))
      (and (overlay-cell-p wm cell)
           (not (intersection (history-windows (seat-stored-history seat) cell)
                              (focusable-windows wm cell)
                              :test #'eq)))))

(defun settle-departures (wm captured)
  "Settle every live seat of WM against the display a write left
\(DEC-284). Each seat drops its stored pointer when DEPARTED-CELL-P holds of
the cell it names: the pointer rule. A seat in CAPTURED, the alist
CAPTURE-DEPARTURES returned, also ends its gesture uncommitted unless it previews
the captured candidate still, the same window in the same cell: the preview rule.
So a gesture gone, another window, another cell or none ends it, and a preview
whose window survives where it was is kept. Returns NIL."
  (dolist (seat (live-seats wm))
    (forget-active-cell seat (lambda (cell) (departed-cell-p wm seat cell)))
    (let ((preview (assoc seat captured)))
      (when preview
        (let ((before (second preview)))
          (unless (and before (equal before (pending-candidate seat wm)))
            (leave-mode seat)))))))

(defun summonable-p (wm cell window)
  "True when a summon may give the keyboard to WINDOW in CELL, a pad's: it is an
open float there, neither shaded nor closed by river before the next reap
\(ATTACHABLE-P)."
  (let ((entry (floating-entry (cell-floating cell) window)))
    (and entry
         (not (minimised-p entry))
         (attachable-p wm window))))

(defun front-float (cell wm)
  "The window of the float CELL draws on top, among those SUMMONABLE-P allows:
the last such entry of FLOATING-ORDER over CELL's floating list, ordered by the
stacking CELL's plan is built from (PLAN-INPUTS). NIL when there is none (design
§ Focus, DEC-283)."
  (loop for entry in (reverse (floating-order
                               (cell-floating cell)
                               (history-positions
                                (nth-value 4 (plan-inputs wm cell)))))
        for window = (child-item entry)
        when (summonable-p wm cell window)
          return window))

(defun summon-target (pad seat wm)
  "The window a summon of PAD gives the keyboard to SEAT, or NIL: the first of
SEAT's stored history in PAD's cell, else PAD's front float (FRONT-FLOAT), that
SUMMONABLE-P allows. NIL when neither names one: a pad that is empty, or whose
floats are all closed or shaded, makes no request (design § Focus, DEC-283). Stored history, not SEAT-HISTORY: a pending switch's window
is only previewed."
  (let ((cell (context-cell pad)))
    (or (find-if (lambda (window) (summonable-p wm cell window))
                 (history-windows (seat-stored-history seat) cell))
        (front-float cell wm))))

(defun summon-pad (pad seat &optional (wm *wm*))
  "Make PAD, a :PAD member of WM's overlays, WM's current pad and show it, and
return PAD, running the departures over the display the summon leaves
\(design § Focus, DEC-284). After them, focus PAD's window for SEAT, one request
for that seat only, and record the seat and where its keyboard then is in
WM-PAD-SUMMONER (DEC-283). Summoning the pad already shown focuses it again.
Signals an error, changing nothing, for a context that is not a pad of WM
\(design § The shown pad)."
  (check-pad-context wm pad)
  (with-departures (wm)
    (setf (wm-current-pad wm) pad
          (wm-pad-shown-p wm) t))
  (let ((target (and seat (summon-target pad seat wm))))
    (when target
      (user-focus seat target wm))
    (setf (wm-pad-summoner wm)
          (and seat (multiple-value-call #'list seat (keyboard-focus seat wm)))))
  pad)

(defun pad-shown-p (&optional (wm *wm*))
  "True when WM's current pad is in the display stack, empty or covered."
  (and (wm-current-pad wm) (wm-pad-shown-p wm)))

(defun (setf pad-shown-p) (shown-p &optional (wm *wm*))
  "Show WM's current pad when SHOWN-P is true, without a focus request, or hide
it, keeping it current and clearing WM-PAD-SUMMONER; either way run the
departures over the display the write leaves (DEC-284, DEC-283). Showing with no
current pad is refused."
  (if (or (not shown-p) (wm-current-pad wm))
      (with-departures (wm)
        (unless shown-p
          (setf (wm-pad-summoner wm) nil))
        (setf (wm-pad-shown-p wm) (and shown-p t)))
      (refuse "orrery: no pad is current; nothing to show.")))

(defun shown-pad (&optional (wm *wm*))
  "WM's current pad when it is shown (PAD-SHOWN-P), else NIL: the query a toggle
reads."
  (and (pad-shown-p wm) (wm-current-pad wm)))

(defun tier-shown-p (tier-name &optional (wm *wm*))
  "True when WM shows the tier TIER-NAME names: :FLOATS, the current context's own
floats, :PINNED, the pinned windows, or :PAD, the current pad (PAD-SHOWN-P). It
takes a name, not a TIER value, which is one layer of one cell. Any other name is
an error."
  (ecase tier-name
    (:floats (context-floats-shown-p (current-context wm)))
    (:pinned (context-floats-shown-p (pinned-context wm)))
    (:pad (pad-shown-p wm))))

(defun (setf tier-shown-p) (shown-p tier-name &optional (wm *wm*))
  "Show the tier TIER-NAME names, as TIER-SHOWN-P takes it and not a TIER value,
when SHOWN-P is true, or hide it, and return the value stored, T or NIL. Its
windows stay in their cell. The seats are settled whether or not the value changes
\(WITH-DEPARTURES). :PAD is (SETF PAD-SHOWN-P): showing with no current pad is
refused, returns NIL and changes nothing."
  (flet ((show-floats (context)
           (with-departures (wm)
             (setf (context-floats-shown-p context) (and shown-p t)))))
    (ecase tier-name
      (:floats (show-floats (current-context wm)))
      (:pinned (show-floats (pinned-context wm)))
      (:pad (setf (pad-shown-p wm) shown-p)))))

(defun reveal-float (window &optional (wm *wm*))
  "Show the current context's floats when one of them holds WINDOW, whatever
other cell shows it. Write nothing when they are shown. Answer T when the
context floats WINDOW, else NIL."
  (when (holding-entry (cell-floating (presented-cell wm)) window)
    (unless (tier-shown-p :floats wm)
      (setf (tier-shown-p :floats wm) t))
    t))

(defun pad-arrival (pad window &optional (wm *wm*))
  "Settle WINDOW's arrival in PAD as a pad operation (WITH-DEPARTURES): when
PAD is still the shown pad, WM-PAD-SUMMONER's seat is live, and that seat's
keyboard is still on the window and cell the summon left it on, focus WINDOW
for that seat; otherwise request nothing. The claim records the launch and the
focus belongs to the latest summon, so a late window takes no keyboard the user
has moved or hidden away (design § A pad's claim, DEC-283). Returns NIL."
  (with-departures (wm)
    (let* ((summoner (wm-pad-summoner wm))
           (seat (first summoner))
           (summoned-window (second summoner))
           (summoned-cell (third summoner)))
      (when (and (eq pad (shown-pad wm))
                 (member seat (live-seats wm) :test #'eq)
                 (multiple-value-bind (focused where) (keyboard-focus seat wm)
                   (and (eq summoned-window focused)
                        (eq summoned-cell where)))
                 (attachable-p wm window)
                 (cell-holds-window-p (context-cell pad) window))
        (user-focus seat window wm))))
  nil)

(defun wm-tiers (wm)
  "The display of WM, bottom to top: the SHOWN-CELLS' tiers composed, each plan
less the windows a higher tier holds, a strip where it was last drawn. Composed
when read, never stored."
  (compose-display (display-tiers wm)))

(defun target-tiers (wm)
  "The display of WM as WM-TIERS composes it, with every strip at rest: what the
step that works out the strips' offsets reads (ADVANCE-STRIPS)."
  (compose-display (display-tiers wm :plans #'cell-target-plan)))

(defun check-sequence-member (wm context)
  "Signal an error unless CONTEXT is one of WM's sequence: the shared precondition
of the operations that enter or reorder it, which an overlay has no place in."
  (unless (sequence-context-p wm context)
    (error "orrery: ~A is not in the sequence of this WM." context)))

(defun check-tiles-drawn (context)
  "True when CONTEXT draws its tree (CONTEXT-LAYERS), so a tile placed there
shows. Otherwise refuse and return NIL, so the caller changes nothing (DEC-257)."
  (or (member :tiled (context-layers context))
      (refuse "orrery: a context outside the sequence draws no tiles; nothing changed.")))

(defun minted-context (wm ordinal &optional (role :sequence) cell)
  "A new context of ROLE at ORDINAL, with no name, its cell CELL or a new one.
Its id is drawn from WM's minter before the new cell's root's, so a WM draws the
context's id and then the cell root's (DEC-085). Nothing is written."
  (let ((id (funcall (wm-minter wm))))
    (make-context id ordinal (or cell (make-cell :minter (wm-minter wm))) role)))

(defun make-overlay-context (wm role)
  "A new context of ROLE outside WM's sequence: no ordinal and no name. Nothing
is written."
  (minted-context wm nil role))

(defun add-overlay (wm role)
  "Add to WM a new context of ROLE outside its sequence, and return it."
  (let ((context (make-overlay-context wm role)))
    (setf (wm-overlays wm) (append (wm-overlays wm) (list context)))
    context))

(defun add-context (wm &optional cell)
  "Add a context to the back of WM's sequence, its cell CELL or a new one from
WM's minter (MINTED-CONTEXT), and return it."
  (let ((context (minted-context wm (1+ (reduce #'max (wm-contexts wm)
                                                :key #'context-ordinal
                                                :initial-value 0))
                                 :sequence cell)))
    (setf (wm-contexts wm) (append (wm-contexts wm) (list context)))
    context))

(defun initialize-contexts (wm cell)
  "Give WM its first context, wrapping CELL when one is given, mark it visited,
tidy the sequence, then give it its pinned context, outside the sequence. Made
last, the pinned context leaves the sequence's ids as they were."
  (let ((context (add-context wm cell)))
    (setf (context-visited-p context) t)
    (tidy-contexts wm)
    (add-overlay wm :pinned)
    context))

(defun drop-homeless-embeds (contexts)
  "Take out of the tiles of each of CONTEXTS every embed whose home is not another of
them."
  (dolist (context contexts)
    (let* ((cell (context-cell context))
           (ids (mapcar #'context-id (remove context contexts :test #'eq)))
           (homeless (remove-if (lambda (embed)
                                  (member (embed-context-id embed) ids :test #'equal))
                                (tree-embeds (cell-tree cell)))))
      (when homeless
        (edit-tree cell (lambda (tree) (tree-remove-windows tree homeless)))))))

(defun tidy-contexts (wm)
  "Apply the sequence rules to WM's contexts: drop the embeds of those that are gone,
then the blank contexts that are neither current nor last, until neither leaves any,
then add a trailing context when the last kept one is not blank."
  (drop-homeless-embeds (all-contexts wm))
  (multiple-value-bind (kept add-p)
      (tidy-sequence (context-sequence wm) (current-context wm)
                     #'context-blank-p)
    (let ((left (remove-if-not (lambda (context) (member context kept :test #'eq))
                               (wm-contexts wm))))
      (cond ((< (length left) (length (wm-contexts wm)))
             (setf (wm-contexts wm) left)
             (tidy-contexts wm))
            (add-p (add-context wm))))))

;;; The operations

(defun enter-context (wm context)
  "Make CONTEXT current: raise it in WM's sequence and mark it visited, then
settle each seat on the incoming cell. The one way a context becomes current."
  (check-sequence-member wm context)
  (setf (wm-contexts wm) (mru-raise (wm-contexts wm) context)
        (context-visited-p context) t)
  (let ((cell (context-cell context)))
    (dolist (seat (wm-seats wm))
      (end-gesture seat)
      ;; A seat whose keyboard is in an overlay stays there: raising the
      ;; incoming window would take it from a pin the user focused.
      (unless (overlay-cell-p wm (active-cell seat wm))
        (let ((window (seat-focus seat cell wm)))
          (when window
            (setf (seat-focus seat cell) window)))))))

(defun switch-to-context (wm context)
  "Make CONTEXT current unless it already is, then tidy. Sends no request and
touches no window: the next manage sequence plans the incoming cell and the
next render shows and hides windows."
  (check-sequence-member wm context)
  (unless (eq context (current-context wm))
    (enter-context wm context)
    (tidy-contexts wm)))

(defun name-context (wm context name)
  "Name CONTEXT NAME, a non-empty string, or remove its name with NIL, then
tidy. A name another context holds, a name that is neither a non-empty string
nor NIL, and removing a pad's name (no command could find it again) are
refused; CONTEXT's own name changes nothing."
  (check-context-member wm context)
  (cond ((and (stringp name) (plusp (length name)))
         (let ((holder (find-context wm name)))
           (cond ((eq holder context))
                 (holder
                  (refuse "orrery: ~S is already the name of another context." name))
                 (t
                  (setf (context-name context) name)
                  (tidy-contexts wm)))))
        ((null name)
         (if (pad-context-p wm context)
             (refuse "orrery: a pad's name is its identity; it keeps it.")
             (when (context-name context)
               (setf (context-name context) nil)
               (tidy-contexts wm))))
        (t
         (refuse "orrery: a context name is a non-empty string or NIL, not ~S." name))))

(defun swap-contexts (wm a b)
  "Exchange the places of contexts A and B in WM's sequence, then tidy."
  (check-sequence-member wm a)
  (check-sequence-member wm b)
  (rotatef (context-ordinal a) (context-ordinal b))
  (tidy-contexts wm))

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
in the cell that shows it (SHOWING-CELL), that one alone. Before WINDOW's adoption
there is none, and the request waits for it (ADOPTION-MARKS). Otherwise it is
ignored, as for a window of another context or a float in a hidden layer, and never
kept."
  (let ((cell (showing-cell window wm)))
    (cond (cell (minimise-item wm cell window))
          ((window-new-p window) (setf (window-minimize-requested-p window) t)))))

(defun adoption-marks (window)
  "The marks of the occurrence that WINDOW's adoption makes: minimised when its client
asked for that before."
  (and (window-minimize-requested-p window) '(:minimised :on)))

;;; Memberships: joining and leaving a context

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

(defun pending-split (wm seat)
  "The insertion hint that a new window following SEAT's keyboard would take
\(CELL-ENTRY-SITE), and the cell that stores it, as (values hint cell); NIL when it
would take none. NIL too with the keyboard in an overlay: a new window may take the
hint of the window focused beneath, but that is not where the user is."
  (multiple-value-bind (window host) (keyboard-focus seat wm)
    (unless (or (null window) (overlay-cell-p wm host))
      (let* ((cell (holding-cell host window wm))
             (hint (cell-hint cell))
             (position (and hint
                            (cell-entry-site (cell-context wm cell) cell seat wm
                                             window hint))))
        (when (and (consp position) (eq :beside (first position)))
          (values hint cell))))))

(defun window-arrived (wm seat window context &key (focus t))
  "Give SEAT the focus on WINDOW in CONTEXT's cell when FOCUS and CONTEXT is
current, else remember WINDOW last there; then TIDY-CONTEXTS. With no SEAT,
only the tidy."
  (when seat
    (let ((cell (context-cell context)))
      (if (and focus (eq context (current-context wm)))
          (setf (seat-focus seat cell) window)
          (remember-window seat cell window))))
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
OPENED-FLOAT-BOX puts it: as large as its last float, or as FROM when it remembers none."
  (let* ((floating (cell-floating cell))
         (entry (floating-entry floating from)))
    (add-floating cell
                  (child window 1 marks nil
                         (opened-float-box entry floating (wm-area wm)
                                           (cell-style wm cell)
                                           (or (window-remembered-box window)
                                               (child-box entry)))))))

(defun place-in-context (wm seat windows context &key (focus t) marks follow)
  "Put WINDOWS in CONTEXT's cell at one ENTRY-POSITION, in their order and as
one run: in its tiles or, when FOLLOW, as adoption and a paste ask, in the tree SEAT's
focus there leads to (ENTRY-SITE; RFC-003, R2), in the home of the embed that shows that
focus. From a lone float each floats too, by the one before (OPEN-FLOAT). Then
WINDOW-ARRIVED for each, in ARRIVAL-ORDER, which takes the focus only when FOCUS is true: a quiet adoption places a
window without disturbing the restored focus. Each enters with MARKS. A window the cell
already holds is left alone. NIL when it holds them all:
nothing changes and the hint stays. The caller has checked eligibility
\(ATTACH-TO-CONTEXT) or is adoption, which places a window no cell holds; true
when it placed any."
  (check-context-member wm context)
  (let* ((host (context-cell context))
         (followed (and follow (seat-focus seat host wm)))
         (cell (holding-cell host followed wm))
         (entering (remove-if (lambda (window) (cell-holds-window-p cell window))
                              windows)))
    (when entering
      (multiple-value-bind (position site holder)
          (entry-position (cell-context wm cell) cell seat wm followed)
        (if (eq :float position)
            (loop for from = holder then window
                  for window in entering
                  do (open-float wm cell window from marks))
            (edit-holding-tree cell holder
                               (constantly
                                (tree-insert-run site
                                                 (mapcar (lambda (window)
                                                           (child window 1 marks))
                                                         entering)
                                                 position)))))
      (dolist (window (arrival-order seat entering
                                     (and focus (eq context (current-context wm)))))
        (window-arrived wm seat window context :focus focus))
      t)))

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

(defun toggle-floating-in-context (wm seat items context)
  "Float the tiled ones of ITEMS, siblings, windows and containers, in CONTEXT's cell as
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
  (check-context-member wm context)
  (let* ((cell (context-cell context))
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

(defun float-from-embed (wm seat window context)
  "Float WINDOW, which an embed in CONTEXT's cell shows, in that cell, in its LIFT-BOX: it
is attached there, and its home keeps it (RFC-003, R4). Clears SEAT's selection. True when
a box could be made; otherwise nothing changes."
  (let* ((cell (context-cell context))
         (box (lift-box wm cell (list window))))
    (when box
      (add-floating cell (child window 1 '() nil box))
      (when seat (setf (seat-selection seat) nil))
      t)))

(defun embed-shows-p (wm cell home)
  "True when CELL's embed of the context HOME shows a window there."
  (some (lambda (window)
          (let ((embed (showing-embed cell window wm)))
            (and embed (equal (embed-context-id embed) (context-id home)))))
        (tree-windows (cell-tree (context-cell home)))))

(defun attach-embed (wm seat home context)
  "Put an embed of the context HOME in CONTEXT's tiles, where a window attached there goes
\(ENTRY-POSITION). True when it did. Refused, changing nothing, for HOME in itself, one
that CONTEXT embeds already, and one without a name, which goes when it empties; and
where either draws no tiles. Warns when the embed made shows nothing (EMBED-SHOWS-P)."
  (let ((cell (context-cell context)))
    (cond ((eq home context)
           (refuse "orrery: a context cannot show itself; nothing changed."))
          ((not (and (check-tiles-drawn home) (check-tiles-drawn context))) nil)
          ((null (context-name home))
           (refuse "orrery: only a context with a name can be embedded; nothing changed."))
          ((find (context-id home) (tree-embeds (cell-tree cell))
                 :key #'embed-context-id :test #'equal)
           (refuse "orrery: context ~S is already shown here; nothing changed."
                   (context-name home)))
          (t
           (let ((position (entry-position context cell seat wm)))
             (edit-tree cell (lambda (tree)
                               (tree-insert tree (embed (context-id home)) position))))
           (unless (embed-shows-p wm cell home)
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

(defun attach-to-context (wm seat windows context &key follow)
  "Place WINDOWS in CONTEXT, or where FOLLOW leads; refuse and change nothing when CONTEXT
draws no tiles, or one is not attachable. Otherwise what PLACE-IN-CONTEXT returns."
  (check-context-member wm context)
  (when (and (check-tiles-drawn context)
             (every (lambda (window) (check-attachable wm window)) windows))
    (place-in-context wm seat windows context :follow follow)))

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

(defun detach-from-context (wm windows context)
  "Remove WINDOWS from CONTEXT's cell: their leaves or floating entries, the
stale plan, the hint when one was its target, and every seat's occurrences of
them there, in one pass each, so a seat's focus falls to a window that stays.
Warn once, with how many are now in no context. An unattachable window refuses
the whole detach and changes nothing; a window the cell does not hold is passed
over."
  (check-context-member wm context)
  (let ((cell (context-cell context)))
    (when (every (lambda (window) (check-attachable wm window)) windows)
      (let ((held (remove-if-not (lambda (window) (cell-holds-window-p cell window))
                                 windows)))
        (when held
          (cell-remove-windows cell held)
          (forget-cell-windows wm cell held)
          (let ((orphaned (count-if (lambda (window) (orphaned-p wm window)) held)))
            (when (plusp orphaned)
              (warn "orrery: ~D window~:P now in no context." orphaned)))
          (tidy-contexts wm))))))

(defun move-window-to-context (wm seat window destination source)
  "Move WINDOW from SOURCE to DESTINATION carrying its whole occurrence: its
zoom marks, whether it floats and the box it floats in. It lands open (OPENED-CHILD). When
DESTINATION already holds WINDOW, only detach from SOURCE; that occurrence keeps its
own layer and its other marks, and opens there as an arrival does (RESTORE-ITEM). A floating occurrence enters DESTINATION's floating list with
those marks, a tile enters its tree through ENTRY-POSITION and takes them; either
leaves SOURCE only after the arrival returns. Every check runs before either
cell changes: an unattachable window and one SOURCE does not hold change
nothing, each with a refusal, and the same context twice changes nothing before
any check runs, so it never refuses. A tiled window arriving in a context that
draws no tiles is refused too, leaving SOURCE untouched; a float arrives as a
float and is allowed there, a window of a floating container as a plain float
in the box it occupies there when DESTINATION draws no tiles, and as a tile
when it draws them. An arrival that signals leaves WINDOW in
SOURCE alone.
Return what it did: :MOVED when WINDOW left SOURCE and arrived in DESTINATION;
:DETACHED when DESTINATION already held it, so only the departure happened
(DEC-255); :UNCHANGED when SOURCE and DESTINATION are one context, which a
command acting on a pin meets (DEC-266); and NIL when a refusal changed
nothing (DEC-269). Every outcome is true and only a refusal answers NIL, so a
caller asking whether the window arrived tests for :MOVED, never for truth. A
pad at either end makes the move a pad operation: the departures settle
every seat when it did :MOVED or :DETACHED, while :UNCHANGED and a refusal
settle nothing (DEC-284)."
  (check-context-member wm destination)
  (check-context-member wm source)
  (let* ((pad-op (or (pad-context-p wm source)
                     (pad-context-p wm destination)))
         (departures (and pad-op (capture-departures wm)))
         (result
           ;; DEC-104: attaching to and detaching from one context would remove
           ;; WINDOW.
           (cond ((eq destination source) :unchanged)
                 ((not (check-attachable wm window)) nil)
                 ((not (cell-holds-window-p (context-cell source) window))
                  (refuse "orrery: ~A is not in the source context; nothing moved."
                          window))
                 ((cell-holds-window-p (context-cell destination) window)
                  (detach-from-context wm (list window) source)
                  (restore-item (context-cell destination) window wm)
                  :detached)
                 ;; a float arrives as a float; a tile needs a context that
                 ;; draws it
                 ((not (or (holding-entry (cell-floating (context-cell source))
                                          window)
                           (check-tiles-drawn destination)))
                  nil)
                 (t
                  ;; DEC-153: the new occurrence carries the source's zoom marks;
                  ;; the arrival leaves it unmarked.
                  (let* ((source-cell (context-cell source))
                         (destination-cell (context-cell destination))
                         (source-floating (cell-floating source-cell))
                         (float (floating-entry source-floating window))
                         (in-container (and (not float)
                                            (holding-entry source-floating window)))
                         (to-overlay (and in-container
                                          (overlay-context-p destination)))
                         (box (cond (float (child-box float))
                                    (to-overlay
                                     (placement-tile-box (fresh-plan wm source-cell)
                                                         window))))
                         (arriving (opened-child
                                    (occurrence-child (cell-tree source-cell)
                                                      source-floating window)))
                         (floats-p (or float to-overlay)))
                    (cond ((and to-overlay (null box))
                           (refuse "orrery: window ~A could not be floated; nothing moved."
                                   (window-id window)))
                          (t
                           (cond (floats-p
                                  (add-floating destination-cell
                                                (child-with (fresh-child arriving)
                                                            :box box))
                                  (window-arrived wm seat window destination))
                                 (t
                                  (attach-to-context wm seat (list window) destination)
                                  (edit-marks destination-cell window
                                              (constantly (child-marks arriving)))))
                           (detach-from-context wm (list window) source)
                           :moved)))))))
    (when (and pad-op (member result '(:moved :detached)))
      (settle-departures wm departures))
    result))

(defun move-items-to-context (wm seat items destination source)
  "Move ITEMS, siblings in SOURCE's tree, none its root, with every window in them to DESTINATION. Returns the windows that arrived there.

The arrivals enter DESTINATION's tree together, in their order, through
TREE-INSERT-RUN, so their zoom marks survive, each at weight 1 and with nothing
in it minimised (OPENED-CHILD); a window DESTINATION already holds stays where it
is. SEAT is the commanding seat, or NIL; only its focus history gains the arrivals, and every seat loses its occurrences of the
moved windows in SOURCE. The destination's tree is stored, and the arrivals
remembered, before SOURCE's occurrences go, so a pending switch previewing one
of the moved windows keeps it. Moving to SOURCE itself, an item SOURCE does not
hold below its root, and a window that is not attachable all change nothing and
return NIL, the last with a refusal."
  (check-context-member wm destination)
  (check-context-member wm source)
  (let* ((source-cell (context-cell source))
         (destination-cell (context-cell destination))
         (source-tree (cell-tree source-cell))
         (windows (mapcan #'item-windows items)))
    (when (and items
               (check-tiles-drawn destination)
               (not (eq destination source))
               (every (lambda (item) (second (lineage source-tree item))) items)
               (every (lambda (window) (check-attachable wm window)) windows))
      (let* ((held (remove-if-not
                    (lambda (window) (cell-holds-window-p destination-cell window))
                    windows))
             (arriving (remove-if (lambda (window)
                                    (member window held :test #'eq))
                                  windows))
             ;; the children SOURCE holds for ITEMS, less the windows
             ;; DESTINATION keeps and the embeds, which stay in SOURCE, opened: an
             ;; OVERLAY, which NORMALISE keeps whole
             (children (container-children
                        (tree-remove-windows
                         (container 'overlay
                                    :children (mapcar (lambda (item)
                                                        (opened-child
                                                         (tree-child source-tree item)))
                                                      items))
                         (append held (mapcan #'item-embeds items)))))
             (ordered (recent-first arriving
                                    (seat-owned-history seat source-cell wm)))
             (departing (edited-tree
                         source-cell
                         (lambda (tree)
                           (tree-remove-windows tree windows))))
             (destination-tree
               (if children
                   (let ((position (entry-position destination
                                                   destination-cell seat wm)))
                     (edited-tree
                      destination-cell
                      (lambda (tree)
                        (tree-insert-run tree children position))))
                   (cell-tree destination-cell))))
        (expect-departure source-cell windows)
        (store-edited-trees destination-cell destination-tree
                            source-cell departing)
        (when seat
          (dolist (window ordered)
            (remember-window seat destination-cell window)))
        (forget-cell-windows wm source-cell windows)
        (tidy-contexts wm)
        arriving))))

(defun remove-context (wm context)
  "Remove CONTEXT from WM's sequence, and its embeds from every other context, orphan
the windows only it held and warn with their number; the windows it floats remember their boxes. Refused for the last context of the sequence, which is always
blank, and for a context outside the sequence. No client window is closed."
  (check-sequence-member wm context)
  (if (eq context (trailing-context wm))
      (refuse "orrery: the last context of the sequence cannot be removed.")
      (let* ((cell (context-cell context))
             (current-p (eq context (current-context wm)))
             ;; its own cell's windows that no other context holds
             (orphaned (count-if (lambda (window)
                                   (null (rest (window-contexts wm window))))
                                 (cell-windows cell))))
        (setf (wm-contexts wm) (remove context (wm-contexts wm) :test #'eq))
        (cell-remove-floats cell)
        (forget-departed wm cell)
        (when current-p
          (enter-context wm (current-context wm)))
        (tidy-contexts wm)
        (when (plusp orphaned)
          (warn "orrery: a context was removed; ~D window~:P now in no context."
                orphaned)))))
