(in-package #:orrery.model)

;;; The one piece of state shared between threads: other threads post work,
;;; the WM thread drains it at the start of each manage sequence.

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

(defun warn-contained (thunk)
  "Call THUNK, reporting an error it signals as a warning: the mailbox's work,
or a step that must not fail its caller."
  (handler-case (funcall thunk)
    (error (condition)
      (warn "orrery: ~S failed: ~A" thunk condition))))

(defun run-contained (thunks)
  "Call each of THUNKS in order: the mailbox's work, or steps that must not
fail their caller. An error in one is reported as a warning and the rest still
run."
  (dolist (thunk thunks)
    (warn-contained thunk)))

(defun take-oldest (mailbox)
  "Remove and return the oldest posted message, or NIL when none is queued."
  (sb-thread:with-mutex ((mailbox-lock mailbox))
    (let ((messages (mailbox-messages mailbox)))
      (when messages
        (prog1 (car (last messages))
          (setf (mailbox-messages mailbox) (nbutlast messages)))))))

(defun drain (mailbox &key on-stranded)
  "Run every message MAILBOX holds when DRAIN is called, oldest first, one at a
time. Each leaves the mailbox as it starts, so no message runs twice and one
posted meanwhile waits for the next drain; a message that unwinds loses only
itself. Any serious condition a message signals is stopped and reported once
(CALL-CONTAINED) and the rest still run; a non-local exit still unwinds DRAIN.
When that leaves messages queued, ON-STRANDED, the request the caller guards, is
called once, since the work now waits for the next manage sequence. A fault in DRAIN's own
bookkeeping, outside any message, calls nothing."
  (let ((queued (sb-thread:with-mutex ((mailbox-lock mailbox))
                  (length (mailbox-messages mailbox)))))
    (loop repeat queued
          for message = (take-oldest mailbox)
          while message
          do (let ((returned-p nil))
               (unwind-protect
                    (progn (call-contained "a mailbox message" message)
                           (setf returned-p t))
                 (unless (or returned-p
                             (null on-stranded)
                             (sb-thread:with-mutex ((mailbox-lock mailbox))
                               (null (mailbox-messages mailbox))))
                   (funcall on-stranded)))))))
