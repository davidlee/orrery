(in-package #:orrery/tests)

;;;; The manage sequence's drain and its containment, on a WM without river: an
;;;; item that fails or unwinds loses only itself, and the one request a stranded
;;;; queue is owed is sent only where nothing orrery sends can follow it wrongly.

(def-suite* restore :in :unit)

(defun manage-reported (wm &rest keys)
  "As MANAGE-RECORDED with KEYS, with what MANAGE wrote on *ERROR-OUTPUT* as a
second value: (values SENT REPORT UNWOUND-P). What it wrote is a restore's own
notes; a failure a containment point stops goes to the sink, which SENT records."
  (let ((error-output (make-string-output-stream)))
    (multiple-value-bind (sent unwound-p)
        (apply #'manage-recorded wm :error-output error-output keys)
      (values sent (get-output-stream-string error-output) unwound-p))))

(defun replacing-step (symbol function)
  "An AROUND for MANAGE-RECORDED that runs MANAGE with the global function SYMBOL,
a step of MANAGE, replaced by FUNCTION."
  (lambda (thunk)
    (call-with-definitions (list (cons symbol function)) thunk)))

(defun with-default-sink (thunk)
  "Call THUNK with the default containment sink, which writes a line on
*ERROR-OUTPUT*: an AROUND for MANAGE-RECORDED, that records no report."
  (let ((*report-contained* #'orrery.model:default-report))
    (funcall thunk)))

(defun around-all (&rest arounds)
  "An AROUND that runs the thunk inside each of AROUNDS, the first outermost."
  (lambda (thunk)
    (funcall (reduce (lambda (around inner)
                       (lambda () (funcall around inner)))
                     arounds :from-end t :initial-value thunk))))

(defun exhausting-item (record name)
  "An item that calls RECORD with NAME, then exhausts the control stack."
  (lambda ()
    (funcall record name)
    (recurse-forever 0)))

(defun unwinding-noting-item (record name)
  "An item that calls RECORD with NAME, then unwinds the sequence."
  (let ((unwind (unwinding-item)))
    (lambda ()
      (funcall record name)
      (funcall unwind))))

(test an-item-after-one-that-exhausts-the-stack-still-runs
  ;; ISS-009: the drain contains it, reports it once, and the sequence goes on
  (let* ((wm (make-test-wm))
         (ran '())
         (record (lambda (name) (push name ran))))
    (post-all wm
              (noting-item :one record)
              (exhausting-item record :two)
              (noting-item :three record))
    (multiple-value-bind (sent unwound-p) (manage-recorded wm)
      (is-false unwound-p)
      (is (equal '(:one :two :three) (reverse ran)))
      (is (= 1 (length (contained-in sent))))
      (is (subtypep (second (first (contained-in sent))) 'storage-condition))
      (is (null (calls-named :manage-dirty sent))))
    (is (null (queued-items (wm-mailbox wm))))))

(test a-failed-item-costs-only-itself-and-the-sequence-arranges-and-focuses
  ;; ISS-009 (RV-298 F-6): a stack exhaustion, a serious condition that is not an
  ;; ERROR, and an interrupt each cost only their message, and the rest of the
  ;; same sequence does real work: a stale cell is replanned, a focus is sent
  (dolist (failure (list (cons 'stack-exhausted (lambda () (recurse-forever 0)))
                         (cons 'sb-ext:timeout (lambda () (error 'sb-ext:timeout)))
                         (cons 'sb-sys:interactive-interrupt
                               (lambda () (error 'sb-sys:interactive-interrupt)))))
    (call-with-strip-over-pin-stale
     (lambda (wm f pinned-before)
       (let* ((ran '())
              (record (lambda (name) (push name ran))))
         (post-all wm
                   (noting-item :one record)
                   (lambda () (funcall record :two) (funcall (cdr failure)))
                   (noting-item :three record))
         (multiple-value-bind (sent unwound-p) (manage-recorded wm)
           (is-false unwound-p "~S unwound the sequence" (car failure))
           (is (equal '(:one :two :three) (reverse ran))
               "~S: the messages that ran were ~S" (car failure) (reverse ran))
           (is (= 1 (length (contained-in sent)))
               "~S: expected one contained failure, got ~S" (car failure) (contained-in sent))
           (is (not (eq pinned-before (cell-plan (pinned-cell wm))))
               "~S: the stale pinned cell was not replanned" (car failure))
           (is (member (window-proxy f) (mapcar #'third (calls-named :focus sent)))
               "~S: the focus change was not sent" (car failure))
           (is (null (queued-items (wm-mailbox wm))) "~S stranded a message" (car failure))))))))

(test an-item-after-one-that-unwinds-still-runs
  (let* ((wm (make-test-wm))
         (ran '())
         (record (lambda (name) (push name ran))))
    (post-all wm
              (noting-item :one record)
              (unwinding-noting-item record :two)
              (noting-item :three record))
    (is (equal '(:manage-dirty) (kinds (manage-recorded wm)))
        "the unwound drain did not ask for exactly one more sequence")
    (is (equal '(:one :two) (reverse ran)))
    (post-all wm (noting-item :four record))
    (is (null (calls-named :manage-dirty (manage-recorded wm)))
        "the follow-up sequence asked for another")
    (is (equal '(:one :two :three :four) (reverse ran))
        "the third did not run before the later item, or the second ran again")))

(test no-request-after-the-stop-is-sent
  (let* ((wm (make-test-wm))
         (ran '())
         (record (lambda (name) (push name ran))))
    (setf (wm-stopping wm) :stopped)
    (post-all wm
              (unwinding-noting-item record :one)
              (noting-item :two record)
              (noting-item :three record))
    (is (null (manage-recorded wm)) "a sequence after the stop sent a request")
    (is (null ran) "a message ran after the stop")
    (is (= 3 (length (queued-items (wm-mailbox wm)))))))

(test an-unwind-that-leaves-nothing-queued-requests-nothing
  (let ((wm (make-test-wm))
        (ran '()))
    (post-all wm (unwinding-noting-item (lambda (name) (push name ran)) :only))
    (is (null (manage-recorded wm)))
    (is (equal '(:only) ran) "the item did not run")
    (is (null (queued-items (wm-mailbox wm))))))

(defun faulting-before-the-drain (thunk)
  "Call THUNK with CLEAR-ENDED-DRAGS, the step before the drain, signalling an
error."
  (funcall (replacing-step 'orrery.wm::clear-ended-drags
                           (lambda (wm)
                             (declare (ignore wm))
                             (error "orrery test: the step before the drain failed.")))
           thunk))

(test a-fault-before-the-drain-requests-nothing
  (let ((wm (make-test-wm))
        (ran '()))
    (post-all wm (noting-item :one (lambda (name) (push name ran))))
    (dotimes (sequence 3)
      (let ((sent (manage-recorded wm :around #'faulting-before-the-drain)))
        (is (equal '(:error) (kinds sent))
            "sequence ~D: the step did not fault, or sent a request: ~S" sequence sent)))
    (is (null ran) "the item ran past the fault")
    (is (= 1 (length (queued-items (wm-mailbox wm)))))))

(test an-exit-session-sequence-sends-nothing-after-it
  ;; an item posted from another thread while exit_session is sent: the drain
  ;; had returned, so nothing asks for a sequence that would follow the exit
  (let* ((wm (session-wm 6))
         (ran '())
         (late (noting-item :late (lambda (name) (push name ran)))))
    (request-exit wm)
    (let ((sent (manage-recorded
                 wm :functions (append *exit-session-requests* *manage-requests*)
                    :results (list (cons :exit-session
                                         (lambda (manager)
                                           (declare (ignore manager))
                                           (post (wm-mailbox wm) late)))))))
      (is (eq :exit-session (first (first (last sent))))
          "something follows exit_session: ~S" (kinds sent))
      (is (= 1 (length (calls-named :exit-session sent)))))
    (is (equal (list late) (queued-items (wm-mailbox wm))))
    (is (null ran))))

(test a-drain-that-returned-sends-no-manage-dirty
  (let ((wm (make-test-wm))
        (ran '()))
    (post-all wm (noting-item :one (lambda (name) (push name ran)))
              (lambda () (error "an item fails")))
    (let ((sent (manage-recorded wm)))
      (is (equal '(:one) ran))
      (is (equal '(("a mailbox message" simple-error)) (contained-in sent)))
      (is (null (calls-named :manage-dirty sent)) "~S" sent))))

(test send-manage-dirty-asks-the-wm-s-manager-for-one-sequence
  (let ((wm (make-test-wm :manager :the-manager)))
    (is (equal '((:manage-dirty :the-manager))
               (requests-sent *manage-requests* (lambda () (send-manage-dirty wm)))))))

(test leave-for-stop-sends-the-one-manage-dirty
  (let ((wm (make-test-wm))
        (ran '()))
    (post-all wm (noting-item :one (lambda (name) (push name ran))))
    (setf (wm-stopping wm) :requested)
    (let ((sent (manage-recorded wm)))
      (is (equal '(:one) ran))
      (is (eq :leaving (wm-stopping wm)))
      (is (= 1 (length (calls-named :manage-dirty sent))) "~S" (kinds sent)))))

(test a-sink-that-fails-cannot-strand-the-queue
  ;; the report is contained too: the items after the failing one still run,
  ;; and nothing is owed a request
  (let* ((wm (make-test-wm))
         (ran '())
         (record (lambda (name) (push name ran))))
    (post-all wm
              (lambda () (error "an item fails"))
              (noting-item :two record)
              (noting-item :three record))
    (let ((sent (manage-recorded wm :around #'failing-sink)))
      (is (null (calls-named :manage-dirty sent)) "~S" sent)
      (is (null (calls-named :error sent)) "~S" sent))
    (is (equal '(:two :three) (reverse ran)))
    (is (null (queued-items (wm-mailbox wm))))))

;;; The default sink's report: nothing escapes, and the line is bounded.

(defun contained-line (condition &key (around #'funcall))
  "The line the default sink writes when CONDITION stops a step named \"a step\",
AROUND (called with the thunk) wrapping it, and the serious condition that
escaped it, or NIL, as two values."
  (let* ((stream (make-string-output-stream))
         (escape (escaped (lambda ()
                            (let ((*error-output* stream))
                              (with-default-sink
                                  (lambda ()
                                    (funcall around
                                             (lambda ()
                                               (call-contained "a step"
                                                               (lambda () (error condition))))))))))))
    (values (get-output-stream-string stream) escape)))

(test the-default-sink-names-what-and-the-condition
  (multiple-value-bind (text escape)
      (contained-line (make-condition 'secretive))
    (is (null escape))
    (is (search "a step" text))
    (is (search "SECRET-TEXT" text))))

(test the-default-sink-survives-a-report-that-signals-or-recurses
  (dolist (type '(failing-report runaway-report))
    (multiple-value-bind (text escape) (contained-line (make-condition type))
      (is (null escape) "~S: ~S escaped" type escape)
      (is (search "a step" text))
      (is (search (symbol-name type) text)))))

(test the-default-sink-does-not-warn
  (let ((warned '()))
    (multiple-value-bind (text escape)
        (contained-line (make-condition 'secretive)
                        :around (lambda (thunk)
                                  (handler-bind ((warning (lambda (warning)
                                                            (push warning warned)
                                                            (error "the outer handler signals"))))
                                    (funcall thunk))))
      (is (null escape) "an outer warning handler stopped the report: ~S" escape)
      (is (null warned))
      (is (search "SECRET-TEXT" text)))))

(test the-default-sink-survives-a-stream-that-fails
  (let ((escape (escaped (lambda ()
                           (let ((*error-output* (make-instance 'exhausted-stream)))
                             (with-default-sink
                                 (lambda ()
                                   (call-contained "a step"
                                                   (lambda ()
                                                     (error (make-condition 'secretive)))))))))))
    (is (null escape) "~S escaped" escape)))

(test the-default-sink-bounds-a-deeply-nested-report
  (multiple-value-bind (text escape)
      (contained-line (make-condition 'simple-error
                                      :format-control "deep: ~S"
                                      :format-arguments (list (deeply-nested-list 400000))))
    (is (null escape) "~S escaped" escape)
    (is (search "deep:" text))
    (is (< (length text) 1000))))

(test a-serious-condition-that-is-not-an-error-is-contained-and-reported
  (multiple-value-bind (text escape) (contained-line 'storage-condition)
    (is (null escape) "~S escaped" escape)
    (is (search "a step" text))
    (is (search "STORAGE-CONDITION" text))))

;;;; The publish point: every manage sequence, however it ends, hands the
;;;; subscribers the state it leaves, and nothing while a restore is unsettled.

(defun renaming-item (wm name)
  "A mailbox item that names WM's current context NAME."
  (lambda ()
    (name-context wm (current-context wm) name)))

(defun signalling-subscriber (thunk)
  "A state subscriber that calls THUNK, which signals."
  (lambda (old new)
    (declare (ignore old new))
    (funcall thunk)))

(defun failing-step ()
  "An AROUND for MANAGE-RECORDED: a step after the mailbox, RECONCILE-BINDINGS,
signals an error."
  (replacing-step 'orrery.wm::reconcile-bindings
                  (lambda (wm)
                    (declare (ignore wm))
                    (error "orrery test: the step failed."))))

(defun exhausting-step ()
  "An AROUND for MANAGE-RECORDED: a step after the mailbox, RECONCILE-BINDINGS,
exhausts the control stack."
  (replacing-step 'orrery.wm::reconcile-bindings
                  (lambda (wm)
                    (declare (ignore wm))
                    (recurse-forever 0))))

(defun step-error-text (sent)
  "The text of the error that left MANAGE, as MANAGE-RECORDED records it in SENT."
  (second (first (calls-named :error sent))))

(defun named-in-p (name snapshot)
  "True when a context of SNAPSHOT is named NAME."
  (member name (snapshot-names snapshot) :test #'equal))

;;; Publishing: when, and what

(test a-change-is-published-once
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (is (= 1 (call-count calls)))
    (is (null (first (first (funcall calls)))) "the first publish's old snapshot is not NIL")
    (let ((first-state (last-published calls)))
      (post-all wm (renaming-item wm "work"))
      (manage-recorded wm)
      (is (= 2 (call-count calls)))
      (destructuring-bind (old new) (second (funcall calls))
        (is (eq first-state old))
        (is (named-in-p "work" new))
        (is (not (named-in-p "work" old)))))))

(test no-change-no-publish
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (manage-recorded wm)
    (manage-recorded wm)
    (is (= 1 (call-count calls)))))

(test a-focus-act-that-leaves-the-order-as-it-was-publishes-nothing
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (let ((before (seat-stored-history (current-seat wm))))
      (setf (seat-focus (current-seat wm) (presented-cell wm)) b)
      (is (not (eq before (seat-stored-history (current-seat wm))))
          "the focus act made no new history: the test proves nothing"))
    (manage-recorded wm)
    (is (= 1 (call-count calls)))))

(defun saved-fact-edits ()
  "Each fact a snapshot saves, named, with an edit of a SAVED-WM's state that
changes just it: an alist of the name and a function of (WM A B)."
  (flet ((edit (name function)
           (cons name (lambda (wm a b)
                        (declare (ignorable wm a b))
                        (funcall function wm a b)))))
    (list
     (edit "a context's name"
           (lambda (wm a b)
             (declare (ignore a b))
             (name-context wm (current-context wm) "renamed")))
     (edit "a context's policy"
           (lambda (wm a b)
             (declare (ignore a b))
             (setf (context-new-window-policy (current-context wm)) :after-focused)))
     (edit "whether a context's floats are shown"
           (lambda (wm a b)
             (declare (ignore a b))
             (setf (context-floats-shown-p (current-context wm)) nil)))
     (edit "the current context"
           (lambda (wm a b)
             (declare (ignore a b))
             (switch-to-context wm (find-context wm "other"))))
     (edit "whether a window is minimised"
           (lambda (wm a b)
             (declare (ignore b))
             (mark-in-cell (presented-cell wm) a :minimised :on)))
     (edit "the box a window remembers"
           (lambda (wm a b)
             (declare (ignore wm b))
             (orrery.wm::remember-box a (apply #'rect *float-box*))))
     (edit "the size a client reports"
           (lambda (wm a b)
             (declare (ignore b))
             (window-sized wm a 640 480)))
     (edit "a window's attributes"
           (lambda (wm a b)
             (declare (ignore wm b))
             (setf (window-attributes a) (list (cons "key" "value")))))
     (edit "a client's zoom request"
           (lambda (wm a b)
             (declare (ignore b))
             (client-requests wm a :fullscreen t)))
     (edit "the focus"
           (lambda (wm a b)
             (declare (ignore b))
             (setf (seat-focus (current-seat wm) (presented-cell wm)) a))))))

(test each-saved-fact-triggers-a-publish
  (loop for (name . edit) in (saved-fact-edits)
        do (with-saved-wm (wm a b calls)
             (manage-recorded wm)
             (funcall edit wm a b)
             (manage-recorded wm)
             (is (= 2 (call-count calls)) "~A did not publish" name))))

;;; The current pad, as a snapshot holds it (SL-032)

(defun snapshotted-pad (wm)
  "The current pad a snapshot of WM holds."
  (only-pad (state-snapshot wm)))

(defun closed-window-wm (closed-in)
  "A WM whose pad \"term\" is shown, after a window closed under the keyboard, so
that the newest focus left is in the other cell: (values WM PAD). CLOSED-IN
:BASE: A, then the pad's P, then B in the base, which closes. CLOSED-IN :PAD: the
pad's P, then A in the base, then the pad's Q, which closes."
  (multiple-value-bind (wm pad seat named)
      (identified-pad-wm '("a" "b") '("p" "q"))
    (summon-pad pad seat wm)
    (let ((order (ecase closed-in (:base '("p" "b")) (:pad '("p" "a" "q")))))
      (dolist (name order)
        (take-focus seat (funcall named name) wm))
      (close-and-reap wm (funcall named (first (last order)))))
    (values wm pad)))

(test a-restore-gives-each-context-a-cell-for-every-monitor-of-the-file-and-each-its-saved-tree
  (with-restore (wm (a) calls :identify #'identity :minter (alphabet-minter))
      (saved-of (snapshot-of
                 :contexts '((:cells ((:monitor "k7m2xpa" :tree (share-h () a))
                                      (:monitor "q4hd9tz" :tree (share-h ())))))
                 :monitors '((:id "k7m2xpa" :connector "DP-1")
                             (:id "q4hd9tz" :connector "DP-2"))
                 :focus '((0 a "k7m2xpa"))))
    (settled wm)
    (let ((context (context-by-id wm "ctxa")))
      (dolist (each (all-contexts wm))
        (is (equal (wm-monitors wm) (mapcar #'car (orrery.wm::context-cells each)))))
      (is (equal (list a) (cell-windows (cell-of wm context))))
      (is (null (cell-windows (cell-of wm context "DP-2"))))
      (is (eq a (seat-focus (first (wm-seats wm)) (cell-of wm context) wm))))))

(test a-snapshot-holds-the-current-pad-and-whether-the-keyboard-is-in-it
  (multiple-value-bind (wm pad seat named) (identified-pad-wm '("a") '("p"))
    (flet ((expected (shown keyboard)
             (pad-literal :id (context-id pad) :shown shown :keyboard keyboard)))
      (is (null (snapshotted-pad wm)) "a pad is current before any summon")
      (summon-pad pad seat wm)
      (is (equal (expected t t) (snapshotted-pad wm)))
      (take-focus seat (funcall named "a") wm)
      (is (equal (expected t nil) (snapshotted-pad wm)))
      (take-focus seat (funcall named "p") wm)
      (setf (pad-shown-p wm) nil)
      (is (equal (expected nil nil) (snapshotted-pad wm))))))

(test a-snapshot-holds-every-cell-and-every-monitor
  (multiple-value-bind (wm seat near far) (two-display-wm :contexts '((:name "web")))
    (declare (ignore seat near))
    (let ((guests (list (orrery.model::guest :b (list "gone"))))
          (displacement (orrery.model::displacement (cell-tree far) '()))
          (web (find-context wm "web")))
      (setf (cell-guests far) guests
            (cell-displacement far) displacement
            (monitor-host (monitor-on wm "DP-2")) (monitor-on wm "DP-1")
            (orrery.wm::monitor-description (monitor-on wm "DP-2")) "Far")
      (hold wm "web" "DP-2")
      (summon-pad (ensure-pad "term" wm) (first (wm-seats wm)) wm)
      (use-other-display wm)
      (let* ((snapshot (state-snapshot wm))
             (monitors (snapshot-monitors snapshot))
             (cells (live-context-cells (first (snapshot-contexts snapshot))))
             (ids (mapcar #'monitor-id (wm-monitors wm))))
        (is (equal ids (mapcar #'monitor-facts-id monitors)) "used last first")
        (is (equal (reverse ids) (mapcar #'cell-facts-monitor cells)) "as the context's")
        (is (eq (cell-tree far) (cell-facts-tree (second cells))))
        (is (eq (cell-floating far) (cell-facts-floating (second cells))))
        (is (eq guests (cell-facts-guests (second cells))))
        (is (eq displacement (cell-facts-displacement (second cells))))
        (destructuring-bind (away near) monitors
          (is (equal '("DP-2" "DP-1")
                     (list (monitor-facts-connector away) (monitor-facts-connector near))))
          (is (equal "Far" (monitor-facts-description away)))
          (is (equal (context-id web) (monitor-facts-held away)))
          (is (null (monitor-facts-held near)))
          (is (equal (monitor-facts-id near) (monitor-facts-host away)))
          (is (equalp (rect 100 0 200 100) (live-monitor-rect away)))
          (is (live-monitor-connected-p near))
          (is (null (monitor-facts-pad away)))
          (is (getf (monitor-facts-pad near) :shown)))
        (setf (monitor-output (monitor-on wm "DP-2")) nil)
        (let ((unplugged (first (snapshot-monitors (state-snapshot wm)))))
          (is (not (live-monitor-connected-p unplugged)))
          (is (null (live-monitor-rect unplugged))))))))

(test only-the-monitor-whose-pad-cell-has-the-keyboard-says-so
  (multiple-value-bind (wm seat) (two-display-wm)
    (let ((pad (ensure-pad "term" wm)))
      (setf (orrery.wm::monitor-current-pad (monitor-on wm "DP-1")) pad
            (orrery.wm::monitor-current-pad (monitor-on wm "DP-2")) pad
            (orrery.wm::seat-stored-cell seat wm) (cell-of wm pad "DP-1"))
      (is (equal '(("DP-1" t) ("DP-2" nil))
                 (loop for monitor in (snapshot-monitors (state-snapshot wm))
                       collect (list (monitor-facts-connector monitor)
                                     (getf (monitor-facts-pad monitor) :keyboard))))))))

(test a-connected-monitor-has-its-outputs-whole-rect-in-a-snapshot
  ;; the strip a panel reserves included
  (let* ((wm (make-test-wm))
         (output (sized-output 100 50 :monitor (focused-monitor wm))))
    (setf (output-non-exclusive-area output) (rect 0 10 100 40)
          (wm-outputs wm) (list output))
    (destructuring-bind (monitor) (snapshot-monitors (state-snapshot wm))
      (is (equalp (rect 0 0 100 50) (live-monitor-rect monitor)))
      (is (live-monitor-connected-p monitor)))))

(test a-snapshot-without-a-seat-holds-the-pad-without-the-keyboard
  (multiple-value-bind (wm pad) (identified-pad-wm '("a") '("p") :seats '())
    (summon-pad pad nil wm)
    (is (equal (pad-literal :id (context-id pad) :keyboard nil) (snapshotted-pad wm)))))

(test a-snapshot-reads-the-keyboard-not-the-newest-focus
  ;; after a window closes under the keyboard, the history's head can be in the
  ;; other cell (DEC-296)
  (loop for (closed-in keyboard) in '((:base nil) (:pad t))
        do (multiple-value-bind (wm pad) (closed-window-wm closed-in)
             (is (eq keyboard (not (equal (context-id pad) (car (first (focus-pairs wm))))))
                 "fixture: ~A: the newest focus is where the keyboard is" closed-in)
             (is (equal (pad-literal :id (context-id pad) :keyboard keyboard)
                        (snapshotted-pad wm))
                 "~A" closed-in))))

(test a-snapshot-ignores-a-preview-of-a-pad-window
  (multiple-value-bind (wm pad seat named) (identified-pad-wm '("a") '("p" "q"))
    (summon-pad pad seat wm)
    (dolist (name '("p" "q" "a"))
      (take-focus seat (funcall named name) wm))
    (start-switching seat (cell-of wm pad))
    (is (eq (cell-of wm pad) (active-cell seat wm))
        "fixture: the switch does not preview a pad window")
    (is (equal (pad-literal :id (context-id pad) :keyboard nil) (snapshotted-pad wm)))))

(test hiding-a-pad-publishes-though-nothing-else-changed
  (with-saved-wm (wm a b calls)
    (summon-pad (ensure-pad "term" wm) (wm-seat wm) wm)
    (manage-recorded wm)
    (is (= 1 (call-count calls)))
    (setf (pad-shown-p wm) nil)
    (manage-recorded wm)
    (is (= 2 (call-count calls)) "the hide did not publish")
    (destructuring-bind (old new) (first (last (funcall calls)))
      (is-true (snapshot-equal old (snapshot-with new :monitors (snapshot-monitors old)))
               "the hide changed more than the pad: the test proves nothing"))))

(test a-title-change-publishes-once
  ;; rejects: a title that stands in for a missing app id, or the other way
  (flet ((title-and-app-id (snapshot window)
           (let ((facts (cdr (assoc window (snapshot-windows snapshot)))))
             (list (live-window-facts-title facts) (live-window-facts-app-id facts)))))
    (loop for (title app-id) in '(("a title" nil) (nil "an app id"))
          do (with-saved-wm (wm a b calls)
               (manage-recorded wm)
               (is (= 1 (call-count calls)) "fixture: the first sequence did not publish")
               (let ((old (last-published calls)))
                 (setf (window-title a) title
                       (window-app-id a) app-id)
                 (manage-recorded wm)
                 (is (= 2 (call-count calls))
                     "title ~S, app id ~S: not published once" title app-id)
                 (let ((new (last-published calls)))
                   (is (equal (list title app-id) (title-and-app-id new a)))
                   (is (equal (list nil nil) (title-and-app-id new b))
                       "the window that did not change has the new fact")
                   (is-true (same-saved-state-p old new)
                            "title ~S, app id ~S: the saved state changed" title app-id))
                 (manage-recorded wm)
                 (is (= 2 (call-count calls))
                     "a sequence that changed nothing published"))))))

(test a-wm-without-river-answers-and-publishes
  (with-saved-wm (wm a b calls)
    (let ((before *wm*)
          (thread nil))
      (with-running-wm (wm)
        (setf thread (wm-thread wm))
        (is (eq thread
                (call-in-wm (lambda ()
                              (setf (window-title a) "a new title")
                              sb-thread:*current-thread*)))))
      (is (equal "a new title"
                 (live-window-facts-title
                  (cdr (assoc a (snapshot-windows (last-published calls)))))))
      (is (eq before *wm*) "*WM* is not what it was before")
      (is-true (thread-ended-p thread) "the WM thread has not ended")
      (is (null (wm-thread wm)) "the WM thread is still recorded"))))

;;; A held window (SL-052): queries see it, the restart file does not

(test a-held-window-a-command-attached-is-saved-as-attached
  (with-attached-bound-window (wm failing attached now ran)
    (give-identifiers failing "f" attached "t")
    (let ((snapshot (orrery.wm::state-snapshot wm)))
      (flet ((pending-hold-p (window)
               (live-window-facts-pending-hold-p
                (cdr (assoc window (snapshot-windows snapshot))))))
        (is-true (pending-hold-p failing) "fixture: nothing is pending a hold")
        (is-false (pending-hold-p attached)
                  "an attached window is pending a hold"))
      (is (equal (list attached)
                 (remove-if-not (lambda (window)
                                  (member window (list failing attached)))
                                (mapcar #'car (saved-windows snapshot))))
          "the file does not hold just the attached window"))
    (adopt-at wm now 11)
    (is (null ran) "the bound claim settled")
    (is (null (orrery.wm::window-claim-by-key :notes wm))
        "the claim outlived the dropped window")))

(test a-restart-adopts-a-held-window-as-new-and-keeps-an-orphan-an-orphan
  (with-saved-wm (wm a b calls)
    (let ((orrery.wm:*activation-wait* 10)
          (held (arriving-window wm "foot" :id (funcall (wm-minter wm)))))
      (give-identifiers held "h")
      (held-window-claim wm :notes)
      (adopt-at wm (get-internal-real-time))
      (is-true (waiting-p wm held) "fixture: the window is not held")
      (detach-from-context wm (list b) (current-context wm))
      (multiple-value-bind (new windows) (restarted wm "h")
        (destructuring-bind (a orphan held) windows
          (declare (ignore a))
          (with-manage-config (adopt-windows new))
          (is (placed-in-p new (current-context new) held)
              "the held window was not adopted as new")
          (is (equal (list orphan) (orrery.wm::orphans new))
              "the deliberate orphan did not stay the only orphan"))))))

;;; Who has the keyboard, and the run

(defun send-session-lock (wm locked)
  "Deliver river's session_locked (when LOCKED) or session_unlocked to WM, with
*WM* bound as on the WM thread."
  (send-river-event wm (if locked
                          #'rwm:river-window-manager-v1-session-locked
                          #'rwm:river-window-manager-v1-session-unlocked)
                    (make-instance 'rwm:river-window-manager-v1)))

(defun attach-layer-seat (wm)
  "Give WM's seat a fresh layer-shell seat to receive river's layer events;
return it."
  (setf (seat-layer-seat (wm-seat wm)) (fresh-layer-seat)))

(defun seat-layer-event (wm event)
  "Deliver river's layer-shell EVENT for WM's seat's layer-shell seat, with *WM*
bound as on the WM thread."
  (send-river-event wm event (seat-layer-seat (wm-seat wm))))

(test a-layer-surface-has-the-keyboard-in-the-snapshot
  (loop for (description setup event focused layer) in
        (list (list "focus_exclusive" nil
                    #'layer-shell:river-layer-shell-seat-v1-focus-exclusive nil t)
              (list "focus_non_exclusive" nil
                    #'layer-shell:river-layer-shell-seat-v1-focus-non-exclusive nil t)
              (list "focus_none" #'layer-shell:river-layer-shell-seat-v1-focus-exclusive
                    #'layer-shell:river-layer-shell-seat-v1-focus-none t nil))
        do (with-saved-wm (wm a b calls)
             (let ((id (context-id (current-context wm))))
               (attach-layer-seat wm)
               (when setup (seat-layer-event wm setup))
               (manage-recorded wm)
               (is (= 1 (call-count calls))
                   "~A: the first sequence did not publish" description)
               (seat-layer-event wm event)
               (manage-recorded wm)
               (is (= 2 (call-count calls))
                   "~A did not publish once" description)
               (is (equal (keyboard-literal :window (and focused b)
                                            :context id :layer layer :locked nil)
                          (published-keyboard calls))
                   "~A: the keyboard snapshot is ~S"
                   description (published-keyboard calls))))))

(test a-lock-and-unlock-with-and-without-a-layer-surface
  (loop for (description surface locked focused layer) in
        (list (list "lock without a layer surface" nil t nil nil)
              (list "lock with a layer surface" t t nil nil)
              (list "unlock without a layer surface" nil nil t nil)
              (list "unlock with a layer surface" t nil nil t))
        do (with-saved-wm (wm a b calls)
             (let ((id (context-id (current-context wm))))
               (when surface
                 (attach-layer-seat wm)
                 (seat-layer-event wm #'layer-shell:river-layer-shell-seat-v1-focus-exclusive))
               (unless locked (send-session-lock wm t))
               (manage-recorded wm)
               (is (= 1 (call-count calls))
                   "~A: the setup sequence did not publish" description)
               (send-session-lock wm locked)
               (manage-recorded wm)
               (is (= 2 (call-count calls))
                   "~A did not publish once" description)
               (is (equal (keyboard-literal :window (and focused b)
                                            :context id :layer layer :locked locked)
                          (published-keyboard calls))
                   "~A: the keyboard snapshot is ~S"
                   description (published-keyboard calls))))))

(test a-lock-behind-an-unwound-item-is-in-the-next-snapshot
  (with-saved-wm (wm a b calls)
    (let ((id (context-id (current-context wm))))
      (post-all wm (unwinding-item))
      (send-session-lock wm t)
      (multiple-value-bind (sent unwound-p) (manage-recorded wm)
        (is-true unwound-p "the item did not unwind the sequence")
        (is (equal '(:manage-dirty) (kinds sent))
            "the unwound sequence sent ~S" (kinds sent))
        (is (= 1 (call-count calls))
            "the unwound sequence published ~D times" (call-count calls))
        (is (equal (keyboard-literal :window nil :context id)
                   (published-keyboard calls))
            "the unwound sequence published ~S" (published-keyboard calls)))
      (manage-recorded wm)
      (is (= 2 (call-count calls))
          "the next sequence published ~D times" (call-count calls))
      (is (equal (keyboard-literal :window nil :context id :locked t)
                 (published-keyboard calls))
          "the next sequence published ~S" (published-keyboard calls)))))

(defun focusing-item (wm window)
  "A mailbox item that focuses WINDOW for WM's seat as the user asked."
  (lambda () (take-focus (wm-seat wm) window wm)))

(test a-focus-not-yet-sent-is-not-published
  ;; each way a sequence ends before SEND-FOCUS, after an item moved the focus to
  ;; A. The failing step's item leaves the sent focus naming B; the others'
  ;; forget it. The sequence that only stops runs no item, so it publishes
  ;; nothing and the focus still names B.
  (loop for (description move around unwinds-p stops-p) in
        (list (list "an item that unwinds" #'focusing-item #'funcall t nil)
              (list "a step that fails"
                    (lambda (wm window)
                      (lambda ()
                        (setf (seat-focus (wm-seat wm) (presented-cell wm)) window)))
                    (failing-step) nil nil)
              (list "the sequence that only stops" #'focusing-item #'funcall nil t))
        do (with-saved-wm (wm a b calls)
             (let ((id (context-id (current-context wm))))
               (flet ((is-sent-and-published (when sent-p count window
                                              &optional (around #'funcall))
                        (let ((sent (manage-recorded wm :around around)))
                          (is (eq sent-p (and (member :focus (kinds sent)) t))
                              "~A, ~A: sent ~S" description when (kinds sent)))
                        (is (= count (call-count calls))
                            "~A, ~A: ~D publishes" description when (call-count calls))
                        (is (equal (keyboard-literal :window window :context id)
                                   (published-keyboard calls))
                            "~A, ~A: the keyboard is ~S"
                            description when (published-keyboard calls))))
                 (is-sent-and-published "before" t 1 b)
                 (post-all wm (funcall move wm a))
                 (when unwinds-p (post-all wm (unwinding-item)))
                 (when stops-p (setf (wm-stopping wm) :leaving))
                 (is-sent-and-published "the early end" nil (if stops-p 1 2) b around)
                 (unless stops-p
                   (is-sent-and-published "after" t 3 a)))))))

;;; The keyboard fact over the state table (SL-033 notes, "Checkpoint 1 repairs,
;;; second pass"). A row: what happens (:WHAT), the scene before its first
;;; sequence (:SETUP), what happens after B was sent and published (:PRELUDE), the
;;; items the last sequence runs (:ITEMS), and the fact that sequence leaves, as
;;; (WINDOW CONTEXT), when it completes (:COMPLETE) and when it ends early
;;; (:EARLY). WINDOW is :A, :B or NIL; CONTEXT is :1 (the first context), :2 (the
;;; one named "other"), :CURRENT or NIL. :B-IN names the contexts that hold B then.

(defmacro in-scene (&body body)
  "A function of the scene WM, A, B and OTHER (the context named \"other\"), as a
row's :SETUP, :PRELUDE and :ITEMS take."
  `(lambda (wm a b other)
     (declare (ignorable wm a b other))
     ,@body))

(defun one-seat ()
  "A fresh single seat, as SAVED-WM gives."
  (list (make-seat :seat)))

(defun two-seats ()
  "Two fresh seats, the first the primary."
  (list (make-seat :first) (make-seat :second)))

(defun other-holds (wm windows &optional focus)
  "Put WINDOWS in the context named \"other\", focused on FOCUS there, while the
seat's keyboard stays in the first context."
  (let* ((seat (wm-seat wm))
         (cell (presented-cell wm))
         (kept (seat-focus seat cell))
         (other (find-context wm "other")))
    (place-in-cell wm seat windows (cell-of wm other) :focus nil)
    (when focus
      (setf (seat-focus seat (cell-of wm other)) focus))
    (setf (seat-focus seat cell) kept)))

(defun layer-events (wm &rest kinds)
  "Deliver river's layer-shell events of KINDS (:EXCLUSIVE, :NON-EXCLUSIVE, :NONE)
to WM's seat, in order. The seat gets a layer-shell seat when it has none."
  (unless (seat-layer-seat (wm-seat wm))
    (attach-layer-seat wm))
  (dolist (kind kinds)
    (seat-layer-event wm (ecase kind
                           (:exclusive #'layer-shell:river-layer-shell-seat-v1-focus-exclusive)
                           (:non-exclusive
                            #'layer-shell:river-layer-shell-seat-v1-focus-non-exclusive)
                           (:none #'layer-shell:river-layer-shell-seat-v1-focus-none)))))

(defun keyboard-brief (keyboard)
  "KEYBOARD, a keyboard fact, as one line of text, its window by river identifier."
  (let ((window (getf keyboard :window))
        (*print-pretty* nil))
    (format nil "~S" (list* :window (and window (window-identifier window))
                            (loop for (key value) on keyboard by #'cddr
                                  unless (eq key :window) append (list key value))))))

(defun focus-requests-in (sent)
  "The focus requests among the requests SENT, in order."
  (remove-if-not (lambda (kind) (member kind '(:focus :clear-focus)))
                 (kinds sent)))

(defun forgetting-item (wm)
  "A mailbox item that forgets what was sent to WM's seat."
  (lambda () (forget-sent-focus (wm-seat wm))))

(defun switching-item (wm context)
  "A mailbox item that switches WM to CONTEXT."
  (lambda () (switch-to-context wm context)))

(defparameter *keyboard-context-rows*
  (list
   (list :what "focus moves to A, same context"
         :items (in-scene (list (focusing-item wm a)))
         :complete '(:a :1) :early '(:b :1))
   (list :what "take-focus B again"
         :items (in-scene (list (focusing-item wm b)))
         :complete '(:b :1) :early '(:b :1))
   (list :what "switch to 2, which holds B too and focuses it"
         :setup (in-scene (other-holds wm (list a b) b))
         :items (in-scene (list (switching-item wm other)))
         :b-in '(:1 :2) :complete '(:b :2) :early '(:b :2))
   (list :what "switch to 2, which holds B too but focuses A"
         :setup (in-scene (other-holds wm (list a b) a))
         :items (in-scene (list (switching-item wm other)))
         :b-in '(:1 :2) :complete '(:a :2) :early '(:b :2))
   (list :what "switch to 2, which holds only A (F-1)"
         :setup (in-scene (other-holds wm (list a) a))
         :items (in-scene (list (switching-item wm other)))
         :b-in '(:1) :complete '(:a :2) :early '(:b :1))
   (list :what "switch to empty 2"
         :items (in-scene (list (switching-item wm other)))
         :complete '(nil :2) :early '(:b :1))
   (list :what "sent focus forgotten, then switch to empty 2 (F-1, second trace)"
         :items (in-scene (list (forgetting-item wm) (switching-item wm other)))
         :sends-clear t :complete '(nil :2) :early '(:b :1))
   (list :what "sent focus forgotten, B's only context closed, then switch to empty 2"
         :items (in-scene (list (forgetting-item wm)
                                (lambda () (remove-context wm (current-context wm)))
                                (switching-item wm other)))
         :b-in '() :sends-clear t :complete '(nil :2) :early '(:b nil))
   (list :what "B moves to 2, focus falls to A"
         :items (in-scene
                  (list (lambda ()
                          (move-window-to-cell wm (wm-seat wm) b (cell-of wm other) (cell-of wm)))))
         :b-in '(:2) :complete '(:a :1) :early '(:b :2))
   (list :what "context 1 closes, 2 holds B too and focuses A"
         :setup (in-scene (other-holds wm (list a b) a))
         :items (in-scene (list (lambda () (remove-context wm (current-context wm)))))
         :b-in '(:2) :complete '(:a :2) :early '(:b :2))
   (list :what "B closes, focus falls to A"
         :items (in-scene (list (closing-item b)))
         :complete '(:a :1) :early '(nil :1))
   (list :what "take-focus B, B closes, nothing left"
         :items (in-scene (list (focusing-item wm b) (closing-item a b)))
         :complete '(nil :current) :early '(nil :current)))
  "The state table's rows about focus and contexts.")

(defun focus-under-surface (wm window kind)
  "A layer surface of KIND takes the keyboard of WM's seat, and a complete sequence
then sends the focus WINDOW."
  (layer-events wm kind)
  (post-all wm (focusing-item wm window))
  (is (equal '(:focus) (focus-requests-in (manage-recorded wm)))
      "~S: the focus was not sent" kind))

(defun manage-without-focus (wm)
  "A complete sequence of WM that sends no focus."
  (let ((sent (manage-recorded wm)))
    (is (null (focus-requests-in sent)) "the sequence in between sent ~S" (kinds sent))))

(defun manage-ended-early (wm)
  "A sequence of WM that ends before SEND-FOCUS, sending no focus request."
  (let ((sent (manage-recorded wm :around (failing-step))))
    (is (null (focus-requests-in sent))
        "the early sequence in between sent ~S" (kinds sent))
    sent))

(defun unlock-stranded-under-surface (wm window)
  "WM's seat is sent the focus WINDOW under a lock and an exclusive surface. The
lock then ends in a sequence whose mailbox unwinds before orrery's own lock flag
is cleared, with the surface still up."
  (send-session-lock wm t)
  (focus-under-surface wm window :exclusive)
  (post-all wm (unwinding-item))
  (send-session-lock wm nil)
  (manage-recorded wm)
  (is (wm-locked-p wm) "the sequence did not unwind before the unlock"))

(defparameter *keyboard-layer-rows*
  (list
   (list :what "non-exclusive surface up, then focus_none: it closed"
         :prelude (in-scene (layer-events wm :non-exclusive :none))
         :complete '(:b :1) :early '(nil :1))
   (list :what "exclusive surface up, then focus_none: it closed"
         :prelude (in-scene (layer-events wm :exclusive :none))
         :complete '(:b :1) :early '(nil :1))
   (list :what "non-exclusive surface up, A sent, then focus_none (F-7)"
         :prelude (in-scene (focus-under-surface wm a :non-exclusive)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(:a :1))
   (list :what "as above, a complete sequence that sends nothing came between"
         :prelude (in-scene (focus-under-surface wm a :non-exclusive)
                            (manage-without-focus wm)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(nil :1))
   (list :what "as above, under a lock that then ends"
         :prelude (in-scene (send-session-lock wm t)
                            (focus-under-surface wm a :non-exclusive)
                            (manage-without-focus wm)
                            (send-session-lock wm nil)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(:a :1))
   (list :what "exclusive surface up, A sent, then focus_none"
         :prelude (in-scene (focus-under-surface wm a :exclusive)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(nil :1))
   ;; river cleared the keyboard at the unlock: the focus is sent again (ISS-039)
   (list :what "a lock and an unlock"
         :prelude (in-scene (send-session-lock wm t)
                            (manage-without-focus wm)
                            (send-session-lock wm nil))
         :complete '(:b :1) :early '(:b :1))
   (list :what "F-7 contested: taken back in a sequence that ended early"
         :prelude (in-scene (focus-under-surface wm a :non-exclusive)
                            (manage-ended-early wm)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(nil :1))
   (list :what "F-7 contested: taken back, no window wanted"
         :prelude (in-scene (focus-under-surface wm a :non-exclusive)
                            (manage-ended-early wm)
                            (layer-events wm :none))
         :items (in-scene (list (switching-item wm other)))
         :sends-nothing t :complete '(nil :2) :early '(nil :2))
   (list :what "F-9: A sent under a lock and an exclusive surface that closes first"
         :prelude (in-scene (send-session-lock wm t)
                            (focus-under-surface wm a :exclusive)
                            (send-session-lock wm nil)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(:a :1))
   (list :what "F-9: the same, no window wanted: the clear replaces the held request"
         :prelude (in-scene (send-session-lock wm t)
                            (focus-under-surface wm a :exclusive)
                            (send-session-lock wm nil)
                            (layer-events wm :none))
         :items (in-scene (list (switching-item wm other)))
         :sends-clear t :complete '(nil :2) :early '(:a :1))
   (list :what "F-9: the surface up across the unlock, closing later"
         :prelude (in-scene (send-session-lock wm t)
                            (focus-under-surface wm a :exclusive)
                            (send-session-lock wm nil)
                            (manage-ended-early wm)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(nil :1))
   (list :what "F-9: the surface up across the unlock, no window wanted"
         :prelude (in-scene (send-session-lock wm t)
                            (focus-under-surface wm a :exclusive)
                            (send-session-lock wm nil)
                            (manage-ended-early wm)
                            (layer-events wm :none))
         :items (in-scene (list (switching-item wm other)))
         :sends-nothing t :complete '(nil :2) :early '(nil :2))
   (list :what "F-9: the unlock left queued by an item that unwinds"
         :prelude (in-scene (unlock-stranded-under-surface wm a)
                            (layer-events wm :none))
         :complete '(:a :1) :early '(nil :1))
   (list :what "F-9: the unlock left queued, no window wanted"
         :prelude (in-scene (unlock-stranded-under-surface wm a)
                            (layer-events wm :none))
         :items (in-scene (list (switching-item wm other)))
         :sends-nothing t :complete '(nil :2) :early '(nil :2))
   (list :what "F-9: A sent under a lock, an exclusive surface comes and goes"
         :prelude (in-scene (send-session-lock wm t)
                            (post-all wm (focusing-item wm a))
                            (is (equal '(:focus)
                                       (focus-requests-in (manage-recorded wm)))
                                "the focus was not sent under the lock")
                            (layer-events wm :exclusive)
                            (manage-ended-early wm)
                            (layer-events wm :none)
                            (manage-ended-early wm)
                            (send-session-lock wm nil))
         :complete '(:a :1) :early '(:a :1))
   (list :what "F-9: a clear_focus sent under a lock is held too"
         :prelude (in-scene (send-session-lock wm t)
                            (post-all wm (switching-item wm other))
                            (is (equal '(:clear-focus)
                                       (focus-requests-in (manage-recorded wm)))
                                "the clear_focus was not sent under the lock")
                            (send-session-lock wm nil))
         ;; a sequence that ends early has river apply the held clear_focus, and
         ;; leaves none to send
         :sends-clear :when-complete :complete '(nil :2) :early '(nil :2)))
  "The state table's rows about layer surfaces and the lock.")

(defparameter *keyboard-seat-rows*
  (list
   (list :what "primary seat removed, the next was sent A (F-8)"
         :seats #'two-seats
         :setup (in-scene (setf (seat-focus (second (wm-seats wm)) (presented-cell wm)) a))
         :prelude (in-scene (mark-seat-removed (first (wm-seats wm))))
         :items (in-scene (list (lambda () (take-focus (second (wm-seats wm)) a wm))))
         :complete '(:a :1) :early '(:a :1))
   (list :what "primary seat removed, the next had focused nothing: it has a fallback"
         :seats #'two-seats
         :prelude (in-scene (mark-seat-removed (first (wm-seats wm))))
         :items (in-scene (list (lambda () (take-focus (second (wm-seats wm)) a wm))))
         :complete '(:a :1) :early '(:a :1)))
  "The state table's rows about seats.")

(defun check-keyboard-row (row end)
  "Run ROW from a fresh WM: B is sent and published in the first context, then the
prelude, then a sequence over the row's items, which completes when END is NIL
and else is MANAGE-RECORDED with the keywords END (an early end). It leaves the
fact the row names. Then a complete sequence leaves the :COMPLETE fact. Over
those two sequences the focus requests are none when the row says
:SENDS-NOTHING, and one clear_focus when it says :SENDS-CLEAR; with :SENDS-CLEAR
:WHEN-COMPLETE, none when the sequence ends early."
  (destructuring-bind (&key what (seats #'one-seat) setup prelude items (b-in :skip)
                         sends-nothing sends-clear complete early)
      row
    (with-saved-wm (wm a b calls :seats (funcall seats))
      (let ((first-context (current-context wm))
            (other (find-context wm "other"))
            (requested '()))
        (labels ((in-scene-of (function)
                   (and function (funcall function wm a b other)))
                 (context-named (key)
                   (ecase key
                     (:1 first-context) (:2 other) (:current (current-context wm)) ((nil) nil)))
                 (check (when expected)
                   (destructuring-bind (window context) expected
                     (let ((literal (keyboard-literal
                                     :window (ecase window (:a a) (:b b) ((nil) nil))
                                     :context (and context
                                                   (context-id (context-named context))))))
                       (is (equal literal (published-keyboard calls))
                           "~A, ~A: the keyboard is ~A, not ~A"
                           what when (keyboard-brief (published-keyboard calls))
                           (keyboard-brief literal)))))
                 (note-requests (sent)
                   (setf requested (append requested (focus-requests-in sent)))))
          (in-scene-of setup)
          (let ((sent (manage-recorded wm)))
            (is (member :focus (kinds sent)) "~A: the first sequence sent ~S" what (kinds sent))
            (check "before" '(:b :1)))
          (in-scene-of prelude)
          (apply #'post-all wm (in-scene-of items))
          (let ((sent (apply #'manage-recorded wm end)))
            (note-requests sent)
            (check (if end "the early end" "the complete sequence") (if end early complete)))
          (unless (eq b-in :skip)
            (is (equal (sort (mapcar #'context-id (mapcar #'context-named b-in)) #'string<)
                       (sort (mapcar #'context-id (window-contexts wm b)) #'string<))
                "~A: B is held by ~S" what (mapcar #'context-id (window-contexts wm b))))
          (let ((sent (manage-recorded wm)))
            (note-requests sent)
            (check "after" complete))
          (when (or sends-nothing sends-clear)
            (is (equal (if (or sends-nothing
                               (and end (eq sends-clear :when-complete)))
                           '()
                           '(:clear-focus))
                       requested)
                "~A: sent ~S" what requested)))))))

(defun check-keyboard-rows (rows)
  "CHECK-KEYBOARD-ROW for each of ROWS, complete and then with a failing step."
  (dolist (row rows)
    (check-keyboard-row row nil)
    (check-keyboard-row row (list :around (failing-step)))))

(test the-keyboard-follows-focus-and-contexts
  (check-keyboard-rows *keyboard-context-rows*))

(test the-keyboard-follows-layer-surfaces-and-the-lock
  (check-keyboard-rows *keyboard-layer-rows*))

(test the-keyboard-follows-the-primary-seat-when-it-changes
  (check-keyboard-rows *keyboard-seat-rows*))

(test the-keyboard-is-settled-when-the-sequence-only-stops
  ;; the keyboard a non-exclusive surface takes back is settled by a stop too
  (with-saved-wm (wm a b calls)
    (let ((id (context-id (current-context wm))))
      (focus-under-surface wm a :non-exclusive)
      (setf (wm-stopping wm) :leaving)
      (is (equal '(:stop) (kinds (manage-recorded wm)))
          "the sequence that leaves did not send only stop")
      (layer-events wm :none)
      (setf (wm-stopping wm) :stopped)
      (is (null (manage-recorded wm)) "the sequence after the stop sent a request")
      (is (equal (keyboard-literal :window nil :context id)
                 (published-keyboard calls))
          "the keyboard is ~S" (published-keyboard calls)))))

(test a-focus-that-fails-for-one-seat-settles-both
  ;; the second seat's focus request fails after the first seat's A was sent
  (with-saved-wm (wm a b calls :seats (two-seats))
    (let* ((first (first (wm-seats wm)))
           (second (second (wm-seats wm)))
           (cell (presented-cell wm))
           (id (context-id (current-context wm))))
      (setf (seat-focus first cell) a
            (seat-focus second cell) a)
      (let ((sent (manage-recorded wm :signals '((:focus 2)))))
        (is (equal '(:first :second)
                   (mapcar #'second (calls-named :focus sent)))
            "the focus requests were ~S" (calls-named :focus sent))
        (is (= 1 (length (calls-named :error sent)))
            "the second seat's focus request did not fail: ~S" sent)
        (is (equal (keyboard-literal :window a :context id)
                   (published-keyboard calls))
            "the keyboard is ~S" (published-keyboard calls)))))
  ;; a surface takes the second seat's keyboard back while the first fails
  (with-saved-wm (wm a b calls :seats (two-seats))
    (let* ((first (first (wm-seats wm)))
           (second (second (wm-seats wm)))
           (cell (presented-cell wm))
           (layer (fresh-layer-seat)))
      (setf (seat-layer-seat second) layer)
      (send-river-event wm
                        #'layer-shell:river-layer-shell-seat-v1-focus-non-exclusive
                        layer)
      (setf (seat-focus second cell) a)
      (let ((sent (manage-recorded wm)))
        (is (equal '(:first :second)
                   (mapcar #'second (calls-named :focus sent)))
            "the second seat was not sent its focus: ~S" sent))
      (setf (seat-focus first cell) a
            (seat-focus second cell) b)
      (let ((sent (manage-recorded wm :signals '(:focus))))
        (is (equal '(:first)
                   (mapcar #'second (calls-named :focus sent)))
            "the first seat's failing request did not stop the second: ~S" sent)
        (is (= 1 (length (calls-named :error sent)))
            "the first seat's focus request did not fail: ~S" sent))
      (mark-seat-removed first)
      (send-river-event wm #'layer-shell:river-layer-shell-seat-v1-focus-none layer)
      (let ((sent (manage-recorded wm :around (failing-step))))
        (is (null (focus-requests-in sent))
            "the early sequence sent a focus request: ~S" (kinds sent)))
      (is (null (getf (published-keyboard calls) :window))
          "the keyboard is ~S" (published-keyboard calls)))))

(test a-focus-request-that-fails-is-not-published
  (check-keyboard-row (first *keyboard-context-rows*) (list :signals '(:focus))))

(test an-unwind-before-the-same-focus-is-sent-again-keeps-the-keyboard
  ;; rejects: the sent focus alone, which taking the focus again forgets
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (post-all wm (focusing-item wm b) (renaming-item wm "work")
              (unwinding-item))
    (manage-recorded wm)
    (is (= 2 (call-count calls)) "the unwound sequence did not publish once")
    (is (equal (keyboard-literal :window b :context (context-id (current-context wm)))
               (published-keyboard calls))
        "the keyboard is ~S" (published-keyboard calls))))

(test a-lock-in-a-sequence-that-unwinds-leaves-no-window
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (send-session-lock wm t)
    (post-all wm (focusing-item wm a) (unwinding-item))
    (manage-recorded wm)
    (is (equal (keyboard-literal :window nil :locked t
                                 :context (context-id (current-context wm)))
               (published-keyboard calls))
        "the keyboard is ~S" (published-keyboard calls))))

(test a-closed-focused-window-leaves-the-keyboard-without-a-window
  (with-saved-wm (wm a b calls)
    (let ((id (context-id (current-context wm))))
      (setf (orrery.wm::window-closed-p b) t
            (wm-stopping wm) :leaving)
      (let ((sent (manage-recorded wm)))
        (is (equal '(:stop) (kinds sent))
            "the leaving sequence sent ~S" (kinds sent)))
      (is (= 1 (call-count calls))
          "the leaving sequence published ~D times" (call-count calls))
      (is (equal (keyboard-literal :window nil :context id)
                 (published-keyboard calls))
          "the leaving keyboard is ~S" (published-keyboard calls)))))

(test an-unidentified-focused-window-has-no-keyboard-window
  (with-saved-wm (wm a b calls)
    (let ((id (context-id (current-context wm))))
      (setf (window-identifier b) nil)
      (manage-recorded wm)
      (is (= 1 (call-count calls)))
      (is (equal (keyboard-literal :window nil :context id)
                 (published-keyboard calls))
          "the keyboard is ~S" (published-keyboard calls)))))

(test a-keyboard-without-a-seat-has-no-context
  (loop for locked in '(nil t)
        do (with-saved-wm (wm a b calls :seats '())
             (when locked (send-session-lock wm t))
             (manage-recorded wm)
             (is (= 1 (call-count calls)))
             (is (equal (keyboard-literal :window nil :context nil :locked locked)
                        (published-keyboard calls))
                 "locked ~S: the keyboard is ~S"
                 locked (published-keyboard calls)))))

(test a-mode-is-published-when-it-is-entered-and-left
  (with-saved-wm (wm a b calls)
    (let ((*cancel-keys* (test-cancel-keys))
          (root (list :name '*root-keymap* :exit nil :cancel '() :passthrough nil
                      :doc (documentation '*root-keymap* 'variable))))
      (manage-recorded wm)
      (is (equal root (published-keymap calls))
          "at root the keymap is ~S" (published-keymap calls))
      (enter-mode (wm-seat wm) '*test-release-keymap*)
      (manage-recorded wm)
      (is (equal (list :name '*test-release-keymap* :exit :release
                       :cancel '("Super+F12" "Super+Ctrl+F12") :passthrough nil
                       :doc (documentation '*test-release-keymap* 'variable))
                 (published-keymap calls))
          "in the mode the keymap is ~S" (published-keymap calls))
      (leave-mode (wm-seat wm))
      (manage-recorded wm)
      (is (equal root (published-keymap calls))
          "left, the keymap is ~S" (published-keymap calls))
      (is (= 3 (call-count calls)) "~D publishes" (call-count calls)))))

(test a-keymap-without-a-seat-has-no-name
  (with-saved-wm (wm a b calls :seats '())
    (manage-recorded wm)
    (is (equal '(:name nil :exit nil :cancel nil :passthrough nil :doc nil)
               (published-keymap calls))
        "the keymap is ~S" (published-keymap calls))))

(test the-focused-container-is-the-innermost-around-the-keyboards-window
  (flet ((rule (place name)
           (getf (orrery.wm::state-focused-container
                  (seated-wm `(((,place ,@name)))
                             :tree '(share-h () :a (share-v () :b :c))
                             :floats '(:f (tabbed () :g :h))
                             :pins '(:p (grid () :q :r))
                             :pads '(:s (overlay () :t :u))))
                 :rule)))
    (loop for (place name rule) in '((:base (:a) share-h) (:base (:b) share-v)
                                     (:base (:f) nil) (:base (:g) tabbed)
                                     (:pins (:p) nil) (:pins (:q) grid)
                                     (:pad (:s) nil) (:pad (:t) overlay)
                                     (:base () nil))
          do (is (eq rule (rule place name))
                 "~S of ~S: expected ~S, got ~S" name place rule (rule place name)))))

(test an-embedded-windows-focused-container-is-its-homes
  (multiple-value-bind (wm host embeds windows) (three-display-embed-wm "DP-1")
    (declare (ignore embeds))
    (focus-in-order (wm-seat wm) host (list (first windows)) wm)
    (is (equal (container-id (cell-tree (cell-of wm "web" "DP-1")))
               (getf (orrery.wm::state-focused-container wm) :id)))))

(test the-focused-container-is-published
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (is (equal (list :id (container-id (cell-tree (presented-cell wm))) :rule 'share-h)
               (snapshot-focused-container (last-published calls))))))

(test without-a-seat-no-container-is-focused
  (with-saved-wm (wm a b calls :seats '())
    (manage-recorded wm)
    (is (null (snapshot-focused-container (last-published calls))))))

(test the-keyboard-is-the-primary-seats
  ;; the first seat's focus is B and the second's is A, with a layer surface
  (let ((first-seat (make-seat :first))
        (second-seat (make-seat :second)))
    (with-saved-wm (wm a b calls :seats (list first-seat second-seat))
      (let ((id (context-id (current-context wm))))
        (setf (seat-focus second-seat (presented-cell wm)) a
              (seat-layer-focus second-seat) :non-exclusive)
        (manage-recorded wm)
        (is (equal (keyboard-literal :window b :context id) (published-keyboard calls))
            "with both seats the keyboard is ~S" (published-keyboard calls))
        (setf (seat-layer-focus first-seat) :exclusive
              (seat-layer-focus second-seat) nil)
        (mark-seat-removed first-seat)
        ;; the sequence that stops does not drop the removed seat
        (setf (wm-stopping wm) :leaving)
        (manage-recorded wm)
        (is (equal (keyboard-literal :window a :context id) (published-keyboard calls))
            "with the first seat removed the keyboard is ~S"
            (published-keyboard calls))))))

(test the-keyboard-context-follows-keyboard-focus
  (with-manage-config
    (flet ((pad-with-recorder (base pad)
             (multiple-value-bind (wm context seat named)
                 (identified-pad-wm base pad)
               (multiple-value-bind (recorder calls) (publish-recorder)
                 (add-state-subscriber wm recorder)
                 (values wm context seat named calls)))))
      (multiple-value-bind (wm pad seat named calls)
          (pad-with-recorder '("a") '("p" "q"))
        (summon-pad pad seat wm)
        (take-focus seat (funcall named "p") wm)
        (manage-recorded wm)
        (is (= 1 (call-count calls)) "the pad sequence did not publish")
        (is (equal (keyboard-literal :window (funcall named "p")
                                     :context (context-id pad))
                   (published-keyboard calls))
            "the keyboard on the pad is ~S" (published-keyboard calls))
        (send-session-lock wm t)
        (manage-recorded wm)
        (is (equal (keyboard-literal :window nil
                                     :context (context-id pad)
                                     :locked t)
                   (published-keyboard calls))
            "locked on the pad, the keyboard is ~S"
            (published-keyboard calls)))
      (multiple-value-bind (wm pad seat named calls)
          (pad-with-recorder '("a") '("p" "q"))
        (summon-pad pad seat wm)
        (dolist (name '("p" "q" "a"))
          (take-focus seat (funcall named name) wm))
        (start-switching seat (cell-of wm pad))
        (is (eq (cell-of wm pad) (active-cell seat wm))
            "fixture: the switch previews no pad window")
        (manage-recorded wm)
        (is (equal (keyboard-literal :window (funcall named "p")
                                     :context (context-id pad))
                   (published-keyboard calls))
            "the previewed keyboard is ~S" (published-keyboard calls))))))

(test a-keyboard-only-change-is-published-but-not-saved
  (with-saved-wm (wm a b calls)
    (attach-layer-seat wm)
    (manage-recorded wm)
    (is (= 1 (call-count calls)))
    (seat-layer-event wm #'layer-shell:river-layer-shell-seat-v1-focus-exclusive)
    (manage-recorded wm)
    (is (= 2 (call-count calls))
        "the layer event did not publish")
    (let ((last (second (funcall calls))))
      (when last
        (destructuring-bind (old new) last
          (is-true (same-saved-state-p old new)
                   "the layer event changed the saved state")
          (is-false (snapshot-equal old new)
                    "the layer event did not change the snapshot"))))
    (is (equal (keyboard-literal :window nil
                                 :context (context-id (current-context wm))
                                 :layer t)
               (published-keyboard calls))
        "the keyboard is ~S" (published-keyboard calls))))

(test a-deep-tree-does-not-exhaust-the-snapshot
  (with-saved-wm (wm a b calls)
    (let* ((cell (presented-cell wm))
           (id (context-id (current-context wm))))
      (setf (seat-focus (wm-seat wm) cell) a)
      (focus-sent wm)
      (orrery.wm::settle-keyboards wm)
      (setf (orrery.wm::cell-%tree cell) (deeply-nested-tree 100000 a))
      (let ((snapshot nil))
        (let ((fault (escaped (lambda () (setf snapshot (state-snapshot wm))))))
          (is (null fault)
              "state-snapshot did not return: ~S" fault)
          (is (not (null snapshot)) "state-snapshot returned nothing")
          (when snapshot
            (let ((keyboard (snapshot-keyboard snapshot)))
              (is (equal (keyboard-literal :window a :context id) keyboard)
                  "the keyboard fact is wrong"))))))))

(test clock-instant-is-unix-milliseconds
  (flet ((milliseconds ()
           (multiple-value-bind (seconds microseconds) (sb-ext:get-time-of-day)
             (floor (+ (* 1000000 seconds) microseconds) 1000))))
    (let* ((before (milliseconds))
           (instant (clock-instant))
           (after (milliseconds)))
      (is (<= before instant after)
          "~S is not between ~S and ~S" instant before after))))

(test motion-instant-is-exact-milliseconds-of-the-monotonic-clock
  (flet ((nanoseconds ()
           (multiple-value-bind (seconds nanoseconds)
               (sb-unix:clock-gettime sb-unix:clock-monotonic)
             (+ (* 1000000000 seconds) nanoseconds))))
    (let* ((before (nanoseconds))
           (instant (motion-instant))
           (after (nanoseconds)))
      (is (<= before (* 1000000 instant) after)
          "~S is not between ~S and ~S" instant before after)
      (is (typep instant 'rational) "~S was rounded" instant))))

(test the-run-fact-holds-started-restored-and-config-loaded
  (with-manage-config
    (let ((before (clock-instant)))
      (multiple-value-bind (wm a b calls) (saved-wm)
        (declare (ignore a b))
        (let ((after (clock-instant)))
          (manage-recorded wm)
          (let* ((run (snapshot-run (last-published calls)))
                 (started (getf run :started)))
            (is (integerp started) "started ~S is not an integer" started)
            (is (and (integerp started) (integerp before) (integerp after)
                     (<= before started after))
                "started ~S is not between ~S and ~S" started before after)
            (is (equal (run-literal :started started :restored nil
                                     :config-loaded nil)
                       run)
                "the run fact is ~S" run))
          (is (= 1 (call-count calls))
              "the first sequence published ~D times" (call-count calls))
          (manage-recorded wm)
          (is (= 1 (call-count calls))
              "a second sequence published"))))))

(test a-restored-run-says-restored
  (with-restore (wm (a) calls)
      (one-context-state "a")
    (manage-recorded wm)
    (is-true (wm-restored-p wm) "the WM does not say restored")
    (let ((run (snapshot-run (last-published calls))))
      (is (equal (run-literal :started (wm-started wm) :restored t
                               :config-loaded nil)
                 run)
          "the restored run fact is ~S" run))))

(test a-failed-restore-leaves-the-run-unrestored
  (with-restore (wm (a) calls)
      (one-context-state "a")
    (manage-reported wm :around (replacing-step 'orrery.wm::build-restore
                                                (erroring-function "the build")))
    (let ((run (snapshot-run (last-published calls))))
      (is (equal (run-literal :started (wm-started wm) :restored nil
                               :config-loaded nil)
                 run)
          "the failed build's run fact is ~S" run))))

;;; Subscribing

(test a-late-subscriber-gets-the-last-snapshot
  (with-saved-wm (wm a b calls)
    (multiple-value-bind (early early-calls) (publish-recorder)
      (is (eq early (add-state-subscriber wm early)))
      (is (null (funcall early-calls)) "a subscriber was called before any publish")
      (manage-recorded wm)
      (post-all wm (renaming-item wm "work"))
      (manage-recorded wm)
      (is (= 2 (length (funcall early-calls))))
      (multiple-value-bind (late late-calls) (publish-recorder)
        (add-state-subscriber wm late)
        (is (= 1 (length (funcall late-calls))))
        (destructuring-bind (old new) (first (funcall late-calls))
          (is (null old))
          (is (eq new (last-published calls)))
          (is (named-in-p "work" new)))
        (post-all wm (renaming-item wm "again"))
        (manage-recorded wm)
        (is (= 2 (length (funcall late-calls))))
        (destructuring-bind (old new) (second (funcall late-calls))
          (is (eq old (second (second (funcall calls))))
              "the late subscriber's first call did not stand for a publish")
          (is (named-in-p "again" new)))))))

(test a-wm-made-with-subscribers-calls-them-from-the-first-publish
  (let (first-calls)
    (with-saved-wm (wm a b calls :subscribers
                       (list (lambda (old new) (push (list old new) first-calls))))
      (is (null first-calls))
      (manage-recorded wm)
      (is (= 1 (length first-calls)))
      (is (null (first (first first-calls))))
      (is (eq (wm-published-state wm) (second (first first-calls)))))))

(test subscribers-run-in-the-order-added
  (let ((order '()))
    (flet ((tagged (tag)
             (lambda (old new)
               (declare (ignore old new))
               (push tag order))))
      (with-saved-wm (wm a b calls :subscribers (list (tagged :made-first) (tagged :made-second)))
        (add-state-subscriber wm (tagged :added-first))
        (add-state-subscriber wm (tagged :added-second))
        (manage-recorded wm)
        (is (equal '(:made-first :made-second :added-first :added-second)
                   (reverse order)))))))

(test a-removed-subscriber-is-not-called-again
  (with-saved-wm (wm a b calls)
    (multiple-value-bind (removed removed-calls) (publish-recorder)
      (add-state-subscriber wm removed)
      (manage-recorded wm)
      (is (= 1 (length (funcall removed-calls))))
      (remove-state-subscriber wm removed)
      (post-all wm (renaming-item wm "work"))
      (manage-recorded wm)
      (is (= 1 (length (funcall removed-calls))))
      (is (= 2 (call-count calls)) "the others were not called"))))

(test a-failing-subscriber-is-contained
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error "a subscriber fails")))))
    (let ((sent (manage-recorded wm)))
      (is (null (calls-named :error sent)) "the failing subscriber stopped the sequence: ~S" sent)
      (is (= 1 (call-count calls)) "the subscriber after the failing one did not run")
      (is (equal '(("a state subscriber" simple-error)) (contained-in sent))))))

(test a-wm-made-with-a-restore-failure-function-keeps-it
  (let ((function (lambda () :failed)))
    (is (eq function (wm-on-restore-failed (make-test-wm :on-restore-failed function))))
    (is (null (wm-on-restore-failed (make-test-wm))))))

;;; An unsettled restore publishes nothing

(test restore-unsettled-p-is-true-while-held-or-pending
  (is (restore-unsettled-p (make-test-wm :held-p t)))
  (is (restore-unsettled-p (make-test-wm :pending-restore :a-restore)))
  (is (not (restore-unsettled-p (make-test-wm)))))

(test nothing-is-published-while-a-restore-is-unsettled
  (flet ((released-by (set-unsettled clear-unsettled)
           (with-saved-wm (wm a b calls)
             (funcall set-unsettled wm)
             (post-all wm (renaming-item wm "restored"))
             (manage-recorded wm)
             (manage-recorded wm)
             (is (null (funcall calls)) "published while unsettled")
             (is (null (wm-published-state wm)))
             (funcall clear-unsettled wm)
             (manage-recorded wm)
             (is (= 1 (call-count calls)))
             (is (named-in-p "restored" (last-published calls))
                 "the first publish after the restore does not carry its state"))))
    (released-by (lambda (wm) (setf (wm-held-p wm) t))
                 (lambda (wm) (setf (wm-held-p wm) nil)))
    (released-by (lambda (wm) (setf (wm-pending-restore wm) :a-restore))
                 (lambda (wm) (setf (wm-pending-restore wm) nil)))))

;;; Every stop phase

(test an-edit-posted-once-the-stop-is-leaving-is-not-run
  (with-saved-wm (wm a b calls)
    (setf (wm-stopping wm) :requested)
    (manage-recorded wm)                ; :requested
    (is (eq :leaving (wm-stopping wm)))
    (is (= 1 (call-count calls)))
    (post-all wm (renaming-item wm "last"))
    (manage-recorded wm)                ; :leaving
    (is (eq :stopped (wm-stopping wm)))
    (is (= 1 (call-count calls)) "the sequence that stops published")
    (is (not (named-in-p "last" (last-published calls))) "the edit ran")
    (is (= 1 (length (queued-items (wm-mailbox wm)))) "the edit was taken")
    (manage-recorded wm)                ; :stopped
    (is (= 1 (call-count calls)))
    (is (= 1 (length (queued-items (wm-mailbox wm)))))))

(test a-leaving-or-stopped-sequence-that-ran-no-edit-publishes-nothing
  (with-saved-wm (wm a b calls)
    (setf (wm-stopping wm) :requested)
    (manage-recorded wm)
    (is (= 1 (call-count calls)))
    (manage-recorded wm)                ; :leaving
    (manage-recorded wm)                ; :stopped
    (manage-recorded wm)
    (is (eq :stopped (wm-stopping wm)))
    (is (= 1 (call-count calls)))))

;;; Every way a sequence can end

(test an-edit-in-a-failing-sequence-is-published
  (with-saved-wm (wm a b calls)
    (dotimes (round 3)
      (let ((name (format nil "round~D" round)))
        (post-all wm (renaming-item wm name))
        (let ((sent (manage-recorded wm :around (failing-step))))
          (is (search "the step failed" (or (step-error-text sent) ""))
              "the condition that reached the caller is not the step's: ~S" sent)
          (is (= (1+ round) (call-count calls)) "round ~D: not published" round)
          (is (named-in-p name (last-published calls))))))))

(test a-snapshot-that-fails-to-build-is-contained
  (with-saved-wm (wm a b calls)
    (setf (wm-stopping wm) :stopped)
    (push :not-a-window (wm-windows wm))
    (let ((sent (manage-recorded wm)))
      (is (equal '(:contained) (kinds sent))
          "the sequence did not end as it would have: ~S" sent)
      (is (null (funcall calls)))
      (is (null (wm-published-state wm)))
      (is (equal '(("publishing state" type-error)) (contained-in sent))))))

(test the-step-s-condition-survives-a-failing-publish
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error 'storage-condition)))))
    (post-all wm (renaming-item wm "kept"))
    (let ((sent (manage-recorded wm :around (failing-step))))
      (is (search "the step failed" (or (step-error-text sent) ""))
          "the condition that left MANAGE is not the step's: ~S" sent)
      (is (= 1 (call-count calls)) "the subscriber after the failing one did not run")
      (is (equal '(("a state subscriber" storage-condition)) (contained-in sent))))))

(test a-sink-that-fails-cannot-break-the-publish
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error "a subscriber fails")))))
    (post-all wm (renaming-item wm "kept"))
    (let ((sent (manage-recorded wm :around (around-all #'failing-sink (failing-step)))))
      (is (search "the step failed" (or (step-error-text sent) ""))
          "the condition that left MANAGE is not the step's: ~S" sent)
      (is (= 1 (call-count calls)) "the second subscriber did not run")
      (is (named-in-p "kept" (last-published calls))))))

(test a-publish-after-stack-exhaustion
  (with-saved-wm (wm a b calls)
    (dotimes (round 2)
      (let ((name (format nil "round~D" round)))
        (post-all wm (renaming-item wm name))
        (multiple-value-bind (sent unwound-p)
            (manage-recorded wm :around (exhausting-step))
          (is (eq t unwound-p) "stack exhaustion did not leave MANAGE")
          (is-true (quiet-p sent) "the publish reported: ~S" sent)
          (is (= (1+ round) (call-count calls)))
          (is (named-in-p name (last-published calls))))))))

(test the-cleanup-survives-a-deep-report
  ;; under the default sink the report is rendered, bounded, in the cleanup after
  ;; the step's own stack exhaustion, and the guard page is still down
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber
                            (lambda () (error "deep: ~S" (deeply-nested-list 400000))))))
    (dotimes (round 2)
      (post-all wm (renaming-item wm (format nil "round~D" round)))
      (multiple-value-bind (sent unwound-p)
          (manage-recorded wm :around (around-all #'with-default-sink (exhausting-step)))
        (declare (ignore sent))
        (is (eq t unwound-p) "stack exhaustion did not leave MANAGE")
        (is (= (1+ round) (call-count calls))
            "round ~D: the subscriber after the deep report did not run" round)))))

(test the-cleanup-survives-a-runaway-report
  ;; The recording sink renders nothing. Residual, not covered: a runaway custom
  ;; :report rendered during an outer stack-exhaustion unwind is fatal to SBCL;
  ;; DEC-444 treats :report as trusted extension code.
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error 'runaway-report)))))
    (dotimes (round 2)
      (post-all wm (renaming-item wm (format nil "round~D" round)))
      (multiple-value-bind (sent unwound-p)
          (manage-recorded wm :around (exhausting-step))
        (is (eq t unwound-p) "stack exhaustion did not leave MANAGE")
        (is (equal '(("a state subscriber" runaway-report)) (contained-in sent))
            "round ~D: ~S" round sent)
        (is (= (1+ round) (call-count calls))
            "round ~D: the subscriber after the runaway report did not run" round)))))

(test render-publishes-nothing
  (with-saved-wm (wm a b calls)
    (rendered wm)
    (is (null (funcall calls)))
    (is (null (wm-published-state wm)))))

;;; What a snapshot holds

(test a-snapshot-holds-the-contexts-in-order-by-reference
  (with-saved-wm (wm a b calls)
    (setf (context-new-window-policy (find-context wm "other")) :after-focused
          (context-floats-shown-p (find-context wm "other")) nil
          (context-floats-shown-p (pinned-context wm)) nil)
    (let* ((snapshot (let ((*new-window-policy* :a-global-policy))
                       (state-snapshot wm)))
           (contexts (snapshot-contexts snapshot))
           (live (all-contexts wm)))
      (is (equal (mapcar #'context-id live)
                 (mapcar #'live-context-id contexts)))
      (is (equal (list nil "other" nil nil) (mapcar #'live-context-name contexts)))
      (is (equal (list nil :after-focused nil nil)
                 (mapcar #'live-context-policy contexts))
          "a context without a policy of its own did not keep NIL")
      (is (equal (list t nil nil nil) (mapcar #'live-context-visited-p contexts)))
      (is (equal (list t nil t nil)
                 (mapcar #'live-context-floats-shown-p contexts)))
      (is (equal (mapcar (lambda (context)
                           (or (orrery.wm::context-ordinal context) 0))
                         live)
                 (mapcar #'live-context-ordinal contexts)))
      (is (equal '(:sequence :sequence :sequence :pinned)
                 (mapcar #'live-context-role contexts))
          "a context was not saved with its role")
      (is (eq (cell-tree (presented-cell wm)) (only-tree (first contexts))))
      (is (eq (cell-floating (presented-cell wm)) (only-floating (first contexts)))))))

(test a-snapshot-holds-the-facts-of-the-open-identified-windows-the-wm-holds
  (with-saved-wm (wm a b calls)
    (let ((unidentified (adopted-window :u :u-node))
          (closed (identified-window (funcall (wm-minter wm)) :identifier "river-closed"))
          (unplaced (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                                :identifier "river-unplaced"))
          (placed (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                              :identifier "river-placed")))
      (setf (orrery.wm::window-closed-p closed) t
            (orrery.wm::window-remembered-box a) (apply #'rect *float-box*)
            (window-attributes a) (list (cons "key" "value"))
            (window-fullscreen-requested-p a) t)
      (register-windows wm a unidentified closed b unplaced placed)
      (place-in-cell wm (current-seat wm) (list placed) (cell-of wm))
      (let ((windows (snapshot-windows (state-snapshot wm))))
        (is (equal (list a b placed) (mapcar #'car windows))
            "the windows are not the open, identified, placed ones in the WM's order")
        (let ((facts (cdr (first windows))))
          (is (equal "river-a" (window-facts-identifier facts)))
          (is (equal (window-id a) (window-facts-id facts)))
          (is (equalp (apply #'rect *float-box*) (window-facts-box facts)))
          (is (equal (list (cons "key" "value")) (window-facts-attributes facts)))
          (is (window-facts-fullscreen-requested-p facts))
          (is (not (window-facts-maximize-requested-p facts))))
        (is (null (window-facts-box (cdr (second windows)))))))))

(test a-snapshot-with-no-live-seat-has-an-empty-focus
  (with-saved-wm (wm a b calls :seats '())
    (manage-recorded wm)
    (is (= 1 (call-count calls)))
    (is (null (snapshot-focus (last-published calls))))))

(test the-focus-of-a-snapshot-is-by-context-and-monitor-id-most-recent-first
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (let ((id (context-id (current-context wm)))
          (on (monitor-id (focused-monitor wm))))
      (is (equal (list (list id on b) (list id on a))
                 (snapshot-focus (last-published calls)))))))

(test an-occurrence-in-a-cell-of-no-context-is-dropped-from-the-focus
  (with-saved-wm (wm a b calls)
    (let ((elsewhere (make-cell :minter (counting-minter)))
          (stranger (adopted-window :stranger :stranger-node)))
      (setf (seat-focus (current-seat wm) elsewhere) stranger)
      (manage-recorded wm)
      (let ((id (context-id (current-context wm)))
            (on (monitor-id (focused-monitor wm))))
        (is (equal (list (list id on b) (list id on a))
                   (snapshot-focus (last-published calls))))))))

(test a-snapshot-does-not-change-when-the-wm-does
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (let* ((cell (presented-cell wm))
           (before (tree-form (cell-tree cell)))
           (old (last-published calls)))
      (post-all wm (renaming-item wm "later"))
      (cell-remove-windows cell (list a))
      (setf (window-attributes a) (list (cons "key" "value")))
      (manage-recorded wm)
      (is (= 2 (call-count calls)))
      (is (not (equal before (tree-form (cell-tree cell)))) "the edit did not change the tree")
      (is (equal before (tree-form (only-tree (first (snapshot-contexts old)))))
          "the old snapshot's tree changed")
      (is (not (named-in-p "later" old)))
      (is (null (window-facts-attributes (cdr (assoc a (snapshot-windows old)))))
          "the old snapshot's window facts changed"))))

;;; A window placed by an adoption that then failed is saved

(defun leaves-containing (snapshot window)
  "The ids of the contexts of SNAPSHOT whose tree has a leaf WINDOW."
  (loop for context in (snapshot-contexts snapshot)
        when (member window (tree-windows (only-tree context)))
          collect (live-context-id context)))

(defun half-adoption-failures ()
  "Where an adoption can fail after the window is in the tree: a list of the name
of the failure and the keyword arguments for MANAGE-RECORDED that cause it."
  (list (list "the greeting" :signals '(:set-tiled))
        (list "window-arrived"
              :around (replacing-step 'orrery.wm::window-arrived
                                      (lambda (&rest arguments)
                                        (declare (ignore arguments))
                                        (error "orrery test: window-arrived failed."))))))

(test a-window-placed-by-an-adoption-that-then-failed-is-saved
  (loop for (name . failure) in (half-adoption-failures)
        do (with-saved-wm (wm a b calls)
             (let ((window (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                                         :identifier "river-new"))
                   (home (context-id (current-context wm))))
               (register-windows wm a b window)
               (apply #'manage-recorded wm failure)
               (is (orrery.wm::window-new-p window) "~A: the adoption did not fail" name)
               (is (equal (list home) (leaves-containing (last-published calls) window))
                   "~A: the first publish has no leaf in the context" name)
               (is (assoc window (snapshot-windows (last-published calls)))
                   "~A: the first publish has no facts for the window still marked new" name)
               (switch-to-context wm (find-context wm "other"))
               (apply #'manage-recorded wm failure)
               (let ((snapshot (last-published calls)))
                 (is (= 2 (call-count calls)) "~A: the switch was not published" name)
                 (is (equal (list home) (leaves-containing snapshot window))
                     "~A: the leaf is not in the context it was placed in" name)
                 (is (equal "river-new"
                            (window-facts-identifier (cdr (assoc window (snapshot-windows snapshot)))))
                     "~A: the window's facts are not saved" name))))))

(test a-placement-that-fails-before-the-tree-write-leaves-the-window-out
  (with-saved-wm (wm a b calls)
    (let ((window (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                                :identifier "river-new")))
      (register-windows wm a b window)
      (manage-recorded wm :around (replacing-step 'orrery.wm::entry-position
                                                  (lambda (&rest arguments)
                                                    (declare (ignore arguments))
                                                    (error "orrery test: the placement failed."))))
      (is (orrery.wm::window-new-p window))
      (is (= 1 (call-count calls)))
      (let ((snapshot (last-published calls)))
        (is (null (leaves-containing snapshot window)))
        (is (null (assoc window (snapshot-windows snapshot))) "the unplaced window was saved")
        (is (equal (list a b) (mapcar #'car (snapshot-windows snapshot))))))))

;;; Cell membership, found without recursion, and a cell's context

(test cell-holds-window-p-finds-tiled-nested-floating-and-absent-windows
  (destructuring-bind (tiled nested floated absent) (adopted-windows :tiled :nested :floated :absent)
    (let ((cell (cell-with-floats (list 'share-h nil tiled (list 'share-v nil nested))
                                  (floats-in-box floated))))
      (is (cell-holds-window-p cell tiled))
      (is (cell-holds-window-p cell nested))
      (is (cell-holds-window-p cell floated))
      (is (not (cell-holds-window-p cell absent))))))

(test cell-context-is-the-context-whose-cell-it-is
  (with-saved-wm (wm a b calls)
    (dolist (context (orrery.wm::wm-contexts wm))
      (is (eq context (cell-context wm (cell-of wm context)))))
    (is (null (cell-context wm (make-cell :minter (counting-minter)))))))

;;; The identifier river sends

(test river-s-identifier-event-is-recorded-on-the-window
  (let* ((window (proxied-window :node))
         (wm (register-windows (make-test-wm) window)))
    (is (null (window-identifier window)))
    (deliver-window-event wm 'rwm:river-window-v1-identifier window "river-id-1")
    (is (equal "river-id-1" (window-identifier window)))))

(test publish-state-outside-manage-publishes-a-change-once
  (with-saved-wm (wm a b calls)
    (publish-state wm)
    (publish-state wm)
    (is (= 1 (call-count calls)) "an unchanged state was published again")
    (is (eq (wm-published-state wm) (last-published calls)))))

;;;; Applying a restore (SL-017 PHASE-07): the build makes everything as new
;;;; values, the install writes them into the WM, and the settle runs both at
;;;; the start of a sequence. Windows are the ones river announced (not yet
;;;; adopted, with an identifier), a saved state is made from literals, and
;;;; every check reads WM state, recorded requests, published snapshots or the
;;;; report on stderr.

;;; The fixtures these tests share — a saved file named by its windows, the WM
;;; that waits to apply it, and what a restore rebuilds read back — live in
;;; t/fixtures/restore.lisp, since t/context.lisp reads them too.
(defun erroring-function (what)
  "A function of any arguments that signals an error saying WHAT failed."
  (lambda (&rest arguments)
    (declare (ignore arguments))
    (error "orrery test: ~A failed." what)))

(defun throwing-function (tag)
  "A function of any arguments that throws to TAG."
  (lambda (&rest arguments)
    (declare (ignore arguments))
    (throw tag nil)))

(defun interrupting-function ()
  "A function of any arguments that signals SBCL's interrupt, as a C-c at a
REPL on the thread does: a serious condition that is not an error."
  (lambda (&rest arguments)
    (declare (ignore arguments))
    (error 'sb-sys:interactive-interrupt)))

(defun interrupt-unwinding (around)
  "AROUND, an AROUND for MANAGE-RECORDED, with an interrupt that leaves MANAGE
thrown to :INTERRUPTED, as the debugger unwinds it. An interrupt that MANAGE
handles never gets here."
  (lambda (thunk)
    (funcall around
             (lambda ()
               (handler-bind ((sb-sys:interactive-interrupt
                                (lambda (condition)
                                  (declare (ignore condition))
                                  (throw :interrupted nil))))
                 (funcall thunk))))))

;;; What a restore rebuilds

(test a-restore-rebuilds-the-contexts
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 2 :name "work"
                                       :policy :after-focused :visited t
                                       :tree (container-literal "ka2" '()))
                      (context-literal :id "cxb" :ordinal 1 :name "mail"
                                       :tree (container-literal "kb2" '()))
                      (context-literal :id "cxc" :ordinal 3 :visited nil
                                       :tree (container-literal "kc2" '())))
                '())))
    (with-restore (wm () calls) saved
      (settled wm)
      (is (equal '(("cxa" 2 "work" :after-focused t)
                   ("cxb" 1 "mail" nil t)
                   ("cxc" 3 nil nil nil))
                  (restored-contexts wm))
          "the contexts, their order or what they hold are not the saved ones")
      (is (equal '("cxb" "cxa" "cxc") (context-ids wm))
          "the sequence does not follow the saved ordinals")
      (is (equal "cxa" (context-id (current-context wm))))
      (is (null (wm-pending-restore wm))))))

(test a-restore-keeps-hidden-floats-hidden
  (let ((hidden (context-literal :id "cxa" :ordinal 1 :floats-shown nil
                                 :tree (container-literal "ka2" '())))
        (shown (context-literal :id "cxb" :ordinal 2
                                :tree (container-literal "kb2" '())))
        (hidden-pin (context-literal :id "cxp" :role :pinned :ordinal 0
                                     :floats-shown nil
                                     :tree (container-literal "kp2" '()))))
    (loop for (description contexts expected)
            in (list (list "a saved pin" (list hidden shown hidden-pin) '(nil t nil))
                     (list "no saved pin" (list hidden) '(nil t)))
          do (is (equal expected
                        (mapcar #'context-floats-shown-p
                                (all-contexts
                                 (restored-wm (saved-state-named contexts '()) '()))))
                 "~A: a context lost its choice, or a fresh pin hides its floats"
                 description))))

(test a-restore-keeps-each-contexts-own-style
  (let ((own (context-literal :id "cxa" :ordinal 1 :style '(:inner-gap 0 :title-bars t)
                              :tree (container-literal "ka2" '())))
        (none (context-literal :id "cxb" :ordinal 2
                               :tree (container-literal "kb2" '()))))
    (is (equal '((:inner-gap 0 :title-bars t) ())
               (mapcar #'context-style-changes
                       (context-sequence
                        (restored-wm (saved-state-named (list own none) '()) '())))))))

(test matched-windows-return-to-their-leaves-and-floats-in-every-context
  (let ((saved (saved-state-named
                (list (context-literal
                       :id "cxa" :ordinal 1
                       :tree (container-literal
                              "ka2" (list "a" (container-literal
                                               "kb2" '("b" "c")
                                               :rule '("ORRERY.MODEL" "SHARE-V"))))
                       :floating (entries-named "d"))
                      (context-literal :id "cxb" :ordinal 2
                                       :tree (container-literal "kc2" '("a" "d"))))
                (list "a" "b" "c" (list "d" :box '(1/4 1/4 1/2 1/2))))))
    (with-restore (wm (a b c d) calls) saved
      (settled wm)
      (is (equal '((("ka2" share-h ()
                     ((1 () nil "river-a")
                      (1 () nil ("kb2" share-v ()
                                 ((1 () nil "river-b") (1 () nil "river-c"))))))
                    (("river-d")))
                   (("kc2" share-h () ((1 () nil "river-a") (1 () nil "river-d")))
                    ()))
                 (cell-forms wm (list a b c d)))))))

(test a-matched-window-takes-back-its-id-box-attributes-and-zoom-requests
  (let ((saved (saved-state-named
                (list (context-literal
                       :id "cxa" :ordinal 1
                       :tree (container-literal "ka2" '("a" "b"))))
                (list (list "a" :box '(1/4 1/4 1/2 1/2)
                             :attributes '(("role" . "scratch"))
                             :fullscreen-requested t)
                      (list "b" :maximize-requested t)))))
    (with-restore (wm (a b) calls) saved
      (let ((announced (list (window-id a) (window-id b))))
        (is (notany (lambda (id) (member id (list (saved-id-named "a") (saved-id-named "b"))
                                          :test #'equal))
                    announced)
            "the announced ids are the saved ones: the test proves nothing"))
      (settled wm)
      (is (equal (saved-id-named "a") (window-id a)))
      (is (equal (saved-id-named "b") (window-id b)))
      (is (equalp (apply #'rect '(1/4 1/4 1/2 1/2)) (orrery.wm::window-remembered-box a)))
      (is (null (orrery.wm::window-remembered-box b)))
      (is (equal '(("role" . "scratch")) (window-attributes a)))
      (is (null (window-attributes b)))
      (is (window-fullscreen-requested-p a))
      (is (not (window-maximize-requested-p a)))
      (is (window-maximize-requested-p b))
      (is (not (window-fullscreen-requested-p b))))))

(test a-matched-window-takes-back-its-size-unless-river-has-said-one
  (with-restore (wm (a b) calls)
      (saved-state-named
       (list (context-literal :id "cxa" :ordinal 1
                              :tree (container-literal "ka2" '("a" "b"))))
       (list (list "a" :size '(640 480)) (list "b" :size '(640 480))))
    (window-sized wm b 320 240)
    (settled wm)
    (is (equal '(640 480) (multiple-value-list (window-size a))))
    (is (equal '(320 240) (multiple-value-list (window-size b))))))

(test build-restore-writes-nothing-and-install-restore-writes-what-it-built
  (with-restore (wm (a b) calls)
      (saved-state-named
       (list (context-literal :id "cxa" :ordinal 1
                              :tree (container-literal "ka2" '("a" "b"))))
       (list (list "a" :box '(1/4 1/4 1/2 1/2) :attributes '(("role" . "scratch"))
                       :fullscreen-requested t :maximize-requested t)
             "b")
       :focus '(("cxa" . "b") ("cxa" . "a")))
    (let* ((seat (first (wm-seats wm)))
           (history (seat-stored-history seat))
           (sent (orrery.wm::seat-sent-focus seat))
           (contexts (orrery.wm::wm-contexts wm))
           (overlays (orrery.wm::wm-overlays wm))
           (announced (list (window-id a) (window-id b)))
           (built (build-restore wm (wm-pending-restore wm))))
      (is (not (null built)) "the build returned nothing")
      (is (eq contexts (orrery.wm::wm-contexts wm)) "the build wrote the WM's contexts")
      (is (eq overlays (orrery.wm::wm-overlays wm)) "the build wrote the WM's overlays")
      (is (equal announced (list (window-id a) (window-id b))) "the build wrote a window's id")
      (is (every #'orrery.wm::window-new-p (list a b)) "the build cleared a new mark")
      (is (typep (wm-pending-restore wm) 'saved-state) "the build cleared the slot")
      (is (null (orrery.wm::window-remembered-box a)) "the build wrote a box")
      (is (null (window-attributes a)) "the build wrote attributes")
      (is (not (or (window-fullscreen-requested-p a) (window-maximize-requested-p a)))
          "the build wrote a zoom request")
      (is (eq history (seat-stored-history seat)) "the build wrote the seat's history")
      (is (eq sent (orrery.wm::seat-sent-focus seat)) "the build wrote the sent focus")
      (is (not (wm-quiet-adoption-p wm)) "the build asked for a quiet adoption")
      (requests-sent *manage-requests* (lambda () (install-restore wm built)))
      (is (equal '("cxa") (context-ids wm)))
      (is (equal (list (saved-id-named "a") (saved-id-named "b"))
                 (list (window-id a) (window-id b))))
      (is (notany #'orrery.wm::window-new-p (list a b)))
      (is (equal '(("role" . "scratch")) (window-attributes a)))
      (is (equal '(("cxa" . "river-b") ("cxa" . "river-a")) (focus-pairs wm)))
      (is (wm-quiet-adoption-p wm)))))

;;; The gap between the save and the restore

(test a-window-that-closed-in-the-gap-leaves-no-gap
  (let ((saved (saved-state-named
                (list (context-literal
                       :id "cxa" :ordinal 1
                       :tree (container-literal
                              "ka2" (list "a"
                                          (container-literal "kb2" '("b")
                                                             :rule '("ORRERY.MODEL" "SHARE-V"))
                                          (container-literal "kc2" '("c" "d")
                                                             :rule '("ORRERY.MODEL" "SHARE-V")))))
                      (context-literal :id "cxb" :ordinal 2
                                       :tree (container-literal "kd2" '("e")))
                      (context-literal :id "cxc" :ordinal 3 :name "keep"
                                       :tree (container-literal "ke2" '("f"))))
                '("a" "b" "c" "d" "e" "f"))))
    (with-restore (wm (a c) calls) saved
      (manage-recorded wm)
      (is (equal '("cxa" "cxc")
                 (remove-if-not (lambda (id) (member id '("cxa" "cxb" "cxc") :test #'equal))
                                (context-ids wm)))
          "the emptied unnamed context stays, or the named one went")
      (is (equal "keep" (context-name (context-by-id wm "cxc"))))
      (is (equal '((("ka2" share-h () ((1 () nil "river-a") (1 () nil "river-c"))) ())
                   (("ke2" share-h () ()) ()))
                 (subseq (cell-forms wm (list a c)) 0 2))
          "a closed window's leaf, its emptied container or its one-child container remains"))))

(test a-window-that-opened-in-the-gap-joins-the-current-context-without-the-focus
  (with-restore (wm (a g) calls) (one-context-state "a")
    (manage-recorded wm)
    (let ((cell (presented-cell wm)))
      (is (equal (list a g) (tree-windows (cell-tree cell)))
          "the window from the gap is not placed by the context's policy")
      (is (eq a (primary-focus wm)) "the window from the gap took the focus")
      (is (equal (list a g) (seat-focus-history (first (wm-seats wm)) cell))
          "the window from the gap is not remembered last")
      (is (not (orrery.wm::window-new-p g))))))

(test the-first-window-from-the-gap-takes-the-focus-when-the-presented-cell-has-none
  (with-restore (wm (g h) calls)
      (saved-state-named
       (list (context-literal :id "cxa" :ordinal 1 :tree (container-literal "ka2" '())))
       '())
    (manage-recorded wm)
    (is (equal (list g h) (seat-focus-history (first (wm-seats wm)) (presented-cell wm))))
    (is (eq g (primary-focus wm)))))

(test a-quiet-adoption-survives-a-step-before-it-that-fails
  (with-restore (wm (a g) calls) (one-context-state "a")
    (let ((later (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                             :identifier "river-later")))
      (manage-recorded wm :around (replacing-step 'orrery.wm::reap-closed-windows
                                                  (erroring-function "the reap")))
      (is (null (wm-pending-restore wm)) "the restore did not settle")
      (is (wm-quiet-adoption-p wm) "the flag is not kept for the next adoption")
      (is (orrery.wm::window-new-p g) "the adoption was reached")
      (register-windows wm a g later)
      (manage-recorded wm)
      (let ((cell (presented-cell wm)))
        (is (and (cell-holds-window-p cell g) (cell-holds-window-p cell later))
            "a window was not placed")
        (is (eq a (primary-focus wm)) "a window placed after the failed sequence took the focus")
        (is (equal (list a g later) (seat-focus-history (first (wm-seats wm)) cell))))
      (is (not (wm-quiet-adoption-p wm)) "the flag outlived the adoption"))))

(test a-quiet-adoption-survives-a-placement-that-fails
  (with-restore (wm (a g) calls) (one-context-state "a")
    (let ((original (fdefinition 'place-in-cell)))
      (manage-recorded wm :around (replacing-step
                                   'place-in-cell
                                   (lambda (&rest arguments)
                                     (if (member g (third arguments) :test #'eq)
                                         (error "orrery test: the placement failed.")
                                         (apply original arguments))))))
    (is (null (wm-pending-restore wm)) "the restore did not settle")
    (is (orrery.wm::window-new-p g) "the placement did not fail")
    (manage-recorded wm)
    (let ((cell (presented-cell wm)))
      (is (cell-holds-window-p cell g) "the window was not placed")
      (is (eq a (primary-focus wm)) "the window placed after the failed adoption took the focus"))
    (is (not (wm-quiet-adoption-p wm)) "the flag outlived the adoption")))

;;; Focus

(test a-focus-entry-naming-an-absent-context-or-window-is-dropped
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1
                                       :tree (container-literal "ka2" '("a" "b")))
                      (context-literal :id "cxb" :ordinal 2
                                       :tree (container-literal "kb2" '("c"))))
                '("a" "b" "c" "h")
                :focus '(("cxa" . "a") ("nowhere" . "a") ("cxa" . "h")
                         ("cxa" . "c") ("cxb" . "c") ("cxa" . "b")))))
    (with-restore (wm (a b c) calls) saved
      (settled wm)
      (is (equal '(("cxa" . "river-a") ("cxb" . "river-c") ("cxa" . "river-b"))
                 (focus-pairs wm))
          "an absent context or window, or a window its cell does not hold, is kept"))))

(test focus-is-as-before-in-the-current-and-a-hidden-context
  (let ((saved (saved-state-named
                (list (context-literal
                       :id "cxa" :ordinal 1
                       :tree (container-literal "ka2" '("a" "b" "c")
                                                :rule '("ORRERY.MODEL" "TABBED")))
                      (context-literal
                       :id "cxb" :ordinal 2
                       :tree (container-literal "kb2" '("d" "e" "f")
                                                :rule '("ORRERY.MODEL" "TABBED"))))
                '("a" "b" "c" "d" "e" "f")
                :focus '(("cxa" . "b") ("cxb" . "e") ("cxa" . "a") ("cxb" . "d")))))
    (with-restore (wm (a b c d e f) calls) saved
      (manage-recorded wm)
      (let ((seat (first (wm-seats wm))))
        (is (equal (list b a) (seat-focus-history seat (cell-of wm (context-by-id wm "cxa")))))
        (is (equal (list e d) (seat-focus-history seat (cell-of wm (context-by-id wm "cxb")))))
        (is (eq b (primary-focus wm)))
        (is (eq b (orrery.wm::seat-sent-focus seat)) "the current focus was not sent")))))

(test a-restore-into-an-empty-current-context-requests-clear-focus
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1
                                       :tree (container-literal "ka2" '()))
                      (context-literal :id "cxb" :ordinal 2
                                       :tree (container-literal "kb2" '("a"))))
                '("a") :focus '(("cxb" . "a")))))
    (with-restore (wm (a) calls) saved
      (let ((sent (manage-recorded wm)))
        (is (= 1 (length (calls-named :clear-focus sent))) "~S" (kinds sent))
        (is (null (calls-named :focus sent)))))))

(test a-saved-orphan-stays-an-orphan-with-its-id
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1
                                       :tree (container-literal "ka2" '("a"))))
                '("a" "e"))))
    (with-restore (wm (a e) calls) saved
      (manage-recorded wm)
      (is (equal (saved-id-named "e") (window-id e)))
      (is (not (orrery.wm::window-new-p e)))
      (is (null (window-contexts wm e)) "the orphan was placed")
      (is (member e (orrery.wm::orphans wm))))))

(test with-no-live-seat-a-restore-installs-no-history
  (with-restore (wm (a b) calls :seats '()) (one-context-state "a" "b")
    (manage-recorded wm)
    (is (null (wm-pending-restore wm)))
    (let ((snapshot (last-published calls)))
      (is (member "cxa" (mapcar #'live-context-id (snapshot-contexts snapshot))
                  :test #'equal)
          "the contexts did not return")
      (is (equal (list a b) (mapcar #'car (snapshot-windows snapshot))))
      (is (null (snapshot-focus snapshot)))))
  (let ((removed (make-seat :removed)))
    (orrery.wm::mark-seat-removed removed)
    (with-restore (wm (a b) calls :seats (list removed)) (one-context-state "a" "b")
      (settled wm)
      (is (context-by-id wm "cxa") "the restore did not apply")
      (is (null (seat-stored-history removed)) "a removed seat took the history")
      (is (null (orrery.wm::seat-sent-focus removed)) "a removed seat's sent focus was written"))))

;;; Rules

(defun unresolvable-rules ()
  "Saved rules that name no rule: one that names no package, no symbol, a symbol
that names no function, a macro, a special operator, and none at all."
  '(("NO-SUCH-PACKAGE" "SHARE-H")
    ("ORRERY.MODEL" "NO-SUCH-RULE")
    ("ORRERY.MODEL" "+ID-ALPHABET+")
    ("COMMON-LISP" "WHEN")
    ("COMMON-LISP" "IF")
    nil))

(test a-rule-saved-from-a-user-package-resolves-once-orrery-exports-its-name
  ;; a config's own rule, promoted into orrery under the same name (IMP-256)
  (let ((package (make-package (gensym "USER") :use '(#:orrery))))
    (unwind-protect
         (is (eq 'grid (orrery.wm::resolve-rule (package-name package) "GRID")))
      (delete-package package))))

(test an-unresolved-root-is-restored-under-the-default-rule
  (dolist (rule (unresolvable-rules))
    (let ((saved (saved-state-named
                  (list (context-literal :id "cxa" :ordinal 1
                                         :tree (container-literal "ka2" '("a" "b")
                                                                  :rule rule)))
                  '("a" "b"))))
      (with-restore (wm (a b) calls) saved
        ;; root-only, and not in the cycle: neither matters to a root
        (let ((*default-rule* 'run-h)
              (*rules* '(share-h share-v)))
          (multiple-value-bind (sent report) (settled wm)
            (declare (ignore sent))
            (let ((tree (cell-tree (presented-cell wm)))
                  (lines (restart-lines report)))
              (is (eq 'run-h (container-rule tree))
                  "~S: the container did not take *DEFAULT-RULE*" rule)
              (is (equal "ka2" (container-id tree)))
              (is (equal (list a b) (tree-windows tree))
                  "~S: membership or order changed" rule)
              (is (= 1 (length lines)) "~S: ~S" rule report)
              (is (search "ka2" (first lines))
                  "~S: the note does not name the container" rule))))))))

;;; Below protocol 4, and windows that did not come back

(test below-v4-named-contexts-return-and-windows-join-as-new
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1 :name "work" :policy :last
                                       :tree (container-literal "ka2" '("a")))
                      (context-literal :id "cxb" :ordinal 3 :name "mail"
                                       :tree (container-literal "kb2" '("b")))
                      (context-literal :id "cxc" :ordinal 2
                                       :tree (container-literal "kc2" '("c"))))
                '("a" "b" "c"))))
    (with-restore (wm (g h) calls :identified-p nil) saved
      (multiple-value-bind (sent report) (manage-reported wm)
        (declare (ignore sent))
        (is (equal '("cxa" "cxb") (remove-if-not (lambda (id)
                                                   (member id '("cxa" "cxb" "cxc") :test #'equal))
                                                 (context-ids wm)))
            "the named contexts did not return, or the emptied unnamed one stayed")
        (is (equal '("work" "mail")
                   (list (context-name (context-by-id wm "cxa"))
                         (context-name (context-by-id wm "cxb")))))
        (is (eq :last (context-new-window-policy (context-by-id wm "cxa"))))
        (let ((cell (presented-cell wm)))
          (is (and (cell-holds-window-p cell g) (cell-holds-window-p cell h))
              "a window did not join the current context")
          (is (eq g (primary-focus wm))))
        (is (notany #'orrery.wm::window-new-p (list g h)))
        (is (notany (lambda (window)
                      (member (window-id window)
                              (list (saved-id-named "a") (saved-id-named "b")
                                    (saved-id-named "c"))
                              :test #'equal))
                    (list g h)))
        (let ((lines (restart-lines report)))
          (is (= 1 (length lines)) "the report is not one line: ~S" report)
          (is (search "3 saved windows did not come back" (first lines))
              "the line does not count the windows: ~S" report))))))

(test saved-windows-that-did-not-come-back-are-reported-once-with-their-count
  (with-restore (wm (a) calls) (one-context-state "a" "b" "c")
    (let ((lines (restart-lines (nth-value 1 (settled wm)))))
      (is (= 1 (length lines)) "~S" lines)
      (is (search "2 saved windows did not come back" (first lines)) "~S" lines))))

(test nothing-is-reported-when-every-saved-window-came-back
  (with-restore (wm (a b) calls) (one-context-state "a" "b")
    (is (null (report-lines (nth-value 1 (settled wm)))))
    (is (context-by-id wm "cxa") "the restore did not apply")))

;;; A restore that cannot be built, and one that cannot be installed

(test a-failing-restore-leaves-the-constructed-contexts-and-the-sequence-adopts-normally
  (let ((marks 0))
    (with-restore (wm (a) calls :on-restore-failed (lambda () (incf marks)))
        (one-context-state "a")
      (let ((constructed (context-id (current-context wm))))
        (let ((sent (manage-recorded wm :around (replacing-step 'orrery.wm::build-restore
                                                                (erroring-function "the build")))))
          (is (= 1 marks) "on-restore-failed was not called exactly once")
          (is (null (wm-pending-restore wm)))
          (is (equal constructed (context-id (current-context wm))))
          (is (null (context-by-id wm "cxa")) "a saved context was installed")
          (is (cell-holds-window-p (presented-cell wm) a))
          (is (eq a (primary-focus wm)) "the window was not adopted with the focus")
          (is (equal '(("restart state: restoring the saved state" simple-error))
                     (contained-in sent))))))))

(test on-restore-failed-is-called-before-any-subscriber-sees-a-snapshot
  (let ((events '())
        (holder (list nil)))
    (with-restore (wm (a) calls
                      :on-restore-failed (lambda ()
                                           (push (list :mark (not (null (restore-unsettled-p (first holder)))))
                                                 events))
                      :subscribers (list (lambda (old new)
                                           (declare (ignore old new))
                                           (push (list :publish) events))))
        (one-context-state "a")
      (setf (first holder) wm)
      (manage-recorded wm :around (around-all #'failing-sink
                                              (replacing-step 'orrery.wm::build-restore
                                                              (erroring-function "the build"))))
      (let ((events (reverse events)))
        (is (= 1 (count :mark events :key #'first)) "~S" events)
        (is (equal '(:mark t) (first events))
            "the restore was settled when on-restore-failed was called: ~S" events)
        (is (find :publish events :key #'first) "nothing was published")
        (is (< (position :mark events :key #'first)
               (position :publish events :key #'first)))))))

(test a-greeting-that-fails-under-a-failing-sink-is-not-a-failed-restore
  (let ((marks '()))
    (with-restore (wm (a b) calls :on-restore-failed (lambda () (push :mark marks)))
        (one-context-state "a" "b")
      (let ((sent (manage-recorded wm :around #'failing-sink :signals '(:set-tiled))))
        (is (null (calls-named :error sent)) "the failure left MANAGE: ~S" sent)
        (is (null marks) "on-restore-failed was called")
        (is (null (wm-pending-restore wm)))
        (is (context-by-id wm "cxa") "the arrangement was not installed")
        (is (= 1 (call-count calls)))
        (is (member "cxa" (mapcar #'live-context-id (snapshot-contexts (last-published calls)))
                    :test #'equal))))))

(test a-greeting-that-fails-is-reported-once-for-each-window-to-the-sink
  (with-restore (wm (a b) calls) (one-context-state "a" "b")
    (let ((sent (manage-recorded wm :signals '(:set-tiled))))
      (is (equal '(("restart state: greeting a restored window" simple-error)
                   ("restart state: greeting a restored window" simple-error))
                 (contained-in sent))
          "~S" sent))))

(test a-greeting-that-fails-leaves-the-arrangement-installed-and-places-no-matched-window
  (with-restore (wm (a b) calls) (one-context-state "a" "b")
    (let ((placed '()))
      (manage-recorded wm :signals '(:set-tiled)
                          :around (replacing-step 'place-in-cell
                                                  (lambda (wm seat windows context &rest keys)
                                                    (declare (ignore wm seat context keys))
                                                    (push windows placed))))
      (is (null placed) "a matched window was placed")
      (is (equal (list a b) (tree-windows (cell-tree (cell-of wm (context-by-id wm "cxa"))))))
      (is (notany #'orrery.wm::window-new-p (list a b))))))

(defun interruptions ()
  "How a restore can fail to return, as an alist of a description and an AROUND
for MANAGE-RECORDED: its build throws, its build is interrupted, its install
throws after it wrote the contexts, and its install signals an error there."
  (list (cons "a build that throws"
              (replacing-step 'orrery.wm::build-restore (throwing-function :interrupted)))
        (cons "a build that is interrupted"
              (interrupt-unwinding
               (replacing-step 'orrery.wm::build-restore (interrupting-function))))
        (cons "an install that throws"
              (replacing-step 'orrery.wm::replace-stored-history
                              (throwing-function :interrupted)))
        (cons "an install that fails"
              (replacing-step 'orrery.wm::replace-stored-history
                              (erroring-function "the install")))))

(defun counting-builds ()
  "An AROUND for MANAGE-RECORDED that counts the calls of BUILD-RESTORE, and a
function that returns the count: (values AROUND COUNT)."
  (let ((original (fdefinition 'orrery.wm::build-restore))
        (count 0))
    (values (replacing-step 'orrery.wm::build-restore
                            (lambda (&rest arguments)
                              (incf count)
                              (apply original arguments)))
            (lambda () count))))

(test a-restore-that-does-not-return-is-not-retried-or-published
  (loop for (description . interruption) in (interruptions)
        do (let ((marks '()))
             (with-restore (wm (a b) calls :on-restore-failed (lambda () (push :mark marks)))
                 (one-context-state "a" "b")
               (catch :interrupted
                 (manage-recorded wm :around interruption))
               (is (eq :applying (wm-pending-restore wm))
                   "~A: the slot does not say the restore was interrupted" description)
               (is (null (wm-restored-p wm))
                   "~A: the WM says it restored a state" description)
               (let ((late (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                                        :identifier "river-late")))
                 (register-windows wm a b late)
                 (multiple-value-bind (around builds) (counting-builds)
                   (manage-recorded wm :around around)
                   (is (zerop (funcall builds)) "~A: the build ran again" description)
                   (is (eq :applying (wm-pending-restore wm)))
                   (is (null marks) "~A: on-restore-failed was called" description)
                   (is (null (funcall calls)) "~A: a state was published" description)
                   (is (not (wm-quiet-adoption-p wm))
                       "~A: the next adoption is quiet" description)
                   (is (cell-holds-window-p (presented-cell wm) late)
                       "~A: a new window was not adopted" description)
                   (is (eq late (primary-focus wm))
                       "~A: the adoption was not ordinary" description)))))))

;;; The ids a restore leaves

(defun every-id (wm)
  "Every id in WM: its contexts', its cells' containers' and its windows'."
  (append (mapcar #'context-id (orrery.wm::wm-contexts wm))
          (loop for cell in (wm-cells wm)
                for tree = (cell-tree cell)
                collect (container-id tree)
                append (loop for child in (tree-children tree)
                             when (container-p (child-item child))
                               collect (container-id (child-item child))))
          (mapcar #'window-id (wm-windows wm))
          (mapcar #'monitor-id (wm-monitors wm))))

(test the-minter-never-issues-a-saved-id
  (let* ((saved (saved-state-of
                 :contexts (list (context-literal
                                  :id "id1" :ordinal 1
                                  :tree (container-literal
                                         "id2" (list "a" (container-literal "id3" '("b" "c")))))
                                 (context-literal :id "id4" :ordinal 2
                                                  :tree (container-literal "id5" '("a" "c"))))
                 :windows (list (window-literal :identifier (identifier-named "a") :id "id6")
                                (window-literal :identifier (identifier-named "b") :id "id7")
                                (window-literal :identifier (identifier-named "c") :id "id8"))
                 :focus '()))
         (saved-ids (saved-state-ids saved)))
    (is (= 9 (length saved-ids)) "eight ids and the monitor's")
    (with-restore (wm (a b c g) calls :minter (string-minter :issued saved-ids)) saved
      (manage-recorded wm)
      (let ((ids (every-id wm)))
        (is (subsetp saved-ids ids :test #'equal) "a saved id is not in the WM")
        (is (> (length ids) (length saved-ids)) "nothing new was minted: the test proves nothing")
        (is (= (length ids) (length (remove-duplicates ids :test #'equal)))
            "an id appears twice: ~S" ids)))))

;;; A tree comes back as it was saved

(test a-whole-tree-comes-back-exactly-and-one-that-lost-a-window-is-normalised
  (let* ((saved (saved-state-named
                 (list (context-literal
                        :id "cxa" :ordinal 1
                        :tree (container-literal
                               "ka2" (list "b" (container-literal "kb2" '("a")
                                                                  :params '(:share-h (:note 1))))
                               :rule '("ORRERY.MODEL" "SHARE-V"))))
                 '("a" "b")))
         (whole nil)
         (without-a nil))
    (with-restore (wm (a b) calls) saved
      (settled wm)
      (setf whole (first (first (cell-forms wm (list a b))))
            without-a (named-by-identifier
                       (list a b)
                       (detailed-tree-form (tree-remove-windows (cell-tree (presented-cell wm))
                                                                (list a)))))
      (is (equal '("ka2" share-v ()
                   ((1 () nil "river-b") (1 () nil ("kb2" share-h (:share-h (:note 1))
                                                   ((1 () nil "river-a"))))))
                 whole)
          "the one-child container lost its id, rule or param")
      (is (not (equal whole without-a)) "removing the window changed nothing"))
    (with-restore (wm (b) calls) saved
      (settled wm)
      (is (equal without-a (first (first (cell-forms wm (list b)))))
          "the tree is not what removing the window would leave"))))

(test a-restore-keeps-nested-widths
  (let* ((share-v '("ORRERY.MODEL" "SHARE-V"))
         (inner (container-literal "kc2" '(("c" :width 3/4) "d")))
         (column (container-literal "kb2" `(("b" :width 1/4) (,inner :width 1/5))
                                    :rule share-v))
         (saved (saved-state-named
                 (list (context-literal
                        :id "cxa" :ordinal 1
                        :tree (container-literal
                               "ka2" `(("a" :width 1/3) (,column :width 5/2) "e")
                               :rule '("ORRERY.MODEL" "RUN-H")
                               :params '(:run-h (:widths (1/4 1/2))))))
                 '("a" "b" "c" "d" "e"))))
    (is (subsetp '("ka2" "kb2" "kc2") (saved-state-ids saved) :test #'equal)
        "the minter is not seeded with every container's id")
    (with-restore (wm (a b c d e) calls) saved
      (settled wm)
      (is (equal '((("ka2" run-h (:run-h (:widths (1/4 1/2)))
                     ((1 () 1/3 "river-a")
                      (1 () 5/2 ("kb2" share-v ()
                                 ((1 () 1/4 "river-b")
                                  (1 () 1/5 ("kc2" share-h ()
                                             ((1 () 3/4 "river-c")
                                              (1 () nil "river-d")))))))
                      (1 () nil "river-e")))
                    ()))
                 (cell-forms wm (list a b c d e)))))))

(test a-window-that-closed-in-the-gap-leaves-the-column-its-width
  ;; each group is left with one window, which takes the group's width: the
  ;; second group has none, so its window's own is not kept
  (flet ((group (id &rest items)
           (container-literal id items :rule '("ORRERY.MODEL" "SHARE-V"))))
    (let ((saved (saved-state-named
                  (list (context-literal
                         :id "cxa" :ordinal 1
                         :tree (container-literal
                                "ka2" `("a"
                                        (,(group "kb2" '("b" :width 1/4) "c") :width 2/3)
                                        ,(group "kc2" '("d" :width 1/5) "e"))
                                :rule '("ORRERY.MODEL" "RUN-H"))))
                  '("a" "b" "c" "d" "e"))))
      (with-restore (wm (a b d) calls) saved
        (settled wm)
        (is (equal '((("ka2" run-h ()
                       ((1 () nil "river-a")
                        (1 () 2/3 "river-b")
                        (1 () nil "river-d")))
                      ()))
                   (cell-forms wm (list a b d))))))))

(test a-close-in-the-leaving-sequence-restores-as-reaping-would
  (with-manage-config
    (multiple-value-bind (recorder live-calls) (publish-recorder)
      (let* ((mint (alphabet-minter))
             (live-a (snapshot-window mint "a"))
             (live-b (snapshot-window mint "b"))
             (live-c (snapshot-window mint "c"))
             (live (make-test-wm :minter mint
                                 :tree (list 'share-h nil live-a (list 'share-v nil live-b live-c))
                                 :focus (list live-a live-b live-c)
                                 :subscribers (list recorder)))
             (windows (list live-a live-b live-c)))
        (register-windows live live-a live-b live-c)
        (setf (orrery.wm::window-closed-p live-c) t
              (wm-stopping live) :leaving)
        (manage-recorded live)
        (let ((snapshot (last-published live-calls))
              (unreaped (named-by-identifier windows (detailed-tree-form (cell-tree (presented-cell live))))))
          (is (member live-c (tree-windows (cell-tree (presented-cell live))))
              "the leaving sequence reaped")
          (requests-sent *manage-requests* (lambda () (orrery.wm::reap-closed-windows live)))
          (let ((reaped (named-by-identifier windows (detailed-tree-form (cell-tree (presented-cell live)))))
                (saved (round-trip snapshot)))
            (is (not (equal unreaped reaped)) "the reap changed nothing")
            (is (not (null saved)) "the snapshot did not round-trip")
            (with-restore (wm (a b) calls) saved
              (settled wm)
              (is (equal reaped (first (first (cell-forms wm (list a b)))))
                  "the restored tree is not the live tree after the reap"))))))))

(test a-window-saved-while-still-marked-new-comes-back-where-it-was
  (with-saved-wm (live live-a live-b live-calls)
    (let ((placed (identified-window (funcall (wm-minter live)) :adopted-p nil
                                                                :identifier "river-new"))
          (home (context-id (current-context live))))
      (register-windows live live-a live-b placed)
      (manage-recorded live :signals '(:set-tiled))
      (switch-to-context live (find-context live "other"))
      (manage-recorded live :signals '(:set-tiled))
      (is (orrery.wm::window-new-p placed) "the adoption did not fail")
      (let ((saved (round-trip (last-published live-calls))))
        (is (not (null saved)) "the snapshot did not round-trip")
        (with-restore (wm (a b new) calls) saved
          (let ((announced (window-id new))
                (greeted '()))
            (let ((original (fdefinition 'greet-window)))
              (manage-recorded wm :around (replacing-step 'greet-window
                                                          (lambda (window)
                                                            (push window greeted)
                                                            (funcall original window)))))
            (is (equal (window-id placed) (window-id new)))
            (is (not (equal announced (window-id new))))
            (is (= 1 (count new greeted)) "the window was not greeted exactly once")
            (is (not (orrery.wm::window-new-p new)))
            (is (equal (list home) (mapcar #'context-id (window-contexts wm new)))
                "the window is not in the context it was saved in")
            (is (= 1 (count new (tree-windows
                                 (cell-tree (cell-of wm (context-by-id wm home)))))))))))))

;;; The hold (SL-017 PHASE-08): main holds the WM from construction until the
;;; init file has loaded. A mailbox item calls RELEASE-RESTORE, as main posts it.

(defun releasing-item (wm)
  "The mailbox item main posts to release WM's hold."
  (lambda () (orrery.wm::release-restore wm)))

(defun published-identifiers (calls)
  "The river identifiers of the windows the last snapshot the recorder behind
CALLS saw holds, sorted; NIL when it saw none."
  (let ((snapshot (last-published calls)))
    (and snapshot
         (sort (mapcar #'car (snapshot-window-alist snapshot)) #'string<))))

(defun in-some-cell-p (wm window)
  "True when some cell of a context of WM holds WINDOW."
  (some (lambda (cell) (cell-holds-window-p cell window)) (wm-cells wm)))

(test a-wm-made-held-reports-the-hold-and-an-unsettled-restore
  (let ((held (make-test-wm :held-p t))
        (free (make-test-wm)))
    (is (wm-held-p held))
    (is (restore-unsettled-p held))
    (is (not (wm-held-p free)) "a WM made without the hold is held")
    (is (not (restore-unsettled-p free)))))

(test a-held-wm-runs-the-mailbox-but-adopts-and-publishes-nothing
  (with-restore (wm (a g) calls :held-p t) (one-context-state "a")
    (let ((saved (wm-pending-restore wm))
          (ran nil))
      (post-all wm (lambda () (setf ran t)))
      (manage-recorded wm)
      (is-true ran "the mailbox did not run while held")
      (is (every #'orrery.wm::window-new-p (list a g)) "a window was adopted while held")
      (is (notany (lambda (window) (in-some-cell-p wm window)) (list a g)) "a window was placed while held")
      (is (zerop (call-count calls)) "a held WM published")
      (is (wm-held-p wm))
      (is (and (typep saved 'saved-state) (eq saved (wm-pending-restore wm)))
          "the restore applied while held"))))

(test after-the-release-the-restore-applies-and-adoption-follows-in-that-sequence
  (with-restore (wm (a b g) calls :held-p t) (one-context-state "a" "b")
    (let ((saved (wm-pending-restore wm)))
      (manage-recorded wm)
      (is (zerop (call-count calls)))
      (is (wm-held-p wm))
      (is (and (typep saved 'saved-state) (eq saved (wm-pending-restore wm)))
          "the restore applied before the release"))
    (post-all wm (releasing-item wm))
    (manage-recorded wm)
    (let ((cell (presented-cell wm)))
      (is (equal "cxa" (context-id (current-context wm))) "the restore did not apply")
      (is (equal "ka2" (container-id (cell-tree cell))))
      (is (equal (saved-id-named "a") (window-id a)))
      (is (equal (saved-id-named "b") (window-id b)))
      (is (and (cell-holds-window-p cell a) (cell-holds-window-p cell b))
          "a matched window did not return to its leaf")
      (is (cell-holds-window-p cell g) "a window the state does not hold was not adopted"))
    (is (notany #'orrery.wm::window-new-p (list a b g)) "a window is still new")
    (is (not (wm-held-p wm)))
    (is (null (wm-pending-restore wm)))
    (is (= 1 (call-count calls)) "the releasing sequence did not publish exactly once")
    (is (equal '("river-a" "river-b" "river-g") (published-identifiers calls))
        "the publish does not carry the restored state")))

(test items-queued-before-the-release-see-the-old-state-and-those-after-it-the-restored
  (with-restore (wm () calls :held-p t) (one-context-state)
    (let* ((seen '())
           (looking (lambda () (push (context-id (current-context wm)) seen)))
           (constructed (context-id (current-context wm))))
      (is (not (equal "cxa" constructed)) "the WM was made with the saved context: the test proves nothing")
      (post-all wm looking (releasing-item wm) looking)
      (manage-recorded wm)
      (is (equal (list constructed "cxa") (reverse seen))
          "the items did not see the old state then the restored one"))))

(test a-window-that-opened-and-closed-during-the-hold-is-never-placed
  (with-restore (wm (a g c) calls :held-p t) (one-context-state "a")
    (manage-recorded wm)
    (is (member c (wm-windows wm)) "the window was not announced: the test proves nothing")
    (is-false (in-some-cell-p wm c))
    (setf (orrery.wm::window-closed-p c) t)
    (post-all wm (releasing-item wm))
    (manage-recorded wm)
    (is-false (in-some-cell-p wm c) "the closed window was placed")
    (is (cell-holds-window-p (presented-cell wm) g) "the release did not adopt: the test proves nothing")
    (is (equal '("river-a" "river-g") (published-identifiers calls))
        "the closed window is in the snapshot, or the open ones are not")))

(test a-release-after-a-stop-was-requested-applies-nothing-and-publishes-nothing
  (with-restore (wm (a g) calls :held-p t) (one-context-state "a")
    (let ((saved (wm-pending-restore wm)))
      (end-session wm)
      (post-all wm (releasing-item wm))
      (manage-recorded wm)
      (is (wm-held-p wm) "the release cleared the hold of a stopping WM")
      (is (and (typep saved 'saved-state) (eq saved (wm-pending-restore wm)))
          "the restore applied, or was dropped, after a stop")
      (is (notany (lambda (window) (in-some-cell-p wm window)) (list a g)) "a window was placed after a stop")
      (is (zerop (call-count calls)) "a stopping WM published"))))

(test a-release-with-no-pending-restore-just-starts-adoption
  (with-restore (wm (a g) calls :held-p t) nil
    (manage-recorded wm)
    (is (every #'orrery.wm::window-new-p (list a g)) "a window was adopted while held")
    (is (zerop (call-count calls)))
    (post-all wm (releasing-item wm))
    (manage-recorded wm)
    (is (notany #'orrery.wm::window-new-p (list a g)) "the release did not start adoption")
    (is (and (cell-holds-window-p (presented-cell wm) a) (cell-holds-window-p (presented-cell wm) g)))
    (is (= 1 (call-count calls)) "the releasing sequence did not publish exactly once")
    (is (equal '("river-a" "river-g") (published-identifiers calls)))))

(defun rule-defined-late (&rest arguments)
  "The rule the init file defines in the test below, once it has loaded; unbound
otherwise."
  (apply #'share-h arguments))

(test a-rule-defined-after-the-wm-starts-and-before-the-release-resolves
  (let ((saved (saved-state-named
                (list (context-literal
                       :id "cxa" :ordinal 1
                       :tree (container-literal
                              "ka2" '("a")
                              :rule (list (package-name (symbol-package 'rule-defined-late))
                                          (symbol-name 'rule-defined-late)))))
                '("a")))
        (definition (fdefinition 'rule-defined-late)))
    (fmakunbound 'rule-defined-late)
    (unwind-protect
         (with-restore (wm (a) calls :held-p t) saved
           (manage-recorded wm)
           (is (not (fboundp 'rule-defined-late)))
           (setf (fdefinition 'rule-defined-late) definition) ; the init file loads
           (post-all wm (releasing-item wm))
           (multiple-value-bind (sent report) (manage-reported wm)
             (declare (ignore sent))
             (is (equal "cxa" (context-id (current-context wm))) "the restore did not apply")
             (is (eq 'rule-defined-late (container-rule (cell-tree (presented-cell wm))))
                 "the container did not take the rule the init file defined")
             (is (null (report-lines report)) "a fallback was reported: ~S" report)))
      (setf (fdefinition 'rule-defined-late) definition))))

(test a-command-run-while-held-succeeds-and-is-replaced-by-the-restore
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1 :name "saved-name"
                                       :tree (container-literal "ka2" '("a"))))
                '("a"))))
    (with-restore (wm (a) calls :held-p t) saved
      (with-running-wm (wm)
        (is (eq :renamed (call-in-wm (lambda ()
                                       (name-context wm (current-context wm) "held-name")
                                       :renamed)
                                     :timeout 10))))
      (is (equal "held-name" (context-name (current-context wm))) "the command did not run")
      (post-all wm (releasing-item wm))
      (manage-recorded wm)
      (is (equal "cxa" (context-id (current-context wm))) "the restore did not apply")
      (is (equal "saved-name" (context-name (current-context wm)))
          "the held command's name outlived the restore"))))

(test a-context-made-while-held-is-discarded-by-the-restore
  (with-restore (wm (a) calls :held-p t) (one-context-state "a")
    (post-all wm (lambda () (name-context wm (add-context wm) "init-made")))
    (manage-recorded wm)
    (let ((made (find-context wm "init-made")))
      (is-true made "the context was not made: the test proves nothing")
      (post-all wm (releasing-item wm))
      (manage-recorded wm)
      (is (equal "cxa" (context-id (current-context wm))) "the restore did not apply")
      ;; the sequence rules then add a trailing blank context, a new one
      (is (not (member (context-id made) (context-ids wm) :test #'equal))
          "the restore left the held context")
      (is (null (find-context wm "init-made"))))))

(test a-release-whose-build-fails-ends-the-hold-and-adopts
  (let ((marks 0))
    (with-restore (wm (a g) calls :held-p t :on-restore-failed (lambda () (incf marks)))
        (one-context-state "a")
      (let ((constructed (context-id (current-context wm))))
        (post-all wm (releasing-item wm))
        (manage-recorded wm :around (replacing-step 'orrery.wm::build-restore
                                                    (erroring-function "the build")))
        (is (not (wm-held-p wm)) "a failed build left the hold on")
        (is (null (wm-pending-restore wm)))
        (is (= 1 marks) "on-restore-failed was not called once")
        (is (equal constructed (context-id (current-context wm)))
            "the constructed context was not kept")
        (is (every (lambda (window) (cell-holds-window-p (presented-cell wm) window)) (list a g))
            "the sequence did not adopt")
        (is (= 1 (call-count calls)) "the releasing sequence did not publish once")))))

(test a-release-behind-an-item-that-unwinds-still-applies
  (with-restore (wm (a b g) calls :held-p t) (one-context-state "a" "b")
    (multiple-value-bind (around builds) (counting-builds)
      (let ((saved (wm-pending-restore wm))
            (ran '())
            (releases 0))
        (post-all wm (unwinding-noting-item (lambda (name) (push name ran)) :unwinding)
                  (let ((release (releasing-item wm)))
                    (lambda () (incf releases) (funcall release))))
        (multiple-value-bind (sent unwound-p) (manage-recorded wm :around around)
          (declare (ignore sent))
          (is-true unwound-p "the first sequence did not unwind")
          (is (equal '(:unwinding) ran))
          (is (wm-held-p wm) "the release ran behind an item that unwound")
          (is (and (typep saved 'saved-state) (eq saved (wm-pending-restore wm))))
          (is (zerop (funcall builds)))
          (is (zerop (call-count calls))))
        (manage-recorded wm :around around)
        (is (= 1 releases) "the release did not run exactly once")
        (is (not (wm-held-p wm)))
        (is (= 1 (funcall builds)) "the restore did not apply exactly once")
        (is (equal "cxa" (context-id (current-context wm))))
        (is (every (lambda (window) (cell-holds-window-p (presented-cell wm) window)) (list a b g))
            "adoption did not follow the restore")
        (is (= 1 (call-count calls)))))))

(test a-release-behind-an-item-that-exhausts-the-stack-applies-in-the-same-sequence
  ;; ISS-009: the drain contains the item, so the release behind it runs now
  (with-restore (wm (a b g) calls :held-p t) (one-context-state "a" "b")
    (multiple-value-bind (around builds) (counting-builds)
      (post-all wm (exhausting-item (lambda (name) (declare (ignore name))) :exhausting)
                (releasing-item wm))
      (multiple-value-bind (sent unwound-p) (manage-recorded wm :around around)
        (is-false unwound-p)
        (is (= 1 (length (contained-in sent))))
        (is (not (wm-held-p wm)))
        (is (= 1 (funcall builds)) "the restore did not apply exactly once")
        (is (every (lambda (window) (cell-holds-window-p (presented-cell wm) window))
                   (list a b g)))))))

;;; A default set under the hold (SL-039 PHASE-06): the first context and the
;;; pinned one are made before the init file loads.

(defun root-rules (wm)
  "The rule of each context's root: the sequence's, most recently used first, then
the pinned one's."
  (mapcar (lambda (cell) (container-rule (cell-tree cell))) (wm-cells wm)))

(defun context-and-root-ids (wm)
  "The id of each of WM's contexts with that of its root."
  (mapcar (lambda (context)
            (list (context-id context)
                  (container-id (cell-tree (cell-of wm context)))))
          (orrery.wm::all-contexts wm)))

(defun release-and-manage (wm &key fails)
  "Release WM's hold and run the sequence that does it, its restore failing when
FAILS."
  (post-all wm (releasing-item wm))
  (if fails
      (manage-recorded wm :around (replacing-step 'orrery.wm::build-restore
                                                  (erroring-function "the build")))
      (manage-recorded wm)))

(test a-default-rule-set-under-the-hold-reaches-the-first-contexts
  (dolist (rule '(run-h share-v))
    (with-restore (wm () calls :held-p t) nil
      (let ((ids (context-and-root-ids wm)))
        (setf *default-rule* rule)
        (manage-recorded wm)
        (is (equal '(share-h share-h) (root-rules wm))
            "a root changed before the release")
        (release-and-manage wm)
        (is (equal (list rule rule) (root-rules wm)))
        (is (equal ids (context-and-root-ids wm)) "an id changed")))))

(defun set-root-param (cell)
  "Store a param on CELL's root."
  (orrery.wm::edit-tree cell (lambda (tree) (tree-set-param tree :root :margin 8))))

(test a-root-touched-under-the-hold-keeps-its-rule
  ;; each is posted as an item, with *WM* bound; the root it leaves alone takes
  ;; the default
  (loop for (what touch expected)
          in (list (list "a rule" (lambda () (set-rule 'tabbed :root)) '(tabbed run-h))
                   (list "the rule it has" (lambda () (set-rule 'share-h :root))
                         '(share-h run-h))
                   (list "a param" (lambda () (set-root-param (presented-cell)))
                         '(share-h run-h))
                   (list "a param on the pinned root"
                         (lambda () (set-root-param (pinned-cell *wm*)))
                         '(run-h share-h))
                   (list "a store of both, as a move makes"
                         (lambda ()
                           (let ((a (presented-cell))
                                 (b (pinned-cell *wm*)))
                             (orrery.wm::store-edited-trees a (cell-tree a)
                                                            b (cell-tree b))))
                         '(share-h share-h))
                   ;; a failed unit puts the root back, untouched
                   (list "a failed unit"
                         (lambda ()
                           (orrery.wm::call-unit
                            "a unit" (lambda ()
                                       (set-rule 'tabbed :root)
                                       (error "orrery test: the unit failed."))))
                         '(run-h run-h)))
        do (with-restore (wm () calls :held-p t) nil
             (setf *default-rule* 'run-h)
             (post-all wm touch)
             (release-and-manage wm)
             (is (equal expected (root-rules wm)) "given ~A" what))))

(defun saved-rules-state ()
  "A saved state whose first context has a tabbed root and whose pinned one a
share-h."
  (saved-state-named
   (list (context-literal :id "cxa" :ordinal 1
                          :tree (container-literal "ka2" '("a")
                                                   :rule '("ORRERY.MODEL" "TABBED")))
         (context-literal :id "cxp" :role :pinned :ordinal 0
                          :tree (container-literal "kb2" '())))
   '("a")))

(test a-restore-beats-a-default-set-under-the-hold
  ;; the middle one is the trailing context the sequence rules add, a new one
  (loop for (fails expected) in '((nil (tabbed share-v share-h))
                                  (t (share-v share-v share-v)))
        do (with-restore (wm (a) calls :held-p t) (saved-rules-state)
             (setf *default-rule* 'share-v)
             (release-and-manage wm :fails fails)
             (is (equal expected (root-rules wm)) "the build failing: ~S" fails))))

(test a-default-that-is-no-rule-does-not-delay-the-restore
  (with-restore (wm (a) calls :held-p t) (saved-rules-state)
    (setf *default-rule* "no rule")
    (let ((sent (release-and-manage wm)))
      (is (= 1 (length (contained-in sent))) "the bad default was not reported once"))
    (is (equal "cxa" (context-id (current-context wm)))
        "the restore did not apply in the releasing sequence")))

(test a-default-rule-changed-after-the-release-leaves-the-first-contexts
  (loop for (saved fails) in (list (list nil nil)
                                   (list (saved-rules-state) nil)
                                   (list (saved-rules-state) t))
        do (with-restore (wm (a) calls :held-p t) saved
             (release-and-manage wm :fails fails)
             (let ((rules (root-rules wm)))
               (setf *default-rule* 'share-v)
               (release-and-manage wm)
               (is (equal rules (root-rules wm))
                   "saved ~:[none~;owed~], the build failing: ~S" saved fails)))))

(test a-release-changes-only-the-roots-made-with-the-hold
  (with-restore (wm () calls :held-p t) nil
    (post-all wm (lambda () (name-context wm (add-context wm) "init-made")))
    (manage-recorded wm)
    (setf *default-rule* 'run-h)
    (release-and-manage wm)
    (is (eq 'share-h (container-rule (cell-tree (cell-of wm "init-made"))))
        "a context made under the hold took a later default"))
  (dolist (held '(nil t))
    (with-restore (wm () calls :held-p held) nil
      (setf *default-rule* 'run-h)
      (when held (end-session wm))
      (release-and-manage wm)
      (is (equal '(share-h share-h) (root-rules wm))
          "~:[a WM made without the hold~;a stopping WM~] changed" held))))

;;; A rule the user's own init file declared (SL-024, EX-4): the prototype
;;; ACCORDION lived in a package of the user's, so a v0 save names it
;;; ("ORRERY" "ACCORDION"). The built-in carries that name, so the container
;;; resolves to it, keeps its params as data, and folds bars only.

(test a-v0-snapshot-naming-the-prototype-rule-restores-the-built-in-accordion
  (dolist (fold '(:hide :window))
    (let* ((entry (list :fold fold :strip-height 20))
           (params (list :accordion entry))
           (saved (saved-state-named
                   (list (context-literal
                          :id "cxa" :ordinal 1
                          :tree (container-literal "ka2" '("a" "b" "c")
                                                   :rule '("ORRERY" "ACCORDION")
                                                   :params params)))
                   '("a" "b" "c"))))
      (with-restore (wm (a b c) calls) saved
        (settled wm)
        (let* ((tree (cell-tree (presented-cell wm)))
               (plan (evaluate tree *wide-area* '(a)
                               (test-style :bar-height 20))))
          (is (eq 'accordion (container-rule tree))
              "~S: the saved rule name did not resolve" fold)
          (is (equal entry (stored-rule-params tree))
              "~S: the params are not the saved data" fold)
          ;; folding is bars only: the open child's title, then two strips
          ;; below the open child's content, each the saved strip height
          (is (equal '(:title :strip :strip)
                     (mapcar #'bar-kind (plan-bars plan))) "~S" fold)
          (is (equal '((0 0 1000 20) (0 560 1000 20) (0 580 1000 20))
                     (mapcar (lambda (bar) (rect-form (bar-reserve bar)))
                             (plan-bars plan)))
              "~S: the strip height is not the saved param" fold))
        (multiple-value-bind (encoded notes) (round-trip (state-snapshot wm))
          (declare (ignore notes))
          (let ((tree-form (only-tree
                            (first (saved-state-contexts encoded)))))
            (is (equal '("ORRERY.MODEL" "ACCORDION") (third tree-form))
                "a fresh save does not name the rule's home package")
            (is (equal params (fourth tree-form))
                "a fresh save does not keep the params' rule key")))))))

;;;; The pinned context's return (SL-029 PHASE-08, DEC-262): the file holds the
;;;; sequence first and then the overlays, each context with its role. The
;;;; keyboard starts in the base because the cell it was in is not saved, and a
;;;; tile the pinned context holds stays there, hidden, until MOVE-WINDOW takes
;;;; it out.

(defun pinned-float-state (&rest state-keys)
  "A saved state of one sequence context, cxa, tiling the window a, and one
pinned context, cxp, floating the window p: the keyword arguments of
SAVED-STATE-NAMED."
  (apply #'saved-state-named
         (list (context-literal :id "cxa" :ordinal 1
                                :tree (container-literal "ka2" '("a")))
               (context-literal :id "cxp" :role :pinned :ordinal 0
                                :floating (entries-named "p")))
         (list "a" (list "p" :box '(1/4 1/4 1/2 1/2)))
         state-keys))

(test a-pinned-window-is-pinned-again-in-its-box
  (multiple-value-bind (wm windows) (restored-wm (pinned-float-state) '("a" "p"))
    (destructuring-bind (a p) windows
      (is (eq :pinned (context-role (pinned-context wm)))
          "the installed overlay is not the saved pinned context")
      (is (equal "cxp" (context-id (pinned-context wm)))
          "the installed overlay is not the one the file saved")
      (is (null (orrery.wm::context-ordinal (pinned-context wm)))
          "the restored overlay took a place in the sequence")
      (is (floating-in-p wm (pinned-context wm) p)
          "the saved pin does not float in the pinned context")
      (is (equalp (apply #'rect '(1/4 1/4 1/2 1/2)) (floating-box (pinned-cell wm) p))
          "the pin did not take back its box")
      (is (equal (list a) (tree-windows (cell-tree (presented-cell wm))))
          "the base's tree is not the saved one"))))

(test the-keyboard-starts-in-the-base-even-when-the-saved-focus-was-a-pin
  (multiple-value-bind (wm windows)
      (restored-wm (pinned-float-state :focus '(("cxp" . "p") ("cxa" . "a")))
                   '("a" "p"))
    (destructuring-bind (a p) windows
      (declare (ignore p))
      (multiple-value-bind (window cell) (keyboard-focus (wm-seat wm) wm)
        (is (eq a window) "the keyboard did not start on the base's window")
        (is (eq (presented-cell wm) cell) "the keyboard did not start in the base")))))

(test the-keyboard-starts-on-a-window-the-base-draws-not-a-pinned-tile
  ;; p is a tile of the base as well as a pin: the base does not own it, so the
  ;; keyboard goes to the first window the base really draws (checkpoint 2 F-12)
  (multiple-value-bind (wm windows)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxa" :ordinal 1
                               :tree (container-literal "ka2" '("a" "p")))
              (context-literal :id "cxp" :role :pinned :ordinal 0
                               :floating (entries-named "p")))
        (list "a" (list "p" :box '(1/4 1/4 1/2 1/2)))
        :focus '(("cxp" . "p") ("cxa" . "p") ("cxa" . "a")))
       '("a" "p"))
    (destructuring-bind (a p) windows
      (is (member p (tree-windows (cell-tree (presented-cell wm))))
          "fixture: the base does not tile the pinned window")
      (is (eq a (primary-focus wm))
          "the keyboard is on the tile the pin covers, or off the base"))))

(test a-saved-focus-on-a-hidden-float-falls-to-the-next-window
  (multiple-value-bind (wm windows)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxa" :ordinal 1 :floats-shown nil
                               :tree (container-literal "ka2" '("a"))
                               :floating (entries-named "f")))
        (list "a" (list "f" :box '(1/4 1/4 1/2 1/2)))
        :focus '(("cxa" . "f") ("cxa" . "a")))
       '("a" "f"))
    (destructuring-bind (a f) windows
      (let* ((seat (first (wm-seats wm)))
             (cell (cell-of wm)))
        (is-false (tier-shown-p :floats wm) "fixture: the floats are shown")
        (is (eq a (primary-focus wm)) "the keyboard is not on the next shown window")
        (is-true (member f (history-windows (seat-stored-history seat) cell) :test #'eq)
                 "the hidden float left the stored history")
        (setf (tier-shown-p :floats wm) t)
        (is (eq f (primary-focus wm)) "showing the floats did not give f the keyboard")))))

(test a-file-of-only-a-pinned-context-restores-to-a-blank-current-context
  (multiple-value-bind (wm windows)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxp" :role :pinned :ordinal 0
                               :floating (entries-named "p")))
        (list (list "p" :box '(1/4 1/4 1/2 1/2))))
       '("p"))
    (destructuring-bind (p) windows
      (let ((current (current-context wm)))
        (is (equal (list (context-id current)) (context-ids wm))
            "the sequence is not one blank context")
        (is (eq :sequence (context-role current))
            "the current context is not a sequence context")
        (is (null (context-name current)) "the current context has a name")
        (is (null (cell-windows (cell-of wm current))) "the current context holds a window")
        (is (orrery.wm::context-visited-p current) "the current context is not visited")
        (is (eq :pinned (context-role (pinned-context wm))))
        (is (floating-in-p wm (pinned-context wm) p)
            "the pin was lost when the file had no sequence context")))))

(test a-file-partitioned-contexts-repair-restores-with-a-note-each
  ;; two pinned contexts and an unknown role: the first pinned context is the
  ;; overlay, the later pinned one and the :SCRATCH one join the end of the
  ;; sequence, each with its windows, and each note is reported (EX-4, EX-5)
  (multiple-value-bind (wm windows report)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxa" :ordinal 1
                               :tree (container-literal "ka2" '("a")))
              (context-literal :id "cxp" :role :pinned :ordinal 0
                               :floating (entries-named "b"))
              (context-literal :id "cxq" :role :pinned :ordinal 0
                               :tree (container-literal "kc2" '("c")))
              (context-literal :id "cxs" :role :scratch :ordinal 0
                               :tree (container-literal "kd2" '("d"))))
        (list "a" (list "b" :box '(1/4 1/4 1/2 1/2)) "c" "d"))
       '("a" "b" "c" "d"))
    (destructuring-bind (a b c d) windows
      (is (equal '(("cxa" 1 nil nil t) ("cxq" 2 nil nil t) ("cxs" 3 nil nil t))
                 (restored-contexts wm))
          "the sequence is not the genuine context then the demoted ones")
      (is (equal '((("ka2" share-h () ((1 () nil "river-a"))) ())
                   (("kc2" share-h () ((1 () nil "river-c"))) ())
                   (("kd2" share-h () ((1 () nil "river-d"))) ()))
                 (cell-forms wm (list a b c d)))
          "a demoted context did not keep its windows")
      (is (equal "cxp" (context-id (pinned-context wm)))
          "the overlay is not the first pinned context")
      (is (floating-in-p wm (pinned-context wm) b)
          "the first pinned context lost its window")
      (let ((lines (restart-lines report)))
        (is (= 2 (length lines)) "the report is not one line per note: ~S" report)
        (is (some (lambda (line) (search "cxq" line)) lines)
            "no line names the second pinned context: ~S" report)
        (is (some (lambda (line) (search "cxs" line)) lines)
            "no line names the unknown role's context: ~S" report)))))

(test install-restore-keeps-every-named-pad-with-its-pin-and-windows
  ;; design § Install keeps every pad: the pin first, then the pads in file
  ;; order, each with its name, id and window; the file has no current pad, so
  ;; none is shown
  (multiple-value-bind (wm windows)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxa" :ordinal 1
                               :tree (container-literal "ka2" '("a")))
              (context-literal :id "cxp" :role :pinned :ordinal 0
                               :tree (container-literal "kp2" '())
                               :floating (entries-named "p"))
              (context-literal :id "cxt" :role :pad :name "term" :ordinal 0
                               :floating (entries-named "w"))
              (context-literal :id "cxn" :role :pad :name "notes" :ordinal 0
                               :floating (entries-named "n")))
        (list "a" (list "p" :box '(1/4 1/4 1/2 1/2))
                   (list "w" :box '(1/4 1/4 1/2 1/2))
                   (list "n" :box '(1/4 1/4 1/2 1/2))))
       '("a" "p" "w" "n"))
    (destructuring-bind (a p w n) windows
      (declare (ignore a))
      (let ((pin (pinned-context wm))
            (term (find-context wm "term"))
            (notes (find-context wm "notes")))
        (is (eq :pinned (context-role pin)))
        (is (equal "cxp" (context-id pin)))
        (is (floating-in-p wm pin p) "the pin did not keep its window")
        (is (eq :pad (context-role term)) "the term pad is not a :pad context")
        (is (equal "cxt" (context-id term)))
        (is (floating-in-p wm term w) "the term pad lost its window")
        (is (eq :pad (context-role notes)) "the notes pad is not a :pad context")
        (is (equal "cxn" (context-id notes)))
        (is (floating-in-p wm notes n) "the notes pad lost its window")
        (is (equal '("cxp" "cxt" "cxn")
                   (mapcar #'context-id (orrery.wm::wm-overlays wm)))
            "the overlays are not the pin then the pads in file order")
        (is (member term (orrery.wm::wm-overlays wm) :test #'eq))
        (is (member notes (orrery.wm::wm-overlays wm) :test #'eq))
        (is (null (current-pad-of wm))
            "a pad is current, though the file has none")
        (is (null (pad-shown-flag-of wm))
            "a pad is shown, though the file has none")
        (is (null (summoner-of wm))
            "a pad summoner survived the restore")
        (is (null (shown-pad wm)) "shown-pad answered a pad, though the file has none")))))

(test a-file-listing-a-pad-before-the-pin-restores-the-pin-by-id
  (multiple-value-bind (wm windows)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxt" :role :pad :name "term" :ordinal 0
                               :floating (entries-named "w"))
              (context-literal :id "cxp" :role :pinned :ordinal 0
                               :tree (container-literal "kp2" '())
                               :floating (entries-named "p"))
              (context-literal :id "cxa" :ordinal 1
                               :tree (container-literal "ka2" '("a"))))
        (list "a" (list "p" :box '(1/4 1/4 1/2 1/2))
                   (list "w" :box '(1/4 1/4 1/2 1/2))))
       '("a" "p" "w"))
    (destructuring-bind (a p w) windows
      (declare (ignore a))
      (let ((pin (pinned-context wm))
            (term (find-context wm "term")))
        (is (equal "cxp" (context-id pin))
            "the restored pin is not the :pinned context")
        (is (eq :pinned (context-role pin)))
        (is (floating-in-p wm pin p) "the pin lost its window")
        (is (eq :pad (context-role term))
            "the pad before the pin did not come back as a pad")
        (is (equal "cxt" (context-id term)))
        (is (floating-in-p wm term w) "the pad lost its window")
        (is (member term (orrery.wm::wm-overlays wm) :test #'eq))
        (is (equal "cxa" (context-id (current-context wm))))))))

(test a-nameless-saved-pad-comes-back-as-a-workspace-with-a-note
  (multiple-value-bind (wm windows report)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxa" :ordinal 1
                               :tree (container-literal "ka2" '("a")))
              (context-literal :id "cxp" :role :pinned :ordinal 0
                               :tree (container-literal "kp2" '()))
              (context-literal :id "cxn" :role :pad :name nil :ordinal 0
                               :tree (container-literal "kn2" '("n"))))
        '("a" "n"))
       '("a" "n"))
    (destructuring-bind (a n) windows
      (declare (ignore a))
      (is (equal '(("cxa" 1 nil nil t) ("cxn" 2 nil nil t))
                 (restored-contexts wm))
          "the nameless pad did not join the sequence with a fresh ordinal")
      (is (eq :sequence (context-role (context-by-id wm "cxn")))
          "the nameless pad is not a workspace")
      (is (cell-holds-window-p (cell-of wm (context-by-id wm "cxn")) n)
          "the nameless pad lost its window")
      (let ((lines (restart-lines report)))
        (is (= 1 (length lines))
            "the nameless pad's report is not one line: ~S" report)
        (is (some (lambda (line) (search "cxn" line)) lines)
            "no report line names the nameless pad: ~S" report)))))

(test install-restore-clears-a-held-pad-and-the-wm-window-claims
  ;; EX-3: a pad summoned and a claim made during the startup hold are dropped
  ;; when the hold releases and INSTALL-RESTORE applies the restore
  (with-restore (wm (a) calls :held-p t) (one-context-state "a")
    (let* ((pad (ensure-pad "held" wm))
           (seat (first (wm-seats wm))))
      (summon-pad pad seat wm)
      (orrery.wm::add-window-claim :held (app-id-p "held") pad
                                   :box '(1/4 1/4 1/2 1/2)
                                   :lifetime 100 :wm wm)
      (is (eq pad (current-pad-of wm))
          "fixture: the pad is not current before the release")
      (is-true (pad-shown-flag-of wm)
               "fixture: the pad is not shown before the release")
      (is (not (null (summoner-of wm)))
          "fixture: no pad summoner before the release")
      (is (= 1 (length (orrery.wm::wm-window-claims wm)))
          "fixture: the claim was not made before the release")
      (setf (wm-held-p wm) nil)
      (settled wm)
      (is (null (current-pad-of wm))
          "install-restore kept the current pad from the hold")
      (is (null (pad-shown-flag-of wm))
          "install-restore kept the pad shown after the hold")
      (is (null (summoner-of wm))
          "install-restore kept the pad summoner from the hold")
      (is (null (orrery.wm::wm-window-claims wm))
          "install-restore kept a window claim made during the hold"))))

;;; The current pad, restored (SL-032)

(defun pad-state (&key (pad (pad-literal :id "cxt")) (base '("a")) (floats '("p" "q"))
                    tiles (focus '(("cxt" . "p") ("cxa" . "a") ("cxt" . "q"))))
  "A saved state of the workspace cxa, tiling BASE, the pin cxp and the pad
\"term\", cxt, floating FLOATS and treeing TILES, all lists of window names; the
current pad is PAD."
  (saved-state-named
   (list (context-literal :id "cxa" :ordinal 1 :tree (container-literal "ka2" base))
         (context-literal :id "cxp" :role :pinned :ordinal 0
                          :tree (container-literal "kp2" '()))
         (context-literal :id "cxt" :role :pad :name "term" :ordinal 0
                          :tree (container-literal "kt2" tiles)
                          :floating (apply #'entries-named floats)))
   (remove-duplicates
    (append base tiles
            (mapcar (lambda (name) (list name :box '(1/4 1/4 1/2 1/2))) floats))
    :key (lambda (entry) (first (alexandria:ensure-list entry))) :test #'equal)
   :focus focus :pad pad))

(test a-restore-brings-back-the-current-pad-shown-or-hidden
  (loop for (description shown) in '(("shown" t) ("hidden" nil))
        do (let* ((wm (restored-wm (pad-state :pad (pad-literal :id "cxt" :shown shown
                                                                :keyboard nil))
                                   '("a" "p" "q")))
                  (pad (find-context wm "term")))
             (is (eq pad (current-pad-of wm)) "~A: not current" description)
             (is (eq shown (pad-shown-flag-of wm)) "~A" description)
             (is (eq (and shown pad) (shown-pad wm)) "~A" description)
             (is (null (summoner-of wm)) "~A: a summoner" description))))

(test a-saved-pad-that-is-not-restored-comes-back-as-none-with-a-note
  (loop for id in '("zzzzzzz" "cxa" "cxp")
        do (multiple-value-bind (wm windows report)
               (restored-wm (pad-state :pad (pad-literal :id id)) '("a" "p" "q"))
             (declare (ignore windows))
             (is (null (current-pad-of wm)) "~A is the current pad" id)
             (is (null (pad-shown-flag-of wm)) "~A: a pad is shown" id)
             (is (equal '("river-a" "cxa") (keyboard-place (wm-seat wm) wm)) "~A" id)
             (let ((lines (restart-lines report)))
               (is (= 1 (length lines)) "~A: the report is ~S" id report)
               (is (search id (first lines)) "the note does not name ~A: ~S" id report)))))

(test a-restore-puts-the-keyboard-back-where-it-was
  ;; design § The keyboard, its table
  (loop for (description expected names . arguments)
          in `(("in the shown pad" ("river-p" "cxt") ("a" "p" "q"))
               ("in the pad, on the window that came back" ("river-q" "cxt") ("a" "q"))
               ("none of the pad's windows came back" ("river-a" "cxa") ("a"))
               ("only a tile came back, which a pad does not draw"
                ("river-a" "cxa") ("a" "t")
                :tiles ("t") :focus (("cxt" . "t") ("cxt" . "p") ("cxa" . "a")))
               ("the pad shown, the keyboard on the workspace"
                ("river-a" "cxa") ("a" "p" "q")
                :pad ,(pad-literal :id "cxt" :keyboard nil))
               ("the pad hidden" ("river-a" "cxa") ("a" "p" "q")
                :pad ,(pad-literal :id "cxt" :shown nil :keyboard nil))
               ("the pad hidden, its keyboard flag set" ("river-a" "cxa") ("a" "p" "q")
                :pad ,(pad-literal :id "cxt" :shown nil))
               ("on the workspace, which skips a window the shown pad holds"
                ("river-a" "cxa") ("a" "w")
                :pad ,(pad-literal :id "cxt" :keyboard nil)
                :base ("a" "w") :floats ("w") :focus (("cxa" . "w") ("cxa" . "a"))))
        do (let ((wm (restored-wm (apply #'pad-state arguments) names)))
             (is (equal expected (keyboard-place (wm-seat wm) wm)) "~A" description))))

(test a-restore-without-a-seat-shows-the-pad-and-restores-no-focus
  (with-restore (wm (a p q) calls :seats '()) (pad-state)
    (settled wm)
    (is (eq (find-context wm "term") (shown-pad wm)))
    (is (null (keyboard-focus (primary-seat wm) wm)))))

(test a-restart-keeps-the-keyboard-and-the-focus-order-apart
  ;; after a close the newest focus and the keyboard are in different cells:
  ;; each comes back as it was (DEC-296, REQ-054)
  (loop for (closed-in window) in '((:base "river-a") (:pad "river-p"))
        do (let* ((before (closed-window-wm closed-in))
                  (after (restarted before))
                  (place (keyboard-place (wm-seat before) before)))
             (is (equal window (first place)) "fixture: ~A: ~S" closed-in place)
             (is (equal place (keyboard-place (wm-seat after) after)) "~A" closed-in)
             (is (equal (focus-pairs before) (focus-pairs after))
                 "~A: the focus order changed" closed-in))))

(test hiding-a-restored-pad-returns-the-keyboard-to-the-workspace
  (let ((wm (restored-wm (pad-state) '("a" "p" "q"))))
    (is (equal "cxt" (second (keyboard-place (wm-seat wm) wm)))
        "fixture: the keyboard is not in the pad")
    (setf (pad-shown-p wm) nil)
    (is (equal '("river-a" "cxa") (keyboard-place (wm-seat wm) wm)))))

(test summon-pad-after-restore-focuses-the-pads-most-recent-saved-window
  ;; DEC-283: the primary seat's history in a pad survives the restore, so the
  ;; first SUMMON-PAD focuses P, not Q, which front-float would choose without
  ;; that history
  (with-manage-config
    (multiple-value-bind (wm windows)
        (restored-wm
         (saved-state-named
          (list (context-literal :id "cxa" :ordinal 1
                                 :tree (container-literal "ka2" '("a")))
                (context-literal :id "cxp" :role :pinned :ordinal 0
                                 :tree (container-literal "kp2" '()))
                (context-literal :id "cxt" :role :pad :name "term" :ordinal 0
                                 :floating (entries-named "p" "q")))
          (list "a" (list "p" :box '(1/4 1/4 1/2 1/2))
                     (list "q" :box '(1/4 1/4 1/2 1/2)))
          :focus '(("cxt" . "p") ("cxa" . "a")))
         '("a" "p" "q"))
      (destructuring-bind (a p q) windows
        (declare (ignore a))
        (let* ((pad (find-context wm "term"))
               (seat (first (wm-seats wm))))
          (is (eq :pad (context-role pad))
              "fixture: the restored pad is not a pad")
          (when (eq :pad (context-role pad))
            (is (floating-in-p wm pad p) "fixture: the pad does not float P")
            (is (floating-in-p wm pad q) "fixture: the pad does not float Q")
            (summon-pad pad seat wm)
            (multiple-value-bind (window cell) (keyboard-focus seat wm)
              (is (eq p window)
                  "the first summon did not focus the pad's most recent saved window")
              (is (eq (cell-of wm pad) cell)
                  "the first summon left the keyboard outside the pad"))))))))

(test a-restored-pad-treeing-a-tile-is-reported-naming-the-pad
  ;; DEC-257: an overlay draws no tiles, so a pad's tile is held hidden and the
  ;; restore's report says so, naming the pad
  (multiple-value-bind (wm windows report)
      (restored-wm
       (saved-state-named
        (list (context-literal :id "cxa" :ordinal 1
                               :tree (container-literal "ka2" '("a")))
              (context-literal :id "cxp" :role :pinned :ordinal 0
                               :tree (container-literal "kp2" '()))
              (context-literal :id "cxt" :role :pad :name "term" :ordinal 0
                               :tree (container-literal "kt2" '("w"))))
        '("a" "w"))
       '("a" "w"))
    (destructuring-bind (a w) windows
      (declare (ignore a w))
      (let ((pad (find-context wm "term")))
        (is (eq :pad (context-role pad)) "the pad is not a :pad context")
        (is (member pad (orrery.wm::wm-overlays wm) :test #'eq))
        (let ((lines (restart-lines report)))
          (is (some (lambda (line)
                      (and (search "term" line) (search "tile" line)))
                    lines)
              "no report line names the pad holding a tile: ~S" report))))))

(test the-base-s-focus-history-keeps-a-pinned-window-s-earlier-occurrence
  (with-manage-config
    ;; checkpoint 2 F-12: the saved history is restored whole, pins included, and
    ;; the base leaves out a window a higher tier holds. Unpinning brings the old
    ;; occurrence back where it was.
    (multiple-value-bind (wm windows)
        (restored-wm
         (saved-state-named
          (list (context-literal :id "cxa" :ordinal 1
                                 :tree (container-literal "ka2" '("a" "b" "p")))
                (context-literal :id "cxp" :role :pinned :ordinal 0
                                 :floating (entries-named "p")))
          (list "a" "b" (list "p" :box '(1/4 1/4 1/2 1/2)))
          :focus '(("cxa" . "b") ("cxp" . "p") ("cxa" . "p") ("cxa" . "a")))
         '("a" "b" "p"))
      (destructuring-bind (a b p) windows
        (declare (ignore a))
        (is (equal '(("cxa" . "river-b") ("cxp" . "river-p")
                     ("cxa" . "river-p") ("cxa" . "river-a"))
                   (focus-pairs wm))
            "the saved history is not restored whole")
        (is (eq b (primary-focus wm))
            "the keyboard is not on the first window the base draws")
        (is (null (command-warnings wm #'detach-window p (pinned-context wm)))
            "detaching the pin from the pinned context warned")
        (is (not (floating-in-p wm (pinned-context wm) p)) "the window is still pinned")
        (is (equal '(("cxa" . "river-b") ("cxa" . "river-p") ("cxa" . "river-a"))
                   (focus-pairs wm))
            "the base's earlier occurrence of the window did not regain its place")))))

;;; A pin through a whole save and restore

(test a-snapshot-lists-the-sequence-then-the-pinned-context-and-a-restore-gives-the-pin-back
  ;; the round trip: what the WM saves of a pin, the file says so, and a restore
  ;; of that file puts the pin back in the pinned context
  (with-manage-config
    (let* ((mint (alphabet-minter))
           (a (identified-window (funcall mint) :identifier "river-a"))
           (p (identified-window (funcall mint) :identifier "river-p"))
           (live (register-also
                  (make-pinned-wm :minter mint
                                  :tree (list 'share-h nil a)
                                  :focus (list a)
                                  :pinned (list (list p *float-box*))
                                  :pinned-focus (list p)
                                  :area '(0 0 100 100))
                  a))
           (pinned-id (context-id (pinned-context live))))
      (multiple-value-bind (saved notes problem) (round-trip (state-snapshot live))
        (is (not (null saved)) "the snapshot did not round-trip: ~A" problem)
        (is (null notes) "notes: ~S" notes)
        (when saved
          (let* ((contexts (saved-state-contexts saved))
                 (saved-pinned (car (last contexts))))
            (is (= (length (all-contexts live)) (length contexts))
                "the file does not hold the sequence then the overlay")
            (is (eq :sequence (saved-context-role (first contexts))))
            (is (eq :pinned (saved-context-role saved-pinned))
                "the pinned context is not saved with its role")
            (is (equal pinned-id (saved-context-id saved-pinned)))
            (is (= 0 (saved-context-ordinal saved-pinned))
                "the overlay's ordinal is not written as 0")
            (is (some (lambda (entry) (equal pinned-id (car entry)))
                      (saved-state-focus saved))
                "the snapshot's focus names no occurrence in the pinned context"))
          (multiple-value-bind (wm windows) (restored-wm saved '("a" "p"))
            (destructuring-bind (a p) windows
              (is (eq :pinned (context-role (pinned-context wm))))
              (is (floating-in-p wm (pinned-context wm) p)
                  "the restored file did not bring the pin back")
              (is (equal (list a)
                         (tree-windows (cell-tree (presented-cell wm))))))))))))

(test a-pinned-contexts-tile-is-reported-stays-hidden-and-move-window-brings-it-back-drawn
  (with-manage-config
    ;; a file whose pinned context trees a tile: the report names it, no tier
    ;; draws it, and MOVE-WINDOW from the pinned context into the current one
    ;; tiles it in the base (EX-5, EX-7)
    (multiple-value-bind (wm windows report) (restored-pinned-tile-wm)
      (destructuring-bind (a tile) windows
        (declare (ignore a))
        (let ((pinned (pinned-context wm))
              (home (current-context wm))
              (cell (pinned-cell wm)))
          (is (eq :pinned (context-role pinned)))
          (is (equal (list tile) (tree-windows (cell-tree cell)))
              "the saved tile is not in the pinned cell's tree")
          (is (not (member tile (orrery.wm:owned-windows wm cell)))
              "the tile in the pinned context is drawn")
          (is (some (lambda (line) (search (window-id tile) line))
                    (restart-lines report))
              "the report does not name the tile: ~S" report)
          (is (null (command-warnings wm #'move-window tile home pinned))
              "move-window refused the pinned context's tile")
          (is (equal (list home) (window-contexts wm tile))
              "the tile did not leave the pinned context alone")
          (is (member tile (tree-windows (cell-tree (presented-cell wm))))
              "the tile is not a tile of the base")
          (is (member tile (orrery.wm:owned-windows wm (presented-cell wm)))
              "the tile the base holds is not drawn")
          (is (null (tree-windows (cell-tree cell)))
              "the pinned cell still tiles it"))))))

;;; Minimised windows (SL-036 PHASE-08)

(defun minimised-group-state ()
  "A saved state of the workspace cxa: a beside a minimised share-v of b, c and
d, focused c, then b, then a."
  (saved-state-named
   (list (context-literal
          :id "cxa" :ordinal 1
          :tree (container-literal
                 "ka2" (list "a" (list (container-literal
                                        "kb2" '("b" "c" "d")
                                        :rule '("ORRERY.MODEL" "SHARE-V"))
                                       :marks '(:minimised :on))))))
   '("a" "b" "c" "d")
   :focus '(("cxa" . "c") ("cxa" . "b") ("cxa" . "a"))))

(defun restored-form (wm windows)
  "The tree of WM's current context as a literal, WINDOWS by their identifiers."
  (named-by-identifier windows (tree-form (cell-tree (presented-cell wm)))))

(test a-restored-container-keeps-its-mark-or-passes-it-to-its-last-child
  (loop for (names expected)
          in '((("a" "b" "c" "d")
                (share-h () "river-a" (:minimised (share-v () "river-b" "river-c" "river-d"))))
               (("a" "b" "c")
                (share-h () "river-a" (:minimised (share-v () "river-b" "river-c"))))
               (("a" "b") (share-h () "river-a" (:minimised "river-b"))))
        do (multiple-value-bind (wm windows) (restored-wm (minimised-group-state) names)
             (is (equal expected (restored-form wm windows))
                 "with ~S: ~S" names (restored-form wm windows)))))

(test a-saved-focus-on-a-minimised-window-falls-to-the-next-open-one
  (multiple-value-bind (wm windows)
      (restored-wm (minimised-group-state) '("a" "b" "c" "d"))
    (is (equal '(("cxa" . "river-c") ("cxa" . "river-b") ("cxa" . "river-a"))
               (focus-pairs wm))
        "the stored history is not the saved one")
    (is (eq (first windows) (primary-focus wm)) "the keyboard is not on the open window")
    (edit-marks (presented-cell wm)
                (child-item (second (container-children (cell-tree (presented-cell wm)))))
                (lambda (marks) (with-mark marks :minimised nil)))
    (is (eq (third windows) (primary-focus wm)) "the history lost the minimised windows")))

(test a-matched-window-is-sent-no-first-proposal
  ;; p came back to the hidden pad; q's saved entry is gone, so the window q
  ;; opened while no orrery ran, and is put in the same pad
  (with-restore (wm (a p q) calls)
      (pad-state :pad (pad-literal :id "cxt" :shown nil :keyboard nil) :floats '("p"))
    (settled wm)
    (let ((pad (cell-of wm "term")))
      (setf (orrery.wm::window-new-p q) nil)
      (add-floats pad (floats-in-box q))
      (is (equal (list p q) (cell-windows pad)) "fixture: p and q are not in the pad")
      (is-false (shown-pad wm) "fixture: the pad is shown")
      (is (equal (list (window-proxy q))
                 (first-proposals (arranged wm)))
          "the first proposals are not q's alone")
      (is (equal '() (first-proposals (arranged wm)))))))

(test a-matched-windows-early-request-is-dropped
  ;; what is minimised is the saved state's to say; n is new, and its request stands
  (with-restore (wm (a b c d n) calls)
      (minimised-group-state)
    (let ((matched (list a b c d)))
      (dolist (window (list* n matched)) (ask-minimise wm window))
      (settled wm)
      (is (equal '(share-h () "river-a" (:minimised (share-v () "river-b" "river-c" "river-d")))
                 (restored-form wm matched)))
      (adopt-windows wm)
      (is (same-set-p (list b c d n) (cell-suppressed-windows (presented-cell wm))))
      (is (notany #'orrery.wm::window-minimize-requested-p (list* n matched))))))

;;; A float that holds a container (SL-038)

(defun floating-container-state ()
  "A saved state of one context, cxa, that tiles a and floats b, c and d in a container."
  (saved-state-named
   (list (context-literal :id "cxa" :ordinal 1
                          :tree (container-literal "ka2" '("a"))
                          :floating (list (floating-literal
                                           (container-literal "kb2" '("b" "c" "d"))))))
   '("a" "b" "c" "d") :focus '(("cxa" . "c") ("cxa" . "a"))))

(defun floats-restored (&rest names)
  "The floats of the WM restored from FLOATING-CONTAINER-STATE when the windows NAMES came
back, each window by its identifier; then the first float's id, NIL for a window's."
  (multiple-value-bind (wm windows) (restored-wm (floating-container-state) names)
    (let* ((floating (cell-floating (presented-cell wm)))
           (item (and floating (child-item (first floating)))))
      (is (every (lambda (entry) (equalp (apply #'rect *float-box*) (child-box entry))) floating))
      (list (named-by-identifier windows (floating-list-form floating))
            (and (container-p item) (container-id item))))))

(test a-floating-container-comes-back-with-the-windows-that-do
  (destructuring-bind (b c d) (mapcar #'identifier-named '("b" "c" "d"))
    (is (equal `((((share-h () ,b ,c ,d))) "kb2") (floats-restored "a" "b" "c" "d")))
    (is (equal `((((share-h () ,b ,d))) "kb2") (floats-restored "a" "b" "d")))
    (is (equal `(((,c)) nil) (floats-restored "a" "c")) "one window is a plain float")
    (is (equal '(() nil) (floats-restored "a")))))

;;; Context attributes (SL-048)

(defun context-records (wm)
  "The extension record of each context of WM, as (id . record), the sequence
then the overlays."
  (mapcar (lambda (context)
            (cons (context-id context) (context-extension-record context)))
          (all-contexts wm)))

(test restored-contexts-keep-extension-attributes
  ;; every role keeps its id and record, also when a window did not come back
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1
                                       :attributes '(("role" . "one"))
                                       :tree (container-literal "ka2" '("a" "b")))
                      (context-literal :id "cxb" :ordinal 2
                                       :attributes '(("tags" "x" "y"))
                                       :tree (container-literal "kb2" '("c")))
                      (context-literal :id "cxp" :role :pinned :ordinal 0
                                       :attributes '(("role" . "pin"))
                                       :floating (entries-named "p"))
                      (context-literal :id "cxt" :role :pad :name "term"
                                       :ordinal 0
                                       :attributes '(("role" . "pad"))
                                       :floating (entries-named "w")))
                (list "a" "b" "c" (list "p" :box '(1/4 1/4 1/2 1/2))
                      (list "w" :box '(1/4 1/4 1/2 1/2))))))
    (let ((wm (restored-wm saved '("a" "c" "p"))))
      (is (equal '(("cxa" . (("role" . "one")))
                   ("cxb" . (("tags" "x" "y")))
                   ("cxp" . (("role" . "pin")))
                   ("cxt" . (("role" . "pad"))))
                 (sort (remove-if (lambda (entry)
                                    (not (member (car entry) '("cxa" "cxb" "cxp" "cxt")
                                                 :test #'string=)))
                                  (context-records wm))
                       #'string< :key #'car))
          "a restored context lost its id or record")
      (is (every (lambda (entry)
                   (or (null (cdr entry))
                       (member (car entry) '("cxa" "cxb" "cxp" "cxt") :test #'string=)))
                 (context-records wm))
          "a context the file did not hold has a record"))))

(test demoted-overlay-keeps-context-attributes
  ;; a tagged overlay of an unknown role, with nothing in it, joins the
  ;; sequence and stays, occupied by its record; an untagged one is blank
  (let ((saved (saved-state-named
                (list (context-literal :id "cxa" :ordinal 1
                                       :tree (container-literal "ka2" '("a")))
                      (context-literal :id "cxs" :role :scratch :ordinal 0
                                       :attributes '(("role" . "kept"))
                                       :tree (container-literal "ks2" '())))
                '("a"))))
    (is (equal '(("role" . "kept"))
               (cdr (assoc "cxs" (context-records (restored-wm saved '("a")))
                           :test #'string=)))
        "the demoted overlay lost its record or its place")
    (is (equal '(("role" . "kept"))
               (saved-context-attributes
                (second (first (multiple-value-list (partitioned-contexts (saved-state-contexts saved)))))))
        "the demotion dropped the record")))

(test empty-public-context-attribute-patch-after-canonical-restore
  ;; rejects: a restore that keeps a file's unsorted record, and an empty
  ;; public patch that stores a copy, changes the saved state or publishes a
  ;; context_changed
  (let* ((unsorted '(("c" . "4") ("a" . "1") ("b" "2" "3")))
         (canonical '(("a" . "1") ("b" "2" "3") ("c" . "4")))
         (saved (decode-body
                 (body-literal
                  :contexts (list (context-literal
                                   :id "cxa" :ordinal 1 :attributes unsorted
                                   :tree (container-literal "ka2" '())))
                  :windows '() :focus '())))
         (wm (restored-wm saved '()))
         (context (context-by-id wm "cxa"))
         (slot (context-extension-record context))
         (before (state-snapshot wm)))
    (is (equal canonical slot) "the restored record is not canonical: ~S" slot)
    (is (equal canonical
               (live-context-attributes
                (find "cxa" (snapshot-contexts before) :key #'live-context-id
                                                       :test #'equal)))
        "the facts are not canonical")
    (is (equal canonical (run-command wm #'context-attributes context)))
    (is (eq t (run-command wm #'set-context-attributes context nil))
        "an empty patch was not a success")
    (let ((after (state-snapshot wm)))
      (is (eq slot (context-extension-record context)) "the no-op stored a record")
      (is-true (snapshot-equal before after))
      (is-true (same-saved-state-p before after))
      (is (notany (lambda (event) (eq :context-changed (first event)))
                  (change-events before after))
          "the no-op published a context change"))))

(test the-keyboard-fact-names-the-current-context-first
  ;; DP-1, focused, holds "other", which is not first among the contexts; the window the
  ;; keyboard was sent to, which is not the one orrery wants, is in both.
  (multiple-value-bind (wm seat near far a b) (two-display-wm :contexts '((:name "other")))
    (declare (ignore near far b))
    (let ((other (find-context wm "other"))
          (window (identified-window "w" :identifier "w")))
      (register-also wm window)
      (tile-last (cell-of wm (current-context wm) "DP-2") window)
      (tile-last (cell-of wm other "DP-1") window)
      (setf (monitor-held-context (monitor-on wm "DP-1")) other
            (orrery.wm::seat-keyboard-window seat) window)
      (is (not (eq window (keyboard-focus seat wm))) "fixture: ~S wanted" a)
      (is (equal (context-id other)
                 (getf (snapshot-keyboard (state-snapshot wm)) :context))))))

(test embedded-focus-is-kept-through-a-save-and-a-restore
  "The embedded focus: the keyboard on a window an embed shows."
  (let* ((focus '(("cxh" . "y") ("cxa" . "x")))
         (wm (restored-wm (saved-embed-state :marks '() :focus focus) '("a" "x" "y"))))
    (with-manage-config
      (let ((again (restarted wm)))
        (is (equal (list (identifier-named "x") "cxa")
                   (keyboard-place (wm-seat again) again)))
        (is (= 3 (length (held-windows again (presented-cell again))))
            "and the embed shows its home")))))

(test an-embed-nested-in-a-container-is-restored-showing-its-home
  (let* ((state (saved-state-named
                 (list (context-literal
                        :id "cxa" :ordinal 1
                        :tree (container-literal
                               "ka2" (list "a" (list (container-literal
                                                      "kc3" (list (list (list :embed "cxh"))))))))
                       (context-literal :id "cxh" :ordinal 2 :name "home"
                                        :tree (container-literal "kb2" '("x" "y"))))
                 '("a" "x" "y")))
         (wm (restored-wm state '("a" "x" "y"))))
    (is (= 3 (length (held-windows wm (presented-cell wm)))))))

;;;; The file that names its monitors, restored: every monitor, cell, guest and
;;;; displacement comes back, and one display shows the focused monitor.

;;; A file of an older format, upgraded
;;; The checked-in files tree their pad's one window, which a pad does not draw, so the
;;; keyboard stays in the base. Each is also read with that window floating.

(defun restored-after-release (text identifiers)
  "The file TEXT restored as a start does it: read, its ids given to the minter, a held WM
of one display with the windows of IDENTIFIERS, released and run through one manage.
(values WM WINDOWS)."
  (multiple-value-bind (saved problem) (decode-restart-text text)
    (assert saved () "~A" problem)
    (with-manage-config
      (multiple-value-bind (wm windows)
          (restoring-wm saved identifiers
                        :identify #'identity :held-p t
                        :minter (restored-minter saved :generate (alphabet-minter)))
        (give-display wm)
        (post-all wm (releasing-item wm))
        (manage-recorded wm)
        (values wm windows)))))

(defun check-format-8 (wm windows pad-floats-p description)
  "Check WM, restored from the format 8 file or from what it saved, its WINDOWS a b f p."
  (destructuring-bind (a b f p) windows
    (check-pad-and-focus wm pad-floats-p description)
    (check-pad-window wm p pad-floats-p description)
    (is (equal '("wa" "wb" "wf" "wp") (mapcar #'window-id windows)) "~A: ids" description)
    (let ((mail (cell-of wm "mail")))
      (is (equal (list a b) (tree-windows (cell-tree mail))) "~A: the tiles" description)
      (is (equal (list f) (mapcar #'child-item (cell-floating mail)))
          "~A: the float" description))))

(defun check-upgraded (name identifiers check)
  "Restore the checked-in file NAME, save, read and restore again, with the pad's window as
the file has it and floating: CHECK each restore, a function of (wm windows pad-floats-p
description); the save has the header's new format and the second round changes nothing."
  (dolist (pad-floats-p '(nil t))
    (multiple-value-bind (wm windows)
        (restored-after-release (old-file name pad-floats-p) identifiers)
      (funcall check wm windows pad-floats-p "first")
      (let ((text (saved-text wm)))
        (is (eql 15 (with-input-from-string (stream text) (read-restart-header stream))))
        (multiple-value-bind (again windows-again)
            (restored-after-release text identifiers)
          (funcall check again windows-again pad-floats-p "second")
          (is (string= text (saved-text again)) "the second round differs"))))))

(test a-format-14-file-is-upgraded-and-comes-back-whole-through-a-save-and-a-second-read
  (check-upgraded "format-14" '("a" "f" "b" "p") #'check-format-14))

(test a-format-8-file-is-upgraded-and-comes-back-whole-through-a-save-and-a-second-read
  (check-upgraded "format-8" '("a" "b" "f" "p") #'check-format-8))

;;; A file of several monitors

(defun monitor-ids (wm)
  (mapcar #'monitor-id (wm-monitors wm)))

(test a-file-of-several-monitors-restored-with-one-display-keeps-everything
  (with-manage-config
    (let* ((original (restart-snapshot))
           (wm (restored-as-saved (saved-of original)))
           (body (monitors-body original)))
      (is (equal body (monitors-body (state-snapshot wm))) "the restore changed the state")
      (let ((window (identified-window "new" :adopted-p nil :identifier "new")))
        (give-display wm)
        (manage-recorded wm)
        (register-also wm window)
        (manage-recorded wm)
        (is (in-some-cell-p wm window) "the new window was not placed")
        (close-and-reap wm window)
        (manage-recorded wm))
      (let ((after (monitors-body (state-snapshot wm))))
        (is (equal (getf body :monitors) (getf after :monitors)))
        (is (equal (getf body :windows) (getf after :windows)))
        (loop for context in (getf body :contexts)
              for kept = (find (getf context :id) (getf after :contexts)
                               :key (lambda (each) (getf each :id)) :test #'equal)
              do (is (equal (getf context :cells) (getf kept :cells))
                     "the cells of ~A" (getf context :id)))))))

(defun pads-snapshot (&key (first '()) (second '()) (focus '((0 a "k7m2xpa"))))
  "Two monitors, DP-1 and DP-3, with a pad each: a in the workspace, p in DP-1's pad term and
q, on DP-3, in the pad notes. FIRST and SECOND override the two monitors' literals."
  (flet ((cells (near far)
           `((:monitor "k7m2xpa" :tree ,near) (:monitor "q4hd9tz" :tree ,far))))
    (snapshot-of
     :contexts (list (list :cells (cells '(share-h () a) '(share-h ())))
                     (list :role :pad :name "term" :ordinal 0 :id "ctxt"
                           :cells (cells '(share-h () p) '(share-h ())))
                     (list :role :pad :name "notes" :ordinal 0 :id "ctxn"
                           :cells (cells '(share-h ()) '(share-h () q))))
     :monitors (list (append first (list :id "k7m2xpa" :connector "DP-1"
                                         :pad (pad-literal :id "ctxt" :keyboard nil)))
                     (append second (list :id "q4hd9tz" :connector "DP-3"
                                          :pad (pad-literal :id "ctxn" :shown nil
                                                            :keyboard nil))))
     :focus focus)))

(test each-monitor-gets-its-own-pad-back-shown-or-not
  (let ((wm (restored-as-saved (saved-of (pads-snapshot)))))
    (is (equal '("k7m2xpa" "q4hd9tz") (monitor-ids wm)) "the monitors are the file's")
    (is (eq (find-context wm "term") (current-pad-of wm "DP-1")))
    (is (eq (find-context wm "notes") (current-pad-of wm "DP-3")))
    (is (eq t (pad-shown-flag-of wm "DP-1")))
    (is (null (pad-shown-flag-of wm "DP-3")))
    (is (null (summoner-of wm)))))

(test the-keyboard-goes-to-the-pad-of-the-monitor-that-will-be-focused
  ;; DP-1 was unplugged before the restart and DP-3 is its host
  (loop for (description expected keyboard other-keyboard)
          in '(("in the pad" ("q" "ctxn") t nil)
               ("not in it" ("a" "ctxa") nil nil)
               ("the pad of the hosted monitor says so" ("a" "ctxa") nil t))
        do (let* ((snapshot
                    (snapshot-of
                     :contexts '((:cells ((:monitor "k7m2xpa" :tree (share-h ()))
                                          (:monitor "q4hd9tz" :tree (share-h () a))))
                                 (:role :pad :name "term" :ordinal 0 :id "ctxt"
                                  :cells ((:monitor "k7m2xpa" :tree (share-h ()))
                                          (:monitor "q4hd9tz" :tree (share-h ()))))
                                 (:role :pad :name "notes" :ordinal 0 :id "ctxn"
                                  :cells ((:monitor "k7m2xpa" :tree (share-h ()))
                                          (:monitor "q4hd9tz" :tree (share-h ())
                                           :floating (q)))))
                     :monitors (list (list :id "k7m2xpa" :connector "DP-1" :host "q4hd9tz"
                                           :pad (pad-literal :id "ctxt"
                                                             :keyboard other-keyboard))
                                     (list :id "q4hd9tz" :connector "DP-3"
                                           :pad (pad-literal :id "ctxn" :keyboard keyboard)))
                     :focus '((2 q "q4hd9tz") (0 a "q4hd9tz"))))
                  (wm (restored-as-saved (saved-of snapshot))))
             (is (equal expected (keyboard-place (wm-seat wm) wm)) "~A" description))))

(test a-held-monitor-holds-its-context-again
  (let* ((snapshot (snapshot-of
                    :contexts '((:cells ((:monitor "k7m2xpa" :tree (share-h () a))
                                         (:monitor "q4hd9tz" :tree (share-h ()))))
                                (:cells ((:monitor "k7m2xpa" :tree (share-h ()))
                                         (:monitor "q4hd9tz" :tree (share-h () b)))))
                    :monitors '((:id "k7m2xpa" :connector "DP-1")
                                (:id "q4hd9tz" :connector "DP-3" :held "ctxb"))))
         (wm (restored-as-saved (saved-of snapshot))))
    (is (eq (context-by-id wm "ctxb") (monitor-held-context (monitor-on wm "DP-3"))))
    (is (null (monitor-held-context (monitor-on wm "DP-1"))))))

(test a-reference-that-leads-nowhere-costs-only-itself-and-the-pads-note-is-said-once
  (let* ((missing "zzzzzzz")
         (snapshot
           (snapshot-of
            :contexts `((:last-monitor ,missing
                         :cells ((:monitor "k7m2xpa"
                                  :tree ,(container 'share-h
                                                    :children (list (child 'a)
                                                                    (child (embed missing
                                                                                  "k7m2xpa"))))
                                  :guests ,(list (orrery.model::guest 'a (list missing))))
                                 (:monitor "q4hd9tz" :tree (share-h () b)))))
            :monitors `((:id "k7m2xpa" :connector "DP-1" :held ,missing
                         :pad ,(pad-literal :id missing))
                        (:id "q4hd9tz" :connector "DP-3"))
            :focus '((0 b "q4hd9tz") (0 a "k7m2xpa") (0 a "zzzzzzz")))))
    (multiple-value-bind (wm windows report) (restored-as-saved (saved-of snapshot))
      (destructuring-bind (a b) windows
        (is (equal (list a) (cell-windows (cell-of wm (context-by-id wm "ctxa") "DP-1"))))
        (is (equal (list b) (cell-windows (cell-of wm (context-by-id wm "ctxa") "DP-3"))))
        (is (null (tree-embeds (cell-tree (cell-of wm (context-by-id wm "ctxa") "DP-1"))))
            "the embed stayed")
        ;; as the release does next
        (let ((*wm* wm))
          (settle-monitors wm))
        (is (null (cell-guests (cell-of wm (context-by-id wm "ctxa") "DP-1"))) "the guest stayed")
        (is (null (monitor-held-context (monitor-on wm "DP-1"))))
        (is (null (current-pad-of wm "DP-1")))
        (is (null (orrery.wm::context-last-monitor (context-by-id wm "ctxa"))))
        (is (equal '(("ctxa" . "b") ("ctxa" . "a")) (focus-pairs wm)))
        (is (= 1 (length (restart-lines report))) "the report is ~S" report)))))

;; What leads nowhere in a file, by kind. The bodies are the monitors' ones: k7m2xpa on DP-1,
;; which has the windows of q4hd9tz on DP-3, for the context k3m9q2x.

(defun restored-body (body)
  "The WM restored from BODY, which names its monitors, once its displays have settled, and
what the restore reported, a list of lines."
  (multiple-value-bind (wm windows report) (restored-as-saved (decoded-state body))
    (declare (ignore windows))
    (let ((*wm* wm))
      (is-true (settle-monitors wm)))
    (values wm (restart-lines report))))

(defun blank-context-literal (id role &rest overrides)
  "A context of ID and ROLE that holds nothing."
  (flet ((empty (end)
           (split-tree-literal (format nil "~A~A" (subseq id 0 6) end))))
    (apply #'monitors-context-literal
           (append overrides
                   (list :id id :role role :ordinal 2 :last-monitor nil
                         :cells (list (cell-literal :tree (empty "p") :guests nil)
                                      (hosted-cell-literal :tree (empty "q") :displaced nil)))))))

(defun body-with-cell (cell &rest contexts)
  "A body whose default context has CELL for the first monitor, with CONTEXTS after it."
  (monitors-body-literal
   :contexts (cons (monitors-context-literal :cells (list cell (hosted-cell-literal)))
                   contexts)))

(test a-hold-is-restored-when-its-context-is-in-the-sequence
  (loop for (what held expected . contexts)
          in (list
              (list "a context of the sequence" "k3m9q2x" "k3m9q2x")
              (list "a context not in the file" "b8r5y3z" nil)
              (list "a pad" "b8r5y3z" nil (blank-context-literal "b8r5y3z" :pad :name "term"))
              (list "the pin" "b8r5y3z" nil (blank-context-literal "b8r5y3z" :pinned))
              (list "a second pin, which is put in the sequence" "c8r5y3z" "c8r5y3z"
                    (blank-context-literal "b8r5y3z" :pinned)
                    (blank-context-literal "c8r5y3z" :pinned :ordinal 3)))
        do (let* ((wm (restored-body
                       (monitors-body-literal
                        :monitors (list (monitor-literal :held held) (hosted-monitor-literal))
                        :contexts (cons (monitors-context-literal) contexts))))
                  (holds (monitor-held-context (monitor-by-id wm "k7m2xpa"))))
             (is (equal expected (and holds (context-id holds))) "~A" what))))

(test a-current-pad-that-is-no-pad-of-the-file-is-dropped-with-its-note
  (loop for (id kept-p) in '(("b8r5y3z" t) ("k3m9q2x" nil))
        do (multiple-value-bind (wm lines)
               (restored-body
                (monitors-body-literal
                 :monitors (list (monitor-literal :pad (pad-literal :id id))
                                 (hosted-monitor-literal))
                 :contexts (list (monitors-context-literal)
                                 (blank-context-literal "b8r5y3z" :pad :name "term"))))
             (let* ((monitor (monitor-by-id wm "k7m2xpa"))
                    (pad (orrery.wm::monitor-current-pad monitor)))
               (is (equal (and kept-p id) (and pad (context-id pad))))
               (is (eq kept-p (monitor-pad-shown-p monitor)))
               (is (= (if kept-p 0 1) (count-if (lambda (line) (search id line)) lines))
                   "~S" lines)))))

(test a-last-monitor-is-restored-when-the-file-has-it
  (loop for (id expected) in '(("q4hd9tz" "q4hd9tz") ("b8r5y3z" nil))
        do (let* ((wm (restored-body (monitors-body-literal
                                      :contexts (list (monitors-context-literal
                                                       :last-monitor id)))))
                  (last (orrery.wm::context-last-monitor (context-by-id wm "k3m9q2x"))))
             (is (equal expected (and last (monitor-id last)))))))

(test an-embed-is-restored-when-its-home-is-in-the-file-and-not-its-own-context
  ;; in the cell of the first display, below its root, and owed to the second, whose layout
  ;; has it too
  (loop for (what embed kept-p)
          in '(("a home in the file" (:embed "b8r5y3z" "q4hd9tz") t)
               ("no such context" (:embed "c8r5y3z" "q4hd9tz") nil)
               ("its own context" (:embed "k3m9q2x" "q4hd9tz") nil)
               ("no such monitor" (:embed "b8r5y3z" "c8r5y3z") nil)
               ("no monitor id, and no monitor m" (:embed "b8r5y3z") nil))
        do (let ((wm (restored-body
                      (monitors-body-literal
                       :contexts (list (monitors-context-literal
                                        :cells (list (cell-literal
                                                      :tree (split-tree-literal
                                                             "p7w4n8d"
                                                             (saved-child-literal "a3")
                                                             (saved-child-literal
                                                              (split-tree-literal
                                                               "h5t2v6c"
                                                               (saved-child-literal "a1")
                                                               (saved-child-literal embed))))
                                                      :guests (list (list (list* :embed
                                                                                 (second embed)
                                                                                 (or (cddr embed)
                                                                                     '("m")))
                                                                          "q4hd9tz")))
                                                     (hosted-cell-literal
                                                      :displaced (displaced-literal
                                                                  :tree (split-tree-literal
                                                                         "m2k7j4g"
                                                                         (saved-child-literal
                                                                          embed))))))
                                       (blank-context-literal "b8r5y3z" :sequence))))))
             (flet ((embeds ()
                      (loop for connector in '("DP-1" "DP-3")
                            for cell = (cell-of wm (context-by-id wm "k3m9q2x") connector)
                            collect (length (tree-embeds (cell-tree cell)))))
                    (windows ()
                      (length (cell-windows (cell-of wm (context-by-id wm "k3m9q2x") "DP-1")))))
               (is (equal (if kept-p '(1 0) '(0 0)) (embeds)) "~A, while away: ~S" what (embeds))
               (is (= 2 (windows)) "~A" what)
               (plug wm "DP-1")
               (plug wm "DP-3")
               (is (equal (if kept-p '(0 1) '(0 0)) (embeds)) "~A, back: ~S" what (embeds))
               (is (= 2 (windows)) "~A" what)))))

(test an-embed-that-leads-nowhere-costs-the-layout-nothing-else
  ;; as if the file had said its window is gone
  (flet ((layout (item)
           (let ((master (saved-tree-literal
                          :id "h5t2v6c" :params '(:master-stack (:ratio 3/5))
                          :children (list (saved-child-literal item :weight 3 :width 1/4)
                                          (saved-child-literal "a1")
                                          (saved-child-literal "a2")))))
             (layout-on
              (restored-body
               (body-with-cell
                (cell-literal
                 :guests nil
                 :tree (saved-tree-literal
                        :rule '("ORRERY.MODEL" "SHARE-H") :params '(:share-h (:gap 2))
                        :children (list (saved-child-literal master :weight 2 :width 1/2
                                                                    :marks '(:minimised :on))
                                        (saved-child-literal "a3"))))))
              "DP-1"))))
    (is (equal (layout :gone) (layout '(:embed "c8r5y3z" "q4hd9tz"))))))

(test a-guest-is-restored-when-its-cell-holds-it-and-a-display-of-the-file-is-owed-it
  (flet ((guests (&rest guests)
           (let ((wm (restored-body
                      (body-with-cell
                       (cell-literal :tree (split-tree-literal
                                            "p7w4n8d" (saved-child-literal "a1")
                                            (saved-child-literal '(:embed "b8r5y3z" "q4hd9tz")))
                                     :floating (list (floating-literal "a2"))
                                     :guests guests)
                       (blank-context-literal "b8r5y3z" :sequence)))))
             (loop for guest in (cell-guests (cell-of wm (context-by-id wm "k3m9q2x") "DP-1"))
                   for leaf = (guest-leaf guest)
                   collect (cons (if (embed-p leaf) :embed (window-identifier leaf))
                                 (guest-owed-to guest))))))
    (loop for (what guest expected)
            in '(("an unknown monitor goes" ("a1" "b8r5y3z" "q4hd9tz") ("a1" "q4hd9tz"))
                 ("the cell's own stays beside another" ("a1" "q4hd9tz" "k7m2xpa")
                  ("a1" "q4hd9tz" "k7m2xpa"))
                 ("only the cell's own is left" ("a1" "k7m2xpa" "b8r5y3z") nil)
                 ("none is left" ("a1" "b8r5y3z") nil)
                 ("the cell does not hold it" ("a3" "q4hd9tz") nil)
                 ("a float is held" ("a2" "q4hd9tz") ("a2" "q4hd9tz"))
                 ("an embed by both ids" ((:embed "b8r5y3z" "q4hd9tz") "q4hd9tz")
                  (:embed "q4hd9tz"))
                 ("another monitor's cell" ((:embed "b8r5y3z" "k7m2xpa") "q4hd9tz") nil)
                 ("another context" ((:embed "c8r5y3z" "q4hd9tz") "q4hd9tz") nil))
          do (is (equal (and expected (list expected)) (guests guest))
                 "~A: ~S" what (guests guest)))))

(test an-embed-with-no-monitor-id-is-a-guest-as-one-of-the-constant-monitor
  (flet ((cells (own away)
           (list own (apply #'hosted-cell-literal :monitor "m" away))))
    (let* ((embed (saved-child-literal '(:embed "b8r5y3z")))
           (wm (restored-body
                (monitors-body-literal
                 :monitors (list (monitor-literal) (hosted-monitor-literal :id "m"))
                 :contexts (list (monitors-context-literal
                                  :last-monitor nil
                                  :cells (cells (cell-literal
                                                 :tree (split-tree-literal "p7w4n8d" embed)
                                                 :guests '(((:embed "b8r5y3z" "m") "m")))
                                                (list :displaced (displaced-literal
                                                                  :tree (split-tree-literal
                                                                         "m2k7j4g" embed)))))
                                 (blank-context-literal
                                  "b8r5y3z" :sequence
                                  :cells (cells (cell-literal :tree (split-tree-literal "j4k5n6p")
                                                              :guests nil)
                                                (list :tree (split-tree-literal "j4k5n6q")
                                                      :displaced nil))))
                 :focus nil)))
           (guests (cell-guests (cell-of wm (context-by-id wm "k3m9q2x") "DP-1"))))
      (is (equal '(("m")) (mapcar #'guest-owed-to guests)))
      (is (embed-p (guest-leaf (first guests)))))))

(test a-file-with-no-pin-or-sequence-context-gets-cells-for-every-monitor-of-the-file
  (let* ((snapshot (snapshot-of
                    :contexts '((:role :pad :name "term" :ordinal 0 :id "ctxt"
                                 :cells ((:monitor "k7m2xpa" :tree (share-h () p))
                                         (:monitor "q4hd9tz" :tree (share-h ())))))
                    :monitors '((:id "k7m2xpa") (:id "q4hd9tz"))))
         (wm (restored-as-saved (saved-of snapshot))))
    (is (equal '("k7m2xpa" "q4hd9tz") (monitor-ids wm)))
    (dolist (context (all-contexts wm))
      (is (equal (wm-monitors wm) (mapcar #'car (orrery.wm::context-cells context)))
          "~A" (context-id context)))
    (is (= 3 (length (all-contexts wm))) "a blank context, the pin and the pad")
    (is (= (length (wm-cells wm))
           (length (remove-duplicates (mapcar (lambda (cell)
                                                (container-id (cell-tree cell)))
                                              (wm-cells wm))
                                      :test #'equal))))))

(test a-cell-is-found-by-its-monitors-id-and-not-by-its-place
  (let* ((snapshot (snapshot-of
                    :contexts '((:cells ((:monitor "q4hd9tz" :tree (share-h () b))
                                         (:monitor "k7m2xpa" :tree (share-h () a)))))
                    :monitors '((:id "k7m2xpa" :connector "DP-1")
                                (:id "q4hd9tz" :connector "DP-3")))))
    (multiple-value-bind (wm windows) (restored-as-saved (saved-of snapshot))
      (destructuring-bind (b a) windows
        (is (equal (list a) (cell-windows (cell-of wm (context-by-id wm "ctxa") "DP-1"))))
        (is (equal (list b) (cell-windows (cell-of wm (context-by-id wm "ctxa") "DP-3"))))))))

(defun emptied-cell-snapshot ()
  "DP-3 away: its cell's windows are on DP-1 as guests and in its displacement, which has a
container of a rule that will not resolve, a float, and a float of a container."
  (let ((mint (alphabet-minter)))
    (snapshot-of
     :contexts `((:cells ((:monitor "k7m2xpa" :tree (share-h () a b c)
                           :guests ,(list (orrery.model::guest 'b '("q4hd9tz"))
                                          (orrery.model::guest 'c '("q4hd9tz"))))
                          (:monitor "q4hd9tz" :tree (share-h ())
                           :displacement
                           ,(orrery.model::displacement
                             (stamp-ids
                              (container
                               'share-h
                               :children (list (child 'c)
                                               (child (container
                                                       'no-such-rule
                                                       :children (list (child 'd)
                                                                       (child 'e))))))
                              mint)
                             (list (child 'f 1 nil nil (apply #'rect *float-box*))
                                   (child (stamp-ids (tree-of '(share-h () g h)) mint)
                                          1 nil nil (apply #'rect *float-box*))))))))
     :monitors '((:id "k7m2xpa" :connector "DP-1")
                 (:id "q4hd9tz" :connector "DP-3" :host "k7m2xpa"))
     :windows '((d) (e) (f) (g) (h)))))

(test a-displacement-and-guests-lose-what-did-not-come-back-and-save-again
  (let ((saved (saved-of (emptied-cell-snapshot))))
    (with-restore (wm (a b d f) calls :identify #'identity
                                      :minter (restored-minter saved :generate (alphabet-minter)))
        saved
      (declare (ignorable b))
      (let* ((report (nth-value 1 (settled wm)))
             (near (cell-of wm (context-by-id wm "ctxa") "DP-1"))
             (displaced (cell-displacement (cell-of wm (context-by-id wm "ctxa") "DP-3"))))
        (is (equal (list a b) (cell-windows near)))
        (is (equal (list b) (mapcar #'orrery.model::guest-leaf (cell-guests near)))
            "the guest whose window is gone stayed")
        (is (not (null displaced)) "no displacement")
        (when displaced
          (is (equal (list d) (tree-windows (orrery.model::displacement-tree displaced))))
          (is (every (lambda (child) (not (container-p (child-item child))))
                     (container-children (orrery.model::displacement-tree displaced)))
              "the tree was not normalised")
          (is (equal (list f) (mapcar #'child-item
                                      (orrery.model::displacement-floating displaced)))
              "the float of no window stayed"))
        (is (search "no-such-rule" report :test #'char-equal)
            "the rule that did not resolve is not reported: ~S" report)
        (let* ((text (saved-text wm))
               (again (restored-as-saved (decode-restart-text text))))
          (is (string= text (saved-text again)) "a second restart gives another state"))))))

(test a-focus-entry-for-a-window-an-embed-shows-is-kept-through-another-monitors-cell
  (let* ((snapshot
           (snapshot-of
            :contexts `((:cells ((:monitor "k7m2xpa"
                                  :tree ,(container 'share-h
                                                    :children (list (child 'a)
                                                                    (child (embed "ctxb"
                                                                                  "q4hd9tz")))))
                                 (:monitor "q4hd9tz" :tree (share-h ()))))
                        (:cells ((:monitor "k7m2xpa" :tree (share-h ()))
                                 (:monitor "q4hd9tz" :tree (share-h () x)))))
            :monitors '((:id "k7m2xpa" :connector "DP-1") (:id "q4hd9tz" :connector "DP-3"))
            :focus '((0 x "k7m2xpa") (0 a "k7m2xpa"))))
         (wm (restored-as-saved (saved-of snapshot))))
    (is (equal '(("ctxa" . "x") ("ctxa" . "a")) (focus-pairs wm)))
    (is (equal '("x" "ctxa") (keyboard-place (wm-seat wm) wm)))))

(test a-restored-minter-never-gives-the-id-of-a-displacement-or-of-a-monitor
  (let* ((saved (saved-of (restart-snapshot)))
         (taken (saved-state-ids saved))
         (mint (alphabet-minter))
         (offered (copy-list taken))
         (minter (restored-minter saved :generate (lambda () (or (pop offered) (funcall mint))))))
    (with-restore (wm () calls :minter minter) saved
      (settled wm)
      (is (equal '("k7m2xpa" "q4hd9tz") (monitor-ids wm)))
      (is (not (member (monitor-id (add-monitor wm)) taken :test #'equal))))))

(test a-restored-cells-camera-follows-the-window-used-last-there
  (let* ((strip '(run-h (:width 1)))
         (snapshot
           (snapshot-of
            :contexts `((:cells ((:monitor "k7m2xpa" :tree (,@strip a b))
                                 (:monitor "q4hd9tz" :tree (,@strip c d)))))
            :monitors '((:id "k7m2xpa" :connector "DP-1") (:id "q4hd9tz" :connector "DP-3"))
            :focus '((0 b "k7m2xpa") (0 a "k7m2xpa") (0 d "q4hd9tz") (0 c "q4hd9tz")))))
    (with-zero-style
      (let ((wm (restored-as-saved (saved-of snapshot))))
        (loop for (connector x width) in '(("DP-1" 0 1000) ("DP-3" 1000 500))
              do (set-up-monitor wm connector :monitor (monitor-on wm connector)
                                              :area (list x 0 width 500)))
        (flet ((slide (connector)
                 (camera-slide (cell-camera (cell-of wm (context-by-id wm "ctxa") connector)))))
          (is (equal '(0 0) (list (slide "DP-1") (slide "DP-3"))) "the file holds no camera")
          (arranged wm)
          (is (equal "b" (first (keyboard-place (wm-seat wm) wm))) "fixture: the keyboard")
          (is (= 1000 (slide "DP-1")) "not on b")
          (is (= 500 (slide "DP-3")) "not on d, which has no keyboard"))))))

(test a-restored-fullscreen-window-of-the-focused-monitor-of-two-is-told-of-the-one-display
  (with-zero-style
    (multiple-value-bind (wm windows) (restored-as-saved (saved-of (restart-snapshot)))
      (let ((a (find "a" windows :key #'window-identifier :test #'equal))
            (output (give-display wm)))
        (setf (monitor-output (focused-monitor wm)) output)
        (is (= 2 (length (wm-monitors wm))))
        (is (subsetp (fullscreen-start a (output-proxy output)) (zoom-calls (arranged wm))
                     :test #'equal)
            "the proxy")
        (is (equalp (rect 0 0 1000 500)
                    (placement-rect (plan-placement (on-screen-plan wm) a)))
            "the whole rect")))))

(test a-contexts-last-monitor-is-published-and-saved-and-is-no-event
  (multiple-value-bind (wm) (two-display-wm)
    (let ((before (state-snapshot wm)))
      (last-used-on wm (current-context wm) "DP-2")
      (let ((after (state-snapshot wm)))
        (is (equal (monitor-id (monitor-on wm "DP-2"))
                   (context-facts-last-monitor (first (snapshot-contexts after)))))
        (is-false (snapshot-equal before after) "not published")
        (is-false (same-saved-state-p before after) "not saved")
        (is (null (change-events before after)) "an event of the feed")))))

(test the-line-of-an-overlay-names-the-tiles-of-its-cells-on-every-monitor
  (let* ((snapshot (snapshot-of
                    :contexts '((:cells ((:monitor "k7m2xpa" :tree (share-h () a))
                                         (:monitor "q4hd9tz" :tree (share-h ()))))
                                (:role :pinned :ordinal 0 :id "ctxp"
                                 :cells ((:monitor "k7m2xpa" :tree (share-h () b))
                                         (:monitor "q4hd9tz" :tree (share-h () c)))))
                    :monitors '((:id "k7m2xpa") (:id "q4hd9tz")))))
    (let ((lines (restart-lines (nth-value 2 (restored-as-saved (saved-of snapshot))))))
      (is (= 1 (length lines)) "~S" lines)
      (is (and (search "2 tiles" (first lines))
               (search "(wb)" (first lines))
               (search "(wc)" (first lines)))
          "~S" lines))))

(test an-entry-in-the-cell-of-the-monitor-without-the-focus-is-saved-under-its-id
  (let* ((snapshot (snapshot-of
                    :contexts '((:cells ((:monitor "k7m2xpa" :tree (share-h () a))
                                         (:monitor "q4hd9tz" :tree (share-h () c)))))
                    :monitors '((:id "k7m2xpa" :connector "DP-1")
                                (:id "q4hd9tz" :connector "DP-3"))
                    :focus '((0 c "q4hd9tz") (0 a "k7m2xpa"))))
         (wm (restored-as-saved (saved-of snapshot))))
    (is (equal "k7m2xpa" (monitor-id (focused-monitor wm))) "fixture: the focus")
    (is (equal '("q4hd9tz" "k7m2xpa")
               (mapcar #'second (snapshot-focus (state-snapshot wm)))))
    (let* ((again (restored-as-saved (decode-restart-text (saved-text wm))))
           (context (context-by-id again "ctxa")))
      (is (equal (list (cell-of again context "DP-3") (cell-of again context "DP-1"))
                 (mapcar #'occurrence-cell
                         (seat-stored-history (primary-seat again))))))))

(test a-focus-entry-for-a-window-an-embeds-home-holds-on-another-monitor-is-dropped
  (let* ((snapshot
           (snapshot-of
            :contexts `((:cells ((:monitor "k7m2xpa"
                                  :tree ,(container 'share-h
                                                    :children (list (child 'a)
                                                                    (child (embed "ctxb"
                                                                                  "q4hd9tz")))))
                                 (:monitor "q4hd9tz" :tree (share-h ()))))
                        (:cells ((:monitor "k7m2xpa" :tree (share-h () x))
                                 (:monitor "q4hd9tz" :tree (share-h ())))))
            :monitors '((:id "k7m2xpa" :connector "DP-1") (:id "q4hd9tz" :connector "DP-3"))
            :focus '((0 x "k7m2xpa") (0 a "k7m2xpa"))))
         (wm (restored-as-saved (saved-of snapshot))))
    (is (equal '(("ctxa" . "a")) (focus-pairs wm)))))

(test a-floating-containers-rule-that-does-not-resolve-is-reported
  (let ((saved (saved-of (snapshot-of
                          :contexts '((:floating (((no-such-rule () a b) 1 nil
                                                   (1/4 1/4 1/2 1/2)))))))))
    (with-restore (wm (a b) calls :identify #'identity
                                  :minter (restored-minter saved :generate (alphabet-minter)))
        saved
      (declare (ignorable a b))
      (let ((report (nth-value 1 (settled wm))))
        (is (search "no-such-rule" report :test #'char-equal) "not reported: ~S" report)))))
