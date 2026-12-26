;;;; The selection's run in selection-mode (IMP-142): arrows move its far end,
;;;; a rule key groups it, space leaves keeping it, and Escape shrinks it.
;;;; The run is part of the selection, so it outlives the mode and the mode is
;;;; only a way to reach keys.

(in-package #:orrery/tests)

(def-suite* span-commands :in :unit)

(defparameter *tabbed-form* '(share-h () (tabbed () a b) d)
  "A tab group beside an open child: a run over both tabs commits inside it.")

(defun wm-run (wm &optional (seat (wm-seat wm)))
  "The literals for the items SEAT's selection covers in WM's current cell, in
sibling order."
  (mapcar #'item-form (call-with-selection #'selected-items seat (presented-cell wm))))

(defun run-anchor (wm &optional (seat (wm-seat wm)))
  "The item SEAT's run in WM extends from."
  (call-with-selection #'selected-item seat (presented-cell wm)))

;;; Starting

(test a-run-starts-at-the-focused-window-and-enters-its-mode
  (let* ((wm (started (history-wm '(share-h () a b c) 'a)))
         (seat (wm-seat wm)))
    (is (eq 'selection-mode (seat-keymap seat)))
    (is (equal '(a) (wm-run wm)) "a run of one, standing on the focus")))

(test a-run-starts-at-the-selection-and-runs-among-its-siblings
  (let* ((wm (outlined-wm *sibling-form* 'b 1))
         (container (selected-container wm)))
    (started wm)
    (is (eq 'selection-mode (seat-keymap (wm-seat wm))))
    (is (eq container (run-anchor wm))
        "the run stands on the container the selection stood for")
    (is (equal '((share-v () b c)) (wm-run wm)) "a run of one, on the selection")
    (run-command wm #'span-forward)
    (is (equal '((share-v () b c) d) (wm-run wm)))))

(test a-run-does-not-start-without-a-focus
  (let ((wm (started (command-wm '(share-h () a b) nil))))
    (is (not (seat-selecting-p (wm-seat wm))))
    (is (eq '*root-keymap* (seat-keymap (wm-seat wm))))))

(test a-run-on-an-only-child-stands-and-does-not-extend
  (let* ((wm (started (history-wm '(share-h () a) 'a)))
         (seat (wm-seat wm)))
    (is (eq 'selection-mode (seat-keymap seat)))
    (is (equal '(a) (wm-run wm)))
    (run-command wm #'span-forward)
    (run-command wm #'span-backward)
    (is (equal '(a) (wm-run wm)) "there is no sibling to move to")))

(test a-run-starts-with-the-root-selected-and-does-not-extend
  (let* ((wm (started (outlined-wm *sibling-form* 'a 1)))
         (seat (wm-seat wm)))
    (is (eq 'selection-mode (seat-keymap seat)))
    (is (equal (list (item-form (cell-tree (presented-cell wm)))) (wm-run wm)))
    (run-command wm #'span-forward)
    (is (equal (list (item-form (cell-tree (presented-cell wm)))) (wm-run wm)))))

(test a-run-does-not-start-while-a-float-has-the-focus
  (let* ((*style* (bare-float-style))
         (wm (layered-wm '(:a))))
    (take-focus (wm-seat wm) (window-in wm :f) wm)
    (is-true (run-command wm #'orrery.commands::plain-float-focused-p)
             "fixture: a float has the focus")
    (started wm)
    (is (not (seat-selecting-p (wm-seat wm))))
    (is (eq '*root-keymap* (seat-keymap (wm-seat wm))))))

;;; Extending

(test the-run-widens-away-from-its-anchor-and-narrows-back
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (is (eq 'a (run-anchor wm)) "the anchor stays where the run started")
    (is (equal '(a (share-v () b c)) (wm-run wm)) "and the far end moves")
    (run-command wm #'span-forward)
    (is (equal '(a (share-v () b c) d) (wm-run wm)))
    (run-command wm #'span-backward)
    (is (equal '(a (share-v () b c)) (wm-run wm)) "back towards the anchor")
    (is (eq 'selection-mode (seat-keymap seat)) "and the mode is still up")))

(test the-camera-follows-the-far-end-only-while-the-mode-is-up
  ;; the plan's inputs name the item the camera keeps in view (IMP-175)
  (let ((wm (started (history-wm '(share-h () a b c) 'a))))
    (flet ((followed () (plan-inputs-follow (plan-inputs wm))))
      (is (eq 'a (item-form (followed))) "a run of one ends at its anchor")
      (run-command wm #'span-forward)
      (is (eq 'b (item-form (followed))))
      (run-command wm #'leave-keymap)
      (is (null (followed)) "out of the mode, the camera follows the focus again"))))

(test the-run-stops-at-the-end-of-its-container
  (let* ((wm (started (history-wm *sibling-form* 'd)))
         (seat (wm-seat wm)))
    (dotimes (i 3) (run-command wm #'span-forward))
    (is (equal '(d) (wm-run wm)) "no wrap: the far end stays at the end")
    (run-command wm #'span-backward)
    (is (equal '((share-v () b c) d) (wm-run wm)))
    (dotimes (i 3) (run-command wm #'span-backward))
    (is (equal '(a (share-v () b c) d) (wm-run wm))
        "walking back to the container's other end takes the whole run")
    (is (eq 'selection-mode (seat-keymap seat)))))

(test extending-after-raising-spans-containers
  (let* ((wm (outlined-wm '(share-h () a (share-v () b c) d) 'b 1))
         (first (selected-container wm)))
    (started wm)
    (run-command wm #'span-forward)
    (is (equal (list (item-form first) 'd) (wm-run wm))
        "the run spans the selected container and its sibling")))

;;; Keeping the run through edits

(test a-run-is-kept-through-equalise-and-flips-with-mirror
  (let* ((wm (started (history-wm '(share-h () (a 2) b c) 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (is (equal '(a b) (wm-run wm)) "fixture: a and b")
    (run-command wm #'equalise)
    (is (equal '(a b) (wm-run wm)) "equalise keeps the run")
    (run-command wm #'mirror)
    (is (equal '(b a) (wm-run wm)) "mirror flips it")
    (is (eq 'selection-mode (seat-keymap seat)))))

;; the far end comes first here, so the anchor is not the run's first item
(test a-run-grown-backwards-is-kept-through-an-edit-too
  (let ((wm (started (history-wm '(share-h () a (b 2) c d) 'c))))
    (run-command wm #'span-backward)
    (run-command wm #'equalise)
    (is (equal '(b c) (wm-run wm)) "the edit keeps it")
    (run-command wm #'span-backward)
    (is (equal '(a b c) (wm-run wm)) "and its far end is still the one that moves")))

(test a-run-shrinks-to-its-anchor-when-a-rotation-parts-it
  (let* ((wm (started (history-wm '(share-h () a b c d) 'c)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (is (equal '(c d) (wm-run wm)) "fixture: c and d")
    (run-command wm #'rotate-next)
    (is (equal '(c) (wm-run wm)) "the rotation parted them: the anchor alone")
    (is (= 0 (selection-extent (seat-selection seat)
                               (cell-tree (presented-cell wm))
                               (seat-focus seat (presented-cell wm))
                               (seat-stored-history seat))))))

(test a-run-of-containers-takes-a-rule-on-the-container-holding-it
  (let ((*rules* *cycle-rules*)
        (tree '(share-h () a (share-v () (share-h () x y) (share-h () z w)) b)))
    (let* ((wm (started (outlined-wm tree 'x 1)))
           (seat (wm-seat wm)))
      (run-command wm #'span-forward)
      (is (= 2 (length (wm-run wm))) "fixture: two containers in the run")
      (run-command wm #'cycle-rule)
      (is (equal '(share-h () a (overlay () (share-h () x y) (share-h () z w)) b)
                 (cell-form wm))
          "the rule lands on the holder, not on a run member")
      (is (= 2 (length (wm-run wm))) "and the run survives the edit")
      (is (eq 'selection-mode (seat-keymap seat))))))

(test an-edit-in-the-mode-does-not-strand-it
  (let* ((wm (started (history-wm '(share-h () a b c) 'a)))
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (run-command wm #'span-forward)
    (edit-tree cell (lambda (tree) (tree-set-rule tree :root 'share-v)))
    (is (eq 'selection-mode (seat-keymap seat)) "fixture: the mode is still up")
    (run-command wm #'span-forward)
    (is (equal '(a b) (wm-run wm)) "extending starts again at the focus")))

;;; The commit

(test a-commit-of-one-window-changes-nothing-and-keeps-the-selection-it-had
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm))
         (selection (progn (run-command wm #'cancel-span)
                           (seat-selection (wm-seat (started wm))))))
    (is-true selection "fixture: a selection was made")
    (is (eq 'selection-mode (seat-keymap seat)) "fixture: the run started")
    (is (equal '(a) (wm-run wm)) "fixture: a run of one window")
    (run-command wm #'group-span 'master-stack)
    (is (equal *sibling-form* (cell-form wm)) "one window is nothing to group")
    (is (eq selection (seat-selection seat)) "the selection it had, kept")
    (is (eq '*root-keymap* (seat-keymap seat)) "and the mode still leaves")))

(test a-commit-of-a-run-groups-it-under-the-rule-key
  (let ((wm (started (history-wm *sibling-form* 'a))))
    (run-command wm #'span-forward)
    (run-command wm #'group-span 'share-v)
    (is (equal '(share-h () ((share-v () a (share-v () b c)) 2) d) (cell-form wm))
        "the run, the folded container included, under the rule key")))

(test a-commit-of-a-partial-run-under-the-containers-own-rule-nests
  (let ((wm (started (history-wm '(share-h () a (share-v () b c d) e) 'b))))
    (run-command wm #'span-forward)     ; b and c, two of the share-v container's three
    (run-command wm #'group-span 'share-v)
    (is (equal '(share-h () a (share-v () ((share-v () b c) 2) d) e) (cell-form wm)))))

(test a-commit-handles-ide-007s-case-with-the-focus-and-outline-where-it-promised
  ;; the first case: a and the folded tab group become one container, focus
  ;; stays on a, and the outline stands on the new group.
  (let* ((wm (started (history-wm '(accordion () a (tabbed () b c) d) 'a)))
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (run-command wm #'span-forward)
    (run-command wm #'group-span 'share-v)
    (let ((tree (cell-tree cell)))
      (is (equal '(accordion () (share-v () a (tabbed () b c)) d)
                 (tree-form tree)))
      (is (eq 'a (seat-focus seat cell)) "focus stays where the gesture began")
      (is (eq (second (lineage tree 'a)) (selected-container wm))
          "the outline stands on the new group")
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (not (seat-selecting-p seat))))))

(test a-commit-inside-a-tab-group-selects-the-new-container-not-the-tab-wrapper
  (let* ((wm (started (history-wm *tabbed-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)     ; a and b, both in the tab group
    (run-command wm #'group-span 'share-v)
    (let* ((tree (cell-tree (presented-cell wm)))
           (group (selected-container wm)))
      (is (equal '(share-h () (tabbed () (share-v () a b)) d) (tree-form tree)))
      (is (eq 'share-v (container-rule group)) "the new share-v")
      (is (eq (second (lineage tree 'a)) group) "level 1, not the tabbed at level 2")
      (is (not (seat-selecting-p seat))))))

(test a-root-only-rule-is-refused-and-the-run-stays
  (let ((wm (started (history-wm *sibling-form* 'a))))
    (run-command wm #'span-forward)
    (is (= 1 (length (command-warnings wm #'group-span 'run-h))))
    (is (equal *sibling-form* (cell-form wm)) "nothing grouped")
    (is (equal '(a (share-v () b c)) (wm-run wm)) "another rule may follow")
    (is (eq 'selection-mode (seat-keymap (wm-seat wm))))))

;;; Ending and surviving the mode

(test a-click-that-moves-focus-ends-the-mode-and-returns-to-root
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (user-focus seat 'd wm)
    (is (not (seat-selecting-p seat)))
    (is (eq '*root-keymap* (seat-keymap seat)))
    (run-command wm #'group-span 'share-v)
    (is (equal *sibling-form* (cell-form wm)) "and its keys no longer reach it")))

(test focusing-a-sibling-ends-the-mode-and-returns-to-root
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'focus-next-sibling)
    (is (not (seat-selecting-p seat)))
    (is (eq '*root-keymap* (seat-keymap seat)))))

(test a-context-switch-ends-the-mode-and-returns-to-root
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (orrery.wm::enter-context wm (current-context wm))
    (is (not (seat-selecting-p seat)))
    (is (eq '*root-keymap* (seat-keymap seat)))))

(test entering-another-mode-over-a-run-leaves-it-first
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (enter-mode seat '*test-sticky-keymap*)
    (is (eq '*test-sticky-keymap* (seat-keymap seat)) "the new mode is up")
    (is (not (seat-selecting-p seat)) "and the run's mode went with the old one")))

(test leaving-the-mode-keeps-the-run-and-cancel-shrinks-it
  (let* ((wm (started (history-wm '(share-h () a b c) 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (run-command wm #'leave-keymap)
    (is (eq '*root-keymap* (seat-keymap seat)))
    (is (equal '(a b) (wm-run wm)) "space keeps the run")
    (run-command wm #'start-span)
    (is (equal '(a b) (wm-run wm)) "starting again resumes it")
    (run-command wm #'cancel-span)
    (is (eq '*root-keymap* (seat-keymap seat)))
    (is (equal '(a) (wm-run wm)) "cancel shrinks it to the anchor")))

(test cancelling-a-run-of-containers-keeps-its-level
  (let ((wm (started (outlined-wm *sibling-form* 'b 1))))
    (run-command wm #'span-forward)
    (run-command wm #'cancel-span)
    (is (equal '((share-v () b c)) (wm-run wm)))))

(test starting-a-run-over-a-run-resumes-it
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (run-command wm #'start-span)
    (is (equal '(a (share-v () b c)) (wm-run wm)))
    (is (eq 'selection-mode (seat-keymap seat)))))

;;; Item commands over a run (IMP-141): the run acts as one item, and the edit
;;; keeps it. *ROW* (t/named-trees.lisp) is four children weighted apart,
;;; so a run sits in the middle of its container and a spread shows in the
;;; weights.

(test swap-next-on-a-run-exchanges-both-its-items-and-keeps-the-run
  (let ((wm (started (history-wm *row* 'b))))
    (run-command wm #'span-forward)
    (is (equal '(b c) (wm-run wm)) "fixture: a run of two")
    (run-command wm #'swap-next)
    (is (equal '(share-h () a (d 4) (b 2) (c 3)) (cell-form wm))
        "the run stepped past d as one item")
    (is (equal '(b c) (wm-run wm)) "the run stays on both its items")))

(test promote-on-a-run-goes-to-the-front-as-one-item-and-keeps-the-run
  (let ((wm (started (history-wm *row* 'b))))
    (run-command wm #'span-forward)
    (run-command wm #'promote)
    (is (equal '(share-h () (b 2) (c 3) a (d 4)) (cell-form wm)))
    (is (equal '(b c) (wm-run wm)))))

(test move-left-on-a-run-steps-the-pair-as-one-item-and-keeps-the-run
  (let ((wm (started (history-wm *row* 'b))))
    (run-command wm #'span-forward)
    (run-command wm #'move-left)
    (is (equal '(share-h () (b 2) (c 3) a (d 4)) (cell-form wm))
        "the two windows stepped left together")
    (is (equal '(b c) (wm-run wm)))))

(test grow-right-on-a-run-moves-its-shared-edge-and-keeps-the-run
  (let ((*resize-step* 1/10)
        (wm (started (history-wm *row* 'b))))
    (run-command wm #'span-forward)
    (run-command wm #'grow-right)
    (is (equal '(share-h () a (b 12/5) (c 18/5) (d 3)) (cell-form wm))
        "both of the run's windows grew, in proportion")
    (is (equal '(b c) (wm-run wm)))))

(test a-run-grown-backwards-grows-and-keeps-its-direction
  (let* ((*resize-step* 1/10)
         (wm (started (history-wm *row* 'c)))
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (run-command wm #'span-backward)
    (is (= -1 (selection-extent (seat-selection seat) (cell-tree cell)
                                (seat-focus seat cell)
                                (seat-stored-history seat)))
        "fixture: grown backwards from c to b")
    (run-command wm #'grow-right)
    (is (equal '(share-h () a (b 12/5) (c 18/5) (d 3)) (cell-form wm))
        "the backward run grows as one item")
    (is (equal '(b c) (wm-run wm)) "and keeps both its items")
    (run-command wm #'span-backward)
    (is (equal '(a b c) (wm-run wm)) "its far end is still the one that moves")))

;;; Grouping with the run (IMP-141): the selection, a run as one item, and its
;;; neighbour on the side make one new container. Finding the neighbour needs a
;;; plan, so these cells have an area, and the style is the test's own (STD-001).

(test group-right-with-a-container-outlined-takes-the-neighbour-not-its-windows
  (let ((*style* (make-style))
        (wm (select-up (make-test-wm :tree *sibling-form* :focus '(b)
                                     :area *plan-area*)
                       1)))
    (is (equal '(share-v () b c) (tree-form (selected-container wm)))
        "fixture: the container is outlined")
    (run-command wm #'group-right)
    (is (equal '(share-h () a ((share-h () (share-v () b c) d) 2)) (cell-form wm))
        "the container and its neighbour are one new container")
    (is (equal '(share-v () b c) (tree-form (selected-container wm)))
        "the outlined container stays selected, inside the new one")))

(test group-left-with-a-container-outlined-takes-its-left-neighbour
  (let ((*style* (make-style))
        (wm (select-up (make-test-wm :tree *sibling-form* :focus '(b)
                                     :area *plan-area*)
                       1)))
    (run-command wm #'group-left)
    (is (equal '(share-h () ((share-h () a (share-v () b c)) 2) d) (cell-form wm)))
    (is (equal '(share-v () b c) (tree-form (selected-container wm)))
        "the outlined container stays selected, inside the new one")))

(test group-right-with-a-run-makes-one-container-of-it-and-the-neighbour
  (let ((*style* (make-style))
        (wm (started (make-test-wm :tree *row* :focus '(b) :area *plan-area*))))
    (run-command wm #'span-forward)
    (is (equal '(b c) (wm-run wm)) "fixture: a run of two")
    (run-command wm #'group-right)
    (is (equal '(share-h () a ((share-h () (b 2) (c 3) (d 4)) 9)) (cell-form wm))
        "the run's items and the neighbour are children of one new container")
    (is (equal '(b c) (wm-run wm)) "the run stays on its items")))

(test a-folded-neighbour-joins-a-run-as-one-unit
  ;; a tab group is a strip only under a style with bars: BARRED-STYLE is the
  ;; test's own, never the shipped one (STD-001)
  (let ((*style* (barred-style))
        (wm (started (make-test-wm :tree '(accordion () x (a 2) (tabbed () b c) d)
                                   :focus '(x) :area *plan-area*))))
    (run-command wm #'span-forward)
    (is (equal '(x a) (wm-run wm)) "fixture: a run of two")
    (run-command wm #'group-down)
    ;; the run enters as one item, its windows sharing that item's weight
    (is (equal '(accordion () ((share-v () (x 1/3) (a 2/3) (tabbed () b c)) 3) d)
               (cell-form wm))
        "the folded container joined the run as one child, tabs and all")))

(test group-with-a-run-at-the-end-of-its-container-changes-nothing
  (let* ((*style* (make-style))
         (wm (started (make-test-wm :tree *row* :focus '(c) :area *plan-area*)))
         (tree (cell-tree (presented-cell wm))))
    (run-command wm #'span-forward)
    (is (equal '(c d) (wm-run wm)) "fixture: the run ends the row")
    (run-command wm #'group-right)
    (is (eq tree (cell-tree (presented-cell wm))) "nothing grouped")
    (is (equal '(c d) (wm-run wm)) "and the run is where it was")))

(test group-right-with-a-run-passes-over-the-runs-own-windows
  ;; b lies on a's right, but it is a member of the run: c is the neighbour
  (let ((*style* (make-style))
        (wm (started (make-test-wm :tree *row* :focus '(a) :area *plan-area*))))
    (run-command wm #'span-forward)
    (is (equal '(a b) (wm-run wm)) "fixture: a run of two")
    (run-command wm #'group-right)
    (is (equal '(share-h () ((share-h () a (b 2) (c 3)) 6) (d 4)) (cell-form wm))
        "c joined the run; b, a member, could not")))

;;; Unwrap over a run (IMP-141)

(test unwrap-over-a-run-of-containers-replaces-them-and-selects-their-parent
  (let ((wm (started (select-up (make-test-wm :tree *unwrapping-row* :focus '(a))
                                1))))
    (run-command wm #'span-forward)
    (is (= 2 (length (wm-run wm))) "fixture: two containers in the run")
    (run-command wm #'unwrap)
    (is (equal '(share-h () a b c d e) (cell-form wm))
        "both containers' children took their places")
    (is (eq (cell-tree (presented-cell wm)) (run-anchor wm))
        "the parent of the run's anchor is selected")))

(test unwrap-over-a-run-of-windows-changes-nothing
  (let* ((wm (started (history-wm *row* 'b)))
         (tree (cell-tree (presented-cell wm))))
    (run-command wm #'span-forward)
    (run-command wm #'unwrap)
    (is (eq tree (cell-tree (presented-cell wm))) "no container in the run to unwrap")
    (is (equal '(b c) (wm-run wm)))))

;;; group-span over one container (IMP-141): the rule lands on the container
;;; itself instead of making a new one.

(test group-span-with-one-container-outlined-sets-its-rule-and-keeps-it-selected
  (let* ((wm (select-up (make-test-wm :tree *sibling-form* :focus '(b)) 1))
         (seat (wm-seat wm)))
    (started wm)
    (is (equal '((share-v () b c)) (wm-run wm)) "fixture: a run of one container")
    (run-command wm #'group-span 'master-stack)
    (is (equal '(share-h () a (master-stack () b c) d) (cell-form wm))
        "the rule landed on the container")
    (is (equal '(master-stack () b c) (tree-form (selected-container wm)))
        "the container stays selected")
    (is (eq '*root-keymap* (seat-keymap seat)) "and the mode leaves")))

(test group-span-with-the-root-outlined-sets-the-roots-rule-and-keeps-it-selected
  (let* ((wm (select-up (make-test-wm :tree *sibling-form* :focus '(b)) 2))
         (seat (wm-seat wm)))
    (started wm)
    (run-command wm #'group-span 'run-h)
    (is (equal '(run-h () a (share-v () b c) d) (cell-form wm))
        "the root may take a root-only rule")
    (is (eq (cell-tree (presented-cell wm)) (run-anchor wm)) "the root stays selected")
    (is (eq '*root-keymap* (seat-keymap seat)))))

(test group-span-with-a-root-only-rule-below-the-root-is-refused-and-the-mode-stays
  (let* ((wm (select-up (make-test-wm :tree *sibling-form* :focus '(b)) 1))
         (seat (wm-seat wm)))
    (started wm)
    (is (= 1 (length (command-warnings wm #'group-span 'run-h))))
    (is (equal *sibling-form* (cell-form wm)) "nothing grouped")
    (is (equal '((share-v () b c)) (wm-run wm)) "the run stays")
    (is (eq 'selection-mode (seat-keymap seat)) "and so does the mode")))

;;; apply-rule (IMP-198): group-span for a run, set-rule for anything less.

(test apply-rule-groups-a-run-of-several
  (let ((wm (started (history-wm *sibling-form* 'a))))
    (run-command wm #'span-forward)
    (run-command wm #'apply-rule 'share-v)
    (is (equal '(share-h () ((share-v () a (share-v () b c)) 2) d) (cell-form wm)))))

(test apply-rule-with-one-window-sets-the-rule-of-the-container-holding-it
  (let ((wm (history-wm *sibling-form* 'b)))
    (run-command wm #'apply-rule 'tabbed)
    (is (equal '(share-h () a (tabbed () b c) d) (cell-form wm)))))

(test apply-rule-refuses-a-root-only-rule-below-the-root
  (let ((wm (history-wm *sibling-form* 'b)))
    (is (= 1 (length (command-warnings wm #'apply-rule 'run-h))))
    (is (equal *sibling-form* (cell-form wm)))))

;;; Every window selected (IMP-141): close-window and toggle-floating take the
;;; run's windows. These need windows river could name, so they are adopted, and
;;; close requests are recorded rather than sent.

(defun window-wm (form names focus &key floating (area *plan-area*))
  "A WM whose cell holds FORM, with each of NAMES, symbols, an adopted window of
that proxy; FOCUS names the windows its one seat focuses, most recent last;
FLOATING names those the cell floats; AREA is the output's. Every window is
registered with river."
  (let* ((by-name (apply #'windows-by-name names))
         (wm (make-test-wm :tree (sublis by-name form)
                           :focus (windows-named focus by-name)
                           :floating (apply #'floats-in-box
                                            (windows-named floating by-name))
                           :area area)))
    (apply #'register-windows wm (mapcar #'cdr by-name))))

(defun closes-asked (wm)
  "The proxy of each window one CLOSE-WINDOW of WM asks river to close, in order."
  (loop for call in (requests-sent (list (cons :close 'rwm:river-window-v1-close))
                                   (lambda () (run-command wm #'close-window)))
        when (eq :close (first call))
          collect (first (rest call))))

(defun run-proxies (wm &optional (seat (wm-seat wm)))
  "The proxy of each window SEAT's run covers in WM's current cell, in order."
  (mapcar #'window-proxy
          (call-with-selection #'selected-windows seat (presented-cell wm))))

(defun floating-proxies (wm)
  "The proxy of each window WM's current cell floats, in stored order."
  (mapcar (lambda (entry) (window-proxy (car entry)))
          (floating-form (presented-cell wm))))

(test close-window-closes-each-window-of-a-run
  (let ((wm (window-wm '(share-h () (a 1) (b 2) (c 3) (d 4)) '(a b c d) '(b))))
    (started wm)
    (run-command wm #'span-forward)
    (is (equal '(b c) (run-proxies wm)) "fixture: a run of two")
    (is (equal '(b c) (closes-asked wm)) "both windows of the run were asked")))

(test close-window-closes-every-window-of-a-container-outlined
  (let ((wm (select-up (window-wm '(share-h () a (share-v () b c) d)
                                 '(a b c d) '(b))
                       1)))
    (is-true (selected-container wm) "fixture: the container is outlined")
    (is (equal '(b c) (closes-asked wm)))))

(test close-window-with-the-root-outlined-closes-nothing
  (let ((wm (select-up (window-wm '(share-h () a (share-v () b c) d)
                                 '(a b c d) '(b))
                       2)))
    (is (eq (cell-tree (presented-cell wm)) (run-anchor wm)) "fixture: the root is outlined")
    (is (null (closes-asked wm)))))

(test close-window-with-a-run-of-all-the-roots-children-closes-nothing
  (let ((wm (window-wm '(share-h () (a 1) (b 2)) '(a b) '(a))))
    (started wm)
    (run-command wm #'span-forward)
    (is (equal '(a b) (run-proxies wm)) "fixture: the run is the whole root")
    (is (null (closes-asked wm)))))

(test close-window-with-one-window-in-the-root-closes-it
  ;; a run has two or more: this selection is one window, and it closes
  (let ((wm (window-wm '(share-h () a) '(a) '(a))))
    (is (equal '(a) (closes-asked wm)))))

(test close-window-with-a-float-focused-closes-that-float-alone
  (let ((wm (window-wm '(share-h () (a 1) (b 2)) '(a b f) '(a f) :floating '(f))))
    (is-true (run-command wm #'orrery.commands::plain-float-focused-p)
             "fixture: the float has the focus")
    (is (equal '(f) (closes-asked wm)) "the float alone, not the tiles behind it")))

(test toggle-floating-floats-every-window-of-a-run
  (let ((*style* (bare-float-style))
        (wm (window-wm '(share-h () a b c) '(a b c) '(b))))
    (started wm)
    (run-command wm #'span-forward)
    (is (equal '(b c) (run-proxies wm)) "fixture: a run of two")
    (run-command wm #'toggle-floating)
    (is (equal '(a) (mapcar #'window-proxy
                            (tree-windows (cell-tree (presented-cell wm)))))
        "the run's tiles are freed")
    (is (equal '(b c) (mapcar #'window-proxy
                              (floating-windows (cell-floating (presented-cell wm)))))
        "both of them float")))

(test toggle-floating-with-a-float-focused-tiles-that-float-alone
  (let ((*style* (bare-float-style))
        (wm (window-wm '(share-h () a b) '(a b f) '(a f) :floating '(f))))
    (setf (context-new-window-policy (current-context wm)) :last)
    (run-command wm #'toggle-floating)
    (is (null (floating-form (presented-cell wm))) "the float tiled")
    (is (equal '(a b f)
               (mapcar #'window-proxy
                       (tree-windows (cell-tree (presented-cell wm)))))
        "the tiles stayed as they were, and the float landed last")))

(test a-folded-container-floats-where-the-open-child-of-its-container-is
  (let* ((*style* (barred-style))
         (wm (window-wm '(accordion () a (tabbed () b c)) '(a b c) '(a)))
         (plan (fresh-plan wm))
         (folded (child-item (second (container-children (plan-tree plan))))))
    (is (equalp (orrery.model::lifted-item-box plan (first (tree-windows (plan-tree plan))))
                (orrery.model::lifted-item-box plan folded)))))

(test move-up-on-a-run-keeps-it-side-by-side-and-selected
  (let ((wm (started (history-wm '(share-h () a b c) 'a))))
    (run-command wm #'span-forward)
    (run-command wm #'move-up)
    (is (equal '(share-v () (share-h () a b) c) (cell-form wm)))
    (is (equal '(a b) (wm-run wm)))
    (let* ((tree (cell-tree (presented-cell wm)))
           (kept (child-item (first (container-children tree))))
           (ids (tree-ids tree)))
      (is (eq 'share-h (container-rule kept)) "fixture: the run's container")
      (is (integerp (container-id kept)) "the WM's minter gave the id")
      (is (= 1 (count (container-id kept) ids :test #'equal))
          "no other container has it"))))

(test a-run-moved-out-of-a-master-stack-root-goes-beside-it-and-stays-selected
  (let ((wm (started (history-wm '(master-stack (:left-max 0) m s1 s2 s3) 's2))))
    (run-command wm #'span-forward)
    (run-command wm #'move-right)
    (is (equal '(share-h () (master-stack (:left-max 0) m s1) (share-v () s2 s3))
               (cell-form wm)))
    (is (equal '(s2 s3) (wm-run wm)))))

(test a-run-leaving-a-master-stack-in-a-cell-restores-its-left-count
  (let ((wm (started (history-wm '(share-h () (master-stack (:left-max 2) a b c d e) x)
                                 'b))))
    (run-command wm #'span-forward)
    (run-command wm #'move-left)
    (is (equal '(share-h () (share-v () b c) (master-stack (:left-max 2) a d e) x)
               (cell-form wm)))))

(test group-right-takes-a-neighbour-in-a-tab-group-with-its-group
  (dolist (rule '(tabbed overlay))
    (let ((*style* (make-style))
          (wm (make-test-wm :tree `(share-h () a (,rule () b c) d) :focus '(b a)
                            :area *plan-area*)))
      (run-command wm #'group-right)
      (is (equal `(share-h () ((share-h () a (,rule () b c)) 2) d) (cell-form wm))
          "~S" rule))))

(test group-right-takes-a-neighbour-in-a-split-alone
  (let ((*style* (make-style))
        (wm (make-test-wm :tree '(share-h () a (share-v () b c)) :focus '(b a)
                          :area *plan-area*)))
    (run-command wm #'group-right)
    (is (equal '(share-h () (share-h () a b) c) (cell-form wm)))))
