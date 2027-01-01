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
focus, a list of them in focus order with the most recent last, NIL for a seat
with no focus, or :NO-SEAT for a WM without seats. AREA, when given, is the (x
y width height) of an output river has sized."
  (if (eq focus :no-seat)
      (make-test-wm :tree form :seats '() :area area)
      (make-test-wm :tree form
                    :focus (if (listp focus) focus (list focus))
                    :area area)))

(defun focus-seats-in-cell (wm)
  "Move each seat's focus history of WM from *BARE-CELL*, where
MAKE-FOCUSED-SEAT built it, into WM's own cell; return WM."
  (dolist (seat (wm-seats wm))
    (focus-in-order seat (presented-cell wm)
                    (reverse (seat-focus-history seat *bare-cell*))))
  wm)

(defun tree-after (form focus command &key area)
  "Run COMMAND, a function of no arguments, on a WM built by COMMAND-WM from
FORM, FOCUS and AREA. Return the cell's tree afterwards, and the tree before."
  (let* ((wm (command-wm form focus :area area))
         (before (cell-tree (presented-cell wm))))
    (run-command wm command)
    (values (cell-tree (presented-cell wm)) before)))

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
    (hint-data (cell-hint (presented-cell wm)))))

(defun is-focus-after (expected form focus command &key (area *plan-area*))
  "Check that COMMAND, run on a WM built from FORM, FOCUS and AREA, leaves the
seat's focus on EXPECTED and the tree the very same object."
  (let* ((wm (command-wm form focus :area area))
         (before (cell-tree (presented-cell wm))))
    (run-command wm command)
    (is (eq expected (primary-focus wm))
        "~S from ~S left the focus on ~S, not ~S"
        command focus (primary-focus wm) expected)
    (is (eq before (cell-tree (presented-cell wm)))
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

(test swap-wraps-at-the-end-of-the-container
  (let ((form '(master-stack () a (share-v () b c) d)))
    (is (equal '(master-stack () d a (share-v () b c))
               (form-after form 'd #'swap-next)))
    (is (equal '(master-stack () (share-v () b c) d a)
               (form-after form 'a #'swap-previous)))
    ;; the wrap stays inside the inner container
    (is (equal '(master-stack () a (share-v () c b) d)
               (form-after form 'c #'swap-next)))
    (is (equal '(master-stack () a (share-v () c b) d)
               (form-after form 'b #'swap-previous)))))

(test promote-moves-the-focus-to-first-place
  (is (equal '(master-stack () c a b)
             (form-after '(master-stack () a b c) 'c #'promote)))
  (is (equal '(master-stack () a (share-v () c b))
             (form-after '(master-stack () a (share-v () b c)) 'c #'promote)))
  ;; the first child toggles with the second
  (is (equal '(master-stack () b a c)
             (form-after '(master-stack () a b c) 'a #'promote))))

;;; cycle-rule, set-rule

(defparameter *cycle-rules* '(master-stack share-h share-v overlay tabbed)
  "The rule order the cycle-rule and cycle-root-rule tests bind to *RULES*: a
test that cycles a rule supplies the order it steps through.")

(test cycle-rule-steps-through-the-rules-and-wraps
  (let ((*rules* *cycle-rules*))
    (is (equal '(share-h () a b) (form-after '(master-stack () a b) 'a #'cycle-rule)))
    (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a #'cycle-rule)))
    (is (equal '(overlay () a b) (form-after '(share-v () a b) 'a #'cycle-rule)))
    (is (equal '(tabbed () a b) (form-after '(overlay () a b) 'a #'cycle-rule)))
    (is (equal '(master-stack () a b) (form-after '(tabbed () a b) 'a #'cycle-rule)))))

(test params-survive-a-trip-round-the-rules
  ;; each rule owns its params, so cycling away and back finds them in force
  (let* ((*rules* *cycle-rules*)
         (tree (container 'master-stack
                          :params '(:master-stack (:ratio 1/3 :left-max 2))
                          :children (list (child 'a) (child 'b))))
         (wm (make-test-wm :tree tree :focus '(a))))
    (dotimes (i (length *cycle-rules*))
      (run-command wm #'cycle-rule))
    (let ((after (cell-tree (presented-cell wm))))
      (is (eq 'master-stack (container-rule after)))
      (is (equal '(:ratio 1/3 :left-max 2) (stored-rule-params after))))))

(test cycle-rule-reaches-an-accordion-listed-after-tabbed
  ;; a cycle that lists accordion after tabbed offers it next, then wraps to the
  ;; first. The order the WM ships is config, not behaviour (STD-001): a test
  ;; supplies the order it steps through.
  (let ((*rules* (append *cycle-rules* '(accordion))))
    (is (equal '(accordion () a b) (form-after '(tabbed () a b) 'a #'cycle-rule)))
    (is (equal '(master-stack () a b) (form-after '(accordion () a b) 'a #'cycle-rule)))))

(test cycle-rule-from-an-unlisted-rule-goes-to-the-first
  (let ((*rules* *cycle-rules*))
    (with-rules ((unlisted))
      (is (eq 'master-stack
              (first (form-after (list unlisted nil 'a 'b) 'a #'cycle-rule)))))
    ;; the list it steps through is *rules*
    (let ((*rules* '(share-v overlay)))
      (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a #'cycle-rule)))
      (is (equal '(overlay () a b) (form-after '(share-v () a b) 'a #'cycle-rule))))))

(test cycle-rule-acts-on-the-container-holding-the-focus
  (let ((*rules* *cycle-rules*))
    (is (equal '(master-stack () a (overlay () b c))
               (form-after '(master-stack () a (share-v () b c)) 'b #'cycle-rule)))
    (is (equal '(share-h () a (share-v () b c))
               (form-after '(master-stack () a (share-v () b c)) 'a #'cycle-rule)))))

(test cycle-rule-without-focus-acts-on-the-root
  (let ((*rules* *cycle-rules*))
    (dolist (focus '(nil :no-seat))
      (is (equal '(share-h () a (share-v () b c))
                 (form-after '(master-stack () a (share-v () b c)) focus
                             #'cycle-rule))))))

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
  (let ((*rules* *cycle-rules*)
        (form '(master-stack () a (share-v () b c))))
    ;; the focus is nested; the target names the root all the same
    (is (equal '(overlay () a (share-v () b c))
               (form-after form 'c (lambda () (set-rule 'overlay :root)))))
    (is (equal '(share-h () a (share-v () b c))
               (form-after form 'c (lambda () (cycle-rule :root)))))
    (is (equal '(master-stack () a (overlay () b c))
               (form-after form 'a (lambda () (set-rule 'overlay 'b)))))))

(test set-rule-and-cycle-rule-ignore-a-focus-outside-the-tree
  ;; no fallback to the root: the focused window is not in the tree
  (let ((*rules* *cycle-rules*))
    (dolist (command (list (lambda () (set-rule 'overlay)) #'cycle-rule))
      (is-command-noop '(master-stack () a (share-v () b c)) 'elsewhere command))))

;;; run-h is root-only: refused below the root, never offered there

(defparameter *row-with-a-column* '(share-h () a (share-v () b c))
  "A root, and below it a column holding b and c.")

(defun refusal-after (form focus command &key area)
  "Run COMMAND on a WM built from FORM and FOCUS, as for FORM-AFTER. Return the
literal of the tree afterwards, and the text of each warning it signalled."
  (multiple-value-bind (warnings after)
      (warnings-from (lambda () (form-after form focus command :area area)))
    (values after warnings)))

(defun is-refused (form focus command &key area)
  "Check that COMMAND, run on FORM with FOCUS, warns once, naming run-h, and
leaves the cell's tree the very same object."
  (let ((warnings (warnings-from
                   (lambda () (is-command-noop form focus command :area area)))))
    (is (= 1 (length warnings)) "expected one warning, got ~S" warnings)
    (is (every (lambda (text) (search "run-h" text)) warnings)
        "the warning does not name run-h: ~S" warnings)))

(test set-rule-run-h-below-the-root-warns-and-changes-nothing
  ;; the focus's container is the column, then a named window's, never the root
  (is-refused *row-with-a-column* 'c (lambda () (set-rule 'run-h)))
  (is-refused *row-with-a-column* 'a (lambda () (set-rule 'run-h 'b)))
  (is-refused *row-with-a-column* nil (lambda () (set-rule 'run-h 'c))))

(test set-rule-run-h-at-the-root-sets-it
  (multiple-value-bind (after warnings)
      (refusal-after *row-with-a-column* 'c (lambda () (set-rule 'run-h :root)))
    (is (equal '(run-h () a (share-v () b c)) after))
    (is (null warnings)))
  ;; without an explicit target, the focused window's container is the root
  (is (equal '(run-h () a b)
             (form-after '(share-h () a b) 'a
                         (lambda () (set-rule 'run-h))))))

(test group-with-run-h-warns-and-changes-nothing
  (is-refused '(share-h () a b c) 'b
              (lambda () (group :right 'run-h)) :area *plan-area*))

(test group-with-run-h-stays-silent-without-a-partner
  (multiple-value-bind (after warnings)
      (refusal-after '(share-h () a b c) 'a
                     (lambda () (group :left 'run-h)) :area *plan-area*)
    (is (equal '(share-h () a b c) after))
    (is (null warnings))))

(test cycle-rule-from-a-run-h-root-goes-to-the-first-rule
  (let ((*rules* *cycle-rules*))
    (is (equal '(master-stack () a b)
               (form-after '(run-h (:width 1/3) a b) 'a #'cycle-rule)))
    (is (equal '(master-stack () a b)
               (form-after '(run-h (:width 1/3) a b) nil
                           (lambda () (cycle-rule :root)))))))

(defparameter *rules-with-a-strip* '(share-h run-h share-v)
  "A *RULES* with a root-only rule in the middle.")

(test cycle-rule-below-the-root-steps-past-a-root-only-rule-and-keeps-cycling
  (let ((*rules* *rules-with-a-strip*))
    (is (equal '(share-h () a (share-v () b c))
               (form-after '(share-h () a (share-h () b c)) 'b
                           #'cycle-rule)))
    ;; and from the last rule it wraps to the first
    (is (equal '(share-h () a (share-h () b c))
               (form-after '(share-h () a (share-v () b c)) 'b
                           #'cycle-rule)))))

(test cycle-rule-at-the-root-offers-a-root-only-rule
  (let ((*rules* *rules-with-a-strip*))
    (is (equal '(run-h () a (share-v () b c))
               (form-after *row-with-a-column* 'c (lambda () (cycle-rule :root)))))
    (is (equal '(share-v () a (share-v () b c))
               (form-after '(run-h (:width 1/3) a (share-v () b c)) 'c
                           (lambda () (cycle-rule :root)))))))

;;; toggle-share and strip. Neither reads *RULES*: run-h alone is none of their rules.

(test toggle-share-turns-a-container-between-side-by-side-and-stacked
  (let ((*rules* '(run-h)))
    (is (equal '(share-v () a b) (form-after '(share-h () a b) 'a 'toggle-share)))
    (is (equal '(share-h () a b) (form-after '(share-v () a b) 'a 'toggle-share)))
    (is (equal '(share-h () a b) (form-after '(tabbed () a b) 'a 'toggle-share))
        "any other rule goes to side by side first")))

(test toggle-share-acts-on-the-selected-container
  (let ((wm (select-up (history-wm '(share-h () a (share-v () b (tabbed () c d))) 'c) 2)))
    (run-command wm #'toggle-share)
    (is (equal '(share-h () a (share-h () b (tabbed () c d))) (cell-form wm)))))

(test strip-makes-the-root-a-strip-whatever-is-focused-or-selected
  (let ((*rules* '(share-h)))
    (dolist (focus '(c nil :no-seat))
      (is (equal '(run-h () a (share-v () b c))
                 (form-after '(share-h () a (share-v () b c)) focus 'strip))))
    (let ((wm (select-up (history-wm '(share-h () a (share-v () b c)) 'c) 1)))
      (run-command wm #'strip)
      (is (equal '(run-h () a (share-v () b c)) (cell-form wm)))
      (is (null (selected-container wm)) "a container is still selected"))))

(test strip-leaves-the-widths-of-a-strip-alone
  (is-command-noop '(run-h (:width 1/3) a b) 'a 'strip))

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

(defun resize-cases ()
  "(COMMAND EDGE SIGN FORM) for each of the eight resize commands."
  `((grow-left :left 1 ,*three-across*) (grow-right :right 1 ,*three-across*)
    (grow-up :top 1 ,*three-down*) (grow-down :bottom 1 ,*three-down*)
    (shrink-left :left -1 ,*three-across*) (shrink-right :right -1 ,*three-across*)
    (shrink-up :top -1 ,*three-down*) (shrink-down :bottom -1 ,*three-down*)))

(test resize-commands-move-their-edge-by-the-step
  (let ((*resize-step* 1/10))
    (loop for (command edge sign form) in (resize-cases)
          for expected = (expected-edge-move form edge (* sign *resize-step*))
          do (is (not (equal form expected))
                 "~S: the expected move changes nothing" command)
             (is (equal expected (form-after form 'b command))
                 "~S should move ~S by ~D step" command edge sign))))

(test resize-commands-read-the-resize-step
  (let ((*resize-step* 1/10))
    (is (equal (expected-edge-move *three-across* :right 1/10)
               (form-after *three-across* 'b #'grow-right)))
    (is (equal (expected-edge-move *three-down* :top -1/10)
               (form-after *three-down* 'b #'shrink-up)))))

(test a-resize-command-changes-one-column-of-a-strip
  (with-minimum-share
    (let ((*resize-step* 1/10)
          (strip '(run-h (:width 1/4) (a 1 1/2) (b 2) c)))
      ;; b is 1/4 wide: 7/20 and 3/20 are a tenth more and less
      (loop for (command expected) in
            '((grow-right (run-h (:width 1/4) (a 1 1/2) (b 2 7/20) c))
              (shrink-right (run-h (:width 1/4) (a 1 1/2) (b 2 3/20) c))
              (grow-left (run-h (:width 1/4) (a 1 2/5) (b 2 7/20) c))
              (shrink-left (run-h (:width 1/4) (a 1 3/5) (b 2 3/20) c)))
            do (is (equal expected (form-after strip 'b command)) "~S" command))
      (dolist (command '(grow-up grow-down shrink-up shrink-down))
        (is-command-noop strip 'b command)))))

;;; cycle-column-width: stepping a strip's column through preset widths

(defun is-preset-step (what tree fallback expected status)
  "Check that a step of b's column in TREE, under FALLBACK, gives the literal
EXPECTED and STATUS, or TREE itself for an EXPECTED of :same."
  (multiple-value-bind (after actual) (tree-cycle-column-width tree 'b fallback)
    (is (eq status actual) "~A: the status is ~S" what actual)
    (if (eq expected :same)
        (is (eq tree after) "~A: the tree changed" what)
        (is (equal expected (tree-form after)) "~A: ~S" what (tree-form after)))))

(test a-column-steps-through-the-presets-in-order
  (loop for (what root-width before expected) in
        '(("the next one" 1/4 1/4 1/2)
          ("a preset above the viewport's width" 1/4 1/2 2)
          ("out of numeric order" 1/4 2 1/3)
          ("the last wraps" 1/4 1/3 1/4)
          ("not listed" 1/4 2/5 1/4)
          ("implicit, the root's width listed" 1/4 nil 1/2)
          ("implicit, the root's width not listed" 2/5 nil 1/4)
          ("stored at 3, shown as 2" 1/4 3 1/3))
        do (let* ((tree (tree-set-marks
                         (tree-of (strip-pair 1/4 before :width root-width))
                         'b (constantly '(:maximized :on))))
                  (after (tree-cycle-column-width tree 'b '(1/4 1/2 2 1/3))))
             (is-preset-step what tree '(1/4 1/2 2 1/3)
                             (strip-pair 1/4 expected :width root-width) :changed)
             (is (equal '(:maximized :on) (child-marks (tree-child after 'b)))
                 "~A: the marks are lost" what)
             (dolist (other '(a c))
               (is (eq (tree-child tree other) (tree-child after other))
                   "~A: ~A is rebuilt" what other)))))

(test a-preset-matches-by-value
  ;; a computed width equals a preset and is another object
  (flet ((computed (n) (/ n (* 4 n))))
    (let ((width (computed (length '(a b)))) (preset (computed (length '(a b c)))))
      (is (eql width preset) "fixture: equal")
      (is (not (eq width preset)) "fixture: two objects")
      (is-preset-step "the one after its equal" (tree-of (strip-pair 1/4 width :width 1))
                      (list 1/3 preset 3/4) (strip-pair 1/4 3/4 :width 1) :changed))))

(test a-list-of-one-makes-an-inherited-width-explicit
  (let ((explicit (strip-pair 1/4 1/3 :width 1/3)))
    (is-preset-step "inherited" (tree-of (strip-pair 1/4 nil :width 1/3)) '(1/3)
                    explicit :changed)
    (is-preset-step "explicit already" (tree-of explicit) '(1/3) :same :unchanged)
    (is-preset-step "stored at 3" (tree-of (strip-pair 1/4 3 :width 1/3)) '(2)
                    (strip-pair 1/4 2 :width 1/3) :changed)))

(test a-strips-own-presets-win-over-the-fallback
  (loop for (what own fallback expected) in
        '(("its own" (:widths (1/4 3/4)) (1/4 1/2) 3/4)
          ("its own, the fallback malformed" (:widths (1/4 3/4)) (1/4 0) 3/4)
          ("its own, the fallback off" (:widths (1/4 3/4)) nil 3/4)
          ("turned off" (:widths nil) (1/4 1/2) nil)
          ("none of its own" () (1/4 1/2) 1/2)
          ("none at all" () nil nil))
        do (flet ((strip (width) (apply #'strip-pair 1/4 width :width 1/5 own)))
             (is-preset-step what (tree-of (strip 1/4)) fallback
                             (if expected (strip expected) :same)
                             (if expected :changed :unchanged)))))

(test a-strips-own-presets-are-kept-unmodified-while-its-rule-changes
  (let* ((widths (list 1/4 3/4))
         (strip (tree-set-param (tree-of (strip-pair 1/4 1/4 :width 1/5))
                                :root :widths widths))
         (back (tree-set-rule (tree-set-rule strip :root 'share-h) :root 'run-h))
         (after (tree-cycle-column-width back 'b '(1/4 1/2))))
    (is (equal (strip-pair 1/4 3/4 :widths '(1/4 3/4) :width 1/5) (tree-form after)))
    (is (eq widths (getf (stored-rule-params after) :widths)))
    (is (equal '(1/4 3/4) widths))))

(defparameter *malformed-presets*
  (list (list "a symbol" 'presets) (list "a number" 1/4)
        (list "dotted" '(1/4 . 1/2)) (list "circular" (circular-list-of 1/4))
        (list "a zero" '(1/4 1/2 0)) (list "a negative" '(1/4 1/2 -1/3))
        (list "a float" '(1/4 1/2 0.75)) (list "a nil" '(1/4 1/2 nil))
        (list "a vector" (vector 1/4 1/2)) (list "above 2" '(1/4 1/2 21/10))
        (list "a repeat" '(1/4 1/2 1/4))
        (list "an equal ratio" (list 1/4 1/2 (/ (length '(a b)) 8))))
  "(WHAT PRESETS): most hold 1/4 with a valid width after it, so a step that
skipped the check would change a column 1/4 wide.")

(test a-malformed-list-of-presets-changes-nothing
  (loop with strip = (tree-of (strip-pair 1/4 1/4 :width 1/4))
        for (what presets) in *malformed-presets*
        do (is-preset-step what strip presets :same :invalid-presets)
           (is-preset-step (format nil "~A, the strip's own" what)
                           (tree-set-param strip :root :widths presets) '(1/4 1/2)
                           :same :invalid-presets)))

(test a-step-outside-a-strip-changes-nothing
  (dolist (presets '((1/4 1/2) (1/4 0)))
    (is-preset-step "a share-h root"
                    (tree-of '(share-h () (a 3 1/4) (b 2 1/4)))
                    presets :same :unchanged)
    (is-preset-step "a share-h root with presets of its own"
                    (tree-of '(share-h (:widths (1/4 0)) (a 3 1/4) (b 2 1/4)))
                    presets :same :unchanged)
    (is-preset-step "b is not in the strip" (tree-of '(run-h (:width 1/4) a (c 2 1/4)))
                    presets :same :unchanged)))

(test cycle-column-width-steps-the-column-of-the-focus
  (let ((*column-width-presets* '(1/4 1/2 2)))
    (flet ((strip (width)
             `(run-h (:width 1/4)
                     (a 3 1/4)
                     ((tabbed () d ((share-v () (b 2 1/4) (c 3 1/3)) 4 1/4)) 2 ,width))))
      (is (equal (strip-pair 1/4 2 :width 1/4)
                 (form-after (strip-pair 1/4 1/2 :width 1/4) 'b #'cycle-column-width)))
      (is (equal (strip-pair 1/4 3/4 :width 1/4 :widths '(1/4 3/4))
                 (form-after (strip-pair 1/4 1/4 :width 1/4 :widths '(1/4 3/4)) 'b
                             #'cycle-column-width))
          "the strip's own presets")
      ;; b is two containers deep; then one, two and three of them are outlined
      (dotimes (levels 4)
        (let ((wm (select-up (history-wm (strip 1/4) 'b) levels)))
          (is (null (warnings-from
                     (lambda () (run-command wm #'cycle-column-width))))
              "~D levels up: a step of effect is refused" levels)
          (is (equal (strip 1/2) (cell-form wm)) "~D levels up" levels)
          (run-command wm #'cycle-column-width)
          (is (equal (strip 2) (cell-form wm)) "~D levels up, twice" levels))))))

(test cycle-column-width-refuses-a-malformed-list-once
  (flet ((is-refused-once (what strip)
           (let ((refusals (command-refusals strip 'b #'cycle-column-width)))
             (is (= 1 (length refusals)) "~A: ~D refusals" what (length refusals))
             (dolist (name '(":widths" "*column-width-presets*"))
               (is (search name (format nil "~{~A~}" refusals))
                   "~A: the refusal does not say ~A" what name)))
           (is-command-noop strip 'b #'cycle-column-width)))
    (loop for (what presets) in *malformed-presets*
          do (let ((*column-width-presets* presets))
               (is-refused-once what (strip-pair 1/4 1/4 :width 1/4)))
             (let ((*column-width-presets* '(1/4 1/2)))
               (is-refused-once (format nil "~A, the strip's own" what)
                                (strip-pair 1/4 1/4 :width 1/4 :widths presets))))))

(test cycle-column-width-is-silent-where-it-does-not-apply
  (flet ((is-silent (what presets function)
           (let ((*column-width-presets* presets))
             (is (null (warnings-from function)) "~A" what))))
    (loop for (what form focus presets) in
          `(("no presets" ,(strip-pair 1/4 1/4 :width 1/4) b nil)
            ("turned off" ,(strip-pair 1/4 1/4 :width 1/4 :widths nil) b (1/4 1/2))
            ("no focus" ,(strip-pair 1/4 1/4 :width 1/4) nil (1/4 0))
            ("a share-h root" (share-h () (a 3 1/4) (b 2 1/4)) b (1/4 0)))
          do (is-silent what presets
                        (lambda () (is-command-noop form focus #'cycle-column-width))))
    (dolist (presets '((1/4 1/2) (1/4 0)))
      (is-silent "a float" presets
                 (lambda () (is-inert-with-a-float-focused #'cycle-column-width)))
      (let* ((wm (pinned-base-wm :form (strip-pair 1/4 1/4 :width 1/4)
                                 :pins (list (list 'p *float-box*))
                                 :pinned-focus '(p)))
             (cells (list (presented-cell wm) (pinned-cell wm)))
             (trees (mapcar #'cell-tree cells)))
        (is-silent "a pin" presets
                   (lambda () (run-command wm #'cycle-column-width)))
        (is (every #'eq trees (mapcar #'cell-tree cells)))))))

;;; cycle-share: stepping an item's share of its container through presets

(defun is-share-step (what form item presets expected status)
  "Check that a share step of ITEM in the tree of FORM, under PRESETS, gives
the literal EXPECTED and STATUS, or the tree itself for an EXPECTED of :same."
  (let ((tree (tree-of form)))
    (multiple-value-bind (after actual) (tree-cycle-share tree item presets)
      (is (eq status actual) "~A: the status is ~S" what actual)
      (if (eq expected :same)
          (is (eq tree after) "~A: the tree changed to ~S" what (tree-form after))
          (is (equal expected (tree-form after)) "~A: ~S" what (tree-form after))))))

(test an-item-steps-through-the-shares-in-order
  ;; b's siblings weigh 3 in all: a share s takes a weight of 3s/(1-s)
  (loop for (what before after) in
        '(("not listed" 1 3/2) ("the next one" 3/2 3) ("by value" 3 6)
          ("the last wraps" 6 3/2))
        do (is-share-step what `(share-h () a (b ,before) (c 2)) 'b '(1/3 1/2 2/3)
                          `(share-h () a (b ,after) (c 2)) :changed)))

(test a-share-step-keeps-the-item-and-its-siblings
  (let* ((tree (tree-set-marks (tree-of '(share-v () a b (c 2))) 'b
                               (constantly '(:maximized :on))))
         (after (tree-cycle-share tree 'b '(1/2))))
    (is (= 3 (child-weight (tree-child after 'b))))
    (is (equal '(:maximized :on) (child-marks (tree-child after 'b))))
    (dolist (other '(a c))
      (is (eq (tree-child tree other) (tree-child after other)) "~A is rebuilt" other))))

(test a-share-is-of-the-items-own-container
  (is-share-step "a nested window" '(share-h () a (share-v () b c)) 'b '(2/3)
                 '(share-h () a (share-v () (b 2) c)) :changed)
  (let* ((tree (tree-of '(share-h () a (share-v () b c))))
         (column (second (lineage tree 'b)))
         (after (tree-cycle-share tree column '(2/3))))
    (is (equal '(share-h () a ((share-v () b c) 2)) (tree-form after)) "a container")))

(test a-share-counts-the-open-siblings
  (is-share-step "a minimised sibling" '(share-h () a b ((:minimised c) 3)) 'b '(1/2 2/3)
                 '(share-h () a (b 2) ((:minimised c) 3)) :changed)
  (is-share-step "a minimised item" '(share-h () a b (:minimised c)) 'c '(1/2 2/3)
                 :same :unchanged)
  (is-share-step "alone among open siblings" '(share-h () a (:minimised b)) 'a '(1/2)
                 :same :unchanged))

(test a-share-step-changes-nothing-where-weights-do-not-divide
  (dolist (presets '((1/2) (1/2 0)))
    (loop for (what form) in
          '(("a strip" (run-h (:width 1/4) a b c))
            ("tabs" (tabbed () a b c))
            ("an overlay" (overlay () a b c))
            ("an accordion" (accordion () a b c))
            ("master-stack" (master-stack () a b c)))
          do (is-share-step what form 'b presets :same :unchanged))
    (let ((tree (tree-of '(share-h () a b))))
      (is (eq tree (tree-cycle-share tree tree presets)) "the root"))
    (is-share-step "absent" '(share-h () a c) 'b presets :same :unchanged)))

(test a-share-step-without-a-change-is-the-tree
  (is-share-step "at the one preset" '(share-h () a b) 'b '(1/2) :same :unchanged)
  (is-share-step "no presets" '(share-h () a b) 'b nil :same :unchanged))

(test a-malformed-list-of-shares-changes-nothing
  (loop for (what presets) in (list* '("a whole" (1/3 1)) '("above a whole" (1/3 3/2))
                                     *malformed-presets*)
        do (is-share-step what '(share-h () a (b 1/3) (c 2/3)) 'b presets
                          :same :invalid-presets)))

(test cycle-share-steps-the-selection
  (let ((*share-presets* '(1/2 2/3)))
    (is (equal '(share-h () a (share-v () (b 2) c))
               (form-after '(share-h () a (share-v () b c)) 'b #'cycle-share)))
    (let ((wm (select-up (history-wm '(share-h () a (share-v () b c)) 'b) 1)))
      (run-command wm #'cycle-share)
      (is (equal '(share-h () a ((share-v () b c) 2)) (cell-form wm)) "the column"))))

(test cycle-share-refuses-a-malformed-list-once
  (loop for (what presets) in *malformed-presets*
        do (let* ((*share-presets* presets)
                  (refusals (command-refusals '(share-h () a b) 'b #'cycle-share)))
             (is (= 1 (length refusals)) "~A: ~D refusals" what (length refusals))
             (is (search "*share-presets*" (format nil "~{~A~}" refusals))
                 "~A: the refusal does not name the variable" what)
             (is-command-noop '(share-h () a b) 'b #'cycle-share))))

(test cycle-share-is-silent-where-it-does-not-apply
  (dolist (presets '((1/2 2/3) (1/2 0)))
    (let ((*share-presets* presets))
      (loop for (what form focus) in
            '(("tabs" (tabbed () a b) b) ("no focus" (share-h () a b) nil))
            do (is (null (warnings-from (lambda () (is-command-noop form focus #'cycle-share))))
                   "~A" what))
      (is (null (warnings-from (lambda () (is-inert-with-a-float-focused #'cycle-share))))
          "a float"))))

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
                (plan-placement (cell-plan (presented-cell wm)) window))))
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

(test focus-down-enters-a-folded-container-at-the-window-a-press-would-take
  ;; The seat's own history decides which window a fold's strip stands for, as
  ;; it decides which window a press on that strip focuses (IMP-135, SL-027):
  ;; with c the more recent, c is the strip's subject, not the tab group's
  ;; first window.
  (dolist (form (list *fold-beside-an-open-child*
                      '(accordion () a (accordion () b c) d)
                      '(accordion () a (share-v () b c) d)))
    (is-focus-after 'c form '(c a) 'focus-down)))

(test focus-up-enters-a-folded-container-from-below
  ;; d is the most recent, so it is the open child and the fold lies above it
  (is-focus-after 'b '(accordion () a (tabbed () b c) d) 'd 'focus-up))

(test an-arrow-onto-a-strip-follows-the-pressing-seats-history
  ;; both seats are on a, above the fold; of the windows in it the primary seat
  ;; was on b last, the second on d and then c. The second seat presses first:
  ;; the primary seat's press opens the fold
  (loop for (minimised expected) in '((() :d) ((:d) :c))
        for wm = (seated-wm '(((:base :d :c :b :a)) ((:base :b :c :d :a)))
                            :tree '(accordion () :a (share-v () :b :c :d)))
        for cell = (presented-cell wm)
        for (primary second) = (wm-seats wm)
        do (apply #'minimise-in wm :base minimised)
           (let* ((group (child-item (second (container-children (cell-tree cell)))))
                  (subject (subject-window group (orrery.wm:owned-windows wm cell)
                                           (seat-owned-history second cell wm))))
             (run-command-as wm second #'focus-down)
             (is (eq subject (keyboard-focus second wm))
                 "with ~S minimised, not the window a press on the strip takes"
                 minimised))
           (run-command-as wm primary #'focus-down)
           (is (equal (list :b expected) (keyboards wm))
               "with ~S minimised" minimised)))

(test an-arrow-passes-over-a-covered-strip
  ;; a pad covers every window of the folded group, so the arrow goes on to d.
  ;; This held before the arrow took the seat's history
  (let ((wm (seated-wm '(((:base :a)))
                       :tree '(accordion () :a (share-v () :b :c) :d)
                       :pads '(:b :c))))
    (is (equal '(:d) (keyboards-after wm #'focus-down)))))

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

(test move-with-no-room-along-the-axis-leaves-the-tree-alone
  (is-command-noop (named-form :flat-row) 'a 'move-left)
  (is-command-noop (named-form :flat-row) 'c 'move-right))

(test move-with-no-room-across-the-axis-wraps-the-root
  (is (equal '(share-v () b (share-h () a c))
             (form-after (named-form :flat-row) 'b 'move-up)))
  (is (equal '(share-v () (share-h () a c) b)
             (form-after (named-form :flat-row) 'b 'move-down)))
  (is (equal '(share-v () b (share-h () a (c 3) d))
             (form-after (named-form :column-in-row) 'b 'move-up))))

;;; move and root-only-refused-p report why nothing moved

(defun command-refusals (form focus command &key area)
  "The refusals COMMAND, run on a WM built from FORM and FOCUS, signals,
muffled, oldest first."
  (let ((wm (command-wm form focus :area area))
        (refusals '()))
    (handler-bind ((refusal (lambda (condition)
                              (push condition refusals)
                              (muffle-warning condition))))
      (run-command wm command))
    (nreverse refusals)))

(test move-returns-why-nothing-moved
  (is (equal '(:inadmissible :along-axis share-h)
             (run-command (command-wm (named-form :flat-row) 'c) #'move :right)))
  (is (equal '(:no-candidate)
             (run-command (command-wm '(share-h () a) 'a) #'move :right)))
  (is (null (run-command (command-wm (named-form :flat-row) 'b) #'move :right))))

(test move-refuses-a-root-only-root-and-still-returns-the-stop
  (let ((wm (command-wm '(run-h () a w) 'w))
        (refusals '()))
    (let ((stop (handler-bind ((refusal (lambda (condition)
                                          (push condition refusals)
                                          (muffle-warning condition))))
                  (run-command wm #'move :top))))
      (is (equal '(:inadmissible :root-only run-h) stop))
      (is (= 1 (length refusals)) "expected one refusal, got ~S" refusals)
      (is (search "run-h" (princ-to-string (first refusals)))))))

(test set-rule-and-group-refuse-a-root-only-rule
  ;; a plain warning would leave the socket answering :done
  (dolist (case (list (cons *row-with-a-column* (lambda () (set-rule 'run-h)))
                      (cons '(share-h () a b c) (lambda () (group :right 'run-h)))))
    (let ((refusals (command-refusals (car case) 'b (cdr case)
                                      :area *plan-area*)))
      (is (= 1 (length refusals)) "~S: ~S" (cdr case) refusals)
      (is (search "run-h" (princ-to-string (first refusals)))))))

;;; move: the invoking seat's history and *entry-policy*

(defparameter *entry-form* '(share-h () a (share-v () b c d) e)
  "A tree that joining a to the right sends into the column b c d.")

(defun entry-form-after (seats invoking command)
  "The literal for the tree of *ENTRY-FORM* after COMMAND runs with *SEAT*
bound to INVOKING, in a WM with SEATS."
  (let ((wm (focus-seats-in-cell (make-test-wm :tree *entry-form* :seats seats))))
    (run-command-as wm invoking command)
    (cell-form wm)))

(test move-passes-a-container
  (is (equal '(share-h () (share-v () b c d) a e)
             (entry-form-after (list (make-focused-seat :one 'a 'c)) nil 'move-right))))

(test join-enters-a-container
  (let ((seat (make-focused-seat :one 'a 'c))
        (*entry-policy* :after-recent))
    (is (equal '(share-h () (share-v () b c a d) e)
               (entry-form-after (list seat) nil 'join-right))
        "join-right under :after-recent"))
  (let ((seat (make-focused-seat :one 'a 'c))
        (*entry-policy* :last))
    (is (equal '(share-h () (share-v () b c d a) e)
               (entry-form-after (list seat) nil 'join-right))
        "join-right under :last")))

(test join-takes-the-history-of-the-invoking-seat
  ;; Recent children: primary c, invoking d; the first child is b, the last f.
  (let ((*entry-form* '(share-h () a (share-v () b c d f) e))
        (*entry-policy* :after-recent)
        (primary (make-focused-seat :primary 'a 'c))
        (invoking (make-focused-seat :invoking 'a 'd)))
    (is (equal '(share-h () (share-v () b c d a f) e)
               (entry-form-after (list primary invoking) invoking 'join-right))
        "join-right follows the invoking seat's history")
    (is (equal '(share-h () (share-v () b c a d f) e)
               (entry-form-after (list primary invoking) nil 'join-right))
        "join-right without an invoking seat follows the primary seat")))

(test a-strip-refuses-a-join-out-of-its-top
  (let ((form '(run-h () a b)))
    (loop for (move join) in '((move-up join-up) (move-down join-down))
          do (is-refused form 'a join)
             (multiple-value-bind (moved-after move-warnings)
                 (refusal-after form 'a move)
               (declare (ignore moved-after))
               (multiple-value-bind (joined-after join-warnings)
                   (refusal-after form 'a join)
                 (declare (ignore joined-after))
                 (is (= 1 (length join-warnings))
                     "~S signalled ~S" join join-warnings)
                 (is (equal move-warnings join-warnings)
                     "~S warns ~S where ~S warns ~S"
                     join join-warnings move move-warnings))))))

;;; define-side-commands

(test define-side-commands-names-do-not-depend-on-print-case
  (let* ((*print-case* :downcase)
         (expansion (macroexpand-1
                     '(orrery.commands::define-side-commands probe (side)
                       "doc" side)))
         (names (loop for (name nil) in (rest (second expansion))
                     collect name)))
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

(test group-down-takes-a-folded-container-as-a-unit
  ;; the strip stands for the container, so its tabs come along together
  (is (equal '(accordion () (share-v () a (tabbed () b c)) d)
             (form-after *fold-beside-an-open-child* '(c a) 'group-down
                         :area *plan-area*))))

(test the-group-command-in-a-strip-ignores-the-column-rule
  (with-column-rule ('tabbed)
    (let ((column '(run-h (:column-rule tabbed) (share-v () a b c) d)))
      (is (equal '(run-h (:column-rule tabbed)
                   (share-v () ((share-v () a b) 2) c) d)
                 (form-after column 'a 'group-down :area *plan-area*)))
      (is (equal '(run-h (:column-rule tabbed)
                   (share-v () ((share-v () a b) 2) c) d)
                 (form-after column 'b 'group-up :area *plan-area*)))
      (is (equal '(run-h (:column-rule tabbed) (share-h () a b))
                 (form-after '(run-h (:column-rule tabbed) a b) 'a 'group-right
                             :area *plan-area*))))))

(test group-without-a-neighbour-on-that-side-leaves-the-tree-alone
  (dolist (command '(group-left group-up group-down))
    (is-command-noop (named-form :flat-row) 'a command :area *plan-area*)))

;;; An empty fresh plan: nothing to focus, nothing to group with

(test focus-and-group-do-nothing-without-an-area
  (is-focus-after 'b (named-form :flat-row) 'b 'focus-right :area nil)
  (is-command-noop (named-form :flat-row) 'b 'group-right :area nil))

(test focus-and-group-roll-back-when-a-rule-fails
  (with-rules ((root))
    (with-rule-functions ((root (lambda (children params rect active)
                                  (declare (ignore children params rect active))
                                  (error "orrery-test-rule-boom"))))
      (dolist (command '(focus-right group-right))
        (let* ((wm (command-wm (list root nil 'a 'b) 'a :area *plan-area*))
               (names (context-names wm))
               (reports (run-command-in-unit wm (lambda ()
                                                  (rename-current-context wm)
                                                  (funcall command)))))
          (is (= 1 (length reports))
              "~S: the failing rule was not reported once: ~S" command reports)
          (is (equal names (context-names wm))
              "~S: the edit made before the failure stayed" command))))))

;;; cycle-root-rule and the target of cycle-rule

(defparameter *columns-in-row* '(share-h () (share-v () a b) (share-v () c d))
  "A root whose children are all containers.")

(test cycle-root-rule-changes-only-the-root-with-a-focus
  (let ((*rules* *cycle-rules*))
    (is (equal '(share-v () (share-v () a b) (share-v () c d))
               (form-after *columns-in-row* 'a 'cycle-root-rule)))))

(test cycle-rule-changes-only-the-column-holding-the-focus
  (let ((*rules* *cycle-rules*))
    (is (equal '(share-h () (overlay () a b) (share-v () c d))
               (form-after *columns-in-row* 'a 'cycle-rule)))))

(test cycle-root-rule-changes-the-root-without-a-focus
  (let ((*rules* *cycle-rules*))
    (dolist (focus '(nil :no-seat))
      (is (equal '(share-v () (share-v () a b) (share-v () c d))
                 (form-after *columns-in-row* focus 'cycle-root-rule))))))

;;; Freshness (DEC-032): commands read the tree as it is now, not the stored
;;; plan. Each test stores a plan as arrange would, sending nothing, then runs
;;; its commands without arranging.

(defun run-on-stored-plan (wm commands &optional seat)
  "Store a plan for WM's cell from its plan inputs, as arrange does but sending
nothing; run each of COMMANDS in turn with *SEAT* bound to SEAT (NIL: the
primary seat invokes); check the stored plan is the same object afterwards."
  (let ((stored (replan (presented-cell wm) (plan-inputs wm))))
    (dolist (command commands)
      (run-command-as wm seat command))
    (is (eq stored (cell-plan (presented-cell wm))) "~S replaced the stored plan"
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
         (wm (focus-seats-in-cell
              (make-test-wm :tree (named-form :tabs-in-row)
                            :seats (list primary invoking) :area *plan-area*))))
    (run-on-stored-plan wm '(focus-left) invoking)
    (is (eq 'b (seat-focus invoking (presented-cell wm))))
    (is (eq 'a (seat-focus primary (presented-cell wm)))
        "the primary seat's focus moved")))

(defparameter *two-overlays* '(share-h () (overlay () a b c) (overlay () d e))
  "A row of two overlays: tabs at both ends.")

(test a-window-moved-from-an-overlay-leaves-it-and-shows
  ;; The primary seat's history, most recent first, is (b c d a e): the source
  ;; shows b. The overlay has no step, so one press of move-right leaves it for
  ;; the row beside the source, (overlay a c) b (overlay d e), and the source
  ;; shows its next most recent tab c, not its first child a.
  (let ((wm (focus-seats-in-cell
             (make-test-wm :tree *two-overlays*
                           :seats (list (make-focused-seat :primary 'b 'c 'd 'a 'e))
                           :area *plan-area*)))
        (*entry-policy* :after-recent))
    (run-on-stored-plan wm '(move-right))
    (is (equal '(share-h () (overlay () a c) b (overlay () d e)) (cell-form wm)))
    (is (fresh-visible-p wm 'c) "the source does not show its next most recent tab")
    (is (not (fresh-visible-p wm 'a)) "the source shows its first child")
    (is (fresh-visible-p wm 'b) "the moved window is not visible")))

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

;;; The seat selection (SL-008): select-parent and select-child pick a level
;;; above the focus, and set-rule and cycle-rule without a target act on it
;;; until the tree, the focus or the history changes (DEC-069, DEC-073,
;;; DEC-083).

(defparameter *three-level-form* '(share-h () a (share-v () b (tabbed () c d)))
  "Three levels above c: its parent is the tabbed container, its grandparent
the share-v one.")

(defparameter *columns-form* '(share-h () (share-v () a x) (share-v () b y))
  "Two columns: a selection on a at level 2 is the root, one on b's column is
not.")

(defun history-wm (form &rest history)
  "A WM whose cell holds FORM and whose one seat has focus HISTORY, most recent
first."
  (focus-seats-in-cell
   (make-test-wm :tree form :seats (list (apply #'make-focused-seat :seat-proxy history)))))

(defun form-after-cycles (wm cycles &optional seat)
  "The literal for WM's tree after cycle-rule ran CYCLES times as SEAT."
  (dotimes (i cycles (cell-form wm))
    (run-command-as wm seat #'cycle-rule)))

(test two-select-parents-then-set-rule-change-the-grandparent
  (let ((wm (select-up (history-wm *three-level-form* 'c) 2)))
    (run-command wm (lambda () (set-rule 'overlay)))
    (is (equal '(share-h () a (overlay () b (tabbed () c d))) (cell-form wm)))))

(test cycle-rule-steps-the-selected-containers-rule-each-time
  (let ((*rules* *cycle-rules*)
        (wm (select-up (history-wm *three-level-form* 'c) 2)))
    (is (equal '(share-h () a (overlay () b (tabbed () c d)))
               (form-after-cycles wm 1)))
    (is (equal '(share-h () a (tabbed () b (tabbed () c d)))
               (form-after-cycles wm 1)))))

(test set-rule-with-a-non-symbol-signals-a-type-error
  (let ((wm (select-up (history-wm *three-level-form* 'c) 1)))
    (dolist (rule '(42 "x"))
      (signals type-error (run-command wm (lambda () (set-rule rule))))
      (signals type-error (run-command wm (lambda () (set-rule rule :root)))))
    (is (equal *three-level-form* (cell-form wm)) "a refused rule edited the tree")))

(test select-child-lowers-the-selection-and-stops-at-the-window
  (let ((*rules* *cycle-rules*)
        (wm (select-up (history-wm *three-level-form* 'c) 2)))
    (run-command wm #'select-child)
    ;; level 1: the tabbed container
    (is (equal '(share-h () a (share-v () b (master-stack () c d)))
               (form-after-cycles wm 1)))
    ;; lowering past the window stays at the window, level 0: still c's container
    (run-command wm #'select-child)
    (run-command wm #'select-child)
    (is (equal '(share-h () a (share-v () b (share-h () c d)))
               (form-after-cycles wm 1)))))

;;; A pending switch (DEC-058, DEC-083): the selection waits out a switch that
;;; has not left its window, and a commit voids it.

(defun form-after-switch (finish)
  "Select the root on a in *COLUMNS-FORM*, start a switch to b, call FINISH
with the seat, then cycle-rule once; return the tree's literal."
  (let* ((*rules* *cycle-rules*)
         (wm (select-up (history-wm *columns-form* 'a 'b) 2))
         (seat (wm-seat wm)))
    (enter-mode seat '*test-release-keymap*
                (start-switch (history-in (seat-history seat) (presented-cell wm))))
    (funcall finish seat)
    (form-after-cycles wm 1)))

(test a-pending-switch-voids-the-selection-while-it-leaves-the-window
  (is (equal '(share-h () (share-v () a x) (overlay () b y))
             (form-after-switch #'identity))))

(test cancelling-a-switch-restores-the-selection
  (is (equal '(share-v () (share-v () a x) (share-v () b y))
             (form-after-switch #'leave-mode))))

(test committing-a-switch-voids-the-selection
  (is (equal '(share-h () (share-v () a x) (overlay () b y))
             (form-after-switch (lambda (seat) (leave-mode seat :commit t))))))

(test a-selection-made-during-a-pending-switch-holds-while-it-is-pending
  ;; the stored history does not change while the switch is pending (DEC-083)
  (let* ((*rules* *cycle-rules*)
         (wm (history-wm *columns-form* 'a 'b))
         (seat (wm-seat wm)))
    (enter-mode seat '*test-release-keymap*
                (start-switch (history-in (seat-history seat) (presented-cell wm))))
    (select-up wm 2)
    (is (equal '(overlay () (share-v () a x) (share-v () b y))
               (form-after-cycles wm 2)))))

;;; What voids a selection: cycle-rule then acts on the focus's container

(defun form-after-voiding (command &optional (history '(c)))
  "Select the grandparent of c in *THREE-LEVEL-FORM*, run COMMAND, then cycle-rule
once; return the tree's literal. The seat's focus history is HISTORY."
  (let ((*rules* *cycle-rules*))
    (let ((wm (select-up (apply #'history-wm *three-level-form* history) 2)))
      (run-command wm command)
      (form-after-cycles wm 1))))

(test a-focus-move-voids-the-selection
  (is (equal '(share-v () a (share-v () b (tabbed () c d)))
             (form-after-voiding #'focus-last '(c a)))))

(test a-swap-and-a-group-both-keep-the-selection
  ;; both edits act on the selection and keep it: swap-next moves the outlined
  ;; container and cycle-rule still acts on it, and group-left groups that
  ;; container with its left neighbour and still selects the container
  (is (equal '(share-h () (overlay () b (tabbed () c d)) a)
             (form-after-voiding #'swap-next)))
  (let* ((*style* (make-style))
         (seat (make-focused-seat :seat-proxy 'c))
         (wm (select-up (focus-seats-in-cell
                         (make-test-wm :tree *three-level-form* :seats (list seat)
                                       :area *plan-area*))
                        2)))
    (is (selected-container wm) "fixture: the selection applies before the edit")
    (run-command wm #'group-left)
    (is (equal '(share-h () ((share-h () a (share-v () b (tabbed () c d))) 2))
               (cell-form wm))
        "the container grouped with its left neighbour")
    (is (equal '(share-v () b (tabbed () c d)) (tree-form (selected-container wm)))
        "and the grouped container is still selected")))

(test an-explicit-target-voids-the-selection
  (is (equal '(overlay () a (share-v () b (master-stack () c d)))
             (form-after-voiding (lambda () (set-rule 'overlay :root))))))

(test cycle-root-rule-voids-the-selection
  (is (equal '(share-v () a (share-v () b (master-stack () c d)))
             (form-after-voiding #'cycle-root-rule))))

(test a-focus-that-leaves-and-returns-does-not-revive-the-selection
  (is (equal '(share-h () a (share-v () b (master-stack () c d)))
             (form-after-voiding (lambda () (focus-last) (focus-last)) '(c a)))))

;;; What keeps a selection

(test split-keeps-the-selection
  ;; it edits no tree and moves no focus
  (is (equal '(share-h () a (overlay () b (tabbed () c d)))
             (form-after-voiding #'split-right))))

(test an-edit-that-returns-the-same-tree-keeps-the-selection
  (is (equal '(share-h () a (overlay () b (tabbed () c d)))
             (form-after-voiding (lambda () (edit-tree (presented-cell) #'identity))))))

;;; unwrap (IMP-121): the selected container's children take its place, and
;;; the selection moves to the surviving parent (the user's settled defaults)

(test unwrap-keeps-the-focus-and-selects-the-surviving-parent
  (let* ((*rules* *cycle-rules*)
         (wm (select-up (history-wm *three-level-form* 'c) 1))
         (parent-id (container-id
                     (second (lineage (cell-tree (presented-cell wm))
                                      (selected-container wm))))))
    (is-true parent-id "fixture: the container the unwrap keeps has an id")
    (run-command wm #'unwrap)
    (is (equal '(share-h () a (share-v () b c d)) (cell-form wm)))
    (is (eq 'c (primary-focus wm)) "the focus left the window")
    (let ((shown (selected-container wm)))
      (is (container-p shown) "unwrap left nothing outlined")
      (when (container-p shown)
        (is (eq 'share-v (container-rule shown)))
        (is (equal parent-id (container-id shown))
            "the surviving parent lost its id")
        (is (not (eq shown (cell-tree (presented-cell wm))))
            "the root was selected, not the surviving parent")))
    ;; the selection acts: cycle-rule changes the parent, not the root
    (run-command wm #'cycle-rule)
    (is (equal '(share-h () a (overlay () b c d)) (cell-form wm)))))

(test unwrap-selects-the-parent-even-when-its-ancestor-collapses
  (let* ((form '(share-h () a (share-v () (share-v () b (tabbed () c d)))))
         (wm (select-up (history-wm form 'c) 1)))
    (run-command wm #'unwrap)
    (is (equal '(share-h () a (share-v () b c d)) (cell-form wm)))
    (is (eq (tree-container-of (cell-tree (presented-cell wm)) 'c)
            (selected-container wm)))))

(test unwrap-refuses-the-root-through-the-refusal-path
  (let* ((wm (select-up (history-wm *three-level-form* 'c) 3))
         (before (cell-tree (presented-cell wm)))
         (refusals '()))
    (handler-bind ((refusal (lambda (condition)
                              (push condition refusals)
                              (muffle-warning condition))))
      (run-command wm #'unwrap))
    (is (= 1 (length refusals)) "expected one refusal, got ~S" refusals)
    (is (eq before (cell-tree (presented-cell wm))) "the root was unwrapped")
    (when refusals
      (is (search "root" (princ-to-string (first refusals)))
          "the refusal does not name the root: ~S" refusals))))

(test unwrap-without-an-outlined-container-changes-nothing
  (let* ((wm (history-wm *three-level-form* 'c))
         (before (cell-tree (presented-cell wm))))
    (is (null (warnings-from (lambda () (run-command wm #'unwrap))))
        "unwrap spoke over an unoutlined window")
    (is (eq before (cell-tree (presented-cell wm))))
    (is (eq 'c (primary-focus wm)))))

(test a-no-op-unwrap-after-an-unrelated-edit-leaves-the-selection-void
  ;; ISS-037: the voided selection was handed the stored tree and applied again
  (let ((wm (select-up (history-wm *three-level-form* 'c) 2)))
    (is (selected-container wm) "fixture: the selection applies before the edit")
    (run-command wm (lambda ()
                      (edit-tree (presented-cell)
                                 (lambda (tree)
                                   (container-with-param tree :marker t)))))
    (is (null (selected-container wm)) "fixture: the unrelated edit voided it")
    (run-command wm #'unwrap)
    (is (null (selected-container wm))
        "unwrap changed nothing and revived the selection: outlined-container ~S"
        (selected-container wm))))

;;; Seats (DEC-081)

(defun two-seat-wm ()
  "A WM holding *THREE-LEVEL-FORM* with a seat on c and a seat on d; return it and
the two seats."
  (let* ((one (make-focused-seat :one 'c))
         (two (make-focused-seat :two 'd))
         (wm (focus-seats-in-cell
              (make-test-wm :tree *three-level-form* :seats (list one two)))))
    (values wm one two)))

(test two-seats-keep-independent-selections
  (let ((*rules* *cycle-rules*))
    ;; seat one selects the share-v container, seat two the root
    (multiple-value-bind (wm one two) (two-seat-wm)
      (select-up wm 2 one)
      (select-up wm 3 two)
      (is (equal '(share-v () a (share-v () b (tabbed () c d)))
                 (form-after-cycles wm 1 two))))
    (multiple-value-bind (wm one two) (two-seat-wm)
      (select-up wm 2 one)
      (select-up wm 3 two)
      (is (equal '(share-h () a (overlay () b (tabbed () c d)))
                 (form-after-cycles wm 1 one))))))

(test one-seats-tree-edit-voids-the-others-selection
  (let ((*rules* *cycle-rules*))
    (multiple-value-bind (wm one two) (two-seat-wm)
      (select-up wm 2 one)
      (select-up wm 3 two)
      (form-after-cycles wm 1 two)
      ;; the tree is not the one seat one selected in: it acts at level 0, on
      ;; c's container
      (is (equal '(share-v () a (share-v () b (master-stack () c d)))
                 (form-after-cycles wm 1 one))))))

;;; The selected item (SL-014): movement, swap, promote, demote and resize act
;;; on the outlined container when one is outlined, else on the focused window,
;;; and keep the selection on it; shaping acts on the selection's container.

(defun outlined-wm (form focus levels)
  "A WM holding FORM whose one seat has FOCUS in focus and has selected the
container LEVELS above it."
  (select-up (history-wm form focus) levels))

(defun outline-id (wm)
  "The id of the container WM's seat has outlined in the stored tree, or nil."
  (let ((container (selected-container wm)))
    (and container (container-id container))))

(defun presses (wm commands)
  "Run each of COMMANDS on WM in turn: after each, the literal for the cell's
tree consed with the id of the container the seat has outlined."
  (mapcar (lambda (command)
            (run-command wm command)
            (cons (cell-form wm) (outline-id wm)))
          commands))

(test move-right-moves-the-outlined-container-and-keeps-it-outlined
  (let* ((wm (outlined-wm '(share-h () a (share-v () b c) d e) 'b 1))
         (id (outline-id wm)))
    (is (integerp id) "fixture: a container is outlined")
    (is (equal `(((share-h () a d (share-v () b c) e) . ,id)
                 ((share-h () a d e (share-v () b c)) . ,id))
               (presses wm '(move-right move-right))))))

(test move-down-wraps-the-root-and-keeps-the-outlined-container-outlined
  ;; The wrap stamps a new root, so the cell stores a copy of the tree the kept
  ;; selection was made in: it applies only when re-stamped against the stored
  ;; tree (RSK-011).
  (let* ((wm (outlined-wm '(share-h () a (tabbed () b c)) 'b 1))
         (old-root (cell-tree (presented-cell wm)))
         (id (outline-id wm)))
    (run-command wm 'move-down)
    (let ((new-root (cell-tree (presented-cell wm))))
      (is (not (eq old-root new-root)) "fixture: the root did not wrap")
      (is (eq 'share-v (container-rule new-root)))
      (is (integerp (container-id new-root)) "the new root has no id")
      (is (not (eql (container-id old-root) (container-id new-root))))
      (is (equal id (outline-id wm)) "the outline left the container")
      (is (equal '(tabbed () b c) (tree-form (selected-container wm)))))))

(test grow-right-moves-the-outlined-containers-edge-and-keeps-it-outlined
  (let* ((*resize-step* 1/10)
         (form '(share-h () x (share-v () a (share-h () b c)) y))
         (tree (tree-of form))
         (expected (tree-form (tree-move-edge tree (second (lineage tree 'b))
                                              :right *resize-step*)))
         (focus-edge (tree-form (tree-move-edge tree 'b :right *resize-step*)))
         (wm (outlined-wm form 'b 1))
         (id (outline-id wm)))
    (is (not (equal form expected)) "fixture: the container's edge move changes nothing")
    (is (not (equal focus-edge expected)) "fixture: the two edges move alike")
    (is (equal `((,expected . ,id)) (presses wm '(grow-right))))))

(test movement-with-the-root-outlined-leaves-the-tree-and-the-outline
  (let ((*resize-step* 1/10))
    (dolist (command '(move-left move-right move-up move-down swap-next
                       swap-previous promote grow-right shrink-left demote))
      (let* ((wm (outlined-wm '(share-h () a (share-v () b c)) 'b 2))
             (root (cell-tree (presented-cell wm))))
        (run-command wm command)
        (is (eq root (cell-tree (presented-cell wm))) "~S edited the tree" command)
        (is (eq root (selected-container wm)) "~S lost the root outline" command)))))

(test shaping-with-the-root-outlined-reaches-the-root
  (let ((wm (outlined-wm '(share-h () a (share-v () b c)) 'b 2)))
    (run-command wm 'rotate-next)
    (is (equal '(share-h () (share-v () b c) a) (cell-form wm)))))

(test shaping-without-a-focus-or-a-seat-reaches-the-root
  (dolist (focus '(nil :no-seat))
    (is (equal '(share-h () c a b)
               (form-after '(share-h () a b c) focus 'rotate-next))))
  ;; movement without a focus is covered by
  ;; commands-without-a-focused-window-leave-the-tree-alone
  (dolist (focus '(nil :no-seat))
    (is-command-noop '(share-h () a b c) focus 'demote)))

(test demote-moves-the-focused-window-to-last-place
  (is (equal '(share-h () (share-v () b c) d a)
             (form-after '(share-h () a (share-v () b c) d) 'a 'demote))))

(test demote-moves-the-outlined-container-to-last-place-and-keeps-it-outlined
  (let* ((wm (outlined-wm '(share-h () a (share-v () b c) d) 'b 1))
         (id (outline-id wm)))
    (is (equal `(((share-h () a d (share-v () b c)) . ,id))
               (presses wm '(demote))))))

(defparameter *rotatable* '(share-h () a (share-v () b (c 2) d) e)
  "A container of three children, weight 2 on the middle one, outlined at
level 1 from b.")

(test rotate-next-rotates-the-outlined-containers-children-and-keeps-the-outline
  (let* ((wm (outlined-wm *rotatable* 'b 1))
         (id (outline-id wm)))
    (is (equal `(((share-h () a (share-v () d b (c 2)) e) . ,id))
               (presses wm '(rotate-next))))
    (is (eq 'b (primary-focus wm)) "rotation moved the focus")))

(defun form-after-outlined (command)
  "The literal for *ROTATABLE* after COMMAND with the share-v container outlined."
  (let ((wm (outlined-wm *rotatable* 'b 1)))
    (run-command wm command)
    (cell-form wm)))

(test rotate-previous-rotates-the-outlined-containers-children-back
  (is (equal '(share-h () a (share-v () (c 2) d b) e)
             (form-after-outlined 'rotate-previous))))

(test mirror-reverses-the-outlined-containers-children
  (is (equal '(share-h () a (share-v () d (c 2) b) e)
             (form-after-outlined 'mirror))))

(test equalise-gives-the-outlined-containers-children-one-weight
  (is (equal '(share-h () a (share-v () b c d) e)
             (form-after-outlined 'equalise))))

(test the-outline-survives-two-moves-that-collapse-its-old-parent
  ;; T leaves share-v [T d], which collapses to d: the focus's lineage shortens
  ;; by a level, but the outline must follow T, not the stored level.
  (let* ((wm (outlined-wm '(share-h () a (share-v () (tabbed () b c) d)) 'b 1))
         (id (outline-id wm))
         (steps (presses wm '(move-right move-left))))
    (is (integerp id) "fixture: a container is outlined")
    (is (equal (list id id) (mapcar #'cdr steps)))
    (is (notany (lambda (step) (equal (car step) '(share-h () a (share-v () (tabbed () b c) d))))
                steps)
        "fixture: a move changed nothing")
    (is (not (equal (car (first steps)) (car (second steps)))))))

(test the-outline-drops-when-the-move-collapses-the-outlined-container
  ;; The cell holds share-v [tabbed [b c]] un-normalised. Moving it normalises
  ;; the tree, the one-child share-v collapses, and the moved item is gone: the
  ;; outline drops rather than land on another container at the stored level.
  (let ((wm (outlined-wm '(share-h () a (share-v () (tabbed () b c))) 'b 2)))
    (is (equal '(share-v () (tabbed () b c)) (tree-form (selected-container wm)))
        "fixture: the one-child share-v is outlined")
    (run-command wm 'move-left)
    (is (equal '(share-h () (tabbed () b c) a) (cell-form wm)))
    (is (null (selected-container wm)))))

;;; Sibling focus (SL-014): focus-next-sibling and focus-previous-sibling step
;;; from the selected item to its next or previous sibling, wrapping, focus a
;;; window in it and select it (DEC-162, DEC-165). Each test names the command
;;; it presses; none binds a key.

(defparameter *sibling-form* '(share-h () a (share-v () b c) d)
  "A root of three children: the window a, the container T [b c], the window d.")

(defun sibling-steps (wm command count)
  "Run COMMAND on WM COUNT times: after each press, the focus consed with the
literal of the container the seat has outlined, NIL for a window."
  (loop repeat count
        do (run-command wm command)
        collect (let ((container (selected-container wm)))
                  (cons (primary-focus wm) (and container (tree-form container))))))

(test sibling-focus-walks-the-ring-of-the-root-and-outlines-a-container-on-arrival
  (let ((t-form '(share-v () b c)))
    (is (equal `((b . ,t-form) (d) (a) (b . ,t-form))
               (sibling-steps (history-wm *sibling-form* 'a) 'focus-next-sibling 4)))
    (is (equal `((d) (b . ,t-form) (a))
               (sibling-steps (history-wm *sibling-form* 'a) 'focus-previous-sibling 3)))))

(test sibling-focus-inside-a-container-rings-its-children
  (let ((wm (history-wm *sibling-form* 'b)))
    (is (equal '((c) (b)) (sibling-steps wm 'focus-next-sibling 2)))
    (is (equal '((c) (b)) (sibling-steps wm 'focus-previous-sibling 2)))))

(test sibling-focus-picks-the-stepping-seats-recent-window-in-a-container
  (let* ((one (make-focused-seat :one 'c))
         (two (make-focused-seat :two 'a 'b))
         (wm (focus-seats-in-cell (make-test-wm :tree *sibling-form* :seats (list one two))))
         (cell (presented-cell wm)))
    (run-command-as wm two 'focus-next-sibling)
    (is (eq 'b (seat-focus two cell)) "the second seat followed the primary seat's window")
    (is (equal '(share-v () b c) (tree-form (selected-container wm two))))
    (is (eq 'c (seat-focus one cell)) "the primary seat's focus moved")))

(test sibling-focus-on-an-only-child-changes-nothing
  (dolist (command '(focus-next-sibling focus-previous-sibling))
    (let* ((wm (history-wm '(share-h () a) 'a))
           (seat (wm-seat wm))
           (cell (presented-cell wm))
           (tree (cell-tree cell))
           (history (seat-focus-history seat cell))
           (selection (seat-selection seat)))
      (run-command wm command)
      (is (eq tree (cell-tree cell)) "~S edited the tree" command)
      (is (eq 'a (primary-focus wm)))
      (is (equal history (seat-focus-history seat cell)) "~S changed the history" command)
      (is (eq selection (seat-selection seat)) "~S changed the selection" command))))

(test sibling-focus-with-the-root-outlined-changes-nothing
  (dolist (command '(focus-next-sibling focus-previous-sibling))
    (let* ((wm (outlined-wm '(share-h () a (share-v () b c)) 'b 2))
           (seat (wm-seat wm))
           (cell (presented-cell wm))
           (root (cell-tree cell))
           (history (seat-focus-history seat cell)))
      (is (eq root (selected-container wm)) "fixture: the root is outlined")
      (run-command wm command)
      (is (eq root (cell-tree cell)) "~S edited the tree" command)
      (is (equal history (seat-focus-history seat cell)) "~S changed the history" command)
      (is (eq 'b (primary-focus wm)))
      (is (eq root (selected-container wm)) "~S lost the root outline" command))))

(test sibling-focus-without-a-focus-or-a-seat-changes-nothing
  (dolist (focus '(nil :no-seat))
    (dolist (command '(focus-next-sibling focus-previous-sibling))
      (let* ((wm (command-wm *sibling-form* focus))
             (seat (wm-seat wm))
             (tree (cell-tree (presented-cell wm))))
        (run-command wm command)
        (is (eq tree (cell-tree (presented-cell wm))) "~S edited the tree" command)
        (when seat
          (is (null (primary-focus wm)) "~S gave a focus" command)
          (is (null (seat-selection seat)) "~S selected something" command))))))

(test a-sibling-step-leaves-a-sticky-keymap-with-no-switch-pending
  (let* ((wm (history-wm *sibling-form* 'a))
         (seat (wm-seat wm)))
    (enter-mode seat '*test-sticky-keymap*)
    (is (null (seat-switch seat)) "fixture: a switch is pending")
    (run-command wm 'focus-next-sibling)
    (is (eq 'b (primary-focus wm)) "the step did not happen")
    (is (eq '*test-sticky-keymap* (seat-keymap seat)))))

(test a-sibling-step-through-the-control-socket-discards-a-pending-switch
  ;; stored focus a, candidate d: committing would step from d to a, discarding
  ;; steps from a to T's window b
  (let* ((wm (history-wm *sibling-form* 'a 'd))
         (seat (wm-seat wm))
         (cell (presented-cell wm)))
    (enter-mode seat '*test-release-keymap*
                (start-switch (history-in (seat-history seat) cell)))
    (is (seat-switch seat) "fixture: no switch is pending")
    (is (eq 'd (seat-focus seat cell)) "fixture: the candidate is not in focus")
    (perform-command wm (lambda () (funcall 'focus-next-sibling)))
    (is (null (seat-switch seat)) "the switch was kept or committed")
    (is (eq '*root-keymap* (seat-keymap seat)) "the seat stayed in the switcher")
    (is (eq 'b (seat-focus seat cell)))
    (is (equal '(share-v () b c) (tree-form (selected-container wm)))
        "the sibling is not selected")))

;;; The session's own command: river ends the session, and every client with it.

(defun exit-session-sent (river-version)
  "Every request the EXIT-SESSION command and the MANAGE that follows it send to
a river whose window manager global is of RIVER-VERSION, oldest first, warnings
included."
  (let ((wm (session-wm river-version))
        ;; the seat is hand-built: its proxy is a keyword, which answers no VERSION
        (*cursor-theme* nil))
    (values (requests-sent (append *exit-session-requests* *manage-requests*)
                           (lambda ()
                             (run-command wm #'exit-session)
                             (let ((*wm* wm)) (manage wm))))
            wm)))

(test quit-ends-window-management-over-the-next-two-sequences
  "QUIT posts the stop and asks for a sequence, so a key press, which runs after
the sequence has read the stop, reaches river's stop as the control socket does:
the next sequence leaves for the stop, the one after sends it (IMP-215)."
  (with-test-root ((test-keymap))
    (let ((wm (session-wm 4))
          (*cursor-theme* nil))
      (setf (slot-value wm 'orrery.wm::display) :display) ; SEND flushes it
      (let ((sent (kinds (requests-sent
                          (acons :flush 'wl:wl-display-flush *manage-requests*)
                          (lambda ()
                            (run-command wm #'quit)
                            (let ((*wm* wm))
                              (manage wm)
                              (manage wm)))))))
        (is (equal '(:manage-dirty :flush) (subseq sent 0 2))
            "the command did not ask for a sequence: ~S" sent)
        (is (eq :stop (car (last sent))) "river's stop was not sent last: ~S" sent)))))

(test exit-session-only-asks-the-manage-sequence-to-end-the-session
  "The command itself sends nothing: the request waits for the end of a manage
sequence, so nothing orrery sends follows the exit (ISS-005)."
  (let* ((wm (session-wm 4))
         (sent (requests-sent *exit-session-requests*
                              (lambda () (run-command wm #'exit-session)))))
    (is (null sent) "the command sent the request itself")
    (is-true (wm-exit-requested wm) "the command did not ask for the request")))

(test exit-session-ends-the-wayland-session-last-in-the-sequence
  (with-test-root ((test-keymap))
    (multiple-value-bind (sent wm) (exit-session-sent 4)
      (is (eq :exit-session (first (first (last sent))))
          "the request is not the last one the sequence sends: ~S" (kinds sent))
      (is (eq (wm-manager wm) (second (first (calls-named :exit-session sent))))
          "the request went to another manager")
      (is (null (wm-exit-requested wm)) "the request stands after it was sent"))))

(test exit-session-sends-nothing-to-a-river-without-the-request
  (with-test-root ((test-keymap))
    (let ((sent (exit-session-sent 3)))
      (is (null (calls-named :exit-session sent)))
      (is (warning-names-p sent "exit_session" "version 3")
          "the warning does not say what river offers: ~S" sent))))

;;; exit-session refuses a river too old for it (RV-047 F-8). The tests bind
;;; *EXIT-SESSION-SINCE* and the manager's version, never the shipped default.

(defun exit-session-outcome (since river-version)
  "Call EXIT-SESSION through PERFORM-COMMAND on a WM whose manager is bound at
RIVER-VERSION, with *EXIT-SESSION-SINCE* bound to SINCE, then run a MANAGE.
Return the outcome, the requests sent and the WM."
  (let ((wm (session-wm river-version))
        (orrery.wm::*exit-session-since* since)
        (*cursor-theme* nil)
        (outcome nil))
    (with-test-root ((test-keymap))
      (let ((sent (requests-sent (append *exit-session-requests* *manage-requests*)
                                 (lambda ()
                                   (setf outcome (perform-command wm #'exit-session))
                                   (let ((*wm* wm)) (manage wm))))))
        (values outcome sent wm)))))

(test exit-session-is-refused-by-a-river-below-the-version-that-offers-it
  (multiple-value-bind (outcome sent wm) (exit-session-outcome 6 5)
    (is (eq :refused (first outcome)) "not refused: ~S" outcome)
    (when (eq :refused (first outcome))
      (is (and (search "exit_session" (first (second outcome)))
               (search "version 5" (first (second outcome))))
          "the refusal does not say what river offers: ~S" outcome))
    (is (null (calls-named :exit-session sent)) "the exit was sent: ~S" (kinds sent))
    (is (null (wm-exit-requested wm)) "the exit stayed requested")))

(test exit-session-is-requested-of-a-river-at-the-version-that-offers-it
  (multiple-value-bind (outcome sent wm) (exit-session-outcome 6 6)
    (is (eq :done (first outcome)) "refused: ~S" outcome)
    (is (null (third outcome)) "it warned: ~S" outcome)
    (is (= 1 (length (calls-named :exit-session sent))) "~S" (kinds sent))
    (is (eq (wm-manager wm) (second (first (calls-named :exit-session sent)))))))

;;; Refusals leave the WM as it was (RV-047 F-7): each of orrery's own refusing
;;; commands, through PERFORM-CALL, is refused and has changed nothing.

(defun refusal-wm ()
  "A WM with a home context holding a, a second one named \"web\" holding w and
x, and a trailing blank one."
  (destructuring-bind (a w) (adopted-windows :a :w)
    (let ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                            :contexts (list (list :tree (list 'share-h nil w 'x)
                                                  :name "web")))))
      (register-windows wm a w)
      wm)))

(test a-name-another-context-has-is-refused-by-rename-context
  (let ((wm (refusal-wm)))
    (is-refused-unchanged wm "already the name" #'rename-context
                          "web" (current-context wm))))

(test an-empty-name-is-refused-by-rename-context
  (let ((wm (refusal-wm)))
    (is-refused-unchanged wm "non-empty string" #'rename-context
                          "" (current-context wm))))

(test the-last-context-is-refused-by-close-context
  (let ((wm (refusal-wm)))
    (is-refused-unchanged wm "cannot be removed" #'close-context
                          (trailing-context wm))))

(test a-window-river-has-not-adopted-is-refused-by-attach-window
  (let ((wm (refusal-wm))
        (announced (make-window :announced :announced-node)))
    (setf (wm-windows wm) (append (wm-windows wm) (list announced)))
    (is-refused-unchanged wm "not an adopted" #'attach-window
                          announced (find-context wm "web"))))

(test a-window-the-source-does-not-hold-is-refused-by-move-window
  (let* ((wm (refusal-wm))
         (w (find-if (lambda (window) (eq :w (window-proxy window))) (wm-windows wm))))
    (is-refused-unchanged wm "not in the source" #'move-window
                          w (find-context wm "web") (current-context wm))))

(test a-position-no-context-has-is-refused-by-switch-context
  (let ((wm (refusal-wm)))
    (is-refused-unchanged wm "names no context" #'switch-context 99)))

(test a-position-no-context-has-is-refused-by-move-to-context
  (let ((wm (refusal-wm)))
    (is-refused-unchanged wm "names no context" #'move-to-context 99)))

(test a-drag-command-no-button-press-began-is-refused
  ;; RV-064 F-1 (C-17, C-98): the socket, or a key, can never start a drag.
  (let ((wm (refusal-wm)))
    (is-refused-unchanged wm "button binding" #'drag-resize)
    (is-refused-unchanged wm "button binding" #'drag-under-pointer)))

;;; Shell commands

(define-shell-commands
  (test-shell-command "echo orrery" "A shell command for tests."))

(test a-shell-command-spawns-its-command-line
  (is (equal '((:spawn "echo orrery"))
             (requests-sent '((:spawn . spawn)) #'test-shell-command))))

(test a-shell-command-carries-its-docstring
  (is (equal "A shell command for tests."
             (documentation 'test-shell-command 'function))))

;;; Shipped commands state their programs

(orrery.commands::define-tool-commands ("orrery-test-tool")
  (test-tool-command "orrery-test-tool" "A tool command for tests."))

(define-shell-commands
  (test-path-command "printf %s \"$PATH\" >\"$ORRERY_TEST_RECORD\""
                     "A shell command that records its PATH."))

(defparameter *tool-command-rows*
  '((("noctalia")
     toggle-bar raise-volume lower-volume toggle-mute toggle-mic-mute toggle-playback
     previous-track next-track raise-brightness lower-brightness
     toggle-control-center toggle-notifications toggle-dnd toggle-clipboard
     toggle-settings toggle-wallpaper reset-mic-volume toggle-launcher
     open-session-panel pick-window-panel pick-context-panel pick-send-panel
     pick-embed-panel pick-tree-panel)
    (("grim" "slurp") screenshot-area)
    (("grim") screenshot)
    (("wlopm") toggle-display-power)
    (("orrery" "noctalia") pick-orphan prompt-rename-context)
    (("orrery" "jq" "noctalia") pick-command))
  "(PROGRAMS . COMMANDS): the shipped commands that need each of PROGRAMS.")

(test a-shipped-command-names-the-program-it-misses
  (with-picker-world (wm)
    (loop for (programs . commands) in *tool-command-rows*
          do (dolist (missing programs)
               (with-environment-variable
                   ("PATH" (apply #'path-holding (remove missing programs :test #'equal)))
                 (dolist (command commands)
                   (let ((seat (in-a-mode wm))
                         (said (format nil "~(~A~) needs ~A, which is not on PATH"
                                       command missing)))
                     (multiple-value-bind (launches told refusals)
                         (launched-and-told wm command)
                       (is (null launches) "~S launched ~S" command launches)
                       (is (equal said told))
                       (is (equal (list (format nil "orrery: ~A." said)) refusals))
                       (is (eq '*test-sticky-keymap* (seat-keymap seat)))))))))))

(test a-program-installed-meanwhile-is-found
  (with-picker-world (wm)
    (let ((directory (path-holding)))
      (with-environment-variable ("PATH" directory)
        (is (null (launched-and-told wm #'test-tool-command)))
        (write-script (format nil "~A/orrery-test-tool" directory) "exit 0")
        (multiple-value-bind (launches told refusals)
            (launched-and-told wm #'test-tool-command)
          (is (= 1 (length launches)))
          (is (null told))
          (is (null refusals)))))))

(test a-users-shell-command-is-not-checked
  (with-picker-world (wm)
    (with-environment-variable ("PATH" (path-holding))
      (multiple-value-bind (launches told refusals)
          (launched-and-told wm #'test-shell-command)
        (is (equal '(("sh" "-c" "echo orrery")) launches))
        (is (null told))
        (is (null refusals))))))

(test a-shipped-line-runs-with-the-path-it-was-checked-on
  (with-picker-world (wm)
    (let* ((users-path (path-holding))
           (own-path (format nil "~A:~A" (path-holding) (uiop:getenv "PATH")))
           (tools (subseq own-path 0 (position #\: own-path)))
           (record (site-program "record")))
      (write-script (format nil "~A/orrery-test-tool" tools)
                    "printf %s \"$PATH\" >\"$ORRERY_TEST_RECORD\"")
      (call-with-environment-variables
       (append (saved-pair "PATH" users-path)
               (list (cons "PATH" own-path) (cons "ORRERY_TEST_RECORD" record)))
       (lambda ()
         (let ((*cursor-theme* nil))
           (flet ((path-seen-by (command)
                    (uiop:delete-file-if-exists record)
                    (uiop:wait-process (run-command wm command))
                    (and (probe-file record) (uiop:read-file-string record))))
             (is (equal own-path (path-seen-by #'test-tool-command)))
             (is (equal users-path (path-seen-by #'test-path-command))))))))))

;;; The window clipboard (IDE-036)

(defun pasted (wm)
  "Run paste-windows on WM and return the shell lines it spawned and the warnings it
gave, as REQUESTS-SENT records them."
  (requests-sent '((:spawn . spawn-on-own-path))
                 (lambda () (run-command wm #'paste-windows))))

(defun copied-into-dest (wm)
  "Run copy-windows on WM, a CONTAINER-MOVE-WM, then make \"dest\" current; return WM."
  (run-command wm #'copy-windows)
  (run-command wm #'switch-context "dest")
  wm)

(test paste-windows-attaches-the-copied-selection-in-order-and-focuses-its-first
  ;; At the start of the tiles, where attaching one by one would reverse them, and
  ;; with c used last, so that the focus on b is the paste's.
  (let ((wm (copied-into-dest
             (outlined-move-wm 2 :source-focus '(:b :c) :destination-tree '(share-h () :x :y)
                                 :destination-focus '(:y) :policy :first))))
    (is (null (pasted wm)))
    (is (equal '(share-h () :b :c :d :g :x :y) (proxy-form wm)))
    (is (equal '(:b) (keyboards wm)))
    (is (= 2 (length (window-contexts wm (called wm :b)))) "b left the context it was copied in")))

(test copy-windows-without-a-selection-takes-the-focused-window
  (let ((wm (copied-into-dest
             (container-move-wm :source-focus '(:a) :destination-tree '(share-h () :x)
                                :destination-focus '(:x)))))
    (is (null (pasted wm)))
    (is (equal '(share-h () :x :a) (proxy-form wm)))))

(test paste-windows-focuses-a-copied-window-the-context-already-holds
  (let ((wm (copied-into-dest
             (container-move-wm :source-focus '(:a) :destination-tree '(share-h () :x :a :y)
                                :destination-focus '(:y)))))
    (is (null (pasted wm)))
    (is (equal '(share-h () :x :a :y) (proxy-form wm)))
    (is (equal '(:a) (keyboards wm)))))

(test paste-windows-drops-a-window-closed-since-the-copy
  (let ((wm (copied-into-dest
             (outlined-move-wm 1 :source-focus '(:c) :destination-tree '(share-h () :x)
                                 :destination-focus '(:x)))))
    (setf (orrery.wm::window-closed-p (called wm :c)) t)
    (is (null (pasted wm)))
    (is (equal '(share-h () :x :d) (proxy-form wm)))
    (is (equal '(:d) (keyboards wm)))))

(test cut-windows-takes-the-selection-out-for-a-paste-beside-another-window
  ;; RFC-007 Q10: the keys' form of a drop on a window's side
  (let ((wm (container-move-wm :source-tree '(share-h () :a (share-v () :b :c) :e)
                               :source-focus '(:b))))
    (run-command wm #'start-span)
    (run-command wm #'span-forward)
    (is (= 1 (length (command-warnings wm #'cut-windows))) "the orphan warning")
    (is (equal '(share-h () :a :e) (proxy-form wm)))
    (run-command wm #'focus-window (called wm :a))
    (run-command wm #'split-down)
    (is (null (pasted wm)))
    (is (equal '(share-h () (share-v () :a :b :c) :e) (proxy-form wm)))
    (is (equal '(:b) (keyboards wm)))))

(test paste-windows-with-nothing-left-to-paste-opens-the-window-picker
  (let ((picker (list (list :spawn (shipped-line #'pick-window-panel)))))
    (with-shipped-programs
      (flet ((is-picker (wm why)
               (let ((before (proxy-form wm)))
                 (is (equal picker (pasted wm)) "~A: the picker did not open" why)
                 (is (equal before (proxy-form wm)) "~A: the tiles changed" why))))
        (is-picker (container-move-wm :source-focus '(:a)) "nothing copied")
        (let ((wm (container-move-wm :source-focus '(:a))))
          (run-command wm #'copy-windows)
          (setf (orrery.wm::window-closed-p (called wm :a)) t)
          (is-picker wm "the only copied window closed"))
        (let ((wm (container-move-wm :source-focus '(:a))))
          (run-command wm #'copy-windows)
          (pasted wm)
          (is-picker wm "already pasted"))))))

;;; Focus commands take focus (SL-012 PHASE-03, ISS-007): TAKE-FOCUS makes
;;; SEND-FOCUS send the focus even when it is unchanged, so a focus key takes
;;; the keyboard back from a layer surface. A command pair that returns to the
;;; focused window changes nothing, and still sends. Passive changes stay
;;; silent. What river is sent is read through FOCUS-SENT; each window's proxy is
;;; its name.

(defun focus-sent-after (form focus commands &key area)
  "Build a WM from the tree literal FORM, its windows named, with FOCUS, a list
of names, the most recent last; send its focus, run each of COMMANDS on it, and
return the requests the next SEND-FOCUS sends."
  (let* ((windows (windows-by-name 'a 'b 'c))
         (wm (make-test-wm :tree (sublis windows form) :area area
                           :focus (sublis windows focus))))
    (focus-sent wm)
    (dolist (command commands)
      (run-command wm command))
    (focus-sent wm)))

(test focus-last-landing-on-the-focused-window-still-sends
  ;; take-focus: focus-last twice goes to a, then back to b
  (is (equal '((:focus :seat b))
             (focus-sent-after '(share-h () a b c) '(a b) '(focus-last focus-last)))))

(test a-directional-focus-landing-on-the-focused-window-still-sends
  (is (equal '((:focus :seat b))
             (focus-sent-after (named-form :flat-row) '(b) '(focus-left focus-right)
                               :area *plan-area*))))

(test focus-in-layer-order-landing-on-the-focused-window-still-sends
  (is (equal '((:focus :seat b))
             (focus-sent-after '(share-h () a b c) '(b) '(focus-next focus-previous)))))

(test passive-focus-changes-to-the-focused-window-send-nothing
  (let* ((windows (windows-by-name 'a 'b 'c 'x 'y))
         (wm (make-test-wm :tree (sublis windows '(share-h () a b c))
                           :focus (sublis windows '(a b c))
                           :contexts (list (list :tree (sublis windows '(share-h () x y))
                                                 :focus (sublis windows '(y)))))))
    (focus-sent wm)
    ;; the fallback after a window that was not focused closes
    (forget-windows wm (list (window-in wm 'a)))
    (is (null (focus-sent wm)) "a close that left the focus sent focus")
    ;; entering the context it is already in
    (orrery.wm::enter-context wm (current-context wm))
    (is (eq 'c (window-proxy (primary-focus wm))))
    (is (null (focus-sent wm)) "enter-context sent focus that had not changed")))

;;; swap-last: the focused window and the previous one trade places (SL-012)

(defun form-and-focus-after-swap-last (form &rest history)
  "The literal for FORM's tree after swap-last on a WM whose one seat has focus
HISTORY, most recent first; and the window then in focus."
  (let ((wm (apply #'history-wm form history)))
    (run-command wm #'swap-last)
    (values (cell-form wm) (primary-focus wm))))

(test swap-last-trades-places-with-the-previous-window-and-keeps-focus-on-it
  (multiple-value-bind (form focus)
      (form-and-focus-after-swap-last '(share-h () (a 2) b c) 'c 'a)
    (is (equal '(share-h () (c 2) b a) form))
    (is (eq 'c focus)))
  (multiple-value-bind (form focus)
      (form-and-focus-after-swap-last '(share-h () a (share-v () b c)) 'a 'c)
    (is (equal '(share-h () c (share-v () b a)) form) "across containers")
    (is (eq 'a focus))))

(test swap-last-does-nothing-without-a-previous-window
  (is-command-noop '(share-h () a b) 'a #'swap-last))

(test swap-last-does-nothing-when-the-previous-window-is-not-in-the-tree
  (let ((wm (history-wm '(share-h () a b) 'a 'gone)))
    (let ((before (cell-tree (presented-cell wm))))
      (run-command wm #'swap-last)
      (is (eq before (cell-tree (presented-cell wm))))
      (is (eq 'a (primary-focus wm))))))

(test swap-last-does-nothing-without-a-focus-or-a-seat
  (is-command-noop '(share-h () a b) nil #'swap-last)
  (is-command-noop '(share-h () a b) :no-seat #'swap-last))

;;; The record on the window (SL-015 PHASE-02): SET-WINDOW-ATTRIBUTES writes it
;;; through the one funnel (VT-1), a merge that would exceed the record's bound is
;;; refused with the record untouched (VT-2), and the record outlives the tree
;;; edit and the context move its window goes through (VT-3).
;;;
;;; The byte figures the bounds are checked against are built and measured here
;;; from plain strings and SB-EXT:STRING-TO-OCTETS, never with the predicate
;;; under test.

(defun attribute-wm ()
  "A WM whose home context tiles the identified windows \"a1\" then \"b1\", the
primary seat focused on \"a1\", and whose second context, \"web\", holds \"w1\"."
  (destructuring-bind (a b w)
      (mapcar (lambda (id) (identified-window id)) '("a1" "b1" "w1"))
    (let ((wm (make-test-wm :tree (list 'share-h nil a b)
                            :focus (list a)
                            :contexts (list (list :tree (list 'share-h nil w)
                                                  :name "web")))))
      (register-windows wm a b w))))

(defun attribute-write (wm window text)
  "The outcome of SET-WINDOW-ATTRIBUTES on WINDOW with TEXT, its payload, called
as a request is: a payload from PARSE-ATTRIBUTES through PERFORM-COMMAND."
  (perform-command wm #'set-window-attributes window (parse-attributes text)))

(defun attribute-keyed-pairs (values)
  "One pair for each of VALUES, a value string, under the three-character key
k00, k01, … in order."
  (loop for value in values
        for n from 0
        collect (cons (format nil "k~2,'0D" n) value)))

;;; The write (VT-1)

(test set-window-attributes-stores-the-merged-record
  ;; rejects: a command that writes nothing, or one that stores the payload's
  ;; text or its jzon object rather than its map
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1"))
         (outcome (attribute-write wm window
                                   "{\"role\":\"editor\",\"target\":[\"1\",\"2\"]}")))
    (is (eq :done (first outcome)) "~S" outcome)
    (is (null (third outcome)) "the write warned: ~S" (third outcome))
    (is (equal '(("role" . "editor") ("target" "1" "2"))
               (window-attributes window)))))

(test a-second-set-window-attributes-keeps-the-first-key
  ;; rejects: a write that replaces the record instead of merging into it
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1")))
    (attribute-write wm window "{\"role\":\"editor\"}")
    (let ((second (attribute-write wm window "{\"zone\":\"left\"}")))
      (is (eq :done (first second)) "~S" second))
    (is (equal '(("role" . "editor") ("zone" . "left"))
               (window-attributes window)))))

(test set-window-attributes-overwrites-the-key-it-names
  ;; rejects: a merge that keeps the first value of a key, or leaves both
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1")))
    (attribute-write wm window "{\"role\":\"editor\"}")
    (attribute-write wm window "{\"role\":\"viewer\"}")
    (is (equal '(("role" . "viewer")) (window-attributes window)))))

(test set-window-attributes-creates-a-record-a-window-has-not
  ;; rejects: a write that needs the record to exist first, or that stores on
  ;; some other window
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1")))
    (is (null (window-attributes window)))
    (is (eq :done (first (attribute-write wm window "{\"role\":\"editor\"}"))))
    (is (equal '(("role" . "editor")) (window-attributes window)))))

(test an-empty-attribute-payload-is-a-done-noop
  ;; rejects: refusing {} as a malformed payload, and storing a fresh copy where
  ;; MERGE-ATTRIBUTES returns the record it was given
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1")))
    (is (eq :done (first (attribute-write wm window "{\"role\":\"editor\"}"))))
    (let ((before (window-attributes window)))
      (let ((empty (attribute-write wm window "{}")))
        (is (eq :done (first empty)) "~S" empty)
        (is (equal before (window-attributes window)))
        (is (eq before (window-attributes window))
            "the no-op stored a copy, not the record the merge returned")))))

(test set-window-attributes-answers-the-ordinary-done-with-no-data
  ;; rejects: a reply that carries the merged record as data, or echoes the
  ;; payload back, where a command's done carries none
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1"))
         (table (table-add-entry (make-table) (shipped-entry "set-window-attributes")))
         (call (make-call :entry (find-entry table "set-window-attributes")
                          :arguments (list window
                                           (parse-attributes "{\"role\":\"editor\"}"))))
         (*wm* wm)
         (outcome (perform-call call table))
         (reply (com.inuoe.jzon:parse
                 (encode-reply (outcome-reply call outcome)))))
    (is (eq :done (first outcome)) "~S" outcome)
    (is (null (nth-value 1 (gethash "err" reply))) "~S" reply)
    (is (eq 'null (gethash "ok" reply)) "the reply carried data: ~S" reply)
    (is (null (nth-value 1 (gethash "warnings" reply))) "~S" reply)
    (is (equal '(("role" . "editor")) (window-attributes window)))))

(defun set-window-attributes-doc-anchors ()
  "The grammar the published SET-WINDOW-ATTRIBUTES docstring must carry: the
client knows no types or flags, so COMMANDS is the only place a caller learns
what to send. The figures come from the bounds the predicates enforce, so the
doc cannot drift from them. Each anchor stays inside one line of the docstring."
  (list "JSON text" "object of key to a string" "or to an array of"
        "null value deletes the key" "A-Za-z0-9._-/"
        (format nil "1-~D characters from" +max-attribute-key-length+)
        (format nil "1-~D characters," +max-attribute-value-length+)
        (format nil "1-~D strings" +max-attribute-array-length+)
        (format nil "~D keys" +max-attribute-keys+)
        (format nil "~D UTF-8 bytes" +max-attribute-bytes+)))

(test set-window-attributes-publishes-its-grammar
  ;; rejects: a docstring that leaves the grammar in the design document, that
  ;; omits null deletion, the key charset, the value forms or the byte bound, or
  ;; whose figures disagree with the bounds enforced
  (let ((doc (documentation 'set-window-attributes 'function)))
    (is (stringp doc) "the command publishes no doc: ~S" doc)
    (when (stringp doc)
      (dolist (anchor (set-window-attributes-doc-anchors))
        (is (search anchor doc) "the doc does not say ~S: ~A" anchor doc)))))

;;; The record's bound (VT-2): the refusal leaves the record whole, and the
;;; figures asked for are measured here rather than by the predicate.

(test a-33rd-attribute-key-is-refused-and-leaves-the-record-alone
  ;; rejects: storing after REFUSE has warned and returned (the store must be on
  ;; the branch that returns), and IS-REFUSED-UNCHANGED alone, which compares
  ;; contexts only and cannot see the record
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1"))
         (legal (attribute-payload-text
                 (attribute-keyed-pairs (make-list 32 :initial-element "v")))))
    (is (eq :done (first (attribute-write wm window legal))))
    (let ((before (window-attributes window)))
      (is (= 32 (length before)))
      (let ((outcome (attribute-write wm window "{\"k32\":\"v\"}")))
        (is (eq :refused (first outcome)) "~S" outcome)
        (is (search "8192 UTF-8 bytes" (first (second outcome)))
            "the refusal does not name the bound: ~S" (second outcome)))
      (is (equal before (window-attributes window))
          "the refused write stored ~S" (window-attributes window))
      (is (not (assoc "k32" (window-attributes window) :test #'equal))))))

(test a-record-of-exactly-8192-utf8-bytes-is-stored
  ;; rejects: a byte bound off by one at 8,192, and a value bound that refuses a
  ;; 256-character value
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1"))
         (pairs (attribute-keyed-pairs
                 (append (make-list 30 :initial-element
                                    (make-string 256 :initial-element #\a))
                         (list (make-string 200 :initial-element #\a)
                               (make-string 23 :initial-element #\a)))))
         (text (attribute-payload-text pairs)))
    (is (= 32 (length pairs)))
    (is (= 8192 (compact-json-octets text)))
    (is (eq :done (first (attribute-write wm window text))))
    (let ((record (window-attributes window)))
      (is (= 32 (length record)))
      (is (equal (make-string 23 :initial-element #\a)
                 (cdr (assoc "k31" record :test #'equal)))))))

(test a-merge-over-8192-utf8-bytes-within-32-keys-is-refused
  ;; rejects: a bound counted in characters (4,385 characters are legal) and a
  ;; bound that only counts keys (32 keys are legal): only the byte count
  ;; refuses this merge
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1"))
         (wide (make-string 128 :initial-element #\é))
         (pairs (attribute-keyed-pairs (make-list 32 :initial-element wide)))
         (first-text (attribute-payload-text (subseq pairs 0 16)))
         (second-text (attribute-payload-text (subseq pairs 16)))
         (merged-text (attribute-payload-text pairs)))
    (is (= 4241 (compact-json-octets first-text)))
    (is (= 4241 (compact-json-octets second-text)))
    (is (<= (length pairs) 32))
    (is (= 4385 (compact-json-characters merged-text)))
    (is (< (compact-json-characters merged-text) 8192))
    (is (= 8481 (compact-json-octets merged-text)))
    (is (> (compact-json-octets merged-text) 8192))
    (is (eq :done (first (attribute-write wm window first-text))))
    (let ((before (window-attributes window)))
      (is (= 16 (length before)))
      (let ((second (attribute-write wm window second-text)))
        (is (eq :refused (first second)) "~S" second)
        (is (search "8192 UTF-8 bytes" (first (second second)))
            "the refusal does not name the bound: ~S" (second second)))
      (is (equal before (window-attributes window))
          "the refused write stored ~S" (window-attributes window)))))

;;; Where the record lives (VT-3): it is the window's, so a tree edit and a
;;; context move leave the same object, the same id and the same record.

(test a-record-survives-a-tree-edit-and-a-context-move
  ;; rejects: a per-cell or per-layout copy of the record, which the edit and the
  ;; move would leave behind, and a window replaced by an equal one
  (let* ((wm (attribute-wm))
         (window (window-by-id wm "a1"))
         (id (window-id window)))
    (is (eq :done (first (attribute-write wm window "{\"role\":\"editor\"}"))))
    (let ((before (window-attributes window)))
      (is (equal '(("role" . "editor")) before))
      ;; a real tree edit: the home context's SHARE-H holds a1 and b1, and the
      ;; focus stands on a1, so ROTATE-NEXT edits that container
      (run-command wm #'rotate-next)
      (is (equal (list "b1" "a1")
                 (mapcar #'window-id
                         (tree-windows (cell-tree (presented-cell wm)))))
          "fixture: rotate-next did not edit the home context")
      (is (equal before (window-attributes window)) "the tree edit lost the record")
      ;; a real context move: a1 leaves the home context for "web"
      (run-command wm #'move-window window (find-context wm "web")
                   (current-context wm))
      (is (equal (list (find-context wm "web")) (window-contexts wm window))
          "fixture: the move did not happen")
      (let ((found (window-by-id wm id)))
        (is (eq window found) "the move replaced the window object")
        (is (eq id (window-id found)) "the move replaced the window's id")
        (is (equal before (window-attributes found)) "the move lost the record")))))

;;; toggle-floating (SL-016 PHASE-05): the focused window floats, lifted in
;;; place, or is tiled again. Each test states its style, the policy of the
;;; WM (FLOATABLE-WM) and what it reads; the windows are real, since a symbol
;;; cannot hold a box. Four tiles in 800 by 600 under the bare float style
;;; are 200 wide: b's tile (200 0 200 600) lifts to (216 16 200 600), the box
;;; (27/100 2/75 1/4 1).

(defun toggle-floating-wm (&key (focus-names '(a b)) (policy :after-focused))
  "(values wm a b c d): FLOATABLE-WM over four tiles a, b, c, d, the primary seat
focusing the windows named in FOCUS-NAMES, the last most recent, the context's
policy POLICY."
  (let* ((names '(a b c d))
         (by-name (apply #'windows-by-name names)))
    (destructuring-bind (a b c d) (windows-named names by-name)
      (values (floatable-wm (list a b c d)
                            :focus (windows-named focus-names by-name)
                            :policy policy)
              a b c d))))

(test toggling-a-focused-tile-floats-it-in-its-context-and-toggling-again-tiles-it
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm a b c d) (toggle-floating-wm)
      (let ((context (current-context wm))
            (cell (presented-cell wm)))
        (run-command wm #'toggle-floating)
        (is (equal (list 'share-h nil a c d) (cell-form wm)) "its tile is freed")
        (is (equal (list (list b)) (floating-form cell)))
        (is (eq b (primary-focus wm)))
        (is (eq context (current-context wm)))
        (is (equal '((0 0 267 600) (267 0 266 600) (533 0 267 600))
                   (mapcar (lambda (window) (window-form (fresh-plan wm) window))
                           (list a c d)))
            "the others share the freed room")
        (is (equal '(216 16 200 600) (window-form (fresh-plan wm) b)))
        (run-command wm #'toggle-floating)
        (is (equal (list 'share-h nil a b c d) (cell-form wm)) "after the tile it follows")
        (is (null (floating-form cell)))
        (is (eq b (primary-focus wm)))
        (is (eq context (current-context wm)))))))

(test floating-a-tile-stores-its-lifted-box-its-tile-moved-by-the-float-offset
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm a b) (toggle-floating-wm)
      (declare (ignore a))
      (run-command wm #'toggle-floating)
      (is (equal '(27/100 2/75 1/4 1) (rect-form (floating-box (presented-cell wm) b)))))))

(test a-window-floated-tiled-and-floated-again-has-the-box-it-had-the-first-time
  ;; policy :last tiles b elsewhere, so a box made afresh would differ
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm a b c d) (toggle-floating-wm :policy :last)
      (let ((cell (presented-cell wm)))
        (run-command wm #'toggle-floating)
        (let ((box (floating-box cell b)))
          (run-command wm #'toggle-floating)
          (is (equal (list 'share-h nil a c d b) (cell-form wm)) "fixture: b moved")
          (run-command wm #'toggle-floating)
          (is (equalp box (floating-box cell b))))))))

(test floating-a-maximised-tile-leaves-it-maximised-and-ending-the-zoom-shows-its-lifted-box
  (let ((*style* (bare-float-style)))
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (floatable-wm (list a b) :focus (list a)))
             (cell (presented-cell wm)))
        (mark-in-cell cell a :maximized :on)
        (run-command wm #'toggle-floating)
        (is (equal (list (list* a '(:maximized :on))) (floating-form cell)))
        (arranged wm)
        (is (eq :maximized (plan-zoom-of (on-screen-plan wm) a)))
        (run-command wm #'toggle-maximized)
        (arranged wm)
        (is (null (plan-zoom-of (on-screen-plan wm) a)))
        (is (equal '(16 16 400 600) (window-form (on-screen-plan wm) a)))))))

(test unfloating-lands-after-the-tile-focused-earlier-under-after-focused
  (let ((*style* (bare-float-style)))
    (destructuring-bind (a c f) (adopted-windows :a :c :f)
      (let ((wm (floatable-wm (list a c) :floating (floats-in-box f) :focus (list a f)
                                         :policy :after-focused)))
        (run-command wm #'toggle-floating)
        (is (equal (list 'share-h nil a f c) (cell-form wm)))
        (is (null (floating-form (presented-cell wm))))))))

(test unfloating-lands-beside-the-tile-focused-earlier-under-a-split-hint-on-it
  (let ((*style* (bare-float-style)))
    (destructuring-bind (a c f) (adopted-windows :a :c :f)
      (let ((wm (floatable-wm (list a c) :floating (floats-in-box f) :focus (list a f)
                                         :policy :after-focused)))
        (set-hint (presented-cell wm) a :bottom)
        (run-command wm #'toggle-floating)
        (is (equal (list 'share-h nil (list 'share-v nil a f) c) (cell-form wm)))))))

(test unfloating-into-an-empty-tree-makes-the-window-the-only-tile
  (let ((*style* (bare-float-style)))
    (destructuring-bind (f) (adopted-windows :f)
      (let* ((wm (floatable-wm '() :floating (floats-in-box f) :focus (list f)))
             (cell (presented-cell wm)))
        (run-command wm #'toggle-floating)
        (is (equal (list f) (tree-windows (cell-tree cell))))
        (is (null (floating-form cell)))
        (is (eq f (primary-focus wm)))))))

(defun no-room-style ()
  "The bare float style with padding that leaves no width: no tile has room."
  (test-style :padding '(0 400 0 400) :float-offset '(16 16) :float-margin 32))

(defun is-toggle-refused (wm window)
  "Check that toggling WINDOW, focused in WM's current cell and tiled there,
changes nothing: it is no float, the tree is the same object, and
a hint on it and the seat's selection survive."
  (let* ((cell (presented-cell wm))
         (seat (wm-seat wm))
         (tree (progn (select-up wm 1) (cell-tree cell)))
         (selection (seat-selection seat)))
    (set-hint cell window :bottom)
    (run-command wm #'toggle-floating)
    (is (eq tree (cell-tree cell)) "the tree changed")
    (is (null (floating-form cell)) "the window floats")
    (is (eq window (primary-focus wm)))
    (is (equal (list window :bottom) (hint-data (cell-hint cell))) "the hint was cleared")
    (is (eq selection (seat-selection seat)) "the selection was cleared")))

(test toggling-a-window-with-no-visible-placement-changes-nothing
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((*style* (bare-float-style)))
      (is-toggle-refused (register-windows (make-test-wm :tree (list 'share-h nil a b)
                                                         :focus (list b))
                                           a b)
                         b)) ; no output, so no area
    (let ((*style* (no-room-style)))
      (is-toggle-refused (floatable-wm (list a b) :focus (list b)) b))))

(test toggling-a-fullscreen-window-whose-tile-has-no-room-changes-nothing
  (let ((*style* (no-room-style)))
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let ((wm (floatable-wm (list a b) :focus (list b))))
        (mark-in-cell (presented-cell wm) b :fullscreen :on)
        (is-toggle-refused wm b)
        (is (equal '(:on) (marks-in-cells wm b :fullscreen)) "no longer fullscreen")))))

(test floating-the-hints-target-clears-the-hint-and-a-hint-on-another-window-stays
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm a b) (toggle-floating-wm)
      (declare (ignore a))
      (set-hint (presented-cell wm) b :bottom)
      (run-command wm #'toggle-floating)
      (is (null (hint-data (cell-hint (presented-cell wm))))))
    (multiple-value-bind (wm a b) (toggle-floating-wm)
      (declare (ignore b))
      (set-hint (presented-cell wm) a :bottom)
      (run-command wm #'toggle-floating)
      (is (equal (list a :bottom) (hint-data (cell-hint (presented-cell wm))))))))

(test toggling-a-window-clears-the-seats-selection-both-ways
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm a b) (toggle-floating-wm)
      (declare (ignore a))
      (run-command wm #'span-forward)
      (run-command wm #'select-child)
      (is-true (seat-selection (wm-seat wm)) "fixture: nothing is selected")
      (run-command wm #'toggle-floating)
      (is (eq b (primary-focus wm)) "fixture: b floated")
      (is (null (seat-selection (wm-seat wm))) "tile to float"))
    (destructuring-bind (a c f) (adopted-windows :a :c :f)
      (let* ((wm (floatable-wm (list a c) :floating (floats-in-box f) :focus (list a)))
             (seat (wm-seat wm)))
        (select-up wm 1)
        (is-true (seat-selection seat) "fixture: nothing is selected")
        (setf (seat-focus seat (presented-cell wm)) f)
        (run-command wm #'toggle-floating)
        (is (equal (list 'share-h nil a f c) (cell-form wm)) "fixture: f tiled")
        (is (null (seat-selection seat)) "float to tile")))))

(test toggle-floating-in-cell-answers-whether-it-changed-the-cell
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm a b) (toggle-floating-wm)
      (declare (ignore a))
      (let ((seat (wm-seat wm))
            (context (current-context wm))
            (stranger (first (adopted-windows :stranger))))
        (is-true (run-command wm #'toggle-floating-in-cell wm seat (list b) (cell-of wm context)))
        (is-false (run-command wm #'toggle-floating-in-cell wm seat (list stranger)
                               (cell-of wm context))
                  "a window the cell does not hold")
        (is (equal (list (list b)) (floating-form (presented-cell wm))))))))

(test toggle-floating-with-no-focused-window-changes-nothing
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm) (toggle-floating-wm :focus-names '())
      (let ((tree (cell-tree (presented-cell wm))))
        (run-command wm #'toggle-floating)
        (is (eq tree (cell-tree (presented-cell wm))))
        (is (null (floating-form (presented-cell wm))))))))

;;; Resizing and moving a float (IMP-111, CON-001): grow-* and shrink-* move one
;;; side of the float's box out by *RESIZE-STEP* of the float's own extent on that
;;; axis, the side opposite staying; move-* move the whole box that way, by the
;;; same step. Either way the tree the cell holds is untouched. One tile a and the
;;; float f in 800 by 600 under the bare float style: f's tile is (200 150 400 300)
;;; and FLOAT-ROOM (32 32 736 536).

(defun float-resize-wm (&optional (box '(1/4 1/4 1/2 1/2)))
  "(values wm f a): FLOATABLE-WM of one tile a and the float f in BOX, the
primary seat focusing f."
  (destructuring-bind (a f) (adopted-windows :a :f)
    (values (floatable-wm (list a) :floating (list (list f box)) :focus (list f))
            f a)))

(defun float-tile-form (wm window)
  "The rect WINDOW is placed at in WM's fresh plan, as (x y width height)."
  (window-form (fresh-plan wm) window))

(defun float-elsewhere-wm (&optional (box '(0 0 1/3 1/3)))
  "(values wm f): a WM whose presented context tiles nothing and whose second,
unpresented context holds the float f in BOX. Nothing but that context holds f,
so no presented cell shows it."
  (destructuring-bind (a f) (adopted-windows :a :f)
    (let ((wm (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                            :contexts (list (list :name "b" :floating (list (list f box)))))))
      (register-windows wm a f)
      (values (wm-with-output wm :out 800 600) f))))

(test edit-float-box-on-a-window-another-context-holds-writes-nothing
  ;; EDIT-FLOAT-BOX writes the box of the cell that shows WINDOW, and the cell
  ;; that does is not the presented one. Nothing may be written
  ;; anywhere: design sec-04, "Resolve once, stop on NIL".
  (multiple-value-bind (wm f) (float-elsewhere-wm)
    (let* ((presented (presented-cell wm))
           (elsewhere (second (wm-cells wm)))
           (seat (first (wm-seats wm)))
           (box (floating-box elsewhere f))
           (tree (cell-tree presented))
           (floating (cell-floating presented))
           (focus (seat-focus seat presented))
           (hint (cell-hint presented))
           (edits 0))
      (is (member f (cell-windows elsewhere)) "fixture: an unpresented cell holds f")
      (is (not (member f (cell-windows presented))) "fixture: the presented cell does not")
      (run-command wm #'orrery.commands::edit-float-box f (lambda (&rest arguments) (incf edits) arguments))
      (is (zerop edits) "the edit ran ~D time(s)" edits)
      (is (equalp box (floating-box elsewhere f)) "f's box is unchanged")
      (is (eq tree (cell-tree presented)) "the presented cell's tree came back")
      (is (eq floating (cell-floating presented)) "the presented cell's floats came back")
      (is (eq focus (seat-focus seat presented)) "the focus is unchanged")
      (is (eq hint (cell-hint presented)) "the hint is unchanged"))))

(test grow-right-widens-a-focused-floats-box-by-the-step-of-its-own-width
  (let ((*style* (bare-float-style))
        (*resize-step* 1/10))
    (multiple-value-bind (wm f) (float-resize-wm)
      (is (equal '(200 150 400 300) (float-tile-form wm f)) "fixture: f is centred")
      (run-command wm #'grow-right)
      (is (equal '(200 150 440 300) (float-tile-form wm f))
          "a tenth of the float's 400 is 40, and its left side stays"))))

(test each-resize-command-moves-the-side-it-names-and-no-other
  (let ((*style* (bare-float-style))
        (*resize-step* 1/10)
        (cases '((grow-left 160 150 440 300) (shrink-left 240 150 360 300)
                 (grow-up 200 120 400 330) (grow-down 200 150 400 330)
                 (shrink-up 200 180 400 270) (shrink-down 200 150 400 270))))
    (loop for (command x y width height) in cases
          do (multiple-value-bind (wm f) (float-resize-wm)
               (run-command wm (symbol-function command))
               (is (equal (list x y width height) (float-tile-form wm f))
                   "~S" command)))))

(test a-resize-command-on-a-float-leaves-the-cells-tree-alone
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm f a) (float-resize-wm)
      (declare (ignore f))
      (let ((tree (cell-tree (presented-cell wm))))
        (run-command wm #'grow-right)
        (is (eq tree (cell-tree (presented-cell wm))))
        (is (equal (list 'share-h nil a) (cell-form wm)))))))

(test each-move-and-join-command-moves-a-focused-floats-box-by-the-step-of-its-extent
  ;; A float has no sibling to step among, so the key moves the box: a tenth of
  ;; 400 is 40 across, of 300 is 30 down, and the size never changes. Join
  ;; treats a float as move does.
  (let ((*style* (bare-float-style))
        (*resize-step* 1/10)
        (cases '((move-right 240 150 400 300) (move-left 160 150 400 300)
                 (move-up 200 120 400 300) (move-down 200 180 400 300)
                 (join-right 240 150 400 300) (join-left 160 150 400 300)
                 (join-up 200 120 400 300) (join-down 200 180 400 300))))
    (loop for (command x y width height) in cases
          do (multiple-value-bind (wm f) (float-resize-wm)
               (run-command wm (symbol-function command))
               (is (equal (list x y width height) (float-tile-form wm f))
                   "~S" command)))))

(test a-move-command-on-a-float-leaves-the-cells-tree-alone
  (let ((*style* (bare-float-style)))
    (multiple-value-bind (wm f a) (float-resize-wm)
      (declare (ignore f))
      (let ((tree (cell-tree (presented-cell wm))))
        (run-command wm #'move-right)
        (is (eq tree (cell-tree (presented-cell wm))))
        (is (equal (list 'share-h nil a) (cell-form wm)))))))

(test a-float-grown-past-the-margin-stops-at-it
  (let ((*style* (bare-float-style))
        (*resize-step* 1/10))
    (multiple-value-bind (wm f) (float-resize-wm '(3/4 1/4 1/4 1/2))
      (is (equal '(600 150 200 300) (float-tile-form wm f)) "fixture: against the edge")
      (run-command wm #'grow-right)
      (is (equal '(600 150 168 300) (float-tile-form wm f))
          "the right side is held the float margin inside the area"))))

(test a-float-shrunk-past-the-floor-stops-at-it
  ;; A float sized to nothing is RSK-001: the focus would be on nothing visible.
  (let ((*style* (bare-float-style))
        (*resize-step* 1))
    (multiple-value-bind (wm f) (float-resize-wm)
      (run-command wm #'shrink-right)
      (is (equal '(200 150 100 300) (float-tile-form wm f))))))

(test a-shrink-key-stops-at-the-least-the-client-will-take
  ;; The key path holds the box where the client stops too, per axis: 300 wide
  ;; and 200 tall, not the 100 placeholder. What is asserted is the stored box,
  ;; which is what the next step starts from: a grow then moves at once, where a
  ;; floor on the drawn window alone would leave travel that moved nothing.
  (let ((*style* (bare-float-style))
        (*resize-step* 1))
    (multiple-value-bind (wm f) (float-resize-wm)
      (setf (window-min-width f) 300
            (window-min-height f) 200)
      (run-command wm #'shrink-right)
      (is (equal '(200 150 300 300) (float-tile-form wm f))
          "the right side stopped at the client's least width")
      (run-command wm #'shrink-down)
      (is (equal '(200 150 300 200) (float-tile-form wm f))
          "the bottom stopped at the least height, the width it already held")
      (let ((*resize-step* 1/10))
        (run-command wm #'grow-right)
        (is (equal '(200 150 330 200) (float-tile-form wm f))
            "a tenth of the floored 300 grew at once, from the box the floor holds")))))

;;; Layers (SL-016 PHASE-06): the tiles and the floats are two layers. Focus
;;; keeps to the focused window's layer, FOCUS-OTHER-LAYER crosses, and the
;;; tree-edit commands do nothing while a float has the focus. Windows are named
;;; by keyword; LAYERED-WM tiles :a :b :c and floats :f :g :h unless told
;;; otherwise.

(defun history-names (wm)
  "The names the primary seat of WM has focused in its current cell, most recent
first."
  (mapcar #'window-proxy (seat-focus-history (wm-seat wm) (presented-cell wm))))

(defun focus-trail (wm command times)
  "The name focused after each of TIMES runs of COMMAND on WM."
  (loop repeat times
        collect (progn (run-command wm command)
                       (focused-name wm))))

;;; focus-next and focus-previous keep to the layer

(test focus-previous-among-floats-visits-each-in-stored-order-not-stacking-order
  ;; the floats are stored f g h and stacked h g f, f on top: stepping back in
  ;; the stacking order would bounce between g and f
  (let ((wm (layered-wm '(:h :g :f))))
    (is (eq :f (focused-name wm)) "fixture: f is focused")
    (is (equal '(:h :g :f) (focus-trail wm #'focus-previous 3)))))

(test focus-next-among-floats-visits-each-in-stored-order
  (let ((wm (layered-wm '(:h :g :f))))
    (is (equal '(:g :h :f) (focus-trail wm #'focus-next 3)))))

(test focus-next-among-tiles-skips-the-floats
  (let ((wm (layered-wm '(:f :c :a))))
    (is (equal '(:b :c :a) (focus-trail wm #'focus-next 3)))
    (is (equal '(:c :b :a) (focus-trail wm #'focus-previous 3)))))

;;; focus-other-layer

(test focus-other-layer-goes-to-the-most-recent-window-of-the-other-layer-and-back
  ;; history, most recent first: b g a f c
  (let ((wm (layered-wm '(:c :f :a :g :b))))
    (run-command wm #'focus-other-layer)
    (is (eq :g (focused-name wm)) "tile to float: g, not f")
    (run-command wm #'focus-other-layer)
    (is (eq :b (focused-name wm)) "and back")
    (run-command wm #'focus-other-layer)
    (is (eq :g (focused-name wm)))))

(test focus-other-layer-takes-the-topmost-of-the-layer-when-the-history-has-none
  ;; the floats are stored f g h, h topmost and uncovered: the window the
  ;; keyboard goes to is the one h's zoom would take, never the oldest
  (let ((wm (layered-wm '(:a) :tiles '(:a :b))))
    (is (equal '(:a) (history-names wm)) "fixture: no float in the history")
    (run-command wm #'focus-other-layer)
    (is (eq :h (focused-name wm)))))

(test focus-other-layer-with-the-other-layer-empty-does-nothing
  (dolist (wm (list (layered-wm '(:b :a) :floats '())
                    (layered-wm '(:g :f) :tiles '())))
    (let ((before (history-names wm)))
      (run-command wm #'focus-other-layer)
      (is (equal before (history-names wm))))))

(test focus-other-layer-with-nothing-focused-does-nothing
  (let ((wm (layered-wm '())))
    (is (null (command-warnings wm #'focus-other-layer)))
    (is (null (focused-name wm)))
    (is (null (history-names wm)))))

(test focus-other-layer-reaches-an-unsendable-float-while-the-plan-is-empty
  ;; the float's box is ten million times the area wide: its tile overflows 32
  ;; bits, and the cell's plan fails while it floats
  (let ((*style* (bare-float-style)))
    (destructuring-bind (a w) (adopted-windows :a :w)
      (let ((wm (floatable-wm (list a) :floating (list (list w '(0 0 10000000 1) '()))
                                       :focus (list w a))))
        (is-true (error-text #'fresh-plan wm) "fixture: the float is unsendable")
        (is (eq a (primary-focus wm)) "fixture: the tile is focused")
        (is (null (command-warnings wm #'focus-other-layer)))
        (is (eq w (primary-focus wm)))))))

(test focus-last-from-a-float-returns-to-the-tile-focused-before-it
  (let ((wm (layered-wm '(:b :a :f))))
    (run-command wm #'focus-last)
    (is (eq :a (focused-name wm)))
    (run-command wm #'focus-last)
    (is (eq :f (focused-name wm)))))

;;; Reaching the pinned tier (SL-029 PHASE-10, DEC-264): FOCUS-OTHER-LAYER goes
;;; round the display's tiers, TILES, own FLOATS, PINS and back, and
;;; TOGGLE-PINNED-FOCUS crosses between the base and the pins. A tier answers
;;; with the window its layout shows when the history remembers none of its own.

(defun tiers-wm (&key (tiles '(a b c)) (floats '(f g)) (pins '(p q))
                      (base-focus (first tiles)) pinned-focus
                      (area '(0 0 1000 600)))
  "A WM whose base cell tiles TILES and floats FLOATS, in that stored order,
and whose pinned cell floats PINS: the three tiers FOCUS-OTHER-LAYER goes round.
The seat focuses BASE-FOCUS, a name, then PINNED-FOCUS, names, so NIL there
leaves the keyboard in the base. Every window is registered."
  (let* ((by-name (apply #'windows-by-name
                         (remove-duplicates (append tiles floats pins pinned-focus)
                                            :from-end t)))
         (named (lambda (names) (windows-named names by-name))))
    (apply
     #'register-windows
     (make-pinned-wm :tree (list* 'share-h nil (funcall named tiles))
                     :focus (funcall named (and base-focus (list base-focus)))
                     :floating (apply #'floats-in-box (funcall named floats))
                     :pinned (apply #'floats-in-box (funcall named pins))
                     :pinned-focus (funcall named pinned-focus)
                     :area area)
     (mapcar #'cdr by-name))))

(test focus-other-layer-goes-round-the-tiles-the-own-floats-the-pins-and-back
  ;; the base's floats are stored f g and the pins p q: g and q are topmost
  (let ((wm (tiers-wm)))
    (is (eq (window-in wm 'a) (primary-focus wm)) "fixture: the tile a has the keyboard")
    (run-command wm #'focus-other-layer)
    (is (eq (window-in wm 'g) (primary-focus wm))
        "the tile did not reach the topmost of the base's own floats")
    (run-command wm #'focus-other-layer)
    (is (eq (pinned-window-in wm 'q) (primary-focus wm))
        "the float did not reach the topmost pin")
    (run-command wm #'focus-other-layer)
    (is (eq (window-in wm 'a) (primary-focus wm))
        "the pin did not wrap round to the tiles' active leaf")))

(test focus-other-layer-skips-a-tier-that-owns-nothing
  (let ((wm (tiers-wm :floats '())))
    (is (eq (window-in wm 'a) (primary-focus wm)) "fixture: the tile a has the keyboard")
    (run-command wm #'focus-other-layer)
    (is (eq (pinned-window-in wm 'q) (primary-focus wm))
        "with no own float the tile did not reach the topmost pin")))

(test both-reaches-of-the-pins-take-the-topmost-when-none-is-remembered
  (let ((wm (tiers-wm :floats '() :pins '(p q))))
    (is (eq (window-in wm 'a) (primary-focus wm)) "fixture: the tile a has the keyboard")
    (run-command wm #'focus-other-layer)
    (is (eq (pinned-window-in wm 'q) (primary-focus wm))
        "focus-other-layer from the base's tiles did not take the topmost pin"))
  (let ((wm (tiers-wm :floats '(f) :base-focus 'f :pins '(p q))))
    (is (eq (window-in wm 'f) (primary-focus wm)) "fixture: the float f has the keyboard")
    (run-command wm #'focus-other-layer)
    (is (eq (pinned-window-in wm 'q) (primary-focus wm))
        "focus-other-layer from the base's floats did not take the topmost pin"))
  (let ((wm (tiers-wm :pins '(p q))))
    (run-command wm #'toggle-pinned-focus)
    (is (eq (pinned-window-in wm 'q) (primary-focus wm))
        "toggle-pinned-focus did not take the topmost pin")))

(test a-top-pin-marked-maximised-shows-so-when-either-reach-takes-it
  (dolist (command (list #'focus-other-layer #'toggle-pinned-focus))
    (let* ((wm (tiers-wm :floats '() :pins '(p q)))
           (pinned (pinned-cell wm))
           (q (pinned-window-in wm 'q)))
      (mark-in-cell pinned q :maximized :on)
      (arranged wm)
      (is (null (plan-zoom-of (cell-plan pinned) q))
          "fixture: q shows its zoom above the focus")
      (run-command wm command)
      (is (eq q (primary-focus wm)) "~S did not take the top pin" command)
      (arranged wm)
      (is (eq :maximized (plan-zoom-of (cell-plan pinned) q))
          "the pin ~S took shows no zoom" command))))

(test focus-other-layer-into-the-tiles-takes-the-plans-active-leaf
  ;; only floats are remembered in the base, so the tiles' plan opens on its
  ;; tree's first window
  (let* ((wm (tiers-wm :floats '(f) :base-focus 'f :pins '()))
         (base (presented-cell wm)))
    (is (equal '(f) (seat-history-names (wm-seat wm) base))
        "fixture: no tile is remembered in the base")
    (arranged wm)
    (run-command wm #'focus-other-layer)
    (is (eq (window-in wm 'a) (primary-focus wm))
        "the tiles did not take the window their plan's layout shows")))

(test a-maximised-active-leaf-stays-maximised-when-focus-other-layer-takes-it
  (let* ((wm (tiers-wm :floats '(f) :base-focus 'f :pins '()))
         (base (presented-cell wm))
         (a (window-in wm 'a)))
    (mark-in-cell base a :maximized :on)
    (arranged wm)
    (is (eq :maximized (plan-zoom-of (cell-plan base) a)) "fixture: the active leaf is maximised")
    (run-command wm #'focus-other-layer)
    (is (eq a (primary-focus wm)) "the maximised active leaf did not take the keyboard")
    (arranged wm)
    (is (eq :maximized (plan-zoom-of (cell-plan base) a))
        "the keyboard ended the tile's zoom")))

(test focus-other-layer-into-the-tiles-after-a-tile-closes-takes-the-first-tile
  ;; the close drops the cell's stored plan, and no pass has remade one, so the
  ;; tiles' tier has no plan with an entry for the tree it now holds (EX-5): the
  ;; first tile it owns, never a leaf
  (let* ((wm (tiers-wm :floats '(f) :base-focus 'b :pins '()))
         (base (presented-cell wm))
         (b (window-in wm 'b)))
    (is (eq b (primary-focus wm)) "fixture: the tile b has the keyboard")
    (arranged wm)
    (is-true (plan-placement (cell-plan base) b) "fixture: the plan places b")
    (cell-remove-windows base (list b))
    (forget-windows wm (list b))
    (take-focus (wm-seat wm) (window-in wm 'f) wm)
    (run-command wm #'focus-other-layer)
    (is (eq (window-in wm 'a) (primary-focus wm))
        "the stale plan's leaf, or another tile, took the keyboard")))

(test toggle-pinned-focus-from-the-base-takes-the-most-recent-pin-not-the-topmost
  ;; q is the topmost pin, the last of the pinned floats, and p the one the seat
  ;; remembers: from the base the command goes back to p
  (let* ((wm (tiers-wm :floats '(f) :base-focus 'f :pins '(p q)))
         (p (pinned-window-in wm 'p))
         (q (pinned-window-in wm 'q)))
    (is (eq q (cell-window (wm-tiers wm) (pinned-cell wm) '()))
        "fixture: without a remembered pin the pinned cell shows q")
    (take-focus (wm-seat wm) p wm)
    (run-command wm #'toggle-pinned-focus)
    (is (eq (window-in wm 'f) (primary-focus wm)) "fixture: the base's float f has the keyboard")
    (run-command wm #'toggle-pinned-focus)
    (is (eq p (primary-focus wm))
        "the keyboard took the topmost pin, not the one the seat remembers")))

(test toggle-pinned-focus-goes-to-a-pin-never-focused-and-comes-back
  (let* ((wm (tiers-wm :floats '(f) :base-focus 'f :pins '(p q)))
         (pinned (pinned-cell wm)))
    (is (null (seat-focus-history (wm-seat wm) pinned wm))
        "fixture: a pin is remembered")
    (run-command wm #'toggle-pinned-focus)
    (is (eq (pinned-window-in wm 'q) (primary-focus wm)) "the topmost pin")
    (run-command wm #'toggle-pinned-focus)
    (is (eq (window-in wm 'f) (primary-focus wm)) "back to the base's focus")))

(test toggle-pinned-focus-without-a-pin-does-nothing
  (let* ((wm (tiers-wm :pins '()))
         (before (seat-histories wm)))
    (is (null (command-warnings wm #'toggle-pinned-focus)))
    (is (eq (window-in wm 'a) (primary-focus wm)) "the keyboard moved without a pin")
    (is (equal before (seat-histories wm)) "the command wrote a history")))

;;; A pinned window is shown where it is: focusing it enters no context.

(test focus-window-on-a-pinned-window-focuses-it-where-it-is
  (let* ((wm (tiers-wm :pins '(p)))
         (pinned (pinned-window-in wm 'p))
         (home (current-context wm)))
    (is (eq (window-in wm 'a) (primary-focus wm)) "fixture: the tile a has the keyboard")
    (let ((warnings (command-warnings wm #'focus-window pinned)))
      (is (null warnings) "focusing a pinned window was refused: ~S" warnings))
    (multiple-value-bind (window cell) (keyboard-focus (wm-seat wm) wm)
      (is (eq pinned window) "the pin did not take the keyboard")
      (is (eq (pinned-cell wm) cell) "the keyboard did not stay in the pinned cell"))
    (is (eq home (current-context wm)) "the focus changed the current context")))

(test raise-or-run-on-a-pinned-windows-app-focuses-it-and-spawns-nothing
  (destructuring-bind (k) (windows-of-app "kitty" :k)
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (register-also
                 (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :pinned (floats-in-box k) :pinned-focus nil
                                 :area '(0 0 1000 600))
                 a)))
        (is (eq a (primary-focus wm)) "fixture: the tile a has the keyboard")
        (multiple-value-bind (warnings spawned)
            (warnings-from (lambda () (raise-or-run-spawns wm "kitty")))
          (is (null warnings) "raise-or-run refused the pinned window: ~S" warnings)
          (is (null spawned) "raise-or-run started the application anyway"))
        (is (eq k (primary-focus wm)) "the pinned window did not take the keyboard")))))

;;; The tree-edit commands do nothing while a float has the focus. One test per
;;; helper, each through a command of its family; the selection made while a
;;; tile was focused is still there afterwards.

(defun is-inert-with-a-float-focused (command &rest arguments)
  "Check that COMMAND, called with ARGUMENTS, leaves the cell's tree, its floating list, the seat's
selection and focus history and the insertion hint as they were, with a float
focused after a selection made on a tile."
  (let ((*style* (bare-float-style))
        (wm (layered-wm '(:a))))
    (select-up wm 1)
    (let* ((cell (presented-cell wm))
           (seat (wm-seat wm))
           (tree (cell-tree cell))
           (floating (floating-form cell))
           (selection (seat-selection seat)))
      (is-true selection "fixture: a selection is made")
      (take-focus seat (window-in wm :f) wm)
      (is-true (run-command wm #'orrery.commands::plain-float-focused-p)
               "fixture: a float has the focus")
      (let ((history (history-names wm)))
        (apply #'run-command wm command arguments)
        (is (eq tree (cell-tree cell)) "the tree changed")
        (is (equal floating (floating-form cell)) "the floating list changed")
        (is (eq selection (seat-selection seat)) "the selection changed")
        (is (equal history (history-names wm)) "the focus moved")
        (is (null (hint-data (cell-hint cell))) "a hint was set")))))

(test grouping-does-nothing-while-a-float-has-the-focus
  (is-inert-with-a-float-focused #'group-left))

(test an-edit-around-the-focused-window-does-nothing-while-a-float-has-the-focus
  ;; the edit ignores the window, so only the helper's refusal keeps the tree
  (is-inert-with-a-float-focused #'orrery.commands::edit-focused-window
                                 (lambda (tree window)
                                   (declare (ignore window))
                                   (container-mirrored tree))))

(test an-edit-through-the-selection-does-nothing-while-a-float-has-the-focus
  (is-inert-with-a-float-focused #'swap-next))

(test selecting-the-parent-does-nothing-while-a-float-has-the-focus
  (is-inert-with-a-float-focused #'select-parent))

(test a-selection-change-does-nothing-while-a-float-has-the-focus
  ;; the change ignores the focus, so only the helper's refusal keeps the selection
  (is-inert-with-a-float-focused #'orrery.commands::change-selection
                                 (constantly nil)))

(test stepping-to-a-sibling-does-nothing-while-a-float-has-the-focus
  (is-inert-with-a-float-focused #'focus-next-sibling))

(test cycle-root-rule-still-changes-the-root-while-a-float-has-the-focus
  (let ((*rules* *cycle-rules*)
        (wm (layered-wm '(:a :f))))
    (is (eq :f (focused-name wm)) "fixture: a float is focused")
    (run-command wm #'cycle-root-rule)
    (is (eq 'share-v (first (cell-form wm))))))

;;; swap-last trades two tiles only

(defun is-swap-last-inert (focus)
  "Check that swap-last changes neither the tree nor the focus history of a
layered WM whose seat has focused FOCUS, the most recent last."
  (let* ((wm (layered-wm focus))
         (cell (presented-cell wm))
         (tree (cell-tree cell))
         (history (history-names wm)))
    (run-command wm #'swap-last)
    (is (eq tree (cell-tree cell)) "the tree changed")
    (is (equal history (history-names wm)) "the focus history changed")))

(test swap-last-does-nothing-with-a-float-as-the-focused-window
  (is-swap-last-inert '(:a :f)))

(test swap-last-does-nothing-with-a-float-as-the-previous-window
  (is-swap-last-inert '(:f :a)))

;;; The switcher previews a float

(test a-sibling-step-while-the-switcher-previews-a-float-ends-the-switch-and-steps
  (let* ((wm (preview-candidate (layered-wm '(:f :a))))
         (seat (wm-seat wm)))
    (is (eq :f (focused-name wm)) "fixture: the float is previewed")
    (run-command wm #'focus-next-sibling)
    (is (null (seat-switch seat)) "the switch is pending")
    (is (eq :b (focused-name wm)) "not the sibling of the committed a")))

(test focus-other-layer-while-the-switcher-previews-a-float-ends-the-switch-and-moves
  ;; stored history g f a; the preview is f, and the tile a is the other layer's
  ;; most recent window. Neither way out of the switcher changes anything after it
  (dolist (commit '(t nil))
    (let ((wm (preview-candidate (layered-wm '(:a :f :g)))))
      (is (eq :f (focused-name wm)) "fixture: the float is previewed")
      (run-command wm #'focus-other-layer)
      (is (null (seat-switch (wm-seat wm))) "the switch is pending")
      (is (eq :a (focused-name wm)) "the tile has not the focus")
      (leave-mode (wm-seat wm) :commit commit)
      (is (equal '(:a :g :f) (history-names wm)) "the preview was raised"))))

;;; A focus command during a gesture (DEC-463)

(test a-focus-command-ends-a-pending-gesture-and-measures-from-the-committed-focus
  ;; (command preview answer other . options): from the committed focus, the last of the
  ;; history, COMMAND answers ANSWER, the focus itself without a target; from the
  ;; preview it would answer OTHER.
  (with-zero-style
    (loop for (command preview answer other . options)
            in '((focus-next :c :b :d)
                 (focus-previous :c :d :b)
                 (focus-last :c :b :a)
                 (focus-right :c :b :d)
                 (focus-other-layer :g :f :a :history ((:base :g :f :a)) :floats (:f :g))
                 (toggle-pinned-focus :p :q :a
                  :history ((:pins :p :q) (:base :a)) :pins (:p :q))
                 (focus-next-sibling :f :b :f :history ((:base :f :a)) :floats (:f))
                 ;; the preview a tile: holds today
                 (focus-next-sibling :c :b :d)
                 (focus-previous-sibling :c :d :b)
                 ;; no target
                 (focus-left :c :a :b)
                 (focus-next :f :a :g
                  :history ((:base :g :f :a)) :tree (share-h () :a) :floats (:f :g))
                 (focus-previous :f :a :g
                  :history ((:base :g :f :a)) :tree (share-h () :a) :floats (:f :g))
                 (focus-next-sibling :g :f :g :history ((:base :a :g :f)) :floats (:f :g))
                 ;; holds today
                 (focus-next-sibling :a :f :b :history ((:base :b :a :f)) :floats (:f))
                 ;; no target from either: only the gesture's end shows
                 (focus-last :b :a :a :history ((:base :b :a)) :minimised :b)
                 (focus-other-layer :b :a :b)
                 (toggle-pinned-focus :b :a :b))
          do (destructuring-bind (&key (history '((:base :d :c :b :a)))
                                       (tree '(share-h () :a :b :c :d))
                                       floats pins minimised)
                 options
               (flet ((committed-wm ()
                        (let ((wm (seated-wm (list history)
                                             :tree tree :floats floats :pins pins)))
                          (when minimised (minimise-in wm :base minimised))
                          wm))
                      (stored (wm)
                        (mapcar (lambda (occurrence)
                                  (window-proxy (occurrence-window occurrence)))
                                (seat-stored-history (wm-seat wm)))))
                 (let ((wm (committed-wm)))
                   (take-focus (wm-seat wm) (called wm preview) wm)
                   (run-command wm command)
                   (is (eq other (focused-name wm))
                       "fixture: ~S from ~S: ~S" command preview (focused-name wm)))
                 (dolist (gesture '(:switch :step))
                   (let* ((wm (committed-wm))
                          (seat (wm-seat wm))
                          (before (stored wm)))
                     (start-previewing wm seat gesture preview)
                     (run-command wm command)
                     (is (null (seat-pending seat))
                         "~S, ~S on ~S: still pending" command gesture preview)
                     (is (eq '*root-keymap* (seat-keymap seat))
                         "~S, ~S on ~S: the mode is up" command gesture preview)
                     (is (eq answer (focused-name wm))
                         "~S, ~S on ~S: ~S" command gesture preview (focused-name wm))
                     (is (equal (cons answer (remove answer before)) (stored wm))
                         "~S, ~S on ~S: the history is ~S"
                         command gesture preview (stored wm)))))))))

(test a-focus-command-leaves-selection-mode-up-within-a-cell
  ;; Every row holds today. The keyboard is on a, a tile, when the mode starts, and then
  ;; goes to FROM.
  (with-zero-style
    (loop for (command from answer up-p . options)
            in '((focus-next :a :b t)
                 (focus-previous :a :c t)
                 (focus-last :a :b t)
                 (focus-right :a :b t)
                 (focus-other-layer :a :f t :floats (:f))
                 (focus-other-layer :a :p nil :pins (:p))
                 (toggle-pinned-focus :a :p nil :pins (:p))
                 (focus-next-sibling :a :b nil)
                 (focus-next-sibling :f :f t :floats (:f)))
          do (let* ((wm (started (apply #'seated-wm '(((:base :c :b :a))) options)))
                    (seat (wm-seat wm)))
               (take-focus seat (called wm from) wm)
               (is-true (seat-selecting-p seat) "fixture: ~S: no selection-mode" command)
               (run-command wm command)
               (is (eq answer (focused-name wm)) "~S from ~S: ~S"
                   command from (focused-name wm))
               (is (eq up-p (seat-selecting-p seat)) "~S from ~S: the mode" command from)))))

;;; Losing and gaining windows

(defun reap-window (wm name)
  "Reap the window NAME of WM's current cell as river's close would. Marks it
closed by hand: REPORT-CLOSED-THROUGH-RIVER needs a protocol proxy, and these
windows are named by keyword."
  (setf (window-closed-p (window-in wm name)) t)
  (reap-sent wm))

(test closing-the-focused-float-focuses-the-next-window-of-the-history
  (let ((wm (layered-wm '(:g :a :f))))
    (reap-window wm :f)
    (is (eq :a (focused-name wm)) "a tile next"))
  (let ((wm (layered-wm '(:a :g :f))))
    (reap-window wm :f)
    (is (eq :g (focused-name wm)) "a float next")))

(test a-window-adopted-while-the-switcher-previews-a-float-leaves-the-float-focused
  ;; stored history a f b; the preview is f. The new tile n is raised in the
  ;; stored history, and the candidate stays in front of it
  (flet ((adopting ()
           (let ((wm (preview-candidate (layered-wm '(:b :f :a))))
                 (new (first (adopted-windows :n))))
             (is (eq :f (focused-name wm)) "fixture: the float is previewed")
             (is-true (run-command wm #'place-in-cell wm (wm-seat wm) (list new)
                                   (cell-of wm)))
             (is (eq :f (focused-name wm)) "during the preview")
             wm)))
    (let ((wm (adopting)))
      (leave-mode (wm-seat wm) :commit t)
      (is (equal '(:f :n) (subseq (history-names wm) 0 2))
          "committed: the float, with the new tile next"))
    (let ((wm (adopting)))
      (leave-mode (wm-seat wm))
      (is (eq :n (focused-name wm)) "cancelled: the new tile"))))

;;; adjust-left-max and mirror on a master-stack (SL-019 PHASE-04). The tests
;;; invoke the commands directly: no key, no shipped binding.

(defparameter *master-in-a-row* '(master-stack (:left-max 0) (share-h () p q) a b)
  "A master-stack whose master slot holds a share-h container.")

(test adjust-left-max-finds-the-master-stack-from-inside-the-master-slot
  (with-master-left
    ;; p's container is the share-h; the master-stack above it is the target
    (let ((wm (command-wm *master-in-a-row* 'p)))
      (run-command wm 'adjust-left-max 1)
      (is (equal '(master-stack (:left-max 1) (share-h () p q) a b)
                 (cell-form wm))))))

(test adjust-left-max-with-no-master-stack-above-changes-nothing
  ;; the master-stack below the selection is not a target
  (dolist (delta '(1 -1))
    (let* ((wm (outlined-wm '(share-h () a (master-stack () b c d)) 'a 1))
           (tree (cell-tree (presented-cell wm)))
           (selection (seat-selection (first (wm-seats wm)))))
      (is-true selection "fixture: a selection is made")
      (run-command wm 'adjust-left-max delta)
      (is (eq tree (cell-tree (presented-cell wm))) "~D changed the tree" delta)
      (is (eq selection (seat-selection (first (wm-seats wm))))
          "~D changed the selection" delta))))

(test adjust-left-max-keeps-the-selection
  (with-master-left
    (let* ((wm (outlined-wm *master-in-a-row* 'p 1))
           (id (outline-id wm)))
      (is (integerp id) "fixture: a container is outlined")
      (run-command wm 'adjust-left-max 1)
      (is (equal '(master-stack (:left-max 1) (share-h () p q) a b) (cell-form wm))
          "the command acted")
      (is (eql id (outline-id wm))))))

(test mirror-on-a-master-stack-keeps-the-master-and-the-selection
  (let* ((wm (outlined-wm (columns '(a) 'm '(b)) 'm 1))
         (id (outline-id wm)))
    (is (integerp id) "fixture: a container is outlined")
    (run-command wm 'mirror)
    (is (equal '((b) m (a)) (columns-of (cell-form wm))))
    (is (eql id (outline-id wm)))))

;;; The tree query (SPEC-001): what `$ orrery tree` prints. An item a line, an
;;; item a container or a window of the context's tree, indented two spaces a
;;; level; * marks the focused window, × a weight other than 1 and `width` a
;;; child's own width. The line is the item, so these read the lines a caller gets.

(defun tree-query-items (wm &optional designator)
  "The TREE query's items on WM: those for DESIGNATOR when given, the current
context's otherwise."
  (if designator
      (run-command wm #'orrery.commands::tree designator)
      (run-command wm #'orrery.commands::tree)))

(defun tree-query-lines (wm &optional designator)
  "The TREE query's text lines on WM, as TREE-QUERY-ITEMS serves them."
  (mapcar (lambda (item) (getf item :text)) (tree-query-items wm designator)))

(test the-tree-query-prints-the-context-then-a-line-an-item
  (let* ((wm (named-tree-wm '(share-v () (share-h () a b)) 'b))
         (lines (tree-query-lines wm)))
    (is (equal '("share-v"
                 "  share-h"
                 "     editor  \"a\"  @a"
                 "    *editor  \"b\"  @b")
               (rest lines)))
    (is (search "context " (first lines)) "the first line is ~S" (first lines))
    (is (search "  camera 0  floats 0" (first lines))
        "the first line is ~S" (first lines))
    (is (equal '("context" "container" "container" "window" "window")
               (mapcar (lambda (item) (getf item :kind)) (tree-query-items wm))))))

(test a-tree-line-names-a-containers-params-and-marks-a-readable-weight
  (let ((lines (tree-query-lines
                (named-tree-wm '(share-v () (tabbed (:active 1) (a 2) (b 1/3) c))
                               'a))))
    (is (equal '("share-v"
                 "  tabbed (:ACTIVE 1)"
                 "    *editor  \"a\"  @a  ×2"
                 "     editor  \"b\"  @b  ×0.33"
                 "     editor  \"c\"  @c")
               (rest lines)))))

(test a-tree-line-prints-a-weight-to-two-places-without-trailing-zeros
  ;; ISS-042: a whole number keeps its own zeros
  (loop for (weight text) in '((10 "×10") (20 "×20") (100 "×100") (1/2 "×0.5")
                               (5/2 "×2.5") (1/3 "×0.33") (1/1000 "×0"))
        for line = (third (tree-query-lines
                           (named-tree-wm `(share-v () (a ,weight)) 'b)))
        do (is (equal (format nil "   editor  \"a\"  @a  ~A" text) line)
               "weight ~A: ~S" weight line)))

(test a-tree-line-marks-an-explicit-width
  "A child's explicit width follows its weight mark, whatever its parent's rule."
  (let ((lines (tree-query-lines
                (named-tree-wm
                 '(run-h () (a 2 1/3) (b 1 1/3)
                         ((tabbed (:active 1) (c 2)) 1 2))
                 'a))))
    (is (equal '("run-h"
                 "  *editor  \"a\"  @a  ×2  width 0.33"
                 "   editor  \"b\"  @b  width 0.33"
                 "  tabbed (:ACTIVE 1)  width 2"
                 "     editor  \"c\"  @c  ×2")
               (rest lines))))
  (let ((lines (tree-query-lines
                (named-tree-wm '(share-h () (a 1 10) (b 1/2 1/2) (c 1 nil))
                               'b))))
    (is (equal '("share-h"
                 "   editor  \"a\"  @a  width 10"
                 "  *editor  \"b\"  @b  ×0.5  width 0.5"
                 "   editor  \"c\"  @c")
               (rest lines))))
  (is (equal '("run-h (:WIDTH 1/3)" "  *editor  \"a\"  @a")
             (rest (tree-query-lines (named-tree-wm '(run-h (:width 1/3) a) 'a))))
      "a child without a width shows the root's"))

(test a-tree-line-ends-with-the-minimised-mark
  "It comes last, on the line of the item that carries the mark, and not on the
lines of the windows in a minimised container."
  (is (equal '("share-h"
               "   editor  \"a\"  @a  ×2  width 0.5  minimised"
               "  share-v  ×3  minimised"
               "     editor  \"b\"  @b"
               "     editor  \"c\"  @c  minimised")
             (rest (tree-query-lines
                    (named-tree-wm '(share-h () ((:minimised a) 2 1/2)
                                     ((:minimised (share-v () b (:minimised c))) 3))
                                   'b))))))

(test the-tree-query-lists-the-tree-of-the-context-its-designator-names
  (let ((wm (named-tree-wm '(share-v () c) 'c
                           :contexts (list (list :name "web"
                                                 :tree '(share-h () a b))))))
    (is (equal '("share-h"
                 "   editor  \"a\"  @a"
                 "   editor  \"b\"  @b")
               (rest (tree-query-lines wm "web"))))))

(test the-tree-query-prints-an-embeds-windows-indented-under-its-name
  (let* ((wm (named-tree-wm '(share-v () c) 'c
                            :contexts (list (list :name "web"
                                                  :tree '(share-h () a (:minimised b))))))
         (web (context-id (find-context wm "web"))))
    (dolist (id (list web "gone"))
      (edit-tree (presented-cell wm)
                 (lambda (tree) (tree-insert tree (embed id (monitor-id (focused-monitor wm)))
                                    :last))))
    (is (equal (list "share-v"
                     "  *editor  \"c\"  @c"
                     (format nil "  embed \"web\"  @~a" web)
                     "     editor  \"a\"  @a"
                     "     editor  \"b\"  @b  minimised"
                     "  embed of no context  @gone")
               (rest (tree-query-lines wm))))))

(test the-tree-query-refuses-a-designator-that-names-no-context
  (let ((wm (named-tree-wm '(share-v () a) 'a))
        (items :unset))
    (let ((warnings (warnings-from
                     (lambda () (setf items (tree-query-items wm "nope"))))))
      (is (null items) "a refused request still listed ~S" items)
      (is (= 1 (length warnings)) "expected one warning, got ~S" warnings)
      (is (search "names no context" (first warnings)) "~S" warnings))))

;;; The switcher across tiers: both cells (SL-029, DEC-264). The pinned cell and
;;; the current one are both on display, so the switcher offers both; the
;;; candidate is resolved to the cell that shows it now, at every read.

(test switch-window-offers-a-window-behind-a-tab-or-a-zoom
  (with-test-switcher ()
    (with-zero-style
      (destructuring-bind (a b c d) (adopted-windows :a :b :c :d)
        (let* ((wm (make-test-wm
                    :tree (list 'share-h nil (list 'tabbed nil a b)
                                (list 'share-v nil c d))
                    :focus (list a b d c)
                    :area '(0 0 100 100)))
               (seat (wm-seat wm)))
          (mark-in-every-cell wm c :maximized :on)
          (run-command-as wm seat #'switch-window)
          (let ((offered (mapcar #'window-proxy (switch-offerings seat))))
            (is (member :b offered)
                "the window behind a tab is not offered: ~S" offered)
            (is (member :d offered)
                "the window a zoom hides is not offered: ~S" offered)))))))

(test a-window-pinned-while-it-is-the-candidate-is-the-next-switchs-as-a-pin-both-cells
  (with-test-switcher ()
    (with-zero-style
      (multiple-value-bind (wm a f) (float-candidate-switcher-wm)
        (let ((seat (wm-seat wm))
              (pinned (pinned-cell wm)))
          (is (eq f (candidate-window seat))
              "fixture: the pending candidate is not the base float")
          (is (eq :moved (move-window-to-cell wm seat f (pinned-cell wm)
                                                 (cell-of wm)))
              "fixture: the candidate did not move into the pinned context")
          (is (null (seat-switch seat))
              "moving the candidate into the pinned cell left the switch pending")
          (is (eq a (keyboard-focus seat wm))
              "the keyboard did not return to the focus before the switch")
          (run-command-as wm seat #'switch-window)
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq f window)
                "the pinned candidate did not take the keyboard")
            (is (eq pinned cell)
                "the keyboard is not in the pinned cell the candidate is shown in"))
          (is (eq pinned (active-cell seat wm))
              "active-cell is not the pinned cell while the candidate is shown there")
          (let ((*wm* wm)) (leave-mode seat :commit t))
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq f window)
                "committing the pinned candidate took the keyboard off it")
            (is (eq pinned cell)
                "committing the pinned candidate did not leave the keyboard in the pin"))
          (is (eq pinned (active-cell seat wm))
              "committing the pinned candidate did not write the active cell")
          (let ((first (first (seat-stored-history seat))))
            (is (eq pinned (occurrence-cell first))
                "the stored history's first occurrence is not the pinned one")
            (is (eq f (occurrence-window first))
                "the stored history's first occurrence is not the candidate")))))))

(test cancelling-a-switch-restores-the-earlier-focus-both-cells
  (with-test-switcher ()
    (with-zero-style
      (multiple-value-bind (wm a f) (float-candidate-switcher-wm)
        (let ((seat (wm-seat wm))
              (base (presented-cell wm))
              (pinned (pinned-cell wm)))
          (is (eq f (candidate-window seat))
              "fixture: the pending candidate is not the base float")
          (is (eq :moved (move-window-to-cell wm seat f (pinned-cell wm)
                                                 (cell-of wm)))
              "fixture: the candidate did not move into the pinned context")
          ;; the move ended that switch
          (run-command-as wm seat #'switch-window)
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq f window)
                "the preview did not hold the pinned candidate")
            (is (eq pinned cell)
                "the preview is not in the pinned cell"))
          (run-command-as wm seat #'leave-keymap)
          (is (null (seat-switch seat)) "cancelling left the switch pending")
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq a window)
                "the keyboard did not return to the focus before the switch")
            (is (eq base cell)
                "the keyboard did not return to the base"))
          (is (eq base (active-cell seat wm))
              "cancelling left the active cell in the pin"))))))

(test committing-a-pinned-candidate-from-the-base-writes-the-active-cell-both-cells
  (with-test-switcher ()
    (with-zero-style
      (destructuring-bind (a p q) (adopted-windows :a :p :q)
        (let* ((wm (register-also
                    (make-pinned-wm :tree (list 'share-h nil a)
                                    :focus (list a)
                                    :pinned (floats-in-box p q)
                                    :pinned-focus (list p q)
                                    :area '(0 0 100 100))
                    a p q))
               (seat (wm-seat wm))
               (base (presented-cell wm))
               (pinned (pinned-cell wm)))
          (take-focus seat a wm)
          (is (eq base (active-cell seat wm))
              "fixture: the keyboard is not in the base")
          (run-command-as wm seat #'switch-window)
          (step-switch seat :next)
          (is (eq pinned (showing-cell (candidate-window seat) wm))
              "fixture: the candidate is not the pin")
          (let ((*wm* wm)) (leave-mode seat :commit t))
          (is (eq pinned (active-cell seat wm))
              "committing a pinned candidate from the base did not write the active cell")
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq p window)
                "the keyboard is not on the pin that was the candidate")
            (is (eq pinned cell)
                "the keyboard is not in the pinned cell")))))))

(test a-candidate-moved-into-the-pins-ends-the-switch-and-is-offered-by-the-next-both-cells
  (with-test-switcher ()
    (with-zero-style
      (destructuring-bind (a c f) (adopted-windows :a :c :f)
        (let* ((wm (register-also
                    (make-pinned-wm :tree (list 'share-h nil a c)
                                    :focus (list c f a)
                                    :floating (floats-in-box f)
                                    :pinned nil
                                    :area '(0 0 100 100))
                    a c f))
               (seat (wm-seat wm))
               (base (presented-cell wm)))
          (run-command-as wm seat #'switch-window)
          (is (eq f (candidate-window seat))
              "fixture: the pending candidate is not the base float")
          (let ((before (switch-offerings seat)))
            (is (eq :moved (move-window-to-cell wm seat f (pinned-cell wm)
                                                   (cell-of wm)))
                "fixture: the candidate did not move into the pinned context")
            (is (null (seat-switch seat))
                "moving the candidate to another cell left the switch pending")
            (run-command-as wm seat #'switch-window)
            (let ((after (switch-offerings seat)))
              (is (member f after)
                  "the switcher dropped the moved candidate: ~S"
                  (mapcar #'window-proxy after))
              (is (equal (remove f before) (remove f after))
                  "the move reordered the other windows: ~S"
                  (mapcar #'window-proxy after))))
          ;; a window no cell holds any more still leaves the offerings
          (cell-remove-windows base (list c))
          (forget-windows wm (list c))
          (is (not (member c (switch-offerings seat)))
              "a window no cell holds stayed in the offerings"))))))

(test a-candidate-no-shown-cell-holds-raises-nothing-both-cells
  (with-test-switcher ()
    (with-zero-style
      (multiple-value-bind (wm a f) (float-candidate-switcher-wm)
        (let ((seat (wm-seat wm))
              (base (presented-cell wm)))
          (is (eq f (candidate-window seat))
              "fixture: the pending candidate is not the base float")
          ;; the state is built directly: the window is a stale occurrence no
          ;; cell holds, the kind the switcher's fallback offers
          ;; (SWITCH-OCCURRENCES), and this test states the resolver's rule
          ;; that such a candidate raises nothing
          (cell-remove-windows base (list f))
          (is (null (showing-cell f wm))
              "fixture: a shown cell still holds the candidate")
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq a window)
                "the keyboard is not on the focus before the switch: ~S"
                (and window (window-proxy window)))
            (is (eq base cell)
                "the keyboard is not in the base"))
          (is (eq base (active-cell seat wm))
              "active-cell is not the base"))))))

;;; The focus and its cell, and the pin (SL-029 PHASE-07, CHR-032, DEC-264):
;;; what acts on the focus or the selection reads FOCUSED-CELL, the cell the
;;; keyboard is really in, so a pin is acted on in the pinned cell and never
;;; through the base's own selection; what acts on the presented cell's layout
;;; still reads PRESENTED-CELL.

;;; focused-window and focused-cell

(test the-focused-pin-is-the-focus-and-the-pinned-cell-is-its-cell
  (let* ((wm (pinned-base-wm))
         (pin (pinned-window wm))
         (pinned (pinned-context wm)))
    (multiple-value-bind (window cell) (keyboard-focus (wm-seat wm) wm)
      (is (eq pin window) "fixture: the pin has the keyboard")
      (is (eq (cell-of wm pinned) cell) "fixture: the keyboard is in the pinned cell"))
    (let ((*wm* wm))
      (is (eq pin (orrery.commands::focused-window))
          "focused-window did not answer the pin")
      (is (eq (cell-of wm pinned) (orrery.commands::focused-cell))
          "focused-cell did not answer the pinned cell the keyboard is in"))))

(test a-focused-tile-is-the-focus-and-the-presented-cell-is-its-cell
  (let* ((wm (pinned-base-wm))
         (a (window-in wm 'a)))
    (take-focus (wm-seat wm) a wm)
    (let ((*wm* wm))
      (is (eq a (orrery.commands::focused-window))
          "focused-window did not answer the tile")
      (is (eq (presented-cell wm) (orrery.commands::focused-cell))
          "focused-cell did not answer the base cell the keyboard is in")
      (is (not (eq (pinned-cell wm) (orrery.commands::focused-cell)))
          "focused-cell answered the pinned cell for a tile in the base"))))

;;; The pin is a float: the commands that would edit a tree, or act on the base's
;;; selection, leave both cells alone (EX-2).

(test a-close-with-a-pin-focused-closes-the-pin-and-no-tile-behind-it
  ;; the base's own focus stands behind the pin, and it is not what closes
  (is (equal '(p) (closes-asked (pinned-base-wm)))
      "close-window did not close the pin alone"))

(test no-edit-or-selection-command-touches-a-tree-or-the-base-while-a-pin-has-the-focus
  (dolist (command '(move-left group-right select-parent start-span span-forward
                     span-backward cancel-span))
    (let ((wm (pinned-base-wm)))
      (is (eq (pinned-window wm) (primary-focus wm))
          "fixture: the pin has the keyboard")
      (is-shown-state-kept wm (shown-state wm) command))))

;;; A run committed in the base is not the pin's selection (EX-2).

(test a-close-with-a-run-selected-in-the-base-closes-the-pin-alone
  (let ((wm (committed-run-behind-pin-wm)))
    (is (eq 'p (focused-name wm)) "fixture: the pin has the keyboard")
    (is (equal '(p) (closes-asked wm))
        "close-window took the base's run, not the pin")))

(test a-run-behind-a-focused-pin-leaves-both-cells-alone
  (dolist (case '((span-forward) (group-span share-h) (set-rule overlay)))
    (destructuring-bind (command &rest arguments) case
      (let ((wm (committed-run-behind-pin-wm)))
        (is (eq 'p (focused-name wm)) "fixture: the pin has the keyboard")
        (apply #'is-shown-state-kept wm (shown-state wm) command arguments)))))

;;; A pin is a float of the pinned cell: what acts on it acts there, and what
;;; acts on a layout's root acts on the base's (EX-2, EX-9).

(test a-maximize-with-a-pin-focused-marks-the-pin-and-not-the-tile-behind-it
  (let* ((wm (pinned-base-wm))
         (pin (pinned-window wm))
         (a (window-in wm 'a)))
    (is (equal '(nil) (marks-in-cells wm pin :maximized))
        "fixture: the pin is not maximised")
    (run-command wm #'toggle-maximized)
    (is (equal '(:on) (marks-in-cells wm pin :maximized))
        "the pin was not maximised in the cell that holds it")
    (is (equal '(nil) (marks-in-cells wm a :maximized))
        "the tile behind the pin was maximised instead")))

(test a-resize-key-with-a-pin-focused-writes-the-pins-box-and-not-the-base
  ;; EX-9: a pin's box is on its entry in the pinned cell, and the key edits the
  ;; cell that shows it
  (let* ((*resize-step* 1/10)
         (wm (pinned-base-wm))
         (pinned (pinned-cell wm))
         (pin (pinned-window wm))
         (box (window-form (fresh-plan wm pinned) pin))
         (tree (cell-tree (presented-cell wm)))
         (floats (cell-floating (presented-cell wm))))
    (is-true box "fixture: the pinned cell's plan places the pin")
    (run-command wm #'grow-left)
    (let ((after (window-form (fresh-plan wm pinned) pin)))
      (is (< (first after) (first box)) "the pin's left edge did not move left")
      (is (= (+ (first after) (third after)) (+ (first box) (third box)))
          "the pin's right edge moved too")
      (is (> (third after) (third box)) "the pin did not grow"))
    (is (eq tree (cell-tree (presented-cell wm)))
        "the key edited the base cell's tree instead")
    (is (equalp floats (cell-floating (presented-cell wm)))
        "the key wrote a box in the base cell")))

(test focus-right-with-a-pin-focused-moves-among-the-pins-not-into-the-base
  (let* ((wm (pinned-base-wm
              :pins (list (list 'p '(1/4 1/4 1/4 1/4))
                          (list 'q '(1/2 1/4 1/4 1/4)))
              :pinned-focus '(p)))
         (pinned (pinned-cell wm)))
    (is (eq 'p (focused-name wm)) "fixture: p has the keyboard in the pin")
    (run-command wm #'focus-right)
    (is (eq 'q (focused-name wm)) "the keyboard did not reach q, the pin to its right")
    (is (eq pinned (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
        "the keyboard did not stay in the pinned cell")))

(test a-root-rule-command-with-a-pin-focused-changes-the-bases-root
  ;; the root a command names is the presented cell's: no pin lives in one
  (let ((*rules* *cycle-rules*))
    (let* ((wm (pinned-base-wm))
           (base (presented-cell wm))
           (pinned (cell-tree (pinned-cell wm))))
      (run-command wm #'cycle-root-rule)
      (is (eq 'share-v (container-rule (cell-tree base)))
          "cycle-root-rule did not step the base's root rule")
      (is (eq pinned (cell-tree (pinned-cell wm)))
          "cycle-root-rule edited the pinned cell's tree"))
    (let* ((wm (pinned-base-wm))
           (base (presented-cell wm))
           (pinned (cell-tree (pinned-cell wm))))
      (run-command wm (lambda () (set-rule 'overlay :root)))
      (is (eq 'overlay (container-rule (cell-tree base)))
          "set-rule :root did not set the base's root rule")
      (is (eq pinned (cell-tree (pinned-cell wm)))
          "set-rule :root edited the pinned cell's tree"))))

(test directional-and-layer-focus-pass-over-a-covered-tile
  (let* ((wm (covered-tile-wm))
         (base (presented-cell wm))
         (b (window-in wm 'b)))
    (is (null (member b (orrery.wm:owned-windows wm base)))
        "fixture: the base still owns b")
    (run-command wm #'focus-right)
    (is (eq 'c (focused-name wm)) "focus-right stopped on the covered b")
    (is (eq base (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
        "focus-right left the base for the pin"))
  (let ((wm (covered-tile-wm)))
    (run-command wm #'focus-next)
    (is (eq 'c (focused-name wm)) "focus-next visited the covered b"))
  (let ((wm (covered-tile-wm)))
    (run-command wm #'focus-next-sibling)
    (is (eq 'c (focused-name wm)) "focus-next-sibling stopped on the covered b"))
  (let ((wm (covered-tile-wm)))
    (take-focus (wm-seat wm) (window-in wm 'c) wm)
    (run-command wm #'focus-previous)
    (is (eq 'a (focused-name wm)) "focus-previous visited the covered b"))
  (let ((wm (covered-tile-wm)))
    (take-focus (wm-seat wm) (window-in wm 'c) wm)
    (run-command wm #'focus-left)
    (is (eq 'a (focused-name wm)) "focus-left stopped on the covered b")
    (is (eq (presented-cell wm) (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
        "focus-left left the base for the pin")))

(test group-towards-a-covered-neighbour-groups-with-the-one-beyond-it
  (let* ((wm (covered-tile-wm))
         (a (window-in wm 'a))
         (b (window-in wm 'b))
         (c (window-in wm 'c))
         (base (presented-cell wm)))
    (is (null (member b (orrery.wm:owned-windows wm base)))
        "fixture: the base still owns b")
    (run-command wm #'group-right)
    (let* ((children (mapcar #'child-item
                             (container-children (cell-tree base))))
           (group (find-if #'container-p children)))
      (is-true group "group-right made no container: it took the covered b as partner")
      (when group
        (is (= 2 (length (tree-windows group)))
            "the new container holds ~D windows" (length (tree-windows group)))
        (is-true (member a (tree-windows group)) "a is not in the new container")
        (is-true (member c (tree-windows group)) "c is not in the new container")
        (is-false (member b (tree-windows group))
                  "the covered b was grouped in")
        (is-true (member b children) "b left the root, where it lies")))))

(test directional-focus-into-a-folded-group-opens-it-on-a-window-the-base-owns
  ;; the strip's active child is the covered b; the base opens it on d instead,
  ;; and when every window under it is covered the group is passed over
  (let ((*style* (barred-style :title-bars t)))
    (let* ((wm (pinned-base-wm :form '(share-h () a (tabbed () b d) c)
                               :pins (list (list 'b *float-box*))
                               :pinned-focus nil))
           (base (presented-cell wm))
           (b (window-in wm 'b)))
      (is (null (member b (orrery.wm:owned-windows wm base)))
          "fixture: the base still owns b")
      (run-command wm #'focus-right)
      (is (eq 'd (focused-name wm))
          "the group did not open on d, the first window under it the base owns")
      (is (eq base (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
          "the keyboard left the base for the pin")))
  (let ((*style* (barred-style :title-bars t)))
    (let* ((wm (pinned-base-wm :form '(share-h () a (tabbed () b d) c)
                               :pins (list (list 'b *float-box*)
                                           (list 'd *float-box*))
                               :pinned-focus nil))
           (base (presented-cell wm))
           (owned (orrery.wm:owned-windows wm (presented-cell wm))))
      (is (null (member (window-in wm 'b) owned))
          "fixture: the base still owns b")
      (is (null (member (window-in wm 'd) owned))
          "fixture: the base still owns d")
      (run-command wm #'focus-right)
      (is (eq 'c (focused-name wm))
          "focus-right did not pass over the group whose windows are all covered")
      (is (eq base (nth-value 1 (keyboard-focus (wm-seat wm) wm)))
          "the keyboard left the base for the pin"))))

;;; Moving a pinned window (SL-029 PHASE-11, DEC-266): with a pin focused, the
;;; commands that move a window take as their source the context that shows it,
;;; the pinned one, so moving it out unpins it and the commands that change the
;;; base's cell give the keyboard back to the pin (F-10). The WM is PIN-NEXT-WM's:
;;; the base tiles a and c, the context "n" next after it tiles d, and the pin P
;;; floats in the pinned cell with the keyboard.

(test move-to-next-context-unpins-the-pin-into-the-next-context
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (base (presented-cell wm))
         (home (current-context wm))
         (n (find-context wm "n"))
         (seat (wm-seat wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (is (null (command-warnings wm #'move-to-next-context)))
    (is (equal (list n) (window-contexts wm pin)) "the pin did not leave for n alone")
    (is (floating-in-p wm n pin) "the pin did not arrive floating in n")
    (is (eq home (current-context wm)) "the user followed the window")
    (is (eq base (nth-value 1 (keyboard-focus seat wm)))
        "the keyboard is not in the base")))

(test move-to-context-unpins-the-pin-into-the-current-context
  ;; the pin is in the pinned context, so the current one is another context
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (home (current-context wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (is (null (command-warnings wm #'move-to-context 1)))
    (is (equal (list home) (window-contexts wm pin)))
    (is (floating-in-p wm home pin) "the pin did not arrive floating")))

(test carry-to-next-context-unpins-the-pin-and-the-user-follows-it
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (n (find-context wm "n"))
         (seat (wm-seat wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (is (null (command-warnings wm #'carry-to-next-context)))
    (is (equal (list n) (window-contexts wm pin)) "the pin did not leave for n alone")
    (is (floating-in-p wm n pin) "the pin did not arrive floating in n")
    (is (eq n (current-context wm)) "the user did not follow the window")
    (is (eq pin (primary-focus wm)) "the keyboard is not on the window that moved")
    (is (eq (cell-of wm n) (nth-value 1 (keyboard-focus seat wm)))
        "the keyboard is not in the context the window arrived in")))

(test attach-to-next-context-adds-the-pinned-window-to-the-next-context-and-leaves-it-pinned
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (pinned (pinned-cell wm))
         (n (find-context wm "n"))
         (seat (wm-seat wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (is (null (command-warnings wm #'attach-to-next-context)))
    (is-true (tree-child (cell-tree (cell-of wm n)) pin)
             "n does not tile the pin as well")
    (is (pinned-p wm pin) "the pin was unpinned")
    (is (eq pin (primary-focus wm)) "the keyboard left the window attached")
    (is (eq pinned (nth-value 1 (keyboard-focus seat wm)))
        "the keyboard is not in the pinned cell")))

(test attach-window-with-a-pin-focused-adds-a-covered-tile-and-keeps-the-keyboard-on-the-pin
  ;; F-10: the base's arrival sets the focus in the base cell, where the pin's
  ;; own occurrence of the window is covered; the keyboard stays on the pin
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (base (presented-cell wm))
         (pinned (pinned-cell wm))
         (seat (wm-seat wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (is (null (command-warnings wm #'attach-window)))
    (is-true (tree-child (cell-tree base) pin) "the base does not tile the pin as well")
    (is (null (member pin (orrery.wm:owned-windows wm base)))
        "the base shows the pin's tile rather than its pin")
    (is (pinned-p wm pin) "the pin was unpinned")
    (is (eq pin (primary-focus wm)) "the keyboard left the pin")
    (is (eq pinned (nth-value 1 (keyboard-focus seat wm)))
        "the keyboard is in the base, not in the cell that shows the window")))

(test move-window-with-a-pin-focused-unpins-it-into-the-current-context
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (base (presented-cell wm))
         (home (current-context wm))
         (seat (wm-seat wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (multiple-value-bind (warnings outcome)
        (warnings-from (lambda () (run-command wm #'move-window)))
      (is (null warnings) "move-window on a pin warned: ~S" warnings)
      (is (eq :moved outcome) "move-window did not move the pin: ~S" outcome))
    (is (equal (list home) (window-contexts wm pin)) "the pin did not leave for the current context")
    (is (floating-in-p wm home pin) "the pin does not float in the current context")
    (is (eq pin (primary-focus wm)) "the unpinned window lost the keyboard")
    (is (eq base (nth-value 1 (keyboard-focus seat wm)))
        "the keyboard is not in the base")))

(test move-window-with-a-pin-focused-when-the-base-holds-it-unpins-it-alone
  (let* ((wm (pin-next-wm :form '(share-h () a p c)))
         (pin (pinned-window wm))
         (base (presented-cell wm))
         (tree (cell-tree base))
         (floats (cell-floating base)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (multiple-value-bind (warnings outcome)
        (warnings-from (lambda () (run-command wm #'move-window)))
      (is (null warnings) "move-window on a pin warned: ~S" warnings)
      (is (eq :detached outcome)
          "move-window did not answer :detached when the base already held the pin: ~S"
          outcome))
    (is (not (pinned-p wm pin)) "the pin was not unpinned")
    (is (eq tree (cell-tree base)) "the move edited the base's tree")
    (is (equalp floats (cell-floating base)) "the move edited the base's floats")
    (is-true (tree-child (cell-tree base) pin) "the base's tile of the pin went")
    ;; SL-030 user ruling (2026-12-15): the keyboard follows the window out of
    ;; the overlay into the base.
    (multiple-value-bind (window cell) (keyboard-focus (wm-seat wm) wm)
      (is (eq base cell) "the keyboard is not in the base after the unpin")
      (is (eq pin window)
          "the keyboard did not follow the unpinned window into the base"))))

(test detach-window-with-a-pin-focused-unpins-it-and-warns-that-no-context-holds-it
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (let ((warnings (command-warnings wm #'detach-window)))
      (is (= 1 (length warnings)) "expected one warning, got ~S" warnings)
      (when warnings
        (is (search "now in no context" (first warnings))
            "detach-window's warning is not today's: ~S" warnings)))
    (is (not (pinned-p wm pin)) "the pin was not unpinned")
    (is (null (window-contexts wm pin)) "the window is still in a context")))

(test detach-window-with-a-pin-focused-when-the-base-holds-it-unpins-it-silently
  (let* ((wm (pin-next-wm :form '(share-h () a p c)))
         (pin (pinned-window wm))
         (base (presented-cell wm))
         (tree (cell-tree base)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (let ((warnings (command-warnings wm #'detach-window)))
      (is (null warnings) "detach-window warned while the base held the window: ~S" warnings))
    (is (not (pinned-p wm pin)) "the pin was not unpinned")
    (is (eq tree (cell-tree base)) "detach-window edited the base's tree")
    (is-true (tree-child (cell-tree base) pin) "the base lost the tile it held")
    ;; SL-030 user ruling (2026-12-15): the keyboard follows the window out of
    ;; the overlay into the base.
    (multiple-value-bind (window cell) (keyboard-focus (wm-seat wm) wm)
      (is (eq base cell) "the keyboard is not in the base after the detach")
      (is (eq pin window)
          "the keyboard did not follow the detached window into the base"))))

;;; TOGGLE-FLOATING on a pin (DEC-266): move the pin into the current context,
;;; tile it if it floats there, then focus it, whether the base held it as a
;;; tile, as a float, or not at all, and even when the base remembers another
;;; window first.

(test toggle-floating-on-a-pin-unpins-it-tiles-it-in-the-current-context-and-focuses-it
  (dolist (state '(:tiled :floating :absent))
    (let* ((wm (pin-toggle-wm state))
           (pin (pinned-window wm))
           (base (presented-cell wm))
           (home (current-context wm))
           (seat (wm-seat wm)))
      (is (eq pin (primary-focus wm)) "~A: fixture: the pin has not the keyboard" state)
      (is (eq (window-in wm 'a) (seat-focus seat base wm))
          "~A: fixture: the base does not remember another window first" state)
      (let ((warnings (command-warnings wm #'toggle-floating)))
        (is (null warnings) "~A: toggle-floating on a pin warned: ~S" state warnings))
      (is-true (tree-child (cell-tree base) pin)
               "~A: toggle-floating did not leave the window a tile in the current context"
               state)
      (is (not (pinned-p wm pin)) "~A: toggle-floating left the window pinned" state)
      (is (equal (list home) (window-contexts wm pin))
          "~A: the window is not in the current context alone" state)
      (is (eq pin (primary-focus wm))
          "~A: toggle-floating did not focus the window it tiled" state)
      (is (eq base (nth-value 1 (keyboard-focus seat wm)))
          "~A: the keyboard is not in the base, which shows the window" state))))

(test pressing-toggle-floating-again-floats-the-unpinned-window-in-the-base-and-does-not-pin-it
  (dolist (state '(:tiled :floating :absent))
    (let* ((wm (pin-toggle-wm state))
           (pin (pinned-window wm))
           (home (current-context wm)))
      (is (eq pin (primary-focus wm)) "~A: fixture: the pin has not the keyboard" state)
      (run-command wm #'toggle-floating)
      (is (not (pinned-p wm pin))
          "~A: fixture: the first press left the window pinned" state)
      (run-command wm #'toggle-floating)
      (is (floating-in-p wm home pin)
          "~A: the second press did not float the window in the base" state)
      (is (not (pinned-p wm pin)) "~A: the second press pinned the window again" state)
      (is (eq pin (primary-focus wm)) "~A: the second press lost the focus" state))))

(test toggle-floating-on-a-pin-whose-move-is-refused-changes-nothing-else
  ;; MOVE-WINDOW-TO-CELL refuses a window that is not attachable, and river's close
  ;; is the only way a command reaches that state: the stale window stands for
  ;; it, as in the reaped-window tests
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (base (presented-cell wm))
         (tree (cell-tree base))
         (floats (cell-floating base)))
    (is (eq pin (primary-focus wm)) "fixture: the pin has not the keyboard")
    (setf (window-closed-p pin) t)
    (let ((warnings (command-warnings wm #'toggle-floating)))
      (is (= 1 (length warnings)) "expected the move's refusal, got ~S" warnings)
      (is (search "not an adopted, open window" (first warnings))
          "expected the move's refusal, got ~S" warnings))
    (is (eq tree (cell-tree base)) "the base's tree changed")
    (is (equalp floats (cell-floating base)) "the base's floats changed")
    (is-true (floating-in-p wm (pinned-context wm) pin)
             "the refused move took the window out of the pinned cell")
    (is (eq pin (primary-focus wm)) "the refused move took the keyboard off the window")))

;;; Given arguments, the commands act on the contexts they name, the pinned one
;;; by identity (EX-1). A float moved in is pinned; a tile is refused, as a
;;; context outside the sequence refuses tiles; a window moved out is unpinned.

(test move-window-given-a-float-and-the-pinned-context-pins-it
  (let* ((wm (pin-next-wm :floating (list (list 'f *float-box*))))
         (f (window-in wm 'f))
         (pinned (pinned-context wm)))
    (is (floating-in-p wm (current-context wm) f) "fixture: f does not float in the base")
    (is (null (command-warnings wm #'move-window f pinned)))
    (is (equal (list pinned) (window-contexts wm f)) "f did not leave the base for the pinned context")
    (is (floating-in-p wm pinned f) "f does not float in the pinned context")))

(test move-window-given-a-tile-and-the-pinned-context-is-refused-and-changes-nothing
  (let* ((wm (pin-next-wm))
         (a (window-in wm 'a)))
    (is-refused-unchanged wm "draws no tiles" #'move-window a (pinned-context wm))))

(test move-window-given-the-pinned-context-as-its-source-unpins-the-window
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm))
         (home (current-context wm)))
    (is (pinned-p wm pin) "fixture: the window is not pinned")
    (is (null (command-warnings wm #'move-window pin home (pinned-context wm))))
    (is (equal (list home) (window-contexts wm pin)) "the window is still in the pinned context")
    (is (floating-in-p wm home pin) "the window does not float in the base")))

(test attach-window-given-a-tile-and-the-pinned-context-is-refused-and-changes-nothing
  (let* ((wm (pin-next-wm))
         (a (window-in wm 'a)))
    (is-refused-unchanged wm "draws no tiles" #'attach-window a (pinned-context wm))))

(test detach-window-given-the-pin-and-the-pinned-context-unpins-it
  (let* ((wm (pin-next-wm))
         (pin (pinned-window wm)))
    (is (pinned-p wm pin) "fixture: the window is not pinned")
    (let ((warnings (command-warnings wm #'detach-window pin (pinned-context wm))))
      (is (= 1 (length warnings)) "expected one warning, got ~S" warnings)
      (when warnings
        (is (search "now in no context" (first warnings))
            "detach-window's warning is not today's: ~S" warnings)))
    (is (not (pinned-p wm pin)) "the window is still pinned")
    (is (null (window-contexts wm pin)) "the window is still in a context")))

;;; From the base the move commands act on the current context as they did
;;; (EX-1): the source MOVE-ITEMS takes is the focused cell's context, which is
;;; the current one when the keyboard is in the base.

(test a-run-of-base-tiles-still-moves-by-move-to-next-context
  (let* ((wm (pin-next-wm :base-focus 'a :pinned-focus nil))
         (home (current-context wm))
         (n (find-context wm "n"))
         (seat (wm-seat wm))
         (a (window-in wm 'a))
         (c (window-in wm 'c)))
    (is (eq 'a (focused-name wm)) "fixture: the base tile a has not the keyboard")
    (run-command-as wm seat #'start-span)
    (run-command-as wm seat #'span-forward)
    (is (equal (list a c) (selected-windows (seat-selection seat) (cell-tree (presented-cell wm))
                                           (seat-focus seat (presented-cell wm))
                                           (seat-stored-history seat)))
        "fixture: the run is not a and c")
    (is (null (command-warnings wm #'move-to-next-context)))
    (is (equal (list n) (window-contexts wm a)) "a did not leave for the next context")
    (is (equal (list n) (window-contexts wm c)) "c did not leave for the next context")
    (is (equal '(share-h () d a c) (cell-proxy-form (cell-of wm n)))
        "the run did not arrive as one run in the next context")
    (is (eq home (current-context wm)) "the user followed the run")))

;;; Moves that show their tier (SL-035 PHASE-05)

(test each-first-call-alone-shows-no-tier
  ;; (name places keyboard tier context command first-call). The keyboard is on
  ;; window X or on the tile A; CONTEXT is where the window ends as a float.
  (with-zero-style
    (dolist (row `(("pin" (:tile) t :pinned ,#'pinned-context
                    ,(lambda (x other) (declare (ignore x other)) (pin))
                    ,(lambda (x other) (declare (ignore x other)) (pin-window)))
                   ("toggle-floating" (:tile) t :floats ,#'current-context
                    ,(lambda (x other) (declare (ignore x other)) (toggle-floating))
                    ,(lambda (x other) (declare (ignore x other)) (toggle-selection-floating)))
                   ("move-window" (:other-float) nil :floats ,#'current-context
                    ,(lambda (x other) (move-window x (current-context) other))
                    ,(lambda (x other) (transfer-window x (current-context) other)))
                   ("unpin" (:pin) t :floats ,#'current-context
                    ,(lambda (x other) (declare (ignore x other)) (unpin))
                    ,(lambda (x other)
                       (declare (ignore other))
                       (transfer-window x (current-context) (pinned-context))))))
      (destructuring-bind (name places focused-p tier context command first-call) row
        (flet ((outcome-of (call shown-p)
                 (multiple-value-bind (wm a x other)
                     (placed-window-wm places :hidden (list tier) :focused-p focused-p)
                   (is (eq (if focused-p x a) (primary-focus wm)) "~A: fixture: keyboard" name)
                   (multiple-value-bind (warnings outcome)
                       (warnings-from (lambda () (run-command wm call x other)))
                     (declare (ignore warnings))
                     (let ((arrival (funcall context wm)))
                       (is-true (floating-in-p wm arrival x)
                                "~A: no float where it goes" name)
                       (is (eq shown-p (tier-shown-p tier wm))
                           "~A: tier shown is not ~A" name shown-p)
                       (is (eq (and shown-p (cell-of wm arrival)) (showing-cell x wm))
                           "~A: shown ~A, but the window is not as its tier" name shown-p))
                     outcome))))
          (let ((alone (outcome-of first-call nil)))
            (is-true alone "~A: the first call was refused" name)
            (is (eq alone (outcome-of command t)) "~A: not the first call's answer" name)))))))

(test transfer-window-answers-what-the-move-did
  (loop for (places source outcome) in '(((:other-float) :other :moved)
                                         ((:other-float :float) :other :detached)
                                         ((:float) :current :unchanged))
        do (multiple-value-bind (wm a x other) (placed-window-wm places)
             (declare (ignore a))
             (let ((home (current-context wm)))
               (is (eq outcome (run-command wm #'transfer-window x home
                                            (if (eq source :other) other home)))
                   "~A: wrong answer" outcome)
               (is (equal (list home) (window-contexts wm x)) "~A: contexts" outcome))))
  (multiple-value-bind (wm a x other) (placed-window-wm '(:tile))
    (declare (ignore a))
    (is-refused-unchanged wm "not in the source" #'transfer-window x
                          (current-context wm) other)))

(test transferring-a-window-out-of-an-overlay-takes-the-keyboard-along
  ;; Into the base, and where the base already tiles it, which takes no focus.
  (dolist (places '((:pin) (:pad) (:pin :tile) (:pad :tile)))
    (multiple-value-bind (wm a x) (placed-window-wm places :focused-p t)
      (declare (ignore a))
      (run-command wm #'transfer-window x (current-context wm) (keyboard-context wm))
      (is (equal (list x (presented-cell wm))
                 (multiple-value-list (keyboard-focus (wm-seat wm) wm)))
          "~A: the keyboard did not follow" places))))

(test a-move-into-view-shows-the-floats
  ;; (places source outcome shown-p): moved into the current context, whose floats
  ;; are hidden. A shown pin that holds the window too makes no difference.
  (loop for (places source outcome shown-p) in '(((:other-float :pin) :other :moved t)
                                                 ((:other-tile :float) :other :detached t)
                                                 ((:float) :current :unchanged t)
                                                 ((:other-tile) :other :moved nil)
                                                 ((:other-float) :closed nil nil)
                                                 ((:float) :other nil nil))
        do (multiple-value-bind (wm a x other) (placed-window-wm places :hidden '(:floats))
             (declare (ignore a))
             (when (eq source :closed)
               (setf (window-closed-p x) t))
             (multiple-value-bind (warnings answer)
                 (warnings-from
                  (lambda ()
                    (run-command wm #'move-window x (current-context wm)
                                 (if (eq source :current) (current-context wm) other))))
               (is (= (if outcome 0 1) (length warnings)) "~A: warned ~S" places warnings)
               (is (eq outcome answer) "~A: answered ~S" places answer))
             (is (eq shown-p (tier-shown-p :floats wm)) "~A: floats" places))))

(test a-move-elsewhere-leaves-that-contexts-flag
  (dolist (hidden '((:floats) (:other)))
    (dolist (command (list (lambda (x other) (move-window x other))
                           (lambda (x other)
                             (declare (ignore x other))
                             (move-to-next-context))))
      (multiple-value-bind (wm a x other)
          (placed-window-wm '(:pin) :hidden hidden :focused-p t)
        (declare (ignore a))
        (is (null (command-warnings wm command x other)) "warned")
        (is-true (floating-in-p wm other x) "not moved")
        (is (eq (null (member :floats hidden)) (tier-shown-p :floats wm))
            "~A: the current context's floats" hidden)
        (is (eq (null (member :other hidden)) (context-floats-shown-p other))
            "~A: its floats" hidden)))))

(test toggling-a-selected-run-shows-the-floats
  (with-zero-style
    (let* ((wm (pin-next-wm :base-focus 'a :pinned-focus nil))
           (seat (wm-seat wm))
           (run (list (window-in wm 'a) (window-in wm 'c))))
      (setf (wm-outputs wm) (list (sized-output 100 100 :monitor (focused-monitor wm)))
            (tier-shown-p :floats wm) nil)
      (run-command-as wm seat #'start-span)
      (run-command-as wm seat #'span-forward)
      (is (equal run (run-command wm #'orrery.commands::selected-run-windows)) "fixture: run")
      (is-true (run-command wm #'toggle-floating) "refused")
      (dolist (window run)
        (is-true (holding-entry (cell-floating (presented-cell wm)) window) "a tile still")
        (is (eq (presented-cell wm) (showing-cell window wm)) "not in view")))))

(test a-refused-toggle-floating-shows-nothing
  ;; An output without an area: no box can be lifted.
  (with-zero-style
    (multiple-value-bind (wm a x) (placed-window-wm '(:tile) :hidden '(:floats) :focused-p t
                                                             :area '(0 0 0 0))
      (declare (ignore a))
      (is (null (run-command wm #'toggle-floating)) "not refused")
      (is-true (tree-child (cell-tree (presented-cell wm)) x) "no tile now")
      (is-false (tier-shown-p :floats wm) "floats shown"))
    ;; A window another overlay holds too.
    (dolist (command (list #'toggle-floating #'toggle-selection-floating))
      (multiple-value-bind (wm) (placed-window-wm '(:float :pin :pad) :hidden '(:floats)
                                                                      :focused-p t)
        (is (equal "pad" (context-name (keyboard-context wm))) "fixture: keyboard not in the pad")
        (is-refused-unchanged wm "the pinned context" command)
        (is-false (tier-shown-p :floats wm) "floats shown")))))

(test toggling-an-overlays-window-leaves-the-floats-hidden
  (dolist (overlay '(:pin :pad))
    (dolist (places '((:tile) (:float) ()))
      (dolist (command (list #'toggle-floating #'toggle-selection-floating))
        (multiple-value-bind (wm a x)
            (placed-window-wm (cons overlay places) :hidden '(:floats) :focused-p t)
          (declare (ignore a))
          (is-true (overlay-context-p (keyboard-context wm)) "fixture: keyboard")
          (is (null (command-warnings wm command)) "~A ~A: warned" overlay places)
          (is (equal (list (current-context wm)) (window-contexts wm x))
              "~A ~A: contexts" overlay places)
          (is-true (tree-child (cell-tree (presented-cell wm)) x) "~A ~A: no tile" overlay places)
          (is (eq x (primary-focus wm)) "~A ~A: keyboard" overlay places)
          (is-false (tier-shown-p :floats wm) "~A ~A: floats shown" overlay places))))))

(test toggle-pinned-focus-passes-over-hidden-pins
  ;; (hidden tiers, command, the trail of the focus from the tile a)
  (loop for (hidden command trail) in '((() toggle-pinned-focus (p a p))
                                        ((:pinned) toggle-pinned-focus (a a a))
                                        ((:pinned) focus-other-layer (f a f))
                                        ((:pinned :floats) focus-other-layer (a a a)))
        do (let ((wm (tiers-wm :floats '(f) :pins '(p))))
             (dolist (tier hidden)
               (setf (tier-shown-p tier wm) nil))
             (is (eq 'a (focused-name wm)) "fixture: keyboard")
             (is (equal trail (focus-trail wm command 3)) "~A ~A" hidden command)
             (dolist (tier hidden)
               (is-false (tier-shown-p tier wm) "~A shown by ~A" tier command)))))

(test focus-window-shows-the-hidden-pins
  ;; (places hidden current cell shown): what is hidden before; then the current
  ;; context, the context whose cell has the keyboard, and the tiers shown after.
  (loop for (places hidden current keyboard shown) in
        '(((:pin) (:pinned :floats) :home :pin (:pinned :other))
          ((:pin :float) (:pinned :floats) :home :home (:floats :other))
          ((:pin :other-tile) (:pinned :other) :other :other (:floats))
          ((:other-float) (:floats :other) :other :other (:pinned :other))
          ((:pin :float) (:floats) :home :pin (:pinned :other)))
        do (multiple-value-bind (wm a x other) (placed-window-wm places :hidden hidden)
             (is (eq a (primary-focus wm)) "fixture: keyboard")
             (let ((contexts (list :home (current-context wm) :other other
                                   :pin (pinned-context wm))))
               (is (null (command-warnings wm #'focus-window x)) "~A ~A: warned" places hidden)
               (is (eq (getf contexts current) (current-context wm))
                   "~A ~A: current context" places hidden)
               (is (equal (list x (cell-of wm (getf contexts keyboard)))
                          (multiple-value-list (keyboard-focus (wm-seat wm) wm)))
                   "~A ~A: keyboard" places hidden)
               (is (equal shown
                          (loop for (tier context) in '((:pinned :pin) (:floats :home)
                                                        (:other :other))
                                when (context-floats-shown-p (getf contexts context))
                                  collect tier))
                   "~A ~A: shown" places hidden)))))

(test focus-window-shows-the-pins-for-a-window-of-a-hidden-group
  (let* ((wm (seated-wm '(((:pins :a) (:base :x))) :tree '(share-h () :x)
                        :pins '((share-h () :a (:minimised :b)))))
         (home (current-context wm)))
    (setf (pad-shown-p wm) nil
          (tier-shown-p :pinned wm) nil)
    (is (null (command-warnings wm #'focus-window (called wm :b))))
    (is-true (tier-shown-p :pinned wm))
    (is (equal '(:b) (keyboards wm)))
    (is (eq home (current-context wm)))))

(test raise-or-run-brings-back-a-window-in-a-hidden-tier
  (loop for (place tier) in '((:pin :pinned) (:float :floats))
        do (multiple-value-bind (wm a x) (placed-window-wm (list place) :hidden (list tier))
             (declare (ignore a))
             (setf (window-app-id x) "app")
             (run-command wm #'raise-or-run "app" "false")
             (is-true (tier-shown-p tier wm) "~A: hidden" tier)
             (is (eq x (primary-focus wm)) "~A: keyboard" tier))))

;;; What RAISE-OR-RUN does with a window only a hidden pad holds (ISS-058).

(defun raise-trail (wm presses &rest more)
  "What each of PRESSES presses of RAISE-OR-RUN of \"kitty\" on WM, given MORE, did:
the window with the keyboard after it, whether the pad is shown, and the command
lines it spawned. Fails on a warning."
  (loop repeat presses
        collect (multiple-value-bind (warnings spawned)
                    (warnings-from (lambda () (apply #'raise-or-run-spawns wm "kitty" more)))
                  (is (null warnings) "raise-or-run warned: ~S" warnings)
                  (list (primary-focus wm) (tier-shown-p :pad wm) spawned))))

(test raise-or-run-passes-over-a-hidden-pads-window
  (destructuring-bind (k1 padded k2) (windows-of-app "kitty" :k1 :padded :k2)
    (dolist (more '(() (:skip)))
      (let ((wm (base-pad-wm (list k1 k2) (list padded) :shown nil)))
        (setf (wm-windows wm) (list k1 padded k2))
        (is (equal (list (list k2 nil '()) (list k1 nil '()))
                   (apply #'raise-trail wm 2 more))
            "~S" more)))))

(test raise-or-run-starts-an-app-only-a-hidden-pad-holds
  (destructuring-bind (padded) (windows-of-app "kitty" :padded)
    (destructuring-bind (a) (adopted-windows :a)
      (is (equal (list (list a nil '("start-it")))
                 (raise-trail (base-pad-wm (list a) (list padded) :shown nil) 1))))))

(test raise-or-run-told-to-show-pads-cycles-through-a-hidden-one
  ;; The pad comes up for its window, and goes again when the cycle leaves it.
  (destructuring-bind (k1 padded k2) (windows-of-app "kitty" :k1 :padded :k2)
    (let ((wm (base-pad-wm (list k1 k2) (list padded) :shown nil)))
      (setf (wm-windows wm) (list k1 padded k2))
      (is (equal (list (list padded t '()) (list k2 nil '()) (list k1 nil '()))
                 (raise-trail wm 3 :show))))))

(test raise-or-run-told-to-show-pads-raises-an-app-only-a-hidden-one-holds
  ;; The second press has nowhere else to go: the pad stays.
  (destructuring-bind (padded) (windows-of-app "kitty" :padded)
    (destructuring-bind (a) (adopted-windows :a)
      (is (equal (list (list padded t '()) (list padded t '()))
                 (raise-trail (base-pad-wm (list a) (list padded) :shown nil) 2 :show))))))

(test raise-or-run-told-to-show-pads-goes-round-the-windows-of-one
  ;; BASE-PAD-WM floats both in one pad: the one asked for has the keyboard, not
  ;; the pad's front float.
  (destructuring-bind (p1 p2) (windows-of-app "kitty" :p1 :p2)
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (base-pad-wm (list a) (list p1 p2) :shown nil)))
        (setf (wm-windows wm) (list a p1 p2))
        (is (equal (list (list p1 t '()) (list p2 t '()) (list p1 t '()))
                   (raise-trail wm 3 :show)))))))

(test raise-or-run-told-to-show-pads-opens-the-window-asked-for-in-a-group
  ;; The pad's group last had the keyboard on another window, and the one asked for is
  ;; minimised, itself or with the container it is in.
  (dolist (wrap (list #'identity (lambda (window) (list 'tabbed '() window))))
    (destructuring-bind (wanted) (windows-of-app "kitty" :wanted)
      (destructuring-bind (a used) (adopted-windows :a :used)
        (multiple-value-bind (wm pad seat)
            (base-pad-wm (list a)
                         `(((share-h () ,used (:minimised ,(funcall wrap wanted)))))
                         :shown nil)
          (focus-in-order seat (cell-of wm pad) (list used))
          (focus-in-order seat (presented-cell wm) (list a))
          (is (equal (list (list wanted t '())) (raise-trail wm 1 :show)))
          (is (null (cell-suppressed-windows (cell-of wm pad))))
          (is (equal (list seat wanted (cell-of wm pad))
                     (summoner-of wm))))))))

(test raise-or-run-cycles-out-of-a-pad-the-user-shows
  ;; Told to skip pads, the key leaves the user's pad up; its window is still in
  ;; the cycle.
  (destructuring-bind (k padded) (windows-of-app "kitty" :k :padded)
    (let ((wm (base-pad-wm (list k) (list padded))))
      (setf (wm-windows wm) (list k padded))
      (is (eq padded (primary-focus wm)) "fixture: keyboard")
      (is (equal (list (list k t '()) (list padded t '())) (raise-trail wm 2))))))

(test raise-or-run-refuses-a-pad-mode-it-does-not-know
  (destructuring-bind (padded) (windows-of-app "kitty" :padded)
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (base-pad-wm (list a) (list padded) :shown nil)))
        (signals error (run-command wm #'raise-or-run "kitty" "false" :sometimes))
        (is-false (tier-shown-p :pad wm))))))

(test focus-window-refuses-what-no-tier-can-show
  ;; A tile of the pinned context comes from a restart file only, and is not drawn.
  (dolist (place '(:pad :pinned-tile))
    (multiple-value-bind (wm a x) (placed-window-wm (list place) :hidden '(:pinned :floats))
      (declare (ignore a))
      (is-refused-unchanged wm "outside the sequence" #'focus-window x)
      (is-false (tier-shown-p :pinned wm) "~A: pins shown" place)
      (is-false (tier-shown-p :floats wm) "~A: floats shown" place))))

;;; focus-window told a context: the occurrence there, whatever else holds the
;;; window (IMP-237).

(test focus-window-told-a-context-focuses-the-window-there
  ;; (places hidden target current keyboard): what is hidden before and the context
  ;; named; then the current context, and the one whose cell has the keyboard.
  (loop for (places hidden target current keyboard) in
        '(((:tile :other-tile) () :other :other :other)
          ((:tile :other-tile) () :home :home :home)
          ((:tile :other-float) (:other) :other :other :other)
          ((:tile :pin) (:pinned) :pin :home :pin)
          ((:tile :pin) (:pinned) :home :home :home)
          ((:tile :pad) () :pad :home :pad)
          ;; A shown pin stays and covers the window beneath it.
          ((:tile :pin) () :pin :home :pin)
          ((:other-tile :pin) () :other :other :pin))
        do (multiple-value-bind (wm a x other) (placed-window-wm places :hidden hidden)
             (declare (ignore a))
             (let ((contexts (list :home (current-context wm) :other other
                                   :pin (pinned-context wm) :pad (find-context wm "pad")))
                   (members (window-contexts wm x)))
               (is (null (command-warnings wm #'focus-window x (getf contexts target)))
                   "~A ~A: warned" places target)
               (is (eq (getf contexts current) (current-context wm))
                   "~A ~A: current context" places target)
               (is (equal (list x (cell-of wm (getf contexts keyboard)))
                          (multiple-value-list (keyboard-focus (wm-seat wm) wm)))
                   "~A ~A: keyboard" places target)
               (is (null (set-exclusive-or members (window-contexts wm x)))
                   "~A ~A: membership" places target)))))

(test focus-window-told-a-context-opens-the-window-there
  (dolist (place '(:pins :pads))
    (let* ((wm (seated-wm '(((:base :x))) :tree '(share-h () :x)
                          place '((share-h () :a (:minimised (tabbed () :b))))))
           (context (if (eq place :pins) (pinned-context wm) (find-context wm "pad"))))
      (setf (pad-shown-p wm) nil
            (tier-shown-p :pinned wm) nil)
      (is (null (command-warnings wm #'focus-window (called wm :b) context)) "~A" place)
      (is (equal '(:b) (keyboards wm)) "~A: keyboard" place)
      (is (null (cell-suppressed-windows (cell-of wm context))) "~A: minimised" place))))

(test focus-window-told-a-context-refuses-before-it-changes-anything
  (loop for (places target fragment) in
        '(((:tile) "other" "does not hold")
          ((:tile) "pad" "does not hold")
          ((:tile :pinned-tile) :pin "does not hold")
          ((:tile) "nowhere" "names no context"))
        do (multiple-value-bind (wm a x) (placed-window-wm places :hidden '(:pinned :other))
             (declare (ignore a))
             (is-refused-unchanged wm fragment #'focus-window x
                                   (if (eq target :pin) (pinned-context wm) target))
             (is-false (tier-shown-p :pinned wm) "~A: pins shown" places)
             (is-false (tier-shown-p :pad wm) "~A: pad shown" places))))

(test a-carried-float-shows-the-floats-it-arrives-among
  ;; The last still has a pin that shows the window after the carry.
  (dolist (places '((:float) (:float :other-float) (:pin :pad)))
    (loop for (command before-p) in '((carry-to-next-context nil)
                                      (carry-to-previous-context t))
          do (multiple-value-bind (wm a x other)
                 (placed-window-wm places :hidden '(:other) :focused-p t)
               (declare (ignore a))
               (when before-p
                 (swap-contexts wm (current-context wm) other))
               (is (null (command-warnings wm command)) "~A: warned" places)
               (is (eq other (current-context wm)) "~A: not carried" places)
               (is-true (floating-in-p wm other x) "~A: no float there" places)
               (is-true (tier-shown-p :floats wm) "~A: floats hidden" places)
               (is (eq x (primary-focus wm)) "~A: keyboard" places)))))

;;; Moving past minimised windows (SL-036 PHASE-07). Two seats in every row.

(defun keyboards-after (wm command &rest arguments)
  "The names each seat of WM has its keyboard on once COMMAND has run for it with
ARGUMENTS, one seat after the other."
  (dolist (seat (wm-seats wm) (keyboards wm))
    (apply #'run-command-as wm seat command arguments)))

(test next-and-previous-pass-a-minimised-window
  (flet ((wm ()
           (let ((wm (seated-wm '(((:base :e :a)) ((:base :h :a :f)))
                                :tree '(share-h () :a :b (share-v () :c :d) :e)
                                :floats '(:f :g :h))))
             (minimise-in wm :base :b :g)
             (minimise-item wm (presented-cell wm)
                            (second (tree-containers (cell-tree (presented-cell wm)))))
             wm)))
    (is (equal '(:e :h) (keyboards-after (wm) #'focus-next)))
    (is (equal '(:e :h) (keyboards-after (wm) #'focus-previous)))))

(test a-sibling-step-passes-a-minimised-window
  ;; in the open container d was focused last, but is minimised
  (let ((wm (seated-wm '(((:base :e :c :d :a)) ((:base :c :d :a :e)))
                       :tree '(share-h () :a :b (share-v () :c :d) :e))))
    (minimise-in wm :base :b :d)
    (is (equal '(:c :a) (keyboards-after wm #'focus-next-sibling)))
    (minimise-in wm :base :c)
    (is (equal '(:e :e) (keyboards-after wm #'focus-previous-sibling)))))

(test a-side-command-passes-a-minimised-window
  (let ((wm (seated-wm '(((:base :a)) ((:base :b :c))))))
    (minimise-in wm :base :b)
    (is (equal '(:c :c) (keyboards-after wm #'focus-right)))
    (is (equal '(:a :a) (keyboards-after wm #'focus-left)))
    (run-command wm #'group :right 'tabbed)
    (is (equal '(share-h () ((tabbed () :a :c) 2) (:minimised :b)) (proxy-form wm)))))

(test a-folded-containers-strip-leads-to-an-open-window-of-the-cell
  ;; the pins cover c, the container's most recent window; d is minimised
  (loop for (group expected) in '(((tabbed () :c :d) :b)
                                  ((tabbed () :c :d :e) :e))
        for wm = (seated-wm '(((:base :c :b)) ((:base :b)))
                            :tree (list 'accordion nil :b group) :pins '(:c))
        do (minimise-in wm :base :d)
           (is (equal (list expected expected) (keyboards-after wm #'focus-down))
               "into ~S" group)
           (is (every (lambda (seat) (eq (presented-cell wm) (seat-stored-cell seat)))
                      (wm-seats wm)))))

(test focus-last-passes-a-minimised-window
  (let ((wm (seated-wm '(((:base :a :b :c)) ((:base :b :c :a :b))))))
    (minimise-in wm :base :b)
    (is (equal '(:c :a) (keyboards wm)) "fixture")
    (is (equal '(:a :c) (keyboards-after wm #'focus-last)))))

(test focus-last-skips-a-minimised-offer
  ;; Offers c, b (minimised), a: today the switcher leaves b out, so this is
  ;; green; it turns red once the switcher offers b, until focus-last skips it.
  (let ((wm (seated-wm '(((:base :a :b :c))))))
    (minimise-in wm :base :b)
    (is (equal '(:c) (keyboards wm)) "fixture")
    (is (equal '(:a) (keyboards-after wm #'focus-last)))))

(test another-layer-answers-an-open-window
  ;; the first seat's history answers f and p; the second remembers no float and
  ;; no pin, so the layout answers the topmost open one as drawn, here f and p
  ;; too, not the last stored, h and r
  (flet ((wm ()
           (let ((wm (seated-wm '(((:pins :p :q) (:base :f :g :b :a)) ((:base :b :a)))
                                :floats '(:f :h :g) :pins '(:p :r :q))))
             (arranged wm)
             (minimise-in wm :base :g)
             (minimise-in wm :pins :q)
             wm)))
    (is (equal '(:f :f) (keyboards-after (wm) #'focus-other-layer)))
    (is (equal '(:p :p) (keyboards-after (wm) #'toggle-pinned-focus)))
    (let ((wm (wm)))
      (minimise-in wm :base :f :h)
      (is (equal '(:p :p) (keyboards-after wm #'focus-other-layer)) "no float is open")
      ;; the stored plan still has a as the tiles' active leaf
      (minimise-in wm :base :a)
      (is (equal '(:b :b) (keyboards-after wm #'toggle-pinned-focus)))
      (minimise-in wm :pins :p :r)
      (is (equal '(:b :b) (keyboards-after wm #'toggle-pinned-focus)) "no pin is open"))))

;;; Focusing a minimised window by name (SL-036 PHASE-09)

(defun by-name-wm (seats)
  "A WM of SEATS seats on a: b and c are in a minimised container and minimised
themselves, as are the floats f and g, the pins p and q and the pad's r."
  (let ((wm (seated-wm (subseq '(((:base :a)) ((:base :a))) 0 seats)
                       :tree '(share-h () :a (:minimised (share-v () :b :c)))
                       :floats '(:f :g) :pins '(:p :q) :pads '(:r))))
    (minimise-in wm :base :b :c :f :g)
    (minimise-in wm :pins :p :q)
    (minimise-in wm :pad :r)
    wm))

(test focusing-a-minimised-window-by-name-opens-it
  ;; HIDDEN is the tier hidden before, or :context when another context is current
  (loop for (place name hidden left) in
        '((:base :b nil (:c :f :g)) (:base :b :context (:c :f :g))
          (:base :f nil (:b :c :g)) (:base :f :floats (:b :c :g)) (:base :f :context (:b :c :g))
          (:pins :p nil (:q)) (:pins :p :pinned (:q)) (:pad :r nil ()))
        do (let* ((wm (by-name-wm 2))
                  (cell (place-cell wm place))
                  (others (remove cell (mapcar (lambda (place) (place-cell wm place))
                                               '(:base :pins :pad))))
                  (before (mapcar #'suppressed-names others))
                  (seat (second (wm-seats wm))))
             (case hidden
               ((nil))
               (:context (switch-to-context wm (trailing-context wm)))
               (t (setf (tier-shown-p hidden wm) nil)))
             (is (null (warnings-from
                        (lambda () (run-command-as wm seat #'focus-window (called wm name))))))
             (is (equal (list (called wm name) cell)
                        (multiple-value-list (keyboard-focus seat wm)))
                 "~S, ~S hidden: the keyboard" name hidden)
             (is (equal left (suppressed-names cell)) "~S, ~S hidden" name hidden)
             (is (equal before (mapcar #'suppressed-names others))
                 "~S: another cell's marks" name))))

(test a-refused-focus-keeps-the-mark
  ;; no seat takes the focus on any route, and no pad is summoned for it
  (loop for (seats place name hidden) in
        '((1 :pad :r :pad) (0 :base :b nil) (0 :base :f :floats) (0 :base :b :context)
          (0 :pins :p :pinned))
        do (let* ((wm (by-name-wm seats))
                  (cell (place-cell wm place))
                  (before (suppressed-names cell))
                  (context nil))
             (case hidden
               ((nil))
               (:context (switch-to-context wm (trailing-context wm)))
               (t (setf (tier-shown-p hidden wm) nil)))
             (setf context (current-context wm))
             (warnings-from (lambda () (run-command wm #'focus-window (called wm name))))
             (is (equal before (suppressed-names cell)) "~D seats, ~S" seats name)
             (is (equal (subseq '(:a) 0 seats) (keyboards wm)))
             (is (eq context (current-context wm)) "~S switched for nothing" name)
             (unless (member hidden '(nil :context))
               (is-false (tier-shown-p hidden wm) "~S shown for nothing" hidden)))))

(test focusing-a-window-that-just-closed-keeps-the-marks
  ;; river has closed the window, and orrery has not yet removed it. No context is
  ;; entered and no tier shown for it.
  (loop for (place name hidden) in '((:base :b nil) (:base :b :context) (:base :f :floats)
                                     (:pins :p :pinned))
        do (let* ((wm (by-name-wm 1))
                  (cell (place-cell wm place))
                  (before (suppressed-names cell)))
             (case hidden
               ((nil))
               (:context (switch-to-context wm (trailing-context wm)))
               (t (setf (tier-shown-p hidden wm) nil)))
             (setf (orrery.wm::window-closed-p (called wm name)) t)
             (let ((context (current-context wm))
                   (keyboards (keyboards wm)))
               (is-refused-unchanged wm "has closed" #'focus-window (called wm name))
               (is (equal before (suppressed-names cell)) "~S" name)
               (is (equal keyboards (keyboards wm)) "~S" name)
               (is (eq context (current-context wm)) "~S" name)
               (unless (member hidden '(nil :context))
                 (is-false (tier-shown-p hidden wm) "~S" hidden))))))

(test raise-or-run-opens-a-minimised-window
  (let ((wm (by-name-wm 1)))
    (setf (window-app-id (called wm :b)) "app")
    (run-command wm #'raise-or-run "app" "false")
    (is (equal '(:b) (keyboards wm)))))

;;; The commands that minimise, restore and detach (SL-036 PHASE-09)

(test minimise-marks-what-the-selection-covers
  ;; the first seat's keyboard is on a throughout; the second's is where PLACE says
  (flet ((check (what place focus expected &key (selecting '()) left)
           (let* ((wm (seated-wm `(((:base :a)) ((:base :b) (,place ,focus)))
                                 :tree '(share-h () :a (share-v () :b :c :d))
                                 :floats '(:f) :pins '(:p) :pads '(:q)))
                  (seat (second (wm-seats wm))))
             (dolist (command selecting)
               (run-command-as wm seat command))
             (is (null (warnings-from (lambda () (run-command-as wm seat #'minimise))))
                 "~A: warned" what)
             (is (equal expected (proxy-form wm)) "~A" what)
             (is (equal left (loop for place in '(:base :pins :pad)
                                   append (suppressed-names (place-cell wm place))))
                 "~A: minimised" what)
             (is (eq :a (first (keyboards wm))) "~A: the other seat" what)
             (is-false (member (second (keyboards wm)) left) "~A: the keyboard" what))))
    (let ((tree '(share-h () :a (share-v () :b :c :d))))
      (check "a window" :base :c '(share-h () :a (share-v () :b (:minimised :c) :d))
             :left '(:c))
      (check "a container" :base :c '(share-h () :a (:minimised (share-v () :b :c :d)))
             :selecting (list #'select-parent) :left '(:b :c :d))
      (check "a run" :base :c '(share-h () :a (share-v () :b (:minimised :c) (:minimised :d)))
             :selecting (list #'start-span #'span-forward) :left '(:c :d))
      (check "each child of a container, one by one" :base :b
             '(share-h () :a (share-v () (:minimised :b) (:minimised :c) (:minimised :d)))
             :selecting (list #'start-span #'span-forward #'span-forward) :left '(:b :c :d))
      (check "a float" :base :f tree :left '(:f))
      (check "a pin" :pins :p tree :left '(:p))
      (check "a pad's window" :pad :q tree :left '(:q)))))

(test minimise-refuses-the-root
  (let ((wm (seated-wm '(((:base :a))) :tree '(share-h () :a :b))))
    (run-command wm #'select-parent)
    (let ((before (proxy-form wm)))
      (is-refused-unchanged wm "root" #'minimise)
      (is (equal before (proxy-form wm))))))

(test minimise-without-a-focused-window-does-nothing
  (let ((wm (seated-wm '(()) :tree '(share-h () :a :b))))
    (is (null (command-warnings wm #'minimise)))
    (is (equal '(share-h () :a :b) (proxy-form wm)))))

(test minimise-tier-minimises-the-layer-the-keyboard-is-in
  ;; OTHERS leaves the focused window open with the keyboard; ALL leaves neither.
  ;; No other layer changes.
  (loop for (place focus others all)
          in '((:base :b (:a :c) (:a :b :c))
               (:base :f (:g) (:f :g))
               (:pins :p (:o) (:o :p))
               (:pad :q (:r) (:q :r)))
        do (loop for (scope expected) in `((:others ,others) (:all ,all))
                 for wm = (seated-wm `(((,place ,focus)))
                                     :tree '(share-h () :a (share-v () :b :c))
                                     :floats '(:f :g) :pins '(:o :p) :pads '(:q :r))
                 do (is (null (command-warnings wm #'minimise-tier scope)))
                    (is (equal expected
                               (loop for each in '(:base :pins :pad)
                                     append (suppressed-names (place-cell wm each))))
                        "~S, ~S: minimised" focus scope)
                    (if (eq scope :others)
                        (is (equal (list focus) (keyboards wm)) "~S: the keyboard" focus)
                        (is-false (member (first (keyboards wm)) all)
                                  "~S: the keyboard stayed" focus)))))

(test minimise-tier-without-a-focused-window-does-nothing
  (dolist (scope '(:others :all))
    (let ((wm (seated-wm '(()) :tree '(share-h () :a :b))))
      (is (null (command-warnings wm #'minimise-tier scope)))
      (is (equal '(share-h () :a :b) (proxy-form wm))))))

(test restore-last-opens-each-minimised-window-in-turn
  ;; the latest used first, then d and e, never used; f floats in the hidden layer,
  ;; and the pad is hidden with its q
  (dolist (rule '(share-h overlay))
    (let* ((wm (seated-wm '(((:base :a :f :c :b)))
                          :tree `(,rule () :a :b (:minimised (share-v () :c :d :e)))
                          :floats '(:f) :pads '(:q)))
           (cell (presented-cell wm)))
      (minimise-in wm :base :a :b :c :d :e :f)
      (minimise-in wm :pad :q)
      (setf (tier-shown-p :floats wm) nil
            (tier-shown-p :pad wm) nil)
      (is (equal '(nil) (keyboards wm)) "fixture: nothing is open")
      (loop for (window left floats-p) in '((:b (:a :c :d :e :f)) (:c (:a :d :e :f))
                                            (:f (:a :d :e) t) (:a (:d :e) t) (:d (:e) t)
                                            (:e () t) (:e () t))
            do (is (null (command-warnings wm #'restore-last)))
               (is (equal (list window) (keyboards wm)) "~S: the keyboard" rule)
               (is (equal left (suppressed-names cell)) "~S, ~S" rule window)
               (is (eq floats-p (tier-shown-p :floats wm)) "~S, ~S: the floats" rule window))
      (is (equal '(:q) (suppressed-names (place-cell wm :pad)))))))

(defun shown-mix-wm ()
  "A WM whose base, pins and pad each have two windows minimised, one of each never
used: the others were used in the order p, a, q. The base's c is open."
  (let ((wm (seated-wm '(((:base :c) (:pins :p) (:base :a) (:pad :q)))
                       :pins '(:o :p) :pads '(:q :r))))
    (minimise-in wm :base :a :b)
    (minimise-in wm :pins :o :p)
    (minimise-in wm :pad :q :r)
    wm))

(defun restored-in-turn (wm count)
  "The names WM's keyboard is on after each of COUNT presses of RESTORE-LAST."
  (loop repeat count
        do (run-command wm #'restore-last)
        collect (first (keyboards wm))))

(test restore-last-takes-the-window-used-last-in-any-shown-layer
  ;; the never used last, those of the base before the pins' and the pad's
  (is (equal '(:q :a :p :b :o :r) (restored-in-turn (shown-mix-wm) 6))))

(test restore-last-passes-the-windows-of-hidden-pins-and-a-hidden-pad
  (loop for (hidden place left restored) in '((:pinned :pins (:o :p) (:q :a :b :r))
                                              (:pad :pad (:q :r) (:a :p :b :o)))
        for wm = (shown-mix-wm)
        do (setf (tier-shown-p hidden wm) nil)
           (is (equal restored (restored-in-turn wm 4)) "~S hidden" hidden)
           (run-command wm #'restore-last)
           (is (equal left (suppressed-names (place-cell wm place))) "~S: opened" hidden)
           (is-false (tier-shown-p hidden wm) "~S: shown" hidden)))

(test restore-last-undoes-minimising-a-whole-overlay
  (loop for (place key) in '((:pins :pins) (:pad :pads))
        for wm = (seated-wm `(((:base :a) (,place :o :p))) key '(:o :p))
        do (run-command wm #'minimise-tier :all)
           (is (equal '(:a) (keyboards wm)) "~S: fixture" place)
           (is (equal '(:p :o) (restored-in-turn wm 2)) "~S" place)))

(test restore-last-reads-the-history-of-the-seat-that-asks
  (let ((wm (seated-wm '(((:base :a :b :c)) ((:base :c :b :a))))))
    (minimise-in wm :base :a :b :c)
    (run-command-as wm (second (wm-seats wm)) #'restore-last)
    (is (equal '(:b :c) (suppressed-names (presented-cell wm))))
    (is (equal '(:a :a) (keyboards wm)) "each remembers the one open window")))

(test restore-last-without-a-seat-opens-nothing
  (let ((wm (seated-wm '() :floats '(:f))))
    (minimise-in wm :base :b :f)
    (setf (tier-shown-p :floats wm) nil)
    (run-command wm #'restore-last)
    (is (equal '(:b :f) (suppressed-names (presented-cell wm))))
    (is-false (tier-shown-p :floats wm))))

(test restore-last-keeps-the-mark-of-a-pad-that-shows-the-window
  ;; the pad, or the pins, covers b
  (loop for (place key) in '((:pad :pads) (:pins :pins))
        do (loop for (covered-p keyboard) in '((nil :b) (t :c))
                 for wm = (seated-wm `(((,place :b) (:base :a :b :c))) key '(:b))
                 do (minimise-in wm :base :a :b)
                    (when covered-p (minimise-in wm place :b))
                    (is (equal '(:c) (keyboards wm)) "fixture")
                    (run-command wm #'restore-last)
                    (is (equal '(:a) (suppressed-names (presented-cell wm))))
                    (is (equal (and covered-p '(:b)) (suppressed-names (place-cell wm place)))
                        "~S opened b too" place)
                    (is (equal (list keyboard) (keyboards wm)) "~S: the keyboard" place)
                    (run-command wm #'restore-last)
                    (is (equal '() (suppressed-names (presented-cell wm)))
                        "~S: the same window again" place))))

(test tiling-an-overlays-window-opens-its-minimised-occurrence-here
  ;; ISS-054: the context already holds b, minimised. The toggle's promise is to
  ;; tile and focus it, so that occurrence opens.
  (loop for (place key) in '((:pad :pads) (:pins :pins))
        do (let ((wm (seated-wm `(((:base :a :b) (,place :b))) key '(:b))))
             (minimise-in wm :base :b)
             (is (equal '(:b) (keyboards wm)) "~S: fixture" place)
             (run-command wm #'toggle-floating)
             (is (null (cell-holds-window-p (place-cell wm place) (called wm :b)))
                 "~S still holds b" place)
             (is (equal '() (suppressed-names (presented-cell wm))) "~S: b is open" place)
             (is (equal '(:b) (keyboards wm)) "~S: the keyboard" place))))

(defun minimised-mix-wm ()
  "A WM whose current context has b minimised, also in the pad, c and d in a
minimised container, and the float f minimised in the hidden layer; a has the focus."
  (let ((wm (seated-wm '(((:base :b :a)))
                       :tree '(share-h () :a :b (:minimised (share-v () :c :d)) :e)
                       :floats '(:f :g) :pads '(:b))))
    (minimise-in wm :base :b :f)
    (minimise-in wm :pad :b)
    (setf (tier-shown-p :floats wm) nil)
    wm))

(test detach-minimised-takes-every-minimised-window-out-of-the-current-context
  (let* ((wm (minimised-mix-wm))
         ;; the run selected, a and b, has no say
         (texts (progn (run-command wm #'start-span)
                       (run-command wm #'span-forward)
                       (command-warnings wm #'detach-minimised))))
    (is (equal '(share-h () :a :e) (proxy-form wm)))
    (is (equal '(:a :e :g) (mapcar #'window-proxy (cell-windows (presented-cell wm)))))
    (is (equal '(:c :d :f) (mapcar #'window-proxy (orphans wm))))
    (is (equal '(1 t) (list (length texts) (and (search "3 windows" (first texts)) t)))
        "not one detach: ~S" texts)
    (is (equal '(:b) (suppressed-names (place-cell wm :pad))) "the pad's b")
    (is (equal '(:a) (keyboards wm)))
    (is-false (tier-shown-p :floats wm))
    (is (null (command-warnings wm #'detach-minimised)) "nothing minimised")))

(test detach-minimised-leaves-the-pins-and-the-pad
  (let ((wm (shown-mix-wm)))
    (command-warnings wm #'detach-minimised)
    (is (equal '(() (:o :p) (:q :r))
               (loop for place in '(:base :pins :pad)
                     collect (suppressed-names (place-cell wm place)))))
    (is (equal '(:a :b) (mapcar #'window-proxy (orphans wm))))))

(test detach-minimised-passes-a-window-that-just-closed
  (let ((wm (minimised-mix-wm)))
    (setf (orrery.wm::window-closed-p (called wm :c)) t)
    (command-warnings wm #'detach-minimised)
    (is (equal '(:c) (suppressed-names (presented-cell wm))))
    (is (equal '(:d :f) (mapcar #'window-proxy (orphans wm))))))

(test floating-a-run-leaves-its-minimised-members-in-the-tiles
  (let* ((*style* (bare-float-style))
         (wm (seated-wm '(((:base :b)))
                        :tree '(share-h () :a (share-v () :b (:minimised :c)
                                                (:minimised (tabbed () :d :e)) :f))))
         (cell (presented-cell wm)))
    (dotimes (i 3) (run-command wm #'span-forward))
    (run-command wm #'toggle-floating)
    (is (equal '(share-h () :a (share-v () (:minimised :c) (:minimised (tabbed () :d :e))))
               (proxy-form wm)))
    (is (equal '(:b :f) (mapcar #'window-proxy (floating-windows (cell-floating cell)))))
    (is-false (run-command wm #'toggle-floating-in-cell wm (wm-seat wm)
                           (list (called wm :c)) (cell-of wm))
              "nothing open to float")))

(test a-minimised-window-is-not-sent-to-an-overlay
  ;; it does not float while it is minimised, and an overlay draws no tiles
  (let ((wm (seated-wm '(((:base :a))))))
    (minimise-in wm :base :b)
    (let ((before (proxy-form wm)))
      (is-refused-unchanged wm "could not be floated" #'pin-window (called wm :b))
      (is (equal before (proxy-form wm))))))

;;; Reach (SL-041 PHASE-06)

(defmacro with-reach-style (&body body)
  "Run BODY under a bare style with bars 20 high, so a minimised window is a bar."
  `(with-saved-style
     (setf *style* (test-style :bar-height 20))
     ,@body))

(test reach-commands-declare-the-reach-keymap
  "Each reach command declares *REACH-KEYMAP*, the mode it enters (DEC-061)."
  (dolist (command '(reach-left reach-right reach-up reach-down))
    (is (eq '*reach-keymap* (entered-keymap command))
        "~S enters ~S, not *REACH-KEYMAP*" command (entered-keymap command))))

(test reach-keymap-releases-on-super-or-alt
  "The shipped reach keymap exits on release of both Super and Alt; mode options
only, so the perturbation run keeps it."
  (is (eq :release (keymap-exit *reach-keymap*))
      "the reach keymap exits on ~S, not on release" (keymap-exit *reach-keymap*))
  (is (= (logior *super* *alt*) (keymap-held *reach-keymap*))
      "the reach keymap holds ~D, not Super and Alt" (keymap-held *reach-keymap*))
  (is-true (keymap-cancel-p *reach-keymap*) "the reach keymap takes no cancel keys"))

(test a-fast-reach-tap-commits-one-step
  "Super and Alt known and already up: one reach onto a minimised window's bar
commits at once, restoring and focusing it and storing it first."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b)))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (b (called wm :b)))
        (minimise-in wm :base :b)
        (setf (seat-known seat) (logior *super* *alt*)
              (seat-modifiers seat) 0)
        (run-command-as wm seat #'reach-right)
        (is (eq '*root-keymap* (seat-keymap seat))
            "the fast tap left a mode up")
        (is (null (seat-pending seat))
            "the fast tap left a gesture pending")
        (is (equal '(:b) (keyboards wm))
            "the fast tap did not focus the stop")
        (is (equal (occurrence base b) (first (seat-stored-history seat)))
            "the fast tap did not store the stop first")
        (is (equal '(nil) (marks-in-cells wm b :minimised))
            "the fast tap did not restore the stop")))))

(test a-reach-with-no-stop-enters-no-mode
  "A reach with no stop on that side does nothing: no mode, no gesture, no
history write."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :a :b))) :tree '(share-h () :a :b)))
             (seat (wm-seat wm))
             (stored (seat-stored-history seat)))
        (is (equal '(:b) (keyboards wm)) "fixture: b is not focused")
        (run-command-as wm seat #'reach-right)
        (is (eq '*root-keymap* (seat-keymap seat))
            "a reach with no stop entered a mode")
        (is (null (seat-pending seat))
            "a reach with no stop started a gesture")
        (is (equal stored (seat-stored-history seat))
            "a reach with no stop wrote the history")))))

(test a-reach-starts-a-pending-step
  "With modifiers held, a reach starts a pending step on the stop and enters
*REACH-KEYMAP*, storing nothing yet."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b)))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (b (called wm :b))
             (stored (seat-stored-history seat)))
        (setf (seat-known seat) (logior *super* *alt*)
              (seat-modifiers seat) (logior *super* *alt*))
        (run-command-as wm seat #'reach-right)
        (is (eq '*reach-keymap* (seat-keymap seat))
            "reach did not enter *REACH-KEYMAP*")
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "reach did not start a pending step")
          (when (pending-step-p step)
            (is (eq b (pending-step-subject step))
                "the step's subject is not the stop b")
            (is (eq base (pending-step-cell step))
                "the step is not in the base cell")))
        (is (equal (occurrence base b) (pending-candidate seat wm))
            "the stop b is not the pending candidate")
        (is (eq stored (seat-stored-history seat))
            "starting the step stored the history")))))

(test a-second-reach-key-moves-the-step
  "A reach key in a pending step moves it to the next stop without entering the
reach mode again."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :c :b :a))) :tree '(share-h () :a :b :c)))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (b (called wm :b))
             (c (called wm :c))
             (stored (seat-stored-history seat)))
        (start-stepping seat base b)
        (run-command-as wm seat #'reach-right)
        (is (eq '*test-release-keymap* (seat-keymap seat))
            "moving the step re-entered a mode")
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "the step is no longer pending")
          (when (pending-step-p step)
            (is (eq c (pending-step-subject step))
                "the step moved to ~S, not to c" (pending-step-subject step))))
        (is (equal (occurrence base c) (pending-candidate seat wm))
            "c is not the pending candidate")
        (is (eq stored (seat-stored-history seat))
            "moving the step stored the history")))))

(test a-reach-key-in-an-unresolved-step-starts-afresh
  "A reach key in an unresolved step steps from the focused window and stores
the new step without entering a mode; release commits the new stop."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :c :b :a))) :tree '(share-h () :a :b :c)))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (b (called wm :b))
             (c (called wm :c)))
        (start-stepping seat base b)
        (is (eq b (let ((candidate (pending-candidate seat wm)))
                    (and candidate (occurrence-window candidate))))
            "fixture: b is not the pending candidate")
        (setf (window-closed-p b) t)
        (reap-sent wm)
        (is (null (pending-candidate seat wm))
            "fixture: the closed window still resolves")
        (is (pending-step-p (seat-pending seat))
            "fixture: closing b ended the step")
        (is (equal '(:a) (keyboards wm))
            "fixture: the focus did not fall back to a")
        (run-command-as wm seat #'reach-right)
        (is (eq '*test-release-keymap* (seat-keymap seat))
            "a reach key in an unresolved step re-entered a mode")
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "the step is no longer pending")
          (when (pending-step-p step)
            (is (eq c (pending-step-subject step))
                "the unresolved step did not start afresh from the focused window")))
        (is (equal (occurrence base c) (pending-candidate seat wm))
            "c is not the pending candidate after the fresh step")
        (let ((*wm* wm)) (leave-mode seat :commit t))
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq c window) "release did not commit c")
          (is (eq base cell) "release did not commit c in the base"))
        (is (equal (occurrence base c) (first (seat-stored-history seat)))
            "release did not store c first")))))

(test a-second-seats-reach-leaves-the-primary-plan
  "Only the primary seat is previewed: a second seat's reach and release leaves
the primary seat's history and fresh plan as they were."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :b :a)) ((:base :b :a)))
                            :tree '(share-h () :a :b)))
             (primary (first (wm-seats wm)))
             (second (second (wm-seats wm)))
             (base (presented-cell wm))
             (b (called wm :b))
             (history (seat-stored-history primary))
             (plan (plan-literal (fresh-plan wm base))))
        (run-command-as wm second #'reach-right)
        (is (eq '*reach-keymap* (seat-keymap second))
            "the second seat did not enter *REACH-KEYMAP*")
        (let ((step (seat-pending second)))
          (is (pending-step-p step) "the second seat did not start a pending step")
          (when (pending-step-p step)
            (is (eq b (pending-step-subject step))
                "the second seat's step is not on b")))
        (is (equal (occurrence base b) (pending-candidate second wm))
            "b is not the second seat's pending candidate")
        (is (eq history (seat-stored-history primary))
            "the second seat's reach wrote the primary seat's history")
        (is (equalp plan (plan-literal (fresh-plan wm base)))
            "the second seat's reach changed the primary seat's fresh plan")
        (let ((*wm* wm)) (leave-mode second :commit t))
        (multiple-value-bind (window cell) (keyboard-focus second wm)
          (is (eq b window) "the second seat did not commit the stop")
          (is (eq base cell) "the second seat did not commit the stop in the base"))
        (is (eq history (seat-stored-history primary))
            "the second seat's release wrote the primary seat's history")
        (is (equalp plan (plan-literal (fresh-plan wm base)))
            "the second seat's release changed the primary seat's fresh plan")))))

(test stepping-past-a-minimised-window-leaves-it-minimised
  "Stepping past a minimised bar to a further stop keeps the passed window
minimised and focuses the landed one."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b :c)))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (b (called wm :b))
             (c (called wm :c)))
        (minimise-in wm :base :b)
        (run-command-as wm seat #'reach-right)
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "the first reach did not start a step")
          (when (pending-step-p step)
            (is (eq b (pending-step-subject step))
                "the first reach did not stop on the minimised bar b")))
        (run-command-as wm seat #'reach-right)
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "the second reach left no step pending")
          (when (pending-step-p step)
            (is (eq c (pending-step-subject step))
                "the second reach did not step past b to c")))
        (let ((*wm* wm)) (leave-mode seat :commit t))
        (is (equal '(:b) (suppressed-names base))
            "the passed window b is no longer minimised")
        (is (equal '(:c) (keyboards wm))
            "the landed window c is not focused")
        (is (equal (occurrence base c) (first (seat-stored-history seat)))
            "the landed window c is not stored first")))))

(test a-reach-step-measures-without-the-preview
  ;; b is a minimised bar at the top of the left column, (0 0 400 20), centre
  ;; y 10. Its preview restores it to (0 0 400 450), centre y 225. In the right
  ;; column c is (400 0 400 200), d (400 200 400 200), e (400 400 400 200):
  ;; from the bar's centre y 10, c (centre y 100) is nearest; from the
  ;; previewed placement's centre y 225, d (centre y 300) would be nearer.
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :x :b)))
                            :tree '(share-h () (share-v () (:b 3) :x)
                                            (share-v () :c :d :e))))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (b (called wm :b))
             (c (called wm :c)))
        (minimise-in wm :base :b)
        (start-stepping seat base b)
        (is (placement-visible-p (plan-placement (fresh-plan wm base) b))
            "fixture: the minimised subject is not previewed restored")
        (is (equal (occurrence base b) (pending-candidate seat wm))
            "fixture: b does not resolve as the pending candidate")
        (run-command-as wm seat #'reach-right)
        (let ((step (seat-pending seat)))
          (is (pending-step-p step)
              "the reach left no step pending")
          (when (pending-step-p step)
            (is (eq c (pending-step-subject step))
                "the next stop was not c, the stop reached from the bar without the preview")))
        (let ((*wm* wm)) (leave-mode seat :commit t))
        (is (equal (occurrence base c) (first (seat-stored-history seat)))
            "release did not commit c, the stop reached from the bar")))))

(test a-held-reach-walks-the-tabs-of-a-folded-group
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (seated-wm '(((:base :b :c :a)))
                            :tree '(share-h () (tabbed () :b :c) :a)))
             (seat (wm-seat wm)))
        (minimise-in wm :base :b :c)
        (flet ((shown (command)
                 (run-command-as wm seat command)
                 (let ((plan (fresh-plan wm (presented-cell wm))))
                   (remove-if-not (lambda (name)
                                    (placement-visible-p
                                     (plan-placement plan (called wm name))))
                                  '(:b :c)))))
          (is (equal '(:c) (shown #'reach-left)))
          (is (equal '(:b) (shown #'reach-left)))
          (is (equal '(:c) (shown #'reach-right)))
          (is (equal '(:b) (shown #'reach-left))))
        (let ((*wm* wm)) (leave-mode seat :commit t))
        (is (equal '(:b) (keyboards wm)))
        (is (equal '(:c) (suppressed-names (presented-cell wm))))))))

(test a-cancelled-reach-commits-nothing
  "Escape, a click, a context switch and a display change each discard a reach
step onto a minimised window: focus, stored history and marks unchanged."
  (with-test-switcher ()
    (with-reach-style
      (flet ((cancelled-reach-wm (&key other-context)
               (let* ((wm (seated-wm '(((:base :b :a)))
                                     :tree '(share-h () :a :b)
                                     :pads '(:b)))
                      (seat (wm-seat wm))
                      (base (presented-cell wm))
                      (a (called wm :a))
                      (b (called wm :b)))
                 (when other-context
                   ;; Another context holds a, focused last, so switching to it
                   ;; leaves the keyboard focus and the stored history as they
                   ;; were: a switch that commits nothing is still visible.
                   (let* ((cell (make-cell :tree (tree-of (list 'share-h nil a))
                                           :minter (wm-minter wm)))
                          (context (add-context wm cell)))
                     (name-context wm context "other")
                     (focus-in-order seat cell (list a))))
                 (setf (tier-shown-p :pad wm) nil)
                 (minimise-in wm :base :b)
                 (let ((stored (seat-stored-history seat))
                       (keyboards (keyboards wm)))
                   (run-command-as wm seat #'reach-right)
                   (let ((pending (seat-pending seat)))
                     (is (pending-step-p pending)
                         "the reach did not start a step on the minimised bar")
                     (when (pending-step-p pending)
                       (is (eq b (pending-step-subject pending))
                           "the reach did not start the step on the minimised bar b")))
                   (values wm seat base a b stored keyboards))))
             (check-cancelled (label wm seat base stored keyboards)
               (is (eq '*root-keymap* (seat-keymap seat))
                   "~A: the seat is not at root" label)
               (is (null (seat-pending seat))
                   "~A: a gesture is still pending" label)
               (is (equal keyboards (keyboards wm))
                   "~A: the focus changed" label)
               (is (equal stored (seat-stored-history seat))
                   "~A: the stored history changed" label)
               (is (equal '(:b) (suppressed-names base))
                   "~A: the minimised window is not still minimised" label)))
        (multiple-value-bind (wm seat base a b stored keyboards)
            (cancelled-reach-wm)
          (declare (ignore a b))
          (end-gesture seat)
          (check-cancelled "Escape" wm seat base stored keyboards))
        (multiple-value-bind (wm seat base a b stored keyboards)
            (cancelled-reach-wm)
          (declare (ignore b))
          (run-command wm #'click-focus seat a)
          (check-cancelled "a click" wm seat base stored keyboards))
        (multiple-value-bind (wm seat base a b stored keyboards)
            (cancelled-reach-wm :other-context t)
          (declare (ignore a b))
          (switch-to-context wm (find-context wm "other"))
          (check-cancelled "a context switch" wm seat base stored keyboards))
        (multiple-value-bind (wm seat base a b stored keyboards)
            (cancelled-reach-wm)
          (declare (ignore a b))
          (setf (tier-shown-p :pad wm) t)
          (check-cancelled "a display change" wm seat base stored keyboards))))))

(defun camera-strip-wm ()
  "A WM whose cell is the camera strip, focused on a. The area (0 0 100 100)
has no padding, so the view is 0..100; a style with inner gap 20 and no rings
insets each window 10 from its column; run-h at :width 3/5 and :margin 0 makes
60px columns, after the 30px child x (width 3/10), so a's window is 40..80, b's
is 100..140 and c's is 160..200."
  (let* ((by-name (windows-by-name 'x 'a 'b 'c))
         (tree (tree-of (sublis by-name
                                '(run-h (:width 3/5 :margin 0)
                                        (x 1 3/10) a b c))))
         (wm (make-test-wm :tree tree
                           :focus (list (cdr (assoc 'a by-name)))
                           :area '(0 0 100 100))))
    (apply #'register-windows wm (mapcar #'cdr by-name))
    wm))

(test a-cancelled-reach-keeps-the-preview-camera
  "Previewing the reach candidate B scrolls the strip to it; cancelling keeps
that camera and leaves A focused."
  (with-test-switcher ()
    (with-saved-style
      (setf *style* (test-style :inner-gap 20))
      (let* ((wm (camera-strip-wm))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (a (window-in wm 'a))
             (b (window-in wm 'b)))
        (setf (seat-known seat) (logior *super* *alt*)
              (seat-modifiers seat) (logior *super* *alt*))
        (arranged wm)
        (is (equalp (camera-at 0) (cell-camera base))
            "fixture: the camera starts at ~A, not 0" (camera-slide (cell-camera base)))
        (run-command-as wm seat #'reach-right)
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "reach did not start a step")
          (when (pending-step-p step)
            (is (eq b (pending-step-subject step))
                "the reach did not start the step on b")))
        (arranged wm)
        (is (equalp (camera-at 40) (cell-camera base))
            "the preview of b left the camera at ~A, not 40"
            (camera-slide (cell-camera base)))
        (is (equalp (camera-at 40) (plan-camera (fresh-plan wm base nil)))
            "the preview-free plan does not start from the stored camera: ~A"
            (camera-slide (plan-camera (fresh-plan wm base nil))))
        (end-gesture seat)
        (arranged wm)
        (is (equalp (camera-at 40) (cell-camera base))
            "cancelling the reach moved the camera to ~A, not 40"
            (camera-slide (cell-camera base)))
        (is (eq a (primary-focus wm))
            "cancelling the reach did not leave a focused")))))

(test a-cancelled-reach-brings-the-focus-back-into-view
  ;; Stepping right from a to b and again to c previews c at 160..200, whose
  ;; camera at 100 leaves a (40..80) wholly left of the view 0..100. Cancelling
  ;; returns the camera to 40, showing a at 0..40.
  (with-test-switcher ()
    (with-saved-style
      (setf *style* (test-style :inner-gap 20))
      (let* ((wm (camera-strip-wm))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (a (window-in wm 'a)))
        (setf (seat-known seat) (logior *super* *alt*)
              (seat-modifiers seat) (logior *super* *alt*))
        (run-command-as wm seat #'reach-right)
        (run-command-as wm seat #'reach-right)
        (arranged wm)
        (is (equalp (camera-at 100) (cell-camera base))
            "fixture: the preview of c left the camera at ~A, not 100"
            (camera-slide (cell-camera base)))
        (end-gesture seat)
        (arranged wm)
        (let* ((plan (fresh-plan wm base))
               (rect (placement-rect (plan-placement plan a)))
               (viewport (padded-area (plan-area plan) (plan-style plan))))
          (is (equalp (camera-at 40) (cell-camera base))
              "cancelling the reach left the camera at ~A, not 40"
              (camera-slide (cell-camera base)))
          (is (<= (rect-x viewport) (rect-x rect))
              "the focused window is left of the viewport")
          (is (<= (+ (rect-x rect) (rect-width rect))
                  (+ (rect-x viewport) (rect-width viewport)))
              "the focused window hangs over the viewport's right edge"))))))

(test a-reach-pool-reads-the-stored-history
  "A reach pool reads the stored history, not a pending step's preview. With
k1 focused in K (stored), K's tab stands for k1, so reaching up from a pending
step on k2 offers K; with the preview's raised k2 it would stand for k2, the
origin window, and be left out, landing on t2."
  (with-test-switcher ()
    (with-reach-style
      ;; Window proxies are one letter: :l is k2 (left), :r is k1 (right) and
      ;; :t is t2; K is the share-h container holding :l and :r.
      (let* ((wm (seated-wm '(((:base :l :r)))
                            :tree '(tabbed () (share-h () :l :r) :t)))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (k (second (tree-containers (cell-tree base))))
             (k-id (container-id k))
             (k2 (called wm :l))
             (t2 (called wm :t)))
        (start-stepping seat base k2)
        (run-command-as wm seat #'reach-up)
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "the reach left no step pending")
          (when (pending-step-p step)
            (is (equal k-id (pending-step-subject step))
                "the step's subject is ~S, not K's id ~S (t2 is ~S)"
                (pending-step-subject step) k-id t2)
            (is (eq base (pending-step-cell step))
                "the new step is not in the base")
            (is (eq k (find-container (cell-tree base)
                                      (pending-step-subject step)))
                "the step's subject id does not name K in the cell's tree")))))))

(test a-reach-step-stays-in-its-own-cell
  "A step resolved in the pinned cell while the keyboard is in the base keeps
the new step in the pinned cell, the step's own, not the keyboard's."
  (with-test-switcher ()
    (with-reach-style
      (let* ((wm (pinned-base-wm
                  :form '(share-h () a)
                  :pins (list (list 'p '(0 0 1/2 1/2))
                              (list 'q '(1/2 0 1/2 1/2)))
                  :pinned-focus nil))
             (seat (wm-seat wm))
             (base (presented-cell wm))
             (pins (pinned-cell wm))
             (a (window-in wm 'a))
             (p (pinned-window-in wm 'p))
             (q (pinned-window-in wm 'q)))
        (minimise-in wm :pins 'p)
        (start-stepping seat pins p)
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "fixture: the base a does not have the keyboard")
          (is (eq base cell) "fixture: the keyboard is not in the base"))
        (is (equal (occurrence pins p) (pending-candidate seat wm))
            "fixture: the minimised pin p does not resolve as the step's candidate")
        (run-command-as wm seat #'reach-right)
        (let ((step (seat-pending seat)))
          (is (pending-step-p step) "the reach left no step pending")
          (when (pending-step-p step)
            (is (eq q (pending-step-subject step))
                "the step moved to ~S, not to q" (pending-step-subject step))
            (is (eq pins (pending-step-cell step))
                "the new step is in ~S, not the pinned cell"
                (pending-step-cell step))))))))

;;; Context attributes (SL-048 PHASE-03): the native setter and reader

(defun context-attribute-write (wm designator patch)
  "(values RETURNED WARNINGS) of calling SET-CONTEXT-ATTRIBUTES natively on
DESIGNATOR with PATCH: what it returned and the text of each refusal it warned."
  (multiple-value-bind (warnings returned)
      (command-warnings wm #'set-context-attributes designator patch)
    (values returned warnings)))

(test native-context-attributes-merge-and-refuse
  ;; rejects: a write that replaces the record, a deletion that keeps the key, a
  ;; no-op that stores a copy or answers NIL, and a refusal that stores
  (let* ((wm (attribute-wm))
         (web (find-context wm "web")))
    (flet ((put (patch) (context-attribute-write wm web patch))
           (record () (context-extension-record web)))
      (is (eq t (put (list (cons "role" "a") (list "tags" "x" "y")))))
      (is (equal '(("role" . "a") ("tags" "x" "y")) (record)))
      (is (eq t (put (list (cons "role" "b") (cons "zone" "left")))))
      (is (equal '(("role" . "b") ("tags" "x" "y") ("zone" . "left")) (record)))
      (is (eq t (put (list (cons "tags" nil)))))
      (is (equal '(("role" . "b") ("zone" . "left")) (record)) "the key was not deleted")
      (let ((before (record)))
        (is (eq t (put nil)) "an empty patch is not a success")
        (is (eq t (put (list (cons "role" "b") (cons "gone" nil)))))
        (is (eq before (record)) "a no-op patch stored a new record"))
      (multiple-value-bind (returned warnings)
          (context-attribute-write
           wm web (parse-attributes "{\"role\":\"wire\",\"zone\":null}"))
        (is (eq t returned) "the wire payload was refused: ~S" warnings)
        (is (equal '(("role" . "wire")) (record)))))
    (let ((before (context-extension-record web))
          (too-many (loop for n below 33 collect (cons (format nil "k~2,'0D" n) "v"))))
      (dolist (bad (list (list* (cons "a" "1") "tail")
                         (list (cons "bad key" "1"))
                         (list (cons "" "1"))
                         (list (cons "a" "1") (cons "a" "2"))
                         too-many))
        (multiple-value-bind (returned warnings)
            (context-attribute-write wm web bad)
          (is (null returned) "~S was accepted" bad)
          (is (= 1 (length warnings)) "~S: ~S" bad warnings)
          (is (eq before (context-extension-record web))
              "~S changed the record" bad))))
    (let ((pinned (pinned-context wm)))
      (is (eq t (context-attribute-write
                 wm pinned (attribute-pairs-of-octets "a" 16 5000))))
      (let ((before (context-extension-record pinned)))
        (multiple-value-bind (returned warnings)
            (context-attribute-write wm pinned (attribute-pairs-of-octets "b" 16 5000))
          (is (null returned) "a merged record over 8192 bytes was accepted")
          (is (= 1 (length warnings)) "~S" warnings)
          (is (eq before (context-extension-record pinned))
              "the oversized merge changed the record"))))))

(test context-attribute-reader-and-setter-own-data
  ;; rejects: a setter that stores the caller's conses or strings, and a reader
  ;; that hands out the slot itself; every designator and every role
  (let* ((wm (attribute-wm))
         (pad (let ((*wm* wm)) (ensure-pad "term")))
         (designators (list (cons "an object" (current-context wm))
                            (cons "a name" "web")
                            (cons "a position" 1)
                            (cons "the pinned context" (pinned-context wm))
                            (cons "a pad" pad))))
    (is-true pad)
    (loop for (description . designator) in designators
          for context = (find-context wm designator)
          for key = (copy-seq "role")
          for value = (copy-seq "editor")
          for list-value = (list (copy-seq "x") (copy-seq "y"))
          for patch = (list (cons key value) (cons (copy-seq "tags") list-value))
          do (is (eq t (context-attribute-write wm designator patch))
                 "~A: the write failed" description)
             (let* ((snapshot (state-snapshot wm))
                    (facts (find (context-id context) (snapshot-contexts snapshot)
                                 :key #'live-context-id :test #'equal))
                    (expected '(("role" . "editor") ("tags" "x" "y"))))
               (setf (char key 0) #\Z
                     (char value 0) #\Z
                     (char (first list-value) 0) #\Z
                     (car patch) (cons "other" "thing")
                     (second list-value) "changed")
               (is (equal expected (context-extension-record context))
                   "~A: the caller's patch reached the slot" description)
               (let ((read (run-command wm #'context-attributes designator)))
                 (is (equal expected read) "~A: the reader answered ~S" description read)
                 (is (not (eq read (context-extension-record context)))
                     "~A: the reader answered the slot" description)
                 (setf (char (car (first read)) 0) #\Z
                       (char (cdr (first read)) 0) #\Z
                       (char (second (second read)) 0) #\Z
                       (car (first read)) "other")
                 (setf (rest read) nil))
               (is (equal expected (context-extension-record context))
                   "~A: the reader's result reached the slot" description)
               (is (equal expected (live-context-attributes facts))
                   "~A: a snapshot taken before shared the caller's data" description)))))

(test stale-context-attribute-designator-refuses
  ;; rejects: a setter that creates the context a name or position names, and a
  ;; stale object that is written to or read as if live
  (let* ((wm (attribute-wm))
         (web (find-context wm "web"))
         (patch (list (cons "role" "a"))))
    (run-command wm #'close-context web)
    (is (not (member web (context-sequence wm))) "fixture: the context is still there")
    (let ((count (length (context-sequence wm))))
      (dolist (designator (list web "nowhere" 99))
        (multiple-value-bind (returned warnings)
            (context-attribute-write wm designator patch)
          (is (null returned) "~S was written" designator)
          (is (= 1 (length warnings)) "~S: ~S" designator warnings))
        (multiple-value-bind (warnings read)
            (warnings-from (lambda () (run-command wm #'context-attributes designator)))
          (is (null read) "~S was read: ~S" designator read)
          (is (= 1 (length warnings)) "~S: ~S" designator warnings))
        (is (= count (length (context-sequence wm)))
            "~S created a context" designator))
      (is (null (context-extension-record web)) "the stale context was written"))))

(test context-operations-off-thread-name-call-in-wm
  ;; rejects: a context reader or writer that touches WM state from another
  ;; thread, and a refusal that does not say how to reach the WM
  (let* ((wm (attribute-wm))
         (context (current-context wm)))
    (wm-on-another-thread wm)
    (let ((*wm* wm))
      (loop for (name . call)
              in (list (cons "trailing-context" (lambda () (trailing-context wm)))
                       (cons "sequence-context-p"
                             (lambda () (sequence-context-p wm context)))
                       (cons "contexts" #'contexts)
                       (cons "context-attributes"
                             (lambda () (context-attributes context)))
                       (cons "set-context-attributes"
                             (lambda ()
                               (set-context-attributes context '(("a" . "1"))))))
            for text = (error-text call)
            do (is (and text (search "call-in-wm" text))
                   "~A off the WM thread signalled ~S" name text)))
    (is (null (context-extension-record context)) "the setter wrote off the thread")))

;;; A window argument by attribute (SL-052 PHASE-02): the shipped window type's
;;; resolver, WINDOW-RESOLVER, and the helper it calls

(defun ids-of (windows)
  (mapcar #'window-id windows))

(test a-designator-resolves-to-the-one-window-it-names
  ;; rejects: the focused window or the first of the list taken whatever the
  ;; designator says, and an orphan passed over
  (let ((wm (tagged-wm)))
    (loop for (text id) in '(("project=acme" "b") ("target=2" "c")
                             ("project=lost" "o") ("@d" "d"))
          do (let ((outcome (window-argument wm text)))
               (is (eq :done (first outcome)) "~S: ~S" text outcome)
               (is (equal id (window-id (second outcome))) "~S" text)))
    (let ((window (window-by-id wm "c")))
      (is (eq window (second (window-argument wm window)))
          "a window object did not pass through"))))

(test a-designator-that-names-none-or-several-is-refused
  ;; rejects: a fall back to focus, the first of several, and a closed or an
  ;; unadopted window matched
  (let ((wm (tagged-wm)))
    (loop for (text refusal)
            in '(("project=orrery" "orrery: 2 windows have project=orrery.")
                 ("project=nope" "orrery: no window has project=nope.")
                 ("project=gone" "orrery: no window has project=gone.")
                 ("project=new" "orrery: no window has project=new.")
                 ("@zz" "orrery: no window has id zz."))
          do (is (equal (list :refused (list refusal)) (window-argument wm text))
                 "~S: ~S" text (window-argument wm text)))))

;;; A window argument by process (IMP-244)

(defun wm-of-processes (&rest pids)
  "TAGGED-WM, its windows given PIDS, a plist of window id to pid."
  (let ((wm (tagged-wm)))
    (loop for (id pid) on pids by #'cddr
          do (setf (orrery.wm::window-pid
                    (find id (wm-windows wm) :key #'window-id :test #'equal))
                   pid))
    wm))

(test windows-of-process-are-those-of-its-nearest-ancestor-that-has-any
  ;; rejects: a farther ancestor's window taken with or before the nearest
  ;; one's (a terminal started from a terminal), a closed or an unadopted
  ;; window matched, and only the first of several windows on one pid
  (let ((wm (wm-of-processes "a" 100 "b" 200 "c" 300 "d" 300 "z" 400 "n" 500))
        (parents (parent-table '(10 . 200) '(200 . 100) '(100 . 1)
                               '(20 . 300) '(30 . 400) '(400 . 100)
                               '(40 . 500))))
    (flet ((found (pid)
             (ids-of (windows-of-process pid parents :wm wm))))
      (is (equal '("b") (found 10)))
      (is (equal '("a") (found 100)))
      (is (equal '("c" "d") (found 20)))
      (is (equal '("a") (found 30)))
      (is (null (found 40)))
      (is (null (found 99))))))

(test windows-of-process-off-the-wm-thread-names-call-in-wm
  (let ((wm (wm-on-another-thread (tagged-wm))))
    (let ((text (error-text #'windows-of-process 1 (parent-table) :wm wm)))
      (is (and text (search "call-in-wm" text)) "~S" text))))

(test a-process-designator-resolves-to-the-window-the-process-is-in
  ;; the process table is the host's: this process, and its parent
  (let* ((self (sb-unix:unix-getpid))
         (parent (proc-parent self)))
    (let ((wm (wm-of-processes "a" parent "b" self)))
      (is (equal "b" (window-id (second (window-argument
                                         wm (format nil "process=~D" self))))))
      (is (equal "a" (window-id (second (window-argument
                                         wm (format nil "process=~D" parent)))))))
    (let ((wm (wm-of-processes "a" parent)))
      (is (equal "a" (window-id (second (window-argument
                                         wm (format nil "process=~D" self)))))
          "the window of an ancestor was not found"))))

(test a-process-designator-that-names-none-or-several-is-refused
  (let* ((self (sb-unix:unix-getpid))
         (text (format nil "process=~D" self)))
    (loop for (wm refusal)
            in (list (list (tagged-wm) "orrery: no window has process ~D.")
                     (list (wm-of-processes "c" self "d" self)
                           "orrery: 2 windows have process ~D."))
          do (is (equal (list :refused (list (format nil refusal self)))
                        (window-argument wm text))
                 "~S" (window-argument wm text)))))

(test windows-with-attribute-answers-the-matches-in-wm-order
  ;; rejects: the tree's order, a closed or unadopted window, an array matched
  ;; as a whole and a value that a designator could not carry
  (let ((wm (tagged-wm)))
    (flet ((found (key value &rest keys)
             (ids-of (apply #'windows-with-attribute key value :wm wm keys))))
      (is (equal '("c" "d") (found "project" "orrery")))
      (is (equal '("o") (found "project" "lost")))
      (is (equal '("c") (found "target" "1")))
      (is (equal '("c") (found "note" (tab-joined "x" "y"))))
      (is (null (found "project" "gone")))
      (is (null (found "project" "new")))
      (is (equal '("c" "d")
                 (found "project" "orr" :test #'uiop:string-prefix-p)))
      (let ((*wm* wm))
        (is (equal '("b") (ids-of (windows-with-attribute "project" "acme"))))))))

(test windows-with-attribute-off-the-wm-thread-names-call-in-wm
  (let ((wm (wm-on-another-thread (tagged-wm))))
    (let ((text (error-text #'windows-with-attribute "project" "acme" :wm wm)))
      (is (and text (search "call-in-wm" text)) "~S" text))))

;;; Classifications in the queries (SL-056)

(defun object-alist (object)
  "OBJECT, a decoded JSON object, as an alist sorted by name."
  (sort (alexandria:hash-table-alist object) #'string< :key #'car))

(defun classification-maps (item)
  "The classifications and sources of ITEM, a decoded window item, as alists."
  (list (object-alist (item-field item "classifications"))
        (object-alist (item-field item "classification_sources"))))

(test a-window-item-serves-its-classifications-and-sources
  (with-classifying-manage
    (define-toy-state)
    (defclassifier toy-plain (window)
      "A value with no source."
      (and (window-attribute window "k") "yes"))
    (let* ((a (query-window "a"))
           (b (query-window "b"))
           (o (query-window "o"))
           (wm (classifying-wm (list a b o) a b)))
      (write-k a "blocked")
      (write-k o "busy")
      (manage-sent wm)
      (flet ((maps (query id)
               (classification-maps
                (find id (served-items wm query)
                      :key (lambda (item) (item-field item "id"))
                      :test #'string=))))
        (is (equal '((("toy-plain" . "yes") ("toy-state" . "blocked"))
                     (("toy-state" . "k")))
                   (maps "windows" "a")))
        (is (equal '(() ()) (maps "windows" "b")))
        (is (equal '((("toy-plain" . "yes") ("toy-state" . "busy"))
                     (("toy-state" . "k")))
                   (maps "orphans" "o")))))))

(test more-classifications-than-a-record-may-hold-are-served
  (with-classifying-manage
    (loop for i below 33
          do (eval `(defclassifier ,(intern (format nil "TOY-~D" i)) (window)
                      "One of many."
                      (declare (ignore window))
                      (values "on" "source"))))
    (let* ((a (query-window "a"))
           (wm (classifying-wm (list a) a)))
      (manage-sent wm)
      (dolist (map (classification-maps (first (served-items wm "windows"))))
        (is (= 33 (length map)))))))

(defun k-classified-wm ()
  "A WM, inside WITH-CLASSIFYING-MANAGE, whose one window's \"k\" is \"old\" and
classified as such, and that window."
  (define-toy-state)
  (let* ((a (query-window "a"))
         (wm (classifying-wm (list a) a)))
    (write-k a "old")
    (manage-sent wm)
    (values wm a)))

(defun is-served-k (item attribute classification)
  "ITEM, a window item, shows ATTRIBUTE under \"k\" and CLASSIFICATION of it."
  (is (equal `(("k" . ,attribute)) (object-alist (item-field item "attributes"))))
  (is (equal `((("toy-state" . ,classification)) (("toy-state" . "k")))
             (classification-maps item))))

(test a-query-in-the-writes-drain-reads-the-previous-derivation
  (with-classifying-manage
    (multiple-value-bind (wm a) (k-classified-wm)
      (let (item)
        (manage-after-posting
         wm
         (lambda () (write-k a "new"))
         (lambda () (setf item (first (served-items wm "windows")))))
        (is-served-k item "new" "old")))))

(test a-query-in-the-next-sequence-reads-the-new-one
  (with-classifying-manage
    (multiple-value-bind (wm a) (k-classified-wm)
      (let (item)
        (manage-after-posting wm (lambda () (write-k a "new")))
        (manage-after-posting
         wm (lambda () (setf item (first (served-items wm "windows")))))
        (is-served-k item "new" "new")))))

(test classifiers-lists-each-entry-with-its-health
  (with-no-classifiers
    (defclassifier toy-zeta (window)
      "Zeta of a window.
More about zeta."
      (declare (ignore window))
      nil)
    (defclassifier toy-alpha (window)
      "Alpha of a window."
      (declare (ignore window))
      (surrogate-string))
    ;; zeta takes 5 ms, and alpha fails, so its pass is never ended
    (reports-made-by
     (lambda ()
       (classify-windows '(:a) :budget 1 :clock (scripted-clock 5 0))))
    (classify-windows '(:a) :budget 1 :clock (scripted-clock 3))
    (let ((wm (make-test-wm)))
      (finishes (sb-ext:string-to-octets (served-text wm "classifiers")
                                         :external-format :utf-8))
      (destructuring-bind (zeta alpha) (served-items wm "classifiers")
        (flet ((fields (item)
                 (loop for key in '("name" "summary" "doc" "enabled" "worst_ms"
                                    "overruns")
                       collect (item-field item key))))
          (is (equal (list "toy-zeta" "Zeta of a window."
                           (format nil "Zeta of a window.~%More about zeta.")
                           t 5d0 2)
                     (fields zeta)))
          (is (eq 'null (item-field zeta "failure")))
          (is (equal (list "toy-alpha" "Alpha of a window." "Alpha of a window."
                           nil 0d0 0)
                     (fields alpha)))
          (is (search "is not NIL or an attribute string"
                      (item-field alpha "failure")))))
      (is (equal (loop for (name enabled summary)
                         in '(("toy-zeta" "true" "Zeta of a window.")
                              ("toy-alpha" "false" "Alpha of a window."))
                       collect (format nil "~A~C~A~C~A"
                                       name #\Tab enabled #\Tab summary))
                 (served-items wm "classifiers" :lines-p t))))))

;;; Two displays (MAKE-TEST-WM's :outputs, by TWO-DISPLAY-WM): a command names the cell a
;;; window leaves and the cell it enters.

(defun held-here-wm (&rest held)
  "A TWO-DISPLAY-WM with a context \"web\", its keyboard on :A on DP-1, DP-1 holding the
current context, and each of HELD, (CONNECTOR CONTEXT), holding that one (NIL: the current
one too): (values WM SEAT NEAR FAR A B)."
  (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
    (hold wm (current-context wm) "DP-1")
    (loop for (connector context) in held
          do (hold wm (or context (current-context wm)) connector))
    (focus-in-order seat near (list a) wm)
    (values wm seat near far a b)))

(defun is-jumped-to (wm connector context window &optional label)
  "Check that the first seat's keyboard is on WINDOW, that the display on CONNECTOR is the
focused one, and that CONTEXT, a designator, is the current one."
  (is (eq window (primary-focus wm)) "~@[~A: ~]keyboard" label)
  (is (equal connector (monitor-connector (focused-monitor wm))) "~@[~A: ~]display" label)
  (is (eq (find-context wm context) (current-context wm)) "~@[~A: ~]context" label))

(defun float-here (wm seat cell item &optional (focused item))
  "Register the windows of ITEM, a window or a list (RULE PARAMS . WINDOWS) of them, float
it in CELL and focus FOCUSED."
  (apply #'register-also wm (if (consp item) (cddr item) (list item)))
  (add-floats cell (list (list item '(10 10 50 50))))
  (focus-in-order seat cell (list focused) wm))

(test a-move-from-a-held-display-lands-on-the-display-that-shows-the-context
  ;; (LABEL ARRANGE MOVE): ARRANGE, given the WM, seat, DP-1's cell and :A, answers the
  ;; windows MOVE takes to "web", which DP-1, holding another, would not show.
  (let ((one (lambda (wm seat near a) (declare (ignore wm seat near)) (list a))))
    (with-manage-config
      (loop for (label arrange move)
              in `((:move-to-context ,one ,(lambda (wm a) (declare (ignore wm a))
                                             (move-to-context "web")))
                   (:new-name ,one ,(lambda (wm a) (declare (ignore wm a))
                                      (move-to-context "new")))
                   (:move-to-next-context ,one ,(lambda (wm a) (declare (ignore wm a))
                                                  (move-to-next-context)))
                   (:move-window ,one ,(lambda (wm a) (move-window a (find-context wm "web"))))
                   (:carry-to-context ,one ,(lambda (wm a) (declare (ignore wm a))
                                              (carry-to-context "web")))
                   (:run ,(lambda (wm seat near a)
                            (let ((c (first (adopted-windows :c))))
                              (register-also wm c)
                              (tile-last near c)
                              (run-command-as wm seat #'start-span)
                              (run-command-as wm seat #'span-forward)
                              (list a c)))
                    ,(lambda (wm a) (declare (ignore wm a)) (move-to-context "web")))
                   (:float ,(lambda (wm seat near a)
                              (declare (ignore a))
                              (let ((f (first (adopted-windows :f))))
                                (float-here wm seat near f)
                                (list f)))
                    ,(lambda (wm a) (declare (ignore wm a)) (move-to-context "web")))
                   (:container ,(lambda (wm seat near a)
                                  (declare (ignore a))
                                  (destructuring-bind (f g) (adopted-windows :f :g)
                                    (float-here wm seat near (list 'share-h nil f g) f)
                                    (run-command-as wm seat #'select-parent)
                                    (list f g)))
                    ,(lambda (wm a) (declare (ignore wm a)) (move-to-context "web"))))
            do (multiple-value-bind (wm seat near far a b) (held-here-wm)
                 (declare (ignore far))
                 (let ((here (current-context wm))
                       (moved (funcall arrange wm seat near a)))
                   (command-warnings wm move wm a)
                   (dolist (window moved)
                     (is (null (holds-on wm here window)) "~A: still here" label)
                     (is (equal '("DP-2")
                                (holds-on wm (if (eq label :new-name) "new" "web") window))
                         "~A: there" label))
                   (is (equal '("DP-2") (holds-on wm here b)) "~A: the other cell" label)))))))

(test a-window-keeps-its-zoom-mark-on-the-display-it-arrives-on
  (with-manage-config
    (dolist (zoom '(:fullscreen :maximized))
      (multiple-value-bind (wm seat near far a) (held-here-wm)
        (declare (ignore seat far))
        (mark-in-cell near a zoom :on)
        (command-warnings wm #'move-to-context "web")
        (is (eq :on (getf (window-marks (cell-tree (cell-of wm "web" "DP-2")) a) zoom))
            "~A" zoom)))))

(test a-window-is-taken-from-the-cell-that-shows-it
  ;; DP-1 has the keyboard, and :B is on DP-2, where it lands too.
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (focus-in-order seat near (list a) wm)
      (is (null (command-warnings wm #'move-window b (find-context wm "web"))))
      (is (equal '("DP-2") (holds-on wm "web" b)))
      (is (null (holds-on wm (current-context wm) b))))
    (dolist (move (list #'move-window
                        (lambda (b) (transfer-window b (current-context) (current-context)))))
      (multiple-value-bind (wm seat near far a b) (two-display-wm)
        (declare (ignore far))
        (focus-in-order seat near (list a) wm)
        (is (eq :unchanged (run-command wm move b)))
        (is (equal '("DP-2") (holds-on wm (current-context wm) b)))))
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore far))
      (focus-in-order seat near (list a) wm)
      (is (null (command-warnings wm #'pin-window b)))
      (is (equal '("DP-1") (holds-on wm (pinned-context wm) b)))
      (is (null (holds-on wm (current-context wm) b))))))

(test a-float-moved-into-the-current-context-on-the-other-display-is-shown
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (focus-in-order seat near (list a) wm)
      (let ((x (first (adopted-windows :x)))
            (current (current-context wm)))
        (register-also wm x)
        (add-floating (cell-of wm "web" "DP-2") (child x 1 '() nil (rect 0 0 1/2 1/2)))
        (setf (context-floats-shown-p current) nil)
        (run-command wm #'move-window x current (find-context wm "web"))
        (is (equal '("DP-2") (holds-on wm current x)))
        (is (context-floats-shown-p current))))))

(test a-window-is-taken-from-a-named-context-wherever-that-holds-it
  ;; "web" holds :X on DP-2 alone, and no display shows it. :X lands on DP-2, which it leaves.
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (focus-in-order seat near (list a) wm)
      (let ((x (first (adopted-windows :x))))
        (register-also wm x)
        (tile-last (cell-of wm "web" "DP-2") x)
        (is (null (command-warnings wm #'move-window x (current-context wm)
                                    (find-context wm "web"))))
        (is (equal '("DP-2") (holds-on wm (current-context wm) x)))
        (is (null (holds-on wm "web" x)))))))

(test a-named-source-that-two-displays-hold-gives-up-the-cell-on-display
  ;; "web" is on DP-2, which holds it; DP-1, which has the keyboard, would show it too.
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (focus-in-order seat near (list a) wm)
      (hold wm "web" "DP-2")
      (let ((x (first (adopted-windows :x))))
        (register-also wm x)
        (tile-last (cell-of wm "web" "DP-1") x)
        (tile-last (cell-of wm "web" "DP-2") x)
        (command-warnings wm #'move-window x (current-context wm) (find-context wm "web"))
        (is (equal '("DP-1") (holds-on wm "web" x)))))))

(test a-window-an-embed-shows-is-moved-from-its-home
  (with-manage-config
    (multiple-value-bind (wm seat near far) (two-display-wm :contexts '((:name "web")))
      (declare (ignore far))
      (let ((e (first (adopted-windows :e))))
        (register-also wm e)
        (tile-last (cell-of wm "web" "DP-1") e)
        (attach-embed wm seat (cell-of wm "web") (cell-of wm))
        (focus-in-order seat near (list e) wm)
        (command-warnings wm #'move-window e)
        (is (null (holds-on wm "web" e)))
        (is (equal '("DP-1") (holds-on wm (current-context wm) e)))))))

(test a-pin-moved-to-the-shown-pad-leaves-the-keyboard-in-the-base
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm)
      (declare (ignore far))
      (let ((f (first (adopted-windows :f)))
            (pad (ensure-pad "pad" wm)))
        (summon-pad pad seat wm)
        (focus-in-order seat near (list a) wm)
        (float-here wm seat (cell-of wm (pinned-context wm) "DP-1") f)
        (command-warnings wm #'move-to-context "pad")
        (is (equal '("DP-1") (holds-on wm pad f)))
        (is (eq a (keyboard-focus seat wm)))))))

(test a-window-in-two-cells-leaves-the-one-it-is-sent-from-and-detach-window-both
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (let ((here (current-context wm)))
        (tile-last far a)
        (focus-in-order seat near (list a) wm)
        (command-warnings wm #'move-to-context "web")
        (is (equal '("DP-2") (holds-on wm here a)))
        (is (equal '("DP-1") (holds-on wm "web" a)))
        (focus-in-order seat far (list a) wm)
        (command-warnings wm #'move-to-context "web")
        (is (null (holds-on wm here a)))
        (is (equal '("DP-1" "DP-2") (holds-on wm "web" a)))))
    (multiple-value-bind (wm seat near far a) (two-display-wm)
      (tile-last far a)
      (focus-in-order seat near (list a) wm)
      (command-warnings wm #'detach-window a)
      (is (null (holds-on wm (current-context wm) a))))))

(test a-carry-to-a-cell-on-display-needs-no-switch
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (held-here-wm '("DP-2" "web"))
      (declare (ignore seat near far))
      (is (null (command-warnings wm #'carry-to-context "web")))
      (is (equal '("DP-2") (holds-on wm "web" a)))
      (is-jumped-to wm "DP-2" "web" a))))

(test a-window-floated-on-one-display-changes-that-displays-cell
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm)
      (tile-last far a)
      (focus-in-order seat far (list a) wm)
      (command-warnings wm #'toggle-floating)
      (is (floating-entry (cell-floating far) a))
      (is (null (floating-entry (cell-floating near) a)))
      (command-warnings wm #'toggle-floating)
      (is (null (cell-floating far)))
      (is (member a (tree-windows (cell-tree near)))))))

(test an-embeds-window-floats-in-the-cell-that-shows-the-embed
  (with-manage-config
    (multiple-value-bind (wm seat near far) (two-display-wm :contexts '((:name "web")))
      (let ((e (first (adopted-windows :e)))
            (web (find-context wm "web")))
        (register-also wm e)
        (tile-last (cell-of wm web "DP-1") e)
        (attach-embed wm seat (cell-of wm web) (cell-of wm))
        (focus-in-order seat near (list e) wm)
        (command-warnings wm #'toggle-floating)
        (is (floating-entry (cell-floating near) e))
        (is (null (cell-floating far)))
        (is (equal '("DP-1") (holds-on wm web e)))))))

(test an-embeds-window-floats-on-whichever-display-shows-the-embed
  (with-manage-config
    (dolist (connector '("DP-1" "DP-2"))
      (multiple-value-bind (wm seat near far) (two-display-wm :contexts '((:name "web")))
        (let ((e (first (adopted-windows :e)))
              (web (find-context wm "web"))
              (cell (if (equal connector "DP-1") near far)))
          (register-also wm e)
          (tile-last (cell-of wm web connector) e)
          (focus-in-order seat cell (tree-windows (cell-tree cell)) wm)
          (attach-embed wm seat (cell-of wm web) (cell-of wm))
          (focus-in-order seat cell (list e) wm)
          (command-warnings wm #'toggle-floating)
          (is (floating-entry (cell-floating cell) e) "~A: not floated there" connector)
          (is (null (cell-floating (if (eq cell near) far near)))
              "~A: floated on the other display" connector))))))

(test a-move-to-a-context-the-keyboards-display-only-embeds-lands-where-it-is-shown
  ;; DP-1 holds the current context, which embeds "web": web's window there goes to web's
  ;; cell on DP-2, another cell of the context it is in already.
  (with-manage-config
    (multiple-value-bind (wm seat near) (two-display-wm :contexts '((:name "web")))
      (let ((e (first (adopted-windows :e)))
            (web (find-context wm "web")))
        (register-also wm e)
        (tile-last (cell-of wm web "DP-1") e)
        (attach-embed wm seat (cell-of wm web) (cell-of wm))
        (hold wm (current-context wm) "DP-1")
        (focus-in-order seat near (list e) wm)
        (command-warnings wm #'move-to-context "web")
        (is (equal '("DP-2") (holds-on wm web e)))))))

(test detach-minimised-takes-a-window-out-of-the-cell-it-is-minimised-in
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm)
      (declare (ignore seat))
      (tile-last far a)
      (minimise-item wm near a)
      (command-warnings wm #'detach-minimised)
      (is (equal '("DP-2") (holds-on wm (current-context wm) a))))))

(test attach-window-leaves-a-window-the-named-context-holds-on-another-display
  (with-manage-config
    (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
      (declare (ignore seat near far))
      (let ((web (find-context wm "web")))
        (tile-last (cell-of wm web "DP-2") a)
        (command-warnings wm #'attach-window a web)
        (is (equal '("DP-2") (holds-on wm web a)))))
    (multiple-value-bind (wm seat near far a) (held-here-wm)
      (declare (ignore seat near far))
      (command-warnings wm #'attach-window a (find-context wm "web"))
      (is (equal '("DP-2") (holds-on wm "web" a))))))

(defun pin-and-pad-wm (pad-display)
  "A TWO-DISPLAY-WM whose window :X is pinned on DP-1, with the keyboard, and in the pad
\"pad\" on PAD-DISPLAY: (values WM NEAR X)."
  (multiple-value-bind (wm seat near) (two-display-wm)
    (let ((x (first (adopted-windows :x)))
          (pad (ensure-pad "pad" wm)))
      (add-floats (cell-of wm pad pad-display) (floats-in-box x))
      (float-here wm seat (cell-of wm (pinned-context wm) "DP-1") x)
      (values wm near x))))

(test toggle-floating-on-a-pin-also-in-a-pad-on-the-other-display-tiles-it
  (with-manage-config
    (multiple-value-bind (wm near x) (pin-and-pad-wm "DP-2")
      (is (null (command-warnings wm #'toggle-floating)))
      (is (member x (tree-windows (cell-tree near))))
      (is (null (holds-on wm (pinned-context wm) x)))
      (is (equal '("DP-2") (holds-on wm "pad" x))))))

(test restore-last-stays-on-the-focused-display
  ;; :B, minimised on DP-2, was used after :A, minimised on DP-1.
  (flet ((displays (minimised-here-p)
           (multiple-value-bind (wm seat near far a b) (two-display-wm)
             (let ((c (first (adopted-windows :c))))
               (register-also wm c)
               (tile-last near c)
               (focus-in-order seat near (list a) wm)
               (focus-in-order seat far (list b) wm)
               (focus-in-order seat near (list c) wm)
               (when minimised-here-p
                 (minimise-item wm near a))
               (minimise-item wm far b)
               (command-warnings wm #'restore-last)
               (values (cell-suppressed-windows near) (cell-suppressed-windows far)
                       (keyboard-focus seat wm) a b c)))))
    (multiple-value-bind (near far keyboard a b) (displays t)
      (is (null near))
      (is (equal (list b) far))
      (is (eq a keyboard)))
    (multiple-value-bind (near far keyboard a b c) (displays nil)
      (declare (ignore a))
      (is (null near))
      (is (equal (list b) far))
      (is (eq c keyboard)))))

;;; A command that is refused finds the WM as it was

(defun move-refusal-wm (&key held float pad closed flat embed root-rule select)
  "A HELD-HERE-WM without the hold, unless HELD, which has both displays hold the current
context. FLOAT floats :F, :G and :H as one share-h on DP-1; PAD gives that to the pad \"pad\";
CLOSED marks :A closed; FLAT leaves DP-1 no area; SELECT selects the parent; EMBED shows \"web\", which holds :E, on
DP-1, the keyboard on :E; ROOT-RULE is that of DP-1's root."
  (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
    (declare (ignore far))
    (focus-in-order seat near (list a) wm)
    (when held
      (hold wm (current-context wm) "DP-1" "DP-2"))
    (when float
      (destructuring-bind (f g h) (adopted-windows :f :g :h)
        (float-here wm seat (if pad (cell-of wm (ensure-pad pad wm) "DP-1") near)
                    (list 'share-h nil f g h) f)))
    (when embed
      (let ((e (first (adopted-windows :e))))
        (register-also wm e)
        (tile-last (cell-of wm "web" "DP-1") e)
        (attach-embed wm seat (cell-of wm "web") (cell-of wm))))
    (when root-rule
      (edit-tree near (lambda (tree) (tree-of (list root-rule nil (first (tree-windows tree)))))))
    (when flat
      (let ((output (monitor-output (monitor-on wm "DP-1"))))
        (setf (output-width output) 0
              (output-height output) 0)))
    (when select
      (run-command wm #'select-parent))
    (when closed
      (setf (window-closed-p a) t))
    wm))

(test a-refused-command-of-a-move-leaves-the-wm-as-it-was
  (with-manage-config
    (loop for (fragment options command . arguments)
            in `(;; no display can show the context
                 ("All outputs held" (:held t) ,#'switch-context "web")
                 ("All outputs held" (:held t) ,#'switch-context "new")
                 ("All outputs held" (:held t) ,#'next-context)
                 ("All outputs held" (:held t) ,#'carry-to-context "web")
                 ("All outputs held" (:held t) ,#'carry-to-context "new")
                 ("All outputs held" (:held t) ,#'carry-to-next-context)
                 ;; a context that cannot be had
                 ("outside the sequence" (:float t :pad "pad") ,#'switch-context "pad")
                 ("names no context" () ,#'carry-to-context 99)
                 ("names no context" () ,(lambda () (attach-window (first (tree-windows (cell-tree (presented-cell)))) "nowhere")))
                 ;; windows that cannot go
                 ("not an adopted" (:closed t) ,#'detach-window)
                 ("not an adopted" (:closed t) ,#'move-to-next-context)
                 ("not an adopted" (:closed t) ,#'move-to-context "new")
                 ("not an adopted" (:closed t) ,#'carry-to-next-context)
                 ("cannot be sent now" (:closed t) ,#'send-to-pad "new")
                 ("cannot be sent now" (:closed t) ,#'carry-to-pad "new")
                 ("could not be floated" (:flat t) ,#'send-to-pad "new")
                 ("could not be floated" (:flat t) ,#'carry-to-pad "new")
                 ;; a pad's name
                 ("not a pad" () ,#'send-to-pad "web")
                 ("not a pad" () ,#'carry-to-pad "web")
                 ("non-empty string" () ,#'send-to-pad "")
                 ;; the pins hold nothing that is selected
                 ("not pinned" (:float t :select t) ,#'unpin)
                 ;; floating
                 ("cannot float" (:root-rule run-h :select t) ,#'toggle-floating)
                 ("cannot float" (:root-rule run-h :select t) ,#'toggle-selection-floating))
          for wm = (apply #'move-refusal-wm options)
          do (apply #'is-refused-unchanged wm fragment command arguments))))

(test a-window-in-no-context-or-behind-every-hold-is-not-focused
  (with-manage-config
    (let* ((wm (move-refusal-wm :held t))
           (x (first (adopted-windows :x)))
           (*jump-behind-hold* :bring))
      (register-also wm x)
      (is-refused-unchanged wm "is in no context" #'focus-window x)
      (tile-last (cell-of wm "web" "DP-1") x)
      (is-refused-unchanged wm "All outputs held" #'focus-window x))))

(test raise-or-run-refused-by-the-holds-leaves-the-pad-shown
  (with-manage-config
    (let* ((wm (move-refusal-wm :held t))
           (seat (first (wm-seats wm)))
           (pad (ensure-pad "pad" wm))
           (p (first (adopted-windows :p)))
           (kitty (first (windows-of-app "kitty" :k)))
           (*jump-behind-hold* :bring))
      (register-also wm p kitty)
      (tile-last (cell-of wm "web" "DP-1") kitty)
      (add-floats (cell-of wm pad "DP-1") (floats-in-box p))
      (summon-pad pad seat wm)
      (is-refused-unchanged wm "All outputs held" #'raise-or-run "kitty" "false" :show))))

(test a-part-of-a-float-or-an-embed-is-refused-to-every-send-and-changes-nothing
  (with-manage-config
    (dolist (command (list #'pin (lambda () (send-to-pad "new"))
                           (lambda () (carry-to-pad "new"))))
      (let* ((wm (move-refusal-wm :float t))
             (seat (first (wm-seats wm))))
        (run-command-as wm seat #'start-span)
        (run-command-as wm seat #'span-forward)
        (is-refused-unchanged wm "only a whole floating container" command)))
    (dolist (command (list #'pin (lambda () (send-to-pad "new"))
                           (lambda () (carry-to-pad "new"))))
      (let* ((wm (move-refusal-wm :embed t))
             (seat (first (wm-seats wm))))
        (run-command-as wm seat #'start-span)
        (run-command-as wm seat #'span-forward)
        (is-refused-unchanged wm "no embed" command)))))

(test a-minimised-item-is-refused-to-every-send-and-changes-nothing
  (with-manage-config
    (dolist (command (list #'pin (lambda () (send-to-pad "new"))
                           (lambda () (carry-to-pad "new"))))
      (let* ((wm (move-refusal-wm))
             (seat (first (wm-seats wm)))
             (cell (presented-cell wm)))
        (destructuring-bind (c d) (adopted-windows :c :d)
          (register-also wm c d)
          (tile-last cell (tree-of (list 'share-v nil c d)))
          (minimise-item wm cell (second (tree-containers (cell-tree cell)))))
        (run-command-as wm seat #'start-span)
        (run-command-as wm seat #'span-forward)
        (is-refused-unchanged wm "minimised item cannot float" command)))))

(test an-embeds-windows-float-one-at-a-time
  (with-manage-config
    (let* ((wm (move-refusal-wm :embed t))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (d (first (adopted-windows :d))))
      (register-also wm d)
      (tile-last (cell-of wm "web" "DP-1") d)
      (focus-in-order seat cell (list d) wm)
      (run-command-as wm seat #'start-span)
      (run-command-as wm seat #'span-backward)
      (is-refused-unchanged wm "float one at a time" #'toggle-floating))))

(test toggle-floating-on-a-pin-also-in-a-pad-on-the-same-display-is-refused
  (with-manage-config
    (multiple-value-bind (wm) (pin-and-pad-wm "DP-1")
      (is-refused-unchanged wm "is also in pad" #'toggle-floating))))

;;; Jumps between displays: the cell that holds a window is shown (SHOW-CELL), and the
;;; window focused on its display.

(defun app-jump-wm ()
  "A TWO-DISPLAY-WM with a context \"web\", its keyboard on :A on DP-1, and a window :X of
the app \"app\" that no cell holds yet: (values WM SEAT NEAR X)."
  (multiple-value-bind (wm seat near far a) (two-display-wm :contexts '((:name "web")))
    (declare (ignore far))
    (let ((x (first (adopted-windows :x))))
      (setf (window-app-id x) "app")
      (register-also wm x)
      (focus-in-order seat near (list a) wm)
      (values wm seat near x))))

(defun place-of (wm window)
  (run-command wm #'orrery.commands::window-place window))

(test window-place-answers-the-cell-that-shows-the-window
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore seat))
    (is (eq near (place-of wm a)))
    (is (eq far (place-of wm b)))))

(test window-place-takes-what-shows-the-window-over-a-context-that-holds-it
  (multiple-value-bind (wm seat near x) (app-jump-wm)
    (declare (ignore seat near))
    (let ((pins (cell-of wm (pinned-context wm) "DP-2")))
      (tile-last (cell-of wm "web" "DP-2") x)
      (add-floats pins (floats-in-box x))
      (is (eq pins (place-of wm x))))))

(test focus-window-on-a-window-a-shown-pad-has-summons-nothing
  ;; The summon left the keyboard on :Q, the front float, and recorded it.
  (destructuring-bind (a p q) (adopted-windows :a :p :q)
    (let* ((wm (base-pad-wm (list a) (list p q)))
           (summoner (summoner-of wm)))
      (is (eq q (second summoner)) "fixture: the summon recorded another window")
      (run-command wm #'focus-window p)
      (is (eq p (primary-focus wm)))
      (is (equal summoner (summoner-of wm))))))

(test window-place-passes-over-a-cell-behind-a-hold
  (multiple-value-bind (wm seat near x) (app-jump-wm)
    (declare (ignore seat near))
    (tile-last (cell-of wm "web" "DP-1") x)
    (tile-last (cell-of wm "web" "DP-2") x)
    (hold wm (current-context wm) "DP-1")
    (is (eq (cell-of wm "web" "DP-2") (place-of wm x)))))

(test window-place-takes-the-sequence-before-the-pins-before-a-pad
  (multiple-value-bind (wm seat near x) (app-jump-wm)
    (declare (ignore seat near))
    (is (null (place-of wm x)) "an orphan")
    (let ((pad (cell-of wm (ensure-pad "pad" wm) "DP-2"))
          (pins (cell-of wm (pinned-context wm) "DP-2"))
          (web (cell-of wm "web" "DP-2")))
      (setf (tier-shown-p :pinned wm) nil)
      (add-floats pad (floats-in-box x))
      (is (eq pad (place-of wm x)) "the pad")
      (add-floats pins (floats-in-box x))
      (is (eq pins (place-of wm x)) "the pins")
      (tile-last web x)
      (is (eq web (place-of wm x)) "the sequence"))))

(test every-jump-goes-through-show-cell-to-the-windows-display
  ;; Each through SHOW-CELL: (LABEL PLACE CONTEXT JUMP), PLACE putting :X in a cell of
  ;; DP-2 that is not on display, and CONTEXT the current one after.
  (flet ((in-web (wm x) (tile-last (cell-of wm "web" "DP-2") x))
         (in-pins (wm x)
           (setf (tier-shown-p :pinned wm) nil)
           (add-floats (cell-of wm (pinned-context wm) "DP-2") (floats-in-box x))))
    (with-manage-config
      (loop for (label place context jump)
              in `((:focus-window ,#'in-web "web"
                    ,(lambda (wm x) (run-command wm #'focus-window x)))
                   (:named ,#'in-web "web"
                    ,(lambda (wm x)
                       (run-command wm #'focus-window x (find-context wm "web"))))
                   (:raise-or-run ,#'in-web "web"
                    ,(lambda (wm x) (declare (ignore x))
                       (run-command wm #'raise-or-run "app" "false")))
                   (:raise-or-run-show ,#'in-web "web"
                    ,(lambda (wm x) (declare (ignore x))
                       (run-command wm #'raise-or-run "app" "false" :show)))
                   (:pins ,#'in-pins 1
                    ,(lambda (wm x) (run-command wm #'focus-window x))))
            do (multiple-value-bind (wm seat near x) (app-jump-wm)
                 (declare (ignore seat near))
                 (let ((home (current-context wm)))
                   (funcall place wm x)
                   (funcall jump wm x)
                   (is-jumped-to wm "DP-2" (if (eql context 1) home context) x label)))))))

(test a-window-shown-by-both-displays-is-focused-in-the-context-named
  ;; The focused display shows :X too, in the current context. The named one is on display
  ;; already, so the jump writes nothing but the focus.
  (multiple-value-bind (wm seat near x) (app-jump-wm)
    (declare (ignore seat))
    (let ((web (find-context wm "web"))
          (home (current-context wm)))
      (tile-last near x)
      (tile-last (cell-of wm web "DP-2") x)
      (hold wm web "DP-2")
      (let ((recency (recent-contexts wm)))
        (with-manage-config
          (run-command wm #'focus-window x web))
        (is-jumped-to wm "DP-2" web x)
        (is (eq home (shared-context wm)))
        (is (equal (remove web recency) (remove web (recent-contexts wm))))))))

(test a-jump-opens-the-window-in-the-cell-named-whatever-the-other-display-shows
  ;; :X is in the current context on DP-1 and in "web", which DP-2 holds; MINIMISED names
  ;; the display whose cell has it minimised.
  (dolist (minimised '("DP-2" "DP-1"))
    (multiple-value-bind (wm seat near x) (app-jump-wm)
      (declare (ignore seat))
      (let ((web (find-context wm "web")))
        (tile-last near x)
        (tile-last (cell-of wm web "DP-2") x)
        (hold wm web "DP-2")
        (minimise-item wm (if (equal minimised "DP-1") near (cell-of wm web "DP-2")) x)
        (with-manage-config
          (run-command wm #'focus-window x web))
        (is-jumped-to wm "DP-2" web x minimised)
        (is (equal (and (equal minimised "DP-1") (list x))
                   (cell-suppressed-windows near))
            "~A: DP-1's mark" minimised)
        (is (null (cell-suppressed-windows (cell-of wm web "DP-2")))
            "~A: DP-2's mark" minimised)))))

(test a-jump-to-a-hidden-float-on-display-needs-no-switch
  ;; Both displays hold, DP-2 "web", whose floats are hidden: :X has a place, which is
  ;; on display, and the jump shows its floats.
  (loop for (label . jump)
          in (list (cons :focus-window
                         (lambda (wm x) (command-warnings wm #'focus-window x)))
                   (cons :raise-or-run-show
                         (lambda (wm x)
                           (declare (ignore x))
                           (command-warnings wm #'raise-or-run "app" "false" :show))))
        do (multiple-value-bind (wm seat near x) (app-jump-wm)
             (declare (ignore seat near))
             (let ((web (find-context wm "web")))
               (add-floats (cell-of wm web "DP-2") (floats-in-box x))
               (hold wm (current-context wm) "DP-1")
               (hold wm web "DP-2")
               (setf (context-floats-shown-p web) nil)
               (with-manage-config
                 (is (null (funcall jump wm x)) "~A: warned" label))
               (is-true (context-floats-shown-p web) "~A: floats" label)
               (is-jumped-to wm "DP-2" web x label)))))

(test raise-or-run-told-to-show-pads-records-the-summon
  (destructuring-bind (padded) (windows-of-app "kitty" :padded)
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (base-pad-wm (list a) (list padded) :shown nil)))
        (raise-trail wm 1 :show)
        (is (equal (list (wm-seat wm) padded (cell-of wm (find-context wm "pad")))
                   (summoner-of wm)))))))

(test raise-or-run-refused-a-switch-leaves-the-shown-pad
  ;; The keyboard is in the pad, the next window in a context no display can show.
  (destructuring-bind (padded k) (windows-of-app "kitty" :padded :k)
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (base-pad-wm (list a) (list padded)))
            (*jump-behind-hold* :bring))
        (register-also wm k)
        (tile-last (cell-of wm (trailing-context wm)) k)
        (hold wm (current-context wm) (monitor-connector (focused-monitor wm)))
        (with-manage-config
          (is-refused-unchanged wm "All outputs held" #'raise-or-run "kitty" "false" :show))
        (is-true (tier-shown-p :pad wm))))))

(test a-jump-goes-straight-to-the-display-of-the-window
  ;; "web" holds :X on DP-2 and was last used on DP-3, which the jump does not pass through.
  (let* ((x (first (adopted-windows :x)))
         (wm (register-windows (make-test-wm :outputs '(("DP-1" (0 0 100 100))
                                                        ("DP-2" (100 0 100 100))
                                                        ("DP-3" (200 0 100 100)))
                                             :contexts '((:name "web")))
                               x)))
    (tile-last (cell-of wm "web" "DP-2") x)
    (setf (orrery.wm::context-last-monitor (find-context wm "web")) (monitor-on wm "DP-3"))
    (with-manage-config
      (run-command wm #'focus-window x))
    (is (equal '("DP-2" "DP-1" "DP-3") (mapcar #'monitor-connector (wm-monitors wm))))))
