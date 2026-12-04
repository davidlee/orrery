(in-package #:orrery.model)

;;;; The tree: immutable values, queries, edits and normalise.
;;;;
;;;; A tree is a container of children; a child holds an item, a container or
;;;; a window (any other object), and its weight. Every edit returns a new tree
;;;; that shares what it did not change, or its input when it changes nothing.
;;;; See design § The tree and its edits.

(defstruct (container
            (:constructor container
                (rule &key ((:params params-argument))
                        ((:children children-argument))
                 &aux (params (copy-list params-argument))
                      (children (copy-list children-argument)))))
  "A container: RULE (a symbol) lays out its CHILDREN, with PARAMS (a plist). The
constructor copies the lists it is given; the readers return the stored lists,
which are shared with the tree and must not be modified."
  (rule nil :type symbol :read-only t)
  (params nil :type list :read-only t)
  (children nil :type list :read-only t))

(setf (documentation 'container-params 'function)
      "The params of CONTAINER: shared with the tree, never to be modified."
      (documentation 'container-children 'function)
      "The children of CONTAINER: shared with the tree, never to be modified.")

(defstruct (child (:constructor child (item &optional (weight 1))))
  "A membership: ITEM (a container or a window) with a positive rational WEIGHT.
The weight belongs to the place in the parent, not to the item."
  (item nil :read-only t)
  (weight 1 :read-only t))

;;; Children lists: container positions

(defun find-child (children window)
  "The child of CHILDREN whose item is WINDOW."
  (find window children :key #'child-item :test #'eq))

(defun reitem (child item)
  "CHILD holding ITEM, with its weight; CHILD itself when ITEM is unchanged."
  (if (eq item (child-item child))
      child
      (child item (child-weight child))))

(defun with-item (children child item)
  "CHILDREN with their member CHILD holding ITEM, at CHILD's weight."
  (substitute (reitem child item) child children))

(defun place-child (children new position)
  "CHILDREN with NEW, not a member, placed at POSITION: :first or :last, or
\(:before C) or (:after C) next to the member C."
  (let ((index (if (atom position)
                   (ecase position (:first 0) (:last (length children)))
                   (destructuring-bind (side anchor) position
                     (+ (position anchor children)
                        (ecase side (:before 0) (:after 1)))))))
    (append (subseq children 0 index) (list new) (nthcdr index children))))

(defun move-child (children child position)
  "CHILDREN with CHILD, a member, moved to POSITION: a position of PLACE-CHILD,
or (:swap C) to exchange places with the member C. CHILD keeps its weight."
  (if (and (consp position) (eq (first position) :swap))
      (swap-members children child (second position))
      (place-child (remove child children) child position)))

(defun swap-position (children child direction)
  "The position that exchanges CHILD with its DIRECTION neighbour in CHILDREN,
or nil at the end."
  (let ((other (neighbour children child direction)))
    (and other (list :swap other))))

;;; The lineage: the one traversal edits use

(deftype tree-window ()
  "What edits accept as a window: any object but nil and :root. Containers are
not windows, but the type does not exclude them."
  '(not (member nil :root)))

(defun lineage (tree window)
  "WINDOW and the containers holding it, innermost first: (WINDOW parent …
TREE). Nil when WINDOW is not in TREE, and for :root. Any tail is the lineage
of the container it starts with. Each window must occur once in TREE
\(REQ-025 criterion 4); with duplicates the first depth-first match wins."
  (labels ((walk (item path)
             (cond ((eq item window) (cons item path))
                   ((container-p item)
                    (some (lambda (child) (walk (child-item child) (cons item path)))
                          (container-children item))))))
    (walk tree nil)))

(defun replant (lineage new)
  "The root of LINEAGE with LINEAGE's first item replaced by NEW. Only the
containers on LINEAGE are rebuilt, each keeping its rule and params and each
child its weight; every other subtree is shared. The root itself when NEW is
the item it replaces."
  (destructuring-bind (old &optional parent &rest above) lineage
    (if parent
        (let* ((children (container-children parent))
               (child (find-child children old)))
          (replant (cons parent above)
                   (replace-children parent
                                     (with-item children child new))))
        new)))

(defun climb-answer (lineage question &rest arguments)
  "The first answer up LINEAGE, (X G . above): each G's QUESTION handler is
asked about X's child in it, with ARGUMENTS, until one answers non-nil.
Returns that answer and the tail (X G . above) where it came; nil when no
container answers. Edge moves and directional moves climb by it."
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

(defun tree-windows (tree)
  "The windows of TREE, depth first, in order."
  (mapcan (lambda (child)
            (let ((item (child-item child)))
              (if (container-p item) (tree-windows item) (list item))))
          (container-children tree)))

(defun tree-container-of (tree target)
  "The container TARGET names in TREE: TREE for :root, the container holding a
window, or nil for a window not in TREE. A type error for nil."
  (first (target-lineage tree target)))

;;; Rebuilding with sharing

(defun rebuild-container (container &key (rule (container-rule container))
                                      (params (container-params container))
                                      (children (container-children container)))
  "CONTAINER with the given slots replaced."
  (container rule :params params :children children))

(defun replace-children (container children)
  "CONTAINER with CHILDREN; CONTAINER itself when they are its own."
  (if (same-members-p children (container-children container))
      container
      (rebuild-container container :children children)))

(defun edit-container (tree target fn)
  "TREE, normalised, with FN (container to container) applied to the container
TARGET names (see TREE-CONTAINER-OF). TREE itself, not normalised, when TARGET
is a window not in TREE."
  (let ((lineage (target-lineage tree target)))
    (if lineage
        (normalise (replant-with lineage fn))
        tree)))

(defun edit-holder (tree window fn)
  "Like EDIT-CONTAINER for the container holding WINDOW, a TREE-WINDOW (a type
error otherwise), with FN taking that container and WINDOW's child in it."
  (check-type window tree-window)
  (edit-container tree window
                  (lambda (container)
                    (funcall fn container
                             (find-child (container-children container) window)))))

(defun move-window (tree window position-fn)
  "TREE with WINDOW's child moved within its container to the position
POSITION-FN gives from the children and that child; unchanged when it gives
nil."
  (edit-holder tree window
               (lambda (container child)
                 (let* ((children (container-children container))
                        (position (funcall position-fn children child)))
                   (if position
                       (replace-children container
                                         (move-child children child position))
                       container)))))

;;; Edits

(defun policy-position (policy focused &optional hint)
  "The tree-insert position POLICY gives a new window when FOCUSED, a window
or NIL, is in focus: :first and :last as they are, :after-focused as (:after
FOCUSED), or :last when nothing is focused. HINT, nil or (TARGET SIDE), wins
when TARGET is FOCUSED: (:beside TARGET SIDE). A hint on any other window
lapses."
  (destructuring-bind (&optional target side) hint
    (if (and target (eq target focused))
        (list :beside target side)
        (ecase policy
          ((:first :last) policy)
          (:after-focused (if focused (list :after focused) :last))))))

(defun side-rule (side)
  "The rule of a container made beside a window on SIDE: share-h for :left and
:right, share-v for :top and :bottom."
  (ecase side ((:left :right) 'share-h) ((:top :bottom) 'share-v)))

(defun side-ordered (side item anchor)
  "ITEM and ANCHOR in the order they take in a container made on SIDE of
ANCHOR: ITEM first for :left and :top."
  (ecase side
    ((:left :top) (list item anchor))
    ((:right :bottom) (list anchor item))))

(defun group-children (children anchor members rule)
  "CHILDREN with their member ANCHOR replaced by a child holding a container of
RULE over MEMBERS, in order, and the other members of CHILDREN removed. ANCHOR
is one of MEMBERS and one of CHILDREN. The
group takes the summed weight of the siblings (the members that were in
CHILDREN). Inside, siblings keep their weights when there are two or more;
every other member has weight 1. The group has no params."
  (let* ((siblings (remove-if-not (lambda (entry) (member entry children))
                                  members))
         (inside (mapcar (lambda (entry)
                           (if (and (rest siblings) (member entry siblings))
                               entry
                               (child (child-item entry))))
                         members))
         (group (child (container rule :children inside)
                       (reduce #'+ siblings :key #'child-weight))))
    (loop for entry in children
          if (eq entry anchor) collect group
          else unless (member entry siblings) collect entry)))

(defun resolve-position (tree position)
  "POSITION as tree-insert places by it in TREE: (:before OTHER), (:after
OTHER) or (:beside OTHER SIDE) becomes :last when OTHER is not in TREE; any
other POSITION is itself."
  (if (and (consp position) (not (lineage tree (second position))))
      :last
      position))

(defun tree-insert (tree window position)
  "TREE with WINDOW, a TREE-WINDOW, added with weight 1 at POSITION: :first or
:last in the root, or (:before other) or (:after other) in the container
holding OTHER (:last if OTHER is absent); or (:beside target side), where the
beside handler of the target's container gives a position, or nil, and then
WINDOW and the target are grouped on SIDE (see GROUP-CHILDREN). Unchanged when
WINDOW is already in TREE."
  (check-type window tree-window)
  (let* ((resolved (resolve-position tree position))
         (other (and (consp resolved) (second resolved)))
         (new (child window)))
    (labels ((insert-at (container position)
               (replace-children container
                                 (place-child (container-children container)
                                              new position)))
             (insert-beside (container anchor side)
               (let ((place (funcall (rule-handler (container-rule container) :beside)
                                     container anchor side)))
                 (if place
                     (insert-at container place)
                     (replace-children
                      container
                      (group-children (container-children container) anchor
                                      (side-ordered side new anchor)
                                      (side-rule side)))))))
      (cond ((lineage tree window) tree)
            (other
             (edit-holder tree other
                          (lambda (container anchor)
                            (if (eq (first resolved) :beside)
                                (insert-beside container anchor (third resolved))
                                (insert-at container (list (first resolved) anchor))))))
            (t (edit-container tree :root
                               (lambda (container)
                                 (insert-at container resolved))))))))

(defun remove-window (tree window)
  "TREE without WINDOW, not normalised; TREE itself when WINDOW is absent."
  (let ((lineage (lineage tree window)))
    (if lineage
        (replant-with (rest lineage)
                      (lambda (parent)
                        (replace-children parent
                                          (remove window (container-children parent)
                                                  :key #'child-item :test #'eq))))
        tree)))

(defun tree-remove-windows (tree windows)
  "TREE without any of WINDOWS, normalised once. Windows not in TREE are
ignored."
  (normalise (reduce #'remove-window windows :initial-value tree)))

(defun already-grouped-p (members rule parent parent-is-root-p)
  "True when grouping MEMBERS, windows of the tree, under RULE would change
nothing. That needs a transparent RULE (see RULE-TRAITS) and either a single
member, or MEMBERS being exactly PARENT's children, in order, with PARENT a
container of RULE that is not the root (PARENT-IS-ROOT-P false). PARENT is the
container holding the group's anchor."
  (and (rule-traits-transparent-p (rule-traits rule))
       (or (null (rest members))
           (and (not parent-is-root-p)
                (eq rule (container-rule parent))
                (= (length members) (length (container-children parent)))
                (every #'eq members
                       (mapcar #'child-item (container-children parent)))))))

(defun tree-group (tree anchor members rule)
  "TREE with ANCHOR, a TREE-WINDOW, replaced by a new container of RULE (no
params) holding MEMBERS, windows in order that include ANCHOR once; the other
members move there from where they were (see GROUP-CHILDREN for weights). A
caller's mistake (MEMBERS without ANCHOR or with a repeat) is an error. Members
not in TREE are ignored. TREE itself when ANCHOR is absent or the edit would
change nothing (see ALREADY-GROUPED-P)."
  (check-type anchor tree-window)
  (unless (and (= 1 (count anchor members :test #'eq))
               (= (length members)
                  (length (remove-duplicates members :test #'eq))))
    (error "Group members must hold the anchor once and no window twice: ~S"
           members))
  (let* ((members (remove-if-not (lambda (window) (lineage tree window)) members))
         (lineage (lineage tree anchor))
         (parent (second lineage)))
    (if (or (null lineage)
            (already-grouped-p members rule parent (null (cddr lineage))))
        tree
        (let* ((others (remove-if (lambda (window)
                                    (find-child (container-children parent) window))
                                  members))
               (removed (reduce #'remove-window others :initial-value tree)))
          (normalise
           (replant-with (rest (lineage removed anchor))
                         (lambda (container)
                           (let ((children (container-children container)))
                             (replace-children
                              container
                              (group-children
                               children (find-child children anchor)
                               (mapcar (lambda (window)
                                         (or (find-child children window)
                                             (child window)))
                                       members)
                               rule))))))))))

(defun tree-swap (tree window direction)
  "TREE with WINDOW exchanged with its :next or :previous sibling, each keeping
its weight. Unchanged at the end of the container; there is no wrap."
  (move-window tree window
               (lambda (children child)
                 (swap-position children child direction))))

(defun tree-promote (tree window)
  "TREE with WINDOW moved to first place in its container. The first child
swaps with the second instead, so promoting twice toggles the top two."
  (move-window tree window
               (lambda (children child)
                 (if (eq child (first children))
                     (swap-position children child :next)
                     :first))))

(defun tree-set-rule (tree target rule)
  "TREE with RULE, a symbol (a type error otherwise), as the rule of the
container TARGET names (see TREE-CONTAINER-OF). Params and children are kept;
TREE itself when RULE is already that container's rule."
  (check-type rule symbol)
  (edit-container tree target
                  (lambda (container)
                    (if (eq rule (container-rule container))
                        container
                        (rebuild-container container :rule rule)))))

(defun tree-set-param (tree target key value)
  "TREE with param KEY set to VALUE on the container TARGET names (see
TREE-CONTAINER-OF). A float VALUE becomes a rational. TREE itself when KEY
already holds VALUE."
  (let ((value (if (floatp value) (rational value) value)))
    (edit-container tree target
                    (lambda (container)
                      (let* ((old (container-params container))
                             (new (params-with old key value)))
                        (if (eq new old)
                            container
                            (rebuild-container container :params new)))))))

(defun tree-set-weight (tree window weight)
  "TREE with the weight of WINDOW's child set to WEIGHT, a positive real (a
float becomes a rational). A weight that is not positive is a type error. TREE
itself when the weight is already WEIGHT."
  (let ((weight (rational weight)))
    (check-type weight (rational (0)))
    (edit-holder tree window
                 (lambda (container old)
                   (if (eql weight (child-weight old))
                       container
                       (replace-children
                        container
                        (substitute (child window weight) old
                                    (container-children container))))))))

;;; Normalise

(defun collapsible-p (container)
  "True when CONTAINER has one child and a transparent rule."
  (and (container-children container)
       (null (rest (container-children container)))
       (rule-traits-transparent-p (rule-traits (container-rule container)))))

(defun normalise-child (child)
  "CHILD with its item normalised: nil when the item is an empty container;
the item's only child's item when the item is collapsible. CHILD itself when
nothing changed."
  (let ((item (child-item child)))
    (if (container-p item)
        (let ((item (normalise-container item)))
          (cond ((null (container-children item)) nil)
                ((collapsible-p item)
                 (reitem child (child-item (first (container-children item)))))
                (t (reitem child item))))
        child)))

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
