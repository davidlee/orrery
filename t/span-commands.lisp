;;;; The selection span (SL-028): a run of an item's siblings, extended by
;;;; arrows and grouped by a rule key. The gesture stands at the selection when
;;;; one applies and at the focused window otherwise, reads the cell's tree as
;;;; it is now (DEC-032), and dies with its mode: space, a cancel key, a click
;;;; or another mode.

(in-package #:orrery/tests)

(def-suite* span-commands :in :unit)

(defparameter *tabbed-form* '(share-h () (tabbed () a b) d)
  "A tab group beside an open child: a span over both tabs commits inside it.")

(defun wm-span (wm &optional (seat (wm-seat wm)))
  "The span SEAT of WM, the one seat by default, is making."
  (seat-span seat))

(defun span-windows (wm &optional (seat (wm-seat wm)))
  "The literals for the items SEAT's span covers in WM's current cell, in
sibling order."
  (let ((cell (presented-cell wm)))
    (mapcar #'item-form
            (span-items (seat-span seat) (cell-tree cell) (seat-focus seat cell)
                        (seat-stored-history seat)))))

(defun span-anchor-of (wm &optional (seat (wm-seat wm)))
  "The item SEAT's span in WM extends from."
  (let ((cell (presented-cell wm)))
    (span-anchor (seat-span seat) (cell-tree cell) (seat-focus seat cell)
                 (seat-stored-history seat))))

(defun started (wm &optional (seat (wm-seat wm)))
  "WM after SEAT starts a span in it."
  (run-command-as wm seat #'start-span)
  wm)

;;; Starting

(test a-span-starts-at-the-focused-window-and-enters-its-mode
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (is (eq 'selection-mode (seat-keymap seat)))
    (is (equal '(a) (span-windows wm)) "a run of one, standing on the focus")))

(test a-span-starts-at-the-selection-and-runs-among-its-siblings
  ;; Super+i raises the selection to the share-v container; the span stands on
  ;; it and then runs among that container's siblings (SL-028 Q6).
  (let* ((wm (outlined-wm *sibling-form* 'b 1))
         (container (selected-container wm)))
    (started wm)
    (is (eq 'selection-mode (seat-keymap (wm-seat wm))))
    (is (eq container (span-anchor-of wm))
        "the run stands on the container the selection stood for")
    (is (equal '((share-v () b c)) (span-windows wm)) "a run of one, on the selection")
    (run-command wm #'span-forward)
    (is (equal '((share-v () b c) d) (span-windows wm)))))

(test a-span-does-not-start-without-a-focus
  (let ((wm (started (command-wm '(share-h () a b) nil))))
    (is (null (wm-span wm)))
    (is (eq '*root-keymap* (seat-keymap (wm-seat wm))))))

(test a-span-on-an-only-child-stands-and-does-not-extend
  (let* ((wm (started (history-wm '(share-h () a) 'a)))
         (seat (wm-seat wm)))
    (is (eq 'selection-mode (seat-keymap seat)))
    (is (equal '(a) (span-windows wm)))
    (run-command wm #'span-forward)
    (run-command wm #'span-backward)
    (is (equal '(a) (span-windows wm)) "there is no sibling to move to")))

(test a-span-does-not-start-with-the-root-selected
  ;; the root has no siblings, so a raised selection on it stands for no run
  (let ((wm (started (outlined-wm *sibling-form* 'a 1))))
    (is (null (wm-span wm)))
    (is (eq '*root-keymap* (seat-keymap (wm-seat wm))))))

(test a-span-does-not-start-while-a-float-has-the-focus
  (let* ((*style* (bare-float-style))
         (wm (layered-wm '(:a))))
    (take-focus (wm-seat wm) (presented-cell wm) (window-in wm :f))
    (is-true (run-command wm #'orrery.commands::float-focused-p)
             "fixture: a float has the focus")
    (started wm)
    (is (null (wm-span wm)))
    (is (eq '*root-keymap* (seat-keymap (wm-seat wm))))))

;;; Extending

(test the-span-widens-away-from-its-anchor-and-narrows-back
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (is (eq 'a (span-anchor-of wm)) "the anchor stays where the span started")
    (is (equal '(a (share-v () b c)) (span-windows wm)) "and the far end moves")
    (run-command wm #'span-forward)
    (is (equal '(a (share-v () b c) d) (span-windows wm)))
    (run-command wm #'span-backward)
    (is (equal '(a (share-v () b c)) (span-windows wm)) "back towards the anchor")
    (is (eq 'selection-mode (seat-keymap seat)) "and the mode is still up")))

(test the-span-stops-at-the-end-of-its-container
  (let* ((wm (started (history-wm *sibling-form* 'd)))
         (seat (wm-seat wm)))
    (dotimes (i 3) (run-command wm #'span-forward))
    (is (equal '(d) (span-windows wm)) "no wrap: the cursor stays at the end")
    (run-command wm #'span-backward)
    (is (equal '((share-v () b c) d) (span-windows wm)))
    (dotimes (i 3) (run-command wm #'span-backward))
    (is (equal '(a (share-v () b c) d) (span-windows wm))
        "walking back to the container's other end takes the whole run")
    (is (eq 'selection-mode (seat-keymap seat)))))

;;; The commit

(test a-commit-of-one-item-changes-nothing-and-keeps-the-selection-it-had
  ;; the span stands on the container b's selection raised to, whose siblings are
  ;; a and d, so it is a run of one: nothing to group, and the seat keeps the
  ;; selection it had rather than losing it to the no-op.
  (let* ((wm (started (outlined-wm *sibling-form* 'b 1)))
         (seat (wm-seat wm))
         (selection (seat-selection seat)))
    (is (eq 'selection-mode (seat-keymap seat)) "fixture: the span started")
    (is (equal '((share-v () b c)) (span-windows wm)) "fixture: a run of one")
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
      (is (null (seat-span seat))))))

(test a-commit-inside-a-tab-group-selects-the-new-container-not-the-tab-wrapper
  ;; the case that made ARRIVED-SELECTION's answer wrong in general: the new
  ;; container sits inside the tabbed one, so the outline must stand on the
  ;; span's own group, not on the outermost container holding the same windows.
  (let* ((wm (started (history-wm *tabbed-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)     ; a and b, both in the tab group
    (run-command wm #'group-span 'share-v)
    (let* ((tree (cell-tree (presented-cell wm)))
           (group (selected-container wm)))
      (is (equal '(share-h () (tabbed () ((share-v () a b) 2)) d) (tree-form tree)))
      (is (eq 'share-v (container-rule group)) "the new share-v")
      (is (eq (second (lineage tree 'a)) group) "level 1, not the tabbed at level 2")
      (is (null (seat-span seat))))))

(test a-root-only-rule-is-refused-and-the-span-stays
  (let ((wm (started (history-wm *sibling-form* 'a))))
    (run-command wm #'span-forward)
    (is (= 1 (length (command-warnings wm #'group-span 'run-h))))
    (is (equal *sibling-form* (cell-form wm)) "nothing grouped")
    (is (equal '(a (share-v () b c)) (span-windows wm)) "another rule may follow")))

;;; Ending

(test a-click-that-moves-focus-ends-the-span-and-returns-to-root
  ;; SL-028: a click cancels, and the mode goes with it, so the gesture's next
  ;; key is a root key rather than a rule key with no run behind it.
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (run-command wm #'span-forward)
    (user-focus seat cell 'd)
    (is (null (seat-span seat)))
    (is (eq '*root-keymap* (seat-keymap seat)))
    (run-command wm #'group-span 'share-v)
    (is (equal *sibling-form* (cell-form wm)) "and its keys no longer reach it")))

(test focusing-a-sibling-ends-the-span-and-returns-to-root
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'focus-next-sibling)
    (is (null (seat-span seat)))
    (is (eq '*root-keymap* (seat-keymap seat)))))

(test a-context-switch-ends-the-span-and-returns-to-root
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (orrery.wm::enter-context wm (current-context wm))
    (is (null (seat-span seat)))
    (is (eq '*root-keymap* (seat-keymap seat)))))

(test entering-another-mode-over-a-span-leaves-it-first
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (enter-mode seat '*test-sticky-keymap*)
    (is (eq '*test-sticky-keymap* (seat-keymap seat)) "the new mode is up")
    (is (null (seat-span seat)) "and the span went with the old one")))

(test starting-a-span-over-a-span-restarts-it-at-the-focus
  (let* ((wm (started (history-wm *sibling-form* 'a)))
         (seat (wm-seat wm)))
    (run-command wm #'span-forward)
    (run-command wm #'start-span)
    (is (equal '(a) (span-windows wm)))
    (is (eq 'selection-mode (seat-keymap seat)))))
