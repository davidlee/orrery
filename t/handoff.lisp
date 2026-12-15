;;;; The handoff (SL-017) and the change queue (SL-033): snapshots and changes
;;;; crossing from one thread to another. Timings are short and bounded below
;;;; only where a delay is the behaviour; a test never asserts that something
;;;; is late.

(in-package #:orrery/tests)

(def-suite* handoff :in :unit)

(defun in-thread-after (seconds function)
  "A thread that sleeps SECONDS, then calls FUNCTION."
  (sb-thread:make-thread (lambda () (sleep seconds) (funcall function))))

(defun result-of (thread)
  "THREAD's value, or :hung when it has not ended within the deadline; it is
then told to end, so that a failed test leaves no waiter behind."
  (prog1 (sb-thread:join-thread thread :timeout 5 :default :hung)
    (when (sb-thread:thread-alive-p thread)
      (sb-thread:terminate-thread thread))))

(defun call-with-waits-on (waitable wrapper thunk)
  "Call THUNK while each wait on WAITABLE goes through WRAPPER, a function of the
real AWAIT-WAITABLE and the wait's arguments."
  (let ((real #'await-waitable))
    (call-with-definitions
     (list (cons 'await-waitable
                 (lambda (awaited &rest rest)
                   (if (eq awaited waitable)
                       (apply wrapper real awaited rest)
                       (apply real awaited rest)))))
     thunk)))

(defun waiting-thread (waitable function)
  "A thread that calls FUNCTION, answered once it is about to wait on WAITABLE and
holds its lock. The wait gives the lock up as it starts, so whoever takes the
lock next finds the thread waiting. No other thread may wait on WAITABLE."
  (let ((looked (sb-thread:make-semaphore :name "test waiter looked")))
    (call-with-waits-on
     waitable
     (lambda (real waitable answer timeout)
       (funcall real waitable
                (lambda (waitable)
                  (or (funcall answer waitable)
                      (progn (sb-thread:signal-semaphore looked) nil)))
                timeout))
     (lambda ()
       (let ((thread (sb-thread:make-thread function)))
         (unless (sb-thread:wait-on-semaphore looked :timeout 5)
           (error "The thread never waited; it answered ~S." (result-of thread)))
         thread)))))

(defun taken (queue)
  "Take from QUEUE on another thread: (list changes reason), or :hung when it
has not ended in time."
  (result-of (sb-thread:make-thread
              (lambda () (multiple-value-list (change-queue-take queue))))))

(test put-then-take-returns-the-value-and-empties-the-slot
  (let ((handoff (make-handoff)))
    (handoff-put handoff :state)
    (is (eq :state (handoff-take handoff)))
    (is (null (handoff-take handoff)) "the slot was not emptied")))

(test taking-from-an-empty-handoff-answers-nil
  (is (null (handoff-take (make-handoff)))))

(test a-second-put-replaces-the-first
  (let ((handoff (make-handoff)))
    (handoff-put handoff :old)
    (handoff-put handoff :new)
    (is (eq :new (handoff-take handoff)))
    (is (null (handoff-take handoff)) "the replaced value was kept as well")))

(test wait-answers-full-after-a-put-from-another-thread
  (let ((handoff (make-handoff)))
    (let ((thread (in-thread-after 0.02 (lambda () (handoff-put handoff :state)))))
      (is (eq :full (handoff-wait handoff :timeout 5)))
      (result-of thread))))

(test wait-with-no-timeout-is-woken-by-a-put
  (let* ((handoff (make-handoff))
         (waiter (sb-thread:make-thread (lambda () (handoff-wait handoff)))))
    (handoff-put handoff :state)
    (is (eq :full (result-of waiter)))))

(test wait-does-not-empty-the-slot
  (let ((handoff (make-handoff)))
    (handoff-put handoff :state)
    (is (eq :full (handoff-wait handoff :timeout 5)))
    (is (eq :state (handoff-take handoff)))))

(test wait-answers-closed-after-a-close-from-another-thread
  (let ((handoff (make-handoff)))
    (let ((thread (in-thread-after 0.02 (lambda () (handoff-close handoff)))))
      (is (eq :closed (handoff-wait handoff :timeout 5)))
      (result-of thread))))

(test close-wakes-every-waiter
  (let* ((handoff (make-handoff))
         (waiters (loop repeat 3
                        collect (sb-thread:make-thread (lambda () (handoff-wait handoff))))))
    (handoff-close handoff)
    (is (equal '(:closed :closed :closed) (mapcar #'result-of waiters)))))

(test wait-answers-timeout-when-nothing-happens
  (multiple-value-bind (answer seconds)
      (call-timed (lambda () (handoff-wait (make-handoff) :timeout 0.1)))
    (is (eq :timeout answer))
    (is (>= seconds 0.08) "it answered after ~A s, before the timeout" seconds)))

(test wait-answers-closed-before-full
  (let ((handoff (make-handoff)))
    (handoff-put handoff :state)
    (handoff-close handoff)
    (is (eq :closed (handoff-wait handoff :timeout 5)))))

(test a-put-after-close-still-stores
  (let ((handoff (make-handoff)))
    (handoff-close handoff)
    (handoff-put handoff :late)
    (is (eq :closed (handoff-wait handoff :timeout 5)))
    (is (eq :late (handoff-take handoff)))))

(test wait-closed-answers-true-for-a-handoff-already-closed
  (let ((handoff (make-handoff)))
    (handoff-close handoff)
    (is-true (handoff-wait-closed handoff 5))))

(test wait-closed-answers-true-when-the-handoff-closes-in-time
  (let ((handoff (make-handoff)))
    (let ((thread (in-thread-after 0.02 (lambda () (handoff-close handoff)))))
      (is-true (handoff-wait-closed handoff 5))
      (result-of thread))))

(test wait-closed-answers-false-after-the-timeout
  (multiple-value-bind (answer seconds)
      (call-timed (lambda () (handoff-wait-closed (make-handoff) 0.1)))
    (is-false answer)
    (is (>= seconds 0.08) "it answered after ~A s, before the timeout" seconds)))

(test a-put-does-not-end-wait-closed
  (let ((handoff (make-handoff)))
    (let ((thread (in-thread-after 0.02 (lambda () (handoff-put handoff :state)))))
      (multiple-value-bind (answer seconds)
          (call-timed (lambda () (handoff-wait-closed handoff 0.15)))
        (is-false answer)
        (is (>= seconds 0.12) "a put ended the wait after ~A s" seconds))
      (result-of thread))
    (is (eq :state (handoff-take handoff)) "the wait took the value")))

(test changes-are-taken-oldest-first
  (let ((queue (make-change-queue 10)))
    (dolist (change '(:one :two :three :four))
      (change-queue-put queue change))
    (is (equal '((:one :two :three :four) nil) (taken queue)))
    (change-queue-close queue :ended)
    (is (equal '(nil :ended) (taken queue)))))

(test the-put-that-reaches-the-limit-closes-and-discards
  (let ((queue (make-change-queue 3)))
    (is (eq t (change-queue-put queue :one)))
    (is (eq t (change-queue-put queue :two)))
    (is (eq nil (change-queue-put queue :three)))
    (is (eq nil (change-queue-put queue :four)) "a put after the overflow was kept")
    (is (equal '(nil :overflowed) (taken queue)))))

(test a-take-frees-the-room-it-took
  (let ((queue (make-change-queue 3)))
    (change-queue-put queue :one)
    (change-queue-put queue :two)
    (is (equal '((:one :two) nil) (taken queue)))
    (change-queue-put queue :three)
    (is (eq t (change-queue-put queue :four)))
    (is (equal '((:three :four) nil) (taken queue)))))

(test a-take-after-a-finishing-close-gives-what-was-left
  (let ((queue (make-change-queue 10)))
    (change-queue-put queue :one)
    (change-queue-put queue :two)
    (change-queue-close queue :finishing)
    (is (equal '((:one :two) :finishing) (taken queue)))
    (is (equal '(nil :finishing) (taken queue)))))

(test what-happens-as-a-take-ends-is-left-for-the-next-take
  (let ((queue (make-change-queue 10)))
    (change-queue-put queue :one)
    (is (equal '((:one) nil)
               (call-with-waits-on
                queue
                (lambda (real &rest wait)
                  (prog1 (apply real wait)
                    (change-queue-put queue :two)
                    (change-queue-close queue :finishing)))
                (lambda () (taken queue)))))
    (is (equal '((:two) :finishing) (taken queue)))))

(test a-put-after-a-close-adds-nothing
  (dolist (reason '(:finishing :ended))
    (let ((queue (make-change-queue 10)))
      (change-queue-put queue :early)
      (change-queue-close queue reason)
      (is (eq nil (change-queue-put queue :late))
          "a put after ~A did not answer NIL" reason)
      (is (equal (list '(:early) reason) (taken queue))
          "a put after ~A changed what was left" reason))))

(test the-first-close-stands
  (loop for (first second) in '((:finishing :ended) (:ended :finishing))
        do (let ((queue (make-change-queue 10)))
             (change-queue-put queue :change)
             (change-queue-close queue first)
             (change-queue-close queue second)
             (is (equal (list '(:change) first) (taken queue))
                 "~A then ~A" first second)))
  (dolist (second '(:finishing :ended))
    (let ((queue (make-change-queue 1)))
      (change-queue-put queue :change)
      (change-queue-close queue second)
      (is (equal '(nil :overflowed) (taken queue)) "an overflow then ~A" second))))

(test a-waiting-take-is-woken-by-a-put-a-close-and-an-overflow
  (dolist (case (list (list :put 10
                            (lambda (queue) (change-queue-put queue :change))
                            '((:change) nil))
                      (list :finishing 10
                            (lambda (queue) (change-queue-close queue :finishing))
                            '(nil :finishing))
                      (list :ended 10
                            (lambda (queue) (change-queue-close queue :ended))
                            '(nil :ended))
                      (list :overflow 1
                            (lambda (queue) (change-queue-put queue :change))
                            '(nil :overflowed))))
    (destructuring-bind (case-name limit act expected) case
      (let* ((queue (make-change-queue limit))
             (waiter (waiting-thread
                      queue
                      (lambda () (multiple-value-list (change-queue-take queue))))))
        (funcall act queue)
        (is (equal expected (result-of waiter))
            "~A woke with the wrong answer" case-name)))))
