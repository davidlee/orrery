(in-package #:orrery.model)

;;; The pure half of binding reconciliation: which binding objects to destroy
;;; and create. See design § Reconciliation.

(defun binding-operations (live desired)
  "Operations that turn the LIVE triggers (DESIGNATOR-TRIGGER), here called keys,
into the DESIRED ones: a list of
(:destroy . key) in LIVE's order, then (:create . key) in DESIRED's order.
Keys compare with EQUALP, so a key already live needs no operation."
  (append (loop for key in live
                unless (member key desired :test #'equalp)
                  collect (cons :destroy key))
          (loop for key in desired
                unless (member key live :test #'equalp)
                  collect (cons :create key))))
