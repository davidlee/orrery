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

(defun await-readable-byte (stream &key (timeout 2))
  "True when the connection of STREAM, a client's, has a byte to read within
TIMEOUT. What STREAM has buffered does not count."
  (sb-sys:wait-until-fd-usable (sb-sys:fd-stream-fd stream) :input timeout))

(defun read-lines-to-end (stream &key (timeout 5))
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

(defun read-events-to-end (stream)
  "The event lines STREAM sends up to the end of input, parsed."
  (mapcar #'decoded-line (read-lines-to-end stream)))

(defun event-name (event)
  "The event name of EVENT, a decoded line, or NIL."
  (and (hash-table-p event) (gethash "event" event)))

(defun fact (object &rest keys)
  "The value under KEYS, one inside the other, in OBJECT, a decoded object; NIL
when one of them is null or absent."
  (loop for key in keys
        for value = (gethash key object) then (gethash key value)
        when (member value '(nil null)) return nil
        finally (return value)))

(defun read-event-names (stream)
  "The names of the events STREAM sends up to the end of input."
  (mapcar #'event-name (read-events-to-end stream)))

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
       (is-true (await-readable-byte (subscriber-fixture-client-stream fixture)) "the subscriber wrote nothing")
       (funcall while-blocked))
     (let ((lines (read-lines-to-end (subscriber-fixture-client-stream fixture))))
       (check-left-behind fixture)
       (mapcar parse lines)))))

(defun call-with-time-zone (zone function)
  "Call FUNCTION with TZ set to ZONE in this image, restoring TZ and tzset."
  (flet ((read-zone () (cffi:foreign-funcall "tzset" :void)))
    (unwind-protect (with-environment-variable ("TZ" zone)
                      (read-zone)
                      (funcall function))
      (read-zone))))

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

(defun ask-for-events (stream events)
  "Send the request for EVENTS, as SUBSCRIBE-LINE has it, on STREAM."
  (write-line (subscribe-line events) stream)
  (finish-output stream))

(defun call-with-event-stream (server events function)
  "Call FUNCTION with the stream of a client of SERVER that has asked for EVENTS,
event names; for every event when NIL."
  (with-socket-client (stream (control-server-path server))
    (ask-for-events stream events)
    (funcall function stream)))

(defmacro with-event-stream ((stream server &rest events) &body body)
  "Run BODY with STREAM as CALL-WITH-EVENT-STREAM gives it for EVENTS."
  `(call-with-event-stream ,server (list ,@events) (lambda (,stream) ,@body)))

(defun call-with-event-streams (count server function)
  "Call FUNCTION with a list of the streams of COUNT clients of SERVER, each of
which has asked for every event."
  (if (zerop count)
      (funcall function '())
      (with-event-stream (stream server)
        (call-with-event-streams (1- count) server
                                 (lambda (streams) (funcall function (cons stream streams)))))))

(defun next-event (stream &key (timeout 5))
  "The next event line STREAM sends, decoded, or NIL at the end of input."
  (let ((line (read-reply-line stream :timeout timeout)))
    (and line (decoded-line line))))

(defun await-subscribers (server count)
  "Wait until SERVER lists COUNT subscribers, and answer them; NIL when that does
not happen in time."
  (wait-for (lambda ()
              (let ((subscribers (listed-subscribers server)))
                (and (= count (length subscribers)) subscribers)))
            :interval 0.005))

(defun queued-changes (queue)
  "What QUEUE holds, oldest first, left in place."
  (reverse (orrery.model::change-queue-changes queue)))

(defun publish-first-state ()
  "Have the running WM publish a state, so that a subscriber added from here on has its
snapshot at once: the call that adds it runs in a later sequence, and this one's ends
with the publish. A stop that came before any publish would give it stopping alone."
  (call-in-wm (constantly nil)))

(defun change-title (window title)
  "Give WINDOW of the running WM the title TITLE, and return once every state
subscriber has been given the change: the second call runs in a later sequence, and
the first one's ends with the publish."
  (call-in-wm (lambda () (setf (window-title window) title)))
  (call-in-wm (constantly nil)))

(defun wm-state-subscriber-count (wm)
  "How many state subscribers WM has now, read through CALL-IN-WM."
  (call-in-wm (lambda () (length (wm-state-subscribers wm)))))

(defun end-direction (stream direction)
  "Close one side of the connection of STREAM, a client's: :INPUT or :OUTPUT."
  (cffi:foreign-funcall "shutdown" :int (sb-sys:fd-stream-fd stream)
                                   :int (ecase direction (:input 0) (:output 1))
                                   :int))

(defun begin-long-line (window stream)
  "Give WINDOW a title whose line cannot be written whole before STREAM, a client's,
is read, and return once the subscriber's thread is inside that write."
  (change-title window (make-string (* 2 (socket-buffer-capacity)) :initial-element #\x))
  (is-true (await-readable-byte stream) "the long line did not begin"))

(defun open-descriptor-count ()
  "How many descriptors this process has open, from /proc/self/fd."
  (let ((directory (sb-posix:opendir "/proc/self/fd")))
    (unwind-protect
         (loop for entry = (sb-posix:readdir directory)
               until (sb-alien:null-alien entry)
               for name = (sb-posix:dirent-name entry)
               unless (member name '("." "..") :test #'string=)
                 count t)
      (sb-posix:closedir directory))))

(defun call-leaving-nothing (server function)
  "Call FUNCTION, in which clients of SERVER come and go and which may stop SERVER,
then check that SERVER lists no subscriber and serves no connection, and that no
thread and no descriptor is left over. Answer FUNCTION's value."
  (flet ((listener-count ()
           (if (sb-bsd-sockets:socket-open-p (control-server-listener server)) 1 0)))
    (let* ((threads (sb-thread:list-all-threads))
           (others (- (open-descriptor-count) (listener-count)))
           (value (funcall function)))
      (flet ((new-threads ()
               (set-difference (sb-thread:list-all-threads) threads))
             (new-descriptors ()
               (- (open-descriptor-count) (listener-count) others)))
        ;; Awaited: the client can see the end before the accepting thread's
        ;; cleanup is over.
        (is-eventually (null (listed-subscribers server)) "a subscriber is listed")
        (is-eventually (null (orrery.session::served-connection server))
                       "the server still serves a connection")
        (is-eventually (null (new-threads)) "threads left: ~S" (new-threads))
        (is-eventually (zerop (new-descriptors)) "~D descriptors left" (new-descriptors)))
      value)))

(defmacro leaving-nothing ((server) &body body)
  "Run BODY as CALL-LEAVING-NOTHING does for SERVER."
  `(call-leaving-nothing ,server (lambda () ,@body)))

(defun check-no-state-subscriber (wm window)
  "Publish a change of WINDOW's title, and check that WITH-SAVED-WM's recorder is
then WM's only state subscriber."
  (change-title window (concatenate 'string (window-title window) "!"))
  (is (= 1 (wm-state-subscriber-count wm)) "a state subscriber is left"))

(defun check-failed-subscribe (server err)
  "Check that a client that subscribes to SERVER gets the error ERR and the end of
the connection, that nothing is left of it, and that the next request is answered."
  (leaving-nothing (server)
    (with-event-stream (stream server)
      (is (equal (list err) (mapcar #'err-of (read-events-to-end stream))))))
  ;; A request that needs no WM.
  (is (equal "unknown-command" (err-of (exchange server (request-line "no-such-command"))))))

(defun stop-and-report (server)
  "Stop SERVER; answer a list of whether it settled and what it reported."
  (multiple-value-list
   (call-capturing-report (lambda () (stop-control-socket server)))))

(defun stopping-thread (server)
  "A thread whose value is STOP-AND-REPORT's for SERVER."
  (sb-thread:make-thread #'stop-and-report :arguments (list server)
                                           :name "orrery test stop"))

(defun call-with-subscribe-in-flight (server stream function)
  "Hold the WM, ask for events on STREAM, a client's of SERVER, and call FUNCTION
once the accepting thread has posted its call to the WM and waits for it. The WM
goes on afterwards."
  (let ((waiting (sb-thread:make-semaphore)))
    (with-held-wm
      (with-steps-before ((orrery.session::await (&rest arguments)
                            (declare (ignore arguments))
                            ;; The test's own calls wait there too.
                            (when (eq sb-thread:*current-thread*
                                      (control-server-thread server))
                              (sb-thread:signal-semaphore waiting))))
        (ask-for-events stream '())
        (is-true (sb-thread:wait-on-semaphore waiting :timeout 10)
                 "the accepting thread made no call")
        (funcall function)))))
