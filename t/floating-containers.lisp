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
          (is (floating-in-p wm (pinned-context wm) b)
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
            (is (and pad (floating-in-p wm pad b)) "b does not float in the pad")
            ;; The same right half of the container: 1/2 1/4 1/4 1/2.
            (is (equalp (rect 1/2 1/4 1/4 1/2)
                        (and pad (floating-box (cell-of wm pad) b)))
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
        (is (floating-in-p wm (pinned-context wm) b)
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
        do (with-master-left
             (let ((*style* (bare-float-style)))
               (is (equal expected (nth-value 1 (run-toggled tiles focus :steps steps)))
                   "~S" tiles)))))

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
         (pins (pinned-cell wm)))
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

;;; With the keyboard on an overlay, a pad or the pins (IMP-265)

(defparameter *overlay-roles* '(:pinned :pad))

(defun overlay-wm (role focus &rest floats)
  "A FLOAT-TREE-WM whose base floats p, last focused there, and whose overlay of ROLE floats
FLOATS, items, and has the keyboard on FOCUS; returns (values WM CONTEXT)."
  (let* ((wm (float-tree-wm 'p '(p)))
         (seat (wm-seat wm))
         (context (ecase role
                    (:pinned (pinned-context wm))
                    (:pad (ensure-pad "pad" wm)))))
    (add-floats (cell-of wm context) (apply #'floats-in-box (mapcar #'list floats)))
    (when (eq role :pad)
      (summon-pad context seat wm))
    (setf (seat-focus seat (cell-of wm context)) focus)
    (is (eq focus (keyboard-focus seat wm)) "fixture: the ~(~A~) has no keyboard" role)
    (values wm context)))

(defun overlay-floats (wm context)
  "The literal for the floats of CONTEXT, n in them for the window WM met last."
  (subst 'n (first (wm-windows wm)) (floating-form (cell-of wm context))))

(defparameter *base-as-built* '((share-h () x y) ((p)))
  "What ADOPTED-INTO answers of an OVERLAY-WM's base when no window entered it.")

(test a-new-window-joins-the-overlay-group-that-has-the-keyboard-and-takes-it
  (dolist (role *overlay-roles*)
    (let ((*new-window-policy* :after-focused))
      (multiple-value-bind (wm context) (overlay-wm role 'j '(share-h () j k))
        (is (equal *base-as-built* (adopted-into wm)) "~S" role)
        (is (equal '(((share-h () j n k))) (overlay-floats wm context)) "~S" role)
        (is (eq (first (wm-windows wm)) (keyboard-focus (wm-seat wm) wm)) "~S" role)))))

(test a-split-in-an-overlay-puts-the-next-new-window-on-that-side-once
  (loop for (command lone grouped)
          in '((split-right (share-h () j n) (share-h () j n k))
               (split-up (share-v () n j) (share-h () (share-v () n j) k)))
        do (dolist (role *overlay-roles*)
             (loop for (float expected) in `((j ,lone) ((share-h () j k) ,grouped))
                   do (multiple-value-bind (wm context) (overlay-wm role 'j float)
                        (run-command wm command)
                        (is (equal *base-as-built* (adopted-into wm))
                            "~S ~S ~S" role command float)
                        (is (equal `((,expected)) (overlay-floats wm context))
                            "~S ~S ~S" role command float)
                        (is (null (cell-hint (cell-of wm context)))
                            "~S ~S ~S" role command float))))))

(test a-lone-float-of-an-overlay-takes-no-new-window-unless-split
  (dolist (role *overlay-roles*)
    (multiple-value-bind (wm context) (overlay-wm role 'j 'j)
      ;; the second split cancels the first
      (run-command wm #'split-right)
      (run-command wm #'split-right)
      (is (equal '((share-h () x y) ((p) (n))) (adopted-into wm)) "~S" role)
      (is (equal '((j)) (overlay-floats wm context)) "~S" role))))

(test an-arrival-in-an-overlay-leaves-the-split-pending-beneath
  (dolist (role *overlay-roles*)
    (let ((wm (overlay-wm role 'j '(share-h () j k))))
      (set-hint (presented-cell wm) 'p :left)
      (adopted-into wm)
      (is (equal '(p :left) (hint-data (cell-hint (presented-cell wm)))) "~S" role))))

(test a-window-with-no-focus-to-take-joins-an-overlay-group-and-leaves-the-keyboard
  (dolist (role *overlay-roles*)
    (let ((*new-window-policy* :last))
      (multiple-value-bind (wm context) (overlay-wm role 'j '(share-h () j k))
        (adopted-into wm :minimised-p t)
        (is (equal '(((share-h () j k (:minimised n)))) (overlay-floats wm context)) "~S" role)
        (is (eq 'j (keyboard-focus (wm-seat wm) wm)) "~S" role))
      (multiple-value-bind (wm context) (overlay-wm role 'j '(share-h () j k))
        (setf (orrery.wm::wm-quiet-adoption-p wm) t)
        (adopted-into wm)
        (is (equal '(((share-h () j k n))) (overlay-floats wm context)) "~S" role)
        (is (eq 'j (keyboard-focus (wm-seat wm) wm)) "~S" role)))))

(test a-claimed-window-and-one-that-floats-pass-an-overlay-group-by
  (dolist (role *overlay-roles*)
    (multiple-value-bind (wm context) (overlay-wm role 'j '(share-h () j k))
      (orrery.wm::add-window-claim :n (constantly t) (current-context wm) :wm wm)
      (is (equal '((share-h () x y) ((p) (n))) (adopted-into wm)) "~S: claimed" role)
      (is (equal '(((share-h () j k))) (overlay-floats wm context)) "~S: claimed" role))
    (multiple-value-bind (wm context) (overlay-wm role 'j '(share-h () j k))
      (let ((orrery.wm::*new-window-floats-p* (constantly t))
            (new (identified-window 'n :adopted-p nil)))
        (orrery.wm::remember-box new (rect 0 0 1/4 1/4))
        (register-windows wm new)
        (adopt-windows wm)
        (is (cell-holds-window-p (presented-cell wm) new) "~S: floats" role)
        (is (equal '(((share-h () j k))) (overlay-floats wm context)) "~S: floats" role)))))

(test windows-pasted-with-the-keyboard-on-an-overlay-go-where-new-ones-would
  (dolist (role *overlay-roles*)
    (let ((*new-window-policy* :after-focused)
          (n (identified-window 'n))
          (m (identified-window 'm)))
      (multiple-value-bind (wm context) (overlay-wm role 'j '(share-h () j k))
        (pasted-from wm n m)
        (is (equal `(((share-h () j ,n ,m k))) (floating-form (cell-of wm context)))
            "~S" role)
        (is (equal *base-as-built* (list (cell-form wm) (floats-form wm))) "~S" role)
        (is (eq n (keyboard-focus (wm-seat wm) wm)) "~S" role))
      (multiple-value-bind (wm context) (overlay-wm role 'j 'j)
        (pasted-from wm n)
        (is (equal '((j)) (floating-form (cell-of wm context))) "~S: lone" role)
        (is (equal `((p) (,n)) (floats-form wm)) "~S: lone" role)))))

(test following-into-an-overlay-that-would-tile-the-window-is-refused
  (let* ((wm (float-tree-wm 'p '(p)))
         (window (identified-window 'n))
         (pins (pinned-context wm)))
    (register-windows wm window)
    (is (= 1 (length (warnings-from
                      (lambda ()
                        (attach-to-cell wm (wm-seat wm) (list window)
                                        (cell-of wm pins) :follow t))))))
    (is (null (cell-windows (cell-of wm pins))))))

;;; A whole float moves to another context (SL-045). Windows, seats and places are
;;; SEATED-WM's; the first seat commands, and a second is watched.

(defun moving-wm (float &rest seated-wm-options)
  "A SEATED-WM of SEATED-WM-OPTIONS whose base floats FLOAT alone, in *TRAVEL-BOX*. By
default the base tiles x, \"there\" tiles y, and two seats remember nothing (:HISTORIES)."
  (let* ((histories (getf seated-wm-options :histories '(() ())))
         (wm (apply #'seated-wm histories :floats (list float)
                    (append (alexandria:remove-from-plist seated-wm-options :histories)
                            '(:tree (share-h () :x) :there (share-h () :y)))))
         (window (first (item-windows (first-float wm)))))
    (setf (floating-box (presented-cell wm) window) (apply #'rect *travel-box*))
    wm))

(defun place-context (wm place)
  "The context of WM whose cell is PLACE's (PLACE-CELL)."
  (cell-context wm (place-cell wm place)))

(defun move-whole (wm from to &optional (item (child-item (first (cell-floating
                                                                   (place-cell wm from))))))
  "Move ITEM, by default the first float of FROM, from the place FROM to the place TO, for
WM's first seat."
  (move-float-to-cell wm (wm-seat wm) item
                      (cell-of wm (place-context wm to)) (cell-of wm (place-context wm from))))

(defun move-named (wm from to name)
  "Move the window NAME from the place FROM to the place TO, for WM's first seat."
  (move-window-to-cell wm (wm-seat wm) (called wm name)
                          (cell-of wm (place-context wm to)) (cell-of wm (place-context wm from))))

(defun context-floats (wm context)
  "The floating literal of CONTEXT's cell, windows by name."
  (named-by-proxy (wm-windows wm) (floating-form (cell-of wm context))))

(defun floated-in (wm place)
  "The floating literal of WM's PLACE, windows by name."
  (context-floats wm (place-context wm place)))

(defun last-float (wm place)
  "The item of the last float WM's PLACE stores."
  (child-item (first (last (cell-floating (place-cell wm place))))))

(defun stored-state (wm)
  "All that a move, or the settling of a pad operation, may write in WM: what each cell
stores, and each seat's history, pointer and switch. Compare with EQUAL."
  (list (mapcar (lambda (context)
                  (let ((cell (cell-of wm context)))
                    (list (cell-tree cell) (cell-floating cell))))
                (all-contexts wm))
        (mapcar (lambda (seat)
                  (list (seat-stored-history seat) (seat-stored-cell seat) (seat-switch seat)))
                (wm-seats wm))))

(test a-group-moves-whole-with-its-rule-weights-marks-and-box
  ;; The pins and the pad draw no tiles: the group floats there all the same.
  (dolist (to '(:there :pins :pad))
    (let* ((group '(master-stack (:ratio 3/5) (:a 2) :b (:c 3)))
           (wm (moving-wm group))
           (b (called wm :b))
           (id (container-id (first-float wm))))
      (mark-in-cell (presented-cell wm) b :maximized :on)
      (multiple-value-bind (outcome arrived) (move-whole wm :base to)
        (is (eq :moved outcome))
        (is (eq (last-float wm to) arrived) "the move did not name what ~S stores" to)
        (is (equal id (container-id arrived)) "the group arrived in ~S under a new id" to))
      (is (equal `((,group)) (floated-in wm to)))
      (is (equal *travel-box* (floating-box-form wm (place-context wm to) b))
          "the group changed its box on the way to ~S" to)
      (is (equal '(:on) (marks-in-cells wm b :maximized)) "b lost its zoom mark in ~S" to)
      (is (null (floated-in wm :base)) "the source still floats the group"))))

(test a-group-arrives-open
  (loop for (from to) in '(((share-h () :a (:minimised :b) :c) (share-h () :a :b :c))
                           ((share-h () :a (:minimised (tabbed () :b (:minimised :c))))
                            (share-h () :a (tabbed () :b :c))))
        for wm = (moving-wm from)
        do (move-whole wm :base :there)
           (is (equal `((,to)) (floated-in wm :there)))))

(test a-group-takes-no-focus-in-the-move-itself
  ;; Neither whole nor where b alone arrives, a held.
  (loop for (tree . history) in '(((share-h () :x) :x :b :a) ((share-h () :x :a) :x :b))
        for wm = (seated-wm '(((:there :a :b) (:base :x))) :tree tree :there '(share-h () :y)
                            :there-floats '((share-h () :a :b)))
        do (is (eq :moved (move-whole wm :there :base)))
           (is (equal history (place-history (wm-seat wm) wm :base))
               "a group that came to the current context took the focus from x")))

(test a-lone-float-moves-as-it-did
  (let* ((wm (moving-wm :a :histories '(((:there :y) (:base :a :x)) ())))
         (seat (wm-seat wm))
         (a (called wm :a)))
    (mark-in-cell (presented-cell wm) a :maximized :on)
    (loop for (from to history) in '((:base :there (:y :a)) (:there :base (:a :x)))
          do (is (equal (list :moved a)
                        (multiple-value-list (move-named wm from to :a))))
             (is (equal '((:a :maximized :on)) (floated-in wm to)))
             (is (equal *travel-box* (floating-box-form wm (place-context wm to) a)))
             (is (null (floated-in wm from)))
             (is (equal history (place-history seat wm to))
                 "a took the wrong place in the focus history of ~S" to))))

(test a-window-that-moves-alone-is-named-by-the-move
  ;; A tile, a window of a group to a context that draws tiles, and to one that does not.
  (loop for (name to) in '((:x :there) (:a :there) (:a :pad))
        for wm = (moving-wm '(share-h () :a :b :c))
        do (is (equal (list :moved (called wm name))
                      (multiple-value-list (move-named wm :base to name))))
           (is (equal (list name) (place-history (wm-seat wm) wm to))
               "~S to ~S: the seat does not remember it there" name to)))

;;; The destination holds some of the windows already

(test an-overlapping-group-leaves-out-what-the-destination-holds
  (loop for (from held to outcome)
          in '(((share-h () (:a 2) (:b 3) (:c 4)) ()
                ((share-h () (:a 2) (:b 3) (:c 4))) :moved)
               ((share-h () (:a 2) (:b 3) (:c 4)) (:b) ((share-h () (:a 2) (:c 4))) :moved)
               ((share-h () (:a 2) (:b 3) (:c 4)) (:b :c) (:a) :moved)
               ((share-h () (:a 2) ((share-v () :b (:c 3)) 4)) (:b)
                ((share-h () (:a 2) (:c 4))) :moved)
               ((share-h () (:a 2) ((tabbed () :b (:c 3)) 4)) (:b)
                ((share-h () (:a 2) ((tabbed () (:c 3)) 4))) :moved)
               ((share-h () (:a 2) ((tabbed () :b) 4)) (:a) (:b) :moved)
               ((share-h () :a :b :c) (:a :b :c) () :detached)
               (:a (:a) () :detached))
        for wm = (moving-wm from :there `(share-h () :y ,@held))
        do (multiple-value-bind (warnings result)
               (warnings-from (lambda () (multiple-value-list (move-whole wm :base :there))))
             (is (null warnings) "~S over ~S warned: ~S" from held warnings)
             (is (equal (cons outcome (and to (list (last-float wm :there)))) result)
                 "~S over ~S answered ~S" from held result))
           (is (equal (and to (list to)) (floated-in wm :there))
               "~S over ~S left ~S" from held (floated-in wm :there))
           (when to
             (is (equal *travel-box*
                        (floating-box-form
                         wm (place-context wm :there)
                         (first (item-windows (last-float wm :there)))))
                 "~S over ~S changed its box" from held))
           (is (null (floated-in wm :base)) "~S over ~S stayed in the source" from held)
           (is (equal `(share-h () :y ,@held) (cell-proxy-form (place-cell wm :there)))
               "~S over ~S moved a held window" from held)))

(test a-held-window-opens-and-its-minimised-sibling-stays
  ;; b is held, tiled or floating, in a minimised container whose other window, s, is
  ;; minimised itself.
  (loop for held in '((:there (share-h () :y (:minimised (share-v () (:minimised :b)
                                                          (:minimised :s)))))
                      (:there-floats ((share-v () (:minimised :b) (:minimised :s)))))
        for wm = (apply #'moving-wm '(share-h () :a :b)
                        :histories '(((:there :y) (:base :a :b :x)) ()) held)
        for there = (place-cell wm :there)
        for b = (called wm :b)
        do (when (cell-floating there)
             (edit-marks there (last-float wm :there) (constantly '(:minimised :on))))
           (mark-in-cell there b :maximized :on)
           (is (equal '(:b :s) (suppressed-names (place-cell wm :there)))
               "fixture: b and s are not both hidden")
           (move-whole wm :base :there)
           (is (equal '(:s) (suppressed-names (place-cell wm :there))))
           (is (equal '(:on) (marks-in-cells wm b :maximized)) "b lost its zoom mark")
           (is (equal '(:y :a) (place-history (wm-seat wm) wm :there))
               "the destination remembers a window that did not arrive")
           (is (equal '(:a) (first (last (floated-in wm :there)))))))

(test a-group-held-whole-opens-in-the-destination
  (let ((wm (moving-wm '(share-h () :a :b)
                       :there '(share-h () :y (:minimised :a) (:minimised (tabbed () :b))))))
    (is (eq :detached (move-whole wm :base :there)))
    (is (null (suppressed-names (place-cell wm :there))))))

(test an-overlap-keeps-nothing-minimised
  (let ((wm (moving-wm '(share-h () :a (:minimised :b)) :there '(share-h () :y :a))))
    (move-whole wm :base :there)
    (is (equal '((:b)) (floated-in wm :there)))))

(test a-window-shown-only-through-an-embed-is-not-held
  (let* ((group '(share-h () :a :b))
         (wm (moving-wm group :there '(share-h () :y :a))))
    (move-whole wm :base :pad)
    (place-embed wm (place-context wm :there))
    (is (member (called wm :a) (held-windows wm (presented-cell wm)))
        "fixture: the base does not show a")
    (move-whole wm :pad :base)
    (is (equal `((,group)) (floated-in wm :base)))))

;;; Histories

(test arrivals-are-remembered-in-the-order-the-source-used-them
  ;; To a context, to the shown pad, which owns the windows as soon as it holds them, and
  ;; to the hidden pad while a third context used them the other way round, and later.
  (loop for (to shown there . history) in '((:there t (share-h () :y) (:there :y))
                                            (:pad t (share-h () :y) (:pad :p))
                                            (:pad nil (share-h () :a :b)
                                             (:pad :p) (:there :b :a)))
        for wm = (moving-wm '(share-h () :a :b) :there there :pads '(:p))
        for seat = (wm-seat wm)
        do (setf (pad-shown-p wm) shown)
           (loop for (place . names) in (cons '(:base :a :b) history)
                 do (focus-in-order seat (place-cell wm place)
                                    (mapcar (lambda (name) (called wm name)) names)))
           (move-whole wm :base to)
           (is (equal (if (eq to :there) '(:y :b :a) '(:p :b :a)) (place-history seat wm to))
               "~S~:[, hidden,~;~] remembers the arrivals in another order" to shown)))

(test another-seat-loses-the-source-and-gains-nothing
  ;; Whoever commands, and when no seat does.
  (dolist (commands-p '(t nil))
    (let* ((wm (moving-wm '(share-h () :a :b)
                          :histories '(() ((:there :y) (:base :x :a :b)))))
           (two (second (wm-seats wm))))
      (move-float-to-cell wm (and commands-p (wm-seat wm)) (first-float wm)
                             (cell-of wm (place-context wm :there))
                             (cell-of wm (place-context wm :base)))
      (is (equal '(:x) (mapcar #'window-proxy (history-windows (seat-stored-history two)
                                                               (presented-cell wm)))))
      (is (equal '(:y) (place-history two wm :there)))
      (is (equal (and commands-p '(:a :b)) (place-history (wm-seat wm) wm :there))))))

;;; Refusals

(test a-group-move-to-a-foreign-context-signals-and-changes-nothing
  (let* ((wm (moving-wm '(share-h () :a :b) :histories '(((:base :a :b)) ((:base :x :a)))))
         (foreign (current-context (make-test-wm)))
         (base (place-context wm :base))
         (before (stored-state wm)))
    (loop for (destination source) in (list (list foreign base) (list base foreign)
                                            (list foreign foreign))
          do (signals error
               (move-float-to-cell wm (wm-seat wm) (first-float wm)
                                   (cell-of wm destination) (cell-of wm source)))
             (signals error
               (move-window-to-cell wm (wm-seat wm) (called wm :x)
                                    (cell-of wm destination) (cell-of wm source)))
             (is (equal before (stored-state wm))))))

(defun refused-p (wm from to &optional (item (last-float wm from)))
  "True when WM refuses, with one warning, to move ITEM from FROM to TO."
  (multiple-value-bind (warnings result) (warnings-from (lambda () (move-whole wm from to item)))
    (and (null result) (= 1 (length warnings)))))

(test a-group-with-an-unattachable-window-does-not-move
  (let* ((wm (moving-wm '(share-h () :a :b) :histories '(((:base :a :b)) ()))))
    (setf (window-closed-p (called wm :b)) t)
    (let ((before (stored-state wm)))
      (is (refused-p wm :base :there))
      (is (eq :unchanged (move-whole wm :base :base))
          "a move that goes nowhere looked at the windows")
      (is (equal before (stored-state wm))))))

(test only-a-whole-float-moves-whole
  (let* ((wm (moving-wm '(share-h () :a (share-v () :b :c))))
         (before (stored-state wm)))
    (dolist (item (list (called wm :x) (called wm :a)
                        (tree-container-of (first-float wm) (called wm :b))))
      (is (refused-p wm :base :there item) "~S moved as a whole float" item)
      (is (eq :unchanged (move-whole wm :base :base item))
          "a move that goes nowhere looked at the item")
      (is (equal before (stored-state wm))))))

;;; Departures (DEC-284), watched on the second seat, which gives no command

(test a-group-leaving-or-entering-a-pad-settles-another-seat
  ;; The seat previews b, which comes to show in another cell. The detach by itself keeps
  ;; such a switch (FORGET-OCCURRENCES): only the departures end it. A group moves, or b
  ;; alone, or DETACH-HELD is called by itself.
  (loop with group = '(share-h () :a :b)
        for (how from to outcome . places)
          in `((:group :base :pad :moved :floats (,group))
               (:group :pad :base :moved :pads (,group))
               (:group :pad :there :moved :pads (,group) :pins (:a :b))
               (:window :base :pad :moved :floats (,group))
               (:window :pad :pins :detached :pads (,group) :pins (:a :b))
               (:detach :pad :pins :detached :pads (,group) :pins (:a :b)))
        for wm = (apply #'seated-wm `(() ((,from :b :a)))
                        :tree '(share-h () :x) :there '(share-h () :y) places)
        for b = (called wm :b)
        for two = (start-switching (second (wm-seats wm)) (place-cell wm from))
        do (is (eq b (keyboard-focus two wm)) "fixture: the seat does not preview b")
           (is (eq outcome
                   (ecase how
                     (:group (move-whole wm from to))
                     (:window (move-named wm from to :b))
                     (:detach (detach-held wm (list (called wm :a) b)
                                           (cell-of wm (place-context wm to))
                                           (cell-of wm (place-context wm from)))))))
           (is (not (member (showing-cell b wm) (list nil (place-cell wm from))))
               "fixture: b does not show in another cell")
           (is (null (seat-switch two)) "~S, ~S to ~S, kept the preview" how from to)))

(test a-group-entering-a-pad-leaves-the-preview-of-another-window
  (let* ((wm (moving-wm '(share-h () :a :b) :tree '(share-h () :x :z)
                        :histories '(() ((:base :x :z)))))
         (two (start-switching (second (wm-seats wm)) (presented-cell wm)))
         (switch (seat-switch two)))
    (is (not (null switch)) "fixture: no switch is pending")
    (is (eq :moved (move-whole wm :base :pad)))
    (is (eq switch (seat-switch two)))))

(test the-last-group-to-leave-a-pad-takes-no-keyboard-with-it
  (let* ((wm (seated-wm '(() ((:base :x) (:pad :a :b)))
                        :tree '(share-h () :x) :there '(share-h () :y)
                        :pads '((share-h () :a :b))))
         (two (second (wm-seats wm))))
    (is (eq (place-cell wm :pad) (seat-stored-cell two))
        "fixture: the seat's keyboard is not in the pad")
    (move-whole wm :pad :there)
    (is (null (seat-stored-cell two)))
    (is (equal (list (called wm :x) (presented-cell wm))
               (multiple-value-list (keyboard-focus two wm))))))

(test a-refused-group-move-settles-no-seat
  ;; Settling would change both seats: the first points to a hidden pad, and the second
  ;; previews a window that no shown cell shows.
  (let* ((wm (seated-wm '(() ()) :tree '(share-h () :x) :floats '((share-h () :a :b))
                                 :pads '((share-h () :c :d))))
         (pad (place-cell wm :pad)))
    (setf (pad-shown-p wm) nil)
    (dolist (seat (wm-seats wm))
      (focus-in-order seat pad (list (called wm :c) (called wm :d))))
    (start-switching (second (wm-seats wm)) pad)
    (dolist (name '(:b :d))
      (setf (window-closed-p (called wm name)) t))
    (let ((before (stored-state wm)))
      (is (eq :unchanged (move-whole wm :pad :pad)))
      (is (refused-p wm :base :pad) "a group with a closed window entered the pad")
      (is (refused-p wm :pad :base) "a group with a closed window left the pad")
      (is (refused-p wm :pad :base (called wm :c)) "part of a group left as a whole float")
      (is (refused-p wm :base :pad (called wm :x)) "a tile entered as a whole float")
      (is (equal before (stored-state wm)) "a move that did nothing settled a seat"))))

(test leaving-box-is-the-box-a-window-occupies
  ;; Two equal windows side by side in the float's box, with no gap or border, take half
  ;; each, in the current context's cell and in another's.
  (with-zero-style
    (let ((wm (moving-wm '(share-h () :a :b) :histories '(((:base :x :a)))
                                             :there-floats '((share-h () :c :d)))))
      (flet ((box-of (name &optional (place :base))
               (let ((box (orrery.wm:leaving-box wm (place-cell wm place) (called wm name))))
                 (and box (rect-form box)))))
        (loop for ((x y width height) place left right) in `((,*travel-box* :base :a :b)
                                                             (,*float-box* :there :c :d))
              do (is (equal (list x y (/ width 2) height) (box-of left place)))
                 (is (equal (list (+ x (/ width 2)) y (/ width 2) height)
                            (box-of right place))))
        (mark-minimised wm :base :b)
        (is (null (box-of :b)) "a minimised window has no box")
        (without-area wm)
        (is (null (box-of :a)) "no box without an area")))))

;;; The commands that move a selection to another context, given a floating container
;;; (SL-045). The first seat, whose keyboard is on a, commands.

(defun select-group (wm how)
  "Select the whole of the float that holds the keyboard: as its container (:CONTAINER),
or as the run (:RUN) of all its children, of which the keyboard has the first of two."
  (ecase how
    (:container (select-up wm 1))
    (:run (run-command (started wm) #'span-forward))))

(defun group-command-wm (&rest moving-wm-options)
  "A MOVING-WM of MOVING-WM-OPTIONS whose base floats (share-h () (:a 2) :b), the
keyboard of its one seat on a, by default."
  (apply #'moving-wm (getf moving-wm-options :float '(share-h () (:a 2) :b))
         (append (alexandria:remove-from-plist moving-wm-options :float)
                 '(:histories (((:base :x :b :a)))))))

(test a-floating-container-moves-to-another-context-whole
  ;; To "there", and from there back home by the commands that go to the previous context.
  (loop with group = '((share-h () (:a 2) :b))
        for (command . arguments) in '((move-to-context "there") (move-to-next-context)
                                       (carry-to-context "there") (carry-to-next-context)
                                       (move-to-previous-context)
                                       (carry-to-previous-context))
        for back-p = (member command '(move-to-previous-context carry-to-previous-context))
        for carry-p = (member command '(carry-to-context carry-to-next-context
                                        carry-to-previous-context))
        do (dolist (how '(:container :run))
             (let* ((wm (group-command-wm))
                    (home (place-context wm :base))
                    (there (place-context wm :there)))
               (select-group wm how)
               (when back-p (run-command wm #'carry-to-next-context))
               (destructuring-bind (from to) (if back-p (list there home) (list home there))
                 (is (eq from (current-context wm)) "fixture: ~S starts elsewhere" command)
                 (is (null (apply #'command-warnings wm command arguments))
                     "~S of a ~S warned" command how)
                 (is (equal (list group) (context-floats wm to)) "~S of a ~S" command how)
                 (is (null (context-floats wm from)) "~S of a ~S left it" command how)
                 (is (equal *travel-box* (floating-box-form wm to (called wm :b)))
                     "~S of a ~S changed the box" command how)
                 (is (eq (if carry-p to from) (current-context wm))
                     "~S of a ~S: the current context" command how))))))

(test a-whole-float-to-a-new-name-makes-the-context
  (loop for (command carry-p) in '((move-to-context nil) (carry-to-context t))
        do (dolist (how '(:container :run))
             (let* ((wm (group-command-wm))
                    (home (current-context wm)))
               (select-group wm how)
               (is (null (command-warnings wm command "web")) "~S of a ~S warned" command how)
               (let ((web (find-context wm "web")))
                 (is (equal '(((share-h () (:a 2) :b))) (context-floats wm web))
                     "~S of a ~S" command how)
                 (is (null (context-floats wm home)) "~S of a ~S left it" command how)
                 (is (eq (if carry-p web home) (current-context wm))
                     "~S of a ~S: the current context" command how))))))

(test move-to-context-takes-a-whole-float-to-a-hidden-pad-and-no-tiles
  (let ((wm (group-command-wm)))
    (setf (pad-shown-p wm) nil)
    (select-group wm :container)
    (is (null (command-warnings wm #'move-to-context "pad")))
    (is (equal '(((share-h () (:a 2) :b))) (floated-in wm :pad)))
    (is-false (pad-shown-p wm)))
  (let ((wm (seated-wm '(((:base :a))))))
    (setf (pad-shown-p wm) nil)
    (select-group wm :run)
    (is-refused-unchanged wm "draws no tiles" #'move-to-context "pad")
    (is-false (pad-shown-p wm))))

;;; Part of a floating container

(defun select-part (wm how)
  "SELECT-GROUP the windows a and b as HOW, which must not be the whole float."
  (select-group wm how)
  (is (equal '(:a :b) (mapcar #'window-proxy
                              (run-command wm #'orrery.commands::selected-run-windows)))
      "fixture: a and b are not selected")
  (is (not (eq (first-float wm) (selected-container wm))) "fixture: the whole is selected"))

(test part-of-a-float-does-not-change-context-and-makes-none
  ;; "there" holds a, so that b alone would have to arrive.
  (loop for (float how) in *float-parts*
        do (loop for (command . arguments)
                   in '((move-to-context "there") (move-to-context "web") (move-to-next-context)
                        (carry-to-context "there") (carry-to-context "web")
                        (carry-to-next-context))
                 for wm = (group-command-wm :float float :there '(share-h () :y :a))
                 for home = (current-context wm)
                 do (select-part wm how)
                    (let ((selection (seat-selection (wm-seat wm))))
                      (apply #'is-refused-unchanged
                             wm "only a whole floating container, or one window of it"
                             command arguments)
                      (is (eq selection (seat-selection (wm-seat wm)))
                          "~S changed the selection" command)
                      (is (eq home (current-context wm)) "~S went elsewhere" command)))))

(test part-of-a-float-leaves-for-a-context-that-holds-it-all
  ;; A sequence context that tiles them, and the pad; b opens there.
  (loop for (float how rest) in *float-parts*
        do (loop for (command name . places)
                   in '((move-to-context "there" :there (share-h () :y :a (:minimised :b)))
                        (move-to-context "pad" :pads ((share-h () :a (:minimised :b))))
                        (carry-to-context "there" :there (share-h () :y :a (:minimised :b))))
                 for wm = (apply #'group-command-wm :float float places)
                 for home = (current-context wm)
                 for to = (find-context wm name)
                 do (setf (pad-shown-p wm) nil)
                    (select-part wm how)
                    (is (null (command-warnings wm command name)) "~S ~S warned" command name)
                    (is (equal rest (context-floats wm home)) "~S ~S: ~S" command name float)
                    (dolist (window (list (called wm :a) (called wm :b)))
                      (is (equal (list to) (window-contexts wm window))
                          "~S ~S: ~S" command name float))
                    (is (null (cell-suppressed-windows (cell-of wm to)))
                        "~S ~S opened nothing" command name)
                    (when (eq command 'carry-to-context)
                      (is (eq to (current-context wm)))
                      (is (equal '(:a) (keyboards wm)))
                      (is (null (seat-selection (wm-seat wm)))
                          "a carry selected windows it did not bring")))))

(test part-of-a-float-leaving-a-pad-settles-another-seat
  ;; The second seat previews b, which comes to show in the pins; the third has its keyboard
  ;; in the pad, whose c no seat can focus.
  (let* ((wm (seated-wm '(((:base :x) (:pad :a)) ((:pad :b :a)) ((:base :x) (:pad :a)))
                        :tree '(share-h () :x) :there '(share-h () :y :a :b) :pins '(:b)
                        :pads '((share-h () :a :b (:minimised :c)))))
         (two (start-switching (second (wm-seats wm)) (place-cell wm :pad)))
         (three (third (wm-seats wm))))
    (is (eq (called wm :b) (keyboard-focus two wm)) "fixture: the seat does not preview b")
    (is (eq (place-cell wm :pad) (seat-stored-cell three)) "fixture: no pointer to the pad")
    (select-group wm :run)
    (is (null (command-warnings wm #'move-to-context "there")))
    (is (equal '((:c :minimised :on)) (floated-in wm :pad)))
    (is (null (seat-switch two)) "the preview of b outlived its place in the pad")
    (is (null (seat-stored-cell three)))
    (is (eq (called wm :x) (keyboard-focus three wm)))))

(test a-closed-window-keeps-a-group-where-it-is-and-makes-no-context
  ;; b is closed: in a whole float, and in part of one that "there" holds.
  (loop for (float how) in (cons '((share-h () :a :b) :container) *float-parts*)
        do (dolist (command '(move-to-context carry-to-context))
             (dolist (name '("web" "there"))
               (let ((wm (group-command-wm :float float :there '(share-h () :y :a :b))))
                 (select-group wm how)
                 (setf (window-closed-p (called wm :b)) t)
                 (is-refused-unchanged wm "is not an adopted, open window"
                                       command name))))))

(test a-part-of-a-float-to-a-position-no-context-has-is-told-so
  (let ((wm (group-command-wm :float '(share-h () :a :b :c))))
    (select-part wm :run)
    (is-refused-unchanged wm "names no context" #'move-to-context 99)))

(test floating-items-that-go-nowhere-show-no-floats
  ;; Part of a float, one window of which is closed: to its own context, which looks at
  ;; neither, and from the pins to the current context, which refuses.
  (loop for (place outcome texts) in '((:floats :unchanged 0) (:pins nil 1))
        for wm = (seated-wm '(((:base :x))) :tree '(share-h () :x)
                                            place '((share-h () :a :b :c)))
        for base = (current-context wm)
        for source = (if (eq place :pins) (pinned-context wm) base)
        do (setf (tier-shown-p :floats wm) nil
                 (window-closed-p (called wm :b)) t)
           (multiple-value-bind (warnings result)
               (warnings-from
                (lambda ()
                  (run-command wm #'orrery.commands::move-floating-items
                               (list (called wm :a) (called wm :b)) base source)))
             (is (eq outcome result) "from ~S" place)
             (is (= texts (length warnings)) "from ~S: ~S" place warnings))
           (is-false (tier-shown-p :floats wm) "from ~S" place)))

;;; What follows a carry

(test a-carried-group-stays-selected-and-carries-again
  (dolist (how '(:container :run))
    (let* ((wm (group-command-wm))
           (home (place-context wm :base))
           (there (place-context wm :there)))
      (setf (context-floats-shown-p there) nil)
      (select-group wm how)
      (loop for (command from to) in (list (list #'carry-to-next-context home there)
                                           (list #'carry-to-previous-context there home))
            do (is (null (command-warnings wm command)))
               (is (eq to (current-context wm)))
               (is-true (tier-shown-p :floats wm))
               (is (every (lambda (name) (fresh-visible-p wm (called wm name))) '(:a :b))
                   "the group a ~S carried is not in view" how)
               (is (equal (list (called wm :a) (cell-of wm to))
                          (multiple-value-list (keyboard-focus (wm-seat wm) wm))))
               (is (eq (first-float wm) (selected-container wm))
                   "the group a ~S carried is not outlined" how)
               (is (null (context-floats wm from)))))))

(test a-carry-outlines-no-group-it-did-not-move
  ;; "there" holds a in a group of its own: with nothing arriving, one window, and a group.
  (loop for (float group arrived)
          in '(((share-h () :a :b) (share-h () :a :b :s) ())
               ((share-h () :a :b) (share-h () :a :s) ((:b)))
               ((share-h () :a (share-h () :b :c)) (share-h () :a :s) (((share-h () :b :c)))))
        for wm = (group-command-wm :float float :there-floats (list group))
        do (select-group wm :container)
           (run-command wm #'carry-to-context "there")
           (is (equal `((,group) ,@arrived) (floated-in wm :base)))
           (is (equal '(:a) (keyboards wm)))
           (is (null (seat-selection (wm-seat wm))) "~S over ~S" float group)))

(test a-group-carried-out-of-a-pad-into-the-current-context-is-outlined-there
  ;; Not when a tiles there already, and only b arrives.
  (loop for (tree floats outlined-p) in '(((share-h () :x) ((share-h () :a :b)) t)
                                          ((share-h () :x :a) (:b) nil))
        for wm = (seated-wm '(((:base :x) (:pad :b :a))) :tree tree
                            :pads '((share-h () :a :b)))
        do (select-group wm :container)
           (is (null (command-warnings wm #'carry-to-context 1)))
           (is (equal (mapcar #'list floats) (floated-in wm :base)))
           (is (equal (list (called wm :a) (presented-cell wm))
                      (multiple-value-list (keyboard-focus (wm-seat wm) wm))))
           (is (eq (and outlined-p (first-float wm)) (selected-container wm)) "~S" tree)))

(test a-carry-a-shown-pin-covers-outlines-nothing
  (let* ((group '(share-h () :a :b))
         (wm (seated-wm '(((:base :x) (:pad :b :a))) :tree '(share-h () :x)
                        :there '(share-h () :y) :pads (list group) :pins '(:a)))
         (there (place-context wm :there)))
    (setf (context-floats-shown-p there) nil)
    (select-group wm :container)
    (is (null (command-warnings wm #'carry-to-context "there")))
    (is (eq there (current-context wm)))
    (is (equal `((,group)) (context-floats wm there)))
    (is-true (tier-shown-p :floats wm))
    (is (equal (list (called wm :a) (place-cell wm :pins))
               (multiple-value-list (keyboard-focus (wm-seat wm) wm))))
    (is (null (seat-selection (wm-seat wm))))))

(test carry-to-context-refuses-a-pad-and-the-pins
  ;; Whatever is selected: a whole float, part of one, one window of it.
  (loop for (float how) in (list* '((share-h () :a :b) :container)
                                  '((share-h () :a :b) nil)
                                  *float-parts*)
        do (dolist (place '(:pad :pins))
             (let* ((wm (group-command-wm :float float))
                    (home (current-context wm))
                    (seat (wm-seat wm)))
               (setf (pad-shown-p wm) nil)
               (when how (select-group wm how))
               (let ((selection (seat-selection seat)))
                 (is-refused-unchanged
                  wm (ecase place
                       (:pad "context \"pad\" is a pad; carry-to-pad carries there; nothing moved.")
                       (:pins "the pins show in every context; pin sends there; nothing moved."))
                  #'carry-to-context (place-context wm place))
                 (is (eq selection (seat-selection seat)))
                 (is (eq home (current-context wm)))
                 (is-false (pad-shown-p wm)))))))

(test carry-to-context-to-the-pad-the-keyboard-is-in-says-nothing
  (let ((wm (seated-wm '(((:pad :b :a))) :pads '((share-h () :a :b)))))
    (is (null (command-warnings wm #'carry-to-context "pad")))
    (is (equal '(((share-h () :a :b))) (floated-in wm :pad)))))

;;; A float that opens on a display without the focus is measured there.

(defun offset-pair-wm (&rest windows)
  "A WM with WINDOWS announced, on two displays: DP-1, 800 by 600, which has the focus, and
DP-2, 1600 by 900, to its right and lower: (values wm dp-2-cell)."
  (let ((wm (apply #'register-windows
                   (make-test-wm :outputs '(("DP-1" (0 0 800 600))
                                            ("DP-2" (800 100 1600 900))))
                   windows)))
    (values wm (cell-of wm (current-context wm) "DP-2"))))

(test a-window-that-floats-on-the-other-display-is-measured-there
  (let ((*style* (test-style :inner-gap 10)))
    (destructuring-bind (p w) (adopted-windows :p :w)
      (multiple-value-bind (wm far) (offset-pair-wm p w)
        (add-floats far (list (list p '(0 0 1/4 1/2))))
        (orrery.wm::open-float wm far w p '())
        ;; beside P, the gap of 10 away: 410 of DP-2's 1600
        (is (equalp (rect 41/160 0 1/4 1/2)
                    (child-box (floating-entry (cell-floating far) w))))))))

(test a-dialog-that-opens-on-the-other-display-is-measured-there
  (with-zero-style
    (let ((parent (adopted-window :p :p-node))
          (dialog (adopted-window :d :d-node 400 300)))
      (multiple-value-bind (wm far) (offset-pair-wm parent dialog)
        (tile-last far parent)
        (setf (window-parent dialog) parent)
        (arranged wm)
        (orrery.wm::open-dialog wm (first (wm-seats wm)) dialog (cell-of wm))
        ;; its client's 400 by 300, centred on the parent's tile, the whole of DP-2
        (is (equalp (rect 3/8 1/3 1/4 1/3)
                    (child-box (floating-entry (cell-floating far) dialog))))))))
