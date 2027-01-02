;;;; Restart-state fixtures (SL-017): the codec's data in short literals.
;;;;
;;;; One literal shape stands for the file's body, a plist exactly as the file
;;;; holds it (CONTEXT-LITERAL, WINDOW-LITERAL, BODY-LITERAL). SAVED-STATE-OF
;;;; makes a saved state from it, and SAVED-STATE-FORM is its inverse, so a test
;;;; compares a decoded state with the literal it expects. SNAPSHOT-OF makes a
;;;; snapshot from short literals with symbols for windows. Malformed shapes
;;;; are one-field perturbations of a valid literal; RESTART-FILE-TEXT and
;;;; DECODE-BODY turn a literal into text and back.

(in-package #:orrery/tests)

;;; The body as data

(defun literal-with (defaults overrides)
  "The plist DEFAULTS with the values OVERRIDES gives, in DEFAULTS' key order.
An override of a key DEFAULTS lacks is an error: a typo must not pass silently."
  (loop for key in overrides by #'cddr
        do (assert (member key defaults) ()
                   "~S is not a key of ~S" key defaults))
  (loop for (key value) on defaults by #'cddr
        append (list key (getf overrides key value))))

(defun saved-child-literal (item &key (weight 1) marks width)
  "The saved form of a tree child holding ITEM, an identifier, :GONE or a saved
container: by default at weight 1 without marks or width."
  (list weight marks width item))

(defun floating-literal (item &key (weight 1) marks (box *float-box*))
  "The saved form of a floating entry holding ITEM, an identifier or a saved container:
by default at weight 1 without marks, in *FLOAT-BOX*."
  (list weight marks box item))

(defun context-literal (&rest overrides)
  "A valid context of the file's body: one master-stack container holding one
window, no floating entries, of role :SEQUENCE."
  (literal-with
   (list :id "k3m9q2x" :role :sequence :ordinal 1 :name nil :policy nil :visited t
         :floats-shown t :style () :attributes ()
         :tree (list :container "p7w4n8d" '("ORRERY.MODEL" "MASTER-STACK") ()
                     (list (saved-child-literal "a1b2c3d4e5f6")))
         :floating ())
   overrides))

(defun window-literal (&rest overrides)
  "A valid window of the file's body: the one the default context holds."
  (literal-with
   '(:identifier "a1b2c3d4e5f6" :id "q6n3w9e" :box nil :size (0 0) :attributes ()
     :fullscreen-requested nil :maximize-requested nil)
   overrides))

(defun pad-literal (&rest overrides)
  "A current pad as a body holds it: by default the pad k3m9q2x, shown, with the
keyboard."
  (literal-with '(:id "k3m9q2x" :shown t :keyboard t) overrides))

(defun keyboard-literal (&rest overrides)
  "A keyboard fact as a snapshot holds it: by default the window A, in context
ctxa, with no layer surface and unlocked."
  (literal-with '(:window a :context "ctxa" :layer nil :locked nil) overrides))

(defun keymap-literal (&rest overrides)
  "A keymap fact as a snapshot holds it: by default a sticky mode with one cancel
key."
  (literal-with '(:name test-mode :exit :sticky :cancel ("F12") :passthrough nil
                  :doc "A test mode.")
                overrides))

(defun focused-container-literal (&rest overrides)
  "A focused container as a snapshot holds it: by default a SHARE-H."
  (literal-with '(:id "r5t8w2z" :rule share-h) overrides))

(defun run-literal (&rest overrides)
  "A run fact as a snapshot holds it: by default started at an instant in
milliseconds since the Unix epoch, restored, on an unknown river session, with a
later config load time."
  (literal-with '(:started 1796629000000 :restored t :river-session nil
                  :config-loaded 1796629100000)
                overrides))

(defun body-literal (&key (contexts (list (context-literal)))
                       (windows (list (window-literal)))
                       (focus '(("k3m9q2x" . "a1b2c3d4e5f6")))
                       pad)
  "A valid body: by default the default context, its window, one focus entry and
no current pad."
  (list :contexts contexts :windows windows :focus focus :pad pad))

(defun saved-tree-literal (&key (id "p7w4n8d") (rule '("ORRERY.MODEL" "MASTER-STACK"))
                             params
                             (children (list (saved-child-literal "a1b2c3d4e5f6"))))
  "A saved tree: one container, by default the default context's."
  (list :container id rule params children))

(defun nested-tree-literal (depth)
  "A saved tree of DEPTH containers, each holding the next, the innermost
holding the default window. The root is depth 1."
  (let ((mint (alphabet-minter)))
    (labels ((build (remaining)
               (let ((id (funcall mint)))
                 (list :container id '("ORRERY.MODEL" "SHARE-H") ()
                       (list (saved-child-literal
                              (if (= remaining 1)
                                  "a1b2c3d4e5f6"
                                  (build (1- remaining)))))))))
      (build depth))))

;;; A body whose file names its monitors

(defun monitor-literal (&rest overrides)
  "A valid monitor of the file's body: by default k7m2xpa, on DP-1, with nothing else."
  (literal-with '(:id "k7m2xpa" :description "Dell U2723" :connector "DP-1" :held nil
                  :host nil :pad nil)
                overrides))

(defun hosted-monitor-literal (&rest overrides)
  "A second monitor, q4hd9tz on DP-3, which holds the default context and whose windows
the default monitor has."
  (apply #'monitor-literal
         (append overrides (list :id "q4hd9tz" :description nil :connector "DP-3"
                                 :held "k3m9q2x" :host "k7m2xpa"))))

(defun split-tree-literal (id &rest children)
  "A saved share-h container of ID holding the saved CHILDREN."
  (saved-tree-literal :id id :rule '("ORRERY.MODEL" "SHARE-H") :children children))

(defun group-literal ()
  "The two windows of the default hosted cell, as saved children."
  (list (saved-child-literal "a1") (saved-child-literal "a2")))

(defun cell-literal (&rest overrides)
  "A valid cell of the body, of the default monitor: the window a3 and, grouped, the two
it has for the second monitor."
  (literal-with
   (list :monitor "k7m2xpa"
         :tree (split-tree-literal "p7w4n8d"
                                   (saved-child-literal "a3")
                                   (saved-child-literal
                                    (apply #'split-tree-literal "h5t2v6c" (group-literal))))
         :floating ()
         :guests (list (list "a1" "q4hd9tz") (list "a2" "q4hd9tz"))
         :displaced nil)
   overrides))

(defun displaced-literal (&rest overrides)
  "A valid displacement: the two windows the second monitor's cell had."
  (literal-with (list :tree (apply #'split-tree-literal "m2k7j4g" (group-literal))
                      :floating ())
                overrides))

(defun hosted-cell-literal (&rest overrides)
  "The second monitor's cell: emptied, with what it had as its displacement."
  (literal-with (list :monitor "q4hd9tz" :tree (split-tree-literal "m2k7j4g") :floating ()
                      :guests () :displaced (displaced-literal))
                overrides))

(defun monitors-context-literal (&rest overrides)
  "A valid context of a body that names its monitors: the default context's fields, last
on the second monitor, with a cell for each."
  (literal-with (append (alexandria:remove-from-plist (context-literal) :tree :floating)
                        (list :last-monitor "q4hd9tz"
                              :cells (list (cell-literal) (hosted-cell-literal))))
                overrides))

(defun three-windows ()
  (list (window-literal :identifier "a1")
        (window-literal :identifier "a2" :id "t4v8c2m")
        (window-literal :identifier "a3" :id "r7d4f2s")))

(defun monitors-body-literal (&key (monitors (list (monitor-literal) (hosted-monitor-literal)))
                                (contexts (list (monitors-context-literal)))
                                (windows (three-windows))
                                (focus (list (list "k3m9q2x" "k7m2xpa" "a1"))))
  "A valid body that names its monitors: two of them, the second hosted by the first and
holding the one context, whose two windows it has as guests and a displacement."
  (list :monitors monitors :contexts contexts :windows windows :focus focus))

;;; The body as text

(defun printed (form)
  "FORM as the codec prints data: standard syntax, the KEYWORD package."
  (with-standard-io-syntax
    (let ((*package* (find-package :keyword)))
      (prin1-to-string form))))

(defun header-literal ()
  "A valid header for the body BODY-LITERAL makes, which names no monitor: format 14."
  (list :orrery-restart-state :format 14
        :session '(38 1042 1796629000 512000000)))

(defun restart-file-text (body &optional (header (header-literal)))
  "The text of a file: HEADER, then BODY, both literals."
  (format nil "~A~%~%~A~%" (printed header) (printed body)))

(defun decode-restart-text (text)
  "Read the header of TEXT, then decode the body: (values saved-state) or
\(values nil problem), whichever of the two readers refuses."
  (with-input-from-string (stream text)
    (multiple-value-bind (format session header-problem)
        (read-restart-header stream)
      (declare (ignore session))
      (if header-problem
          (values nil header-problem)
          (decode-restart-state stream format)))))

(defun decode-body (body)
  "The BODY literal written as a file and decoded: a saved state, or
\(values nil problem)."
  (decode-restart-text (restart-file-text body)))

;;; Saved states

(defun window-facts-from-literal (literal)
  "The window-facts of the window literal LITERAL."
  (destructuring-bind (&key identifier id box size attributes fullscreen-requested
                         maximize-requested)
      literal
    (make-window-facts :identifier identifier :id id
                       :box (and box (apply #'rect box))
                       :width (first size) :height (second size)
                       :attributes attributes
                       :fullscreen-requested-p fullscreen-requested
                       :maximize-requested-p maximize-requested)))

(defun read-fixture-body (name)
  "The header's format and the body read from the checked-in file NAME: (values body
format)."
  (with-input-from-string (stream (restart-file-fixture name))
    (let ((format (read-restart-header stream)))
      (values (orrery.model::read-restart-form stream "body") format))))

(defun saved-context-from-literal (literal)
  "The saved-context of the context literal LITERAL."
  (destructuring-bind (&key id role ordinal name policy visited floats-shown
                         style attributes tree floating cells)
      literal
    (make-saved-context :id id :role role :ordinal ordinal :name name
                        :policy policy :visited-p visited
                        :floats-shown-p floats-shown :style-changes style
                        :attributes attributes
                        :cells (or cells (list (make-cell-facts
                                                :monitor +upgraded-monitor-id+
                                                :tree tree :floating floating))))))

(defun saved-contexts-of (&rest literals)
  "The saved-contexts the context LITERALS describe, in order."
  (mapcar #'saved-context-from-literal literals))

(defun saved-state-of (&rest body-arguments)
  "A saved state from the keyword arguments of BODY-LITERAL (:contexts, :windows, :focus,
:pad), which default as it does, as a file that names no monitor decodes: one monitor,
+UPGRADED-MONITOR-ID+, with the pad, the focus entries and every context's one cell."
  (destructuring-bind (&key contexts windows focus pad)
      (apply #'body-literal body-arguments)
    (make-saved-state
     :contexts (apply #'saved-contexts-of contexts)
     :windows (mapcar #'window-facts-from-literal windows)
     :focus (loop for (context-id . identifier) in focus
                  collect (list context-id +upgraded-monitor-id+ identifier))
     :monitors (list (make-monitor-facts :id +upgraded-monitor-id+ :pad pad)))))

(defun window-facts-form (facts)
  "FACTS as a window literal."
  (window-literal
   :identifier (window-facts-identifier facts)
   :id (window-facts-id facts)
   :box (let ((box (window-facts-box facts)))
          (and box (rect-form box)))
   :size (list (window-facts-width facts) (window-facts-height facts))
   :attributes (window-facts-attributes facts)
   :fullscreen-requested (window-facts-fullscreen-requested-p facts)
   :maximize-requested (window-facts-maximize-requested-p facts)))

(defun saved-context-form (context)
  "CONTEXT as a context literal."
  (context-literal
   :id (saved-context-id context) :role (saved-context-role context)
   :ordinal (saved-context-ordinal context)
   :name (saved-context-name context) :policy (saved-context-policy context)
   :visited (saved-context-visited-p context)
   :floats-shown (saved-context-floats-shown-p context)
   :style (saved-context-style-changes context)
   :attributes (saved-context-attributes context)
   :tree (only-tree context)
   :floating (only-floating context)))

(defun saved-state-form (state)
  "STATE as a body literal: the inverse of SAVED-STATE-OF, except that the
windows come sorted by identifier, since the design fixes no order for them, and that
STATE has one monitor, whose id the literal leaves out."
  (body-literal
   :contexts (mapcar #'saved-context-form (saved-state-contexts state))
   :windows (sort (mapcar #'window-facts-form (saved-state-windows state))
                  #'string< :key (lambda (form) (getf form :identifier)))
   :focus (loop for (context-id nil identifier) in (saved-state-focus state)
                collect (cons context-id identifier))
   :pad (only-pad state)))

;;; Snapshots

(defun window-facts-of (window options)
  "The live-window-facts a snapshot literal gives WINDOW, a symbol: OPTIONS
\(:id :identifier :title :app-id :width :height :box :attributes
:fullscreen-requested-p :maximize-requested-p :pending-hold-p
:classifications :classification-sources :output) over defaults
made from the symbol's name. A box is \(x y width height)."
  (destructuring-bind (&key (identifier (string-downcase window))
                         (id (format nil "w~(~A~)" window))
                         (title (format nil "~(~A~) title" window))
                         (app-id (format nil "~(~A~) app" window))
                         (width 0) (height 0)
                         box attributes fullscreen-requested-p
                         maximize-requested-p pending-hold-p
                         classifications classification-sources output)
      options
    (make-live-window-facts :identifier identifier :id id
                            :title title :app-id app-id
                            :width width :height height
                            :box (and box (apply #'rect box))
                            :attributes attributes
                            :fullscreen-requested-p fullscreen-requested-p
                            :maximize-requested-p maximize-requested-p
                            :pending-hold-p pending-hold-p
                            :classifications classifications
                            :classification-sources classification-sources
                            :output output)))

;;; The one cell and the one monitor of a literal

(defun only-cell (context)
  "The cell-facts of CONTEXT, live or saved, which has one."
  (destructuring-bind (cell) (context-facts-cells context)
    cell))

(defun only-tree (context)
  (cell-facts-tree (only-cell context)))

(defun only-floating (context)
  (cell-facts-floating (only-cell context)))

(defun only-pad (state)
  "The pad of the one monitor of STATE, a snapshot or a saved state."
  (destructuring-bind (monitor)
      (if (snapshot-p state) (snapshot-monitors state) (saved-state-monitors state))
    (monitor-facts-pad monitor)))

(defun monitor-of (literal)
  "The live-monitor of the monitor literal LITERAL, a plist (:id :description :connector
:held :host :pad :rect :connected-p): by default \"mana\", connected, its output 100 by
100, with nothing else."
  (destructuring-bind (&key (id "mana") description connector held host pad
                         (connected-p t) (rect (and connected-p (rect 0 0 100 100))))
      literal
    (make-live-monitor :id id :description description :connector connector :held held
                       :host host :pad pad :rect rect :connected-p connected-p)))

(defun cell-facts-of (literal mint)
  "The cell-facts of the cell literal LITERAL, a plist (:monitor :tree :floating :guests
:displacement): for the monitor \"mana\" unless it says otherwise. :tree and :floating are
as LIVE-CONTEXT-OF says, containers getting ids from MINT."
  (destructuring-bind (&key (monitor "mana") (tree '(master-stack ())) floating guests
                         displacement)
      literal
    (make-cell-facts
     :monitor monitor
     :tree (if (container-p tree) (stamp-ids tree mint) (stamped tree mint))
     :floating (loop for entry in floating
                     collect (destructuring-bind (window &optional (weight 1) marks (box *float-box*))
                                 (alexandria:ensure-list entry)
                               (child (if (consp window) (stamped window mint) window)
                                      weight marks nil (apply #'rect box))))
     :guests guests
     :displacement displacement)))

(defun live-context-of (literal position mint)
  "The live-context of the context LITERAL, a plist (:tree :floating :cells :name
:policy :visited-p :floats-shown-p :style-changes :attributes :id :role :ordinal
:last-monitor), at POSITION.
:cells is a list of cell literals (CELL-FACTS-OF); without it the context has one, of :tree and
:floating. :tree is a
tree-of form, or a container; its containers get ids from MINT. :floating is a
list of (item [weight [marks [box]]]), in *FLOAT-BOX* by default, an item a window or
a container literal. :role is :SEQUENCE unless the literal says
otherwise, and :ordinal overrides POSITION, as an overlay's saved state says 0.
The id defaults to ctxa for the first context, ctxb for the second and so on: a
valid minted id, which c1 would not be. :floats-shown-p defaults to T."
  (destructuring-bind (&key (tree '(master-stack ())) floating cells name policy
                         (visited-p t) (floats-shown-p t) style-changes attributes (role :sequence)
                         (ordinal position) last-monitor
                         (id (format nil "ctx~A" (char "abcdefghijk" (1- position)))))
      literal
    (make-live-context
     :id id :role role :ordinal ordinal :name name :policy policy
     :visited-p visited-p :floats-shown-p floats-shown-p
     :style-changes style-changes :attributes attributes :last-monitor last-monitor
     :cells (mapcar (lambda (cell) (cell-facts-of cell mint))
                    (or cells (list (list :tree tree :floating floating)))))))

(defun snapshot-of (&key (contexts (list ())) windows without-facts focus pad
                      (monitors (list (list :pad pad))) keyboard focused-container
                      keymap run)
  "A snapshot from literals; windows are symbols.
CONTEXTS: context literals, most recent first (see LIVE-CONTEXT-OF), each
role :SEQUENCE unless it says otherwise; the default is one empty context. Containers are stamped with an ALPHABET-MINTER
across the contexts, in order.
WINDOWS: (window . options) for a window whose facts a test sets (see
WINDOW-FACTS-OF). Every other window a tree, a floating list or the focus
names has default facts, and so does a window listed here that no cell holds.
WITHOUT-FACTS: windows that have none, as when river gave them no identifier,
or they closed and were not yet reaped.
FOCUS: (context-index . window), most recent first, the index 0-based, for the first
monitor, or (context-index window monitor-id).
PAD: the current pad as a file holds it (PAD-LITERAL), or NIL, of the one monitor.
MONITORS: monitor literals (MONITOR-OF), used last first, in place of the one monitor.
KEYBOARD, FOCUSED-CONTAINER, KEYMAP and RUN: the snapshot's plists of those names
(KEYBOARD-LITERAL, FOCUSED-CONTAINER-LITERAL, KEYMAP-LITERAL, RUN-LITERAL), or NIL."
  (let* ((mint (alphabet-minter))
         (live (loop for literal in contexts
                     for ordinal from 1
                     collect (live-context-of literal ordinal mint)))
         (named (append (mapcar #'first windows)
                        (loop for context in live
                              append (loop for cell in (live-context-cells context)
                                           append (tree-windows (cell-facts-tree cell))
                                           append (mapcan (lambda (child)
                                                            (copy-list
                                                             (item-windows (child-item child))))
                                                          (cell-facts-floating cell))))
                        (mapcar (lambda (entry) (first (alexandria:ensure-list (rest entry))))
                                focus)))
         (with-facts (remove-if (lambda (window) (member window without-facts))
                                (remove-duplicates named :from-end t))))
    (make-snapshot
     :contexts live
     :windows (loop for window in with-facts
                    collect (cons window
                                  (window-facts-of
                                   window (rest (assoc window windows)))))
     :focus (loop for (index . rest) in focus
                  collect (destructuring-bind
                              (window &optional (monitor (getf (first monitors) :id "mana")))
                              (alexandria:ensure-list rest)
                            (list (live-context-id (nth index live)) monitor window)))
     :monitors (mapcar #'monitor-of monitors)
     :keyboard keyboard :focused-container focused-container
     :keymap keymap :run run)))

;;; Round trips

(defparameter *saved-session* '(38 1042 1796629000 512000000)
  "The session identity the fixtures' files are written for.")

(defun header-for (&key (format +restart-state-format+) (session *saved-session*))
  "A header literal for the file format FORMAT and the river session SESSION: by
default a valid header for *SAVED-SESSION*."
  (list :orrery-restart-state :format format :session session))

(defun encode-snapshot (snapshot &optional (session *saved-session*))
  "SNAPSHOT encoded for SESSION: (values text notes)."
  (let (notes)
    (values (with-output-to-string (stream)
              (setf notes (encode-restart-state snapshot session stream)))
            notes)))

(defun round-trip (snapshot)
  "SNAPSHOT encoded and decoded: (values saved-state notes), or (values nil
notes problem) when the text does not decode."
  (multiple-value-bind (text notes) (encode-snapshot snapshot)
    (multiple-value-bind (saved problem) (decode-restart-text text)
      (if saved
          (values saved notes)
          (values nil notes problem)))))

;;; Rebuilding a saved state

(defun resolve-saved-rule (package-name symbol-name)
  "The rule a saved rule names, as the WM resolves it: the symbol, or nil when
there is none. With no names, the default rule, *DEFAULT-RULE*."
  (if (null package-name)
      *default-rule*
      (let ((package (find-package package-name)))
        (and package (find-symbol symbol-name package)))))

(defun window-resolver (alist)
  "A resolver from an identifier to a window: the function of ALIST, whose
entries are (identifier . window). An identifier it lacks answers nil."
  (lambda (identifier)
    (cdr (assoc identifier alist :test #'string=))))

(defun snapshot-window-alist (snapshot)
  "The (identifier . window) entries of SNAPSHOT: a one-to-one mapping."
  (loop for (window . facts) in (snapshot-windows snapshot)
        collect (cons (window-facts-identifier facts) window)))

(defun rebuild-context (saved-context windows)
  "SAVED-CONTEXT's tree and floating list rebuilt, WINDOWS an (identifier .
window) alist: (values tree floating changed-p notes), CHANGED-P true when
either rebuild dropped or replaced something."
  (let ((resolve-window (window-resolver windows)))
    (multiple-value-bind (tree notes tree-changed-p)
        (tree-from-saved (only-tree saved-context)
                         #'resolve-saved-rule resolve-window)
      (multiple-value-bind (floating floating-notes floating-changed-p)
          (floating-from-saved (only-floating saved-context)
                               #'resolve-saved-rule resolve-window)
        (values tree floating (or tree-changed-p floating-changed-p)
                (append notes floating-notes))))))

(defun detailed-child-form (child)
  "CHILD as (weight marks width item-form), also for a restored floating child,
whose width is NIL."
  (list (child-weight child) (child-marks child) (child-width child)
        (detailed-tree-form (child-item child))))

(defun detailed-tree-form (item)
  "ITEM as data that keeps the ids and marks TREE-EQUAL-P ignores beside what it
compares: a container is (id rule params child-forms), an embed (:embed context-id
monitor-id), a window is itself, and a child form is what DETAILED-CHILD-FORM gives."
  (if (container-p item)
      (list (container-id item) (container-rule item) (container-params item)
            (mapcar #'detailed-child-form (container-children item)))
      (if (embed-p item)
          (list :embed (embed-context-id item) (embed-monitor-id item))
          item)))

(defun context-scalars (context)
  "The facts of CONTEXT, live or saved, that a snapshot and its saved state
share, as a list."
  (list (context-facts-id context) (context-facts-role context)
        (context-facts-ordinal context) (context-facts-name context)
        (context-facts-policy context) (context-facts-visited-p context)
        (context-facts-floats-shown-p context)
        (context-facts-style-changes context)
        (context-facts-attributes context)))

(defun window-facts-forms (facts-list)
  "FACTS-LIST as window literals, in identifier order."
  (sort (mapcar #'window-facts-form facts-list) #'string<
        :key (lambda (form) (getf form :identifier))))

(defun varied-snapshot ()
  "A snapshot with every shape the codec keeps: all five built-in rules,
nesting, ratio and float params, ratio weights, explicit widths on a window
child and on a container child, marks on tiles and on a float, a named context
and two unnamed, a policy, visited-p and floats-shown-p both ways, window facts
of each kind, and focus in more than one context."
  (snapshot-of
   :contexts
   (list (list :name "mail" :policy :last
               :tree '(master-stack (:ratio 3/5 :scale 0.25d0)
                       (a 2/3 1/4) ((share-v () b (c 1/2)) 3 1/3) d)
               :floating '((f 3/2 (:fullscreen :off))))
         (list :visited-p nil :floats-shown-p nil
               :tree (container 'overlay :params '(:overlay (:flag t :none nil))
                                :children (list (child 'e 1 '(:maximized :on))
                                                (child (container
                                                        'tabbed
                                                        :children (list (child 'g)
                                                                        (child 'h 2/3)))
                                                       1/2))))
         (list :policy :after-focused :tree '(share-h () a)))
   :windows '((a :attributes (("role" . "scratch")))
              (e :fullscreen-requested-p t :maximize-requested-p t)
              (f :box (1/4 1/4 1/2 1/2) :attributes (("tags" "x" "y"))))
   :focus '((0 . d) (0 . f) (2 . a))))

;;; Snapshots and saved states that name their monitors

(defun decoded-state (body)
  "The saved state BODY, a body that names its monitors, decodes to."
  (multiple-value-bind (saved problem) (decode-monitors-body body +monitors-format+)
    (is (null problem) "~A" problem)
    saved))

(defun monitors-snapshot (&key without-facts more (focus '((0 a "k7m2xpa") (1 c "q4hd9tz"))))
  "A snapshot of two monitors, the second hosted by the first, holding ctxa: guests (a
window and an embed), a displacement with a tiled and a floating window on the second, an
embed with its monitor, a last monitor and a pad each, with the contexts MORE, context literals,
after them. WITHOUT-FACTS and FOCUS as for SNAPSHOT-OF."
  (let ((gone (stamped '(share-h () b) (alphabet-minter)))
        (reminder (embed "ctxb" "q4hd9tz")))
    (snapshot-of
     :monitors (list (list :id "k7m2xpa" :description "Dell U2723" :connector "DP-1"
                           :pad (pad-literal :id "ctxc" :shown nil :keyboard nil))
                     (list :id "q4hd9tz" :connector "DP-3" :held "ctxa" :host "k7m2xpa"
                           :pad (pad-literal :id "ctxd")))
     :contexts
     (append
      (list (list :name "mail" :last-monitor "q4hd9tz"
                 :cells (list (list :monitor "k7m2xpa"
                                    :tree (container 'share-h
                                                     :children (list (child 'a) (child 'b)
                                                                     (child reminder)))
                                    :floating '(f)
                                    :guests (list (guest 'b '("q4hd9tz"))
                                                  (guest reminder '("q4hd9tz" "k7m2xpa"))))
                              (list :monitor "q4hd9tz" :tree '(share-h ())
                                    :displacement
                                    (displacement gone (list (child 'g 1 nil nil
                                                                    (apply #'rect *float-box*)))))))
           (list :name "home"
                 :cells (list (list :monitor "k7m2xpa" :tree '(share-v () c))
                              (list :monitor "q4hd9tz" :tree '(share-v ()))))
           (list :name "term" :role :pad :ordinal 0
                 :cells (list (list :monitor "k7m2xpa" :tree '(share-h () p))
                              (list :monitor "q4hd9tz" :tree '(share-h ())))))
      more)
     :windows '((a) (b) (g))
     :focus focus
     :without-facts without-facts)))

(defun restart-snapshot ()
  "MONITORS-SNAPSHOT as a WM of two displays can save it: with a pin, whose empty trees have
params, one a saved rule, a new-window policy, window facts, a remembered box among them, a
focus entry only where a cell holds the window and the keyboard in no pad."
  (let ((snapshot
          (monitors-snapshot
           :more '((:id "ctxp" :role :pinned :ordinal 0
                    :cells ((:monitor "k7m2xpa" :tree (master-stack (:ratio 3/5)))
                            (:monitor "q4hd9tz" :tree (run-h (:column-rule share-v))))))
           :focus '((0 a "k7m2xpa") (2 p "k7m2xpa") (1 c "k7m2xpa")))))
    (destructuring-bind (mail home term pin) (snapshot-contexts snapshot)
      (with-first-window-facts
          (with-monitor (snapshot-with snapshot
                                       :contexts (list (context-with mail :policy :last)
                                                       home pin term))
            "q4hd9tz" :pad (pad-literal :id "ctxc" :keyboard nil))
        :width 800 :height 600 :attributes '(("role" . "scratch"))
        :fullscreen-requested-p t :box (rect 1/4 1/4 1/2 1/2)))))

;;; Files of the formats orrery has written

(defun restart-file-fixture (name)
  "The text of the checked-in restart file t/fixtures/NAME.restart, header included."
  (uiop:read-file-string
   (asdf:system-relative-pathname "orrery" (format nil "t/fixtures/~A.restart" name))
   :external-format :utf-8))

;;; Changing a snapshot

(defun cell-with (cell &rest overrides)
  "A new cell-facts like CELL with OVERRIDES (:monitor :tree :floating :guests
:displacement)."
  (destructuring-bind (&key (monitor (cell-facts-monitor cell))
                         (tree (cell-facts-tree cell))
                         (floating (cell-facts-floating cell))
                         (guests (cell-facts-guests cell))
                         (displacement (cell-facts-displacement cell)))
      overrides
    (make-cell-facts :monitor monitor :tree tree :floating floating :guests guests
                     :displacement displacement)))

(defun context-with (context &rest overrides)
  "A new live-context like CONTEXT with OVERRIDES (:id :role :ordinal :name
:policy :visited-p :floats-shown-p :style-changes :attributes :last-monitor :cells, and :tree and
:floating, which change its first cell)."
  (destructuring-bind (&key (id (live-context-id context))
                         (role (live-context-role context))
                         (ordinal (live-context-ordinal context))
                         (name (live-context-name context))
                         (policy (live-context-policy context))
                         (visited-p (live-context-visited-p context))
                         (floats-shown-p (live-context-floats-shown-p context))
                         (style-changes (live-context-style-changes context))
                         (attributes (live-context-attributes context))
                         (last-monitor (context-facts-last-monitor context))
                         (cells (live-context-cells context))
                         (tree (cell-facts-tree (first cells)))
                         (floating (cell-facts-floating (first cells))))
      overrides
    (make-live-context :id id :role role :ordinal ordinal :name name
                       :policy policy :visited-p visited-p
                       :floats-shown-p floats-shown-p
                       :style-changes style-changes :attributes attributes
                       :last-monitor last-monitor
                       :cells (cons (cell-with (first cells) :tree tree :floating floating)
                                    (rest cells)))))

(defun monitor-with (monitor &rest overrides)
  "A new live-monitor like MONITOR with OVERRIDES (:id :description :connector :held :host
:pad :rect :connected-p)."
  (destructuring-bind (&key (id (monitor-facts-id monitor))
                         (description (monitor-facts-description monitor))
                         (connector (monitor-facts-connector monitor))
                         (held (monitor-facts-held monitor))
                         (host (monitor-facts-host monitor))
                         (pad (monitor-facts-pad monitor))
                         (rect (live-monitor-rect monitor))
                         (connected-p (live-monitor-connected-p monitor)))
      overrides
    (make-live-monitor :id id :description description :connector connector :held held
                       :host host :pad pad :rect rect :connected-p connected-p)))

(defun monitor-cell (context monitor)
  "CONTEXT's cell-facts for the monitor of id MONITOR, or without one its only cell."
  (if monitor
      (find monitor (live-context-cells context) :key #'cell-facts-monitor :test #'equal)
      (only-cell context)))

(defun with-cell (snapshot context-id monitor &rest overrides)
  "SNAPSHOT with the cell MONITOR-CELL answers, for MONITOR, in the context of CONTEXT-ID
changed by OVERRIDES (see CELL-WITH)."
  (snapshot-with
   snapshot
   :contexts (loop for context in (snapshot-contexts snapshot)
                   collect (if (equal context-id (live-context-id context))
                               (let ((target (monitor-cell context monitor)))
                                 (context-with
                                  context
                                  :cells (substitute (apply #'cell-with target overrides)
                                                     target (live-context-cells context))))
                               context))))

(defun with-monitor (snapshot id &rest overrides)
  "SNAPSHOT with its monitor of ID changed by OVERRIDES (see MONITOR-WITH)."
  (snapshot-with
   snapshot
   :monitors (loop for monitor in (snapshot-monitors snapshot)
                   collect (if (equal id (monitor-facts-id monitor))
                               (apply #'monitor-with monitor overrides)
                               monitor))))

(defun with-pad (snapshot pad)
  "SNAPSHOT with PAD as the current pad of its first monitor."
  (snapshot-with
   snapshot
   :monitors (destructuring-bind (monitor &rest others) (snapshot-monitors snapshot)
               (cons (monitor-with monitor :pad pad) others))))

(defun facts-with (facts &rest overrides)
  "New live-window-facts like FACTS with OVERRIDES (:identifier :id :title
:app-id :pid :width :height :box :attributes :fullscreen-requested-p
:maximize-requested-p :pending-hold-p :classifications
:classification-sources :output)."
  (destructuring-bind (&key (identifier (window-facts-identifier facts))
                         (id (window-facts-id facts))
                         (title (live-window-facts-title facts))
                         (app-id (live-window-facts-app-id facts))
                         (pid (orrery.model::live-window-facts-pid facts))
                         (width (window-facts-width facts))
                         (height (window-facts-height facts))
                         (box (window-facts-box facts))
                         (attributes (window-facts-attributes facts))
                         (fullscreen-requested-p
                          (window-facts-fullscreen-requested-p facts))
                         (maximize-requested-p
                          (window-facts-maximize-requested-p facts))
                         (pending-hold-p
                          (live-window-facts-pending-hold-p facts))
                        (classifications
                         (live-window-facts-classifications facts))
                        (classification-sources
                         (live-window-facts-classification-sources facts))
                        (output (live-window-facts-output facts)))
      overrides
    (make-live-window-facts :identifier identifier :id id
                            :title title :app-id app-id :pid pid
                            :width width :height height :box box
                            :attributes attributes
                            :fullscreen-requested-p fullscreen-requested-p
                            :maximize-requested-p maximize-requested-p
                            :pending-hold-p pending-hold-p
                            :classifications classifications
                            :classification-sources classification-sources
                            :output output)))

(defun with-first-context (snapshot &rest overrides)
  "SNAPSHOT with its first context changed by OVERRIDES (see CONTEXT-WITH)."
  (snapshot-with snapshot
                 :contexts (cons (apply #'context-with
                                        (first (snapshot-contexts snapshot))
                                        overrides)
                                 (rest (snapshot-contexts snapshot)))))

(defun with-first-window-facts (snapshot &rest overrides)
  "SNAPSHOT with the facts of its first window changed by OVERRIDES (see
FACTS-WITH)."
  (destructuring-bind ((window . facts) &rest more) (snapshot-windows snapshot)
    (snapshot-with snapshot
                   :windows (cons (cons window (apply #'facts-with facts overrides))
                                  more))))

(defun fresh-copy (snapshot)
  "A snapshot equal to SNAPSHOT in everything but identity: new lists, new
strings, new rects, new attribute records, new plists and new monitors;
the same trees, floating lists and windows, including the window inside the
keyboard."
  (snapshot-with
   snapshot
   :contexts (loop for context in (snapshot-contexts snapshot)
                   collect (context-with
                            context
                            :id (copy-seq (live-context-id context))
                            :name (let ((name (live-context-name context)))
                                    (and name (copy-seq name)))))
   :windows (loop for (window . facts) in (snapshot-windows snapshot)
                  collect (cons window
                                (facts-with
                                 facts
                                 :identifier (copy-seq (window-facts-identifier facts))
                                 :id (copy-seq (window-facts-id facts))
                                 :title (copy-seq (live-window-facts-title facts))
                                 :app-id (copy-seq (live-window-facts-app-id facts))
                                 :box (let ((box (window-facts-box facts)))
                                        (and box (apply #'rect (rect-form box))))
                                 :attributes (copy-tree (window-facts-attributes facts)))))
   :focus (loop for (context-id monitor-id window) in (snapshot-focus snapshot)
                collect (list (copy-seq context-id) (copy-seq monitor-id) window))
   :monitors (loop for monitor in (snapshot-monitors snapshot)
                   collect (monitor-with monitor
                                         :id (copy-seq (monitor-facts-id monitor))
                                         :pad (copy-tree (monitor-facts-pad monitor))))
   :keyboard (let ((keyboard (snapshot-keyboard snapshot)))
               (and keyboard
                    (list :window (getf keyboard :window)
                          :context (let ((context (getf keyboard :context)))
                                     (and context (copy-seq context)))
                          :layer (getf keyboard :layer)
                          :locked (getf keyboard :locked))))
   :focused-container (copy-tree (snapshot-focused-container snapshot))
   :keymap (copy-tree (snapshot-keymap snapshot))
   :run (copy-list (snapshot-run snapshot))))

;;; Comparing snapshots

(defun comparison-snapshot ()
  "A snapshot with two sequence contexts, a pad context and current pad, a
floating window, attributes, a keyboard, a focused container, a keymap and a run: every part
SNAPSHOT-EQUAL and SAME-SAVED-STATE-P compare has something to compare. The first context is
unfocused, so changing or dropping it alters one fact; the second hides its
floats."
  (snapshot-of
   :contexts '((:name "mail" :policy :last :tree (share-h () a b) :floating (f))
               (:tree (tabbed () a b c) :floats-shown-p nil)
               (:name "term" :role :pad :id "k3m9q2x"))
   :windows '((a :attributes (("role" . "scratch")))
              (f :box (1/4 1/4 1/2 1/2)))
   :focus '((1 . a) (1 . b))
   :pad (pad-literal)
   :keyboard (keyboard-literal :context "ctxb")
   :focused-container (focused-container-literal)
   :keymap (keymap-literal)
   :run (run-literal)))

(defun copied-tree (tree &optional (children (container-children tree)))
  "A new container like TREE with the same id, rule and params, and with CHILDREN, by
default its own, but not EQ to it."
  (container (container-rule tree) :id (container-id tree)
             :params (container-params tree)
             :children children))

(defun context-scalar-changes (base)
  "Each change to BASE that alters one context scalar fact, as
\(description snapshot)."
  (list
   (list "context id" (with-first-context base :id "ctxz"))
   (list "context role" (with-first-context base :role :pinned))
   (list "context ordinal" (with-first-context base :ordinal 7))
   (list "context name" (with-first-context base :name "chat"))
   (list "context name case" (with-first-context base :name "Mail"))
   (list "no context name" (with-first-context base :name nil))
   (list "context policy" (with-first-context base :policy :after-focused))
   (list "context visited-p" (with-first-context base :visited-p nil))
   (list "context floats-shown-p" (with-first-context base :floats-shown-p nil))
   (list "context style-changes"
         (with-first-context base :style-changes '(:title-bars t)))
   (list "context attributes"
         (with-first-context base :attributes '(("role" . "notes"))))
   (list "context attribute value case"
         (with-first-context base :attributes '(("role" . "Notes"))))))

(defun tree-and-floating-changes (base)
  "Each change to BASE that gives a context a new tree or floating list of the
same value, as (description snapshot)."
  (let ((context (first (snapshot-contexts base))))
    (list
     (list "a tree equal in value"
           (with-first-context base :tree (copied-tree (only-tree context))))
     (list "a floating list equal in value"
           (with-first-context base :floating
                               (copy-list (only-floating context)))))))

(defun window-fact-changes (base)
  "Each change to BASE that alters one window fact, as (description snapshot)."
  (list
   (list "identifier" (with-first-window-facts base :identifier "x"))
   (list "id" (with-first-window-facts base :id "x"))
   (list "box" (with-first-window-facts base :box (rect 0 0 1 1)))
   (list "width" (with-first-window-facts base :width 640))
   (list "height" (with-first-window-facts base :height 480))
   (list "attributes"
         (with-first-window-facts base :attributes '(("role" . "other"))))
   (list "attribute value case"
         (with-first-window-facts base :attributes '(("role" . "Scratch"))))
   (list "fullscreen request"
         (with-first-window-facts base :fullscreen-requested-p t))
   (list "maximize request"
         (with-first-window-facts base :maximize-requested-p t))))

(defun window-set-changes (base)
  "Each change to BASE that alters the windows it holds or their order, as
\(description snapshot)."
  (let* ((windows (snapshot-windows base))
         (first-facts (cdr (first windows)))
         (extra (facts-with first-facts :identifier "extra" :id "wextra")))
    (list
     (list "a window fewer" (snapshot-with base :windows (butlast windows)))
     (list "a window more"
           (snapshot-with base :windows (cons (cons 'extra extra) windows)))
     (list "another window with the same facts"
           (snapshot-with base :windows
                          (cons (cons 'other first-facts) (rest windows))))
     (list "the windows in another order"
           (snapshot-with base :windows (reverse windows))))))

(defun context-set-changes (base)
  "Each change to BASE that alters the contexts it holds, their order or the
focus, as (description snapshot)."
  (let* ((contexts (snapshot-contexts base))
         (focus (snapshot-focus base)))
    (list
     (list "a context fewer"
           (snapshot-with base :contexts (rest contexts)))
     (list "the contexts in another order"
           (snapshot-with base :contexts (reverse contexts)))
     (list "the focus in another order"
           (snapshot-with base :focus (reverse focus)))
     (list "a different window in focus"
           (snapshot-with base :focus (cons (list (first (first focus)) (second (first focus)) 'c)
                                            (rest focus))))
     (list "a focus entry fewer"
           (snapshot-with base :focus (butlast focus)))
     (list "a different context in focus"
           (snapshot-with base :focus (cons (cons "ctxa" (rest (first focus)))
                                            (rest focus)))))))

(defun pad-changes (base)
  "Each change to BASE that alters the current pad, as (description snapshot)."
  (list
   (list "no pad" (with-pad base nil))
   (list "another pad" (with-pad base (pad-literal :id "b8r5y3z")))
   (list "the shown flag" (with-pad base (pad-literal :shown nil)))
   (list "the keyboard flag" (with-pad base (pad-literal :keyboard nil)))))

(defun saved-changes (base)
  "A list of (description snapshot) for each fact BASE holds that the file
keeps, changed one at a time."
  (append (context-scalar-changes base)
          (tree-and-floating-changes base)
          (let ((context (first (snapshot-contexts base))))
            (list (list "a minimised mark alone"
                        (with-minimised base (live-context-id context)
                          (first (tree-windows (only-tree context)))))))
          (window-fact-changes base)
          (window-set-changes base)
          (context-set-changes base)
          (pad-changes base)))

(defun unsaved-changes (base)
  "A list of (description snapshot) for each fact BASE holds that the file does
not keep, changed one at a time."
  (let* ((facts (cdr (first (snapshot-windows base))))
         (title (live-window-facts-title facts))
         (app-id (live-window-facts-app-id facts)))
    (list
     (list "title to another string"
           (with-first-window-facts base :title "another title"))
     (list "title differing in case"
           (with-first-window-facts base :title (string-upcase title)))
     (list "no title" (with-first-window-facts base :title nil))
     (list "app id to another string"
           (with-first-window-facts base :app-id "another app"))
     (list "app id differing in case"
           (with-first-window-facts base :app-id (string-upcase app-id)))
     (list "no app id" (with-first-window-facts base :app-id nil))
     (list "the output that shows a window"
           (with-first-window-facts base :output "DP-2"))
     (list "keyboard window"
           (snapshot-with base :keyboard
                               (keyboard-literal :context "ctxb" :window 'b)))
     (list "keyboard context"
           (snapshot-with base :keyboard (keyboard-literal :context "ctxa")))
     (list "keyboard layer"
           (snapshot-with base :keyboard
                               (keyboard-literal :context "ctxb" :layer t)))
     (list "keyboard locked"
           (snapshot-with base :keyboard
                               (keyboard-literal :context "ctxb" :locked t)))
     (list "no keyboard" (snapshot-with base :keyboard nil))
     (list "focused container id"
           (snapshot-with base :focused-container (focused-container-literal :id "b2c4d6f")))
     (list "focused container rule"
           (snapshot-with base :focused-container (focused-container-literal :rule 'share-v)))
     (list "no focused container" (snapshot-with base :focused-container nil))
     (list "keymap name"
           (snapshot-with base :keymap (keymap-literal :name 'other-mode)))
     (list "keymap cancel keys"
           (snapshot-with base :keymap (keymap-literal :cancel '("F12" "F11"))))
     (list "keymap passthrough"
           (snapshot-with base :keymap (keymap-literal :passthrough t)))
     (list "no keymap" (snapshot-with base :keymap nil))
     (list "run started"
           (snapshot-with base :run (run-literal :started 1796629000001)))
     (list "run restored"
           (snapshot-with base :run (run-literal :restored nil)))
     (list "run river-session"
           (snapshot-with base :run (run-literal :river-session "38-1042")))
     (list "run config-loaded"
           (snapshot-with base :run (run-literal :config-loaded nil)))
     (list "no run" (snapshot-with base :run nil)))))
