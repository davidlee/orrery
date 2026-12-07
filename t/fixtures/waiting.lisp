;;;; Waiting for a condition on another thread, and timing a call.

(in-package #:orrery/tests)

(defun wait-for (thunk &key (timeout 10) (interval 0.05))
  "Call THUNK until it returns true or TIMEOUT seconds pass. Return its value."
  (loop with deadline = (+ (get-internal-real-time)
                           (* timeout internal-time-units-per-second))
        for value = (funcall thunk)
        until (or value (> (get-internal-real-time) deadline))
        do (sleep interval)
        finally (return value)))

(defmacro is-eventually (form &rest reason-args)
  "Check that FORM becomes true before WAIT-FOR times out. REASON-ARGS are
IS-TRUE's."
  `(is-true (wait-for (lambda () ,form)) ,@reason-args))

(defun call-timed (thunk)
  "Call THUNK: (values its-first-value seconds-it-took). The start is taken
before the call, so a delay a test asserts a lower bound for can only be
measured long, never short."
  (let* ((start (get-internal-real-time))
         (value (funcall thunk)))
    (values value (/ (- (get-internal-real-time) start)
                     internal-time-units-per-second))))
