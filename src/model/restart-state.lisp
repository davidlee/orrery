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
an alist sorted by key, never modified) and CELLS, a cell-facts for each monitor."
  (id nil :read-only t)
  (role :sequence :read-only t)
  (ordinal 1 :read-only t)
  (name nil :read-only t)
  (policy nil :read-only t)
  (visited-p nil :read-only t)
  (floats-shown-p t :read-only t)
  (style-changes nil :read-only t)
  (attributes nil :read-only t)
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
FOCUS, ((context-id . window) ...) most recent first; MONITORS, live-monitors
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
recently used first; WINDOWS, window-facts; FOCUS,
\((context-id . identifier) ...) most recent first; and MONITORS, monitor-facts used
last first."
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
                  (unknown (find-if-not
                            (lambda (key) (member key keys :test #'eq))
                            given))
                  (missing (find-if-not
                            (lambda (key)
                              (or (member key given :test #'eq)
                                  (member key optional :test #'eq)))
                            keys)))
             (cond (unknown
                    (format nil "the ~A has an unknown key ~S" what unknown))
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
  "True when ITEM, a saved item, is an embed: (:embed context-id)."
  (and (consp item) (eq (first item) :embed)))

(defun embed-problem (embed)
  "A problem string when EMBED is not (:embed context-id); nil when it is. The id is a
reference, so it is not checked against the file's: a restore drops an embed whose home
is gone."
  (or (parts-problem embed 2 "embed")
      (unless (valid-id-p (second embed))
        (format nil "the embedded context id ~S is not a minted id" (second embed)))))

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
              ((holds-saved-embed-p item) "a floating entry holds an embed")))))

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

(defun holds-saved-embed-p (item)
  "True when ITEM, a well-formed saved item, is an embed or a container with one in it."
  (or (saved-embed-p item)
      (some (lambda (child) (holds-saved-embed-p (saved-child-item child)))
            (saved-container-children item))))

(defun item-identifiers (item)
  "The identifier strings ITEM, a saved item, holds, in depth-first order."
  (if (stringp item)
      (list item)
      (loop for child in (saved-container-children item)
            append (item-identifiers (saved-child-item child)))))

(defun membership-problem (tree floating facts)
  "A problem string when TREE or FLOATING, both well formed, breaks membership:
an identifier appears twice in this context, or has no facts. FACTS maps an
identifier to its window-facts."
  (let ((held (make-hash-table :test 'equal)))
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
                    "floating list")))))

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

(defun decode-windows (forms ids)
  "The window-facts of FORMS, and a table from identifier to facts:
\(values facts by-identifier problem). Every window id is registered in IDS."
  (if (not (alexandria:proper-list-p forms))
      (values nil nil "the windows are not a list")
      (let ((facts '())
            (by-identifier (make-hash-table :test 'equal))
            (problem nil))
        (loop for form in forms
              until problem
              do (multiple-value-bind (one one-problem) (saved-window form ids)
                   (if one-problem
                       (setf problem one-problem)
                       (let ((identifier (window-facts-identifier one)))
                         (if (gethash identifier by-identifier)
                             (setf problem
                                   (format nil
                                           "the window identifier ~S appears twice"
                                           identifier))
                             (progn
                               (setf (gethash identifier by-identifier) one)
                               (push one facts)))))))
        (if problem
            (values nil nil problem)
            (values (nreverse facts) by-identifier nil)))))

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

(defun saved-context (form facts ids)
  "The saved-context FORM describes, its id registered in IDS:
\(values context problem). FACTS maps window identifiers to their window-facts.
A context without a :ROLE is a :SEQUENCE one, one without a :STYLE has no
style of its own, and one without :ATTRIBUTES has an empty extension record; a
present record is sorted by key. No other field may be left out."
  (let ((problem
          (fields-problem form
                          '(:id :role :ordinal :name :policy :visited
                            :floats-shown :style :attributes :tree :floating)
                          "context"
                          :optional '(:role :style :attributes))))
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
               (attributes (getf form :attributes))
               (tree (getf form :tree))
               (floating (getf form :floating)))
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
                             (register-id id ids "context")
                             (saved-tree-problem tree ids 1)
                             (floating-problem floating ids)
                             (membership-problem tree floating facts)))))
          (if problem
              (values nil problem)
              (values (make-saved-context
                      :id id
                      :role role
                      :ordinal ordinal
                      :name name
                      :policy policy
                      :visited-p visited
                      :floats-shown-p floats-shown
                      :style-changes style-changes
                      :attributes (merge-attributes nil attributes)
                      :cells (list (make-cell-facts :tree tree
                                                    :floating floating)))
                      nil))))))

(defun saved-contexts (forms facts ids)
  "The saved-contexts FORMS describes: (values contexts problem). FACTS maps
window identifiers to window-facts; IDS holds the file's ids. Ordinals are
checked among :SEQUENCE contexts only, since an overlay has no place in the
sequence; ids and names stay unique across the whole file."
  (cond ((not (alexandria:proper-list-p forms))
         (values nil "the contexts are not a list"))
        ((null forms)
         (values nil "the file holds no context"))
        (t (let ((contexts '())
                 (ordinals (make-hash-table :test 'eql))
                 (names (make-hash-table :test 'equal))
                 (problem nil))
             (loop for form in forms
                   until problem
                   do (multiple-value-bind (context one-problem)
                          (saved-context form facts ids)
                        (if one-problem
                            (setf problem one-problem)
                            (let ((ordinal (saved-context-ordinal context))
                                  (sequence-p (eq :sequence
                                                  (saved-context-role context)))
                                  (name (saved-context-name context)))
                              (cond ((and sequence-p (gethash ordinal ordinals))
                                     (setf problem
                                           (format nil
                                                   "the context ordinal ~S appears twice"
                                                   ordinal)))
                                    ((and name (gethash name names))
                                     (setf problem
                                           (format nil
                                                   "the context name ~S appears twice"
                                                   name)))
                                    (t
                                     (when sequence-p
                                       (setf (gethash ordinal ordinals) t))
                                     (when name
                                       (setf (gethash name names) t))
                                     (push context contexts)))))))
             (if problem
                 (values nil problem)
                 (values (nreverse contexts) nil))))))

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
                            collect (make-saved-context
                                     :id (saved-context-id context)
                                     :role :sequence
                                     :ordinal (incf ordinal)
                                     :name (saved-context-name context)
                                     :policy (saved-context-policy context)
                                     :visited-p (saved-context-visited-p context)
                                     :floats-shown-p t
                                     :style-changes (saved-context-style-changes context)
                                     :attributes (saved-context-attributes context)
                                     :cells (saved-context-cells context))))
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

(defun decode-body-form (form)
  "The saved state FORM, a body as read, describes: (values saved-state
problem)."
  (let ((problem (or (fields-problem form '(:contexts :windows :focus :pad) "body")
                     (focus-problem (getf form :focus))
                     (pad-problem (getf form :pad)))))
    (if problem
        (values nil problem)
        (let ((ids (make-hash-table :test 'equal)))
          (multiple-value-bind (windows facts problem)
              (decode-windows (getf form :windows) ids)
            (if problem
                (values nil problem)
                (multiple-value-bind (contexts problem)
                    (saved-contexts (getf form :contexts) facts ids)
                  (if problem
                      (values nil problem)
                      (make-saved-state :contexts contexts
                                        :windows windows
                                        :focus (getf form :focus)
                                        ;; the file names no monitor, and
                                        ;; holds one's pad
                                        :monitors (list (make-monitor-facts
                                                         :pad (getf form :pad))))))))))))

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
  "Every orrery id SAVED-STATE holds: its contexts', containers' and windows',
in no particular order. Seeds the minter."
  (append
   (mapcar #'saved-context-id (saved-state-contexts saved-state))
   (loop for context in (saved-state-contexts saved-state)
         append (loop for cell in (saved-context-cells context)
                      append (item-container-ids (cell-facts-tree cell))
                      append (loop for entry in (cell-facts-floating cell)
                                   append (item-container-ids (saved-child-item entry)))))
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

(defun encode-saved-item (item facts)
  "ITEM, a window, an embed or a container, as a saved item: (values form notes). A
window without facts is written as :gone."
  (cond ((container-p item) (encode-tree item facts))
        ((embed-p item) (values (list :embed (embed-context-id item)) '()))
        (t (values (or (window-identifier item facts) :gone) '()))))

(defun encode-children (children facts place)
  "CHILDREN, a list of child, as saved children: (values forms notes). PLACE is a
function of a child answering its saved place (see SAVED-CHILD)."
  (let ((forms '())
        (notes '()))
    (dolist (child children)
      (multiple-value-bind (item item-notes) (encode-saved-item (child-item child) facts)
        (push (saved-child (child-weight child) (child-marks child)
                           (funcall place child) item)
              forms)
        (setf notes (nconc notes item-notes))))
    (values (nreverse forms) notes)))

(defun encode-tree (tree facts)
  "TREE, a container, as the saved form: (values form notes)."
  (multiple-value-bind (rule rule-note) (encode-rule (container-rule tree))
    (multiple-value-bind (params param-notes)
        (encode-params (container-params tree))
      (multiple-value-bind (children child-notes)
          (encode-children (container-children tree) facts #'child-width)
        (values (list :container (container-id tree) rule params children)
                (if rule-note
                    (cons rule-note (nconc param-notes child-notes))
                    (nconc param-notes child-notes)))))))

(defun encode-box (box)
  "BOX, a rect or nil, as the saved (x y width height) or nil."
  (and box (list (rect-x box) (rect-y box) (rect-width box) (rect-height box))))

(defun encode-floating (floating facts)
  "FLOATING, a list of child, as saved entries: (values forms notes), leaving out a
window that has no facts and floats alone."
  (multiple-value-bind (forms notes)
      (encode-children floating facts (lambda (child) (encode-box (child-box child))))
    (values (remove :gone forms :key #'saved-child-item) notes)))

(defun encode-focus (focus facts)
  "FOCUS, ((context-id . window) ...), as ((context-id . identifier) ...),
leaving out entries whose window has no facts."
  (loop for (context-id . window) in focus
        for identifier = (window-identifier window facts)
        when identifier
          collect (cons context-id identifier)))

(defun encode-window-facts (facts)
  "FACTS, a window-facts, as the saved window form."
  (list :identifier (window-facts-identifier facts)
        :id (window-facts-id facts)
        :box (encode-box (window-facts-box facts))
        :size (list (window-facts-width facts) (window-facts-height facts))
        :attributes (window-facts-attributes facts)
        :fullscreen-requested (window-facts-fullscreen-requested-p facts)
        :maximize-requested (window-facts-maximize-requested-p facts)))

;; Format 14 has a place for one cell of each context and for one pad, and names no
;; monitor. The guard below and the choice of one monitor's pad go with its writer.
(defun encode-context (context facts)
  "CONTEXT, a live-context, as the saved context form: (values form notes). Signals an
error when it has a second cell, which this format would lose."
  (destructuring-bind (cell &rest others) (live-context-cells context)
    (when others
      (error "orrery: context ~A has a second cell, on another monitor, which restart format ~D cannot save."
             (live-context-id context) +restart-state-format+))
    (multiple-value-bind (tree notes)
        (encode-tree (cell-facts-tree cell) facts)
      (multiple-value-bind (floating floating-notes)
          (encode-floating (cell-facts-floating cell) facts)
        (values (list :id (live-context-id context)
                      :role (live-context-role context)
                      :ordinal (live-context-ordinal context)
                      :name (live-context-name context)
                      :policy (live-context-policy context)
                      :visited (live-context-visited-p context)
                      :floats-shown (live-context-floats-shown-p context)
                      :style (live-context-style-changes context)
                      :attributes (live-context-attributes context)
                      :tree tree
                      :floating floating)
                (nconc notes floating-notes))))))

(defun encode-restart-state (snapshot session stream)
  "Write the restart state of SNAPSHOT for SESSION to STREAM, under standard IO
syntax with *PACKAGE* the KEYWORD package and readable printing off, so that
every string writes as a plain string. Return the notes: one string per value
left out. Total: it does not prune or normalise the trees, and it reads no rule
trait."
  (let ((facts (window-facts-table snapshot))
        (contexts '())
        (notes '()))
    (dolist (context (snapshot-contexts snapshot))
      (multiple-value-bind (form context-notes) (encode-context context facts)
        (push form contexts)
        (setf notes (nconc notes context-notes))))
    (with-standard-io-syntax
      (let ((*package* (find-package :keyword))
            ;; A base string prints readably as #A(...), which the reader
            ;; refuses; the codec writes it as a plain string instead.
            (*print-readably* nil))
        (prin1 (list :orrery-restart-state
                     :format +restart-state-format+
                     :session session)
               stream)
        (terpri stream)
        (prin1 (list :contexts (nreverse contexts)
                     :windows (loop for entry in (saved-windows snapshot)
                                    collect (encode-window-facts (cdr entry)))
                     :focus (encode-focus (snapshot-focus snapshot) facts)
                     :pad (monitor-facts-pad (snapshot-focused-monitor snapshot)))
               stream)
        (terpri stream)))
    notes))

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
id, role, ordinal, name, policy, visited-p, floats-shown-p, style-changes and
attributes, strings compared case-sensitively."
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
              (context-facts-attributes right))))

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
  "True when focus entries ONE and OTHER, (context-id . window), name the same
context by value and the same window by EQ. The focus list itself is new in
every snapshot, so it is compared entry by entry, never with EQ."
  (and (equal (car one) (car other))
       (eq (cdr one) (cdr other))))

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
