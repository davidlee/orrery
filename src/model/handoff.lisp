;;;; What waits: the waitable, a lock and a wakeup, and the handoff on it, the
;;;; newest snapshot crossing from the WM thread to the saver thread. Every
;;;; operation holds the lock for a slot or flag read or write and nothing
;;;; else. See SL-017 design § The handoff.

(in-package #:orrery.model)

(defstruct (waitable (:constructor nil))
  "What a thread waits on: LOCK guards the slots a waiting condition reads,
WAKEUP holds the threads waiting for them to change."
  (lock (sb-thread:make-mutex :name "orrery waitable"))
  (wakeup (sb-thread:make-waitqueue :name "orrery waitable")))

(defmacro waking ((waitable) &body body)
  "Run BODY under WAITABLE's lock, then wake every waiter, and answer BODY's
value."
  (let ((held (gensym "WAITABLE")))
    `(let ((,held ,waitable))
       (sb-thread:with-mutex ((waitable-lock ,held))
         (prog1 (progn ,@body)
           (sb-thread:condition-broadcast (waitable-wakeup ,held)))))))

(defun await-waitable (waitable answer timeout)
  "Call ANSWER on WAITABLE under its lock until it answers true, waiting for a
put or a close between calls, and return that answer; NIL when TIMEOUT seconds
pass first (forever when TIMEOUT is NIL). A condition wait that times out
returns without the lock, so the lock is taken again for one last look, and
released only when held."
  (let ((lock (waitable-lock waitable))
        (deadline (and timeout
                       (+ (get-internal-real-time)
                          (* timeout internal-time-units-per-second)))))
    (sb-thread:grab-mutex lock)
    (unwind-protect
         (loop
           (let ((answered (funcall answer waitable)))
             (when answered (return answered)))
           (let ((remaining (and deadline
                                 (/ (- deadline (get-internal-real-time))
                                    internal-time-units-per-second))))
             (when (and remaining (<= remaining 0)) (return nil))
             (unless (sb-thread:condition-wait (waitable-wakeup waitable) lock
                                               :timeout remaining)
               (sb-thread:grab-mutex lock))))
      (when (sb-thread:holding-mutex-p lock)
        (sb-thread:release-mutex lock)))))

(defstruct (handoff (:include waitable) (:constructor make-handoff ()))
  "The value two threads hand to each other: LOCK guards VALUE and CLOSED-P,
WAKEUP holds the threads waiting for either to change. VALUE is NIL when the
slot is empty; a published snapshot is never NIL."
  (value nil)
  (closed-p nil))

(defun handoff-put (handoff value)
  "Store VALUE in HANDOFF, replacing an unread one, and wake every waiter. A
put after close still stores, since only the closed check ends a wait."
  (waking (handoff)
    (setf (handoff-value handoff) value))
  value)

(defun handoff-take (handoff)
  "The value HANDOFF holds, emptying the slot; NIL when the slot is empty."
  (sb-thread:with-mutex ((handoff-lock handoff))
    (prog1 (handoff-value handoff)
      (setf (handoff-value handoff) nil))))

(defun handoff-wait (handoff &key timeout)
  "Wait until HANDOFF is closed or its slot holds a value, and answer :closed
or :full, or :timeout when TIMEOUT seconds pass first (forever when NIL).
Closed is checked before full, and the slot is left as it was, so the caller
takes the value."
  (or (await-waitable handoff
                      (lambda (handoff)
                        (cond ((handoff-closed-p handoff) :closed)
                              ((handoff-value handoff) :full)))
                      timeout)
      :timeout))

(defun handoff-wait-closed (handoff timeout)
  "True when HANDOFF is or becomes closed within TIMEOUT seconds; NIL when the
time passes first. A put wakes the waiter only to send it back to waiting, so
a value arrives without ending this wait."
  (await-waitable handoff #'handoff-closed-p timeout))

(defun handoff-close (handoff)
  "Close HANDOFF and wake every waiter, whether it waits for a value or for the
close. A closed handoff keeps a value put after the close, and a waiter is
answered :closed whatever the slot holds."
  (waking (handoff)
    (setf (handoff-closed-p handoff) t))
  handoff)
