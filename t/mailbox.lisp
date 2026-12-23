(in-package #:orrery/tests)

(def-suite* mailbox :in :unit)

(test take-all-returns-posts-in-order
  (let ((box (make-mailbox)))
    (post box 1)
    (post box 2)
    (is (equal '(1 2) (take-all box)))
    (is (null (take-all box)))))

(test run-contained-continues-after-error
  ;; An error in one item is reported as a warning and the rest still run
  ;; (DEC-009): the WM thread must not lose the later work.
  (let ((ran '())
        (warnings '()))
    (flet ((record (item) (push item ran)))
      (handler-bind ((warning (lambda (condition)
                                (push condition warnings)
                                (muffle-warning condition))))
        (run-contained
         (list (lambda () (record :one))
               (lambda () (error "boom"))
               (lambda () (record :three))))))
    ;; the earlier and later items ran, in order; the failing one did not stop them
    (is (equal '(:one :three) (reverse ran)))
    ;; exactly one warning, and it names the condition
    (is (= 1 (length warnings)))
    (is (search "boom" (princ-to-string (first warnings))))
    ;; it reads "<thunk> failed: boom": the thunks are not only mailbox messages
    (is (search "failed: boom" (princ-to-string (first warnings))))
    (is (not (search "mailbox" (princ-to-string (first warnings)))))))

(test concurrent-posts-are-not-lost
  (let ((box (make-mailbox)))
    (mapc #'sb-thread:join-thread
          (loop repeat 4
                collect (sb-thread:make-thread
                         (lambda () (dotimes (i 1000) (post box i))))))
    (is (= 4000 (length (take-all box))))))

;;; DRAIN runs the items present when it starts, one at a time, each leaving the
;;; mailbox as it starts. It reads the mailbox's list directly (QUEUED-ITEMS):
;;; an item observes it while it runs.

(defun observing-item (box name record)
  "An item that calls RECORD with (NAME SELF-QUEUED-P COUNT) when it runs: whether
it is still in BOX, and how many items BOX holds."
  (let (item)
    (setf item (lambda ()
                 (let ((queued (queued-items box)))
                   (funcall record (list name (and (member item queued) t)
                                         (length queued))))))
    item))

(test drain-runs-oldest-first-one-at-a-time
  ;; each item leaves the mailbox as it starts, and the later ones are still there
  (let ((box (make-mailbox))
        (seen '()))
    (dolist (name '(:a :b :c))
      (post box (observing-item box name (lambda (entry) (push entry seen)))))
    (drain box)
    (is (equal '((:a nil 2) (:b nil 1) (:c nil 0)) (reverse seen)))
    (is (null (queued-items box)))))

(test drain-item-that-unwinds-loses-only-itself
  (let* ((box (make-mailbox))
         (ran '())
         (later (list (noting-item :c (lambda (name) (push name ran)))
                      (noting-item :d (lambda (name) (push name ran))))))
    (post box (noting-item :a (lambda (name) (push name ran))))
    (post box (leaving-item :out))
    (dolist (item later)
      (post box item))
    (catch :out (drain box))
    (is (equal '(:a) ran))
    (is (equal later (queued-items box)) "the items after it lost their place")
    (drain box)
    (is (equal '(:a :c :d) (reverse ran)))))

(defun draining-past-a-failure (failure)
  "Drain a box holding an item, FAILURE (a thunk), and a later item. Return the
records of the later item's run (:later if it ran), and the calls REQUESTS-SENT
records, as two values."
  (let* ((box (make-mailbox))
         (ran '()))
    (post box failure)
    (post box (lambda () (push :later ran)))
    (let ((calls (requests-sent '() (lambda () (drain box)))))
      (values ran calls (queued-items box)))))

(test drain-item-that-signals-a-serious-condition-loses-only-itself
  ;; ISS-009: any serious condition, real ones, costs only its message
  (dolist (failure (list (cons 'storage-condition (lambda () (error 'storage-condition)))
                         (cons 'stack-exhausted (lambda () (recurse-forever 0)))
                         (cons 'sb-ext:timeout (lambda () (error 'sb-ext:timeout)))
                         (cons 'sb-sys:interactive-interrupt
                               (lambda () (error 'sb-sys:interactive-interrupt)))
                         (cons 'error-in-an-input-thunk
                               (lambda () (error "a drag step fails")))))
    (multiple-value-bind (ran calls left) (draining-past-a-failure (cdr failure))
      (is (equal '(:later) ran) "the later item did not run after ~S" (car failure))
      (is (null left))
      (is (= 1 (length (calls-named :contained calls)))
          "~S: expected exactly one contained report" (car failure))
      (is (null (calls-named :error calls))))))

(test drain-leaves-an-item-posted-meanwhile-for-the-next-drain
  (let* ((box (make-mailbox))
         (ran '())
         (late (noting-item :late (lambda (name) (push name ran)))))
    (post box (lambda () (post box late)))
    (post box (noting-item :b (lambda (name) (push name ran))))
    (drain box)
    (is (equal '(:b) ran) "the item posted during the drain ran in it")
    (is (equal (list late) (queued-items box)))
    (drain box)
    (is (equal '(:b :late) (reverse ran)))))

(defun draining-with-stranded-count (box &optional (around #'funcall))
  "Drain BOX with an ON-STRANDED that counts its calls, AROUND (called with a
thunk) wrapping the drain. Return the list of the queue lengths ON-STRANDED saw,
one per call, oldest first."
  (let ((calls '()))
    (funcall around (lambda ()
                      (drain box :on-stranded
                                 (lambda () (push (length (queued-items box)) calls)))))
    (reverse calls)))

(test drain-calls-on-stranded-once-when-an-item-unwinds-with-items-queued
  (let ((box (make-mailbox)))
    (post box (lambda ()))
    (post box (leaving-item :out))
    (post box (lambda ()))
    (post box (lambda ()))
    (is (equal '(2) (draining-with-stranded-count
                     box (lambda (thunk) (catch :out (funcall thunk))))))))

(test drain-calls-no-on-stranded-when-the-sink-fails
  ;; the report is contained too: a sink that signals cannot strand the queue
  (let ((box (make-mailbox))
        (ran '()))
    (post box (lambda () (error "boom")))
    (post box (noting-item :b (lambda (name) (push name ran))))
    (post box (noting-item :c (lambda (name) (push name ran))))
    (let ((*report-contained* (lambda (&rest report)
                                (declare (ignore report))
                                (error "the sink fails"))))
      (is (null (draining-with-stranded-count box))))
    (is (equal '(:b :c) (reverse ran)))))

(test drain-calls-no-on-stranded-when-none-remain
  (let ((box (make-mailbox)))
    (post box (lambda ()))
    (post box (leaving-item :out))
    (is (null (draining-with-stranded-count
               box (lambda (thunk) (catch :out (funcall thunk))))))
    (is (null (queued-items box)))))

(test drain-calls-no-on-stranded-when-the-items-return
  ;; an item posts another: the mailbox is not empty when the drain ends
  (let ((box (make-mailbox)))
    (post box (lambda () (post box (lambda ()))))
    (post box (lambda ()))
    (is (null (draining-with-stranded-count box)))
    (is (= 1 (length (queued-items box))))))

(test drain-contains-an-error-and-calls-no-on-stranded
  (let ((box (make-mailbox))
        (ran '()))
    (post box (lambda () (error "boom")))
    (post box (noting-item :b (lambda (name) (push name ran))))
    (let ((calls (requests-sent '() (lambda ()
                                      (is (null (draining-with-stranded-count box)))))))
      (is (equal '((:contained "a mailbox message" simple-error)) calls)))
    (is (equal '(:b) ran))))

;; The bookkeeping's one fault point is TAKE-OLDEST, made to fail on its Nth
;; call with the lock sound: a drain wrapped whole in its request would still
;; find items queued and ask.

(defun drain-with-failing-take (box n)
  "Drain BOX with an ON-STRANDED that counts its calls, TAKE-OLDEST signalling
an error on its Nth call. Return the count, and the error that escaped or NIL."
  (let* ((take (fdefinition 'orrery.model::take-oldest))
         (taken 0)
         (calls 0)
         (escape (handler-case
                     (call-with-definitions
                      (list (cons 'orrery.model::take-oldest
                                  (lambda (mailbox)
                                    (if (= n (incf taken))
                                        (error "orrery test: the drain's bookkeeping failed.")
                                        (funcall take mailbox)))))
                      (lambda () (drain box :on-stranded (lambda () (incf calls))) nil))
                   (error (condition) condition))))
    (values calls escape)))

(test drain-bookkeeping-fault-calls-no-on-stranded-and-keeps-the-queue
  (let* ((box (make-mailbox))
         (ran '())
         (items (list (noting-item :a (lambda (name) (push name ran)))
                      (noting-item :b (lambda (name) (push name ran))))))
    (dolist (item items)
      (post box item))
    (multiple-value-bind (calls escape) (drain-with-failing-take box 1)
      (is-true escape "the bookkeeping did not fault")
      (is (zerop calls)))
    (is (equal items (queued-items box)))
    (is (null ran) "an item ran")))

(test drain-bookkeeping-fault-mid-drain-calls-no-on-stranded
  (let* ((box (make-mailbox))
         (ran '())
         (items (list (noting-item :a (lambda (name) (push name ran)))
                      (noting-item :b (lambda (name) (push name ran))))))
    (dolist (item items)
      (post box item))
    (multiple-value-bind (calls escape) (drain-with-failing-take box 2)
      (is-true escape "the bookkeeping did not fault")
      (is (zerop calls)))
    (is (equal '(:a) ran))
    (is (equal (rest items) (queued-items box)))))

;;; CALL-CONTAINED: the one containment point (DEC-444). It stops any serious
;;; condition, and reports it once to the sink, after the unwind.

(defun contained-reports (thunk)
  "Call THUNK with the containment sink recording: (values THUNK's value, the
reports), each (KIND WHAT CONDITION-TYPE FRAMES), oldest first."
  (let ((reports '()))
    (let ((*report-contained* (lambda (kind what condition frames)
                                (push (list kind what (type-of condition) frames) reports))))
      (values (funcall thunk) (nreverse reports)))))

(test call-contained-returns-what-the-thunk-returns-and-reports-nothing
  (multiple-value-bind (values reports)
      (contained-reports (lambda () (multiple-value-list
                                     (call-contained "a step" (lambda () (values 1 2))))))
    (is (equal '(1 2) values))
    (is (null reports))))

(test call-contained-stops-an-error-and-reports-it-once
  (multiple-value-bind (value reports)
      (contained-reports (lambda ()
                           (call-contained "a step" (lambda () (error "boom")))))
    (is (null value))
    (is (equal '((:contained "a step" simple-error)) (mapcar #'butlast reports)))
    (is (plusp (length (fourth (first reports)))) "no frames were taken")))

(test call-contained-stops-a-serious-condition-that-is-not-an-error
  (dolist (condition '(sb-sys:interactive-interrupt sb-ext:timeout))
    (multiple-value-bind (value reports)
        (contained-reports (lambda ()
                             (call-contained "a step" (lambda () (error condition)))))
      (is (null value))
      (is (equal (list condition) (mapcar #'third reports))))))

(test call-contained-stops-stack-exhaustion-without-taking-frames
  (multiple-value-bind (value reports)
      (contained-reports (lambda ()
                           (call-contained "a step" (lambda () (recurse-forever 0)))))
    (is (null value))
    (is (equal '(:contained "a step") (subseq (first reports) 0 2)))
    (is (subtypep (third (first reports)) 'storage-condition))
    (is (null (fourth (first reports))) "frames were taken on the exhausted stack")))

(test call-contained-reports-after-the-unwind
  (let ((events '()))
    (let ((*report-contained* (lambda (&rest report)
                                (declare (ignore report))
                                (push :report events))))
      (call-contained "a step" (lambda ()
                                 (unwind-protect (error "boom")
                                   (push :restore events)))))
    (is (equal '(:restore :report) (reverse events)))))

(test call-contained-answers-on-failure-with-the-condition
  (is (equal '(:failed simple-error)
             (contained-reports
              (lambda ()
                (call-contained "a step" (lambda () (error "boom"))
                                :on-failure (lambda (condition)
                                              (list :failed (type-of condition)))))))))

(test call-contained-reports-under-the-kind-it-is-given
  (is (equal '(:effect)
             (mapcar #'first
                     (nth-value 1 (contained-reports
                                   (lambda ()
                                     (call-contained "a step" (lambda () (error "boom"))
                                                     :kind :effect))))))))

(test call-contained-survives-a-sink-that-fails
  (let ((*report-contained* (lambda (&rest report)
                              (declare (ignore report))
                              (error "the sink fails"))))
    (is (null (call-contained "a step" (lambda () (error "boom")))))))

(test condition-report-is-bounded-and-never-the-fault
  (is (search "boom" (condition-report (make-condition 'simple-error
                                                       :format-control "boom ~A"
                                                       :format-arguments '(1)))))
  (let ((report (condition-report (make-condition 'simple-error
                                                  :format-control "~A"
                                                  :format-arguments
                                                  (list (format nil "a~%b~V,,,'xA" 5000 ""))))))
    (is (not (find #\Newline report)))
    (is (< (length report) 1000)))
  (is (equal "STORAGE-CONDITION"
             (condition-report (make-condition 'storage-condition))))
  (is (equal "FAILING-REPORT" (condition-report (make-condition 'failing-report)))
      "a report that signals is not the type")
  (is (equal "RUNAWAY-REPORT" (condition-report (make-condition 'runaway-report)))
      "a report that exhausts the stack is not the type"))

(test requests-sent-records-a-contained-failure-and-quiet-p-sees-it
  (let ((calls (requests-sent '() (lambda ()
                                    (call-contained "a step" (lambda () (error "boom")))))))
    (is (equal '((:contained "a step" simple-error)) calls))
    (is-false (quiet-p calls)))
  (is-true (quiet-p (requests-sent '() (lambda () (call-contained "a step" (lambda () 1)))))))
