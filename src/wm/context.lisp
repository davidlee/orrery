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
;;; adopted, open and one of the WM's windows. What changes
;;; a membership is in membership.lisp. See design § Memberships.

(defstruct (context (:constructor make-context (id ordinal cell &optional (role :sequence))))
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
  (cell nil :read-only t)       ; its one cell (DEC-093)
  (role :sequence :read-only t)) ; :SEQUENCE, or :PINNED or :PAD outside it

(define-owned-slots context
  :owned (ordinal name new-window-policy visited-p floats-shown-p style-changes
          extension-record)
  :excluded ((derived-style :e4)))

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
  "True when CONTEXT has no name, no attribute record and nothing in its cell:
no window, tiled or floating, and no embed. The only test the sequence rules
need."
  (let ((cell (context-cell context)))
    (and (null (context-name context))
         (null (context-extension-record context))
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
the end. On the WM thread only."
  (check-wm-thread wm)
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
  (mapcar #'context-cell (window-contexts wm window)))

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
context WM-CURRENT-PAD holds (design § The shown pad)."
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
  "True when CELL is the cell of a context outside the sequence, an overlay:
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
last, the pinned context leaves the sequence's ids as they were. On a held WM
their roots follow the default rule until the release (FOLLOW-DEFAULT-RULE):
the init file has yet to load."
  (let ((context (add-context wm cell)))
    (setf (context-visited-p context) t)
    (tidy-contexts wm)
    (add-overlay wm :pinned)
    (when (wm-held-p wm)
      (mapc #'follow-default-rule (context-cells wm)))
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
