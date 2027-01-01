(in-package #:orrery.model)

;;;; The tree: immutable values, queries, edits and normalise.
;;;;
;;;; A tree is a container of children; a child holds an item, a container or
;;;; a window (any other object), its weight and its width. Every edit returns
;;;; a new tree that shares what it did not change, or its input when it
;;;; changes nothing.
;;;; See design § The tree and its edits.

;;; Params: one entry per rule, keyed by the rule's name (DEC-206, DEC-207)

;; The compiler checks the container's params slot against this type as it
;; compiles each call, so the predicate must answer while compiling too (a
;; satisfying type is resolved then, not at load).
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun params-p (params)
    "True when PARAMS is the stored params shape: a plist whose keys are
keywords and whose values are plists, each a proper list of even length. '()
is no params."
    (and (alexandria:proper-list-p params)
         (evenp (length params))
         (loop for (key value) on params by #'cddr
               always (and (keywordp key)
                           (alexandria:proper-list-p value)
                           (evenp (length value)))))))

(deftype params ()
  "A container's params: a plist of entries, one per rule, each keyed by the
rule's name as a keyword and each entry a plist (see PARAMS-P)."
  '(satisfies params-p))

(defun copy-params (params)
  "PARAMS, checked against the params type, copied: the outer plist and the
spine of each entry, so a caller's later change cannot reach the tree. The
values inside an entry are held by reference."
  (check-type params params)
  (loop for (key value) on params by #'cddr
        append (list key (copy-list value))))

(defstruct (container
            (:copier nil)
            (:constructor container
                (rule &key id
                        ((:params params-argument))
                        ((:children children-argument))
                 &aux (params (copy-params params-argument))
                      (children (copy-list children-argument)))))
  "A container: RULE (a symbol) lays out its CHILDREN, with PARAMS, a plist of
entries, one per rule, each keyed by the rule's name as a keyword and holding
that rule's own params plist (see PARAMS). ID names the container across
edits: nil until a cell stamps it. The constructor checks PARAMS against the
params type, copies the outer plist and the spine of each entry, and copies
the children list; the values inside an entry are shared. The readers return
the stored lists, which are shared with the tree and must not be modified."
  (id nil :read-only t)
  (rule nil :type symbol :read-only t)
  (params nil :type params :read-only t)
  (children nil :type list :read-only t))

(setf (documentation 'container-params 'function)
      "The params of CONTAINER: every rule's entry, one per rule key, shared
with the tree, never to be modified. STORED-RULE-PARAMS gives the current rule's
entry, RULE-PARAMS that entry over the rule's defaults."
      (documentation 'container-children 'function)
      "The children of CONTAINER: shared with the tree, never to be modified.")

;;; Embeds: the third kind of item, beside containers and windows

(defstruct (embed (:copier nil) (:constructor embed (context-id monitor-id)))
  "An embed: a leaf that stands for the tiles of one cell, its home, in a tree of another
context, its host: the cell of the context whose id is CONTEXT-ID for the monitor whose id
is MONITOR-ID. Only the host's stored tree holds it; a plan is evaluated from the host's
shown tree (SHOWN-TREE), which has none."
  (context-id nil :read-only t)
  (monitor-id nil :read-only t))

(defun same-leaf-p (a b)
  "True when A and B, leaves, are one: the same window, or two embeds of one home, both
their ids the same."
  (if (embed-p a)
      (and (embed-p b)
           (equal (embed-context-id a) (embed-context-id b))
           (equal (embed-monitor-id a) (embed-monitor-id b)))
      (eq a b)))

;;; Marks: what the user asked for one occurrence of an item, per zoom, and
;;; whether it is minimised

(deftype zoom () '(member :maximized :fullscreen))

(deftype mark-key ()
  "What a mark may be about: a zoom, or :minimised, which is not one."
  '(or zoom (eql :minimised)))

(deftype zoom-mark () '(member :on :off))

;; The compiler checks CHILD's slot against this type as it compiles each call,
;; so the predicate must answer while compiling too (a satisfying type is
;; resolved then, not at load).
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun marks-p (marks)
    "True when MARKS is a marks plist: a mark key to a zoom mark, each key at
most once. '() is no marks."
    (let ((keys '()))
      (loop for tail = marks then (cddr tail)
            until (null tail)
            always (and (consp tail) (consp (rest tail))
                        (typep (first tail) 'mark-key)
                        (typep (second tail) 'zoom-mark)
                        (not (member (first tail) keys))
                        (push (first tail) keys))))))

(deftype marks () '(satisfies marks-p))

(defun positive-rational-p (value)
  "True when VALUE is a positive rational: an integer or a ratio, not a float."
  (and (rationalp value) (plusp value)))

(defun preset-list-p (list fits-p)
  "True when LIST can be a list of presets: a proper list, nil included, of
distinct positive rationals that FITS-P accepts."
  (and (alexandria:proper-list-p list)
       (every (lambda (preset) (and (positive-rational-p preset) (funcall fits-p preset)))
              list)
       (alexandria:setp list)))

(defstruct (child (:copier nil)
                  (:constructor child (item &optional (weight 1) marks width box)))
  "A membership: ITEM (a container, a window or an embed) with a positive rational WEIGHT,
MARKS, what the user asked of this occurrence of ITEM (see MARKS-P), WIDTH,
nil or a positive rational fraction of the padded viewport, the child's explicit
width as a column of a run-h root; nil follows the root's default, and BOX, where
the occurrence floats, a rect of fractions of the padded area; nil for a tile. A
child holding a container has no zooms, but may be minimised. The weight and width
belong to the place in the parent, not to the item; the marks and the box belong to
the occurrence."
  (item nil :read-only t)
  (weight 1 :read-only t)
  (marks '() :type marks :read-only t)
  (width nil :type (or null (rational (0))) :read-only t)
  (box nil :type (or null rect) :read-only t))

(defun child-with (child &key (item (child-item child))
                            (weight (child-weight child))
                            (marks (child-marks child))
                            (width (child-width child))
                            (box (child-box child)))
  "CHILD with the given slots replaced; CHILD itself when nothing changes.
The one place, with CHILD, that names the child's slots."
  (if (and (eq item (child-item child))
           (eql weight (child-weight child))
           (equal marks (child-marks child))
           (eql width (child-width child))
           (equalp box (child-box child)))
      child
      (child item weight marks width box)))

(defun marked-minimised-p (child)
  "True when CHILD's occurrence of its item is marked minimised. For what writes or
copies marks: what asks how CHILD shows asks MINIMISED-P."
  (eq :on (getf (child-marks child) :minimised)))

(defun with-mark (marks key mark)
  "MARKS with the mark of KEY, a mark-key, set to MARK, a zoom-mark, or removed
for nil; MARKS itself when KEY already has that mark."
  (check-type key mark-key)
  (check-type mark (or null zoom-mark))
  (if (eq mark (getf marks key))
      marks
      (let ((others (alexandria:remove-from-plist marks key)))
        (if mark (list* key mark others) others))))

(defun toggled-marks (marks shown toggle)
  "MARKS after the user's TOGGLE, :fullscreen or :maximized, while the
occurrence shows SHOWN, nil, :maximized or :fullscreen: the toggles' table.
The dimension the toggle does not set keeps its mark."
  (ecase toggle
    (:fullscreen
     (with-mark marks :fullscreen (if (eq shown :fullscreen) :off :on)))
    (:maximized
     (with-mark (if (eq shown :fullscreen)
                    (with-mark marks :fullscreen :off)
                    marks)
                :maximized
                (if (eq shown :maximized) :off :on)))))

;;; Children lists: container positions

(defun find-child (children window)
  "The child of CHILDREN whose item is WINDOW."
  (find window children :key #'child-item :test #'eq))

(defun reitem (child item)
  "CHILD holding ITEM, with its weight, width and marks, but no zooms when ITEM
is a container; CHILD itself when ITEM is unchanged."
  (if (eq item (child-item child))
      child
      (child-with child
                  :item item
                  :marks (cond ((not (container-p item)) (child-marks child))
                               ((marked-minimised-p child) '(:minimised :on))))))

(defun opened-child (child)
  "CHILD with nothing minimised: neither its own occurrence nor, when it holds a
container, any inside it. Zoom marks stay."
  (let ((item (child-item child)))
    (child-with child
                :item (if (container-p item)
                          (replace-children item (mapcar #'opened-child
                                                         (container-children item)))
                          item)
                :marks (with-mark (child-marks child) :minimised nil))))

(defun with-item (children child item)
  "CHILDREN with their member CHILD holding ITEM, at CHILD's weight and width."
  (substitute (reitem child item) child children :test #'eq))

(defun place-child (children new container-position)
  "CHILDREN with NEW, not a member, placed at CONTAINER-POSITION: :first or
:last, or (:before C) or (:after C) next to the member C."
  (let ((index (if (atom container-position)
                   (ecase container-position
                     (:first 0) (:last (length children)))
                   (destructuring-bind (side sibling) container-position
                     (+ (position sibling children :test #'eq)
                        (ecase side (:before 0) (:after 1)))))))
    (insert-nth children new index)))

(defun move-child (children child container-position)
  "CHILDREN with CHILD, a member, moved to CONTAINER-POSITION: a container
position PLACE-CHILD takes, or (:swap C) to exchange places with the member C.
CHILD keeps its weight and width."
  (if (and (consp container-position) (eq (first container-position) :swap))
      (swap-members children child (second container-position))
      (place-child (remove child children :test #'eq) child container-position)))

(defun swap-position (children child direction)
  "The position that exchanges CHILD, a member, with its DIRECTION neighbour
in CHILDREN. Never nil: at an end it answers the other end, so an end child
goes to the other end and the others keep their order."
  (let ((other (neighbour children child direction)))
    (if other
        (list :swap other)
        (ecase direction (:next :first) (:previous :last)))))

;;; The lineage: the one traversal edits use

(deftype tree-window ()
  "What edits accept as a window: any object but nil and :root. Containers are
not windows, but the type does not exclude them."
  '(not (member nil :root)))

(defun lineage (tree window)
  "WINDOW and the containers holding it, innermost first: (WINDOW parent …
TREE). Nil when WINDOW is not in TREE, and for :root. Any tail is the lineage
of the container it starts with. Each window must occur once in TREE
\(REQ-025 criterion 4); with duplicates the first depth-first match wins.
WINDOW, any item, must be an object of TREE."
  (labels ((walk (item path)
             (cond ((eq item window) (cons item path))
                   ((container-p item)
                    (some (lambda (child) (walk (child-item child) (cons item path)))
                          (container-children item))))))
    (walk tree nil)))

(defun inside-p (item container)
  "True when ITEM, a window or a container, lies inside CONTAINER at any
depth. CONTAINER is not inside itself."
  (rest (lineage container item)))

(defun replant (lineage new)
  "The root of LINEAGE with LINEAGE's first item replaced by NEW. Only the
containers on LINEAGE are rebuilt, each keeping its rule and params and each
child its weight and width; every other subtree is shared. The root itself when
NEW is the item it replaces."
  (if (rest lineage)
      (replant-child lineage (lambda (child) (reitem child new)))
      new))

(defun replant-child (lineage fn)
  "Like REPLANT, with the child of LINEAGE's first item replaced by FN applied
to it. LINEAGE's first item is not the root."
  (destructuring-bind (old parent &rest above) lineage
    (let* ((children (container-children parent))
           (child (find-child children old)))
      (replant (cons parent above)
               (replace-children parent
                                 (substitute (funcall fn child) child
                                             children :test #'eq))))))

(defun climb-answer (lineage question &rest arguments)
  "The first answer up LINEAGE, (X G . above): each G has its QUESTION handler
asked about X's child in it, with ARGUMENTS, until one answers non-nil. Returns
that answer and the tail (X G . above) where it came from, which still reaches
the root; nil when no container answers."
  (loop for tail on lineage
        for (x g) = tail
        while g
        do (let ((answer (apply (rule-handler (container-rule g) question)
                                g (find-child (container-children g) x)
                                arguments)))
             (when answer
               (return (values answer tail))))))

(defun replant-with (lineage fn)
  "Like REPLANT, with LINEAGE's first item replaced by FN applied to it."
  (replant lineage (funcall fn (first lineage))))

(defun target-lineage (tree target)
  "The lineage of the container TARGET names in TREE: TREE's for :root, that of
the container holding a window, nil for a window not in TREE. A type error for
nil."
  (etypecase target
    ((eql :root) (list tree))
    (tree-window (rest (lineage tree target)))))

;;; Queries

(defun tree-leaves (tree &key (unless (constantly nil)))
  "The windows and embeds of TREE, depth first, in order, passing over each child that
answers true to UNLESS, with all it holds. The children still to visit are an
explicit list, and nothing here recurses: it runs in PUBLISH-STATE, in
MANAGE's cleanup, where a second deep recursion after the stack was exhausted
would be fatal."
  (loop with pending = (container-children tree)
        for child = (pop pending)
        while child
        unless (funcall unless child)
          if (container-p (child-item child))
            do (setf pending (append (container-children (child-item child)) pending))
          else collect (child-item child)))

(defun tree-windows (tree &key (unless (constantly nil)))
  "The windows of TREE, as TREE-LEAVES finds them."
  (remove-if #'embed-p (tree-leaves tree :unless unless)))

(defun tree-embeds (tree)
  "The embeds of TREE, as TREE-LEAVES finds them."
  (remove-if-not #'embed-p (tree-leaves tree)))

(defun item-embeds (item)
  "The embeds in ITEM, in tree order: itself when it is one, a container's; none for a
window."
  (cond ((container-p item) (tree-embeds item))
        ((embed-p item) (list item))))

(defun tree-containers (tree)
  "The containers of TREE, root first, depth first, children in order."
  (loop with pending = (list tree)
        for item = (pop pending)
        while item
        when (container-p item)
          append (list item)
          and do (setf pending
                       (append (mapcar #'child-item (container-children item))
                               pending))))

(defun item-leaves (item)
  "The windows and embeds ITEM stands for: a container's TREE-LEAVES, else ITEM
itself."
  (if (container-p item) (tree-leaves item) (list item)))

(defun item-windows (item)
  "The windows ITEM stands for: itself when it is a window, its tree's when it
is a container. An embed has none: they are its home's."
  (remove-if #'embed-p (item-leaves item)))

(defun open-leaves (item)
  "The windows and embeds of ITEM, in tree order, that are neither minimised nor
inside a minimised container within it. ITEM's own mark is on the child that holds
it, so it does not count."
  (if (container-p item)
      (tree-leaves item :unless #'marked-minimised-p)
      (item-leaves item)))

(defun open-windows (item)
  "The windows among ITEM's OPEN-LEAVES."
  (remove-if #'embed-p (open-leaves item)))

(defun opening-lineage (tree floating item)
  "What opening ITEM, a window or a container of TREE or FLOATING, clears the
minimised mark of: ITEM and each container above it in the tree that holds it
\(HOLDING-TREE), outermost first. From the outside in, a write rebuilds only the
containers above its item, so those still to come are the ones given. The one
walk UNSUPPRESSING and RESTORE-ITEM share."
  (reverse (lineage (holding-tree tree floating item) item)))

(defun unsuppressing (tree floating subject)
  "(values tree floating) with the minimised mark of SUBJECT's occurrence and of
each container above it cleared: the set RESTORE-ITEM clears. TREE and FLOATING
themselves when none is set."
  (dolist (item (opening-lineage tree floating subject) (values tree floating))
    (setf (values tree floating)
          (with-occurrence-marks tree floating item
                                 (lambda (marks) (with-mark marks :minimised nil))))))

(defun all-minimised-p (item)
  "True when ITEM holds windows and nothing is open in it (OPEN-LEAVES). An open embed
counts as open, whatever its home shows: a stored tree cannot tell (ISS-068)."
  (and (item-windows item) (null (open-leaves item))))

(defun closed-stack-p (item)
  "True when ITEM is a container that shows one child at a time (RULE-STACKED-P) and
has none to show (ALL-MINIMISED-P)."
  (and (container-p item)
       (rule-stacked-p (container-rule item))
       (all-minimised-p item)))

(defun minimised-p (child)
  "True when CHILD's occurrence of its item shows as minimised: it is marked so, or
its item is a container with an empty pane for content (CLOSED-STACK-P), which has no
mark to clear and opens with any window in it."
  (or (marked-minimised-p child)
      (closed-stack-p (child-item child))))

(defun item-to-open (subject window)
  "The item to open so that SUBJECT, a window or a container, shows, given WINDOW, the
one of its windows to focus, or NIL: SUBJECT, whose own minimised windows stay so; but
for a CLOSED-STACK-P, which shows nothing until one is open, WINDOW, else its first."
  (if (closed-stack-p subject)
      (or window (first (item-windows subject)))
      subject))

(defun suppressed-windows (tree floating)
  "The windows of TREE and FLOATING that are minimised or lie under a
minimised container, in tree order then stored order. A hidden window is not
suppressed for that, and a suppressed one may have its bar in view."
  (flet ((closed-windows (item)
           (items-without (item-windows item) (open-windows item))))
    (append (closed-windows tree)
            (loop for entry in floating
                  for item = (child-item entry)
                  append (if (minimised-p entry)
                             (item-windows item)
                             (closed-windows item))))))

(defun folded-away-p (tree floating item)
  "True when a container that holds ITEM, in TREE or in a float of FLOATING, is
minimised: ITEM has no bar of its own in view, whatever its own mark."
  (loop for container in (rest (lineage (holding-tree tree floating item) item))
          thereis (let ((child (occurrence-child tree floating container)))
                    (and child (minimised-p child)))))

(defun tree-container-of (tree target)
  "The container TARGET names in TREE: TREE for :root, the container holding a
window, or nil for a window not in TREE. A type error for nil."
  (first (target-lineage tree target)))

(defun find-container (tree id)
  "The container of TREE whose id is ID, or nil."
  (when (container-p tree)
    (if (equal id (container-id tree))
        tree
        (some (lambda (child) (find-container (child-item child) id))
              (container-children tree)))))

(defun forest-container (tree floating id)
  "The container whose id is ID in TREE or in a float of FLOATING, or nil."
  (or (find-container tree id)
      (some (lambda (entry) (find-container (child-item entry) id)) floating)))

(defun same-item-p (a b)
  "True when A and B are the same item across tree versions: the same object,
or containers with the same id. Two different containers with nil ids are
never the same."
  (or (eq a b)
      (and (container-p a)
           (container-p b)
           (container-id a)
           (equal (container-id a) (container-id b)))))

(defun item-in-tree (tree item)
  "The item of TREE that is ITEM, an item of TREE or of another version of it:
ITEM itself when TREE holds it; else, for a container with an id, TREE's
container with that id; nil otherwise."
  (cond ((lineage tree item) item)
        ((and (container-p item) (container-id item))
         (find-container tree (container-id item)))))

(defun resolved-item (tree floating item)
  "The item of TREE or FLOATING that is ITEM, an item of either or another
version of it: the entry item of FLOATING when ITEM is a whole float, else
TREE's item (ITEM-IN-TREE), else the entry tree of each entry of FLOATING that
has it; NIL when neither collection has it."
  (let ((entry (entry-of floating item)))
    (if entry
        (child-item entry)
        (or (item-in-tree tree item)
            (some (lambda (entry) (item-in-tree (child-item entry) item))
                  floating)))))

(defun tree-rename (tree id new-id)
  "TREE with the container whose id is ID given NEW-ID: (values tree container),
CONTAINER as it stands in the returned tree; TREE and nil when no container
has ID."
  (let ((found (find-container tree id)))
    (if found
        (let ((renamed (rebuild-container found :id new-id)))
          (values (replant (lineage tree found) renamed) renamed))
        (values tree nil))))

(defun tree-equal-p (left right)
  "True when LEFT and RIGHT are equal tree values: the same rule, EQUAL params,
and the same number of children in the same order, each with the same weight
and width and an equal item. Containers compare recursively; any other item, a
window, compares with EQ. Ids are not part of the value. Unlike EQ this sees
that two edits, or two evaluations, made the same tree."
  (labels ((items-equal-p (left right)
             (if (and (container-p left) (container-p right))
                 (tree-equal-p left right)
                 (eq left right)))
           (children-equal-p (left right)
             (and (= (length left) (length right))
                  (every (lambda (left right)
                           (and (eql (child-weight left) (child-weight right))
                                (eql (child-width left) (child-width right))
                                (items-equal-p (child-item left)
                                               (child-item right))))
                         left right))))
    (or (eq left right)
        (and (container-p left)
             (container-p right)
             (eq (container-rule left) (container-rule right))
             (equal (container-params left) (container-params right))
             (children-equal-p (container-children left)
                               (container-children right))))))

;;; Rebuilding with sharing

(defun rebuild-container (container &key (id (container-id container))
                                      (rule (container-rule container))
                                      (params (container-params container))
                                      (children (container-children container)))
  "CONTAINER with the given slots replaced; CONTAINER itself when none differs."
  (if (and (equal id (container-id container))
           (eq rule (container-rule container))
           (eq params (container-params container))
           (eq children (container-children container)))
      container
      (container rule :id id :params params :children children)))

;;; Rule-owned params: the only code that knows the entry layout. These live
;;; here, not in rule.lisp, because rule.lisp compiles first in the system and
;;; they need CONTAINER-PARAMS and REBUILD-CONTAINER; defined there they would
;;; meet only forward references, and POL-001 allows no such warning.

(defun rule-params-key (rule)
  "The keyword under which a container keeps RULE's params entry: the rule
symbol's name interned as a keyword (DEC-207)."
  (intern (symbol-name rule) :keyword))

(defun current-rule-params-key (container)
  "The params key of CONTAINER's current rule."
  (rule-params-key (container-rule container)))

(defun stored-rule-params (container)
  "The params CONTAINER stores for its current rule: a plist, empty when it
stores none."
  (getf (container-params container) (current-rule-params-key container)))

(defun shown-params (container)
  "CONTAINER's params but for what a root keeps of its own while it shows another's
\(TREE-AS-ENTERED)."
  (alexandria:remove-from-plist (container-params container) :own-root))

(defun params-in-effect (container style-params)
  "CONTAINER's stored entry over STYLE-PARAMS, those over its rule's defaults:
the first of the three that has a key gives it, a nil value included."
  (params-over (stored-rule-params container)
               (params-over style-params
                            (rule-defaults (container-rule container)))))

(defun rule-params (container)
  "The params of CONTAINER's current rule, its defaults included. What the rule
derives from the style is not here: only the evaluator has the style."
  (params-in-effect container '()))

(defun container-with-entry (container entry)
  "CONTAINER with ENTRY as its current rule's params entry, the other entries
kept; CONTAINER itself when ENTRY equals the entry it has."
  (let ((key (current-rule-params-key container)))
    (if (equal entry (stored-rule-params container))
        container
        (rebuild-container container
                           :params (params-with (shown-params container)
                                                key entry)))))

(defun container-with-param (container key value)
  "CONTAINER with VALUE stored as param KEY of its current rule, a float as a
rational, and nothing else changed. CONTAINER itself when it stores that
already."
  (let ((value (exact-value value))
        (entry (stored-rule-params container)))
    ;; asked of the value, as PARAMS-WITH would move an EQUAL copy's key forward
    (if (and (get-properties entry (list key))
             (equal value (getf entry key)))
        container
        (container-with-entry container (params-with entry key value)))))

(defun container-without-param (container key)
  "CONTAINER with no param KEY stored for its current rule, so that the default
applies. CONTAINER itself when it stores none."
  (container-with-entry
   container
   (alexandria:remove-from-plist (stored-rule-params container) key)))

(defun container-with-change (container key value)
  "CONTAINER with VALUE stored as param KEY of its current rule, or, when VALUE is
:default, with none stored, so that the default applies."
  (if (eq value :default)
      (container-without-param container key)
      (container-with-param container key value)))

(defun replace-children (container children)
  "CONTAINER with CHILDREN; CONTAINER itself when they are its own."
  (if (same-members-p children (container-children container))
      container
      (rebuild-container container :children children)))

(defun stamp-ids (tree mint)
  "TREE with an id from MINT, a function of no arguments, on each container
that has none: a container before the containers inside it, in order. TREE
itself when no container lacks an id."
  (let ((id (or (container-id tree) (funcall mint)))
        (children (mapcar (lambda (child) (stamp-child child mint))
                          (container-children tree))))
    (rebuild-container (replace-children tree children) :id id)))

(defun stamp-child (child mint)
  "CHILD with its item stamped (STAMP-IDS) when that is a container."
  (let ((item (child-item child)))
    (if (container-p item)
        (reitem child (stamp-ids item mint))
        child)))

(defun without-ids (child &optional (lost-p (constantly t)))
  "CHILD with no id on its container or on any inside it, of the ids LOST-P accepts: by
default none at all. CHILD itself when it has none of those."
  (let ((item (child-item child)))
    (if (container-p item)
        (let ((id (container-id item)))
          (reitem child
                  (rebuild-container
                   (replace-children item
                                     (mapcar (lambda (child) (without-ids child lost-p))
                                             (container-children item)))
                   :id (and id (not (funcall lost-p id)) id))))
        child)))

(defun edit-container (tree target fn)
  "TREE, normalised, with FN (container to container) applied to the container
TARGET names (see TREE-CONTAINER-OF). TREE itself, not normalised, when TARGET
is a window not in TREE."
  (let ((lineage (target-lineage tree target)))
    (if lineage
        (edit-lineage lineage fn)
        tree)))

(defun edit-lineage (lineage fn)
  "The root of LINEAGE, normalised, with FN (container to container) applied
to LINEAGE's first item."
  (normalise (replant-with lineage fn)))

(defun edit-holder (tree window fn)
  "Like EDIT-CONTAINER for the container holding WINDOW, an item: a
TREE-WINDOW, so a window or a container (a type error otherwise), with FN
taking that container and WINDOW's child in it."
  (check-type window tree-window)
  (edit-container tree window
                  (lambda (container)
                    (funcall fn container
                             (find-child (container-children container) window)))))

(defun tree-update-child (tree window function)
  "TREE with WINDOW's child replaced by FUNCTION of it; TREE itself when WINDOW
is absent or FUNCTION returns the child."
  (edit-holder tree window
               (lambda (container old)
                 (replace-children container
                                   (substitute (funcall function old) old
                                               (container-children container)
                                               :test #'eq)))))

(defun reorder-window (tree item container-position-fn)
  "TREE with the child holding ITEM moved within its container to the
container position CONTAINER-POSITION-FN gives from the children and that
child."
  (edit-holder tree item
               (lambda (container child)
                 (let ((children (container-children container)))
                   (replace-children
                    container
                    (move-child children child
                                (funcall container-position-fn
                                         children child)))))))

;;; Edits

(defstruct (hint (:constructor hint (target side)))
  "An insertion hint (DEC-025): the next new window goes on SIDE of TARGET if
TARGET is still the recent tile when it arrives: the focused tile, or the tile
focused before a float that has the focus (RECENT-TILE). One that follows a plain float
with no hint of its own floats, and the hint lapses (ENTRY-SITE)."
  (target nil :read-only t)
  (side nil :read-only t))

(deftype new-window-policy ()
  "A context's new-window policy: where a new window goes. The one place that
lists the policies, beside POLICY-POSITION, which applies them."
  '(member :first :last :after-focused :first-in-focused))

(defun policy-position (policy focused &optional hint)
  "The tree position POLICY gives a new window when FOCUSED is the recent tile,
the most recent tile in focus (RECENT-TILE), or NIL: :first and :last as they
are, :after-focused as (:after FOCUSED), :first-in-focused as (:first-in
FOCUSED), or :last and :first respectively when there is no recent tile. HINT,
nil or a hint, wins when its target is FOCUSED: (:beside TARGET SIDE). A hint
on any other window lapses."
  (if (and focused hint (eq (hint-target hint) focused))
      (list :beside focused (hint-side hint))
      (ecase policy
        ((:first :last) policy)
        (:after-focused (if focused (list :after focused) :last))
        (:first-in-focused (if focused (list :first-in focused) :first)))))

(defun recent-tile (history tree)
  "The first window of HISTORY, most recent first, that TREE holds; nil when
TREE holds none of them. A float is not in the tree, so it is skipped."
  (find-if (lambda (window) (tree-child tree window)) history))

(defun lifted-entry (tree floating window)
  "The entry of FLOATING that is WINDOW, a plain float, lifted to a one-child
share-h container of WINDOW in the same entry: WINDOW's occurrence marks go on
the inner child and the box stays on the outer entry, at weight 1 with no
width."
  (let* ((entry (floating-entry floating window))
         (inner (child-with (fresh-child entry)
                            :box nil
                            :marks (occurrence-marks tree floating window))))
    (child-with (fresh-child entry)
                :item (container 'share-h :children (list inner))
                :marks '())))

(defun entry-site (tree floating focus history policy hint)
  "Where a new window enters, as (values position site holder). TREE is the tiles
and FLOATING the cell's floats. FOCUS is the window the new one follows, or NIL
when it follows none: the site is the container that holds FOCUS, the tiles' root
or a float's, and a plain float HINT targets becomes a one-child share-h container
of itself, with the marks of its occurrence. POSITION is POLICY-POSITION's from
POLICY, the site's recent tile in HISTORY, most recent first, and HINT, which the
caller has taken from the cell. From any other plain float the new window floats too
\(IMP-204): POSITION is :float and there is no site. HOLDER is FOCUS when it floats, the
item EDIT-HOLDING-TREE finds a float's site by, or NIL for the tiles."
  (let ((site (cond ((null focus) tree)
                    ((not (floating-entry floating focus))
                     (holding-tree tree floating focus))
                    ((and hint (eq focus (hint-target hint)))
                     (child-item (lifted-entry tree floating focus))))))
    (values (if site
                (policy-position policy (recent-tile history site) hint)
                :float)
            site
            (unless (eq site tree) focus))))

(defun fresh-child (child)
  "CHILD's item, marks and box at weight 1 and with no width: CHILD itself when both
already hold. For an occurrence entering somewhere new. Existing occurrences
that only need weight reset use CHILD-WITH :weight 1."
  (child-with child :weight 1 :width nil))

(defun sibling-children (tree item)
  "The children of the container holding ITEM in TREE, ITEM's own among them;
nil when ITEM is the root or absent."
  (let ((parent (second (lineage tree item))))
    (and parent (container-children parent))))

(defun tree-child (tree window)
  "WINDOW's child in TREE, or nil when WINDOW is not in TREE."
  (find-child (sibling-children tree window) window))

(defun ignores-weight-among-p (container items)
  "True when CONTAINER's rule ignores the weight of one of ITEMS (the weightless-p
trait)."
  (let ((weightless-p (rule-traits-weightless-p
                       (rule-traits (container-rule container)))))
    (case weightless-p
      ((t nil) weightless-p)
      (t (funcall weightless-p container items)))))

(defun group-children (children incumbent-child member-children rule
                       &key id weightless-p)
  "CHILDREN with their member INCUMBENT-CHILD replaced by a child holding a
container of RULE over MEMBER-CHILDREN, in order, and the other member children
of CHILDREN removed. INCUMBENT-CHILD is one of MEMBER-CHILDREN and one of
CHILDREN. The group takes the incumbent's width and the summed weight of the
siblings (the member children that were in CHILDREN). Inside, siblings keep
their widths and, when there are two or more, their weights; a sole sibling
keeps its width at weight 1; every other member enters at weight 1 with no
width. WEIGHTLESS-P says that a sibling's weight shows nowhere: the group then
takes the incumbent's weight alone and every member enters at weight 1, or
unseen weights would grow with each group and show inside it (ISS-062).
Members keep their marks; the group child has none. The group has no
params and takes ID as its id (nil by default)."
  (let* ((siblings (remove-if-not (lambda (member-child)
                                    (member member-child children :test #'eq))
                                  member-children))
         (inside (mapcar (lambda (member-child)
                           (cond ((not (member member-child siblings :test #'eq))
                                  (fresh-child member-child))
                                 ((and (rest siblings) (not weightless-p)) member-child)
                                 (t (child-with member-child :weight 1))))
                         member-children))
         (group (child (container rule :id id :children inside)
                       (if weightless-p
                           (child-weight incumbent-child)
                           (reduce #'+ siblings :key #'child-weight))
                       '()
                       (child-width incumbent-child))))
    (loop for candidate in children
          if (eq candidate incumbent-child) collect group
          else unless (member candidate siblings :test #'eq) collect candidate)))

(defun resolve-position (tree tree-position)
  "TREE-POSITION as TREE-INSERT places by it in TREE: (:before OTHER), (:after
OTHER) or (:beside OTHER SIDE) becomes :last when OTHER is not in TREE; any
other TREE-POSITION is itself."
  (if (and (consp tree-position) (not (lineage tree (second tree-position))))
      :last
      tree-position))

(defun insert-at (container new container-position)
  "CONTAINER with the child NEW placed at CONTAINER-POSITION."
  (replace-children container
                    (place-child (container-children container)
                                 new container-position)))

(defun beside-rule (container default)
  "The rule of a container made beside a child of CONTAINER: the answer of its
cross-rule trait to CONTAINER's params, or DEFAULT when it has none."
  (let ((cross-rule (rule-cross-rule (container-rule container))))
    (if cross-rule
        (funcall cross-rule (rule-params container))
        default)))

(defun insert-beside (container new target-child side)
  "CONTAINER with the child NEW beside its member TARGET-CHILD on SIDE: at the
container position its beside handler gives, or, given nil, grouped with
TARGET-CHILD in a new container of the BESIDE-RULE for CONTAINER and SIDE (see
GROUP-CHILDREN)."
  (let ((container-position
          (funcall (rule-handler (container-rule container) :beside)
                   container target-child side)))
    (if container-position
        (insert-at container new container-position)
        (replace-children container
                          (group-children (container-children container)
                                          target-child
                                          (side-ordered side new target-child)
                                          (beside-rule container (side-rule side)))))))

(defun tree-insert (tree item tree-position)
  "TREE with ITEM, a TREE-WINDOW: a window or a container, added with weight 1
and no width at TREE-POSITION: :first or :last in the root, or (:before other)
or (:after other) in the container holding OTHER (:last if OTHER is absent);
\(:first-in other), first in the container holding OTHER (:last if OTHER is
absent); or
(:beside target side), where the beside handler of the target's container
gives a container position, or nil, and then ITEM and the target are grouped
on SIDE (see GROUP-CHILDREN). Unchanged when ITEM is already in TREE."
  (check-type item tree-window)
  (let ((resolved (resolve-position tree tree-position))
        (new (child item)))
    (cond ((lineage tree item) tree)
          ((atom resolved)
           (edit-container tree :root
                           (lambda (container) (insert-at container new resolved))))
          (t
           (destructuring-bind (kind other &optional side) resolved
             (edit-holder tree other
                          (lambda (container other-child)
                            (case kind
                              (:first-in (insert-at container new :first))
                              (:beside (insert-beside container new other-child side))
                              (t (insert-at container new
                                            (list kind other-child)))))))))))

(defun remove-item (tree item)
  "TREE without ITEM, a window or a container, not normalised; TREE itself when
ITEM is absent."
  (let ((lineage (lineage tree item)))
    (if lineage
        (replant-with (rest lineage)
                      (lambda (parent)
                        (replace-children parent
                                          (remove item (container-children parent)
                                                  :key #'child-item :test #'eq))))
        tree)))

(defun tree-remove-windows (tree windows)
  "TREE without any of WINDOWS, items, normalised once. Those not in TREE are
ignored."
  (normalise (reduce #'remove-item windows :initial-value tree)))

(defun already-grouped-p (members rule parent parent-is-root-p)
  "True when grouping MEMBERS, items of the tree, under RULE would change
nothing. That needs a transparent RULE (see RULE-TRAITS) and either a single
member, or MEMBERS being exactly PARENT's children, in order, with PARENT a
container of RULE that is not the root (PARENT-IS-ROOT-P false). PARENT is the
container holding the group's incumbent."
  (and (rule-traits-transparent-p (rule-traits rule))
       (or (null (rest members))
           (and (not parent-is-root-p)
                (eq rule (container-rule parent))
                (= (length members) (length (container-children parent)))
                (every #'eq members
                       (mapcar #'child-item (container-children parent)))))))

(defun tree-group (tree incumbent members rule &key id keep-weights)
  "TREE with INCUMBENT, a window or a container, replaced by a new container of
RULE (no params) holding MEMBERS, items of the tree in order that include
INCUMBENT once: the group takes the incumbent's place (DEC-280) and width
\(DEC-313). The other members move there from where they were, keeping their
marks (see GROUP-CHILDREN for weights and widths). Where the incumbent's
container ignores the weight of a member (IGNORES-WEIGHT-AMONG-P), none enters
the group, unless KEEP-WEIGHTS, for a group that will be spread out again. A caller's mistake
\(MEMBERS without INCUMBENT, with a repeat, or with one inside another) is an error. Members not in TREE are
ignored. TREE itself when INCUMBENT is absent or the edit would change nothing
\(see ALREADY-GROUPED-P).

Returns (values tree group): GROUP, the new container as it stands in the
returned tree, its id ID (nil by default, for the cell to mint, DEC-087); nil
when TREE is returned unchanged or normalisation dissolved the new container."
  (check-type incumbent tree-window)
  (unless (and (= 1 (count incumbent members :test #'eq))
               (= (length members)
                  (length (remove-duplicates members :test #'eq))))
    (error "Group members must hold the incumbent once and no item twice: ~S"
           members))
  (when (some (lambda (member)
                (some (lambda (other) (inside-p member other)) members))
              members)
    (error "No group member may lie inside another: ~S" members))
  (let* ((members (remove-if-not (lambda (window) (lineage tree window)) members))
         (lineage (lineage tree incumbent))
         (parent (second lineage)))
    (if (or (null lineage)
            (already-grouped-p members rule parent (null (cddr lineage))))
        (values tree nil)
        (let* ((token (make-symbol "GROUP"))
               (weightless-p (and (not keep-weights)
                                  (ignores-weight-among-p parent members)))
               (others (remove-if (lambda (window)
                                    (find-child (container-children parent) window))
                                  members))
               (removed (reduce #'remove-item others :initial-value tree))
               (normalised
                 (normalise
                  (replant-with (rest (lineage removed incumbent))
                                (lambda (container)
                                  (let ((children (container-children container)))
                                    (replace-children
                                     container
                                     (group-children
                                      children (find-child children incumbent)
                                      (mapcar (lambda (window)
                                                (or (find-child children window)
                                                    (fresh-child
                                                     (tree-child tree window))))
                                              members)
                                      rule :id token
                                      :weightless-p weightless-p))))))))
          (tree-rename normalised token id)))))

(defun tree-joined (tree target child rule)
  "TREE with TARGET's slot replaced by a container of RULE holding TARGET and
CHILD, a child from outside the siblings: the group takes the target slot's
weight and width, and CHILD's item enters at weight 1 with no width, keeping its
marks (see GROUP-CHILDREN). TREE itself when TARGET is absent or TREE's root."
  (let ((lineage (lineage tree target)))
    (if (rest lineage)
        (replant-with
         (rest lineage)
         (lambda (parent)
           (let* ((children (container-children parent))
                  (incumbent (find-child children target)))
             (replace-children parent
                               (group-children children incumbent
                                               (list incumbent child) rule)))))
        tree)))

(defun container-unwrapped (container child-container &optional
                            (children (container-children child-container)))
  "CONTAINER with CHILDREN, by default CHILD-CONTAINER's, in place of its child
holding CHILD-CONTAINER."
  (let* ((siblings (container-children container))
         (index (position child-container siblings :key #'child-item
                                                  :test #'eq)))
    (replace-children container
                      (append (subseq siblings 0 index) children
                              (nthcdr (1+ index) siblings)))))

(defun tree-unwrap (tree container)
  "TREE with CONTAINER's children taking its place among CONTAINER's siblings,
keeping their order, weights, widths and marks. Returns (values tree stop): the tree
unchanged with :ABSENT when CONTAINER is not in TREE, or with :ROOT when it is
TREE itself; on success the normalised tree and NIL."
  (check-type container container)
  (let ((lineage (lineage tree container)))
    (cond ((null lineage) (values tree :absent))
          ((null (rest lineage)) (values tree :root))
          (t (values (edit-lineage (rest lineage)
                                   (lambda (parent)
                                     (container-unwrapped parent container)))
                     nil)))))

;;; A run of siblings gathered into one container, and spread out again

(defun rule-refitted (container from &rest inputs)
  "CONTAINER as its rule keeps FROM's leaves in place (the refit trait), which
is given INPUTS: CONTAINER is FROM with children gathered into one, one spread out,
an item entered, or an item that left one of the children placed beside it, towards
:EXIT in INPUTS."
  (let ((refit (rule-traits-refit (rule-traits (container-rule container)))))
    (if refit (apply refit container from inputs) container)))

(defun tree-gather (tree incumbent items)
  "TREE with ITEMS, siblings with INCUMBENT among them, in one new container of
rule OVERLAY in INCUMBENT's place (TREE-GROUP), their container refitted
\(RULE-REFITTED).
OVERLAY is not transparent, so no normalise dissolves the container. The items'
weights are kept, so that TREE-UNWRAP-SPREAD gives them back. Returns
\(values tree token): TOKEN, a fresh symbol, names the gathered container in the
returned tree until RELEASE-RUN takes the name away again."
  (let ((from (second (lineage tree incumbent)))
        (token (make-symbol "GATHER")))
    (multiple-value-bind (grouped group)
        (tree-group tree incumbent items 'overlay :id token :keep-weights t)
      (values (replant-with (rest (lineage grouped group))
                            (lambda (container) (rule-refitted container from)))
              token))))

(defun spread-weight (container weight
                      &optional (sharers (container-children container)))
  "CONTAINER with the weights of SHARERS, by default all its children, scaled,
exactly, so that together they weigh WEIGHT, the weight the container's child has;
CONTAINER itself when they already do."
  (let ((total (reduce #'+ sharers :key #'child-weight)))
    (if (or (null sharers) (= total weight))
        container
        (rebuild-container
         container
         :children (mapcar (lambda (child)
                             (if (member child sharers :test #'eq)
                                 (child-with child
                                             :weight (* weight
                                                        (/ (child-weight child)
                                                           total)))
                                 child))
                           (container-children container))))))

(defun passed-only-bars-p (container from)
  "True when CONTAINER has the children of FROM in another order, the open ones in the
same: what moved among them passed only bars."
  (flet ((same-order-p (key)
           (equal (mapcar #'child-item (funcall key (container-children container)))
                  (mapcar #'child-item (funcall key (container-children from))))))
    (and (same-order-p (lambda (children) (remove-if #'minimised-p children)))
         (not (same-order-p #'identity)))))

(defun tree-unwrap-spread (tree container
                           &optional from (sharers (container-children container)))
  "TREE with CONTAINER's children taking its place among CONTAINER's siblings as
TREE-UNWRAP does, their weights first scaled, exactly, so that together they
weigh what CONTAINER's own child weighs: the container shrinks or grows as one
item and its children, or SHARERS alone among them, share the change. Its parent is refitted (RULE-REFITTED): from
FROM, the container CONTAINER's children were gathered out of, if any, when they
PASSED-ONLY-BARS-P there, as the parent cannot tell where each of them was; else from the
parent itself. Returns (values tree stop) as TREE-UNWRAP."
  (check-type container container)
  (let ((above (rest (lineage tree container))))
    (if above
        (values (edit-lineage
                 above
                 (lambda (parent)
                   (let* ((spread (spread-weight
                                   container
                                   (child-weight
                                    (find-child (container-children parent)
                                                container))
                                   sharers))
                          (unwrapped (container-unwrapped
                                      parent container (container-children spread))))
                     (rule-refitted unwrapped
                                    (if (and from (passed-only-bars-p unwrapped from))
                                        from
                                        parent)))))
                nil)
        (tree-unwrap tree container))))

(defun with-params-of (tree container)
  "TREE with the params of its container that is CONTAINER, an item of another
version of TREE, made CONTAINER's (ITEM-IN-TREE, one cross-version lookup): TREE
itself when TREE holds no such container, as when CONTAINER has no id."
  (let ((found (item-in-tree tree container)))
    (if found
        (replant-with (lineage tree found)
                      (lambda (old)
                        (rebuild-container old :params (container-params container))))
        tree)))

(defun tree-insert-run (tree children tree-position)
  "TREE with CHILDREN, items or children of items not in TREE, inserted together
in their order at TREE-POSITION (see TREE-INSERT), each at weight 1 with no
width, normalised: they enter as one temporary container of rule OVERLAY,
which is then unwrapped (TREE-UNWRAP), so marks of CHILDREN survive while their
weights and widths do not. TREE itself when CHILDREN is empty."
  (if children
      (let ((temporary (container 'overlay :children (mapcar #'fresh-child children))))
        (tree-unwrap (tree-insert tree temporary tree-position) temporary))
      tree))

(defun tree-swap (tree item direction)
  "TREE with ITEM exchanged with its :next or :previous sibling, each keeping
its weight and width; an item at an end of its container goes to the other end."
  (reorder-window tree item
                  (lambda (children child)
                    (swap-position children child direction))))

(defun tree-swap-items (tree a b)
  "TREE with items A and B exchanged, each an item (a window or a container):
each takes the other's place and the weight and width of that place, nil
included, and keeps its own marks (the occurrence moves; the place keeps its
weight and width). TREE itself when A is B, when either is absent, :root or
TREE itself (the root is no place), or when one holds the other."
  (let ((a-lineage (lineage tree a))
        (b-lineage (lineage tree b)))
    (if (or (eq a b)
            (null a-lineage) (null b-lineage)
            (eq a tree) (eq b tree)
            (member b a-lineage :test #'eq)
            (member a b-lineage :test #'eq))
        tree
        ;; The lineages may share containers, so A's place holds a placeholder
        ;; until B takes it. Each lineage is read from the tree before it.
        (flet ((moved (lineage)
                 (let ((mover (find-child (container-children (second lineage))
                                          (first lineage))))
                   (lambda (place)
                     (child-with mover
                                 :weight (child-weight place)
                                 :width (child-width place))))))
          (let* ((placeholder (list :swap-placeholder))
                 (once (replant a-lineage placeholder))
                 (twice (replant-child (lineage once b) (moved a-lineage))))
            (replant-child (lineage twice placeholder) (moved b-lineage)))))))

(defun end-position (children child end)
  "Where CHILD goes to reach END (:first or :last) of CHILDREN: END, or, when
it is already there, the swap with the one child beside it: the next for
:first, the previous for :last."
  (if (eq child (ecase end (:first (first children))
                       (:last (first (last children)))))
      (swap-position children child (ecase end (:first :next) (:last :previous)))
      end))

(defun tree-to-end (tree item end)
  "TREE with ITEM moved to END (:first or :last) of its container, or, already
there, exchanged with the one child beside it (END-POSITION)."
  (reorder-window tree item
                  (lambda (children child)
                    (end-position children child end))))

(defun container-rotated (container direction)
  "CONTAINER with its children rotated one place toward DIRECTION (:next or
:previous), the child at the far end wrapping round; weights and widths travel
with the children. Focus is untouched."
  (let* ((children (container-children container))
         (child (ecase direction
                  (:next (first (last children)))
                  (:previous (first children)))))
    (replace-children
     container
     (if child
         (move-child children child
                     (swap-position children child direction))
         children))))

(defun container-mirrored (container)
  "CONTAINER with its children in reverse order; weights and widths travel
with the children. Focus is untouched."
  (replace-children container (reverse (container-children container))))

(defun rule-mirrored (container)
  "CONTAINER mirrored as its rule says: the mirror function its rule names
\(see RULE-MIRROR), CONTAINER-MIRRORED by default."
  (funcall (rule-mirror (container-rule container)) container))

(defun container-equalised (container)
  "CONTAINER with every child at weight 1, widths kept, not entering child
containers; weights are reset, not redistributed. Focus is untouched."
  (replace-children container
                    (mapcar (lambda (child) (child-with child :weight 1))
                            (container-children container))))

(defun tree-sibling (tree item direction &key (wrap t))
  "The item DIRECTION (:next or :previous) of ITEM among its siblings in TREE,
wrapping unless WRAP is nil; nil when ITEM is the root, absent, or an only
child."
  (let ((children (sibling-children tree item)))
    (when (rest children)
      (let ((sibling (neighbour children (find-child children item) direction
                                :wrap wrap)))
        (and sibling (child-item sibling))))))

(defun container-with-rule (container rule)
  "CONTAINER with RULE as its rule; CONTAINER itself when RULE is already it."
  (if (eq rule (container-rule container))
      container
      (rebuild-container container :rule rule :params (shown-params container))))

(defun tree-set-rule (tree target rule)
  "TREE with RULE, a symbol (a type error otherwise), as the rule of the
container TARGET names (see TREE-CONTAINER-OF). Params and children are kept;
TREE itself when RULE is already that container's rule."
  (check-type rule symbol)
  (edit-container tree target
                  (lambda (container) (container-with-rule container rule))))

(defun tree-set-param (tree target key value)
  "TREE with param KEY set to VALUE (CONTAINER-WITH-PARAM) in the container
TARGET names (see TREE-CONTAINER-OF). TREE itself when KEY already holds VALUE."
  (edit-container tree target
                  (lambda (container)
                    (container-with-param container key value))))

(defun tree-clear-param (tree target key)
  "TREE with no param KEY stored (CONTAINER-WITHOUT-PARAM) in the container
TARGET names (see TREE-CONTAINER-OF). TREE itself when none was stored."
  (edit-container tree target
                  (lambda (container) (container-without-param container key))))

(defun tree-set-weight (tree window weight)
  "TREE with the weight of WINDOW's child set to WEIGHT, a positive real (a
float becomes a rational). A weight that is not positive is a type error. TREE
itself when the weight is already WEIGHT."
  (let ((weight (rational weight)))
    (check-type weight (rational (0)))
    (tree-update-child tree window
                       (lambda (old) (child-with old :weight weight)))))

(defun tree-set-marks (tree item function)
  "TREE with the marks of the child holding ITEM, a window or a container,
replaced by FUNCTION of them, and not normalised: only the path to that child is
rebuilt. TREE itself when ITEM is absent or the root, or the marks are
unchanged."
  (check-type item tree-window)
  (let ((lineage (lineage tree item)))
    (if (rest lineage)
        (replant-child lineage
                       (lambda (old)
                         (child-with old
                                     :marks (funcall function (child-marks old)))))
        tree)))

;;; Floating: a list of children beside the tree. An entry's item is a tree: a
;;; container, or a window, which is a tree of one item.

(defun floating-windows (floating)
  "The windows of FLOATING, a floating list, in stored order, those of a container
in tree order."
  (loop for entry in floating append (item-windows (child-item entry))))

(defun floating-entry (floating item)
  "The entry of FLOATING, a child, that is ITEM: a window that floats alone or a whole
floating container. NIL for an item inside one (see HOLDING-ENTRY)."
  (find-child floating item))

(defun entry-of (floating item)
  "The entry of FLOATING, a child, whose item is ITEM by SAME-ITEM-P: a whole
float seen across versions, including a container rebuilt under its id. NIL for
an item inside one."
  (find item floating :key #'child-item :test #'same-item-p))

(defun holding-entry (floating item)
  "The entry of FLOATING, a child, that holds ITEM, a window or a container: the one
that is ITEM, or whose container has ITEM at any depth. NIL when ITEM does not float."
  (find-if (lambda (entry) (lineage (child-item entry) item)) floating))

(defun holding-tree (tree floating item)
  "The tree that holds ITEM: its float's item when one of FLOATING holds it, else
TREE, the tiles."
  (let ((entry (holding-entry floating item)))
    (if entry (child-item entry) tree)))

(defun floating-window-box (floating window)
  "The box of the float of FLOATING, a floating list, that holds WINDOW: a rect of
fractions, or NIL when it does not float."
  (let ((entry (holding-entry floating window)))
    (and entry (child-box entry))))

(defun window-layer (floating window)
  "WINDOW's layer: :floating when a float of FLOATING, a floating list, holds it,
and :tiled otherwise."
  (if (holding-entry floating window) :floating :tiled))

(defun layer-windows (tree floating layer)
  "The windows of LAYER, :tiled or :floating: TREE's in tree order, FLOATING's
in stored order, never in stacking order."
  (ecase layer
    (:tiled (tree-windows tree))
    (:floating (floating-windows floating))))

(defun run-rule (container run)
  "The rule that keeps RUN, siblings in CONTAINER, arranged as it is in a container of
its own below a root: as CONTAINER's run-rule trait says, else its NESTABLE-RULE."
  (let* ((rule (container-rule container))
         (handler (rule-traits-run-rule (rule-traits rule))))
    (if handler
        (funcall handler container run)
        (nestable-rule rule))))

(defun kept-run (run from)
  "RUN, a container of children that left FROM, as the container that keeps them as they
were arranged there: under FROM's RUN-RULE, with its params, refitted from it
\(RULE-REFITTED). The children keep their weights, widths and marks."
  (rule-refitted (rebuild-container
                  run
                  :rule (run-rule from (mapcar #'child-item (container-children run)))
                  :params (shown-params from))
                 from))

(defun run-container (container run)
  "A new container of RUN, siblings in CONTAINER, alone, arranged as they are there
\(KEPT-RUN): CONTAINER without an id or its other children. The children keep their
weights and marks, not their widths."
  (kept-run (rebuild-container
             container
             :id nil
             :children (loop for child in (container-children container)
                             when (member (child-item child) run :test #'eq)
                               collect (child-with child :width nil)))
            container))

(defun floating-child (tree items)
  "The child that ITEMS, siblings in TREE, float as: a sole item's own, TREE's root as a
copy without an id, a run in one container (RUN-CONTAINER). NIL when TREE lacks them."
  (destructuring-bind (item &rest others) items
    (let ((container (second (lineage tree item))))
      (cond ((eq item tree) (child (rebuild-container tree :id nil)))
            ((null container) nil)
            (others (child (run-container container items)))
            (t (tree-child tree item))))))

(defun floated (tree floating items box)
  "ITEMS, a window, a container or a list of siblings, moved from TREE to the end of
FLOATING as one float (FLOATING-CHILD) at weight 1 and with no width, in BOX, a sole item
keeping its marks: (values tree* floating*). TREE's root leaves an empty one behind, which
keeps the id. Both unchanged when ITEMS are not in TREE."
  (let* ((items (alexandria:ensure-list items))
         (child (floating-child tree items)))
    (if child
        (values (if (eq (first items) tree)
                    (replace-children tree '())
                    (tree-remove-windows tree items))
                (append floating (list (child-with (fresh-child child) :box box))))
        (values tree floating))))

(defun unfloated (tree floating item tree-position)
  "ITEM, a whole float or an item inside one, inserted into TREE at TREE-POSITION
carrying its marks and no box, and taken out of FLOATING: (values tree* floating*). Both
unchanged when ITEM does not float. The float it leaves is for SETTLED-ENTRY to settle."
  (let ((entry (holding-entry floating item)))
    (if entry
        (values (tree-set-marks (tree-insert tree item tree-position)
                                item (constantly (occurrence-marks tree floating item)))
                (if (eq item (child-item entry))
                    (remove entry floating :test #'eq)
                    (with-entry floating item
                      (lambda (entry)
                        (reitem entry (remove-item (child-item entry) item))))))
        (values tree floating))))

(defun taken-out (tree floating item)
  "TREE and FLOATING without ITEM, an item already resolved in them, and the
child that held it: (values tree* floating* child). A whole float's entry leaves
FLOATING; an item in a tree leaves it (WITH-HOLDING-TREE). CHILD keeps ITEM's
marks, and a whole float's box. Nothing is normalised; the collection not
holding ITEM comes back EQ."
  (let ((entry (floating-entry floating item))
        (child (occurrence-child tree floating item)))
    (if entry
        (values tree (remove entry floating :test #'eq) entry)
        (multiple-value-call #'values
          (with-holding-tree tree floating item
            (lambda (held) (remove-item held item)))
          child))))

(defun with-holding-tree (tree floating target function)
  "TREE and FLOATING with FUNCTION, of a tree to a tree, applied to the tree that
holds TARGET: the tree of TARGET's floating entry when one of FLOATING holds it,
else TREE. The collection not holding TARGET comes back EQ."
  (if (holding-entry floating target)
      (values tree
              (with-entry floating target
                (lambda (entry)
                  (reitem entry (funcall function (child-item entry))))))
      (values (funcall function tree) floating)))

(defun occurrence-child (tree floating item)
  "The child that is ITEM's occurrence, a window's or a container's, in TREE or
FLOATING, whichever holds it, or NIL when neither does."
  (or (floating-entry floating item)
      (tree-child (holding-tree tree floating item) item)))

(defun occurrence-marks (tree floating window)
  "The marks of WINDOW's occurrence in TREE or FLOATING, whichever holds it, or
NIL when neither does."
  (let ((child (occurrence-child tree floating window)))
    (and child (child-marks child))))

(defun with-entry (floating item function)
  "FLOATING with the entry holding ITEM replaced by FUNCTION of it; FLOATING itself
when nothing changes or ITEM does not float."
  (let* ((entry (holding-entry floating item))
         (new (and entry (funcall function entry))))
    (if (eq new entry)
        floating
        (substitute new entry floating :test #'eq))))

(defun replaced (tree floating old new-child)
  "TREE and FLOATING with NEW-CHILD, a child holding the incoming item, in the
place of OLD, an item of either: (values tree* floating*). A floating entry
gives its position and box at weight 1 with no width; a tree slot its weight and
width with no box. The incoming item keeps its own marks."
  (let ((entry (floating-entry floating old)))
    (if entry
        (values tree
                (substitute (child-with entry
                                        :item (child-item new-child)
                                        :marks (child-marks new-child)
                                        :weight 1
                                        :width nil)
                            entry floating :test #'eq))
        (with-holding-tree tree floating old
          (lambda (held)
            (replant-child (lineage held old)
                           (lambda (place)
                             (child-with new-child
                                         :weight (child-weight place)
                                         :width (child-width place)
                                         :box nil))))))))

(defun exchanged (tree floating a b)
  "TREE and FLOATING with A and B, items of either, given each other's place
\(REPLACED for the fields): (values tree* floating* applied-p). In one holding
tree it is TREE-SWAP-ITEMS; across trees REPLACED runs three times through a
placeholder. Both collections come back EQ, with NIL, when an operand is absent,
one holds the other, or TREE-SWAP-ITEMS declines."
  (let ((a (resolved-item tree floating a))
        (b (resolved-item tree floating b)))
    (cond ((or (null a) (null b) (lineage a b) (lineage b a))
           (values tree floating nil))
          ((eq (holding-tree tree floating a) (holding-tree tree floating b))
           (let* ((held (holding-tree tree floating a))
                  (swapped (tree-swap-items held a b)))
             (if (eq swapped held)
                 (values tree floating nil)
                 (multiple-value-call #'values
                   (with-holding-tree tree floating a (constantly swapped))
                   t))))
          (t
           (let ((a-child (occurrence-child tree floating a))
                 (b-child (occurrence-child tree floating b))
                 (placeholder (child (list :swap-placeholder))))
             (multiple-value-bind (tree floating)
                 (replaced tree floating a placeholder)
               (multiple-value-bind (tree floating)
                   (replaced tree floating b a-child)
                 (multiple-value-call #'values
                   (replaced tree floating (child-item placeholder) b-child)
                   t))))))))

(defun with-occurrence-marks (tree floating window function)
  "WINDOW's marks, in whichever of TREE and FLOATING holds it, replaced by
FUNCTION of them: (values tree* floating*). The collection not holding WINDOW
comes back EQ."
  (if (tree-child tree window)
      (values (tree-set-marks tree window function) floating)
      (values tree
              (with-entry floating window
                (lambda (entry)
                  (let ((held (child-item entry)))
                    (if (eq held window)
                        (child-with entry :marks (funcall function (child-marks entry)))
                        (reitem entry (tree-set-marks held window function)))))))))

(defun without-windows (tree floating windows)
  "TREE and FLOATING without any of WINDOWS: (values tree* floating*). The tree
is normalised once when it holds one of them. A collection holding none comes
back EQ, and so does a float. A container may be left for SETTLED-ENTRY to settle."
  (values (if (some (lambda (window) (tree-child tree window)) windows)
              (tree-remove-windows tree windows)
              tree)
          (let ((kept (loop for entry in floating
                            for item = (child-item entry)
                            if (container-p item)
                              collect (reitem entry (tree-remove-windows item windows))
                            else unless (member item windows :test #'eq)
                                   collect entry)))
            (if (same-members-p kept floating) floating kept))))

;;; The shown tree: a host's tree with each embed replaced by what it shows

(defstruct (embedded (:include container)
                     (:copier nil)
                     (:constructor embedded
                         (context-id monitor-id id rule params children)))
  "A container of a shown tree that stands in an embed's place: its target's root, as
shown there, and the CONTEXT-ID and MONITOR-ID of the embed. Never stored."
  (context-id nil :read-only t)
  (monitor-id nil :read-only t))

(defun embedded-tree (embed target owned)
  "What EMBED, an embed of TARGET, its home's tree, shows in a host that holds the windows
OWNED, as an EMBEDDED container: TARGET without them and without embeds of its own, so
no cycle can arise, or NIL
when that leaves nothing. A root-only rule gives way to the one RUN-RULE keeps its
children by. The container stays when one window is left: it says where the embed is."
  (let* ((out (append (intersection (tree-windows target) owned :test #'eq)
                      (tree-embeds target)))
         (left (if out (tree-remove-windows target out) target))
         (children (container-children left)))
    (when children
      (embedded (embed-context-id embed) (embed-monitor-id embed) (container-id left)
                (run-rule left (mapcar #'child-item children))
                (shown-params left) children))))

(defun with-embedded (tree shown)
  "TREE with each embed replaced by its tree in SHOWN, an alist from embed to
container, at the embed's weight, width and minimised mark."
  (flet ((filled (child)
           (let ((item (child-item child)))
             (cond ((embed-p item)
                    (reitem child (cdr (assoc item shown :test #'eq))))
                   ((container-p item) (reitem child (with-embedded item shown)))
                   (t child)))))
    (replace-children tree (mapcar #'filled (container-children tree)))))

(defun shown-embeds (tree owned target-of)
  "What each embed of TREE, a host's, shows there: an alist from embed to the
EMBEDDED-TREE of its home's tree, which TARGET-OF answers for the embed, or NIL for none.
OWNED are the windows the host holds itself, tiled or floating, which no embed shows
there; one that two embeds would show is the first's."
  (loop with taken = owned
        for embed in (tree-embeds tree)
        for target = (funcall target-of embed)
        for shown = (and target (embedded-tree embed target taken))
        collect (cons embed shown)
        when shown
          do (setf taken (append (tree-windows shown) taken))))

(defun shown-tree (tree owned target-of)
  "TREE, a host's, as it is laid out: each embed replaced by what it shows (SHOWN-EMBEDS,
which takes OWNED and TARGET-OF). An embed with nothing to show takes no space. TREE
itself when it has no embeds. Never stored."
  (let ((embeds (tree-embeds tree)))
    (if (null embeds)
        tree
        (let* ((shown (shown-embeds tree owned target-of))
               (bare (mapcar #'car (remove-if #'cdr shown))))
          (with-embedded (if bare (tree-remove-windows tree bare) tree)
                         shown)))))

;;; Normalise

(defun collapsible-p (container)
  "True when CONTAINER has one child and a transparent rule."
  (and (container-children container)
       (null (rest (container-children container)))
       (rule-traits-transparent-p (rule-traits (container-rule container)))))

(defun normalise-child (child)
  "CHILD with its item normalised: nil when the item is an empty container; the
item's only child, at CHILD's weight and width with the inner child's marks,
minimised when CHILD is too, when the item is collapsible. CHILD itself when
nothing changed."
  (let ((item (child-item child)))
    (if (container-p item)
        (let ((item (normalise-container item)))
          (cond ((null (container-children item)) nil)
                ((collapsible-p item) (only-child-in-place (reitem child item)))
                (t (reitem child item))))
        child)))

(defun only-child-in-place (child)
  "The only child of the container CHILD holds, put where CHILD is: with CHILD's
weight, width and box and its own marks, minimised when CHILD is too."
  (let ((only (first (container-children (child-item child)))))
    (child-with only
                :weight (child-weight child)
                :width (child-width child)
                :box (child-box child)
                :marks (if (marked-minimised-p child)
                           (with-mark (child-marks only) :minimised :on)
                           (child-marks only)))))

(defun settled-entry (entry)
  "ENTRY of a floating list, normalised (NORMALISE-CHILD): NIL when no window is left
in it, and a plain float in ENTRY's box when one is, whatever the rule that held it."
  (let ((settled (normalise-child entry)))
    (if (and settled
             (container-p (child-item settled))
             (null (rest (item-windows (child-item settled)))))
        (settled-entry (only-child-in-place settled))
        settled)))

(defun normalise-container (container)
  "CONTAINER with its children normalised, bottom up. CONTAINER itself when
nothing changed."
  (replace-children container
                    (remove nil (mapcar #'normalise-child
                                        (container-children container)))))

(defun normalise (tree)
  "TREE with empty containers removed and transparent one-child containers
collapsed into their child, bottom up. The root is never removed or collapsed.
Idempotent; shares every subtree it does not change."
  (normalise-container tree))
