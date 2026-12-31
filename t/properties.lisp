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
  "The seed every property starts from. No reach count hangs on it: the chrome
fills' rare give-way shapes come from the exemplars the property checks first
(DEC-225).")

(defvar *property-trials* 300
  "How many random trials each FOR-ALL runs. The trees are small, so it is cheap.")

(defmacro with-fixed-random-state (&body body)
  "Run BODY, the FOR-ALLs of one property, with *RANDOM-STATE* seeded from
*PROPERTY-SEED* and *PROPERTY-TRIALS* trials each."
  `(let ((*random-state* (sb-ext:seed-random-state *property-seed*))
         (*num-trials* *property-trials*))
     ,@body))

;;; Reach: a property over master-stacks must place a centred layout

(defvar *centred-trials* 0
  "How many trials of the running property placed a centred layout.")

(defun centred-container-p (container)
  "True when CONTAINER is a master-stack with a window in each side column."
  (and (eq 'master-stack (container-rule container))
       (multiple-value-bind (left master right)
           (master-columns (container-children container) (rule-params container))
         (declare (ignore master))
         (and left right t))))

(defun note-centred (form)
  "Count the trial of the tree literal FORM when it places a centred layout."
  (when (some #'centred-container-p (tree-containers (tree-of form)))
    (incf *centred-trials*)))

(defmacro with-centred-reach ((&optional (required t)) &body body)
  "Run BODY, the FOR-ALLs of one property, whose trials call NOTE-CENTRED; when
REQUIRED, fail if no trial placed a centred layout: the property would be
vacuous over the layout the :left-max param makes."
  `(let ((*centred-trials* 0))
     ,@body
     (when ,required
       (is (plusp *centred-trials*) "no trial placed a centred layout"))))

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

(defun random-width ()
  "A random child width: nil half the time, else a positive rational from 1/5
to 12."
  (if (chance-p 2) nil (/ (random-between 1 12) (random-between 1 5))))

(defun random-delta ()
  "An edge-move delta in [-1, 1], in steps of 1/100 or 1/10."
  (* (random-between -10 10) (alexandria:random-elt '(1/100 1/10))))

;;; Generators: thunks, as FOR-ALL wants them

(defparameter *window-pool* '(0 1 2 3 4 5)
  "The windows edit sequences draw from. Few, so removes and re-inserts of the
same window happen.")

(defun random-left-max ()
  "A flat :left-max plist: usually a cap of 0 to 6, so some are above the stack
size, sometimes :all, sometimes none."
  (case (random-between 0 8)
    (0 '())
    (1 (list :left-max :all))
    (t (list :left-max (random-between 0 6)))))

(defun random-params (rule)
  "Params for RULE, the flat plist of a tree literal, that respect the floor: a
:ratio and a :left-max for master-stack; for tabbed, half the time, a
:bar-height of 0 to 40; for run-h, each half the time, a :width of 1/20 to 1
and a :margin of 0 to 64."
  (case rule
    (master-stack (list* :ratio (/ (random-between 1 19) 20) (random-left-max)))
    (tabbed (if (chance-p 2) (list :bar-height (random-between 0 40)) '()))
    (run-h (append (when (chance-p 2) (list :width (/ (random-between 1 20) 20)))
                   (when (chance-p 2) (list :margin (random-between 0 64)))))
    (t '())))

(defun gen-tree-literal (&key (rules (rules-without-reserve)) root-rule
                          (max-depth 3) (max-children 4) (allow-empty t)
                          (weight #'random-weight) (width #'random-width))
  "A generator of tree literals (see t/tree-literal.lisp): containers of RULES
nested to MAX-DEPTH, up to MAX-CHILDREN children each, positive weights from
the thunk WEIGHT and widths from the thunk WIDTH, windows the distinct integers
0, 1, ... in order. With ROOT-RULE, the root container's rule is ROOT-RULE,
whatever RULES say; without it the root draws from RULES like every container.
With ALLOW-EMPTY, containers may have no children, so normalise has work;
without it every container has at least one."
  (lambda ()
    (let ((next-window 0))
      (labels ((container-form (depth &optional forced-rule)
                 (let ((rule (or forced-rule (alexandria:random-elt rules))))
                   (list* rule (random-params rule)
                          (loop repeat (random-between (if allow-empty 0 1)
                                                       max-children)
                                collect (child-form depth)))))
               (child-form (depth)
                 (let ((item (if (and (plusp depth) (chance-p 2))
                                 (container-form (1- depth))
                                 (prog1 next-window (incf next-window))))
                       (weight (funcall weight))
                       (width (funcall width)))
                   (child-literal item weight width))))
        (container-form max-depth root-rule)))))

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

(defun random-side ()
  (alexandria:random-elt *sides*))

(defun random-policy ()
  (alexandria:random-elt '(:first :last :after-focused)))

(defun random-placed-window ()
  "The window a placement brings: often one never in the tree, so that the
placement changes it, sometimes a pool window, which may be there already."
  (if (chance-p 4)
      (alexandria:random-elt *window-pool*)
      (random-between 100 104)))

(defun random-group-others ()
  "Where the other members of a group come from: indices, drawn into the tree's
windows when the group is applied, and sometimes :ghost, a window in no tree."
  (loop repeat (random-between 0 3)
        collect (if (chance-p 8) :ghost (random 1000))))

(defun random-move (&optional (kind (alexandria:random-elt '(:move :join))))
  "One directional move or join as data: KIND (:move or :join, drawn by default),
a window by its index among the tree's, a side, a focus history and an entry
policy."
  (list kind :nth (random 1000)
        (alexandria:random-elt *sides*)
        :history (random-pool-history)
        :entry-policy (alexandria:random-elt '(:after-recent :last))))

(defun random-column-edit ()
  "One edit of a master-stack's columns as data: a mirror, or an adjust-left-max
of one step either way, on a master-stack drawn by index (see
MASTER-STACK-WINDOW)."
  (if (chance-p 2)
      (list :mirror :nth (random 1000))
      (list :adjust-left-max :nth (random 1000) (alexandria:random-elt '(-1 1)))))

(defun random-edit ()
  "One edit as data, naming pool windows (:root for the root where a container
is targeted). The steps that name a window name it by its index among the
tree's (see STEP-WM), and an unwrap names the container by an index and a
level above the window, as an unwrap edit reads them (see APPLY-EDIT)."
  (let ((window (alexandria:random-elt *window-pool*)))
    (ecase (alexandria:random-elt '(:insert :insert :insert :remove :remove
                                    :swap :to-end :set-rule :set-param
                                    :set-weight :move-edge :move :move
                                    :join :join :adopt :group :group :focus :split
                                    :unwrap))
      (:insert (list :insert window (random-position)))
      (:remove (list :remove (random-windows)))
      (:swap (list :swap window (alexandria:random-elt '(:next :previous))))
      (:to-end (list :to-end window (alexandria:random-elt '(:first :last))))
      (:set-rule (list :set-rule (alexandria:random-elt (cons :root *window-pool*))
                       (alexandria:random-elt (rules-without-reserve))))
      (:set-param (list :set-param
                        (alexandria:random-elt (cons :root *window-pool*))
                        (alexandria:random-elt '(:ratio :k))
                        (alexandria:random-elt '(1/4 1/2 3/4))))
      (:set-weight (list :set-weight window (random-weight)))
      (:move-edge (list :move-edge window
                        (alexandria:random-elt *sides*)
                        (random-delta)))
      (:move (random-move :move))
      (:join (random-move :join))
      (:adopt (list :adopt (random-placed-window) (random-policy)))
      (:group (list :group :nth (random 1000) (random-group-others) (random 10)
                    (alexandria:random-elt (rules-without-reserve))))
      (:focus (list :focus :nth (random 1000)))
      (:split (list :split (random-side)))
      (:unwrap (list :unwrap :nth (random 1000) (random 10))))))

(defun random-edits ()
  "One draw of an edit sequence: one edit, or a short run that exercises the
insertion hint: a split of the focused window then an adopt, which honours the
hint, or a refocus between them, after which the hint lapses unless the focus
came back to its target."
  (let ((index (random 1000))
        (other (random 1000)))
    (case (random 6)
      (0 (list (list :focus :nth index) (list :split (random-side))
               (list :adopt (random-placed-window) (random-policy))))
      (1 (list (list :focus :nth index) (list :split (random-side))
               (list :focus :nth other)
               (list :adopt (random-placed-window) (random-policy))))
      (t (list (random-edit))))))

(defun gen-edit-sequence ()
  "A generator of lists of up to 30 edits as data."
  (lambda ()
    (let ((size (random-between 0 30))
          (edits '()))
      (loop while (< (length edits) size)
            do (setf edits (append edits (random-edits))))
      (subseq edits 0 size))))

(defun gen-edit-root ()
  "A generator of root literals for edit sequences: a flat tree, windows from
the pool."
  (gen-tree-literal :max-depth 0 :allow-empty nil))

(defun gen-nested-edit-root ()
  "A generator of nested root literals for edit sequences: containers to depth
2, none empty; the low windows are pool windows."
  (gen-tree-literal :max-depth 2 :allow-empty nil))

(defun window-leaf-count (form)
  "How many windows FORM, a tree literal, holds."
  (loop for child in (cddr form)
        for item = (if (weighted-form-p child) (first child) child)
        sum (if (consp item) (window-leaf-count item) 1)))

(defun wrap-window-leaf (form index)
  "FORM, a tree literal, with the window at INDEX, counted from 0 in order,
wrapped in a lone opaque container, (TABBED () W) or (OVERLAY () W); FORM itself
when it holds no window at INDEX."
  (let ((seen 0))
    (labels ((leaf (window)
               (if (= (incf seen) (1+ index))
                   (list (alexandria:random-elt '(tabbed overlay)) '() window)
                   window))
             (item (form)
               (if (consp form) (container form) (leaf form)))
             (child (form)
               (if (weighted-form-p form)
                   (cons (item (first form)) (rest form))
                   (item form)))
             (container (form)
               (list* (first form) (second form) (mapcar #'child (cddr form)))))
      (if (< index (window-leaf-count form)) (container form) form))))

(defun gen-lone-opaque-edit-root ()
  "A generator of nested root literals as GEN-NESTED-EDIT-ROOT makes them, each
with one of its windows, drawn at random, held by a lone opaque container (see
WRAP-WINDOW-LEAF): an edit that reaches that container can leave it collapsible
when it is normalised away, so that a rule edit replaces the anchor."
  (let ((trees (gen-nested-edit-root)))
    (lambda ()
      (let ((form (funcall trees)))
        (wrap-window-leaf form (random (window-leaf-count form)))))))

(defun random-edge (rule)
  "An edge to move under RULE: usually one the rule can act on, sometimes any."
  (alexandria:random-elt
   (if (chance-p 4)
       *sides*
       (ecase rule
         (share-h '(:left :right))
         (share-v '(:top :bottom))
         (master-stack *sides*)))))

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

(defun window-at (windows index)
  "The window at INDEX modulo the number of WINDOWS; nil when there are none."
  (and windows (nth (mod index (length windows)) windows)))

(defun apply-at-window (tree index window-of function)
  "TREE with FUNCTION applied to TREE and the window WINDOW-OF draws from TREE
at INDEX; TREE itself when it draws none."
  (let ((window (funcall window-of tree index)))
    (if window (funcall function tree window) tree)))

(defun nth-window (tree index)
  "The window of TREE at INDEX modulo their number: a random move draws its
window from the tree it is applied to. Nil when TREE has none."
  (window-at (tree-windows tree) index))

(defun apply-move (edit tree index side &key history entry-policy)
  "TREE with the window at INDEX (see NTH-WINDOW) moved or joined towards SIDE
by EDIT, TREE-MOVE or TREE-JOIN; TREE itself when it has no window."
  (apply-at-window tree index #'nth-window
                   (lambda (tree window)
                     (funcall edit tree window side
                              :history history :entry-policy entry-policy))))

(defun master-stack-window (tree index)
  "A window held directly by a master-stack with a stack window, chosen by INDEX
modulo their number; nil when TREE has none."
  (let ((candidates (remove-if-not
                     (lambda (window)
                       (let ((holder (tree-container-of tree window)))
                         (and (eq 'master-stack (container-rule holder))
                              (rest (container-children holder)))))
                     (tree-windows tree))))
    (window-at candidates index)))

(defun apply-column-edit (tree index function)
  "TREE with FUNCTION, container to container, applied to the master-stack the
window MASTER-STACK-WINDOW draws at INDEX sits in; TREE itself when there is
none."
  (apply-at-window tree index #'master-stack-window
                   (lambda (tree window)
                     (edit-container tree window function))))

(defun apply-edit (tree edit)
  "TREE with EDIT, a list (KIND . ARGUMENTS), applied: the arguments are those
of the tree function of that kind, but a move or join, (:MOVE or :JOIN :NTH INDEX
SIDE . INPUTS), names its window by its INDEX among the windows of TREE, a group
is APPLY-GROUP's, and an unwrap, (:UNWRAP :NTH INDEX LEVEL), unwraps the
container LEVEL above that window among the containers above it below the root,
modulo, or that window's root when it has no other, which the unwrap refuses. The
kinds that change nothing but the tree: every kind but :FOCUS, :SPLIT, :ADOPT and
:REMOVE, which STEP-WM takes."
  (destructuring-bind (kind . arguments) edit
    (case kind
      (:move (apply #'apply-move 'tree-move tree (rest arguments)))
      (:join (apply #'apply-move 'tree-join tree (rest arguments)))
      (:unwrap (apply-at-window
                tree (third edit) #'nth-window
                (lambda (tree window)
                  (let* ((containers (rest (lineage tree window)))
                         (targets (or (butlast containers) containers)))
                    (values (tree-unwrap
                             tree (nth (mod (fourth edit) (length targets))
                                       targets)))))))
      (:group (apply-group tree edit))
      (:mirror (apply-column-edit tree (third edit) #'rule-mirrored))
      (:adjust-left-max (apply-column-edit tree (third edit)
                                           (lambda (container)
                                             (left-max-adjusted container (fourth edit)))))
      (t (apply (ecase kind
                  (:insert 'tree-insert) (:swap 'tree-swap)
                  (:to-end 'tree-to-end) (:set-rule 'tree-set-rule)
                  (:set-param 'tree-set-param)
                  (:set-weight 'tree-set-weight) (:move-edge 'tree-move-edge))
                tree arguments)))))

;;; The run: a test WM stepped through its real entry points

(defstruct (edit-snapshot (:constructor edit-snapshot (tree focus hint)))
  "What a property may observe of the run's WM after a step: the cell's TREE,
the primary seat's FOCUS (a window or nil) and the cell's HINT (a hint or
nil)."
  (tree nil :read-only t)
  (focus nil :read-only t)
  (hint nil :read-only t))

(defun observe-wm (wm)
  "The snapshot of WM now: its cell's tree, its primary seat's focus and its
cell's hint. The only way a property sees the WM."
  (let ((cell (presented-cell wm)))
    (edit-snapshot (cell-tree cell) (seat-focus (current-seat wm) cell)
                   (cell-hint cell))))

(defun group-windows (tree edit)
  "Two values for the group EDIT, (:GROUP :NTH INDEX OTHERS AT RULE), applied to
TREE: its incumbent, the window at INDEX (see NTH-WINDOW; nil when TREE has
none), and the members: the incumbent placed at AT (modulo) among OTHERS, drawn
into the windows of TREE (an integer is an index, any other member is itself),
each once."
  (destructuring-bind (index others at rule) (cddr edit)
    (declare (ignore rule))
    (let* ((incumbent (nth-window tree index))
           (others (remove incumbent
                           (remove-duplicates
                            (remove nil (mapcar (lambda (other)
                                                  (if (integerp other)
                                                      (nth-window tree other)
                                                      other))
                                                others))
                            :from-end t)))
           (place (mod at (1+ (length others)))))
      (values incumbent
              (append (subseq others 0 place) (list incumbent)
                      (nthcdr place others))))))

(defun apply-group (tree edit)
  "TREE with the group EDIT, (:GROUP :NTH INDEX OTHERS AT RULE), applied (see
GROUP-WINDOWS); TREE itself when it has no window to be the group's incumbent."
  (multiple-value-bind (incumbent members) (group-windows tree edit)
    (if incumbent
        (tree-group tree incumbent members (sixth edit))
        tree)))

(defun step-wm (wm edit)
  "Take the step EDIT, a list (KIND . ARGUMENTS), on WM, through the entry point
the WM itself uses. Steps name windows by their index among the tree's (see
NTH-WINDOW), drawn when taken.
  (:focus :nth INDEX)    FOCUS-WINDOW on the current seat; nothing without one
  (:split SIDE)          the SPLIT command: a hint beside the focused window
  (:adopt WINDOW POLICY) PLACE-IN-CELL, with *NEW-WINDOW-POLICY* bound to
                         POLICY
  (:remove WINDOWS)      CELL-REMOVE-WINDOWS, then FORGET-OCCURRENCES of
                         them, in REAP-CLOSED-WINDOWS's order (DEC-075)
Any other kind is a tree edit: EDIT-TREE with APPLY-EDIT."
  (let ((cell (presented-cell wm)))
    (case (first edit)
      (:focus (let ((window (nth-window (cell-tree cell) (third edit))))
                (when window
                  (setf (seat-focus (current-seat wm) cell) window))))
      (:split (run-command wm #'split (second edit)))
      (:adopt (destructuring-bind (window policy) (rest edit)
                (let ((*new-window-policy* policy))
                  (place-in-cell wm (current-seat wm) (list window)
                                    (cell-of wm)))))
      (:remove (cell-remove-windows cell (second edit))
       (forget-windows wm (second edit)))
      (t (edit-tree cell (lambda (tree) (apply-edit tree edit)))))))

(defun run-steps (tree edits)
  "The steps EDITS take from the root TREE on a fresh test WM, in order: a list
of (EDIT BEFORE AFTER), the snapshots either side of each. The one fold the
properties share."
  (let ((wm (make-test-wm :tree tree)))
    (loop for edit in edits
          for before = (observe-wm wm)
          do (step-wm wm edit)
          collect (list edit before (observe-wm wm)))))

(test run-steps-keeps-a-hint-for-one-adopt-and-until-its-target-leaves
  (flet ((snapshots (root edits)
           (mapcar #'third (run-steps (tree-of root) edits)))
         (final (root edits)
           (third (car (last (run-steps (tree-of root) edits))))))
    ;; the first adopt uses the hint, not the policy; refocusing its target
    ;; does not revive it; each adopt focuses the window it brings
    (let ((end (final '(share-h () a)
                      '((:focus :nth 0) (:split :bottom) (:adopt x :last)
                        (:focus :nth 0) (:adopt y :last)))))
      (is-tree '(share-h () (share-v () a x) y) (edit-snapshot-tree end))
      (is (eq 'y (edit-snapshot-focus end))))
    (let ((end (final '(share-h () a)
                      '((:focus :nth 0) (:split :bottom) (:adopt x :last)))))
      (is-tree '(share-h () (share-v () a x)) (edit-snapshot-tree end))
      (is (eq 'x (edit-snapshot-focus end)))
      (is (null (edit-snapshot-hint end))))
    ;; an adopt of a window already in the tree changes nothing: neither the
    ;; tree, nor the focus, nor the hint
    (destructuring-bind (focused adopted)
        (snapshots '(share-h () a b) '((:focus :nth 0) (:adopt b :last)))
      (is (eq 'a (edit-snapshot-focus adopted)))
      (is (eq (edit-snapshot-tree focused) (edit-snapshot-tree adopted))))
    ;; the focus step is what gives the split a target: a split with nothing
    ;; focused sets no hint
    (destructuring-bind (focused split adopted)
        (snapshots '(share-h () a b)
                   '((:focus :nth 0) (:split :bottom) (:adopt b :last)))
      (declare (ignore focused))
      (is (equal '(a :bottom) (hint-data (edit-snapshot-hint split))))
      (is (equal '(a :bottom) (hint-data (edit-snapshot-hint adopted)))))
    ;; a hint on a removed window is cleared with it: the window comes back
    ;; and is focused again, and the hint does not revive
    (let ((steps (snapshots '(share-h () a b)
                            '((:focus :nth 0) (:split :bottom) (:remove (a))
                              (:insert a :last) (:focus :nth 1)
                              (:adopt x :first)))))
      (is (null (edit-snapshot-hint (third steps))))
      (is-tree '(share-h () x b a) (edit-snapshot-tree (car (last steps)))))
    ;; removing the focused window gives the focus to the next one in the
    ;; seat's history, or to nothing when it has none
    (is (eq 'b (edit-snapshot-focus
                (final '(share-h () a b)
                       '((:focus :nth 1) (:focus :nth 0) (:remove (a)))))))
    (is (null (edit-snapshot-focus
               (final '(share-h () a b) '((:focus :nth 0) (:remove (a)))))))
    ;; removing another window keeps the focus
    (is (eq 'a (edit-snapshot-focus
                (final '(share-h () a b) '((:focus :nth 0) (:remove (b)))))))))

(defun windows-after (windows edit)
  "The set of windows that should be in the tree after EDIT, given those in it
before: only an insert or an adopt adds one and only a remove drops those it
lists."
  (case (first edit)
    ((:insert :adopt) (adjoin (second edit) windows))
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

(defun evaluated-windows (tree &optional (area *conservation-area*) history)
  "The windows of the plan of TREE in AREA, hidden entries included, in plan
order. The one place that reads a plan's window ids."
  (mapcar #'car (plan-windows (evaluate tree area history (make-style)))))

(defun same-windows-p (windows expected)
  "True when WINDOWS and EXPECTED, lists of integers, hold the same windows."
  (equal (sort (copy-list windows) #'<) (sort (copy-list expected) #'<)))

(defun conservation-defect (root-form edits)
  "NIL, or (EDIT TREE-FORM EXPECTED) for the first of EDITS after which the
leaves of the tree, or the windows of its plan, started from ROOT-FORM, are not
exactly EXPECTED: the windows of the literal, changed only by inserts and
removes."
  (loop with expected = (literal-windows root-form)
        for (edit nil after) in (run-steps (tree-of root-form) edits)
        for tree = (edit-snapshot-tree after)
        do (setf expected (windows-after expected edit))
        unless (and (same-windows-p (leaf-ids tree) expected)
                    (same-windows-p (evaluated-windows tree) expected))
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
  (loop for (edit nil after)
          in (run-steps (normalise (tree-of root-form)) edits)
        for tree = (edit-snapshot-tree after)
        unless (canonical-form-p tree)
          return (list edit (tree-form tree))))

(defmacro for-all-edit-sequences ((root-form edits) &body body)
  "Run BODY for random EDITS from each kind of root: an empty root, a flat
one and a nested one, ROOT-FORM bound to its literal; the initial trees must
reach a centred layout (see WITH-CENTRED-REACH)."
  `(with-centred-reach ()
     (for-all ((,edits (gen-edit-sequence)))
       (let ((,root-form '(master-stack ())))
         ,@body))
     (dolist (roots (list (gen-edit-root) (gen-nested-edit-root)))
       (for-all ((,root-form roots)
                 (,edits (gen-edit-sequence)))
         (note-centred ,root-form)
         ,@body))))

;;; Properties

(test normalise-is-idempotent-on-random-trees
  (with-fixed-random-state
    (with-centred-reach ()
      (for-all ((form (gen-tree-literal
                       :rules (cons 'opaque-rule (rules-without-reserve)))))
        (note-centred form)
        (let* ((tree (tree-of form))
               (once (normalise tree)))
          (is-tree (tree-form once) (normalise once))
          (is (equal (tree-windows tree) (tree-windows once))))))))

(test tree-form-of-tree-of-a-random-literal-is-the-literal
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal)))
      (is (equal form (tree-form (tree-of form)))
          "~S did not round trip" form))))

(defun child-widths (container)
  "The width of each child of CONTAINER, in order."
  (mapcar #'child-width (container-children container)))

(defun explicit-widths (form)
  "The explicit child widths of the tree literal FORM at every depth, container
by container."
  (remove nil (mapcan #'child-widths (tree-containers (tree-of form)))))

(test wrapping-a-leaf-of-a-literal-keeps-every-child-width
  (with-fixed-random-state
    (for-all ((form (gen-nested-edit-root))
              (index (lambda () (random 1000))))
      (is (equal (explicit-widths form)
                 (explicit-widths
                  (wrap-window-leaf form
                                    (mod index (window-leaf-count form)))))))))

(test rule-changes-and-reorders-keep-every-child-width
  (let ((implicit 0) (explicit 0) (above-two 0))
    (with-fixed-random-state
      (for-all ((form (gen-tree-literal :allow-empty nil)))
        (let* ((start (normalise (tree-of form)))
               (rule (container-rule start))
               (away (if (eq rule 'share-h) 'share-v 'share-h))
               (back (tree-set-rule (tree-set-rule start :root away) :root rule))
               (widths (child-widths start)))
          (when (some #'null widths) (incf implicit))
          (when (some #'identity widths) (incf explicit))
          (when (some (lambda (width) (and width (> width 2))) widths)
            (incf above-two))
          (is (tree-equal-p start back)
              "~S cycled away and back reads ~S" (tree-form start) (tree-form back))
          (is (equal widths (child-widths back)))
          (is (equal (reverse widths) (child-widths (container-mirrored start))))
          (is (equal (append (last widths) (butlast widths))
                     (child-widths (container-rotated start :next)))))))
    (is (plusp implicit) "no trial had a root child without a width")
    (is (plusp explicit) "no trial had an explicit root width")
    (is (plusp above-two) "no trial had a root width above 2")))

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
    (with-centred-reach ()
      (for-all ((form (gen-tree-literal))
                (area (gen-area))
                (history (gen-history)))
        (note-centred form)
        (let ((tree (tree-of form)))
          (is (equal (tree-windows tree)
                     (evaluated-windows tree area history))))))))

;;; The zero style gives today's window entries

(defun zero-style-corpus ()
  "The recorded cases of t/zero-style-corpus.sexp: a list of (TREE-LITERAL
\(X Y W H) HISTORY WINDOW-ENTRIES), the entries as the evaluator before styles
produced them."
  (with-open-file (in (asdf:system-relative-pathname "orrery" "t/zero-style-corpus.sexp"))
    (let ((*package* (find-package '#:orrery/tests))
          (*read-eval* nil))
      (read in))))

(test zero-style-matches-recorded
  ;; the corpus was recorded with WITH-MASTER-LEFT's master-stack
  (with-master-left
    (let ((corpus (zero-style-corpus)))
      (is (= 200 (length corpus)) "the corpus holds ~D cases, not 200" (length corpus))
      (loop for (form area history recorded) in corpus
            for index from 0
            for actual = (windows-literal
                          (evaluate (tree-of form) (apply #'rect area)
                                    history (make-style)))
            unless (equal recorded actual)
              do (fail "case ~D, ~S in ~S: recorded ~S, got ~S"
                       index form area recorded actual)
                 (return)
            finally (pass)))))

;;; An edit that changes nothing returns its input

(defun unchanged-but-new-defect (root-form edits)
  "NIL, or (EDIT TREE-FORM) for the first of EDITS, applied in turn from
ROOT-FORM, whose result prints as its input yet is not its input."
  (loop for (edit before after) in (run-steps (tree-of root-form) edits)
        for tree = (edit-snapshot-tree before)
        for result = (edit-snapshot-tree after)
        when (and (not (eq result tree))
                  (equal (tree-form result) (tree-form tree)))
          return (list edit (tree-form tree))))

(test an-edit-that-changes-nothing-returns-its-input
  (with-fixed-random-state
    (with-centred-reach ()
      (for-all ((root (gen-tree-literal :max-depth 2))
                (edits (gen-edit-sequence)))
        (note-centred root)
        (let ((defect (unchanged-but-new-defect root edits)))
          (is (null defect)
              "the edit ~S of ~S changed nothing but returned a new tree"
              (first defect) (second defect)))))))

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
    (with-centred-reach ()
      (for-all ((form (gen-tree-literal))
                (history (gen-history)))
        (note-centred form)
        (dolist (container (tree-containers (tree-of form)))
          (is (eq (reference-active-child container history)
                  (active-child container history))
              "active-child of ~S with history ~S differs from the reference"
              (tree-form container) history))))))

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
  "AREA with each of its four edges rounded to an integer, halves up: the oracle
for what the evaluator's leaf step does to a tile."
  (flet ((edge (n)
           (floor (+ n 1/2))))
    (let ((x0 (edge (rect-x area)))
          (y0 (edge (rect-y area)))
          (x1 (edge (+ (rect-x area) (rect-width area))))
          (y1 (edge (+ (rect-y area) (rect-height area)))))
      (rect x0 y0 (- x1 x0) (- y1 y0)))))

(test round-rect-moves-no-extent-past-its-floor-or-ceiling
  ;; so a whole extent is kept, wherever the rect starts
  (with-fixed-random-state
    (for-all ((area (gen-area)))
      (let ((out (round-rect area)))
        (dolist (axis '(:horizontal :vertical))
          (let ((extent (rect-extent area axis)))
            (is (member (rect-extent out axis)
                        (list (floor extent) (ceiling extent)))
                "~S rounds to ~S" area out)))))))

(test share-rules-partition-the-area-exactly
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal :rules '(share-h share-v)
                                     :max-depth 0 :allow-empty nil))
              (area (gen-area)))
      (let* ((outer (rounded area))
             (plan (evaluate (tree-of form) area '() (make-style))))
        (is (null (partition-defect (tree-of form) outer plan))
            "the children of ~S in ~S do not partition: ~S"
            form area (partition-defect (tree-of form) outer plan))))
    (for-all ((form (gen-tree-literal :rules '(share-h share-v) :allow-empty nil))
              (area (gen-area)))
      (let* ((outer (rounded area))
             (plan (evaluate (tree-of form) area '() (make-style))))
        (is (null (partition-defect (tree-of form) outer plan))
            "the tree ~S in ~S does not partition: ~S"
            form area (partition-defect (tree-of form) outer plan))
        (is (= (rect-area outer) (reduce #'+ (plan-windows plan) :key (lambda (entry)
                                                         (rect-area (placement-rect (cdr entry))))))
            "the leaf areas of ~S in ~S do not sum to the area" form area)))))

;;; Styled tiles partition the padded area; border boxes are the gap apart

(defun gen-style ()
  "A generator of styles built with MAKE-STYLE (never from the default): an
inner gap of 0 to 20 (both parities), four paddings of -10 to 30, up to three
rings 0 to 6 wide, the first few reserved and the rest not, random colours,
a bar height of 0 to 40, and a float shadow of one to three layers 1 to 8 deep
in an opaque colour, stated here rather than left to the default."
  (lambda ()
    (let* ((ring-count (random-between 0 3))
           (reserved-count (random-between 0 ring-count)))
      (make-style
       :inner-gap (random-between 0 20)
       :padding (loop repeat 4 collect (random-between -10 30))
       :rings (loop for index below ring-count
                    collect (make-ring :width (random-between 0 6)
                                       :focused (random-between 0 #xFFFFFFFF)
                                       :unfocused (random-between 0 #xFFFFFFFF)
                                       :reserved-p (< index reserved-count)))
       :bar-height (random-between 0 40)
       :float-shadow (list (loop repeat (random-between 1 3)
                                 collect (random-between 1 8))
                           (logior (random-between 0 #x00FFFFFF) #xFF000000))))))

(defun styled-and-reference-plans (form area style)
  "(values STYLED REFERENCE PADDED) for the tree literal FORM: its plan in AREA
under STYLE; its plan under the zero style in PADDED, AREA inset by the padding
\(the zero style has no padding, so the reference is given the area already
inset), whose window rects are the tiles."
  (let ((tree (tree-of form))
        (padded (padded-area area style)))
    (values (evaluate tree area '() style)
            (evaluate tree padded '() (make-style))
            padded)))

(defun tile-insets (style)
  "(values TOP RIGHT BOTTOM LEFT): how far the leaf step insets a tile."
  (multiple-value-bind (before after) (gap-shares style)
    (let ((reserved (reserved-width style)))
      (values (+ before reserved) (+ after reserved)
              (+ after reserved) (+ before reserved)))))

(defun styled-tile-defect (form area style)
  "NIL, or a description of the first way in which, for the share tree FORM,
the plan under STYLE in AREA does not pair up with the zero-style plan in the
padded area, or its tiles do not partition that area."
  (multiple-value-bind (styled reference padded)
      (styled-and-reference-plans form area style)
    (multiple-value-bind (top right bottom left) (tile-insets style)
      (or (and (not (equal (mapcar #'car (plan-windows styled))
                           (mapcar #'car (plan-windows reference))))
               (list :windows-differ))
          (loop for (window . placed) in (plan-windows styled)
                for tile = (placement-rect (plan-placement reference window))
                for window-rect = (placement-rect placed)
                for fits-p = (and (> (rect-width tile) (+ left right))
                                  (> (rect-height tile) (+ top bottom)))
                unless (eq fits-p (has-area-p window-rect))
                  return (list :area-of window :tile (rect-form tile)
                               :window-rect (rect-form window-rect)
                               :insets (list top right bottom left))
                unless (eq fits-p (placement-visible-p placed))
                  return (list :visibility-of window :window-rect (rect-form window-rect))
                when (and fits-p
                          (not (equal (rect-form tile)
                                      (rect-form (inset-rect window-rect (- top) (- right)
                                                             (- bottom) (- left))))))
                  return (list :grown-rect-of window :tile (rect-form tile)
                               :window-rect (rect-form window-rect)))
          (partition-defect (tree-of form) (rounded padded) reference)))))

(defun styled-window-measures (form area style)
  "(values WITH-AREA HIDDEN): how many windows of FORM have a window rect with
area under STYLE in AREA, and how many have none."
  (let ((rects (mapcar (lambda (entry) (placement-rect (cdr entry)))
                       (plan-windows (evaluate (tree-of form) area '() style)))))
    (values (count-if #'has-area-p rects)
            (count-if-not #'has-area-p rects))))

(test styled-tiles-partition
  (with-fixed-random-state
    (let ((trials-with-insets-and-windows 0)
          (trials-with-hidden-windows 0))
      (for-all ((form (gen-tree-literal :rules '(share-h share-v) :allow-empty nil))
                (area (gen-area))
                (style (gen-style)))
        (let ((defect (styled-tile-defect form area style)))
          (is (null defect) "the tree ~S in ~S under ~S: ~S" form area style defect))
        (multiple-value-bind (with-area hidden) (styled-window-measures form area style)
          (when (and (plusp with-area)
                     (plusp (+ (style-inner-gap style) (reserved-width style))))
            (incf trials-with-insets-and-windows))
          (when (plusp hidden)
            (incf trials-with-hidden-windows))))
      (is (plusp trials-with-insets-and-windows)
          "no trial had a window with area and a nonzero inset")
      (is (plusp trials-with-hidden-windows)
          "no trial had a window hidden by its insets"))))

(defun edge-gap (a-tile b-tile a-box b-box)
  "NIL when the tiles A-TILE and B-TILE, integer rects, do not share an edge
with A before B; else the distance from A-BOX's far edge to B-BOX's near edge
across it, and the edge's axis: (DISTANCE AXIS)."
  (flet ((overlap (start1 size1 start2 size2)
           (plusp (- (min (+ start1 size1) (+ start2 size2)) (max start1 start2)))))
    (cond ((and (= (+ (rect-x a-tile) (rect-width a-tile)) (rect-x b-tile))
                (overlap (rect-y a-tile) (rect-height a-tile)
                         (rect-y b-tile) (rect-height b-tile)))
           (list (- (rect-x b-box) (+ (rect-x a-box) (rect-width a-box))) :horizontal))
          ((and (= (+ (rect-y a-tile) (rect-height a-tile)) (rect-y b-tile))
                (overlap (rect-x a-tile) (rect-width a-tile)
                         (rect-x b-tile) (rect-width b-tile)))
           (list (- (rect-y b-box) (+ (rect-y a-box) (rect-height a-box))) :vertical)))))

(defun border-box-gap-defects (form area style)
  "(values DEFECTS PAIRS) for the share tree FORM in AREA under STYLE: PAIRS,
how many ordered pairs of windows with area have tiles sharing an edge; DEFECTS,
those pairs whose border boxes are not exactly the inner gap apart across it,
each (A B DISTANCE AXIS)."
  (multiple-value-bind (styled reference) (styled-and-reference-plans form area style)
    (let ((boxed (loop for (window . placed) in (plan-windows styled)
                       when (has-area-p (placement-rect placed))
                         collect (list window
                                       (placement-rect (plan-placement reference window))
                                       (border-box (orrery.model::client-box placed style)
                                                   style))))
          (pairs 0)
          (defects '()))
      (loop for (a a-tile a-box) in boxed
            do (loop for (b b-tile b-box) in boxed
                     for gap = (and (not (eql a b)) (edge-gap a-tile b-tile a-box b-box))
                     when gap
                       do (incf pairs)
                          (unless (= (first gap) (style-inner-gap style))
                            (push (list a b (first gap) (second gap)) defects))))
      (values (nreverse defects) pairs))))

(test border-boxes-gap-apart
  (with-fixed-random-state
    (let ((pairs-checked 0))
      (for-all ((form (gen-tree-literal :rules '(share-h share-v) :allow-empty nil))
                (area (gen-area))
                (style (gen-style)))
        (multiple-value-bind (defects pairs) (border-box-gap-defects form area style)
          (incf pairs-checked pairs)
          (is (null defects)
              "the tree ~S in ~S under ~S: border boxes not ~D apart: ~S"
              form area style (style-inner-gap style) defects)))
      (is (plusp pairs-checked) "no trial had two windows with area sharing an edge"))))

;;; Render clips a visible window to its placement, and no hidden one

(defun clip-trims-to-p (clip position rect)
  "True when CLIP, the :clip box of a window at POSITION, trims the window to RECT:
the box moved by the position is RECT's box."
  (destructuring-bind (x y) (cddr position)
    (destructuring-bind (clip-x clip-y width height) (cddr clip)
      (equal (list (+ x clip-x) (+ y clip-y) width height)
             (list (rect-x rect) (rect-y rect) (rect-width rect)
                   (rect-height rect))))))

(defun clip-defects (plan size-of)
  "The entries of PLAN that render does not clip as it must, as (WINDOW CLIP
POSITION PLACEMENT): a visible window's :clip, moved by the :position beside it,
is its placement rect, and a hidden one has neither. An area away from the origin
tells a box in the window's own frame from one in the output's."
  (let* ((operations (render-operations plan nil size-of))
         (clips (calls-named :clip operations))
         (positions (calls-named :position operations)))
    (loop for (window . placed) in (plan-windows plan)
          for rect = (placement-rect placed)
          for clip = (find window clips :key #'second)
          for position = (find window positions :key #'second)
          unless (if (placement-visible-p placed)
                     (and clip position (clip-trims-to-p clip position rect))
                     (not clip))
            collect (list window clip position rect))))

(test render-clips-each-visible-window-to-its-placement
  ;; a client draws at the size it committed, whatever size was proposed, so
  ;; render trims it back to the tile it was placed in
  (with-fixed-random-state
    (let ((visible 0) (hidden 0) (away 0))
      (for-all ((form (gen-tree-literal :rules *built-in-rules*))
                (area (gen-area))
                (style (gen-style))
                (history (gen-history)))
        (let* ((plan (evaluate (stamped form) area history style))
               (defects (clip-defects plan (random-size-reporter plan))))
          (is (null defects)
              "the tree ~S in ~S under ~S: not clipped to its placement: ~S"
              form area style defects)
          (loop for (window . placed) in (plan-windows plan)
                for rect = (placement-rect placed)
                if (placement-visible-p placed)
                  do (incf visible)
                     (when (or (plusp (rect-x rect)) (plusp (rect-y rect)))
                       (incf away))
                else do (incf hidden))))
      (is (plusp visible) "no trial had a visible window")
      (is (plusp hidden) "no trial had a hidden window")
      (is (plusp away) "no trial placed a window away from the origin"))))

;;; A tab switch proposes nothing new

(defun tab-switch-changed-p (before after)
  "True when, for two plans of one tree, a tabbed container with at least two
children has a different active child in AFTER than in BEFORE."
  (loop for old in (plan-containers before)
        for new in (plan-containers after)
        for container = (container-entry-container old)
        thereis (and (eq 'tabbed (container-rule container))
                     (rest (container-children container))
                     (not (eq (container-entry-active old)
                              (container-entry-active new))))))

(test tab-switch-proposes-nothing-new
  ;; a hidden tab has the visible tab's size, so changing the focus history
  ;; (which tab is active) changes no :propose operation
  (with-fixed-random-state
    (with-centred-reach ()
      (let ((switches 0))
        (for-all ((form (gen-tree-literal :rules *built-in-rules*))
                  (area (gen-area))
                  (style (gen-style))
                  (history (gen-history))
                  (other-history (gen-history)))
          (note-centred form)
          (let* ((tree (tree-of form))
                 (plan (evaluate tree area history style))
                 (other (evaluate tree area other-history style)))
            (is (equal (arrange-operations plan) (arrange-operations other))
                "the tree ~S in ~S under ~S: histories ~S and ~S propose differently"
                form area style history other-history)
            (when (tab-switch-changed-p plan other)
              (incf switches))))
        (is (plusp switches)
            "no trial switched the active tab of a tabbed container with two or more children")))))

;;; An accordion's activation resizes the newly open client

(test accordion-activation-resizes-the-newly-open-client
  ;; DEC-034 leaves the accordion out: its open child takes what the strips
  ;; leave, so a change of active child changes what the plan proposes
  (let* ((tree (stamped '(accordion () a b c)))
         ;; a bar height with no gap and no rings, so a strip is a plain band
         (style (test-style :bar-height 20))
         (first-open (evaluate tree *tile* '(a) style))
         (second-open (evaluate tree *tile* '(b) style)))
    (flet ((reserves (plan)
             (mapcar (lambda (bar)
                       (list (bar-kind bar) (rect-form (bar-reserve bar))))
                     (plan-bars plan))))
      ;; *tile* is 120 by 60: three strips cap at 15, so the open child keeps 30
      (is (equal '((:title (10 20 120 15)) (:strip (10 50 120 15))
                   (:strip (10 65 120 15)))
                 (reserves first-open)))
      (is (equal '((:strip (10 20 120 15)) (:title (10 35 120 15))
                   (:strip (10 65 120 15)))
                 (reserves second-open))))
    ;; the open child's content, under its own title
    (is (equal '(10 35 120 15) (placement-form (plan-placement first-open 'a))))
    (is (equal '(10 50 120 15) (placement-form (plan-placement second-open 'b))))
    (is (not (equal (arrange-operations first-open)
                    (arrange-operations second-open))))))

;;; Chrome fills of different items do not overlap

(defun random-colour-pair ()
  "A list of two random colours, #xRRGGBBAA."
  (list (random-between 0 #xFFFFFFFF) (random-between 0 #xFFFFFFFF)))

(defun gen-chrome-style ()
  "A generator of styles like GEN-STYLE's, but with reserved rings only, a bar
height of 4 to 40, random tab and bar colours, :title-bars on half the time and
a font of size 0 to 14."
  (let ((base (gen-style)))
    (lambda ()
      (let ((style (funcall base)))
        (style-with style
                    :rings (remove-if-not #'ring-reserved-p (style-rings style))
                    :bar-height (random-between 4 40)
                    :tab-focused (random-colour-pair)
                    :tab-active (random-colour-pair)
                    :tab-inactive (random-colour-pair)
                    :bar-focused (random-colour-pair)
                    :bar-active (random-colour-pair)
                    :bar-inactive (random-colour-pair)
                    :bar-minimised (and (chance-p 2) (random-colour-pair))
                    :title-bars (chance-p 2)
                    :font-family "Sans" :font-size (random-between 0 14))))))

(defun some-bar-abuts-p (plan)
  "True when two of PLAN's placed bars meet on one row: one's last row is the
other's first. Flush chrome makes bars abut rather than drop (DEC-240)."
  (let ((boxes (mapcar #'placed-bar-box (placed-bars plan))))
    (labels ((right-of (box) (+ (first box) (third box)))
             (below (box) (+ (second box) (fourth box)))
             (columns-meet-p (one other)
               (and (< (first one) (right-of other))
                    (< (first other) (right-of one)))))
      (some (lambda (one)
              (some (lambda (other)
                      (and (columns-meet-p one other)
                           (or (= (below one) (second other))
                               (= (below other) (second one)))))
                    boxes))
            boxes))))

(defun plan-ring-items (plan)
  "The items PLAN frames with rings, as (WINDOW FIRST-ROW), in plan-windows
order: the rect the style's rings frame from outside, so a window's own bar's
top when it has one. A float is placed twice, among the tiles and among the
floats, and framed once per placement."
  (let ((style (plan-style plan))
        (bars (placed-bars plan)))
    (when style
      (loop for (window . placement) in (plan-windows plan)
            for rect = (placement-rect placement)
            when (and (not (eq :fullscreen (plan-zoom-of plan window)))
                      (has-area-p rect))
              collect (cons window
                            (rect-y (orrery.model::window-item-rect
                                     window placement bars style)))))))

(defun outside-bars (plan window)
  "PLAN's placed bars but those of WINDOW's own items: a bar inside the item it
frames never cuts the ring."
  (remove-if (lambda (placed) (eq window (bar-subject (placed-bar-bar placed))))
             (placed-bars plan)))

(defun ring-cut-by-a-bar-p (plan)
  "True when some item PLAN frames has a bar reaching strictly below its first
row, so that bar cuts the ring's top (DEC-224, DEC-233)."
  (some (lambda (item)
          (orrery.model::giving-way-edge
           (car item) (cdr item) (outside-bars plan (car item))))
        (plan-ring-items plan)))

(defun window-item-top-on-a-bar-seam-p (plan)
  "True when some item PLAN frames has its first row on a bar's lower edge,
where no bar may cut its ring."
  (let ((seams (mapcar #'orrery.model::bar-lower-edge (placed-bars plan))))
    (some (lambda (item) (member (cdr item) seams)) (plan-ring-items plan))))

(defun sliver-weight ()
  "A weight from random-weight, or a third of the time 1/50 to 1/500, so that
some tiles round to a few pixels: below a bar, a sliver whose first row lies
inside the gap share and ring width the rings paint over (ISS-006)."
  (if (chance-p 3) (/ 1 (random-between 50 500)) (random-weight)))

(test chrome-fills-do-not-overlap
  ;; reserved rings only, every client at its proposed size: bars are disjoint
  ;; from each other and from every item but the ring of the item they frame,
  ;; and a tile's shadow lies in its own tile, so no two fills of different
  ;; visible items (strips of visible windows, all bars) share a pixel, bar the
  ;; layers of one window's shadow, which stack, and a ring over a bar, which
  ;; the design draws from outside the item (DEC-241)
  (with-fixed-random-state
    (with-centred-reach ()
      ;; the oracle-local rule set: the baseline corpus plus the accordion,
      ;; whose strips are the second source of bars
      (let ((rules (append *built-in-rules* '(accordion)))
            (plans-with-bars 0)
            (folded-strip-count 0)
            (plans-with-shadows 0)
            (plans-with-cut-ring 0)
            (plans-with-abutting-bars 0)
            (plans-with-titles 0))
        (labels ((check (plan focused label)
                   (let* ((chrome (desired-chrome plan (reported-sizes plan)
                                                  #'princ-to-string focused nil))
                          (defect (fill-overlap-defect
                                   plan (visible-chrome plan chrome))))
                     (is (null defect) "~A: ~S" label defect)
                     (when (find :shadow chrome :key (lambda (item)
                                                      (chrome-key-kind
                                                       (chrome-item-key item))))
                       (incf plans-with-shadows))
                     (when (find :bar chrome :key (lambda (item)
                                                    (chrome-key-kind
                                                     (chrome-item-key item))))
                       (incf plans-with-bars)
                       (when (find :strip (plan-bars plan) :key #'bar-kind)
                         (incf folded-strip-count))
                       (when (ring-cut-by-a-bar-p plan)
                         (incf plans-with-cut-ring))
                       (when (some-bar-abuts-p plan)
                         (incf plans-with-abutting-bars))
                       (when (and (style-title-bars (plan-style plan))
                                  (find :title (plan-bars plan) :key #'bar-kind))
                         (incf plans-with-titles))))))
          ;; The give-way shapes come from these fixed plans, not from luck: each
          ;; goes through the same oracle first, and asserts the shape it exists
          ;; for, so the guards below reach it on every seed (DEC-225). The
          ;; counts below add up over both sources, hence "plans", not "trials".
          (let ((give-way (barred-style
                           :inner-gap 0
                           :rings (list (list 1 #xa1a1a1ff #x111111ff nil)
                                        (list 2 #xa2a2a2ff #x222222ff nil))
                           :float-shadow '((3 6) #x112233aa))))
          (destructuring-bind (abutting sliver float)
              (give-way-exemplar-plans
               :style give-way
               :float-style (barred-style :float-shadow
                                          '((3 6) #x112233aa)))
            (check abutting 'b (format nil "the exemplar ~S" '*dropped-bar-tree*))
            (is (some-bar-abuts-p abutting)
                "~S no longer has two bars meet on one row"
                '*dropped-bar-tree*)
            (check sliver 'b (format nil "the exemplar ~S" '*sliver-tile-tree*))
            (is (not (ring-cut-by-a-bar-p sliver))
                "~S now has a bar reaching below b's first row"
                '*sliver-tile-tree*)
            (check float 'f (format nil "the exemplar ~S" '*float-over-bar-tree*))
            (is (ring-cut-by-a-bar-p float)
                "~S no longer has a bar cut f's top ring"
                '*float-over-bar-tree*))
          ;; A titled child's item is its own bar, so its first row is the
          ;; container bar's lower edge: the seam a bar may not cut.
          (let ((titled (barred-plan '(tabbed () (share-v () a b))
                                     :style (barred-style
                                             :title-bars t :inner-gap 0
                                             :rings (list
                                                     (list 1 #xa1a1a1ff
                                                           #x111111ff nil)
                                                     (list 2 #xa2a2a2ff
                                                           #x222222ff nil))))))
            (check titled 'a (format nil "the titled exemplar ~S"
                                     '(tabbed () (share-v () a b))))
            (is (window-item-top-on-a-bar-seam-p titled)
                "the titled exemplar no longer has an item top on a bar's seam")))
          ;; A throw of its own (SL-023's D8), so that every plan's shadow is
          ;; thrown before its layers grow it.
          (let ((orrery.model::*shadow-offset*
                  (list (random-between 0 6) (random-between 0 6))))
            (for-all ((form (gen-tree-literal :rules rules
                                              :weight #'sliver-weight))
                      (area (gen-area))
                      (style (gen-chrome-style))
                      (history (gen-history)))
              (note-centred form)
              (let ((plan (evaluate (stamped form) area history style)))
                (check plan (first history)
                       (format nil "the tree ~S in ~S under ~S, history ~S"
                               form area style history))))))
        (is (plusp plans-with-bars) "no plan drew a tab bar")
        (is (plusp folded-strip-count)
            "no plan drew a folded strip")
        (is (plusp plans-with-shadows) "no plan drew a shadow")
        (is (plusp plans-with-cut-ring)
            "no plan had a bar cut a window's ring")
        (is (plusp plans-with-abutting-bars)
            "no plan had two bars meet on one row")
        (is (plusp plans-with-titles)
            "no plan with :title-bars on drew an ordinary title")))))

(test a-bars-item-rects-give-its-press-regions
  (with-fixed-random-state
    (let ((rules (append *built-in-rules* '(accordion)))
          (multi-tab-bars 0))
      (for-all ((form (gen-tree-literal :rules rules))
                (area (gen-area))
                (style (gen-chrome-style))
                (history (gen-history)))
        (let ((plan (evaluate (stamped form) area history style)))
          (is (null
               (loop for placed in (placed-bars plan)
                     for bar = (placed-bar-bar placed)
                     for box = (placed-bar-box placed)
                     for x = (first box)
                     for y = (second box)
                     for entries =
                       (loop for (item . rect) in (bar-item-rects placed)
                             when (and (bar-caption-window item plan)
                                       (plusp (rect-width rect)))
                               collect (cons item
                                             (list (- (rect-x rect) x)
                                                   (- (rect-y rect) y)
                                                   (rect-width rect)
                                                   (rect-height rect))))
                     for regions = (orrery.model::bar-press-regions placed plan :cell)
                     do (when (and (eq :tab (bar-kind bar))
                                   (>= (length (container-children
                                                (bar-subject bar)))
                                       2))
                          (incf multi-tab-bars))
                     when (or (not (equal (mapcar #'car entries)
                                          (mapcar #'press-region-subject regions)))
                              (not (equal (mapcar #'cdr entries)
                                          (mapcar #'press-region-box regions))))
                       collect (list bar entries regions)))
              "~S in ~S under ~S" form area style)))
      (is (plusp multi-tab-bars)
          "no trial met a tab bar with two or more tabs"))))

;;; Reconcile converges: live chrome plus the operations is desired chrome

(defun applied-chrome (live operations)
  "The chrome items LIVE after OPERATIONS, applied as values in order:
:destroy removes the item with that key, :create adds an item, :move and :draw
replace the item with their item's key."
  (let ((items (copy-list live)))
    (dolist (operation operations items)
      (destructuring-bind (kind payload) operation
        (ecase kind
          (:destroy (setf items (remove payload items :key #'chrome-item-key
                                                      :test #'equal)))
          (:create (setf items (append items (list payload))))
          ((:move :draw)
           (setf items (substitute payload (chrome-item-key payload) items
                                   :key #'chrome-item-key :test #'equal))))))))

(defun chrome-sets-differ-p (one other)
  "True when the chrome items ONE and OTHER do not read as the same set of item
forms: order does not matter, as the operations carry no order for the screen."
  (let ((one-forms (chrome-literal one))
        (other-forms (chrome-literal other)))
    (or (multiset-remove other-forms one-forms)
        (multiset-remove one-forms other-forms))))

(defun random-label-function ()
  "A label function of windows: \"w\" and the window; for one window of the pool
0..15 it differs, in its case only or in its wording."
  (let ((target (random-between 0 15))
        (case-only-p (chance-p 2)))
    (lambda (window)
      (cond ((not (eql window target)) (format nil "w~A" window))
            (case-only-p (format nil "W~A" window))
            (t (format nil "renamed ~A" window))))))

(defun random-size-reporter (plan)
  "A size-of function for PLAN: every client takes its proposed size, but, when
chance has it, one window of PLAN takes half of it (at least 1 x 1)."
  (let ((reports (when (and (plan-windows plan) (chance-p 2))
                   (let* ((window (car (alexandria:random-elt
                                        (plan-windows plan))))
                          (rect (placement-rect (plan-placement plan window))))
                     (list (list window
                                 (max 1 (floor (rect-width rect) 2))
                                 (max 1 (floor (rect-height rect) 2))))))))
    (apply #'reported-sizes plan reports)))

(defun operation-kinds (operations)
  "The distinct kinds of OPERATIONS."
  (remove-duplicates (mapcar #'first operations)))

(defun random-outlined-items (plan)
  "One container of PLAN's entries, as a list; two times in three, else none."
  (let ((entries (plan-containers plan)))
    (when (and entries (not (chance-p 3)))
      (list (container-entry-container (alexandria:random-elt entries))))))

(defun draws-selection-p (operations)
  "True when OPERATIONS :move or :draw an item with a (:selection index edge) key."
  (some (lambda (operation)
          (destructuring-bind (kind payload) operation
            (and (member kind '(:move :draw))
                 (eq :selection (chrome-key-kind (chrome-item-key payload))))))
        operations))

(test chrome-operations-converge
  ;; LIVE and DESIRED are the chrome of two plans: one tree or, a third of the
  ;; time, a second one over the same window pool, in the same area and style;
  ;; two histories (focus and active tabs); two label functions; two size
  ;; reporters. Keys appear and vanish with the trees and the histories,
  ;; origins move with the reporters, pictures with focus and labels.
  (with-fixed-random-state
    (with-centred-reach ()
      (let ((trials-with-destroy 0) (trials-with-create 0)
            (trials-with-move 0) (trials-with-draw 0)
            (trials-with-selection 0))
        (for-all ((form-a (gen-tree-literal :rules *built-in-rules*))
                  (form-b (gen-tree-literal :rules *built-in-rules*))
                  (area (gen-area))
                  (style (gen-chrome-style))
                  (history-a (gen-history))
                  (history-b (gen-history)))
          (note-centred form-a)
          (note-centred form-b)
          (let* ((style (style-with style
                                    :selection-width (random-between 1 4)
                                    :selection-colour (first (random-colour-pair))))
                 (mint (counting-minter))
                 (tree-a (stamped form-a mint))
                 (tree-b (stamped form-b mint))
                 (plan-a (evaluate tree-a area history-a style))
                 (history (if (chance-p 3) history-a history-b))
                 (b-p (chance-p 3))
                 (form (if b-p form-b form-a))
                 (plan-b (evaluate (if b-p tree-b tree-a) area history style))
                 (live (desired-chrome plan-a (random-size-reporter plan-a)
                                       (random-label-function)
                                       (first history-a)
                                       (random-outlined-items plan-a)))
                 (desired (desired-chrome plan-b (random-size-reporter plan-b)
                                          (random-label-function)
                                          (first history)
                                          (random-outlined-items plan-b)))
                 (operations (chrome-operations live desired))
                 (kinds (operation-kinds operations)))
            (is (null (chrome-operations desired desired))
                "operations on desired chrome itself: ~S"
                (operations-literal (chrome-operations desired desired)))
            (is (not (chrome-sets-differ-p (applied-chrome live operations)
                                           desired))
                "the tree ~S, history ~S, to the tree ~S, history ~S, in ~S ~
                 under ~S: operations ~S do not give desired chrome"
                form-a history-a form history area style
                (operations-literal operations))
            (when (member :destroy kinds) (incf trials-with-destroy))
            (when (member :create kinds) (incf trials-with-create))
            (when (member :move kinds) (incf trials-with-move))
            (when (member :draw kinds) (incf trials-with-draw))
            (when (draws-selection-p operations)
              (incf trials-with-selection))))
        (is (plusp trials-with-destroy) "no trial destroyed an item")
        (is (plusp trials-with-create) "no trial created an item")
        (is (plusp trials-with-move) "no trial moved an item")
        (is (plusp trials-with-draw) "no trial drew an item")
        (is (plusp trials-with-selection)
            "no trial moved or drew a selection outline")))))

;;; Edge moves climb: one container changes, keeping its sum and the floor

(defun shares (weights)
  "WEIGHTS as fractions of their total."
  (let ((total (reduce #'+ weights)))
    (mapcar (lambda (weight) (/ weight total)) weights)))

(defun below-floor-p (before after)
  "True when a share ends below *minimum-share* and below what it was: a side
that shrinks while at or above the floor and ends under it, or one that
shrinks while already under it."
  (loop for old in before for new in after
        thereis (and (< new *minimum-share*) (< new old))))

(defun container-weights (container)
  (mapcar #'child-weight (container-children container)))

(defun sharing-weights (container)
  "The weight lists of CONTAINER's children that share an extent: one list for
a rule that shares all of its children, and, under master-stack, one for each
side column that holds a window (the master shares nothing)."
  (let ((weights (container-weights container)))
    (if (eq (container-rule container) 'master-stack)
        (multiple-value-bind (left master right)
            (master-columns (container-children container) (rule-params container))
          (declare (ignore master))
          (mapcar (lambda (column) (mapcar #'child-weight column))
                  (remove nil (list left right))))
        (list weights))))

(defun divider-shares (container)
  "The share of the width of each column that holds a window in a master-stack
CONTAINER, in screen order: left column, master, right column."
  (multiple-value-bind (left master right)
      (master-columns (container-children container) (rule-params container))
    (declare (ignore master))
    (let* ((ratio (getf (rule-params container) :ratio 1/2))
           (sides (count-if #'identity (list left right)))
           (side (if (zerop sides) 0 (/ (- 1 ratio) sides))))
      (if (zerop sides)
          (list 1)
          (append (and left (list side)) (list ratio) (and right (list side)))))))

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
was edited, or a side ended below the floor and below what it was."
  (let ((old (container-weights before))
        (new (container-weights after)))
    (cond ((eq (container-rule before) 'overlay) (list :overlay-edited))
          ((/= (reduce #'+ old) (reduce #'+ new)) (list :sum-changed new))
          ((> (count nil (mapcar #'= old new)) 2) (list :more-than-two-moved new))
          ((loop for old in (sharing-weights before)
                 for new in (sharing-weights after)
                 thereis (below-floor-p (shares old) (shares new)))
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
              (alexandria:random-elt *sides*)
              (random-delta))))))

(test the-floor-oracle-rejects-a-shrink-from-the-floor
  (with-minimum-share
    (let ((floor *minimum-share*))
      ;; a shrink from exactly the floor, from above it, and from under it
      (is-true (below-floor-p (list floor) (list (/ floor 2))))
      (is-true (below-floor-p (list (* 2 floor)) (list (/ floor 2))))
      (is-true (below-floor-p (list (/ floor 2)) (list (/ floor 4))))
      ;; growth from under the floor, no change, and a shrink that stays above it
      (is-false (below-floor-p (list (/ floor 2)) (list floor)))
      (is-false (below-floor-p (list (/ floor 2)) (list (/ floor 2))))
      (is-false (below-floor-p (list (* 4 floor)) (list (* 2 floor))))
      ;; one share of several is enough
      (is-true (below-floor-p (list 1/2 floor) (list 3/4 (/ floor 2)))))))

(test edge-move-climbs
  (with-minimum-share
    (with-fixed-random-state
      (with-centred-reach ()
        (dolist (generator (list (gen-edge-move) (gen-nested-edge-move)))
          (for-all (((form window edge delta) generator))
            (note-centred form)
            (let ((defect (edge-move-defect form window edge delta)))
              (is (null defect) "moving ~S of ~S by ~S in ~S: ~S"
                  edge window delta form defect))))))))

(test edge-move-generator-reaches-an-ancestor
  ;; guards the property against passing for want of climbs: some random move
  ;; must change a container above the window's own
  (with-fixed-random-state
    (with-centred-reach ()
      (let ((generator (gen-nested-edge-move))
            (climbs 0))
        (dotimes (trial *property-trials*)
          (destructuring-bind (form window edge delta) (funcall generator)
            (note-centred form)
            (multiple-value-bind (before after pairs changed)
                (edge-move-changes form window edge delta)
              (declare (ignore after pairs))
              (when (and changed
                         (not (eq (car (first changed)) (second (lineage before window)))))
                (incf climbs)))))
        (is (plusp climbs) "no random edge move climbed in ~D trials" *property-trials*)))))

;;; Directional move

(defun edit-with-history (edit history)
  "EDIT, with HISTORY as the :history input when it is a move or a join."
  (if (member (first edit) '(:move :join))
      (destructuring-bind (kind nth index side &key entry-policy &allow-other-keys)
          edit
        (list kind nth index side :history history :entry-policy entry-policy))
      edit))

(defun entered-sibling-p (old new)
  "True when the new container of the window belonging to OLD, a lineage, in
NEW, its lineage after an edit, was its sibling before: a container child of
the old parent with the same id as the new parent."
  (let* ((window (first old))
         (old-parent (second old))
         (new-parent (second new))
         (id (and (container-p new-parent) (container-id new-parent))))
    (and id
         (some (lambda (sibling)
                 (let ((item (child-item sibling)))
                   (and (not (eq item window))
                        (container-p item)
                        (equal (container-id item) id))))
               (container-children old-parent)))))

(defun move-kind (before after window)
  "How WINDOW moved from the tree BEFORE to the tree AFTER: :unchanged,
:within (its container holds the same items, reordered), :enter (its new
container was its sibling before), :wrap (it is deeper without entering a
sibling) or :climb (it is shallower); nil for the rest."
  (let ((old (lineage before window))
        (new (lineage after window)))
    (cond ((eq before after) :unchanged)
          ((null (and old new)) nil)
          ((null (set-exclusive-or (child-items (second old)) (child-items (second new))))
           :within)
          ((entered-sibling-p old new) :enter)
          ((> (length new) (length old)) :wrap)
          ((< (length new) (length old)) :climb))))

(test move-and-join-generators-include-steps-enters-and-climbs
  ;; guards the move and join properties against passing for want of real moves
  (with-fixed-random-state
    (with-centred-reach ()
      (let ((roots (gen-nested-edit-root))
            (sequences (gen-edit-sequence))
            (moves '())
            (joins '()))
        (dotimes (trial *property-trials*)
          (let ((root (funcall roots)))
            (note-centred root)
            (loop for (edit before after)
                    in (run-steps (tree-of root) (funcall sequences))
                  for tree = (edit-snapshot-tree before)
                  when (member (first edit) '(:move :join))
                    do (let ((kind (move-kind tree (edit-snapshot-tree after)
                                              (nth-window tree (third edit)))))
                         (if (eq (first edit) :move)
                             (pushnew kind moves)
                             (pushnew kind joins))))))
        (dolist (kind '(:within :climb))
          (is (member kind moves) "no generated move was a ~S in ~D trials"
              kind *property-trials*))
        (is (not (member :enter moves)) "a generated move entered a container")
        (is (member :enter joins) "no generated join entered a container in ~D trials"
            *property-trials*)))))

;;; Move and join keep every leaf, never enter, and agree where no sibling is named

(test move-and-join-keep-every-leaf
  (with-fixed-random-state
    (let ((move-changed 0)
          (join-changed 0))
      (for-all ((form (gen-tree-literal :max-depth 2 :allow-empty nil))
                (side (lambda () (random-side)))
                (policy (lambda () (alexandria:random-elt '(:after-recent :last))))
                (history (gen-history))
                (index (lambda () (random 1000))))
        (let* ((tree (normalise (tree-of (mark-some-children-minimised form))))
               (leaves (orrery.model::tree-leaves tree))
               (window (nth-window tree index)))
          (when window
            (dolist (edit '(tree-move tree-join))
              (let ((moved (funcall edit tree window side
                                    :history history :entry-policy policy)))
                (when (not (eq moved tree))
                  (if (eq edit 'tree-move)
                      (incf move-changed)
                      (incf join-changed)))
                (is (same-windows-p (orrery.model::tree-leaves moved) leaves)
                    "~S of ~S by ~S with ~S changed leaves ~S to ~S"
                    edit (tree-form tree) window side leaves
                    (orrery.model::tree-leaves moved))
                (is (canonical-form-p moved)
                    "~S of ~S by ~S with ~S left ~S not normalised"
                    edit (tree-form tree) window side (tree-form moved)))))))
      (is (plusp move-changed) "no move changed a tree in ~D trials"
          *property-trials*)
      (is (plusp join-changed) "no join changed a tree in ~D trials"
          *property-trials*))))

(defun directional-step-answer (tree window side history policy)
  "The step answer of WINDOW's container in TREE towards SIDE, with HISTORY and
POLICY."
  (let ((parent (tree-container-of tree window)))
    (funcall (rule-handler (container-rule parent) :step)
             parent (tree-child tree window) side
             :history history :entry-policy policy)))

(defun step-names-open-container-p (tree window side history policy)
  "True when the step handler of WINDOW's container in TREE towards SIDE, with
HISTORY and POLICY, names an open sibling container."
  (destructuring-bind (&optional kind sibling &rest entry)
      (directional-step-answer tree window side history policy)
    (declare (ignore entry))
    (and (member kind '(:before :after :swap))
         (container-p (child-item sibling))
         (not (minimised-p sibling)))))

(test a-move-never-enters-a-container
  (with-fixed-random-state
    (let ((open-container-steps 0))
      (for-all ((form (gen-tree-literal :max-depth 2 :max-children 5
                                        :allow-empty nil))
                (side (lambda () (random-side)))
                (policy (lambda () (alexandria:random-elt '(:after-recent :last))))
                (history (gen-history))
                (index (lambda () (random 1000))))
        (let* ((tree (stamp-ids (normalise (tree-of form)) (counting-minter)))
               (window (nth-window tree index))
               (defects '()))
          (when window
            (when (step-names-open-container-p tree window side history policy)
              (incf open-container-steps))
            (let ((moved (tree-move tree window side
                                    :history history :entry-policy policy)))
              (dolist (container (tree-containers tree))
                (unless (member window (orrery.model::tree-leaves container))
                  (let ((found (find-container moved (container-id container)))
                        (before (orrery.model::tree-leaves container)))
                    (cond ((null found)
                           (push (list :lost (container-id container) before)
                                 defects))
                          ((not (equal before (orrery.model::tree-leaves found)))
                           (push (list :changed (container-id container) before
                                       (orrery.model::tree-leaves found))
                                 defects))))))))
          (is (null defects)
              "moving ~S towards ~S in ~S: ~S"
              window side (tree-form tree) (nreverse defects))))
      (is (plusp open-container-steps)
          "no random step named an open container in ~D trials"
          *property-trials*))))

(test move-and-join-agree-where-no-sibling-is-named
  (with-fixed-random-state
    (let ((nil-answers 0)
          (replace-answers 0))
      (for-all ((form (gen-tree-literal :max-depth 2 :max-children 5
                                        :allow-empty nil))
                (history (gen-history))
                (policy (lambda () (alexandria:random-elt '(:after-recent :last))))
                (index (lambda () (random 1000))))
        (let* ((tree (normalise (tree-of (mark-some-children-minimised form))))
               (window (nth-window tree index))
               (defects '()))
          (when window
            (dolist (side *sides*)
              (let ((answer (directional-step-answer tree window side
                                                     history policy)))
                (when (or (null answer) (eq :replace (first answer)))
                  (if (null answer)
                      (incf nil-answers)
                      (incf replace-answers))
                  (multiple-value-bind (moved move-stop)
                      (tree-move tree window side
                                 :history history :entry-policy policy)
                    (multiple-value-bind (joined join-stop)
                        (tree-join tree window side
                                 :history history :entry-policy policy)
                      (unless (tree-equal-p moved joined)
                        (push (list :tree window side answer
                                    (tree-form moved) (tree-form joined))
                              defects))
                      (unless (equal move-stop join-stop)
                        (push (list :stop window side answer
                                    move-stop join-stop)
                              defects))))))))
          (is (null defects) "in ~S: ~S" (tree-form tree) (nreverse defects))))
      (is (plusp nil-answers) "no trial had a nil step answer")
      (is (plusp replace-answers) "no trial had a :replace step answer"))))

;;; A join in a side column moves no other window (SL-046, VT-2)

(defun gen-two-column-master-stack ()
  "A generator of master-stack literals with two side columns: 5 to 8 children,
:left-max from 1 to one less than the stack, each child a window, now and then a
bar, a container of two windows (share-h, share-v or tabbed), or an embed; every
leaf occurs once."
  (lambda ()
    (let ((windows 0) (embeds 0))
      (labels ((next-window () (prog1 windows (incf windows)))
               (next-embed ()
                 (embed (format nil "e~D" (prog1 embeds (incf embeds))) "m"))
               (child ()
                 (case (random-between 0 9)
                   (0 (list :minimised (next-window)))
                   ((1 2 3)
                    (list (alexandria:random-elt '(share-h share-v tabbed))
                          '() (next-window) (next-window)))
                   (4 (next-embed))
                   (t (next-window)))))
        (let* ((count (random-between 5 8))
               (children (loop repeat count collect (child)))
               (left-max (random-between 1 (- count 2))))
          `(master-stack (:left-max ,left-max) ,@children))))))

(defun tree-columns (tree)
  "The children the master-stack TREE shows in each column: ((:left . CHILDREN)
\(:master . CHILDREN) (:right . CHILDREN))."
  (multiple-value-bind (left master right)
      (master-stack-columns (container-children tree) (rule-params tree))
    `((:left ,@left) (:master ,@(and master (list master))) (:right ,@right))))

(defun open-leaf-columns (tree)
  "An alist of each open leaf of the master-stack TREE to the column showing it."
  (loop for (column . children) in (tree-columns tree)
        append (loop for child in (remove-if #'minimised-p children)
                     append (loop for leaf in (orrery.model::item-leaves (child-item child))
                                  collect (cons leaf column)))))

(defun side-column-windows (tree)
  "The open windows that are themselves children of a side column of TREE."
  (loop for child in (append (rest (assoc :left (tree-columns tree)))
                             (rest (assoc :right (tree-columns tree))))
        for item = (child-item child)
        unless (or (minimised-p child) (container-p item) (embed-p item))
          collect item))

(defun column-join-kind (tree window side history policy)
  "What a join of WINDOW, in a side column of TREE, does with the child next to it on
SIDE: :entered for an open container, :stacked for an open window, nil for the rest."
  (destructuring-bind (&optional kind sibling &rest entry)
      (directional-step-answer tree window side history policy)
    (declare (ignore entry))
    (when (and (member kind '(:before :after))
               (not (minimised-p sibling))
               (not (embed-p (child-item sibling))))
      (if (container-p (child-item sibling)) :entered :stacked))))

(test a-join-in-a-side-column-moves-no-other-window
  (with-fixed-random-state
    (let ((entered 0)
          (stacked 0))
      (for-all ((form (gen-two-column-master-stack))
                (history (gen-history))
                (policy (lambda () (alexandria:random-elt '(:after-recent :last)))))
        (let* ((tree (tree-of form))
               (before (open-leaf-columns tree))
               (defects '()))
          (alexandria:map-product
           (lambda (window side)
             (let* ((kind (column-join-kind tree window side history policy))
                    (joined (tree-join tree window side
                                       :history history :entry-policy policy))
                    (after (open-leaf-columns joined)))
               ;; a side column whose last open item leaves is drawn in the other
               (when (and kind (every #'rest (tree-columns tree))
                          (every #'rest (tree-columns joined)))
                 (ecase kind (:entered (incf entered)) (:stacked (incf stacked)))
                 (when (eq joined (tree-container-of joined window))
                   (push (list window side :not-joined) defects))
                 (loop for (leaf . column) in before
                       unless (or (eq leaf window)
                                  (eq column (cdr (assoc leaf after))))
                         do (push (list window side leaf column (tree-form joined))
                                  defects)))))
           (side-column-windows tree) '(:top :bottom))
          (is (null defects) "~S: ~S" form (nreverse defects))))
      ;; about half of the 260 and 472 that the fixed seed gives
      (is (<= 130 entered) "only ~D joins entered a container" entered)
      (is (<= 236 stacked) "only ~D joins stacked two windows" stacked))))

;;; Handlers agree with geometry (DEC-022)

(defun on-side-p (side tile of)
  "True when TILE lies wholly on SIDE of the rect OF, by direct comparison."
  (ecase side
    (:right (>= (rect-x tile) (+ (rect-x of) (rect-width of))))
    (:left (<= (+ (rect-x tile) (rect-width tile)) (rect-x of)))
    (:bottom (>= (rect-y tile) (+ (rect-y of) (rect-height of))))
    (:top (<= (+ (rect-y tile) (rect-height tile)) (rect-y of)))))

(defun placed-tiles (container children entry)
  "The unrounded tiles of CHILDREN, placed in *TILE* by the rule of CONTAINER
with ENTRY as its params, in order."
  (mapcar #'placement-rect
          (funcall (container-rule container) children entry *tile* (first children))))

(defun item-tile (children tiles item)
  "The tile among TILES, one for each of CHILDREN, of the child holding ITEM."
  (nth (position item children :key #'child-item) tiles))

(defun column-side (children entry item)
  "Two values: the side of the master, :left or :right, whose column holds ITEM
in CHILDREN under the master-stack params ENTRY, and that column; nil for the
master or an absent item."
  (multiple-value-bind (left master right) (master-columns children entry)
    (declare (ignore master))
    (flet ((holds-p (column) (member item column :key #'child-item)))
      (cond ((holds-p left) (values :left left))
            ((holds-p right) (values :right right))))))

(defun hop-defect (container child side answer)
  "NIL, or what is wrong with ANSWER, (:replace CHILDREN . CHANGES), to CHILD of
the master-stack CONTAINER moving towards SIDE, judged by its result: applied
and placed, the master is another, another window changed column, CHILD's tile is
not on the far side of the master's from the column it left, or it is not at the
end of that column SIDE names."
  (let ((moved (orrery.model::replaced-parent container answer)))
    (let* ((children (container-children moved))
           (entry (rule-params moved))
           (item (child-item child))
           (old-children (container-children container))
           (old-entry (rule-params container))
           (from (column-side old-children old-entry item)))
      (multiple-value-bind (to column) (column-side children entry item)
        (let ((tiles (placed-tiles container children entry)))
          (cond ((null to) :in-no-column)
                ((not (eq (first children) (first old-children))) :master-changed)
                ((loop for other in (remove child old-children)
                       for other-item = (child-item other)
                       thereis (not (eq (column-side old-children old-entry other-item)
                                        (column-side children entry other-item))))
                 :another-window-changed-column)
                ((eq from to) :stayed-in-its-column)
                ((not (on-side-p to (item-tile children tiles item) (first tiles)))
                 :tile-on-the-wrong-side-of-the-master)
                ((not (eq item (child-item (if (eq side :top)
                                               (first column)
                                               (car (last column))))))
                 :not-at-the-end-it-moved-towards)))))))

(defun sibling-defect (container tiles child side answer)
  "NIL, or :OFF-SIDE when the sibling that ANSWER, a position or a swap, names
has an unrounded tile, among TILES (one for each child of CONTAINER), that is
not on SIDE of CHILD's."
  (let ((children (container-children container)))
    (unless (on-side-p side
                       (item-tile children tiles (child-item (second answer)))
                       (item-tile children tiles (child-item child)))
      :off-side)))

(defun step-geometry-defects (form inputs)
  "Three values: the (WINDOW SIDE ANSWER REASON) of every step answer in the
container FORM, with INPUTS, that its geometry refutes (a sibling's unrounded
tile not on that side of the child's; a hop, judged by HOP-DEFECT), how many
answers there were, and how many of them were hops."
  (let* ((container (tree-of form))
         (children (container-children container))
         (tiles (placed-tiles container children (rule-params container)))
         (handler (rule-handler (container-rule container) :step))
         (defects '())
         (answers 0)
         (hops 0))
    (dolist (child children)
      (dolist (side *sides*)
        (let ((answer (apply handler container child side inputs)))
          (when answer
            (incf answers)
            (let ((reason (cond ((eq :replace (first answer))
                                 (incf hops)
                                 (hop-defect container child side answer))
                                (t (sibling-defect container tiles child side answer)))))
              (when reason
                (push (list (child-item child) side (answer-data answer) reason)
                      defects)))))))
    (values defects answers hops)))

(test the-hop-oracle-accepts-a-hop-and-rejects-a-replace-that-misplaces-the-window
  (let* ((container (tree-of (columns '(l1 l2) 'm '(r1 r2))))
         (child (find 'r1 (container-children container) :key #'child-item))
         (hop (funcall (rule-handler 'master-stack :step) container child :top))
         (children (container-children container)))
    (flet ((reordered (&rest items)
             (mapcar (lambda (item) (find item children :key #'child-item)) items)))
      (is (null (hop-defect container child :top hop)))
      ;; r1 stays in its own column, whatever the order
      (is (hop-defect container child :top
                      (list :replace (reordered 'm 'l1 'l2 'r2 'r1))))
      ;; r1 reaches the left column, but at the bottom, not the top it moved to
      (is (hop-defect container child :top
                      (list* :replace (reordered 'm 'l1 'l2 'r1 'r2)
                             (cddr hop))))
      ;; r1 reaches the top of the left column, but the cap is stale, so l2
      ;; moves right
      (is (eq :another-window-changed-column
              (hop-defect container child :top
                          (list :replace (reordered 'm 'r1 'l1 'l2 'r2)))))
      ;; r1 reaches the top of the left column, but r2 became the master
      (is (eq :master-changed
              (hop-defect container child :top
                          (list* :replace (reordered 'r2 'r1 'l1 'l2 'm)
                                 (cddr hop))))))))

(test handlers-agree-with-geometry
  (with-fixed-random-state
    (dolist (rule '(share-h share-v master-stack))
      (let ((answers 0) (hops 0))
        (with-centred-reach ((eq rule 'master-stack))
          (for-all ((form (gen-tree-literal :rules (list rule) :max-depth 0
                                            :max-children 5 :allow-empty nil))
                    (history (gen-history)))
            (note-centred form)
            (let ((inputs (list :history history :entry-policy
                                (alexandria:random-elt '(:after-recent :last)))))
              (multiple-value-bind (defects count hop-count)
                  (step-geometry-defects form inputs)
                (incf answers count)
                (incf hops hop-count)
                (is (null defects) "in ~S with ~S, a step answer is off its side: ~S"
                    form inputs defects)))))
        (is (plusp answers) "~S gave no step answer to check" rule)
        (when (eq rule 'master-stack)
          (is (plusp hops) "master-stack gave no hop to check"))))))

;;; Columns and local steps (design § Verification → Properties)

(test columns-partition-the-stack
  ;; every cap, those above the stack size included, and every size
  (dolist (cap '(nil 0 1 2 3 4 5 6 :all))
    (loop for size from 0 to 8
          for children = (mapcar #'child (alexandria:iota size))
          do (multiple-value-bind (left master right)
                 (master-columns children (and cap (list :left-max cap)))
               (is (equal (rest children) (append left right))
                   "cap ~S, ~D children: the columns ~S and ~S are not the stack"
                   cap size left right)
               (is (eql (first children) master)
                   "cap ~S, ~D children: the master is ~S" cap size master)))))

(defun column-count (container)
  "How many side columns of the master-stack CONTAINER hold a window."
  (multiple-value-bind (left master right)
      (master-columns (container-children container) (rule-params container))
    (declare (ignore master))
    (count-if #'identity (list left right))))

(defun master-item (container)
  "The item of the master of CONTAINER, its first child."
  (child-item (first (container-children container))))

(defun local-step-defects (form history)
  "Two values: the (WINDOW SIDE ANSWER REASON) of every step of a window of the
master-stack literal FORM, whose children are all windows, that changes the
number of columns holding a window or, for a hop, the master, with HISTORY the
move's input; and how many of the steps were hops."
  (let* ((tree (tree-of form))
         (handler (rule-handler 'master-stack :step))
         (defects '())
         (hops 0))
    (dolist (child (container-children tree))
      (dolist (side *sides*)
        (let ((answer (funcall handler tree child side :history history)))
          (when answer
            (let* ((moved (tree-move tree (child-item child) side :history history))
                   (hop-p (eq :replace (first answer)))
                   (reason (cond ((/= (column-count tree) (column-count moved))
                                  :columns-changed)
                                 ((and hop-p (not (eql (master-item tree)
                                                       (master-item moved))))
                                  :master-changed))))
              (when hop-p (incf hops))
              (when reason
                (push (list (child-item child) side (answer-data answer) reason)
                      defects)))))))
    (values defects hops)))

(defun mirror-defect (form)
  "Two values: NIL, or the reason the mirror of the master-stack literal FORM,
whose children are all windows, changed its master or its set of children, or
mirroring twice did not restore its columns; and whether the mirror had a
stack to swap."
  (let* ((tree (tree-of form))
         (mirrored (rule-mirrored tree)))
    (values (cond ((not (eql (master-item tree) (master-item mirrored)))
                   :master-changed)
                  ((not (same-windows-p (tree-windows mirrored) (tree-windows tree)))
                   :children-changed)
                  ((not (equal (columns-of form)
                               (columns-of (tree-form (rule-mirrored mirrored)))))
                   :twice-not-restored))
            (rest (container-children tree)))))

(test local-steps-keep-the-master-and-the-columns
  (with-fixed-random-state
    (let ((hops 0)
          (mirrors 0))
      (with-centred-reach ()
        (for-all ((form (gen-tree-literal :rules '(master-stack) :max-depth 0
                                          :max-children 6 :allow-empty nil))
                  (history (gen-history)))
          (note-centred form)
          (multiple-value-bind (defects count) (local-step-defects form history)
            (incf hops count)
            (is (null defects) "in ~S with history ~S, a local step broke the master or the columns: ~S"
                form history defects))
          (multiple-value-bind (defect stacked-p) (mirror-defect form)
            (when stacked-p (incf mirrors))
            (is (null defect) "in ~S, mirror: ~S" form defect))))
      (is (plusp hops) "no trial took a hop")
      (is (plusp mirrors) "no trial mirrored a master-stack with a stack"))))

(test directional-moves-keep-the-windows
  ;; windows-conserved states it for every edit; this one is directional moves,
  ;; adjust-left-max and mirror only, and counts the moves taken from a tree with
  ;; a centred layout and the column edits applied to a master-stack with a stack
  (with-fixed-random-state
    (let ((centred-moves 0)
          (column-edits 0))
      (for-all ((root (gen-nested-edit-root))
                (moves (lambda () (loop repeat (random-between 1 20)
                                        collect (if (chance-p 3)
                                                    (random-column-edit)
                                                    (random-move))))))
        (let ((tree (tree-of root)))
          (dolist (move moves)
            (when (some #'centred-container-p (tree-containers tree))
              (incf centred-moves))
            (when (and (member (first move) '(:adjust-left-max :mirror))
                       (master-stack-window tree (third move)))
              (incf column-edits))
            (setf tree (apply-edit tree move))
            (is (and (same-windows-p (leaf-ids tree) (literal-windows root))
                     (same-windows-p (evaluated-windows tree) (literal-windows root)))
                "from ~S, the move ~S left ~S" root move (tree-form tree)))))
      (is (plusp centred-moves) "no move was taken from a centred layout")
      (is (plusp column-edits)
          "no adjust-left-max or mirror was applied to a master-stack with a stack"))))

;;; The focused window stays visible

(defun evaluate-naming-input (input tree area history)
  "The plan of TREE in AREA with HISTORY, as EVALUATE gives it with the zero
style. An error names INPUT, the trial's input, which FiveAM does not show for
an error."
  (handler-case (evaluate tree area history (make-style))
    (error (condition)
      (error "evaluating ~S failed: ~A" input condition))))

(test an-evaluation-error-names-the-trial-input
  ;; no area: EVALUATE signals a type error
  (let ((message (handler-case
                     (evaluate-naming-input '(the-trial-input)
                                            (tree-of '(master-stack () a))
                                            nil nil)
                   (error (condition) (princ-to-string condition)))))
    (is (stringp message) "no error was signalled")
    (is (search "THE-TRIAL-INPUT" message)
        "the error does not show the input: ~A" message)))

(defun focused-window-defect (root-form edits history)
  "NIL, or (EDIT TREE-FORM) for the first of EDITS, applied in turn from
ROOT-FORM with HISTORY as every move's input, after which the tree holds the
window HISTORY starts with, and that window is missing from the plan of the tree
with HISTORY or hidden though its rounded rect has area."
  (loop with focused = (first history)
        for (edit nil after)
          in (run-steps (tree-of root-form)
                        (mapcar (lambda (edit) (edit-with-history edit history))
                                edits))
        for tree = (edit-snapshot-tree after)
        do (when (member focused (tree-windows tree))
             (let* ((plan (evaluate-naming-input
                           (list root-form edit history)
                           tree *conservation-area* history))
                    (placement (plan-placement plan focused)))
               (unless (and placement
                            (or (placement-visible-p placement)
                                (not (has-area-p (placement-rect placement)))))
                 (return (list edit (tree-form tree))))))))

(test focused-window-stays-visible
  (with-fixed-random-state
    (for-all-edit-sequences (root edits)
      (let* ((history (random-pool-history))
             (defect (focused-window-defect root edits history)))
        (is (null defect) "from ~S with history ~S, the edit ~S left ~S"
            root history (first defect) (second defect))))))

;;; Groups and hints reach the paths the properties are for

(defun cross-container-group-p (tree edit)
  "True when the group EDIT, applied to TREE, has a member held by a container
other than the incumbent's."
  (multiple-value-bind (incumbent members) (group-windows tree edit)
    (and incumbent
         (some (lambda (member)
                 (let ((holder (tree-container-of tree member)))
                   (and holder
                        (not (eq holder (tree-container-of tree incumbent))))))
               members))))

(defun adopt-hint-outcomes (before after)
  "How the adopt that took the snapshot BEFORE to AFTER met its hint:
\(:UNFOCUSED) when the hint's target was not the focused window; when it was and
the tree changed, (:BESIDE :MADE-CONTAINER) or (:BESIDE :BESIDE-POSITION): the
hint was honoured, by a new container or by a position next to the target; else
nil."
  (let ((target (first (hint-data (edit-snapshot-hint before))))
        (old (edit-snapshot-tree before))
        (new (edit-snapshot-tree after)))
    (cond ((null target) '())
          ((not (eq target (edit-snapshot-focus before))) '(:unfocused))
          ((or (eq old new) (not (member target (tree-windows old)))) '())
          (t (list :beside
                   (if (> (length (tree-containers new))
                          (length (tree-containers old)))
                       :made-container
                       :beside-position))))))

(test group-and-hint-generators-reach-their-paths
  ;; guards the properties against passing for want of real groups and hints
  (with-fixed-random-state
    (with-centred-reach ()
      (let ((roots (gen-nested-edit-root))
            (sequences (gen-edit-sequence))
            (reached '()))
        (dotimes (trial *property-trials*)
          (let ((root (funcall roots)))
            (note-centred root)
            (loop for (edit before after)
                    in (run-steps (tree-of root) (funcall sequences))
                  do (case (first edit)
                       (:group
                        (when (and (not (eq (edit-snapshot-tree before)
                                            (edit-snapshot-tree after)))
                                   (cross-container-group-p (edit-snapshot-tree before)
                                                            edit))
                          (pushnew :cross-container-group reached)))
                       (:adopt
                        (dolist (outcome (adopt-hint-outcomes before after))
                          (pushnew outcome reached)))))))
        (dolist (path '(:cross-container-group :beside :made-container
                        :beside-position :unfocused))
          (is (member path reached) "no generated sequence reached ~S in ~D trials"
              path *property-trials*))))))

;;; Directional focus goes beyond (DEC-018)

(defun doubled-centre-towards (side rect)
  "RECT's centre along SIDE's axis, doubled, by direct arithmetic: it grows
towards SIDE for the right and bottom, so for left and top it is negated."
  (ecase side
    (:right (+ (* 2 (rect-x rect)) (rect-width rect)))
    (:left (- (+ (* 2 (rect-x rect)) (rect-width rect))))
    (:bottom (+ (* 2 (rect-y rect)) (rect-height rect)))
    (:top (- (+ (* 2 (rect-y rect)) (rect-height rect))))))

(defun oracle-beyond-p (side tile of)
  "True when TILE's centre is strictly past the centre of the rect OF towards SIDE."
  (> (doubled-centre-towards side tile) (doubled-centre-towards side of)))

(defun gen-plan-and-window ()
  "A generator of (FORM PLAN WINDOW): a tree literal evaluated, with a random
focus history, in a random area; retried until the plan has a window, WINDOW one
of its windows."
  (let ((forms (gen-tree-literal)) (areas (gen-area)) (histories (gen-history)))
    (lambda ()
      (loop
        (let* ((form (funcall forms))
               (area (funcall areas))
               (history (funcall histories))
               (plan (evaluate-naming-input (list form area history)
                                            (tree-of form) area history)))
          (when (plan-windows plan)
            (return (list form plan
                          (car (alexandria:random-elt (plan-windows plan)))))))))))

(defun focus-defects (plan window side)
  "Two values: the answer of PLAN-NEIGHBOUR for WINDOW towards SIDE if it breaks
the contract, else nil, as a list of reasons (the answer is not visible, not
beyond, or the window itself; a strict candidate exists yet it is not strict;
none given yet a candidate is beyond); and whether the answer was a diagonal
fallback. The checks use the plan's rects directly, not SIDE-SPAN."
  (let* ((me (placement-rect (plan-placement plan window)))
         (candidates (loop for (other . placement) in (plan-windows plan)
                           when (and (not (eq other window))
                                     (placement-visible-p placement)
                                     (oracle-beyond-p side (placement-rect placement) me))
                             collect (cons other (placement-rect placement))))
         (strict (remove-if-not (lambda (candidate)
                                  (on-side-p side (cdr candidate) me))
                                candidates))
         (answer (plan-neighbour plan (list window) side))
         (entry (and answer (assoc answer candidates)))
         (defects '()))
    (when (and answer (null entry))
      (push :not-a-visible-beyond-window defects))
    (when (and (null answer) candidates)
      (push :nil-with-a-candidate-beyond defects))
    (when (and entry strict (not (member entry strict)))
      (push :not-strict-though-a-strict-candidate-exists defects))
    (values defects (and entry (null strict)))))

(test directional-focus-goes-beyond
  (with-fixed-random-state
    (with-centred-reach ()
      (let ((answers 0) (fallbacks 0))
        (for-all (((form plan window) (gen-plan-and-window)))
          (note-centred form)
          (dolist (side *sides*)
            (multiple-value-bind (defects fallback) (focus-defects plan window side)
              (when (plan-neighbour plan (list window) side) (incf answers))
              (when fallback (incf fallbacks))
              (is (null defects) "in ~S, ~S of ~S towards ~S: ~S"
                  form (plan-neighbour plan (list window) side) window side defects))))
        (is (plusp answers) "no generated focus move found a neighbour")
        (is (plusp fallbacks) "no generated focus move was a diagonal fallback")))))

;;; Container ids over random edit sequences (SL-009)

(defun tree-edit-p (edit)
  "True when APPLY-EDIT takes EDIT: it changes the tree and nothing else (see
STEP-WM for the kinds that need a WM)."
  (not (member (first edit) '(:focus :split :adopt :remove))))

(defstruct (id-step (:constructor id-step (edit before edited after minted)))
  "One edit of a sequence taken on a stamped tree: the EDIT, the stamped tree
BEFORE it, its unstamped result EDITED, the stamped tree AFTER it, and MINTED,
how many ids stamping EDITED took."
  edit before edited after minted)

(defun id-steps (root-form edits)
  "The tree edits among EDITS taken in turn from ROOT-FORM, stamped by one
counting minter after the root and after each edit, as a cell stamps: a list of
ID-STEPs."
  (let* ((count 0)
         (base (counting-minter))
         (mint (lambda () (incf count) (funcall base)))
         (tree (stamp-ids (tree-of root-form) mint)))
    (loop for edit in (remove-if-not #'tree-edit-p edits)
          collect (let ((edited (apply-edit tree edit)))
                    (setf count 0)
                    (let ((after (stamp-ids edited mint)))
                      (prog1 (id-step edit tree edited after count)
                        (setf tree after)))))))

(defmacro for-all-id-sequences ((steps) &body body)
  "Run BODY, which makes one check, with STEPS bound to the ID-STEPS of random
edit sequences; then check that the sequences held some steps."
  (alexandria:with-gensyms (total root edits)
    `(let ((,total 0))
       (for-all-edit-sequences (,root ,edits)
         (let ((,steps (id-steps ,root ,edits)))
           (incf ,total (length ,steps))
           ,@body))
       (is (plusp ,total) "no generated sequence took a step"))))

(defun tree-ids (tree)
  "The ids of the containers of TREE, depth first, by a walk of the tree."
  (mapcar #'container-id (tree-containers tree)))

(defun containers-without-id (tree)
  "How many containers of TREE have no id, by a walk of the tree."
  (count nil (tree-ids tree)))

(defun step-edit (step)
  "The edit of STEP, or nil for no step: a failure message's argument."
  (and step (id-step-edit step)))

(test ids-are-unique-in-a-tree
  (with-fixed-random-state
    (for-all-id-sequences (steps)
      (let ((step (find-if (lambda (step)
                             (let ((ids (tree-ids (id-step-after step))))
                               (/= (length ids)
                                   (length (remove-duplicates ids :test #'equal)))))
                           steps)))
        (is (null step) "an id occurs twice after ~S" (step-edit step))))))

(test every-container-of-a-stamped-tree-has-an-id
  (with-fixed-random-state
    (for-all-id-sequences (steps)
      (let ((step (find-if (lambda (step)
                             (plusp (containers-without-id (id-step-after step))))
                           steps)))
        (is (null step) "a container has no id after ~S" (step-edit step))))))

(test an-edit-mints-one-id-per-container-that-lacked-one
  (with-fixed-random-state
    (let ((no-ops 0) (groups 0))
      (for-all-id-sequences (steps)
        (let ((step (find-if (lambda (step)
                               (/= (id-step-minted step)
                                   (containers-without-id (id-step-edited step))))
                             steps)))
          (incf no-ops (count-if (lambda (step)
                                   (eq (id-step-before step) (id-step-edited step)))
                                 steps))
          (incf groups (count 1 steps :key (lambda (step)
                                             (containers-without-id (id-step-edited step)))))
          (is (null step) "~S minted ~D ids for ~D containers without one"
              (step-edit step) (and step (id-step-minted step))
              (and step (containers-without-id (id-step-edited step))))))
      (is (plusp no-ops) "no generated edit changed nothing")
      (is (plusp groups) "no generated edit made a group that survived"))))

(defun holder-edit-p (step)
  "True when STEP is a rule, param, weight or reorder edit: one that changes no
container's membership, so a window's holder only changes by a collapse."
  (member (first (id-step-edit step)) '(:set-rule :set-param :set-weight :swap :to-end)))

(defun misplaced-id-window (step)
  "NIL, or a window of STEP's tree whose holder after the step has another
container's id: it has neither the id its holder had before, nor is that id gone
from the tree."
  (find-if (lambda (window)
             (let ((was (container-id (tree-container-of (id-step-before step) window)))
                   (holder (tree-container-of (id-step-after step) window)))
               (and holder
                    (not (eql was (container-id holder)))
                    (find-container (id-step-after step) was))))
           (tree-windows (id-step-before step))))

(test a-windows-holder-keeps-its-id-or-loses-it-with-the-container
  (with-fixed-random-state
    (let ((checked 0))
      (for-all-id-sequences (steps)
        (let* ((steps (remove-if-not #'holder-edit-p steps))
               (step (find-if #'misplaced-id-window steps)))
          (incf checked (length steps))
          (is (null step) "after ~S a window's holder has another container's id"
              (step-edit step))))
      (is (plusp checked) "no generated sequence had a rule, param, weight or reorder edit"))))

(defun revived-id (steps)
  "NIL, or the first id that a step of STEPS brings back after it had left the
tree. Second value: how many ids left the tree."
  (let ((gone '()))
    (dolist (step steps)
      (let* ((now (tree-ids (id-step-after step)))
             (revived (find-if (lambda (id) (member id gone :test #'equal)) now)))
        (when revived
          (return-from revived-id (values revived (length gone))))
        (setf gone (union gone (set-difference (tree-ids (id-step-before step)) now
                                               :test #'equal)
                          :test #'equal))))
    (values nil (length gone))))

(test an-id-that-has-left-the-tree-does-not-come-back
  (with-fixed-random-state
    (let ((departed 0))
      (for-all-id-sequences (steps)
        (multiple-value-bind (revived left) (revived-id steps)
          (incf departed left)
          (is (null revived) "id ~S came back after it left the tree" revived)))
      (is (plusp departed) "no generated sequence removed a container"))))

;;; The selection contract over random selections and edits (SL-031, DEC-277)
;;;
;;; Each draw names a focus, an anchor and its run, and one of the five edit
;;; kinds, and the oracle says what DEC-277 must keep: the item, its run, or the
;;; occupant of its place, and which containers survive. The oracle decides each
;;; outcome from the edit and the structure of the input tree, never from the
;;; result's ids, and never by calling a re-finder under test (ITEM-AFTER-EDIT,
;;; ITEM-IN-TREE, KEPT-RUN, the selection resolvers) to compute an expectation.

(defvar *check-no-token* t
  "When true, SELECTION-CONTRACT-DEFECTS checks that no token leaves an edit
(EX-7). Bound nil only by a negative control, so that a rekeying mutant is
caught by the survivor check and nothing else (SL-031 PHASE-05/VA-1).")

(defun transparent-rule-p (rule)
  "True when RULE's traits are transparent, so NORMALISE collapses a one-child
container of it."
  (rule-traits-transparent-p (rule-traits rule)))

(defun left-collapsible-p (tree container rule count)
  "True when an edit that leaves CONTAINER, an item of TREE, holding COUNT child
items under RULE leaves it a container NORMALISE collapses (COLLAPSIBLE-P): not
the root, one child, a transparent rule."
  (and (not (eq container tree))
       (= count 1)
       (transparent-rule-p rule)))

(defun describe-item (item)
  "A short printable name for ITEM: a window, or a container's id beside its
form."
  (if (container-p item)
      (list (container-id item) (tree-form item))
      item))

(defun same-item-in-tree-p (expected actual)
  "True when ACTUAL, an item of the tree an edit made, is EXPECTED, an item of
the tree before it: the same window, or a container with its id and its windows
in order."
  (if (container-p expected)
      (and (container-p actual)
           (equal (container-id expected) (container-id actual))
           (equal (tree-windows expected) (tree-windows actual)))
      (eq expected actual)))

;;; Draws: a focus, an anchor and its run, and one edit, as data

(defun random-selection-edit ()
  "One edit of the selection contract as data: a container edit under a rule, an
unwrap, a move or join towards a side, or a group under a rule."
  (ecase (alexandria:random-elt '(:rule :unwrap :move :join :group))
    (:rule (list :rule (alexandria:random-elt (rules-without-reserve))))
    (:unwrap '(:unwrap))
    (:move (list :move (alexandria:random-elt *sides*)))
    (:join (list :join (alexandria:random-elt *sides*)))
    (:group (list :group (alexandria:random-elt (rules-without-reserve))))))

(defun random-selection-draw ()
  "One draw of the selection contract as data, (INDEX LEVEL OFFSET EDIT): the
focus is the window at INDEX; the anchor is LEVEL above it, modulo its lineage;
OFFSET is nil half the time, a run of one, else the anchor's sibling at OFFSET,
modulo, the far end of its run."
  (list (random 1000)
        (random 10)
        (and (chance-p 2) (random 10))
        (random-selection-edit)))

(defun gen-selection-draws ()
  "A generator of lists of 8 draws (see RANDOM-SELECTION-DRAW), independent of
each other: each is applied to the same input tree."
  (lambda () (loop repeat 8 collect (random-selection-draw))))

;;; From a draw to the selection it names

(defun parent-items (tree item)
  "The child items of the container holding ITEM in TREE, in order; nil for the
root or an item TREE does not hold. Restates the model on purpose: the oracle may
not call the code under test (VA-2)."
  (let ((parent (second (lineage tree item))))
    (and parent (mapcar #'child-item (container-children parent)))))

(defun selection-from-draw (tree draw)
  "Three values for DRAW, (INDEX LEVEL OFFSET EDIT), against TREE: the FOCUS it
names, the ANCHOR LEVEL above it and the far END of its run, the anchor itself
for a run of one."
  (destructuring-bind (index level offset &rest edit) draw
    (declare (ignore edit))
    (let* ((focus (nth-window tree index))
           (lineage (lineage tree focus))
           (anchor (nth (mod level (length lineage)) lineage))
           (items (parent-items tree anchor)))
      (values focus anchor
              (if (or (null offset) (null items))
                  anchor
                  (nth (mod offset (length items)) items))))))

(defun run-between (tree anchor end)
  "The items from ANCHOR to END among their parent's child items in TREE, in the
parent's order: (ANCHOR) when END is ANCHOR. Restates the model on purpose: the
oracle may not call the code under test (VA-2)."
  (if (eq end anchor)
      (list anchor)
      (let* ((items (parent-items tree anchor))
             (from (position anchor items :test #'eq))
             (to (position end items :test #'eq)))
        (subseq items (min from to) (1+ (max from to))))))

;;; The code under test

(defun apply-selection-edit (edit selection tree focus history)
  "The tree EDIT makes of TREE through SELECTION, and the selection it keeps,
given FOCUS and HISTORY. The selection-contract property's code under test."
  (ecase (first edit)
    (:rule (edit-through-selection
            selection tree focus history
            (lambda (container) (container-with-rule container (second edit)))))
    (:unwrap (unwrap-selection selection tree focus history))
    (:move (travel-selection selection tree focus history (second edit)
                             #'tree-move :history history))
    (:join (travel-selection selection tree focus history (second edit)
                             #'tree-join :history history))
    (:group (group-selection selection tree focus history (second edit)))))

;;; The oracle: what the edit must leave, from the edit and the input's shape

(defun fates-of (tree &key gone abstain)
  "An alist (CONTAINER . FATE) over the containers of TREE: those in GONE were
taken by the edit, those in ABSTAIN the oracle does not decide, and every other
one survives."
  (loop for container in (tree-containers tree)
        unless (member container abstain :test #'eq)
          collect (cons container
                        (if (member container gone :test #'eq) :gone :survives))))

(defun survivors-of (container covered)
  "The items CONTAINER, a container of the input tree, is left holding once each
member of COVERED, its child items, is replaced by its own children: in order."
  (loop for child in (container-children container)
        for item = (child-item child)
        append (if (member item covered :test #'eq)
                   (mapcar #'child-item (container-children item))
                   (list item))))

(defun run-is-all-children-p (parent run)
  "True when RUN is exactly PARENT's child items, in order."
  (and (= (length run) (length (container-children parent)))
       (every #'eq run (mapcar #'child-item (container-children parent)))))

(defun grouping-changes-nothing-p (tree parent run rule)
  "True when grouping RUN, PARENT's run in TREE, under RULE changes nothing: RUN
is every child item of PARENT, and RULE is PARENT's own transparent one below the
root (ALREADY-GROUPED-P's rule). Restates the model on purpose: the oracle may not
call the code under test (VA-2)."
  (and (transparent-rule-p rule)
       (not (eq parent tree))
       (eq rule (container-rule parent))
       (run-is-all-children-p parent run)))

(defun children-left (container run)
  "How many of CONTAINER's child items still hold something once RUN's items
leave: a child that left counts 0, a container holding RUN counts what it is left
with, and any other child 1."
  (loop for child in (container-children container)
        for item = (child-item child)
        count (cond ((member item run :test #'eq) nil)
                    ((container-p item) (plusp (children-left item run)))
                    (t t))))

(defun survives-the-run-leaving-p (container run)
  "True when CONTAINER, a container of the input tree, survives RUN's items
leaving it: a move or join only takes the run out of an ancestor or adds to it, a
step that loses a child signalling an error in REPLACED-PARENT, so CONTAINER is
left neither empty nor collapsible when it keeps two children (see CHILDREN-LEFT),
or one under an opaque rule. The root is not judged here: NORMALISE never collapses
or removes it."
  (let ((left (children-left container run)))
    (or (>= left 2)
        (and (= left 1) (not (transparent-rule-p (container-rule container)))))))

(defun root-wrap-collapse-p (tree run)
  "True when a move or join that wrapped the root leaves the former root, TREE,
gone: it is left holding one child under a transparent rule. It cannot be left
holding nothing: WRAP-ROOT refuses an old root with no window
\(src/model/direction.lisp:289)."
  (and (= 1 (children-left tree run))
       (transparent-rule-p (container-rule tree))))

(defun expected-rule-outcome (tree anchor run rule)
  "The (values kept fates branch) a container edit under RULE makes of TREE, whose
selection has ANCHOR, an item of TREE, and RUN, its run of siblings. The edited
container is the anchor, the container holding a run, or, for a selected window,
its parent (EDIT-THROUGH-SELECTION)."
  (let* ((run-p (rest run))
         (parent (second (lineage tree anchor)))
         (target (cond (run-p parent)
                       ((container-p anchor) anchor)
                       (t parent)))
         (gone (left-collapsible-p tree target rule
                                   (length (container-children target))))
         (fates (fates-of tree :gone (and gone (list target)))))
    (cond (run-p (values (list :run run) fates :run-kept))
          ((not (container-p anchor)) (values (list :item anchor) fates nil))
          (gone (values (list :item (child-item (first (container-children target))))
                        fates :anchor-replaced))
          (t (values (list :item anchor) fates :anchor-kept)))))

(defun expected-unwrap-outcome (tree anchor run)
  "The (values kept fates branch) an unwrap makes of TREE, whose selection has
ANCHOR and RUN: the containers in RUN leave the tree and the anchor's parent holds
their children instead, collapsing, and handing the selection on, when it is left
with one child under its transparent rule."
  (let* ((parent (second (lineage tree anchor)))
         (covered (remove-if-not #'container-p run)))
    (if (or (null covered) (eq anchor tree))
        (values '(:unchanged) (fates-of tree) nil)
        (let* ((left (survivors-of parent covered))
               (gone (left-collapsible-p tree parent (container-rule parent)
                                         (length left)))
               (fates (fates-of tree :gone (append covered
                                                   (and gone (list parent))))))
          (if gone
              (values (list :item (first left)) fates :unwrap-parent-replaced)
              (values (list :item parent) fates :unwrap-parent-kept))))))

(defun expected-group-outcome (tree anchor run rule)
  "The (values kept fates branch) grouping RUN under RULE makes of TREE, whose
selection has ANCHOR and RUN: a new container of RULE with no id holds the run,
and the anchor's parent, losing the run, holds one item for it, collapsing when
left with one child under its transparent rule."
  (let ((parent (second (lineage tree anchor))))
    (if (or (not (rest run)) (grouping-changes-nothing-p tree parent run rule))
        (values '(:unchanged) (fates-of tree) nil)
        (let* ((count (- (length (container-children parent)) (length run) -1))
               (gone (left-collapsible-p tree parent (container-rule parent) count))
               (fates (fates-of tree :gone (and gone (list parent)))))
          (values (list :fresh (loop for item in run append (item-windows item)))
                  fates :group)))))

(defun expected-move-outcome (tree anchor run wrapped)
  "The (values kept fates branch) a move or join makes of TREE, whose selection has
ANCHOR and RUN. The move or join decides where the run lands, so the oracle
abstains on the anchor's strict ancestors that the run's leaving leaves empty or
collapsible (SURVIVES-THE-RUN-LEAVING-P); every other ancestor is left holding
something and survives. The root is judged apart: it always survives unchallenged,
but a move or join that wrapped it, WRAPPED, which only a changed root rule shows,
makes it a child, and it goes when it keeps one child under a transparent rule
(ROOT-WRAP-COLLAPSE-P). A run keeps its run, as a container edit does. The (:LOST)
form cannot occur on a normal input, which holds no collapsible container below
the root and no move or join rebuilds the item it moves: the named tests, on
trees stamped and not normalised, carry it (design 794-806)."
  (let* ((ancestors (rest (lineage tree anchor)))
         (gone (and wrapped (root-wrap-collapse-p tree run)))
         (abstain (remove-if (lambda (ancestor)
                               (or (eq ancestor tree)
                                   (survives-the-run-leaving-p ancestor run)))
                             ancestors))
         (kept (cond ((and (container-p anchor)
                           (left-collapsible-p tree anchor (container-rule anchor)
                                               (length (container-children anchor))))
                      '(:lost))
                     ((rest run) (list :run run))
                     (t (list :item anchor)))))
    (values kept
            (fates-of tree :gone (and gone (list tree)) :abstain abstain)
            (and gone :root-wrap-collapse))))

(defun travel-edit-p (edit)
  "True when EDIT travels the selection by one step towards a side: a move or a
join."
  (member (first edit) '(:move :join)))

(defun expected-outcome (edit tree anchor run wrapped)
  "Three values for EDIT, a selection edit, applied to TREE whose focus's lineage
gives ANCHOR and whose run is RUN: the KEPT form the selection must resolve to,
the FATES of TREE's containers, and the BRANCH keyword (nil where the edit
branches nowhere). Reads only EDIT, TREE, ANCHOR, RUN and WRAPPED: never an id of
the result, and never a re-finder under test (SL-031 EX-3)."
  (ecase (first edit)
    (:rule (expected-rule-outcome tree anchor run (second edit)))
    (:unwrap (expected-unwrap-outcome tree anchor run))
    (:group (expected-group-outcome tree anchor run (second edit)))
    ((:move :join) (expected-move-outcome tree anchor run wrapped))))

;;; The defects: what the result has that the oracle did not expect

(defun kept-item-defects (expected actual kept new-tree focus history)
  "The defects of ACTUAL, the item of the selection KEPT in NEW-TREE, or of KEPT
itself, against EXPECTED, the oracle's KEPT form (see EXPECTED-OUTCOME)."
  (case (first expected)
    (:item (unless (same-item-in-tree-p (second expected) actual)
             (list (list :kept-item (describe-item (second expected))
                         (describe-item actual)))))
    (:run (let ((items (selected-items kept new-tree focus history))
                (want (second expected)))
            (unless (and (= (length want) (length items))
                         (every #'same-item-in-tree-p want items))
              (list (list :kept-run (mapcar #'describe-item want)
                          (mapcar #'describe-item items))))))
    (:fresh (let ((windows (and (container-p actual) (tree-windows actual))))
              (unless (and (container-p actual)
                           (null (container-id actual))
                           (equal windows (second expected)))
                (list (list :kept-fresh (second expected)
                            (and (container-p actual) (container-id actual))
                            windows)))))))

(defun kept-defects (expected kept tree selection new-tree focus history)
  "The defects of the selection KEPT in NEW-TREE by an edit from TREE, which held
SELECTION, against EXPECTED, the oracle's KEPT form: :UNCHANGED and :LOST read
the edit's identity, so they are checked here. A void KEPT selection resolves to
the focus, so the others require it to apply first (RV-151 F-2)."
  (case (first expected)
    (:unchanged (unless (and (eq new-tree tree) (eq kept selection))
                  (list '(:changed))))
    (:lost (unless (and (null (outlined-container kept new-tree focus history))
                        (eq focus (selected-item kept new-tree focus history)))
             (list (list :not-lost
                         (describe-item
                          (selected-item kept new-tree focus history))))))
    (t (if (orrery.model::selection-applies-p kept new-tree focus history)
           (kept-item-defects expected
                              (selected-item kept new-tree focus history)
                              kept new-tree focus history)
           (list '(:void-kept))))))

(defun fate-defects (fates new-tree)
  "The defects of NEW-TREE against FATES, an alist of input container and its
fate: a survivor keeps its id, so one re-keyed is caught too, and one the edit
took has left the tree."
  (loop for (container . fate) in fates
        for id = (container-id container)
        for found = (find-container new-tree id)
        when (if (eq fate :gone) found (null found))
          collect (list (if (eq fate :gone) :gone-kept :survivor-lost) id)))

(defun no-token-defects (tree new-tree)
  "The ids NEW-TREE holds that TREE did not, when *CHECK-NO-TOKEN*: a token an
edit let into the cell's tree (EX-7)."
  (when *check-no-token*
    (let ((before (tree-ids tree)))
      (loop for id in (tree-ids new-tree)
            unless (or (null id) (member id before :test #'equal))
              collect (list :token id)))))

(defun retained-container-p (tree run)
  "True when TREE holds a container with no id whose child items are RUN's, each
by EQ and in any order: the arrangement a run move or join that left its container
keeps (SETTLE-RUN, EX-5)."
  (some (lambda (container)
          (and (null (container-id container))
               (= (length run) (length (container-children container)))
               (subsetp run (mapcar #'child-item (container-children container))
                        :test #'eq)))
        (tree-containers tree)))

(defun selection-contract-defects (tree focus anchor end edit
                                   &key (apply #'apply-selection-edit))
  "Two values for EDIT, a selection edit, applied to TREE with FOCUS in it, whose
anchor is ANCHOR and whose run ends at END: the defects of what the edit kept and
made, nil when it passes (EX-2, EX-3, EX-7), and the branch keywords the oracle
took. APPLY is the edit under test."
  (let* ((history (list focus))
         (selection (selection-of anchor tree focus history end))
         (run (run-between tree anchor end)))
    (multiple-value-bind (new-tree kept)
        (funcall apply edit selection tree focus history)
      (let* ((travelling (travel-edit-p edit))
             (wrapped (and travelling
                           (not (eq (container-rule new-tree)
                                    (container-rule tree)))))
             (retained (and travelling (rest run)
                            (retained-container-p new-tree run)))
             (joined (and (eq :join (first edit)) (rest run)
                          (not (eq new-tree tree)))))
        (multiple-value-bind (expected fates branch)
            (expected-outcome edit tree anchor run wrapped)
          (values (append (kept-defects expected kept tree selection
                                        new-tree focus history)
                          (fate-defects fates new-tree)
                          (no-token-defects tree new-tree))
                  (remove nil (list branch
                                    (and retained :retained-run-move)
                                    (and joined :joined-run)))))))))

(test selections-keep-their-item-across-edits
  ;; DEC-277, SL-031 EX-2/EX-3/EX-5/EX-7: a container edit keeps the item, or,
  ;; only when it has left the tree, the occupant of its place; an unwrap keeps
  ;; the anchor's parent or its replacement; a move or join that loses the item
  ;; falls back to the focus, and a run keeps its run. The oracle computes each
  ;; outcome from the edit and the input tree's structure, and counts the
  ;; branches each normal tree reaches; the third root holds windows in lone
  ;; opaque containers, so a rule edit replaces the anchor.
  (with-fixed-random-state
    (let ((counts '())
          (first-failure nil))
      (dolist (roots (list (gen-edit-root) (gen-nested-edit-root)
                           (gen-lone-opaque-edit-root)))
        (for-all ((form roots) (draws (gen-selection-draws)))
          (let ((tree (stamp-ids (normalise (tree-of form)) (counting-minter))))
            (dolist (draw draws)
              (multiple-value-bind (focus anchor end)
                  (selection-from-draw tree draw)
                (when focus
                  (multiple-value-bind (defects taken)
                      (selection-contract-defects tree focus anchor end
                                                  (fourth draw))
                    (dolist (branch taken)
                      (incf (getf counts branch 0)))
                    (when (and defects (null first-failure))
                      (setf first-failure
                            (list (fourth draw) (id-form tree)
                                  (describe-item anchor) (describe-item end)
                                  defects)))
                    (is (null defects) "~S on ~S, anchor ~S end ~S: ~S"
                        (fourth draw) (id-form tree) (describe-item anchor)
                        (describe-item end) defects))))))))
      (is (null first-failure) "first failing draw: ~S" first-failure)
      (dolist (branch '(:anchor-kept :anchor-replaced :unwrap-parent-kept
                        :root-wrap-collapse :group :retained-run-move
                        :joined-run))
        (let ((count (getf counts branch 0)))
          (is (<= 10 count) "the ~S branch was taken only ~D times"
              branch count))))))

;;; Witnesses that the oracle catches rekeying (SL-031 PHASE-05/EX-4)

(defun apply-rule-edit-that-rekeys (edit selection tree focus history)
  "Like APPLY-SELECTION-EDIT for (:RULE R), but the edited container comes back
under a new id no input holds: the scratch change of the EX-4 witnesses."
  (edit-through-selection
   selection tree focus history
   (lambda (container)
     (orrery.model::rebuild-container container
                        :rule (second edit)
                        :id (list :rekeyed (container-id container))))))

(defun rekeying-defects (form edit &key (apply #'apply-rule-edit-that-rekeys))
  "The defects of EDIT on the stamped FORM, whose focus, anchor and end are the
window W, with the token check off: only the oracle's survivor check can fail."
  (let ((*check-no-token* nil))
    (values (selection-contract-defects (stamped form) 'w 'w 'w edit
                                        :apply apply))))

(test a-rule-change-that-rekeys-the-holder-fails-the-selection-contract
  ;; SL-031 PHASE-05/EX-4. The anchor is the window, so the kept-item check
  ;; passes (the item is the window whatever its holder is called) and only
  ;; the survivor check can fail: the holder of (w x), id 2, is not kept.
  (let ((form '(share-h () a (share-v () w x))))
    (is (equal '(1 a (2 w x)) (id-form (stamped form))) "fixture: the holder is 2")
    (is (equal '((:survivor-lost 2))
               (rekeying-defects form '(:rule tabbed)))
        "the rekeyed holder is a survivor lost, and nothing else")
    (is (null (rekeying-defects form '(:rule tabbed)
                                :apply #'apply-selection-edit))
        "control: the real edit keeps the holder's id")))

(test rekeying-a-collapsible-root-fails-the-selection-contract
  ;; SL-031 PHASE-05/EX-4. share-v is transparent, so the one-child root is
  ;; left collapsible but survives as the root. The anchor is the window, so
  ;; only the survivor check can fail on the root's new id.
  (let ((form '(share-h () w)))
    (is (equal '(1 w) (id-form (stamped form))) "fixture: the root is 1")
    (is (equal '((:survivor-lost 1))
               (rekeying-defects form '(:rule share-v)))
        "the rekeyed root is a survivor lost, and nothing else")
    (is (null (rekeying-defects form '(:rule share-v)
                                :apply #'apply-selection-edit))
        "control: the real edit keeps the root's id")))

;;; Contexts: a stepped WM over real windows (SL-010, design § Verification →
;;; Tier 3)
;;;
;;; A step is data: a kind and raw integers. Each takes its windows and contexts
;;; from the WM as it is when the step is taken (modulo), then goes through the
;;; entry point river or a key reaches: the two window events through their
;;; river handlers, every other step through its command in the mailbox batch
;;; of one manage sequence, which a render follows. After each step the fourteen
;;; invariants are checked on an observation, a value, by pure functions. The
;;; steps float, pin and unpin windows, so a run reaches the pinned context and
;;; the floats it has, not the sequence alone (SL-029 PHASE-09).
;;; Which windows are live and which river reported closed is the run's own
;;; record, never the WM's.

(defparameter *context-name-pool* '("a" "b" "c")
  "The names rename and switch steps draw from: few, so a name recurs.")

(defun focused (wm)
  "Two values: the window WM's primary seat's keyboard is on, and the cell it is
in (KEYBOARD-FOCUS). Read, never stored: no step sets a seat's focus directly."
  (keyboard-focus (first (wm-seats wm)) wm))

(defparameter *context-steps*
  '((:open nil)
    (:close nil :live-window)
    (:attach attach-window :window :context)
    (:detach detach-window :window :context)
    (:move move-window :window :context :context)
    (:switch-position switch-context :position)
    (:switch-name switch-context :name)
    (:next next-context)
    (:previous previous-context)
    (:last last-context)
    (:rename rename-context :name-or-nil :any-context)
    (:close-context close-context :any-context)
    (:attach-orphans attach-orphans)
    (:move-to move-to-context :position)
    (:move-to-next move-to-next-context)
    (:move-to-previous move-to-previous-context)
    (:carry-to-next carry-to-next-context)
    (:carry-to-previous carry-to-previous-context)
    (:attach-to-next attach-to-next-context)
    (:attach-to-previous attach-to-previous-context)
    (:focus focus-window :window)
    (:float toggle-floating)
    (:maximise toggle-maximized)
    (:pin pin)
    (:unpin unpin)
    (:pin-attach attach-window :window :pinned)
    (:toggle-pinned-focus toggle-pinned-focus))
  "Each step kind: its command (NIL for river's two window events) and the kind
of each raw integer it carries.")

(defparameter *context-step-weights*
  '((:open . 4) (:close . 2) (:attach . 4) (:detach . 3) (:move . 3)
    (:switch-position . 2) (:switch-name . 2) (:next . 2) (:previous . 2)
    (:last . 2) (:rename . 3) (:close-context . 2) (:attach-orphans . 2)
    (:move-to . 2) (:move-to-next . 1) (:move-to-previous . 1)
    (:attach-to-next . 1) (:attach-to-previous . 1) (:carry-to-next . 1)
    (:carry-to-previous . 1)
    (:focus . 4) (:float . 3) (:maximise . 3) (:pin . 4) (:unpin . 3)
    (:pin-attach . 3) (:toggle-pinned-focus . 3))
  "How often each step kind is drawn, relative to the others.")

(defun random-context-step ()
  "One step as data: a kind and one raw integer per argument it takes."
  (let ((kind (alexandria:random-elt
               (loop for (kind . weight) in *context-step-weights*
                     append (make-list weight :initial-element kind)))))
    (cons kind (loop repeat (length (cddr (assoc kind *context-steps*)))
                     collect (random 1000)))))

(defun gen-context-run ()
  "A generator of (POLICY SEED-NAMES STEPS): the placement policy of the run, the
names of up to two blank contexts it starts with, and one to four window opens
followed by up to forty steps."
  (lambda ()
    (list (random-policy)
          (subseq (alexandria:shuffle (copy-list *context-name-pool*))
                  0 (random-between 0 2))
          (append (loop repeat (random-between 1 4) collect (list :open))
                  (loop repeat (random-between 0 40) collect (random-context-step))))))

;;; The run's record and its resolution of indices

(defstruct (world (:constructor make-world (wm)))
  "A test WM and the run's own record of its windows: those river announced, in
order, and those it reported closed, most recent first."
  (wm nil :read-only t)
  (opened '())
  (closed '()))

(defun world-live (world)
  "The windows river announced and has not reported closed."
  (remove-if (lambda (window) (member window (world-closed world)))
             (world-opened world)))

(defun world-window-pool (world)
  "The windows a step may name: the live ones, then up to two reaped ones, so
that naming a window the WM no longer has is exercised too."
  (append (world-live world)
          (subseq (world-closed world) 0 (min 2 (length (world-closed world))))))

(defun nth-modulo (list index)
  "Two values: the element of LIST at INDEX modulo its length, and whether LIST
had one."
  (if list
      (values (nth (mod index (length list)) list) t)
      (values nil nil)))

(defun resolve-argument (world kind raw)
  "Two values: what the raw integer RAW stands for in WORLD now, by KIND, and
whether it stands for anything (no window, no context)."
  (let ((wm (world-wm world)))
    (ecase kind
      (:window (nth-modulo (world-window-pool world) raw))
      (:live-window (nth-modulo (world-live world) raw))
      (:context (nth-modulo (context-sequence wm) raw))
      ;; the sequence, then the pinned context, which commands naming a context
      ;; must refuse rather than fail on
      (:any-context (nth-modulo (append (context-sequence wm)
                                        (list (pinned-context wm)))
                                raw))
      (:pinned (values (pinned-context wm) t))
      ;; one past the last position names no context: a command's warning
      (:position (values (1+ (mod raw (1+ (length (context-sequence wm))))) t))
      (:name (nth-modulo *context-name-pool* raw))
      (:name-or-nil (nth-modulo (cons nil *context-name-pool*) raw)))))

(defun step-arguments (world kinds raws)
  "Two values: the arguments of a step whose raw integers are RAWS, resolved in
WORLD by KINDS, and whether every one resolved."
  (let ((arguments '()))
    (loop for kind in kinds
          for raw in raws
          do (multiple-value-bind (value found) (resolve-argument world kind raw)
               (unless found
                 (return-from step-arguments (values nil nil)))
               (push value arguments)))
    (values (nreverse arguments) t)))

(defun step-command (world step)
  "The thunk that calls STEP's command with its arguments resolved in WORLD now,
or NIL for a river event or a step that names nothing."
  (destructuring-bind (command &rest kinds) (rest (assoc (first step) *context-steps*))
    (when command
      (multiple-value-bind (arguments found) (step-arguments world kinds (rest step))
        (when found
          (lambda () (apply command arguments)))))))

(defparameter *world-manage-requests*
  (cons '(:close . rwm:river-window-v1-close) *manage-requests*)
  "The requests a step's manage sequence records: the shared ones and a close
request, which no step may cause.")

(defun take-world-step (world step)
  "Take STEP on WORLD's WM: river's window event for an open or a close, then one
manage sequence with the step's command in its mailbox batch, then one render.
Two values: the requests the manage sequence sent and those the render sent."
  (let ((wm (world-wm world))
        (kind (first step)))
    (case kind
      (:open (setf (world-opened world)
                   (append (world-opened world)
                           (list (announce-through-river
                                  wm (make-instance 'rwm:river-window-v1))))))
      (:close (let ((window (resolve-argument world :live-window (second step))))
                (when window
                  (report-closed-through-river wm window)
                  (push window (world-closed world))))))
    (let* ((command (step-command world step))
           (manage (let ((*manage-requests* *world-manage-requests*))
                     (apply #'manage-after-posting wm (and command (list command))))))
      (values manage (rendered wm)))))

;;; Observation: what the invariants and the event counts read of the WM

(defstruct (tier-view (:constructor make-tier-view))
  "One tier of the display after a step, as a value: its CELL and LAYER (:TILED
or :FLOATING), the windows it HELD, the ones a higher tier holds and so COVERS in
its plan, the ones its composed plan drew (VISIBLE), its ZOOMS as ((window .
kind) ...), and FULLSCREEN: the window its own cell's stored plan shows
fullscreen, if any."
  cell layer held covered visible zooms fullscreen)

(defstruct (observation (:constructor make-observation))
  "The WM after a step, as a value. SEQUENCE: its contexts in order; CURRENT; the
BLANK flag, the NAME and the ID of each, in that order; KEPT: the shared context and each
a monitor holds, which may be blank; OCCUPIED: the contexts
holding a window; CELLS: the cell of each context of the sequence; LEAVES: the
TREE's windows of every cell, the pinned one among them, and MEMBERSHIPS: every
window each holds, floats included (CELL-WINDOWS); the
stored HISTORIES of its seats; its ORPHANS; the PRESENTED-CELL and the windows the
tiers' plans MENTION and the VISIBLE ones among them; the TIERS of the display bottom
to top, as TIER-VIEWs, the union of their windows in VISIBLE; the KEYBOARD-WINDOW
and KEYBOARD-CELL of the primary seat; the PINNED-CONTEXT, its PINNED-CELL, the
windows that cell holds (PINNED-WINDOWS) and the windows of its TREE
\(PINNED-TREE)."
  sequence current kept blank names ids occupied cells leaves memberships histories
  orphans presented-cell mentioned visible tiers keyboard-window keyboard-cell
  pinned-context pinned-cell pinned-windows pinned-tree)

(defun tier-observation (tier covered cell-plan)
  "TIER as a value, COVERED the windows its higher tiers hold and CELL-PLAN the
stored plan of its cell."
  (make-tier-view
   :cell (tier-cell tier)
   :layer (tier-layer tier)
   :held (tier-windows tier)
   :covered covered
   :visible (loop for (window . placement) in (plan-windows (tier-plan tier))
                  when (placement-visible-p placement)
                    collect window)
   :zooms (plan-zooms (tier-plan tier))
   :fullscreen (car (find :fullscreen (plan-zooms cell-plan) :key #'cdr))))

(defun observe-contexts (wm)
  "The observation of WM now, after a manage sequence and a render."
  (let* ((sequence (context-sequence wm))
         (cells (wm-cells wm))
         (tiers (wm-tiers wm))
         (views (loop for tier in tiers
                      for above in (covering-windows tiers)
                      collect (tier-observation
                               tier above (cell-plan (tier-cell tier)))))
         (pinned (pinned-context wm))
         (pinned-cell (cell-of wm pinned)))
    (multiple-value-bind (window cell) (focused wm)
      (make-observation
       :sequence sequence
       :current (current-context wm)
       :kept (cons (shared-context wm) (mapcar #'monitor-held-context (wm-monitors wm)))
       :blank (mapcar #'context-blank-p sequence)
       :names (context-names wm)
       :ids (context-ids wm)
       :occupied (remove-duplicates
                  (loop for window in (wm-windows wm)
                        append (window-contexts wm window)))
       ;; the sequence and its cells must agree on how many contexts there are;
       ;; the leaves take every cell, so the pinned one is checked too
       :cells (mapcar (lambda (context) (cell-of wm context)) sequence)
       :leaves (mapcar (lambda (cell) (cons cell (tree-windows (cell-tree cell))))
                       cells)
       :memberships (mapcar (lambda (cell) (cons cell (cell-windows cell))) cells)
       :histories (mapcar #'seat-stored-history (wm-seats wm))
       :orphans (orphans wm)
       :presented-cell (presented-cell wm)
       :mentioned (remove-duplicates
                   (loop for tier in tiers
                         append (mapcar #'car (plan-windows (tier-plan tier)))))
       :visible (remove-duplicates
                 (mapcan (lambda (view) (copy-list (tier-view-visible view)))
                         views))
       :tiers views
       :keyboard-window window
       :keyboard-cell cell
       :pinned-context pinned
       :pinned-cell pinned-cell
       :pinned-windows (cell-windows pinned-cell)
       :pinned-tree (tree-windows (cell-tree pinned-cell))))))

;;; The invariants: each a pure function returning NIL, or a detail naming what
;;; is wrong

(defun placed-p (observation window)
  "True when WINDOW is one a cell of OBSERVATION holds, floating there or a leaf
of its tree: membership, never the tree alone, so a pin reads as placed."
  (some (lambda (entry) (member window (rest entry)))
        (observation-memberships observation)))

(defun harness-defect (requests)
  "0. NIL, or the first recorded error or contained failure of a command that
signalled inside the mailbox (a containment point reports it)."
  (find-if (lambda (request) (member (first request) '(:error :contained)))
           requests))

(defun orphan-defect (observation live step)
  "1. A window of LIVE in no cell and no orphan; or an orphan left after an
attach-orphans STEP."
  (let ((lost (find-if-not (lambda (window)
                             (or (placed-p observation window)
                                 (member window (observation-orphans observation))))
                           live)))
    (cond (lost (list :in-no-cell lost))
          ((and (eq :attach-orphans (first step)) (observation-orphans observation))
           (list :orphans-left (observation-orphans observation))))))

(defun duplicate-leaf-defect (observation)
  "2. A cell holding a window twice."
  (loop for (cell . windows) in (observation-leaves observation)
        unless (= (length windows) (length (remove-duplicates windows)))
          return (list :twice-in-cell cell windows)))

(defun current-defect (observation)
  "3. Not exactly one current context among the sequence, or the sequence and
the cells disagree on how many contexts there are."
  (let ((sequence (observation-sequence observation)))
    (unless (and (= 1 (count (observation-current observation) sequence))
                 (= (length sequence) (length (observation-cells observation))))
      (list :current (count (observation-current observation) sequence)
            :contexts (length sequence) :cells (length (observation-cells observation))))))

(defun sequence-defect (observation)
  "4. The last context not blank, or another blank one that is neither current nor kept."
  (loop for context in (observation-sequence observation)
        for blank in (observation-blank observation)
        for lastp = (eq context (car (last (observation-sequence observation))))
        when (if lastp
                 (not blank)
                 (and blank
                      (not (eq context (observation-current observation)))
                      (not (member context (observation-kept observation)))))
          return (list (if lastp :last-not-blank :blank-in-the-middle)
                       (observation-blank observation))))

(defun history-defect (observation)
  "5. A history entry naming a cell no context has, or a window that cell does
not hold (as a leaf or a float)."
  (loop for history in (observation-histories observation)
        do (loop for entry in history
                 for held = (assoc (occurrence-cell entry)
                                   (observation-memberships observation) :test #'eq)
                 unless (and held (member (occurrence-window entry) (rest held)))
                   do (return-from history-defect
                        (list :entry-names-no-leaf (occurrence-window entry))))))

(defun duplicates (items)
  "The items of ITEMS that occur twice or more, once each, nil excluded."
  (remove-duplicates
   (remove-if (lambda (item)
                (or (null item) (= 1 (count item items :test #'equal))))
              items)
   :test #'equal))

(defun identity-defect (observation)
  "6. A name two contexts have, or an id two have."
  (let ((names (duplicates (observation-names observation)))
        (ids (duplicates (observation-ids observation))))
    (when (or names ids)
      (list :names names :ids ids))))

(defun closure-defect (requests closed)
  "7. A close or destroy request in REQUESTS for a window not in CLOSED, the
windows river reported closed."
  (loop for (kind argument) in requests
        for key = (case kind
                    ((:close :destroy-window) #'window-proxy)
                    (:destroy-node #'orrery.wm::window-node))
        when (and key (not (find argument closed :key key)))
          return (list kind argument)))

(defun render-defect (observation live requests)
  "8. A window sent show that no tier of the display makes visible, a visible one
not sent show, a window sent both, or a live window no tier makes visible and not
sent hide."
  (let ((shown (mapcar #'second (calls-named :show requests)))
        (hidden (mapcar #'second (calls-named :hide requests)))
        (visible (mapcar #'window-proxy (observation-visible observation))))
    (cond ((set-exclusive-or shown visible)
           (list :shown shown :visible visible))
          ((intersection shown hidden)
           (list :shown-and-hidden (intersection shown hidden)))
          ((find-if-not (lambda (window)
                          (or (member (window-proxy window) visible)
                              (member (window-proxy window) hidden)))
                        live)
           (list :not-hidden hidden :visible visible)))))

(defun proposal-defect (requests)
  "9. A window proxy the manage sequence proposed dimensions for twice: 'each
window is proposed a size at most once per pass'."
  (let ((twice (duplicates (mapcar #'second
                                   (calls-named :propose-dimensions requests)))))
    (when twice
      (list :proposed-twice (first twice)))))

(defun tiers-showing (observation window)
  "How many tiers of OBSERVATION draw WINDOW."
  (count-if (lambda (view) (member window (tier-view-visible view)))
            (observation-tiers observation)))

(defun show-defect (observation live render)
  "10. A live window two tiers draw, or one that no tier draws and the render
does not hide: 'each live window is either shown by one tier or hidden'. With 8,
the hides and shows are pinned down."
  (let ((hidden (mapcar #'second (calls-named :hide render))))
    (let ((twice (find-if (lambda (window) (< 1 (tiers-showing observation window)))
                          live))
          (unshown (find-if-not (lambda (window)
                                  (or (plusp (tiers-showing observation window))
                                      (member (window-proxy window) hidden)))
                                live)))
      (cond (twice (list :drawn-by-two-tiers twice))
            (unshown (list :neither-drawn-nor-hidden unshown))))))

(defun tier-hiding-p (view window)
  "True when VIEW, a tier, may leave WINDOW of its own undrawn: another window of
its plan is zoomed (its layer's zoom hides the rest of the layer), or its cell's
plan shows another window fullscreen (which hides the whole cell)."
  (let ((fullscreen (tier-view-fullscreen view)))
    (or (find-if (lambda (zoom) (not (eq window (car zoom)))) (tier-view-zooms view))
        (and fullscreen (not (eq window fullscreen))))))

(defun undrawn-defect (observation)
  "11, state. A window a tier holds, and no higher tier covers, that the tier
does not draw while nothing of its layer or its cell is zoomed over it: 'a
maximised tile never hides a window of a higher tier, and a maximised float
never hides a tile'. The design's table (design.md:310-314): fullscreen hides
the rest of ITS cell only, and maximised hides the other windows of its layer
only, so a zoom in another layer or another cell never justifies a hide."
  (loop for view in (observation-tiers observation)
        do (loop for window in (tier-view-held view)
                 unless (or (member window (tier-view-covered view))
                            (member window (tier-view-visible view))
                            (tier-hiding-p view window))
                   do (return-from undrawn-defect
                        (list :undrawn-without-a-zoom
                              (tier-view-cell view)
                              (tier-view-layer view)
                              window)))))

(defun maximised-a-float-p (before after)
  "True when AFTER shows maximised a window a floats tier holds that BEFORE did
not, so STEP was a maximise that reached a float."
  (let ((maximised-before
          (loop for view in (observation-tiers before)
                when (eq :floating (tier-view-layer view))
                  append (loop for (window . kind) in (tier-view-zooms view)
                               when (eq :maximized kind) collect window))))
    (some (lambda (view)
            (and (eq :floating (tier-view-layer view))
                 (some (lambda (zoom)
                         (and (eq :maximized (cdr zoom))
                              (not (member (car zoom) maximised-before))))
                       (tier-view-zooms view))))
          (observation-tiers after))))

(defun tile-lost-defect (before after step)
  "11, transition. A :maximise STEP that maximised a float turned a tile the
display drew before into one it does not draw after."
  (when (and (eq :maximise (first step)) (maximised-a-float-p before after))
    (labels ((tiles (observation)
               (loop for view in (observation-tiers observation)
                     when (eq :tiled (tier-view-layer view))
                       append (tier-view-visible view))))
      (let ((lost (set-difference (tiles before) (tiles after))))
        (when lost
          (list :tile-hidden-by-a-maximised-float (first lost)))))))

(defun zoom-defect (before after step)
  "11. 'A maximised tile never hides a window of a higher tier, and a maximised
float never hides a tile': UNDRAWN-DEFECT after STEP, then TILE-LOST-DEFECT,
which needs what BEFORE drew."
  (or (undrawn-defect after) (tile-lost-defect before after step)))

(defun keyboard-defect (observation)
  "12. 'The primary seat's keyboard is on a window its tier's plan shows, unless
evaluating that tier failed': a keyboard window W in cell C is drawn by a tier
whose cell is C. A failed evaluation is a contained failure, which invariant 0
reports, and is not this check's to name."
  (let ((window (observation-keyboard-window observation))
        (cell (observation-keyboard-cell observation)))
    (when (and window
               (notany (lambda (view)
                         (and (eq cell (tier-view-cell view))
                              (member window (tier-view-visible view))))
                       (observation-tiers observation)))
      (list :keyboard-on-an-undrawn-window window cell))))

(defun pinned-sequence-defect (observation)
  "13. 'The pinned context is never in the sequence': neither the context nor
its cell is one the sequence has."
  (let ((pinned (observation-pinned-context observation))
        (cell (observation-pinned-cell observation)))
    (cond ((member pinned (observation-sequence observation) :test #'eq)
           (list :pinned-in-sequence pinned))
          ((member cell (observation-cells observation) :test #'eq)
           (list :pinned-cell-in-sequence cell)))))

(defun pinned-tree-defect (observation)
  "14. 'No step writes a window into the pinned cell's tree': it holds none
unless restore put one there, which only a restore test does."
  (when (observation-pinned-tree observation)
    (list :pinned-tree (observation-pinned-tree observation))))

(defun first-defect (before after world step manage render)
  "NIL, or (NUMBER DETAIL) of the first invariant broken after STEP: 0 is the
harness check, 1 to 14 the design's. BEFORE is the observation the step started
from, which the zoom invariant needs."
  (let ((live (world-live world)))
    (loop for (number defect)
            in (list (list 0 (harness-defect (append manage render)))
                     (list 1 (orphan-defect after live step))
                     (list 2 (duplicate-leaf-defect after))
                     (list 3 (current-defect after))
                     (list 4 (sequence-defect after))
                     (list 5 (history-defect after))
                     (list 6 (identity-defect after))
                     (list 7 (closure-defect (append manage render) (world-closed world)))
                     (list 8 (render-defect after live render))
                     (list 9 (proposal-defect manage))
                     (list 10 (show-defect after live render))
                     (list 11 (zoom-defect before after step))
                     (list 12 (keyboard-defect after))
                     (list 13 (pinned-sequence-defect after))
                     (list 14 (pinned-tree-defect after)))
          when defect return (list number defect))))

;;; Events: what a step reached, so that a pass is not a vacuous one

(defun history-size (observation)
  (reduce #'+ (observation-histories observation) :key #'length))

(defun step-events (before after step manage render live)
  "The keywords of what happened in STEP, taken from the observations BEFORE and
AFTER, the requests MANAGE and RENDER sent and the LIVE windows."
  (let* ((kind (first step))
         (hidden (mapcar #'second (calls-named :hide render)))
         (windows-held (mapcar #'rest (observation-leaves after)))
         (proposed (mapcar #'second (calls-named :propose-dimensions manage)))
         (pinned-cell (observation-pinned-cell after)))
    (loop for (event happened)
            in `((:orphan-steps ,(observation-orphans after))
                 (:orphans-attached ,(and (eq :attach-orphans kind)
                                          (observation-orphans before)
                                          (null (observation-orphans after))))
                 (:removals-orphaning ,(and (eq :close-context kind)
                                            (> (length (observation-orphans after))
                                               (length (observation-orphans before)))))
                 (:shared-window ,(some (lambda (window)
                                          (< 1 (count-if (lambda (held) (member window held))
                                                         windows-held)))
                                        live))
                 (:switches ,(and (member kind '(:switch-position :switch-name
                                                 :next :previous :last))
                                  (not (eq (observation-current before)
                                           (observation-current after)))))
                 (:blank-current ,(loop for context in (observation-sequence after)
                                        for blank in (observation-blank after)
                                        thereis (and blank
                                                     (eq context (observation-current after))
                                                     (not (eq context (car (last (observation-sequence after))))))))
                 (:collections ,(and (not (eq :close-context kind))
                                     (< (length (observation-sequence after))
                                        (length (observation-sequence before)))))
                 ;; a named context this step emptied is kept
                 (:named-empty-kept ,(loop for context in (observation-sequence after)
                                           for name in (observation-names after)
                                           thereis (and name
                                                        (member context (observation-occupied before))
                                                        (not (member context (observation-occupied after))))))
                 (:hidden-history ,(some (lambda (history)
                                           (some (lambda (entry)
                                                   (not (eq (occurrence-cell entry)
                                                            (observation-presented-cell after))))
                                                 history))
                                         (observation-histories after)))
                 (:detaches-with-history ,(and (eq :detach kind)
                                               (< (history-size after) (history-size before))))
                 (:two-names ,(and (eq :rename kind)
                                   (< 1 (count-if #'identity (observation-names after)))))
                 (:refused-names ,(some (lambda (request)
                                          (and (eq :warning (first request))
                                               (search "already the name" (second request))))
                                        manage))
                 (:destroys ,(calls-named :destroy-window manage))
                 (:shows ,(calls-named :show render))
                 (:hides-outside-plan
                  ,(some (lambda (window)
                           (and (not (member window (observation-mentioned after)))
                                (member (window-proxy window) hidden)))
                         live))
                 ;; the pinned context, and what a step did with it (SL-029)
                 (:pins ,(set-difference (observation-pinned-windows after)
                                         (observation-pinned-windows before)))
                 (:unpins ,(set-difference (observation-pinned-windows before)
                                           (observation-pinned-windows after)))
                 ;; a cell floating a window it tiled before
                 (:floats
                  ,(loop for (cell . held) in (observation-memberships after)
                         for tiled-before = (rest (assoc cell (observation-leaves before)))
                         for tiled-after = (rest (assoc cell (observation-leaves after)))
                         thereis (find-if (lambda (window)
                                            (and (member window tiled-before)
                                                 (not (member window tiled-after))))
                                          held)))
                 ;; a pin that tiles in the presented cell too, and was sized once
                 (:both-placements
                  ,(loop for window in (observation-pinned-windows after)
                         when (and (member window
                                           (rest (assoc (observation-presented-cell after)
                                                        (observation-leaves after))))
                                   (= 1 (count (window-proxy window) proposed)))
                           return window))
                 (:pin-keyboard ,(and (observation-keyboard-window after)
                                      (eq (observation-keyboard-cell after) pinned-cell)))
                 ;; the keyboard lost while a live window exists (the switch to
                 ;; an empty context)
                 (:no-owned-focus
                  ,(and live
                        (observation-keyboard-window before)
                        (null (observation-keyboard-window after))))
                 (:maximised-tile-with-pin
                  ,(loop for tail on (observation-tiers after)
                         for view = (first tail)
                         thereis (and (eq :tiled (tier-view-layer view))
                                      (some (lambda (zoom)
                                              (eq :maximized (cdr zoom)))
                                            (tier-view-zooms view))
                                      (some (lambda (higher)
                                              (and (eq (tier-view-cell higher)
                                                       pinned-cell)
                                                   (eq :floating
                                                       (tier-view-layer higher))
                                                   (tier-view-visible higher)))
                                            (rest tail)))))
                 (:maximised-float
                  ,(some (lambda (view)
                           (and (eq :floating (tier-view-layer view))
                                (some (lambda (zoom) (eq :maximized (cdr zoom)))
                                      (tier-view-zooms view))))
                         (observation-tiers after)))
                 ;; a command that named the pinned context and refused
                 (:pinned-refused
                  ,(some (lambda (request)
                           (and (eq :warning (first request))
                                (let ((text (second request)))
                                  (or (search "only in the pinned context" text)
                                      (search "outside the sequence" text)))))
                         manage)))
          when happened collect event)))

(defparameter *required-context-events*
  '(:orphan-steps :orphans-attached :removals-orphaning :shared-window :switches
    :blank-current :collections :named-empty-kept :hidden-history
    :detaches-with-history :two-names :refused-names :destroys :shows
    :hides-outside-plan
    :pins :unpins :floats :both-placements :pin-keyboard :no-owned-focus
    :maximised-tile-with-pin :maximised-float :pinned-refused)
  "The events every invariant's property run must reach, at least once.")

;;; The run

(defun run-world (trial)
  "Run TRIAL, (POLICY SEED-NAMES STEPS), on a new test WM with a seat and an
output. Two values: NIL, or ((NUMBER DETAIL) STEPS-TAKEN) for the first defect,
and the events the steps reached."
  (destructuring-bind (policy seed-names steps) trial
    (let* ((*new-window-policy* policy)
           (wm (make-test-wm :area '(0 0 100 50)
                             :contexts (mapcar (lambda (name) (list :name name))
                                               seed-names)))
           (world (make-world wm))
           (taken '())
           (events '()))
      (dolist (step steps (values nil events))
        (let ((before (observe-contexts wm)))
          (multiple-value-bind (manage render) (take-world-step world step)
            (push step taken)
            (let* ((after (observe-contexts wm))
                   (defect (first-defect before after world step manage render)))
              (when defect
                (return (values (list defect (reverse taken)) events)))
              (setf events (append (step-events before after step manage render
                                                (world-live world))
                                   events)))))))))

(defun run-context-trials ()
  "Run *PROPERTY-TRIALS* random runs. Two values: NIL, or (TRIAL DEFECT) for the
first run that broke an invariant, and a hash table of how many steps reached
each event."
  (let ((totals (make-hash-table))
        ;; a style that casts no float shadow: a float's shadow would need a
        ;; buffer the in-memory WM has no compositor to make
        (*style* (test-style)))
    (with-test-root ((test-keymap))
      (with-fixed-random-state
        (let ((generate (gen-context-run)))
          (loop repeat *property-trials*
                for trial = (funcall generate)
                do (multiple-value-bind (defect events) (run-world trial)
                     (when defect
                       (return-from run-context-trials
                         (values (list trial defect) totals)))
                     (dolist (event events)
                       (incf (gethash event totals 0))))))))
    (values nil totals)))

(test the-context-invariants-hold-after-every-step
  (multiple-value-bind (failure totals) (run-context-trials)
    (is (null failure) "a run broke an invariant: ~S" failure)
    (dolist (event *required-context-events*)
      (is (plusp (gethash event totals 0)) "no step reached ~S" event))))

;;; The checkers on hand-built observations: each rejects a bad one

(defun a-tier-observation (&key (cell :cell1) (layer :tiled)
                               (held '(:a)) (covered '()) (visible '(:a))
                               (zooms '()) fullscreen)
  "A TIER-VIEW built by hand, for the tests of the invariants that read the
display: its CELL and LAYER, the windows it HELD and a higher tier's COVERED,
the ones its plan drew (VISIBLE), its ZOOMS and its FULLSCREEN subject."
  (make-tier-view :cell cell :layer layer :held held :covered covered
                  :visible visible :zooms zooms :fullscreen fullscreen))

(defun context-observation (&rest overrides)
  "An observation of two contexts, the first current and holding a, the last
blank, that satisfies every invariant, with OVERRIDES in place of its slots."
  (apply #'make-observation
         (append overrides
                 (list :sequence '(:c1 :c2) :current :c1 :blank '(nil t)
                       :names '(nil nil) :ids '(1 2) :occupied '(:c1)
                       :cells '(:cell1 :cell2)
                       :leaves '((:cell1 :a) (:cell2))
                       :memberships '((:cell1 :a) (:cell2))
                       :histories (list (list (occurrence :cell1 :a)))
                       :orphans '() :mentioned '(:a) :visible '(:a)
                       :tiers (list (a-tier-observation))
                       :keyboard-window :a :keyboard-cell :cell1
                       :pinned-context :pinned :pinned-cell :pinned-cell
                       :pinned-windows '() :pinned-tree '()))))

(test the-checkers-accept-a-good-observation
  (let ((good (context-observation))
        (a (make-window :pa :na)))
    (is (null (orphan-defect good '(:a) '(:open))))
    (is (null (duplicate-leaf-defect good)))
    (is (null (current-defect good)))
    (is (null (sequence-defect good)))
    (is (null (history-defect good)))
    (is (null (identity-defect good)))
    (is (null (proposal-defect '((:propose-dimensions :pa 10 10)))))
    (is (null (show-defect (context-observation
                            :tiers (list (a-tier-observation :held (list a)
                                                             :visible (list a))))
                           (list a) '((:show :pa)))))
    (is (null (zoom-defect good good '(:open))))
    (is (null (keyboard-defect good)))
    (is (null (pinned-sequence-defect good)))
    (is (null (pinned-tree-defect good)))))

(test invariant-1-sees-a-window-in-no-cell-and-an-orphan-left-by-attach-orphans
  (is (orphan-defect (context-observation) '(:a :b) '(:open)))
  (is (null (orphan-defect (context-observation :orphans '(:b)) '(:a :b) '(:open))))
  (is (orphan-defect (context-observation :orphans '(:b)) '(:a :b) '(:attach-orphans))))

(test invariant-2-sees-a-window-twice-in-a-cell
  (is (duplicate-leaf-defect (context-observation :leaves '((:cell1 :a :a) (:cell2))))))

(test invariant-3-sees-no-current-context-and-a-sequence-that-disagrees-with-the-cells
  (is (current-defect (context-observation :current :elsewhere)))
  (is (current-defect (context-observation :cells '(:cell1)))))

(test invariant-4-sees-a-blank-middle-context-and-a-last-one-that-is-not-blank
  (is (sequence-defect (context-observation :sequence '(:c1 :c2 :c3) :blank '(nil t t))))
  (is (null (sequence-defect (context-observation :sequence '(:c1 :c2 :c3)
                                                  :current :c2 :blank '(nil t t)))))
  (is (null (sequence-defect (context-observation :sequence '(:c1 :c2 :c3) :kept '(:c2)
                                                  :blank '(nil t t)))))
  (is (sequence-defect (context-observation :blank '(nil nil)))))

(test invariant-5-sees-an-entry-for-a-cell-no-context-has-and-one-for-a-window-not-in-it
  (is (history-defect (context-observation
                       :histories (list (list (occurrence :gone :a))))))
  (is (history-defect (context-observation
                       :histories (list (list (occurrence :cell2 :a)))))))

(test invariant-6-sees-a-name-two-contexts-have-and-an-id-two-have
  (is (identity-defect (context-observation :names '("a" "a"))))
  (is (null (identity-defect (context-observation :names '("a" nil)))))
  (is (identity-defect (context-observation :ids '(1 1)))))

(test invariant-7-sees-a-destroy-or-close-for-a-window-river-did-not-close
  (let ((closed (make-window :p1 :n1))
        (open (make-window :p2 :n2)))
    (is (null (closure-defect '((:destroy-window :p1) (:destroy-node :n1)) (list closed))))
    (is (closure-defect '((:destroy-window :p2)) (list closed)))
    (is (closure-defect '((:destroy-node :n2)) (list closed)))
    (is (closure-defect '((:close :p2)) (list closed)))
    (is (null (closure-defect '((:close :p2)) (list closed open))))))

(test invariant-8-sees-a-wrong-show-and-a-missing-hide
  (let* ((a (make-window :pa :na))
         (b (make-window :pb :nb))
         (observation (context-observation :visible (list a))))
    (is (null (render-defect observation (list a b) '((:show :pa) (:hide :pb)))))
    (is (render-defect observation (list a b) '((:show :pa) (:show :pb))))
    (is (render-defect observation (list a b) '((:hide :pb))))
    (is (render-defect observation (list a b) '((:show :pa) (:hide :pa) (:hide :pb))))
    (is (render-defect observation (list a b) '((:show :pa))))))

(test the-harness-check-sees-an-error-and-a-failed-command
  (is (harness-defect '((:error "boom"))))
  (is (harness-defect '((:contained "a step" simple-error))))
  (is (null (harness-defect '((:warning "orrery: a refusal") (:show :p))))))

(test invariant-9-sees-a-window-proposed-dimensions-twice
  (is (null (proposal-defect '((:propose-dimensions :pa 10 10)
                               (:propose-dimensions :pb 10 10)))))
  (is (proposal-defect '((:propose-dimensions :pa 10 10)
                         (:propose-dimensions :pa 20 20)))))

(defun window-observation (window &rest overrides)
  "CONTEXT-OBSERVATION drawing WINDOW in the tiles tier of :CELL1, which the
keyboard is on, for the invariants that compare a request's proxy."
  (apply #'context-observation
         (append overrides
                 (list :tiers (list (a-tier-observation :held (list window)
                                                        :visible (list window)))
                       :keyboard-window window))))

(test invariant-10-sees-a-window-two-tiers-draw-and-one-neither-drawn-nor-hidden
  (let* ((a (make-window :pa :na))
         (good (window-observation a))
         (twice (window-observation a :tiers (list (a-tier-observation :held (list a) :visible (list a))
                                                   (a-tier-observation :cell :cell2
                                                                       :layer :floating
                                                                       :held (list a)
                                                                       :visible (list a))))))
    (is (null (show-defect good (list a) '((:show :pa)))))
    (is (null (show-defect good (list a) '((:hide :pa)))))
    (is (show-defect twice (list a) '((:show :pa))))
    (is (show-defect (context-observation :tiers '()) (list a) '()))
    (is (null (show-defect (context-observation :tiers '()) (list a)
                           '((:hide :pa)))))))

(test invariant-11-sees-a-window-no-zoom-hides-and-a-maximise-that-hides-a-tile
  (flet ((floats (&key held visible zooms fullscreen)
           (a-tier-observation :layer :floating :held held :visible visible
                               :zooms zooms :fullscreen fullscreen)))
    ;; a float no tier's zoom hides
    (is (undrawn-defect (context-observation
                         :tiers (list (floats :held '(:a :b))))))
    ;; a maximised float hides the rest of its layer
    (is (null (undrawn-defect (context-observation
                               :tiers (list (floats :held '(:a :b) :visible '(:a)
                                                    :zooms '((:a . :maximized))))))))
    ;; fullscreen hides the rest of its cell, floats included
    (is (null (undrawn-defect (context-observation
                               :tiers (list (a-tier-observation :held '(:a)
                                                                :visible '(:a))
                                            (floats :held '(:b) :visible '()
                                                    :fullscreen :a))))))
    ;; a maximised tile hides no float
    (is (undrawn-defect (context-observation
                         :tiers (list (a-tier-observation :held '(:a) :visible '(:a)
                                                          :zooms '((:a . :maximized)))
                                      (floats :held '(:b) :visible '())))))
    ;; the transition: a maximise that maximised a float left a tile undrawn
    (let ((before (context-observation
                   :tiers (list (a-tier-observation :held '(:a) :visible '(:a))
                                (floats :held '(:b) :visible '(:b)))))
          (after (context-observation
                  :tiers (list (a-tier-observation :held '(:a) :visible '())
                               (floats :held '(:b) :visible '(:b)
                                       :zooms '((:b . :maximized)))))))
      (is (tile-lost-defect before after '(:maximise)))
      (is (null (tile-lost-defect before after '(:open))))
      (is (zoom-defect before after '(:maximise))))))

(test invariant-12-sees-the-keyboard-on-a-window-its-tiers-do-not-draw
  (is (null (keyboard-defect (context-observation))))
  (is (keyboard-defect (context-observation :keyboard-window :b)))
  (is (keyboard-defect (context-observation :keyboard-cell :cell2)))
  (is (null (keyboard-defect (context-observation :keyboard-window nil)))))

(test invariant-13-sees-the-pinned-context-in-the-sequence
  (is (null (pinned-sequence-defect (context-observation))))
  (is (pinned-sequence-defect (context-observation :pinned-context :c1)))
  (is (pinned-sequence-defect (context-observation :pinned-cell :cell1))))

(test invariant-14-sees-a-window-in-the-pinned-cells-tree
  (is (null (pinned-tree-defect (context-observation))))
  (is (pinned-tree-defect (context-observation :pinned-tree '(:a)))))

;;; The camera follows the recent tile (SL-020)

(defun gen-strip-area ()
  "A generator of areas wide enough that every run-h column, whatever the style,
keeps a window of positive width: integer or eighth-fraction x and y, a width
of 1500 to 2500 and a height of 400 to 1000."
  (lambda ()
    (rect (random-coordinate -200 200) (random-coordinate -200 200)
          (random-between 1500 2500) (random-between 400 1000))))

(defun gen-previous-camera ()
  "A generator of cameras: the origin half the time, so that a first column sits
a gap and a ring inside the viewport's edge, else a slide of -5000 to 5000."
  (lambda ()
    (camera-at (if (chance-p 2) 0 (random-between -5000 5000)))))

(defun within-p (rect start end)
  "True when RECT lies wholly within START and END, whole pixels on the x axis."
  (and (<= start (rect-x rect)) (<= (+ (rect-x rect) (rect-width rect)) end)))

(defparameter *followed-run-h* '(:width 1/2 :margin 32)
  "The run-h defaults the camera test runs under.")

(defun column-widths (form)
  "The width each column of FORM, a run-h literal, states, before any cap: its
own, else the root's :width, else *FOLLOWED-RUN-H*'s. The second value lists its
own widths, nil for a column without one."
  (let ((own (loop for child in (cddr form)
                   collect (and (weighted-form-p child) (third child))))
        (width (getf (second form) :width (getf *followed-run-h* :width))))
    (values (substitute width nil own) own)))

(defun strip-end (form viewport)
  "The right edge of the strip FORM, a run-h literal, in VIEWPORT: the viewport's
left edge, then each column's width, 2 at most, times the viewport's width."
  (+ (rect-x viewport)
     (* (rect-width viewport)
        (loop for width in (column-widths form) sum (min 2 width)))))

(test the-camera-shows-the-recent-tile-and-keeps-still-when-it-is-in-view
  ;; MOVED counts the trials whose camera changed, STILL those whose recent tile
  ;; was in view already, WIDE those whose recent window has a width, CAPPED
  ;; those with a column stating more than 2, MIXED those with columns both with
  ;; and without a width of their own, and AT-HIGH those that stop at the far end
  ;; of a strip that does not fit; each is asserted positive, or its clause is
  ;; vacuous
  (with-defaults-of ('run-h *followed-run-h*)
    (let ((moved 0) (still 0) (wide 0) (capped 0) (mixed 0) (at-high 0))
      (with-fixed-random-state
        (for-all ((form (gen-tree-literal :root-rule 'run-h :allow-empty nil))
                  (area (gen-strip-area))
                  (style (gen-style))
                  (previous (gen-previous-camera)))
          (let* ((tree (stamped form))
                 (leader (alexandria:random-elt (tree-windows tree)))
                 (history (cons leader (remove leader (funcall (gen-history)))))
                 (canvas (evaluate tree area history style))
                 (tile (placement-rect (plan-placement canvas leader)))
                 (viewport (padded-area area style))
                 (start (ceiling (rect-x viewport)))
                 (end (floor (+ (rect-x viewport) (rect-width viewport))))
                 (strip-end (strip-end form viewport))
                 ;; bounds rounded outward (CAMERA-WITHIN)
                 (low (floor (- (rect-x viewport) start)))
                 (high (max low (ceiling (- strip-end end))))
                 (shown (show-camera canvas previous))
                 (camera (plan-camera shown))
                 (seen (placement-rect (plan-placement shown leader))))
            (multiple-value-bind (widths own) (column-widths form)
              (when (some (lambda (width) (> width 2)) widths)
                (incf capped))
              (when (and (member nil own) (some #'identity own))
                (incf mixed)))
            (when (and (> high low) (= high (camera-slide camera)))
              (incf at-high))
            (unless (equalp previous camera)
              (incf moved))
            ;; the tile is moved by the camera the plan records
            (is (equal (rect-form (camera-rect camera tile)) (rect-form seen))
                "~S in ~S: the tile is not moved by the recorded camera" form area)
            ;; 1. in view, or at the left edge when wider than the viewport. A window
            ;; with no width, its tile no wider than its insets, may lie past the
            ;; strip's end, where the camera stops
            (when (plusp (rect-width seen))
              (incf wide))
            (is (or (zerop (rect-width seen))
                    (within-p seen start end)
                    (and (> (rect-width seen) (- end start))
                         (= start (rect-x seen))))
                "~S in ~S, history ~S: the tile ~S is out of view ~D..~D"
                form area history (rect-form seen) start end)
            ;; 2. still when it was in view already, from a camera in bounds
            (when (and (within-p (camera-rect previous tile) start end)
                       (<= low (camera-slide previous) high))
              (incf still)
              (is (equalp previous camera)
                  "~S in ~S, history ~S: a tile in view moved the camera"
                  form area history))
            ;; 4. never past the strip's ends: a strip that fits is still at 0
            (is (<= low (camera-slide camera) high)
                "~S in ~S, history ~S: camera ~D outside ~D..~D"
                form area history (camera-slide camera) low high)
            ;; 3. idempotent
            (is (equalp camera (plan-camera (show-camera canvas camera)))
                "~S in ~S, history ~S: following again moved the camera"
                form area history))))
      (is (plusp moved) "~D trials moved the camera" moved)
      (is (plusp still) "~D trials began with the tile in view" still)
      (is (plusp wide) "~D trials had a recent window with a width" wide)
      (is (plusp capped) "~D trials had a column stating more than 2" capped)
      (is (plusp mixed) "~D trials mixed columns with and without a width" mixed)
      (is (plusp at-high) "~D trials stopped at the far end" at-high))))

;;; A camera keeps the tab group one tile (SL-024, EX-5): the switch inside it
;;; moves neither the camera nor a size, and a zoom of it publishes no bar. Both
;;; are DEC-034's size-stability, which overlay and tabbed keep: a hidden-tab has
;;; the visible tab's extent while the camera and a zoom change.

(defun extent-of (plan window)
  "The (width height) PLAN gives the window WINDOW."
  (let ((rect (placement-rect (plan-placement plan window))))
    (list (rect-width rect) (rect-height rect))))

(test a-tab-switch-under-a-camera-proposes-no-new-size
  ;; the group's tile is wide enough that the camera follows it (329 left, see
  ;; *STRIP*), and c and d hold that one tile: switching between them moves
  ;; neither the camera nor a window's size, and the hidden tab keeps the
  ;; visible tab's extent
  (let* ((c-plan (show-camera (strip-plan *strip* '(c d)) (camera-at 0)))
         (d-plan (show-camera (strip-plan *strip* '(d c)) (camera-at 0))))
    (is (equalp (camera-at 329) (plan-camera c-plan))
        "fixture: the camera did not follow the group's tile")
    (is (equalp (plan-camera c-plan) (plan-camera d-plan))
        "the tab switch moved the camera")
    (is (equal (arrange-operations c-plan) (arrange-operations d-plan))
        "the tab switch proposed a new size")
    (dolist (plan (list c-plan d-plan))
      (is (equal (extent-of plan 'c) (extent-of plan 'd))
          "the hidden tab changed extent"))))

(test a-zoom-of-a-tab-group-publishes-no-bar
  ;; a fullscreen zoom publishes no bar and keeps the camera the strip plan
  ;; had: a group whose tab row is its only bar asks for no maximised title,
  ;; because its children are windows the bar already covers
  (let* ((camera-plan
          (show-camera (marked-plan *strip* '((c :fullscreen :on))
                                    :area *strip-area* :history '(c d)
                                    :style (strip-style))
                       (camera-at 0)))
         (zoomed (show-in-output camera-plan)))
    (is (plusp (length (plan-bars camera-plan)))
        "fixture: the strip plan draws the tab row")
    (is (equalp (plan-camera camera-plan) (plan-camera zoomed))
        "the zoom dropped the camera")
    (is (null (plan-bars zoomed)))
    (is (null (bar-keys zoomed)))))

(defun bars-hold-border-p (form width)
  "Whether every tab bar FORM gives a height of its own is hidden or at least as
high as a border WIDTH wide; a lower one cannot hold the line it shares."
  (loop for (key value) on (alexandria:flatten form)
        never (and (eq :bar-height key) (< 0 value width))))

(test bordered-clients-lie-clear-of-bars-and-of-each-other
  ;; boxes that share a border overlap by it, but no shown client reaches
  ;; another or a bar, and no reserve is refused
  (with-fixed-random-state
    (let ((checked 0))
      (for-all ((form (gen-tree-literal :rules '(share-h share-v tabbed accordion)
                                        :allow-empty nil))
                (area (gen-area))
                (border (gen-one-element
                         '(:width 1 :focused #xff0000ff :unfocused #x00ff00ff)
                         '(:width 4 :focused #xff0000ff :unfocused #x00ff00ff))
                        (bars-hold-border-p form (getf border :width))))
        (dolist (keys (list '(:inner-gap 0) '(:inner-gap 7)
                            (list :inner-gap 0 :title-bars t)
                            (list :inner-gap 0 :outer-border border)
                            (list :inner-gap 0 :container-border 2)
                            (list :inner-gap 7 :container-border 2)
                            (list :inner-gap 7 :nested-gap 0)
                            (list :inner-gap 7 :nested-gap 3
                                  :container-border 2)))
          (let* ((style (apply #'test-style :bar-height 20 :inner-border border
                               :bar-border #x888888ff keys))
                 (plan (evaluated-plan form :area area :style style))
                 (bars (mapcar #'placed-bar-box (placed-bars plan)))
                 (clients (loop for (nil . placed) in (plan-windows plan)
                                when (placement-visible-p placed)
                                  collect (rect-form (placement-rect placed)))))
            (incf checked (length clients))
            (is (null (loop for (client . rest) on clients
                            when (some (lambda (box)
                                         (orrery.model::box-overlap client box))
                                       (append rest bars))
                              collect client))
                "~S in ~S under ~S, ~S" form area border keys))))
      (is (plusp checked)))))

;;; A minimised child, marked at random in a tree literal (SL-036)

(defun mark-some-children-minimised (form)
  "FORM, a tree literal, with a random third of its children marked :minimised,
containers too."
  (labels ((container (form)
             (destructuring-bind (rule params &rest children) form
               (list* rule params (mapcar #'child children))))
           (child (form)
             (let* ((weighted (weighted-form-p form))
                    (item (if weighted (first form) form))
                    (item (if (consp item) (container item) item))
                    (marked (if (chance-p 3) (list :minimised item) item)))
               (if weighted (cons marked (rest form)) marked))))
    (container form)))

(defun rect-span (rule rect)
  "RECT along RULE's axis, as (START SIZE), then across it, as (START SIZE)."
  (destructuring-bind (x y width height) (rect-form rect)
    (ecase (rule-axis rule)
      (:horizontal (list (list x width) (list y height)))
      (:vertical (list (list y height) (list x width))))))

(defun placements-defect (rule children params rect placements)
  "What is wrong with PLACEMENTS, those RULE, called with PARAMS, gives CHILDREN
in RECT, or nil: each starts where the one before ends and is as wide across as
RECT; a minimised child of any rule but accordion takes its BAR-EXTENT, an open
one some space; and while any is open they end where RECT does, or a run where
its RUN-EXTENT does."
  (destructuring-bind ((position extent) across) (rect-span rule rect)
    (or (loop for child in children
              for placed in placements
              for (start size) = (first (rect-span rule (placement-rect placed)))
              unless (and (= start position)
                          (equal across
                                 (second (rect-span rule (placement-rect placed))))
                          (cond ((not (minimised-p child)) (plusp size))
                                ((eq rule 'accordion) t)
                                (t (= size (bar-extent params extent
                                                       (length children))))))
                return (list :at position (placement-form placed))
              do (incf position size))
        (destructuring-bind (start size)
            (first (rect-span rule (if (eq rule 'run-h)
                                       (run-extent children params rect)
                                       rect)))
          (unless (or (every #'minimised-p children)
                      (= position (+ start size)))
            (list :ends-at position))))))

(defun random-open-child (children)
  "A random child of CHILDREN that is not minimised, or nil, a third of the time."
  (let ((open (remove-if #'minimised-p children)))
    (and open (if (chance-p 3) nil (alexandria:random-elt open)))))

(test placements-are-in-child-order-and-cover-the-rect
  ;; the bars want 0 to 80 of 400 or 300: with up to 8 children the cap binds in
  ;; some trials, and one of them has an open child to squeeze
  (with-fixed-random-state
    (dolist (rule '(share-h share-v run-h accordion))
      (let ((rect (rect 10 20 400 300))
            (capped 0))
        (for-all ((form (gen-tree-literal :root-rule rule :max-depth 1
                                          :max-children 8 :allow-empty nil))
                  (bar-height (lambda () (random-between 0 40)))
                  (bar-room (lambda () (random-between 0 40))))
          (let* ((tree (tree-of (mark-some-children-minimised form)))
                 (children (container-children tree))
                 (params (append (rule-params tree)
                                 (accordion-params (barred-style))
                                 (list :bar-height bar-height
                                       :bar-room bar-room)))
                 (defect (placements-defect
                          rule children params rect
                          (funcall rule children params rect
                                   (random-open-child children)))))
            (is (null defect) "~S under ~S: ~S" (tree-form tree) params defect)
            (when (and (notevery #'minimised-p children)
                       (plusp bar-height)
                       (< (/ (second (first (rect-span rule rect)))
                             (length children))
                          (+ bar-height bar-room)))
              (incf capped))))
        (is (plusp capped) "fixture: no ~S trial reached the cap" rule)))))

(test minimise-then-restore-gives-the-same-plan
  ;; a random tree, a random non-root item of it minimised then restored to
  ;; its old marks: the tree and its plan come back, with the history filtered
  ;; of the suppressed windows
  (with-fixed-random-state
    (for-all ((form (gen-tree-literal :max-depth 2 :allow-empty nil))
              (raw-history (gen-history)))
      (let* ((literal (mark-some-children-minimised form))
             (tree (tree-of literal))
             (child (alexandria:random-elt
                     (remove-if-not (lambda (c) (item-windows (child-item c)))
                                    (tree-children tree))))
             (target (child-item child))
             (window (first (item-windows target)))
             (marks (child-marks child))
             (minimised (tree-set-marks
                         tree target (constantly (with-mark marks :minimised :on))))
             (suppressed (suppressed-windows minimised nil))
             (history (remove-if (lambda (w) (member w suppressed))
                                 raw-history))
             (style (make-style))
             (bad (evaluated-plan minimised :history history :style style))
             (before (evaluated-plan tree :history history :style style))
             (restored (tree-set-marks minimised target (constantly marks))))
        (is (placement-suppressed-p (plan-placement bad window))
            "~S: minimising ~S left ~S unsuppressed" literal target window)
        (is (equal (tree-form tree) (tree-form restored))
            "~S: restoring ~S changed the tree" literal target)
        (is (equalp (plan-literal before)
                    (plan-literal (evaluated-plan restored :history history
                                                  :style style)))
            "~S: restoring ~S changed the plan" literal target)))))

;;; SL-036 master-stack with bars: placements, resize, steps

(defun gen-master-stack-with-bars ()
  "A generator of master-stack literals of 1 to 7 windows, some minimised,
sometimes with one or two minimised windows of their own before them."
  (let ((forms (gen-tree-literal :rules '(master-stack) :max-depth 0
                                 :max-children 7 :allow-empty nil)))
    (lambda ()
      (destructuring-bind (rule params &rest children)
          (mark-some-children-minimised (funcall forms))
        (let ((bars (if (chance-p 3) 0 (random-between 1 2))))
          (list* rule params
                 (append (loop for i below bars
                               collect (list :minimised (- (1+ i))))
                         children)))))))

(defun bar-before-master-p (tree)
  "True when a minimised child stands before an open one in TREE, a master-stack."
  (let ((children (container-children tree)))
    (and (minimised-p (first children)) (notevery #'minimised-p children))))

(defun placed-columns (children placements)
  "CHILDREN and their PLACEMENTS as (CHILD . PLACEMENT), in lists of those at one
x, leftmost first."
  (let* ((placed (mapcar #'cons children placements))
         (left-of (lambda (pair) (rect-x (placement-rect (cdr pair))))))
    (loop for x in (sort (remove-duplicates (mapcar left-of placed)) #'<)
          collect (remove x placed :key left-of :test-not #'=))))

(defun columns-as-read (children params)
  "The lists of CHILDREN that share a column, leftmost first, as
MASTER-STACK-COLUMNS reads them under PARAMS: one list when it answers no side."
  (multiple-value-bind (left master right) (master-stack-columns children params)
    (if (or left right)
        (remove nil (list left (list master) right))
        (list children))))

(defun master-stack-defect (children params rect placements)
  "What is wrong with PLACEMENTS, those master-stack called with PARAMS gives
CHILDREN in RECT, or nil. Read by where each child is: the children at one x are
a column that share-v could have placed (PLACEMENTS-DEFECT); while any child is
open the columns fill RECT's width, each holds an open one, and the first open
child has one to itself when there are several. They are those COLUMNS-AS-READ."
  (let ((master (find-if-not #'minimised-p children))
        (end (rect-x rect))
        (columns (placed-columns children placements)))
    (or (loop for column in columns
              for column-children = (mapcar #'car column)
              for (x nil width) = (rect-form (placement-rect (cdr (first column))))
              for defect = (placements-defect
                            'share-v column-children params
                            (rect x (rect-y rect) width (rect-height rect))
                            (mapcar #'cdr column))
              do (cond (defect (return defect))
                       ((/= x end) (return (list :column-at x :not end)))
                       ((and master (every #'minimised-p column-children))
                        (return (list :no-open-child-at x)))
                       ((and (rest columns) (rest column)
                             (member master column-children))
                        (return (list :master-shares-the-column-at x))))
                 (incf end width))
        (when (and master (/= end (+ (rect-x rect) (rect-width rect))))
          (list :columns-end-at end))
        (let ((read (columns-as-read children params)))
          (unless (equal read (mapcar (lambda (column) (mapcar #'car column)) columns))
            (list :columns-read-as read))))))

(test a-master-stacks-placements-are-in-child-order-and-cover-the-rect
  (with-fixed-random-state
    (let ((bars-before 0) (two-sides 0) (closed 0)
          (rect (rect 10 20 400 300)))
      (for-all ((form (gen-master-stack-with-bars))
                (bar-height (lambda () (random-between 0 40)))
                (bar-room (lambda () (random-between 0 20))))
        (let* ((tree (tree-of form))
               (children (container-children tree))
               (params (list* :bar-height bar-height :bar-room bar-room
                              (rule-params tree)))
               (defect (master-stack-defect
                        children params rect
                        (master-stack children params rect nil))))
          (is (null defect) "~S under ~S: ~S" form params defect)
          (cond ((every #'minimised-p children) (incf closed))
                ((bar-before-master-p tree) (incf bars-before)))
          (destructuring-bind (left master right) (shown-columns tree)
            (declare (ignore master))
            (when (and left right) (incf two-sides)))))
      (is (plusp bars-before) "no trial had a bar before the master")
      (is (plusp two-sides) "no trial had two side columns")
      (is (plusp closed) "no trial had nothing open"))))

(defun open-window-columns (tree)
  "The open windows in each column the master-stack TREE shows: (LEFT MASTER RIGHT)."
  (let ((open (open-windows tree)))
    (destructuring-bind (left master right) (shown-columns tree)
      (flet ((open-in (column) (remove-if-not (lambda (item) (member item open)) column)))
        (list (open-in left) master (open-in right))))))

(test a-run-that-passes-only-bars-moves-no-open-window-to-another-column
  ;; ISS-064, by a move and by a swap
  (with-fixed-random-state
    (let ((spanning 0))
      (for-all ((form (gen-master-stack-with-bars)))
        (let* ((tree (tree-of form))
               (columns (open-window-columns tree))
               (defects '()))
          (loop for (anchor . others) on (open-windows tree)
                for history = (row-history anchor)
                do (dolist (end others)
                     (let ((run (selection-of anchor tree anchor history end)))
                       (dolist (moved
                                (append
                                 (loop for side in *sides*
                                       collect (travel-selection run tree anchor history
                                                                 side #'tree-move))
                                 (loop for direction in '(:next :previous)
                                       collect (edit-run run tree anchor history
                                                         (lambda (tree item)
                                                           (tree-swap tree item direction))))))
                         (when (and (equal (open-windows tree) (open-windows moved))
                                    (not (equal (tree-windows tree) (tree-windows moved)))
                                    (eq 'master-stack (container-rule moved)))
                           (when (and (first columns) (third columns)) (incf spanning))
                           (unless (equal columns (open-window-columns moved))
                             (push (list anchor end (tree-form moved)) defects)))))))
          (is (null defects) "~S: in other columns: ~S" form defects)))
      (is (plusp spanning) "no run passed a bar with two side columns shown"))))

(test a-resize-keeps-the-order-of-the-children
  (with-fixed-random-state
    (let ((hard 0))
      (for-all ((form (gen-master-stack-with-bars)))
        (let ((tree (tree-of form))
              (defects '()))
          (dolist (window (open-windows tree))
            (dolist (edge *sides*)
              (dolist (delta '(1/10 -1/10))
                (let ((moved (tree-move-edge tree window edge delta)))
                  (when (and (bar-before-master-p tree) (not (eq moved tree)))
                    (incf hard))
                  (unless (and (equal (tree-windows tree) (tree-windows moved))
                               (equal (shown-columns tree) (shown-columns moved)))
                    (push (list window edge delta (tree-form moved)) defects))))))
          (is (null defects) "~S: reordered, or in other columns: ~S" form defects)))
      (is (plusp hard) "no resize changed a tree with a bar before the master"))))

(test with-nothing-open-a-master-stack-neither-steps-resizes-nor-mirrors
  (with-fixed-random-state
    (let ((stacked 0))
      (for-all ((form (gen-master-stack-with-bars))
                (history (gen-history))
                (policy (lambda ()
                          (alexandria:random-elt '(:after-recent :last)))))
        (let* ((tree (tree-of form))
               (closed (reduce (lambda (tree child)
                                 (tree-set-marks tree (child-item child)
                                                 (constantly '(:minimised :on))))
                               (container-children tree) :initial-value tree))
               (children (container-children closed)))
          (when (rest children) (incf stacked))
          (dolist (child children)
            (let ((window (child-item child)))
              (dolist (side *sides*)
                (is (null (master-stack-step closed child side :history history
                                             :entry-policy policy))
                    "~S: ~S steps ~S" form window side))
              (dolist (edge *sides*)
                (dolist (delta '(1/10 -1/10))
                  (is (eq closed (tree-move-edge closed window edge delta))
                      "~S: edge ~S ~S ~S changed the tree"
                      form window edge delta)))))
          (is (eq closed (rule-mirrored closed))
              "~S: mirror changed the tree" form)))
      (is (plusp stacked) "no trial had more than one minimised child"))))

(defun column-step-defects (tree)
  "Three values: the (WINDOW SIDE MOVED) of every step of an open side-column
window of TREE, a master-stack, towards a neighbour in its column that did not
just exchange the two there; how many of the steps passed a bar; and how many
there were."
  (destructuring-bind (left master right) (shown-columns tree)
    (loop with defects = '() and passed = 0 and steps = 0
          for window in (remove master (open-windows tree))
          for column = (if (member window left) left right)
          do (loop for (side direction) in '((:top :previous) (:bottom :next))
                   for other = (neighbour column window direction)
                   when other
                     do (flet ((stepped (shown)
                                 (if (eq shown column)
                                     (swap-members column window other)
                                     shown)))
                          (let ((moved (tree-move tree window side)))
                            (incf steps)
                            (when (minimised-p (tree-child tree other)) (incf passed))
                            (unless (equal (list (stepped left) master (stepped right))
                                           (shown-columns moved))
                              (push (list window side (tree-form moved)) defects)))))
          finally (return (values defects passed steps)))))

(test a-step-in-a-column-keeps-the-columns-and-the-master
  (with-fixed-random-state
    (let ((passed 0) (bar-before 0))
      (for-all ((form (gen-master-stack-with-bars)))
        (let ((tree (tree-of form)))
          (multiple-value-bind (defects bars steps) (column-step-defects tree)
            (is (null defects) "~S: ~S" form defects)
            (incf passed bars)
            (when (bar-before-master-p tree) (incf bar-before steps)))))
      (is (plusp passed) "no step passed a bar")
      (is (plusp bar-before) "no step had a bar before the master"))))

;;; A window leaving the master's container moves no other window (SL-046)

(defun random-open-or-bar (window)
  "WINDOW as a child form: minimised half the time."
  (if (chance-p 2) (list :minimised window) window))

(defun random-master-container-form (others)
  "A container literal holding x, open, and the child forms OTHERS, shuffled: a
share-v, an accordion, or either with x and one of OTHERS in a container inside it."
  (case (random-between 0 2)
    (0 (let ((children (alexandria:shuffle (cons 'x others))))
         `(share-v () ,@children)))
    (1 (let ((children (alexandria:shuffle (cons 'x others))))
         `(accordion () ,@children)))
    (t (let* ((inner-count (random-between 0 (min 1 (length others))))
              (inner-others (subseq others 0 inner-count))
              (outer-others (subseq others inner-count))
              (inner-rule (alexandria:random-elt '(share-h share-v accordion)))
              (outer-rule (alexandria:random-elt '(share-v accordion)))
              (inner (alexandria:shuffle (cons 'x inner-others))))
         `(,outer-rule () (,inner-rule () ,@inner) ,@outer-others)))))

(defun gen-leaving-masters-container-form ()
  "A generator of master-stack literals with x inside a master container, 0 to 2
bars before it, 0 to 4 stack windows after it and :left-max of 0 to 3 or :all."
  (lambda ()
    (let* ((names (alexandria:shuffle '(w0 w1 w2 w3 w4 w5 w6 w7)))
           (before (loop repeat (random-between 0 2)
                         for window = (pop names)
                         collect (list :minimised window)))
           (others (loop repeat (random-between 0 2)
                         for window = (pop names)
                         collect (random-open-or-bar window)))
           (stack (loop repeat (random-between 0 4)
                        for window = (pop names)
                        collect (random-open-or-bar window)))
           (group (random-master-container-form others))
           (left-max (alexandria:random-elt '(0 1 2 3 :all))))
      `(master-stack (:left-max ,left-max) ,@before ,group ,@stack))))

(defun shown-open-side-columns (tree)
  "The (WINDOW . SIDE) of each open window TREE, a master-stack, shows in a side
column."
  (destructuring-bind (left master right) (shown-columns tree)
    (declare (ignore master))
    (loop for (column . side) in (list (cons left :left) (cons right :right))
          nconc (loop for item in column
                      for child = (find item (container-children tree)
                                        :key #'child-item :test #'eq)
                      unless (and child (minimised-p child))
                        append (mapcar (lambda (window) (cons window side))
                                       (open-windows item))))))

(test leaving-the-masters-container-moves-no-other-window
  (with-fixed-random-state
    (let ((cases 0))
      (for-all ((form (gen-leaving-masters-container-form))
                (side (lambda () (alexandria:random-elt '(:left :right)))))
        (let* ((tree (tree-of form))
               (moved (tree-move tree 'x side))
               (before (shown-open-side-columns tree))
               (after (shown-open-side-columns moved))
               (changed '()))
          (when (and (eq 'master-stack (container-rule moved))
                     (not (member 'x (mapcar #'child-item
                                            (container-children tree))))
                     (member 'x (mapcar #'child-item
                                        (container-children moved))))
            (incf cases)
            (dolist (entry before)
              (destructuring-bind (window . column) entry
                (unless (or (eq window 'x)
                            (eq column (cdr (assoc window after))))
                  (push (list window column (cdr (assoc window after)))
                        changed)))))
          (is (null changed)
              "~S, x towards ~S: open windows changed side columns: ~S; result ~S"
              form side changed (tree-form moved))))
      (is (plusp cases)
          "no trial moved x out of the master's container beside it"))))

(test an-open-window-never-enters-a-minimised-container
  (with-fixed-random-state
    (let ((minimised-containers 0) (changed 0))
      (for-all ((form (gen-tree-literal :max-depth 2 :allow-empty nil))
                (side (lambda () (alexandria:random-elt *sides*)))
                (policy (lambda () (alexandria:random-elt '(:after-recent :last)))))
        (let* ((tree (tree-of (mark-some-children-minimised form)))
               (windows (tree-windows tree))
               (open (open-windows tree))
               (history (subseq (alexandria:shuffle (copy-list windows))
                                0 (random-between 0 (length windows))))
               (window (and open (alexandria:random-elt open))))
          (when (some (lambda (child)
                        (and (container-p (child-item child)) (minimised-p child)))
                      (tree-children tree))
            (incf minimised-containers))
          (dolist (edit '(tree-move tree-join))
            (let ((moved (if window
                             (funcall edit tree window side
                                      :history history :entry-policy policy)
                             tree)))
              (unless (eq moved tree) (incf changed))
              (is (and (or (null window) (member window (open-windows moved)))
                       (same-windows-p (tree-windows moved) windows))
                  "~S: ~S ~S by ~S with ~S by ~S gave ~S" (tree-form tree) window side
                  policy history edit (tree-form moved))))))
      (is (plusp minimised-containers) "no tree held a minimised container")
      (is (plusp changed) "no move changed the tree"))))

;;; No suppressed window is ever chosen (SL-036 PHASE-07)

(defun random-names (names most)
  "At most MOST of NAMES, in random order."
  (subseq (alexandria:shuffle (copy-list names))
          0 (random-between 0 (min most (length names)))))

(defun random-seated-form (names depth)
  "A tree literal holding NAMES, nested to DEPTH."
  (list* (alexandria:random-elt *built-in-rules*) '()
         (loop while names
               collect (let ((some (loop repeat (random-between 1 3)
                                         while names collect (pop names))))
                         (if (and (plusp depth) (chance-p 2))
                             (random-seated-form some (1- depth))
                             (progn (setf names (append (rest some) names))
                                    (first some)))))))

(defun gen-seated-state ()
  "A generator of WMs with two seats, random windows tiled, floating, pinned and in
the pad, some in several of them, and random histories. Random windows and
containers are minimised and zoomed, then a seat may start a switch, which may be
stepped onto a suppressed window."
  (lambda ()
    (let* ((names '(:a :b :c :d :e :f))
           (tiles (random-names names 6))
           (floats (random-names (set-difference names tiles) 2))
           (places (list (list* :base (append tiles floats))
                         (list* :pins (random-names names 3))
                         (list* :pad (random-names names 3))))
           (wm (seated-wm (loop repeat 2
                                collect (loop repeat 4
                                              for (place . held) = (alexandria:random-elt places)
                                              collect (cons place (random-names
                                                                   held (length held)))))
                          :tree (random-seated-form tiles 2) :floats floats
                          :pins (rest (second places)) :pads (rest (third places)))))
      (loop for (place) in places
            for cell = (place-cell wm place)
            do (dolist (item (append (cell-windows cell) (rest (tree-containers (cell-tree cell)))))
                 (when (chance-p 3)
                   (edit-marks cell item (lambda (marks) (with-mark marks :minimised :on))))
                 (when (and (not (container-p item)) (chance-p 4))
                   (mark-in-cell cell item :fullscreen :on))))
      (dolist (seat (wm-seats wm))
        (when (chance-p 2)
          (setf (seat-gesture seat) (start-switch (switch-occurrences seat wm)))))
      wm)))

(defun forest-suppressed-p (tree floating window)
  "True when WINDOW, or a container it is in, is minimised in the forest TREE and
FLOATING: read from the marks on the way from the root, not by
SUPPRESSED-WINDOWS."
  (flet ((marked-p (child) (and child (minimised-p child))))
    (or (marked-p (floating-entry floating window))
        (some (lambda (item) (marked-p (tree-child tree item)))
              (lineage tree window)))))

(defun reference-suppressed-p (cell window)
  "True when WINDOW is suppressed in CELL by CELL's stored marks."
  (forest-suppressed-p (cell-tree cell) (cell-floating cell) window))

(defun suppressed-candidate-p (seat wm)
  "True when SEAT's pending candidate resolves in a cell that suppresses it by the
stored marks."
  (let ((candidate (orrery.wm::pending-candidate seat wm)))
    (and candidate
         (reference-suppressed-p (occurrence-cell candidate)
                                 (occurrence-window candidate))
         t)))

(defun plan-forest-suppressed-p (wm cell window)
  "True when WINDOW is suppressed in the forest CELL's plan is evaluated from: the
cell's own, but with the primary seat's candidate subject unsuppressed
\(UNSUPPRESSING) when it is in CELL."
  (let ((candidate (orrery.wm::pending-candidate (primary-seat wm) wm))
        (tree (cell-tree cell))
        (floating (cell-floating cell)))
    (when (and candidate (eq (occurrence-cell candidate) cell))
      (setf (values tree floating)
            (unsuppressing tree floating
                           (orrery.wm::pending-subject (primary-seat wm) wm))))
    (forest-suppressed-p tree floating window)))

(defun choice-defect-p (wm reader cell window)
  "True when READER's choice of WINDOW in CELL breaks READER's rule. The readers
that preview nothing never choose a window suppressed in its cell by the stored
marks. The switcher and the candidate may, in the cell that shows the window; the
switcher alone may also offer a stale window, in a shown cell. The plan readers
are held to the marks of the forest their plan was evaluated from."
  (let ((showing (showing-cell window wm)))
    (ecase reader
      ((:focus :summon :cell-window) (reference-suppressed-p cell window))
      (:candidate (not (eq cell showing)))
      (:switcher (if showing
                     (not (eq cell showing))
                     (not (and (member cell (shown-cells wm))
                               (null (window-cells wm window))))))
      ((:active-leaf :active-occurrence :zoom)
       (plan-forest-suppressed-p wm cell window)))))

(defun choices (wm)
  "What WM's readers choose, as (READER CELL WINDOW), WINDOW possibly NIL."
  (let ((pad (find-context wm "pad")))
    (append
     (loop for seat in (wm-seats wm)
           for (window cell) = (multiple-value-list (keyboard-focus seat wm))
           for candidate = (orrery.wm::pending-candidate seat wm)
           collect (list :focus cell window)
           when candidate
             collect (list :candidate (occurrence-cell candidate)
                           (occurrence-window candidate))
           append (loop for occurrence in (switch-occurrences seat wm)
                        collect (list :switcher (occurrence-cell occurrence)
                                      (occurrence-window occurrence)))
           collect (list :summon (cell-of wm pad)
                         (orrery.wm::summon-target (cell-of wm pad) seat wm))
           append (loop for shown in (shown-cells wm)
                        collect (list :cell-window shown
                                      (cell-window (wm-tiers wm) shown
                                                   (seat-history seat wm)))))
     (loop for cell in (shown-cells wm)
           for plan = (cell-plan cell)
           for leaf = (orrery.model::active-leaf (plan-tree plan) plan)
           for active = (active-occurrence plan)
           collect (list :active-leaf cell (and leaf (child-item leaf)))
           collect (list :active-occurrence cell (and active (child-item active)))
           append (loop for (window) in (plan-zooms plan)
                        collect (list :zoom cell window))))))

(test no-suppressed-window-is-ever-chosen
  (let ((chosen '()) (minimised-containers 0) (suppressed-candidates 0) (lost-overlays 0))
    (with-fixed-random-state
      (for-all ((wm (gen-seated-state)))
        (arranged wm)
        (let ((defects (loop for (reader cell window) in (choices wm)
                             when window
                               do (pushnew reader chosen)
                               and when (choice-defect-p wm reader cell window)
                                     collect (list reader (window-proxy window)))))
          (is (null defects) "~S in ~S" defects (proxy-form wm)))
        (dolist (cell (shown-cells wm))
          (is (notany #'minimised-p
                      (remove nil (mapcar #'container-entry-active
                                          (plan-containers (cell-plan cell)))))
              "a container of ~S has a minimised active child" (proxy-form wm)))
        (when (some (lambda (item)
                      (let ((child (tree-child (cell-tree (presented-cell wm)) item)))
                        (and child (minimised-p child))))
                    (tree-containers (cell-tree (presented-cell wm))))
          (incf minimised-containers))
        (dolist (seat (wm-seats wm))
          (when (suppressed-candidate-p seat wm)
            (incf suppressed-candidates))
          (let ((stored (seat-stored-cell seat)))
            (when (and stored (not (eq stored (presented-cell wm)))
                       (null (seat-focus seat stored wm)))
              (incf lost-overlays))))))
    (is (subsetp '(:focus :candidate :switcher :summon :cell-window :active-leaf
                   :active-occurrence :zoom)
                 chosen)
        "a reader never chose: ~S" chosen)
    (loop for count in (list minimised-containers suppressed-candidates lost-overlays)
          for case in '("minimised containers" "suppressed candidates" "overlays with none open")
          do (is (< 5 count) "only ~D trials had ~A" count case))))

(test each-reader-is-held-to-its-own-rule
  ;; the primary seat previews b, which is then minimised, as is a
  (let* ((wm (seated-wm '(((:base :a :b :c)) ((:base :c :b :a)))))
         (seat (primary-seat wm))
         (base (presented-cell wm))
         (pad (place-cell wm :pad))
         (a (called wm :a))
         (b (called wm :b))
         (stale (arriving-window wm "stale")))
    (start-switching seat base)
    (is-false (suppressed-candidate-p seat wm)
              "an open candidate is not suppressed")
    (mark-minimised wm :base :b)
    (mark-minimised wm :base :a)
    (is-true (suppressed-candidate-p seat wm)
             "the minimised candidate is not suppressed")
    (is-true (orrery.wm::pending-candidate seat wm) "fixture: the candidate resolves")
    (is (subsetp (list a b) (mapcar #'occurrence-window (switch-occurrences seat wm)))
        "the switcher left out a suppressed window")
    (flet ((defect-p (reader cell window) (choice-defect-p wm reader cell window)))
      (is-false (defect-p :candidate base b) "the candidate may be suppressed")
      (is-false (defect-p :switcher base b) "the switcher may offer a suppressed window")
      (is-false (defect-p :switcher base a) "the switcher may offer every suppressed window")
      (is-true (defect-p :focus base b) "the keyboard may not choose a suppressed window")
      (is-true (defect-p :cell-window base b) "a cell's window may not be suppressed")
      (is-true (defect-p :candidate pad b) "the candidate is answered in the cell that shows it")
      (is-true (defect-p :switcher pad b) "the switcher offers it in the cell that shows it")
      (is-true (defect-p :candidate base stale) "the candidate is never stale")
      (is-false (defect-p :switcher base stale) "the switcher may offer a stale window")
      (is-false (defect-p :active-leaf base b) "the plan unsuppresses its candidate")
      (is-true (defect-p :active-leaf base a) "the plan skips every other suppressed window"))))

;;; SL-041 PHASE-03
(test unsuppressing-clears-what-restore-item-clears
  (let ((cleared 0)
        (wm (make-test-wm)))
    (with-fixed-random-state
      (for-all ((form (gen-tree-literal :max-depth 2 :allow-empty nil)))
        (let* ((literal (mark-some-children-minimised form))
               (cell (cell-with-floats literal '()))
               (tree (cell-tree cell))
               (item (alexandria:random-elt
                      (append (tree-windows tree)
                              (rest (tree-containers tree))))))
          (when (some (lambda (each)
                        (let ((child (tree-child tree each)))
                          (and child (minimised-p child))))
                      (lineage tree item))
            (incf cleared))
          (multiple-value-bind (tree*)
              (unsuppressing tree (cell-floating cell) item)
            (restore-item cell item wm)
            (is (equal (tree-form tree*) (tree-form (cell-tree cell)))
                "~S: unsuppressing ~S disagreed with restore-item"
                literal item)))))
    (is (plusp cleared) "fixture: no trial had a mark to clear")))
