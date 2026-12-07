;;;; The handoff: the newest snapshot crossing from one thread to another
;;;; (SL-017). Timings are short and bounded below only where a delay is the
;;;; behaviour; a test never asserts that something is late.

(in-package #:orrery/tests)

(def-suite* handoff :in :unit)

(defun in-thread-after (seconds function)
  "A thread that sleeps SECONDS, then calls FUNCTION."
  (sb-thread:make-thread (lambda () (sleep seconds) (funcall function))))

(defun result-of (thread)
  "THREAD's value, or :hung when it has not ended within the deadline."
  (sb-thread:join-thread thread :timeout 5 :default :hung))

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
