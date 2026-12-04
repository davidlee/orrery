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
  "Run BODY with *CANCEL-KEYS* bound to TEST-CANCEL-KEYS, never its default."
  `(let ((*cancel-keys* (test-cancel-keys)))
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

;;; The switcher commands. *SWITCHER-KEYMAP* is bound to a test keymap; only
;;; the trait test reads the shipped trait.

(defmacro with-test-switcher (&body body)
  "Run BODY with the test cancel keys, a test root and *SWITCHER-KEYMAP* bound to
an on-release keymap, never the shipped ones (the root is let-bound as the
neighbouring tests do)."
  `(with-test-cancel-keys
     (let ((*root-keymap* (test-keymap))
           (*switcher-keymap* (empty-keymap :exit '(:release "Super"))))
       ,@body)))

(test switch-window-declares-switcher-keymap
  "The one test about code, not config: the symbol the trait names (DEC-061)."
  (is (eq '*switcher-keymap* (entered-keymap 'switch-window))))

(test switch-window-with-fewer-than-two-windows-changes-nothing
  (with-test-switcher
    (dolist (history '(() (a)))
      (let ((seat (apply #'make-focused-seat :seat-proxy history)))
        (let ((*seat* seat))
          (is (null (switch-window))))
        (is (eq '*root-keymap* (seat-keymap seat)) "history ~S left root" history)
        (is (null (seat-switch seat)))
        (is (equal history (seat-focus-history seat)))))
    (is (null (run-command (make-test-wm :seats '()) #'switch-window)))))

(test switch-window-enters-the-switcher-with-a-pending-switch
  (with-test-switcher
    (let ((seat (make-focused-seat :seat-proxy 'a 'b 'c)))
      (let ((*seat* seat))
        (switch-window))
      (is (eq '*switcher-keymap* (seat-keymap seat)))
      (is (eq 'b (switch-candidate (seat-switch seat))))
      (is (eq 'b (seat-focus seat)))
      (is (equal '(b a c) (seat-focus-history seat)))
      ;; the stored history was never written
      (leave-mode seat)
      (is (equal '(a b c) (seat-focus-history seat))))))

(test switch-window-fast-tap-toggles
  "Super known and already up: SWITCH-WINDOW enters and commits at once, so the
seat is back at root with the previous window stored first."
  (with-test-switcher
    (let ((seat (make-focused-seat :seat-proxy 'a 'b 'c)))
      (setf (seat-known seat) *super*
            (seat-modifiers seat) 0)
      (let ((*seat* seat))
        (switch-window))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (null (seat-switch seat)))
      (is (equal '(b a c) (seat-focus-history seat)) "the toggle was not stored"))))

(test switch-next-and-switch-previous-move-the-pending-switch
  (with-test-cancel-keys
    (let* ((seat (seat-in-mode '*test-keymap* :history '(a b c)
                                              :switch (start-switch '(a b c))))
           (*seat* seat))
      (switch-next)
      (is (eq 'c (switch-candidate (seat-switch seat))))
      (is (eq 'c (seat-focus seat)))
      (switch-previous)
      (is (eq 'b (switch-candidate (seat-switch seat))))
      (switch-previous)
      (is (eq 'a (switch-candidate (seat-switch seat))) "the newest is position 0"))))

(test switch-next-and-switch-previous-do-nothing-without-a-pending-switch
  (with-test-cancel-keys
    (let* ((seat (seat-in-mode '*test-keymap* :history '(a b c)))
           (*seat* seat))
      (is (null (switch-next)))
      (is (null (switch-previous)))
      (is (null (seat-switch seat)))
      (is (equal '(a b c) (seat-focus-history seat))))
    (let ((wm (make-test-wm :seats '())))
      (is (null (run-command wm #'switch-next)))
      (is (null (run-command wm #'switch-previous))))))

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

;;; The bindings-seat: made, watched and armed by RECONCILE-XKB-SEATS, destroyed in
;;; REAP-REMOVED-SEATS. Every test below records every request it sends. A seat's
;;; requests in one sequence run get_seat, watch, eat (the last eat request wins).

(defmacro with-test-root ((root-keymap) &body body)
  "Run BODY with *ROOT-KEYMAP* bound to ROOT-KEYMAP and the test cancel keys."
  `(with-test-cancel-keys
     (let ((*root-keymap* ,root-keymap))
       ,@body)))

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
                         (list :watch-modifiers xkb 64)
                         (list :ensure-eaten xkb))
                   first-sequence))
        (is (eql 64 (seat-watched seat)))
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
      (is (eql 64 (seat-watched seat)))
      (is (eql 0 (seat-known seat)) "a watch is not a sample")
      (modifiers-changed seat 64)
      (is (eql 64 (seat-known seat)))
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
      (modifiers-changed seat 64)
      (let ((*test-sticky-keymap* *test-sticky-keymap*))
        (enter-mode seat '*test-sticky-keymap*)
        (reconcile-sent wm)
        (is (eql 0 (seat-watched seat)))
        (is (eql 0 (seat-known seat)) "the dropped bit stayed known")
        ;; Super is released while unwatched: orrery is not told
        (setf (seat-modifiers seat) 0)
        (leave-mode seat)
        (reconcile-sent wm)
        (is (eql 64 (seat-watched seat)))
        (is (eql 0 (seat-known seat)) "the re-watched bit became known")
        (enter-mode seat '*test-release-keymap*)
        (is (eq '*test-release-keymap* (seat-keymap seat)) "row 4 left at once")
        ;; a cancel key leaves it: F12 with the held Super ORed in (DEC-054)
        (let ((cancel (lookup (seat-active-keymap seat) "Super+F12")))
          (is (not (null cancel)) "the mode has no cancel key")
          (when cancel
            (run-command-as wm seat cancel)
            (is (eq '*root-keymap* (seat-keymap seat)))))))))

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
      (is (eql 64 (seat-watched seat)))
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
           (seat (seat-in-mode '*test-keymap* :watched 64))
           (wm (make-test-wm :seats (list seat))))
      (setf (seat-xkb-seat seat) proxy)
      ;; a key river ate: the handler posts, and the one-shot mode ends when it runs
      (let ((*wm* wm))
        (xkb-bindings:river-xkb-bindings-seat-v1-ate-unbound-key proxy))
      (is (eq '*test-keymap* (seat-keymap seat)) "the handler changed the seat")
      (let ((items (take-all (wm-mailbox wm))))
        (is (= 1 (length items)) "expected one posted item, got ~S" items)
        (when (and items (functionp (first items)))
          (funcall (first items))
          (is (eq '*root-keymap* (seat-keymap seat)))))
      ;; a modifiers update: the handler posts, and the item records new and known.
      ;; River's bitfields arrive unmarshalled, as (bits . keywords).
      (let ((*wm* wm))
        (xkb-bindings:river-xkb-bindings-seat-v1-modifiers-update
         proxy (rwm:river-seat-v1-unmarshal-modifiers 0)
         (rwm:river-seat-v1-unmarshal-modifiers 64)))
      (is (eql 0 (seat-modifiers seat)) "the handler changed the seat")
      (let ((items (take-all (wm-mailbox wm))))
        (is (= 1 (length items)) "expected one posted item, got ~S" items)
        (when (and items (functionp (first items)))
          (funcall (first items))
          (is (eql 64 (seat-modifiers seat)))
          (is (eql 64 (seat-known seat)))))
      ;; a proxy no seat holds posts nothing
      (let ((*wm* wm))
        (xkb-bindings:river-xkb-bindings-seat-v1-ate-unbound-key stranger)
        (xkb-bindings:river-xkb-bindings-seat-v1-modifiers-update
         stranger (rwm:river-seat-v1-unmarshal-modifiers 0)
         (rwm:river-seat-v1-unmarshal-modifiers 64)))
      (is (null (take-all (wm-mailbox wm))) "a stranger posted work"))))

(defun manage-sent (wm &key signals)
  "Every request one MANAGE of WM sends, oldest first. SIGNALS makes requests
fail, as for REQUESTS-SENT."
  (requests-sent *manage-requests* (lambda () (manage wm)) :signals signals))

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
and send its focus on SEAT."
  (let ((wm (make-test-wm :seats (list seat) :area '(0 0 100 50))))
    (push (make-window :window :window-node) (wm-windows wm))
    wm))

(defun post-end-session (wm)
  "Post to WM's mailbox the work a stop command does."
  (post (wm-mailbox wm) (lambda () (end-session wm))))

(test cancel-eating-only-armed-seats
  (with-test-root ((test-keymap))
    (let* ((*test-keymap* (test-keymap))
           (armed (armed-seat :watched 64))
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
      (is (eql 64 (seat-watched armed)))
      (is (seat-eating-p gone) "a removed seat was cancelled")
      ;; a second call has nothing left to cancel
      (is (null (requests-sent *xkb-requests* (lambda () (cancel-eating wm))))))
    ;; a failed send on one seat is contained: a warning, and the next armed seat
    ;; still gets its cancel; neither is tried again
    (let* ((failing (armed-seat))
           (next (armed-seat))
           (wm (make-test-wm :seats (list failing next)))
           (sent (requests-sent *xkb-requests* (lambda () (cancel-eating wm))
                                :signals '((:cancel-eaten 1)))))
      (is (equal '(:cancel-eaten :warning :cancel-eaten) (kinds sent)))
      (is (equal (list (seat-xkb-seat failing) (seat-xkb-seat next))
                 (mapcar #'second (remove :warning sent :key #'first))))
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
                   :set-tiled :use-ssd :get-binding :enable-binding
                   :propose-dimensions :focus)
                 (kinds (manage-sent wm))))
      (is (eq :leaving (wm-stopping wm)))
      (is (eq '*root-keymap* (seat-keymap seat)))
      (is (not (seat-eating-p seat)))
      ;; second sequence: stop and nothing after it
      (is (equal '(:stop) (kinds (manage-sent wm))))
      (is (eq :stopped (wm-stopping wm)))
      ;; third: nothing
      (is (null (manage-sent wm))))))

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
    (let* ((*test-keymap* (test-keymap))
           (seat (make-seat :seat-proxy))
           (wm (wm-with-new-window seat)))
      (setf (seat-xkb-seat seat) (fresh-xkb-seat))
      (post-end-session wm)
      (manage-sent wm)
      (is (eq :leaving (wm-stopping wm)))
      (is (seat-focus seat) "the seat focuses no window, so no step would send")
      ;; a message may change the seat in the stopping sequence, but no ordinary
      ;; step runs, so nothing reaches river but the stop: no binding, no size,
      ;; no focus
      (post (wm-mailbox wm) (lambda () (enter-mode seat '*test-keymap*)))
      (is (equal '(:stop) (kinds (manage-sent wm))))
      (is (eq '*test-keymap* (seat-keymap seat)) "the message did not run")
      (is (eq :stopped (wm-stopping wm))))))

(test contained-stop-failure
  ;; (a) the cancel fails: a warning, still :leaving, the ordinary steps still run
  ;; (reconcile-bindings makes the seat's root key), and the failed cancel is not
  ;; tried again
  (with-test-root ((test-keymap "Super+x" 'focus-next))
    (let* ((*test-keymap* (test-keymap))
           (seat (armed-seat))
           (wm (make-test-wm :seats (list seat))))
      (post-end-session wm)
      (is (equal '(:cancel-eaten :warning :manage-dirty :get-binding :enable-binding)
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
           (is (equal '(:warning :cancel-eaten :manage-dirty :ensure-eaten)
                      (kinds (manage-sent wm))))))
        (is (eq :leaving (wm-stopping wm)))
        (is (eq '*test-keymap* (seat-keymap seat)))
        (is (seat-eating-p seat))))))
