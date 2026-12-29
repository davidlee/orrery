;;;; The wake service: the thread that asks for a manage sequence at each deadline
;;;; set and for each frame of a slide; and the start and the teardown it takes part
;;;; in. Real time, no river.

(in-package #:orrery/tests)

(def-suite* wake-service :in :unit)

;;; What other threads did, in order

(defun logged-actions (log)
  "The actions of LOG, oldest first."
  (reverse (action-log-actions log)))

(defun latest-actions (log)
  "The last 20 actions of LOG, oldest first, for a report: a runaway service logs
millions."
  (let ((actions (action-log-actions log)))
    (reverse (subseq actions 0 (min 20 (length actions))))))

(defun action-runs (log)
  "The actions of LOG, oldest first, each run of the same one given once: a thread
that wakes too early sleeps again."
  (loop for (action next) on (logged-actions log)
        unless (eq action next) collect action))

(defun times-logged (log action)
  (count action (action-log-actions log)))

(defun await-action (log action count)
  "Wait until LOG has ACTION COUNT times, and fail when it has not within 5 s in
all, however much else is logged meanwhile."
  (loop with deadline = (deadline-after 5)
        until (<= count (times-logged log action))
        do (let ((left (seconds-until deadline)))
             (unless (and (plusp left)
                          (sb-thread:wait-on-semaphore (action-log-news log)
                                                       :timeout left))
               (fail "~S did not come ~D times: ~S" action count (latest-actions log))
               (return)))))

;;; A wake service without river

(defun call-with-wake-service (function &key (start #'orrery.session::start-wake-service)
                                        (at-request (constantly nil)))
  "Call FUNCTION with a WM, the wake service that START makes of it, and a log of
what the service does: :REQUEST, it asked for a manage sequence, after which it calls
AT-REQUEST with the WM; :TICK, it is about to sleep until the next tick or an earlier
instant; :INSTANT, until the earliest instant set; :IDLE, until something is set. The
sleeps are logged under the wakes' lock, so whoever takes the lock next finds the
service asleep. The service ends before this returns."
  (let* ((wm (make-test-wm))
         (wakes (wm-wakes wm))
         (log (make-action-log)))
    (call-with-waits-on
     wakes
     (lambda (real wakes answer timeout)
       (funcall real wakes
                (lambda (wakes)
                  (or (funcall answer wakes)
                      (progn (log-action log (cond ((wakes-ticking-p wakes) :tick)
                                                   ((wakes-instants wakes) :instant)
                                                   (t :idle)))
                             nil)))
                timeout))
     (lambda ()
       (call-with-river-stubbed
        wm
        (lambda ()
          (let ((service (funcall start wm)))
            (unwind-protect (funcall function wm service log)
              (close-wakes wakes)
              (is-ended service))))
        :record (lambda (request)
                  (when (eq :manage-dirty request)
                    (log-action log :request)
                    (funcall at-request wm))))))))

(defmacro with-wake-service ((wm service log &rest options) &body body)
  "Run BODY with WM, SERVICE and LOG as CALL-WITH-WAKE-SERVICE describes; OPTIONS are
its keys."
  `(call-with-wake-service (lambda (,wm ,service ,log)
                             (declare (ignorable ,wm ,service ,log))
                             ,@body)
                           ,@options))

(defun bare-wake-service (wm)
  "A thread that runs the loop of WM's wake service and nothing after it, answered
once it sleeps with nothing set."
  (waiting-thread (wm-wakes wm) (lambda () (orrery.session::run-wake-service wm))))

(defun wakes-closed (wm)
  (wakes-closed-p (wm-wakes wm)))

(defmacro with-far-ticks (&body body)
  "Run BODY with each tick an hour after the one before, so that only something else
can end the sleep between two."
  `(call-with-definitions
    (list (cons 'next-tick (lambda (due now) (declare (ignore due)) (+ now 3600000))))
    (lambda () ,@body)))

;;; Instants

(test a-wake-is-due-at-the-earliest-instant-and-serves-all-that-have-passed
  "Instants 10, 20 and 30, set in another order, with the next tick due at 25."
  (loop for (now ticking-p due left) in '((9 nil nil (10 20 30))
                                          (10 nil :instant (20 30))
                                          (20 nil :instant (30))
                                          (25 nil :instant (30))
                                          (24 t :instant (30))
                                          (25 t :tick (30)))
        do (let ((wakes (make-wakes)))
             (dolist (instant '(20 30 10))
               (set-wake wakes instant))
             (set-ticking wakes ticking-p)
             (is (eq due (orrery.model::take-due-wake wakes 25 now)) "at ~D" now)
             (is (equal left (wakes-instants wakes)) "left at ~D" now))))

(test a-deadline-is-honoured-whatever-the-service-sleeps-for
  "It sleeps with nothing set, until a deadline an hour off, or until a tick an hour
off, and a nearer deadline still brings one request, not before its time."
  (loop for (asleep set-up) in (list (list :idle (constantly nil))
                                     (list :instant
                                           (lambda (wm) (wake-at wm (deadline-after 3600))))
                                     (list :tick
                                           (lambda (wm) (set-ticking (wm-wakes wm) t))))
        do (with-far-ticks
             (let ((times '()))
               (with-wake-service (wm service log
                                      :start #'bare-wake-service
                                      :at-request (lambda (wm)
                                                    (declare (ignore wm))
                                                    (push (get-internal-real-time) times)))
                 (funcall set-up wm)
                 (await-action log asleep 1)
                 (let ((before (times-logged log :request))
                       (deadline (deadline-after 0.05)))
                   (is-true (wake-at wm deadline))
                   (await-action log :request (1+ before))
                   (close-wakes (wm-wakes wm))
                   (is-ended service)
                   (is (= (1+ before) (length times)) "asleep ~A: ~S" asleep times)
                   (is (<= deadline (first times)) "asleep ~A: woken early" asleep)))))))

(test deadlines-that-have-passed-bring-one-request-at-once
  (with-wake-service (wm service log
                         :start (lambda (wm)
                                  (wake-at wm (deadline-after -1))
                                  (wake-at wm (deadline-after -2))
                                  (orrery.session::start-wake-service wm)))
    (await-action log :idle 1)
    (is (= 1 (times-logged log :request)) "~S" (latest-actions log))))

(test a-deadline-between-ticks-leaves-their-cadence
  "The request a deadline brings is not a tick: a second into the hour's sleep before
the next tick, it leaves the rest of the hour."
  (let ((sleeps '()))
    (with-clock (motion-instant now 1000)
      (with-far-ticks
        (with-steps-before ((await-wake (wakes seconds)
                              (declare (ignore wakes))
                              (push seconds sleeps)))
          (with-wake-service (wm service log :start #'bare-wake-service)
            (set-ticking (wm-wakes wm) t)
            (await-action log :tick 1)
            (setf now 2000)
            (wake-at wm (deadline-after -1))
            (await-action log :request 2)
            (await-action log :tick 2)))))
    (is (equal '(3599 3600) (subseq sleeps 0 2)) "slept ~S s" (reverse sleeps))))

(test no-wake-is-set-once-the-wakes-are-closed
  (let ((wm (make-test-wm)))
    (close-wakes (wm-wakes wm))
    (is-false (wake-at wm (deadline-after 1)))
    (is (null (wakes-instants (wm-wakes wm))))))

;;; Timed calls

(defmacro with-calls-noted ((wm call calls) &body body)
  "Run BODY with WM a test WM whose WM thread this is, CALL a function of a name
that answers a function that notes it, and CALLS one that answers the names noted
since it was last asked, oldest first."
  (let ((noted (gensym "NOTED")))
    `(let ((,wm (make-test-wm))
           (,noted '()))
       (setf (wm-thread ,wm) sb-thread:*current-thread*)
       (flet ((,call (name) (lambda () (push name ,noted)))
              (,calls () (nreverse (shiftf ,noted '()))))
         ,@body))))

(test a-timed-call-is-made-at-its-time-and-not-before-in-order
  "Those due are called in the order of their deadlines, and once the wakes are
closed the rest are too, at the next sequence."
  (with-calls-noted (wm call calls)
    (call-with-river-stubbed
     wm
     (lambda ()
       (loop for (name seconds) in '((later 3600) (second -1) (last 7200) (first -2))
             do (call-at wm (deadline-after seconds) (call name)))
       (is (null (calls)) "called before a manage sequence")
       (manage-sent wm)
       (is (equal '(first second) (calls)))
       (close-wakes (wm-wakes wm))
       (manage-sent wm)
       (is (equal '(later last) (calls)))))))

(test a-timed-call-with-the-wakes-closed-is-made-at-the-next-sequence
  (with-calls-noted (wm call calls)
    (close-wakes (wm-wakes wm))
    (is (member :manage-dirty
                (recorded-send wm (lambda ()
                                    (call-at wm (deadline-after 3600) (call 'now))))))
    (manage-sent wm)
    (is (equal '(now) (calls)))))

;;; Ticks

(test requests-stop-when-the-ticking-does
  "Ticking brings a request at once and one after each tick's sleep. Once it stops
the service sleeps with no end set, and asks for nothing more."
  (with-wake-service (wm service log :start #'bare-wake-service)
    (let ((wakes (wm-wakes wm)))
      (set-ticking wakes t)
      (await-action log :request 3)
      (set-ticking wakes nil)
      (await-action log :idle 2)
      (let ((actions (action-runs log))
            (requests (times-logged log :request)))
        (is (eq :idle (alexandria:last-elt actions)) "~S" (latest-actions log))
        (is (= requests (count :request actions))
            "two requests with no sleep between: ~S" (latest-actions log))
        (close-wakes wakes)
        (is-ended service)
        (is (= requests (times-logged log :request)) "a request came after its last look"))
      (is (null (queued-items (wm-mailbox wm))) "the service posted a closure"))))

(test ticks-are-a-period-apart
  "The first request comes at once, so six take five periods at least. The waits read
GET-INTERNAL-REAL-TIME, which moves in steps of up to 10 ms, so one can end that much
early; deadlines are absolute, so that does not add up."
  (let ((instants '()))
    (with-wake-service (wm service log :at-request (lambda (wm)
                                              (declare (ignore wm))
                                              (push (motion-instant) instants)))
      (let ((start (motion-instant)))
        (set-ticking (wm-wakes wm) t)
        (await-action log :request 6)
        (close-wakes (wm-wakes wm))
        (is-ended service)
        (let ((elapsed (- (sixth (reverse instants)) start)))
          (is (<= (- (* 5 50/3) 10) elapsed) "six requests in ~,1F ms" elapsed))))))

(test the-ticks-keep-their-cadence
  "Each tick is due a period after the one before, not after the request. On a clock
that stands still the sleeps before them grow by a period each."
  (let ((sleeps '()))
    (with-clock (motion-instant now 1000)
      (with-steps-before ((await-wake (wakes seconds)
                            (declare (ignore wakes))
                            (push seconds sleeps)))
        (with-wake-service (wm service log)
          (set-ticking (wm-wakes wm) t)
          (await-action log :request 4))))
    (is (equal '(1/60 2/60 3/60) (subseq (remove-if-not #'plusp (reverse sleeps)) 0 3)) "slept ~S s" (reverse sleeps))))

(test closed-wakes-end-a-sleeping-service
  "A close ends the sleep with nothing set, until an instant, and between ticks.
However its loop ends, the service asks once more."
  (loop for (start requests) in (list (list #'bare-wake-service 0)
                                      (list #'orrery.session::start-wake-service 1))
        do (with-wake-service (wm service log :start start)
             (await-action log :idle 1)
             (close-wakes (wm-wakes wm))
             (is-ended service)
             (is (= requests (times-logged log :request)) "~S" (latest-actions log))))
  (with-far-ticks
    (loop for (asleep requests set-up)
            in (list (list :instant 0 (lambda (wm) (wake-at wm (deadline-after 3600))))
                     (list :tick 1 (lambda (wm) (set-ticking (wm-wakes wm) t))))
          do (with-wake-service (wm service log :start #'bare-wake-service)
               (funcall set-up wm)
               (await-action log asleep 1)
               (close-wakes (wm-wakes wm))
               (is-ended service)
               (is (= requests (times-logged log :request)) "~S" (latest-actions log))))))

(test a-closed-gate-ends-a-ticking-service
  "While it ticks, the service ends at its next request once the gate
is closed, and nothing is sent after that."
  (with-wake-service (wm service log)
    (set-ticking (wm-wakes wm) t)
    (await-action log :request 2)
    (close-gate (wm-gate wm))
    (let ((requests (times-logged log :request)))
      (is-ended service)
      (is (= requests (times-logged log :request)) "sent after the gate closed"))))

(test a-failed-service-closes-the-wakes
  "A request that signals ends the service, which reports it, closes the wakes and
then asks once more. Nothing escapes the thread, also when that last request fails."
  (loop for (failing reports) in '(((2) 1) ((2 3) 2))
        do (let* ((closed '())
                  (escape :none)
                  (report
                    (with-output-to-string (*error-output*)
                      (with-wake-service
                          (wm service log
                              :start #'start-watched-wake-service
                              :at-request (lambda (wm)
                                            (push (wakes-closed wm) closed)
                                            (when (member (length closed) failing)
                                              (error "orrery test: no request"))))
                        (set-ticking (wm-wakes wm) t)
                        (setf escape (result-of service))))))
             (is (null escape) "~S escaped the thread" escape)
             (is (equal '(nil nil t) (reverse closed))
                 "requests ~S fail: the wakes were closed at each: ~S"
                 failing (reverse closed))
             (is (= reports (length (report-lines report))) "reported ~S" report)
             (is (search "wake service" report) "reported ~S" report))))

(test an-aborted-service-closes-the-wakes
  "An abort is no condition to catch, and the service still closes the wakes and
asks once more."
  (with-wake-service (wm service log)
    (await-action log :idle 1)
    (sb-thread:terminate-thread service)
    (is-ended service)
    (is (wakes-closed wm))
    (is (= 1 (times-logged log :request)) "~S" (latest-actions log))))

(defun start-watched-wake-service (wm)
  "As START-WAKE-SERVICE, but what escapes the thread, or NIL, is the thread's value: let
out, it would end the process."
  (let ((real #'orrery.session::make-reporting-thread))
    (call-with-definitions
     (list (cons 'orrery.session::make-reporting-thread
                 (lambda (name function)
                   (funcall real name (lambda () (escaped function))))))
     (lambda () (orrery.session::start-wake-service wm)))))

;;; The start and the teardown, without river

(defun is-torn-down (log)
  "Check that LOG has one connection released, then disconnected, and no request."
  (is (equal '(:release :release :disconnect) (logged-actions log))
      "~S" (latest-actions log)))

(test the-wake-service-ends-with-its-session
  (with-startable-session (log finish)
    (let ((wm (start)))
      (is (eq wm *wm*))
      (is (= 1 (length (wake-services))) "the session has the wake services ~S" (wake-services))
      (finish)
      (mapc #'is-ended (wake-services))
      (is (wakes-closed wm))
      (is-torn-down log)
      (is (null *wm*)))))

(test the-wake-service-ends-with-a-wm-thread-that-fails
  "The dispatch signals, as it does once river is gone."
  (with-saved-values (orrery.session::*skip-wm-errors*)
    (setf orrery.session::*skip-wm-errors* t)
    (with-startable-session (log finish)
      (with-steps-before ((wl:wl-display-dispatch (display)
                            (declare (ignore display))
                            (error "orrery test: river is gone")))
        (is-ended (wm-thread (start)))
        (mapc #'is-ended (wake-services))
        (is-torn-down log)
        (is (null *wm*))))))

(test a-session-starts-without-a-wake-service
  "A service that cannot be made is reported, and the wakes are closed before the WM
thread starts."
  (with-startable-session (log finish)
    (let* ((closed-p :unseen)
           (report (with-output-to-string (*error-output*)
                     (with-steps-before
                         ((orrery.session::make-reporting-thread (name function)
                            (declare (ignore name function))
                            (error "orrery test: no more threads"))
                          (orrery.session::make-wm-thread (wm)
                            (setf closed-p (wakes-closed wm))))
                       (start)))))
      (is (eq t closed-p) "the wakes were closed before the WM thread: ~S" closed-p)
      (is (= 1 (length (report-lines report))) "reported ~S" report)
      (is (search "wake service" report) "reported ~S" report)
      (is (sb-thread:thread-alive-p (wm-thread *wm*))))))

(test a-failed-start-leaves-no-wake-service
  "When the WM thread cannot be made, START tears down and signals why, and the next
START is not refused."
  (with-startable-session (log finish)
    (let* ((failure (make-condition 'simple-error
                                    :format-control "orrery test: no more threads"))
           (made '())
           (signalled (with-steps-before ((orrery.session::make-wm-thread (wm)
                                            (declare (ignore wm))
                                            (setf made (wake-services))
                                            (error failure)))
                        (escaped #'start))))
      (is (eq failure signalled) "START signalled ~S" signalled)
      (is (= 1 (length made)) "before the WM thread there were the wake services ~S" made)
      (mapc #'is-ended made)
      (is-torn-down log)
      (is (null *wm*)))
    (let ((wm (start)))
      (is (eq wm *wm*))
      (is (sb-thread:thread-alive-p (wm-thread wm)))
      (is (= 1 (length (wake-services))) "the second session has the wake services ~S" (wake-services)))))

(test an-interrupted-start-leaves-the-connection-to-the-wm-thread
  "An interrupt that leaves START once the WM thread runs, and before START has
recorded it, frees nothing: the thread is using the connection."
  (with-startable-session (log finish)
    (let ((real #'orrery.session::make-wm-thread))
      (call-with-definitions
       (list (cons 'orrery.session::make-wm-thread
                   (lambda (wm) (throw 'interrupted (funcall real wm)))))
       (lambda ()
         (let ((thread (catch 'interrupted (start))))
           (is (null (logged-actions log)) "freed: ~S" (latest-actions log))
           (is (sb-thread:thread-alive-p thread))
           ;; so that the session can be ended
           (setf (wm-thread *wm*) thread)))))))

(test tear-down-closes-before-it-frees
  "The gate is closed, then the wakes, before anything is freed, and a release that
fails does not keep the connection, or *WM*."
  (dolist (failure (list nil (make-condition 'simple-error
                                             :format-control "orrery test: no release")))
    (with-startable-session (log finish)
      (let* ((wm (make-test-wm))
             (freed '()))
        (setf (slot-value wm 'orrery.wm::display) :display
              *wm* wm)
        (flet ((freeing (what)
                 (push (list what (gate-open-p (wm-gate wm)) (wakes-closed wm)) freed)))
          (with-steps-before ((close-wakes (wakes)
                                (declare (ignore wakes))
                                (freeing :wakes))
                              (orrery.session::release-global (proxy)
                                (declare (ignore proxy))
                                (freeing :release)
                                (when failure (error failure)))
                              (wl:wl-display-disconnect (display)
                                (declare (ignore display))
                                (freeing :disconnect)))
            (is (eq failure (escaped (lambda () (orrery.session::tear-down wm)))))))
        (is (equal '((:wakes nil nil) (:release nil t) (:disconnect nil t))
                   (remove-duplicates (reverse freed) :test #'equal))
            "closed or freed, with the gate open, the wakes closed: ~S" (reverse freed))
        (is (null *wm*))))))
