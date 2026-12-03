;;;; Commands: their tree edits and focus moves on hand-built WMs, and the
;;;; default keymap. No compositor. See design § Commands.

(in-package #:orrery/tests)

(def-suite* commands :in :unit)

;;; Fixture: a hand-built WM with one cell and, optionally, one seat. Windows
;;; are symbols, so any request a test provokes by mistake signals.

(defun wm-on-tree (form focus)
  "A WM whose cell holds the tree FORM. FOCUS is a window the one seat has in
focus, NIL for a seat with no focus, or :NO-SEAT for a WM without seats."
  (let ((wm (wm-with-cell (make-cell :tree (tree-of form)))))
    (unless (eq focus :no-seat)
      (let ((seat (make-seat :seat-a)))
        (when focus
          (focus-window seat focus))
        (setf (wm-seats wm) (list seat))))
    wm))

(defun tree-after (form focus command)
  "Run COMMAND, a function of no arguments, with *WM* bound to (WM-ON-TREE FORM
FOCUS). Return the cell's tree afterwards, and the tree before."
  (let* ((wm (wm-on-tree form focus))
         (before (cell-tree (current-cell wm)))
         (*wm* wm))
    (funcall command)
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

(defun edit-tree-calls (form focus command)
  "How many times COMMAND calls EDIT-TREE."
  (let ((original (fdefinition 'edit-tree))
        (calls 0))
    (with-rule-functions (('edit-tree (lambda (cell function)
                                        (incf calls)
                                        (funcall original cell function))))
      (tree-after form focus command))
    calls))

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

;;; cycle-layout, set-layout

(test cycle-layout-steps-through-the-layouts-and-wraps
  (is (equal '(share-h () a b) (form-after '(master-stack () a b) 'a #'cycle-layout)))
  (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a #'cycle-layout)))
  (is (equal '(overlay () a b) (form-after '(share-v () a b) 'a #'cycle-layout)))
  (is (equal '(master-stack () a b) (form-after '(overlay () a b) 'a #'cycle-layout))))

(test cycle-layout-from-an-unlisted-rule-goes-to-the-first
  (with-rules ((unlisted))
    (is (eq 'master-stack
            (first (form-after (list unlisted nil 'a 'b) 'a #'cycle-layout)))))
  ;; the list it steps through is *layouts*
  (let ((*layouts* '(share-v overlay)))
    (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a #'cycle-layout)))
    (is (equal '(overlay () a b) (form-after '(share-v () a b) 'a #'cycle-layout)))))

(test cycle-layout-acts-on-the-container-holding-the-focus
  (is (equal '(master-stack () a (overlay () b c))
             (form-after '(master-stack () a (share-v () b c)) 'b #'cycle-layout)))
  (is (equal '(share-h () a (share-v () b c))
             (form-after '(master-stack () a (share-v () b c)) 'a #'cycle-layout))))

(test cycle-layout-without-focus-acts-on-the-root
  (dolist (focus '(nil :no-seat))
    (is (equal '(share-h () a (share-v () b c))
               (form-after '(master-stack () a (share-v () b c)) focus
                           #'cycle-layout)))))

(test set-layout-acts-on-the-container-holding-the-focus
  (is (equal '(master-stack () a (overlay () b c))
             (form-after '(master-stack () a (share-v () b c)) 'c
                         (lambda () (set-layout 'overlay)))))
  (is (equal '(overlay () a (share-v () b c))
             (form-after '(master-stack () a (share-v () b c)) 'a
                         (lambda () (set-layout 'overlay))))))

(test set-layout-without-focus-acts-on-the-root
  (dolist (focus '(nil :no-seat))
    (is (equal '(overlay () a (share-v () b c))
               (form-after '(master-stack () a (share-v () b c)) focus
                           (lambda () (set-layout 'overlay)))))))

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

(test resize-step-is-documented-and-defaults-to-a-twentieth
  (is (eql 1/20 *resize-step*))
  (is (stringp (documentation '*resize-step* 'variable))))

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

(test tree-commands-edit-the-tree-once
  (dolist (command (list #'swap-next #'swap-previous #'promote #'cycle-layout
                         (lambda () (set-layout 'overlay))
                         (lambda () (move-edge :right 1/20))
                         #'grow-left #'shrink-down))
    (is (= 1 (edit-tree-calls *three-across* 'b command))
        "~S should call edit-tree once" command)))

(test only-the-layout-commands-edit-the-tree-without-a-focus
  (dolist (command (list #'swap-next #'promote #'grow-right
                         (lambda () (move-edge :right 1/20))))
    (is (= 0 (edit-tree-calls *three-across* nil command))
        "~S should not call edit-tree" command))
  (dolist (command (list #'cycle-layout (lambda () (set-layout 'overlay))))
    (is (= 1 (edit-tree-calls *three-across* nil command)))))

;;; overlay: focusing the next child makes it the active one (REQ-010)

(test focus-next-under-overlay-shows-the-newly-focused-child
  (let* ((windows (list (make-window nil nil) (make-window nil nil)
                        (make-window nil nil)))
         (cell (make-cell :tree (container 'overlay :children (mapcar #'child windows))))
         (seat (make-seat :seat-a))
         (wm (wm-with-cell cell seat))
         (*wm* wm))
    (destructuring-bind (a b c) windows
      (focus-window seat a)
      (push (sized-output 800 600) (wm-outputs wm))
      (focus-next)
      ;; the windows are not on a compositor: swallow the size proposals
      (with-rule-functions (('rwm:river-window-v1-propose-dimensions
                             (lambda (&rest arguments) arguments)))
        (arrange wm))
      (flet ((visible-p (window)
               (placement-visible-p (plan-placement (cell-plan cell) window))))
        (is (visible-p b) "the newly focused child is hidden")
        (is (not (visible-p a)) "the previously focused child is still visible")
        (is (not (visible-p c)))))))

;;; The default keymap

(defparameter *default-bindings*
  '(("Super+Return" spawn-terminal)
    ("Super+Tab" focus-last)
    ("Super+Shift+q" close-window)
    ("Super+Right" focus-next)
    ("Super+Left" focus-previous)
    ("Super+Shift+Right" swap-next)
    ("Super+Shift+Left" swap-previous)
    ("Super+Shift+Return" promote)
    ("Super+w" cycle-layout)
    ("Super+Ctrl+Left" grow-left)
    ("Super+Ctrl+Right" grow-right)
    ("Super+Ctrl+Up" grow-up)
    ("Super+Ctrl+Down" grow-down)
    ("Super+Ctrl+Shift+Left" shrink-left)
    ("Super+Ctrl+Shift+Right" shrink-right)
    ("Super+Ctrl+Shift+Up" shrink-up)
    ("Super+Ctrl+Shift+Down" shrink-down))
  "The default keymap's design table: (KEY-STRING COMMAND-SYMBOL).")

(test default-keymap-binds-exactly-the-design-table
  (is (equalp (mapcar (lambda (binding) (parse-key (first binding)))
                      *default-bindings*)
              (keymap-keys *root-keymap*)))
  (loop for (key-string target) in *default-bindings*
        do (is (eq target (keymap-lookup *root-keymap* (parse-key key-string)))
               "~A should be bound to ~S" key-string target)))
