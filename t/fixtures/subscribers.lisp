;;;; Subscriber fixtures: a subscriber on a connected local pair and the machine's time zone.

(in-package #:orrery/tests)

(defparameter *blocking-title-length* 40000
  "Characters in a title whose line cannot pass the writer's buffer until read.")

(defstruct subscriber-fixture "The subscriber of a test and its client's socket and stream."
  (subscriber nil) (client-socket nil) (client-stream nil))

(defun start-subscriber-under-lock (subscriber)
  "Start SUBSCRIBER with its server's lock held, as the accepting thread does."
  (sb-thread:with-mutex ((control-server-lock (subscriber-server subscriber)))
    (start-subscriber subscriber)))

(defun call-with-subscriber-fixture
    (function &key (write-deadline 1) (queue-limit 10) (events nil))
  "Call FUNCTION with a subscriber fixture on a connected local pair, its queue
ready to fill before start; end a thread left alive."
  (call-with-connected-pair
   (lambda (accepted client)
     (setf (sb-bsd-sockets:sockopt-send-buffer accepted) 4096)
     (let ((server (make-control-server :write-deadline write-deadline))
           (queue (make-change-queue queue-limit))
           (stream nil) (client-stream nil) (subscriber nil))
       (unwind-protect
            (progn
              (setf (sb-bsd-sockets:non-blocking-mode accepted) t
                    stream (connection-stream accepted)
                    client-stream (sb-bsd-sockets:socket-make-stream
                                   client :input t :output t :element-type 'character
                                          :external-format :utf-8 :buffering :full)
                    subscriber (make-subscriber :server server :socket accepted :stream stream
                                                :queue queue :events events))
              (funcall function (make-subscriber-fixture :subscriber subscriber
                                                         :client-socket client
                                                         :client-stream client-stream)))
         (when (and subscriber (subscriber-thread subscriber))
           (result-of (subscriber-thread subscriber)))
         (when stream (ignore-errors (close stream :abort t)))
         (when client-stream (ignore-errors (close client-stream :abort t))))))))

(defmacro with-subscriber-fixture ((fixture queue &rest options) &body body)
  "Run BODY with FIXTURE and QUEUE, a subscriber fixture and its queue."
  `(call-with-subscriber-fixture
    (lambda (,fixture)
      (let ((,queue (subscriber-queue (subscriber-fixture-subscriber ,fixture))))
        ,@body))
    ,@options))

(defun await-readable-byte (fixture &key (timeout 2))
  "True when the client end of FIXTURE has a byte to read within TIMEOUT."
  (sb-sys:wait-until-fd-usable (sb-bsd-sockets:socket-file-descriptor
                                (subscriber-fixture-client-socket fixture))
                               :input timeout))

(defun read-lines-to-end (stream &key (timeout 2))
  "The complete lines STREAM yields up to the end of input within TIMEOUT."
  (let ((lines '()))
    (handler-case
        (sb-sys:with-deadline (:seconds timeout)
          (loop (multiple-value-bind (line missing-newline-p) (read-line stream nil nil)
                  (when (null line) (return))
                  (unless missing-newline-p (push line lines)))))
      (stream-error () nil)
      (sb-sys:deadline-timeout () (error "Nothing to read within ~A seconds." timeout)))
    (nreverse lines)))

(defun line-event-and-ts (line)
  "The event name and ts of LINE, parsed."
  (let ((object (decoded-line line)))
    (list (gethash "event" object) (gethash "ts" object))))

(defun local-time-text (instant)
  "INSTANT as the machine's local time, with its offset."
  (time-text instant (local-offset instant)))

(defun title-change (instant &optional (title "a new title"))
  "A change at INSTANT giving window A the title TITLE."
  (let ((base (event-snapshot)))
    (list instant base (with-event-window base 'a :title title))))

(defun blocking-change (instant)
  "A change at INSTANT whose event line is larger than the writer's send buffer."
  (title-change instant (make-string *blocking-title-length* :initial-element #\x)))

(defun check-left-behind (fixture)
  "Check what FIXTURE's subscriber left behind when its thread ended."
  (let* ((subscriber (subscriber-fixture-subscriber fixture))
         (thread (subscriber-thread subscriber))
         (queue (subscriber-queue subscriber)))
    (is (and thread (not (eq :hung (result-of thread)))) "the subscriber thread did not end")
    (is (null (control-server-subscribers (subscriber-server subscriber))) "the server still lists it")
    (is (null (change-queue-put queue :left-behind)) "a put after the end succeeded")
    (is (not (open-stream-p (subscriber-stream subscriber))) "the stream is still open")
    (is (not (sb-bsd-sockets:socket-open-p (subscriber-socket subscriber))) "the socket is still open")))

(defun run-to-end (fixture &key (start #'start-subscriber-under-lock) while-blocked
                             (parse #'line-event-and-ts))
  "START FIXTURE's subscriber, call WHILE-BLOCKED once a line has begun to
arrive, read to the end and check what is left behind. Answer each line as PARSE
gives it, (name ts) by default, and what was reported, as two values."
  (call-capturing-report
   (lambda ()
     (funcall start (subscriber-fixture-subscriber fixture))
     (when while-blocked
       (is-true (await-readable-byte fixture) "the subscriber wrote nothing")
       (funcall while-blocked))
     (let ((lines (read-lines-to-end (subscriber-fixture-client-stream fixture))))
       (check-left-behind fixture)
       (mapcar parse lines)))))

(defun call-with-time-zone (zone function)
  "Call FUNCTION with TZ set to ZONE in this image, restoring TZ and tzset."
  (let ((old (uiop:getenv "TZ")))
    (flet ((set-zone (value)
             (if value (sb-posix:setenv "TZ" value 1) (sb-posix:unsetenv "TZ"))
             (cffi:foreign-funcall "tzset" :void)))
      (unwind-protect (progn (set-zone zone) (funcall function))
        (set-zone old)))))

(defmacro with-time-zone ((zone) &body body)
  "Run BODY with TZ set to ZONE in this image."
  `(call-with-time-zone ,zone (lambda () ,@body)))

(defun date-time-text (instant zone)
  "INSTANT, milliseconds since the Unix epoch, as date prints it in ZONE."
  (multiple-value-bind (seconds milliseconds) (floor instant 1000)
    (multiple-value-bind (exit out err)
        (run-bounded "date"
                     (list "-d" (format nil "@~D.~3,'0D" seconds milliseconds) "+%FT%T.%3N%:z")
                     :environment (list (cons "TZ" zone)))
      (unless (eql 0 exit) (error "date failed with ~S: ~A" exit err))
      (string-right-trim '(#\Newline) out))))

(defun subscribe-line (events)
  "The request line that subscribes to EVENTS, event names; to all when NIL."
  (let ((request (make-hash-table :test 'equal)))
    (setf (gethash "cmd" request) "subscribe")
    (when events
      (setf (gethash "events" request) (coerce events 'vector)))
    (com.inuoe.jzon:stringify request)))

(defmacro with-event-stream ((stream server &rest events) &body body)
  "Run BODY with STREAM a client of SERVER that has asked for EVENTS, event names;
for every event when none is given."
  `(with-socket-client (,stream (control-server-path ,server))
     (write-line (subscribe-line (list ,@events)) ,stream)
     (finish-output ,stream)
     ,@body))

(defun next-event (stream &key (timeout 5))
  "The next event line STREAM sends, decoded, or NIL at the end of input."
  (let ((line (read-reply-line stream :timeout timeout)))
    (and line (decoded-line line))))
