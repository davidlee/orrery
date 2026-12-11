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
  (let ((cell (presented-cell wm)))
    (mapcar #'item-form
            (selected-items (seat-selection seat) (cell-tree cell)
                            (seat-focus seat cell) (seat-stored-history seat)))))

(defun run-anchor (wm &optional (seat (wm-seat wm)))
  "The item SEAT's run in WM extends from."
  (let ((cell (presented-cell wm)))
    (selected-item (seat-selection seat) (cell-tree cell)
                   (seat-focus seat cell) (seat-stored-history seat))))

(defun started (wm &optional (seat (wm-seat wm)))
  "WM after SEAT starts a run in it."
  (run-command-as wm seat #'start-span)
  wm)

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
    (take-focus (wm-seat wm) (presented-cell wm) (window-in wm :f))
    (is-true (run-command wm #'orrery.commands::float-focused-p)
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

(test a-commit-of-one-item-changes-nothing-and-keeps-the-selection-it-had
  (let* ((wm (started (outlined-wm *sibling-form* 'b 1)))
         (seat (wm-seat wm))
         (selection (seat-selection seat)))
    (is (eq 'selection-mode (seat-keymap seat)) "fixture: the run started")
    (is (equal '((share-v () b c)) (wm-run wm)) "fixture: a run of one")
    (run-command wm #'group-span 'master-stack)
    (is (equal *sibling-form* (cell-form wm)) "nothing grouped")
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
      (is (equal '(accordion () ((share-v () a (tabbed () b c)) 2) d)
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
      (is (equal '(share-h () (tabbed () ((share-v () a b) 2)) d) (tree-form tree)))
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
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (run-command wm #'span-forward)
    (user-focus seat cell 'd)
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
