;;;; Tree literal: write a tree as nested data, so a test reads at a
;;;; glance. Test infrastructure only.
;;;;
;;;;   (rule params child-form ...)       a container
;;;;   window                             a bare child, weight 1
;;;;   (item-form weight)                 a child with a number weight
;;;;
;;;; A list whose second element is a number is a weighted child; any other
;;;; list is a container form, whose second element is its params plist.
;;;; Example: (master-stack (:ratio 3/5) a (b 2) ((share-v () c d) 1/2))

(in-package #:orrery/tests)

(defun weighted-form-p (form)
  (and (consp form) (numberp (second form))))

(defun item-of (form)
  (if (consp form)
      (destructuring-bind (rule params &rest child-forms) form
        (container rule :params params :children (mapcar #'child-of child-forms)))
      form))

(defun child-of (form)
  (if (weighted-form-p form)
      (child (item-of (first form)) (second form))
      (child (item-of form))))

(defun tree-of (form)
  "Build a tree from the container FORM."
  (check-type form cons)
  (item-of form))

(defun item-form (item)
  (if (container-p item)
      (list* (container-rule item) (container-params item)
             (mapcar #'child-form (container-children item)))
      item))

(defun child-form (child)
  (let ((form (item-form (child-item child)))
        (weight (child-weight child)))
    (if (= weight 1) form (list form weight))))

(defun tree-form (tree)
  "The literal for TREE: the inverse of TREE-OF."
  (item-form tree))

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

(defun call-with-rule-functions (definitions thunk)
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
  `(call-with-rule-functions
    (list ,@(loop for (symbol function) in bindings
                  collect `(cons ,symbol ,function)))
    (lambda () ,@body)))

(defmacro is-tree (expected-form actual-tree)
  "Check that ACTUAL-TREE reads as EXPECTED-FORM, so a failure prints data."
  `(is (equal ,expected-form (tree-form ,actual-tree))))

;;; Rects, plans and operations as data

(defparameter *tile* (rect 10 20 120 60)
  "The rect the rule and plan tests lay out: an offset origin catches a rule
that forgets x or y.")

(defun placement-form (placement)
  "PLACEMENT as data: (x y width height), plus :hidden when not visible."
  (let ((rect (placement-rect placement)))
    (append (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect))
            (unless (placement-visible-p placement) '(:hidden)))))

(defun plan-literal (plan)
  "PLAN as a literal: ((window x y width height [:hidden]) ...), in plan order."
  (loop for (window . placement) in plan
        collect (cons window (placement-form placement))))

(defun plan-from-literal (form)
  "A plan from the literal ((window x y width height [:hidden]) ...): the
inverse of PLAN-LITERAL, so operations tests need no evaluation."
  (loop for (window x y width height hidden) in form
        collect (cons window (placement (rect x y width height) (null hidden)))))

(defun plan-difference (expected-form actual-form)
  "NIL when the two plan forms are equal, else (WINDOW EXPECTED-ENTRY
ACTUAL-ENTRY) for the first position where they differ; an entry is NIL where
one plan is shorter."
  (let ((expected-rest expected-form)
        (actual-rest actual-form))
    (loop while (or expected-rest actual-rest)
          do (let ((expected (pop expected-rest))
                   (actual (pop actual-rest)))
               (unless (equal expected actual)
                 (return (list (car (or expected actual)) expected actual)))))))

(defun is-plan (expected-form actual-plan)
  "Check that ACTUAL-PLAN reads as EXPECTED-FORM, reporting the first window
whose entry differs."
  (let ((difference (plan-difference expected-form (plan-literal actual-plan))))
    (is (null difference) "plan differs at ~S: expected ~S, got ~S"
        (first difference) (second difference) (third difference))))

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
