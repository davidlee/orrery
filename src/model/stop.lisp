;;;; The stop's one pure decision (SL-049 design § Stop sequences that cannot
;;;; strand the stop): whether a manage sequence that has ended asks for one more.

(in-package #:orrery.model)

(defun re-request-stop-p (phase re-requested-p)
  "True when a manage sequence that ended with the stop in PHASE should ask
river for one more sequence: the stop is still :REQUESTED, so an unwind kept
LEAVE-FOR-STOP from sending, and this stop has not asked again
(RE-REQUESTED-P). One re-request per stop bounds a fault that recurs."
  (and (eq phase :requested) (not re-requested-p)))
