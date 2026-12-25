;;;; Replacing a global function for the extent of a thunk, and faults built on
;;;; it: the Nth call of a named internal step fails, before or after the step
;;;; runs. Nothing is in the shipped image; the step is wrapped from here.

(in-package #:orrery/tests)

(defun call-with-definitions (definitions thunk &key wrapping)
  "Call THUNK with each (SYMBOL . FUNCTION) of DEFINITIONS installed as the
global function of its symbol, then restore the old definition (or leave the
symbol unbound if it had none). With WRAPPING, FUNCTION is called with the old
definition as its first argument, then the call's own: a replacement that may
run the step it replaces."
  (let ((saved (loop for (symbol) in definitions
                     collect (cons symbol (and (fboundp symbol)
                                               (fdefinition symbol))))))
    (unwind-protect
         (progn (loop for (symbol . function) in definitions
                      for old = (cdr (assoc symbol saved))
                      do (setf (fdefinition symbol)
                               (if wrapping
                                   (lambda (&rest arguments)
                                     (apply function old arguments))
                                   function)))
                (funcall thunk))
      (loop for (symbol . old) in saved
            do (if old
                   (setf (fdefinition symbol) old)
                   (fmakunbound symbol))))))

;;; The fault

(define-condition injected-fault (error)
  ((step :initarg :step :reader injected-fault-step))
  (:report (lambda (fault stream)
             (format stream "orrery test: ~S was made to fail."
                     (injected-fault-step fault)))))

(defstruct (fault (:constructor %make-fault))
  "A fault at the CALLth call of STEP, AT :BEFORE or :AFTER the step runs (every
call from the CALLth when REPEAT). ACTION, a function of no arguments, is what
the fault does: by default it signals INJECTED-FAULT. WITNESS, a function of no
arguments, reads the state the trial asserts on. The record: CALLS made to STEP,
times FIRED, the witness's value when installed (BASELINE) and at the fault
point (OBSERVED)."
  step call at repeat action witness (calls 0) (fired 0) baseline observed)

(defun make-fault (step &key (call 1) (at :after) repeat witness action)
  "A fault at STEP: see FAULT for the keys, whose defaults are the first call,
after the step, once, reading nothing, signalling INJECTED-FAULT."
  (check-type at (member :before :after))
  (%make-fault :step step :call call :at at :repeat repeat
               :witness (or witness (constantly nil))
               :action (or action (lambda () (error 'injected-fault :step step)))))

(defun trip-fault (fault)
  "Record that FAULT fires, with what its witness reads now, then do its action."
  (incf (fault-fired fault))
  (setf (fault-observed fault) (funcall (fault-witness fault)))
  (funcall (fault-action fault)))

(defun faulting-step (fault)
  "The replacement for FAULT's step: a function of the old definition and the
call's arguments."
  (lambda (old &rest arguments)
    (let ((due (let ((n (incf (fault-calls fault))))
                 (if (fault-repeat fault)
                     (>= n (fault-call fault))
                     (= n (fault-call fault))))))
      (when (and due (eq :before (fault-at fault)))
        (trip-fault fault))
      (multiple-value-prog1 (apply old arguments)
        (when (and due (eq :after (fault-at fault)))
          (trip-fault fault))))))

(defun call-with-fault (fault thunk)
  "Call THUNK with FAULT's step wrapped to fail as FAULT says."
  (setf (fault-baseline fault) (funcall (fault-witness fault)))
  (call-with-definitions (list (cons (fault-step fault) (faulting-step fault)))
                         thunk :wrapping t))

(defmacro with-fault ((step &rest keys) &body body)
  "Run BODY with a fault at STEP, a symbol: see MAKE-FAULT for KEYS. Return the
fault, to read with FAULT-PROBLEMS."
  (let ((fault (gensym "FAULT")))
    `(let ((,fault (make-fault ,step ,@keys)))
       (call-with-fault ,fault (lambda () ,@body))
       ,fault)))

(defun fault-problems (fault)
  "Why a trial of FAULT proves nothing, as strings, or NIL when it proves
something: the step was never reached, the fault did not fire exactly once, or
the witness read at the fault point what it read before the trial (no edit had
been made yet, so the rollback is not shown to undo any)."
  (append (when (< (fault-calls fault) (fault-call fault))
            (list (format nil "~S was never called ~D time~:P"
                          (fault-step fault) (fault-call fault))))
          (unless (= 1 (fault-fired fault))
            (list (format nil "the fault fired ~D time~:P, not once" (fault-fired fault))))
          (when (and (plusp (fault-fired fault))
                     (equal (fault-baseline fault) (fault-observed fault)))
            (list "no edit was visible at the fault point"))))

(defun is-fault-sound (fault)
  "Check that FAULT's trial proves something (FAULT-PROBLEMS is empty)."
  (is (null (fault-problems fault)) "~{~A~^; ~}" (fault-problems fault)))

;;; An interrupt left pending

(defun leave-interrupt-pending ()
  "Queue an INTERACTIVE-INTERRUPT for this thread and keep it queued: interrupts
are disabled, and leaving a WITH-LOCAL-INTERRUPTS does not enable them. It is
delivered at the next WITH-LOCAL-INTERRUPTS entry, so call it in the body of a
unit to have the interrupt arrive at the commit, with no timing."
  (setq sb-sys:*interrupts-enabled* nil)
  (sb-thread:interrupt-thread sb-thread:*current-thread*
                              (lambda () (error 'sb-sys:interactive-interrupt))))

;;; A failure as the session meets it

(defun call-unhandled (thunk &key (log (make-error-log)) fallback
                                  (output (make-broadcast-stream)))
  "Call THUNK inside a SKIP-EVENT restart, with the session debugger hook over
FALLBACK, *ERROR-LOG* bound to LOG and *ERROR-OUTPUT* to OUTPUT. What THUNK
signals goes straight to the debugger, as if unhandled: FiveAM would handle it
first. Return :SKIPPED if the event was skipped, else THUNK's value."
  (let ((sb-ext:*invoke-debugger-hook* (skipping-debugger-hook fallback))
        (*error-log* log)
        (*error-output* output))
    (restart-case (handler-bind ((serious-condition #'invoke-debugger))
                    (funcall thunk))
      (skip-event () :skipped))))
