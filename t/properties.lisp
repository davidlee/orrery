;;;; Property tests: the model's invariants over random trees, areas and edit
;;;; sequences. See design § Verification → Property tests.
;;;;
;;;; FiveAM's FOR-ALL, no shrinking. Generators build DATA (tree literals, edit
;;;; lists, rects), so a failing trial prints its counterexample as it would
;;;; read in a unit test. Every property runs under WITH-FIXED-RANDOM-STATE:
;;;; the same seed gives the same trials.

(in-package #:orrery/tests)

(def-suite* properties :in :unit)

;;; The one random state

(defvar *property-seed* 20260101
  "The seed every property starts from.")

(defvar *property-trials* 300
  "How many random trials each FOR-ALL runs. The trees are small, so it is cheap.")

(defmacro with-fixed-random-state (&body body)
  "Run BODY, the FOR-ALLs of one property, with *RANDOM-STATE* seeded from
*PROPERTY-SEED* and *PROPERTY-TRIALS* trials each."
  `(let ((*random-state* (sb-ext:seed-random-state *property-seed*))
         (*num-trials* *property-trials*))
     ,@body))

;;; Random choices (all draw from *RANDOM-STATE*)

(defun random-between (low high)
  "A random integer from LOW to HIGH, both included."
  (+ low (random (1+ (- high low)))))

(defun chance-p (n)
  "True with probability 1/N."
  (zerop (random n)))

(defun random-weight ()
  "A positive rational weight, from 1/3 to 5."
  (/ (random-between 1 5) (random-between 1 3)))

(defun random-delta ()
  "An edge-move delta in [-1, 1], in steps of 1/100 or 1/10."
  (* (random-between -10 10) (alexandria:random-elt '(1/100 1/10))))

;;; Generators: thunks, as FOR-ALL wants them

(defparameter *built-in-rules* '(share-h share-v master-stack overlay))

(defparameter *window-pool* '(0 1 2 3 4 5)
  "The windows edit sequences draw from. Few, so removes and re-inserts of the
same window happen.")

(defun random-params (rule)
  "Params for RULE that respect the floor: a :ratio for master-stack."
  (if (eq rule 'master-stack)
      (list :ratio (/ (random-between 1 19) 20))
      '()))

(defun gen-tree-literal (&key (rules *built-in-rules*) (max-depth 3)
                          (max-children 4) (allow-empty t))
  "A generator of tree literals (see t/tree-literal.lisp): containers of RULES
nested to MAX-DEPTH, up to MAX-CHILDREN children each, random positive weights,
windows the distinct integers 0, 1, ... in order. With ALLOW-EMPTY, containers
may have no children, so normalise has work; without it every container has
at least one."
  (lambda ()
    (let ((next-window 0))
      (labels ((container-form (depth)
                 (let ((rule (alexandria:random-elt rules)))
                   (list* rule (random-params rule)
                          (loop repeat (random-between (if allow-empty 0 1)
                                                       max-children)
                                collect (child-form depth)))))
               (child-form (depth)
                 (let ((item (if (and (plusp depth) (chance-p 2))
                                 (container-form (1- depth))
                                 (prog1 next-window (incf next-window))))
                       (weight (random-weight)))
                   (if (= weight 1) item (list item weight)))))
        (container-form max-depth)))))

(defun random-coordinate (low high)
  "A random rational from LOW to HIGH: an integer or a multiple of 1/8."
  (let ((whole (random-between low high)))
    (if (chance-p 2) whole (+ whole (/ (random-between 0 7) 8)))))

(defun random-extent ()
  "A positive rational: often small, so that leaves round to nothing."
  (let ((whole (if (chance-p 3) (random-between 1 12) (random-between 1 2000))))
    (if (chance-p 2) whole (+ whole (/ (random-between 0 7) 8)))))

(defun gen-area ()
  "A generator of rects: integer or eighth-fraction slots, sizes from 1 up."
  (lambda ()
    (rect (random-coordinate -1000 1000) (random-coordinate -1000 1000)
          (random-extent) (random-extent))))

(defun gen-history ()
  "A generator of focus histories: a few windows of the pool of tree windows
0..15, most recent first, in random order."
  (lambda ()
    (let ((windows (alexandria:shuffle (alexandria:iota 16))))
      (subseq windows 0 (random-between 0 8)))))

(defun random-position ()
  "An insert position: :first, :last, or before or after a pool window."
  (alexandria:random-elt
   (list :first :last (list :before (alexandria:random-elt *window-pool*))
         (list :after (alexandria:random-elt *window-pool*)))))

(defun random-windows ()
  "One to three pool windows, possibly repeated."
  (loop repeat (random-between 1 3)
        collect (alexandria:random-elt *window-pool*)))

(defun random-pool-history ()
  "A focus history of one to three distinct pool windows, most recent first."
  (subseq (alexandria:shuffle (copy-list *window-pool*)) 0 (random-between 1 3)))

(defun random-edit ()
  "One edit as data, naming pool windows (:root for the root where a container
is targeted)."
  (let ((window (alexandria:random-elt *window-pool*)))
    (ecase (alexandria:random-elt '(:insert :insert :insert :remove :remove
                                    :swap :promote :set-rule :set-param
                                    :set-weight :move-edge :move :move :move))
      (:insert (list :insert window (random-position)))
      (:remove (list :remove (random-windows)))
      (:swap (list :swap window (alexandria:random-elt '(:next :previous))))
      (:promote (list :promote window))
      (:set-rule (list :set-rule (alexandria:random-elt (cons :root *window-pool*))
                       (alexandria:random-elt *built-in-rules*)))
      (:set-param (list :set-param
                        (alexandria:random-elt (cons :root *window-pool*))
                        (alexandria:random-elt '(:ratio :k))
                        (alexandria:random-elt '(1/4 1/2 3/4))))
      (:set-weight (list :set-weight window (random-weight)))
      (:move-edge (list :move-edge window
                        (alexandria:random-elt '(:left :right :top :bottom))
                        (random-delta)))
      (:move (list :move :nth (random 1000)
                   (alexandria:random-elt '(:left :right :top :bottom))
                   :history (random-pool-history)
                   :entry-position (alexandria:random-elt '(:after-recent :last)))))))

(defun gen-edit-sequence ()
  "A generator of lists of up to 30 edits as data."
  (lambda ()
    (loop repeat (random-between 0 30) collect (random-edit))))

(defun gen-edit-root ()
  "A generator of root literals for edit sequences: a flat tree, windows from
the pool."
  (gen-tree-literal :max-depth 0 :allow-empty nil))

(defun gen-nested-edit-root ()
  "A generator of nested root literals for edit sequences: containers to depth
2, none empty; the low windows are pool windows."
  (gen-tree-literal :max-depth 2 :allow-empty nil))

(defun random-edge (rule)
  "An edge to move under RULE: usually one the rule can act on, sometimes any."
  (alexandria:random-elt
   (if (chance-p 4)
       '(:left :right :top :bottom)
       (ecase rule
         (share-h '(:left :right))
         (share-v '(:top :bottom))
         (master-stack '(:left :right :top :bottom))))))

(defun gen-edge-move ()
  "A generator of (FORM WINDOW EDGE DELTA): a flat share-h, share-v or
master-stack root of 1 to 5 children and an edge move of one of its windows."
  (let ((trees (gen-tree-literal :rules '(share-h share-v master-stack)
                                :max-depth 0 :max-children 5 :allow-empty nil)))
    (lambda ()
      (let ((form (funcall trees)))
        (list form
              (random-between 0 (1- (length (cddr form))))
              (random-edge (first form))
              (random-delta))))))

;;; Edits as data

(defun nth-window (tree index)
  "The window of TREE at INDEX modulo their number: a random move draws its
window from the tree it is applied to. Nil when TREE has none."
  (let ((windows (tree-windows tree)))
    (and windows (nth (mod index (length windows)) windows))))

(defun apply-move (tree index side &key history entry-position)
  "TREE with the window at INDEX (see NTH-WINDOW) moved towards SIDE; TREE
itself when it has no window."
  (let ((window (nth-window tree index)))
    (if window
        (tree-move tree window side :history history :entry-position entry-position)
        tree)))

(defun apply-edit (tree edit)
  "TREE with EDIT, a list (KIND . ARGUMENTS), applied: the arguments are those
of the tree function of that kind, but a move, (:MOVE :NTH INDEX SIDE . INPUTS),
names its window by its INDEX among the windows of TREE."
  (destructuring-bind (kind . arguments) edit
    (if (eq kind :move)
        (apply #'apply-move tree (rest arguments))
        (apply (ecase kind
                 (:insert 'tree-insert) (:remove 'tree-remove-windows)
                 (:swap 'tree-swap)
                 (:promote 'tree-promote) (:set-rule 'tree-set-rule)
                 (:set-param 'tree-set-param)
                 (:set-weight 'tree-set-weight) (:move-edge 'tree-move-edge))
               tree arguments))))

(defun windows-after (windows edit)
  "The set of windows that should be in the tree after EDIT, given those in it
before: only an insert adds one and only a remove drops those it lists."
  (case (first edit)
    (:insert (adjoin (second edit) windows))
    (:remove (set-difference windows (second edit)))
    (t windows)))

(defun literal-windows (form)
  "The windows of the container literal FORM, in order, by a walk of the data:
independent of the tree structs and of tree-windows."
  (loop for child-form in (cddr form)
        for item = (if (weighted-form-p child-form) (first child-form) child-form)
        append (if (consp item) (literal-windows item) (list item))))

(defun leaf-ids (container)
  "The windows of CONTAINER by a recursive walk of its children."
  (loop for child in (container-children container)
        for item = (child-item child)
        append (if (container-p item) (leaf-ids item) (list item))))

(defparameter *conservation-area* (rect 0 0 1000 800)
  "The area the conservation property evaluates in.")

(defun plan-windows (tree &optional (area *conservation-area*) history)
  "The windows of the plan of TREE in AREA, hidden entries included, in plan
order. The one place that reads a plan's window ids."
  (mapcar #'car (evaluate tree area history)))

(defun same-windows-p (windows expected)
  "True when WINDOWS and EXPECTED, lists of integers, hold the same windows."
  (equal (sort (copy-list windows) #'<) (sort (copy-list expected) #'<)))

(defun conservation-defect (root-form edits)
  "NIL, or (EDIT TREE-FORM EXPECTED) for the first of EDITS after which the
leaves of the tree, or the windows of its plan, started from ROOT-FORM, are not
exactly EXPECTED: the windows of the literal, changed only by inserts and
removes."
  (loop with tree = (tree-of root-form)
        with expected = (literal-windows root-form)
        for edit in edits
        do (setf tree (apply-edit tree edit)
                 expected (windows-after expected edit))
        unless (and (same-windows-p (leaf-ids tree) expected)
                    (same-windows-p (plan-windows tree) expected))
          return (list edit (tree-form tree) expected)))

(defun canonical-form-p (tree)
  "True when TREE is in canonical form, by the definition (ADR-004 section 4):
no container but the root without children, and none but the root with a
transparent rule and exactly one child. Does not call normalise."
  (labels ((canonical-container-p (container root-p)
             (let ((children (container-children container)))
               (and (or root-p
                        (and children
                             (not (and (null (rest children))
                                       (rule-traits-transparent-p
                                        (rule-traits (container-rule container)))))))
                    (every (lambda (child)
                             (let ((item (child-item child)))
                               (or (not (container-p item))
                                   (canonical-container-p item nil))))
                           children)))))
    (canonical-container-p tree t)))

(defun canonical-defect (root-form edits)
  "NIL, or (EDIT TREE-FORM) for the first of EDITS, applied in turn from
ROOT-FORM made canonical, after which the tree is not in canonical form. The
start is normalised because generated literals are not canonical, and an edit
that changes nothing keeps its input as it is."
  (loop with tree = (normalise (tree-of root-form))
        for edit in edits
        do (setf tree (apply-edit tree edit))
        unless (canonical-form-p tree)
          return (list edit (tree-form tree))))

(defmacro for-all-edit-sequences ((root-form edits) &body body)
  "Run BODY for random EDITS from each kind of root: an empty root, a flat
one and a nested one, ROOT-FORM bound to its literal."
  `(progn
     (for-all ((,edits (gen-edit-sequence)))
       (let ((,root-form '(master-stack ())))
         ,@body))
     (dolist (roots (list (gen-edit-root) (gen-nested-edit-root)))
       (for-all ((,root-form roots)
                 (,edits (gen-edit-sequence)))
         ,@body))))

;;; Properties

(test normalise-is-idempotent-on-random-trees
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal
                     :rules (cons 'opaque-rule *built-in-rules*))))
      (let* ((tree (tree-of form))
             (once (normalise tree)))
        (is-tree (tree-form once) (normalise once))
        (is (equal (tree-windows tree) (tree-windows once)))))))

(test canonical-form-p-follows-the-definition
  (with-rules ((op) (tr :transparent-p t))
    (is-true (canonical-form-p (tree-of `(,op () a (,op () b) (,tr () c d)))))
    ;; the root is excepted from both rules
    (is-true (canonical-form-p (tree-of `(,tr ()))))
    (is-true (canonical-form-p (tree-of `(,tr () a))))
    (is-false (canonical-form-p (tree-of `(,op () a (,op ())))))
    (is-false (canonical-form-p (tree-of `(,op () a (,tr () b)))))
    (is-false (canonical-form-p (tree-of `(,op () (,op () (,tr () a))))))))

(test edits-keep-canonical-form
  (with-fixed-random-state
    (for-all-edit-sequences (root edits)
      (let ((defect (canonical-defect root edits)))
        (is (null defect) "from ~S, the edit ~S left ~S not canonical"
            root (first defect) (second defect))))))

(test windows-conserved
  (with-fixed-random-state
    (for-all-edit-sequences (root edits)
      (let ((defect (conservation-defect root edits)))
        (is (null defect) "from ~S, the edit ~S left ~S; expected windows ~S"
            root (first defect) (second defect) (third defect))))))

(test evaluation-has-one-plan-entry-per-window
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal))
              (area (gen-area))
              (history (gen-history)))
      (let ((tree (tree-of form)))
        (is (equal (tree-windows tree)
                   (plan-windows tree area history)))))))

;;; An edit that changes nothing returns its input

(defun unchanged-but-new-defect (root-form edits)
  "NIL, or (EDIT TREE-FORM) for the first of EDITS, applied in turn from
ROOT-FORM, whose result prints as its input yet is not its input."
  (loop with tree = (tree-of root-form)
        for edit in edits
        for result = (apply-edit tree edit)
        when (and (not (eq result tree))
                  (equal (tree-form result) (tree-form tree)))
          return (list edit (tree-form tree))
        do (setf tree result)))

(test an-edit-that-changes-nothing-returns-its-input
  (with-fixed-random-state
    (for-all ((root (gen-tree-literal :max-depth 2))
              (edits (gen-edit-sequence)))
      (let ((defect (unchanged-but-new-defect root edits)))
        (is (null defect)
            "the edit ~S of ~S changed nothing but returned a new tree"
            (first defect) (second defect))))))

;;; active-child agrees with its reference definition

(defun reference-active-child (container history)
  "The previous ACTIVE-CHILD, kept as the reference: the child of CONTAINER
holding the first window of HISTORY found inside it, else the first child."
  (flet ((holds-p (child window)
           (let ((item (child-item child)))
             (if (container-p item)
                 (member window (tree-windows item) :test #'eq)
                 (eq item window)))))
    (let ((children (container-children container)))
      (or (some (lambda (window)
                  (find-if (lambda (child) (holds-p child window)) children))
                history)
          (first children)))))

(defun tree-containers (tree)
  "TREE and every container below it, depth first."
  (cons tree (mapcan (lambda (child)
                       (let ((item (child-item child)))
                         (and (container-p item) (tree-containers item))))
                     (container-children tree))))

(test active-child-agrees-with-reference
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal))
              (history (gen-history)))
      (dolist (container (tree-containers (tree-of form)))
        (is (eq (reference-active-child container history)
                (active-child container history))
            "active-child of ~S with history ~S differs from the reference"
            (tree-form container) history)))))

;;; Share rules partition their container exactly

(defun tile-rect (item plan)
  "The rounded rect an ITEM got: a window's own, a container's bounding box of
its windows."
  (if (container-p item)
      (let ((rects (mapcar (lambda (window)
                             (placement-rect (plan-placement plan window)))
                           (tree-windows item))))
        (let ((x0 (reduce #'min rects :key #'rect-x))
              (y0 (reduce #'min rects :key #'rect-y))
              (x1 (reduce #'max rects :key (lambda (r) (+ (rect-x r) (rect-width r)))))
              (y1 (reduce #'max rects :key (lambda (r) (+ (rect-y r) (rect-height r))))))
          (rect x0 y0 (- x1 x0) (- y1 y0))))
      (placement-rect (plan-placement plan item))))

(defun partition-defect (container outer plan)
  "NIL when, in PLAN, the children of CONTAINER (a share-h or share-v tree
whose every container has windows) exactly partition OUTER along the axis, each
spanning OUTER across it, and so do those of every container below. Else a
description of the first child that does not fit."
  (multiple-value-bind (start size cross-start cross-size)
      (ecase (rule-traits-axis (rule-traits (container-rule container)))
        (:horizontal (values #'rect-x #'rect-width #'rect-y #'rect-height))
        (:vertical (values #'rect-y #'rect-height #'rect-x #'rect-width)))
    (or (loop with position = (funcall start outer)
              for child in (container-children container)
              for tile = (tile-rect (child-item child) plan)
              unless (and (= (funcall start tile) position)
                          (= (funcall cross-start tile) (funcall cross-start outer))
                          (= (funcall cross-size tile) (funcall cross-size outer)))
                return (list :tile tile :expected-start position :in outer)
              do (incf position (funcall size tile))
              finally (unless (= position (+ (funcall start outer)
                                             (funcall size outer)))
                        (return (list :ends-at position :in outer))))
        (some (lambda (child)
                (let ((item (child-item child)))
                  (and (container-p item)
                       (partition-defect item (tile-rect item plan) plan))))
              (container-children container)))))

(defun rect-area (rect)
  (* (rect-width rect) (rect-height rect)))

(defun rounded (area)
  "AREA with each of its four edges rounded to an integer: the oracle for what
the evaluator's leaf step does to a tile."
  (let ((x0 (round (rect-x area)))
        (y0 (round (rect-y area)))
        (x1 (round (+ (rect-x area) (rect-width area))))
        (y1 (round (+ (rect-y area) (rect-height area)))))
    (rect x0 y0 (- x1 x0) (- y1 y0))))

(test share-rules-partition-the-area-exactly
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal :rules '(share-h share-v)
                                     :max-depth 0 :allow-empty nil))
              (area (gen-area)))
      (let* ((outer (rounded area))
             (plan (evaluate (tree-of form) area '())))
        (is (null (partition-defect (tree-of form) outer plan))
            "the children of ~S in ~S do not partition: ~S"
            form area (partition-defect (tree-of form) outer plan))))
    (for-all ((form (gen-tree-literal :rules '(share-h share-v) :allow-empty nil))
              (area (gen-area)))
      (let* ((outer (rounded area))
             (plan (evaluate (tree-of form) area '())))
        (is (null (partition-defect (tree-of form) outer plan))
            "the tree ~S in ~S does not partition: ~S"
            form area (partition-defect (tree-of form) outer plan))
        (is (= (rect-area outer) (reduce #'+ plan :key (lambda (entry)
                                                         (rect-area (placement-rect (cdr entry))))))
            "the leaf areas of ~S in ~S do not sum to the area" form area)))))

;;; Edge moves climb: one container changes, keeping its sum and the floor

(defun shares (weights)
  "WEIGHTS as fractions of their total."
  (let ((total (reduce #'+ weights)))
    (mapcar (lambda (weight) (/ weight total)) weights)))

(defun below-floor-p (before after)
  "True when a share in BEFORE above *minimum-share* is below it in AFTER."
  (loop for old in before for new in after
        thereis (and (> old *minimum-share*) (< new *minimum-share*))))

(defun container-weights (container)
  (mapcar #'child-weight (container-children container)))

(defun sharing-weights (container)
  "The weights of CONTAINER's children that share its extent: all of them, the
stack but not the master under master-stack."
  (let ((weights (container-weights container)))
    (if (eq (container-rule container) 'master-stack) (rest weights) weights)))

(defun divider-shares (container)
  "The divider's two shares, master and stack, of a master-stack CONTAINER."
  (let ((ratio (getf (container-params container) :ratio 1/2)))
    (list ratio (- 1 ratio))))

(defun corresponding-containers (before after)
  "The pairs (BEFORE-CONTAINER . AFTER-CONTAINER) of the containers of two
trees of the same shape, depth first."
  (cons (cons before after)
        (loop for old in (container-children before)
              for new in (container-children after)
              when (container-p (child-item old))
                append (corresponding-containers (child-item old) (child-item new)))))

(defun changed-pair-p (pair)
  "True when the containers of PAIR differ in their own weights or params."
  (destructuring-bind (before . after) pair
    (or (not (equal (container-weights before) (container-weights after)))
        (not (equal (container-params before) (container-params after))))))

(defun changed-container-defect (before after)
  "NIL, or what is wrong with the edge move that turned the container BEFORE
into AFTER: the weights' sum changed, more than two children changed, an overlay
was edited, or a side that was above the floor ended below it."
  (let ((old (container-weights before))
        (new (container-weights after)))
    (cond ((eq (container-rule before) 'overlay) (list :overlay-edited))
          ((/= (reduce #'+ old) (reduce #'+ new)) (list :sum-changed new))
          ((> (count nil (mapcar #'= old new)) 2) (list :more-than-two-moved new))
          ((below-floor-p (shares (sharing-weights before))
                          (shares (sharing-weights after)))
           (list :below-floor (tree-form after)))
          ((and (eq (container-rule before) 'master-stack)
                (below-floor-p (divider-shares before) (divider-shares after)))
           (list :divider-below-floor (tree-form after))))))

(defun bystander-defect (pairs changed)
  "NIL, or the first of PAIRS other than CHANGED, a pair of containers, whose
after is not eq to its before though it is no ancestor of CHANGED's."
  (loop for (before . after) in pairs
        unless (or (eq before after)
                   (member (car changed) (tree-containers before)))
          return (list :rebuilt (tree-form before))))

(defun edge-move-changes (form window edge delta)
  "Move EDGE of WINDOW by DELTA in the tree FORM (normalised first). Return the
tree before, the tree after, the pairs of their corresponding containers, and
those of the pairs whose own weights or params changed."
  (let* ((before (normalise (tree-of form)))
         (after (tree-move-edge before window edge delta))
         (pairs (corresponding-containers before after)))
    (values before after pairs (remove-if-not #'changed-pair-p pairs))))

(defun edge-move-defect (form window edge delta)
  "NIL, or what is wrong with moving EDGE of WINDOW by DELTA in the tree FORM:
more than one container changed; a changed container that breaks its sum or the
floor; a container rebuilt that is not above the changed one; a tree that is a
copy though nothing changed."
  (multiple-value-bind (before after pairs changed)
      (edge-move-changes form window edge delta)
    (cond ((rest changed)
           (list :several-containers-changed
                 (mapcar (lambda (pair) (tree-form (car pair))) changed)))
          ((null changed)
           (and (not (eq before after)) (list :unchanged-but-new (tree-form after))))
          (t (or (changed-container-defect (car (first changed)) (cdr (first changed)))
                 (bystander-defect pairs (first changed)))))))

(defun gen-nested-edge-move ()
  "A generator of (FORM WINDOW EDGE DELTA): a root of any built-in rule nested
to depth 2, none empty, and an edge move of one of its windows."
  (let ((trees (gen-nested-edit-root)))
    (lambda ()
      (let ((form (funcall trees)))
        (list form
              (alexandria:random-elt (literal-windows form))
              (alexandria:random-elt '(:left :right :top :bottom))
              (random-delta))))))

(test edge-move-climbs
  (with-fixed-random-state
    (dolist (generator (list (gen-edge-move) (gen-nested-edge-move)))
      (for-all (((form window edge delta) generator))
        (let ((defect (edge-move-defect form window edge delta)))
          (is (null defect) "moving ~S of ~S by ~S in ~S: ~S"
              edge window delta form defect))))))

(test edge-move-generator-reaches-an-ancestor
  ;; guards the property against passing for want of climbs: some random move
  ;; must change a container above the window's own
  (with-fixed-random-state
    (let ((generator (gen-nested-edge-move))
          (climbs 0))
      (dotimes (trial *property-trials*)
        (destructuring-bind (form window edge delta) (funcall generator)
          (multiple-value-bind (before after pairs changed)
              (edge-move-changes form window edge delta)
            (declare (ignore after pairs))
            (when (and changed
                       (not (eq (car (first changed)) (second (lineage before window)))))
              (incf climbs)))))
      (is (plusp climbs) "no random edge move climbed in ~D trials" *property-trials*))))

;;; Directional move

(defun edit-with-history (edit history)
  "EDIT, with HISTORY as the :history input when it is a move."
  (if (eq (first edit) :move)
      (destructuring-bind (nth index side &key entry-position &allow-other-keys)
          (rest edit)
        (list :move nth index side :history history :entry-position entry-position))
      edit))

(defun move-kind (before after window)
  "How WINDOW moved from the tree BEFORE to the tree AFTER: :unchanged,
:within (its container holds the same items, reordered), :enter (it is deeper)
or :climb (it is shallower); nil for the rest."
  (let ((old (lineage before window))
        (new (lineage after window)))
    (cond ((eq before after) :unchanged)
          ((null (and old new)) nil)
          ((null (set-exclusive-or (child-items (second old)) (child-items (second new))))
           :within)
          ((> (length new) (length old)) :enter)
          ((< (length new) (length old)) :climb))))

(test move-generator-includes-steps-enters-and-climbs
  ;; guards the move properties against passing for want of real moves
  (with-fixed-random-state
    (let ((roots (gen-nested-edit-root))
          (sequences (gen-edit-sequence))
          (kinds '()))
      (dotimes (trial *property-trials*)
        (let ((tree (tree-of (funcall roots))))
          (dolist (edit (funcall sequences))
            (let ((moved (apply-edit tree edit)))
              (when (eq (first edit) :move)
                (pushnew (move-kind tree moved (nth-window tree (third edit))) kinds))
              (setf tree moved)))))
      (dolist (kind '(:within :enter :climb))
        (is (member kind kinds) "no generated move was a ~S in ~D trials"
            kind *property-trials*)))))

;;; Handlers agree with geometry (DEC-022)

(defun on-side-p (side tile of)
  "True when TILE lies wholly on SIDE of the rect OF, by direct comparison."
  (ecase side
    (:right (>= (rect-x tile) (+ (rect-x of) (rect-width of))))
    (:left (<= (+ (rect-x tile) (rect-width tile)) (rect-x of)))
    (:bottom (>= (rect-y tile) (+ (rect-y of) (rect-height of))))
    (:top (<= (+ (rect-y tile) (rect-height tile)) (rect-y of)))))

(defun step-geometry-defects (form inputs)
  "Two values: the (WINDOW SIDE ANSWER) of every step answer in the container
FORM, with INPUTS, whose sibling's unrounded tile is not on that side of the
child's, and how many answers there were."
  (let* ((container (tree-of form))
         (children (container-children container))
         (tiles (mapcar #'placement-rect
                        (funcall (container-rule container) children
                                 (container-params container) *tile*
                                 (first children))))
         (handler (rule-handler (container-rule container) :step))
         (defects '())
         (answers 0))
    (loop for child in children
          for tile in tiles
          do (dolist (side '(:left :right :top :bottom))
               (let ((answer (apply handler container child side inputs)))
                 (when answer
                   (incf answers)
                   (let ((sibling-tile (nth (position (second answer) children) tiles)))
                     (unless (on-side-p side sibling-tile tile)
                       (push (list (child-item child) side (answer-data answer))
                             defects)))))))
    (values defects answers)))

(test handlers-agree-with-geometry
  (with-fixed-random-state
    (dolist (rule '(share-h share-v master-stack))
      (let ((answers 0))
        (for-all ((form (gen-tree-literal :rules (list rule) :max-depth 0
                                          :max-children 5 :allow-empty nil))
                  (history (gen-history)))
          (let ((inputs (list :history history :entry-position
                              (alexandria:random-elt '(:after-recent :last)))))
            (multiple-value-bind (defects count) (step-geometry-defects form inputs)
              (incf answers count)
              (is (null defects) "in ~S with ~S, a step answer is off its side: ~S"
                  form inputs defects))))
        (is (plusp answers) "~S gave no step answer to check" rule)))))

;;; The focused window stays visible

(defun focused-window-defect (root-form edits history)
  "NIL, or (EDIT TREE-FORM) for the first of EDITS, applied in turn from
ROOT-FORM with HISTORY as every move's input, after which evaluating the tree
with HISTORY succeeds, the tree holds the window HISTORY starts with, and that
window is missing from the plan or hidden though its rounded rect has area."
  (loop with focused = (first history)
        with tree = (tree-of root-form)
        for edit in edits
        do (setf tree (apply-edit tree (edit-with-history edit history)))
        do (let ((plan (ignore-errors (evaluate tree *conservation-area* history))))
             (when (and plan (member focused (tree-windows tree)))
               (let ((placement (plan-placement plan focused)))
                 (unless (and placement
                              (or (placement-visible-p placement)
                                  (not (has-area-p (placement-rect placement)))))
                   (return (list edit (tree-form tree)))))))))

(test focused-window-stays-visible
  (with-fixed-random-state
    (for-all-edit-sequences (root edits)
      (let* ((history (random-pool-history))
             (defect (focused-window-defect root edits history)))
        (is (null defect) "from ~S with history ~S, the edit ~S left ~S"
            root history (first defect) (second defect))))))
