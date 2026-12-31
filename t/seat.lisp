;;;; Seats: the L2 accessors on hand-built records. No compositor, no
;;;; requests sent. See design § Focus and § State (L2).

(in-package #:orrery/tests)

(def-suite* seat :in :unit)

(test current-seat-prefers-bound-seat
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b))
         (wm (make-test-wm :seats (list a b))))
    ;; both seats are live (EX-3): not removed, and defaulting to the root keymap
    (is (not (seat-removed-p a)))
    (is (not (seat-removed-p b)))
    (is (eq '*root-keymap* (seat-keymap a)))
    (is (eq '*root-keymap* (seat-keymap b)))
    ;; outside a press, the primary seat is the first live one: B is not chosen
    (is (eq a (current-seat wm)))
    ;; during a press, the bound *seat* wins
    (let ((*seat* b))
      (is (eq b (current-seat wm))))
    ;; ... and *seat* is NIL outside a press again
    (is (null *seat*))))

(test no-seat-has-no-focus
  (is (null (seat-focus nil *bare-cell*)))
  (is (null (seat-focus-history nil *bare-cell*))))

(test a-wm-with-no-seats-renders-with-no-keyboard-focus
  (with-zero-style
    (let ((wm (make-test-wm :seats '() :area '(0 0 100 100))))
      (let ((requests (rendered wm)))
        (is (quiet-p requests)
            "a WM with no seats did not render: ~S" requests))
      (is (null (keyboard-focus nil wm))
          "keyboard-focus of no seat answered a keyboard focus"))))

(test remember-window-appends-an-absent-occurrence-and-keeps-the-focus
  (let ((seat (make-focused-seat :seat 'a 'b)))
    (is (eq 'c (remember-window seat *bare-cell* 'c)))
    (is (eq 'x (remember-window seat :other-cell 'x)))
    (is (equal '(a b c) (seat-focus-history seat *bare-cell*)))
    (is (equal '(x) (seat-focus-history seat :other-cell)))
    (let ((stored (seat-stored-history seat)))
      (remember-window seat *bare-cell* 'b)
      (is (eq stored (seat-stored-history seat))
          "remembering a present occurrence wrote the history"))))

(test current-seat-skips-removed
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b)))
    ;; the first seat removed: the next live one is primary
    (setf (seat-removed-p a) t)
    (is (eq b (current-seat (make-test-wm :seats (list a b)))))
    ;; both removed: no primary seat
    (setf (seat-removed-p b) t)
    (is (null (current-seat (make-test-wm :seats (list a b)))))
    ;; no seats at all: no primary seat
    (is (null (current-seat (make-test-wm :seats '()))))
    ;; a removed seat is skipped wherever it sits in arrival order
    (let ((c (make-seat :seat-c))
          (d (make-seat :seat-d)))
      (setf (seat-removed-p d) t)
      (is (eq c (current-seat (make-test-wm :seats (list a c d))))))))

(test closed-window-falls-back-per-seat
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b))
         (wm (make-test-wm :seats (list a b)))
         (cell (presented-cell wm)))
    ;; seat A's history reads (w1 w2 w3): focus w3, then w2, then w1
    (setf (seat-focus a cell) 'w3)
    (setf (seat-focus a cell) 'w2)
    (setf (seat-focus a cell) 'w1)
    (is (equal '(w1 w2 w3) (seat-focus-history a cell)))
    ;; seat B's history reads (w1 w3): focus w3, then w1
    (setf (seat-focus b cell) 'w3)
    (setf (seat-focus b cell) 'w1)
    (is (equal '(w1 w3) (seat-focus-history b cell)))
    ;; a closed window leaves every seat's history
    (forget-windows wm '(w1))
    ;; each seat falls back to the next window in its own history
    (is (eq 'w2 (seat-focus a cell)))
    (is (eq 'w3 (seat-focus b cell)))
    (is (equal '(w2 w3) (seat-focus-history a cell)))
    (is (equal '(w3) (seat-focus-history b cell)))
    ;; w1 is in neither history
    (is (not (member 'w1 (seat-focus-history a cell))))
    (is (not (member 'w1 (seat-focus-history b cell))))
    ;; forgetting a window no seat was holding changes nothing
    (forget-windows wm '(never-focused))
    (is (equal '(w2 w3) (seat-focus-history a cell)))
    (is (equal '(w3) (seat-focus-history b cell)))))

;;; Commands on the current seat. A seat with no focus has no window to close,
;;; so CLOSE-WINDOW has nothing to send; hand-built windows have no proxy, so a
;;; request would signal.

(test focus-last-with-one-window-changes-nothing
  (let* ((seat (make-seat :seat-a))
         (wm (make-test-wm :seats (list seat)))
         (cell (presented-cell wm)))
    (setf (seat-focus seat cell) 'w1)
    (let ((*seat* seat))
      (is (null (run-command wm #'focus-last))))
    (is (equal '(w1) (seat-focus-history seat cell)))))

(test close-window-without-focus-sends-nothing
  (let* ((seat (make-seat :seat-a))
         (wm (make-test-wm :seats (list seat))))
    (is (null (run-command-as wm seat #'close-window)))))

(test commands-without-a-seat-return-nil
  (let ((wm (make-test-wm :seats '())))
    (is (null (current-seat wm)))
    (is (null (run-command wm #'focus-last)))
    (is (null (run-command wm #'close-window)))))

;;; Tree-order focus: FOCUS-NEXT and FOCUS-PREVIOUS walk TREE-WINDOWS of the
;;; current cell's tree, wrapping, whatever the focus history says.

(defun focus-after (command form &rest focused)
  "The focus of a seat after COMMAND runs on a WM whose cell holds the tree
FORM, once the seat has focused each of FOCUSED in order."
  (let ((wm (make-test-wm :tree form :focus focused)))
    (run-command wm command)
    (primary-focus wm)))

(test focus-next-and-previous-follow-tree-order-not-history
  ;; history reads (c a), then (a c): the MRU window is never the tree neighbour
  (is (eq 'b (focus-after #'focus-next '(share-h () a b c d) 'c 'a)))
  (is (eq 'b (focus-after #'focus-previous '(share-h () a b c d) 'a 'c))
      "expected c's tree predecessor b, not the MRU window a"))

(test focus-next-and-previous-wrap-at-both-ends
  (is (eq 'a (focus-after #'focus-next '(share-h () a b c) 'c)))
  (is (eq 'c (focus-after #'focus-previous '(share-h () a b c) 'a))))

(test focus-next-and-previous-walk-nested-trees-depth-first
  (let ((form '(master-stack () a (share-v () b c) d)))
    (is (eq 'b (focus-after #'focus-next form 'a)))
    (is (eq 'c (focus-after #'focus-next form 'b)))
    (is (eq 'd (focus-after #'focus-next form 'c)))
    (is (eq 'a (focus-after #'focus-next form 'd)))
    (is (eq 'c (focus-after #'focus-previous form 'd)))
    (is (eq 'b (focus-after #'focus-previous form 'c)))
    (is (eq 'a (focus-after #'focus-previous form 'b)))
    (is (eq 'd (focus-after #'focus-previous form 'a)))))

(test focus-next-and-previous-with-no-usable-focus-change-nothing
  ;; no focus: nothing to move from
  (is (null (focus-after #'focus-next '(share-h () a b))))
  (is (null (focus-after #'focus-previous '(share-h () a b))))
  ;; a focus that is not in the tree: no neighbour
  (is (eq 'z (focus-after #'focus-next '(share-h () a b) 'z)))
  (is (eq 'z (focus-after #'focus-previous '(share-h () a b) 'z))))

(test tree-order-focus-without-a-seat-changes-nothing
  (let ((wm (make-test-wm :seats '())))
    (finishes (run-command wm #'focus-next))
    (finishes (run-command wm #'focus-previous))))

;;; Presses: PRESS-BINDING turns a press into work for the mailbox. The keymap
;;; is a test keymap let-bound to *ROOT-KEYMAP* per test, never its global
;;; value; *TEST-KEYMAP* and *TEST-SUBMAP* are mode targets only. Commands are
;;; closures that record into a LOG, a vector of (name . *seat*).

(defvar *test-submap* nil "A second keymap variable, bound as a target (a mode).")

(defun rebind-root-keymap (key-string target)
  "Rebind KEY-STRING to TARGET in *ROOT-KEYMAP*, as a queued rebind would."
  (setf *root-keymap* (keymap-bind *root-keymap* (parse-key key-string) target)))

(defun fresh-binding-proxy ()
  "A river-xkb-binding-v1 object that is connected to nothing."
  (make-instance 'xkb-bindings:river-xkb-binding-v1))

(defun seat-holding (key-string proxy)
  "A live seat, at root, whose binding table holds PROXY for KEY-STRING."
  (let ((seat (make-seat :seat-proxy)))
    (setf (gethash (parse-key key-string) (seat-bindings seat)) proxy)
    seat))

(defun make-log ()
  (make-array 0 :adjustable t :fill-pointer t))

(defun recorder (name log)
  "A command that appends (NAME . *SEAT*) to LOG."
  (lambda () (vector-push-extend (cons name *seat*) log)))

(defun log-names (log)
  (map 'list #'car log))

(test press-runs-target-bound-at-press
  ;; RV-003 F-1: the target is chosen when the press is taken. A rebind queued
  ;; before the press's work runs must not change what that press runs. An
  ;; implementation that looks the key up when the thunk runs would run B here,
  ;; so this test fails against it.
  (let* ((log (make-log))
         (*root-keymap* (test-keymap "Super+x" (recorder :a log)))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (make-test-wm :seats (list seat)))
         (work (press-binding wm proxy)))
    (is (functionp work) "a bound key gave no work: ~S" work)
    (rebind-root-keymap "Super+x" (recorder :b log))
    (when (functionp work) (run-command wm work))
    (is (equal '(:a) (log-names log))
        "expected the target bound at press (A) to run once, ran ~S" (log-names log))
    (is (every (lambda (entry) (eq seat (cdr entry))) log)
        "*seat* was not bound to the pressed seat: ~S" (map 'list #'cdr log))))

(test press-of-unbound-key-is-nil
  (let* ((log (make-log))
         (*root-keymap* (test-keymap "Super+x" (recorder :a log)))
         (held (fresh-binding-proxy))
         (seat (seat-holding "Super+x" held))
         (wm (make-test-wm :seats (list seat))))
    (is (null (press-binding wm (fresh-binding-proxy)))
        "a proxy no seat holds gave work")
    (setf *root-keymap* (test-keymap))
    (is (null (press-binding wm held))
        "a key the keymap no longer binds gave work")
    (is (zerop (length log)) "nothing should have run, ran ~S" (log-names log))))

(test press-on-removed-seat-runs-nothing
  (let* ((log (make-log))
         (*root-keymap* (test-keymap "Super+x" (recorder :a log)))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (make-test-wm :seats (list seat)))
         (work (press-binding wm proxy)))
    (is (functionp work) "a live seat gave no work: ~S" work)
    ;; the removed handler's state: marked removed, no keymap
    (mark-seat-removed seat)
    (when (functionp work) (funcall work))
    (is (zerop (length log))
        "a seat removed after the press still ran ~S" (log-names log))
    (is (null (press-binding wm proxy))
        "a press on an already-removed seat gave work")))

(test pressed-handler-posts-work
  (let* ((log (make-log))
         (*root-keymap* (test-keymap "Super+x" (recorder :a log)))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (make-test-wm :seats (list seat)))
         (stranger (fresh-binding-proxy)))
    (let ((message (posted-message-of
                    wm (lambda () (xkb-bindings:river-xkb-binding-v1-pressed proxy)))))
      (is (zerop (length log)) "the handler ran the command itself: ~S" (log-names log))
      (when (functionp message)
        (run-command wm message)
        (is (equal '(:a) (log-names log)) "the posted message ran ~S" (log-names log))
        (is (eq seat (cdr (aref log 0))) "*seat* was ~S, not the pressed seat"
            (cdr (aref log 0)))))
    (is (null (posted-by-river
               wm (lambda () (xkb-bindings:river-xkb-binding-v1-pressed stranger))))
        "an unbound proxy posted work")))

(test a-press-runs-a-call-with-its-arguments
  "IMP-019. The failing command's report carries what it was called with."
  (let* ((*root-keymap* (test-keymap "Super+x" '(failing-call tabbed 1)))
         (proxy (fresh-binding-proxy))
         (wm (make-test-wm :seats (list (seat-holding "Super+x" proxy))))
         (texts (reported-text (lambda () (run-press wm proxy)))))
    (is (= 1 (length texts)) "expected one report, got ~S" texts)
    (is (search "(FAILING-CALL TABBED 1)" (first texts))
        "the report does not show the call: ~S" texts)
    (is (search "called with TABBED, 1, NIL" (first texts))
        "the command got other arguments: ~S" texts)))

(test a-failing-command-reports-with-its-key-and-target
  "IMP-012: one broken binding reports itself and stops there. The report
names the key and the target, and the press does not escape its thunk."
  (let* ((*root-keymap* (test-keymap "Super+x" 'failing-command))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (make-test-wm :seats (list seat)))
         (texts (reported-text (lambda () (run-press wm proxy)))))
    (is (= 1 (length texts)) "expected one report, got ~S" texts)
    (is (search "Super+x" (first texts)) "the report does not name the key: ~S" texts)
    (is (search "FAILING-COMMAND" (first texts))
        "the report does not name the target: ~S" texts)
    (is (eq '*root-keymap* (seat-keymap seat)) "the failing press left a mode")))

;;; A press is two units (DEC-441): the one-shot mode's leave, then the target, run
;;; only once the leave committed. A target that fails undoes its own edits, not the
;;; leave, and reports once with its key and target.

(defun call-with-one-shot-presses (command-of body)
  "Call BODY with a fresh WM, its seat and PRESS, a function of a key string that
takes that key's press and answers the reports it made. The seat is in a one-shot
mode whose Super+x runs the command COMMAND-OF makes of the WM; at root, Super+y
runs a healthy one, which pushes :HEALTHY on the list PRESS's second value."
  (let* ((healthy '())
         (proxies (list (cons "Super+x" (fresh-binding-proxy))
                        (cons "Super+y" (fresh-binding-proxy))))
         (seat (seat-in-mode '*test-keymap*))
         (wm (make-test-wm :seats (list seat))))
    (dolist (entry proxies)
      (hold-key seat (car entry) (cdr entry)))
    (with-test-cancel-keys
      (let ((*test-keymap* (test-keymap "Super+x" (funcall command-of wm)))
            (*root-keymap* (test-keymap "Super+y" (lambda () (push :healthy healthy)))))
        (funcall body wm seat
                 (lambda (key)
                   (values (reported-text (lambda ()
                                            (run-press wm (cdr (assoc key proxies
                                                                      :test #'string=)))))
                           healthy)))))))

(test a-failing-command-in-a-one-shot-mode-keeps-the-leave-and-undoes-its-edit
  (call-with-one-shot-presses
   (lambda (wm)
     (lambda () (rename-current-context wm) (error "orrery test: edit then fail")))
   (lambda (wm seat press)
     (let ((texts (funcall press "Super+x")))
       (is (= 1 (length texts)) "expected one report, got ~S" texts)
       (is (search "Super+x" (first texts)) "the report does not name the key: ~S" texts)
       (is (null (first (context-names wm))) "the failed command's edit stayed")
       (is (eq '*root-keymap* (seat-keymap seat)) "the failed press undid the leave")
       (multiple-value-bind (texts healthy) (funcall press "Super+y")
         (is (null texts) "the next press reported ~S" texts)
         (is (equal '(:healthy) healthy) "the next press did not run"))))))

(test a-command-in-a-one-shot-mode-keeps-its-edit-and-the-leave
  (call-with-one-shot-presses
   (lambda (wm) (lambda () (rename-current-context wm)))
   (lambda (wm seat press)
     (is (null (funcall press "Super+x")))
     (is (equal "renamed" (first (context-names wm))) "the committed edit was undone")
     (is (eq '*root-keymap* (seat-keymap seat))))))

(test a-failing-leave-mode-runs-no-command
  (let ((ran nil))
    (call-with-one-shot-presses
     (lambda (wm) (declare (ignore wm)) (lambda () (setf ran t)))
     (lambda (wm seat press)
       (declare (ignore wm))
       (let* ((texts nil)
              (fault (with-fault ('orrery.wm::leave-mode :at :before)
                       (setf texts (funcall press "Super+x")))))
         (is (= 1 (fault-fired fault)) "the fault fired ~D times" (fault-fired fault))
         (is (= 1 (length texts)) "expected one report, got ~S" texts)
         (is (null ran) "the command ran after its mode's leave failed")
         (is (eq '*test-keymap* (seat-keymap seat))
             "the failed leave took effect"))))))

;;; Wheels (IMP-064): the two directions of an axis share one river binding, and
;;; what river says was scrolled becomes presses of one wheel or the other.

(defun scroll-from-river (wm &rest deltas)
  "Deliver DELTAS, each (VALUE VALUE120) or :STOP, to the one binding object WM's
first seat holds, as river does, and run what the handlers posted."
  (let ((proxy (first (alexandria:hash-table-values
                       (seat-bindings (first (wm-seats wm)))))))
    (dolist (delta deltas)
      (mapc (lambda (message) (run-command wm message))
            (posted-by-river
             wm (lambda ()
                  (if (eq delta :stop)
                      (axis-bindings:river-axis-binding-v1-stop proxy)
                      (axis-bindings:river-axis-binding-v1-delta
                       proxy (first delta) (second delta)))))))))

(test the-directions-of-a-wheel-share-one-binding-object
  (let* ((*root-keymap* (test-keymap "Super+WheelUp" 'record-seat
                                     "Super+WheelDown" 'record-other))
         (seat (make-seat :seat-proxy))
         (wm (make-test-wm :seats (list seat) :axis-bindings :axis-bindings))
         (sent (wheel-requests wm)))
    (is (equal '(:get-axis-binding :enable-axis-binding) (kinds sent)))
    (destructuring-bind (manager seat-proxy binding orientation modifiers)
        (rest (first sent))
      (is (equal '(:axis-bindings :seat-proxy :vertical 64)
                 (list manager seat-proxy orientation modifiers)))
      (setf *root-keymap* (keymap-unbind *root-keymap* (parse-key "Super+WheelUp")))
      (is (null (wheel-requests wm)) "unbinding one direction touched river")
      (setf *root-keymap* (test-keymap))
      (is (equal (list (list :destroy-axis-binding binding)) (wheel-requests wm))))))

(test scrolling-runs-the-target-of-the-direction-scrolled
  (let* ((log (make-log))
         (*scroll-threshold* 30)
         (*scroll-cooldown* 0)
         (*root-keymap* (test-keymap "Super+WheelUp" (recorder :up log)
                                     "Super+WheelDown" (recorder :down log)))
         (wm (make-test-wm :seats (list (make-seat :seat-proxy))
                           :axis-bindings :axis-bindings)))
    (wheel-requests wm)
    (scroll-from-river wm '(15 120) '(-15 -120))
    (is (equal '(:down :up) (log-names log)))
    (scroll-from-river wm '(20 0) :stop '(20 0))
    (is (equal '(:down :up) (log-names log)) "the distance outlived the stop")
    (scroll-from-river wm '(10 0))
    (is (equal '(:down :up :down) (log-names log)))))

(test an-unbound-direction-runs-nothing
  (let* ((log (make-log))
         (*scroll-cooldown* 0)
         (*root-keymap* (test-keymap "Super+WheelUp" (recorder :up log)))
         (wm (make-test-wm :seats (list (make-seat :seat-proxy))
                           :axis-bindings :axis-bindings)))
    (wheel-requests wm)
    (scroll-from-river wm '(15 120))
    (is (null (log-names log)))))

;;; Modes on seats. Every test binds *CANCEL-KEYS* to non-default keys and reads
;;; no shipped keymap; its root is a test keymap let-bound to *ROOT-KEYMAP*. The
;;; mode targets are *TEST-KEYMAP* and *TEST-SUBMAP* (one-shot), *TEST-STICKY-KEYMAP*
;;; and *TEST-RELEASE-KEYMAP* (on release of Super), let-bound when they need keys.

(defun seat-in-mode (keymap-symbol &key history (known 0) (modifiers 0) (watched 0) switch)
  "A live seat whose mode is KEYMAP-SYMBOL, set directly to arrange a starting
state, with focus HISTORY (most recent first) and the given modifier state and
pending SWITCH."
  (let ((seat (apply #'make-focused-seat :seat-proxy history)))
    (setf (seat-keymap seat) keymap-symbol
          (seat-known seat) known
          (seat-modifiers seat) modifiers
          (seat-watched seat) watched
          (seat-gesture seat) switch)
    seat))

(defun candidate-window (seat)
  "The window SEAT's pending switch would focus, or NIL: the pending switch's
candidate, an occurrence, read as its window."
  (let ((switch (seat-switch seat)))
    (and switch (occurrence-window (switch-candidate switch)))))

(defun hold-key (seat key-string proxy)
  "Make SEAT's binding table hold PROXY for KEY-STRING; return SEAT."
  (setf (gethash (parse-key key-string) (seat-bindings seat)) proxy)
  seat)

(defun run-press (wm proxy)
  "Take the press of PROXY and run its work, as the mailbox would, with *WM* WM
as on the WM thread; return the work, NIL when the key had none."
  (let ((work (press-binding wm proxy))
        (*wm* wm))
    (when work (funcall work))
    work))

(defun bind-in (keymap key-string target)
  "KEYMAP with KEY-STRING bound to TARGET."
  (keymap-bind keymap (parse-key key-string) target))

(defvar *test-not-a-keymap* 42 "A bound variable whose value is not a keymap.")

(defvar *test-quiet-keymap* (empty-keymap :exit :sticky :eats-p nil)
  "A sticky mode that does not eat unbound keys.")

(test active-keymap-injects-cancel-keys
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap "Super+x" 'focus-next))
           (*test-keymap* (test-keymap "Super+y" 'focus-next))
           (fresh (make-seat :seat-proxy)))
      ;; a fresh seat: root, nothing pending, no modifier state
      (is (null (seat-switch fresh)))
      (is (eql 0 (seat-modifiers fresh)))
      (is (eql 0 (seat-watched fresh)))
      (is (eql 0 (seat-known fresh)))
      ;; at root the active keymap is the root keymap itself, with no cancel keys
      (is (eq *root-keymap* (seat-active-keymap fresh)))
      (is (null (seat-mode-keymap fresh)))
      (is (null (lookup (seat-active-keymap fresh) "F12")))
      ;; in a mode: the mode's own keys plus both cancel keys
      (let* ((seat (seat-in-mode '*test-keymap*))
             (active (seat-active-keymap seat)))
        (is (eq *test-keymap* (seat-mode-keymap seat)))
        (is (eq 'focus-next (lookup active "Super+y")))
        (is (eq 'leave-keymap (lookup active "F12")))
        (is (eq 'leave-keymap (lookup active "Ctrl+F12")))
        (is (null (lookup active "Super+x")) "the root's keys leaked into the mode"))
      ;; an on-release mode holds Super in its cancel keys
      (let ((active (seat-active-keymap (seat-in-mode '*test-release-keymap*))))
        (is (eq 'leave-keymap (lookup active "Super+F12")))
        (is (eq 'leave-keymap (lookup active "Super+Ctrl+F12"))))
      ;; a removed seat holds nothing
      (let ((removed (seat-in-mode '*test-keymap*)))
        (mark-seat-removed removed)
        (is (null (seat-mode-keymap removed)))
        (is (null (keymap-keys (seat-active-keymap removed))))))))

(test a-through-mode-reads-the-root-keymap-live
  (with-test-root ((test-keymap "Super+x" 'focus-next "F12" 'focus-next))
    (let ((*test-keymap* (empty-keymap :exit :sticky :through-p t))
          (seat (seat-in-mode '*test-keymap*)))
      (flet ((active (key) (lookup (seat-active-keymap seat) key)))
        (is (eq 'focus-next (active "Super+x")))
        (is (eq 'leave-keymap (active "F12")) "a root key took a cancel key's place")
        (setf *root-keymap* (test-keymap "Super+x" 'focus-previous))
        (is (eq 'focus-previous (active "Super+x")) "a root rebind did not reach the mode")))))

(test keymap-target-enters-mode
  (with-test-cancel-keys
    (let* ((log (make-log))
           (*test-submap* (test-keymap "x" (recorder :inner log)))
           (*root-keymap* (test-keymap "Super+m" '*test-submap*))
           (proxy (fresh-binding-proxy))
           (seat (seat-holding "Super+m" proxy))
           (wm (make-test-wm :seats (list seat))))
      (is (null (reported-text (lambda () (run-press wm proxy)))))
      (is (eq '*test-submap* (seat-keymap seat)))
      (is (zerop (length log)) "a keymap target ran ~S" (log-names log)))
    ;; a keymap target pressed in a sticky mode replaces that mode
    (let* ((*test-submap* (test-keymap "x" 'focus-next))
           (*test-sticky-keymap* (bind-in *test-sticky-keymap* "Super+m" '*test-submap*))
           (*root-keymap* (test-keymap))
           (proxy (fresh-binding-proxy))
           (seat (hold-key (seat-in-mode '*test-sticky-keymap*
                                         :history '(a b c)
                                         :switch (switch-over '(a b c)))
                           "Super+m" proxy))
           (wm (make-test-wm :seats (list seat))))
      (run-press wm proxy)
      (is (eq '*test-submap* (seat-keymap seat)))
      ;; replacing a mode discards its switch and stores nothing
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*))))))

(test one-shot-leaves-before-command
  (with-test-cancel-keys
    (let* ((seen '())
           (*test-submap* (test-keymap))
           (*test-keymap* (test-keymap "Super+x" (lambda () (push (seat-keymap *seat*) seen))
                                       "Super+e" (lambda () (enter-keymap '*test-submap*))))
           (*root-keymap* (test-keymap))
           (observed (fresh-binding-proxy))
           (entering (fresh-binding-proxy))
           (seat (hold-key (hold-key (seat-in-mode '*test-keymap*
                                                   :history '(a b c)
                                                   :switch (switch-over '(a b c)))
                                     "Super+x" observed)
                           "Super+e" entering))
           (wm (make-test-wm :seats (list seat))))
      ;; the command runs with the seat already back at root
      (run-press wm observed)
      (is (equal '(*root-keymap*) seen) "the command saw the mode ~S" seen)
      (is (eq '*root-keymap* (seat-keymap seat)))
      ;; the one-shot leave discarded the switch and stored nothing
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*)))
      ;; a command that enters a mode ends in it: the leave came first
      (setf (seat-keymap seat) '*test-keymap*)
      (run-press wm entering)
      (is (eq '*test-submap* (seat-keymap seat))))))

(test sticky-mode-stays
  (with-test-cancel-keys
    (let* ((log (make-log))
           (*test-sticky-keymap* (bind-in *test-sticky-keymap* "Super+x" (recorder :a log)))
           (*root-keymap* (test-keymap))
           (proxy (fresh-binding-proxy))
           (seat (hold-key (seat-in-mode '*test-sticky-keymap*) "Super+x" proxy))
           (wm (make-test-wm :seats (list seat))))
      (run-press wm proxy)
      (is (equal '(:a) (log-names log)))
      (is (eq '*test-sticky-keymap* (seat-keymap seat))))))

(test unbound-key-ends-one-shot-only
  (with-test-cancel-keys
    (let ((*root-keymap* (test-keymap))
          (*test-keymap* (test-keymap))
          (switch (switch-over '(a b c))))
      (let ((one-shot (seat-in-mode '*test-keymap* :history '(a b c)
                                                   :switch (switch-over '(a b c)))))
        (unbound-key one-shot)
        (is (eq '*root-keymap* (seat-keymap one-shot)))
        (is (null (seat-switch one-shot)))
        (is (equal '(a b c) (seat-focus-history one-shot *bare-cell*))))
      (let ((sticky (seat-in-mode '*test-sticky-keymap*)))
        (unbound-key sticky)
        (is (eq '*test-sticky-keymap* (seat-keymap sticky))))
      (let ((release (seat-in-mode '*test-release-keymap* :history '(a b c) :switch switch)))
        (unbound-key release)
        (is (eq '*test-release-keymap* (seat-keymap release)))
        (is (eq switch (seat-switch release)) "an unbound key dropped the switch"))
      (let ((root (seat-in-mode '*root-keymap*)))
        (unbound-key root)
        (is (eq '*root-keymap* (seat-keymap root)))))))

(test release-ends-mode-and-commits
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (*test-keymap* (test-keymap))
           (*test-submap* (test-keymap))
           (seat (make-focused-seat :seat-proxy 'a 'b 'c)))
      (setf (seat-watched seat) *super*)
      (enter-mode seat '*test-release-keymap*
                  (start-switch (history-in (seat-history seat) *bare-cell*)))
      (is (eq 'b (seat-focus seat *bare-cell*))
          "the preview did not follow the candidate")
      ;; a window adopted during the switch is in the stored history
      (setf (seat-focus seat *bare-cell*) 'd)
      ;; Super goes down: the mode stays
      (modifiers-changed seat *super*)
      (is (eq '*test-release-keymap* (seat-keymap seat)))
      (is (seat-switch seat))
      ;; Super comes up: the mode ends and commits
      (modifiers-changed seat 0)
      (is (eql 0 (seat-modifiers seat)))
      (is (eql *super* (seat-known seat)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(b d a c) (seat-focus-history seat *bare-cell*)))
      ;; the commit is stored: a later mode and exit without commit keeps it
      (enter-mode seat '*test-keymap*)
      (leave-mode seat)
      (is (equal '(b d a c) (seat-focus-history seat *bare-cell*)))
      ;; entering over a pending switch with no new one discards it, storing nothing
      (enter-mode seat '*test-keymap*
                  (start-switch (history-in (seat-history seat) *bare-cell*)))
      (enter-mode seat '*test-submap*)
      (is (null (seat-switch seat)))
      (is (equal '(b d a c) (seat-focus-history seat *bare-cell*))))))

(test cancel-discards-switch
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (proxy (fresh-binding-proxy))
           (seat (hold-key (make-focused-seat :seat-proxy 'a 'b 'c) "Super+F12" proxy))
           (wm (make-test-wm :seats (list seat))))
      ;; a cancel key pressed through its binding
      (enter-mode seat '*test-release-keymap*
                  (start-switch (history-in (seat-history seat) *bare-cell*)))
      (is (eq 'b (seat-focus seat *bare-cell*)))
      (is (functionp (run-press wm proxy)) "the cancel key gave no work")
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (eq 'a (seat-focus seat *bare-cell*)))
      ;; the leave-keymap command
      (enter-mode seat '*test-release-keymap*
                  (start-switch (history-in (seat-history seat) *bare-cell*)))
      (run-command-as wm seat #'leave-keymap)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*))))))

(test pickers-leave-a-sticky-mode-before-their-picker-opens
  ;; rejects: spawning from inside the mode, which would eat the keys typed
  ;; into the picker until the mode is left
  (dolist (picker (list #'pick-orphan #'pick-command #'prompt-rename-context))
    (let* ((seat (seat-in-mode '*test-sticky-keymap*))
           (wm (make-test-wm :seats (list seat)))
           (modes-at-spawn '()))
      (with-shipped-programs
        (call-with-definitions
         (list (cons 'spawn-on-own-path
                     (lambda (command)
                       (declare (ignore command))
                       (push (seat-keymap seat) modes-at-spawn))))
         (lambda () (run-command-as wm seat picker))))
      (is (equal '(*root-keymap*) modes-at-spawn) "~S" picker))))

(defun picker-notifications (picker &key (choice "choice") (says ""))
  "What the shell line PICKER spawns shows the user, as text, when they choose CHOICE
(NIL: they press Escape) and the command that follows prints SAYS to stderr. The
orrery and noctalia it runs are scripts that stand in for both."
  (let ((line (shipped-line picker)))
    (with-runtime-directory (directory)
      (flet ((file (name) (uiop:merge-pathnames* name directory)))
        (write-script (file "noctalia")
                      "case \"$2\" in
notification-show) shift 3; printf '%s\\n' \"$*\" ;;
*) cat >/dev/null; [ -n \"$CHOICE\" ] && echo \"$CHOICE\" ;;
esac")
        (write-script (file "orrery")
                      "case \"$*\" in
'--json commands') echo '[{\"kind\":\"command\",\"name\":\"choice\",\"summary\":\"s\"}]' ;;
orphans) echo choice ;;
*) case \"$*\" in *-) read -r line || exit 1 ;; esac
   echo 'a reply on stdout'; printf '%s' \"$SAYS\" >&2; [ -z \"$SAYS\" ] ;;
esac")
        (uiop:run-program
         (list "env" (format nil "PATH=~A:~A" (directory-of (file "orrery"))
                             (uiop:getenv "PATH"))
               (format nil "CHOICE=~@[~A~]" choice) (format nil "SAYS=~A" says)
               "sh" "-c" line)
         :output '(:string :stripped t) :ignore-error-status t)))))

(test a-picker-shows-what-its-command-refuses
  (dolist (picker (list #'pick-orphan #'pick-command #'prompt-rename-context))
    (let ((refusal "refused: orrery: \"that\" cannot be done; nothing changed."))
      (is (equal refusal (picker-notifications picker :says refusal))))
    (is (equal "" (picker-notifications picker)) "a command that worked says nothing")
    (is (equal "" (picker-notifications picker :choice nil)) "nor does Escape")))

(test released-entry-leaves-at-once
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (seat (make-focused-seat :seat-proxy 'a 'b 'c)))
      (setf (seat-known seat) *super*
            (seat-modifiers seat) 0)
      (enter-mode seat '*test-release-keymap*
                  (start-switch (history-in (seat-history seat) *bare-cell*)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(b a c) (seat-focus-history seat *bare-cell*))
          "the entry did not commit"))))

(test unknown-modifier-entry-stays
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (switch (switch-over '(a b c))))
      ;; Super is not known: it is neither up nor down
      (let ((seat (make-focused-seat :seat-proxy 'a 'b 'c)))
        (enter-mode seat '*test-release-keymap* switch)
        (is (eq '*test-release-keymap* (seat-keymap seat)))
        (is (eq switch (seat-switch seat))))
      ;; Super is known and down
      (let ((seat (make-focused-seat :seat-proxy 'a 'b 'c)))
        (setf (seat-known seat) *super*
              (seat-modifiers seat) *super*)
        (enter-mode seat '*test-release-keymap* switch)
        (is (eq '*test-release-keymap* (seat-keymap seat)))
        (is (eq switch (seat-switch seat)))))))

(test fast-tap-in-one-batch
  ;; the release and the press arrive in one batch, the release first
  (with-test-cancel-keys
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((proxy (fresh-binding-proxy))
             (seat (hold-key (make-seat :seat-proxy) "Super+Tab" proxy))
             (wm (make-test-wm :tree (list 'share-h nil a b) :focus (list b a)
                               :seats (list seat)))
             (cell (presented-cell wm))
             (enter (lambda ()
                      (enter-mode (current-seat) '*test-release-keymap*
                                  (start-switch (history-in (seat-history (current-seat))
                                                            cell)))))
             (*root-keymap* (test-keymap "Super+Tab" enter)))
        (register-windows wm a b)
        (setf (seat-watched seat) *super*)
        (post (wm-mailbox wm) (lambda () (modifiers-changed seat 0)))
        (post (wm-mailbox wm) (press-binding wm proxy))
        (is (null (reported-text (lambda () (run-posted-work wm)))))
        (is (eq '*root-keymap* (seat-keymap seat)))
        (is (null (seat-switch seat)))
        (is (eq b (seat-focus seat cell))
            "the fast tap did not toggle to the previous window")))))

(test enter-keymap-rejects-non-keymap
  (with-test-cancel-keys
    (let ((*root-keymap* (test-keymap))
          (*test-keymap* (test-keymap)))
      (dolist (bad (list '*test-not-a-keymap* 'orrery-test-unbound-symbol 'focus-next))
        (dolist (start (list '*test-keymap* '*root-keymap*))
          (let* ((switch (and (eq start '*test-keymap*) (switch-over '(a b c))))
                 (seat (seat-in-mode start :history '(a b c) :switch switch))
                 (wm (make-test-wm :seats (list seat))))
            (signals error (run-command-as wm seat #'enter-keymap bad))
            (is (eq start (seat-keymap seat)) "~S changed the mode" bad)
            (is (eq switch (seat-switch seat)) "~S changed the switch" bad)))))))

(test enter-root-keymap-leaves-mode
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (*test-keymap* (test-keymap))
           (seat (seat-in-mode '*test-keymap* :history '(a b c)
                                              :switch (switch-over '(a b c))))
           (wm (make-test-wm :seats (list seat))))
      ;; entering root is an exit: the switch is discarded, nothing stored
      (run-command-as wm seat #'enter-keymap '*root-keymap*)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*)))
      ;; at root with nothing pending it changes nothing
      (run-command-as wm seat #'enter-keymap '*root-keymap*)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*)))
      ;; a switch offered with root is ignored, not stranded at root
      (enter-mode seat '*root-keymap* (switch-over '(a b c)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*))))))

(test seat-removal-drops-switch
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (*test-keymap* (test-keymap))
           (proxy (make-instance 'rwm:river-seat-v1))
           (seat (make-seat proxy))
           (wm (make-test-wm :seats (list seat))))
      (setf (seat-keymap seat) '*test-release-keymap*
            (seat-gesture seat) (switch-over '(a b c)))
      (let ((*wm* wm))
        (rwm:river-seat-v1-removed proxy))
      (is (seat-removed-p seat))
      (is (null (seat-keymap seat)))
      (is (null (seat-switch seat)))
      ;; messages queued before the removal run after it and revive nothing
      (enter-mode seat '*test-keymap* (switch-over '(a b c)))
      (is (null (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (leave-mode seat :commit t)
      (is (null (seat-keymap seat)))
      (modifiers-changed seat 0)
      (is (null (seat-keymap seat))))))

(test forget-occurrences-updates-switch
  (with-test-cancel-keys
    (let* ((seat (seat-in-mode '*test-keymap* :history '(a b c)
                                              :switch (switch-over '(a b c))))
           (wm (make-test-wm :seats (list seat))))
      (is (eq 'b (seat-focus seat *bare-cell*)))
      ;; a window ahead of the candidate leaves: the candidate stays b
      (forget-windows wm '(a))
      (is (eq 'b (candidate-window seat)))
      (is (eq 'b (seat-focus seat *bare-cell*)))
      ;; the candidate leaves: the next window takes its place
      (forget-windows wm '(b))
      (is (eq 'c (candidate-window seat)))
      (is (eq 'c (seat-focus seat *bare-cell*)))
      ;; the stored history lost both
      (leave-mode seat)
      (is (equal '(c) (seat-focus-history seat *bare-cell*))))))

(test step-switch-moves-candidate
  (with-test-cancel-keys
    (let ((seat (seat-in-mode '*test-keymap* :history '(a b c)
                                             :switch (switch-over '(a b c)))))
      (step-switch seat :next)
      (is (eq 'c (candidate-window seat)))
      (is (eq 'c (seat-focus seat *bare-cell*)))
      (step-switch seat :previous)
      (is (eq 'b (candidate-window seat)))
      (is (eq 'b (seat-focus seat *bare-cell*))))
    ;; without a pending switch there is nothing to step
    (let ((seat (seat-in-mode '*test-keymap* :history '(a b c))))
      (step-switch seat :next)
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*))))))

(test a-switcher-step-passes-over-a-window-that-is-not-shown
  ;; f, in a tier hidden during the switch, stands between b and c
  (loop for (tier place) in '((:floats :base) (:pinned :pins))
        for wm = (seated-wm `(((:base :c) (,place :f) (:base :b :a)))
                            (if (eq place :pins) :pins :floats) '(:f))
        for seat = (wm-seat wm)
        do (flet ((stepped (command)
                    (run-command wm command)
                    (window-proxy (candidate-window seat))))
             (start-previewing wm seat :switch :b)
             (setf (tier-shown-p tier wm) nil)
             (is (eq :b (window-proxy (candidate-window seat))) "fixture: ~S: b left" tier)
             (is (eq :c (stepped #'switch-next)) "~S: on from b" tier)
             (is (eq :b (stepped #'switch-previous)) "~S: back from c" tier)
             (setf (tier-shown-p tier wm) t)
             (is (eq :f (stepped #'switch-next)) "~S: shown again" tier))))

(test a-switcher-step-passes-over-a-window-that-just-closed
  ;; b is in its cell still when the step runs, and is reaped after it
  (with-drag-session
    (let* ((wm (seated-wm '(((:base :d :c :b :a))) :tree '(share-h () :a :b :c :d)))
           (seat (wm-seat wm)))
      (start-previewing wm seat :switch :c)
      (manage-after-posting wm (closing-item (called wm :b)) #'switch-previous)
      (is (null (called wm :b)) "fixture: b was not reaped")
      (is (eq :a (window-proxy (candidate-window seat)))))))

(test committing-a-switch-keeps-every-other-cells-history
  (with-test-cancel-keys
    (let ((seat (seat-in-mode '*test-keymap*)))
      ;; one stored history, (a b c y x): two cells' occurrences, interleaved
      (focus-in-order seat :cell-b '(x y))
      (focus-in-order seat :cell-a '(c b a))
      (setf (seat-gesture seat) (start-switch (history-in (seat-history seat) :cell-a)))
      (step-switch seat :next)
      (is (eq 'c (seat-focus seat :cell-a)) "the candidate is the pending focus")
      (leave-mode seat :commit t)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (equal '(c a b) (seat-focus-history seat :cell-a)))
      (is (equal '(y x) (seat-focus-history seat :cell-b))
          "committing a switch in one cell changed another's history"))))

;;; The switcher commands. *SWITCHER-KEYMAP* is set to a test keymap, globally so
;;; the WM thread sees it; only the trait test reads the shipped trait.

(test switch-window-declares-switcher-keymap
  "The one test about code, not config: the symbol the trait names (DEC-061)."
  (is (eq '*switcher-keymap* (entered-keymap 'switch-window))))

(test switch-window-with-fewer-than-two-windows-changes-nothing
  (with-test-switcher ()
    (dolist (history '(() (a)))
      (let* ((seat (make-seat :seat-proxy))
             (wm (make-test-wm :seats (list seat) :focus (reverse history)))
             (cell (presented-cell wm)))
        (is (null (run-command-as wm seat #'switch-window)))
        (is (eq '*root-keymap* (seat-keymap seat)) "history ~S left root" history)
        (is (null (seat-switch seat)))
        (is (equal history (seat-focus-history seat cell)))))
    (is (null (run-command (make-test-wm :seats '()) #'switch-window)))))

(test switch-window-enters-the-switcher-with-a-pending-switch
  (with-test-switcher ()
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat) :focus '(c b a)))
           (cell (presented-cell wm)))
      (run-command-as wm seat #'switch-window)
      (is (eq '*switcher-keymap* (seat-keymap seat)))
      (is (eq 'b (candidate-window seat)))
      (is (eq 'b (seat-focus seat cell)))
      (is (equal '(b a c) (seat-focus-history seat cell)))
      ;; the stored history was never written
      (leave-mode seat)
      (is (equal '(a b c) (seat-focus-history seat cell))))))

(test switch-window-fast-tap-toggles
  "Super known and already up: SWITCH-WINDOW enters and commits at once, so the
seat is back at root with the previous window stored first."
  (with-test-switcher ()
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat) :tree '(share-h nil a b c)
                             :focus '(c b a)))
           (cell (presented-cell wm)))
      (setf (seat-known seat) *super*
            (seat-modifiers seat) 0)
      (run-command-as wm seat #'switch-window)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(b a c) (seat-focus-history seat cell)) "the toggle was not stored"))))

(test a-pending-switch-cycles-over-the-presented-cells-occurrences-only
  (with-test-switcher ()
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat)))
           (cell (presented-cell wm)))
      (focus-in-order seat :cell-b '(x y))
      (focus-in-order seat cell '(c b a))
      (run-command-as wm seat #'switch-window)
      ;; a whole turn of the cycle, and back to where it began
      (is (equal '(b c a b)
                 (loop repeat 4
                       collect (seat-focus seat cell)
                       do (step-switch seat :next)))
          "the switch left the current cell's windows")
      (is (equal '(y x) (seat-focus-history seat :cell-b))))))

(test switch-next-and-switch-previous-move-the-pending-switch
  (with-test-cancel-keys
    (let* ((seat (seat-in-mode '*test-keymap* :history '(a b c)
                                              :switch (switch-over '(a b c))))
           (*seat* seat))
      (switch-next)
      (is (eq 'c (candidate-window seat)))
      (is (eq 'c (seat-focus seat *bare-cell*)))
      (switch-previous)
      (is (eq 'b (candidate-window seat)))
      (switch-previous)
      (is (eq 'a (candidate-window seat)) "the newest is position 0"))))

(test switch-next-and-switch-previous-do-nothing-without-a-pending-switch
  (with-test-cancel-keys
    (let* ((seat (seat-in-mode '*test-keymap* :history '(a b c)))
           (*seat* seat))
      (is (null (switch-next)))
      (is (null (switch-previous)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat *bare-cell*))))
    (let ((wm (make-test-wm :seats '())))
      (is (null (run-command wm #'switch-next)))
      (is (null (run-command wm #'switch-previous))))))

(test leave-every-mode-returns-to-root
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (*test-keymap* (test-keymap))
           (one (seat-in-mode '*test-keymap* :history '(a b)))
           (two (seat-in-mode '*test-release-keymap* :history '(x y z)
                                                     :switch (switch-over '(x y z))))
           (gone (seat-in-mode '*test-keymap*))
           (wm (make-test-wm :seats (list one two gone))))
      (mark-seat-removed gone)
      (leave-every-mode wm)
      (is (eq '*root-keymap* (seat-keymap one)))
      (is (eq '*root-keymap* (seat-keymap two)))
      (is (null (seat-switch one)))
      (is (null (seat-switch two)))
      (is (null (seat-keymap gone)) "a removed seat was revived")
      ;; nothing was committed: the stored histories are as they were
      (is (equal '(a b) (seat-focus-history one *bare-cell*)))
      (is (equal '(x y z) (seat-focus-history two *bare-cell*))))))

;;; The effective history: while a switch is pending, a seat's focus reads as
;;; its history with the candidate raised, and the plan follows the primary seat.

(test preview-while-pending
  (with-zero-style
    (with-test-cancel-keys
      (let* ((*test-keymap* (test-keymap))
             (wm (make-test-wm :tree '(tabbed () a b) :area '(0 0 100 50) :focus '(b a)))
             (seat (first (wm-seats wm)))
             (cell (presented-cell wm)))
        ;; the stored history (a b) shows a; guards the fixture
        (is (equal '(a b) (seat-focus-history seat cell)))
        (is (fresh-visible-p wm 'a))
        (is (not (fresh-visible-p wm 'b)))
        ;; a pending switch makes b the candidate: focus and the fresh plan follow
        (setf (seat-keymap seat) '*test-keymap*
              (seat-gesture seat) (start-switch (history-in (seat-history seat) cell)))
        (is (eq 'b (seat-focus seat cell)))
        (is (placement-visible-p (plan-placement (fresh-plan wm) 'b)))
        (is (not (fresh-visible-p wm 'a)))
        ;; leaving without a commit restores the stored history, which never changed
        (leave-mode seat)
        (is (equal '(a b) (seat-focus-history seat cell)))
        (is (fresh-visible-p wm 'a))))))

(test secondary-seat-preview-moves-focus-only
  (with-zero-style
    (with-test-cancel-keys
      (let* ((*test-keymap* (test-keymap))
             (primary (make-seat :primary))
             (secondary (make-seat :secondary))
             (wm (make-test-wm :tree '(tabbed () a b) :area '(0 0 100 50) :focus '(b a)
                               :seats (list primary secondary)))
             (cell (presented-cell wm)))
        (focus-in-order secondary cell '(b a))
        (setf (seat-keymap secondary) '*test-keymap*
              (seat-gesture secondary) (start-switch (history-in (seat-history secondary)
                                                                cell)))
        (is (eq 'b (seat-focus secondary cell)))
        (is (eq 'a (seat-focus primary cell)))
        (is (fresh-visible-p wm 'a) "a secondary seat's preview moved the plan")
        (is (not (fresh-visible-p wm 'b)))))))

;;; The bindings-seat: made, watched and armed by RECONCILE-XKB-SEATS, destroyed in
;;; REAP-REMOVED-SEATS. Every test below records every request it sends. A seat's
;;; requests in one sequence run get_seat, watch, eat (the last eat request wins).

(defun fresh-xkb-seat ()
  "A river-xkb-bindings-seat-v1 object that is connected to nothing."
  (make-instance 'xkb-bindings:river-xkb-bindings-seat-v1))

(defun reconcile-sent (wm &key signals)
  "The xkb requests one RECONCILE-XKB-SEATS of WM sends, oldest first. SIGNALS
makes requests fail, as for REQUESTS-SENT."
  (requests-sent *xkb-requests* (lambda () (reconcile-xkb-seats wm)) :signals signals))

(test one-get-seat-per-seat
  (with-test-root ((test-keymap))
    (let* ((a (make-seat :seat-a))
           (b (make-seat :seat-b))
           (gone (make-seat :seat-gone))
           (wm (make-test-wm :seats (list a b gone))))
      (mark-seat-removed gone)
      (let ((first-sequence (reconcile-sent wm)))
        (is (equal '(:get-seat :get-seat) (kinds first-sequence)))
        ;; each get_seat names the global and its own seat, and the fresh object
        ;; it was given is what the seat stores
        (loop for seat in (list a b)
              for request in first-sequence
              do (is (equal (list :get-seat :xkb-bindings (seat-xkb-seat seat)
                                  (seat-proxy seat))
                            request))))
      (is (typep (seat-xkb-seat a) 'xkb-bindings:river-xkb-bindings-seat-v1))
      (is (typep (seat-xkb-seat b) 'xkb-bindings:river-xkb-bindings-seat-v1))
      (is (not (eq (seat-xkb-seat a) (seat-xkb-seat b))))
      (is (null (seat-xkb-seat gone)) "a removed seat got a bindings-seat")
      ;; a second get_seat on a live seat kills the connection
      (is (null (reconcile-sent wm))))))

(test watch-sent-only-on-change
  (with-test-root ((test-keymap))
    (let* ((seat (seat-in-mode '*test-release-keymap*))
           (wm (make-test-wm :seats (list seat))))
      (let* ((first-sequence (reconcile-sent wm))
             (xkb (seat-xkb-seat seat)))
        (is (equal (list (list :get-seat :xkb-bindings xkb :seat-proxy)
                         (list :watch-modifiers xkb *super*)
                         (list :ensure-eaten xkb))
                   first-sequence))
        (is (eql *super* (seat-watched seat)))
        ;; the mask is the same again: only the eat request is sent
        (is (equal (list (list :ensure-eaten xkb)) (reconcile-sent wm)))
        ;; the mode ends: the mask drops to 0 and the eat is cancelled
        (enter-mode seat '*root-keymap*)
        (is (equal (list (list :watch-modifiers xkb 0) (list :cancel-eaten xkb))
                   (reconcile-sent wm)))
        (is (eql 0 (seat-watched seat)))))))

(test known-follows-watch
  ;; design § Mode transitions, the `known` table. The root keymap enters an
  ;; on-release keymap, so root watches Super.
  (with-test-root ((test-keymap "Super+Tab" '*test-release-keymap*))
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat))))
      ;; startup, no update yet: Super is not known, so the mode stays
      (enter-mode seat '*test-release-keymap*)
      (is (eq '*test-release-keymap* (seat-keymap seat)) "row 1 left at once")
      (leave-mode seat)
      ;; Super watched since root, an update said down: the mode stays
      (reconcile-sent wm)
      (is (eql *super* (seat-watched seat)))
      (is (eql 0 (seat-known seat)) "a watch is not a sample")
      (modifiers-changed seat *super*)
      (is (eql *super* (seat-known seat)))
      (enter-mode seat '*test-release-keymap*)
      (is (eq '*test-release-keymap* (seat-keymap seat)) "row 2 left at once")
      (leave-mode seat)
      ;; the update said up: the mode leaves at once, committing
      (modifiers-changed seat 0)
      (enter-mode seat '*test-release-keymap*)
      (is (eq '*root-keymap* (seat-keymap seat)) "row 3 stayed"))
    ;; Super dropped by a sticky mode, released, watched again in root
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat))))
      (reconcile-sent wm)
      (modifiers-changed seat *super*)
      (let ((*test-sticky-keymap* *test-sticky-keymap*))
        (enter-mode seat '*test-sticky-keymap*)
        (reconcile-sent wm)
        (is (eql 0 (seat-watched seat)))
        (is (eql 0 (seat-known seat)) "the dropped bit stayed known")
        ;; Super is released while unwatched: orrery is not told
        (setf (seat-modifiers seat) 0)
        (leave-mode seat)
        (reconcile-sent wm)
        (is (eql *super* (seat-watched seat)))
        (is (eql 0 (seat-known seat)) "the re-watched bit became known")
        (enter-mode seat '*test-release-keymap*)
        (is (eq '*test-release-keymap* (seat-keymap seat)) "row 4 left at once")
        ;; a cancel key leaves it: F12 with the held Super ORed in (DEC-054)
        (let ((cancel (lookup (seat-active-keymap seat) "Super+F12")))
          (is (not (null cancel)) "the mode has no cancel key")
          (when cancel
            (run-command-as wm seat cancel)
            (is (eq '*root-keymap* (seat-keymap seat)))))))))

(test drag-watched-modifiers-join-the-mask
  (let ((watched (logior (modifier-bits "Alt") (modifier-bits "Shift"))))
    (with-test-root ((test-keymap))
      (let* ((seat (seat-in-mode '*test-release-keymap*))
             (move (make-drag :kind :move :cell :cell :window 'a :start '(0 . 0)
                              :plan (make-plan)))
             (wm (make-test-wm :seats (list seat))))
        ;; the mode watches Super, the running :move adds Alt and Shift
        (setf (seat-drag seat) move)
        (let ((sent (reconcile-sent wm)))
          (is (equal (list (list :watch-modifiers (seat-xkb-seat seat)
                                 (logior *super* watched)))
                     (calls-named :watch-modifiers sent))
              "the drag's Alt and Shift did not join the mode's Super"))
        ;; the drag ends to NIL: the next reconcile drops them, keeping Super
        (setf (seat-drag seat) nil)
        (is (equal (list (list :watch-modifiers (seat-xkb-seat seat) *super*))
                   (calls-named :watch-modifiers (reconcile-sent wm)))
            "they stayed watched after the drag ended")
        ;; a slot holding :ending is not a running :move either
        (setf (seat-drag seat) move)
        (reconcile-sent wm)
        (setf (seat-drag seat) :ending)
        (is (equal (list (list :watch-modifiers (seat-xkb-seat seat) *super*))
                   (calls-named :watch-modifiers (reconcile-sent wm)))
            "a slot holding :ending watched them")))))

(test pressed-modifiers-seed-the-watch-within-the-mask
  (let* ((alt (modifier-bits "Alt"))
         (ctrl (modifier-bits "Ctrl")))
    (with-test-root ((test-keymap))
      (let* ((*test-release-keymap*
               (empty-keymap :exit '(:release "Super" "Alt")))
             (seat (seat-in-mode '*test-release-keymap*))
             (wm (make-test-wm :seats (list seat))))
        ;; Alt is named in the mask, Super is another bit of it, Ctrl is outside it
        (setf (seat-pressed-modifiers seat) (logior alt ctrl))
        (reconcile-sent wm)
        (is (eql (logior *super* alt) (seat-watched seat)))
        (is (eql (logior *super* alt) (seat-known seat))
            "known did not gain every bit the watch asks for")
        (is (eql alt (seat-modifiers seat))
            "Alt was not down and the watched Super not up")
        (is (zerop (logand ctrl (seat-known seat)))
            "a named bit outside the mask became known")
        (is (zerop (logand ctrl (seat-modifiers seat)))
            "a named bit outside the mask changed the modifiers")
        (is (null (seat-pressed-modifiers seat))
            "the seed was not consumed")))))

(test no-pressed-modifiers-seed-from-a-refused-grab
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (press (parse-key "Super+MouseLeft")))
      (flet ((press-now ()
               (let ((*wm* wm))
                 (requests-sent *manage-requests*
                                (lambda ()
                                  (funcall (press-work
                                            seat press #'drag-under-pointer)))))))
        ;; over no window: the grab is refused, so nothing is stored
        (setf (seat-pointer-position seat) '(-5 . -5))
        (press-now)
        (is (null (seat-drag seat)) "fixture: the refused grab started a drag")
        (is (null (seat-pressed-modifiers seat))
            "a refused grab stored pressed modifiers")
        ;; a press that starts a drag stores the button's modifiers
        (setf (seat-pointer-position seat) *grab-point*)
        (press-now)
        (is (drag-p (seat-drag seat)) "fixture: the grab did not start")
        (is (eql (button-modifiers press) (seat-pressed-modifiers seat))
            "the grab did not store the press's modifiers")))))

(test alt-held-p-reads-unknown-alt-as-up
  (let ((alt (modifier-bits "Alt")))
    (let ((seat (make-seat :seat-proxy)))
      (setf (seat-modifiers seat) alt (seat-known seat) 0)
      (is-false (alt-held-p seat)
                "Alt down in modifiers but not known read as held")
      (setf (seat-known seat) alt)
      (is-true (alt-held-p seat) "known and down")
      (setf (seat-modifiers seat) 0)
      (is-false (alt-held-p seat) "known and up"))))

(test eat-request-each-sequence
  (with-test-root ((test-keymap))
    (let* ((*test-keymap* (test-keymap))
           (seat (seat-in-mode '*test-keymap*))
           (wm (make-test-wm :seats (list seat))))
      (is (equal '(:get-seat :ensure-eaten) (kinds (reconcile-sent wm))))
      (is (seat-eating-p seat))
      (is (equal '(:ensure-eaten) (kinds (reconcile-sent wm))))
      (is (equal '(:ensure-eaten) (kinds (reconcile-sent wm))))
      ;; the mode ends: one cancel, then nothing
      (leave-mode seat)
      (is (equal '(:cancel-eaten) (kinds (reconcile-sent wm))))
      (is (not (seat-eating-p seat)))
      (is (null (reconcile-sent wm))))
    ;; at root from the start, and in a mode that does not eat: nothing but get_seat
    (dolist (keymap-symbol '(*root-keymap* *test-quiet-keymap*))
      (let* ((seat (seat-in-mode keymap-symbol))
             (wm (make-test-wm :seats (list seat))))
        (is (equal '(:get-seat) (kinds (reconcile-sent wm))) "~S" keymap-symbol)
        (is (null (reconcile-sent wm)) "~S" keymap-symbol)
        (is (not (seat-eating-p seat)))))))

;;; A failed send is not tried again: each slot is written before its request,
;;; so the next sequence sees the request as made.

(test failed-get-seat-not-resent
  (with-test-root ((test-keymap))
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat))))
      (is (equal '(:get-seat :error)
                 (kinds (reconcile-sent wm :signals '((:get-seat 1))))))
      ;; a second get_seat on a live seat kills the connection
      (is (null (reconcile-sent wm))))))

(test failed-cancel-not-resent
  (with-test-root ((test-keymap))
    (let* ((*test-keymap* (test-keymap))
           (seat (seat-in-mode '*test-keymap*))
           (wm (make-test-wm :seats (list seat))))
      (reconcile-sent wm)
      (leave-mode seat)
      (is (equal '(:cancel-eaten :error)
                 (kinds (reconcile-sent wm :signals '(:cancel-eaten)))))
      (is (null (reconcile-sent wm))))))

(test failed-watch-not-resent
  ;; root enters an on-release keymap, so root watches Super
  (with-test-root ((test-keymap "Super+Tab" '*test-release-keymap*))
    (let* ((seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat))))
      (is (equal '(:get-seat :watch-modifiers :error)
                 (kinds (reconcile-sent wm :signals '(:watch-modifiers)))))
      (is (eql *super* (seat-watched seat)))
      (is (null (reconcile-sent wm))))))

(test reap-destroys-bindings-seat-first
  (with-test-root ((test-keymap))
    (let ((recorded (append *xkb-requests*
                            '((:destroy-seat . rwm:river-seat-v1-destroy)))))
      ;; a removed seat with a bindings-seat: it goes just before the seat proxy,
      ;; with no cancel even though eating was armed
      (let* ((live (make-seat :seat-live))
             (gone (make-seat :seat-gone))
             (xkb (fresh-xkb-seat))
             (wm (make-test-wm :seats (list live gone))))
        (setf (seat-xkb-seat gone) xkb
              (seat-eating-p gone) t)
        (mark-seat-removed gone)
        (is (equal (list (list :destroy-xkb-seat xkb) (list :destroy-seat :seat-gone))
                   (requests-sent recorded (lambda () (reap-removed-seats wm)))))
        (is (null (seat-xkb-seat gone)))
        (is (equal (list live) (wm-seats wm))))
      ;; a removed seat with none: the seat proxy only
      (let* ((gone (make-seat :seat-gone))
             (wm (make-test-wm :seats (list gone))))
        (mark-seat-removed gone)
        (is (equal '((:destroy-seat :seat-gone))
                   (requests-sent recorded (lambda () (reap-removed-seats wm)))))
        (is (null (wm-seats wm)))))))

(test xkb-seat-handlers-only-post
  (with-test-root ((test-keymap))
    (let* ((*test-keymap* (test-keymap))
           (proxy (fresh-xkb-seat))
           (stranger (fresh-xkb-seat))
           (seat (seat-in-mode '*test-keymap* :watched *super*))
           (wm (make-test-wm :seats (list seat))))
      (setf (seat-xkb-seat seat) proxy)
      ;; a key river ate: the handler posts, and the one-shot mode ends when it runs
      (let ((message (posted-message-of
                      wm (lambda ()
                           (xkb-bindings:river-xkb-bindings-seat-v1-ate-unbound-key
                            proxy)))))
        (is (eq '*test-keymap* (seat-keymap seat)) "the handler changed the seat")
        (when (functionp message)
          (funcall message)
          (is (eq '*root-keymap* (seat-keymap seat)))))
      ;; a modifiers update: the handler posts, and the message records new and known.
      ;; River's bitfields arrive unmarshalled, as (bits . keywords).
      (let ((message (posted-message-of
                      wm (lambda ()
                           (xkb-bindings:river-xkb-bindings-seat-v1-modifiers-update
                            proxy (rwm:river-seat-v1-unmarshal-modifiers 0)
                            (rwm:river-seat-v1-unmarshal-modifiers *super*))))))
        (is (eql 0 (seat-modifiers seat)) "the handler changed the seat")
        (when (functionp message)
          (funcall message)
          (is (eql *super* (seat-modifiers seat)))
          (is (eql *super* (seat-known seat)))))
      ;; a proxy no seat holds posts nothing
      (is (null (posted-by-river
                 wm (lambda ()
                      (xkb-bindings:river-xkb-bindings-seat-v1-ate-unbound-key stranger)
                      (xkb-bindings:river-xkb-bindings-seat-v1-modifiers-update
                       stranger (rwm:river-seat-v1-unmarshal-modifiers 0)
                       (rwm:river-seat-v1-unmarshal-modifiers *super*)))))
          "a stranger posted work"))))

(test river-seat-pointer-position-only-posts
  ;; SL-012 design § Events and adapters: the handler changes no state; the
  ;; posted message records the position on the seat.
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (stranger (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat))))
    (let ((message (posted-message-of
                    wm (lambda () (rwm:river-seat-v1-pointer-position proxy 123 321)))))
      (is (null (seat-pointer-position seat)) "the handler changed the seat")
      (when (functionp message)
        (run-command wm message)
        (is (equal '(123 . 321) (seat-pointer-position seat)))))
    ;; a proxy no seat holds posts nothing
    (is (null (posted-by-river
               wm (lambda () (rwm:river-seat-v1-pointer-position stranger 5 6))))
        "a stranger posted work")))

(test manage-runs-xkb-seats-between-bindings-and-reap
  ;; design § The bindings-seat: reconcile-bindings, then reconcile-xkb-seats, then
  ;; the reap of removed seats. Every request manage sends is recorded.
  (with-test-root ((test-keymap "Super+x" 'focus-next))
    (let* ((live (make-seat :seat-live))
           (gone (make-seat :seat-gone))
           (wm (make-test-wm :seats (list live gone))))
      (mark-seat-removed gone)
      (is (equal '(:get-binding :enable-binding :get-seat :destroy-seat)
                 (kinds (manage-sent wm)))))))

;;; The cursor theme: *CURSOR-THEME* reaches each live seat once per value, and
;;; only where river_seat_v1 offers set_xcursor_theme (version 2). Every test
;;; below binds *CURSOR-THEME* with LET and records every request it sends. A
;;; seat's slot holds the theme it was sent before the request goes out, so a
;;; sequence sends a theme once and a failed send is not tried again.

(defun versioned-seat (&optional (version 2))
  "A live seat whose proxy answers VERSION, as one river bound at that version
of river_seat_v1 does."
  (make-seat (make-instance 'versioned-proxy :version version)))

(defun cursor-theme-sent (wm)
  "The xcursor-theme requests one RECONCILE-CURSOR-THEMES of WM sends, oldest
first. A warning it signals is recorded as (:warning text), as REQUESTS-SENT
does."
  (requests-sent (list (cons :set-xcursor-theme 'rwm:river-seat-v1-set-xcursor-theme))
                 (lambda () (reconcile-cursor-themes wm))))

(test a-set-theme-is-sent-once-to-each-live-seat
  (let* ((*cursor-theme* '("Adwaita" . 32))
         (a (versioned-seat))
         (b (versioned-seat))
         (gone (versioned-seat))
         (wm (make-test-wm :seats (list a b gone))))
    (mark-seat-removed gone)
    (is (equal (list (list :set-xcursor-theme (seat-proxy a) "Adwaita" 32)
                     (list :set-xcursor-theme (seat-proxy b) "Adwaita" 32))
               (cursor-theme-sent wm))
        "expected one request per live seat, and none for a removed one")
    ;; the slot is written before the request, so the record is the new theme
    (is (equal '("Adwaita" . 32) (seat-sent-cursor-theme a)))
    (is (null (seat-sent-cursor-theme gone)) "a removed seat recorded a theme")
    (is (null (cursor-theme-sent wm)) "the theme was sent again")))

(test a-changed-theme-is-sent-again
  (let* ((*cursor-theme* '("Adwaita" . 32))
         (proxy (make-instance 'versioned-proxy :version 2))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat))))
    (is (equal (list (list :set-xcursor-theme proxy "Adwaita" 32))
               (cursor-theme-sent wm)))
    (is (null (cursor-theme-sent wm)) "the same theme was sent again")
    ;; a new size for the same theme is a change too
    (let ((*cursor-theme* '("Adwaita" . 48)))
      (is (equal (list (list :set-xcursor-theme proxy "Adwaita" 48))
                 (cursor-theme-sent wm))
          "the new size was not sent")
      (is (equal '("Adwaita" . 48) (seat-sent-cursor-theme seat)))
      (is (null (cursor-theme-sent wm)) "the theme was sent again"))))

(test a-nil-theme-sends-nothing-and-records-nil
  ;; river keeps the last theme it was sent until it restarts, so NIL restores
  ;; nothing; it is recorded all the same, and the sequence stays quiet.
  (let* ((*cursor-theme* '("Adwaita" . 32))
         (seat (versioned-seat))
         (wm (make-test-wm :seats (list seat))))
    (is (= 1 (length (cursor-theme-sent wm))) "fixture: no theme was sent")
    (let ((*cursor-theme* nil))
      (is (null (cursor-theme-sent wm)) "a NIL theme sent a request")
      (is (null (seat-sent-cursor-theme seat)) "the slot still holds the theme")
      (is (null (cursor-theme-sent wm)) "the NIL theme was recorded again"))))

(test a-seat-below-version-2-warns-once-and-sends-nothing
  (let* ((*cursor-theme* '("Adwaita" . 32))
         (seat (versioned-seat 1))
         (wm (make-test-wm :seats (list seat)))
         (sent (cursor-theme-sent wm)))
    (is (equal '(:warning) (kinds sent)) "expected one warning, got ~S" sent)
    (let ((text (second (first sent))))
      (is (and text (search "2" text))
          "the warning does not name the version that offers the theme: ~S" sent))
    ;; the slot is recorded before the warning's decision, so neither comes again
    (is (equal '("Adwaita" . 32) (seat-sent-cursor-theme seat)))
    (is (null (cursor-theme-sent wm)) "the warning was repeated")))

(test manage-sends-the-cursor-theme
  ;; EX-2: MANAGE runs the cursor-theme reconcile after the bindings-seat step,
  ;; so one sequence carries the theme. The request table is *MANAGE-REQUESTS*'.
  (with-test-root ((test-keymap))
    (let* ((*cursor-theme* '("Adwaita" . 32))
           (seat (versioned-seat))
           (wm (make-test-wm :seats (list seat))))
      (is (equal (list (list :set-xcursor-theme (seat-proxy seat) "Adwaita" 32))
                 (calls-named :set-xcursor-theme (manage-sent wm)))
          "manage sent no cursor theme"))))

;;; The two-phase stop (design § Stopping): END-SESSION marks :requested; the next
;;; MANAGE leaves every mode and cancels eating before any ordinary step, then asks
;;; for another; that one sends stop and nothing after it.

(defun armed-seat (&key (watched 0))
  "A live seat in *TEST-KEYMAP*, an eating mode, with a bindings-seat and eating
armed."
  (let ((seat (seat-in-mode '*test-keymap* :watched watched)))
    (setf (seat-xkb-seat seat) (fresh-xkb-seat)
          (seat-eating-p seat) t)
    seat))

(defun hold-cancel-keys (seat)
  "Make SEAT hold the binding objects the test cancel keys ask for in a mode, so
a reconcile of SEAT in its mode creates none; return SEAT."
  (hold-key (hold-key seat "F12" :held-f12) "Ctrl+F12" :held-ctrl-f12))

(defun wm-with-new-window (seat)
  "A WM with SEAT, an output river has sized, and one window river has just
announced, so the ordinary steps of a manage sequence adopt the window, size it
and send its focus on SEAT. Those steps read the manage config: call it, and run
the sequences, inside WITH-MANAGE-CONFIG."
  (let ((wm (make-test-wm :seats (list seat) :area '(0 0 100 50))))
    (push (make-window :window :window-node) (wm-windows wm))
    wm))

(defun post-end-session (wm)
  "Post to WM's mailbox the work a stop command does."
  (post (wm-mailbox wm) (lambda () (end-session wm))))

(test cancel-eating-only-armed-seats
  (with-test-root ((test-keymap))
    (let* ((*test-keymap* (test-keymap))
           (armed (armed-seat :watched *super*))
           (unarmed (seat-in-mode '*test-keymap*))
           (gone (armed-seat))
           (wm (make-test-wm :seats (list armed unarmed gone))))
      (setf (seat-xkb-seat unarmed) (fresh-xkb-seat))
      (mark-seat-removed gone)
      ;; exactly one cancel, on the armed seat's bindings-seat, and no watch: the
      ;; applier clears eating-p itself, so clearing it first would send nothing
      (is (equal (list (list :cancel-eaten (seat-xkb-seat armed)))
                 (requests-sent *xkb-requests* (lambda () (cancel-eating wm)))))
      (is (not (seat-eating-p armed)))
      (is (eql *super* (seat-watched armed)))
      (is (seat-eating-p gone) "a removed seat was cancelled")
      ;; a second call has nothing left to cancel
      (is (null (requests-sent *xkb-requests* (lambda () (cancel-eating wm))))))
    ;; a failed send on one seat is contained: reported, and the next armed seat
    ;; still gets its cancel; neither is tried again
    (let* ((failing (armed-seat))
           (next (armed-seat))
           (wm (make-test-wm :seats (list failing next)))
           (sent (requests-sent *xkb-requests* (lambda () (cancel-eating wm))
                                :signals '((:cancel-eaten 1)))))
      (is (equal '(:cancel-eaten :contained :cancel-eaten) (kinds sent)))
      (is (equal (list (seat-xkb-seat failing) (seat-xkb-seat next))
                 (mapcar #'second (remove :contained sent :key #'first))))
      (is (notany #'seat-eating-p (list failing next)))
      (is (null (requests-sent *xkb-requests* (lambda () (cancel-eating wm))))))))

(test end-session-marks-requested
  (with-test-root ((test-keymap))
    (let ((wm (make-test-wm)))
      (is (null (wm-stopping wm)))
      (is (null (requests-sent *manage-requests* (lambda () (end-session wm)))))
      (is (eq :requested (wm-stopping wm)))
      ;; a second call changes nothing, from any phase
      (end-session wm)
      (is (eq :requested (wm-stopping wm)))
      (setf (wm-stopping wm) :leaving)
      (is (null (requests-sent *manage-requests* (lambda () (end-session wm)))))
      (is (eq :leaving (wm-stopping wm))))))

(test stop-takes-two-sequences
  (with-test-root ((test-keymap "Super+x" 'focus-next))
    (with-manage-config
      (let* ((*test-keymap* (test-keymap))
             (seat (armed-seat))
             (wm (wm-with-new-window seat)))
        (is (null (requests-sent *manage-requests* (lambda () (end-session wm))))
            "end-session sent a request")
        (is (eq :requested (wm-stopping wm)))
        ;; first sequence: the cancel before any ordinary step's request, then the
        ;; request for the next sequence, and no stop. Then the ordinary steps in
        ;; their order: adopt the new window, make the seat's root key, size the
        ;; window, send the seat's focus on it. Reconcile of the bindings-seat sends
        ;; nothing: the seat is at root and not eating.
        (is (equal '(:cancel-eaten :manage-dirty
                     :set-tiled :use-ssd :set-capabilities :get-binding
                     :enable-binding :propose-dimensions :focus)
                   (kinds (manage-sent wm))))
        (is (eq :leaving (wm-stopping wm)))
        (is (eq '*root-keymap* (seat-keymap seat)))
        (is (not (seat-eating-p seat)))
        ;; second sequence: stop and nothing after it
        (is (equal '(:stop) (kinds (manage-sent wm))))
        (is (eq :stopped (wm-stopping wm)))
        ;; third: nothing
        (is (null (manage-sent wm)))))))

(test stop-undoes-later-mode-message
  (with-test-root ((test-keymap))
    (let* ((*test-keymap* (test-keymap))
           (seat (make-seat :seat-proxy))
           (wm (make-test-wm :seats (list seat))))
      (setf (seat-xkb-seat seat) (fresh-xkb-seat))
      (post-end-session wm)
      (post (wm-mailbox wm) (lambda () (enter-mode seat '*test-keymap*)))
      (let ((sent (kinds (manage-sent wm))))
        (is (eq '*root-keymap* (seat-keymap seat)) "the later message left the mode in")
        (is (eq :leaving (wm-stopping wm)))
        (is (not (member :ensure-eaten sent)) "the mode reached river: ~S" sent)
        (is (not (member :stop sent)))))))

(test stopping-sequence-sends-only-stop
  (with-test-root ((test-keymap "Super+x" 'focus-next))
    (with-manage-config
      (let* ((*test-keymap* (test-keymap))
             (seat (make-seat :seat-proxy))
             (wm (wm-with-new-window seat)))
        (setf (seat-xkb-seat seat) (fresh-xkb-seat))
        (post-end-session wm)
        (manage-sent wm)
        (is (eq :leaving (wm-stopping wm)))
        (is (seat-focus seat (presented-cell wm))
            "the seat focuses no window, so no step would send")
        ;; the stopping sequence runs no message and no ordinary step, so nothing
        ;; reaches river but the stop: no binding, no size, no focus
        (post (wm-mailbox wm) (lambda () (enter-mode seat '*test-keymap*)))
        (is (equal '(:stop) (kinds (manage-sent wm))))
        (is (eq '*root-keymap* (seat-keymap seat)) "the message ran")
        (is (eq :stopped (wm-stopping wm)))))))

(test contained-stop-failure
  ;; (a) the cancel fails: reported, still :leaving, the ordinary steps still run
  ;; (reconcile-bindings makes the seat's root key), and the failed cancel is not
  ;; tried again
  (with-test-root ((test-keymap "Super+x" 'focus-next))
    (let* ((*test-keymap* (test-keymap))
           (seat (armed-seat))
           (wm (make-test-wm :seats (list seat))))
      (post-end-session wm)
      (is (equal '(:cancel-eaten :contained :manage-dirty :get-binding :enable-binding)
                 (kinds (manage-sent wm :signals '(:cancel-eaten)))))
      (is (eq :leaving (wm-stopping wm)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (reconcile-sent wm)))))
  (with-test-root ((test-keymap))
    (let ((*test-keymap* (test-keymap)))
      ;; (b) leave-every-mode fails: the seat stays in its eating mode, so the same
      ;; sequence's reconcile arms eating again, after the cancel (C-203)
      (let* ((seat (hold-cancel-keys (armed-seat)))
             (wm (make-test-wm :seats (list seat))))
        (post-end-session wm)
        (call-with-definitions
         (list (cons 'leave-every-mode
                     (lambda (wm)
                       (declare (ignore wm))
                       (error "orrery test: leave-every-mode was made to fail."))))
         (lambda ()
           (is (equal '(:contained :cancel-eaten :manage-dirty :ensure-eaten)
                      (kinds (manage-sent wm))))))
        (is (eq :leaving (wm-stopping wm)))
        (is (eq '*test-keymap* (seat-keymap seat)))
        (is (seat-eating-p seat))))))

(test clear-focus-is-sent-once-when-the-last-window-is-reaped
  (with-test-root ((test-keymap "Super+x" 'focus-next))
    (with-manage-config
      (let* ((seat (make-seat :seat-proxy))
             (wm (wm-with-new-window seat))
             (window (first (wm-windows wm))))
        (is (member :focus (kinds (manage-sent wm))) "the seat never focused the window")
        (setf (window-closed-p window) t)
        (is (equal '(:clear-focus) (remove-if-not (lambda (kind) (eq :clear-focus kind))
                                                  (kinds (manage-sent wm))))
            "the focus went to nil and river was not told once")
        (is (null (seat-focus seat (presented-cell wm))))
        (is (null (manage-sent wm)) "a later sequence sent again")))))

;;; *PRESS*: the key or button whose binding is running its target (SL-012).

(defun press-seen-by (designator-string)
  "The values *PRESS* takes while the target bound to DESIGNATOR-STRING runs, when
a fresh seat's binding object for it is pressed."
  (let* ((seen '())
         (*root-keymap* (test-keymap designator-string
                                     (lambda () (push *press* seen))))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding designator-string proxy))
         (wm (make-test-wm :seats (list seat)))
         (work (press-binding wm proxy)))
    (when (functionp work) (run-command wm work))
    (reverse seen)))

(test a-button-press-binds-press-to-the-button
  (is (equalp (list (make-button 272 64))
              (press-seen-by "Super+MouseLeft"))))

(test a-key-press-binds-press-to-the-key
  (is (equalp (list (make-key #x78 64))
              (press-seen-by "Super+x"))))

(test press-is-nil-outside-a-press-and-restored-after-an-error
  (let* ((button (make-button 272 64))
         (seat (make-seat :seat-a))
         (*wm* (make-test-wm :seats (list seat)))
         (seen '())
         (failing (lambda ()
                    (push *press* seen)
                    (error "orrery test: the target fails"))))
    (is (null *press*) "*press* is bound outside a press")
    (is (= 1 (length (reported-text
                      (lambda () (orrery.wm::run-target seat failing button)))))
        "the failing target was not reported once")
    (is (equalp (list button) seen) "the target saw ~S" seen)
    (is (null *press*) "*press* stayed bound after an error: ~S" *press*)
    (orrery.wm::run-target seat (lambda () (push *press* seen)) (parse-key "Super+x"))
    (is (equalp (list (parse-key "Super+x") button) seen))
    (is (null *press*))))

(defun fresh-pointer-binding-proxy ()
  "A river-pointer-binding-v1 object that is connected to nothing."
  (make-instance 'rwm:river-pointer-binding-v1))

(test pointer-pressed-handler-posts-work
  (let* ((log (make-log))
         (*root-keymap* (test-keymap "Super+MouseLeft" (recorder :a log)))
         (proxy (fresh-pointer-binding-proxy))
         (seat (seat-holding "Super+MouseLeft" proxy))
         (wm (make-test-wm :seats (list seat)))
         (stranger (fresh-pointer-binding-proxy)))
    (let ((message (posted-message-of
                    wm (lambda () (rwm:river-pointer-binding-v1-pressed proxy)))))
      (is (zerop (length log)) "the handler ran the command itself: ~S" (log-names log))
      (when (functionp message)
        (run-command wm message)
        (is (equal '(:a) (log-names log)) "the posted message ran ~S" (log-names log))
        (is (eq seat (cdr (aref log 0))) "*seat* was ~S, not the pressed seat"
            (cdr (aref log 0)))))
    ;; a proxy no seat holds posts nothing
    (is (null (posted-by-river
               wm (lambda () (rwm:river-pointer-binding-v1-pressed stranger))))
        "a stranger's press posted work")))

;;; Taking focus and clicking (SL-012 PHASE-03, ISS-007). TAKE-FOCUS is the
;;; user's request, so SEND-FOCUS sends it even when the focus is unchanged; a
;;; passive FOCUS-WINDOW stays silent. What river is sent is read through
;;; FOCUS-SENT, the requests of one SEND-FOCUS; each window's proxy is its name.

(defun click-wm (&key switch)
  "A WM whose cell holds windows a, b and c, its one seat (proxy :seat) focused
on c with history (c b a), and the focus already sent. With SWITCH the seat is in
a mode with a pending switch over that history: it previews b, and that is sent."
  (let* ((windows (windows-by-name 'a 'b 'c))
         (wm (make-test-wm :tree (sublis windows '(share-h () a b c))
                           :focus (sublis windows '(a b c))))
         (seat (first (wm-seats wm))))
    (when switch
      (setf (seat-keymap seat) '*test-release-keymap*
            (seat-gesture seat) (switch-over (mapcar (lambda (name) (window-in wm name))
                                                    '(c b a))
                                            (presented-cell wm))))
    (focus-sent wm)
    wm))

(defun click-sent (wm name)
  "The requests the next SEND-FOCUS of WM sends after a click on its window NAME."
  (run-command wm #'click-focus (first (wm-seats wm)) (window-in wm name))
  (focus-sent wm))

(defun focus-name (wm)
  "The proxy of the window the primary seat of WM has in focus."
  (window-proxy (primary-focus wm)))

(test take-focus-sends-focus-that-has-not-changed
  (let* ((wm (click-wm))
         (seat (first (wm-seats wm))))
    (take-focus seat (window-in wm 'c) wm)
    (is (equal '((:focus :seat c)) (focus-sent wm))
        "a user's request for the focused window sent nothing (ISS-007)")
    (is (null (focus-sent wm)) "the focus was sent again with no new request")))

(test passive-focus-on-the-focused-window-sends-nothing
  (let* ((wm (click-wm))
         (seat (first (wm-seats wm))))
    (setf (seat-focus seat (presented-cell wm)) (window-in wm 'c))
    (is (null (focus-sent wm)))))

(test a-click-in-the-presented-cell-focuses-and-sends
  (let ((wm (click-wm)))
    (is (equal '((:focus :seat a)) (click-sent wm 'a)))
    (is (eq 'a (focus-name wm)))
    (is (equal '((:focus :seat a)) (click-sent wm 'a))
        "a click on the focused window sent nothing")))

(test a-click-on-a-window-of-another-cell-changes-nothing
  (let* ((windows (windows-by-name 'a 'b 'x 'y))
         (wm (make-test-wm :tree (sublis windows '(share-h () a b))
                           :focus (sublis windows '(a b))
                           :contexts (list (list :tree (sublis windows '(share-h () x y))
                                                 :focus (sublis windows '(y))))))
         (seat (first (wm-seats wm)))
         (history (progn (focus-sent wm) (seat-stored-history seat))))
    (run-command wm #'click-focus seat (cdr (assoc 'x windows)))
    (run-command wm #'click-focus seat (adopted-window 'nowhere :nowhere-node))
    (is (null (focus-sent wm)))
    (is (eq history (seat-stored-history seat)))))

(test a-click-during-a-pending-switch-discards-it-without-commit
  (let* ((wm (click-wm :switch t))
         (seat (first (wm-seats wm)))
         (cell (presented-cell wm)))
    (is (eq 'b (focus-name wm)) "fixture: the switch previews b")
    (is (equal '((:focus :seat a)) (click-sent wm 'a)))
    (is (null (seat-switch seat)))
    (is (eq '*root-keymap* (seat-keymap seat)) "the seat is not at root")
    (is (equal '(a c b) (mapcar #'window-proxy (seat-focus-history seat cell)))
        "the switch's candidate was committed")))

(test a-click-without-a-pending-switch-keeps-the-mode
  (let* ((wm (click-wm))
         (seat (first (wm-seats wm))))
    (setf (seat-keymap seat) '*test-release-keymap*)
    (is (equal '((:focus :seat a)) (click-sent wm 'a)))
    (is (eq '*test-release-keymap* (seat-keymap seat)))))

(test a-click-for-a-removed-seat-does-nothing
  (let* ((wm (click-wm))
         (seat (first (wm-seats wm)))
         (history (seat-stored-history seat)))
    (mark-seat-removed seat)
    (run-command wm #'click-focus seat (window-in wm 'a))
    (is (eq history (seat-stored-history seat)))
    (is (null (focus-sent wm)))))

(test a-click-voids-the-selection
  (let* ((wm (outline-wm))
         (seat (first (wm-seats wm))))
    (run-command-as wm seat #'select-parent)
    (is-true (selected-container wm) "fixture: a container is selected")
    (run-command wm #'click-focus seat 'c)
    (is (null (selected-container wm))
        "the selection survived a click on the window it was made for")))

(test a-committing-leave-mode-sends-focus-that-has-not-changed
  (let* ((wm (click-wm :switch t))
         (seat (first (wm-seats wm))))
    (leave-mode seat :commit t)
    (is (equal '((:focus :seat b)) (focus-sent wm))
        "committing the previewed window sent nothing")))

(test a-committing-leave-mode-with-no-switch-sends-focus
  (let* ((wm (click-wm))
         (seat (first (wm-seats wm))))
    (setf (seat-keymap seat) '*test-release-keymap*)
    (leave-mode seat :commit t)
    (is (equal '((:focus :seat c)) (focus-sent wm)))))

;;; The river_seat_v1 window_interaction adapter: it changes no state; the
;;; posted message focuses.

(test river-seat-window-interaction-only-posts
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (a (adopted-window (make-instance 'rwm:river-window-v1) :a-node))
         (b (adopted-window (make-instance 'rwm:river-window-v1) :b-node))
         (seat (make-seat proxy))
         (wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a b)
                           :seats (list seat))))
    (register-windows wm a b)
    (let ((message (posted-message-of
                    wm (lambda ()
                         (rwm:river-seat-v1-window-interaction
                          proxy (window-proxy a))))))
      (is (eq b (primary-focus wm)) "the handler changed the focus")
      (when (functionp message)
        (run-command wm message)
        (is (eq a (primary-focus wm)))))
    ;; a seat or a window the WM does not hold posts nothing
    (is (null (posted-by-river
               wm (lambda ()
                    (rwm:river-seat-v1-window-interaction
                     (make-instance 'rwm:river-seat-v1) (window-proxy a))
                    (rwm:river-seat-v1-window-interaction
                     proxy (make-instance 'rwm:river-window-v1)))))
        "a stranger posted work")))

(test river-seat-shell-surface-interaction-only-posts
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat)))
         (surface :strip-surface))
    (let ((message (posted-message-of
                    wm (lambda ()
                         (rwm:river-seat-v1-shell-surface-interaction proxy surface)))))
      (is (null (seat-shell-interaction seat)) "the handler acted on the WM thread")
      (when (functionp message)
        (run-command wm message)
        (is (eq surface (seat-shell-interaction seat)))))
    ;; a seat the WM does not hold posts nothing
    (is (null (posted-by-river
               wm (lambda ()
                    (rwm:river-seat-v1-shell-surface-interaction
                     (make-instance 'rwm:river-seat-v1) surface))))
        "a stranger's press posted work")))

(test a-second-interaction-before-manage-replaces-the-first
  ;; river hit tests each press and reports it, and two may arrive between one
  ;; manage step and the next -- a touch delivers one with no pointer motion and
  ;; no button state the handler could read. The latch keeps the last, so the
  ;; later strip opens and the earlier stays folded.
  (let* ((wm (click-wm))
         (seat (first (wm-seats wm)))
         (cell (presented-cell wm))
         (a (window-in wm 'a))
         (b (window-in wm 'b))
         (proxy (setf (seat-proxy seat) (make-instance 'rwm:river-seat-v1))))
    (a-live-surface wm (list :bar :child 'a) :role-a (a-strip-item a a cell))
    (a-live-surface wm (list :bar :child 'b) :role-b (a-strip-item b b cell))
    (dolist (message (posted-by-river
                      wm (lambda ()
                           (rwm:river-seat-v1-shell-surface-interaction proxy :role-a)
                           (rwm:river-seat-v1-shell-surface-interaction proxy :role-b))))
      (when (functionp message) (funcall message)))
    (is (eq :role-b (seat-shell-interaction seat)) "the earlier press stayed latched")
    (let ((*wm* wm)) (act-on-presses wm))
    (is (eq 'b (focus-name wm)) "the earlier strip took the press")))

;;; A press on a folded strip (SL-024, EX-2, EX-3). River hit tests the frame on
;;; screen and names the shell surface, so the WM resolves the name against its
;;; live table, checks the press still holds in the current cell, and takes the
;;; focus the strip stands for. A press on any other chrome resolves to no
;;; press at all.


(test a-press-on-a-live-strip-focuses-the-window-it-stands-for
  (let* ((wm (click-wm))                        ; a b c, focused on c
         (seat (first (wm-seats wm)))
         (cell (presented-cell wm))
         (role :strip-role)
         (a (window-in wm 'a)))
    (a-live-surface wm (list :bar :child 'a) role (a-strip-item a a cell))
    (is (equal '((:focus :seat a)) (pressed-chrome wm role)))
    (is (eq 'a (focus-name wm)))
    (is (null (seat-shell-interaction seat)) "the press stayed recorded")
    (is (null (focus-sent wm)) "the press was acted on twice")))

(test a-press-on-chrome-that-fails-is-undone-and-consumed-and-others-still-run
  ;; PHASE-05 EX-1: each press is one unit, the interaction taken outside it. The
  ;; failed press is reported once and rolled back, and is not acted on again; the
  ;; other seat's interaction is consumed all the same.
  (let* ((wm (click-wm))                        ; a b c, focused on c
         (seat (first (wm-seats wm)))
         (other (make-seat :other))
         (cell (presented-cell wm))
         (a (window-in wm 'a)))
    (setf (wm-seats wm) (list seat other))
    (a-live-surface wm (list :bar :child 'a) :strip-role (a-strip-item a a cell))
    (setf (seat-shell-interaction seat) :strip-role
          (seat-shell-interaction other) :strip-role)
    (let (fault)
      (let ((texts (reported-text
                    (lambda ()
                      (setf fault (with-fault ('click-focus :witness (lambda () (focus-name wm)))
                                    (run-command wm #'act-on-presses wm)))))))
        (is-fault-sound fault)
        (is (= 1 (length texts)) "expected one report, got ~S" texts))
      (is (eq 'c (focus-name wm)) "the failed press's focus stayed")
      (is (and (null (seat-shell-interaction seat)) (null (seat-shell-interaction other)))
          "an interaction was left to run again")
      (run-command wm #'act-on-presses wm)
      (is (eq 'c (focus-name wm)) "the failed press ran again"))))

(test a-press-on-a-floats-title-focuses-the-float-while-the-cell-holds-it
  (let* ((windows (windows-by-name 'a 'f))
         (wm (make-test-wm :tree (sublis windows '(share-h () a))
                           :floating (floats-in-box (cdr (assoc 'f windows)))
                           :focus (sublis windows '(f a))))
         (cell (presented-cell wm))
         (f (window-in wm 'f)))
    (a-live-surface wm (list :bar :child f) :title-role (a-strip-item f f cell))
    (is (equal '((:focus :seat f)) (pressed-chrome wm :title-role)))
    (focus-in-order (first (wm-seats wm)) cell (list (window-in wm 'a)))
    (edit-floating cell (constantly '()))
    (is (null (pressed-chrome wm :title-role)) "a float gone from the cell")))

(test a-press-on-a-hidden-pins-title-does-nothing
  (let* ((windows (windows-by-name 'a 'b))
         (wm (make-pinned-wm :tree (sublis windows '(share-h () a b))
                             :focus (sublis windows '(a))
                             :pinned (floats-in-box (cdr (assoc 'b windows)))
                             :area '(0 0 100 100)))
         (seat (first (wm-seats wm)))
         (b (window-in wm 'b))
         (role :title-role))
    (a-live-surface wm (list :bar :child 'b) role
                    (a-strip-item b b (pinned-cell wm)))
    (setf (tier-shown-p :pinned wm) nil)
    (is-false (tier-shown-p :pinned wm) "fixture: the pins are shown")
    (is (null (pressed-chrome wm role)) "a hidden pin's title took the press")
    (is (null (seat-drag seat)) "a hidden pin's title started a drag")
    (is (eq (window-in wm 'a) (primary-focus wm))
        "the hidden pin's press moved the base's keyboard")
    (setf (tier-shown-p :pinned wm) t)
    (is (equal '((:focus :seat b)) (pressed-chrome wm role))
        "a shown pin's title did not focus it")))

(test a-press-on-the-old-title-of-a-float-that-became-a-tile-focuses-it
  (let* ((windows (windows-by-name 'a 'f))
         (wm (make-test-wm :tree (sublis windows '(share-h () a))
                           :floating (floats-in-box (cdr (assoc 'f windows)))
                           :focus (sublis windows '(a))))
         (cell (presented-cell wm))
         (f (window-in wm 'f)))
    (a-live-surface wm (list :bar :child f) :title-role (a-strip-item f f cell))
    (unfloat-item cell f :last)
    (is-true (member f (tree-windows (cell-tree cell)) :test #'eq)
             "fixture: f is not a tile of the cell")
    (is (equal '((:focus :seat f)) (pressed-chrome wm :title-role))
        "the old title of a float that is now a tile focuses not it")))

(test a-press-on-a-surface-no-longer-live-focuses-nothing
  ;; the surface was destroyed after the plan was drawn, so the name river
  ;; reports resolves to nothing
  (let* ((wm (click-wm))
         (cell (presented-cell wm))
         (a (window-in wm 'a)))
    (a-live-surface wm (list :bar :child 'a) :strip-role (a-strip-item a a cell))
    (is (null (pressed-chrome wm :another-role)))))

(test a-press-on-a-surface-that-takes-none-focuses-nothing
  ;; an item with no press region
  (let* ((wm (click-wm))
         (role :bar-role))
    (a-live-surface wm (list :bar 0) role
                    (make-chrome-item :key (list :bar 0) :origin (list :screen 0 0)
                                      :width 10 :height 10 :picture '()))
    (is (null (pressed-chrome wm role)))))

(test a-press-on-a-tab-bar-focuses-the-window-of-the-tab-under-the-pointer
  ;; the live bar sits away from the origin, so the point is read against the
  ;; bar's own place on screen
  (let* ((wm (click-wm))                        ; a b c, focused on c
         (cell (presented-cell wm))
         (a (window-in wm 'a))
         (b (window-in wm 'b)))
    (flet ((tab (x window)
             (make-press-region :box (list x 0 10 8) :window window
                                :subject window :cell cell)))
      (a-live-surface wm (list :bar 0) :bar-role
                      (make-chrome-item :key (list :bar 0)
                                        :origin (list :screen 100 50)
                                        :width 20 :height 8 :picture '()
                                        :press-regions (list (tab 0 a) (tab 10 b)))))
    (is (equal '((:focus :seat b)) (pressed-chrome wm :bar-role :at '(110 . 53))))
    (is (equal '((:focus :seat a)) (pressed-chrome wm :bar-role :at '(109 . 53))))))

(test a-press-drawn-from-another-cell-focuses-nothing
  ;; the strip still names its window, but the cell it was drawn from is no
  ;; longer the one showing
  (let* ((wm (click-wm))
         (cell (presented-cell wm))
         (a (window-in wm 'a)))
    (a-live-surface wm (list :bar :child 'a) :strip-role
                    (a-strip-item a a :another-cell))
    (is (null (pressed-chrome wm :strip-role)))
    (a-live-surface wm (list :bar :child 'a) :strip-role (a-strip-item a a cell))
    (is (equal '((:focus :seat a)) (pressed-chrome wm :strip-role))
        "the same strip drawn from the current cell takes its press")))

(test a-press-whose-window-left-its-subject-focuses-nothing
  ;; the subject is the window itself and the strip names another: a window
  ;; moved out of a folded container leaves its strip stale
  (let* ((wm (click-wm))
         (cell (presented-cell wm))
         (a (window-in wm 'a))
         (b (window-in wm 'b)))
    (a-live-surface wm (list :bar :child 'a) :strip-role (a-strip-item b a cell))
    (is (null (pressed-chrome wm :strip-role)))))

(test a-press-whose-subject-left-the-cell-focuses-nothing
  ;; the subject left the cell -- closed, or moved to another context -- so
  ;; nothing it holds can be focused here
  (let* ((wm (click-wm))
         (cell (presented-cell wm))
         (gone (adopted-window 'gone :gone-node)))
    (a-live-surface wm (list :bar :child 'gone) :strip-role
                    (a-strip-item gone gone cell))
    (is (null (pressed-chrome wm :strip-role)))))

(test strip-event-secondary-seat-leaves-both-seats-alone
  ;; A press on a strip reaches the primary seat alone, and the recording is
  ;; consumed either way so no press is acted on twice. What a press opens is
  ;; the container's active window, so an unchanged focus history and an
  ;; unchanged active window are an unchanged child: both are checked.
  (let* ((wm (click-wm))                        ; a b c, focused on c
         (primary (first (wm-seats wm)))
         (second (make-seat :second))
         (cell (presented-cell wm))
         (a (window-in wm 'a))
         (group (tree-container-of (cell-tree cell) a))
         (active (orrery.model::active-window group (cell-plan cell)))
         (history (seat-stored-history primary)))
    (is-true group "fixture: a is in a container")
    (setf (wm-seats wm) (append (wm-seats wm) (list second)))
    (a-live-surface wm (list :bar :child 'a) :strip-role (a-strip-item a a cell))
    (is (null (pressed-chrome wm :strip-role :seat second)))
    (is (null (seat-shell-interaction second)))
    (is (eq 'c (focus-name wm)) "the press moved the focus")
    (is (eq history (seat-stored-history primary)) "the press entered the history")
    (is (null (seat-stored-history second)) "the press entered the other history")
    (is (eq active (orrery.model::active-window group (cell-plan cell)))
        "the press changed the container's active window")))

;;; Focus across tiers (SL-029 PHASE-05)

(test a-focused-pin-keeps-the-keyboard-across-a-context-switch-and-an-unfocused-pin-does-not-take-it
  (with-zero-style
    (destructuring-bind (a b c p) (adopted-windows :a :b :c :p)
      ;; a pin the user focused keeps the keyboard when the context changes
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil c)
                                        :focus (list c) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm)))
        (take-focus seat p wm)
        (switch-to-context wm (find-context wm "web"))
        (arranged wm)
        (is (eq pinned (active-cell seat wm))
            "the context switch moved the active cell off the focused pin")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "the focused pin lost the keyboard across the switch")
          (is (eq pinned cell) "the keyboard is not in the pinned cell"))
        (is-keyboard-focus-drawn wm "with a focused pin after the switch"))
      ;; a pin no seat ever focused does not take it
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil c)
                                        :focus (list c) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm))))
        (switch-to-context wm (find-context wm "web"))
        (arranged wm)
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq c window) "an unfocused pin took the keyboard on a switch")
          (is (eq (presented-cell wm) cell)
              "the keyboard left the incoming base cell"))
        (is-keyboard-focus-drawn wm "with an unfocused pin after the switch")))))

(test pinning-the-focused-window-leaves-the-keyboard-in-the-base
  (with-zero-style
    (destructuring-bind (a b p) (adopted-windows :a :b :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a b)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (is (eq b (seat-focus seat base)) "fixture: b is focused in the base")
        (add-floats pinned (floats-in-box b))
        (register-also wm b)
        (arranged wm)
        (is (eq base (active-cell seat wm))
            "pinning the focused window moved the active cell")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window)
              "the keyboard stayed on the window that became a pin")
          (is (eq base cell) "the keyboard left the base"))))))

(test a-tile-restored-into-the-pinned-cell-never-becomes-its-focus-fallback-or-zoom-subject
  (with-zero-style
    (destructuring-bind (a p tile) (adopted-windows :a :p :tile)
      ;; no remembered history: the restored tile is simply not drawn
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm)))
        (register-also wm tile)
        (edit-tree pinned (lambda (tree) (tree-insert tree tile :last)))
        (mark-in-cell pinned tile :maximized :on)
        (arranged wm)
        (is (not (member tile (seat-focus-history seat pinned)))
            "a restored tile entered the pinned cell's focus history")
        (is (not (eq tile (seat-focus seat pinned)))
            "a restored tile became the pinned cell's focus")
        (is (null (plan-zoom-of (cell-plan pinned) tile))
            "a restored tile became the pinned cell's zoom subject")
        (take-focus seat p wm)
        (forget-windows wm (list p))
        (is (not (eq tile (seat-focus seat pinned)))
            "a restored tile became the fallback after the pin departed"))
      ;; with a remembered history: the history is still filtered
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm)))
        (register-also wm tile)
        (edit-tree pinned (lambda (tree) (tree-insert tree tile :last)))
        (mark-in-cell pinned tile :maximized :on)
        (setf (seat-focus seat pinned) tile)
        (arranged wm)
        (is (not (eq tile (seat-focus seat pinned wm)))
            "a remembered restored tile became the pinned cell's focus")
        (is (not (member tile (plan-history (cell-plan pinned))))
            "the pinned cell's plan followed a restored tile")
        (is (null (plan-zoom-of (cell-plan pinned) tile))
            "a remembered restored tile became the zoom subject")
        (setf (seat-focus seat pinned) p)
        (forget-windows wm (list p))
        (is (eq (presented-cell wm) (active-cell seat wm))
            "the active cell stayed in the pinned cell with no focus")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (not (eq tile window))
              "a remembered restored tile became the keyboard focus")
          (is (not (eq pinned cell))
              "the keyboard stayed in a pinned cell with no focus"))))))

(test a-pin-taking-the-keyboard-during-a-span-leaves-the-mode-with-the-root-keymap-active
  (with-zero-style
    (destructuring-bind (a b p) (adopted-windows :a :b :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm)))
        (run-command wm #'start-span)
        (is-true (seat-selecting-p seat) "fixture: a span is being selected")
        (take-focus seat p wm)
        (is (not (seat-selecting-p seat))
            "the span survived a pin taking the keyboard")
        (is (eq '*root-keymap* (seat-keymap seat))
            "the root keymap is not active after the span left")
        (arranged wm)
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "the pin did not take the keyboard from the span")
          (is (eq pinned cell) "the keyboard is not in the pinned cell"))
        (is-keyboard-focus-drawn wm "after a pin took the keyboard from a span")))))

(test closing-a-focused-pin-focuses-the-next-remembered-pin-then-the-base
  (with-zero-style
    (with-test-root ((test-keymap))
      (let* ((a (proxied-window :a-node))
             (p (proxied-window :p-node))
             (q (proxied-window :q-node))
             (wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :pinned (floats-in-box p q) :pinned-focus (list p q)
                  :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (register-also wm a)
        (take-focus seat q wm)
        (arranged wm)
        (is-keyboard-focus-drawn wm "with the newest pin focused")
        (report-closed-through-river wm q)
        (let ((sent (manage-sent wm)))
          (is (not (member q (cell-windows pinned)))
              "the closed pin stayed in the pinned cell")
          (is (equal (list (list :focus (seat-proxy seat) (window-proxy p)))
                     (calls-named :focus sent))
              "river was not told to focus the next remembered pin: ~S"
              (calls-named :focus sent)))
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "the next remembered pin did not take the keyboard")
          (is (eq pinned cell) "the keyboard left the pinned cell too soon"))
        (is-keyboard-focus-drawn wm "after the first pin went")
        (report-closed-through-river wm p)
        (let ((sent (manage-sent wm)))
          (is (null (cell-windows pinned))
              "the closed last pin stayed in the pinned cell")
          (is (equal (list (list :focus (seat-proxy seat) (window-proxy a)))
                     (calls-named :focus sent))
              "river was not told to focus the base window: ~S"
              (calls-named :focus sent)))
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "the keyboard did not return to the base")
          (is (eq base cell) "the keyboard stayed in the pinned cell"))
        (is-keyboard-focus-drawn wm "after the last pin went")))))

(test after-the-last-remembered-pin-goes-pinning-another-does-not-move-the-keyboard
  (with-zero-style
    (destructuring-bind (a p r) (adopted-windows :a :p :r)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :pinned (floats-in-box p) :pinned-focus (list p)
                  :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (forget-windows wm (list p))
        (is (eq base (active-cell seat wm))
            "fixture: the keyboard did not return to the base")
        (add-floats pinned (floats-in-box r))
        (register-also wm r)
        (arranged wm)
        (is (eq base (active-cell seat wm))
            "pinning after the last pin moved the active cell")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "pinning another pin moved the keyboard")
          (is (eq base cell) "the keyboard left the base"))
        (is-keyboard-focus-drawn wm "after pinning another pin")))))

(test pinning-the-open-window-of-a-tab-group-opens-its-next-most-recent-tab-and-the-keyboard-goes-there
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm
                  :tree (list 'tabbed nil a b) :focus (list a b)
                  :pinned (floats-in-box b) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm)))
        (arranged wm)
        (let ((plan (cell-plan base)))
          (is (eq a (orrery.model::active-window (cell-tree base) plan))
              "the tab group did not open its next most recent tab")
          (is-true (placement-visible-p (plan-placement plan a))
                   "the next tab is not visible")
          (is-false (placement-visible-p (plan-placement plan b))
                    "the pinned tab stayed open in the base"))
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "the keyboard did not go to the opened tab")
          (is (eq base cell) "the keyboard is not in the base"))
        (is-keyboard-focus-drawn wm "after pinning a tab group's open window")))))

(test with-the-most-recent-tile-pinned-a-new-window-is-placed-beside-the-most-recent-tile-that-is-not
  (with-zero-style
    (destructuring-bind (a b c x) (adopted-windows :a :b :c :x)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b c) :focus (list a b)
                  :pinned (floats-in-box b) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm)))
        (register-also wm x)
        (let ((*new-window-policy* :after-focused))
          (place-in-cell wm seat (list x) (cell-of wm)))
        (is (equal '(share-h () :a :x :b :c) (cell-proxy-form base))
            "the new window was not placed beside the most recent unpinned tile")
        (arranged wm)
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq x window) "the new window did not take the keyboard")
          (is (eq base cell) "the new window took the keyboard to another cell"))
        (is-keyboard-focus-drawn wm "after placing a window beside the most recent unpinned tile")))))

(test the-primary-seats-keyboard-focus-is-placed-and-visible-after-each-step
  (with-zero-style
    (destructuring-bind (a c p x) (adopted-windows :a :c :p :x)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil c)
                                        :focus (list c) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm))))
        (register-also wm x)
        (take-focus seat a wm)
        (arranged wm)
        (is-keyboard-focus-drawn wm "after focusing a base tile")
        (take-focus seat p wm)
        (arranged wm)
        (is-keyboard-focus-drawn wm "after focusing a pin")
        (switch-to-context wm (find-context wm "web"))
        (arranged wm)
        (is-keyboard-focus-drawn wm "after switching context with the pin focused")
        (take-focus seat c wm)
        (arranged wm)
        (is-keyboard-focus-drawn wm "after focusing the incoming context's tile")
        (let ((*new-window-policy* :after-focused))
          (place-in-cell wm seat (list x) (cell-of wm)))
        (arranged wm)
        (is-keyboard-focus-drawn wm "after a new window opened in the base")))))

(test a-window-pinned-and-still-in-the-base-keeps-the-keyboard-when-the-pinned-cell-fails
  (with-zero-style
    (with-rules ((boom))
      (destructuring-bind (a tile) (adopted-windows :a :tile)
        (let* ((wm (make-pinned-wm
                    :tree (list 'share-h nil a) :focus (list a)
                    :pinned (floats-in-box a) :area '(0 0 100 100)))
               (seat (first (wm-seats wm)))
               (pinned (pinned-cell wm)))
          (register-also wm tile)
          (edit-tree pinned (lambda (tree) (tree-insert tree tile :last)))
          (take-focus seat a wm)
          (is (eq pinned (active-cell seat wm))
              "fixture: the pin did not take the keyboard")
          (edit-tree pinned (lambda (tree) (tree-set-rule tree :root 'boom)))
          (with-rule-functions ((boom (lambda (&rest arguments)
                                        (declare (ignore arguments))
                                        (error "orrery-test-pinned-cell-boom"))))
            (let ((failures (calls-named :contained (arranged wm))))
              (is (= 1 (length failures))
                  "the pinned cell's evaluation did not fail: ~S" failures)))
          (multiple-value-bind (window cell) (keyboard-focus seat wm)
            (is (eq a window)
                "a pin that had the keyboard lost it when its cell failed")
            (is (eq pinned cell)
                "the keyboard left the pinned cell when its evaluation failed")))))))

(test a-pin-behind-a-fullscreen-base-window-keeps-the-keyboard
  (with-zero-style
    (destructuring-bind (a b p) (adopted-windows :a :b :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (take-focus seat p wm)
        (mark-in-cell base a :fullscreen :on)
        (arranged wm)
        (is (eq :fullscreen (plan-zoom-of (cell-plan base) a))
            "fixture: the base window is not fullscreen")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window)
              "the pin lost the keyboard behind a fullscreen base window")
          (is (eq pinned cell) "the keyboard left the pinned cell"))
        (is-keyboard-focus-drawn wm "with the pin behind a fullscreen base window")))))

(test a-tab-group-remembering-no-other-window-opens-its-first-tab-and-shows-an-empty-space-when-that-one-is-covered
  (with-zero-style
    (destructuring-bind (a b c) (adopted-windows :a :b :c)
      ;; no other remembered tab: the group opens its first
      (let* ((wm (make-pinned-wm
                  :tree (list 'tabbed nil a b c) :focus (list c)
                  :pinned (floats-in-box c) :area '(0 0 100 100)))
             (base (presented-cell wm)))
        (arranged wm)
        (let ((plan (cell-plan base))
              (tier-plan (shown-tier-plan wm base :tiled)))
          (is (eq a (orrery.model::active-window (cell-tree base) plan))
              "the group did not open its first tab")
          (is-true (placement-visible-p (plan-placement tier-plan a))
                   "the first tab is not drawn by the base tier")))
      ;; the first tab itself is covered: the base tier shows an empty space
      (let* ((wm (make-pinned-wm
                  :tree (list 'tabbed nil a b c) :focus (list a)
                  :pinned (floats-in-box a) :area '(0 0 100 100)))
             (base (presented-cell wm)))
        (arranged wm)
        (let ((plan (cell-plan base))
              (tier-plan (shown-tier-plan wm base :tiled)))
          (is (eq a (orrery.model::active-window (cell-tree base) plan))
              "the group did not open its first tab")
          (is (null (plan-placement tier-plan a))
              "the covered first tab was still drawn by the base tier")
          (dolist (tab (list b c))
            (let ((placement (plan-placement tier-plan tab)))
              (is (or (null placement)
                      (not (placement-visible-p placement)))
                  "~A was drawn where the covered first tab left a space"
                  tab))))))))

(test a-new-window-opening-while-a-pin-has-the-keyboard-takes-the-keyboard-to-the-base
  (with-zero-style
    (destructuring-bind (a b p x) (adopted-windows :a :b :p :x)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (take-focus seat p wm)
        (is (eq pinned (active-cell seat wm))
            "fixture: the pin did not take the keyboard")
        (register-also wm x)
        (let ((*new-window-policy* :after-focused))
          (place-in-cell wm seat (list x) (cell-of wm)))
        (is (eq base (active-cell seat wm))
            "the new window did not move the active cell to the base")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq x window) "the new window did not take the keyboard")
          (is (eq base cell) "the new window left the keyboard in the pin"))
        (arranged wm)
        (is-keyboard-focus-drawn wm "after a new window opened while a pin had the keyboard")))))

;;; The active cell and the keyboard focus

(test active-cell-falls-back-to-the-presented-cell-and-keyboard-focus-falls-back-from-an-overlay
  (with-zero-style
    (destructuring-bind (a c p) (adopted-windows :a :c :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil c)
                                        :focus (list c) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm))
             (web (cell-of wm "web")))
        (take-focus seat a wm)
        (is (eq base (active-cell seat wm))
            "focusing a base window did not make its cell active")
        (setf (seat-focus seat web) c)
        (is (eq base (active-cell seat wm))
            "active-cell did not fall back from an unshown cell to the presented cell")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window)
              "keyboard-focus did not fall back to the presented cell's focus")
          (is (eq base cell) "keyboard-focus answered another cell"))
        (take-focus seat p wm)
        (is (eq pinned (active-cell seat wm))
            "focusing a pin did not make the pinned cell active")
        (orrery.wm::replace-stored-history seat (list (occurrence base a)))
        (is (eq pinned (active-cell seat wm))
            "the active cell was not the shown overlay with no focus")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window)
              "keyboard-focus did not fall back from the overlay to the presented cell")
          (is (eq base cell) "keyboard-focus answered the overlay with no focus"))))))

(test enter-context-skips-raising-the-incoming-window-for-a-seat-whose-active-cell-is-the-pinned-context
  (with-zero-style
    (destructuring-bind (a c p) (adopted-windows :a :c :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil c)
                                        :focus (list c) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm)))
        (take-focus seat p wm)
        (is (eq pinned (active-cell seat wm))
            "fixture: the pin did not take the keyboard")
        (switch-to-context wm (find-context wm "web"))
        (is (eq pinned (active-cell seat wm))
            "enter-context moved the active cell off the pinned context")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "enter-context took the keyboard from the focused pin")
          (is (eq pinned cell) "the keyboard left the pinned context"))))))

(test a-covered-window-is-not-a-fallback-after-a-departure-and-the-stored-history-keeps-it
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a b)
                  :pinned (floats-in-box a) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm)))
        (arranged wm)
        (is (not (member a (seat-focus-history seat base wm)))
            "a covered window stayed in the base's focus history")
        (is (member (occurrence base a) (seat-stored-history seat) :test #'equal)
            "the covered window left the stored history")
        (is (not (member a (plan-history (cell-plan base))))
            "the base plan followed the covered window")
        (forget-windows wm (list b))
        (is (not (eq a (seat-focus seat base wm)))
            "a covered window became the fallback after b departed")
        (is (member (occurrence base a) (seat-stored-history seat) :test #'equal)
            "the stored history dropped the covered window after the departure")))))

(test take-focus-on-a-window-no-shown-cell-holds-changes-nothing
  (with-zero-style
    (destructuring-bind (a x p) (adopted-windows :a :x :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil x)
                                        :focus (list x) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (history (progn (focus-sent wm) (seat-stored-history seat))))
        (take-focus seat x wm)
        (is (eq base (active-cell seat wm))
            "take-focus on a window no shown cell holds moved the active cell")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "take-focus moved the keyboard to a window it cannot show")
          (is (eq base cell) "take-focus moved the keyboard out of the base"))
        (is (eq history (seat-stored-history seat))
            "take-focus wrote the history for a window no shown cell holds")
        (is (null (focus-sent wm))
            "take-focus sent focus for a window no shown cell holds")))))

(test user-focus-on-a-window-no-shown-cell-holds-keeps-the-gesture
  (with-zero-style
    (destructuring-bind (a b x p) (adopted-windows :a :b :x :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a b)
                  :contexts (list (list :tree (list 'share-h nil x)
                                        :focus (list x) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (history (progn (focus-sent wm) (seat-stored-history seat))))
        (start-switching seat base)
        (let ((switch (seat-switch seat)))
          (is-true switch "fixture: no switch is pending")
          (focus-sent wm)
          (let ((before (multiple-value-list (keyboard-focus seat wm))))
            (user-focus seat x wm)
            (is (eq switch (seat-switch seat))
                "user-focus on a window no shown cell holds discarded the pending switch")
            (is (eq '*test-release-keymap* (seat-keymap seat))
                "user-focus on a window no shown cell holds left the switcher's mode")
            (is (eq history (seat-stored-history seat))
                "user-focus wrote the history for a window no shown cell holds")
            (is (equal before (multiple-value-list (keyboard-focus seat wm)))
                "user-focus moved the keyboard to a window it cannot show")
            (is (null (focus-sent wm))
                "user-focus sent focus for a window no shown cell holds")))))))

(test take-focus-moving-to-another-cell-ends-a-pending-switch
  (with-zero-style
    (destructuring-bind (a b p) (adopted-windows :a :b :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a b)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (take-focus seat a wm)
        (start-switching seat base)
        (is-true (seat-switch seat) "fixture: no switch is pending")
        (take-focus seat p wm)
        (is (null (seat-switch seat))
            "take-focus across cells left the pending switch in place")
        (is (eq '*root-keymap* (seat-keymap seat))
            "take-focus across cells left a mode up")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "take-focus did not give the pin the keyboard")
          (is (eq pinned cell) "the keyboard is not in the pinned cell"))))))

(test take-focus-in-the-base-while-the-candidate-is-a-pin-ends-the-switch
  (with-zero-style
    (destructuring-bind (a b p) (adopted-windows :a :b :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a b)
                  :pinned (floats-in-box p) :pinned-focus (list p)
                  :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (take-focus seat a wm)
        (setf (seat-keymap seat) '*test-release-keymap*
              (seat-gesture seat) (start-switch (seat-history seat wm)))
        (is-true (seat-switch seat) "fixture: no switch is pending")
        (loop repeat 4
              until (eq pinned (showing-cell (candidate-window seat) wm))
              do (step-switch seat :next))
        (is (eq pinned (showing-cell (candidate-window seat) wm))
            "fixture: the candidate is not the pin")
        (is (eq pinned (active-cell seat wm))
            "fixture: active-cell is not the pinned cell the candidate is in")
        (take-focus seat a wm)
        (is (null (seat-switch seat))
            "take-focus in the base left the pending switch in place")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window)
              "take-focus did not give the base window the keyboard")
          (is (eq base cell) "the keyboard is not in the base"))))))

(test take-focus-in-the-active-cell-keeps-a-pending-switch-or-a-span
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      ;; a pending switch
      (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a b)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm)))
        (start-switching seat base)
        (let ((switch (seat-switch seat)))
          (is-true switch "fixture: no switch is pending")
          (take-focus seat a wm)
          (is (eq switch (seat-switch seat))
              "take-focus in the active cell discarded the pending switch")
          (is (eq '*test-release-keymap* (seat-keymap seat))
              "take-focus in the active cell left the switcher's mode")))
      ;; a span being selected
      (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a)))
             (seat (first (wm-seats wm))))
        (run-command wm #'start-span)
        (is-true (seat-selecting-p seat) "fixture: a span is being selected")
        (take-focus seat b wm)
        (is-true (seat-selecting-p seat)
                 "take-focus in the active cell ended the span")
        (is (eq 'selection-mode (seat-keymap seat))
            "take-focus in the active cell left the span's keymap")))))

(test forget-occurrences-clears-the-active-cell-when-the-last-pin-goes
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :pinned (floats-in-box p) :pinned-focus (list p)
                  :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (is (eq pinned (active-cell seat wm))
            "fixture: the pin did not take the keyboard")
        (forget-windows wm (list p))
        (is (eq base (active-cell seat wm))
            "forget-occurrences left the active cell on the emptied pin")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "the keyboard did not return to the base")
          (is (eq base cell) "the keyboard stayed in the pinned cell"))))))

(test send-focus-follows-keyboard-focus-when-a-pin-takes-the-keyboard-and-gives-it-back
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (take-focus seat a wm)
        (focus-sent wm)
        (take-focus seat p wm)
        (is (equal (list (list :focus (seat-proxy seat) (window-proxy p)))
                   (focus-sent wm))
            "send-focus did not send the pin that took the keyboard")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq p window) "keyboard-focus is not the pin")
          (is (eq pinned cell) "keyboard-focus is not in the pinned cell"))
        (take-focus seat a wm)
        (is (equal (list (list :focus (seat-proxy seat) (window-proxy a)))
                   (focus-sent wm))
            "send-focus did not send the base window the pin gave the keyboard back to")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window) "keyboard-focus is not the base window")
          (is (eq base cell) "keyboard-focus is not in the base"))))))

;;; The switcher across tiers

(test switch-window-offers-base-and-pinned-windows-once-each-with-the-present-focus-first
  (with-test-switcher ()
    (let* ((wm (cross-tier-switcher-wm))
           (seat (wm-seat wm))
           (pinned (pinned-cell wm)))
      (run-command wm #'switch-window)
      (is (equal '(:a :b :p)
                 (mapcar #'window-proxy (switch-offerings seat)))
          "the switcher did not offer the base and pinned windows once each, present focus first")
      (let ((b-entries (remove-if-not (lambda (occurrence)
                                        (eq :b (window-proxy
                                                (occurrence-window occurrence))))
                                      (switch-offered-occurrences seat))))
        (is (= 1 (length b-entries))
            "the window in both cells was offered ~D times" (length b-entries))
        (when b-entries
          (is (eq pinned (occurrence-cell (first b-entries)))
              "the switcher offered the covered base occurrence of the window"))))))

(test focus-last-takes-the-second-window-the-switcher-would-offer
  (with-zero-style
    (let* ((wm (cross-tier-switcher-wm))
           (seat (wm-seat wm))
           (pinned (pinned-cell wm))
           (b (find :b (cell-windows pinned) :key #'window-proxy)))
      (run-command wm #'focus-last)
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq b window)
            "focus-last did not take the second window the switcher would offer")
        (is (eq pinned cell) "focus-last left the keyboard in the base")))))

(test focus-last-skips-a-pinned-tile-and-a-background-window-no-shown-cell-can-show
  (with-zero-style
    (destructuring-bind (a b p tile x) (adopted-windows :a :b :p :tile :x)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a b) :focus (list a b)
                  :contexts (list (list :tree (list 'share-h nil x)
                                        :focus (list x) :name "web"))
                  :pinned (floats-in-box p) :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm)))
        (register-also wm tile)
        (edit-tree pinned (lambda (tree) (tree-insert tree tile :last)))
        ;; X is remembered in the shown base, more recently than A, while only
        ;; the background context holds it: not stale, so not offered.
        (setf (seat-focus seat (presented-cell wm)) x
              (seat-focus seat pinned) tile)
        (arranged wm)
        (run-command wm #'focus-last)
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq a window)
              "focus-last did not take the base window before the focused one")
          (is (eq (presented-cell wm) cell)
              "focus-last left the keyboard out of the base"))))))

;;; Suppressed windows (SL-036 PHASE-07): minimised, or under a minimised
;;; container. Each row has two seats, whose histories differ.

(defun place-history (seat wm place)
  "The names of SEAT's focus history in WM's PLACE, most recent first."
  (mapcar #'window-proxy (seat-focus-history seat (place-cell wm place) wm)))

(test a-suppressed-window-is-out-of-the-focus-history-until-it-is-restored
  (let* ((wm (seated-wm '(((:base :a :b :c)) ((:base :c :a :b)))
                        :tree '(share-h () :a (share-v () :b :c))))
         (cell (presented-cell wm))
         (stored (mapcar #'seat-stored-history (wm-seats wm))))
    (flet ((is-histories (expected)
             (is (equal expected (loop for seat in (wm-seats wm)
                                       collect (place-history seat wm :base))))))
      (is-histories '((:c :b :a) (:b :a :c)))
      (mark-minimised wm :base :b)
      (is-histories '((:c :a) (:a :c)))
      (mark-minimised wm :base :b nil)
      (edit-marks cell (second (tree-containers (cell-tree cell)))
                  (constantly '(:minimised :on)))
      (is-histories '((:a) (:a)))
      (is (= 3 (length (owned-windows wm cell))) "the cell owns them still")
      (is (= 3 (length (held-windows wm cell))))
      (edit-marks cell (second (tree-containers (cell-tree cell))) (constantly '()))
      (is-histories '((:c :b :a) (:b :a :c)))
      (is (every #'eq stored (mapcar #'seat-stored-history (wm-seats wm)))
          "a stored history was written"))))

(defun seat-state (seat)
  "What a focus writes in SEAT."
  (list (seat-stored-history seat) (seat-stored-cell seat) (seat-gesture seat)
        (orrery.wm::seat-sent-focus seat)))

(test a-suppressed-window-takes-no-focus
  (dolist (focuser '(take-focus user-focus click-focus))
    (let ((wm (seated-wm '(((:base :b :a)) ((:base :b :c))) :pins '(:p))))
      (dolist (seat (wm-seats wm))
        (setf (orrery.wm::seat-sent-focus seat) (keyboard-focus seat wm)))
      (mark-minimised wm :base :b)
      (mark-minimised wm :pins :p)
      (dolist (name '(:b :p))
        (dolist (seat (wm-seats wm))
          (let ((before (seat-state seat)))
            (funcall focuser seat (called wm name) wm)
            (is (every #'eq before (seat-state seat)) "~S wrote for ~S" focuser name))))
      (is (equal '(:a :c) (keyboards wm)))
      (dolist (name '(:b :p))
        (is (equal '(:on) (marks-in-cells wm (called wm name) :minimised))
            "~S restored ~S" focuser name)))))

(test a-refused-focus-leaves-a-pending-switch-alone
  (dolist (focuser '(take-focus user-focus click-focus))
    (let ((wm (seated-wm '(((:base :a :b :c)) ((:base :c :b :a))) :pins '(:p))))
      (mark-minimised wm :pins :p)
      (dolist (seat (wm-seats wm))
        (start-switching seat (presented-cell wm))
        (let ((switch (seat-switch seat)))
          (is-true switch "fixture: a switch is pending")
          (funcall focuser seat (called wm :p) wm)
          (is (eq switch (seat-switch seat)) "~S ended the switch" focuser))))))

(test a-minimised-candidate-stays-the-candidate
  (let* ((wm (seated-wm '(((:base :a :b :c)) ((:base :c :b :a)))))
         (base (presented-cell wm))
         (b (called wm :b)))
    (dolist (seat (wm-seats wm))
      (start-switching seat base))
    (is (equal '(:b :b) (keyboards wm)) "fixture: both seats preview b")
    (mark-minimised wm :base :b)
    (is (equal '(:c :a) (keyboards wm)) "the keyboards left the committed focuses")
    (dolist (seat (wm-seats wm))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "the minimised candidate no longer resolves")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "the minimised candidate did not resolve in the base"))
      (commit-pending seat wm)
      (is (equal '(nil) (marks-in-cells wm b :minimised))
          "the commit did not restore the minimised candidate")
      (is (equal (occurrence base b) (first (seat-stored-history seat)))
          "the commit did not raise the candidate first in the stored history"))))

(test a-window-minimised-where-it-is-shown-is-not-previewed-in-a-cell-it-covers
  ;; b stands in the base and in the pins, which show it
  (let* ((wm (seated-wm '(((:base :b :a)) ((:base :b :c))) :pins '(:b)))
         (base (presented-cell wm))
         (pinned (place-cell wm :pins))
         (b (called wm :b)))
    (mark-minimised wm :pins :b)
    (dolist (seat (wm-seats wm))
      (setf (seat-gesture seat)
            (switch-over (mapcar (lambda (name) (called wm name)) '(:a :b))
                         base))
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "the minimised candidate did not resolve")
        (is (eq pinned (and candidate (occurrence-cell candidate)))
            "the candidate did not resolve in the pinned cell")))
    (is (equal '(:a :c) (keyboards wm)))))

(test the-switcher-offers-a-minimised-window
  (let ((wm (seated-wm '(((:pins :p) (:base :a :b :c)) ((:base :c :b) (:pins :p)))
                       :pins '(:p))))
    (flet ((offered ()
             (loop for seat in (wm-seats wm)
                   collect (mapcar (lambda (occurrence)
                                     (window-proxy (occurrence-window occurrence)))
                                   (switch-occurrences seat wm)))))
      (is (equal '((:c :b :a :p) (:p :b :c)) (offered)) "fixture: all are offered")
      (mark-minimised wm :base :b)
      (is (equal '((:c :b :a :p) (:p :b :c)) (offered))
          "minimising b took it from the switcher")
      ;; the second seat's keyboard leaves p for c, its open window, and comes first
      (mark-minimised wm :pins :p)
      (is (equal '((:c :b :a :p) (:c :p :b)) (offered))
          "minimising p took it from the switcher"))))

;;; SL-041 PHASE-04

(test a-minimised-candidate-is-previewed-restored
  (let ((style (test-style :rings '((2 #xff0000ff #x00ff00ff)))))
    (with-saved-style
      (setf *style* style)
      (let* ((wm (seated-wm '(((:base :a :b :c)))))
             (seat (first (wm-seats wm)))
             (base (presented-cell wm))
             (b (called wm :b))
             (c (called wm :c)))
        (minimise-in wm :base :b)
        (start-switching seat base)
        (is (eq b (candidate-window seat)) "fixture: the candidate is b")
        (arranged wm)
        (let ((plan (cell-plan base)))
          (is-true (placement-visible-p (plan-placement plan b))
                   "the base plan does not show the minimised candidate")
          (is (eq b (first (plan-history plan)))
              "the candidate is not the plan's focus")
          (is (eq b (orrery.model::active-window (plan-tree plan) plan))
              "the candidate is not the active window of the plan"))
        (is (equal '(:on) (marks-in-cells wm b :minimised))
            "the preview cleared the candidate's mark")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq c window) "the keyboard left the committed focus")
          (is (eq base cell) "the keyboard left the base"))
        (multiple-value-bind (window cell) (shown-focus seat wm)
          (is (eq b window) "shown-focus is not the candidate")
          (is (eq base cell) "shown-focus is not in the candidate's cell"))
        (let ((items (desired-chrome-of wm)))
          (is (ring-painted-in-p items b (ring-focus-colours style))
              "the candidate's ring is not painted focused"))))))

(test shown-focus-is-the-keyboards-without-a-candidate
  (let* ((wm (seated-wm '(((:base :a :b :c)))))
         (seat (first (wm-seats wm)))
         (base (presented-cell wm))
         (b (called wm :b)))
    (multiple-value-bind (kw kc) (keyboard-focus seat wm)
      (multiple-value-bind (sw sc) (shown-focus seat wm)
        (is (eq kw sw) "shown-focus is not keyboard-focus's window without a candidate")
        (is (eq kc sc) "shown-focus is not keyboard-focus's cell without a candidate")))
    (start-switching seat base)
    (multiple-value-bind (kw kc) (keyboard-focus seat wm)
      (multiple-value-bind (sw sc) (shown-focus seat wm)
        (is (eq b kw) "fixture: the open candidate did not take the keyboard")
        (is (eq kw sw) "shown-focus is not the open candidate")
        (is (eq kc sc) "shown-focus is not in the candidate's cell")))))

(test a-switch-restores-its-minimised-candidate-on-release
  (let* ((wm (seated-wm '(((:base :a :b :c :d)))
                        :tree '(share-h () :a (share-v () :b :c) :d)))
         (seat (first (wm-seats wm)))
         (cell (presented-cell wm))
         (b (called wm :b))
         (c (called wm :c)))
    (minimise-in wm :base :b :c)
    (minimise-item wm cell (second (tree-containers (cell-tree cell))))
    (start-switching seat cell)
    (is (eq c (candidate-window seat)) "fixture: the candidate is c")
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (is (equal '(nil) (marks-in-cells wm c :minimised))
        "the released candidate is still minimised")
    (is (null (getf (child-marks (tree-child (cell-tree cell)
                                              (second (tree-containers (cell-tree cell)))))
                    :minimised))
        "the container above the candidate stayed minimised")
    (is (equal '(:on) (marks-in-cells wm b :minimised))
        "restoring the candidate cleared its sibling's mark")
    (multiple-value-bind (window where) (keyboard-focus seat wm)
      (is (eq c window) "the keyboard is not on the restored candidate")
      (is (eq cell where) "the keyboard is not in the restored candidate's cell"))
    (is (equal (occurrence cell c) (first (seat-stored-history seat)))
        "the stored history did not raise the candidate first")))

(test commit-pending-commits-nothing-for-an-unresolved-candidate
  (let* ((wm (seated-wm '(((:base :a :b :c)))))
         (seat (first (wm-seats wm)))
         (base (presented-cell wm))
         (missing (first (adopted-windows :x))))
    (register-also wm missing)
    (setf (seat-keymap seat) '*test-release-keymap*
          (seat-gesture seat)
          (start-switch (list (occurrence base (called wm :c))
                              (occurrence base missing)
                              (occurrence base (called wm :a)))))
    (let ((stored (seat-stored-history seat))
          (stored-cell (seat-stored-cell seat))
          (tree (cell-tree base))
          (floating (cell-floating base)))
      (commit-pending seat wm)
      (is (eq stored (seat-stored-history seat))
          "an unresolved candidate wrote the stored history")
      (is (eq stored-cell (seat-stored-cell seat))
          "an unresolved candidate wrote the stored cell")
      (is (eq tree (cell-tree base))
          "an unresolved candidate wrote marks")
      (is (eq floating (cell-floating base))
          "an unresolved candidate wrote the floats"))))

(test a-second-seats-switch-restores-a-minimised-window
  (let* ((wm (seated-wm '(((:base :a :c)) ((:base :a :b :c)))))
         (second (second (wm-seats wm)))
         (base (presented-cell wm))
         (b (called wm :b)))
    (minimise-in wm :base :b)
    (start-switching second base)
    (let ((candidate (orrery.wm::pending-candidate second wm)))
      (is (eq b (and candidate (occurrence-window candidate)))
          "the second seat's minimised candidate does not resolve"))
    (is-false (fresh-visible-p wm b)
              "the primary plan previewed the second seat's candidate")
    (let ((*wm* wm))
      (leave-mode second :commit t))
    (is (equal '(nil) (marks-in-cells wm b :minimised))
        "the second seat's commit did not restore the minimised window")
    (multiple-value-bind (window cell) (keyboard-focus second wm)
      (is (eq b window) "the second seat's keyboard is not on the restored window")
      (is (eq base cell) "the second seat's keyboard is not in the base"))))

(test a-pinned-suppressed-candidate-leaves-the-keyboard-until-release
  (flet ((switched ()
           (let* ((wm (seated-wm '(((:pins :p :c) (:base :a)))
                                 :tree '(share-h () :a) :pins '(:p :c)))
                  (seat (first (wm-seats wm))))
             (minimise-in wm :pins :c)
             (is (equal '(:a) (keyboards wm))
                 "fixture: base a does not have the keyboard")
             (enter-mode seat '*test-release-keymap*
                         (start-switch (seat-history seat wm)))
             (values wm seat))))
    (multiple-value-bind (wm seat) (switched)
      (let ((pinned (place-cell wm :pins))
            (c (called wm :c)))
        (is (equal '(:a) (keyboards wm))
            "the suppressed candidate did not leave the keyboard on base a")
        (let ((*wm* wm))
          (leave-mode seat :commit t))
        (is (equal '(nil) (marks-in-cells wm c :minimised))
            "the released candidate was not restored")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq c window) "the keyboard is not on the restored candidate")
          (is (eq pinned cell) "the keyboard is not in the pinned cell"))))
    (multiple-value-bind (wm seat) (switched)
      (let ((stored (seat-stored-history seat))
            (c (called wm :c)))
        (leave-mode seat)
        (is (equal '(:a) (keyboards wm))
            "cancelling the switch moved the keyboard off base a")
        (is (equal '(:on) (marks-in-cells wm c :minimised))
            "cancelling the switch restored the candidate")
        (is (eq stored (seat-stored-history seat))
            "cancelling the switch wrote the stored history")))))

(test the-keyboard-returns-to-the-committed-focus-for-a-suppressed-candidate
  (let* ((wm (seated-wm '(((:pins :c :b) (:base :a)))
                        :tree '(share-h () :a) :pins '(:b :c)))
         (seat (first (wm-seats wm))))
    (minimise-in wm :pins :c)
    (is (equal '(:a) (keyboards wm)) "fixture: base a does not have the keyboard")
    (enter-mode seat '*test-release-keymap*
                (start-switch (seat-history seat wm)))
    (is (equal '(:b) (keyboards wm))
        "the open pinned candidate did not take the keyboard")
    (step-switch seat :next)
    (is (equal '(:a) (keyboards wm))
        "the suppressed candidate did not return the keyboard to committed a")
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (is (equal '(:c) (keyboards wm))
        "release did not move the keyboard to the restored candidate")))

(test the-focused-raise-goes-to-a-previewed-minimised-candidate
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :a :b :c)))))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm))
           (b (called wm :b)))
      (minimise-in wm :base :b)
      (start-switching seat base)
      (is (eq b (candidate-window seat)) "fixture: the candidate is b")
      (is (equal '(:c) (keyboards wm))
          "fixture: the committed keyboard focus is not c")
      (arranged wm)
      (is (equal (list (orrery.wm::window-node b))
                 (placed-on-top (rendered wm)))
          "the focused raise did not go to the previewed candidate"))))

(test the-keyboard-focus-sent-stays-off-a-previewed-minimised-candidate
  (let* ((wm (seated-wm '(((:base :a :b :c)))))
         (seat (first (wm-seats wm)))
         (base (presented-cell wm))
         (b (called wm :b))
         (c (called wm :c)))
    (minimise-in wm :base :b)
    (start-switching seat base)
    (is (eq b (candidate-window seat)) "fixture: the candidate is b")
    (is (equal '(:c) (keyboards wm))
        "fixture: the committed keyboard focus is not c")
    (forget-sent-focus seat)
    (is (equal (list (list :focus (seat-proxy seat) (window-proxy c)))
               (focus-sent wm))
        "send-focus did not send the committed keyboard focus")))

(test a-commit-shows-the-floats-that-hold-its-minimised-candidate
  (let* ((wm (seated-wm '(((:base :a))) :tree '(share-h () :a)
                        :floats '(:f) :pins '(:f)))
         (seat (first (wm-seats wm)))
         (pins (place-cell wm :pins))
         (f (called wm :f)))
    (setf (tier-shown-p :floats wm) nil)
    (minimise-in wm :pins :f)
    (enter-mode seat '*test-release-keymap*
                (switch-over (list (called wm :a) f) pins))
    (let ((candidate (orrery.wm::pending-candidate seat wm)))
      (is (eq f (and candidate (occurrence-window candidate)))
          "fixture: f does not resolve as a candidate")
      (is (eq pins (and candidate (occurrence-cell candidate)))
          "fixture: f does not resolve in the pins cell"))
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (is (every #'null (marks-in-cells wm f :minimised))
        "the committed candidate is still minimised")
    (is-true (tier-shown-p :floats wm)
             "the commit did not show the floats that hold the candidate")))

;;; SL-041 PHASE-05 (VT-1)

(test seat-pending-answers-a-switch-or-a-step
  (let* ((seat (make-seat :seat))
         (step (pending-step 'a *bare-cell*))
         (switch (switch-over '(a b c))))
    (is (null (seat-pending seat)))
    (is (null (seat-pending nil)))
    (setf (seat-gesture seat) step)
    (is (eq step (seat-pending seat)) "a step is not pending")
    (is (null (seat-switch seat)) "a step answered seat-switch")
    (setf (seat-gesture seat) switch)
    (is (eq switch (seat-pending seat)) "a switch is not pending")
    (is (eq switch (seat-switch seat)) "a switch did not answer seat-switch")
    (setf (seat-gesture seat) :selecting)
    (is (null (seat-pending seat)) ":selecting answered seat-pending")
    (is (null (seat-switch seat)) ":selecting answered seat-switch")))

(test a-pending-step-on-an-inactive-tab-shows-it-active
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :b :a))) :tree '(tabbed () :a :b)))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (a (called wm :a))
           (b (called wm :b))
           (stored (seat-stored-history seat))
           (tree (cell-tree base))
           (floating (cell-floating base)))
      (is (fresh-visible-p wm a) "fixture: a is not the shown tab")
      (is (not (fresh-visible-p wm b)) "fixture: b is already shown")
      (start-stepping seat base b)
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "the inactive tab's window is not the candidate")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "the candidate is not in the base"))
      (arranged wm)
      (let ((plan (cell-plan base)))
        (is (placement-visible-p (plan-placement plan b))
            "the inactive tab's window is not placed")
        (is (not (placement-visible-p (plan-placement plan a)))
            "the other tab is still placed"))
      (is (eq stored (seat-stored-history seat))
          "the preview wrote the stored history")
      (is (eq tree (cell-tree base)) "the preview wrote the tree")
      (is (eq floating (cell-floating base)) "the preview wrote the floats"))))

(test a-step-on-a-container-previews-its-most-recent-open-window
  (let* ((wm (seated-wm '(((:base :c :b)))
                        :tree '(share-h () :a (share-v () :b :c :d))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (container (second (tree-containers (cell-tree base))))
         (b (called wm :b)))
    (start-stepping seat base container)
    (let ((candidate (orrery.wm::pending-candidate seat wm)))
      (is (eq b (and candidate (occurrence-window candidate)))
          "the container's most recent open window is not the candidate")
      (is (eq base (and candidate (occurrence-cell candidate)))
          "the candidate is not in the base"))
    (let ((subject (orrery.wm::pending-subject seat wm)))
      (is (container-p subject) "the subject is not the container")
      (is (equal (container-id container)
                 (and (container-p subject) (container-id subject)))
          "the subject is not the container"))))

(test a-container-steps-window-follows-its-own-cells-history
  (let* ((wm (seated-wm '(((:base :x) (:pins :y)))
                        :tree '(share-h () :a (share-v () :x :y))
                        :pins '(:x :y)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (container (group-of wm :x))
         (x (called wm :x))
         (y (called wm :y)))
    (setf (tier-shown-p :pinned wm) nil)
    (is-false (tier-shown-p :pinned wm) "fixture: the pins are not hidden")
    (is (eq y (occurrence-window (first (seat-stored-history seat))))
        "fixture: y is not more recent in the stored history")
    (start-stepping seat base container)
    (let ((candidate (orrery.wm::pending-candidate seat wm)))
      (is (eq x (and candidate (occurrence-window candidate)))
          "the container followed another cell's history")
      (is (eq base (and candidate (occurrence-cell candidate)))
          "the candidate is not in the base"))))

(test a-step-commits-a-window-with-its-containers
  (let* ((wm (seated-wm '(((:base :a :b :c)))
                        :tree '(share-h () :a (share-v () :b :c))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b))
         (container-id (container-id (group-of wm :b))))
    (minimise-in wm :base :b)
    (let ((container (find-container (cell-tree base) container-id)))
      (minimise-item wm base container)
      (start-stepping seat base b))
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (is (equal '(nil) (marks-in-cells wm b :minimised))
        "the committed window is still minimised")
    (let ((live (find-container (cell-tree base) container-id)))
      (is-true live "the container left the tree")
      (is (null (and live (getf (window-marks (cell-tree base) live)
                                :minimised)))
          "the container above the committed window stayed minimised"))
    (multiple-value-bind (window cell) (keyboard-focus seat wm)
      (is (eq b window) "the keyboard is not on the committed window")
      (is (eq base cell) "the keyboard is not in the base"))
    (is (equal (occurrence base b) (first (seat-stored-history seat)))
        "the stored history did not raise the committed window first")))

(test a-step-commits-a-container-with-its-inner-marks-kept
  (let* ((wm (seated-wm '(((:base :a :x :y)))
                        :tree '(share-h () :a (share-v () :x :y))))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (container-id (container-id (group-of wm :x)))
         (x (called wm :x))
         (y (called wm :y)))
    (minimise-in wm :base :x)
    (let ((container (find-container (cell-tree base) container-id)))
      (minimise-item wm base container)
      (start-stepping seat base container))
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (let ((live (find-container (cell-tree base) container-id)))
      (is-true live "the container left the tree")
      (is (null (and live (getf (window-marks (cell-tree base) live)
                                :minimised)))
          "the committed container stayed minimised"))
    (is (equal '(:on) (marks-in-cells wm x :minimised))
        "restoring the container cleared a window minimised inside it")
    (multiple-value-bind (window cell) (keyboard-focus seat wm)
      (is (eq y window) "the keyboard is not on the container's window")
      (is (eq base cell) "the keyboard is not in the base"))))

(test an-unresolved-step-commits-nothing
  (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b)
                                               :pins '(:b)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b))
         (stored (seat-stored-history seat))
         (keyboards (keyboards wm))
         (cells (mapcar (lambda (cell) (cons (cell-tree cell)
                                             (cell-floating cell)))
                        (wm-cells wm))))
    (start-stepping seat base b)
    (is (null (orrery.wm::pending-candidate seat wm))
        "a covered window resolved as a step candidate")
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (is (eq stored (seat-stored-history seat))
        "an unresolved step wrote the stored history")
    (is (equal keyboards (keyboards wm))
        "an unresolved step moved a keyboard")
    (is-true (every (lambda (cell pair)
                      (and (eq (cdr pair) (cell-floating cell))
                           (eq (car pair) (cell-tree cell))))
                    (wm-cells wm) cells)
               "an unresolved step wrote marks")
    (is (eq '*root-keymap* (seat-keymap seat))
        "the seat is not at root after release")))

(test a-covered-step-resolves-again-when-uncovered
  (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b) :pins '(:b)))
         (seat (wm-seat wm))
         (base (presented-cell wm))
         (b (called wm :b)))
    (start-stepping seat base b)
    (let ((step (seat-pending seat)))
      (is (null (orrery.wm::pending-candidate seat wm))
          "fixture: the covered step resolves")
      (setf (tier-shown-p :pinned wm) nil)
      (let ((candidate (orrery.wm::pending-candidate seat wm)))
        (is (eq b (and candidate (occurrence-window candidate)))
            "the uncovered step did not resolve again")
        (is (eq base (and candidate (occurrence-cell candidate)))
            "the uncovered step did not resolve in the base"))
      (is (eq step (seat-pending seat)) "uncovering b ended the step")
      (let ((*wm* wm))
        (leave-mode seat :commit t))
      (multiple-value-bind (window cell) (keyboard-focus seat wm)
        (is (eq b window) "release did not commit b")
        (is (eq base cell) "release did not commit b in the base")))))

(test a-move-into-the-pins-that-covers-a-steps-window-ends-the-step
  ;; the window's occurrence in another context moves, not the one the step is on
  (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b)
                                           :there '(share-h () :c) :there-floats '(:b)))
         (seat (wm-seat wm))
         (b (called wm :b)))
    (start-previewing wm seat :step :b)
    (is (eq :moved (move-window-to-cell wm seat b (pinned-cell wm)
                                           (cell-of wm (find-context wm "there"))))
        "fixture: b did not move to the pins")
    (is (null (seat-pending seat)) "the step is pending")
    (is (equal '(:a) (keyboards wm)) "the keyboard is not on the committed focus")))

(test escape-ends-an-unresolved-step
  (with-test-cancel-keys
    (flet ((unresolved-wm ()
             (let* ((wm (seated-wm '(((:base :b :a))) :tree '(share-h () :a :b)
                                                          :pins '(:b)))
                    (seat (wm-seat wm))
                    (base (presented-cell wm))
                    (b (called wm :b)))
               (mark-minimised wm :pins :b)
               (start-stepping seat base b)
               (is (null (orrery.wm::pending-candidate seat wm))
                   "fixture: the step resolves")
               (values wm seat base b))))
      (multiple-value-bind (wm seat base b) (unresolved-wm)
        (declare (ignore base))
        (let ((stored (seat-stored-history seat))
              (keyboards (keyboards wm)))
          (run-command-as wm seat #'leave-keymap)
          (is (eq '*root-keymap* (seat-keymap seat))
              "Escape did not end the step's mode")
          (is (eq stored (seat-stored-history seat))
              "Escape committed the unresolved step")
          (is (equal keyboards (keyboards wm))
              "Escape moved a keyboard: ~S -> ~S" keyboards (keyboards wm))
          (is (member :on (marks-in-cells wm b :minimised))
              "Escape restored the covered window")))
      (multiple-value-bind (wm seat base b) (unresolved-wm)
        (let ((a (called wm :a)))
          (run-command wm #'click-focus seat a)
          (is (eq '*root-keymap* (seat-keymap seat))
              "a click did not end the step's mode")
          (is (null (seat-pending seat)) "the step is still pending after a click")
          (is (equal (occurrence base a) (first (seat-stored-history seat)))
              "the click did not focus the clicked window")
          (is (member :on (marks-in-cells wm b :minimised))
              "the click restored the covered window"))))))

(test a-step-on-a-minimised-bar-is-previewed-restored
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :a :b :c)))))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (b (called wm :b)))
      (minimise-in wm :base :b)
      (multiple-value-bind (key-window key-cell) (keyboard-focus seat wm)
        (start-stepping seat base b)
        (arranged wm)
        (let ((plan (cell-plan base)))
          (is (placement-visible-p (plan-placement plan b))
              "the minimised window's bar is not previewed restored")
          (is (eq b (first (plan-history plan)))
              "the minimised window is not the plan's focus"))
        (is (equal '(:on) (marks-in-cells wm b :minimised))
            "the preview cleared the stored mark")
        (multiple-value-bind (window cell) (keyboard-focus seat wm)
          (is (eq key-window window) "the preview moved the keyboard")
          (is (eq key-cell cell) "the preview moved the keyboard"))
        (multiple-value-bind (window cell) (shown-focus seat wm)
          (is (eq b window) "shown-focus is not the minimised candidate")
          (is (eq base cell) "shown-focus is not in the base"))))))

(test a-step-on-a-minimised-container-is-previewed-restored
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :a :x :z :y)))
                          :tree '(share-h () :a (share-v () :x :y :z))))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (container-id (container-id (group-of wm :x)))
           (x (called wm :x))
           (y (called wm :y))
           (z (called wm :z)))
      (minimise-in wm :base :x)
      (let ((container (find-container (cell-tree base) container-id)))
        (minimise-item wm base container)
        (start-stepping seat base container))
      (arranged wm)
      (let ((plan (cell-plan base)))
        (is (placement-visible-p (plan-placement plan y))
            "the container's window is not previewed restored")
        (is (placement-visible-p (plan-placement plan z))
            "an open sibling under the container is not placed")
        (is (not (placement-visible-p (plan-placement plan x)))
            "a window minimised inside the container was shown")
        (is (eq y (first (plan-history plan)))
            "the container's window is not the plan's focus"))
      (is (equal '(:on) (marks-in-cells wm x :minimised))
          "the preview cleared a window minimised inside the container")
      (let ((live (find-container (cell-tree base) container-id)))
        (is (eq :on (and live (getf (window-marks (cell-tree base) live)
                                     :minimised)))
            "the preview cleared the container's stored mark")))))

(test a-step-on-a-folded-tab-group-previews-and-commits-its-last-used-tab
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :b :c :a)))
                          :tree '(share-h () :a (tabbed () :b :c))))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (c (called wm :c)))
      (minimise-in wm :base :b :c)
      (start-stepping seat base (group-of wm :b))
      (arranged wm)
      (is (placement-visible-p (plan-placement (cell-plan base) c))
          "the preview does not show the tab")
      (is (equal '(:on) (marks-in-cells wm c :minimised)) "the preview wrote the mark")
      (orrery.wm::commit-pending seat wm)
      (is (equal '(share-h () :a (tabbed () (:minimised :b) :c)) (proxy-form wm))))))

(test a-step-resolves-in-its-own-cell
  (let* ((wm (seated-wm '(((:pins :p) (:base :a))) :pins '(:p :q)))
         (seat (wm-seat wm))
         (pins (pinned-cell wm))
         (q (called wm :q)))
    (start-stepping seat pins q)
    (is (equal (occurrence pins q) (pending-candidate seat wm))
        "a step in the pinned cell did not resolve there")
    (let ((*wm* wm))
      (leave-mode seat :commit t))
    (is (equal (occurrence pins q) (first (seat-stored-history seat)))
        "release did not commit the step in its own cell")))

(test a-step-resolves-a-container-in-a-float
  (destructuring-bind (a x y) (adopted-windows :a :x :y)
    (let* ((wm (register-also
                (make-test-wm :tree (list 'share-h nil a) :focus (list a y x)
                              :floating (floats-in-box (list (list 'share-h nil x y))))
                a x y))
           (seat (wm-seat wm))
           (base (presented-cell wm))
           (container (child-item (first (cell-floating base)))))
      (is-true (container-id container) "fixture: the float's container has no id")
      (start-stepping seat base container)
      (is (equal (occurrence base x) (pending-candidate seat wm))
          "a container in a float did not resolve to its most recent window"))))

;;; Clicks and double-clicks on the bars of tiles and containers (SL-036 PHASE-10).
;;; Each press names its instant, in milliseconds; 220 is the interval.

(defmacro with-bars ((wm histories &rest arguments) &body body)
  "Run BODY with WM, SEATED-WM's of HISTORIES and ARGUMENTS, drawn once under a style
with a bar on every window."
  `(with-titled-drag-session
     (let ((,wm (seated-wm ,histories ,@arguments)))
       (manage-after-posting ,wm)
       (let ((*wm* ,wm)) (rendered ,wm))
       ,@body)))

(defun pressed-at (wm presses)
  "Press the bars of PRESSES, (SUBJECT INSTANT) each, in turn, SUBJECT the name of a
window of WM or a list with one, for the container that holds it; then name the window
with the keyboard, and those the current cell has suppressed."
  (loop for (subject instant) in presses
        for sent = (press-bar wm (if (consp subject)
                                     (group-of wm (first subject))
                                     (called wm subject))
                              instant :mouse nil)
        do (is (null (calls-named :op-start-pointer sent)) "~S took hold" subject))
  (cons (first (keyboards wm)) (suppressed-names (presented-cell wm))))

(test a-press-on-a-tiles-title-focuses-and-a-second-within-the-interval-minimises
  (loop for (case tree presses expected)
          in '(("one click" (share-h () :a :b) ((:b 1000)) (:b))
               ("the interval" (share-h () :a :b) ((:b 1000) (:b 1220)) (:a :b))
               ("after the interval" (share-h () :a :b) ((:b 1000) (:b 1221)) (:b))
               ("another tile" (share-h () :a :b) ((:b 1000) (:a 1100)) (:a))
               ("an accordion's open child" (accordion () :b :a) ((:a 1000) (:a 1100))
                (:b :a))
               ("a strip, which the first press opens" (accordion () :a :b)
                ((:b 1000) (:b 1100)) (:b))
               ("a tab (DEC-433)" (tabbed () :a :b) ((:b 1000) (:b 1100)) (:a :b))
               ("a container's strip, which the first press opens"
                (accordion () :a (share-v () :b :c)) (((:c) 1000) ((:c) 1100)) (:b)))
        do (with-bars (wm '(((:base :b :a))) :tree tree)
             (let ((answer (pressed-at wm presses)))
               (is (equal expected answer) "~A: ~S" case answer)))))

(test a-double-click-on-a-containers-open-title-minimises-it
  "DEC-433: a container's own title takes a double-click as a window's does."
  (with-bars (wm '(((:base :a :b))) :tree '(accordion () :a (share-v () :b :c)))
    (let ((answer (pressed-at wm '(((:c) 1000) ((:c) 1100)))))
      (is (equal '(:a :b :c) answer) "~S" answer))))

(test a-press-on-a-minimised-windows-bar-or-tab-restores-and-focuses-it
  "The presses of the interval that follows do nothing, on it or on another."
  (dolist (tree '((share-h () :a :b :c) (tabbed () :a :b :c) (accordion () :a :b :c)
                  (master-stack () :a :b :c)))
    (loop for (presses . expected) in '((((:b 1000)) :b)
                                        (((:b 1000) (:b 1001)) :b)
                                        (((:b 1000) (:b 1220)) :b)
                                        (((:b 1000) (:a 1220)) :b)
                                        (((:b 1000) (:a 1221)) :a))
          do (with-bars (wm '(((:base :b :c :a))) :tree tree)
               (minimise-in wm :base :b)
               (manage-after-posting wm)
               (let ((answer (pressed-at wm presses)))
                 (is (equal expected answer) "~S ~S: ~S" tree presses answer))))))

(defun group-press (group mark &key pads minimised (presses '(((:b) 1000))))
  "PRESSED-AT of PRESSES in a WM of a, GROUP and e, side by side and then in tabs, with a
in focus after c, d and b, and PADS in the shown pad: the two must agree. MINIMISED are
the windows minimised first, and then GROUP itself with MARK."
  (let ((answers
          (loop for rule in '(share-h tabbed)
                collect (with-bars (wm '(((:base :c :d :b :a))) :pads pads
                                                                 :tree (list rule () :a group :e))
                          (apply #'minimise-in wm :base minimised)
                          (when mark
                            (minimise-item wm (presented-cell wm) (group-of wm :b)))
                          (manage-after-posting wm)
                          (pressed-at wm presses)))))
    (is (equal (first answers) (second answers)) "a bar and a tab differ: ~S" answers)
    (first answers)))

(defparameter *a-group* '(accordion () :b :c :d)
  "A container with a bar of its own in a row and a tab in a tabbed container.")

(test a-press-on-a-minimised-containers-bar-opens-it-and-focuses-its-most-recent-open-window
  (is (equal '(:b) (group-press *a-group* t)) "b, the last used")
  (is (equal '(:d :b) (group-press *a-group* t :minimised '(:b))) "d, the last that is open")
  (is (equal '(:d) (group-press *a-group* t :pads '(:b))) "d, as a pad has b")
  (is (equal '(:b) (group-press *a-group* t :presses '(((:b) 1000) (:a 1220))))
      "the press that follows is ignored")
  (is (equal '(:a :b :c :d) (group-press *a-group* t :minimised '(:b :c :d)))
      "nothing open: it opens, and the focus stays")
  (is (equal '(:a :b :c :d) (group-press *a-group* t :minimised '(:b :c :d)
                                                     :pads '(:b :c :d)))
      "nothing open here, and the pad shows them all")
  (is (equal '(:a) (group-press *a-group* t :pads '(:b :c :d)))
      "all open here, and all in the pad")
  (is (equal '(:a :b :c :d) (group-press *a-group* t :minimised '(:b :c :d)
                                                     :presses '(((:b) 1000) (:e 1220))))
      "what opened nothing ignores the next press as well"))

(defun opened-by-press (tree minimised &key mark-p pads)
  "(values form keyboards): the tree literal of a WM of TREE, and where its keyboards
are, after b and c, used in the order b, c, a, are minimised as MINIMISED says, their
group too when MARK-P, and b's group's bar is pressed. PADS are in the shown pad."
  (with-bars (wm '(((:base :b :c :a))) :tree tree :pads pads)
    (apply #'minimise-in wm :base minimised)
    (when mark-p
      (minimise-item wm (presented-cell wm) (group-of wm :b)))
    (manage-after-posting wm)
    (let ((keyboards (pressed-at wm '(((:b) 1000)))))
      (values (proxy-form wm) keyboards))))

(test a-press-on-a-folded-tab-group-opens-the-tab-used-last
  (dolist (rule '(tabbed overlay))
    (dolist (mark-p '(nil t))
      (multiple-value-bind (form keyboards)
          (opened-by-press `(share-h () :a (,rule () :b :c)) '(:b :c) :mark-p mark-p)
        (is (equal `(share-h () :a (,rule () (:minimised :b) :c)) form)
            "~S, marked ~S" rule mark-p)
        (is (eq :c (first keyboards)) "~S, marked ~S" rule mark-p)))))

(test a-press-on-a-folded-tab-group-opens-a-tab-though-a-pad-has-them-all
  (is (equal '(share-h () :a (tabbed () :b (:minimised :c)))
             (opened-by-press '(share-h () :a (tabbed () :b :c)) '(:b :c)
                              :pads '(:b :c)))))

(test a-tab-group-folds-when-its-last-open-tab-leaves-and-unfolds-for-a-restored-one
  (with-bars (wm '(((:base :b :c :a))) :tree '(share-h () :a (tabbed () :b :c)))
    (flet ((folded-p ()
             (minimised-p (tree-child (cell-tree (presented-cell wm)) (group-of wm :b)))))
      (minimise-in wm :base :b)
      (is-false (folded-p) "c is open")
      (minimise-in wm :base :c)
      (is-true (folded-p))
      (restore-item (presented-cell wm) (called wm :b) wm)
      (is-false (folded-p))
      (detach-from-context wm (list (called wm :b)) (current-context wm))
      (is-true (minimised-p (first (last (container-children
                                         (cell-tree (presented-cell wm))))))
               "the open tab left"))))

(test a-press-opens-a-container-and-nothing-inside-it
  (with-bars (wm '(((:base :b :c :a))) :tree '(share-h () :a (share-v () :b :c)))
    (minimise-in wm :base :b :c)
    (minimise-item wm (presented-cell wm) (group-of wm :b))
    (manage-after-posting wm)
    (pressed-at wm '(((:b) 1000)))
    (is (equal '(share-h () :a (share-v () (:minimised :b) (:minimised :c)))
               (proxy-form wm)))))

(test a-press-on-a-bar-that-a-minimise-in-its-drain-took-away-does-nothing
  ;; the column that holds b, itself or in a container, is minimised before the press
  ;; on b's title, or on its own bar, is acted on: neither is drawn any more
  (loop for (minimised presses column expected)
          in '((() ((:b 1000)) (share-v () :b :c) (share-v () :b :c))
               ((:b) () (share-v () :b :c) (share-v () (:minimised :b) :c))
               ((:b) () (share-v () :c (share-h () :b :d))
                (share-v () :c (share-h () (:minimised :b) :d))))
        do (with-bars (wm '(((:base :c :a :b))) :tree `(share-h () :a ,column))
             (apply #'minimise-in wm :base minimised)
             (manage-after-posting wm)
             (pressed-at wm presses)
             (manage-after-posting wm (bar-press wm (called wm :b) 1100)
                                   (lambda ()
                                     (minimise-item wm (presented-cell wm) (group-of wm :c))))
             (is (equal `(share-h () :a (:minimised ,expected)) (proxy-form wm)))
             (is (equal '(:a) (keyboards wm))))))

(test a-press-on-a-group-with-nothing-open-moves-no-focus
  ;; An open container with nothing open has its own bar only as a tab.
  (flet ((tab-press (minimised &rest pads)
           (with-bars (wm '(((:base :c :d :b :a))) :pads pads
                                                    :tree (list 'tabbed () :a *a-group*))
             (apply #'minimise-in wm :base minimised)
             (manage-after-posting wm)
             (cons (first (pressed-at wm '(((:b) 1000))))
                   (and (active-cell (primary-seat wm) wm)
                        (eq (place-cell wm :pad) (active-cell (primary-seat wm) wm)))))))
    (is (equal '(:a) (tab-press '(:b :c :d))) "nothing open")
    (is (equal '(:a) (tab-press '(:b :c :d) :b :c :d)) "the pad shows them")
    (is (equal '(:d) (tab-press '(:b))) "d, the last that is open")
    (is (equal '(:d) (tab-press '() :b)) "d, as the pad has b")
    (is (equal '(:b . t) (tab-press '() :b :c :d))
        "each open one is in the pad, which takes the keyboard, as today")))

(test a-restoring-press-ends-a-pending-switch-and-one-that-focuses-nothing-does-not
  (loop for (subject . pending-p) in '((:d) ((:b) . t))
        do (with-bars (wm '(((:base :e :a)))
                          :tree '(share-h () :a (share-h () :b :c) :d :e))
             (minimise-in wm :base :b :c :d)
             (minimise-item wm (presented-cell wm) (group-of wm :b))
             (manage-after-posting wm)
             (let ((seat (primary-seat wm)))
               (enter-mode seat '*test-release-keymap*
                           (start-switch (switch-occurrences seat wm)))
               (is (seat-switch seat) "fixture: no switch is pending")
               (pressed-at wm (list (list subject 1000)))
               (is (eq pending-p (and (seat-switch seat) t)) "~S" subject)))))

(test a-slow-sequence-does-not-stretch-the-double-click-interval
  "A press has the time at which river's event came, and not that of the sequence that
acts on it: two within the interval, acted on far apart, are a double-click, and two
further apart, acted on at one time, are none."
  (loop for (second . expected) in '((1220 :a :b) (1221 :b))
        do (with-bars (wm '(((:base :b :a))) :tree '(share-h () :a :b))
             (with-clock (motion-instant now 1000)
               (let* ((proxy (make-instance 'rwm:river-seat-v1))
                      (seat (primary-seat wm))
                      (b (called wm :b)))
                 ;; River names the surface the bar was drawn on.
                 (funcall (bar-press wm b 0))
                 (setf (orrery.wm::seat-proxy seat) proxy)
                 (flet ((event (instant &aux (surface (seat-shell-interaction seat)))
                          (setf now instant)
                          (posted-message-of
                           wm (lambda ()
                                (rwm:river-seat-v1-shell-surface-interaction
                                 proxy surface)))))
                   (let ((messages (list (event 1000) (event second))))
                     (dolist (message messages)
                       (incf now 5000)
                       (manage-after-posting wm message))
                     (is (equal expected (cons (first (keyboards wm))
                                               (suppressed-names (presented-cell wm))))
                         "the second at ~D" second))))))))

(test a-press-on-a-shaded-bar-leaves-a-pending-switch-alone
  "Until its release, which restores the float and ends the switch."
  (with-bars (wm '(((:base :f :b :a))) :tree '(share-h () :a :b) :floats '(:f))
    (minimise-in wm :base :f)
    (manage-after-posting wm)
    (let ((seat (primary-seat wm)))
      (enter-mode seat '*test-release-keymap*
                  (start-switch (switch-occurrences seat wm)))
      (manage-after-posting wm)
      (let ((*wm* wm)) (rendered wm))
      (press-bar wm (called wm :f) 1000)
      (is (drag-p (seat-drag seat)) "fixture: the press took no hold")
      (is (seat-switch seat) "the press ended the switch")
      (is (equal '(:b) (keyboards wm)) "the switch previews ~S" (keyboards wm))
      (manage-after-posting wm (lambda () (drag-finish seat 1050)))
      (is (null (seat-switch seat)))
      (is (equal '(:f) (keyboards wm))))))

(test a-click-restores-a-shaded-pin-in-its-own-cell
  (with-bars (wm '(((:base :a))) :tree '(share-h () :a) :floats '(:p) :pins '(:p))
    (minimise-in wm :base :p)
    (minimise-in wm :pins :p)
    (manage-after-posting wm)
    (let ((*wm* wm)) (rendered wm))
    (press-bar wm (called wm :p) 1000)
    (manage-after-posting wm (lambda () (drag-finish (primary-seat wm) 1050)))
    (is (equal '(:p) (keyboards wm)))
    (is (equal '(() (:p)) (list (suppressed-names (pinned-cell wm))
                                (suppressed-names (presented-cell wm)))))))

;;; SL-041 PHASE-03
(test a-preview-free-plan-shows-no-candidate
  (with-zero-style
    (with-test-cancel-keys
      (let* ((*test-keymap* (test-keymap))
             (wm (make-test-wm :tree '(tabbed () a b) :area '(0 0 100 50)
                               :focus '(b a)))
             (seat (first (wm-seats wm)))
             (cell (presented-cell wm)))
        (setf (seat-keymap seat) '*test-keymap*
              (seat-gesture seat) (start-switch (history-in (seat-history seat) cell)))
        (is (eq 'b (seat-focus seat cell)))
        ;; the preview path raises the candidate
        (is (placement-visible-p (plan-placement (fresh-plan wm cell) 'b)))
        ;; without preview the stored focus shows a and leaves b's tab inactive
        (is (placement-visible-p (plan-placement (fresh-plan wm cell nil) 'a)))
        (is (not (placement-visible-p (plan-placement (fresh-plan wm cell nil) 'b)))
            "the candidate's tab was shown without preview")))))

(test a-preview-free-plan-keeps-a-minimised-candidate-suppressed
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :a :b :c)))))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm))
           (b (called wm :b)))
      (minimise-in wm :base :b)
      (start-switching seat base)
      (is (eq b (candidate-window seat)) "fixture: the candidate is b")
      (is (placement-visible-p (plan-placement (fresh-plan wm base) b))
          "the preview path did not show the minimised candidate")
      (is (not (placement-visible-p (plan-placement (fresh-plan wm base nil) b)))
          "the preview-free plan showed the minimised candidate"))))

(test a-preview-free-plan-stacks-by-the-stored-history
  (with-zero-style
    (let* ((wm (seated-wm '(((:base :g :f)))
                          :tree '(share-h () :a) :floats '(:f :g)))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm))
           (f (called wm :f))
           (g (called wm :g)))
      (start-switching seat base)
      (is (eq g (candidate-window seat)) "fixture: the candidate is g")
      (is (equal (list f g) (plan-inputs-stacking (plan-inputs wm base nil)))
          "the preview-free stacking did not follow the stored history")
      (is (eq g (first (plan-inputs-stacking (plan-inputs wm base))))
          "the preview did not raise the candidate"))))


;;; SL-040 PHASE-07: the chrome pointer.

(defun chrome-button-name-code (designator)
  "The Linux input event code of the pointer button DESIGNATOR names, from the
model's *BUTTONS* table."
  (button-code (parse-key designator)))

(test a-chrome-button-press-adds-and-release-removes-it
  (let ((seat (make-seat :seat))
        (right (chrome-button-name-code "MouseRight")))
    (chrome-button seat right t :bar '(10 . 20) 1000)
    (is (equal (list right) (seat-chrome-buttons seat))
        "the press did not add ~S to chrome-buttons: ~S"
        right (seat-chrome-buttons seat))
    (chrome-button seat right nil :bar '(10 . 20) 1500)
    (is-false (seat-chrome-buttons seat)
              "the release left chrome-buttons as ~S" (seat-chrome-buttons seat))))

(test a-left-press-records-chrome-press-and-its-release-marks-it
  (let* ((seat (make-seat :seat))
         (left (chrome-button-name-code "MouseLeft"))
         (surface :bar)
         (position '(10 . 20)))
    (chrome-button seat left t surface position 1000)
    (let ((press (seat-chrome-press seat)))
      (is-true press "the left press recorded no chrome-press")
      (when press
        (is (eq surface (chrome-press-surface press))
            "chrome-press surface is ~S, not ~S"
            (chrome-press-surface press) surface)
        (is (equal position (chrome-press-position press))
            "chrome-press position is ~S, not ~S"
            (chrome-press-position press) position)
        (is (eql 1000 (chrome-press-instant press))
            "chrome-press instant is ~S, not 1000"
            (chrome-press-instant press))
        (is-false (chrome-press-release-instant press))
        (chrome-button seat left nil surface position 1500)
        (is (eql 1500 (chrome-press-release-instant press))
            "the release left chrome-press's release instant as ~S"
            (chrome-press-release-instant press))
        (is-false (seat-chrome-buttons seat)
                  "the left release left chrome-buttons as ~S"
                  (seat-chrome-buttons seat))
        (is (eq press (seat-chrome-press seat))
            "the left release dropped or replaced chrome-press")))))

(test a-left-press-with-another-button-held-records-no-chrome-press
  (let* ((seat (make-seat :seat))
         (left (chrome-button-name-code "MouseLeft"))
         (right (chrome-button-name-code "MouseRight")))
    (chrome-button seat right t :bar '(1 . 2) 1000)
    (chrome-button seat left t :bar '(1 . 2) 1001)
    (is-false (seat-chrome-press seat)
              "a left press with right held recorded ~S" (seat-chrome-press seat))
    (let ((buttons (seat-chrome-buttons seat)))
      (is-true (member left buttons)
               "chrome-buttons lost the left button: ~S" buttons)
      (is-true (member right buttons)
               "chrome-buttons lost the right button: ~S" buttons)
      (is (= 2 (length buttons))
          "chrome-buttons holds ~S, not both buttons once" buttons))))

(test a-non-left-press-alone-records-no-chrome-press
  (let* ((seat (make-seat :seat))
         (right (chrome-button-name-code "MouseRight")))
    (chrome-button seat right t :bar '(1 . 2) 1000)
    (is-false (seat-chrome-press seat)
              "a right press alone recorded ~S" (seat-chrome-press seat))
    (is (equal (list right) (seat-chrome-buttons seat))
        "the right press changed chrome-buttons to ~S"
        (seat-chrome-buttons seat))))

(test a-second-left-press-replaces-the-chrome-press-record
  (let* ((seat (make-seat :seat))
         (left (chrome-button-name-code "MouseLeft")))
    (chrome-button seat left t :first '(1 . 2) 1000)
    (let ((first (seat-chrome-press seat)))
      (chrome-button seat left nil :first '(1 . 2) 1500)
      (chrome-button seat left t :second '(3 . 4) 2000)
      (let ((second (seat-chrome-press seat)))
        (is-false (eq first second)
                  "the second left press kept the first chrome-press")
        (is (eq :second (chrome-press-surface second))
            "the second chrome-press surface is ~S, not :SECOND"
            (chrome-press-surface second))
        (is (equal '(3 . 4) (chrome-press-position second))
            "the second chrome-press position is ~S, not (3 . 4)"
            (chrome-press-position second))
        (is (eql 2000 (chrome-press-instant second))
            "the second chrome-press instant is ~S, not 2000"
            (chrome-press-instant second))
        (is-false (chrome-press-release-instant second)
                  "the second chrome-press is marked released")))))

(test retire-chrome-pointer-clears-both-slots
  (let* ((seat (make-seat :seat))
         (left (chrome-button-name-code "MouseLeft")))
    (chrome-button seat left t :bar '(1 . 2) 1000)
    (is-true (seat-chrome-buttons seat) "fixture: no held button")
    (is-true (seat-chrome-press seat) "fixture: no chrome-press")
    (retire-chrome-pointer seat)
    (is-false (seat-chrome-buttons seat)
              "retire-chrome-pointer left chrome-buttons as ~S"
              (seat-chrome-buttons seat))
    (is-false (seat-chrome-press seat)
              "retire-chrome-pointer left chrome-press as ~S"
              (seat-chrome-press seat))))

(test chrome-pointer-handlers-only-post
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat)))
         (pointer (make-instance 'chrome-pointer :version 3))
         (stranger (make-instance 'chrome-pointer :version 3))
         (left (chrome-button-name-code "MouseLeft")))
    (setf (seat-wl-pointer seat) pointer)
    (setf (chrome-pointer-surface pointer) :bar
          (chrome-pointer-position pointer) '(5 . 7))
    ;; a button press posts, and the message records the pointer's surface and
    ;; position and the press instant read in the handler
    (with-clock (motion-instant now 1234)
      (let ((message (posted-message-of
                      wm (lambda ()
                           (wl:wl-pointer-button
                            pointer 1 100 left
                            (wl:wl-pointer-unmarshal-button-state 1))))))
        (is-false (seat-chrome-buttons seat)
                  "the handler changed chrome-buttons before its message ran")
        (is-false (seat-chrome-press seat)
                  "the handler changed chrome-press before its message ran")
        (when (functionp message)
          (funcall message)
          (let ((press (seat-chrome-press seat)))
            (is-true press "the posted button message recorded no chrome-press")
            (when press
              (is (eq :bar (chrome-press-surface press))
                  "chrome-press surface is ~S, not the pointer's :BAR"
                  (chrome-press-surface press))
              (is (equal '(5 . 7) (chrome-press-position press))
                  "chrome-press position is ~S, not the pointer's (5 . 7)"
                  (chrome-press-position press))
              (is (eql 1234 (chrome-press-instant press))
                  "chrome-press instant is ~S, not the handler's 1234"
                  (chrome-press-instant press)))))))
    ;; a leave clears the pointer's surface and position directly and posts the
    ;; retire, which clears both seat slots when it runs
    (let ((message (posted-message-of
                    wm (lambda () (wl:wl-pointer-leave pointer 2 :bar)))))
      (is-false (chrome-pointer-surface pointer)
                "wl-pointer-leave left the pointer's surface set")
      (is-false (chrome-pointer-position pointer)
                "wl-pointer-leave left the pointer's position set")
      (is-true (seat-chrome-buttons seat)
               "wl-pointer-leave cleared chrome-buttons before its message ran")
      (is-true (seat-chrome-press seat)
               "wl-pointer-leave cleared chrome-press before its message ran")
      (when (functionp message)
        (run-command wm message)
        (is-false (seat-chrome-buttons seat)
                  "the leave message left chrome-buttons as ~S"
                  (seat-chrome-buttons seat))
        (is-false (seat-chrome-press seat)
                  "the leave message left chrome-press as ~S"
                  (seat-chrome-press seat))))
    ;; a pointer no seat holds posts nothing
    (is-false (posted-by-river
               wm (lambda ()
                    (wl:wl-pointer-button
                     stranger 3 100 left
                     (wl:wl-pointer-unmarshal-button-state 1))
                    (wl:wl-pointer-leave stranger 4 :bar)))
              "a pointer no seat holds posted work")))

(test wl-seat-capabilities-with-pointer-takes-a-chrome-pointer
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat)))
         (wl-seat (make-instance 'wl:wl-seat :version 5)))
    (setf (seat-wl-seat seat) wl-seat)
    (let ((*wm* wm))
      (let ((requests (requests-sent
                       *chrome-pointer-requests*
                       (lambda ()
                         (wl:wl-seat-capabilities
                          wl-seat (wl:wl-seat-unmarshal-capability 1))))))
        (is (= 1 (length requests))
            "taking the chrome pointer sent ~S" requests)
        (let ((pointer (seat-wl-pointer seat)))
          (is-true (typep pointer 'chrome-pointer)
                   "capabilities with a pointer stored ~S, not a chrome-pointer"
                   pointer)
          (is (equal (list (list :get-pointer wl-seat pointer)) requests)
              "the get_pointer request was ~S" requests))))))

(test wl-seat-capabilities-without-pointer-releases-and-retires
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat)))
         (wl-seat (make-instance 'wl:wl-seat :version 5))
         (pointer (make-instance 'chrome-pointer :version 3))
         (left (chrome-button-name-code "MouseLeft")))
    (setf (seat-wl-seat seat) wl-seat
          (seat-wl-pointer seat) pointer)
    (chrome-button seat left t :bar '(1 . 2) 1000)
    (let ((message nil))
      (let ((*wm* wm))
        (is (equal (list (list :pointer-release pointer))
                   (requests-sent
                    *chrome-pointer-requests*
                    (lambda ()
                      (setf message
                            (posted-message-of
                             wm (lambda ()
                                  (wl:wl-seat-capabilities
                                   wl-seat
                                   (wl:wl-seat-unmarshal-capability 0))))))))
            "losing the pointer capability did not send just the pointer release"))
      (is-false (seat-wl-pointer seat)
                "losing the pointer capability left seat-wl-pointer ~S"
                (seat-wl-pointer seat))
      (is-true (seat-chrome-buttons seat)
               "the handler cleared chrome-buttons before its message ran")
      (is-true (seat-chrome-press seat)
               "the handler cleared chrome-press before its message ran")
      (when (functionp message)
        (run-command wm message)
        (is-false (seat-chrome-buttons seat)
                  "the retire message left chrome-buttons as ~S"
                  (seat-chrome-buttons seat))
        (is-false (seat-chrome-press seat)
                  "the retire message left chrome-press as ~S"
                  (seat-chrome-press seat))))))

(test reap-removed-seats-releases-chrome-pointer-and-seat-before-proxy
  (with-test-root ((test-keymap))
    (let* ((gone (make-seat :seat-gone))
           (pointer (make-instance 'wl:wl-pointer :version 3))
           (wl-seat (make-instance 'wl:wl-seat :version 5))
           (wm (make-test-wm :seats (list gone))))
      (setf (seat-wl-pointer gone) pointer
            (seat-wl-seat gone) wl-seat)
      (mark-seat-removed gone)
      (let ((requests (requests-sent *chrome-pointer-requests*
                                     (lambda () (reap-removed-seats wm)))))
        (is (equal (list (list :pointer-release pointer)
                         (list :seat-release wl-seat)
                         (list :destroy-seat :seat-gone))
                   requests)
            "reap sent ~S, not pointer release, seat release, then seat destroy"
            requests))
      (is-false (seat-wl-pointer gone)
                "reap left the removed seat's wl-pointer as ~S"
                (seat-wl-pointer gone))
      (is-false (seat-wl-seat gone)
                "reap left the removed seat's wl-seat as ~S"
                (seat-wl-seat gone))
      (is-false (wm-seats wm)
                "reap kept the removed seat in wm-seats: ~S" (wm-seats wm)))))

(test river-seat-wl-seat-binds-through-the-seam
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (stranger (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (answer (make-instance 'wl:wl-seat :version 5))
         (calls '())
         (wm (make-test-wm :seats (list seat)
                           :global-binder (lambda (name class)
                                            (push (list name class) calls)
                                            answer))))
    (let ((*wm* wm))
      (rwm:river-seat-v1-wl-seat proxy 42))
    (is (equal '((42 wl:wl-seat)) calls)
        "river's wl_seat event called the binder with ~S, not 42 for a wl-seat"
        calls)
    (is (eq answer (seat-wl-seat seat))
        "the seat stored ~S, not the wl_seat the binder answered"
        (seat-wl-seat seat))
    ;; a proxy no seat holds calls nothing
    (setf calls '())
    (let ((*wm* wm))
      (rwm:river-seat-v1-wl-seat stranger 43))
    (is-false calls
              "a proxy no seat holds called the binder with ~S" calls)))

(test chrome-pointer-enter-and-motion-track-surface-and-position
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat)))
         (pointer (make-instance 'chrome-pointer :version 3)))
    (setf (seat-wl-pointer seat) pointer)
    (is-false (posted-by-river
               wm (lambda () (wl:wl-pointer-enter pointer 1 :bar 12 34)))
              "wl-pointer-enter posted work")
    (is (eq :bar (chrome-pointer-surface pointer))
        "wl-pointer-enter recorded surface ~S, not :BAR"
        (chrome-pointer-surface pointer))
    (is (equal '(12 . 34) (chrome-pointer-position pointer))
        "wl-pointer-enter recorded position ~S, not (12 . 34)"
        (chrome-pointer-position pointer))
    (is-false (posted-by-river
               wm (lambda () (wl:wl-pointer-motion pointer 2 56 78)))
              "wl-pointer-motion posted work")
    (is (eq :bar (chrome-pointer-surface pointer))
        "wl-pointer-motion changed the surface to ~S"
        (chrome-pointer-surface pointer))
    (is (equal '(56 . 78) (chrome-pointer-position pointer))
        "wl-pointer-motion recorded position ~S, not (56 . 78)"
        (chrome-pointer-position pointer))))

;;; The session lock (RSK-007): while river says the session is locked, a seat
;;; binds only the keys marked :locked, and a press of any other gives no work.

(test a-press-under-a-lock-runs-only-a-marked-bind
  (let* ((log (make-log))
         (*root-keymap* (keymap-bind (test-keymap "Super+x" (recorder :plain log))
                                     (parse-key "XF86AudioMute") (recorder :marked log)
                                     :locked t))
         (plain (fresh-binding-proxy))
         (marked (fresh-binding-proxy))
         (seat (hold-key (seat-holding "Super+x" plain) "XF86AudioMute" marked))
         (wm (make-test-wm :seats (list seat))))
    (setf (wm-river-locked-p wm) t)
    (is (null (run-press wm plain)) "a press of an unmarked bind gave work")
    (run-press wm marked)
    (is (equal '(:marked) (log-names log)))))

(test a-locked-seat-binds-only-the-marked-keys
  (with-test-root ((keymap-bind (test-keymap "Super+x" 'focus-next)
                                (parse-key "XF86AudioMute") 'focus-next :locked t))
    (let* ((seat (make-seat :seat-live))
           (wm (make-test-wm :seats (list seat))))
      (flet ((bound ()
               (requests-sent *manage-requests*
                              (lambda () (orrery.wm::reconcile-bindings wm))
                              :results (list (cons :get-binding
                                                   (lambda (bindings seat binding &rest key)
                                                     (declare (ignore bindings seat key))
                                                     binding))))
               (sort (mapcar #'key-string (alexandria:hash-table-keys (seat-bindings seat)))
                     #'string<)))
        (is (equal '("Super+x" "XF86AudioMute") (bound)))
        (setf (wm-river-locked-p wm) t)
        (is (equal '("XF86AudioMute") (bound)) "the lock left an unmarked key bound")
        (setf (wm-river-locked-p wm) nil)
        (is (equal '("Super+x" "XF86AudioMute") (bound)) "the unlock did not rebind")))))

(test a-press-label-is-one-bounded-line-whatever-its-target-holds
  ;; built on every press: a target with a long string or a deep list, under a
  ;; caller's *print-readably*, still makes one short line naming the key
  (let* ((long (list 'spawn (make-string 5000 :initial-element #\a)))
         (deep (list 'run (reduce #'list (make-list 50 :initial-element 'x))))
         (labels (let ((*print-readably* t))
                   (mapcar (lambda (target)
                             (orrery.wm::press-label (parse-key "Super+x") target))
                           (list long deep)))))
    (dolist (label labels)
      (is (<= (length label) orrery.model::*report-length-limit*) "~D characters" (length label))
      (is (eql 0 (search "Super+x is bound to" label)) "~S" (subseq label 0 40))
      (is (not (find #\Newline label))))))

;;; A seat with nothing to focus gets a window of the presented cell (DEC-472).
;;; A MANAGE runs before each change, so that there is a plan to read the drawn
;;; order from.

(defun keyboards-around (wm change)
  "Each seat's keyboard (KEYBOARDS) after one MANAGE of WM, and after CHANGE, a
function of WM, and one more: a list of the two."
  (flet ((managed ()
           (manage-sent wm)
           (keyboards wm)))
    (list (managed)
          (progn (funcall change wm)
                 (managed)))))

(defun minimising (&rest names)
  "A change for KEYBOARDS-AROUND: minimise NAMES in the base cell."
  (lambda (wm) (apply #'minimise-in wm :base names)))

(defun entering-there (wm)
  "A change for KEYBOARDS-AROUND: switch WM to the context \"there\"."
  (run-command wm #'switch-to-context wm (find-context wm "there")))

(defun check-fallback-rows (rows)
  "Check each of ROWS, (WHAT REMEMBERED CHANGE BEFORE AFTER &REST OPTIONS):
two seats that each remember REMEMBERED, as a SEATED-WM history, in a SEATED-WM
of OPTIONS, have their keyboards on BEFORE, and on AFTER once CHANGE ran."
  (with-drag-session
    (loop for (what remembered change before after . options) in rows
          for wm = (apply #'seated-wm (list remembered remembered) options)
          do (is (equal (list (list before before) (list after after))
                        (keyboards-around wm change))
                 "~A" what))))

(test a-seat-with-nothing-to-focus-gets-the-window-its-context-shows
  (check-fallback-rows
   (list (list "a pad hides" '((:pad :p))
               (lambda (wm) (run-command wm #'hide-tier :pad))
               :p :a :pads '(:p))
         (list "the only remembered window is minimised" '((:base :b))
               (minimising :b) :b :a)
         (list "an unvisited context is entered" '((:base :b))
               #'entering-there :b :x :there '(share-h () :x :y)))))

(test a-fallback-is-never-a-pin-a-pad-or-a-minimised-window
  (check-fallback-rows
   (list ;; holds today
         (list "every window is minimised" '((:base :b))
               (minimising :a :b :c) :b nil)
         ;; holds today
         (list "the context entered is empty" '((:base :b))
               #'entering-there :b nil :there '(share-h ()))
         ;; holds today
         (list "only a shown pin and pad are left" '((:base :a))
               (minimising :a) :a nil :tree '(share-h () :a) :pins '(:p) :pads '(:q))
         (list "a tile is left beside a shown pin and pad" '((:base :a))
               (minimising :a) :a :b :pins '(:p) :pads '(:q))))
  ;; a removed seat gets none; that its history is left alone holds today
  (with-drag-session
    (let* ((wm (seated-wm '(((:base :b)) ((:base :b)))))
           (removed (second (wm-seats wm))))
      (manage-sent wm)
      (mark-seat-removed removed)
      (minimise-in wm :base :b)
      (let ((history (seat-stored-history removed)))
        (manage-sent wm)
        (is (equal '(:a) (keyboards wm)))
        (is (eq history (seat-stored-history removed)))))))

(test a-fallback-window-joins-the-history-last
  ;; so what was focused before has the keyboard again when it is shown
  (with-drag-session
    (loop for (what remembered hidden offered)
            in '(("only the float was focused" ((:base :f)) :a (:f :a))
                 ;; holds today
                 ("a tile was focused before the float" ((:base :b :f)) :b (:f :b)))
          for wm = (seated-wm (list remembered) :floats '(:f))
          do (flet ((change (change)
                      (lambda (wm) (run-command wm change :floats))))
               (is (equal (list '(:f) (list hidden))
                          (keyboards-around wm (change #'hide-tier)))
                   "~A: hiding the floats" what)
               (is (equal (list (list hidden) '(:f))
                          (keyboards-around wm (change #'show-tier)))
                   "~A: showing them again" what)
               (is (equal offered
                          (mapcar (lambda (occurrence)
                                    (window-proxy (occurrence-window occurrence)))
                                  (switch-occurrences (wm-seat wm) wm)))
                   "~A: the switcher" what)))))

(test a-fallback-float-is-the-topmost-as-drawn
  ;; no tile but a, and two floats: the first seat used the one stored first more
  ;; recently than g, stored last, so it is drawn on top; the second remembers a
  (with-drag-session
    (loop for (what used expected . options)
            in '(("a window" (:g :f) :f :floats (:f :g))
                 ("a group, by its active window" (:g :f :h) :h
                  :floats ((share-h () :f :h) :g))
                 ("a group whose active window a pin holds" (:g :f :h) :f
                  :floats ((share-h () :f :h) :g) :pins (:h)))
          for wm = (apply #'seated-wm (list (list (cons :base used)) '((:base :a)))
                          :tree '(share-h () :a) options)
          do (manage-sent wm)
             (is (not (eq (called wm :g)
                          (car (last (drawn-floats (cell-plan (presented-cell wm)))))))
                 "~A: fixture: g, stored last, is drawn on top" what)
             (minimise-in wm :base :a)
             (manage-sent wm)
             (is (eq expected (second (keyboards wm))) "~A" what))
    ;; without a plan, the last stored
    (let ((wm (seated-wm '(((:base :g :f)) ()) :tree '(share-h ()) :floats '(:f :g))))
      (manage-sent wm)
      (is (equal '(:f :g) (keyboards wm))))))

;;; Seats and two monitors

(defun switch-over-history (wm seat)
  "Start a switch on SEAT of WM over its stored history, previewing the window before."
  (let ((*wm* wm))
    (enter-mode seat '*test-release-keymap* (start-switch (seat-stored-history seat)))))

(test the-primary-seat-taking-the-focus-on-a-monitor-focuses-it
  (loop for (route take)
          in (list (list "the seat's focus"
                         (lambda (wm seat far b) (setf (seat-focus seat far wm) b)))
                   (list "a click"
                         (lambda (wm seat far b)
                           (declare (ignore far))
                           (click-focus seat b wm)))
                   (list "a committed switch"
                         (lambda (wm seat far b)
                           (declare (ignore far b))
                           (switch-over-history wm seat)
                           (commit-pending seat wm)))
                   (list "the stored cell"
                         (lambda (wm seat far b)
                           (declare (ignore b))
                           (setf (seat-stored-cell seat wm) far))))
        do (multiple-value-bind (wm seat near far a b) (two-display-wm)
             (focus-in-order seat far (list b))
             (focus-in-order seat near (list a))
             (is (eq (monitor-on wm "DP-1") (focused-monitor wm)) "~A: fixture" route)
             (funcall take wm seat far b)
             (is (eq (monitor-on wm "DP-2") (focused-monitor wm)) "~A" route)
             (is (eq far (active-cell seat wm)) "~A" route))))

(test a-second-seat-taking-the-focus-moves-no-monitor-and-falls-back-on-its-own
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :first) second)
                        :contexts '((:name "other")))
      (declare (ignore seat))
      (let ((order (copy-list (wm-monitors wm)))
            (pins (cell-of wm (pinned-context wm) "DP-2")))
        (focus-in-order second near (list a))
        (setf (seat-focus second far wm) b)
        (click-focus second b wm)
        (switch-over-history wm second)
        (let ((*wm* wm))
          (leave-mode second :commit t))
        (setf (seat-stored-cell second wm) pins)
        (is (equal order (wm-monitors wm)) "it moved the order")
        (is (null (orrery.wm::context-last-monitor (current-context wm))))
        ;; its cell has nothing in focus: the base of that cell's monitor
        (is (equal (list b far) (multiple-value-list (keyboard-focus second wm))))
        ;; a cell that is not shown: the presented one of its monitor
        (setf (seat-stored-cell second wm) (cell-of wm "other" "DP-2"))
        (is (eq far (active-cell second wm)))
        ;; a monitor with no stack shown is not one it can use
        (setf (monitor-output (monitor-on wm "DP-2")) nil)
        (is (eq near (active-cell second wm)))))))

(test a-second-seat-without-a-cell-uses-the-focused-monitor
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :first) second))
      (declare (ignore seat))
      (focus-in-order second far (list b))
      (focus-in-order second near (list a))
      (orrery.wm::forget-active-cell second (constantly t))
      (use-other-display wm)
      (is (equal (list b far) (multiple-value-list (keyboard-focus second wm))))
      (use-other-display wm)
      (is (equal (list a near) (multiple-value-list (keyboard-focus second wm)))))))

(test a-second-seat-with-no-focus-is-given-the-window-of-its-own-monitor
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :first) second))
      (declare (ignore seat near a))
      (setf (seat-stored-cell second wm) far)
      (orrery.wm::remember-fallbacks wm)
      (is (equal (list b far) (multiple-value-list (keyboard-focus second wm)))))))

(test the-primary-seat-uses-the-focused-monitor-whatever-cell-it-stored
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (focus-in-order seat far (list b))
    (focus-in-order seat near (list a))
    (setf (seat-stored-cell seat) (cell-of wm (pinned-context wm) "DP-2"))
    (is (equal (list a near) (multiple-value-list (keyboard-focus seat wm))))))

(test closing-the-last-pin-of-a-display-leaves-the-keyboard-on-that-display
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (let ((pin (identified-window "p"))
          (pins (cell-of wm (pinned-context wm) "DP-2")))
      (register-windows wm a b pin)
      (add-floats pins (floats-in-box pin))
      (focus-in-order seat near (list a))
      (focus-in-order seat far (list b))
      (setf (seat-focus seat pins wm) pin)
      (let ((order (copy-list (wm-monitors wm))))
        (orrery.wm::forget-occurrences
         wm (lambda (occurrence) (eq pin (occurrence-window occurrence))))
        (is (null (seat-stored-cell seat)) "fixture: the cell is cleared")
        (is (equal order (wm-monitors wm)))
        (is (eq (monitor-on wm "DP-2") (first order)))
        (is (equal (list b far) (multiple-value-list (keyboard-focus seat wm))))))))

(test a-preview-of-a-window-on-another-display-moves-only-the-keyboard
  (multiple-value-bind (wm seat near far a b)
      (two-display-wm :contexts '((:name "other")))
    (declare (ignore far))
    (let* ((shared (current-context wm))
           (held (find-context wm "other"))
           (there (cell-of wm held "DP-2"))
           (dp-1 (monitor-on wm "DP-1"))
           (dp-2 (monitor-on wm "DP-2")))
      (setf (monitor-held-context dp-2) held)
      (tile-last there b)
      (focus-in-order seat there (list b))
      (focus-in-order seat near (list a))
      (flet ((is-on (monitor context cell when)
               (is (eq monitor (focused-monitor wm)) "~A: the monitor" when)
               (is (eq context (current-context wm)) "~A: the context" when)
               (is (eq cell (presented-cell wm)) "~A: the presented cell" when)))
        (switch-over-history wm seat)
        (is (eq b (keyboard-focus seat wm)) "fixture: the keyboard previews")
        (is-on dp-1 shared near "previewing")
        (let ((*wm* wm))
          (leave-mode seat))
        (is-on dp-1 shared near "cancelled")
        (switch-over-history wm seat)
        (let ((*wm* wm))
          (leave-mode seat :commit t))
        (is-on dp-2 held there "committed")))))

(test removing-another-seat-leaves-the-order-of-the-displays
  (let ((second (make-seat :second)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list (make-seat :first) second))
      (declare (ignore near a b))
      (setf (seat-stored-cell seat wm) far
            (monitor-output (monitor-on wm "DP-2")) nil)
      (use-other-display wm)
      (let ((order (copy-list (wm-monitors wm))))
        (mark-seat-removed second wm)
        (is (equal order (wm-monitors wm)))))))

(test removing-the-primary-seat-focuses-the-next-ones-display
  (let ((first (make-seat :first))
        (next (make-seat :next))
        (third (make-seat :third)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :seats (list first next third))
      (declare (ignore seat))
      (focus-in-order first near (list a))
      (focus-in-order next far (list b))
      (mark-seat-removed first wm)
      (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
      ;; the one after has no cell: the focus stays where it is
      (mark-seat-removed next wm)
      (is (eq (monitor-on wm "DP-2") (focused-monitor wm))))))

(test monitor-focus-answers-the-window-used-last-there-from-the-stored-history
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (let ((c (first (adopted-windows :c)))
            (pin (first (adopted-windows :p)))
            (pins (cell-of wm (pinned-context wm) "DP-2"))
            (dp-2 (monitor-on wm "DP-2")))
        (register-windows wm a b c pin)
        (tile-last far c)
        (add-floats pins (floats-in-box pin))
        (focus-in-order seat near (list a) wm)
        (focus-in-order seat far (list c b) wm)
        (flet ((answers (window cell what)
                 (is (equal (list window cell)
                            (multiple-value-list (monitor-focus seat dp-2 wm)))
                     "~A" what)))
          (answers b far "the window used last")
          ;; the switch previews c, the one before b in the stored history
          (switch-over-history wm seat)
          (is (eq c (keyboard-focus seat wm)) "fixture: the switch previews c")
          (answers b far "not the preview")
          (let ((*wm* wm))
            (leave-mode seat))
          (setf (seat-focus seat pins wm) pin)
          (focus-in-order seat near (list a) wm)
          (answers pin pins "a pin of that display used last there"))))))

(test monitor-focus-without-history-answers-what-the-layout-shows-and-else-no-window
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore near a))
    (is (equal (list b far)
               (multiple-value-list (monitor-focus seat (monitor-on wm "DP-2") wm)))))
  (let* ((wm (two-monitor-wm :tree '(share-h ())))
         (seat (first (wm-seats wm))))
    (is (equal (list nil (cell-of wm (current-context wm) "DP-2"))
               (multiple-value-list (monitor-focus seat (monitor-on wm "DP-2") wm))))))

(test monitor-focus-passes-over-a-window-minimised-or-closed
  (with-manage-config
    (loop for (how take-away)
            in (list (list "minimised" (lambda (wm far b) (minimise-item wm far b)))
                     (list "closed" (lambda (wm far b)
                                      (declare (ignore far))
                                      (setf (window-closed-p b) t)
                                      (manage-sent wm))))
          do (multiple-value-bind (wm seat near far a b) (two-display-wm)
               (let ((c (first (adopted-windows :c))))
                 (register-windows wm a b c)
                 (tile-last far c)
                 (focus-in-order seat far (list c b) wm)
                 (focus-in-order seat near (list a) wm)
                 (funcall take-away wm far b)
                 (is (equal (list c far)
                            (multiple-value-list
                             (monitor-focus seat (monitor-on wm "DP-2") wm)))
                     "~A" how))))))

(test an-empty-display-can-be-focused-and-new-windows-then-open-there
  (with-test-root ((test-keymap))
    (with-manage-config
      (let* ((a (first (adopted-windows :a)))
             (wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a))
             (seat (first (wm-seats wm)))
             (dp-2 (monitor-on wm "DP-2"))
             (far (cell-of wm (current-context wm) "DP-2")))
        (focus-in-order seat (presented-cell wm) (list a) wm)
        (is (member :focus (kinds (manage-sent wm))) "fixture: a has the keyboard")
        (focus-monitor seat dp-2 wm)
        (is (eq dp-2 (focused-monitor wm)))
        (is (null (keyboard-focus seat wm)))
        (is (member :clear-focus (kinds (manage-sent wm))))
        (let ((new (make-window :new :new-node)))
          (alexandria:appendf (wm-windows wm) (list new))
          (manage-sent wm)
          (is (member new (owned-windows wm far)) "the window opened elsewhere")
          (is (eq new (keyboard-focus seat wm))))))))

(test focusing-a-display-ends-the-gesture-and-sends-the-focus-again
  (with-test-root ((test-keymap))
    (with-manage-config
      (multiple-value-bind (wm seat near far a b) (two-display-wm)
        (focus-in-order seat far (list b) wm)
        (focus-in-order seat near (list a) wm)
        (manage-sent wm)
        (switch-over-history wm seat)
        (is-true (seat-pending seat) "fixture: a switch is pending")
        (focus-monitor seat (monitor-on wm "DP-1") wm)
        (is (null (seat-pending seat)) "the switch is still pending")
        (is (member :focus (kinds (manage-sent wm))) "the unchanged focus was not sent")
        (is (eq a (keyboard-focus seat wm)))))))

(test a-window-both-displays-hold-comes-over-with-the-keyboard
  (with-test-root ((test-keymap))
    (with-manage-config
      (multiple-value-bind (wm seat near far a b) (two-display-wm)
        (declare (ignore b))
        (let ((dp-2 (monitor-on wm "DP-2")))
          (edit-tree far (lambda (tree) (declare (ignore tree)) (tree-of (list 'share-h nil a))))
          (focus-in-order seat near (list a) wm)
          (is (member a (owned-windows wm near)) "fixture: drawn on the first")
          (focus-monitor seat dp-2 wm)
          (is (equal (list a far) (multiple-value-list (keyboard-focus seat wm))))
          (is (member a (owned-windows wm far)))
          (is (not (member a (owned-windows wm near))))
          (manage-sent wm)
          (is (plan-placement (tier-plan (find far (wm-tiers wm) :key #'tier-cell)) a))
          (is (null (plan-placement (tier-plan (find near (wm-tiers wm) :key #'tier-cell))
                                    a))))))))

(test the-keyboard-stays-on-a-display-whose-last-window-closes
  (with-test-root ((test-keymap))
    (with-manage-config
      (multiple-value-bind (wm seat near far a b) (two-display-wm)
        (focus-in-order seat near (list a) wm)
        (focus-in-order seat far (list b) wm)
        (manage-sent wm)
        (setf (window-closed-p b) t)
        (is (member :clear-focus (kinds (manage-sent wm))))
        (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
        (is (null (keyboard-focus seat wm)))
        (is (member a (owned-windows wm near)) "the other display still has its window")))))

(test a-press-on-a-bar-of-the-other-display-focuses-it
  (with-titled-drag-session
    (let* ((wm (two-display-grab-wm))
           (seat (first (wm-seats wm)))
           (c (called wm 'c)))
      (press-bar wm c 1000)
      (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
      (is (eq c (keyboard-focus seat wm))))))

(test a-tab-pressed-on-the-other-display-brings-its-window-there
  (with-titled-drag-session
    (let* ((wm (two-display-grab-wm :far '()))
           (seat (first (wm-seats wm)))
           (a (called wm 'a))
           (near (cell-of wm (current-context wm) "DP-1"))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far (tree-of (list 'tabbed nil (called wm 'c) a)))
      (let ((*wm* wm))
        (manage-sent wm)
        (rendered wm))
      (is (member a (owned-windows wm near)) "fixture: the first display shows a")
      (press-bar wm a 1000 :cell far)
      (is (eq (monitor-on wm "DP-2") (focused-monitor wm)))
      (is (equal (list a far) (multiple-value-list (keyboard-focus seat wm)))))))

(test a-press-on-a-bar-of-the-focused-display-remembers-only-its-window
  (with-titled-drag-session
    (let* ((wm (two-display-grab-wm))
           (seat (first (wm-seats wm)))
           (b (called wm 'b)))
      (orrery.wm::replace-stored-history seat '())
      (press-bar wm b 1000)
      (is (equal (list b) (mapcar #'occurrence-window (orrery.wm::seat-stored-history seat)))))))

(defun zoomed-in-p (cell window)
  "Whether CELL's stored plan shows WINDOW fullscreen."
  (eq :fullscreen (plan-zoom-of (cell-plan cell) window)))

(test a-fullscreen-window-stays-while-the-keyboard-is-on-another-display
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (let ((c (first (adopted-windows :c)))
            (pin (first (adopted-windows :p)))
            (pins (cell-of wm (pinned-context wm) "DP-2")))
        (register-windows wm a b c pin)
        (tile-last far c)
        (add-floats pins (floats-in-box pin))
        (mark-in-cell near a :fullscreen :on)
        (flet ((stays (what)
                 (arranged wm)
                 (is (zoomed-in-p near a) "~A" what)))
          (focus-in-order seat near (list a) wm)
          (focus-in-order seat far (list c b) wm)
          (stays "the keyboard on a tile there")
          (switch-over-history wm seat)
          (is (eq c (keyboard-focus seat wm)) "fixture: previews a window there")
          (stays "previewing a window there")
          (let ((*wm* wm))
            (leave-mode seat))
          (setf (seat-focus seat pins wm) pin)
          (stays "the keyboard on a pin there"))))))

(test a-zoomed-pin-above-the-cell-used-last-shows-no-fullscreen
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (let ((pin (first (adopted-windows :p)))
            (pins (cell-of wm (pinned-context wm) "DP-2")))
        (register-windows wm a b pin)
        (add-floats pins (floats-in-box pin))
        (mark-in-cell pins pin :fullscreen :on)
        (flet ((shows (zoomed what)
                 (arranged wm)
                 (is (eq zoomed (zoomed-in-p pins pin)) "~A" what)))
          (focus-in-order seat far (list b) wm)
          (shows nil "fullscreen above the keyboard's own cell")
          (focus-in-order seat near (list a) wm)
          (shows nil "fullscreen above the cell used last on a display without the keyboard")
          ;; the keyboard is on the pin, and previews the tile under it
          (focus-in-order seat far (list b) wm)
          (setf (seat-focus seat pins wm) pin)
          (switch-over-history wm seat)
          (is (eq b (keyboard-focus seat wm)) "fixture: previews the tile under the pin")
          (shows nil "fullscreen above the tile previewed")
          (let ((*wm* wm))
            (leave-mode seat))
          (focus-in-order seat near (list a) wm)
          (shows t "the pin used last there")
          (mark-seat-removed seat wm)
          (focus-in-order seat far (list b) wm)
          (shows t "with no seat, none is above a focus"))))))

;;; A window's arrival on two monitors

(test a-dialog-with-no-parent-in-sight-goes-to-the-landing-monitor
  ;; DP-1 holds "other", so the shared context shows on DP-2 alone.
  (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "other")))
    (declare (ignore a b))
    (let ((shared (first (orrery.wm::wm-contexts wm)))
          (dialog (adopted-window :d :d-node 100 50)))
      (register-also wm dialog)
      (setf (monitor-held-context (monitor-on wm "DP-1")) (find-context wm "other"))
      (let ((focus (keyboard-focus seat wm)))
        (orrery.wm::open-dialog wm seat dialog (orrery.wm::landing-cell wm shared))
        (is (floating-entry (cell-floating far) dialog) "it is not in DP-2's cell")
        (is (null (floating-entry (cell-floating near) dialog)))
        (is (eq focus (keyboard-focus seat wm)) "it took the focus")))))

(test a-dialog-admitted-to-a-shown-pad-takes-the-keyboard-from-a-tile
  (destructuring-bind (a d) (adopted-windows :a :d)
    (let* ((wm (register-windows (make-test-wm :tree (list 'share-h nil a) :focus (list a)
                                               :area '(0 0 100 100))
                                 a d))
           (seat (first (wm-seats wm)))
           (tile (presented-cell wm))
           (pad (ensure-pad "pad" wm)))
      (summon-pad pad seat wm)
      (setf (seat-focus seat tile wm) a)
      (is (eq a (keyboard-focus seat wm)) "fixture: the keyboard is not on the tile")
      (orrery.wm::open-dialog wm seat d (cell-of wm pad))
      (is (eq d (keyboard-focus seat wm))))))

(test a-dialog-of-a-pinned-parent-on-the-other-display-takes-the-keyboard
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore far))
    (let ((pin (first (adopted-windows :p)))
          (dialog (adopted-window :d :d-node 100 50))
          (pins (cell-of wm (pinned-context wm) "DP-2")))
      (register-windows wm a b pin dialog)
      (add-floats pins (floats-in-box pin))
      (setf (window-parent dialog) pin)
      (focus-in-order seat near (list a) wm)
      (orrery.wm::open-dialog wm seat dialog (cell-of wm))
      (is (equal (list dialog pins) (multiple-value-list (keyboard-focus seat wm)))))))

(test a-new-window-joins-the-overlay-the-keyboard-is-in-on-the-focused-monitor
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore near far))
    (let ((pin (identified-window "p"))
          (pins (cell-of wm (pinned-context wm) "DP-1")))
      (register-windows wm a b pin)
      (add-floats pins (floats-in-box pin))
      (setf (seat-focus seat pins wm) pin)
      (set-hint pins pin :right)
      (let ((new (arriving-window wm "new")))
        (adopt-windows wm)
        (is (cell-holds-window-p pins new))))))

(test a-new-window-joins-no-overlay-the-keyboard-only-previews-on-another-display
  (multiple-value-bind (wm seat near far a b) (two-display-wm)
    (declare (ignore far))
    (let ((pin (identified-window "p"))
          (pins (cell-of wm (pinned-context wm) "DP-2")))
      (register-windows wm a b pin)
      (add-floats pins (floats-in-box pin))
      (set-hint pins pin :right)
      (focus-in-order seat near (list a))
      (let ((*wm* wm))
        (enter-mode seat '*test-release-keymap*
                    (start-switch (list (occurrence near a) (occurrence pins pin)))))
      (is (eq pins (active-cell seat wm)) "fixture: the preview is not the pin")
      (let ((new (arriving-window wm "new")))
        (adopt-windows wm)
        (is (cell-holds-window-p near new) "it is not in the stored cell's context")
        (is (not (cell-holds-window-p pins new)))
        (is (not (cell-holds-window-p (cell-of wm (pinned-context wm) "DP-1") new)))))))

(test a-commit-shows-the-floats-of-the-context-its-candidate-is-shown-over
  ;; F is pinned, and a float of the context DP-2 holds, whose floats are hidden.
  (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "other")))
    (declare (ignore far))
    (let* ((f (identified-window "f"))
           (other (find-context wm "other"))
           (current (current-context wm))
           (pins (cell-of wm (pinned-context wm) "DP-2"))
           (held (cell-of wm other "DP-2")))
      (register-windows wm a b f)
      (add-floats pins (floats-in-box f))
      (add-floats held (floats-in-box f))
      (setf (monitor-held-context (monitor-on wm "DP-2")) other
            (context-floats-shown-p other) nil
            (context-floats-shown-p current) nil)
      (minimise-item wm pins f)
      (focus-in-order seat near (list a))
      (enter-mode seat '*test-release-keymap*
                  (start-switch (list (occurrence near a) (occurrence pins f))))
      (let ((*wm* wm))
        (leave-mode seat :commit t))
      (is-true (context-floats-shown-p other) "the held context's floats are hidden")
      (is (not (context-floats-shown-p current)) "the current context's floats were shown"))))
