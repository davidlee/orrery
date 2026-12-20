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

(defun floating-container-wm (names focus)
  "An 800 by 600 WM whose cell tiles X and floats a SHARE-H container of NAMES,
windows, with FOCUS focused; returns (values WM BY-NAME TILES), BY-NAME as
WINDOWS-BY-NAME gives for X and NAMES."
  (let* ((by-name (apply #'windows-by-name (cons 'x names)))
         (form (sublis by-name (list* 'share-h '() names)))
         (wm (float-tree-wm form
                            (list (cdr (assoc focus by-name)))
                            :tiles (sublis by-name '(share-h () x))))
         (tiles (cell-tree (presented-cell wm))))
    (apply #'register-windows wm (mapcar #'cdr by-name))
    (values wm by-name tiles)))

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

(test moving-a-container-of-a-float-to-the-context-it-is-in-is-not-refused
  (let ((wm (select-up (float-tree-wm '(share-h () a b) '(a b)) 1)))
    (is (null (command-warnings wm #'move-to-context 1)))
    (is (equal '(((share-h () a b))) (floats-form wm)))))

(test a-container-of-a-float-does-not-move-to-another-context
  (let ((wm (select-up (float-tree-wm '(share-h () a b) '(a b)) 1)))
    (is (= 1 (length (warnings-from
                      (lambda () (run-command wm #'move-to-next-context))))))
    (is (equal '(((share-h () a b))) (floats-form wm)))))

(test pinning-a-window-of-a-float-leaves-its-container-as-a-plain-float
  (with-manage-config
    (let ((*style* (ringed-style)))
      (multiple-value-bind (wm by-name tiles) (floating-container-wm '(a b) 'b)
        (let ((a (cdr (assoc 'a by-name)))
              (b (cdr (assoc 'b by-name))))
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'pin-window)))
            (is (null warnings) "pin-window said ~S" warnings)
            (is (eq :moved outcome) "pin-window answered ~S" outcome))
          (is (eq tiles (cell-tree (presented-cell wm))) "the tiles changed")
          (is (equal (list a) (mapcar #'child-item (cell-floating (presented-cell wm))))
              "the source float is not the plain float a")
          (is (floating-in-p (pinned-context wm) b)
              "b does not float in the pinned context")
          (is (equal (list (pinned-context wm)) (window-contexts wm b))
              "b is not only in the pinned context")
          ;; Ringed style insets b's placement 3px; leaf-outset restores the
          ;; tile. In 800x600 the container floats at (200 150 400 300), and
          ;; share-h gives b its right half (400 150 200 300): 1/2 1/4 1/4 1/2.
          (is (equalp (rect 1/2 1/4 1/4 1/2)
                      (floating-box (pinned-cell wm) b))
              "b did not arrive in the box it occupied"))))))

(test sending-a-window-of-a-float-to-a-pad-leaves-its-container-as-a-plain-float
  (with-manage-config
    (let ((*pads* '())
          (*style* (ringed-style)))
      (multiple-value-bind (wm by-name tiles) (floating-container-wm '(a b) 'b)
        (let ((a (cdr (assoc 'a by-name)))
              (b (cdr (assoc 'b by-name))))
          (multiple-value-bind (warnings outcome)
              (warnings-from (lambda () (run-command wm #'send-to-pad "notes")))
            (is (= 1 (length warnings))
                "send-to-pad did not report the move once: ~S" warnings)
            (is (eq :moved outcome) "send-to-pad answered ~S, not :moved" outcome))
          (let ((pad (find-context wm "notes")))
            (is (not (null pad)) "send-to-pad made no pad")
            (is (and pad (floating-in-p pad b)) "b does not float in the pad")
            ;; The same right half of the container: 1/2 1/4 1/4 1/2.
            (is (equalp (rect 1/2 1/4 1/4 1/2)
                        (and pad (floating-box (context-cell pad) b)))
                "b did not arrive in the box it occupied"))
          (is (eq tiles (cell-tree (presented-cell wm))) "the tiles changed")
          (is (equal (list a) (mapcar #'child-item (cell-floating (presented-cell wm))))
              "the source float is not the plain float a"))))))

(test pinning-a-window-of-a-three-window-float-keeps-its-container
  (with-manage-config
    (multiple-value-bind (wm by-name tiles) (floating-container-wm '(a b c) 'b)
      (let ((b (cdr (assoc 'b by-name))))
        (multiple-value-bind (warnings outcome)
            (warnings-from (lambda () (run-command wm #'pin-window)))
          (is (null warnings) "pin-window said ~S" warnings)
          (is (eq :moved outcome) "pin-window answered ~S" outcome))
        (is (eq tiles (cell-tree (presented-cell wm))) "the tiles changed")
        (is (container-p (first-float wm)) "the source float is no longer a container")
        (is (equal '(((share-h () a c)))
                   (named-by-proxy (mapcar #'cdr by-name) (floats-form wm)))
            "the source float does not hold a and c")
        (is (floating-in-p (pinned-context wm) b)
            "b does not float in the pinned context")))))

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

;;; A run of siblings floats as one

(defun run-toggled (tiles focus &key (steps 1) (levels 0))
  "The WM of TOGGLE-WM for TILES, FOCUS and LEVELS after a run STEPS longer than its
anchor floated, and what TOGGLED answered."
  (let ((wm (started (toggle-wm tiles focus levels))))
    (loop repeat steps do (run-command wm #'span-forward))
    (values wm (toggled wm))))

(test a-run-floats-as-one-container-arranged-as-it-was
  (loop for (tiles focus steps expected)
          in '(((share-h () a (b 2) c) a 1 ((share-h () c) (((share-h () a (b 2))))))
               ((tabbed () a b c) a 1 ((tabbed () c) (((tabbed () a b)))))
               ((accordion () a b c) a 1 ((accordion () c) (((accordion () a b)))))
               ;; with its master, a master-stack; without, the stack's column
               ((master-stack (:ratio 3/5) a b c) a 1
                ((master-stack (:ratio 3/5) c) (((master-stack (:ratio 3/5) a b)))))
               ((master-stack () a b c) b 1 ((master-stack () a) (((share-v () b c)))))
               ;; a float does not scroll
               ((run-h () a b c) a 1 ((run-h () c) (((share-h () a b)))))
               ;; every child of the root
               ((share-h () a b) a 1 ((share-h ()) (((share-h () a b)))))
               ((run-h () a b) a 1 ((run-h ()) (((share-h () a b))))))
        do (let ((*style* (bare-float-style)))
             (is (equal expected (nth-value 1 (run-toggled tiles focus :steps steps)))
                 "~S" tiles))))

(test a-run-of-containers-floats-as-one
  (let ((*style* (bare-float-style)))
    (is (equal '((share-h () x) (((share-h () (share-v () a b) (share-v () c d)))))
               (nth-value 1 (run-toggled '(share-h () (share-v () a b) (share-v () c d) x)
                                         'a :levels 1))))))

(test a-floated-run-covers-its-tiles-is-selected-and-tiles-again-as-a-group
  (let* ((*style* (bare-float-style))
         (wm (run-toggled '(share-h () a b c d) 'b)))
    ;; the middle half of 800 by 600, moved by the offset
    (is (equal '(216/800 16/600 400/800 600/600) (first-float-box wm)))
    (is (eq (first-float wm) (selected-container wm)))
    (is (eq 'b (primary-focus wm)))
    (is (equal '((share-h () a d (share-h () b c)) ()) (toggled wm)))))

(test a-run-longer-than-the-screen-floats-no-wider-than-it
  (let* ((*style* (bare-float-style))
         (wm (run-toggled '(run-h (:width 1/2) a b c d) 'a :steps 2)))
    (destructuring-bind (x y width height) (first-float-box wm)
      (declare (ignore y))
      (is (equal '(0 1 1) (list x width height))))))

(test floating-the-selection-ends-selection-mode-and-not-shape-mode
  (let* ((*style* (bare-float-style))
         (wm (run-toggled '(share-h () a b c) 'a))
         (seat (wm-seat wm)))
    (is (eq '*root-keymap* (seat-keymap seat)))
    (enter-mode seat 'shape-mode)
    (run-command wm #'toggle-floating)
    (is (eq 'shape-mode (seat-keymap seat)))))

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

;;; Drawing

(defparameter *floated-tile* '(200 150 400 300)
  "The tile of *FLOAT-BOX* in 800 by 600 without padding.")

(defun float-plan (items &key (style (bare-float-style)) history (tiles '(share-h () x)))
  "The plan, in 800 by 600 under STYLE, of TILES and ITEMS, trees, windows or entries
\(ITEM . MARKS), floating in *FLOAT-BOX*, the windows of HISTORY focused, most recent
first."
  (evaluated-plan tiles :area (rect 0 0 800 600) :style style :history history
                        :floating (apply #'floats-in-box items)))

(defun chrome-but (plan kinds focused)
  "The chrome PLAN asks for with FOCUSED in focus, less that of KINDS and of x, a tile."
  (remove-if (lambda (item)
               (let ((key (chrome-item-key item)))
                 (or (member (chrome-key-kind key) kinds)
                     (eq 'x (chrome-key-window key)))))
             (desired-chrome plan (reported-sizes plan) #'title-of focused nil)))

(test a-floating-container-is-laid-out-in-the-tile-of-its-box
  (let ((plan (float-plan '(((share-h () a (share-v () b c)))))))
    (is (equal '(200 150 200 300) (window-form plan 'a)))
    (is (equal '(400 150 200 150) (window-form plan 'b)))
    (is (equal '(400 300 200 150) (window-form plan 'c)))
    (is (equal '(0 0 800 600) (window-form plan 'x)))))

(test floats-have-no-gaps-whatever-the-tiles-have
  (flet ((places (&rest gaps)
           (let ((plan (float-plan '(((share-h () a (share-v () b c))) (f))
                                   :style (apply #'bare-float-style gaps))))
             (mapcar (lambda (window) (window-form plan window)) '(a b c f)))))
    (is (equal '((200 150 200 300) (400 150 200 150) (400 300 200 150) (200 150 400 300))
               (places)))
    (is (equal (places) (places :inner-gap 20 :nested-gap 8)))))

(test a-tile-that-floats-keeps-its-size-and-leaves-its-gap-behind
  (dolist (form '(b (share-v () b c)))
    (let* ((style (bare-float-style :inner-gap 20))
           (tree (stamped `(share-h () a ,form)))
           (item (child-item (second (container-children tree))))
           (plan (evaluated-plan tree :area (rect 0 0 800 600) :style style)))
      ;; the right half less 10 on each side, moved by the offset of 16
      (is (equal '(426 26 380 580)
                 (rect-form (floating-tile (orrery.model::lifted-item-box plan item) (rect 0 0 800 600)
                                           (floating-style style))))))))

(test a-tabbed-float-shows-the-window-focused-last-in-it
  (dolist (history '((a b) (b a)))
    (let ((plan (float-plan '(((tabbed () a b))) :history history)))
      (dolist (window '(a b))
        (is (eq (eq window (first history))
                (placement-visible-p (plan-placement plan window))))))))

(test a-minimised-floating-container-is-one-bar
  (let* ((tree (stamped '(share-h () a b)))
         (plan (float-plan (list (list tree :minimised :on)) :style (barred-style))))
    (is (equal (list (list :strip tree))
               (mapcar (lambda (bar) (list (bar-kind bar) (bar-subject bar))) (plan-bars plan))))
    (is (notany (lambda (window) (placement-visible-p (plan-placement plan window))) '(a b)))
    (is (null (chrome-but plan '(:bar :frame) nil)))))

(test a-floating-tab-group-with-nothing-open-is-one-bar
  (let* ((tree (stamped '(tabbed () (:minimised a) (:minimised b))))
         (plan (float-plan (list (list tree)) :style (barred-style))))
    (is (equal (list (list :strip tree))
               (mapcar (lambda (bar) (list (bar-kind bar) (bar-subject bar)))
                       (plan-bars plan))))))

(test a-floating-container-looks-as-it-does-tiled
  ;; without gaps, but for its shadow, and whatever else floats
  (loop for (form . history) in '(((share-h () a b) b a)
                                  ((tabbed () a b) b a)
                                  ((share-h () a (tabbed () b c)) c a)
                                  ((accordion () a (share-h () b c)) a b)
                                  ((share-v () a (share-h () (tabbed () b) c)) x))
        do (dolist (style (list (barred-style) (barred-style :title-bars t :container-border 2)))
             (let* ((tree (stamped form))
                    (tiled (evaluated-plan tree :area (apply #'rect *floated-tile*)
                                                :style (floating-style style) :history history))
                    (floating (float-plan (list (list tree) '(f))
                                          :style style :history history))
                    (focused (first history)))
               (is (null (set-exclusive-or
                          (chrome-but tiled '(:shadow) focused)
                          (remove 'f (chrome-but floating '(:shadow) focused)
                                  :key (lambda (item)
                                         (chrome-key-window (chrome-item-key item))))
                          :test #'equalp))
                   "~S under titles ~A" form (style-title-bars style))))))

(test a-floating-container-casts-one-shadow-the-shadow-of-a-plain-float
  (let ((style (barred-style :float-shadow '((3 6) #x00000014))))
    (flet ((shadows (item)
             (let ((plan (float-plan (list (list item)) :style style :tiles '(share-h ()))))
               (loop for shadow in (chrome-of-kind :shadow
                                                   (desired-chrome plan (reported-sizes plan)
                                                                   #'title-of nil nil))
                     for (nil window dx dy) = (chrome-item-origin shadow)
                     for rect = (placement-rect (plan-placement plan window))
                     collect (list (+ dx (rect-x rect)) (+ dy (rect-y rect))
                                   (chrome-item-width shadow) (chrome-item-height shadow))))))
      (is (equal (shadows 'f) (shadows '(share-h () a (share-v () b c))))))))

(test a-floats-picture-is-of-that-float-alone
  ;; RV-245 F-1: a float's picture is a plan of the float alone, showing no
  ;; zoom, history, stacking or floating entry of another float.
  (let* ((container (tree-set-marks (stamped '(share-h () a b)) 'a
                                    (constantly '(:maximized :on))))
         (plan (show-in-output
                (float-plan (list (list container) 'f)
                            :history '(a f b x))))
         (pictures (orrery.model::plan-pictures plan))
         (container-picture (cdr (assoc container pictures)))
         (float-picture (cdr (assoc 'f pictures))))
    (is (equal '((a . :maximized)) (plan-zooms plan))
        "fixture: the container's window is zoomed")
    (is (equal '((a . :maximized)) (plan-zooms container-picture))
        "a container's picture lost its own window's zoom")
    (is (null (plan-zooms float-picture))
        "a plain float's picture shows another float's zoom")
    (is (equal '(a b) (plan-history container-picture))
        "a container's picture keeps another float's history")
    (is (equal '(f) (plan-history float-picture))
        "a plain float's picture keeps another float's history")
    (is (equal '(a b) (plan-stacking container-picture))
        "a container's picture keeps another float's stacking")
    (is (equal '(f) (plan-stacking float-picture))
        "a plain float's picture keeps another float's stacking")
    (is (eq container (plan-tree container-picture)))
    (is (null (plan-tree float-picture)))
    (is (null (plan-floating container-picture)))
    (is (equal '(f) (mapcar #'child-item (plan-floating float-picture)))
        "a plain float's picture keeps another float's entry")))

(test a-zoomed-float-leaves-every-float-of-its-tier-shadowless
  ;; RV-245 F-1: the tier's zoom, not a picture's, decides shadows: with one
  ;; float maximised, neither a plain float nor a floating container casts one.
  (let ((style (barred-style :float-shadow '((4) #x00000044))))
    (dolist (zoomed '(f a))
      (let* ((container (if (eq zoomed 'a)
                            (tree-set-marks (stamped '(share-h () a b)) 'a
                                            (constantly '(:maximized :on)))
                            (stamped '(share-h () a b))))
             (plan (show-in-output
                    (float-plan (list (if (eq zoomed 'f)
                                          (list 'f :maximized :on)
                                          'f)
                                      (list container))
                                :history (if (eq zoomed 'f) '(f a b) '(a f b))
                                :style style)))
             (floating (layer-plan plan :floating))
             (items (desired-chrome floating (reported-sizes floating)
                                    #'title-of zoomed nil)))
        (is (eq :maximized (plan-zoom-of floating zoomed))
            "fixture: ~S is not zoomed in the floating tier" zoomed)
        (is (null (chrome-of-kind :shadow items))
            "a float casts a shadow while ~S is zoomed" zoomed)))))

(test a-zoomed-float-leaves-the-tiles-of-a-whole-plan-their-shadows
  ;; RV-245 F-1: the floats' zoom is the floats' fact; the tiles picture of a plan
  ;; that floats a container judges its shadows by its own zooms.
  (let* ((plan (show-in-output
                (float-plan (list (list 'f :maximized :on)
                                  (list (stamped '(share-h () a b))))
                            :history '(f a b x)
                            :style (barred-style :float-shadow '((4) #x00000044)))))
         (items (desired-chrome plan (reported-sizes plan) #'title-of 'f nil)))
    (is (eq :maximized (plan-zoom-of plan 'f)) "fixture: f is not zoomed")
    (is (find 'x (chrome-of-kind :shadow items)
              :key (lambda (item) (chrome-key-window (chrome-item-key item))))
        "the tile x lost its shadow to a float's zoom")))

(test floats-stack-whole-the-one-focused-last-on-top
  (let* ((style (barred-style :title-bars t))
         (mint (counting-minter))
         (rear (stamped '(share-h () a b) mint))
         (front (stamped '(tabbed () c d) mint)))
    (loop for (history . order) in '(((c a) (f) (a b) (c d))
                                     ((b c) (f) (c d) (a b))
                                     ((f d b) (a b) (c d) (f)))
          for plan = (float-plan (list (list rear) '(f) (list front))
                                 :style style :history history)
          for pictures = (orrery.model::plan-pictures plan)
          for parts = (chrome-parts plan (reported-sizes plan) #'title-of
                                    (first history) nil)
          for floats = (loop for (float . picture) in pictures
                             for part in parts
                             when float
                               collect (list float
                                             (mapcar #'car (plan-windows picture))
                                             (mapcar #'chrome-item-key part)))
          for raised = (loop for operation in (stack-operations plan parts (first history))
                             for key = (second operation)
                             for entry = (if (eq :top (first operation))
                                             (find-if (lambda (entry)
                                                        (member key (second entry)))
                                                      floats)
                                             (find-if (lambda (entry)
                                                        (member key (third entry) :test #'equal))
                                                      floats))
                             collect (first entry))
          do (flet ((places (windows)
                      (let ((float (first (find-if
                                           (lambda (entry)
                                             (equal windows (second entry)))
                                           floats))))
                        (loop for subject in raised
                              for place from 0
                              when (eq subject float) collect place))))
               (loop for (lower higher) on (mapcar #'places order)
                     while higher
                     do (is (< (reduce #'max lower)
                               (reduce #'min higher))
                            "~S: ~S" history raised))))))

(test each-floating-containers-chrome-raises-with-its-own-picture
  ;; RV-245 F-9: STACK-OPERATIONS zips PLAN-PICTURES with the tier's parted
  ;; chrome, so a float's rings and bars are raised with its own windows and
  ;; before the next picture's.
  (let* ((style (barred-style :title-bars t))
         (rear (stamped '(share-h () a b)))
         (front (stamped '(tabbed () c d)))
         (plan (float-plan (list (list rear) (list front))
                           :tiles '(share-h ()) :style style :history '(a c)))
         (pictures (orrery.model::plan-pictures plan))
         (parts (chrome-parts plan (reported-sizes plan) #'title-of 'a nil))
         (window-picture
          (loop for (float . picture) in pictures
                for index from 0
                when float
                  append (loop for (window) in (plan-windows picture)
                               collect (cons window index))))
         (key-picture
          (loop for (float) in pictures
                for part in parts
                for index from 0
                when float
                  append (loop for item in part
                               collect (cons (chrome-item-key item) index))))
         (classes
          (loop for operation in (stack-operations plan parts 'a)
                for key = (second operation)
                collect (ecase (first operation)
                          (:top (cdr (assoc key window-picture)))
                          (:raise-chrome (cdr (assoc key key-picture)))))))
    (is (member 1 classes) "fixture: the rear container raised nothing")
    (is (member 2 classes) "fixture: the front container raised nothing")
    (loop for (float . picture) in pictures
          for part in parts
          do (dolist (item (chrome-of-kind :ring part))
               (is (plan-placement picture (chrome-key-window (chrome-item-key item)))
                   "a ring of ~S is chrome of another picture than ~S's"
                   (chrome-key-window (chrome-item-key item)) float)))
    (is (equal classes (sort (copy-list classes) #'<))
        "a float's chrome is raised with another picture: ~S" classes)))

(test every-shown-window-of-a-floating-container-is-raised
  (let* ((plan (float-plan (list (list (stamped '(share-h () a (tabbed () b c))))) :history '(c a)))
         (raised (loop for (kind window) in (stack-operations plan (list '() '() '()) 'c)
                       when (eq :top kind) collect window)))
    (is (equal '(a c) (sort raised #'string<)))))

(test a-maximised-window-of-a-float-hides-the-rest-of-it
  (let* ((tree (stamped '(share-h () (tabbed () a b) c)))
         (plan (show-in-output
                (show-floating (evaluated-plan '(share-h () x) :area *wide-area* :history '(c a))
                               (list (child (tree-set-marks tree 'c (constantly '(:maximized :on)))
                                            1 '() nil (apply #'rect *float-box*)))
                               '(c a)))))
    (is (eq :maximized (plan-zoom-of plan 'c)))
    (is (placement-visible-p (plan-placement plan 'x)))
    (is (not (placement-visible-p (plan-placement plan 'a))))
    (is (equal '(x) (loop for entry in (remove-if-not #'container-entry-visible-p
                                                      (plan-containers plan))
                          append (item-windows (container-entry-container entry)))))))

(test focusing-sideways-crosses-from-one-float-to-another-and-grouping-does-not
  (let* ((*style* (bare-float-style))
         (wm (wm-with-output
              (make-test-wm :tree '(share-h () x) :focus '(c b)
                            :floating '(((share-h () a b d) (0 0 1/2 1)) (c (1/2 0 1/2 1))))
              :out 800 600)))
    (run-command wm #'focus-right)
    (is (eq 'd (primary-focus wm)))
    (run-command wm #'group-right)
    (is (equal '(((share-h () a b d)) (c)) (floats-form wm)))
    (run-command wm #'group-left)
    (is (equal '(((share-h () a ((share-h () b d) 2))) (c)) (floats-form wm)))
    (run-command wm #'focus-right)
    (is (eq 'c (primary-focus wm)))))

;;; Where a new window goes (RFC-003, R2)

(defun adopted-into (wm &key (policy :after-focused) minimised-p)
  "WM after it adopts a new window n under POLICY, one whose client asked to be minimised
when MINIMISED-P, as (TREE-FORM FLOATS-FORM), n in them by its name."
  (let ((new (identified-window 'n :adopted-p nil)))
    (setf (orrery.wm::window-minimize-requested-p new) minimised-p
          (context-new-window-policy (current-context wm)) policy)
    (register-windows wm new)
    (adopt-windows wm)
    (subst 'n new (list (cell-form wm) (floats-form wm)))))

(test a-new-window-enters-the-float-that-holds-the-focus-by-the-policy
  (loop for (policy expected) in '((:after-focused (share-h () a (share-v () b n c)))
                                   (:first-in-focused (share-h () a (share-v () n b c)))
                                   (:first (share-h () n a (share-v () b c)))
                                   (:last (share-h () a (share-v () b c) n)))
        do (let* ((wm (float-tree-wm '(share-h () a (share-v () b c)) '(x b)))
                  (box (first-float-box wm)))
             (is (equal `((share-h () x y) ((,expected))) (adopted-into wm :policy policy))
                 "~S" policy)
             (is (equal box (first-float-box wm)) "~S moved the box" policy)
             (is (eq (first (wm-windows wm)) (primary-focus wm)) "~S" policy))))

(test a-split-in-a-float-places-the-next-new-window-there
  (let ((wm (float-tree-wm '(share-h () a b) '(b a))))
    (run-command wm #'split-down)
    (is (equal '((share-h () x y) (((share-h () (share-v () a n) b)))) (adopted-into wm)))))

(test a-new-window-joins-the-tiles-from-a-tile-and-floats-from-a-plain-float
  (loop for (focus . expected) in '((x (share-h () x n y) (((share-h () a b)) (p)))
                                    (p (share-h () x y) (((share-h () a b)) (p) (n))))
        do (let ((wm (float-tree-wm '(share-h () a b) (list 'a 'x focus) :others '(p))))
             (is (equal expected (adopted-into wm)) "from ~S" focus)
             (is (eq (first (wm-windows wm)) (primary-focus wm)) "from ~S" focus))))

(test a-window-opened-with-the-keyboard-on-a-pin-floats-by-the-float-beneath
  (let* ((wm (float-tree-wm 'p '(p)))
         (pins (context-cell (pinned-context wm))))
    (add-floating pins (child 'k 1 '() nil (apply #'rect *float-box*)))
    (setf (seat-focus (wm-seat wm) pins) 'k)
    (is (eq 'k (keyboard-focus (wm-seat wm) wm)) "fixture: the pin has the keyboard")
    (is (equal '((share-h () x y) ((p) (n))) (adopted-into wm)))
    (is (equal '(k) (cell-windows pins)))))

(defun pasted-from (wm &rest windows)
  "WM after it pastes WINDOWS, identified ones, which no context holds."
  (apply #'register-windows wm windows)
  (setf (wm-copied-windows wm) windows)
  (run-command wm #'paste-windows)
  wm)

(test windows-pasted-from-a-floating-container-or-a-split-float-join-it
  (let ((n (identified-window 'n))
        (p (identified-window 'p)))
    (is (equal `(((share-h () a ,n b)))
               (let ((*new-window-policy* :after-focused))
                 (floats-form (pasted-from (float-tree-wm '(share-h () a b) '(a)) n)))))
    (let ((wm (float-tree-wm p (list p))))
      (run-command wm #'split-right)
      (is (equal `(((share-h () ,p ,n))) (floats-form (pasted-from wm n)))))))

(test a-split-plain-float-takes-the-next-new-window-beside-it-in-its-box
  (loop for (command expected) in '((split-right (share-h () p n)) (split-left (share-h () n p))
                                    (split-down (share-v () p n)) (split-up (share-v () n p)))
        do (let* ((p (identified-window 'p))
                  (wm (float-tree-wm p (list 'x p)))
                  (box (first-float-box wm)))
             (run-command wm command)
             (is (equal `((share-h () x y) ((,expected))) (subst 'p p (adopted-into wm)))
                 "~S" command)
             (is (equal box (first-float-box wm)) "~S" command)
             (is (eq (first (wm-windows wm)) (primary-focus wm)) "~S" command))))

(test a-split-on-a-float-lapses-when-the-focus-has-left-it
  (let ((wm (float-tree-wm 'p '(x p))))
    (run-command wm #'split-right)
    (setf (seat-focus (wm-seat wm) (presented-cell wm)) 'x)
    (is (equal '((share-h () x n y) ((p))) (adopted-into wm)))))

(test a-split-maximised-float-keeps-its-mark-on-the-window
  (let* ((p (identified-window 'p))
         (wm (float-tree-wm p (list p)))
         (cell (presented-cell wm)))
    (edit-marks cell p (constantly '(:maximized :on)))
    (run-command wm #'split-right)
    (adopted-into wm)
    (is (container-p (first-float wm)) "fixture: p shares its float")
    (is (equal '(:maximized :on)
               (occurrence-marks (cell-tree cell) (cell-floating cell) p)))))

(test a-window-minimised-before-adoption-enters-the-float-and-leaves-the-focus
  (let ((wm (float-tree-wm '(share-h () a b) '(a))))
    (is (equal '((share-h () x y) (((share-h () a (:minimised n) b))))
               (adopted-into wm :minimised-p t)))
    (is (eq 'a (primary-focus wm)))))

(test an-attached-window-joins-the-tiles-whatever-has-the-focus
  (let ((wm (float-tree-wm '(share-h () a b) '(x a)))
        (window (identified-window 'n)))
    (register-windows wm window)
    (attach-to-context wm (wm-seat wm) (list window) (current-context wm))
    (is (member window (tree-windows (cell-tree (presented-cell wm)))))
    (is (equal '(((share-h () a b))) (floats-form wm)))))
