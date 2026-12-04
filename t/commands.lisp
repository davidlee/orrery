;;;; Commands: their tree edits and focus moves on hand-built WMs, and the
;;;; default keymap. No compositor. See design § Commands.

(in-package #:orrery/tests)

(def-suite* commands :in :unit)

;;; Fixture: a hand-built WM (MAKE-TEST-WM) whose cell holds a tree literal.
;;; Windows are symbols, so any request a test provokes by mistake signals.

(defparameter *plan-area* '(0 0 800 600)
  "The area (x y width height) of the output a command that reads the plan
needs.")

(defun command-wm (form focus &key area)
  "A WM whose cell holds the tree FORM. FOCUS is a window the one seat has in
focus, NIL for a seat with no focus, or :NO-SEAT for a WM without seats. AREA,
when given, is the (x y width height) of an output river has sized."
  (if (eq focus :no-seat)
      (make-test-wm :tree form :seats '() :area area)
      (make-test-wm :tree form :focus (and focus (list focus)) :area area)))

(defun tree-after (form focus command &key area)
  "Run COMMAND, a function of no arguments, on a WM built by COMMAND-WM from
FORM, FOCUS and AREA. Return the cell's tree afterwards, and the tree before."
  (let* ((wm (command-wm form focus :area area))
         (before (cell-tree (current-cell wm))))
    (run-command wm command)
    (values (cell-tree (current-cell wm)) before)))

(defun form-after (form focus command &key area)
  "The literal for the tree TREE-AFTER gives."
  (tree-form (tree-after form focus command :area area)))

(defun is-command-noop (form focus command &key area)
  "Check that COMMAND leaves the cell's tree the very same object."
  (multiple-value-bind (after before) (tree-after form focus command :area area)
    (is (eq before after) "the tree changed to ~S" (tree-form after))))

(defun hint-after (form focus command &key area)
  "The cell's insertion hint after COMMAND runs on a WM built from FORM, FOCUS
and AREA."
  (let ((wm (command-wm form focus :area area)))
    (run-command wm command)
    (cell-hint (current-cell wm))))

(defun primary-focus (wm)
  "The window the first seat of WM has in focus."
  (seat-focus (first (wm-seats wm))))

(defun is-focus-after (expected form focus command &key (area *plan-area*))
  "Check that COMMAND, run on a WM built from FORM, FOCUS and AREA, leaves the
seat's focus on EXPECTED and the tree the very same object."
  (let* ((wm (command-wm form focus :area area))
         (before (cell-tree (current-cell wm))))
    (run-command wm command)
    (is (eq expected (primary-focus wm))
        "~S from ~S left the focus on ~S, not ~S"
        command focus (primary-focus wm) expected)
    (is (eq before (cell-tree (current-cell wm)))
        "~S edited the tree: ~S" command (cell-form wm))))

(defparameter *side-commands*
  '(focus-left focus-right focus-up focus-down
    move-left move-right move-up move-down
    split-left split-right split-up split-down
    group-left group-right group-up group-down)
  "The sixteen commands of the focus, move, split and group families.")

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
  (is (equal '(tabbed () a b) (form-after '(overlay () a b) 'a #'cycle-rule)))
  (is (equal '(master-stack () a b) (form-after '(tabbed () a b) 'a #'cycle-rule))))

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
                                  (resize-cases))
                          *side-commands*)))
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


;;; No focus: the new families leave no hint behind

(test side-commands-without-a-focused-window-set-no-hint
  (dolist (focus '(nil :no-seat))
    (dolist (command *side-commands*)
      (is (null (hint-after *three-across* focus command :area *plan-area*))
          "~S set a hint without a focused window" command))))

;;; focus-left, focus-right, focus-up, focus-down

(test focus-left-focuses-the-window-on-the-left
  (is-focus-after 'a (named-form :flat-row) 'b 'focus-left))

(test focus-right-focuses-the-window-on-the-right
  (is-focus-after 'c (named-form :flat-row) 'b 'focus-right))

(test focus-up-focuses-the-window-above
  (is-focus-after 'b (named-form :column-in-row) 'c 'focus-up))

(test focus-down-focuses-the-window-below
  (is-focus-after 'c (named-form :column-in-row) 'b 'focus-down))

(test focus-stays-put-at-an-edge
  (is-focus-after 'a (named-form :flat-row) 'a 'focus-left)
  (is-focus-after 'c (named-form :flat-row) 'c 'focus-right)
  (is-focus-after 'b (named-form :flat-row) 'b 'focus-up)
  (is-focus-after 'b (named-form :flat-row) 'b 'focus-down)
  (is-focus-after 'b (named-form :column-in-row) 'b 'focus-up)
  (is-focus-after 'c (named-form :column-in-row) 'c 'focus-down))

;;; move-left, move-right, move-up, move-down

(test move-left-moves-the-window-towards-the-left
  (is (equal '(share-h () b a c)
             (form-after (named-form :flat-row) 'b 'move-left))))

(test move-right-moves-the-window-towards-the-right
  (is (equal '(share-h () b a c)
             (form-after (named-form :flat-row) 'a 'move-right))))

(test move-up-moves-the-window-up-its-column
  (is (equal '(share-h () a ((share-v () c (b 2)) 3) d)
             (form-after (named-form :column-in-row) 'c 'move-up))))

(test move-down-moves-the-window-down-its-column
  (is (equal '(share-h () a ((share-v () c (b 2)) 3) d)
             (form-after (named-form :column-in-row) 'b 'move-down))))

(test move-with-no-room-leaves-the-tree-alone
  (is-command-noop (named-form :flat-row) 'a 'move-left)
  (is-command-noop (named-form :flat-row) 'c 'move-right)
  (is-command-noop (named-form :flat-row) 'b 'move-up)
  (is-command-noop (named-form :flat-row) 'b 'move-down)
  (is-command-noop (named-form :column-in-row) 'b 'move-up))

;;; move: the invoking seat's history and *entry-position*

(defparameter *entry-form* '(share-h () a (share-v () b c d) e)
  "A tree that moving a to the right sends into the column b c d.")

(defun entry-form-after (seats invoking command)
  "The literal for the tree of *ENTRY-FORM* after COMMAND runs with *SEAT*
bound to INVOKING, in a WM with SEATS."
  (let ((wm (make-test-wm :tree *entry-form* :seats seats)))
    (run-command-as wm invoking command)
    (cell-form wm)))

(test entry-position-defaults-to-after-recent
  (is (eq :after-recent *entry-position*)))

(test move-enters-a-container-after-its-recent-child
  (let ((seat (make-focused-seat :one 'a 'c)))
    (is (equal '(share-h () (share-v () b c a d) e)
               (entry-form-after (list seat) nil 'move-right)))))

(test move-enters-a-container-at-the-end-when-the-entry-position-is-last
  (let ((seat (make-focused-seat :one 'a 'c))
        (*entry-position* :last))
    (is (equal '(share-h () (share-v () b c d a) e)
               (entry-form-after (list seat) nil 'move-right)))))

(test move-takes-the-history-of-the-invoking-seat
  ;; Recent children: primary c, invoking d; the first child is b, the last f.
  (let ((*entry-form* '(share-h () a (share-v () b c d f) e))
        (primary (make-focused-seat :primary 'a 'c))
        (invoking (make-focused-seat :invoking 'a 'd)))
    (is (equal '(share-h () (share-v () b c d a f) e)
               (entry-form-after (list primary invoking) invoking 'move-right)))
    (is (equal '(share-h () (share-v () b c a d f) e)
               (entry-form-after (list primary invoking) nil 'move-right)))))

;;; define-side-commands

(test define-side-commands-names-do-not-depend-on-print-case
  (let* ((*print-case* :downcase)
         (expansion (macroexpand-1
                     '(orrery.commands::define-side-commands probe (side)
                       "doc" side)))
         (names (loop for (nil name) in (rest expansion) collect name)))
    (is (equal (loop for suffix in '("LEFT" "RIGHT" "UP" "DOWN")
                     collect (intern (format nil "PROBE-~A" suffix)
                                     (symbol-package 'probe)))
               names))))

;;; split-left, split-right, split-up, split-down

(test split-sets-the-hint-on-the-focused-window-for-the-side-named
  (loop for (command side) in '((split-left :left) (split-right :right)
                                (split-up :top) (split-down :bottom))
        do (is (equal (list 'b side)
                      (hint-after (named-form :flat-row) 'b command))
               "~S did not hint ~S" command side)))

(test split-leaves-the-tree-alone
  (dolist (command '(split-left split-right split-up split-down))
    (is-command-noop (named-form :flat-row) 'b command)))

;;; group-left, group-right, group-up, group-down

(test group-left-groups-the-window-with-its-left-neighbour
  (is (equal '(share-h () ((share-h () a b) 2) c)
             (form-after (named-form :flat-row) 'b 'group-left
                         :area *plan-area*))))

(test group-right-groups-the-window-with-its-right-neighbour
  (is (equal '(share-h () a ((share-h () b c) 2))
             (form-after (named-form :flat-row) 'b 'group-right
                         :area *plan-area*))))

(test group-up-groups-the-window-with-the-window-above
  (is (equal '(share-h () (share-v () b a) (c 3) d)
             (form-after (named-form :column-in-row) 'a 'group-up
                         :area *plan-area*))))

(test group-down-groups-the-window-with-the-window-below
  (is (equal '(share-h () (share-v () a c) (b 3) d)
             (form-after (named-form :column-in-row) 'a 'group-down
                         :area *plan-area*))))

(test group-takes-the-rule-it-is-given
  (is (equal '(share-h () a ((overlay () b c) 2))
             (form-after (named-form :flat-row) 'b
                         (lambda () (group :right 'overlay))
                         :area *plan-area*))))

(test group-without-a-neighbour-on-that-side-leaves-the-tree-alone
  (dolist (command '(group-left group-up group-down))
    (is-command-noop (named-form :flat-row) 'a command :area *plan-area*)))

;;; An empty fresh plan: nothing to focus, nothing to group with

(test focus-and-group-do-nothing-without-an-area
  (is-focus-after 'b (named-form :flat-row) 'b 'focus-right :area nil)
  (is-command-noop (named-form :flat-row) 'b 'group-right :area nil))

(test focus-and-group-do-nothing-when-a-rule-fails
  (with-rules ((root))
    (with-rule-functions ((root (lambda (children params rect active)
                                  (declare (ignore children params rect active))
                                  (error "orrery-test-rule-boom"))))
      (let* ((form (list root nil 'a 'b))
             (warnings (warnings-from
                        (lambda ()
                          (is-focus-after 'a form 'a 'focus-right)
                          (is-command-noop form 'a 'group-right
                                           :area *plan-area*)))))
        (is (plusp (length warnings)) "the failing rule did not warn")))))

;;; cycle-root-rule and the target of cycle-rule

(defparameter *columns-in-row* '(share-h () (share-v () a b) (share-v () c d))
  "A root whose children are all containers.")

(test cycle-root-rule-changes-only-the-root-with-a-focus
  (is (equal '(share-v () (share-v () a b) (share-v () c d))
             (form-after *columns-in-row* 'a 'cycle-root-rule))))

(test cycle-rule-changes-only-the-column-holding-the-focus
  (is (equal '(share-h () (overlay () a b) (share-v () c d))
             (form-after *columns-in-row* 'a 'cycle-rule))))

(test cycle-root-rule-changes-the-root-without-a-focus
  (dolist (focus '(nil :no-seat))
    (is (equal '(share-v () (share-v () a b) (share-v () c d))
               (form-after *columns-in-row* focus 'cycle-root-rule)))))

;;; Freshness (DEC-032): commands read the tree as it is now, not the stored
;;; plan. Each test stores a plan as arrange would, sending nothing, then runs
;;; its commands without arranging.

(defun run-on-stored-plan (wm commands &optional seat)
  "Store a plan for WM's cell from its plan inputs, as arrange does but sending
nothing; run each of COMMANDS in turn with *SEAT* bound to SEAT (NIL: the
primary seat invokes); check the stored plan is the same object afterwards."
  (let ((stored (multiple-value-call #'replan (current-cell wm) (plan-inputs wm))))
    (dolist (command commands)
      (run-command-as wm seat command))
    (is (eq stored (cell-plan (current-cell wm))) "~S replaced the stored plan"
        commands)))

(test focus-after-a-move-finds-the-neighbour-in-the-tree-as-it-is
  ;; the row is now b a c; the stored plan (a b c) would give b
  (let ((wm (command-wm (named-form :flat-row) 'a :area *plan-area*)))
    (run-on-stored-plan wm '(move-right focus-right))
    (is (eq 'c (primary-focus wm)))))

(test group-after-a-move-finds-the-partner-in-the-tree-as-it-is
  ;; the row is now b a c; the stored plan (a b c) would group a with b
  (let ((wm (command-wm (named-form :flat-row) 'a :area *plan-area*)))
    (run-on-stored-plan wm '(move-right group-right))
    (is (equal '(share-h () b ((share-h () a c) 2)) (cell-form wm)))))

(test focus-after-focus-changes-sees-the-tab-shown-now
  ;; focus-next twice: b, c, d; the overlay now shows c. The stored plan still
  ;; shows b, and would give b
  (let ((wm (command-wm (named-form :tabs-in-row) 'b :area *plan-area*)))
    (run-on-stored-plan wm '(focus-next focus-next focus-left))
    (is (eq 'c (primary-focus wm)))))

(test focus-starts-from-the-invoking-seat-in-the-primary-seats-plan
  ;; the plan follows the primary seat (a b): the overlay shows b. Starting
  ;; from the primary seat's focus a would find nothing on the left; a plan
  ;; from the invoking seat's history (d c) would show c, and give c
  (let* ((primary (make-focused-seat :primary 'a 'b))
         (invoking (make-focused-seat :invoking 'd 'c))
         (wm (make-test-wm :tree (named-form :tabs-in-row)
                           :seats (list primary invoking) :area *plan-area*)))
    (run-on-stored-plan wm '(focus-left) invoking)
    (is (eq 'b (seat-focus invoking)))
    (is (eq 'a (seat-focus primary)) "the primary seat's focus moved")))

(defparameter *two-overlays* '(share-h () (overlay () a b c) (overlay () d e))
  "A row of two overlays: tabs at both ends.")

(defun fresh-visible-p (wm window)
  "True when WINDOW is visible in the fresh plan of WM's cell."
  (placement-visible-p (plan-placement (fresh-plan wm) window)))

(test a-move-between-overlays-shows-the-moved-window-and-the-next-recent-tab
  ;; The primary seat's history, most recent first, is (b c d a e): the source
  ;; shows b, and after b leaves its next most recent tab c, not its first
  ;; child a. Three presses of move-right:
  ;;  1. overlay order: b steps past c within the source: (overlay a c b)
  ;;  2. climb: b is last and the overlay has no beside answer, so the row
  ;;     places it after the source: (overlay a c) b (overlay d e)
  ;;  3. enter: b steps into the destination after its recent tab d
  ;; The stored plan still shows b in the source and d in the destination.
  (let ((wm (make-test-wm :tree *two-overlays*
                          :seats (list (make-focused-seat :primary 'b 'c 'd 'a 'e))
                          :area *plan-area*)))
    (run-on-stored-plan wm '(move-right move-right move-right))
    (is (equal '(share-h () (overlay () a c) (overlay () d b e)) (cell-form wm)))
    (is (fresh-visible-p wm 'c) "the source does not show its next most recent tab")
    (is (not (fresh-visible-p wm 'a)) "the source shows its first child")
    (is (fresh-visible-p wm 'b) "the destination does not show the moved window")
    (is (not (fresh-visible-p wm 'd)))
    (is (not (fresh-visible-p wm 'e)))))

;;; The default keymap: the design's table, written out

(defparameter *default-bindings*
  '(("Super+Left" focus-left) ("Super+Right" focus-right)
    ("Super+Up" focus-up) ("Super+Down" focus-down)
    ("Super+Shift+Left" move-left) ("Super+Shift+Right" move-right)
    ("Super+Shift+Up" move-up) ("Super+Shift+Down" move-down)
    ("Super+Alt+Left" split-left) ("Super+Alt+Right" split-right)
    ("Super+Alt+Up" split-up) ("Super+Alt+Down" split-down)
    ("Super+Alt+Shift+Left" group-left) ("Super+Alt+Shift+Right" group-right)
    ("Super+Alt+Shift+Up" group-up) ("Super+Alt+Shift+Down" group-down)
    ("Super+Ctrl+Left" grow-left) ("Super+Ctrl+Right" grow-right)
    ("Super+Ctrl+Up" grow-up) ("Super+Ctrl+Down" grow-down)
    ("Super+Ctrl+Shift+Left" shrink-left) ("Super+Ctrl+Shift+Right" shrink-right)
    ("Super+Ctrl+Shift+Up" shrink-up) ("Super+Ctrl+Shift+Down" shrink-down)
    ("Super+Next" focus-next) ("Super+Prior" focus-previous)
    ("Super+Shift+Next" swap-next) ("Super+Shift+Prior" swap-previous)
    ("Super+w" cycle-rule) ("Super+Shift+w" cycle-root-rule)
    ("Super+Return" spawn-terminal) ("Super+Tab" focus-last)
    ("Super+Shift+q" close-window) ("Super+Shift+Return" promote))
  "The design's default root keymap: (KEY-STRING COMMAND) for each binding.")

(test default-keymap-is-the-designs-table
  (let ((expected (mapcar (lambda (row) (cons (parse-key (first row)) (second row)))
                          *default-bindings*)))
    (is (= 34 (length expected)))
    (is (= 34 (length (remove-duplicates (mapcar #'car expected) :test #'equalp)))
        "the table binds a key twice")
    (is (= 34 (length (keymap-keys *root-keymap*))))
    (loop for (key . command) in expected
          do (is (eq command (keymap-lookup *root-keymap* key))
                 "~A should run ~S, not ~S" (key-string key) command
                 (keymap-lookup *root-keymap* key)))
    (dolist (key (keymap-keys *root-keymap*))
      (is (member key expected :key #'car :test #'equalp)
          "~A is bound but not in the table" (key-string key)))
    (dolist (row *default-bindings*)
      (is (fboundp (second row)) "~S is not a command" (second row)))))

;;; set-style, with orrery not running

(test set-style-stores-a-changed-copy-and-returns-it
  (let* ((original (test-style :inner-gap 4))
         (*style* original)
         (*wm* nil)
         (result (set-style :inner-gap 9 :bar-height 20)))
    (is (eq *style* result) "the stored style is not the one returned")
    (is (= 9 (style-inner-gap result)))
    (is (= 20 (style-bar-height result)) "two changes in one call both apply")
    (is (= 4 (style-inner-gap original)) "the original style was mutated")
    (is (= 0 (style-bar-height original)))))

(test set-style-with-an-invalid-value-signals-and-leaves-the-style
  (let* ((original (test-style :inner-gap 4))
         (*style* original)
         (*wm* nil))
    (signals simple-error (set-style :inner-gap -1))
    (signals error (set-style :no-such-slot 1))
    (is (eq original *style*) "a refused change replaced the style")))

(test set-style-with-an-invalid-value-posts-nothing
  (let* ((original (test-style :inner-gap 4))
         (*style* original)
         (*wm* (make-test-wm)))
    (signals simple-error (set-style :inner-gap 2 :bar-height -1))
    (is (null (take-all (wm-mailbox *wm*))) "the failed call posted work")
    (is (eq original *style*))))
