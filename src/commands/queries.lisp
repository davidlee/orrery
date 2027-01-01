;;;; Queries over the WM's state for the socket: the contexts, the tiers, a
;;;; keymap, the windows, the classifiers and the tree.
;;;; Each is a thin gather over readers the WM already has; none writes. See
;;;; SL-011 design § Queries.

(in-package #:orrery.commands)

(defun context-item (context position recency)
  "CONTEXT as a plist for the CONTEXTS query, at its 1-based POSITION in the
sequence and its 1-based RECENCY rank by recent use, 1 for the current context,
both NIL for an overlay, with the ids of the windows it holds, cell by cell the
tree's then the floats, the contexts its trees embed, and a detached copy of its
attributes, an alist that shares nothing with the live record."
  (list :id (context-id context)
        :position position
        :recency recency
        :name (context-name context)
        :current (eq context (current-context))
        :windows (mapcar #'window-id (context-windows context))
        :embeds (remove-duplicates (mapcar #'embed-context-id (context-embeds context))
                                   :test #'equal :from-end t)
        :attributes (copy-attribute-record (context-extension-record context))))

(defun ranked-context-item (context)
  "The CONTEXTS query item of CONTEXT, with the position and recency rank of a
context of the sequence; an overlay has neither."
  (if (sequence-context-p *wm* context)
      (context-item context
                    (context-position *wm* context)
                    (1+ (position context (recent-contexts *wm*))))
      (context-item context nil nil)))

(defmacro define-context-query (name lambda-list doc line &body body)
  "Define NAME as a query, documented by DOC, of CONTEXT-ITEMs: every such query
serves the same fields, and LINE names those of its line."
  `(defquery ,name ,lambda-list
     ,doc
     (:fields (id :id) (position :integer) (recency :integer) (name :string)
              (current :boolean) (windows :ids) (embeds :ids)
              (attributes :attributes))
     (:line ,@line)
     ,@body))

(define-context-query contexts (&optional (context context nil))
  "Every context of the WM, in sequence order, or only the one CONTEXT names (a
context, its name, its 1-based position, or @id), which may be an overlay, the
pinned context or a pad. Each item has the context's 1-based position, its
recency rank by recent use (1 for the current context), both null for an overlay,
its name (null when it has none), whether it is current, the ids of the windows it
holds, the trees' before the floats on each monitor, the ids of the contexts it
embeds, and its attributes: a JSON object of key to a string or an array of
strings, {} when the context has none. A name or a position that names no context
is refused."
  (name position id)                    ; the designator last (DEC-178)
  (check-wm-thread *wm*)
  (if context
      (with-contexts ((target context))
        (list (ranked-context-item target)))
      (mapcar #'ranked-context-item (context-sequence *wm*))))

(defun context-attributes (designator)
  "A copy of the attribute record of the context DESIGNATOR names, a context, its
name or its position in the sequence: an alist of key to a string or a list of
strings, sorted by key, that shares nothing with the record. NIL for a context
with no record, and after a refusal when DESIGNATOR names no context. On the WM
thread only."
  (check-wm-thread *wm*)
  (with-contexts ((target designator))
    (copy-attribute-record (context-extension-record target))))

(defquery tiers ()
  "Each tier of the display that can be hidden, bottom to top: its name, floats,
pinned or pad, and whether it is shown. The pad is not shown when no pad is
current."
  (:fields (tier :string) (shown :boolean))
  (:line tier shown)
  (loop for tier in *tier-names*
        collect (list :tier (wire-name tier) :shown (tier-shown-p tier))))

(defquery outputs ()
  "Each connected display, left to right and then top to bottom, the order `next`
follows: its name, which is its connector, its description as river gives it, its rect in
river's coordinates, the id of the context it shows and whether it is held on that, whether
it is the focused display, and the id of the pad it shows, or null."
  (:fields (name :string) (description :string) (x :integer) (y :integer)
           (width :integer) (height :integer) (context :id) (held :boolean)
           (focused :boolean) (pad :id))
  ;; the designator last: a picked line names the display to a command
  (:line description x y width height context held focused pad name)
  (outputs-fact (state-snapshot *wm*)))

;;; The keymap query (IMP-193): what is bound now, for the key help and the CLI.

(define-parameter-type keymap
  :parse #'parse-string-argument
  :resolve (lambda (name)
             (or (find-by-wire-name name *keymap-names*)
                 (refuse "orrery: no keymap is named ~A." name))))

(defun argument-text (argument)
  "ARGUMENT, of a call a key is bound to, as text: a symbol as its wire name."
  (if (symbolp argument) (wire-name argument) (princ-to-string argument)))

(defun bind-item (heading target keys)
  "KEYS, bound to TARGET under HEADING, as a plist for the KEYMAP query. A function
has no name and no documentation to give."
  (multiple-value-bind (command arguments) (target-call target)
    (let* ((name (and (symbolp command) command))
           (doc (and name
                     (documentation name (if (keymap-target-p name)
                                             'variable
                                             'function)))))
      (list :heading heading
            :keys (mapcar #'key-string keys)
            :command name
            :arguments (mapcar #'argument-text arguments)
            :doc doc
            :summary (documentation-summary doc)))))

(defquery keymap (&optional (name keymap '*root-keymap*))
  "The binds of the keymap NAME, the root keymap by default: an item for each
command or mode under each heading, with its keys, its arguments, its documentation
and the documentation's first line as its summary. The items of a heading come
together, those with none last. A bind to a function has no command. A mode's cancel
keys, and the root keys it falls through to, are not listed."
  (:fields (heading :string) (keys :strings) (command :symbol) (arguments :strings)
           (doc :string) (summary :string))
  (:line heading keys command arguments summary)
  (loop for (heading target . keys) in (keymap-rows (symbol-value name))
        collect (bind-item heading target keys)))

;;; A window item: one shape for every query that lists windows, so one picker
;;; pipeline serves them all.

(defun context-ids-where (predicate)
  "The ids of the contexts with a cell PREDICATE accepts, in display order: the
sequence, then the overlays."
  (loop for context in (append (context-sequence *wm*) (wm-overlays *wm*))
        when (some predicate (cells-of context))
          collect (context-id context)))

(defun window-item (window output)
  "WINDOW as a plist for a window query: its id, app id and raw title, its
identifier, its client's pid and reported size (width and height), whether the current seat
focuses it, the ids of the contexts holding it and of those where it is
minimised, fullscreen or maximised (HELD-ZOOM), all in display order, OUTPUT, the
connector of the display that shows it or NIL, its
attributes, and its classifications and their sources as the latest derivation
left them."
  (flet ((zoomed (zoom)
           (context-ids-where
            (lambda (cell)
              (eq zoom (held-zoom (cell-tree cell) (cell-floating cell) window
                                  #'window-zoom-requested-p))))))
    (multiple-value-bind (width height) (window-size window)
      (multiple-value-bind (classifications sources)
          (window-classifications *wm* window)
        (list :id (window-id window)
              :app-id (window-app-id window)
              :title (window-title window)
              :identifier (window-identifier window)
              :pid (window-pid window)
              :width width
              :height height
              :focused (eq window (focused-window))
              :contexts (context-ids-where
                         (lambda (cell) (cell-holds-window-p cell window)))
              :minimised (context-ids-where
                          (lambda (cell)
                            (member window (cell-suppressed-windows cell) :test #'eq)))
              :fullscreen (zoomed :fullscreen)
              :maximised (zoomed :maximized)
              :output output
              :attributes (window-attributes window)
              :classifications classifications
              :classification-sources sources)))))

(defmacro define-window-query (name doc windows)
  "Define NAME as a query, documented by DOC, serving a WINDOW-ITEM for each
window of the list the form WINDOWS returns."
  `(defquery ,name ()
     ,doc
     (:fields (id :id) (app-id :string) (title :string) (identifier :string)
              (pid :integer) (width :integer) (height :integer) (focused :boolean)
              (contexts :ids) (minimised :ids) (fullscreen :ids) (maximised :ids)
              (output :string)
              (attributes :attributes) (classifications :attributes)
              (classification-sources :attributes))
     (:line title app-id id)             ; the designator last (DEC-178)
     (loop with outputs = (window-outputs *wm*)
           for window in ,windows
           collect (window-item window (gethash window outputs)))))

(define-window-query windows
  "Every adopted, open window, with its id, app id and raw title (null when it
has none), its identifier (null when river gave none), its client's pid (null
when river gave none; several windows may share one) and reported width and
height (0 until the client reports one), whether the current seat focuses it,
the ids of the contexts holding it (empty for an orphan), the ids of those where
it is minimised, itself or by a container around it, the ids of those where it
shows fullscreen and of those where it shows maximised (its marks there over its
client's requests), the output that shows it (the display's connector, the one on top
when several do; null for an orphan and for a window no display shows), its attributes: a JSON
object of key to a string or an array of strings, {} when the window has none,
and its classifications and their sources: two JSON objects of classifier name to
a string, {} when the window has none; a classification with no source is absent
from the second. Both are as the last manage sequence derived them. A query sent
after an attribute write's reply sees the write, unless the write's sequence
ended early; one queued behind the write in the same drain is one manage sequence
behind."
  (attachable-windows *wm*))

(define-window-query orphans
  "Every orphan, an adopted, open window in no context, as the WINDOWS query
serves it: PRD-001's \"show orphaned windows\", whose picker line ATTACH-WINDOW
takes to bring one back (IMP-057)."
  (orrery.wm:orphans *wm*))

;;; The classifiers: the registry of what derives a window's classifications.

(defun classifier-item (classifier)
  "CLASSIFIER as a plist for the CLASSIFIERS query."
  (let ((doc (classifier-documentation classifier)))
    (list :name (classifier-name classifier)
          :summary (documentation-summary doc)
          :doc doc
          :enabled (classifier-enabled-p classifier)
          :failure (classifier-failure classifier)
          :worst-ms (classifier-worst-time classifier)
          :overruns (classifier-overruns classifier))))

(defquery classifiers ()
  "Every classifier, in the order first defined, with its name, its
documentation and the documentation's first line as its summary, and its health:
whether it is enabled, the report of the failure that disabled it (null while
enabled), its longest pass in milliseconds and how many passes ran over the
budget."
  (:fields (name :string) (summary :string) (doc :string) (enabled :boolean)
           (failure :string) (worst-ms :number) (overruns :integer))
  (:line name enabled summary)
  (mapcar #'classifier-item (registered-classifiers)))

;;; The tree (SPEC-001): the context's own line, then an item a line, depth
;;; first. A container's line names its rule and params, a window's its app id,
;;; title and id, then each its weight and its width, and the focused window is
;;; marked. Ids print as `@id`, the form a designator takes, and a weight or a
;;; width prints to two decimal places, the precision a weight is read at. The
;;; line is what the caller prints, so it is formatted here rather than by the
;;; client (DEC-119).

(defun tree-line (depth control &rest arguments)
  "The line of a tree item DEPTH levels in: two spaces a level, then CONTROL
with ARGUMENTS."
  (format nil "~v@t~?" (* 2 depth) control arguments))

(defun tree-size-text (size)
  "SIZE, a weight or a width, as a decimal to two places, without trailing zeros
after the point: 1/2 reads \"0.5\", 1/3 \"0.33\", 3/2 \"1.5\", 2 \"2\", 10 \"10\"."
  (string-right-trim "." (string-right-trim "0" (format nil "~,2f" size))))

(defun tree-marks-text (weight width minimised)
  "What a tree line ends with from WEIGHT, WIDTH and MINIMISED: its weight,
unless that is 1, the default, then its width, when it has one of its own, then
whether it is minimised. A nil WEIGHT, the root's, gives \"\"."
  (format nil "~@[  ×~a~]~@[  width ~a~]~:[~;  minimised~]"
          (and weight (/= weight 1) (tree-size-text weight))
          (and width (tree-size-text width))
          minimised))

(defun queried-monitor (output)
  "The monitor TREE and PLAN answer for: the one OUTPUT, an output designator, names,
reckoned from the focused one, else the focused one. NIL after a refusal."
  (if output
      (designated-monitor output (focused-monitor))
      (focused-monitor)))

(defun tree-items (item depth child shown)
  "The TREE query's items for ITEM at DEPTH: ITEM's, then its children's, depth
first. CHILD is ITEM's child record in its parent, nil for the root. SHOWN is
what each embed shows (CELL-SHOWN-EMBEDS): an embed's item stands for the root of
that, whose children are its own."
  (let ((weight (and child (child-weight child)))
        (width (and child (child-width child)))
        (minimised (and child (minimised-p child))))
    (flet ((entry (kind id text &key rule params app-id title name focused)
             (list :depth depth :kind kind :id id :text text :name name
                   :rule rule :params params :app-id app-id :title title
                   :weight weight :width width :focused focused
                   :minimised minimised))
           (items-in (container)
             (loop for next in (container-children container)
                   append (tree-items (child-item next) (1+ depth) next shown)))
           (marks-text () (tree-marks-text weight width minimised)))
      (cond
        ((container-p item)
         (let ((rule (container-rule item))
               (params (stored-rule-params item)))
           (cons (entry "container" (container-id item)
                        (tree-line depth "~(~a~)~@[ ~s~]~a" rule params (marks-text))
                        :rule rule :params params)
                 (items-in item))))
        ((embed-p item)
         (let* ((id (embed-context-id item))
                (home (context-by-id *wm* id))
                (root (cdr (assoc item shown :test #'eq))))
           (cons (entry "embed" id
                        (tree-line depth "embed ~:[of no context~;~:*~s~]  @~a~a"
                                   (and home (embed-caption *wm* id (embed-monitor-id item)))
                                   id (marks-text))
                        :name (and home (context-name home)))
                 (and root (items-in root)))))
        (t
         (let ((app-id (window-app-id item))
               (title (window-title item))
               (focused (eq item (focused-window))))
           (list (entry "window" (window-id item)
                        (tree-line depth "~:[ ~;*~]~a  ~s  @~a~a"
                                   focused app-id title (window-id item) (marks-text))
                        :app-id app-id :title title :focused focused))))))))

(defquery tree (&optional (designator context nil) (output output nil))
  "The tree of one context on one display: the current context, or the one DESIGNATOR
names (a context, its name, its 1-based position, or @id), on the focused display, or
on the one OUTPUT names (an output designator, as `focus-output` takes it, reckoned
from the focused display), which is refused when it is not connected. The context's
line has its id, the display's connector when several are connected, the camera's x
and the number of its floating windows there. One item a line: the context's own first, then
each container, window and embed of its tree, depth first, indented two spaces a
level, ids as `@id`. An embed's id is that of the context it shows, its home, and
below it come the items it shows, one level deeper: a window this context also
holds is listed only as its own, one that two embeds show only under the first,
and an embed inside an embed not at all. An embed's line names its context, and when
several displays are connected the display whose cell it shows. A line ends with the item's weight when
that is not 1, as `×2`, then its width when it has one of its own, as
`width 0.33`: both to two decimal places; then `minimised` when the item itself is. The tree's root has
none of these. Each item also serves the structured fields name (a context's, or
that of an embed's home), rule, params, app id, title, weight, width, focused and
minimised: null or false where they do
not apply, and minimised is the item's own state."
  (:fields (depth :integer) (kind :string) (id :id) (text :string) (name :string)
           (rule :symbol) (params :params) (app-id :string) (title :string)
           (weight :number) (width :number) (focused :boolean)
           (minimised :boolean))
  (:line text)
  (with-contexts ((context (or designator (current-context))))
    (when-let ((monitor (queried-monitor output)))
      (let ((cell (context-cell context monitor)))
        (list* (list :depth 0 :kind "context" :id (context-id context)
                     :text (format nil "context @~a~@[ · ~a~]  camera ~a  floats ~a"
                                   (context-id context)
                                   (and (several-connected-p *wm*) (monitor-connector monitor))
                                   (camera-x (cell-camera cell))
                                   (length (cell-floating cell)))
                     :name (context-name context) :rule nil :params nil :app-id nil
                     :title nil :weight nil :width nil :focused nil :minimised nil)
               (tree-items (cell-tree cell) 0 nil (cell-shown-embeds *wm* cell)))))))

;;; The plan (DEC-365): one context's display plan, the geometry a preview
;;; draws. Rects are rounded to integers, as the plan rounds a tile.

(defun plan-rect-fields (rect)
  "RECT rounded to integers, as a plist of its x, y, width and height."
  (let ((rounded (round-rect rect)))
    (list :x (rect-x rounded) :y (rect-y rounded)
          :width (rect-width rounded) :height (rect-height rounded))))

(defun plan-item (kind id rect tier windows)
  "A plan item of KIND, ID, the four fields of RECT, TIER and WINDOW ids."
  (append (list :kind kind :id id)
          (plan-rect-fields rect)
          (list :tier tier :windows windows)))

(defun plan-container-item (entry visible-windows)
  "The plan item for container ENTRY, listing VISIBLE-WINDOWS (in plan order)
that are among the container's own ITEM-WINDOWS."
  (let ((container (container-entry-container entry)))
    (plan-item "container" (container-id container)
               (container-entry-rect entry) nil
               (loop for window in visible-windows
                     when (member window (item-windows container) :test #'eq)
                       collect (window-id window)))))

(defun plan-window-item (plan window placed)
  "The plan item for WINDOW at PLACED in PLAN, with its tier."
  (plan-item "window" (window-id window) (placement-rect placed)
             (if (eq (plan-layer plan window) :floating) "float" "tile")
             '()))

(defquery plan (&optional (designator context nil) (output output nil))
  "The display plan of one context on one display: the current context, or the one
DESIGNATOR names (a context, its name, its 1-based position, or @id), on the focused
display, or on the one OUTPUT names, as `tree` takes it; a pad or the pinned context
is refused. Items come in order: one output item for the whole rect of that
display's output; one area item for the plan's area; one item for each
visible container entry, in plan order, with the ids of its windows the plan
places visibly; then one item for each visibly placed window, in plan order,
with its tier, float or tile. Rects are integers. A key that does not apply is
null (tier) or empty (windows). An inactive tab's windows and container, and
minimised windows, are left out, as are the windows a zoomed window covers; a
fullscreen window is served as it is drawn. Floats are served whatever the
floats tier shows. With no output for the monitor, or on a failed evaluation, there
are no items. One line an item: kind, x, y, width, height, tier, and the
designator last; the output's line ends in a bare @."
  (:fields (kind :string) (id :id) (x :integer) (y :integer)
           (width :integer) (height :integer) (tier :string) (windows :ids))
  (:line kind x y width height tier id)
  (with-sequence-contexts ((context (or designator (current-context))))
    (when-let* ((monitor (queried-monitor output))
                (output-rect (monitor-rect monitor)))
      (let* ((cell (context-cell context monitor))
             (plan (display-plan *wm* cell))
             (area (plan-area plan)))
        (when area
          (let* ((placed (remove-if-not #'placement-visible-p (plan-windows plan)
                                        :key #'cdr))
                 (visible-windows (mapcar #'car placed)))
            (append
             (list (plan-item "output" nil output-rect nil '())
                   (plan-item "area" (context-id context) area nil '()))
             (loop for entry in (plan-containers plan)
                   when (container-entry-visible-p entry)
                     collect (plan-container-item entry visible-windows))
             (loop for (window . placement) in placed
                   collect (plan-window-item plan window placement)))))))))

;;; The skipped-errors query (IMP-179): the errors the session debugger hook
;;; skipped, for a check that a session ran clean, such as promotion's.

(defquery skipped-errors ()
  "The errors skipped in event handlers that the error log still holds, oldest
first: when each was logged, as a universal time, its kind (skipped, contained,
effect or restore-failed) and what it said, the report made when it happened.
The log keeps the newest few (see RECENT-ERRORS)."
  (:fields (time :integer) (kind :string) (condition :string))
  (:line time kind condition)
  (mapcar (lambda (entry)
            (list :time (skipped-error-time entry)
                  :kind (string-downcase (skipped-error-kind entry))
                  :condition (skipped-error-report entry)))
          (recent-errors)))

(defquery run ()
  "This run of orrery, as one item: when it started, whether it restored a saved
state, and when the init file last loaded completely, null until it has. Times
are milliseconds since the Unix epoch."
  (:fields (started :integer) (restored :boolean) (config-loaded :integer))
  (:line started restored config-loaded)
  (list (state-run *wm*)))
