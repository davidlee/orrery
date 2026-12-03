;;;; Tree literal: write a layout tree as nested data, so a test reads at a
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

(defmacro is-tree (expected-form actual-tree)
  "Check that ACTUAL-TREE reads as EXPECTED-FORM, so a failure prints data."
  `(is (equal ,expected-form (tree-form ,actual-tree))))
