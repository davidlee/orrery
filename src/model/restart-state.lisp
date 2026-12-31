(in-package #:orrery.model)

;;;; The restart state's text half: the types the WM thread and a restore pass
;;;; between them, the plain data one domain, the encoder, the header reader and
;;;; the decoder. See design § The restart state. Pure: it names no window, cell
;;;; or file, and imports nothing above the model. The encoder runs on the saver
;;;; thread, so it reads no rule trait and never touches mutable WM state.

;;; Bounds and the format number

(defconstant +restart-state-format+ 14
  "The format number a restart-state header carries: 14 since a window holds the
size its client last reported. Every change to the saved shapes bumps it.")

(defun restart-format-readable-p (format)
  "True when the decoder reads a body of FORMAT: the one the encoder writes; 13,
whose every body is one of format 14 whose windows leave out their size; 12, whose
every body is one of format 13 whose contexts leave out their attributes; 11, whose
every body is one of format 12 with no saved rule in its params; 10, whose every
body is one of format 11 with no embed; 9, whose every body is one of format 10
whose contexts leave out their style; or 8, whose every body is one of format 9 that
floats no container."
  (<= 8 format +restart-state-format+))

(defconstant +monitors-format+ 15
  "The first format whose body names its monitors.")

(alexandria:define-constant +upgraded-monitor-id+ "m" :test #'equal
  :documentation "The id of the one monitor UPGRADED-BODY gives a body that names none,
and the monitor of an embed saved without one. Orrery has only ever minted ids of seven.")

(alexandria:define-constant +single-monitor-body-keys+ '(:contexts :windows :focus :pad)
  :test #'equal
  :documentation "The keys of a body that names no monitor.")

(alexandria:define-constant +context-keys+
  '(:id :role :ordinal :name :policy :visited :floats-shown :style :attributes)
  :test #'equal
  :documentation "The keys of a saved context's own fields, which every format has.")

(alexandria:define-constant +optional-context-keys+ '(:role :style :attributes)
  :test #'equal
  :documentation "Those of +CONTEXT-KEYS+ a saved context may leave out.")

(defconstant +restart-state-max-bytes+ (* 16 1024 1024)
  "The most bytes of text a restart-state file may hold: 16 MiB.")

(defconstant +restart-state-max-depth+ 64
  "The most containers a saved tree may nest; the root counts as one.")

(defun restart-state-fits-p (octets)
  "True when OCTETS, a count of bytes, is within what a restart-state file may
hold. The one size domain: the writer counts its text's UTF-8 octets with it,
and a reader the file's own size."
  (<= octets +restart-state-max-bytes+))

;;; Three shapes

(defstruct (cell-facts (:copier nil))
  "One context's cell for one monitor, in a snapshot or a saved state: the MONITOR's id,
NIL in a saved state whose file names none, the TREE and the FLOATING list, live in a
snapshot and as the file holds them in a saved state, and the cell's GUESTS and
DISPLACEMENT."
  (monitor nil :read-only t)
  (tree nil :read-only t)
  (floating nil :read-only t)
  (guests nil :read-only t)
  (displacement nil :read-only t))

(defstruct (monitor-facts (:copier nil))
  "A monitor's saved facts: its ID, NIL in a saved state whose file names none, the
DESCRIPTION river gives its display and the CONNECTOR it is or was last on, strings or
NIL, the id of the context it HELD or NIL, the id of its HOST monitor or NIL, and its
current PAD as the file holds it, (:id ID :shown BOOLEAN :keyboard BOOLEAN), :KEYBOARD
true when the primary seat's keyboard was in it, or NIL when no pad is current."
  (id nil :read-only t)
  (description nil :read-only t)
  (connector nil :read-only t)
  (held nil :read-only t)
  (host nil :read-only t)
  (pad nil :read-only t))

(defstruct (live-monitor (:include monitor-facts) (:copier nil))
  "A monitor in a snapshot: its saved facts, and for the feed only the RECT of the output
it is drawn on, or NIL, and CONNECTED-P, whether it has an output of its own."
  (rect nil :read-only t)
  (connected-p nil :read-only t))

(defstruct (context-facts (:copier nil))
  "Facts that mean the same in a snapshot and in a saved state: the context's
ID, its ROLE (:SEQUENCE, or :PINNED or :PAD outside the sequence), its ORDINAL,
NAME (a string or nil), new-window POLICY (nil or a NEW-WINDOW-POLICY),
VISITED-P, FLOATS-SHOWN-P (whether its floats are shown), STYLE-CHANGES (a plist
of its own values for +CONTEXT-STYLE-KEYS+), ATTRIBUTES (its extension record,
an alist sorted by key, never modified), LAST-MONITOR (the id of the monitor it was
last on, or NIL) and CELLS, a cell-facts for each monitor."
  (id nil :read-only t)
  (role :sequence :read-only t)
  (ordinal 1 :read-only t)
  (name nil :read-only t)
  (policy nil :read-only t)
  (visited-p nil :read-only t)
  (floats-shown-p t :read-only t)
  (style-changes nil :read-only t)
  (attributes nil :read-only t)
  (last-monitor nil :read-only t)
  (cells nil :read-only t))

(defstruct (window-facts (:copier nil))
  "One window's saved facts: river's IDENTIFIER, orrery's ID, the BOX it
remembers from its last float that went (a rect or nil), the WIDTH and HEIGHT its
client last reported, 0 until it reports one, its ATTRIBUTES record, and the
client's FULLSCREEN-REQUESTED-P and MAXIMIZE-REQUESTED-P."
  (identifier nil :read-only t)
  (id nil :read-only t)
  (box nil :read-only t)
  (width 0 :read-only t)
  (height 0 :read-only t)
  (attributes nil :read-only t)
  (fullscreen-requested-p nil :read-only t)
  (maximize-requested-p nil :read-only t))

(defstruct (snapshot (:copier nil))
  "The state of a running WM, as its thread holds it: what a state file keeps,
and facts only a running WM has. CONTEXTS, live-contexts most recently used
first; WINDOWS, ((window . live-window-facts) ...) keyed by EQ;
FOCUS, ((context-id monitor-id window) ...) most recent first; MONITORS, live-monitors
used last first;
KEYBOARD, NIL or the primary seat's keyboard plist (:window WINDOW-or-NIL
:context ID-or-NIL :layer BOOLEAN :locked BOOLEAN); KEYMAP, NIL or the primary
seat's active keymap (see KEYMAP-FACT); IDLENESS, NIL when unknown or whether the
primary seat has had no input for a while (:idle BOOLEAN :since TIME); RUN, NIL or
\(:started TIME :restored BOOLEAN :river-session STRING-or-NIL :config-loaded TIME-or-NIL);
and LINGERS, NIL or (:focus LINGER :context LINGER), since when the keyboard and
the current context hold (see NEXT-LINGER), and ACTOR, NIL or the one of
*ACTORS* whose act published it (see WINNING-ACTOR); the publish point stamps
the last two and SNAPSHOT-EQUAL compares neither."
  (contexts nil :read-only t)
  (windows nil :read-only t)
  (focus nil :read-only t)
  (monitors nil :read-only t)
  (keyboard nil :read-only t)
  (keymap nil :read-only t)
  (idleness nil :read-only t)
  (run nil :read-only t)
  (lingers nil :read-only t)
  (actor nil :read-only t))

(defun snapshot-with (snapshot &key (contexts (snapshot-contexts snapshot))
                                 (windows (snapshot-windows snapshot))
                                 (focus (snapshot-focus snapshot))
                                 (monitors (snapshot-monitors snapshot))
                                 (keyboard (snapshot-keyboard snapshot))
                                 (keymap (snapshot-keymap snapshot))
                                 (idleness (snapshot-idleness snapshot))
                                 (run (snapshot-run snapshot))
                                 (lingers (snapshot-lingers snapshot))
                                 (actor (snapshot-actor snapshot)))
  "A new snapshot like SNAPSHOT with the given parts replaced."
  (make-snapshot :contexts contexts :windows windows :focus focus
                 :monitors monitors :keyboard keyboard :keymap keymap :idleness idleness :run run
                 :lingers lingers
                 :actor actor))

(defstruct (live-context (:include context-facts) (:copier nil))
  "A context in a snapshot: its facts, its cells' trees and floating lists live.")

(defstruct (live-window-facts (:include window-facts) (:copier nil))
  "A window in a snapshot: its saved facts, the TITLE and APP-ID river last
sent, strings or NIL when river sent none, its client's PID or NIL,
PENDING-HOLD-P, true while it waits to be claimed, and the CLASSIFICATIONS and
CLASSIFICATION-SOURCES records of the latest derivation."
  (title nil :read-only t)
  (app-id nil :read-only t)
  (pid nil :read-only t)
  (pending-hold-p nil :read-only t)
  (classifications nil :read-only t)
  (classification-sources nil :read-only t))

(defun keyboard-fact (window context-id windows &key locked-p layer-focus)
  "The keyboard fact for WINDOW, focused in CONTEXT-ID, among WINDOWS, the
snapshot's alist keyed by EQ: (:window WINDOW-or-NIL :context CONTEXT-ID :layer
BOOLEAN :locked BOOLEAN). The first case that holds: LOCKED-P; LAYER-FOCUS
non-NIL; WINDOW is a key of WINDOWS; otherwise. LAYER-FOCUS is :EXCLUSIVE,
:NON-EXCLUSIVE or NIL, and LAYER is false while LOCKED-P."
  (flet ((fact (window layer locked)
           (list :window window :context context-id :layer layer :locked locked)))
    (cond (locked-p (fact nil nil t))
          (layer-focus (fact nil t nil))
          ((assoc window windows :test #'eq) (fact window nil nil))
          (t (fact nil nil nil)))))

(defstruct (saved-state (:copier nil))
  "The restart state as a file decodes to it: CONTEXTS, saved-contexts most
recently used first; WINDOWS, window-facts; FOCUS, most recent first,
\((context-id . identifier) ...) of a file that names no monitor and
\((context-id monitor-id identifier) ...) of one that does; and MONITORS, monitor-facts
used last first."
  (contexts nil :read-only t)
  (windows nil :read-only t)
  (focus nil :read-only t)
  (monitors nil :read-only t))

(defstruct (saved-context (:include context-facts) (:copier nil))
  "A context in a saved state: its facts, its cells' trees and floating lists still as the
file holds them.")

;;; One domain, two users: the plain data the encoder writes and the decoder
;;; accepts.

(defun finite-float-p (value)
  "True when VALUE is a float that is neither infinite nor a NaN."
  (and (floatp value)
       (not (sb-ext:float-infinity-p value))
       (not (sb-ext:float-nan-p value))))

(defun restart-datum-p (datum)
  "True when DATUM is plain restart-state data: a string, an integer, a ratio,
a finite float, a keyword, T, NIL, or a proper list of such."
  (cond ((stringp datum) t)
        ((rationalp datum) t)
        ((floatp datum) (finite-float-p datum))
        ((keywordp datum) t)
        ((null datum) t)
        ((eq datum t) t)
        ((alexandria:proper-list-p datum) (every #'restart-datum-p datum))
        (t nil)))

(defun saved-rule-param-p (value)
  "True when VALUE, a param's, is a saved rule: the dotted list (:rule PACKAGE-NAME .
SYMBOL-NAME), two strings. The dot tells it from plain data, whose lists are proper."
  (and (consp value)
       (eq :rule (car value))
       (consp (cdr value))
       (stringp (cadr value))
       (stringp (cddr value))))

(defun param-entry-p (key value)
  "True when a file may hold KEY and VALUE as a param: KEY a keyword and VALUE plain
data or a saved rule."
  (and (keywordp key)
       (or (restart-datum-p value) (saved-rule-param-p value))))

(defun boolean-p (value)
  "True when VALUE is T or NIL."
  (or (null value) (eq value t)))

(defun valid-id-p (id)
  "True when ID is a non-empty string over +ID-ALPHABET+, the minter's format."
  (and (stringp id)
       (plusp (length id))
       (every (lambda (character) (find character +id-alphabet+ :test #'char=))
              id)))

;;; Reading: a restricted readtable, so a file cannot build a structure, make a
;;; circular list, or run code.

(defun make-restart-readtable ()
  "A copy of the standard readtable in which #, quote, backquote and comma
signal a reader error rather than build a structure, a circular list or a
call."
  (let ((readtable (copy-readtable nil)))
    (dolist (character '(#\# #\' #\` #\,))
      (set-macro-character
       character
       (lambda (stream character)
         (error 'sb-int:simple-reader-error
                :stream stream
                :format-control
                "The restart state holds plain data only: ~S is refused."
                :format-arguments (list character)))
       nil
       readtable))
    readtable))

(defparameter *restart-readtable* (make-restart-readtable)
  "The readtable the codec reads with: the standard one, without #, quote,
backquote and comma.")

(defun read-restart-form (stream what)
  "One datum of the restart state read from STREAM: (values datum problem).
WHAT names the part, for the problem. Reads under standard IO syntax with the
KEYWORD package, no read-time evaluation and the restricted readtable; a reader
error or end of file is a problem, never a signal."
  (handler-case
      (with-standard-io-syntax
        (let ((*package* (find-package :keyword))
              (*read-eval* nil)
              (*readtable* *restart-readtable*))
          (let ((datum (read stream nil :eof)))
            (if (eq datum :eof)
                (values nil (format nil "the ~A is missing or truncated" what))
                (values datum nil)))))
    (error (condition)
      (values nil (format nil "the ~A is not plain data: ~A" what condition)))))

;;; Checking a read form: each checker answers a problem string or nil.

(defun fields-problem (form keys what &key optional)
  "A problem string when FORM is not a plist whose keys are KEYS or, unless
OPTIONAL, each and all present, each once and no other; nil when it is. An
OPTIONAL key may be left out, and is still refused when it is unknown or given
twice. WHAT names FORM in the problem."
  (cond ((not (alexandria:proper-list-p form))
         (format nil "the ~A is not a list" what))
        ((oddp (length form))
         (format nil "the ~A has a key with no value" what))
        (t (let* ((given (loop for (key) on form by #'cddr collect key))
                  ;; a tail, since the unknown key may be NIL
                  (unknown (member-if-not
                            (lambda (key) (member key keys :test #'eq))
                            given))
                  (missing (find-if-not
                            (lambda (key)
                              (or (member key given :test #'eq)
                                  (member key optional :test #'eq)))
                            keys)))
             (cond (unknown
                    (format nil "the ~A has an unknown key ~S" what (first unknown)))
                   (missing
                    (format nil "the ~A has no ~S" what missing))
                   ((/= (length given)
                        (length (remove-duplicates given :test #'eq)))
                    (format nil "the ~A gives a key twice" what)))))))

(defun box-problem (box)
  "A problem string when BOX is neither nil nor (x y width height) of four
rationals with a positive width and height; nil when it is."
  (cond ((null box) nil)
        ((not (alexandria:proper-list-p box)) "the box is not a list")
        ((/= 4 (length box)) "the box is not four numbers")
        ((notevery #'rationalp box) "the box has a part that is not a rational")
        ((not (plusp (third box))) "the box has no positive width")
        ((not (plusp (fourth box))) "the box has no positive height")))

(defun size-problem (size)
  "A problem string when SIZE is not (width height), two integers of 0 or more; nil
when it is."
  (unless (and (alexandria:proper-list-p size)
               (= 2 (length size))
               (every (lambda (extent) (typep extent 'unsigned-byte)) size))
    "a window's size is not two integers of 0 or more"))

(defun box-from-saved (box)
  "The rect of BOX, a well-formed saved box, or nil for nil."
  (and box (apply #'rect box)))

(defun rule-problem (rule)
  "A problem string when RULE is neither nil nor (package-name symbol-name),
two strings; nil when it is."
  (cond ((null rule) nil)
        ((not (alexandria:proper-list-p rule)) "the rule is not a list")
        ((/= 2 (length rule)) "the rule is not two strings")
        ((notevery #'stringp rule) "the rule has a part that is not a string")))

(defun params-entry-problem (rule-key entry)
  "A problem string when ENTRY, the params of the rule named RULE-KEY, holds a
key that is not a keyword or a value that is neither plain data nor a saved
rule; nil when it is."
  (loop for (key value) on entry by #'cddr
        unless (param-entry-p key value)
          return (format nil "the param ~S of ~A is not plain data"
                         key (param-name rule-key))))

(defun params-problem (params)
  "A problem string when PARAMS is not the params type (see PARAMS-P), or an
entry holds a key that is not a keyword or a value that is neither plain data
nor a saved rule; nil when it is. Plain data is not enough: (:master-stack
\(:left-max)) is plain data and reading it with GETF signals."
  (cond ((not (params-p params))
         "the params are not a plist of rule-keyed plists")
        (t (loop for (rule-key entry) on params by #'cddr
                 for problem = (params-entry-problem rule-key entry)
                 when problem return problem))))

(defun saved-container-p (item)
  "True when ITEM, a saved item, is a container: (:container id rule params children)."
  (and (consp item) (eq (first item) :container)))

(defun saved-embed-p (item)
  "True when ITEM, a saved item, is an embed: (:embed context-id) or (:embed context-id
monitor-id)."
  (and (consp item) (eq (first item) :embed)))

(defun saved-embed-monitor (embed)
  "The monitor id of EMBED, a well-formed saved embed: its own, or +UPGRADED-MONITOR-ID+
when it names none."
  (or (third embed) +upgraded-monitor-id+))

(defun embed-problem (embed)
  "A problem string when EMBED is neither (:embed context-id) nor (:embed context-id
monitor-id); nil when it is. The ids are references, so they are not checked against the
file's: what leads nowhere is dropped."
  (let ((names-monitor-p (and (alexandria:proper-list-p embed) (= 3 (length embed)))))
    (or (parts-problem embed (if names-monitor-p 3 2) "embed")
        (unless (valid-id-p (second embed))
          (format nil "the embedded context id ~S is not a minted id" (second embed)))
        (when (and names-monitor-p (not (valid-id-p (third embed))))
          (format nil "the embedded monitor id ~S is not a minted id" (third embed))))))

(defun item-problem (item ids depth)
  "A problem string when ITEM is neither a window identifier, :GONE, a saved embed, nor
a saved container at DEPTH; nil when it is. Container ids go into IDS."
  (cond ((stringp item) nil)
        ((eq item :gone) nil)
        ((saved-embed-p item) (embed-problem item))
        ((saved-container-p item) (saved-tree-problem item ids depth))
        (t "a tree item is neither a window, :gone, an embed nor a container")))

(defun saved-child (weight marks place item)
  "The saved form of a child: (weight marks place item). PLACE is the width of a tree
child, nil when it has none of its own, and the box of a floating entry."
  (list weight marks place item))

(defun saved-child-fields (child)
  "The fields of CHILD, a well-formed saved child: (values weight marks place item)."
  (values-list child))

(defun saved-child-item (child)
  "The saved item of CHILD, a well-formed saved child."
  (nth-value 3 (saved-child-fields child)))

(defun parts-problem (form count what)
  "A problem string when FORM is not a proper list of COUNT parts; nil when it
is. WHAT names FORM in the problem."
  (cond ((not (alexandria:proper-list-p form))
         (format nil "a ~A is not a list" what))
        ((/= count (length form))
         (format nil "a ~A is not ~R parts" what count))))

(defun weight-and-marks-problem (weight marks what)
  "A problem string when WEIGHT is not a positive rational or MARKS is not
marks; nil when it is. WHAT names the shape in the problem."
  (cond ((not (positive-rational-p weight))
         (format nil "a ~A has no positive rational weight" what))
        ((not (marks-p marks))
         (format nil "a ~A has bad marks" what))))

(defun child-problem (child ids depth)
  "A problem string when CHILD is not (weight marks width item); nil when it
is."
  (or (parts-problem child 4 "child")
      (multiple-value-bind (weight marks width item)
          (saved-child-fields child)
        (or (weight-and-marks-problem weight marks "child")
            (unless (or (null width) (positive-rational-p width))
              "a child's width is neither nil nor a positive rational")
            (item-problem item ids depth)))))

(defun children-problem (children ids depth)
  "A problem string when CHILDREN is not a list of well-formed children whose
items sit at DEPTH; nil when it is."
  (cond ((not (alexandria:proper-list-p children))
         "the children are not a list")
        (t (loop for child in children
                 for problem = (child-problem child ids depth)
                 when problem return problem))))

(defun saved-tree-problem (tree ids depth)
  "A problem string when TREE is not a saved tree at DEPTH, the root counting
as one, with every id registered in IDS; nil when it is."
  (cond ((not (alexandria:proper-list-p tree)) "the tree is not a list")
        ((> depth +restart-state-max-depth+)
         "the tree is nested deeper than the depth bound")
        ((or (/= 5 (length tree)) (not (eq (first tree) :container)))
         "the tree is not a container")
        (t (or (register-id (second tree) ids "container")
               (rule-problem (third tree))
               (params-problem (fourth tree))
               (children-problem (fifth tree) ids (1+ depth))))))

(defun floating-entry-problem (entry ids)
  "A problem string when ENTRY is not (weight marks box item), its item a window
identifier or a saved container, a tree of its own, with no embed; nil when it is.
Container ids go into IDS."
  (or (parts-problem entry 4 "floating entry")
      (multiple-value-bind (weight marks box item) (saved-child-fields entry)
        (cond ((weight-and-marks-problem weight marks "floating entry"))
              ((null box) "a floating entry has no box")
              ((box-problem box))
              ((eq item :gone) "a floating entry holds nothing")
              ((item-problem item ids 1))
              ((some #'saved-embed-p (saved-item-leaves item))
               "a floating entry holds an embed")))))

(defun floating-problem (floating ids)
  "A problem string when FLOATING is not a list of well-formed floating entries; nil
when it is. Container ids go into IDS."
  (cond ((not (alexandria:proper-list-p floating))
         "the floating list is not a list")
        (t (loop for entry in floating
                 for problem = (floating-entry-problem entry ids)
                 when problem return problem))))

(defun saved-container-children (item)
  "The saved children of ITEM, a saved item; nil when it is no container."
  (and (saved-container-p item) (fifth item)))

(defun saved-item-leaves (item)
  "The leaves of ITEM, a well-formed saved item: the identifiers and embeds it holds, in
depth-first order. :GONE is no leaf."
  (cond ((or (stringp item) (saved-embed-p item)) (list item))
        (t (loop for child in (saved-container-children item)
                 append (saved-item-leaves (saved-child-item child))))))

(defun layout-leaves (tree floating)
  "The leaves of TREE and then of FLOATING, both well formed and as a file holds them."
  (append (saved-item-leaves tree)
          (loop for entry in floating
                append (saved-item-leaves (saved-child-item entry)))))

(defun item-identifiers (item)
  "The identifier strings ITEM, a saved item, holds, in depth-first order."
  (remove-if-not #'stringp (saved-item-leaves item)))

(defun membership-problem (tree floating facts held)
  "A problem string when TREE or FLOATING, both well formed, breaks membership:
an identifier appears twice, or is already in HELD, or has no facts. FACTS maps an
identifier to its window-facts; HELD takes each identifier."
  (labels ((hold (identifier what)
             (let ((facts-of (gethash identifier facts)))
               (cond ((null facts-of)
                      (format nil "the ~A names ~S, which has no facts"
                              what identifier))
                     ((gethash identifier held)
                      (format nil "the ~A names ~S a second time"
                              what identifier))
                     (t (setf (gethash identifier held) t) nil))))
           (hold-all (identifiers what)
             (loop for identifier in identifiers
                   for problem = (hold identifier what)
                   when problem return problem)))
    (or (hold-all (item-identifiers tree) "tree")
        (hold-all (loop for entry in floating
                        append (item-identifiers (saved-child-item entry)))
                  "floating list"))))

(defun layout-problem (tree floating ids facts held)
  "A problem string when TREE and FLOATING, a cell's or a displacement's, are not a saved
tree and floating list whose container ids are new to IDS and whose windows are in FACTS and
new to HELD (MEMBERSHIP-PROBLEM); nil when they are."
  (or (saved-tree-problem tree ids 1)
      (floating-problem floating ids)
      (membership-problem tree floating facts held)))

(defun register-id (id ids what)
  "ID registered in IDS, the ids the file has used; a problem string when ID is
not a minted id or is already in IDS, else nil. WHAT names the kind of thing,
for the problem."
  (cond ((not (valid-id-p id))
         (format nil "the ~A id ~S is not a minted id" what id))
        ((gethash id ids)
         (format nil "the id ~S appears twice, here on a ~A" id what))
        (t (setf (gethash id ids) t) nil)))

;;; Decoding the body's parts

(defun saved-window (form ids)
  "The window-facts FORM describes, its id registered in IDS:
\(values facts problem). A window without a size reads as one whose client has
reported none."
  (let ((problem
          (fields-problem form
                          '(:identifier :id :box :size :attributes
                            :fullscreen-requested :maximize-requested)
                          "window"
                          :optional '(:size))))
    (if problem
        (values nil problem)
        (let* ((identifier (getf form :identifier))
               (id (getf form :id))
               (box (getf form :box))
               (size (getf form :size '(0 0)))
               (attributes (getf form :attributes))
               (fullscreen (getf form :fullscreen-requested))
               (maximize (getf form :maximize-requested)))
          (setf problem
                (cond ((not (stringp identifier))
                       "a window identifier is not a string")
                      ((not (boolean-p fullscreen))
                       "a window's fullscreen flag is not a boolean")
                      ((not (boolean-p maximize))
                       "a window's maximize flag is not a boolean")
                      ((not (attribute-record-p attributes))
                       "a window's attributes are outside the grammar")
                      (t (or (box-problem box)
                             (size-problem size)
                             (register-id id ids "window")))))
          (if problem
              (values nil problem)
              (values (make-window-facts
                      :identifier identifier
                      :id id
                      :box (box-from-saved box)
                      :width (first size)
                      :height (second size)
                      :attributes attributes
                      :fullscreen-requested-p fullscreen
                      :maximize-requested-p maximize)
                      nil))))))

(defun decode-each (forms what decode)
  "DECODE, a function answering (values result problem), of each of FORMS, named WHAT in
the plural: (values results problem), stopping at the first problem."
  (if (not (alexandria:proper-list-p forms))
      (values nil (format nil "the ~A are not a list" what))
      (let ((results '()))
        (dolist (form forms (values (nreverse results) nil))
          (multiple-value-bind (result problem) (funcall decode form)
            (when problem (return (values nil problem)))
            (push result results))))))

(defun decode-windows (forms ids)
  "The window-facts of FORMS, and a table from identifier to facts:
\(values facts by-identifier problem). Every window id is registered in IDS."
  (let ((by-identifier (make-hash-table :test 'equal)))
    (multiple-value-bind (facts problem)
        (decode-each
         forms "windows"
         (lambda (form)
           (multiple-value-bind (one problem) (saved-window form ids)
             (cond (problem (values nil problem))
                   ((gethash (window-facts-identifier one) by-identifier)
                    (values nil (format nil "the window identifier ~S appears twice"
                                        (window-facts-identifier one))))
                   (t (setf (gethash (window-facts-identifier one) by-identifier) one)
                      (values one nil))))))
      (if problem
          (values nil nil problem)
          (values facts by-identifier nil)))))

(defun role-ordinal-problem (role ordinal)
  "A problem string when ORDINAL, a saved context's ordinal, is not the kind of
number ROLE's context has: positive for a :SEQUENCE context, non-negative for
any other, since an overlay has no place in the sequence; nil when it is."
  (cond ((eq role :sequence)
         (unless (and (integerp ordinal) (plusp ordinal))
           "a context ordinal is not a positive integer"))
        ((not (and (integerp ordinal) (not (minusp ordinal))))
         "a context ordinal is not a non-negative integer")))

(defun context-style-problem (changes)
  "A problem string when CHANGES, a saved context's, is not a plist of valid
values for some of +CONTEXT-STYLE-KEYS+; nil when it is."
  (or (fields-problem changes +context-style-keys+ "context style"
                      :optional +context-style-keys+)
      (handler-case (progn (apply #'make-style changes) nil)
        (error (condition) (format nil "a context style is invalid: ~A" condition)))))

(defun saved-context (form keys ids decode-rest)
  "The saved-context FORM describes, its id registered in IDS: (values context problem).
Its own fields are read here, and the others, under KEYS, by DECODE-REST, a function of FORM
and the role answering (values initargs problem). A context without a :ROLE is a :SEQUENCE
one, one without a :STYLE has no style of its own, and one without :ATTRIBUTES has an empty
extension record; a present record is sorted by key. No other field may be left out."
  (let ((problem (fields-problem form (append +context-keys+ keys) "context"
                                 :optional +optional-context-keys+)))
    (if problem
        (values nil problem)
        (let* ((id (getf form :id))
               (role (getf form :role :sequence))
               (ordinal (getf form :ordinal))
               (name (getf form :name))
               (policy (getf form :policy))
               (visited (getf form :visited))
               (floats-shown (getf form :floats-shown))
               (style-changes (getf form :style))
               (attributes (getf form :attributes)))
          (setf problem
                (cond ((not (keywordp role))
                       "a context role is not a keyword")
                      ((role-ordinal-problem role ordinal))
                      ((not (or (null name) (stringp name)))
                       "a context name is neither a string nor nil")
                      ((not (or (null policy)
                                (typep policy 'new-window-policy)))
                       (format nil "the context policy ~S is not a window policy"
                               policy))
                      ((not (boolean-p visited))
                       "a context's visited flag is not a boolean")
                      ((not (boolean-p floats-shown))
                       "a context's floats-shown flag is not a boolean")
                      ((and (eq role :pad) (not floats-shown))
                       "a pad is saved with its floats hidden")
                      ((not (attribute-record-p attributes))
                       "a context's attributes are outside the grammar")
                      (t (or (context-style-problem style-changes)
                             (register-id id ids "context")))))
          (if problem
              (values nil problem)
              (multiple-value-bind (rest problem) (funcall decode-rest form role)
                (if problem
                    (values nil problem)
                    (values (apply #'make-saved-context
                                   :id id
                                   :role role
                                   :ordinal ordinal
                                   :name name
                                   :policy policy
                                   :visited-p visited
                                   :floats-shown-p floats-shown
                                   :style-changes style-changes
                                   :attributes (merge-attributes nil attributes)
                                   rest)
                            nil))))))))

(defun saved-contexts (forms keys ids decode-rest)
  "The saved-contexts FORMS describes: (values contexts problem). KEYS, IDS and
DECODE-REST are as for SAVED-CONTEXT. Ordinals are checked among :SEQUENCE contexts only,
since an overlay has no place in the sequence; ids and names stay unique across the whole
file."
  (let ((ordinals (make-hash-table :test 'eql))
        (names (make-hash-table :test 'equal)))
    (if (null forms)
        (values nil "the file holds no context")
        (decode-each
         forms "contexts"
         (lambda (form)
           (multiple-value-bind (context problem) (saved-context form keys ids decode-rest)
             (if problem
                 (values nil problem)
                 (let ((ordinal (saved-context-ordinal context))
                       (sequence-p (eq :sequence (saved-context-role context)))
                       (name (saved-context-name context)))
                   (cond ((and sequence-p (gethash ordinal ordinals))
                          (values nil (format nil "the context ordinal ~S appears twice"
                                              ordinal)))
                         ((and name (gethash name names))
                          (values nil (format nil "the context name ~S appears twice"
                                              name)))
                         (t (when sequence-p
                              (setf (gethash ordinal ordinals) t))
                            (when name
                              (setf (gethash name names) t))
                            (values context nil)))))))))))

(defun decode-windows-and-contexts (body keys ids decode-rest)
  "What both shapes of body decode alike, the windows and the contexts of BODY:
\(values windows contexts problem). KEYS and IDS are as for SAVED-CONTEXTS; DECODE-REST is
as for SAVED-CONTEXT, and is given the table from identifier to window-facts as well."
  (multiple-value-bind (windows facts problem) (decode-windows (getf body :windows) ids)
    (if problem
        (values nil nil problem)
        (multiple-value-bind (contexts problem)
            (saved-contexts (getf body :contexts) keys ids
                            (lambda (form role) (funcall decode-rest form role facts)))
          (if problem
              (values nil nil problem)
              (values windows contexts nil))))))

(defun saved-context-with (context &key (role (saved-context-role context))
                                     (ordinal (saved-context-ordinal context))
                                     (floats-shown-p (saved-context-floats-shown-p context))
                                     (last-monitor (context-facts-last-monitor context))
                                     (cells (saved-context-cells context)))
  "A new saved-context like CONTEXT with the given parts replaced."
  (make-saved-context :id (saved-context-id context)
                      :role role
                      :ordinal ordinal
                      :name (saved-context-name context)
                      :policy (saved-context-policy context)
                      :visited-p (saved-context-visited-p context)
                      :floats-shown-p floats-shown-p
                      :style-changes (saved-context-style-changes context)
                      :attributes (saved-context-attributes context)
                      :last-monitor last-monitor
                      :cells cells))

(defun partitioned-contexts (contexts)
  "CONTEXTS, saved-contexts in file order, split by role: (values sequence pin
pads notes). PIN is the first context of role :PINNED, wherever it sits in the
file, or NIL. PADS is every context of role :PAD whose NAME is a non-empty
string, in file order. A later :PINNED, a :PAD whose name is NIL or empty (a
pad is found only by its name, so a nameless one could never be reached), or a
context of any other role joins the end of the sequence with a fresh ordinal and
its floats shown, since it was hidden as an overlay and not as a context; NOTES
says so for each, naming its id. The genuine sequence contexts keep their
order and come first, then the demoted ones in file order. Does not touch
CONTEXTS."
  (let ((sequence '())
        (pin nil)
        (pads '())
        (demoted '())
        (notes '()))
    (flet ((demote (context control &rest arguments)
             (push context demoted)
             (push (format nil "the context ~A ~?; it joins the sequence"
                           (saved-context-id context) control arguments)
                   notes)))
      (dolist (context contexts)
        (let ((role (saved-context-role context))
              (name (saved-context-name context)))
          (cond ((eq role :sequence)
                 (push context sequence))
                ((and (eq role :pinned) (null pin))
                 (setf pin context))
                ((eq role :pinned)
                 (demote context "is a second pinned context"))
                ((and (eq role :pad) (stringp name) (plusp (length name)))
                 (push context pads))
                ((eq role :pad)
                 (demote context "is a pad with no name"))
                (t
                 (demote context "has the role ~S, unknown here" role))))))
    (let* ((sequence (nreverse sequence))
           (ordinal (reduce #'max sequence :key #'saved-context-ordinal
                            :initial-value 0)))
      (values (append sequence
                      (loop for context in (nreverse demoted)
                            collect (saved-context-with context
                                                        :role :sequence
                                                        :ordinal (incf ordinal)
                                                        :floats-shown-p t)))
              pin
              (nreverse pads)
              (nreverse notes)))))

(defun restored-pad (pad pads)
  "PAD, a saved state's, honoured against PADS, the saved-contexts restored as
pads: (values pad note). PAD itself when one of PADS has its id; else NIL, with a
note unless PAD is NIL."
  (let ((id (getf pad :id)))
    (cond ((null pad) (values nil nil))
          ((find id pads :key #'saved-context-id :test #'equal)
           (values pad nil))
          (t (values nil
                     (format nil "the current pad ~A is not a restored pad; ~
                                  no pad is current" id))))))

(defun focus-problem (focus)
  "A problem string when FOCUS is not a list of (context-id . identifier)
pairs of strings; nil when it is."
  (cond ((not (alexandria:proper-list-p focus))
         "the focus is not a list")
        (t (loop for entry in focus
                 unless (and (consp entry)
                             (stringp (car entry))
                             (stringp (cdr entry)))
                   return
                     "a focus entry is not a (context-id . identifier) pair"))))

(defun pad-problem (pad)
  "A problem string when PAD is neither NIL nor a current pad, (:id ID :shown
BOOLEAN :keyboard BOOLEAN); nil when it is. ID is a reference, so it is not
checked against the file's other ids: RESTORED-PAD settles what it names."
  (cond ((null pad) nil)
        ((fields-problem pad '(:id :shown :keyboard) "current pad"))
        ((not (valid-id-p (getf pad :id)))
         (format nil "the current pad id ~S is not a minted id" (getf pad :id)))
        ((not (boolean-p (getf pad :shown)))
         "the current pad's shown flag is not a boolean")
        ((not (boolean-p (getf pad :keyboard)))
         "the current pad's keyboard flag is not a boolean")))

;; The live readers read format 14, by DECODE-BODY-FORM; it goes when they and the writer
;; move to the format that names monitors (DECODE-MONITORS-BODY).
(defun decode-body-form (form)
  "The saved state FORM, a body as read, describes: (values saved-state
problem)."
  (let ((problem (or (fields-problem form +single-monitor-body-keys+ "body")
                     (focus-problem (getf form :focus))
                     (pad-problem (getf form :pad)))))
    (if problem
        (values nil problem)
        (let ((ids (make-hash-table :test 'equal)))
          (multiple-value-bind (windows contexts problem)
              (decode-windows-and-contexts
               form '(:tree :floating) ids
               (lambda (context role facts)
                 (declare (ignore role))
                 (let ((tree (getf context :tree))
                       (floating (getf context :floating)))
                   (values (list :cells (list (make-cell-facts :tree tree
                                                               :floating floating)))
                           (layout-problem tree floating ids facts
                                           (make-hash-table :test 'equal))))))
            (if problem
                (values nil problem)
                (make-saved-state :contexts contexts
                                  :windows windows
                                  :focus (getf form :focus)
                                  ;; the file names no monitor, and holds one's pad
                                  :monitors (list (make-monitor-facts
                                                   :pad (getf form :pad))))))))))

;;; The body that names its monitors, format +MONITORS-FORMAT+

(defun saved-monitor (form ids)
  "The monitor-facts FORM describes, its id registered in IDS: (values facts problem)."
  (let ((problem (fields-problem form '(:id :description :connector :held :host :pad)
                                 "monitor")))
    (if problem
        (values nil problem)
        (destructuring-bind (&key id description connector held host pad) form
          (setf problem
                (cond ((not (typep description '(or null string)))
                       "a monitor's description is neither a string nor nil")
                      ((not (typep connector '(or null string)))
                       "a monitor's connector is neither a string nor nil")
                      ((not (or (null held) (valid-id-p held)))
                       "a monitor's held context is neither nil nor a minted id")
                      ((not (or (null host) (valid-id-p host)))
                       "a monitor's host is neither nil nor a minted id")
                      (t (or (pad-problem pad)
                             (register-id id ids "monitor")))))
          (if problem
              (values nil problem)
              (values (make-monitor-facts :id id :description description
                                          :connector connector :held held :host host :pad pad)
                      nil))))))

(defun hosts-problem (monitors)
  "A problem string when a host among MONITORS, monitor-facts, is no monitor of them, or
their hosts go round; nil when every chain of hosts ends at a monitor with none."
  (let ((hosts (make-hash-table :test 'equal)))
    (dolist (monitor monitors)
      (setf (gethash (monitor-facts-id monitor) hosts) (monitor-facts-host monitor)))
    (or (loop for host being the hash-values of hosts
              when (and host (not (nth-value 1 (gethash host hosts))))
                return (format nil "the host ~S is no monitor of the file" host))
        ;; a chain that does not go round passes each monitor once at most
        (loop for monitor in monitors
              when (loop repeat (1+ (length monitors))
                         for id = (monitor-facts-id monitor) then (gethash id hosts)
                         always id)
                return "the monitors' hosts go round"))))

(defun saved-monitors (forms ids)
  "The monitor-facts of FORMS, their ids registered in IDS: (values monitors problem)."
  (multiple-value-bind (monitors problem)
      (decode-each forms "monitors" (lambda (form) (saved-monitor form ids)))
    (let ((problem (or problem
                       (if monitors
                           (hosts-problem monitors)
                           "the file holds no monitor"))))
      (if problem
          (values nil problem)
          (values monitors nil)))))

(defun guest-problem (guest)
  "A problem string when GUEST is not (item monitor-id ...), its item an identifier or a
saved embed and at least one monitor id after it; nil when it is."
  (cond ((not (alexandria:proper-list-p guest)) "a guest is not a list")
        ((not (and (rest guest) (every #'valid-id-p (rest guest))))
         "a guest is owed to no monitor, or to what is no minted id")
        ((stringp (first guest)) nil)
        ((saved-embed-p (first guest)) (embed-problem (first guest)))
        (t "a guest's item is neither a window identifier nor an embed")))

(defun guests-problem (guests)
  "A problem string when GUESTS is not a list of saved guests; nil when it is."
  (if (alexandria:proper-list-p guests)
      (some #'guest-problem guests)
      "the guests are not a list"))

(defun displacement-problem (displaced displaced-ids facts)
  "A problem string when DISPLACED is neither nil nor (:tree TREE :floating FLOATING), sound
by LAYOUT-PROBLEM with held windows of its own and container ids new to DISPLACED-IDS, which
every displacement of the body shares; nil when it is."
  (and displaced
       (or (fields-problem displaced '(:tree :floating) "displacement")
           (layout-problem (getf displaced :tree) (getf displaced :floating)
                           displaced-ids facts (make-hash-table :test 'equal)))))

(defun saved-cell (form monitors ids displaced-ids facts held)
  "The cell-facts FORM describes, for one of MONITORS: (values cell problem). Its containers
are registered in IDS, its displacement's in DISPLACED-IDS; its windows are in FACTS and new to
HELD."
  (let ((problem (fields-problem form '(:monitor :tree :floating :guests :displaced) "cell")))
    (if problem
        (values nil problem)
        (destructuring-bind (&key monitor tree floating guests displaced) form
          (let ((facts-of (find monitor monitors :key #'monitor-facts-id :test #'equal)))
            (setf problem
                  (cond ((null facts-of)
                         (format nil "a cell is for ~S, no monitor of the file" monitor))
                        ((layout-problem tree floating ids facts held))
                        ((and (monitor-facts-host facts-of) (layout-leaves tree floating))
                         "a cell of a monitor that has a host holds a window or an embed")
                        (t (or (guests-problem guests)
                               (displacement-problem displaced displaced-ids facts)))))
            (if problem
                (values nil problem)
                (values (make-cell-facts :monitor monitor :tree tree :floating floating
                                         :guests guests :displacement displaced)
                        nil)))))))

(defun saved-cells (forms role monitors ids displaced-ids facts)
  "The cell-facts of FORMS, exactly one for each of MONITORS, in a context of ROLE:
\(values cells problem). A window of the pins or of a pad is in one of its cells only."
  (let ((shared (and (member role '(:pinned :pad)) (make-hash-table :test 'equal)))
        (seen (make-hash-table :test 'equal)))
    (multiple-value-bind (cells problem)
        (decode-each
         forms "cells"
         (lambda (form)
           (multiple-value-bind (cell problem)
               (saved-cell form monitors ids displaced-ids facts
                           (or shared (make-hash-table :test 'equal)))
             (cond (problem (values nil problem))
                   ((gethash (cell-facts-monitor cell) seen)
                    (values nil (format nil "a context has two cells for the monitor ~S"
                                        (cell-facts-monitor cell))))
                   (t (setf (gethash (cell-facts-monitor cell) seen) t)
                      (values cell nil))))))
      (let ((problem (or problem
                         (loop for monitor in monitors
                               unless (gethash (monitor-facts-id monitor) seen)
                                 return (format nil "a context has no cell for the monitor ~S"
                                                (monitor-facts-id monitor))))))
        (if problem
            (values nil problem)
            (values cells nil))))))

(defun layout-container-ids (tree floating)
  "The ids of the containers of TREE and FLOATING, as a file holds them."
  (append (item-container-ids tree)
          (loop for entry in floating
                append (item-container-ids (saved-child-item entry)))))

(defun displacement-container-ids (cell)
  "The ids of the containers of the displacement of CELL, a saved state's; none without
one."
  (let ((displaced (cell-facts-displacement cell)))
    (and displaced
         (layout-container-ids (getf displaced :tree) (getf displaced :floating)))))

(defun displaced-ids-problem (contexts windows monitors)
  "A problem string when a container of a displacement in CONTEXTS has the id of a context,
of one of WINDOWS or of one of MONITORS; nil when none has. It may have a live container's."
  (let ((taken (make-hash-table :test 'equal)))
    (dolist (id (append (mapcar #'saved-context-id contexts)
                        (mapcar #'window-facts-id windows)
                        (mapcar #'monitor-facts-id monitors)))
      (setf (gethash id taken) t))
    (loop for context in contexts
          thereis (loop for cell in (saved-context-cells context)
                        thereis (loop for id in (displacement-container-ids cell)
                                      when (gethash id taken)
                                        return (format nil "the id ~S appears twice, here ~
on a displaced container" id))))))

(defun focus-triples-problem (focus)
  "A problem string when FOCUS is not a list of (context-id monitor-id identifier) lists of
strings; nil when it is."
  (cond ((not (alexandria:proper-list-p focus))
         "the focus is not a list")
        ((notevery (lambda (entry)
                     (and (alexandria:proper-list-p entry)
                          (= 3 (length entry))
                          (every #'stringp entry)))
                   focus)
         "a focus entry is not (context-id monitor-id identifier)")))

(defun monitor-form (monitor)
  "The saved form of MONITOR, monitor-facts."
  (list :id (monitor-facts-id monitor)
        :description (monitor-facts-description monitor)
        :connector (monitor-facts-connector monitor)
        :held (monitor-facts-held monitor)
        :host (monitor-facts-host monitor)
        :pad (monitor-facts-pad monitor)))

(defun cell-form (monitor-id layout guests displaced)
  "The saved form of a cell of the monitor of MONITOR-ID, LAYOUT its (:tree TREE :floating
FLOATING)."
  (append (list :monitor monitor-id) layout (list :guests guests :displaced displaced)))

(defun upgraded-context (context)
  "CONTEXT, a sound context of a body that names no monitor, as one of the upgraded body."
  (append (alexandria:remove-from-plist context :tree :floating)
          (list :last-monitor +upgraded-monitor-id+
                :cells (list (cell-form +upgraded-monitor-id+
                                        (list :tree (getf context :tree)
                                              :floating (getf context :floating))
                                        nil nil)))))

(defun upgraded-body (body)
  "BODY, one of a format under +MONITORS-FORMAT+ that names no monitor, in that format's
shape: (values new-body problem). What is rewritten is checked first, by the old rules: the
keys of the body and of each context, and that each focus entry is a pair. The one monitor,
+UPGRADED-MONITOR-ID+, has the pad and the focus entries; trees, floating lists, windows and
the pad go over unread, for the decoder to check. BODY is not changed."
  (let ((problem
          (or (fields-problem body +single-monitor-body-keys+ "body")
              (let ((contexts (getf body :contexts)))
                (if (alexandria:proper-list-p contexts)
                    (some (lambda (context)
                            (fields-problem context (append +context-keys+ '(:tree :floating))
                                            "context" :optional +optional-context-keys+))
                          contexts)
                    "the contexts are not a list"))
              (focus-problem (getf body :focus)))))
    (if problem
        (values nil problem)
        (values (list :monitors (list (monitor-form (make-monitor-facts
                                                     :id +upgraded-monitor-id+
                                                     :pad (getf body :pad))))
                      :contexts (mapcar #'upgraded-context (getf body :contexts))
                      :windows (getf body :windows)
                      :focus (loop for (context-id . identifier) in (getf body :focus)
                                   collect (list context-id +upgraded-monitor-id+
                                                 identifier)))
                nil))))

(defun decode-monitors-body (body format)
  "The saved state BODY, a body of FORMAT as read, describes, its monitors named:
\(values saved-state problem). A FORMAT under +MONITORS-FORMAT+ goes through UPGRADED-BODY
first. Every shape is checked once; one problem makes the whole body a problem."
  (multiple-value-bind (body problem)
      (if (< format +monitors-format+)
          (upgraded-body body)
          (values body nil))
    (let ((problem (or problem
                       (fields-problem body '(:monitors :contexts :windows :focus) "body")
                       (focus-triples-problem (getf body :focus))))
          (ids (make-hash-table :test 'equal))
          (displaced-ids (make-hash-table :test 'equal)))
      (if problem
          (values nil problem)
          (multiple-value-bind (monitors problem) (saved-monitors (getf body :monitors) ids)
            (if problem
                (values nil problem)
                (multiple-value-bind (windows contexts problem)
                    (decode-windows-and-contexts
                     body '(:last-monitor :cells) ids
                     (lambda (context role facts)
                       (let ((last-monitor (getf context :last-monitor)))
                         (if (or (null last-monitor) (valid-id-p last-monitor))
                             (multiple-value-bind (cells problem)
                                 (saved-cells (getf context :cells) role monitors
                                              ids displaced-ids facts)
                               (values (list :last-monitor last-monitor :cells cells) problem))
                             (values nil
                                     "a context's last monitor is neither nil nor a minted id")))))
                  (let ((problem (or problem
                                     (displaced-ids-problem contexts windows monitors))))
                    (if problem
                        (values nil problem)
                        (values (make-saved-state :contexts contexts
                                                  :windows windows
                                                  :focus (getf body :focus)
                                                  :monitors monitors)
                                nil))))))))))

(defun decode-restart-state (stream)
  "Read the body that follows the header from STREAM, under the same reading
environment as READ-RESTART-HEADER: a saved-state, or (values nil problem).
Every shape is checked once; one problem makes the whole file a problem, and
nothing is repaired."
  (multiple-value-bind (form problem) (read-restart-form stream "body")
    (if problem
        (values nil problem)
        (decode-body-form form))))

(defun item-container-ids (item)
  "The ids of the containers in ITEM, a saved item, its own first, depth first."
  (and (saved-container-p item)
       (cons (second item)
             (loop for child in (saved-container-children item)
                   append (item-container-ids (saved-child-item child))))))

(defun saved-state-ids (saved-state)
  "Every orrery id SAVED-STATE holds: its monitors', contexts', containers', displaced ones
included, and windows', in no particular order. Seeds the minter."
  (append
   (remove nil (mapcar #'monitor-facts-id (saved-state-monitors saved-state)))
   (mapcar #'saved-context-id (saved-state-contexts saved-state))
   (loop for context in (saved-state-contexts saved-state)
         append (loop for cell in (saved-context-cells context)
                      append (layout-container-ids (cell-facts-tree cell)
                                                   (cell-facts-floating cell))
                      append (displacement-container-ids cell)))
   (mapcar #'window-facts-id (saved-state-windows saved-state))))

(defun restored-minter (saved-state &key (generate (random-id-generator)))
  "A minter, as MAKE-MINTER makes with GENERATE, that never returns an id
SAVED-STATE holds, so no id made after a restore collides with a restored one.
SAVED-STATE may be NIL: nothing is restored."
  (make-minter :generate generate
               :issued (and saved-state (saved-state-ids saved-state))))

(deftype restart-state-fault ()
  "A condition that condemns a saved state when it escapes the state's read or
its restore's build: any serious condition but SBCL's interrupts, which say
that orrery was stopped, not that the file is bad."
  '(and serious-condition
        (not (or sb-sys:interactive-interrupt sb-ext:timeout))))

;;; The header

(defun restart-header-problem (form)
  "A problem string when FORM is not a restart-state header, else nil."
  (cond ((not (alexandria:proper-list-p form))
         "the header is not a list")
        ((not (eq (first form) :orrery-restart-state))
         "the file does not begin with a restart-state header")
        (t (or (fields-problem (rest form) '(:format :session) "header")
               (let ((format (getf (rest form) :format))
                     (session (getf (rest form) :session)))
                 (cond ((not (integerp format))
                        "the header's format is not an integer")
                       ((not (restart-datum-p session))
                        "the header's session is not plain data")))))))

(defun read-restart-header (stream)
  "Read the restart state's header from STREAM: (values format session), or
\(values nil nil problem). The format may be any integer; the session discards
a file whose format is not +RESTART-STATE-FORMAT+."
  (multiple-value-bind (form problem) (read-restart-form stream "header")
    (if problem
        (values nil nil problem)
        (let ((problem (restart-header-problem form)))
          (if problem
              (values nil nil problem)
              (values (getf (rest form) :format)
                      (getf (rest form) :session)))))))

;;; Encoding a snapshot: total, and it says what it leaves out

(defun saved-windows (snapshot)
  "SNAPSHOT's window entries less those pending a hold: the windows a state file
keeps. A held window is in no context, so nothing else in the file names it."
  (remove-if (lambda (entry) (live-window-facts-pending-hold-p (cdr entry)))
             (snapshot-windows snapshot)))

(defun window-facts-table (snapshot)
  "A table from each window of SNAPSHOT to its window-facts."
  (let ((table (make-hash-table :test 'eq)))
    (dolist (entry (snapshot-windows snapshot) table)
      (setf (gethash (car entry) table) (cdr entry)))))

(defun window-identifier (window facts)
  "WINDOW's identifier in FACTS, a table from window to window-facts, or nil
when it has no facts."
  (let ((facts-of (gethash window facts)))
    (and facts-of (window-facts-identifier facts-of))))

(defun param-name (key)
  "KEY's name for a note: its symbol name when it is a symbol, else its printed
form."
  (if (symbolp key) (symbol-name key) (princ-to-string key)))

(defun encode-rule (rule)
  "RULE as (package-name symbol-name), or nil with a note when it has no home
package: (values rule-form note). A nil RULE, the default, is nil with no note."
  (let ((package (and rule (symbol-package rule))))
    (cond (package (values (list (package-name package) (symbol-name rule)) nil))
          ((null rule) (values nil nil))
          (t (values nil
                     (format nil "the rule ~A has no home package; written as nil"
                             (param-name rule)))))))

(defun saved-param-value (value)
  "VALUE, a param's, as a file holds it: (values form savable-p). Plain data is
itself, and a symbol with a home package a saved rule (SAVED-RULE-PARAM-P)."
  (if (restart-datum-p value)
      (values value t)
      (let ((names (and (symbolp value) (encode-rule value))))
        (values (and names (apply #'list* :rule names))
                (and names t)))))

(defun encode-param-entry (rule-key entry)
  "ENTRY, the params of the rule named RULE-KEY, as a file holds them: (values
entry notes). A param whose key is no keyword, or whose value has no
SAVED-PARAM-VALUE, is left out and noted: it costs only itself, not the rest of
its rule's entry."
  (let ((kept '())
        (notes '()))
    (loop for (key value) on entry by #'cddr
          do (multiple-value-bind (form savable-p) (saved-param-value value)
               (if (and (keywordp key) savable-p)
                   (setf kept (nconc kept (list key form)))
                   (push (format nil "the param ~A of ~A is not plain data; left out"
                                 (param-name key) (param-name rule-key))
                         notes))))
    (values kept (nreverse notes))))

(defun encode-params (params)
  "PARAMS, every rule's entries, with every value that cannot be saved left out
and noted: (values kept notes). A top-level value that is not a plist is left
out whole; an entry is kept but for what ENCODE-PARAM-ENTRY leaves out."
  (let ((kept '())
        (notes '()))
    (loop for (key value) on params by #'cddr
          do (if (alexandria:proper-list-p value)
                 (multiple-value-bind (entry entry-notes)
                     (encode-param-entry key value)
                   (setf kept (nconc kept (list key entry)))
                   (mapc (lambda (note) (push note notes)) entry-notes))
                 (push (format nil
                               "the params of ~A are not plain data; left out"
                               (param-name key))
                       notes)))
    (values kept (nreverse notes))))

(defun leaf-namer (facts embed-form)
  "A function that names a leaf as a file holds it: EMBED-FORM of an embed, else the
identifier of the window in FACTS, a table from window to window-facts, or :GONE when it
has none."
  (lambda (leaf)
    (if (embed-p leaf)
        (funcall embed-form leaf)
        (or (window-identifier leaf facts) :gone))))

(defun encode-each (encode items)
  "ENCODE, a function answering (values form notes), of each of ITEMS: (values forms
notes), the notes joined."
  (let ((forms '())
        (notes '()))
    (dolist (item items)
      (multiple-value-bind (form item-notes) (funcall encode item)
        (push form forms)
        (setf notes (nconc notes item-notes))))
    (values (nreverse forms) notes)))

(defun encode-saved-item (item name)
  "ITEM, a window, an embed or a container, as a saved item: (values form notes). NAME
names a leaf (LEAF-NAMER)."
  (if (container-p item)
      (encode-tree item name)
      (values (funcall name item) '())))

(defun encode-children (children name place)
  "CHILDREN, a list of child, as saved children: (values forms notes). PLACE is a
function of a child answering its saved place (see SAVED-CHILD)."
  (encode-each (lambda (child)
                 (multiple-value-bind (item notes) (encode-saved-item (child-item child) name)
                   (values (saved-child (child-weight child) (child-marks child)
                                        (funcall place child) item)
                           notes)))
               children))

(defun encode-tree (tree name)
  "TREE, a container, as the saved form: (values form notes)."
  (multiple-value-bind (rule rule-note) (encode-rule (container-rule tree))
    (multiple-value-bind (params param-notes)
        (encode-params (container-params tree))
      (multiple-value-bind (children child-notes)
          (encode-children (container-children tree) name #'child-width)
        (values (list :container (container-id tree) rule params children)
                (if rule-note
                    (cons rule-note (nconc param-notes child-notes))
                    (nconc param-notes child-notes)))))))

(defun encode-box (box)
  "BOX, a rect or nil, as the saved (x y width height) or nil."
  (and box (list (rect-x box) (rect-y box) (rect-width box) (rect-height box))))

(defun encode-floating (floating name)
  "FLOATING, a list of child, as saved entries: (values forms notes), leaving out a
window that has no identifier and floats alone."
  (multiple-value-bind (forms notes)
      (encode-children floating name (lambda (child) (encode-box (child-box child))))
    (values (remove :gone forms :key #'saved-child-item) notes)))

(defun encode-layout (tree floating name)
  "TREE and FLOATING as a file holds them: (values (:tree TREE :floating FLOATING) notes)."
  (multiple-value-bind (tree-form notes) (encode-tree tree name)
    (multiple-value-bind (floating-forms floating-notes) (encode-floating floating name)
      (values (list :tree tree-form :floating floating-forms)
              (nconc notes floating-notes)))))

(defun encode-focus (focus facts entry)
  "FOCUS, ((context-id monitor-id window) ...), with each entry what ENTRY answers for
\(context-id monitor-id identifier), leaving out entries whose window has no facts."
  (loop for (context-id monitor-id window) in focus
        for identifier = (window-identifier window facts)
        when identifier
          collect (funcall entry context-id monitor-id identifier)))

(defun encode-window-facts (facts)
  "FACTS, a window-facts, as the saved window form."
  (list :identifier (window-facts-identifier facts)
        :id (window-facts-id facts)
        :box (encode-box (window-facts-box facts))
        :size (list (window-facts-width facts) (window-facts-height facts))
        :attributes (window-facts-attributes facts)
        :fullscreen-requested (window-facts-fullscreen-requested-p facts)
        :maximize-requested (window-facts-maximize-requested-p facts)))

(defun encode-windows (snapshot)
  "The saved window forms of SNAPSHOT's windows that a state file keeps (SAVED-WINDOWS)."
  (loop for entry in (saved-windows snapshot)
        collect (encode-window-facts (cdr entry))))

(defun encode-context-fields (context)
  "The saved form of CONTEXT's own fields, a live-context's, which every format writes."
  (list :id (live-context-id context)
        :role (live-context-role context)
        :ordinal (live-context-ordinal context)
        :name (live-context-name context)
        :policy (live-context-policy context)
        :visited (live-context-visited-p context)
        :floats-shown (live-context-floats-shown-p context)
        :style (live-context-style-changes context)
        :attributes (live-context-attributes context)))

;; Format 14 has a place for one cell of each context and for one pad, and names no
;; monitor. The guard below and the choice of one monitor's pad go with its writer.
(defun encode-context (context name)
  "CONTEXT, a live-context, as the saved context form of format 14: (values form notes).
Signals an error when it has a second cell, which this format would lose."
  (destructuring-bind (cell &rest others) (live-context-cells context)
    (when others
      (error "orrery: context ~A has a second cell, on another monitor, which restart format ~D cannot save."
             (live-context-id context) +restart-state-format+))
    (multiple-value-bind (layout notes)
        (encode-layout (cell-facts-tree cell) (cell-facts-floating cell) name)
      (values (append (encode-context-fields context) layout) notes))))

(defun single-monitor-body (snapshot)
  "The body of SNAPSHOT in format 14, which names no monitor: (values body notes)."
  (let* ((facts (window-facts-table snapshot))
         (name (leaf-namer facts (lambda (embed) (list :embed (embed-context-id embed))))))
    (multiple-value-bind (contexts notes)
        (encode-each (lambda (context) (encode-context context name))
                     (snapshot-contexts snapshot))
      (values (list :contexts contexts
                    :windows (encode-windows snapshot)
                    :focus (encode-focus (snapshot-focus snapshot) facts
                                         (lambda (context-id monitor-id identifier)
                                           (declare (ignore monitor-id))
                                           (cons context-id identifier)))
                    :pad (monitor-facts-pad (snapshot-focused-monitor snapshot)))
              notes))))

(defun print-restart-form (form stream)
  "Write FORM, a part of a restart state, to STREAM on its own line, under standard IO
syntax with *PACKAGE* the KEYWORD package and readable printing off, so that every string
writes as a plain string."
  (with-standard-io-syntax
    (let ((*package* (find-package :keyword))
          ;; A base string prints readably as #A(...), which the reader
          ;; refuses; the codec writes it as a plain string instead.
          (*print-readably* nil))
      (prin1 form stream)
      (terpri stream))))

(defun encode-restart-state (snapshot session stream)
  "Write the restart state of SNAPSHOT for SESSION to STREAM, the header and then the
body, each by PRINT-RESTART-FORM. Return the notes: one string per value left out.
Total: it does not prune or normalise the trees, and it reads no rule trait."
  (multiple-value-bind (body notes) (single-monitor-body snapshot)
    (print-restart-form (list :orrery-restart-state
                              :format +restart-state-format+
                              :session session)
                        stream)
    (print-restart-form body stream)
    notes))

(defun encode-guests (guests name)
  "GUESTS, a live cell's, as (item monitor-id ...) each, leaving out a window that has no
identifier."
  (loop for guest in guests
        for item = (funcall name (guest-leaf guest))
        unless (eq item :gone)
          collect (cons item (guest-owed-to guest))))

(defun encode-cell (cell name)
  "CELL, the cell-facts of a live cell, as a saved cell: (values form notes)."
  (let ((displacement (cell-facts-displacement cell)))
    (multiple-value-bind (layout notes)
        (encode-layout (cell-facts-tree cell) (cell-facts-floating cell) name)
      (multiple-value-bind (displaced displaced-notes)
          (if displacement
              (encode-layout (displacement-tree displacement)
                             (displacement-floating displacement)
                             name)
              (values nil nil))
        (values (cell-form (cell-facts-monitor cell) layout
                           (encode-guests (cell-facts-guests cell) name)
                           displaced)
                (nconc notes displaced-notes))))))

(defun monitors-body (snapshot)
  "The body of SNAPSHOT that names its monitors, format +MONITORS-FORMAT+: (values body
notes), a note for each value left out. It prints nothing."
  (let* ((facts (window-facts-table snapshot))
         (name (leaf-namer facts (lambda (embed)
                                   (list :embed (embed-context-id embed)
                                         (embed-monitor-id embed))))))
    (multiple-value-bind (contexts notes)
        (encode-each
         (lambda (context)
           (multiple-value-bind (cells notes)
               (encode-each (lambda (cell) (encode-cell cell name))
                            (live-context-cells context))
             (values (append (encode-context-fields context)
                             (list :last-monitor (context-facts-last-monitor context)
                                   :cells cells))
                     notes)))
         (snapshot-contexts snapshot))
      (values (list :monitors (mapcar #'monitor-form (snapshot-monitors snapshot))
                    :contexts contexts
                    :windows (encode-windows snapshot)
                    :focus (encode-focus (snapshot-focus snapshot) facts #'list))
              notes))))

;;; References that lead nowhere, dropped for a restore of a body that names monitors

(defun saved-leaf-equal-p (one other)
  "True when saved leaves ONE and OTHER are the same: one identifier, or two embeds of one
context and monitor."
  (if (saved-embed-p one)
      (and (saved-embed-p other)
           (equal (second one) (second other))
           (equal (saved-embed-monitor one) (saved-embed-monitor other)))
      (equal one other)))

(defun saved-item-with (item function)
  "ITEM, a saved item, with each embed in it what FUNCTION answers for it; its containers
are new."
  (cond ((saved-embed-p item) (funcall function item))
        ((saved-container-p item)
         (destructuring-bind (kind id rule params children) item
           (list kind id rule params
                 (mapcar (lambda (child)
                           (multiple-value-bind (weight marks place item)
                               (saved-child-fields child)
                             (saved-child weight marks place
                                          (saved-item-with item function))))
                         children))))
        (t item)))

(defun settled-cell (cell context-id context-ids monitor-ids)
  "CELL, a saved state's, of the context of CONTEXT-ID, without what leads nowhere among
CONTEXT-IDS and MONITOR-IDS: an embed becomes :GONE, which a rebuild drops; a guest loses the
monitors that are not there, and goes when none but the cell's own is left or the cell does
not hold its item."
  (flet ((known-p (id ids) (member id ids :test #'equal))
         (mine-p (id) (equal id (cell-facts-monitor cell))))
    (let* ((embedded (lambda (embed)
                       (if (and (known-p (second embed) context-ids)
                                (not (equal (second embed) context-id))
                                (known-p (saved-embed-monitor embed) monitor-ids))
                           embed
                           :gone)))
           (tree (saved-item-with (cell-facts-tree cell) embedded))
           (leaves (layout-leaves tree (cell-facts-floating cell)))
           (displaced (cell-facts-displacement cell)))
      (make-cell-facts
       :monitor (cell-facts-monitor cell)
       :tree tree
       :floating (cell-facts-floating cell)
       :guests (loop for (item . ids) in (cell-facts-guests cell)
                     for known = (remove-if-not (lambda (id) (known-p id monitor-ids)) ids)
                     when (and (notevery #'mine-p known)
                               (member item leaves :test #'saved-leaf-equal-p))
                       collect (cons item known))
       :displacement (and displaced
                          (list :tree (saved-item-with (getf displaced :tree) embedded)
                                :floating (getf displaced :floating)))))))

(defun settled-references (saved)
  "SAVED, a saved state that names its monitors, without the references that lead nowhere,
each costing only itself: (values saved-state notes). A hold of no context of the sequence,
as PARTITIONED-CONTEXTS leaves it, a last monitor or focus entry whose context or monitor is
not there, what SETTLED-CELL drops, and a pad that RESTORED-PAD does not honour, whose note is
the only one. SAVED is not changed."
  (multiple-value-bind (sequence pin pads) (partitioned-contexts (saved-state-contexts saved))
    (declare (ignore pin))
    (let ((context-ids (mapcar #'saved-context-id (saved-state-contexts saved)))
          (sequence-ids (mapcar #'saved-context-id sequence))
          (monitor-ids (mapcar #'monitor-facts-id (saved-state-monitors saved)))
          (notes '()))
      (flet ((known (id ids) (and (member id ids :test #'equal) id)))
        (values
         (make-saved-state
          :contexts (mapcar (lambda (context)
                              (saved-context-with
                               context
                               :last-monitor (known (context-facts-last-monitor context)
                                                    monitor-ids)
                               :cells (mapcar (lambda (cell)
                                                (settled-cell cell (saved-context-id context)
                                                              context-ids monitor-ids))
                                              (saved-context-cells context))))
                            (saved-state-contexts saved))
          :windows (saved-state-windows saved)
          :focus (remove-if-not (lambda (entry)
                                  (and (known (first entry) context-ids)
                                       (known (second entry) monitor-ids)))
                                (saved-state-focus saved))
          :monitors (mapcar (lambda (monitor)
                              (multiple-value-bind (pad note)
                                  (restored-pad (monitor-facts-pad monitor) pads)
                                (when note (push note notes))
                                (make-monitor-facts
                                 :id (monitor-facts-id monitor)
                                 :description (monitor-facts-description monitor)
                                 :connector (monitor-facts-connector monitor)
                                 :held (known (monitor-facts-held monitor) sequence-ids)
                                 :host (monitor-facts-host monitor)
                                 :pad pad)))
                            (saved-state-monitors saved)))
         (nreverse notes))))))

;;; Rebuilding a saved state's trees, at restore, through the caller's
;;; resolvers: a saved rule and a saved identifier mean something only once the
;;; init file has loaded and river's windows are known.

(defun rule-from-saved (saved-rule container-id resolve-rule nested-p)
  "The rule CONTAINER-ID's SAVED-RULE names, resolved by RESOLVE-RULE:
\(values rule note changed-p). SAVED-RULE is (package-name symbol-name), or nil
for a rule the encoder could not name. A rule that does not resolve, and a nil
one, take the default rule, which RESOLVE-RULE answers with no names, or below a
root (NESTED-P) its NESTABLE-RULE; each adds a note naming the container and the
rule it takes, and reports a change."
  (let ((rule (and saved-rule
                   (funcall resolve-rule (first saved-rule)
                            (second saved-rule)))))
    (if rule
        (values rule nil nil)
        (let* ((default (funcall resolve-rule nil nil))
               (taken (if nested-p (nestable-rule default) default)))
          (values taken
                  (format nil "the container ~A ~:[was saved without a named ~
rule~;names the rule ~:*~{~A:~A~}, which does not resolve~]; it takes the ~
rule ~A"
                          container-id saved-rule (param-name taken))
                  t)))))

(defun params-from-saved (saved-params resolve-rule)
  "SAVED-PARAMS, every rule's entries as a file holds them, with each saved rule the
symbol RESOLVE-RULE answers for its names: (values params notes). A param whose rule
does not resolve is left out, with a note."
  (let ((notes '()))
    (flet ((entry-from-saved (rule-key entry)
             (loop for (key value) on entry by #'cddr
                   for rule = (and (saved-rule-param-p value)
                                   (funcall resolve-rule (cadr value) (cddr value)))
                   if (or rule (not (saved-rule-param-p value)))
                     append (list key (or rule value))
                   else
                     do (push (format nil "the param ~A of ~A names the rule ~A:~A, ~
which does not resolve; left out"
                                      (param-name key) (param-name rule-key)
                                      (cadr value) (cddr value))
                              notes))))
      (let ((params (loop for (rule-key entry) on saved-params by #'cddr
                          append (list rule-key (entry-from-saved rule-key entry)))))
        (values params (nreverse notes))))))

(defun item-from-saved (item resolve-rule resolve-window embed-monitor)
  "What ITEM, a saved item, describes: (values item notes changed-p). Nil for a window
that resolves to nothing and for :gone: a closed window is dropped, which is a change
but is not noted. An embed is rebuilt whether or not its home is there."
  (cond ((saved-container-p item)
         (tree-from-saved item resolve-rule resolve-window
                          :nested-p t :embed-monitor embed-monitor))
        ((saved-embed-p item) (values (embed (second item) embed-monitor) '() nil))
        (t (let ((window (and (stringp item) (funcall resolve-window item))))
             (values window '() (null window))))))

(defun children-from-saved (saved-children make-child resolve-rule resolve-window
                            &optional embed-monitor)
  "The children SAVED-CHILDREN describe, less those whose item is gone: (values children
notes changed-p). MAKE-CHILD makes each, a function of (item weight marks place)."
  (let ((children '())
        (notes '())
        (changed-p nil))
    (dolist (saved-child saved-children)
      (multiple-value-bind (weight marks place saved-item) (saved-child-fields saved-child)
        (multiple-value-bind (item item-notes item-changed-p)
            (item-from-saved saved-item resolve-rule resolve-window embed-monitor)
          (when item
            (push (funcall make-child item weight marks place) children))
          (setf notes (nconc notes item-notes)
                changed-p (or changed-p item-changed-p)))))
    (values (nreverse children) notes changed-p)))

(defun tree-from-saved (saved-tree resolve-rule resolve-window &key nested-p embed-monitor)
  "SAVED-TREE, a saved container form, rebuilt: (values container notes
changed-p). RESOLVE-RULE is a function of (package-name symbol-name) answering
a rule, and of (nil nil) the default; RESOLVE-WINDOW a function of an
identifier answering a window or nil. Containers keep their saved ids, params
and child weights, marks, widths and order; leaves that resolve to no window and
:gone leaves are dropped, a container whose rule does not resolve takes the
default rule (RULE-FROM-SAVED; NESTED-P says SAVED-TREE is below a root), and a
param whose saved rule does not is left out (PARAMS-FROM-SAVED). Each drop and
fallback sets CHANGED-P, and every one but a leaf's adds a note. It never
normalises: the caller does, once, when CHANGED-P. EMBED-MONITOR is the monitor id every
embed is given."
  (destructuring-bind (id saved-rule saved-params saved-children) (rest saved-tree)
    (multiple-value-bind (rule rule-note rule-changed-p)
        (rule-from-saved saved-rule id resolve-rule nested-p)
      (multiple-value-bind (params param-notes)
          (params-from-saved saved-params resolve-rule)
        (multiple-value-bind (children notes children-changed-p)
            (children-from-saved saved-children #'child resolve-rule resolve-window
                                 embed-monitor)
          (values (container rule :id id :params params :children children)
                  (append (and rule-note (list rule-note)) param-notes notes)
                  (or rule-changed-p (and param-notes t) children-changed-p)))))))

(defun floating-from-saved (saved-entries resolve-rule resolve-window)
  "The floating list SAVED-ENTRIES, ((weight marks box item) ...), describes: (values
children notes changed-p), as for the children of TREE-FROM-SAVED. An entry whose window
is gone is dropped. A container is as its rebuild left it, for SETTLED-ENTRY to settle."
  (children-from-saved saved-entries
                       (lambda (item weight marks box)
                         (child item weight marks nil (box-from-saved box)))
                       resolve-rule resolve-window))

;;; Comparing snapshots: SAME-SAVED-STATE-P is what the saver checks, and
;;; SNAPSHOT-EQUAL adds what only the publish point checks: the live facts and
;;; the windows the file leaves out. Trees, floating lists and windows compare
;;; with EQ, since sharing is how the saver knows nothing changed; facts compare
;;; by value.

(defun pairwise-equal-p (test left right)
  "True when lists LEFT and RIGHT have the same length and TEST holds for each
pair of elements in the same position."
  (and (= (length left) (length right))
       (every test left right)))

(defun box-equal-p (left right)
  "True when boxes LEFT and RIGHT, rects or nil, hold the same numbers: a rect
compares by slot, EQUAL on a structure being EQ."
  (or (eq left right)
      (and left right
           (eql (rect-x left) (rect-x right))
           (eql (rect-y left) (rect-y right))
           (eql (rect-width left) (rect-width right))
           (eql (rect-height left) (rect-height right)))))

(defun context-facts-equal-p (left right)
  "True when contexts LEFT and RIGHT, live or saved, share every fact by value:
id, role, ordinal, name, policy, visited-p, floats-shown-p, style-changes,
attributes and last monitor, strings compared case-sensitively."
  (and (equal (context-facts-id left) (context-facts-id right))
       (eq (context-facts-role left) (context-facts-role right))
       (eql (context-facts-ordinal left) (context-facts-ordinal right))
       (equal (context-facts-name left) (context-facts-name right))
       (eq (context-facts-policy left) (context-facts-policy right))
       (eql (context-facts-visited-p left) (context-facts-visited-p right))
       (eql (context-facts-floats-shown-p left)
            (context-facts-floats-shown-p right))
       (equal (context-facts-style-changes left)
              (context-facts-style-changes right))
       (equal (context-facts-attributes left)
              (context-facts-attributes right))
       (equal (context-facts-last-monitor left)
              (context-facts-last-monitor right))))

(defun cell-facts-equal-p (left right)
  "True when cell-facts LEFT and RIGHT of live cells are for the same monitor, by its id,
and hold the same tree, floating list, guests and displacement by EQ."
  (and (equal (cell-facts-monitor left) (cell-facts-monitor right))
       (eq (cell-facts-tree left) (cell-facts-tree right))
       (eq (cell-facts-floating left) (cell-facts-floating right))
       (eq (cell-facts-guests left) (cell-facts-guests right))
       (eq (cell-facts-displacement left) (cell-facts-displacement right))))

(defun monitor-facts-equal-p (left right)
  "True when monitor-facts LEFT and RIGHT share every saved fact by value, strings compared
case-sensitively. A live-monitor's rect and connection are not saved (MONITOR-LIVE-EQUAL-P)."
  (and (equal (monitor-facts-id left) (monitor-facts-id right))
       (equal (monitor-facts-description left) (monitor-facts-description right))
       (equal (monitor-facts-connector left) (monitor-facts-connector right))
       (equal (monitor-facts-held left) (monitor-facts-held right))
       (equal (monitor-facts-host left) (monitor-facts-host right))
       (equal (monitor-facts-pad left) (monitor-facts-pad right))))

(defun monitor-live-equal-p (left right)
  "True when live-monitors LEFT and RIGHT agree on what only the feed holds: the rect, by
its numbers, and the connection."
  (and (box-equal-p (live-monitor-rect left) (live-monitor-rect right))
       (eq (live-monitor-connected-p left) (live-monitor-connected-p right))))

(defun live-context-equal-p (left right)
  "True when live-contexts LEFT and RIGHT have the same facts, and their cells, in order,
are CELL-FACTS-EQUAL-P."
  (and (context-facts-equal-p left right)
       (pairwise-equal-p #'cell-facts-equal-p
                         (live-context-cells left) (live-context-cells right))))

(defun window-facts-equal-p (left right)
  "True when window-facts LEFT and RIGHT agree on every fact by value: the
identifier and id as strings, the box by rect value, the size, the
attributes by EQUAL and both request flags."
  (and (equal (window-facts-identifier left) (window-facts-identifier right))
       (equal (window-facts-id left) (window-facts-id right))
       (box-equal-p (window-facts-box left) (window-facts-box right))
       (eql (window-facts-width left) (window-facts-width right))
       (eql (window-facts-height left) (window-facts-height right))
       (equal (window-facts-attributes left) (window-facts-attributes right))
       (eql (window-facts-fullscreen-requested-p left)
            (window-facts-fullscreen-requested-p right))
       (eql (window-facts-maximize-requested-p left)
            (window-facts-maximize-requested-p right))))

(defun window-entry-equal-p (one other)
  "True when window entries ONE and OTHER, (window . window-facts), hold the
same window by EQ with equal facts."
  (and (eq (car one) (car other))
       (window-facts-equal-p (cdr one) (cdr other))))

(defun focus-entry-equal-p (one other)
  "True when focus entries ONE and OTHER, (context-id monitor-id window), name the same
context and monitor by value and the same window by EQ. The focus list itself is new in
every snapshot, so it is compared entry by entry, never with EQ."
  (destructuring-bind ((context monitor window) (other-context other-monitor other-window))
      (list one other)
    (and (equal context other-context)
         (equal monitor other-monitor)
         (eq window other-window))))

(defun same-saved-state-p (left right)
  "True when snapshots LEFT and RIGHT agree on everything a state file is to hold: the same
contexts in the same order, each with its facts by value and its cells
\(CELL-FACTS-EQUAL-P); the same SAVED-WINDOWS in the same order, each by EQ with
facts by value; the same focus entries in the same order; the same monitors in the
same order, each with its saved facts by value. Strings compare case-sensitively."
  (and (pairwise-equal-p #'live-context-equal-p
                        (snapshot-contexts left) (snapshot-contexts right))
       (pairwise-equal-p #'window-entry-equal-p
                        (saved-windows left) (saved-windows right))
       (pairwise-equal-p #'focus-entry-equal-p
                        (snapshot-focus left) (snapshot-focus right))
       (pairwise-equal-p #'monitor-facts-equal-p
                        (snapshot-monitors left) (snapshot-monitors right))))

(defun window-entry-live-equal-p (one other)
  "True when window entries ONE and OTHER, (window . live-window-facts), are
WINDOW-ENTRY-EQUAL-P and agree on the live facts: title and app id, strings
compared case-sensitively, whether the window is pending a hold, and its
classifications and their sources."
  (let ((left (cdr one))
        (right (cdr other)))
    (and (window-entry-equal-p one other)
         (equal (live-window-facts-title left) (live-window-facts-title right))
         (equal (live-window-facts-app-id left)
                (live-window-facts-app-id right))
         (eql (live-window-facts-pending-hold-p left)
              (live-window-facts-pending-hold-p right))
         (equal (live-window-facts-classifications left)
                (live-window-facts-classifications right))
         (equal (live-window-facts-classification-sources left)
                (live-window-facts-classification-sources right)))))

(defun snapshot-equal (left right)
  "True when snapshots LEFT and RIGHT are the same saved state and hold the
same windows, held ones included, in the same order with the same facts, saved
and live, the same monitors' rects and connections, and the same keyboard, keymap,
idleness and run, plists compared with EQUAL.
Strings compare case-sensitively."
  (and (same-saved-state-p left right)
       (pairwise-equal-p #'monitor-live-equal-p
                         (snapshot-monitors left) (snapshot-monitors right))
       (pairwise-equal-p #'window-entry-live-equal-p
                        (snapshot-windows left) (snapshot-windows right))
       (equal (snapshot-keyboard left) (snapshot-keyboard right))
       (equal (snapshot-keymap left) (snapshot-keymap right))
       (equal (snapshot-idleness left) (snapshot-idleness right))
       (equal (snapshot-run left) (snapshot-run right))))
