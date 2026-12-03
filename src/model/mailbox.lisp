(in-package #:orrery.model)

;;; The one piece of state shared between threads: other threads post work,
;;; the WM thread takes it at the start of each manage sequence.

(defstruct (mailbox (:constructor make-mailbox ()))
  (lock (sb-thread:make-mutex :name "orrery mailbox"))
  (items '() :type list))

(defun post (mailbox item)
  (sb-thread:with-mutex ((mailbox-lock mailbox))
    (push item (mailbox-items mailbox)))
  item)

(defun take-all (mailbox)
  "Remove and return every posted item, oldest first."
  (sb-thread:with-mutex ((mailbox-lock mailbox))
    (nreverse (shiftf (mailbox-items mailbox) '()))))
