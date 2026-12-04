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
  (is (null (seat-focus nil)))
  (is (null (seat-focus-history nil))))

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
         (wm (make-test-wm :seats (list a b))))
    ;; seat A's history reads (w1 w2 w3): focus w3, then w2, then w1
    (focus-window a 'w3)
    (focus-window a 'w2)
    (focus-window a 'w1)
    (is (equal '(w1 w2 w3) (seat-focus-history a)))
    ;; seat B's history reads (w1 w3): focus w3, then w1
    (focus-window b 'w3)
    (focus-window b 'w1)
    (is (equal '(w1 w3) (seat-focus-history b)))
    ;; a closed window leaves every seat's history
    (forget-window wm 'w1)
    ;; each seat falls back to the next window in its own history
    (is (eq 'w2 (seat-focus a)))
    (is (eq 'w3 (seat-focus b)))
    (is (equal '(w2 w3) (seat-focus-history a)))
    (is (equal '(w3) (seat-focus-history b)))
    ;; w1 is in neither history
    (is (not (member 'w1 (seat-focus-history a))))
    (is (not (member 'w1 (seat-focus-history b))))
    ;; forgetting a window no seat was holding changes nothing
    (forget-window wm 'never-focused)
    (is (equal '(w2 w3) (seat-focus-history a)))
    (is (equal '(w3) (seat-focus-history b)))))

;;; Commands on the current seat. A seat with no focus has no window to close,
;;; so CLOSE-WINDOW has nothing to send; hand-built windows have no proxy, so a
;;; request would signal.

(test focus-last-with-one-window-changes-nothing
  (let ((seat (make-seat :seat-a)))
    (focus-window seat 'w1)
    (let ((*seat* seat))
      (is (null (focus-last))))
    (is (equal '(w1) (seat-focus-history seat)))))

(test close-window-without-focus-sends-nothing
  (let ((*seat* (make-seat :seat-a)))
    (is (null (close-window)))))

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
    (seat-focus (first (wm-seats wm)))))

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
    (when (functionp work) (funcall work))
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
    (let ((*wm* wm))
      (xkb-bindings:river-xkb-binding-v1-pressed proxy))
    (is (zerop (length log)) "the handler ran the command itself: ~S" (log-names log))
    (let ((items (take-all (wm-mailbox wm))))
      (is (= 1 (length items)) "expected one posted item, got ~S" items)
      (when (and items (functionp (first items)))
        (funcall (first items))
        (is (equal '(:a) (log-names log)) "the posted item ran ~S" (log-names log))
        (is (eq seat (cdr (aref log 0))) "*seat* was ~S, not the pressed seat"
            (cdr (aref log 0)))))
    (let ((*wm* wm))
      (xkb-bindings:river-xkb-binding-v1-pressed stranger))
    (is (null (take-all (wm-mailbox wm))) "an unbound proxy posted work")))

;;; Modes on seats. Every test binds *CANCEL-KEYS* to non-default keys and reads
;;; no shipped keymap; its root is a test keymap let-bound to *ROOT-KEYMAP*. The
;;; mode targets are *TEST-KEYMAP* and *TEST-SUBMAP* (one-shot), *TEST-STICKY-KEYMAP*
;;; and *TEST-RELEASE-KEYMAP* (on release of Super), let-bound when they need keys.

(defmacro with-test-cancel-keys (&body body)
  "Run BODY with *CANCEL-KEYS* bound to F12 and Ctrl+F12, never its default."
  `(let ((*cancel-keys* (list (parse-key "F12") (parse-key "Ctrl+F12"))))
     ,@body))

(defun seat-in-mode (keymap-symbol &key history (known 0) (modifiers 0) (watched 0) switch)
  "A live seat whose mode is KEYMAP-SYMBOL, set directly to arrange a starting
state, with focus HISTORY (most recent first) and the given modifier state and
pending SWITCH."
  (let ((seat (apply #'make-focused-seat :seat-proxy history)))
    (setf (seat-keymap seat) keymap-symbol
          (seat-known seat) known
          (seat-modifiers seat) modifiers
          (seat-watched seat) watched
          (seat-switch seat) switch)
    seat))

(defun hold-key (seat key-string proxy)
  "Make SEAT's binding table hold PROXY for KEY-STRING; return SEAT."
  (setf (gethash (parse-key key-string) (seat-bindings seat)) proxy)
  seat)

(defun run-press (wm proxy)
  "Take the press of PROXY and run its work, as the mailbox would; return the
work, NIL when the key had none."
  (let ((work (press-binding wm proxy)))
    (when work (funcall work))
    work))

(defun bind-in (keymap key-string target)
  "KEYMAP with KEY-STRING bound to TARGET."
  (keymap-bind keymap (parse-key key-string) target))

(defvar *test-not-a-keymap* 42 "A bound variable whose value is not a keymap.")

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

(test keymap-target-enters-mode
  (with-test-cancel-keys
    (let* ((log (make-log))
           (*test-submap* (test-keymap "x" (recorder :inner log)))
           (*root-keymap* (test-keymap "Super+m" '*test-submap*))
           (proxy (fresh-binding-proxy))
           (seat (seat-holding "Super+m" proxy))
           (wm (make-test-wm :seats (list seat))))
      (is (null (warnings-from (lambda () (run-press wm proxy)))))
      (is (eq '*test-submap* (seat-keymap seat)))
      (is (zerop (length log)) "a keymap target ran ~S" (log-names log)))
    ;; a keymap target pressed in a sticky mode replaces that mode
    (let* ((*test-submap* (test-keymap "x" 'focus-next))
           (*test-sticky-keymap* (bind-in *test-sticky-keymap* "Super+m" '*test-submap*))
           (*root-keymap* (test-keymap))
           (proxy (fresh-binding-proxy))
           (seat (hold-key (seat-in-mode '*test-sticky-keymap* :history '(a b c)
                                                               :switch (start-switch '(a b c)))
                           "Super+m" proxy))
           (wm (make-test-wm :seats (list seat))))
      (run-press wm proxy)
      (is (eq '*test-submap* (seat-keymap seat)))
      ;; replacing a mode discards its switch and stores nothing
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat))))))

(test one-shot-leaves-before-command
  (with-test-cancel-keys
    (let* ((seen '())
           (*test-submap* (test-keymap))
           (*test-keymap* (test-keymap "Super+x" (lambda () (push (seat-keymap *seat*) seen))
                                       "Super+e" (lambda () (enter-keymap '*test-submap*))))
           (*root-keymap* (test-keymap))
           (observed (fresh-binding-proxy))
           (entering (fresh-binding-proxy))
           (seat (hold-key (hold-key (seat-in-mode '*test-keymap* :history '(a b c)
                                                                   :switch (start-switch '(a b c)))
                                     "Super+x" observed)
                           "Super+e" entering))
           (wm (make-test-wm :seats (list seat))))
      ;; the command runs with the seat already back at root
      (run-press wm observed)
      (is (equal '(*root-keymap*) seen) "the command saw the mode ~S" seen)
      (is (eq '*root-keymap* (seat-keymap seat)))
      ;; the one-shot leave discarded the switch and stored nothing
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat)))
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
          (switch (start-switch '(a b c))))
      (let ((one-shot (seat-in-mode '*test-keymap* :history '(a b c)
                                                   :switch (start-switch '(a b c)))))
        (unbound-key one-shot)
        (is (eq '*root-keymap* (seat-keymap one-shot)))
        (is (null (seat-switch one-shot)))
        (is (equal '(a b c) (seat-focus-history one-shot))))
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
      (enter-mode seat '*test-release-keymap* (start-switch (seat-focus-history seat)))
      (is (eq 'b (seat-focus seat)) "the preview did not follow the candidate")
      ;; a window adopted during the switch is in the stored history
      (focus-window seat 'd)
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
      (is (equal '(b d a c) (seat-focus-history seat)))
      ;; the commit is stored: a later mode and exit without commit keeps it
      (enter-mode seat '*test-keymap*)
      (leave-mode seat)
      (is (equal '(b d a c) (seat-focus-history seat)))
      ;; entering over a pending switch with no new one discards it, storing nothing
      (enter-mode seat '*test-keymap* (start-switch (seat-focus-history seat)))
      (enter-mode seat '*test-submap*)
      (is (null (seat-switch seat)))
      (is (equal '(b d a c) (seat-focus-history seat))))))

(test cancel-discards-switch
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (proxy (fresh-binding-proxy))
           (seat (hold-key (make-focused-seat :seat-proxy 'a 'b 'c) "Super+F12" proxy))
           (wm (make-test-wm :seats (list seat))))
      ;; a cancel key pressed through its binding
      (enter-mode seat '*test-release-keymap* (start-switch (seat-focus-history seat)))
      (is (eq 'b (seat-focus seat)))
      (is (functionp (run-press wm proxy)) "the cancel key gave no work")
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (eq 'a (seat-focus seat)))
      ;; the leave-keymap command
      (enter-mode seat '*test-release-keymap* (start-switch (seat-focus-history seat)))
      (run-command-as wm seat #'leave-keymap)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat))))))

(test released-entry-leaves-at-once
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (seat (make-focused-seat :seat-proxy 'a 'b 'c)))
      (setf (seat-known seat) *super*
            (seat-modifiers seat) 0)
      (enter-mode seat '*test-release-keymap* (start-switch (seat-focus-history seat)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(b a c) (seat-focus-history seat)) "the entry did not commit"))))

(test unknown-modifier-entry-stays
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (switch (start-switch '(a b c))))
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
    (let* ((enter (lambda ()
                    (enter-mode (current-seat) '*test-release-keymap*
                                (start-switch (seat-focus-history (current-seat))))))
           (*root-keymap* (test-keymap "Super+Tab" enter))
           (proxy (fresh-binding-proxy))
           (seat (hold-key (make-focused-seat :seat-proxy 'a 'b) "Super+Tab" proxy))
           (wm (make-test-wm :seats (list seat))))
      (setf (seat-watched seat) *super*)
      (post (wm-mailbox wm) (lambda () (modifiers-changed seat 0)))
      (post (wm-mailbox wm) (press-binding wm proxy))
      (is (null (warnings-from (lambda () (run-contained (take-all (wm-mailbox wm)))))))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (eq 'b (seat-focus seat)) "the fast tap did not toggle to the previous window"))))

(test enter-keymap-rejects-non-keymap
  (with-test-cancel-keys
    (let ((*root-keymap* (test-keymap))
          (*test-keymap* (test-keymap)))
      (dolist (bad (list '*test-not-a-keymap* 'orrery-test-unbound-symbol 'focus-next))
        (dolist (start (list '*test-keymap* '*root-keymap*))
          (let* ((switch (and (eq start '*test-keymap*) (start-switch '(a b c))))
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
                                              :switch (start-switch '(a b c))))
           (wm (make-test-wm :seats (list seat))))
      ;; entering root is an exit: the switch is discarded, nothing stored
      (run-command-as wm seat #'enter-keymap '*root-keymap*)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat)))
      ;; at root with nothing pending it changes nothing
      (run-command-as wm seat #'enter-keymap '*root-keymap*)
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat)))
      ;; a switch offered with root is ignored, not stranded at root
      (enter-mode seat '*root-keymap* (start-switch '(a b c)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat))))))

(test seat-removal-drops-switch
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (*test-keymap* (test-keymap))
           (proxy (make-instance 'rwm:river-seat-v1))
           (seat (make-seat proxy))
           (wm (make-test-wm :seats (list seat))))
      (setf (seat-keymap seat) '*test-release-keymap*
            (seat-switch seat) (start-switch '(a b c)))
      (let ((*wm* wm))
        (rwm:river-seat-v1-removed proxy))
      (is (seat-removed-p seat))
      (is (null (seat-keymap seat)))
      (is (null (seat-switch seat)))
      ;; messages queued before the removal run after it and revive nothing
      (enter-mode seat '*test-keymap* (start-switch '(a b c)))
      (is (null (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (leave-mode seat :commit t)
      (is (null (seat-keymap seat)))
      (modifiers-changed seat 0)
      (is (null (seat-keymap seat))))))

(test forget-window-updates-switch
  (with-test-cancel-keys
    (let* ((seat (seat-in-mode '*test-keymap* :history '(a b c)
                                              :switch (start-switch '(a b c))))
           (wm (make-test-wm :seats (list seat))))
      (is (eq 'b (seat-focus seat)))
      ;; a window ahead of the candidate leaves: the candidate stays b
      (forget-window wm 'a)
      (is (eq 'b (switch-candidate (seat-switch seat))))
      (is (eq 'b (seat-focus seat)))
      ;; the candidate leaves: the next window takes its place
      (forget-window wm 'b)
      (is (eq 'c (switch-candidate (seat-switch seat))))
      (is (eq 'c (seat-focus seat)))
      ;; the stored history lost both
      (leave-mode seat)
      (is (equal '(c) (seat-focus-history seat))))))

(test step-switch-moves-candidate
  (with-test-cancel-keys
    (let ((seat (seat-in-mode '*test-keymap* :history '(a b c)
                                             :switch (start-switch '(a b c)))))
      (step-switch seat :next)
      (is (eq 'c (switch-candidate (seat-switch seat))))
      (is (eq 'c (seat-focus seat)))
      (step-switch seat :previous)
      (is (eq 'b (switch-candidate (seat-switch seat))))
      (is (eq 'b (seat-focus seat))))
    ;; without a pending switch there is nothing to step
    (let ((seat (seat-in-mode '*test-keymap* :history '(a b c))))
      (step-switch seat :next)
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat))))))

(test leave-every-mode-returns-to-root
  (with-test-cancel-keys
    (let* ((*root-keymap* (test-keymap))
           (*test-keymap* (test-keymap))
           (one (seat-in-mode '*test-keymap* :history '(a b)))
           (two (seat-in-mode '*test-release-keymap* :history '(x y z)
                                                     :switch (start-switch '(x y z))))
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
      (is (equal '(a b) (seat-focus-history one)))
      (is (equal '(x y z) (seat-focus-history two))))))

;;; The effective history: while a switch is pending, a seat's focus reads as
;;; its history with the candidate raised, and the plan follows the primary seat.

(test preview-while-pending
  (with-test-cancel-keys
    (let* ((*test-keymap* (test-keymap))
           (wm (make-test-wm :tree '(tabbed () a b) :area '(0 0 100 50) :focus '(b a)))
           (seat (first (wm-seats wm))))
      ;; the stored history (a b) shows a; guards the fixture
      (is (equal '(a b) (seat-focus-history seat)))
      (is (fresh-visible-p wm 'a))
      (is (not (fresh-visible-p wm 'b)))
      ;; a pending switch makes b the candidate: focus and the fresh plan follow
      (setf (seat-keymap seat) '*test-keymap*
            (seat-switch seat) (start-switch (seat-focus-history seat)))
      (is (eq 'b (seat-focus seat)))
      (is (placement-visible-p (plan-placement (fresh-plan wm) 'b)))
      (is (not (fresh-visible-p wm 'a)))
      ;; leaving without a commit restores the stored history, which never changed
      (leave-mode seat)
      (is (equal '(a b) (seat-focus-history seat)))
      (is (fresh-visible-p wm 'a)))))

(test secondary-seat-preview-moves-focus-only
  (with-test-cancel-keys
    (let* ((*test-keymap* (test-keymap))
           (primary (make-focused-seat :primary 'a 'b))
           (secondary (make-focused-seat :secondary 'a 'b))
           (wm (make-test-wm :tree '(tabbed () a b) :area '(0 0 100 50)
                             :seats (list primary secondary))))
      (setf (seat-keymap secondary) '*test-keymap*
            (seat-switch secondary) (start-switch (seat-focus-history secondary)))
      (is (eq 'b (seat-focus secondary)))
      (is (eq 'a (seat-focus primary)))
      (is (fresh-visible-p wm 'a) "a secondary seat's preview moved the plan")
      (is (not (fresh-visible-p wm 'b))))))
