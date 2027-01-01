(in-package #:orrery.wm)

;;; Contexts: a named place for one task's windows, with a cell for each monitor.
;;; Exactly one is current: the one the focused monitor shows. The WM holds them most
;;; recently used first; the first is the shared one, which each monitor that holds
;;; none shows (monitor.lisp). The sequence, a second order of the same
;;; contexts, is their ordinal; SWAP-CONTEXTS is the one way to change it.
;;;
;;; Two rules hold after every operation that writes contexts: the last
;;; context of the sequence is blank, and no other blank context exists unless
;;; it is shared or a monitor holds it (so the current one always may be).
;;; TIDY-CONTEXTS applies them through TIDY-SEQUENCE. A removed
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
;;; A window is in a context when it is a member of one of that context's cells: a
;;; leaf of its tree or an entry of its floating list (DEC-096): there is no join
;;; table. CONTEXT-WINDOWS reads that and ORPHANS lists the windows in no context.
;;; ATTACHABLE-P is the one test of whether a window may take part: adopted, open
;;; and one of the WM's windows. What changes a membership is in membership.lisp.
;;; See design § Memberships.

(defstruct (context (:constructor make-context (id ordinal cells &optional (role :sequence))))
  "A context: a place for one task's windows."
  (id nil :read-only t)         ; minted by the WM's minter (DEC-085)
  (ordinal 0)                   ; its place in the sequence; see SWAP-CONTEXTS
  (name nil)                    ; nil, or a string no other context has
  (new-window-policy nil)       ; nil: use *new-window-policy* (DEC-097)
  (visited-p nil)               ; true once it has been current; never reset
  (floats-shown-p t)            ; whether its floats are drawn; a pad's is always true
  (style-changes nil)           ; its own style settings (+CONTEXT-STYLE-KEYS+)
  (extension-record nil)        ; its attribute record (MERGE-CONTEXT-ATTRIBUTES), nil when empty
  (derived-style nil)           ; CONTEXT-STYLE's last answer: (global changes style)
  (cells '())                   ; its cell for each monitor: (monitor . cell), replaced whole
  (last-monitor nil)            ; the monitor it was last used on, or nil
  (role :sequence :read-only t)) ; :SEQUENCE, or :PINNED or :PAD outside it

(define-owned-slots context
  :owned (ordinal name new-window-policy visited-p floats-shown-p style-changes
          extension-record cells last-monitor)
  :excluded ((derived-style :e4)))

;;; A context's cells

(defun context-cell (context monitor)
  "CONTEXT's cell for MONITOR. Signals an error for a monitor it has no cell for: one that
is not of its WM."
  (or (cdr (assoc monitor (context-cells context) :test #'eq))
      (error "orrery: context ~A has no cell for ~A." (context-id context) monitor)))

(defun cells-of (context)
  "CONTEXT's cells, one for each monitor, as a new list."
  (mapcar #'cdr (context-cells context)))

(defun context-windows (context)
  "The distinct windows CONTEXT holds in any cell: cell by cell, the tree's, then the
floats."
  (remove-duplicates (loop for cell in (cells-of context) append (cell-windows cell))
                     :test #'eq :from-end t))

(defun context-embeds (context)
  "The embeds in CONTEXT's trees, one for each home (SAME-LEAF-P)."
  (remove-duplicates (loop for cell in (cells-of context)
                           append (tree-embeds (cell-tree cell)))
                     :test #'same-leaf-p :from-end t))

(defun context-holds-window-p (context window)
  "True when a cell of CONTEXT holds WINDOW, tiled or floating. No recursion:
STATE-SNAPSHOT calls it in MANAGE's cleanup."
  (some (lambda (cell) (cell-holds-window-p cell window)) (cells-of context)))

(defun context-policy (context)
  "The new-window policy in force in CONTEXT: its own, or *NEW-WINDOW-POLICY*
when it has none. The one reader of the policy."
  (or (context-new-window-policy context) *new-window-policy*))

(defun context-tier-style (context style)
  "STYLE as CONTEXT's tier draws it: with the pinned changes laid over it for the
pinned context (PINNED-STYLE), as it is for any other. A value that is not a
style is passed on for ARRANGE to report."
  (if (and (eq :pinned (context-role context)) (style-p style))
      (pinned-style style)
      style))

(defun context-style (context)
  "The style in force in CONTEXT: *STYLE* as its tier draws it
\(CONTEXT-TIER-STYLE), with CONTEXT's own changes over that; *STYLE* itself when
neither changes it. The same object until either is replaced, since plans and
drags compare styles with EQ. On the WM thread only."
  (let ((global *style*)
        (changes (context-style-changes context)))
    (destructuring-bind (&optional old-global old-changes style)
        (context-derived-style context)
      (if (and style (eq global old-global) (eq changes old-changes))
          style
          (let* ((tier (context-tier-style context global))
                 (style (if changes (apply #'style-with tier changes) tier)))
            (setf (context-derived-style context) (list global changes style))
            style)))))

(defun context-blank-p (context)
  "True when CONTEXT has no name, no attribute record and nothing in any cell:
no window, tiled or floating, and no embed. The only test the sequence rules
need."
  (and (null (context-name context))
       (null (context-extension-record context))
       (null (context-windows context))
       (null (context-embeds context))))

;;; The WM's contexts: the sequence and the overlays

(defun all-contexts (wm)
  "Every context of WM: the sequence, most recently used first, then the overlays."
  (append (wm-contexts wm) (wm-overlays wm)))

(defun pinned-context (&optional (wm *wm*))
  "WM's context of role :PINNED. Always there."
  (find :pinned (wm-overlays wm) :key #'context-role))

(defun shared-context (&optional (wm *wm*))
  "The first of WM's contexts: what every monitor that holds none shows. On the WM thread
only."
  (check-wm-thread wm)
  (first (wm-contexts wm)))

(defun current-context (&optional (wm *wm*))
  "The context WM's focused monitor shows (MONITOR-CONTEXT). On the WM thread only."
  (monitor-context (focused-monitor wm) wm))

(defun presented-cell (&optional (wm *wm*) (monitor (focused-monitor wm)))
  "The cell the coming pass is for on MONITOR, the focused one by default: the one its
context (MONITOR-CONTEXT) has for it. Not the cell that shows a given window — that is
SHOWING-CELL — and not the cell the last render drew — that is WM-RENDERED-LAYERS. On the
WM thread only."
  (context-cell (monitor-context monitor wm) monitor))

;; The monitor's structure loads after this file.
(declaim (notinline monitor-held-context (setf monitor-held-context)))

(defun would-show-p (monitor context)
  "True when MONITOR would show CONTEXT: one that holds none, or that one; any for an
overlay."
  (or (overlay-context-p context)
      (member (monitor-held-context monitor) (list nil context))))

(defun landing-monitor (context from &optional (wm *wm*))
  "The monitor of WM whose cell of CONTEXT a window that comes from the monitor FROM enters:
the first of FROM, CONTEXT's last-monitor and WM's in order of use that is connected and
would show CONTEXT, as one that holds none or that one would, and as any would an overlay.
FROM when none would."
  (or (preferred-monitor wm
                         (lambda (monitor) (would-show-p monitor context))
                         from (context-last-monitor context))
      from))

(defun landing-cell (wm context &optional (from (focused-monitor wm)))
  "The cell of CONTEXT that a window arriving from the monitor FROM, WM's focused one by
default, enters (LANDING-MONITOR)."
  (context-cell context (landing-monitor context from wm)))

(defun context-sequence (wm)
  "WM's contexts sorted by ordinal, as a new list: the order the user steps
along."
  (sort (copy-list (wm-contexts wm)) #'< :key #'context-ordinal))

(defun context-position (wm context)
  "The 1-based place of CONTEXT in WM's sequence (CONTEXT-SEQUENCE)."
  (1+ (position context (context-sequence wm))))

(defun recent-contexts (&optional (wm *wm*))
  "WM's contexts of the sequence, as a new list: the current one, then the others, most
recently shared first. The current one is the shared one except on a monitor that holds
another. A context never made current follows every visited one, in the order the contexts
were made: ADD-CONTEXT appends, MRU-RAISE moves to the front, and neither
TIDY-CONTEXTS nor SWAP-CONTEXTS reorders the list."
  ;; Copied first: REMOVE may share its tail with what it was given.
  (mru-raise (copy-list (wm-contexts wm)) (current-context wm)))

(defun trailing-context (wm)
  "The last context of WM's sequence: the blank one the sequence rules keep at
the end. On the WM thread only."
  (check-wm-thread wm)
  (car (last (context-sequence wm))))

(defun last-visited-context (wm)
  "The first of WM's RECENT-CONTEXTS, after the current one, that has been visited, or
NIL: where the command LAST-CONTEXT goes. A context the user never entered is not one,
and a collected one is gone."
  (find-if #'context-visited-p (rest (recent-contexts wm))))

(defun wm-cells (wm)
  "Every cell of each context of WM, the sequence's most recently used first,
then the overlays', as a new list. There is no other list of cells."
  (mapcan #'cells-of (all-contexts wm)))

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
  "The contexts of WM, in the sequence or outside it, that hold WINDOW
\(CONTEXT-HOLDS-WINDOW-P)."
  (remove-if-not (lambda (context) (context-holds-window-p context window))
                 (all-contexts wm)))

(defun cell-with-window (wm context window)
  "The cell of CONTEXT where WINDOW can be drawn: tiled or floating in a context of the
sequence, floating in one outside it, which draws no tiles. Preferred is one whose monitor
would show CONTEXT (WOULD-SHOW-P), and among those the focused monitor's. NIL when there is
none."
  (let ((cells (remove-if-not
                (lambda (cell)
                  (if (member :tiled (context-layers context))
                      (cell-holds-window-p cell window)
                      (holding-entry (cell-floating cell) window)))
                (cons (context-cell context (focused-monitor wm)) (cells-of context)))))
    (or (find-if (lambda (cell) (would-show-p (cell-monitor wm cell) context)) cells)
        (first cells))))

(defun window-cells (wm window)
  "The cells of WM that hold WINDOW, tiled or floating, in most recently used
order. Not SHOWING-CELL: that asks the shown cells top down, so its answer is
the first of them that holds WINDOW, or NIL."
  (remove-if-not (lambda (cell) (cell-holds-window-p cell window))
                 (wm-cells wm)))

(defun cell-context (wm cell)
  "The context of WM, in the sequence or outside it, one of whose cells is CELL
\(compared with EQ), or NIL: the inverse of WINDOW-CONTEXTS, which finds the contexts that
hold a window."
  (find-if (lambda (context) (rassoc cell (context-cells context) :test #'eq))
           (all-contexts wm)))

(defun cell-monitor (wm cell)
  "The monitor of WM that CELL is for, or NIL for a cell no context of WM has."
  (let ((context (cell-context wm cell)))
    (and context (car (rassoc cell (context-cells context) :test #'eq)))))

(defun cell-style (wm cell)
  "The style a plan of CELL in WM reads: its context's (CONTEXT-STYLE), or *STYLE*
for a cell no context of WM holds."
  (let ((context (cell-context wm cell)))
    (if context (context-style context) *style*)))

(defun check-cell (wm cell)
  "The context of WM that CELL is a cell of. Signals an error for a cell none has."
  (or (cell-context wm cell)
      (error "orrery: ~A is not a cell of this WM." cell)))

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
  (remove-if (lambda (window) (window-contexts wm window))
             (attachable-windows wm)))

;;; What kind of context one is, and the checks on it

(defun check-context-member (wm context)
  "Signal an error unless CONTEXT is one of WM's contexts, in the sequence or
outside it: the shared precondition of every operation taking a context."
  (unless (member context (all-contexts wm) :test #'eq)
    (error "orrery: ~A names no context of this WM." context)))

(defun pad-context-p (wm context)
  "True when CONTEXT is one of WM's overlays and of role :PAD: the kind of
context a monitor's current pad is (design § Pads)."
  (and (member context (wm-overlays wm) :test #'eq)
       (eq :pad (context-role context))))

(defun wm-pads (wm)
  "WM's pads: its overlays of role :PAD, in the order WM-OVERLAYS holds them."
  (remove :pad (wm-overlays wm) :key #'context-role :test-not #'eq))

(defun check-pad-context (wm context)
  "Signal an error unless CONTEXT is one of WM's overlays of role :PAD: the
shared precondition of every operation that shows or hides a pad. NIL, a
workspace and another WM's pad name no pad of WM."
  (unless (pad-context-p wm context)
    (error "orrery: ~A is not a pad of this WM." context)))

(defun sequence-context-p (wm context)
  "True when CONTEXT is one of WM's sequence, the list the user steps along:
false for an overlay, which no sequence operation takes. On the WM thread only."
  (check-wm-thread wm)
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

(defun overlay-cell-p (wm cell)
  "True when CELL is a cell of a context outside the sequence, an overlay:
the kind of cell whose having no focus of its own leaves the keyboard in the
base."
  (let ((context (cell-context wm cell)))
    (and context (overlay-context-p context))))

(defun check-sequence-member (wm context)
  "Signal an error unless CONTEXT is one of WM's sequence: the shared precondition
of the operations that enter or reorder it, which an overlay has no place in."
  (unless (sequence-context-p wm context)
    (error "orrery: ~A is not in the sequence of this WM." context)))

;;; The layers a context draws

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

(defun check-tiles-drawn (context)
  "True when CONTEXT draws its tree (CONTEXT-LAYERS), so a tile placed there
shows. Otherwise refuse and return NIL, so the caller changes nothing (DEC-257)."
  (or (member :tiled (context-layers context))
      (refuse "orrery: a context outside the sequence draws no tiles; nothing changed.")))

;;; Making contexts, and keeping the sequence rules

(defun new-cells (wm monitors &optional cell)
  "A cell for each of MONITORS of WM, as CONTEXT-CELLS holds them: CELL, when given, for the
focused monitor, and for each other a new one from WM's minter."
  (loop with focused = (focused-monitor wm)
        for monitor in monitors
        collect (cons monitor (or (and (eq monitor focused) cell)
                                  (make-cell :minter (wm-minter wm))))))

(defun minted-context (wm ordinal &optional (role :sequence) cell
                                    (monitors (wm-monitors wm)))
  "A new context of ROLE at ORDINAL, with no name and a cell for each of MONITORS, WM's by
default: CELL, when given, for the focused one, and new ones (NEW-CELLS). Its id is drawn
from WM's minter before the new cells' roots' (DEC-085). Nothing is written."
  (let ((id (funcall (wm-minter wm))))
    (make-context id ordinal (new-cells wm monitors cell) role)))

(defun make-overlay-context (wm role &optional (monitors (wm-monitors wm)))
  "A new context of ROLE outside WM's sequence, with a cell for each of MONITORS: no
ordinal and no name. Nothing is written."
  (minted-context wm nil role nil monitors))

(defun add-overlay (wm role)
  "Add to WM a new context of ROLE outside its sequence, and return it."
  (let ((context (make-overlay-context wm role)))
    (setf (wm-overlays wm) (append (wm-overlays wm) (list context)))
    context))

(defun add-context (wm &optional cell)
  "Add a context to the back of WM's sequence, its cell for the focused monitor
CELL or a new one (MINTED-CONTEXT), and return it."
  (let ((context (minted-context wm (1+ (reduce #'max (wm-contexts wm)
                                                :key #'context-ordinal
                                                :initial-value 0))
                                 :sequence cell)))
    (setf (wm-contexts wm) (append (wm-contexts wm) (list context)))
    context))

(defun initialize-contexts (wm cell)
  "Give WM its first context, wrapping CELL when one is given, mark it visited,
tidy the sequence, then give it its pinned context, outside the sequence. Made
last, the pinned context leaves the sequence's ids as they were. On a held WM
their roots follow the default rule until the release (FOLLOW-DEFAULT-RULE):
the init file has yet to load."
  (let ((context (add-context wm cell)))
    (setf (context-visited-p context) t)
    (tidy-contexts wm)
    (add-overlay wm :pinned)
    (when (wm-held-p wm)
      (mapc #'follow-default-rule (wm-cells wm)))
    context))

(defun drop-homeless-embeds (contexts)
  "Take out of the tiles of each of CONTEXTS, in every cell, every embed whose home is not
another of them."
  (dolist (context contexts)
    (let ((ids (mapcar #'context-id (remove context contexts :test #'eq))))
      (dolist (cell (cells-of context))
        (let ((homeless (remove-if (lambda (embed)
                                     (member (embed-context-id embed) ids :test #'equal))
                                   (tree-embeds (cell-tree cell)))))
          (when homeless
            (edit-tree cell (lambda (tree) (tree-remove-windows tree homeless)))))))))

(defun tidy-contexts (wm)
  "Apply the sequence rules to WM's contexts: drop the embeds of those that are gone,
then the blank contexts that are neither shared, held by a monitor nor last, until neither
leaves any, then add a trailing context when the last kept one is not blank."
  (drop-homeless-embeds (all-contexts wm))
  (multiple-value-bind (kept add-p)
      (tidy-sequence (context-sequence wm)
                     (cons (shared-context wm)
                           (mapcar #'monitor-held-context (wm-monitors wm)))
                     #'context-blank-p)
    (let ((left (remove-if-not (lambda (context) (member context kept :test #'eq))
                               (wm-contexts wm))))
      (cond ((< (length left) (length (wm-contexts wm)))
             (setf (wm-contexts wm) left)
             (tidy-contexts wm))
            (add-p (add-context wm))))))

;;; The operations

(defun keyboard-in-overlay-p (wm seat monitor)
  "True when the cell SEAT last took the focus in is an overlay's cell shown on MONITOR of
WM: its keyboard is there."
  (let ((cell (seat-stored-cell seat)))
    (and (member cell (display-cells wm monitor) :test #'eq)
         (overlay-cell-p wm cell))))

(defun settle-seats (wm)
  "End each seat's gesture and give it the focus it has on the presented cell of its
monitor (SEAT-MONITOR), after what the monitors show has changed. Where it has none, it
keeps the cell alone, and so the primary seat the display."
  (dolist (seat (wm-seats wm))
    (end-gesture seat)
    (let ((monitor (seat-monitor seat wm)))
      ;; A seat whose keyboard is in an overlay there stays: raising the
      ;; incoming window would take it from a pin the user focused.
      (unless (keyboard-in-overlay-p wm seat monitor)
        (let ((cell (presented-cell wm monitor)))
          (focus-or-store seat (seat-focus seat cell wm) cell wm))))))

(defun enter-context (wm context &optional (target (focused-monitor wm)))
  "Make CONTEXT the shared one, and so current on TARGET, a monitor that follows: raise it
in WM's sequence and mark it visited, make TARGET the one used last, settle the
seats (SETTLE-SEATS), then tidy. The one way a context becomes shared by the user's choice."
  (check-sequence-member wm context)
  (setf (wm-contexts wm) (mru-raise (wm-contexts wm) context)
        (context-visited-p context) t)
  (use-monitor wm target)
  (settle-seats wm)
  (tidy-contexts wm))

(defun release-hold (wm monitor &optional (context (shared-context wm)))
  "End the hold of MONITOR of WM, and make CONTEXT, by default the shared one already, the
shared one and MONITOR the focused one (ENTER-CONTEXT), so that it shows CONTEXT. Never
refused, whatever the other monitors hold."
  (setf (monitor-held-context monitor) nil)
  (enter-context wm context monitor))

(defun switch-target (wm context monitor)
  "The monitor of WM that a switch to CONTEXT focuses, MONITOR being the one the caller's
window is on, or NIL. The first of MONITOR, CONTEXT's last-monitor and WM's in order of
use, the focused one first among them, that is connected and holds no context; the focused
one when none is, and when no MONITOR is given and the keyboard is in an overlay on a focused
monitor that holds none."
  (let ((focused (focused-monitor wm))
        (seat (primary-seat wm)))
    (if (and (not monitor)
             (not (monitor-held-context focused))
             seat
             (keyboard-in-overlay-p wm seat focused))
        focused
        (or (preferred-monitor wm (complement #'monitor-held-context)
                               monitor (context-last-monitor context))
            focused))))

(defun refuse-switch ()
  "Refuse for want of a monitor to show a context on; NIL."
  (refuse "orrery: All outputs held; nothing changed."))

(defun check-switch (wm)
  "True when a switch can show a context on a monitor of WM: the focused one holds none, or
a connected one holds none. Otherwise refuse and return NIL, so the caller changes nothing."
  (or (not (monitor-held-context (focused-monitor wm)))
      (and (preferred-monitor wm (complement #'monitor-held-context)) t)
      (refuse-switch)))

(defun switch-to-context (wm context &key monitor)
  "Make CONTEXT the shared one and focus a monitor that shows it (SWITCH-TARGET), MONITOR
being the one the caller's window is on; nothing to do when it is shared and
that monitor is the focused one. Refused, changing nothing, as CHECK-SWITCH says. True
unless refused. Sends no request and touches no
window: the next manage sequence plans the incoming cell and the next render shows and
hides windows."
  (check-sequence-member wm context)
  (when (check-switch wm)
    (let ((target (switch-target wm context monitor)))
      (unless (and (eq context (shared-context wm)) (eq target (focused-monitor wm)))
        (enter-context wm context target))
      t)))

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

(defun merge-context-attributes (wm context patch)
  "Merge PATCH, a native alist of key to a string, a list of strings or NIL to
delete the key, into CONTEXT's attribute record (CHECKED-MERGE-ATTRIBUTES). A
patch the merge rejects is refused, returning NIL and changing nothing. A merge
that leaves the record EQUAL to the current one returns T and writes nothing.
Otherwise store the merged record, then tidy, and return T: a context with a
record is not blank, and one whose last key is deleted may be collected."
  (check-context-member wm context)
  (multiple-value-bind (merged problem)
      (checked-merge-attributes (context-extension-record context) patch)
    (cond (problem
           (refuse "orrery: ~A" problem))
          ((equal merged (context-extension-record context))
           t)
          (t
           (setf (context-extension-record context) merged)
           (tidy-contexts wm)
           t))))

(defun swap-contexts (wm a b)
  "Exchange the places of contexts A and B in WM's sequence, then tidy."
  (check-sequence-member wm a)
  (check-sequence-member wm b)
  (rotatef (context-ordinal a) (context-ordinal b))
  (tidy-contexts wm))
