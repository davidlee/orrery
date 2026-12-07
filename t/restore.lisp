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

(defun manage-recorded (wm &key (functions *manage-requests*) results
                             (around #'funcall))
  "The requests one MANAGE of WM sends, oldest first, as MANAGE-SENT records them
\(an escaping error last, as (:error text)), for FUNCTIONS with RESULTS. Stack
exhaustion unwinds MANAGE, as SKIP-EVENT does, and is not recorded; any other
serious condition that escapes fails the test. AROUND is called with the thunk
that runs MANAGE. *ERROR-OUTPUT* is a string stream and the root keymap a test's."
  (let ((*cursor-theme* (theme-manage-runs-with wm))
        (*error-output* (make-string-output-stream))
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
                                            (storage-condition () :unwound)))))
                             :results results))))))
        (when stray
          (fail "a serious condition escaped MANAGE: ~S" stray))))
    sent))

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
  (call-with-definitions
   (list (cons 'orrery.wm::clear-ended-drags
               (lambda (wm)
                 (declare (ignore wm))
                 (error "orrery test: the step before the drain failed."))))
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
    (let ((sent (manage-recorded
                 wm :around (lambda (thunk)
                              (handler-bind ((warning (lambda (warning)
                                                        (declare (ignore warning))
                                                        (error "the outer handler signals"))))
                                (funcall thunk))))))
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
