;;;; Trees walked and read by the tests, independently of the walks under test.

(in-package #:orrery/tests)

(defun tree-children (tree)
  "Every child of TREE, depth first, containers' children after their own."
  (mapcan (lambda (child)
            (cons child (when (container-p (child-item child))
                          (tree-children (child-item child)))))
          (container-children tree)))

(defun tree-containers (tree)
  "TREE and every container below it, depth first."
  (cons tree (mapcan (lambda (child)
                       (let ((item (child-item child)))
                         (and (container-p item) (tree-containers item))))
                     (container-children tree))))

(defun tree-container-ids (tree)
  "The id of TREE's root and of every container below it."
  (mapcar #'container-id (tree-containers tree)))

(defun item-at (tree &rest path)
  "The item of TREE reached by the child indices of PATH."
  (reduce (lambda (item index) (child-item (nth index (container-children item))))
          path :initial-value tree))

(defun literal-windows (form)
  "The windows of the container literal FORM, in order, by a walk of the data:
independent of the tree structs and of tree-windows."
  (loop for child-form in (cddr form)
        for item = (if (weighted-form-p child-form) (first child-form) child-form)
        append (if (consp item) (literal-windows item) (list item))))

(defun is-marks (expected actual)
  "Check that ACTUAL is a valid marks plist giving each key the mark EXPECTED
does, whatever the key order."
  (is (marks-p actual) "~S is not marks" actual)
  (dolist (key '(:fullscreen :maximized :minimised))
    (is (eq (getf expected key) (getf actual key))
        "~S: expected ~S, got ~S" key expected actual)))
