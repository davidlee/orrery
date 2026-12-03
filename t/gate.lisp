(in-package #:orrery/tests)

(def-suite* gate :in :unit)

(test open-gate-calls-thunk
  (let ((gate (make-gate))
        (called nil))
    (is (eq t (through-gate gate (lambda () (setf called t)))))
    (is (eq t called))))

(test closed-gate-refuses-without-calling
  (let ((gate (make-gate))
        (called nil))
    (close-gate gate)
    (is (null (through-gate gate (lambda () (setf called t)))))
    (is (null called))))

(test close-waits-for-a-sender-in-flight
  ;; Teardown must not interleave with a send already through the gate.
  (let* ((gate (make-gate))
         (inside (sb-thread:make-semaphore))
         (release (sb-thread:make-semaphore))
         (sender (sb-thread:make-thread
                  (lambda ()
                    (through-gate gate (lambda ()
                                         (sb-thread:signal-semaphore inside)
                                         (sb-thread:wait-on-semaphore release))))))
         (closed (progn (sb-thread:wait-on-semaphore inside)
                        (sb-thread:make-semaphore)))
         (closer (sb-thread:make-thread
                  (lambda () (close-gate gate) (sb-thread:signal-semaphore closed)))))
    ;; the closer is held while the sender is inside
    (is (null (sb-thread:wait-on-semaphore closed :timeout 0.2)))
    (sb-thread:signal-semaphore release)
    (is (sb-thread:wait-on-semaphore closed :timeout 5))
    (mapc #'sb-thread:join-thread (list sender closer))))
