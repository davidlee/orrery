;;;; Commands: their tree edits and focus moves on hand-built WMs, and the
;;;; default keymap. No compositor. See design § Commands.

(in-package #:orrery/tests)

(def-suite* commands :in :unit)

;;; Fixture: a hand-built WM (MAKE-TEST-WM) whose cell holds a tree literal.
;;; Windows are symbols, so any request a test provokes by mistake signals.

(defun tree-after (form focus command)
  "Run COMMAND, a function of no arguments, on a WM whose cell holds the tree
FORM. FOCUS is a window the one seat has in focus, NIL for a seat with no
focus, or :NO-SEAT for a WM without seats. Return the cell's tree afterwards,
and the tree before."
  (let* ((wm (if (eq focus :no-seat)
                 (make-test-wm :tree form :seats '())
                 (make-test-wm :tree form :focus (and focus (list focus)))))
         (before (cell-tree (current-cell wm))))
    (run-command wm command)
    (values (cell-tree (current-cell wm)) before)))

(defun form-after (form focus command)
  "The literal for the tree TREE-AFTER gives."
  (tree-form (tree-after form focus command)))

(defun is-command-noop (form focus command)
  "Check that COMMAND leaves the cell's tree the very same object."
  (multiple-value-bind (after before) (tree-after form focus command)
    (is (eq before after) "the tree changed to ~S" (tree-form after))))

(defun is-form-unchanged (form focus command)
  "Check that COMMAND leaves the cell's tree reading as FORM. An edit that
changes nothing may still rebuild the tree."
  (is (equal form (form-after form focus command))))

;;; swap-next, swap-previous, promote

(test swap-next-exchanges-with-the-next-sibling
  (is (equal '(master-stack () a c b d)
             (form-after '(master-stack () a b c d) 'b #'swap-next)))
  (is (equal '(master-stack () a (share-v () c b) d)
             (form-after '(master-stack () a (share-v () b c) d) 'b #'swap-next))))

(test swap-previous-exchanges-with-the-previous-sibling
  (is (equal '(master-stack () a c b d)
             (form-after '(master-stack () a b c d) 'c #'swap-previous)))
  (is (equal '(master-stack () a (share-v () c b) d)
             (form-after '(master-stack () a (share-v () b c) d) 'c #'swap-previous))))

(test swap-stops-at-the-end-of-the-container
  (let ((form '(master-stack () a (share-v () b c) d)))
    (is-form-unchanged form 'd #'swap-next)
    (is-form-unchanged form 'a #'swap-previous)
    ;; no wrap, and no leaving the inner container
    (is-form-unchanged form 'c #'swap-next)
    (is-form-unchanged form 'b #'swap-previous)))

(test promote-moves-the-focus-to-first-place
  (is (equal '(master-stack () c a b)
             (form-after '(master-stack () a b c) 'c #'promote)))
  (is (equal '(master-stack () a (share-v () c b))
             (form-after '(master-stack () a (share-v () b c)) 'c #'promote)))
  ;; the first child toggles with the second
  (is (equal '(master-stack () b a c)
             (form-after '(master-stack () a b c) 'a #'promote))))

;;; cycle-rule, set-rule

(test cycle-rule-steps-through-the-rules-and-wraps
  (is (equal '(share-h () a b) (form-after '(master-stack () a b) 'a #'cycle-rule)))
  (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a #'cycle-rule)))
  (is (equal '(overlay () a b) (form-after '(share-v () a b) 'a #'cycle-rule)))
  (is (equal '(master-stack () a b) (form-after '(overlay () a b) 'a #'cycle-rule))))

(test cycle-rule-from-an-unlisted-rule-goes-to-the-first
  (with-rules ((unlisted))
    (is (eq 'master-stack
            (first (form-after (list unlisted nil 'a 'b) 'a #'cycle-rule)))))
  ;; the list it steps through is *rules*
  (let ((*rules* '(share-v overlay)))
    (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a #'cycle-rule)))
    (is (equal '(overlay () a b) (form-after '(share-v () a b) 'a #'cycle-rule)))))

(test cycle-rule-acts-on-the-container-holding-the-focus
  (is (equal '(master-stack () a (overlay () b c))
             (form-after '(master-stack () a (share-v () b c)) 'b #'cycle-rule)))
  (is (equal '(share-h () a (share-v () b c))
             (form-after '(master-stack () a (share-v () b c)) 'a #'cycle-rule))))

(test cycle-rule-without-focus-acts-on-the-root
  (dolist (focus '(nil :no-seat))
    (is (equal '(share-h () a (share-v () b c))
               (form-after '(master-stack () a (share-v () b c)) focus
                           #'cycle-rule)))))

(test set-rule-acts-on-the-container-holding-the-focus
  (is (equal '(master-stack () a (overlay () b c))
             (form-after '(master-stack () a (share-v () b c)) 'c
                         (lambda () (set-rule 'overlay)))))
  (is (equal '(overlay () a (share-v () b c))
             (form-after '(master-stack () a (share-v () b c)) 'a
                         (lambda () (set-rule 'overlay))))))

(test set-rule-without-focus-acts-on-the-root
  (dolist (focus '(nil :no-seat))
    (is (equal '(overlay () a (share-v () b c))
               (form-after '(master-stack () a (share-v () b c)) focus
                           (lambda () (set-rule 'overlay)))))))

;;; An explicit target, and a focus outside the tree (D7)

(test set-rule-and-cycle-rule-take-an-explicit-target
  (let ((form '(master-stack () a (share-v () b c))))
    ;; the focus is nested; the target names the root all the same
    (is (equal '(overlay () a (share-v () b c))
               (form-after form 'c (lambda () (set-rule 'overlay :root)))))
    (is (equal '(share-h () a (share-v () b c))
               (form-after form 'c (lambda () (cycle-rule :root)))))
    (is (equal '(master-stack () a (overlay () b c))
               (form-after form 'a (lambda () (set-rule 'overlay 'b)))))))

(test set-rule-and-cycle-rule-ignore-a-focus-outside-the-tree
  ;; no fallback to the root: the focused window is not in the tree
  (dolist (command (list (lambda () (set-rule 'overlay)) #'cycle-rule))
    (is-command-noop '(master-stack () a (share-v () b c)) 'elsewhere command)))

;;; move-edge, grow-*, shrink-*

(defparameter *three-across* '(share-h () (a 2) (b 1) (c 3))
  "Unequal weights, the focus in the middle: each edge and sign gives a
different tree.")

(defparameter *three-down* '(share-v () (a 2) (b 1) (c 3)))

(defun expected-edge-move (form edge delta)
  "The literal for FORM with the edge of b moved, by the model's own operation."
  (tree-form (tree-move-edge (tree-of form) 'b edge delta)))

(test move-edge-moves-the-named-edge-of-the-focus
  (let ((expected (expected-edge-move *three-across* :right 1/10)))
    (is (not (equal *three-across* expected)) "a move that changes nothing proves nothing")
    (is (equal expected
               (form-after *three-across* 'b (lambda () (move-edge :right 1/10)))))))

(test move-edge-passes-a-negative-delta-through
  (is (equal (expected-edge-move *three-across* :left -1/10)
             (form-after *three-across* 'b (lambda () (move-edge :left -1/10))))))

(test resize-step-defaults-to-a-twentieth
  (is (eql 1/20 *resize-step*)))

(defun resize-cases ()
  "(COMMAND EDGE SIGN FORM) for each of the eight resize commands."
  `((grow-left :left 1 ,*three-across*) (grow-right :right 1 ,*three-across*)
    (grow-up :top 1 ,*three-down*) (grow-down :bottom 1 ,*three-down*)
    (shrink-left :left -1 ,*three-across*) (shrink-right :right -1 ,*three-across*)
    (shrink-up :top -1 ,*three-down*) (shrink-down :bottom -1 ,*three-down*)))

(test resize-commands-move-their-edge-by-the-step
  (loop for (command edge sign form) in (resize-cases)
        for expected = (expected-edge-move form edge (* sign *resize-step*))
        do (is (not (equal form expected))
               "~S: the expected move changes nothing" command)
           (is (equal expected (form-after form 'b command))
               "~S should move ~S by ~D step" command edge sign)))

(test resize-commands-read-the-resize-step
  (let ((*resize-step* 1/10))
    (is (equal (expected-edge-move *three-across* :right 1/10)
               (form-after *three-across* 'b #'grow-right)))
    (is (equal (expected-edge-move *three-down* :top -1/10)
               (form-after *three-down* 'b #'shrink-up)))))

;;; No focus: nothing to act on

(test commands-without-a-focused-window-leave-the-tree-alone
  (let ((commands (append (list #'swap-next #'swap-previous #'promote
                                (lambda () (move-edge :right 1/20)))
                          (mapcar (lambda (entry) (symbol-function (first entry)))
                                  (resize-cases)))))
    (dolist (focus '(nil :no-seat))
      (dolist (command commands)
        (is-command-noop *three-across* focus command)))))

;;; overlay: focusing the next child makes it the active one (REQ-010)

(test focus-next-under-overlay-shows-the-newly-focused-child
  (let* ((windows (list (make-window nil nil) (make-window nil nil)
                        (make-window nil nil)))
         (wm (make-test-wm :tree (list* 'overlay nil windows)
                           :focus (list (first windows))
                           :area '(0 0 800 600))))
    (destructuring-bind (a b c) windows
      (run-command wm #'focus-next)
      ;; the windows are not on a compositor: swallow the size proposals
      (with-rule-functions (('rwm:river-window-v1-propose-dimensions
                             (lambda (&rest arguments) arguments)))
        (arrange wm))
      (flet ((visible-p (window)
               (placement-visible-p
                (plan-placement (cell-plan (current-cell wm)) window))))
        (is (visible-p b) "the newly focused child is hidden")
        (is (not (visible-p a)) "the previously focused child is still visible")
        (is (not (visible-p c)))))))

;;; The default keymap: which key runs what is the design's table, not
;;; restated here; the test checks only that it binds commands, and every
;;; resize command.

(test default-keymap-binds-commands-including-every-resize
  (let ((targets (mapcar (lambda (key) (keymap-lookup *root-keymap* key))
                         (keymap-keys *root-keymap*))))
    (dolist (target targets)
      (is (and (symbolp target) (fboundp target))
          "~S is bound but is not a command" target))
    (dolist (command (mapcar #'first (resize-cases)))
      (is (member command targets) "~S is not bound" command))))
