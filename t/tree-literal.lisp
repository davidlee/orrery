;;;; Tree literal: write a tree as nested data, so a test reads at a
;;;; glance. Test infrastructure only.
;;;;
;;;;   (rule params child-form ...)       a container
;;;;   window                             a bare child, weight 1, no width
;;;;   (item-form weight)                 a child with a number weight, no width
;;;;   (item-form weight width)           a child with a number weight and width
;;;;   (:minimised item-form)             in place of an item-form: a minimised child
;;;;
;;;; A list whose second element is a number is a weighted child; any other
;;;; list is a container form, whose second element is the current rule's own
;;;; params plist. The reader stores that plist under the rule's key, the one
;;;; place a flat plist is wrapped; an empty one stores no entry. A child with
;;;; an explicit width prints all three elements, weight 1 included.
;;;; Example: (master-stack (:ratio 3/5) a (b 2) ((share-v () c d) 1/2)
;;;;                          (e 1 1/3) (:minimised f) ((:minimised g) 2))

(in-package #:orrery/tests)

(defun weighted-form-p (form)
  (and (consp form) (numberp (second form))
       ;; (:minimised 0) marks the window 0
       (not (eq :minimised (first form)))))

(defun item-of (form)
  (if (consp form)
      (destructuring-bind (rule params &rest child-forms) form
        (container rule
                   :params (if params
                               (list (rule-params-key rule) params)
                               '())
                   :children (mapcar #'child-of child-forms)))
      form))

(defun child-of (form)
  (destructuring-bind (item &optional (weight 1) width)
      (if (weighted-form-p form) form (list form))
    (if (and (consp item) (eq :minimised (first item)))
        (child (item-of (second item)) weight '(:minimised :on) width)
        (child (item-of item) weight nil width))))

(defun tree-of (form)
  "Build a tree from the container FORM."
  (check-type form cons)
  (item-of form))

(defun item-form (item)
  (if (container-p item)
      (list* (container-rule item) (rule-params item)
             (mapcar #'child-form (container-children item)))
      item))

(defun child-literal (item-form weight width)
  "The literal for a child holding ITEM-FORM with WEIGHT and WIDTH: ITEM-FORM
bare at weight 1 without a width, (ITEM-FORM WEIGHT) without a width, else
(ITEM-FORM WEIGHT WIDTH), weight 1 included when a width is given."
  (cond (width (list item-form weight width))
        ((= weight 1) item-form)
        (t (list item-form weight))))

(defun child-form (child)
  (child-literal (let ((form (item-form (child-item child))))
                   (if (marked-minimised-p child) (list :minimised form) form))
                 (child-weight child)
                 (child-width child)))

(defun tree-form (tree)
  "The literal for TREE: the inverse of TREE-OF."
  (item-form tree))

;;; Ids: the tree-of literal has none; STAMPED gives them, ID-FORM shows them

(defun stamped (form &optional (mint (counting-minter)))
  "The tree of the container FORM with an id from MINT, a new counting minter by
default, on each container (see STAMP-IDS)."
  (stamp-ids (tree-of form) mint))

(defun id-form (tree)
  "The id skeleton of TREE: a container is (ID CHILD-FORM ...), a window is
itself. Rules, params and weights do not appear."
  (if (container-p tree)
      (cons (container-id tree)
            (mapcar (lambda (child) (id-form (child-item child)))
                    (container-children tree)))
      tree))

(defun is-ids (expected tree)
  "Check that TREE's id skeleton reads as EXPECTED (see ID-FORM)."
  (is (equal expected (id-form tree))))

(defmacro with-rules (bindings &body body)
  "Bind each variable in BINDINGS to a fresh uninterned rule symbol. A binding
is (VAR . TRAIT-INITARGS); with initargs the symbol gets those rule traits,
without it keeps the defaults (an opaque rule)."
  `(let ,(loop for (var) in bindings
               collect `(,var (make-symbol ,(string var))))
     ,@(loop for (var . initargs) in bindings
             when initargs
               collect `(setf (rule-traits ,var) (make-rule-traits ,@initargs)))
     ,@body))

(defun call-with-rule-traits (definitions thunk)
  "Call THUNK with each (SYMBOL . TRAITS) of DEFINITIONS declared as the rule
traits of its symbol, then restore the old traits (or remove them if there were
none), so a change to a global rule cannot leak."
  (let ((saved (loop for (symbol) in definitions
                     collect (list symbol (get symbol 'rule-traits)))))
    (unwind-protect
         (progn (loop for (symbol . traits) in definitions
                      do (setf (rule-traits symbol) traits))
                (funcall thunk))
      (loop for (symbol old) in saved
            do (if old
                   (setf (rule-traits symbol) old)
                   (remprop symbol 'rule-traits))))))

(defmacro with-rule-traits (bindings &body body)
  "For the extent of BODY, give each symbol the rule traits
\(make-rule-traits . INITARGS): BINDINGS are (SYMBOL-FORM . INITARGS), none
meaning the default traits. Works on global rules such as SHARE-H, which get
their old traits back."
  `(call-with-rule-traits
    (list ,@(loop for (symbol . initargs) in bindings
                  collect `(cons ,symbol (make-rule-traits ,@initargs))))
    (lambda () ,@body)))

(defun call-with-definitions (definitions thunk)
  "Call THUNK with each (SYMBOL . FUNCTION) of DEFINITIONS installed as the
global function of its symbol, then restore the old definition (or leave the
symbol unbound if it had none)."
  (let ((saved (loop for (symbol) in definitions
                     collect (cons symbol (and (fboundp symbol)
                                               (fdefinition symbol))))))
    (unwind-protect
         (progn (loop for (symbol . function) in definitions
                      do (setf (fdefinition symbol) function))
                (funcall thunk))
      (loop for (symbol . old) in saved
            do (if old
                   (setf (fdefinition symbol) old)
                   (fmakunbound symbol))))))

(defmacro with-rule-functions (bindings &body body)
  "For the extent of BODY, give each symbol a rule function: BINDINGS are
(SYMBOL-FORM FUNCTION-FORM). Works on WITH-RULES symbols and on global rules,
which get their old definition back."
  `(call-with-definitions
    (list ,@(loop for (symbol function) in bindings
                  collect `(cons ,symbol ,function)))
    (lambda () ,@body)))

(defun tree-with-width (tree item width)
  "TREE with the width of ITEM's child set to WIDTH, nil to clear it."
  (orrery.model::tree-update-child
   tree item (lambda (child) (child-with child :width width))))

(defmacro is-tree (expected-form actual-tree)
  "Check that ACTUAL-TREE reads as EXPECTED-FORM, so a failure prints data."
  `(is (equal ,expected-form (tree-form ,actual-tree))))

;;; Rects, plans and operations as data

(defparameter *tile* (rect 10 20 120 60)
  "The rect the rule and plan tests lay out: an offset origin catches a rule
that forgets x or y.")

(defun rect-form (rect)
  "RECT as (x y width height)."
  (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect)))

(defun placement-form (placement)
  "PLACEMENT as data: (x y width height), plus :hidden when not visible."
  (append (rect-form (placement-rect placement))
          (unless (placement-visible-p placement) '(:hidden))))

;;; A plan literal is either window-only, ((window x y width height [:hidden])
;;; ...), or full: (:windows W :containers C :style S), W a window-only literal,
;;; C container forms (rule x y width height [:hidden] :active ACTIVE
;;; [:reserve (x y width height)]) in plan order, ACTIVE the item-form of the
;;; active child's item or nil, :reserve the space the container's own rule reserved,
;;; which becomes its shared tab bar's reserve, and S the style object. A full
;;; literal may leave any part out; IS-PLAN checks the parts it gives.

(defun full-literal-p (form)
  "True when FORM is a full plan literal, not a window-only one."
  (member (first form) '(:windows :containers :style)))

(defun windows-literal (plan)
  "The window entries of PLAN as a window-only literal, in plan order."
  (loop for (window . placement) in (plan-windows plan)
        collect (cons window (placement-form placement))))

(defun container-bar-reserve (plan container)
  "The reserve PLAN publishes for CONTAINER's shared tab bar, or nil when it
publishes no such bar: every container whose rule reserved space has one."
  (let ((bar (find-if (lambda (bar)
                        (and (eq :tab (bar-kind bar))
                             (eq container (bar-subject bar))))
                      (plan-bars plan))))
    (and bar (bar-reserve bar))))

(defun container-entry-form (plan entry)
  "ENTRY of PLAN as a container form of a full plan literal: its rule, rect,
visibility, active child and the reserve its shared tab bar publishes."
  (append (list (container-rule (container-entry-container entry)))
          (rect-form (container-entry-rect entry))
          (unless (container-entry-visible-p entry) '(:hidden))
          (let ((active (container-entry-active entry)))
            (list :active (and active (item-form (child-item active)))))
          (let ((reserve (container-bar-reserve
                          plan (container-entry-container entry))))
            (when reserve (list :reserve (rect-form reserve))))))

(defun container-entry-forms (plan)
  "The container forms of PLAN's entries, in plan order."
  (loop for entry in (plan-containers plan)
        collect (container-entry-form plan entry)))

(defun plan-literal (plan)
  "PLAN as a full literal: (:windows W :containers C :style S), in plan order,
then :zooms ((window . zoom) ...) when PLAN shows any."
  (list* :windows (windows-literal plan)
         :containers (container-entry-forms plan)
         :style (plan-style plan)
         (when (plan-zooms plan) (list :zooms (plan-zooms plan)))))

(defun container-entry-and-bar (form id)
  "The container entry of the container form FORM, over a fresh empty container
of its rule with ID, and the shared tab bar its :reserve publishes, whose bounds
are the entry's rect; the active child is a child of weight 1."
  (destructuring-bind (rule x y width height &rest flags) form
    (let* ((options (remove :hidden flags))
           (rect (rect x y width height))
           (reserve (getf options :reserve))
           (entry (make-container-entry
                   :container (container rule :id id)
                   :rect rect
                   :visible-p (not (member :hidden flags))
                   :active (child (item-of (getf options :active))))))
      (values entry
              (and reserve
                   (orrery.model::bar :tab (container-entry-container entry)
                                      rect (apply #'rect reserve) nil))))))

(defun plan-from-literal (form)
  "A plan from the literal FORM, window-only or full: the inverse of
PLAN-LITERAL, so operations tests need no evaluation. A part the literal leaves
out is empty (the style nil). The container of the n-th container entry has the
id n, from 1."
  (destructuring-bind (&key windows containers style zooms)
      (if (full-literal-p form) form (list :windows form))
    (let ((entries '()) (bars '()))
      (loop for container-form in containers
            for id from 1
            do (multiple-value-bind (entry bar)
                   (container-entry-and-bar container-form id)
                 (push entry entries)
                 (when bar (push bar bars))))
      (make-plan
       :windows (loop for (window x y width height hidden) in windows
                      collect (cons window (placement (rect x y width height) (null hidden))))
       :containers (nreverse entries)
       :bars (nreverse bars)
       :style style
       :zooms zooms))))

(defun plan-difference (expected-form actual-form)
  "NIL when the two lists of entries are equal, else (INDEX KEY EXPECTED-ENTRY
ACTUAL-ENTRY) for the first position where they differ, KEY the first element of
the entry; an entry is NIL where one list is shorter."
  (let ((expected-rest expected-form)
        (actual-rest actual-form))
    (loop for index from 0
          while (or expected-rest actual-rest)
          do (let ((expected (pop expected-rest))
                   (actual (pop actual-rest)))
               (unless (equal expected actual)
                 (return (list index (car (or expected actual)) expected actual)))))))

(defun is-plan (expected-form actual-plan &optional reason)
  "Check that ACTUAL-PLAN reads as EXPECTED-FORM, a window-only or full plan
literal: its window entries (all of them, for a window-only literal), and
each of :windows, :containers and :style that a full literal gives, the style
by EQ. REASON, a string, is prepended to each failure message.
Report the first entry that differs."
  (destructuring-bind (&key (windows nil windows-p) (containers nil containers-p)
                         (style nil style-p))
      (if (full-literal-p expected-form) expected-form (list :windows expected-form))
    (when windows-p
      (let ((difference (plan-difference windows (windows-literal actual-plan))))
        (is (null difference) "~@[~A: ~]plan differs at window ~D (~S): expected ~S, got ~S"
            reason (first difference) (second difference)
            (third difference) (fourth difference))))
    (when containers-p
      (let ((difference (plan-difference
                         containers
                         (container-entry-forms actual-plan))))
        (is (null difference) "~@[~A: ~]plan differs at container ~D (~S): expected ~S, got ~S"
            reason (first difference) (second difference)
            (third difference) (fourth difference))))
    (when style-p
      (is (eq style (plan-style actual-plan)) "~@[~A: ~]the plan's style is ~S, not ~S"
          reason (plan-style actual-plan) style))))

(defun multiset-remove (items from)
  "FROM without one occurrence (by EQUAL) of each of ITEMS."
  (let ((rest (copy-list from)))
    (dolist (item items rest)
      (setf rest (remove item rest :test #'equal :count 1)))))

(defun is-operations (expected actual)
  "Check that ACTUAL holds the same operations as EXPECTED in any order, except
that a (:top w) must be last and the same on both sides."
  (let ((missing (multiset-remove actual expected))
        (extra (multiset-remove expected actual))
        (expected-top (find :top expected :key #'first))
        (actual-top (find :top actual :key #'first)))
    (is (and (null missing) (null extra)) "operations missing ~S, extra ~S"
        missing extra)
    (is (equal expected-top actual-top)
        "the :top operation differs: expected ~S, got ~S"
        expected-top actual-top)
    (is (or (null actual-top) (eq :top (first (car (last actual)))))
        ":top is not last in ~S" actual)))

;;; Chrome items as data

(defun chrome-item-form (item)
  "ITEM as (key origin width height picture)."
  (list (chrome-item-key item) (chrome-item-origin item)
        (chrome-item-width item) (chrome-item-height item)
        (chrome-item-picture item)))

(defun chrome-literal (items)
  "ITEMS as a list of chrome item forms, in order: windows appear as
themselves, so tests name them with symbols."
  (mapcar #'chrome-item-form items))

(defun chrome-difference (expected-forms actual-items)
  "NIL when ACTUAL-ITEMS read as EXPECTED-FORMS, else (INDEX KEY EXPECTED-FORM
ACTUAL-FORM) for the first position where they differ (see PLAN-DIFFERENCE)."
  (plan-difference expected-forms (chrome-literal actual-items)))

(defun is-chrome (expected-forms actual-items &optional reason)
  "Check that ACTUAL-ITEMS read as EXPECTED-FORMS, chrome item forms in order.
REASON, a string, is prepended to the failure message, which names the first
item that differs."
  (let ((difference (chrome-difference expected-forms actual-items)))
    (is (null difference)
        "~@[~A: ~]chrome differs at item ~D (~S): expected ~S, got ~S"
        reason (first difference) (second difference)
        (third difference) (fourth difference))))

;;; Chrome operations as data

(defun operation-form (operation)
  "OPERATION, (kind key) or (kind item), as (kind key) or (kind item-form): a
chrome item reads as its form, a key as itself."
  (destructuring-bind (kind payload) operation
    (list kind (if (chrome-item-p payload)
                   (chrome-item-form payload)
                   payload))))

(defun operations-literal (operations)
  "OPERATIONS from CHROME-OPERATIONS as forms, in order: (:destroy key),
\(:create form), (:move form), (:draw form), FORM a chrome item form."
  (mapcar #'operation-form operations))

(defun operation-keys (operations)
  "OPERATIONS as (kind key) pairs, in order, whatever their payload."
  (mapcar (lambda (operation)
            (destructuring-bind (kind payload) operation
              (list kind (if (chrome-item-p payload)
                             (chrome-item-key payload)
                             payload))))
          operations))

(defun is-chrome-operations (expected-forms actual-operations
                             &optional reason)
  "Check that ACTUAL-OPERATIONS read as EXPECTED-FORMS, operation forms in
order (see OPERATIONS-LITERAL). REASON, a string, is prepended to the failure
message, which names the first operation that differs."
  (let ((difference (plan-difference expected-forms
                                     (operations-literal actual-operations))))
    (is (null difference)
        "~@[~A: ~]operations differ at ~D (~S): expected ~S, got ~S"
        reason (first difference) (second difference)
        (third difference) (fourth difference))))

(defun child-items (tree)
  "The items of the children of the container TREE."
  (mapcar #'child-item (container-children tree)))
