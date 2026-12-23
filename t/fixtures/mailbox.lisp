;;;; Mailbox items for tests, and looking into a mailbox without taking from it.

(in-package #:orrery/tests)

(defun queued-items (mailbox)
  "What MAILBOX holds, oldest first, left in place."
  (reverse (orrery.model::mailbox-messages mailbox)))

(defun leaving-item (tag)
  "An item that unwinds by throwing to TAG: no condition, no error."
  (lambda () (throw tag nil)))

(defun noting-item (name record)
  "An item that calls RECORD with NAME when it runs."
  (lambda () (funcall record name)))
