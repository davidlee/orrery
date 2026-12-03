;;;; Seats: the L2 accessors on hand-built records. No compositor, no
;;;; requests sent. See design § Focus and § State (L2).

(in-package #:orrery/tests)

(def-suite* seat :in :unit)

(defun wm-with-seats (&rest seats)
  "A WM holding SEATS, built by hand: (make-instance 'wm) needs no initargs."
  (let ((wm (make-instance 'wm)))
    (setf (wm-seats wm) seats)
    wm))

(test current-seat-prefers-bound-seat
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b))
         (wm (wm-with-seats a b)))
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
    (is (eq b (current-seat (wm-with-seats a b))))
    ;; both removed: no primary seat
    (setf (seat-removed-p b) t)
    (is (null (current-seat (wm-with-seats a b))))
    ;; no seats at all: no primary seat
    (is (null (current-seat (wm-with-seats))))
    ;; a removed seat is skipped wherever it sits in arrival order
    (let ((c (make-seat :seat-c))
          (d (make-seat :seat-d)))
      (setf (seat-removed-p d) t)
      (is (eq c (current-seat (wm-with-seats a c d)))))))

(test closed-window-falls-back-per-seat
  (let* ((a (make-seat :seat-a))
         (b (make-seat :seat-b))
         (wm (wm-with-seats a b)))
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
  (let ((*wm* (wm-with-seats)))
    (is (null (current-seat)))
    (is (null (focus-last)))
    (is (null (close-window)))))

;;; Tree-order focus: FOCUS-NEXT and FOCUS-PREVIOUS walk TREE-WINDOWS of the
;;; current cell's tree, wrapping, whatever the focus history says.

(defun focus-after (command form &rest focused)
  "The focus of a seat after COMMAND runs on a WM whose cell holds the tree
FORM, once the seat has focused each of FOCUSED in order. The WM is built by
hand (WM-WITH-CELL loads later)."
  (let ((seat (make-seat :seat-a))
        (wm (make-instance 'wm :cell (make-cell :tree (tree-of form)))))
    (setf (wm-seats wm) (list seat))
    (dolist (window focused)
      (focus-window seat window))
    (let ((*wm* wm))
      (funcall command))
    (seat-focus seat)))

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
  (let ((*wm* (wm-with-seats)))
    (finishes (focus-next))
    (finishes (focus-previous))))

;;; Presses: PRESS-BINDING turns a river press into work for the mailbox. The
;;; keymap is *TEST-KEYMAP*, bound per test, never *ROOT-KEYMAP*. Commands are
;;; closures that record into a LOG, a vector of (name . *seat*).

(defvar *test-submap* nil "A second keymap variable, bound as a target (a mode).")

(defun test-keymap (&rest key-target-pairs)
  "A keymap binding each KEY-STRING to its TARGET in KEY-TARGET-PAIRS."
  (let ((keymap (empty-keymap)))
    (loop for (key-string target) on key-target-pairs by #'cddr
          do (setf keymap (keymap-bind keymap (parse-key key-string) target)))
    keymap))

(defun rebind-test-keymap (key-string target)
  "Rebind KEY-STRING to TARGET in *TEST-KEYMAP*, as a queued rebind would."
  (setf *test-keymap* (keymap-bind *test-keymap* (parse-key key-string) target)))

(defun fresh-binding-proxy ()
  "A river-xkb-binding-v1 object that is connected to nothing."
  (make-instance 'xkb-bindings:river-xkb-binding-v1))

(defun seat-holding (key-string proxy)
  "A live seat on *TEST-KEYMAP* whose binding table holds PROXY for KEY-STRING."
  (let ((seat (make-seat :seat-proxy)))
    (setf (seat-keymap seat) '*test-keymap*
          (gethash (parse-key key-string) (seat-bindings seat)) proxy)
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
         (*test-keymap* (test-keymap "Super+x" (recorder :a log)))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (wm-with-seats seat))
         (work (press-binding wm proxy)))
    (is (functionp work) "a bound key gave no work: ~S" work)
    (rebind-test-keymap "Super+x" (recorder :b log))
    (when (functionp work) (funcall work))
    (is (equal '(:a) (log-names log))
        "expected the target bound at press (A) to run once, ran ~S" (log-names log))
    (is (every (lambda (entry) (eq seat (cdr entry))) log)
        "*seat* was not bound to the pressed seat: ~S" (map 'list #'cdr log))))

(test press-of-unbound-key-is-nil
  (let* ((log (make-log))
         (*test-keymap* (test-keymap "Super+x" (recorder :a log)))
         (held (fresh-binding-proxy))
         (seat (seat-holding "Super+x" held))
         (wm (wm-with-seats seat)))
    (is (null (press-binding wm (fresh-binding-proxy)))
        "a proxy no seat holds gave work")
    (setf *test-keymap* (test-keymap))
    (is (null (press-binding wm held))
        "a key the keymap no longer binds gave work")
    (is (zerop (length log)) "nothing should have run, ran ~S" (log-names log))))

(test press-on-removed-seat-runs-nothing
  (let* ((log (make-log))
         (*test-keymap* (test-keymap "Super+x" (recorder :a log)))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (wm-with-seats seat))
         (work (press-binding wm proxy)))
    (is (functionp work) "a live seat gave no work: ~S" work)
    ;; the removed handler's state: marked removed, no keymap
    (setf (seat-removed-p seat) t
          (seat-keymap seat) nil)
    (when (functionp work) (funcall work))
    (is (zerop (length log))
        "a seat removed after the press still ran ~S" (log-names log))
    (is (null (press-binding wm proxy))
        "a press on an already-removed seat gave work")))

(test press-of-keymap-target-warns-and-runs-nothing
  (let* ((log (make-log))
         (*test-submap* (test-keymap "x" (recorder :inner log)))
         (*test-keymap* (test-keymap "Super+m" '*test-submap*))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+m" proxy))
         (work (press-binding (wm-with-seats seat) proxy))
         (warnings '()))
    (is (functionp work) "a keymap-bound key gave no work: ~S" work)
    (handler-bind ((warning (lambda (condition)
                              (push (princ-to-string condition) warnings)
                              (muffle-warning condition))))
      (when (functionp work) (funcall work)))
    (is (and (= 1 (length warnings)) (search "modes" (first warnings)))
        "expected one warning mentioning modes, got ~S" warnings)
    (is (zerop (length log)) "a keymap target ran ~S" (log-names log))))

(test pressed-handler-posts-work
  (let* ((log (make-log))
         (*test-keymap* (test-keymap "Super+x" (recorder :a log)))
         (proxy (fresh-binding-proxy))
         (seat (seat-holding "Super+x" proxy))
         (wm (wm-with-seats seat))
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
