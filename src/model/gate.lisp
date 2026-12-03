(in-package #:orrery.model)

;;; A gate guards a resource that one thread tears down while others use it.
;;; Users pass through while it is open; closing waits for anyone inside, and
;;; after that nobody passes. Close it before the teardown it protects.

(defstruct (gate (:constructor make-gate ()))
  (lock (sb-thread:make-mutex :name "orrery gate"))
  (open-p t))

(defun through-gate (gate thunk)
  "If GATE is open, call THUNK holding its lock and return T. If it is
closed, return NIL without calling THUNK."
  (sb-thread:with-mutex ((gate-lock gate))
    (when (gate-open-p gate)
      (funcall thunk)
      t)))

(defun close-gate (gate)
  "Close GATE, once any thread inside it has left."
  (sb-thread:with-mutex ((gate-lock gate))
    (setf (gate-open-p gate) nil)))
