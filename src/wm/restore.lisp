(in-package #:orrery.wm)

;;; Guards: the WM thread runs work on another thread's behalf, and a fault in it
;;; must not take the session down. A guarded call says on stderr what failed and
;;; with what kind of condition, never the condition's text, which is arbitrary
;;; code's and may signal, recurse or be a lie about what happened.

(defun call-guarded (what function)
  "Call FUNCTION on behalf of WHAT, a string naming the step. A serious condition
it signals is reported and contained, and NIL returned; otherwise FUNCTION's
values are returned."
  (handler-case (funcall function)
    (serious-condition (condition)
      (report-guarded what condition)
      nil)))

(defun report-guarded (what condition)
  "Say on stderr that WHAT failed, naming CONDITION's type. The report, or a
stream that fails, is silent: a report must not be the fault it reports."
  (handler-case
      (let ((*print-pretty* nil))     ; no pprint dispatch: no user code
        (format *error-output* "~&orrery: ~A failed: ~S~%" what (type-of condition)))
    (serious-condition () nil)))
