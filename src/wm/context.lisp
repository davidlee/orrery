(in-package #:orrery.wm)

;;; Contexts: a named place for one task's windows. Exactly one is current,
;;; and only its cell is planned and shown. The WM holds them most recently
;;; used first; the first is current. The sequence, a second order of the same
;;; contexts, is their ordinal; SWAP-CONTEXTS is the one way to change it.
;;;
;;; Two rules hold after every operation that writes contexts: the last
;;; context of the sequence is blank, and no other blank context exists unless
;;; it is current. TIDY-CONTEXTS applies them through TIDY-SEQUENCE. A removed
;;; context is blank, so taking it out of the WM's list is the whole removal.
;;;
;;; Every operation taking a context checks first that it is in the WM's list:
;;; MRU-RAISE puts an absent item first, so without the check a switch to a
;;; removed context would restore it and its stale cell. See design § Contexts
;;; and the sequence (DEC-091, DEC-099, DEC-104).
;;;
;;; A window is in a context when it is a member of that context's cell: a leaf
;;; of its tree or an entry of its floating list (DEC-096): there is no join
;;; table. CELL-WINDOWS reads that and ORPHANS lists the windows it finds
;;; nowhere. ATTACHABLE-P is the one test of whether a window may take part:
;;; adopted, open and one of the WM's windows. PLACE-IN-CONTEXT is the
;;; placement itself, without an eligibility check; ATTACH-TO-CONTEXT,
;;; DETACH-FROM-CONTEXT and MOVE-TO-CONTEXT are what a command calls. See
;;; design § Memberships.

(defstruct (context (:constructor make-context (id ordinal cell)))
  "A context: a place for one task's windows."
  (id nil :read-only t)         ; minted by the WM's minter (DEC-085)
  (ordinal 0)                   ; its place in the sequence; see SWAP-CONTEXTS
  (name nil)                    ; nil, or a string no other context has
  (new-window-policy nil)       ; nil: use *new-window-policy* (DEC-097)
  (visited-p nil)               ; true once it has been current; never reset
  (cell nil :read-only t))      ; its one cell (DEC-093)

(defun context-policy (context)
  "The new-window policy in force in CONTEXT: its own, or *NEW-WINDOW-POLICY*
when it has none. The one reader of the policy."
  (or (context-new-window-policy context) *new-window-policy*))

(defun context-blank-p (context)
  "True when CONTEXT has no name and no member in its cell: no tree leaf and no
float. The only test the sequence rules need."
  (and (null (context-name context))
       (null (cell-windows (context-cell context)))))

;;; The WM's list of contexts

(defun current-context (&optional (wm *wm*))
  "The first of WM's contexts: the current one. On the WM thread only."
  (check-wm-thread wm)
  (first (wm-contexts wm)))

(defun presented-cell (&optional (wm *wm*))
  "The cell the coming pass is for: the cell of WM's current context. Not the
cell that shows a given window — that is SHOWING-CELL — and not the cell the
last render drew — that is WM-RENDERED-CELL. On the WM thread only."
  (context-cell (current-context wm)))

(defun showing-cell (window &optional (wm *wm*))
  "The presented cell that holds WINDOW — a leaf of its tree or an entry of its
floating list — or NIL when no presented cell holds it. Reads what is presented
now: never the stored plan, which lags a drain and records no cell, and never a
search over cells, which is ambiguous while one window may be a member of two
contexts. A NIL window answers NIL. NIL means the caller does nothing. When
several cells are presented the higher layer wins (RFC-003 §2.4); the stack that
decides it is IMP-114's, and the single PRESENTED-CELL read becomes a walk over
it then. Called on another thread while the WM runs, it signals the error
PRESENTED-CELL raises — the same guard, taken before the membership test — and
names CALL-IN-WM."
  (let ((cell (presented-cell wm)))
    (when (cell-holds-window-p cell window) cell)))

(defun context-sequence (wm)
  "WM's contexts sorted by ordinal, as a new list: the order the user steps
along."
  (sort (copy-list (wm-contexts wm)) #'< :key #'context-ordinal))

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
  "The cell of each of WM's contexts, in most recently used order, as a new
list. There is no other list of cells."
  (mapcar #'context-cell (wm-contexts wm)))

(defun find-context (wm designator)
  "The context of WM that DESIGNATOR names, or NIL: a context in WM's list
\(looked up by identity), a string (the context with that name) or a positive
integer (its 1-based position in the sequence, read now). A context kept after
it was removed or collected names nothing."
  (cond ((context-p designator)
         (find designator (wm-contexts wm) :test #'eq))
        ((stringp designator)
         (find designator (wm-contexts wm) :key #'context-name :test #'equal))
        ((and (integerp designator) (plusp designator))
         (nth (1- designator) (context-sequence wm)))))

(defun context-by-id (wm id)
  "The context of WM whose id is ID (compared with EQUAL, DEC-090), or NIL."
  (find id (wm-contexts wm) :key #'context-id :test #'equal))

;;; Memberships: which contexts hold a window

(defun window-contexts (wm window)
  "The contexts of WM whose cell holds WINDOW, tiled or floating. No recursion:
STATE-SNAPSHOT calls it in MANAGE's cleanup."
  (remove-if-not (lambda (context)
                   (cell-holds-window-p (context-cell context) window))
                 (wm-contexts wm)))

(defun window-cells (wm window)
  "The cells of WM that hold WINDOW, tiled or floating, in most recently used
order. Not SHOWING-CELL: that asks the presented cell alone, so its answer is
one cell or NIL."
  (remove-if-not (lambda (cell) (cell-holds-window-p cell window)) (context-cells wm)))

(defun cell-context (wm cell)
  "The context of WM whose cell is CELL (compared with EQ), or NIL: the inverse
of WINDOW-CONTEXTS, which finds the contexts that hold a window."
  (find cell (wm-contexts wm) :key #'context-cell :test #'eq))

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
  "Signal an error unless CONTEXT is one of WM's contexts: the shared
precondition of every operation taking a context."
  (unless (member context (wm-contexts wm) :test #'eq)
    (error "orrery: ~A names no context of this WM." context)))

(defun add-context (wm &optional cell)
  "Add a context to the back of WM's list, its cell CELL or a new one from WM's
minter, and return it. The context's id is minted before its cell's, so a WM
with neither draws the context's id and then the cell root's (DEC-085)."
  (let* ((id (funcall (wm-minter wm)))
         (ordinal (1+ (reduce #'max (wm-contexts wm)
                              :key #'context-ordinal :initial-value 0)))
         (context (make-context id ordinal
                                (or cell (make-cell :minter (wm-minter wm))))))
    (setf (wm-contexts wm) (append (wm-contexts wm) (list context)))
    context))

(defun initialize-contexts (wm cell)
  "Give WM its first context, wrapping CELL when one is given, mark it visited
and tidy the sequence. The WM has no other contexts yet."
  (let ((context (add-context wm cell)))
    (setf (context-visited-p context) t)
    (tidy-contexts wm)
    context))

(defun tidy-contexts (wm)
  "Apply the sequence rules to WM's contexts: drop the blank ones that are
neither current nor last, then add a trailing context when the last kept one is
not blank."
  (multiple-value-bind (kept add-p)
      (tidy-sequence (context-sequence wm) (current-context wm)
                     #'context-blank-p)
    (setf (wm-contexts wm)
          (remove-if-not (lambda (context) (member context kept :test #'eq))
                         (wm-contexts wm)))
    (when add-p
      (add-context wm))))

;;; The operations

(defun enter-context (wm context)
  "Make CONTEXT current: raise it in WM's list and mark it visited, then settle
each seat on the incoming cell. The one way a context becomes current."
  (check-context-member wm context)
  (setf (wm-contexts wm) (mru-raise (wm-contexts wm) context)
        (context-visited-p context) t)
  (let ((cell (context-cell context)))
    (dolist (seat (wm-seats wm))
      (setf (seat-switch seat) nil)
      (let ((window (seat-focus seat cell)))
        (when window
          (setf (seat-focus seat cell) window))))))

(defun switch-to-context (wm context)
  "Make CONTEXT current unless it already is, then tidy. Sends no request and
touches no window: the next manage sequence plans the incoming cell and the
next render shows and hides windows."
  (check-context-member wm context)
  (unless (eq context (current-context wm))
    (enter-context wm context)
    (tidy-contexts wm)))

(defun name-context (wm context name)
  "Name CONTEXT NAME, a non-empty string, or remove its name with NIL, then
tidy. A name another context holds, and one that is neither a non-empty string
nor NIL, is refused; CONTEXT's own name changes nothing."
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
         (when (context-name context)
           (setf (context-name context) nil)
           (tidy-contexts wm)))
        (t
         (refuse "orrery: a context name is a non-empty string or NIL, not ~S." name))))

(defun swap-contexts (wm a b)
  "Exchange the places of contexts A and B in WM's sequence, then tidy."
  (check-context-member wm a)
  (check-context-member wm b)
  (rotatef (context-ordinal a) (context-ordinal b))
  (tidy-contexts wm))

;;; Memberships: joining and leaving a context

(defun check-attachable (wm window)
  "True when WINDOW may take part in an operation on WM (see ATTACHABLE-P);
otherwise refuse and return NIL, so the caller changes nothing."
  (cond ((attachable-p wm window) t)
        (t
         (refuse "orrery: ~A is not an adopted, open window of this WM." window)
         nil)))

(defun entry-position (context cell seat)
  "The tree position for a window entering CELL for SEAT: CONTEXT's policy, the
most recent tile SEAT focused there, and CELL's hint, which is taken. The
anchor is that tile, the focused one or the one focused before a float, so a
hint on it applies while a float has the focus."
  (policy-position (context-policy context)
                   (recent-tile (seat-focus-history seat cell) (cell-tree cell))
                   (take-hint cell)))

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

(defun place-in-context (wm seat window context &key (focus t))
  "Put WINDOW in CONTEXT's cell at ENTRY-POSITION, then WINDOW-ARRIVED, which
takes the focus only when FOCUS is true: a quiet adoption places a window
without disturbing the restored focus. NIL when the cell already holds WINDOW:
nothing changes and the hint stays. The caller has checked eligibility
\(ATTACH-TO-CONTEXT) or is adoption, which places a window no cell holds; true
when it placed the window."
  (check-context-member wm context)
  (let ((cell (context-cell context)))
    (unless (cell-holds-window-p cell window)
      (let ((tree-position (entry-position context cell seat)))
        (edit-tree cell (lambda (tree) (tree-insert tree window tree-position)))
        (window-arrived wm seat window context :focus focus)
        t))))

(defun toggle-floating-in-context (wm seat window context)
  "Float WINDOW in CONTEXT's cell, lifted in place from its rule plan when it has
no box yet, or tile it again at ENTRY-POSITION's place for SEAT. The box stays on
the window, and with it the marks, the focus and the context; SEAT's selection is
cleared whenever the cell changed. Nothing when the cell holds WINDOW in neither
layer, or when no box can be made for it, which the rule plan decides. True when
it changed the cell."
  (check-context-member wm context)
  (let ((cell (context-cell context)))
    (flet ((changed ()
             (when seat
               (setf (seat-selection seat) nil))
             t))
      (cond ((floating-entry (cell-floating cell) window)
             (unfloat-window cell window (entry-position context cell seat))
             (changed))
            ((tree-child (cell-tree cell) window)
             (when (or (floating-box cell window)
                       (setf (floating-box cell window)
                             (let ((plan (fresh-plan wm cell)))
                               (lifted-box (plan-placement plan window)
                                           (plan-area plan)
                                           (plan-style plan)))))
               (float-window cell window)
               (clear-hint cell (list window))
               (changed)))))))

(defun attach-to-context (wm seat window context)
  "Place WINDOW in CONTEXT; refuse and change nothing when it is not
attachable. Otherwise what PLACE-IN-CONTEXT returns."
  (check-context-member wm context)
  (when (check-attachable wm window)
    (place-in-context wm seat window context)))

(defun forget-cell-windows (wm cell windows)
  "Drop every seat's occurrences of WINDOWS in CELL (see FORGET-OCCURRENCES):
one pass, so a seat's focus falls to a window that stays."
  (forget-occurrences wm (lambda (occurrence)
                           (and (eq (occurrence-cell occurrence) cell)
                                (member (occurrence-window occurrence) windows
                                        :test #'eq)))))

(defun detach-from-context (wm window context)
  "Remove WINDOW from CONTEXT's cell: its leaf or floating entry, the stale plan,
the hint when WINDOW was its target, and every seat's occurrences of it there,
each seat's focus falling to the next window of that cell. Warn when WINDOW is
now in no context. An unattachable window changes nothing and is refused; a
window the cell does not hold changes nothing."
  (check-context-member wm context)
  (let ((cell (context-cell context)))
    (when (and (check-attachable wm window)
               (cell-holds-window-p cell window))
      (cell-remove-windows cell (list window))
      (forget-cell-windows wm cell (list window))
      (when (null (window-contexts wm window))
        (warn "orrery: the window is now in no context."))
      (tidy-contexts wm))))

(defun move-to-context (wm seat window destination source)
  "Move WINDOW from SOURCE to DESTINATION carrying its whole occurrence: its
marks and whether it floats. When DESTINATION already holds WINDOW, only detach
from SOURCE; that occurrence keeps its own layer and marks. A floating
occurrence enters DESTINATION's floating list with the source's marks, a tile
enters its tree through ENTRY-POSITION and takes the source's marks; either
leaves SOURCE only after the arrival returns. Every check runs before either
cell changes: the same context twice, an unattachable window and one SOURCE
does not hold all change nothing, the last two with a refusal. A failed arrival
leaves WINDOW in SOURCE alone."
  (check-context-member wm destination)
  (check-context-member wm source)
  ;; DEC-104: attaching to and detaching from one context would remove WINDOW.
  (cond ((eq destination source))
        ((not (check-attachable wm window)))
        ((not (cell-holds-window-p (context-cell source) window))
         (refuse "orrery: ~A is not in the source context; nothing moved."
                 window))
        ((cell-holds-window-p (context-cell destination) window)
         (detach-from-context wm window source))
        (t
         ;; DEC-153: the new occurrence carries the source's marks; the
         ;; arrival leaves it unmarked.
         (let* ((source-cell (context-cell source))
                (destination-cell (context-cell destination))
                (float (floating-entry (cell-floating source-cell) window))
                (marks (child-marks (or float (tree-child (cell-tree source-cell)
                                                          window)))))
           (cond (float
                  (add-floating destination-cell (fresh-child float))
                  (window-arrived wm seat window destination))
                 (t
                  (attach-to-context wm seat window destination)
                  (edit-marks destination-cell window (constantly marks))))
           (detach-from-context wm window source)))))

(defun move-container-to-context (wm seat container destination source)
  "Move CONTAINER, a container of SOURCE's tree other than its root, and every
window in it to DESTINATION. Returns the windows that arrived there.

SEAT is the commanding seat, or NIL; only its focus history gains the arrivals,
and every seat loses its occurrences of the moved windows in SOURCE. Moving to
SOURCE itself, a container SOURCE does not hold below its root, and a container
holding a window that is not attachable all change nothing and return NIL, the
last with a refusal."
  (check-context-member wm destination)
  (check-context-member wm source)
  (let ((source-cell (context-cell source))
        (destination-cell (context-cell destination)))
    (when (and (not (eq destination source))
               (second (lineage (cell-tree source-cell) container)))
      (let ((windows (tree-windows container)))
        (when (every (lambda (window) (check-attachable wm window)) windows)
          (let* ((overlap (remove-if-not
                           (lambda (window)
                             (cell-holds-window-p destination-cell window))
                           windows))
                 (arriving (remove-if (lambda (window)
                                        (member window overlap :test #'eq))
                                      windows))
                 (ordered (recent-first arriving
                                        (seat-focus-history seat source-cell)))
                 (source-tree (edited-tree
                               source-cell
                               (lambda (tree)
                                 (tree-remove-windows tree windows))))
                 (destination-tree
                   (if arriving
                       (let ((position (entry-position destination
                                                       destination-cell seat)))
                         (edited-tree
                          destination-cell
                          (lambda (tree)
                            (tree-insert tree
                                         (tree-remove-windows container overlap)
                                         position))))
                       (cell-tree destination-cell))))
            (forget-cell-windows wm source-cell windows)
            (expect-departure source-cell windows)
            (store-edited-trees destination-cell destination-tree
                                source-cell source-tree)
            (when seat
              (dolist (window ordered)
                (remember-window seat destination-cell window)))
            (tidy-contexts wm)
            arriving))))))

(defun remove-context (wm context)
  "Remove CONTEXT from WM's list, orphan the windows only it held and warn with
their number. Refused for the last context of the sequence, which is always
blank. No client window is closed."
  (check-context-member wm context)
  (if (eq context (trailing-context wm))
      (refuse "orrery: the last context of the sequence cannot be removed.")
      (let* ((cell (context-cell context))
             (current-p (eq context (current-context wm)))
             ;; its own cell's windows that no other context holds
             (orphaned (count-if (lambda (window)
                                   (null (rest (window-contexts wm window))))
                                 (cell-windows cell))))
        (setf (wm-contexts wm) (remove context (wm-contexts wm) :test #'eq))
        (forget-occurrences wm (lambda (occurrence)
                                 (eq (occurrence-cell occurrence) cell)))
        (when current-p
          (enter-context wm (current-context wm)))
        (tidy-contexts wm)
        (when (plusp orphaned)
          (warn "orrery: a context was removed; ~D window~:P now in no context."
                orphaned)))))
