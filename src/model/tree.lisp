(in-package #:orrery.model)

;;;; The layout tree: immutable values, queries, edits and normalise.
;;;;
;;;; A tree is a container of children; a child holds an item, a container or
;;;; a window (any other object), and its weight. Every edit returns a new tree
;;;; that shares what it did not change. See design § The tree and its edits.

(defstruct (container (:constructor container (rule &key params children)))
  "A node: RULE (a symbol) lays out its CHILDREN, with PARAMS (a plist)."
  (rule nil :read-only t)
  (params nil :read-only t)
  (children nil :read-only t))

(defstruct (child (:constructor child (item &optional (weight 1))))
  "A membership: ITEM (a container or a window) with a positive rational WEIGHT.
The weight belongs to the place in the parent, not to the item."
  (item nil :read-only t)
  (weight 1 :read-only t))

;;; Children lists

(defun find-child (children window)
  "The child of CHILDREN whose item is WINDOW."
  (find window children :key #'child-item :test #'eq))

(defun same-members-p (a b)
  "True when lists A and B hold the same objects in the same order."
  (and (= (length a) (length b)) (every #'eq a b)))

(defun neighbour (list item direction &key wrap)
  "The element of LIST after (DIRECTION :next) or before (:previous) ITEM, or
nil: at an end, unless WRAP goes round; when ITEM is not in LIST."
  (let ((i (position item list :test #'eq))
        (n (length list)))
    (when i
      (let ((j (ecase direction (:next (1+ i)) (:previous (1- i)))))
        (if wrap
            (nth (mod j n) list)
            (and (< -1 j n) (nth j list)))))))

(defun swap-members (list a b)
  "LIST with the elements A and B exchanged."
  (mapcar (lambda (x) (cond ((eq x a) b) ((eq x b) a) (t x))) list))

(defun swap-with-neighbour (children child direction)
  "CHILDREN with CHILD exchanged with its DIRECTION neighbour, if it has one."
  (let ((other (neighbour children child direction)))
    (if other (swap-members children child other) children)))

(defun reitem (child item)
  "CHILD holding ITEM, with its weight; CHILD itself when ITEM is unchanged."
  (if (eq item (child-item child))
      child
      (child item (child-weight child))))

;;; Queries

(defun tree-windows (tree)
  "The windows of TREE, depth first, in order."
  (mapcan (lambda (child)
            (let ((item (child-item child)))
              (if (container-p item) (tree-windows item) (list item))))
          (container-children tree)))

(defun tree-container-of (tree window)
  "The container of TREE whose children hold WINDOW, depth first. TREE itself
when WINDOW is nil or absent."
  (or (and window (find-holder tree window)) tree))

(defun find-holder (container window)
  "The container within CONTAINER, itself included, that holds WINDOW."
  (let ((children (container-children container)))
    (if (find-child children window)
        container
        (some (lambda (child)
                (let ((item (child-item child)))
                  (and (container-p item) (find-holder item window))))
              children))))

;;; Rebuilding with sharing

(defun rebuild-container (container &key (rule (container-rule container))
                                      (params (container-params container))
                                      (children (container-children container)))
  "CONTAINER with the given slots replaced."
  (container rule :params params :children children))

(defun update-holder (container window fn)
  "CONTAINER with FN applied to the container holding WINDOW. Only the path to
that container is rebuilt; CONTAINER itself when WINDOW is absent."
  (if (find-child (container-children container) window)
      (funcall fn container)
      (let* ((old (container-children container))
             (new (mapcar (lambda (child) (update-child child window fn)) old)))
        (if (same-members-p new old)
            container
            (rebuild-container container :children new)))))

(defun update-child (child window fn)
  "CHILD with FN applied inside its item, if the item is a container."
  (let ((item (child-item child)))
    (if (container-p item)
        (reitem child (update-holder item window fn))
        child)))

(defun edit-container (tree window fn)
  "TREE, normalised, with FN (container to container) applied to the container
holding WINDOW; to the root when WINDOW is nil. Unchanged when WINDOW is absent."
  (normalise (if window
                 (update-holder tree window fn)
                 (funcall fn tree))))

(defun edit-children (tree window fn)
  "Like EDIT-CONTAINER, with FN taking and returning the children list."
  (edit-container tree window
                  (lambda (container)
                    (rebuild-container
                     container
                     :children (funcall fn (container-children container))))))

;;; Edits

(defun tree-contains-p (tree window)
  "True when WINDOW is in TREE."
  (member window (tree-windows tree) :test #'eq))

(defun insert-after (children new window)
  "CHILDREN with NEW placed directly after the child holding WINDOW."
  (loop for child in children
        collect child
        when (eq (child-item child) window) collect new))

(defun tree-insert (tree window position)
  "TREE with WINDOW added, weight 1, at POSITION: :first or :last in the root,
or (:after other) in the container holding OTHER (:last if OTHER is absent).
Unchanged when WINDOW is already in TREE."
  (let ((new (child window))
        (position (if (and (consp position)
                           (not (tree-contains-p tree (second position))))
                      :last
                      position)))
    (cond ((tree-contains-p tree window) tree)
          ((eq position :first)
           (edit-children tree nil (lambda (children) (cons new children))))
          ((eq position :last)
           (edit-children tree nil (lambda (children) (append children (list new)))))
          ((and (consp position) (eq (first position) :after))
           (edit-children tree (second position)
                          (lambda (children)
                            (insert-after children new (second position)))))
          (t (error "Unknown insert position ~S." position)))))

(defun tree-remove (tree window)
  "TREE without WINDOW."
  (edit-children tree window
                 (lambda (children)
                   (remove window children :key #'child-item :test #'eq))))

(defun tree-swap (tree window direction)
  "TREE with WINDOW exchanged with its :next or :previous sibling, each keeping
its weight. Unchanged at the end of the container; there is no wrap."
  (edit-children tree window
                 (lambda (children)
                   (swap-with-neighbour children (find-child children window)
                                        direction))))

(defun tree-promote (tree window)
  "TREE with WINDOW moved to first place in its container. The first child
swaps with the second instead, so promoting twice toggles the top two."
  (edit-children tree window
                 (lambda (children)
                   (let ((child (find-child children window)))
                     (cond ((null child) children)
                           ((eq child (first children))
                            (swap-with-neighbour children child :next))
                           (t (cons child (remove child children))))))))

(defun tree-set-rule (tree window rule)
  "TREE with RULE as the rule of the container holding WINDOW, the root when
WINDOW is nil. Params and children are kept."
  (edit-container tree window
                  (lambda (container) (rebuild-container container :rule rule))))

(defun params-with (params key value)
  "The plist PARAMS with KEY set to VALUE, replacing any earlier KEY."
  (list* key value (alexandria:remove-from-plist params key)))

(defun tree-set-param (tree window key value)
  "TREE with param KEY set to VALUE on the container holding WINDOW, the root
when WINDOW is nil. A float VALUE becomes a rational."
  (let ((value (if (floatp value) (rational value) value)))
    (edit-container tree window
                    (lambda (container)
                      (rebuild-container
                       container
                       :params (params-with (container-params container)
                                            key value))))))

(defun tree-set-weight (tree window weight)
  "TREE with the weight of WINDOW's child set to WEIGHT, a positive real (a
float becomes a rational). A weight that is not positive is a type error."
  (let ((weight (rational weight)))
    (check-type weight (rational (0)))
    (edit-children tree window
                   (lambda (children)
                     (substitute (child window weight)
                                 (find-child children window) children)))))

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
  (let* ((old (container-children container))
         (new (remove nil (mapcar #'normalise-child old))))
    (if (same-members-p new old)
        container
        (rebuild-container container :children new))))

(defun normalise (tree)
  "TREE with empty containers removed and transparent one-child containers
collapsed into their child, bottom up. The root is never removed or collapsed.
Idempotent; shares every subtree it does not change."
  (normalise-container tree))

;;; Resize: moving an edge

(defvar *minimum-share* 1/20
  "The smallest share of its container's extent that an edge move may leave a
side. A side already at or below it may grow, never shrink.")

(defun clamp-transfer (grower giver delta)
  "The part of DELTA, a share of the extent, that moving an edge may apply
between two sides whose shares are GROWER and GIVER. A positive DELTA takes
from the giver, a negative one from the grower; neither goes below
*MINIMUM-SHARE*, and a side already at or below it gives nothing."
  (flet ((spare (share) (max 0 (- share *minimum-share*))))
    (cond ((plusp delta) (min delta (spare giver)))
          ((minusp delta) (- (min (- delta) (spare grower))))
          (t 0))))

(defun child-plus-weight (child amount)
  "CHILD with AMOUNT added to its weight."
  (child (child-item child) (+ (child-weight child) amount)))

(defun trade-weight (children grower giver delta)
  "CHILDREN with weight moved from GIVER to GROWER, both members of CHILDREN,
so that GROWER's share of the list grows by what CLAMP-TRANSFER allows of
DELTA. Their sum is kept and every other child is the same object. CHILDREN
itself when nothing moves."
  (let* ((total (reduce #'+ children :key #'child-weight))
         (applied (clamp-transfer (/ (child-weight grower) total)
                                  (/ (child-weight giver) total)
                                  delta))
         (moved (* applied total)))
    (if (zerop applied)
        children
        (mapcar (lambda (child)
                  (cond ((eq child grower) (child-plus-weight child moved))
                        ((eq child giver) (child-plus-weight child (- moved)))
                        (t child)))
                children))))

(defun edge-direction (axis edge)
  "Which sibling shares EDGE on AXIS: :previous, :next, or nil when the edge
lies across the axis or AXIS is nil."
  (ecase edge
    (:left (and (eq axis :horizontal) :previous))
    (:right (and (eq axis :horizontal) :next))
    (:top (and (eq axis :vertical) :previous))
    (:bottom (and (eq axis :vertical) :next))))

(defun trade-edge (children child axis edge delta)
  "CHILDREN with CHILD's EDGE moved by DELTA on AXIS: weight traded with the
sibling that shares the edge. CHILDREN itself when the edge has no sibling."
  (let* ((direction (edge-direction axis edge))
         (giver (and direction (neighbour children child direction))))
    (if giver
        (trade-weight children child giver delta)
        children)))

(defun replace-children (container children)
  "CONTAINER with CHILDREN; CONTAINER itself when they are its own."
  (if (same-members-p children (container-children container))
      container
      (rebuild-container container :children children)))

(defun default-move-edge (container child edge delta)
  "The edge-move handler of a rule without its own: trade weight along the
rule's axis, as the design's axis table says."
  (let ((axis (rule-traits-axis (rule-traits (container-rule container)))))
    (replace-children container
                      (trade-edge (container-children container) child axis edge
                                  delta))))

(defun edge-move-handler (container)
  "The edge-move handler of CONTAINER's rule."
  (or (rule-traits-move-edge (rule-traits (container-rule container)))
      'default-move-edge))

(defun tree-move-edge (tree window edge delta)
  "TREE with EDGE (:left, :right, :top or :bottom) of WINDOW's tile moved by
DELTA, a fraction of the container's extent: positive grows the window. The
rule's edge-move handler decides what that changes. Unchanged when WINDOW is nil
or absent, or the move does nothing."
  (if window
      (let ((delta (rational delta)))
        (edit-container
         tree window
         (lambda (container)
           (funcall (edge-move-handler container) container
                    (find-child (container-children container) window)
                    edge delta))))
      tree))
