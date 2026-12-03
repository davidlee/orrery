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
  "A node: RULE (a symbol) lays out its CHILDREN, with PARAMS (a plist). The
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

;;; Children lists

(defun find-child (children window)
  "The child of CHILDREN whose item is WINDOW."
  (find window children :key #'child-item :test #'eq))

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
  (or (and window (find-container-of tree window)) tree))

(defun find-container-of (container window)
  "The container within CONTAINER, itself included, that holds WINDOW."
  (let ((children (container-children container)))
    (if (find-child children window)
        container
        (some (lambda (child)
                (let ((item (child-item child)))
                  (and (container-p item) (find-container-of item window))))
              children))))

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

(defun update-container-of (container window fn)
  "CONTAINER with FN applied to the container holding WINDOW. Only the path to
that container is rebuilt; CONTAINER itself when WINDOW is absent."
  (if (find-child (container-children container) window)
      (funcall fn container)
      (replace-children container
                        (mapcar (lambda (child) (update-child child window fn))
                                (container-children container)))))

(defun update-child (child window fn)
  "CHILD with FN applied inside its item, if the item is a container."
  (let ((item (child-item child)))
    (if (container-p item)
        (reitem child (update-container-of item window fn))
        child)))

(defun edit-container (tree window fn)
  "TREE, normalised, with FN (container to container) applied to the container
holding WINDOW; to the root when WINDOW is nil. Unchanged when WINDOW is absent."
  (normalise (if window
                 (update-container-of tree window fn)
                 (funcall fn tree))))

(defun edit-children (tree window fn)
  "Like EDIT-CONTAINER, with FN taking and returning the children list."
  (edit-container tree window
                  (lambda (container)
                    (replace-children
                     container (funcall fn (container-children container))))))

;;; Edits

(defun insert-after (children new window)
  "CHILDREN with NEW placed directly after the child holding WINDOW."
  (loop for child in children
        collect child
        when (eq (child-item child) window) collect new))

(defun policy-position (policy focused)
  "The tree-insert position POLICY gives a new window when FOCUSED, a window
or NIL, is in focus: :first and :last as they are, :after-focused as (:after
FOCUSED), or :last when nothing is focused."
  (ecase policy
    ((:first :last) policy)
    (:after-focused (if focused (list :after focused) :last))))

(defun resolve-position (tree position)
  "POSITION as tree-insert places by it in TREE: (:after OTHER) becomes :last
when OTHER is not in TREE; any other POSITION is itself."
  (if (and (consp position) (not (find-container-of tree (second position))))
      :last
      position))

(defun tree-insert (tree window position)
  "TREE with WINDOW added, weight 1, at POSITION: :first or :last in the root,
or (:after other) in the container holding OTHER (:last if OTHER is absent).
Unchanged when WINDOW is already in TREE."
  (let ((new (child window))
        (resolved (resolve-position tree position)))
    (cond ((find-container-of tree window) tree)
          ((eq resolved :first)
           (edit-children tree nil (lambda (children) (cons new children))))
          ((eq resolved :last)
           (edit-children tree nil
                          (lambda (children) (append children (list new)))))
          ((and (consp resolved) (eq (first resolved) :after))
           (edit-children tree (second resolved)
                          (lambda (children)
                            (insert-after children new (second resolved)))))
          (t (error "Unknown insert position ~S." position)))))

(defun remove-window (tree window)
  "TREE without WINDOW, not normalised; TREE itself when WINDOW is absent."
  (update-container-of tree window
                       (lambda (container)
                         (replace-children
                          container
                          (remove window (container-children container)
                                  :key #'child-item :test #'eq)))))

(defun tree-remove-windows (tree windows)
  "TREE without any of WINDOWS, normalised once. Windows not in TREE are
ignored."
  (normalise (reduce #'remove-window windows :initial-value tree)))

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
  "TREE with RULE, a symbol (a type error otherwise), as the rule of the
container holding WINDOW, the root when WINDOW is nil. Params and children are
kept; TREE itself when RULE is already that container's rule."
  (check-type rule symbol)
  (edit-container tree window
                  (lambda (container)
                    (if (eq rule (container-rule container))
                        container
                        (rebuild-container container :rule rule)))))

(defun tree-set-param (tree window key value)
  "TREE with param KEY set to VALUE on the container holding WINDOW, the root
when WINDOW is nil. A float VALUE becomes a rational. TREE itself when KEY
already holds VALUE."
  (let ((value (if (floatp value) (rational value) value)))
    (edit-container tree window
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
    (edit-children tree window
                   (lambda (children)
                     (let ((old (find-child children window)))
                       (if (or (null old) (eql weight (child-weight old)))
                           children
                           (substitute (child window weight) old children)))))))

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
