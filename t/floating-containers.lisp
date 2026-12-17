;;;; A float that holds a container (SL-038): the tree commands act in it as they do
;;;; in the tiles, and with the whole float selected they act on its box. What each
;;;; command does is ruled in RFC-003.

(in-package #:orrery/tests)

(def-suite* floating-containers :in :unit)

(defun float-tree-wm (form focus &key (tiles '(share-h () x y)) (others '()))
  "A WM of 800 by 600 whose cell tiles TILES and floats, in *FLOAT-BOX*, the container of
the literal FORM and then OTHERS, items; the primary seat focuses FOCUS, windows, the
most recent last."
  (wm-with-output (make-test-wm :tree tiles :focus focus
                                :floating (apply #'floats-in-box
                                                 (list form) (mapcar #'list others)))
                  :out 800 600))

(defun floats-form (wm)
  "The literal for the floating list of WM's current cell."
  (floating-form (presented-cell wm)))

(defun first-float (wm)
  "The item of the first float of WM's current cell."
  (child-item (first (cell-floating (presented-cell wm)))))

(defun first-float-box (wm)
  "The box of the first float of WM's current cell, as (x y width height)."
  (let ((box (child-box (first (cell-floating (presented-cell wm))))))
    (list (rect-x box) (rect-y box) (rect-width box) (rect-height box))))

(defun selected-form (wm)
  "The literals for the items WM's seat has selected."
  (mapcar #'item-form (run-command wm #'orrery.commands::selected-run)))

(test select-parent-climbs-to-the-whole-float-and-no-further
  (let ((wm (float-tree-wm '(share-h () a b) '(a b))))
    (is (equal '(b) (selected-form wm)))
    (loop repeat 2
          do (run-command wm #'select-parent)
             (is (eq (first-float wm) (selected-container wm))))
    (run-command wm #'select-child)
    (is (equal '(b) (selected-form wm)))))

(test focusing-a-sibling-stays-in-the-float-and-selects-it
  (let ((wm (float-tree-wm '(share-h () a (share-v () b c)) '(b c a))))
    (run-command wm #'focus-next-sibling)
    (is (eq 'c (primary-focus wm)))
    (is (equal '((share-v () b c)) (selected-form wm)))))

(test commands-that-arrange-children-act-in-the-float
  (loop for (command . expected)
          in '((swap-previous (share-h () b a c))
               (promote (share-h () b a c))
               (rotate-next (share-h () c a b))
               (mirror (share-h () c b a))
               (cycle-rule (share-v () a b c)))
        do (with-manage-config
             (let* ((wm (float-tree-wm '(share-h () a b c) '(a b)))
                    (tiles (cell-tree (presented-cell wm))))
               (run-command wm command)
               (is (equal (list expected) (floats-form wm)) "~S" command)
               (is (eq tiles (cell-tree (presented-cell wm))) "~S edited the tiles" command)
               (is (equal '(b) (selected-form wm)) "~S lost the selection" command)))))

(test with-the-whole-float-selected-its-rule-changes-inside-and-it-moves-as-one
  (with-manage-config
    (let ((wm (select-up (float-tree-wm '(share-h () a b) '(a b)) 1))
          (*resize-step* 1/10))
      (run-command wm #'cycle-rule)
      (is (equal '(((share-v () a b))) (floats-form wm)))
      (let ((container (first-float wm)))
        (destructuring-bind (x y width height) (first-float-box wm)
          (run-command wm #'move-left)
          (is (eq container (first-float wm)))
          (is (eq container (selected-container wm)) "the float is selected no more")
          (destructuring-bind (x* . others) (first-float-box wm)
            (is (< x* x))
            (is (equal (list y width height) others))))
        (dolist (command '(swap-next promote))
          (run-command wm command)
          (is (eq container (first-float wm)) "~S" command))))))

(test a-window-moves-among-its-siblings-and-the-box-stays
  (with-manage-config
    (let ((wm (float-tree-wm '(share-h () a b) '(a b))))
      (run-command wm #'move-left)
      (is (equal '(((share-h () b a))) (floats-form wm)))
      (is (equal *float-box* (first-float-box wm)))
      (is (equal '(b) (selected-form wm))))))

(test a-move-across-the-rule-wraps-the-root-of-the-float-and-keeps-its-box-and-focus
  (with-manage-config
    (let ((wm (float-tree-wm '(share-h () a b c) '(a b))))
      (run-command wm #'move-up)
      (is (equal '(((share-v () b (share-h () a c)))) (floats-form wm)))
      (is (equal *float-box* (first-float-box wm)))
      (is (eq 'b (primary-focus wm)))
      (is (equal '(b) (selected-form wm))))))

(test a-root-the-float-sheds-leaves-the-float-selected
  ;; unlike the tiles' root, a float's collapses when one child is left in it
  (with-manage-config
    (let ((wm (select-up (float-tree-wm '(tabbed () (share-v () a b)) '(a b)) 2)))
      (is (eq (first-float wm) (selected-container wm)) "fixture: the float is selected")
      (run-command wm #'set-rule 'share-h)
      (is (equal '(((share-v () a b))) (floats-form wm)))
      (is (eq (first-float wm) (selected-container wm))))))

(test unwrap-is-refused-on-the-float-and-dissolves-a-container-in-it
  (let ((wm (select-up (float-tree-wm '(share-h () a (share-v () b c)) '(c b)) 1)))
    (run-command wm #'unwrap)
    (is (equal '(((share-h () a b c))) (floats-form wm)))
    (let ((stored (first-float wm)))
      (is (eq stored (selected-container wm)))
      (is (search "Cannot unwrap the root"
                  (first (warnings-from (lambda () (run-command wm #'unwrap))))))
      (is (eq stored (first-float wm))))))

(test cycle-root-rule-changes-the-tiles-from-inside-a-float
  (with-manage-config
    (let ((wm (float-tree-wm '(share-h () a b) '(a b))))
      (run-command wm #'cycle-root-rule)
      (is (equal '(share-v () x y) (cell-form wm)))
      (is (equal '(((share-h () a b))) (floats-form wm))))))

(test a-root-only-rule-is-refused-in-a-float
  (let ((wm (select-up (float-tree-wm '(share-h () a b) '(a b)) 1)))
    (is (= 1 (length (warnings-from
                      (lambda () (run-command wm #'set-rule 'run-h))))))
    (is (equal '(((share-h () a b))) (floats-form wm)))))

(test an-inner-edge-moves-the-weights-and-an-outer-edge-the-box
  (with-manage-config
    (let ((*resize-step* 1/10))
      (flet ((after (command)
               (let ((wm (float-tree-wm '(share-h () a b) '(a b))))
                 (run-command wm command)
                 (values (first (floats-form wm)) (first-float-box wm)))))
        (multiple-value-bind (form box) (after #'grow-left)
          (is (not (equal '((share-h () a b)) form)) "the inner edge moved no weight")
          (is (equal *float-box* box)))
        (multiple-value-bind (form box) (after #'grow-right)
          (is (equal '((share-h () a b)) form))
          (is (= (first *float-box*) (first box)))
          (is (< (third *float-box*) (third box))))
        (multiple-value-bind (form box) (after #'shrink-right)
          (is (equal '((share-h () a b)) form))
          (is (> (third *float-box*) (third box))))
        (is (< (fourth *float-box*) (fourth (nth-value 1 (after #'grow-down))))
            "no edge inside the float lies below b")))))

(test an-outer-edge-of-a-tile-moves-nothing
  (with-manage-config
    (let* ((wm (float-tree-wm '(share-h () a b) '(a y)))
           (stored (cell-tree (presented-cell wm))))
      (run-command wm #'grow-right)
      (is (eq stored (cell-tree (presented-cell wm))))
      (is (equal *float-box* (first-float-box wm))))))

(test a-run-in-a-float-groups-there
  (let ((wm (started (float-tree-wm '(share-h () a b c) '(c a)))))
    (run-command wm #'span-forward)
    (is (equal '(a b) (selected-form wm)))
    (run-command wm #'orrery.commands::group-span 'share-v)
    (is (equal '(((share-h () ((share-v () a b) 2) c))) (floats-form wm)))))

(test minimising-the-whole-float-folds-it-and-the-focus-leaves
  (let ((wm (select-up (float-tree-wm '(share-h () a b) '(x a b)) 1)))
    (run-command wm #'minimise)
    (is (equal '(((share-h () a b) :minimised :on)) (floats-form wm)))
    (is (eq 'x (primary-focus wm)))))

(test closing-asks-every-window-of-a-selected-float
  (let* ((names '(x a b))
         (by-name (apply #'windows-by-name names))
         (wm (select-up (float-tree-wm (sublis by-name '(share-h () a b))
                                       (windows-named '(a b) by-name)
                                       :tiles (sublis by-name '(share-h () x)))
                        1)))
    (apply #'register-windows wm (mapcar #'cdr by-name))
    (is (equal '(a b) (closes-asked wm)))))

(test a-container-of-a-float-does-not-move-to-another-context
  (let ((wm (select-up (float-tree-wm '(share-h () a b) '(a b)) 1)))
    (is (= 1 (length (warnings-from
                      (lambda () (run-command wm #'move-to-next-context))))))
    (is (equal '(((share-h () a b))) (floats-form wm)))))

;;; Floating and tiling

(defun toggled (wm)
  "WM after TOGGLE-FLOATING, as (TREE-FORM FLOATS-FORM)."
  (run-command wm #'toggle-floating)
  (list (cell-form wm) (floats-form wm)))

(defun toggle-wm (tiles focus levels)
  "A WM of 800 by 600 that tiles the literal TILES, a new window going last, whose seat
focuses FOCUS and has selected the container LEVELS above it."
  (let ((wm (wm-with-output (make-test-wm :tree tiles :focus (list focus)) :out 800 600)))
    (setf (context-new-window-policy (current-context wm)) :last)
    (select-up wm levels)))

(test a-selected-container-floats-as-one-and-comes-back-with-all-it-had
  (let* ((*style* (bare-float-style))
         (group '(master-stack (:ratio 3/5) (a 2) (:minimised b) (share-v () c d)))
         (wm (toggle-wm `(share-h () x ,group) 'c 2)))
    (is (equal (list '(share-h () x) `((,group))) (toggled wm)))
    (is (eq (first-float wm) (selected-container wm)) "the float is selected")
    (is (eq 'c (primary-focus wm)))
    (is (equal (list `(share-h () x ,group) '()) (toggled wm)))
    (is (equal (list group) (selected-form wm)))))

(test a-container-floats-from-where-it-was-drawn
  (let* ((*style* (bare-float-style))
         (wm (toggle-wm '(share-h () x (share-v () a b)) 'a 1)))
    (toggled wm)
    ;; the right half of 800 by 600, moved by the offset
    (is (equal '(416/800 16/600 400/800 600/600) (first-float-box wm)))))

(test the-root-floats-as-one-container-and-leaves-an-empty-root
  (let* ((*style* (bare-float-style))
         (wm (toggle-wm '(master-stack (:ratio 3/5) a (share-v () b c)) 'a 1))
         (root-id (container-id (cell-tree (presented-cell wm)))))
    (is (equal '((master-stack (:ratio 3/5)) (((master-stack (:ratio 3/5) a (share-v () b c)))))
               (toggled wm)))
    (is (equal root-id (container-id (cell-tree (presented-cell wm)))))
    (is (not (equal root-id (container-id (first-float wm)))))
    (is (eq (first-float wm) (selected-container wm)))))

(test a-scrolling-root-does-not-float
  (let* ((*style* (bare-float-style))
         (wm (toggle-wm '(run-h () a b) 'a 1))
         (stored (cell-tree (presented-cell wm))))
    (is (= 1 (length (command-warnings wm #'toggle-floating))))
    (is (eq stored (cell-tree (presented-cell wm))))
    (is (null (floats-form wm)))))

(test containers-selected-as-a-run-float-each-by-itself
  (let* ((*style* (bare-float-style))
         (wm (started (toggle-wm '(share-h () (share-v () a b) (share-v () c d) x) 'a 1))))
    (run-command wm #'span-forward)
    (is (equal '((share-h () x) (((share-v () a b)) ((share-v () c d)))) (toggled wm)))
    (is (null (seat-selection (wm-seat wm))))))

(test an-item-inside-a-float-becomes-a-tile
  (loop for (focus levels expected)
          in '((c 0 ((share-h () x c) (((share-h () a b)))))
               (c 1 ((share-h () x (share-v () b c)) ((a)))))
        do (let* ((*style* (bare-float-style))
                  (wm (float-tree-wm '(share-h () a (share-v () b c)) (list focus)
                                     :tiles '(share-h () x))))
             (setf (context-new-window-policy (current-context wm)) :last)
             (is (equal expected (toggled (select-up wm levels))))
             (is (eq focus (primary-focus wm))))))
