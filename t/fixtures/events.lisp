;;;; Event fixtures: the base snapshot, the context and window plists written
;;;; out for it, one change per event condition, and the changes that send no
;;;; event. Pure: the event function reads only snapshots. See design § From
;;;; two snapshots to events.

(in-package #:orrery/tests)

;;; The base snapshot

(defun event-snapshot ()
  "The base snapshot: three sequence contexts with ordinals 4, 2 and 7, then a
pinned and a pad context, a tree, floating windows, a window in no context, a
saved focus apart from the keyboard, a pad whose one window is minimised, one display,
on which A is said to be, a mode and a run."
  (snapshot-of
   :contexts
   (list (list :id "ctxa" :name "mail" :ordinal 4
               :tree '(share-h () a (tabbed (:ratio 3/5) b (share-v () c (d 2/3))))
               :floating '(f g h))
         (list :id "ctxb" :ordinal 2 :tree '(tabbed () e) :floating '(f))
         (list :id "ctxc" :name "web" :ordinal 7 :tree '(master-stack ()))
         (list :id "ctxd" :role :pinned :ordinal 0 :floating '(f))
         (list :id "k3m9q2x" :role :pad :name "term" :ordinal 0
               :tree '(share-h () (:minimised p))))
   :windows '((a :attributes (("role" . "scratch")) :output "DP-1")
              (b) (c) (d) (e)
              (f :box (0 0 100 100))
              (h) (g) (p) (o))
   :focus '((0 . d) (0 . f))
   :monitors (list (list :description "Near" :connector "DP-1" :pad (pad-literal)))
   :keyboard (keyboard-literal)
   :focused-container (focused-container-literal)
   :keymap (keymap-literal)
   :run (run-literal)))

;;; The base snapshot with attributes

(defparameter *event-context-attributes*
  '(("ctxa" ("role" . "work") ("tags" "x" "y"))
    ("ctxd" ("role" . "pin"))
    ("k3m9q2x" ("role" . "term")))
  "The attribute records the contexts of EVENT-SNAPSHOT-WITH-ATTRIBUTES hold,
by id; ctxb and ctxc have none.")

(defun event-attributes-of (snapshot)
  "The (id . attributes) of each context of SNAPSHOT."
  (mapcar (lambda (context)
            (cons (live-context-id context) (live-context-attributes context)))
          (snapshot-contexts snapshot)))

(defun event-snapshot-with-attributes ()
  "The base snapshot with the records of *EVENT-CONTEXT-ATTRIBUTES* on its
contexts: a sequence one, a pinned one and a pad."
  (let ((snapshot (event-snapshot)))
    (dolist (entry *event-context-attributes* snapshot)
      (setf snapshot (with-event-context snapshot (first entry)
                       :attributes (rest entry))))))

;;; The written context and window plists

(defun context-said (id &rest overrides)
  "The CONTEXT plist the base snapshot gives context ID, with OVERRIDES."
  (literal-with
   (or (find id
             '((:id "ctxa" :name "mail" :position 2 :role :sequence :attributes nil)
               (:id "ctxb" :name nil :position 1 :role :sequence :attributes nil)
               (:id "ctxc" :name "web" :position 3 :role :sequence :attributes nil)
               (:id "ctxd" :name nil :position nil :role :pinned :attributes nil)
               (:id "k3m9q2x" :name "term" :position nil :role :pad :attributes nil))
             :key (lambda (context) (getf context :id)) :test #'equal)
       (error "No context-said literal for ~S." id))
   overrides))

(defun new-context-said (id position)
  "The CONTEXT plist of a new, unnamed :SEQUENCE context ID at POSITION."
  (list :id id :name nil :position position :role :sequence :attributes nil))

(defun window-said (window &rest overrides)
  "The WINDOW plist the base snapshot gives WINDOW, a symbol, with OVERRIDES."
  (let ((contexts (case window
                    ((a b c d g h) '("ctxa"))
                    (e '("ctxb"))
                    (f '("ctxb" "ctxa" "ctxd"))
                    (p '("k3m9q2x"))
                    (otherwise nil))))
    (literal-with
     (list :id (format nil "w~(~A~)" window)
           :app-id (format nil "~(~A~) app" window)
           :title (format nil "~(~A~) title" window)
           :identifier (string-downcase window)
           :pid nil
           :width 0
           :height 0
           :contexts contexts
           :minimised (when (eq window 'p) contexts)
           :fullscreen '()
           :maximised '()
           :output (when (eq window 'a) "DP-1")
           :attributes (when (eq window 'a) '(("role" . "scratch")))
           :classifications nil
           :classification-sources nil)
     overrides)))

(defun output-said (&rest overrides)
  "The item the base snapshot gives its one display, with OVERRIDES."
  (literal-with '(:name "DP-1" :description "Near" :x 0 :y 0 :width 100 :height 100
                  :context "ctxa" :held nil :focused t :pad "k3m9q2x")
                overrides))

(defun outputs-changed (&rest outputs)
  "The OUTPUTS event with the items OUTPUTS."
  (list :outputs :outputs outputs))

;;; Changing, adding and removing parts of a snapshot

(defun event-mint ()
  "A minter whose first id follows the base snapshot's seven container ids."
  (let ((mint (alphabet-minter)))
    (loop repeat 7 do (funcall mint))
    mint))

(defun new-context (id ordinal &optional (mint (event-mint)))
  "An empty sequence live-context ID at ORDINAL, its tree stamped by MINT."
  (live-context-of (list :id id :ordinal ordinal) 1 mint))

(defun event-context (snapshot id)
  "The context of SNAPSHOT whose id is ID, or NIL."
  (find id (snapshot-contexts snapshot)
        :key #'live-context-id :test #'equal))

(defun with-event-context (snapshot id &rest overrides)
  "SNAPSHOT with the context of ID changed by OVERRIDES (see CONTEXT-WITH)."
  (let ((target (event-context snapshot id)))
    (snapshot-with
     snapshot
     :contexts (mapcar (lambda (context)
                         (if (eq context target)
                             (apply #'context-with context overrides)
                             context))
                       (snapshot-contexts snapshot)))))

(defun with-event-context-tree (snapshot id function)
  "SNAPSHOT with the tree of the context of ID replaced by FUNCTION of it."
  (let ((context (event-context snapshot id)))
    (with-event-context snapshot id
      :tree (funcall function (only-tree context)))))

(defun without-event-context (snapshot id)
  "SNAPSHOT without the context of ID."
  (snapshot-with
   snapshot
   :contexts (remove (event-context snapshot id)
                     (snapshot-contexts snapshot) :test #'eq)))

(defun with-event-context-added (snapshot context)
  "SNAPSHOT with CONTEXT added after its sequence contexts, before the overlays."
  (let* ((contexts (snapshot-contexts snapshot))
         (sequence-p (lambda (each) (eq (live-context-role each) :sequence))))
    (snapshot-with
     snapshot
     :contexts (append (remove-if-not sequence-p contexts)
                       (list context)
                       (remove-if sequence-p contexts)))))

(defun with-event-window (snapshot window &rest overrides)
  "SNAPSHOT with the facts of WINDOW, a symbol key, changed by OVERRIDES (see
FACTS-WITH)."
  (snapshot-with
   snapshot
   :windows (mapcar (lambda (entry)
                      (if (eq (first entry) window)
                          (cons (first entry)
                                (apply #'facts-with (rest entry) overrides))
                          entry))
                    (snapshot-windows snapshot))))

(defun without-event-window (snapshot window)
  "SNAPSHOT without the window WINDOW, a symbol key."
  (snapshot-with
   snapshot
   :windows (remove window (snapshot-windows snapshot)
                    :key #'first :test #'eq)))

(defun with-new-window (snapshot window)
  "SNAPSHOT with WINDOW, a symbol, added to its windows with default facts."
  (snapshot-with
   snapshot
   :windows (append (snapshot-windows snapshot)
                    (list (cons window (window-facts-of window '()))))))

(defun with-floating (snapshot id window &key (present t))
  "SNAPSHOT with the context of ID holding WINDOW in its floating list, or not
when PRESENT is NIL."
  (let* ((context (event-context snapshot id))
         (others (remove window (only-floating context)
                         :key #'child-item :test #'eq))
         (floating (if present
                       (append others (list (child window)))
                       others)))
    (with-event-context snapshot id :floating floating)))

(defun deep-copied-tree (container)
  "A new tree equal in value to CONTAINER: new containers, copied id strings
and params, and children with the same items, weights, marks and widths."
  (let ((id (container-id container)))
    (container (container-rule container)
               :id (and id (copy-seq id))
               :params (copy-tree (container-params container))
               :children
               (mapcar (lambda (child)
                         (let ((item (child-item child)))
                           (child (if (container-p item)
                                      (deep-copied-tree item)
                                      item)
                                  (child-weight child)
                                  (copy-tree (child-marks child))
                                  (child-width child))))
                       (container-children container)))))

;;; Minimised marks

(defun with-minimised (snapshot id item &optional (mark :on) monitor)
  "SNAPSHOT with MARK, :on or NIL, as the :minimised mark of ITEM, a window or a
container id, in the context of ID: in its tree, or on its float. MONITOR says which
cell (MONITOR-CELL)."
  (flet ((marked (marks) (with-mark marks :minimised mark)))
    (let* ((cell (monitor-cell (event-context snapshot id) monitor))
           (tree (cell-facts-tree cell))
           (floating (cell-facts-floating cell)))
      (if (find item floating :key #'child-item)
          (with-cell snapshot id monitor
            :floating (loop for entry in floating
                            collect (if (eq item (child-item entry))
                                        (child-with entry :marks (marked (child-marks entry)))
                                        entry)))
          (with-cell snapshot id monitor
            :tree (tree-set-marks tree (or (and (stringp item) (find-container tree item)) item)
                                  #'marked))))))

;;; Zoom marks

(defun with-zoom-mark (snapshot id window zoom mark &optional monitor)
  "SNAPSHOT with MARK, :on, :off or NIL, as the ZOOM mark (:fullscreen or
:maximized) of WINDOW's occurrence in the context of ID, in the cell MONITOR says
\(MONITOR-CELL)."
  (let ((cell (monitor-cell (event-context snapshot id) monitor)))
    (multiple-value-bind (tree floating)
        (with-occurrence-marks (cell-facts-tree cell) (cell-facts-floating cell)
                               window (lambda (marks) (with-mark marks zoom mark)))
      (with-cell snapshot id monitor :tree tree :floating floating))))

;;; Two monitors

(defun two-monitor-snapshot (&key (near '(share-h () a)) (far '(share-h () b c)) monitors)
  "Contexts ctxa and ctxb, each with a cell for the monitors \"mana\" and \"manb\": ctxa's
hold the trees NEAR and FAR, ctxb's are empty. MONITORS as for SNAPSHOT-OF, by default mana
on DP-1, used last, and manb on DP-2 to its right."
  (snapshot-of
   :contexts (list (list :cells (list (list :tree near) (list :monitor "manb" :tree far)))
                   (list :cells (list '() (list :monitor "manb"))))
   :monitors (or monitors (list '(:connector "DP-1")
                                (list :id "manb" :connector "DP-2"
                                      :rect (rect 100 0 100 100))))))

(defun decoded-line (line)
  "LINE decoded to a jzon value."
  (com.inuoe.jzon:parse line))

;;; The event vocabulary checked against the table

(defun type-holds-p (type value)
  "True when VALUE is of a field TYPE of the event table."
  (if (consp type)
      (ecase (first type)
        (:item (or (null value) (item-holds-p (rest type) value)))
        (:items (and (listp value)
                     (every (lambda (each) (item-holds-p (rest type) each))
                            value))))
      (case type
        (:id (stringp value))
        (:string (or (null value) (stringp value)))
        (:integer (or (null value) (integerp value)))
        (:boolean (member value '(t nil)))
        (:time (or (null value) (integerp value)))
        (:symbol (symbolp value))
        ((:ids :strings) (and (listp value) (every #'stringp value)))
        (:attributes (or (null value) (attribute-record-p value))))))

(defun item-holds-p (fields item)
  "True when ITEM is a plist of FIELDS, in order, each of its type. Of the ids only a pad's
may be NIL: a display need not show one."
  (and (alexandria:proper-list-p item)
       (= (length item) (* 2 (length fields)))
       (loop for (name type) in fields
             for (key value) on item by #'cddr
             always (and (eq key name)
                         (or (type-holds-p type value)
                             (and (eq key :pad) (null value)))))))

(defun event-of-the-table-p (event)
  "True when EVENT's name is in *EVENT-TABLE* and its facts are the row's
fields, in order, each of its type."
  (let ((row (assoc (first event) *event-table*)))
    (and row (item-holds-p (rest row) (rest event)))))

;;; One change for each event condition

(defun event-changes (base)
  "One entry (DESCRIPTION SNAPSHOT . EXPECTED-EVENTS) for each condition of the
event table, each snapshot differing from BASE in that one fact. The event the entry is
named after comes last; an OUTPUTS event comes before it when the display shows another
context or pad."
  (let ((a (event-context base "ctxa"))
        (b (event-context base "ctxb"))
        (c (event-context base "ctxc"))
        (d (event-context base "ctxd"))
        (e (event-context base "k3m9q2x")))
    (list
     (list "outputs: held on the context it shows"
           (with-monitor base "mana" :held "ctxa")
           (outputs-changed (output-said :held t)))
     (list "outputs: moved"
           (with-monitor base "mana" :rect (rect 20 -10 100 100))
           (outputs-changed (output-said :x 20 :y -10)))
     (list "outputs: another size"
           (with-monitor base "mana" :rect (rect 0 0 200 50))
           (outputs-changed (output-said :width 200 :height 50)))
     (list "outputs: another description"
           (with-monitor base "mana" :description "Far")
           (outputs-changed (output-said :description "Far")))
     (list "outputs: another connector"
           (with-monitor base "mana" :connector "DP-3")
           (outputs-changed (output-said :name "DP-3")))
     (list "outputs: another pad, shown"
           (with-pad base (pad-literal :id "b8r5y3z"))
           (outputs-changed (output-said :pad "b8r5y3z")))
     (list "outputs: disconnected"
           (with-monitor base "mana" :connected-p nil)
           (outputs-changed))
     (list "config-loaded"
           (snapshot-with base
                          :run (run-literal :config-loaded 1796629200000))
           (list :config-loaded :config-loaded 1796629200000))
     (list "context-opened"
           (with-event-context-added base (new-context "ctxz" 9))
           (list :context-opened
                 :context (new-context-said "ctxz" 4)))
     (list "context-closed"
           (without-event-context base "ctxc")
           (list :context-closed :context (context-said "ctxc")))
     (list "context-renamed: a name"
           (with-event-context base "ctxb" :name "chat")
           (list :context-renamed :context (context-said "ctxb" :name "chat")))
     (list "context-renamed: no name"
           (with-event-context base "ctxa" :name nil)
           (list :context-renamed :context (context-said "ctxa" :name nil)))
     (list "context-renamed: case"
           (with-event-context base "ctxa" :name "Mail")
           (list :context-renamed :context (context-said "ctxa" :name "Mail")))
     (list "context-changed"
           (with-event-context base "ctxa" :attributes '(("role" . "work")))
           (list :context-changed
                 :context (context-said "ctxa" :attributes '(("role" . "work")))))
     (list "contexts-reordered"
           (with-event-context base "ctxa" :ordinal 1)
           (list :contexts-reordered :contexts '("ctxa" "ctxb" "ctxc")))
     (list "window-opened"
           (with-new-window base 'q)
           (list :window-opened :window (window-said 'q)))
     (list "window-closed"
           (without-event-window base 'o)
           (list :window-closed :window (window-said 'o)))
     (list "window-title"
           (with-event-window base 'a :title "a new title")
           (list :window-title :window (window-said 'a :title "a new title")))
     (list "window-changed: app id"
           (with-event-window base 'a :app-id "a new app")
           (list :window-changed :window (window-said 'a :app-id "a new app")))
     (list "window-changed: attributes"
           (with-event-window base 'a :attributes '(("role" . "notes")))
           (list :window-changed
                 :window (window-said 'a :attributes '(("role" . "notes")))))
     (list "window-changed: another display"
           (with-event-window base 'a :output "DP-2")
           (list :window-changed :window (window-said 'a :output "DP-2")))
     (list "window-attached"
           (with-floating base "ctxc" 'g)
           (list :window-attached
                 :window (window-said 'g :contexts '("ctxa" "ctxc"))
                 :context (context-said "ctxc")))
     (list "window-detached"
           (with-floating base "ctxb" 'f :present nil)
           (list :window-detached
                 :window (window-said 'f :contexts '("ctxa" "ctxd"))
                 :context (context-said "ctxb")))
     (list "window-minimised"
           (with-minimised base "ctxa" 'a)
           (list :window-minimised
                 :window (window-said 'a :minimised '("ctxa"))
                 :context (context-said "ctxa") :output "DP-1"))
     (list "window-restored"
           (with-minimised base "k3m9q2x" 'p nil)
           (list :window-restored
                 :window (window-said 'p :minimised '())
                 :context (context-said "k3m9q2x") :output "DP-1"))
     (list "window-zoomed: a tile marked"
           (with-zoom-mark base "ctxa" 'a :maximized :on)
           (list :window-zoomed
                 :window (window-said 'a :maximised '("ctxa"))
                 :context (context-said "ctxa") :output "DP-1" :zoom :maximised))
     (list "window-zoomed: a float marked"
           (with-zoom-mark base "ctxa" 'f :fullscreen :on)
           (list :window-zoomed
                 :window (window-said 'f :fullscreen '("ctxa"))
                 :context (context-said "ctxa") :output "DP-1" :zoom :fullscreen))
     (list "window-zoomed: a fullscreen request"
           (with-event-window base 'a :fullscreen-requested-p t)
           (list :window-zoomed
                 :window (window-said 'a :fullscreen '("ctxa"))
                 :context (context-said "ctxa") :output "DP-1" :zoom :fullscreen))
     (list "window-zoomed: a maximise request"
           (with-event-window base 'a :maximize-requested-p t)
           (list :window-zoomed
                 :window (window-said 'a :maximised '("ctxa"))
                 :context (context-said "ctxa") :output "DP-1" :zoom :maximised))
     (list "layout-changed"
           (with-event-context
            base "ctxb"
            :tree (container-with-rule (only-tree b) 'share-h))
           (list :layout-changed
                 :context (context-said "ctxb")
                 :output "DP-1"
                 :containers (list (list :id "225" :rule 'share-h))))
     (list "context-switched"
           (snapshot-with base :contexts (list b a c d e))
           (outputs-changed (output-said :context "ctxb"))
           (list :context-switched :context (context-said "ctxb")
                 :since nil :lasted nil))
     (list "tier-changed: floats"
           (with-event-context base "ctxa" :floats-shown-p nil)
           (list :tier-changed :tier :floats :shown nil))
     (list "tier-changed: pinned"
           (with-event-context base "ctxd" :floats-shown-p nil)
           (list :tier-changed :tier :pinned :shown nil))
     (list "tier-changed: pad hidden"
           (with-pad base (pad-literal :shown nil))
           (outputs-changed (output-said :pad nil))
           (list :tier-changed :tier :pad :shown nil))
     (list "tier-changed: no pad"
           (with-pad base nil)
           (outputs-changed (output-said :pad nil))
           (list :tier-changed :tier :pad :shown nil))
     (list "idle: no input for a while"
           (snapshot-with base :idleness '(:idle t :since 1796629200000))
           (list :idle :idle t :since 1796629200000 :lasted nil))
     (list "keymap: another mode"
           (snapshot-with base :keymap (keymap-literal :name 'other-mode))
           (list :keymap :name 'other-mode :exit :sticky :cancel '("F12")
                         :passthrough nil :doc "A test mode."))
     (list "keymap: passthrough"
           (snapshot-with base :keymap (keymap-literal :cancel '() :passthrough t))
           (list :keymap :name 'test-mode :exit :sticky :cancel '()
                         :passthrough t :doc "A test mode."))
     (list "keymap: root"
           (snapshot-with base :keymap (keymap-literal :name '*root-keymap* :exit nil
                                                       :cancel '() :doc nil))
           (list :keymap :name '*root-keymap* :exit nil :cancel '()
                         :passthrough nil :doc nil))
     (list "focused-container: another rule"
           (snapshot-with base :focused-container (focused-container-literal :rule 'share-v))
           (list :focused-container :container (focused-container-literal :rule 'share-v)))
     (list "focused-container: none"
           (snapshot-with base :focused-container nil)
           (list :focused-container :container nil))
     (list "focus: window"
           (snapshot-with base :keyboard (keyboard-literal :window 'b))
           (list :focus
                 :window (window-said 'b)
                 :context (context-said "ctxa")
                 :layer nil :locked nil
                 :since nil :lasted nil))
     (list "focus: no window"
           (snapshot-with base :keyboard (keyboard-literal :window nil))
           (list :focus
                 :window nil
                 :context (context-said "ctxa")
                 :layer nil :locked nil
                 :since nil :lasted nil))
     (list "focus: context"
           (snapshot-with base :keyboard (keyboard-literal :context "ctxb"))
           (list :focus
                 :window (window-said 'a)
                 :context (context-said "ctxb")
                 :layer nil :locked nil
                 :since nil :lasted nil))
     (list "focus: no context"
           (snapshot-with base :keyboard (keyboard-literal :context nil))
           (list :focus
                 :window (window-said 'a)
                 :context nil
                 :layer nil :locked nil
                 :since nil :lasted nil))
     (list "focus: layer"
           (snapshot-with base :keyboard (keyboard-literal :layer t))
           (list :focus
                 :window (window-said 'a)
                 :context (context-said "ctxa")
                 :layer t :locked nil
                 :since nil :lasted nil))
     (list "focus: locked"
           (snapshot-with base :keyboard (keyboard-literal :locked t))
           (list :focus
                 :window (window-said 'a)
                 :context (context-said "ctxa")
                 :layer nil :locked t
                 :since nil :lasted nil)))))

;;; Changes that send no event

(defun silent-changes (base)
  "One entry (DESCRIPTION SNAPSHOT) for each change that is published but sends
no event."
  (let* ((floating (only-floating (event-context base "ctxa")))
         (contexts (snapshot-contexts base))
         (copied (fresh-copy base)))
    (flet ((with-tree (function)
             (with-event-context-tree base "ctxa" function))
           (with-floating-entry (window function)
             (with-event-context
              base "ctxa"
              :floating (mapcar (lambda (entry)
                                  (if (eq (child-item entry) window)
                                      (funcall function entry)
                                      entry))
                                floating))))
      (append
       (list
        (list "a context's new-window policy"
              (with-event-context base "ctxa" :policy :last))
        (list "a context's visited flag"
              (with-event-context base "ctxa" :visited-p nil))
        (list "a context's floats hidden, not the current one's"
              (with-event-context base "ctxb" :floats-shown-p nil))
        (list "a zoom mark on a window's other occurrence"
              (with-zoom-mark base "ctxb" 'f :maximized :off))
        (list "a context's own style"
              (with-event-context base "ctxa" :style-changes '(:title-bars t)))
        (list "a float moved"
              (with-event-window base 'f :box (rect 20 30 100 100)))
        (list "a float resized"
              (with-event-window base 'f :box (rect 0 0 120 140)))
        (list "the floats restacked"
              (with-event-context base "ctxa" :floating (reverse floating)))
        (list "a float's weight"
              (with-floating-entry
               'g (lambda (entry) (child-with entry :weight 2))))
        (list "the remembered focus in another order"
              (snapshot-with base :focus (reverse (snapshot-focus base))))
        (list "the remembered order after the current context"
              (snapshot-with
               base :contexts (cons (first contexts) (reverse (rest contexts)))))
        (list "every value copied"
              (snapshot-with
               copied
               :contexts
               (mapcar (lambda (context)
                         (context-with
                          context
                          :tree (deep-copied-tree
                                 (only-tree context))))
                       (snapshot-contexts copied)))))
       (list (list "a window that goes out of sight"
                   (with-event-window base 'a :output nil))
             (list "a window that comes into sight"
                   (with-event-window base 'b :output "DP-1"))
             (list "the pad's keyboard flag"
                   (with-pad base (pad-literal :keyboard nil))))))))

