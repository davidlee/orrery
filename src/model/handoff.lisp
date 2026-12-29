;;;; What waits: the waitable, a lock and a wakeup, and on it the handoff, one
;;;; value crossing from the WM thread to another, the newest snapshot for the
;;;; saver, and the change queue, the changes a subscriber has yet to take. The
;;;; wakes, in wakes.lisp, are the third. Every operation holds the lock for a
;;;; slot or flag read or write and nothing else. See SL-017 design § The
;;;; handoff and SL-033 design § The queue.

(in-package #:orrery.model)

(defun seconds-after (instant seconds)
  "The internal real time SECONDS after INSTANT, itself an internal real time,
to the nearest unit. Exact however long the clock has run: a float SECONDS is
taken as the rational it is, so INSTANT is never made a float."
  (+ instant (round (* (rational seconds) internal-time-units-per-second))))

(defun deadline-after (seconds)
  "The internal real time SECONDS from now."
  (seconds-after (get-internal-real-time) seconds))

(defun seconds-until (deadline)
  "Seconds until the internal real time DEADLINE: not positive once it has passed.
SBCL refuses a timeout of zero, so a caller checks before it waits."
  (/ (- deadline (get-internal-real-time)) internal-time-units-per-second))

(defstruct (waitable (:constructor nil))
  "What a thread waits on: LOCK guards the slots a waiting condition reads,
WAKEUP holds the threads waiting for them to change."
  (lock (sb-thread:make-mutex :name "orrery waitable"))
  (wakeup (sb-thread:make-waitqueue :name "orrery waitable")))

(defmacro waking ((waitable) &body body)
  "Run BODY under WAITABLE's lock, wake every waiter before giving the lock up,
and answer BODY's value."
  (let ((held (gensym "WAITABLE")))
    `(let ((,held ,waitable))
       (sb-thread:with-mutex ((waitable-lock ,held))
         (prog1 (progn ,@body)
           (sb-thread:condition-broadcast (waitable-wakeup ,held)))))))

(defun await-waitable (waitable answer timeout)
  "Call ANSWER on WAITABLE under its lock until it answers true, waiting to be
woken between calls, and return that answer; NIL when TIMEOUT seconds pass first
(forever when TIMEOUT is NIL). TIMEOUT may be a function of WAITABLE instead, asked
for the seconds left before each wait, when what wakes the waiter can move the end.
A condition wait that times out returns without the lock, so the lock is taken again
for one last look, and released only when held."
  (let* ((lock (waitable-lock waitable))
         (deadline (and (realp timeout) (deadline-after timeout)))
         (seconds-left (if (functionp timeout)
                           timeout
                           (lambda (waitable)
                             (declare (ignore waitable))
                             (and deadline (seconds-until deadline))))))
    (sb-thread:grab-mutex lock)
    (unwind-protect
         (loop
           (let ((answered (funcall answer waitable)))
             (when answered (return answered)))
           (let ((remaining (funcall seconds-left waitable)))
             (when (and remaining (<= remaining 0)) (return nil))
             (unless (sb-thread:condition-wait (waitable-wakeup waitable) lock
                                               :timeout remaining)
               (sb-thread:grab-mutex lock))))
      (when (sb-thread:holding-mutex-p lock)
        (sb-thread:release-mutex lock)))))

(defstruct (handoff (:include waitable) (:constructor make-handoff ()))
  "The value two threads hand to each other: LOCK guards VALUE and CLOSED-P,
WAKEUP holds the threads waiting for either to change. VALUE is NIL when the
slot is empty, so a value is never NIL."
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

(defstruct (change-queue (:include waitable)
                         (:constructor make-change-queue (limit)))
  "Changes put by the WM thread for a subscriber's thread to take. LOCK guards
CHANGES, held newest first, and CLOSED, why it closed: NIL while open, then
:overflowed, :finishing or :ended. LIMIT is the number of changes that overflows
it."
  (limit nil :read-only t)
  (changes nil)
  (closed nil :type (member nil :overflowed :finishing :ended)))

(defun change-queue-put (queue change)
  "Add CHANGE to QUEUE and answer T. The put that brings the queue to its LIMIT
closes it as :overflowed, discards every change, that one included, and answers
NIL; after a close it does nothing and answers NIL. It waits for nothing but the
lock, since the WM thread calls it."
  (waking (queue)
    (unless (change-queue-closed queue)
      (push change (change-queue-changes queue))
      (if (<= (change-queue-limit queue)
              (length (change-queue-changes queue)))
          (setf (change-queue-closed queue) :overflowed
                (change-queue-changes queue) nil)
          t))))

(defun change-queue-take (queue)
  "Wait, with no timeout, for QUEUE to hold a change or be closed, empty it in
the same hold of the lock that finds it ready, and answer (values changes
reason): its changes, oldest first, and why it closed, NIL while open. A closed
queue is never waited on: the first take after a close gives what was left, and a
later one no changes, each with the reason."
  (let (changes reason)
    (await-waitable queue
                    (lambda (queue)
                      (when (or (change-queue-changes queue)
                                (change-queue-closed queue))
                        (setf changes (shiftf (change-queue-changes queue) '())
                              reason (change-queue-closed queue))
                        t))
                    nil)
    (values (nreverse changes) reason)))

(defun change-queue-close (queue reason)
  "Close QUEUE with REASON and wake a waiting take; changes already held stay
to be taken. The first close stands: a later one changes nothing."
  (waking (queue)
    (unless (change-queue-closed queue)
      (setf (change-queue-closed queue) reason))))
