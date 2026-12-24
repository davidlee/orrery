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

;;; Barriers: a place where another thread's code is held until the test lets it go on

(defvar *barriers* '()
  "The barriers of the innermost WITH-BARRIERS, by name: a global value, for code on
any thread, a loaded file's included.")

(defstruct (barrier (:constructor make-barrier (name)))
  name
  (reached (sb-thread:make-semaphore :name "test barrier reached"))
  (opened (sb-thread:make-semaphore :name "test barrier opened")))

(defun named-barrier (name)
  (or (find name *barriers* :key #'barrier-name)
      (error "There is no barrier ~S." name)))

(defun pass-barrier (name)
  "Say that the barrier NAME is reached, and wait there until it is open."
  (let ((barrier (named-barrier name)))
    (sb-thread:signal-semaphore (barrier-reached barrier))
    (sb-thread:wait-on-semaphore (barrier-opened barrier) :timeout 30)))

(defun await-barrier (name)
  "Wait until a thread is held at the barrier NAME: the test fails if none comes."
  (is-true (sb-thread:wait-on-semaphore (barrier-reached (named-barrier name))
                                        :timeout 10)
           "nothing reached the barrier ~S" name))

(defun open-barrier (name)
  "Let what is held at the barrier NAME, and what comes later, go on."
  (sb-thread:signal-semaphore (barrier-opened (named-barrier name)) 1000))

(defmacro with-barriers ((&rest names) &body body)
  "Run BODY with a closed barrier for each of NAMES, unevaluated. They open as BODY
ends."
  `(with-saved-values (*barriers*)
     (setf *barriers* (mapcar #'make-barrier ',names))
     (unwind-protect (progn ,@body)
       (mapc #'open-barrier ',names))))

(defmacro with-clock ((clock variable &optional (initial 0)) &body body)
  "Run BODY with CLOCK, the name of a clock, answering the lexical VARIABLE, which
starts as INITIAL and which BODY may setf: (with-clock (motion-instant now 1000) ...),
or the same with clock-instant."
  `(let ((,variable ,initial))
     (call-with-definitions
      (list (cons ',clock (lambda () ,variable)))
      (lambda () ,@body))))

(defmacro with-steps-before ((&rest steps) &body body)
  "Run BODY while each call of a function first runs a step, on the calling thread:
STEPS are (NAME LAMBDA-LIST FORM...), the forms seeing the call's arguments. The
real function's values are the call's."
  (let ((real (gensym "REAL")) (arguments (gensym "ARGUMENTS")))
    `(call-with-definitions
      (list ,@(loop for (name lambda-list . forms) in steps
                    collect `(cons ',name
                                   (let ((,real (fdefinition ',name)))
                                     (lambda (&rest ,arguments)
                                       (destructuring-bind ,lambda-list ,arguments ,@forms)
                                       (apply ,real ,arguments))))))
      (lambda () ,@body))))
