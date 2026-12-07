(in-package #:orrery/tests)

;;;; The manage sequence's drain and its guards, on a WM without river: an item
;;;; that unwinds loses only itself, and the one request a stranded queue is
;;;; owed is sent only where nothing orrery sends can follow it wrongly.

(def-suite* restore :in :unit)

(defun escaped (thunk)
  "Call THUNK; return the serious condition that escaped it, or NIL. A condition
that is not an ERROR would otherwise reach the debugger, which the suite's
non-interactive run turns into an abort."
  (handler-case (progn (funcall thunk) nil)
    (serious-condition (condition) condition)))

(defun manage-recorded (wm &key (functions *manage-requests*) results signals
                             (around #'funcall)
                             (error-output (make-string-output-stream)))
  "The requests one MANAGE of WM sends, oldest first, as MANAGE-SENT records them
\(an escaping error last, as (:error text)), for FUNCTIONS with RESULTS, and
whether stack exhaustion unwound MANAGE, as two values. SIGNALS makes requests
fail, as for REQUESTS-SENT. Stack exhaustion unwinds MANAGE, as SKIP-EVENT does,
and is not recorded as a request; any other serious condition that escapes fails
the test. AROUND is called with the thunk that runs MANAGE. *ERROR-OUTPUT* is
ERROR-OUTPUT, a string stream, and the root keymap a test's."
  (let ((*cursor-theme* (theme-manage-runs-with wm))
        (*error-output* error-output)
        (unwound-p nil)
        (sent '()))
    (with-test-root ((test-keymap))
      (let ((stray (escaped
                    (lambda ()
                      (setf sent
                            (requests-sent
                             functions
                             (lambda ()
                               (funcall around
                                        (lambda ()
                                          (handler-case (manage wm)
                                            (storage-condition ()
                                              (setf unwound-p t))))))
                             :results results :signals signals))))))
        (when stray
          (fail "a serious condition escaped MANAGE: ~S" stray))))
    (values sent unwound-p)))

(defun manage-reported (wm &rest keys)
  "As MANAGE-RECORDED with KEYS, with what MANAGE wrote on *ERROR-OUTPUT* as a
second value: (values SENT REPORT UNWOUND-P)."
  (let ((error-output (make-string-output-stream)))
    (multiple-value-bind (sent unwound-p)
        (apply #'manage-recorded wm :error-output error-output keys)
      (values sent (get-output-stream-string error-output) unwound-p))))

(defun replacing-step (symbol function)
  "An AROUND for MANAGE-RECORDED that runs MANAGE with the global function SYMBOL,
a step of MANAGE, replaced by FUNCTION."
  (lambda (thunk)
    (call-with-definitions (list (cons symbol function)) thunk)))

(defun signalling-warnings (thunk)
  "Call THUNK with an outer handler that signals an error for every warning: an
AROUND for MANAGE-RECORDED."
  (handler-bind ((warning (lambda (warning)
                            (declare (ignore warning))
                            (error "the outer handler signals"))))
    (funcall thunk)))

(defun around-all (&rest arounds)
  "An AROUND that runs the thunk inside each of AROUNDS, the first outermost."
  (lambda (thunk)
    (funcall (reduce (lambda (around inner)
                       (lambda () (funcall around inner)))
                     arounds :from-end t :initial-value thunk))))

(defun post-all (wm &rest items)
  "Post each of ITEMS to WM's mailbox, in order."
  (dolist (item items)
    (post (wm-mailbox wm) item)))

(defun exhausting-item (record name)
  "An item that calls RECORD with NAME, then exhausts the control stack."
  (lambda ()
    (funcall record name)
    (recurse-forever 0)))

(test an-item-after-one-that-unwinds-still-runs
  (let* ((wm (make-test-wm))
         (ran '())
         (record (lambda (name) (push name ran))))
    (post-all wm
              (noting-item :one record)
              (exhausting-item record :two)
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
              (exhausting-item record :one)
              (noting-item :two record)
              (noting-item :three record))
    (is (null (manage-recorded wm)) "a sequence after the stop sent a request")
    (is (equal '(:one) ran))
    (is (= 2 (length (queued-items (wm-mailbox wm)))))))

(test an-unwind-that-leaves-nothing-queued-requests-nothing
  (let ((wm (make-test-wm))
        (ran '()))
    (post-all wm (exhausting-item (lambda (name) (push name ran)) :only))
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
    (let ((sent (manage-recorded wm :around (lambda (thunk)
                                              (handler-bind ((warning #'muffle-warning))
                                                (funcall thunk))))))
      (is (equal '(:one) ran))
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

(test a-report-that-escapes-still-requests
  (let* ((wm (make-test-wm))
         (ran '())
         (record (lambda (name) (push name ran))))
    (post-all wm
              (lambda () (error "an item fails"))
              (noting-item :two record)
              (noting-item :three record))
    (let ((sent (manage-recorded wm :around #'signalling-warnings)))
      (is (= 1 (length (calls-named :manage-dirty sent))) "~S" (kinds sent))
      (is (= 1 (length (calls-named :error sent))) "the report did not escape: ~S" sent))
    (is (null ran))
    (is (= 2 (length (queued-items (wm-mailbox wm)))))))

;;; The guards: nothing escapes, and nothing printed is arbitrary code's text.

(define-condition secretive (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (write-string "SECRET-TEXT" stream)))
  (:documentation "A condition whose report text is distinctive."))

(define-condition runaway-report (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition stream))
             (recurse-forever 0)))
  (:documentation "A condition whose report exhausts the control stack."))

(define-condition failing-report (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition stream))
             (error "the report fails")))
  (:documentation "A condition whose report signals."))

(defun guard-report (what condition &key (around #'funcall))
  "The text REPORT-GUARDED writes for WHAT and CONDITION, AROUND (called with the
thunk) wrapping it, and the serious condition that escaped it, or NIL, as two
values."
  (let* ((stream (make-string-output-stream))
         (escape (escaped (lambda ()
                            (let ((*error-output* stream))
                              (funcall around
                                       (lambda () (report-guarded what condition))))))))
    (values (get-output-stream-string stream) escape)))

(test report-guarded-names-what-and-type-never-the-text
  (multiple-value-bind (text escape) (guard-report "a distinctive step" (make-condition 'secretive))
    (is (null escape))
    (is (search "a distinctive step" text))
    (is (search "SECRETIVE" text))
    (is (not (search "SECRET-TEXT" text)) "the condition's text was written: ~S" text)))

(test report-guarded-survives-a-report-that-signals-or-recurses
  (dolist (type '(failing-report runaway-report))
    (multiple-value-bind (text escape) (guard-report "a step" (make-condition type))
      (is (null escape) "~S: ~S escaped" type escape)
      (is (search "a step" text))
      (is (search (symbol-name type) text)))))

(test report-guarded-does-not-warn
  (let ((warned '()))
    (multiple-value-bind (text escape)
        (guard-report "a step" (make-condition 'secretive)
                      :around (lambda (thunk)
                                (handler-bind ((warning (lambda (warning)
                                                          (push warning warned)
                                                          (error "the outer handler signals"))))
                                  (funcall thunk))))
      (is (null escape) "an outer warning handler stopped the report: ~S" escape)
      (is (null warned))
      (is (search "SECRETIVE" text)))))

(test report-guarded-survives-a-stream-that-fails
  (let ((escape (escaped (lambda ()
                           (let ((*error-output* (make-instance 'exhausted-stream)))
                             (report-guarded "a step" (make-condition 'secretive)))))))
    (is (null escape) "~S escaped" escape)))

(test call-guarded-contains-a-serious-condition-that-is-not-an-error
  (let ((*error-output* (make-string-output-stream)))
    (let ((escape (escaped (lambda ()
                             (call-guarded "a step"
                                           (lambda () (error 'storage-condition)))))))
      (is (null escape) "~S escaped" escape))
    (let ((text (get-output-stream-string *error-output*)))
      (is (search "a step" text))
      (is (search "STORAGE-CONDITION" text)))))

(test call-guarded-returns-what-the-function-returns
  (is (equal '(1 2) (multiple-value-list
                     (call-guarded "a step" (lambda () (values 1 2)))))))

;;;; The publish point: every manage sequence, however it ends, hands the
;;;; subscribers the state it leaves, and nothing while a restore is unsettled.

(defun snapshot-window (mint name)
  "An adopted window whose id MINT mints and whose river identifier is derived
from NAME, a string: one a snapshot keeps."
  (identified-window (funcall mint) :identifier (format nil "river-~A" name)))

(defun saved-wm (&key subscribers (contexts '((:name "other"))) held-p pending-restore
                   (seats (list (make-seat :seat))))
  "A WM with the windows A and B tiled in its current context, B focused last, and
CONTEXTS as for MAKE-TEST-WM. Its subscribers are SUBSCRIBERS, then a recorder:
\(values WM A B CALLS), CALLS a function that returns the recorder's calls (see
PUBLISH-RECORDER). Both windows are registered and carry river identifiers; the
ids and the WM's contexts come from one minter, so every id is a valid one."
  (let* ((mint (alphabet-minter))
         (a (snapshot-window mint "a"))
         (b (snapshot-window mint "b")))
    (multiple-value-bind (recorder calls) (publish-recorder)
      (let ((wm (make-test-wm :minter mint :tree (list 'share-h nil a b)
                              :focus (and seats (list a b)) :seats seats
                              :contexts contexts
                              :subscribers (append subscribers (list recorder))
                              :held-p held-p :pending-restore pending-restore)))
        (register-windows wm a b)
        (values wm a b calls)))))

(defmacro with-saved-wm ((wm a b calls &rest saved-wm-keys) &body body)
  "Run BODY with WM, A, B and CALLS bound to the values of SAVED-WM with
SAVED-WM-KEYS, under the configuration a manage sequence reads."
  `(with-manage-config
     (multiple-value-bind (,wm ,a ,b ,calls) (saved-wm ,@saved-wm-keys)
       (declare (ignorable ,a ,b ,calls))
       ,@body)))

(defun call-count (calls)
  "How many times the recorder behind CALLS has been called."
  (length (funcall calls)))

(defun last-published (calls)
  "The new snapshot of the recorder's last call."
  (second (first (last (funcall calls)))))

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
      (setf (seat-focus (current-seat wm) (current-cell wm)) b)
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
     (edit "the current context"
           (lambda (wm a b)
             (declare (ignore a b))
             (switch-to-context wm (find-context wm "other"))))
     (edit "a window's box"
           (lambda (wm a b)
             (declare (ignore b))
             (setf (floating-box (current-cell wm) a) (apply #'rect *float-box*))))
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
             (setf (seat-focus (current-seat wm) (current-cell wm)) a))))))

(test each-saved-fact-triggers-a-publish
  (loop for (name . edit) in (saved-fact-edits)
        do (with-saved-wm (wm a b calls)
             (manage-recorded wm)
             (funcall edit wm a b)
             (manage-recorded wm)
             (is (= 2 (call-count calls)) "~A did not publish" name))))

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
    (multiple-value-bind (sent report) (manage-reported wm)
      (is (null (calls-named :error sent)) "the failing subscriber stopped the sequence: ~S" sent)
      (is (= 1 (call-count calls)) "the subscriber after the failing one did not run")
      (is (search "a state subscriber" report))
      (is (search "SIMPLE-ERROR" report))
      (is (not (search "a subscriber fails" report)) "the condition's text was written"))))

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

(test an-edit-in-the-stop-s-last-sequence-is-published
  (with-saved-wm (wm a b calls)
    (setf (wm-stopping wm) :requested)
    (manage-recorded wm)                ; :requested
    (is (eq :leaving (wm-stopping wm)))
    (is (= 1 (call-count calls)))
    (post-all wm (renaming-item wm "last"))
    (manage-recorded wm)                ; :leaving
    (is (eq :stopped (wm-stopping wm)))
    (is (= 2 (call-count calls)))
    (is (named-in-p "last" (last-published calls)))
    (post-all wm (renaming-item wm "after"))
    (manage-recorded wm)                ; :stopped
    (is (= 3 (call-count calls)))
    (is (named-in-p "after" (last-published calls)))))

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
    (multiple-value-bind (sent report) (manage-reported wm)
      (is (null sent) "the sequence did not end as it would have: ~S" sent)
      (is (null (funcall calls)))
      (is (null (wm-published-state wm)))
      (is (= 1 (count #\Newline report)) "not one line: ~S" report)
      (is (search "publishing state" report))
      (is (search "TYPE-ERROR" report)))))

(test the-step-s-condition-survives-a-failing-publish
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error 'storage-condition)))))
    (post-all wm (renaming-item wm "kept"))
    (multiple-value-bind (sent report)
        (manage-reported wm :around (around-all #'signalling-warnings (failing-step)))
      (is (search "the step failed" (or (step-error-text sent) ""))
          "the condition that left MANAGE is not the step's: ~S" sent)
      (is (= 1 (call-count calls)) "the subscriber after the failing one did not run")
      (is (search "STORAGE-CONDITION" report)))))

(test an-outer-warning-handler-cannot-break-the-publish
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error "a subscriber fails")))))
    (post-all wm (renaming-item wm "kept"))
    (multiple-value-bind (sent report)
        (manage-reported wm :around (around-all #'signalling-warnings (failing-step)))
      (is (search "the step failed" (or (step-error-text sent) ""))
          "the condition that left MANAGE is not the step's: ~S" sent)
      (is (= 1 (call-count calls)) "the second subscriber did not run")
      (is (named-in-p "kept" (last-published calls)))
      (is (search "a state subscriber" report)))))

(test a-publish-after-stack-exhaustion
  (with-saved-wm (wm a b calls)
    (dotimes (round 2)
      (let ((name (format nil "round~D" round)))
        (post-all wm (renaming-item wm name))
        (multiple-value-bind (sent report unwound-p)
            (manage-reported wm :around (exhausting-step))
          (declare (ignore sent))
          (is (eq t unwound-p) "stack exhaustion did not leave MANAGE")
          (is (not (search "orrery:" report)) "the publish reported: ~S" report)
          (is (= (1+ round) (call-count calls)))
          (is (named-in-p name (last-published calls))))))))

(test the-cleanup-survives-a-deep-report
  (with-saved-wm (wm a b calls :subscribers
                     (list (signalling-subscriber (lambda () (error 'runaway-report)))
                           (signalling-subscriber
                            (lambda () (error "deep: ~S" (deeply-nested-list 400000))))))
    (dotimes (round 2)
      (post-all wm (renaming-item wm (format nil "round~D" round)))
      (multiple-value-bind (sent report unwound-p)
          (manage-reported wm :around (exhausting-step))
        (declare (ignore sent))
        (is (eq t unwound-p) "stack exhaustion did not leave MANAGE")
        (is (search "RUNAWAY-REPORT" report) "round ~D: ~S" round report)
        (is (search "SIMPLE-ERROR" report) "round ~D: ~S" round report)
        (is (= (1+ round) (call-count calls))
            "round ~D: the subscriber after the deep reports did not run" round)))))

(test render-publishes-nothing
  (with-saved-wm (wm a b calls)
    (rendered wm)
    (is (null (funcall calls)))
    (is (null (wm-published-state wm)))))

;;; What a snapshot holds

(test a-snapshot-holds-the-contexts-in-order-by-reference
  (with-saved-wm (wm a b calls)
    (setf (context-new-window-policy (find-context wm "other")) :after-focused)
    (let* ((snapshot (let ((*new-window-policy* :a-global-policy))
                       (state-snapshot wm)))
           (contexts (snapshot-contexts snapshot)))
      (is (equal (mapcar #'context-id (orrery.wm::wm-contexts wm))
                 (mapcar #'live-context-id contexts)))
      (is (equal (list nil "other" nil) (mapcar #'live-context-name contexts)))
      (is (equal (list nil :after-focused nil) (mapcar #'live-context-policy contexts))
          "a context without a policy of its own did not keep NIL")
      (is (equal (list t nil nil) (mapcar #'live-context-visited-p contexts)))
      (is (equal (mapcar #'orrery.wm::context-ordinal (orrery.wm::wm-contexts wm))
                 (mapcar #'live-context-ordinal contexts)))
      (is (eq (cell-tree (current-cell wm)) (live-context-tree (first contexts))))
      (is (eq (cell-floating (current-cell wm)) (live-context-floating (first contexts)))))))

(test a-snapshot-holds-the-facts-of-the-open-identified-windows-the-wm-holds
  (with-saved-wm (wm a b calls)
    (let ((unidentified (adopted-window :u :u-node))
          (closed (identified-window (funcall (wm-minter wm)) :identifier "river-closed"))
          (unplaced (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                                :identifier "river-unplaced"))
          (placed (identified-window (funcall (wm-minter wm)) :adopted-p nil
                                                              :identifier "river-placed")))
      (setf (orrery.wm::window-closed-p closed) t
            (floating-box (current-cell wm) a) (apply #'rect *float-box*)
            (window-attributes a) (list (cons "key" "value"))
            (window-fullscreen-requested-p a) t)
      (register-windows wm a unidentified closed b unplaced placed)
      (place-in-context wm (current-seat wm) placed (current-context wm))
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

(test the-focus-of-a-snapshot-is-by-context-id-most-recent-first
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (let ((id (context-id (current-context wm))))
      (is (equal (list (cons id b) (cons id a))
                 (snapshot-focus (last-published calls)))))))

(test an-occurrence-in-a-cell-of-no-context-is-dropped-from-the-focus
  (with-saved-wm (wm a b calls)
    (let ((elsewhere (make-cell :minter (counting-minter)))
          (stranger (adopted-window :stranger :stranger-node)))
      (setf (seat-focus (current-seat wm) elsewhere) stranger)
      (manage-recorded wm)
      (let ((id (context-id (current-context wm))))
        (is (equal (list (cons id b) (cons id a))
                   (snapshot-focus (last-published calls))))))))

(test a-snapshot-does-not-change-when-the-wm-does
  (with-saved-wm (wm a b calls)
    (manage-recorded wm)
    (let* ((cell (current-cell wm))
           (before (tree-form (cell-tree cell)))
           (old (last-published calls)))
      (post-all wm (renaming-item wm "later"))
      (cell-remove-windows cell (list a))
      (setf (window-attributes a) (list (cons "key" "value")))
      (manage-recorded wm)
      (is (= 2 (call-count calls)))
      (is (not (equal before (tree-form (cell-tree cell)))) "the edit did not change the tree")
      (is (equal before (tree-form (live-context-tree (first (snapshot-contexts old)))))
          "the old snapshot's tree changed")
      (is (not (named-in-p "later" old)))
      (is (null (window-facts-attributes (cdr (assoc a (snapshot-windows old)))))
          "the old snapshot's window facts changed"))))

;;; A window placed by an adoption that then failed is saved

(defun leaves-containing (snapshot window)
  "The ids of the contexts of SNAPSHOT whose tree has a leaf WINDOW."
  (loop for context in (snapshot-contexts snapshot)
        when (member window (tree-windows (live-context-tree context)))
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
      (is (eq context (cell-context wm (context-cell context)))))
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
