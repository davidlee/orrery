;;;; Events: the vocabulary, the change events of two snapshots, and the lines
;;;; of the event stream. Pure: CHANGE-EVENTS runs on a subscriber's thread and
;;;; reads only the two immutable snapshots. See design § From two snapshots to
;;;; events, § The wire.

(in-package #:orrery.model)

(defparameter *event-table*
  (let* ((context '(:item (:id :id) (:name :string) (:position :integer) (:role :symbol)
                         (:attributes :attributes)))
         (window '(:item (:id :id) (:app-id :string) (:title :string)
                         (:identifier :string) (:pid :integer)
                         (:width :integer) (:height :integer)
                         (:contexts :ids) (:minimised :ids)
                         (:fullscreen :ids) (:maximised :ids)
                         (:output :string)
                         (:attributes :attributes)
                         (:classifications :attributes)
                         (:classification-sources :attributes)))
         (outputs '(:items (:name :string) (:description :string)
                           (:x :integer) (:y :integer)
                           (:width :integer) (:height :integer)
                           (:context :id) (:held :boolean)
                           (:focused :boolean) (:pad :id)))
         (keymap '((:name :symbol) (:exit :symbol) (:cancel :strings)
                   (:passthrough :boolean) (:doc :string)))
         (container '(:item (:id :id) (:rule :symbol)))
         (focused-container `((:container ,container)))
         (focus `((:window ,window)
                  (:context ,context)
                  (:layer :boolean)
                  (:locked :boolean)
                  (:since :time)))
         (idle '((:idle :boolean) (:since :time))))
    `((:snapshot
       (:started :time)
       (:restored :boolean)
       (:river-session :string)
       (:config-loaded :time)
       (:contexts (:items ,@(rest context)))
       (:windows (:items ,@(rest window)))
       (:outputs ,outputs)
       (:current ,context)
       (:current-since :time)
       (:keymap (:item ,@keymap))
       (:focused-container (:item ,@focused-container))
       (:focus (:item ,@focus))
       (:tiers (:items (:tier :symbol) (:shown :boolean)))
       (:idle (:item ,@idle)))
      (:config-loaded (:config-loaded :time))
      (:context-opened (:context ,context))
      (:outputs (:outputs ,outputs))
      (:context-closed (:context ,context))
      (:context-renamed (:context ,context))
      (:context-changed (:context ,context))
      (:contexts-reordered (:contexts :ids))
      (:window-opened (:window ,window))
      (:window-closed (:window ,window))
      (:window-title (:window ,window))
      (:window-changed (:window ,window))
      (:window-attached (:window ,window) (:context ,context))
      (:window-detached (:window ,window) (:context ,context))
      (:window-minimised (:window ,window) (:context ,context) (:output :string))
      (:window-restored (:window ,window) (:context ,context) (:output :string))
      (:window-zoomed (:window ,window) (:context ,context) (:output :string)
                      (:zoom :symbol))
      (:layout-changed (:context ,context) (:output :string)
                       (:containers (:items ,@(rest container))))
      (:context-switched (:context ,context) (:since :time) (:lasted :integer))
      (:tier-changed (:tier :symbol) (:shown :boolean))
      (:idle ,@idle (:lasted :integer))
      (:keymap ,@keymap)
      (:focused-container ,@focused-container)
      (:focus ,@focus (:lasted :integer))
      (:stopping)))
  "The event vocabulary: each row is an event name and its fields, each a field
name and a type. The encoder reads it, and the tests check every event against
it.")

;;; Reading a snapshot

(defun sequence-p (context)
  "True when CONTEXT is a sequence context, not an overlay."
  (eq (live-context-role context) :sequence))

(defun sequence-contexts (snapshot)
  "The :sequence contexts of SNAPSHOT, in display order: by ordinal."
  ;; REMOVE-IF-NOT may share structure with the snapshot; keep the copy to SORT.
  (sort (copy-list (remove-if-not #'sequence-p (snapshot-contexts snapshot)))
        #'< :key #'live-context-ordinal))

(defun context-order (snapshot)
  "The contexts of SNAPSHOT in display order: the :sequence ones by ordinal,
then the others in the snapshot's order."
  (let ((contexts (snapshot-contexts snapshot)))
    (append (sequence-contexts snapshot)
            (remove-if #'sequence-p contexts))))

(defun snapshot-context (snapshot id)
  "The context of SNAPSHOT whose id is ID, or NIL."
  (and id (find id (snapshot-contexts snapshot)
                :key #'live-context-id :test #'equal)))

(defun snapshot-window-facts (snapshot window)
  "The live-window-facts SNAPSHOT holds for WINDOW, or NIL."
  (cdr (assoc window (snapshot-windows snapshot) :test #'eq)))

(defun context-fact (snapshot context)
  "The CONTEXT plist of CONTEXT in SNAPSHOT: id, name, its 1-based place in
sequence order (NIL for an overlay), role and attributes; NIL for a NIL
context."
  (when context
    (let ((position (position context (sequence-contexts snapshot) :test #'eq)))
      (list :id (live-context-id context)
            :name (live-context-name context)
            :position (and position (1+ position))
            :role (live-context-role context)
            :attributes (live-context-attributes context)))))

(defun context-fact-in (new old id)
  "The CONTEXT plist for context ID from NEW when NEW has it, else from OLD."
  (let ((context (snapshot-context new id)))
    (if context
        (context-fact new context)
        (context-fact old (snapshot-context old id)))))

(defun window-keys (snapshot)
  "The windows of SNAPSHOT, in snapshot order."
  (mapcar #'car (snapshot-windows snapshot)))

(defun cell-facts-windows (cell)
  "The windows CELL, a live context's, holds: its tree's, then its floating list's."
  (append (tree-windows (cell-facts-tree cell))
          (floating-windows (cell-facts-floating cell))))

(defun context-windows (context)
  "The distinct windows CONTEXT holds in any cell, cell by cell (CELL-FACTS-WINDOWS)."
  (remove-duplicates (loop for cell in (live-context-cells context)
                           append (cell-facts-windows cell))
                     :test #'eq :from-end t))

(defun cell-facts-suppressed-windows (cell)
  "The windows minimised in CELL (see SUPPRESSED-WINDOWS)."
  (suppressed-windows (cell-facts-tree cell) (cell-facts-floating cell)))

(defun snapshot-requested-p (snapshot)
  "A function of a window and a zoom, :fullscreen or :maximized: whether
SNAPSHOT's facts say the window's client asked for that zoom."
  (lambda (window zoom)
    (let ((facts (snapshot-window-facts snapshot window)))
      (and facts
           (ecase zoom
             (:fullscreen (window-facts-fullscreen-requested-p facts))
             (:maximized (window-facts-maximize-requested-p facts)))))))

(defun cell-facts-zoom (snapshot cell window)
  "The zoom WINDOW shows in CELL of SNAPSHOT (HELD-ZOOM), by its name on the
wire: :fullscreen, :maximised or :none; NIL when CELL does not hold WINDOW."
  (let ((zoom (held-zoom (cell-facts-tree cell) (cell-facts-floating cell)
                         window (snapshot-requested-p snapshot))))
    (if (eq zoom :maximized) :maximised zoom)))

(defun snapshot-monitor (snapshot id)
  "The monitor of SNAPSHOT whose id is ID, or NIL."
  (find id (snapshot-monitors snapshot) :key #'monitor-facts-id :test #'equal))

(defun snapshot-focused-monitor (snapshot)
  "The focused monitor of SNAPSHOT (FOCUSED-AMONG)."
  (focused-among (snapshot-monitors snapshot)
                 :connected-p #'live-monitor-connected-p :host #'monitor-facts-host))

(defun monitor-shown-context (snapshot monitor)
  "The context MONITOR of SNAPSHOT shows (SHOWN-CONTEXT): the one it holds, else the first
:sequence context in snapshot order; NIL when there is none."
  (shown-context (snapshot-context snapshot (monitor-facts-held monitor))
                 (find-if #'sequence-p (snapshot-contexts snapshot))))

(defun monitor-shown-pad (monitor)
  "The id of the pad MONITOR, a live-monitor, shows, or NIL."
  (destructuring-bind (&key id shown &allow-other-keys) (monitor-facts-pad monitor)
    (and shown id)))

(defun current-context (snapshot)
  "The current context of SNAPSHOT: the one its focused monitor shows
\(MONITOR-SHOWN-CONTEXT)."
  (monitor-shown-context snapshot (snapshot-focused-monitor snapshot)))

(defun snapshot-tier-shown-p (snapshot tier)
  "True when SNAPSHOT shows TIER, a member of *TIER-NAMES*, as TIER-SHOWN-P
answers for a running WM: the current context's floats, the pinned context's,
or the focused monitor's current pad."
  (flet ((floats-shown-p (context)
           (and context (live-context-floats-shown-p context) t)))
    (ecase tier
      (:floats (floats-shown-p (current-context snapshot)))
      (:pinned (floats-shown-p (find :pinned (snapshot-contexts snapshot)
                                     :key #'live-context-role)))
      (:pad (and (monitor-shown-pad (snapshot-focused-monitor snapshot)) t)))))

(defun tiers-fact (snapshot)
  "The TIERS items of SNAPSHOT: each of *TIER-NAMES* and whether it is shown."
  (loop for tier in *tier-names*
        collect (list :tier tier :shown (snapshot-tier-shown-p snapshot tier))))

(defun outputs-fact (snapshot)
  "The OUTPUTS items of SNAPSHOT: one for each connected monitor, in the order
MONITORS-BY-POSITION gives, with its connector, its description and its rect, the id of the
context it shows and whether it holds that, whether it is the focused one, and the id of the
pad it shows. The OUTPUTS query serves these too."
  (loop with focused = (snapshot-focused-monitor snapshot)
        for monitor in (monitors-by-position
                        (loop for monitor in (snapshot-monitors snapshot)
                              when (live-monitor-connected-p monitor)
                                collect (cons monitor (live-monitor-rect monitor))))
        for rect = (live-monitor-rect monitor)
        for context = (monitor-shown-context snapshot monitor)
        collect (list :name (monitor-facts-connector monitor)
                      :description (monitor-facts-description monitor)
                      :x (rect-x rect) :y (rect-y rect)
                      :width (rect-width rect) :height (rect-height rect)
                      :context (and context (live-context-id context))
                      :held (and (monitor-facts-held monitor) t)
                      :focused (eq monitor focused)
                      :pad (monitor-shown-pad monitor))))

(defun context-ids-with (snapshot cell-test)
  "The ids of the contexts of SNAPSHOT with a cell CELL-TEST accepts, in display order."
  (loop for context in (context-order snapshot)
        when (some cell-test (live-context-cells context))
          collect (live-context-id context)))

(defun window-marks-fact (snapshot window)
  "The ids of the contexts of SNAPSHOT where WINDOW is minimised, fullscreen or maximised in
any cell, each list in display order, as the plist WINDOW-FACT has of them."
  (flet ((zoomed (zoom)
           (context-ids-with
            snapshot (lambda (cell) (eq zoom (cell-facts-zoom snapshot cell window))))))
    (list :minimised (context-ids-with
                      snapshot
                      (lambda (cell) (member window (cell-facts-suppressed-windows cell))))
          :fullscreen (zoomed :fullscreen)
          :maximised (zoomed :maximised))))

(defun window-fact (snapshot window)
  "The WINDOW plist for WINDOW in SNAPSHOT: id, app id, title, identifier, pid and
reported size, the ids of its contexts and of those where it is minimised,
fullscreen or maximised, all in display order, the connector of the display that
shows it, attributes, classifications and their
sources; NIL for a NIL window or one SNAPSHOT has no facts for."
  (let ((facts (and window (snapshot-window-facts snapshot window))))
    (when facts
      `(:id ,(window-facts-id facts)
        :app-id ,(live-window-facts-app-id facts)
        :title ,(live-window-facts-title facts)
        :identifier ,(window-facts-identifier facts)
        :pid ,(live-window-facts-pid facts)
        :width ,(window-facts-width facts)
        :height ,(window-facts-height facts)
        :contexts ,(context-ids-with
                    snapshot (lambda (cell) (member window (cell-facts-windows cell))))
        ,@(window-marks-fact snapshot window)
        :output ,(live-window-facts-output facts)
        :attributes ,(window-facts-attributes facts)
        :classifications ,(live-window-facts-classifications facts)
        :classification-sources ,(live-window-facts-classification-sources facts)))))

(defun next-linger (linger fact instant margin)
  "The linger after LINGER, or after none, when FACT holds at INSTANT: LINGER
itself while FACT is its own. Otherwise (:fact FACT :since SINCE :before BEFORE),
BEFORE being (:fact F :since S :left INSTANT) from LINGER, or NIL after none.
SINCE is INSTANT, unless FACT is the one before LINGER's and was left no more
than MARGIN ago: a return within the margin continues that linger, and only one
fact back is remembered. Facts compare with EQUAL; times are milliseconds."
  (if (and linger (equal fact (getf linger :fact)))
      linger
      (let ((before (getf linger :before)))
        (list :fact fact
              :since (if (and before
                              (equal fact (getf before :fact))
                              (<= (- instant (getf before :left)) margin))
                         (getf before :since)
                         instant)
              :before (and linger
                           (list :fact (getf linger :fact)
                                 :since (getf linger :since)
                                 :left instant))))))

(defun linger-lasted (linger)
  "How long the fact before LINGER's lasted, in milliseconds, a gap it continued
across included; NIL when none came before."
  (let ((before (getf linger :before)))
    (and before (- (getf before :left) (getf before :since)))))

(defun stamp-lingers (old new instant margin)
  "NEW with its lingers: those of OLD, a snapshot or NIL, moved on by
NEXT-LINGER at INSTANT with MARGIN, the focus to NEW's keyboard and the context
to the id of its current context."
  (let ((lingers (and old (snapshot-lingers old)))
        (current (current-context new)))
    (flet ((moved (which fact)
             (next-linger (getf lingers which) fact instant margin)))
      (snapshot-with new
                     :lingers (list :focus (moved :focus (snapshot-keyboard new))
                                    :context (moved :context
                                                    (and current
                                                         (live-context-id current))))))))

(defun snapshot-linger (snapshot which)
  "SNAPSHOT's linger of WHICH, :FOCUS or :CONTEXT, or NIL."
  (getf (snapshot-lingers snapshot) which))

(defun focus-fact (snapshot)
  "The focus fields of SNAPSHOT from its keyboard: the window and context
items, or NIL, the layer and locked flags, and since when."
  (let ((keyboard (snapshot-keyboard snapshot)))
    (list :window (window-fact snapshot (getf keyboard :window))
          :context (context-fact snapshot
                                 (snapshot-context snapshot
                                                   (getf keyboard :context)))
          :layer (getf keyboard :layer)
          :locked (getf keyboard :locked)
          :since (getf (snapshot-linger snapshot :focus) :since))))

(defun snapshot-event (snapshot)
  "The snapshot event describing SNAPSHOT."
  (let ((run (snapshot-run snapshot))
        (current (current-context snapshot)))
    (list :snapshot
          :started (getf run :started)
          :restored (getf run :restored)
          :river-session (getf run :river-session)
          :config-loaded (getf run :config-loaded)
          :contexts (mapcar (lambda (context) (context-fact snapshot context))
                            (context-order snapshot))
          :windows (mapcar (lambda (entry) (window-fact snapshot (car entry)))
                           (snapshot-windows snapshot))
          :outputs (outputs-fact snapshot)
          :current (context-fact snapshot current)
          :current-since (getf (snapshot-linger snapshot :context) :since)
          :keymap (snapshot-keymap snapshot)
          :focused-container (list :container (snapshot-focused-container snapshot))
          :focus (focus-fact snapshot)
          :tiers (tiers-fact snapshot)
          :idle (snapshot-idleness snapshot))))

;;; Comparing snapshots

(defun contexts-in-both (old new)
  "The contexts both OLD and NEW hold, in NEW's display order."
  (also-in (context-order new) (context-order old) :key #'live-context-id))

(defun windows-in-both (old new)
  "The windows both OLD and NEW hold, in NEW's snapshot order."
  (also-in (window-keys new) (window-keys old) :test #'eq))

(defun contexts-only-in (new old)
  "The contexts NEW holds that OLD lacks, in NEW's display order."
  (only-in (context-order new) (context-order old) :key #'live-context-id))

(defun windows-only-in (new old)
  "The windows NEW holds that OLD lacks, in NEW's snapshot order."
  (only-in (window-keys new) (window-keys old) :test #'eq))

(defun differing (items old-facts new-facts readers)
  "The items of ITEMS whose READERS' values on OLD-FACTS and NEW-FACTS differ."
  (remove-if (lambda (item)
               (let ((before (funcall old-facts item))
                     (after (funcall new-facts item)))
                 (every (lambda (reader)
                          (equal (funcall reader before)
                                 (funcall reader after)))
                        readers)))
             items))

(defun contexts-differing (old new &rest readers)
  "The contexts both OLD and NEW hold whose READERS' values differ, in NEW's
display order."
  (differing (contexts-in-both old new)
             (lambda (context)
               (snapshot-context old (live-context-id context)))
             #'identity readers))

(defun windows-differing (old new &rest readers)
  "The windows both OLD and NEW hold whose READERS' values differ, in NEW's
snapshot order."
  (differing (windows-in-both old new)
             (lambda (window) (snapshot-window-facts old window))
             (lambda (window) (snapshot-window-facts new window))
             readers))

(defun untold-mark-windows (old new told)
  "The windows both OLD and NEW hold whose WINDOW-MARKS-FACT differs, the order of its ids
aside, and that none of TOLD, events of windows, describes."
  (let ((ids (loop for (nil . facts) in told collect (getf (getf facts :window) :id))))
    (remove-if (lambda (window)
                 (or (member (window-facts-id (snapshot-window-facts new window)) ids
                             :test #'equal)
                     (loop for (nil before) on (window-marks-fact old window) by #'cddr
                           for (nil after) on (window-marks-fact new window) by #'cddr
                           never (set-exclusive-or before after :test #'equal))))
               (windows-in-both old new))))

(defun changed-windows (old new told)
  "The windows both OLD and NEW hold that are to be told as changed, in NEW's snapshot
order: those whose app id, attributes, classifications or their sources differ, those that
went from one display to another, and those whose marks differ though no event of TOLD says
so (UNTOLD-MARK-WINDOWS). One that only comes into sight, or goes out of it, went nowhere."
  (flet ((output (snapshot window)
           (live-window-facts-output (snapshot-window-facts snapshot window))))
    (also-in (windows-in-both old new)
             (append (untold-mark-windows old new told)
                     (windows-differing old new
                                        #'live-window-facts-app-id
                                        #'window-facts-attributes
                                        #'live-window-facts-classifications
                                        #'live-window-facts-classification-sources)
                     (remove-if-not (lambda (window)
                                      (and (output old window) (output new window)))
                                    (windows-differing old new #'live-window-facts-output)))
             :test #'eq)))

(defun sequence-ids (snapshot)
  "The ids of SNAPSHOT's :sequence contexts in display order."
  (mapcar #'live-context-id (sequence-contexts snapshot)))

(defun container-changed-p (old new)
  "True when containers OLD and NEW differ in rule, params, or their children's
number, weights, widths or items (by SAME-ITEM-P). Marks are not compared."
  (or (not (eq (container-rule old) (container-rule new)))
      (not (equal (container-params old) (container-params new)))
      (let ((old-children (container-children old))
            (new-children (container-children new)))
        (or (/= (length old-children) (length new-children))
            (some (lambda (one other)
                    (or (not (eql (child-weight one) (child-weight other)))
                        (not (eql (child-width one) (child-width other)))
                        (not (same-item-p (child-item one)
                                          (child-item other)))))
                  old-children new-children)))))

(defun changed-containers (old-tree new-tree)
  "The containers of NEW-TREE that are new or changed from OLD-TREE, depth
first, root first; marks are not compared."
  (let ((before (make-hash-table :test #'equal)))
    (dolist (container (tree-containers old-tree))
      (setf (gethash (container-id container) before) container))
    (remove-if (lambda (container)
                 (let ((old (gethash (container-id container) before)))
                   (and old (not (container-changed-p old container)))))
               (tree-containers new-tree))))

;;; Change events, in the design's order

(defun config-loaded-events (old new)
  "The config_loaded event when the config load time differs."
  (let ((before (getf (snapshot-run old) :config-loaded))
        (after (getf (snapshot-run new) :config-loaded)))
    (unless (eql before after)
      (list (list :config-loaded :config-loaded after)))))

(defun context-events (name snapshot contexts)
  "A list of events named NAME, one for each of CONTEXTS as its context,
described by SNAPSHOT."
  (loop for context in contexts
        collect (list name :context (context-fact snapshot context))))

(defun window-events (name snapshot windows)
  "A list of events named NAME, one for each of WINDOWS as its window,
described by SNAPSHOT."
  (loop for window in windows
        collect (list name :window (window-fact snapshot window))))

(defun outputs-events (old new)
  "The outputs event, with every item of NEW, when any item of OUTPUTS-FACT differs."
  (let ((outputs (outputs-fact new)))
    (unless (equal (outputs-fact old) outputs)
      (list (list :outputs :outputs outputs)))))

(defun contexts-reordered-events (old new)
  "The contexts_reordered event when the sequence contexts both snapshots hold
are in a different order; it lists every sequence context of NEW."
  (let ((old-order (sequence-ids old))
        (new-order (sequence-ids new)))
    (unless (equal (also-in old-order new-order)
                   (also-in new-order old-order))
      (list (list :contexts-reordered :contexts new-order)))))

(defun context-gains (gained other)
  "The contexts of GAINED with the windows each holds that the context of the
same id in OTHER, when it has one, does not: (context windows) for those with
any, in display order."
  (loop for context in (context-order gained)
        for other-context = (snapshot-context other (live-context-id context))
        for windows = (only-in (context-windows context)
                               (and other-context (context-windows other-context))
                               :test #'eq)
        when windows
          collect (list context windows)))

;; Only windows in both snapshots have these events: an opened or closed
;; window's whole fact is already in its opened or closed event.
(defun window-context-events (name old new gains)
  "The events NAME for GAINS, ((context windows [cell]) ...): one for each window both
snapshots hold and each entry it is listed in; a closed context's facts come from OLD. An
entry for one cell gives its output too (CELL-OUTPUT)."
  (loop for window in (windows-in-both old new)
        append (loop for (context gained cell) in gains
                     when (member window gained :test #'eq)
                       collect `(,name
                                 :window ,(window-fact new window)
                                 :context ,(context-fact-in new old (live-context-id context))
                                 ,@(and cell (list :output (cell-output new cell)))))))

(defun window-attachment-events (old new)
  "The window_attached events, then the window_detached events."
  (append (window-context-events :window-attached old new (context-gains new old))
          (window-context-events :window-detached old new (context-gains old new))))

(defun cell-output (snapshot cell)
  "The output an event about CELL, a cell-facts, names: the connector of its monitor as
SNAPSHOT has that, connected or not."
  (monitor-facts-connector (snapshot-monitor snapshot (cell-facts-monitor cell))))

(defun cells-with-twins (old new)
  "(context cell twin) for each cell of each context both snapshots hold, in NEW's display
order: the context and the cell in NEW, and the cell OLD has for the same monitor, by its
id, or NIL."
  (loop for context in (contexts-in-both old new)
        for before = (live-context-cells (snapshot-context old (live-context-id context)))
        append (loop for cell in (live-context-cells context)
                     collect (list context cell
                                   (find (cell-facts-monitor cell) before
                                         :key #'cell-facts-monitor :test #'equal)))))

(defun suppression-gains (gained other)
  "For each of CELLS-WITH-TWINS that OTHER has too, the context with the windows minimised
in GAINED's cell and held open in OTHER's, and that cell: (context windows cell)."
  (loop for (context cell twin) in (cells-with-twins other gained)
        when twin
          collect (list context
                        (only-in (also-in (cell-facts-suppressed-windows cell)
                                          (cell-facts-windows twin) :test #'eq)
                                 (cell-facts-suppressed-windows twin)
                                 :test #'eq)
                        cell)))

(defun window-suppression-events (old new)
  "The window_minimised events, then the window_restored events. A window that
arrives minimised, or leaves where it was minimised, has none."
  (append (window-context-events :window-minimised old new (suppression-gains new old))
          (window-context-events :window-restored old new (suppression-gains old new))))

(defun window-zoom-events (old new)
  "The window_zoomed events: one for each window both snapshots hold and each of
CELLS-WITH-TWINS holding it in both where its zoom differs, the window's order outer.
A window that arrives zoomed, or leaves where it was zoomed, has none."
  (loop with cells = (cells-with-twins old new)
        for window in (windows-in-both old new)
        append (loop for (context cell was) in cells
                     for zoom = (cell-facts-zoom new cell window)
                     for before = (and was (cell-facts-zoom old was window))
                     when (and zoom before (not (eq zoom before)))
                       collect (list :window-zoomed
                                     :window (window-fact new window)
                                     :context (context-fact new context)
                                     :output (cell-output new cell)
                                     :zoom zoom))))

(defun container-fact (container)
  "The container item of CONTAINER: (:id ID :rule RULE)."
  (list :id (container-id container) :rule (container-rule container)))

(defun layout-changed-events (old new)
  "The layout_changed events, one for each of CELLS-WITH-TWINS whose tree has changed
containers. A cell OLD lacks has them all, when its tree holds windows."
  (loop for (context cell was) in (cells-with-twins old new)
        for tree = (cell-facts-tree cell)
        for before = (and was (cell-facts-tree was))
        for changed = (and (if was (not (eq before tree)) (tree-windows tree))
                           (changed-containers before tree))
        when changed
          collect (list :layout-changed
                        :context (context-fact new context)
                        :output (cell-output new cell)
                        :containers (loop for container in changed
                                          collect (container-fact container)))))

(defun context-switched-events (old new)
  "The context_switched event when the current context differs."
  (let ((before (current-context old))
        (after (current-context new))
        (linger (snapshot-linger new :context)))
    (unless (equal (and before (live-context-id before))
                   (and after (live-context-id after)))
      (list (list :context-switched
                  :context (context-fact new after)
                  :since (getf linger :since)
                  :lasted (linger-lasted linger))))))

(defun context-label (name position)
  "What a context is called on screen: its NAME, or else its 1-based POSITION."
  (or name (princ-to-string position)))

(defun hold-change-message (old new)
  "\"NAME held\" or \"NAME released\" for the first monitor of the snapshot NEW whose hold
is not what it was in OLD, NAME the CONTEXT-LABEL of the context that is or was held, as it
is in NEW or, when gone, was in OLD. NIL when there is no such monitor; a monitor only one
of the two has is none, and so is one not connected in NEW."
  (loop for monitor in (snapshot-monitors new)
        for before = (snapshot-monitor old (monitor-facts-id monitor))
        for was = (and before (monitor-facts-held before))
        for held = (monitor-facts-held monitor)
        when (and before (live-monitor-connected-p monitor) (not (equal was held)))
          return (destructuring-bind (&key name position &allow-other-keys)
                     (context-fact-in new old (or held was))
                   (format nil "~A ~:[released~;held~]" (context-label name position) held))))

(defun switched-context-label (old new)
  "The CONTEXT-LABEL of the context that is current in the snapshot NEW and was not
in OLD, or NIL when there is none."
  (let ((switched (first (context-switched-events old new))))
    (when switched
      (destructuring-bind (&key name position &allow-other-keys)
          (getf (rest switched) :context)
        (context-label name position)))))

(defun context-change-message (old new)
  "What the screen says of the change from the snapshot OLD to NEW: that a hold began or
ended (HOLD-CHANGE-MESSAGE), else the label of the context switched to
\(SWITCHED-CONTEXT-LABEL), or NIL when neither. With NIL OLD there is nothing to say: NEW
is a first state, not a change."
  (and old
       (or (hold-change-message old new)
           (switched-context-label old new))))

(defun tier-changed-events (old new)
  "The tier_changed events, for each tier shown in one snapshot and not the
other, in *TIER-NAMES* order."
  (loop for tier in *tier-names*
        for shown = (snapshot-tier-shown-p new tier)
        unless (eq shown (snapshot-tier-shown-p old tier))
          collect (list :tier-changed :tier tier :shown shown)))

(defun idle-events (old new)
  "The idle event when the idleness of OLD and NEW differ: NEW's, and how long
OLD's lasted, in milliseconds, or NIL when it was unknown."
  (let ((before (snapshot-idleness old))
        (after (snapshot-idleness new)))
    (unless (equal before after)
      (list `(:idle :idle ,(getf after :idle)
                    :since ,(getf after :since)
                    :lasted ,(and before after
                                  (- (getf after :since) (getf before :since))))))))

(defun keymap-events (old new)
  "The keymap event when the keymap facts of OLD and NEW differ."
  (unless (equal (snapshot-keymap old) (snapshot-keymap new))
    (list (cons :keymap (snapshot-keymap new)))))

(defun focused-container-events (old new)
  "The focused_container event when the focused containers of OLD and NEW differ: another
container, or another rule in the same one."
  (unless (equal (snapshot-focused-container old) (snapshot-focused-container new))
    (list (list :focused-container :container (snapshot-focused-container new)))))

(defun focus-events (old new)
  "The focus event when the keyboards of OLD and NEW differ."
  (unless (equal (snapshot-keyboard old) (snapshot-keyboard new))
    (list `(:focus ,@(focus-fact new)
                   :lasted ,(linger-lasted (snapshot-linger new :focus))))))

(defun change-events (old new)
  "The events between the snapshots OLD and NEW, in order, each a list of its
name and a plist of facts; with NIL OLD, one snapshot event."
  (if (null old)
      (list (snapshot-event new))
      ;; FOCUS comes last because whatever it names has been described by then:
      ;; opened windows and contexts come before the changes, closed ones after.
      ;; OUTPUTS names contexts, and most of what follows it names outputs.
      ;; WINDOW-CHANGED stands before the events that can spare it, TOLD.
      (let ((told (append (window-attachment-events old new)
                          (window-suppression-events old new)
                          (window-zoom-events old new))))
        (append
         (config-loaded-events old new)
         (context-events :context-opened new (contexts-only-in new old))
         (outputs-events old new)
         (window-events :window-opened new (windows-only-in new old))
         (context-events :context-renamed new
                         (contexts-differing old new #'live-context-name))
         (context-events :context-changed new
                         (contexts-differing old new #'live-context-attributes))
         (contexts-reordered-events old new)
         (window-events :window-title new
                        (windows-differing old new #'live-window-facts-title))
         (window-events :window-changed new (changed-windows old new told))
         told
         (layout-changed-events old new)
         (window-events :window-closed old (windows-only-in old new))
         (context-events :context-closed old (contexts-only-in old new))
         (context-switched-events old new)
         (tier-changed-events old new)
         (idle-events old new)
         (keymap-events old new)
         (focused-container-events old new)
         (focus-events old new)))))

;;; The wire

(defparameter +unix-epoch+ (encode-universal-time 0 0 0 1 1 1970 0)
  "The Unix epoch as a universal time.")

(defun time-text (instant offset)
  "INSTANT, milliseconds since the Unix epoch, as the local time at OFFSET, whole
minutes east of UTC, with that offset: 2026-12-15T16:41:07.312+11:00."
  (multiple-value-bind (seconds milliseconds)
      (floor (+ instant (* offset 60 1000)) 1000)
    (multiple-value-bind (second minute hour day month year)
        (decode-universal-time (+ seconds +unix-epoch+) 0)
      (multiple-value-bind (offset-hours offset-minutes) (floor (abs offset) 60)
        (format nil "~4,'0D-~2,'0D-~2,'0DT~2,'0D:~2,'0D:~2,'0D.~3,'0D~C~2,'0D:~2,'0D"
                year month day hour minute second milliseconds
                (if (minusp offset) #\- #\+) offset-hours offset-minutes)))))

(defun change-actor (old new)
  "The actor of the events between the snapshots OLD and NEW: the one NEW was
published for. NIL with NIL OLD: a first snapshot describes a state, not a change."
  (and old (snapshot-actor new)))

(defun event-line (event instant offset-at &optional actor)
  "EVENT, as CHANGE-EVENTS gives it, as one line of JSON without a newline: its
name, INSTANT as its ts, ACTOR as its actor (see CHANGE-ACTOR), then the fields
of its row in the table. OFFSET-AT is a
function from an instant to its offset (see TIME-TEXT): each time in the line has
its own, since a clock change can lie between two of them."
  (destructuring-bind (name . facts) event
    (encode-reply
     (encode-item (list* '(:event :string) '(:ts :time) '(:actor :symbol)
                         (rest (assoc name *event-table*)))
                  (list* :event (snake-case name) :ts instant :actor actor facts)
                  (lambda (time)
                    (time-text time (funcall offset-at time)))))))

(defun event-names ()
  "The name of each event of the table, as it is on the wire."
  (mapcar (lambda (row) (snake-case (first row))) *event-table*))

(defun unknown-event (names)
  "The first of NAMES, strings, that is no event's name on the wire, or NIL."
  (first (only-in names (event-names))))

(defun wanted-event-p (event names)
  "True when a subscription to NAMES, names on the wire or NIL for every event, is
sent EVENT, as CHANGE-EVENTS gives it: snapshot and stopping always are."
  (let ((name (first event)))
    (or (null names)
        (member name '(:snapshot :stopping))
        (member (snake-case name) names :test #'string=))))
