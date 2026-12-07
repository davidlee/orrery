(in-package #:orrery.model)

;;; The one piece of state shared between threads: other threads post work,
;;; the WM thread takes it at the start of each manage sequence.

(defstruct (mailbox (:constructor make-mailbox ()))
  (lock (sb-thread:make-mutex :name "orrery mailbox"))
  (messages '() :type list))

(defun post (mailbox message)
  (sb-thread:with-mutex ((mailbox-lock mailbox))
    (push message (mailbox-messages mailbox)))
  message)

(defun take-all (mailbox)
  "Remove and return every posted message, oldest first."
  (sb-thread:with-mutex ((mailbox-lock mailbox))
    (nreverse (shiftf (mailbox-messages mailbox) '()))))

(defun run-contained (thunks)
  "Call each of THUNKS in order: the mailbox's work, or steps that must not
fail their caller. An error in one is reported as a warning and the rest still
run."
  (dolist (thunk thunks)
    (handler-case (funcall thunk)
      (error (condition)
        (warn "orrery: ~S failed: ~A" thunk condition)))))
