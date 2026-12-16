;;;; The ticker: the thread that asks for a manage sequence for each frame of a
;;;; slide; and the start and the teardown it takes part in. Real time, no river.

(in-package #:orrery/tests)

(def-suite* ticker :in :unit)

;;; What other threads did, in order

(defstruct (action-log (:constructor make-action-log ()))
  "What the threads of a test did, newest first. NEWS counts the actions the test
has yet to wait for; only the test's own thread waits."
  (actions '())
  (news (sb-thread:make-semaphore :name "test action log")))

(defun log-action (log action)
  (sb-ext:atomic-push action (action-log-actions log))
  (sb-thread:signal-semaphore (action-log-news log)))

(defun logged-actions (log)
  "The actions of LOG, oldest first."
  (reverse (action-log-actions log)))

(defun latest-actions (log)
  "The last 20 actions of LOG, oldest first, for a report: a runaway ticker logs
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

;;; A ticker without river

(defun is-ended (thread)
  "Check that THREAD ends, by a return or an abort."
  (sb-thread:join-thread thread :timeout 5 :default nil)
  (is (not (sb-thread:thread-alive-p thread)) "~A did not end" thread)
  (result-of thread))

(defun call-with-ticker (function &key (start #'orrery.session::start-ticker)
                                  (at-request (constantly nil)))
  "Call FUNCTION with a WM, the ticker that START makes of it, and a log of what
the ticker does: :IDLE, it found the handoff empty and is about to sleep; :REQUEST,
it asked for a manage sequence, after which it calls AT-REQUEST with the WM; :TICK,
it is about to sleep until the next tick. Both sleeps are logged under the handoff's
lock, so whoever takes the lock next finds the ticker asleep. The ticker ends before
this returns."
  (let* ((wm (make-test-wm))
         (handoff (wm-motion-handoff wm))
         (log (make-action-log)))
    (call-with-waits-on
     handoff
     (lambda (real handoff answer timeout)
       (funcall real handoff
                (lambda (handoff)
                  (or (funcall answer handoff)
                      (progn (log-action log (if timeout :tick :idle)) nil)))
                timeout))
     (lambda ()
       (call-with-river-stubbed
        wm
        (lambda ()
          (let ((ticker (funcall start wm)))
            (unwind-protect (funcall function wm ticker log)
              (handoff-close handoff)
              (is-ended ticker))))
        :record (lambda (request)
                  (when (eq :manage-dirty request)
                    (log-action log :request)
                    (funcall at-request wm))))))))

(defmacro with-ticker ((wm ticker log &rest options) &body body)
  "Run BODY with WM, TICKER and LOG as CALL-WITH-TICKER describes; OPTIONS are its
keys."
  `(call-with-ticker (lambda (,wm ,ticker ,log)
                       (declare (ignorable ,ticker ,log))
                       ,@body)
                     ,@options))

(defun bare-ticker (wm)
  "A thread that runs the loop of WM's ticker and nothing after it, answered once it
sleeps on the empty handoff."
  (waiting-thread (wm-motion-handoff wm) (lambda () (orrery.session::run-ticker wm))))

(defun motion-closed-p (wm)
  (orrery.model::handoff-closed-p (wm-motion-handoff wm)))

(test an-emptied-handoff-stops-the-requests
  "A full handoff brings a request at once and one after each tick's sleep. Once it
is empty the ticker sleeps with no end set, and asks for nothing more."
  (with-ticker (wm ticker log :start #'bare-ticker)
    (let ((handoff (wm-motion-handoff wm)))
      (handoff-put handoff 1)
      (await-action log :request 3)
      (is (eql 1 (handoff-take handoff)) "the ticker took the value")
      (await-action log :idle 2)
      (let ((actions (action-runs log))
            (requests (times-logged log :request)))
        (is (equal `(:idle ,@(loop repeat requests append '(:request :tick)) :idle)
                   actions)
            "~S" (latest-actions log))
        (handoff-close handoff)
        (is-ended ticker)
        (is (= requests (times-logged log :request)) "a request came after its last look"))
      (is (null (queued-items (wm-mailbox wm))) "the ticker posted a closure"))))

(test the-ticker-waits-a-period-between-requests
  "The first request comes at once, so six take five periods at least. The waits read
GET-INTERNAL-REAL-TIME, which moves in steps of up to 10 ms, so one can end that much
early; deadlines are absolute, so that does not add up."
  (let ((instants '()))
    (with-ticker (wm ticker log :at-request (lambda (wm)
                                              (declare (ignore wm))
                                              (push (motion-instant) instants)))
      (let ((start (motion-instant)))
        (handoff-put (wm-motion-handoff wm) 1)
        (await-action log :request 6)
        (handoff-close (wm-motion-handoff wm))
        (is-ended ticker)
        (let ((elapsed (- (sixth (reverse instants)) start)))
          (is (<= (- (* 5 50/3) 10) elapsed) "six requests in ~,1F ms" elapsed))))))

(test the-ticks-keep-their-cadence
  "Each tick is due a period after the one before, not after the request. On a clock
that stands still the sleeps before them grow by a period each."
  (let ((sleeps '()))
    (with-clock (motion-instant now 1000)
      (with-steps-before ((handoff-wait-closed (handoff seconds)
                            (declare (ignore handoff))
                            (push seconds sleeps)))
        (with-ticker (wm ticker log)
          (handoff-put (wm-motion-handoff wm) 1)
          (await-action log :request 4))))
    (is (equal '(1/60 2/60 3/60) (subseq (reverse sleeps) 0 3)) "slept ~S s" (reverse sleeps))))

(test a-closed-handoff-ends-a-sleeping-ticker
  "A close ends the sleep on an empty handoff and the sleep between ticks, which a
put does not end. However its loop ends, the ticker asks once more."
  (loop for (start requests) in (list (list #'bare-ticker 0)
                                      (list #'orrery.session::start-ticker 1))
        do (with-ticker (wm ticker log :start start)
             (await-action log :idle 1)
             (handoff-close (wm-motion-handoff wm))
             (is-ended ticker)
             (is (= requests (times-logged log :request)) "~S" (latest-actions log))))
  ;; The next tick is an hour away, so only the close can end the thread in time.
  (call-with-definitions
   (list (cons 'next-tick (lambda (due now) (declare (ignore due)) (+ now 3600000))))
   (lambda ()
     (with-ticker (wm ticker log :start #'bare-ticker)
       (let ((handoff (wm-motion-handoff wm)))
         (handoff-put handoff 1)
         (await-action log :tick 1)
         (handoff-put handoff 2)
         (await-action log :tick 2)
         (handoff-close handoff)
         (is-ended ticker)
         (is (= 1 (times-logged log :request)) "~S" (latest-actions log)))))))

(test a-closed-gate-ends-a-ticking-ticker
  "With the handoff full and open, the ticker ends at its next request once the gate
is closed, and nothing is sent after that."
  (with-ticker (wm ticker log)
    (handoff-put (wm-motion-handoff wm) 1)
    (await-action log :request 2)
    (close-gate (wm-gate wm))
    (let ((requests (times-logged log :request)))
      (is-ended ticker)
      (is (= requests (times-logged log :request)) "sent after the gate closed"))))

(test a-failed-ticker-closes-the-handoff
  "A request that signals ends the ticker, which reports it, closes the handoff and
then asks once more. Nothing escapes the thread, also when that last request fails."
  (loop for (failing reports) in '(((2) 1) ((2 3) 2))
        do (let* ((closed '())
                  (escape :none)
                  (report
                    (with-output-to-string (*error-output*)
                      (with-ticker
                          (wm ticker log
                              :start (lambda (wm) (start-watched-ticker wm))
                              :at-request (lambda (wm)
                                            (push (motion-closed-p wm) closed)
                                            (when (member (length closed) failing)
                                              (error "orrery test: no request"))))
                        (handoff-put (wm-motion-handoff wm) 1)
                        (setf escape (result-of ticker))))))
             (is (null escape) "~S escaped the thread" escape)
             (is (equal '(nil nil t) (reverse closed))
                 "requests ~S fail: the handoff was closed at each: ~S"
                 failing (reverse closed))
             (is (= reports (length (report-lines report))) "reported ~S" report)
             (is (search "ticker" report) "reported ~S" report))))

(test an-aborted-ticker-closes-the-handoff
  "An abort is no condition to catch, and the ticker still closes the handoff and
asks once more."
  (with-ticker (wm ticker log)
    (await-action log :idle 1)
    (sb-thread:terminate-thread ticker)
    (is-ended ticker)
    (is (motion-closed-p wm))
    (is (= 1 (times-logged log :request)) "~S" (latest-actions log))))

(defun start-watched-ticker (wm)
  "As START-TICKER, but what escapes the thread, or NIL, is the thread's value: let
out, it would end the process."
  (let ((real #'orrery.session::make-reporting-thread))
    (call-with-definitions
     (list (cons 'orrery.session::make-reporting-thread
                 (lambda (name function)
                   (funcall real name (lambda () (escaped function))))))
     (lambda () (orrery.session::start-ticker wm)))))

;;; The start and the teardown, without river

(defun tickers ()
  "The tickers alive now."
  (remove "orrery ticker" (sb-thread:list-all-threads)
          :key #'sb-thread:thread-name :test-not #'equal))

(defun call-with-startable-session (function)
  "Call FUNCTION where START runs without river, with no WM running: it connects to
a hand-built WM, whose thread waits for river's finish in its one dispatch. FUNCTION
gets a log, of :REQUEST, :RELEASE for each global and :DISCONNECT, and a function
that lets river finish with *WM* and waits for the WM thread. What FUNCTION started
ends before this returns."
  (is (null *wm*) "fixture: a WM is running in a unit test")
  (let ((log (make-action-log))
        (finished (sb-thread:make-semaphore :name "test river finished")))
    (flet ((logging (action)
             (lambda (proxy)
               (declare (ignore proxy))
               (log-action log action)))
           (finish ()
             (let ((thread (and *wm* (wm-thread *wm*))))
               (when thread
                 (sb-thread:signal-semaphore finished)
                 (is-ended thread)))))
      (with-saved-values (*wm*)
        (call-with-river-stubbed
         nil
         (lambda ()
           (call-with-definitions
            (list (cons 'orrery.session::connect
                        (lambda (display &rest initargs)
                          (declare (ignore display))
                          (let ((wm (apply #'make-test-wm initargs)))
                            (setf (slot-value wm 'orrery.wm::display) :display)
                            wm)))
                  (cons 'wl:wl-display-dispatch
                        (lambda (display)
                          (declare (ignore display))
                          (sb-thread:wait-on-semaphore finished)
                          (setf (wm-finished-p *wm*) t)))
                  (cons 'orrery.session::release-global (logging :release))
                  (cons 'wl:wl-display-disconnect (logging :disconnect)))
            (lambda ()
              (unwind-protect (funcall function log #'finish)
                (finish)
                (mapc #'result-of (tickers))))))
         :record (lambda (request)
                   (when (eq :manage-dirty request)
                     (log-action log :request))))))))

(defmacro with-startable-session ((log finish) &body body)
  "Run BODY with LOG and the local function FINISH as CALL-WITH-STARTABLE-SESSION
describes."
  (let ((function (gensym "FINISH")))
    `(call-with-startable-session
      (lambda (,log ,function)
        (declare (ignorable ,log))
        (flet ((,finish () (funcall ,function)))
          (declare (ignorable #',finish))
          ,@body)))))

(defun is-torn-down (log)
  "Check that LOG has one connection released, then disconnected, and no request."
  (is (equal '(:release :release :disconnect) (logged-actions log))
      "~S" (latest-actions log)))

(test the-ticker-ends-with-its-session
  (with-startable-session (log finish)
    (let ((wm (start)))
      (is (eq wm *wm*))
      (is (= 1 (length (tickers))) "the session has the tickers ~S" (tickers))
      (finish)
      (mapc #'is-ended (tickers))
      (is (motion-closed-p wm))
      (is-torn-down log)
      (is (null *wm*)))))

(test the-ticker-ends-with-a-wm-thread-that-fails
  "The dispatch signals, as it does once river is gone."
  (with-saved-values (orrery.session::*skip-wm-errors*)
    (setf orrery.session::*skip-wm-errors* t)
    (with-startable-session (log finish)
      (with-steps-before ((wl:wl-display-dispatch (display)
                            (declare (ignore display))
                            (error "orrery test: river is gone")))
        (is-ended (wm-thread (start)))
        (mapc #'is-ended (tickers))
        (is-torn-down log)
        (is (null *wm*))))))

(test a-session-starts-without-a-ticker
  "A ticker that cannot be made is reported, and the handoff is closed before the WM
thread starts."
  (with-startable-session (log finish)
    (let* ((closed-p :unseen)
           (report (with-output-to-string (*error-output*)
                     (with-steps-before
                         ((orrery.session::make-reporting-thread (name function)
                            (declare (ignore name function))
                            (error "orrery test: no more threads"))
                          (orrery.session::make-wm-thread (wm)
                            (setf closed-p (motion-closed-p wm))))
                       (start)))))
      (is (eq t closed-p) "the handoff was closed before the WM thread: ~S" closed-p)
      (is (= 1 (length (report-lines report))) "reported ~S" report)
      (is (search "ticker" report) "reported ~S" report)
      (is (sb-thread:thread-alive-p (wm-thread *wm*))))))

(test a-failed-start-leaves-no-ticker
  "When the WM thread cannot be made, START tears down and signals why, and the next
START is not refused."
  (with-startable-session (log finish)
    (let* ((failure (make-condition 'simple-error
                                    :format-control "orrery test: no more threads"))
           (made '())
           (signalled (with-steps-before ((orrery.session::make-wm-thread (wm)
                                            (declare (ignore wm))
                                            (setf made (tickers))
                                            (error failure)))
                        (escaped #'start))))
      (is (eq failure signalled) "START signalled ~S" signalled)
      (is (= 1 (length made)) "before the WM thread there were the tickers ~S" made)
      (mapc #'is-ended made)
      (is-torn-down log)
      (is (null *wm*)))
    (let ((wm (start)))
      (is (eq wm *wm*))
      (is (sb-thread:thread-alive-p (wm-thread wm)))
      (is (= 1 (length (tickers))) "the second session has the tickers ~S" (tickers)))))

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
  "The gate is closed, then the handoff, before anything is freed, and a release that
fails does not keep the connection, or *WM*."
  (dolist (failure (list nil (make-condition 'simple-error
                                             :format-control "orrery test: no release")))
    (with-startable-session (log finish)
      (let* ((wm (make-test-wm))
             (freed '()))
        (setf (slot-value wm 'orrery.wm::display) :display
              *wm* wm)
        (flet ((freeing (what)
                 (push (list what (gate-open-p (wm-gate wm)) (motion-closed-p wm)) freed)))
          (with-steps-before ((handoff-close (handoff)
                                (declare (ignore handoff))
                                (freeing :handoff))
                              (orrery.session::release-global (proxy)
                                (declare (ignore proxy))
                                (freeing :release)
                                (when failure (error failure)))
                              (wl:wl-display-disconnect (display)
                                (declare (ignore display))
                                (freeing :disconnect)))
            (is (eq failure (escaped (lambda () (orrery.session::tear-down wm)))))))
        (is (equal '((:handoff nil nil) (:release nil t) (:disconnect nil t))
                   (remove-duplicates (reverse freed) :test #'equal))
            "closed or freed, with the gate open, the handoff closed: ~S" (reverse freed))
        (is (null *wm*))))))
