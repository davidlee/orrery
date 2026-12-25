;;;; The subscriber thread: changes from its queue, the wanted events as lines
;;;; on its socket, and every way it ends. See design § The subscriber thread.

(in-package #:orrery.session)

(defstruct subscriber
  "A subscriber to the event stream: the SERVER it belongs to, its SOCKET and
STREAM, the QUEUE of changes, the EVENTS it wants (wire names, or NIL for all),
and its THREAD."
  (server nil :read-only t)
  (socket nil :read-only t)
  (stream nil :read-only t)
  (queue nil :read-only t)
  (events nil :read-only t)
  (thread nil))

(defun local-offset (instant)
  "The machine's offset at INSTANT, milliseconds since the Unix epoch: whole
minutes east of UTC, daylight saving included."
  (multiple-value-bind (second minute hour day month year weekday daylight-p zone)
      (decode-universal-time (+ (floor instant 1000) +unix-epoch+))
    (declare (ignore second minute hour day month year weekday))
    ;; The zone is hours west, and leaves out daylight saving, which is the flag.
    (round (* 60 (- (if daylight-p 1 0) zone)))))

;;; Writing. Each function answers true when the client has taken what there was
;;; to write, and NIL when it takes no more.

(defun write-event (subscriber event instant &optional actor)
  "Write EVENT, with INSTANT as its ts and ACTOR as its actor, as one line to
SUBSCRIBER's client. True
when the client took it within the write deadline; NIL when it did not, or has
gone, which is the client's doing and not reported."
  ;; The line is made outside the handler: a stream error there is a fault.
  (let ((line (event-line event instant #'local-offset actor)))
    (handler-case (progn (write-reply-line (subscriber-server subscriber)
                                           (subscriber-stream subscriber)
                                           line)
                         t)
      ((or sb-sys:deadline-timeout stream-error) () nil))))

(defun write-change (subscriber change)
  "Write the events of CHANGE, a list (INSTANT OLD NEW) of when it was queued and
two snapshots, that SUBSCRIBER wants. True when the client took them all."
  (destructuring-bind (instant old new) change
    (loop for event in (change-events old new)
          always (or (not (wanted-event-p event (subscriber-events subscriber)))
                     (write-event subscriber event instant
                                  (change-actor old new))))))

(defun write-changes (subscriber)
  "Write what SUBSCRIBER's queue gives until it is closed or the client takes no
more. A queue closed as finishing has the stopping event written last."
  (loop
    (multiple-value-bind (changes reason)
        (change-queue-take (subscriber-queue subscriber))
      (unless (loop for change in changes
                    always (write-change subscriber change))
        (return))
      ;; The reason is the one this take answered: the queue can close, or be
      ;; filled, while its changes are written.
      (when (eq reason :finishing)
        (write-event subscriber '(:stopping) (clock-instant)))
      (when reason (return)))))

;;; What the WM thread does for a subscriber

(defun state-queueing-subscriber (wm queue)
  "A state subscriber of WM that puts each change into QUEUE, as WRITE-CHANGE reads
it, and removes itself from WM when the put finds QUEUE closed, or closes it. On
the WM thread: no I/O, no wait but for QUEUE's lock, and no nonlocal exit."
  (let ((subscriber nil))
    (setf subscriber
          (lambda (old new)
            (unless (change-queue-put queue (list (clock-instant) old new))
              (remove-state-subscriber wm subscriber))))))

;;; The thread

(defun listed-subscribers (server)
  "The subscribers on SERVER's list now."
  (sb-thread:with-mutex ((control-server-lock server))
    (control-server-subscribers server)))

(defun remove-subscriber (subscriber)
  "Take SUBSCRIBER off its server's list, under the server's lock."
  (let ((server (subscriber-server subscriber)))
    (sb-thread:with-mutex ((control-server-lock server))
      (setf (control-server-subscribers server)
            (remove subscriber (control-server-subscribers server) :test #'eq)))))

(defun release-subscriber (subscriber)
  "Give up all that SUBSCRIBER holds. A fault in one step is reported, and skips
no other."
  (call-contained "closing a subscriber's queue"
                  (lambda ()
                    (change-queue-close (subscriber-queue subscriber) :ended)))
  ;; Before either descriptor is closed: stop may shut down the socket of any
  ;; subscriber listed, and a closed number can already belong to something else.
  (call-contained "removing a subscriber"
                  (lambda () (remove-subscriber subscriber)))
  ;; Aborted: a flush here would wait on a client that is not reading.
  (call-contained "closing a subscriber's stream"
                  (lambda () (close (subscriber-stream subscriber) :abort t)))
  (call-contained "closing a subscriber's socket"
                  (lambda ()
                    (sb-bsd-sockets:socket-close (subscriber-socket subscriber)))))

(defun start-subscriber (subscriber)
  "Start SUBSCRIBER's thread and put SUBSCRIBER on its server's list; return it.
The caller holds the server's lock, so the thread cannot leave the list before it
is on it. A thread that cannot be started leaves the list as it was. From here
only the thread closes the stream and the socket. It reports to the stream that is
*ERROR-OUTPUT* now."
  (setf (subscriber-thread subscriber)
        (make-reporting-thread
         "orrery subscriber"
         (lambda ()
           (unwind-protect
                (call-contained "an event stream"
                                (lambda () (write-changes subscriber)))
             (release-subscriber subscriber)))))
  (push subscriber (control-server-subscribers (subscriber-server subscriber)))
  subscriber)

;;; The stop

(defun join-subscribers (subscribers timeout)
  "Wait until the threads of SUBSCRIBERS have ended, TIMEOUT seconds at most for
all of them together."
  (loop with deadline = (deadline-after timeout)
        for subscriber in subscribers
        for left = (seconds-until deadline)
        while (plusp left)
        do (sb-thread:join-thread (subscriber-thread subscriber)
                                  :timeout left :default nil)))

(defun shut-down-listed-subscribers (server)
  "Shut down the connections of the subscribers SERVER still lists; true when there
were any. Under the lock, and not closed, for SHUT-DOWN-SERVED-CONNECTION's
reasons: a subscriber leaves the list before its thread closes the descriptor."
  (sb-thread:with-mutex ((control-server-lock server))
    (dolist (subscriber (control-server-subscribers server)
                        (control-server-subscribers server))
      (ignore-errors
       (sb-bsd-sockets:socket-shutdown (subscriber-socket subscriber) :direction :io)))))

(defun finish-subscribers (server)
  "End SERVER's subscribers, once no more can be added: each writes what its queue
holds, then stopping. They have the join floor for it. True when all have left the
list by then; NIL when the connections of the rest had to be shut down. The lock is not held while waiting:
a subscriber's thread takes it to leave the list."
  (let ((subscribers (listed-subscribers server)))
    (dolist (subscriber subscribers)
      (change-queue-close (subscriber-queue subscriber) :finishing))
    (join-subscribers subscribers (control-server-join-floor server))
    (not (shut-down-listed-subscribers server))))
