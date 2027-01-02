;;;; Subscriber thread tests: the lines it writes and every way it ends.

(in-package #:orrery/tests)

(def-suite* subscribers :in :unit)

(test a-finishing-queue-ends-with-stopping
  "A finishing close writes the queued changes after the line in progress, then stopping."
  (with-subscriber-fixture (fixture queue :write-deadline 2)
    (let ((base (event-snapshot))
          (server (subscriber-server (subscriber-fixture-subscriber fixture))))
      (change-queue-put queue (blocking-change 1796629000000))
      (let ((events
              (run-to-end fixture :while-blocked
                (lambda ()
                  (is-true (sb-thread:with-mutex ((control-server-lock server) :wait-p nil)
                             t)
                           "the server's lock was held across a write")
                  (change-queue-put queue (title-change 1796629100000 "second title"))
                  (change-queue-put queue (list 1796629200000 base
                                                (snapshot-with base :keyboard (keyboard-literal :window 'b))))
                  (change-queue-close queue :finishing)))))
        (is (equal '("window_title" "window_title" "focus" "stopping") (mapcar #'first events))
            "events ~S" events)
        (is (equal (mapcar #'local-time-text '(1796629000000 1796629100000 1796629200000))
                   (mapcar #'second (butlast events)))
            "ts ~S" events)))))

(test a-finishing-queue-with-no-change-gives-only-stopping
  "A finishing close with no change gives stopping alone, waited on or already closed."
  (flet ((check (fixture &rest options)
           (let ((events (apply #'run-to-end fixture options)))
             (is (equal '("stopping") (mapcar #'first events)) "events ~S" events))))
    (with-subscriber-fixture (fixture queue)
      (check fixture
             :start (lambda (subscriber)
                      (result-of
                       (waiting-thread queue
                                       (lambda () (start-subscriber-under-lock subscriber))))
                      (change-queue-close queue :finishing))))
    (with-subscriber-fixture (fixture queue)
      (change-queue-close queue :finishing)
      (check fixture))))

(test stopping-has-the-time-it-is-written
  "Stopping has the clock's time when written, not the last change's or the start's."
  (with-subscriber-fixture (fixture queue)
    (let ((clock 1796629001000))
      (change-queue-put queue (title-change 1796629000000))
      (call-with-definitions
       (list (cons 'clock-instant (lambda () clock)))
       (lambda ()
         (let ((events (run-to-end fixture
                                   :while-blocked
                                   (lambda ()
                                     (read-reply-line
                                      (subscriber-fixture-client-stream fixture))
                                     (setf clock 1796629002000)
                                     (change-queue-close queue :finishing)))))
           (is (equal (list (list "stopping" (local-time-text 1796629002000))) events)
               "events ~S" events)))))))

(test a-line-past-its-deadline
  "A line past its deadline ends the thread with no stopping and no report."
  (with-subscriber-fixture (fixture queue :write-deadline 0.2)
    (let ((calls 0) (real (symbol-function 'orrery.session::write-reply-line)))
      (change-queue-put queue (blocking-change 1796629000000))
      (change-queue-put queue (title-change 1796629100000 "second title"))
      (multiple-value-bind (events report)
          (call-with-definitions
           (list (cons 'orrery.session::write-reply-line
                       (lambda (&rest arguments) (incf calls) (apply real arguments))))
           (lambda ()
             (run-to-end fixture :while-blocked
               (lambda ()
                 (change-queue-close queue :finishing)
                 (is (not (eq :hung (result-of (subscriber-thread
                                                (subscriber-fixture-subscriber fixture)))))
                     "thread did not end")))))
        (is (= 1 calls) "calls ~D" calls)
        (is (string= "" report) "report ~S" report)
        (is (null events) "lines ~S" events)))))

(test an-overflowed-queue
  "An overflow while blocked in a line lets that line finish, then ends without stopping or report."
  (with-subscriber-fixture (fixture queue :queue-limit 2 :write-deadline 2)
    (change-queue-put queue (blocking-change 1796629000000))
    (multiple-value-bind (events report)
        (run-to-end fixture :while-blocked
          (lambda ()
            (is-true (change-queue-put queue (title-change 1796629100000 "second title"))
                     "first change overflowed")
            (is-false (change-queue-put queue (title-change 1796629200000 "third title"))
                      "queue did not overflow")))
      (is (string= "" report) "report ~S" report)
      (is (equal (list (list "window_title" (local-time-text 1796629000000))) events) "events ~S" events))))

(test an-overflow-before-the-first-take-gives-no-line
  "An overflow before the first take ends the thread with no line and no report."
  (with-subscriber-fixture (fixture queue :queue-limit 2)
    (is-true (change-queue-put queue (title-change 1796629000000 "one")) "first overflowed")
    (is-false (change-queue-put queue (title-change 1796629100000 "two")) "queue did not overflow")
    (multiple-value-bind (events report) (run-to-end fixture)
      (is (string= "" report) "report ~S" report)
      (is (null events) "lines ~S" events))))

(test a-client-that-has-gone
  "A client that closed its socket ends the thread at the next write with no report."
  (with-subscriber-fixture (fixture queue)
    (change-queue-put queue (title-change 1796629000000))
    (sb-bsd-sockets:socket-close (subscriber-fixture-client-socket fixture))
    (multiple-value-bind (events report) (run-to-end fixture)
      (is (string= "" report) "report ~S" report)
      (is (null events) "lines ~S" events))))

(defun check-a-fault-is-reported (bad-change)
  "Run a good change then BAD-CHANGE: one report line, only the good line, and cleanup."
  (with-subscriber-fixture (fixture queue :write-deadline 2)
    (change-queue-put queue (title-change 1796629000000 "good title"))
    (change-queue-put queue (funcall bad-change))
    (change-queue-close queue :finishing)
    (multiple-value-bind (events report) (run-to-end fixture)
      (is (= 1 (length (report-lines report))) "report ~S" report)
      (is (equal '("window_title") (mapcar #'first events)) "events ~S" events))))

(test a-fault-in-working-out-events-is-reported
  "A fault working out events reports one line, ends, and writes no stopping."
  (check-a-fault-is-reported (lambda () (list 1796629100000 (event-snapshot) :not-a-snapshot))))

(test a-fault-in-encoding-is-reported
  "A fault encoding an event reports one line, ends, and writes no stopping."
  (check-a-fault-is-reported
   (lambda ()
     (let ((base (event-snapshot)))
       (list 1796629100000 nil (snapshot-with base :run (run-literal :started "not a number")))))))

(defclass cleanup-recording-stream (sb-gray:fundamental-character-output-stream)
  ((record :initarg :record :reader cleanup-recording-stream-record)))

(defclass cleanup-recording-socket ()
  ((record :initarg :record :reader cleanup-recording-socket-record)))

(defmethod close ((stream cleanup-recording-stream) &key abort)
  (funcall (cleanup-recording-stream-record stream) (list :stream abort)))

(defmethod sb-bsd-sockets:socket-close ((socket cleanup-recording-socket) &key abort)
  (declare (ignore abort))
  (funcall (cleanup-recording-socket-record socket) (list :socket)))

(defun call-with-cleanup-records (record function)
  "Call FUNCTION with CHANGE-QUEUE-CLOSE and REMOVE-SUBSCRIBER recording their steps."
  (let ((real-close (symbol-function 'change-queue-close))
        (real-remove (symbol-function 'remove-subscriber)))
    (call-with-definitions
     (list (cons 'change-queue-close (lambda (queue reason)
                                       (funcall record (list :queue reason)) (funcall real-close queue reason)))
           (cons 'remove-subscriber (lambda (subscriber)
                                      (funcall record (list :list)) (funcall real-remove subscriber))))
     function)))

(defun cleanup-steps (failing)
  "The cleanup steps when the queue overflowed before start, FAILING signaling if non-NIL,
and what was reported, as two values."
  (let* ((server (make-control-server :write-deadline 1))
         (queue (make-change-queue 1))
         (steps '())
         (record (lambda (step)
                   (push step steps)
                   (when (eq (first step) failing)
                     (error "cleanup step ~S signals" step))))
         (stream (make-instance 'cleanup-recording-stream :record record))
         (socket (make-instance 'cleanup-recording-socket :record record))
         (subscriber (make-subscriber :server server :socket socket :stream stream :queue queue)))
    (change-queue-put queue :change)
    (call-capturing-report
     (lambda ()
       (call-with-cleanup-records record
         (lambda ()
           (sb-thread:with-mutex ((control-server-lock server)) (start-subscriber subscriber))
           (result-of (subscriber-thread subscriber))
           (reverse steps)))))))

(test a-fault-in-one-cleanup-step-skips-no-other
  "The cleanup is queue, list, stream with :abort true and socket, each guarded, a fault reported."
  (dolist (failing '(nil :queue :list :stream :socket))
    (multiple-value-bind (steps report) (cleanup-steps failing)
      (is (equal '((:queue :ended) (:list) (:stream t) (:socket)) steps)
          "with ~S failing the cleanup steps were ~S" failing steps)
      (is (= (if failing 1 0) (length (report-lines report)))
          "with ~S failing the report was ~S" failing report))))

(test an-ending-subscriber-alone-leaves-the-list
  "Only the subscriber named leaves the list, and only under the server's lock."
  (let* ((server (make-control-server))
         (subscribers (loop repeat 3 collect (make-subscriber :server server)))
         (leaving (second subscribers)))
    (setf (control-server-subscribers server) subscribers)
    ;; The lock is not recursive: taking it again in one thread signals.
    (signals error
      (sb-thread:with-mutex ((control-server-lock server))
        (remove-subscriber leaving)))
    (remove-subscriber leaving)
    (is (equal (list (first subscribers) (third subscribers))
               (control-server-subscribers server)))))

(test snapshot-and-stopping-arrive-whatever-events-names
  "Snapshot and stopping are sent whatever events names."
  (with-subscriber-fixture (fixture queue :events '("focus"))
    (let* ((base (event-snapshot))
           (changed (snapshot-with (with-event-window base 'a :title "a new title")
                                   :keyboard (keyboard-literal :window 'b))))
      (change-queue-put queue (list 1796629000000 nil base))
      (change-queue-put queue (list 1796629100000 base changed))
      (change-queue-close queue :finishing)
      (let ((events (run-to-end fixture)))
        (is (equal '("snapshot" "focus" "stopping") (mapcar #'first events)) "events ~S" events)
        (is (equal (local-time-text 1796629000000) (second (first events))) "snapshot ts ~S" events)
        (is (equal (local-time-text 1796629100000) (second (second events))) "focus ts ~S" events)))))

(test the-events-of-one-change-share-a-ts
  "All events of one change carry its queued instant, whatever clock-instant says."
  (with-subscriber-fixture (fixture queue)
    (let* ((base (event-snapshot))
           (first-new (snapshot-with
                       (with-event-window (with-event-context base "ctxb" :name "chat")
                         'a :title "a new title")
                       :keyboard (keyboard-literal :window 'b)))
           (second-new (with-event-window base 'a :title "another title")))
      (change-queue-put queue (list 1796629000000 base first-new))
      (change-queue-put queue (list 1796629100000 base second-new))
      (change-queue-close queue :finishing)
      (let ((events
              (call-with-definitions (list (cons 'clock-instant (lambda () 1796629333000)))
                (lambda () (run-to-end fixture)))))
        (is (equal '("context_renamed" "window_title" "focus" "window_title" "stopping")
                   (mapcar #'first events))
            "events ~S" events)
        (is (equal (mapcar #'local-time-text
                           (list 1796629000000 1796629000000 1796629000000 1796629100000))
                   (mapcar #'second (butlast events)))
            "change times ~S" events)
        (is (equal (local-time-text 1796629333000) (second (car (last events))))
            "stopping time ~S" events)))))

(test a-time-has-the-machines-offset
  "Times carry the machine's own offset, daylight saving included, as date prints it."
  (let ((january 1768478400000) (july-start 1784116800000) (july 1784548800000))
    (dolist (case (list (list "CET-1CEST,M3.5.0,M10.5.0/3"
                              "2026-01-15T13:00:00.000+01:00"
                              "2026-07-15T14:00:00.000+02:00"
                              "2026-07-20T14:00:00.000+02:00")
                        (list "NST3:30NDT,M3.2.0,M11.1.0"
                              "2026-01-15T08:30:00.000-03:30"
                              "2026-07-15T09:30:00.000-02:30"
                              "2026-07-20T09:30:00.000-02:30")))
      (destructuring-bind (zone january-text started-text july-text) case
        (with-time-zone (zone)
          (with-subscriber-fixture (fixture queue)
            (let* ((base (event-snapshot))
                   (snapshot (snapshot-with base :run (run-literal :started july-start))))
              (change-queue-put queue (list january nil snapshot))
              (change-queue-put queue (list july base (with-event-window base 'a :title "july title")))
              (change-queue-close queue :finishing)
              (let ((lines (run-to-end fixture :parse #'decoded-line))
                    (texts (list january-text started-text july-text)))
                (is (= 3 (length lines)) "line count ~S" (length lines))
                (when (= 3 (length lines))
                  (is (equal texts (list (gethash "ts" (first lines))
                                         (gethash "started" (first lines))
                                         (gethash "ts" (second lines))))
                      "the lines were ~S" lines))
                (is (equal texts (mapcar (lambda (instant) (date-time-text instant zone))
                                         (list january july-start july)))
                    "date disagrees")))))))))

(test a-slow-steady-client-gets-the-whole-batch
  "A slow steady client gets a batch that takes longer than the deadline, whole."
  (with-subscriber-fixture (fixture queue :write-deadline 0.5)
    (let ((instants (loop for index below 7 collect (+ 1796629000000 (* index 1000))))
          (lines '()))
      (dolist (instant instants)
        (change-queue-put queue (blocking-change instant)))
      (flet ((read-slowly ()
               (dolist (instant instants)
                 (declare (ignore instant))
                 (sleep 0.1)
                 (push (read-reply-line (subscriber-fixture-client-stream fixture))
                       lines))
               (change-queue-close queue :finishing)))
        (multiple-value-bind (events elapsed)
            (call-timed (lambda () (run-to-end fixture :while-blocked #'read-slowly)))
          (is (> elapsed 0.5) "the batch took ~A s" elapsed)
          (is (equal '("stopping") (mapcar #'first events)) "then ~S" events)))
      (is (equal (mapcar (lambda (instant)
                           (list "window_title" (local-time-text instant)))
                         instants)
                 (mapcar (lambda (line) (and line (line-event-and-ts line)))
                         (reverse lines)))
          "~D lines arrived" (count-if #'identity lines)))))

;;; A control socket's subscribers

(test a-title-change-reaches-a-subscriber
  "A subscriber gets a snapshot first, then a window_title for a title change."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table))
        (with-event-stream (stream server)
          (let ((first (next-event stream)))
            (is (equal "snapshot" (event-name first)) "first line ~S" first)
            (is (null (err-of first)) "a reply came before the snapshot: ~S" first))
          (change-title a "a new title")
          (let* ((line (next-event stream))
                 (window (and (hash-table-p line) (gethash "window" line))))
            (is (equal "window_title" (event-name line)) "next line ~S" line)
            (is (equal "a new title"
                       (and (hash-table-p window) (gethash "title" window)))
                "window ~S" window)))))))

(test subscribers-and-requests-are-served-at-once
  "Requests are answered while subscribers stay open, and each gets only its events."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table))
        (with-event-stream (all-one server)
          (with-event-stream (all-two server)
            (with-event-stream (focus server "focus")
              (dolist (stream (list all-one all-two focus))
                (is (equal "snapshot" (event-name (next-event stream)))))
              (let ((clients (loop repeat 4 collect (client-thread server (request-line "fine")))))
                (dolist (client clients)
                  (let ((reply (sb-thread:join-thread client :timeout 10 :default :hung)))
                    (is-true (succeeded-p reply) "reply ~S" reply))))
              (change-title a "a new title")
              (dolist (stream (list all-one all-two))
                (is (equal "window_title" (event-name (next-event stream)))))
              (is-true (stop-control-socket server))
              (let ((events (read-events-to-end focus)))
                (is (equal '("stopping") (mapcar #'event-name events))
                    "the focus subscriber got ~S" events)))))))))

(test a-subscriber-from-before-the-first-publish
  "A held WM gives a subscriber the snapshot of the first publish, at its time."
  (with-clock (clock-instant clock 1796629000000)
    (with-saved-wm (wm a b calls :held-p t)
      (with-running-wm (wm)
        (with-control-socket (server :table (fine-table))
          (with-event-stream (stream server)
            (is-true (await-subscribers server 1) "the subscriber was not listed")
            (setf clock 1796629100000)
            (release-restore-hold wm)
            (let ((snapshot (next-event stream)))
              (is (equal "snapshot" (event-name snapshot)) "line ~S" snapshot)
              (is (equal (local-time-text 1796629100000)
                         (and (hash-table-p snapshot) (gethash "ts" snapshot)))
                  "snapshot ~S" snapshot))))))))

(test a-later-subscriber-has-a-later-ts
  "A later subscriber's snapshot has its own later time, with no change between."
  (with-clock (clock-instant clock 1796629000000)
    (with-saved-wm (wm a b calls)
      (with-running-wm (wm)
        (with-control-socket (server :table (fine-table))
          (with-event-stream (early server)
            (let ((first (next-event early)))
              (is (equal "snapshot" (event-name first)) "line ~S" first)
              (setf clock 1796629100000)
              (with-event-stream (late server)
                (let ((second (next-event late)))
                  (is (equal "snapshot" (event-name second)) "line ~S" second)
                  (is (equal (local-time-text 1796629000000)
                             (and (hash-table-p first) (gethash "ts" first)))
                      "first snapshot ~S" first)
                  (is (equal (local-time-text 1796629100000)
                             (and (hash-table-p second) (gethash "ts" second)))
                      "second snapshot ~S" second))))))))))

(test one-subscriber-too-many
  "A subscriber past the limit is refused and the next change still reaches the rest."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table) :subscriber-limit 2)
        (with-event-stream (first server)
          (with-event-stream (second server)
            (is-true (await-subscribers server 2) "two subscribers were not listed")
            (dolist (stream (list first second))
              (is (equal "snapshot" (event-name (next-event stream)))))
            (let ((before (wm-state-subscriber-count wm)))
              (with-event-stream (third server)
                (let* ((lines (read-lines-to-end third))
                       (reply (and lines (decoded-line (first lines)))))
                  (is (= 1 (length lines)) "the third subscriber got ~S" lines)
                  (is (equal "too-many-subscribers" (err-of reply))
                      "reply ~S" reply)))
              (is (= before (wm-state-subscriber-count wm))
                  "the refused subscriber was added to the WM")
              (change-title a "a new title")
              (dolist (stream (list first second))
                (is (equal "window_title" (event-name (next-event stream)))
                    "a subscriber missed the next change")))))))))

(test an-unknown-event-is-named
  "An unknown event is refused with its name, and adds nothing to the WM."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table))
        (let ((before (wm-state-subscriber-count wm)))
          (with-event-stream (stream server "focus" "no-such")
            (let* ((events (read-events-to-end stream))
                   (reply (first events)))
              (is (= 1 (length events)) "lines ~S" events)
              (is (equal "unknown-event" (err-of reply)) "reply ~S" reply)
              (is-true (search "no-such"
                               (or (and (hash-table-p reply) (gethash "message" reply))
                                   ""))
                       "message ~S" reply)))
          (is (= before (wm-state-subscriber-count wm))
              "the refused subscriber was added to the WM"))))))

(test a-malformed-subscribe-is-answered
  "A malformed subscription is answered malformed, and the next request is served."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table))
        (dolist (line '("{\"cmd\":\"subscribe\",\"events\":[]}"
                        "{\"cmd\":\"subscribe\",\"lines\":true}"))
          (is (equal "malformed" (err-of (exchange server line))) "line ~A" line))
        (is-true (succeeded-p (exchange server (request-line "fine"))))))))

(test a-state-subscriber-queues-each-change
  "It queues (nil, the state) at once, or at the first publish, then (old, new),
each with the time of the put."
  (with-clock (clock-instant clock 1)
    (with-saved-wm (wm a b calls)
      (let ((early (make-change-queue 10))
            (late (make-change-queue 10)))
        (add-state-subscriber wm (state-queueing-subscriber wm early))
        (is (null (queued-changes early)) "queued before the first publish")
        (setf clock 2)
        (manage-recorded wm)
        (setf clock 3)
        (add-state-subscriber wm (state-queueing-subscriber wm late))
        (setf clock 4
              (window-title a) "a new title")
        (manage-recorded wm)
        ;; EQUAL compares snapshots as EQ: these are the ones published.
        (destructuring-bind ((none first) (old second)) (funcall calls)
          (declare (ignore none old))
          (is (equal (list (list 2 nil first) (list 4 first second))
                     (queued-changes early)))
          (is (equal (list (list 3 nil first) (list 4 first second))
                     (queued-changes late))))))))

(test a-closed-queue-removes-its-state-subscriber
  "A state subscriber whose put finds the queue closed, or closes it, leaves the WM;
those after it still get the change."
  (with-saved-wm (wm a b calls)
    (flet ((subscribe (queue)
             (add-state-subscriber wm (state-queueing-subscriber wm queue))))
      (let* ((closed (make-change-queue 10))
             (overflowing (make-change-queue 1))
             (open (make-change-queue 10)))
        (subscribe closed)
        (subscribe overflowing)
        (let ((staying (subscribe open)))
          (change-queue-close closed :ended)
          (manage-recorded wm)
          (is (= 1 (length (queued-changes open))) "the last subscriber missed the change")
          (is (equal (list staying) (rest (wm-state-subscribers wm)))
              "the state subscribers after the recorder are ~S"
              (rest (wm-state-subscribers wm))))))))

(test a-server-keeps-its-queue-limit
  "A queue limit of one overflows on the first put, ending the connection with no line."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table) :queue-limit 1)
        (with-event-stream (stream server)
          (is (null (read-lines-to-end stream))
              "the client got a line"))))))

(defun lines-of-a-stop (server stream)
  "Stop SERVER, whose one subscriber reads STREAM, and check that it settles, says
nothing and leaves no subscriber, and that a second stop touches nothing. Answer
the names of the events STREAM then gives."
  (let ((subscribers (await-subscribers server 1)))
    (is-true subscribers "the subscriber was not listed")
    (is (equal '(t "") (stop-and-report server)))
    (is (null (listed-subscribers server)) "the server still lists a subscriber")
    (is (not (sb-bsd-sockets:socket-open-p (control-server-listener server)))
        "the listener is still open")
    (is (notany #'sb-thread:thread-alive-p (mapcar #'subscriber-thread subscribers))
        "the subscriber's thread has not ended"))
  (let* ((path (control-server-path server))
         (replacement (make-bound-socket path :listen t)))
    (unwind-protect
         (progn (is (equal '(t "") (stop-and-report server))
                    "the second stop did not settle")
                (is-true (connectable-p path) "the second stop touched the replacement"))
      (sb-bsd-sockets:socket-close replacement)))
  (read-event-names stream))

(test stopping-is-the-last-line
  "A stop gives what is queued, then stopping: under a WM that runs, and after one
has ended. Before a first publish stopping is the only line."
  (let ((all '("snapshot" "window_title" "stopping")))
    (with-saved-wm (wm a b calls)
      (with-running-wm (wm)
        (with-control-socket (server)
          (with-event-stream (stream server)
            (is-true (await-subscribers server 1))
            (change-title a "a new title")
            (is (equal all (lines-of-a-stop server stream)))))))
    (with-saved-wm (wm a b calls)
      (with-control-socket (server)
        (with-socket-client (stream (control-server-path server))
          (with-running-wm (wm)
            (ask-for-events stream '())
            (is-true (await-subscribers server 1))
            (change-title a "a new title"))
          (is (equal all (lines-of-a-stop server stream))))))
    (with-saved-wm (wm a b calls :held-p t)
      (with-running-wm (wm)
        (with-control-socket (server)
          (with-event-stream (stream server)
            (is (equal '("stopping") (lines-of-a-stop server stream)))))))))

(test a-stop-broken-off-is-finished-by-the-next
  "A stop that unwinds while it waits for the accepting thread (a C-c in a REPL) can
be made again, and the second ends what the first left."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (publish-first-state)
      (with-control-socket (server)
        (with-event-stream (stream server)
          (is-true (await-subscribers server 1))
          (call-with-definitions
           (list (cons 'orrery.session::join-accepting-thread
                       (lambda (server)
                         (declare (ignore server))
                         (error "the stop was interrupted"))))
           (lambda ()
             (signals error (stop-control-socket server))))
          (is (equal '("snapshot" "stopping") (lines-of-a-stop server stream))))))))

(test subscribers-past-the-bound-are-shut-down
  "A stop waits one bound for all subscribers, then shuts down the connections of
those still writing, reports it and answers NIL."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :write-deadline 20 :join-floor 0.25)
        (call-with-event-streams
         8 server
         (lambda (streams)
           (dolist (stream streams)
             (is (equal "snapshot" (event-name (next-event stream)))))
           (dolist (stream streams)
             (begin-long-line a stream))
           (let ((subscribers (listed-subscribers server)))
             (is (= 8 (length subscribers)))
             (multiple-value-bind (outcome seconds)
                 (call-timed (lambda () (stop-and-report server)))
               (destructuring-bind (settled report) outcome
                 (is (null settled) "the stop settled")
                 (is (= 1 (length (report-lines report))) "the report was ~S" report)
                 (is (search "subscriber" report) "the report was ~S" report))
               ;; a bound each would take 8 times as long at least
               (is (< seconds 2) "the stop took ~A s" seconds))
             (dolist (stream streams)
               (is (null (read-lines-to-end stream)) "a whole line arrived"))
             (is (every #'thread-ended-p (mapcar #'subscriber-thread subscribers))
                 "a subscriber's thread did not end")
             (is (null (listed-subscribers server)) "the server lists a subscriber"))))))))

(test no-wm-leaves-nothing-behind
  "A subscribe with no WM running is answered not-running and leaves nothing behind."
  (with-saved-wm (wm a b calls)
    (with-saved-values (*wm*)
      (setf *wm* nil)
      (with-control-socket (server :table (fine-table))
        (check-failed-subscribe server "not-running")
        (with-running-wm (wm)
          (check-no-state-subscriber wm a))))))

(test no-answer-leaves-nothing-behind
  "A subscribe the WM does not answer in time is answered no-answer, and leaves
nothing behind: the abandoned call adds nothing once the WM goes on."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table) :call-timeout 0.05)
        (with-held-wm
          (check-failed-subscribe server "no-answer"))
        (check-no-state-subscriber wm a)))))

(test a-failing-add-leaves-nothing-behind
  "A subscribe whose call signals once the state subscriber is added is answered
failed and leaves nothing behind."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table))
        (let ((real #'add-state-subscriber))
          (call-with-definitions
           (list (cons 'add-state-subscriber
                       (lambda (wm subscriber)
                         (funcall real wm subscriber)
                         (error "the add failed"))))
           (lambda () (check-failed-subscribe server "failed"))))
        (check-no-state-subscriber wm a)))))

(test a-thread-that-cannot-start-leaves-nothing-behind
  "A subscriber whose thread cannot start is answered internal and leaves nothing behind."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :table (fine-table))
        (let ((real #'sb-thread:make-thread)
              (refused 0))
          (sb-ext:without-package-locks
            (call-with-definitions
             (list (cons 'sb-thread:make-thread
                         (lambda (function &rest options)
                           (when (equal "orrery subscriber" (getf options :name))
                             (incf refused)
                             (error "no more threads"))
                           (apply real function options))))
             (lambda () (check-failed-subscribe server "internal"))))
          (is (= 1 refused) "the subscriber's thread was never asked for"))
        (check-no-state-subscriber wm a)))))

(test a-wm-that-ends-during-a-subscribe
  "A subscribe whose WM ends while its call waits is answered not-running, and leaves
nothing behind."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-held-wm
        (with-control-socket (server)
          ;; The wait begins once the call is posted; the test's own call waits too.
          (with-steps-before ((orrery.session::await (semaphore gate timeout)
                                (declare (ignore semaphore timeout))
                                (when (eq sb-thread:*current-thread*
                                          (control-server-thread server))
                                  (close-gate gate))))
            (check-failed-subscribe server "not-running")))))
    (is (= 1 (length (wm-state-subscribers wm))) "the abandoned call has run")))

(test a-place-is-free-again
  "A subscriber that has gone, however it went, leaves its place to the next."
  (flet ((check-way (description write-deadline go-away)
           (with-saved-wm (wm a b calls)
             (with-running-wm (wm)
               (with-control-socket (server :subscriber-limit 1 :write-deadline write-deadline)
                 (with-event-stream (first server)
                   (is (equal "snapshot" (event-name (next-event first))))
                   (is (equal "too-many-subscribers"
                              (err-of (exchange server (subscribe-line '())))))
                   (funcall go-away first a)
                   (is-eventually (null (listed-subscribers server))
                                  "~A is still listed" description)
                   ;; The next snapshot has the title, so it must be a short one.
                   (change-title a "a short title")
                   (with-event-stream (next server)
                     (is (equal "snapshot" (event-name (next-event next)))
                         "no place after ~A" description)
                     (change-title a "the next title")
                     (is (= 2 (wm-state-subscriber-count wm))
                         "~A left a state subscriber" description))))))))
    (check-way "a client that closed" 5
               (lambda (client window)
                 (close client)
                 (change-title window "a title no one reads")))
    (check-way "a client that stopped reading" 0.05
               (lambda (client window) (begin-long-line window client))))
  ;; A queue of one overflows at its first change.
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server :subscriber-limit 1 :queue-limit 1)
        (loop repeat 3
              do (with-event-stream (stream server)
                   (is (null (read-lines-to-end stream)) "a client was refused")))
        (check-no-state-subscriber wm a)))))

(test an-interrupted-restore-gives-only-stopping
  "After an interrupted restore nothing is published: a subscriber gets stopping alone."
  (with-restore (wm (a b) calls) (one-context-state "a" "b")
    (call-with-definitions
     (list (cons 'orrery.wm::replace-stored-history
                 (lambda (&rest arguments)
                   (declare (ignore arguments))
                   (error "the install failed"))))
     (lambda () (manage-recorded wm)))
    (is (eq :applying (wm-pending-restore wm)) "the restore was not interrupted")
    (with-running-wm (wm)
      (with-control-socket (server)
        (with-event-stream (stream server)
          (is-true (await-subscribers server 1) "the subscriber was not listed")
          (change-title a "a new title")
          (is-true (stop-control-socket server) "the stop did not settle")
          (is (equal '("stopping") (read-event-names stream))))))))

(test a-subscriber-that-sends-more-or-stops-sending
  "A client that sends more after its subscribe, or closes its sending side as socat
does, gets every event, and no answer to what it sent."
  (flet ((check (before-the-snapshot after-it)
           (with-saved-wm (wm a b calls)
             (with-running-wm (wm)
               (with-control-socket (server :table (fine-table))
                 (with-event-stream (stream server)
                   (funcall before-the-snapshot stream)
                   (let ((first (next-event stream)))
                     (funcall after-it stream)
                     (change-title a "a new title")
                     (let ((second (next-event stream)))
                       (is-true (stop-control-socket server) "the stop did not settle")
                       (is (equal '("snapshot" "window_title" "stopping")
                                  (mapcar #'event-name
                                          (list* first second
                                                 (read-events-to-end stream)))))))))))))
    (flet ((send-more (stream)
             (write-line (request-line "fine") stream)
             (finish-output stream)))
      (check #'send-more #'send-more))
    (check (lambda (stream) (end-direction stream :output)) #'identity)))

(test a-stop-waits-for-a-subscribe-in-flight
  "A subscribe whose call returns while a stop waits for it is refused: the client
gets not-running, the stop settles, and nothing is left behind."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server)
        (leaving-nothing (server)
          (with-socket-client (stream (control-server-path server))
            (let ((joining (sb-thread:make-semaphore))
                  (stop nil))
              (with-steps-before ((orrery.session::join-accepting-thread (server)
                                    (declare (ignore server))
                                    (sb-thread:signal-semaphore joining)))
                (call-with-subscribe-in-flight
                 server stream
                 (lambda ()
                   (setf stop (stopping-thread server))
                   (is-true (sb-thread:wait-on-semaphore joining :timeout 10)
                            "the stop did not wait for the accepting thread"))))
              (let ((replies (read-events-to-end stream)))
                (is (equal '("not-running") (mapcar #'err-of replies)))
                ;; The hand-over's refusal, not the WM's.
                (is (search "stopping" (gethash "message" (first replies)))))
              (is (equal '(t "") (result-of stop)))
              (is (= 2 (wm-state-subscriber-count wm)) "the call added nothing"))))
        (check-no-state-subscriber wm a)))))

(test a-stop-passes-a-subscribe-in-flight
  "A subscribe whose call returns after a stop has gone on is refused: the client gets
no line, the stop reports it, and nothing is left behind."
  ;; Under the restore hold calls run and nothing is published. A thread wrongly
  ;; started would clean up at its first write, and the test could not see it.
  (with-saved-wm (wm a b calls :held-p t)
    (with-running-wm (wm)
      (with-control-socket (server :read-deadline 0.2 :write-deadline 0.05 :join-floor 0.05)
        (leaving-nothing (server)
          (with-socket-client (stream (control-server-path server))
            (call-with-subscribe-in-flight
             server stream
             (lambda ()
               (destructuring-bind (settled report) (stop-and-report server)
                 (is (null settled) "the stop settled")
                 (is (= 1 (length (report-lines report))) "the report was ~S" report)
                 (is (search "in flight" report) "the report was ~S" report))))
            (is (null (read-lines-to-end stream)) "the client got a line"))
          (is-true (thread-ended-p (control-server-thread server)))
          (is (not (find "orrery subscriber" (sb-thread:list-all-threads)
                         :key #'sb-thread:thread-name :test #'equal))
              "a subscriber's thread was started")
          (is (null (listed-subscribers server)) "the server lists a subscriber")
          (is (= 2 (wm-state-subscriber-count wm)) "the call added nothing"))
        (release-restore-hold wm)
        (check-no-state-subscriber wm a)))))

(test a-stop-under-a-live-wm
  "After a stop under a WM that goes on, the next change published leaves no state
subscriber."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server)
        (with-event-stream (stream server)
          (is (equal "snapshot" (event-name (next-event stream))))
          (is (equal '(t "") (stop-and-report server)))
          (is (equal '("stopping") (read-event-names stream)))))
      (is (= 2 (wm-state-subscriber-count wm)) "the subscriber had added nothing")
      (check-no-state-subscriber wm a))))

(test a-change-after-the-stop-is-not-sent
  "A change published once a stop has closed the queues is not sent, though the
subscriber is still writing."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      (with-control-socket (server)
        (with-event-stream (stream server)
          (is (equal "snapshot" (event-name (next-event stream))))
          (begin-long-line a stream)
          (let ((joining (sb-thread:make-semaphore)))
            (with-steps-before ((orrery.session::join-subscribers (&rest arguments)
                                  (declare (ignore arguments))
                                  (sb-thread:signal-semaphore joining)))
              (let ((stop (stopping-thread server)))
                (is-true (sb-thread:wait-on-semaphore joining :timeout 10)
                         "the stop did not close the queues")
                (change-title a "a title after the stop")
                (is (equal '("window_title" "stopping") (read-event-names stream)))
                (is (equal '(t "") (result-of stop)))))))))))

(test a-slow-client-at-the-bound-is-shut-down
  "A slow steady client still reading at a stop's bound is cut off and reported; a
prompt one that the stop joins after it still gets stopping."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      ;; The bound is also the time the prompt one has to end, on a busy machine too.
      (with-control-socket (server :write-deadline 20 :join-floor 0.2)
        (with-event-stream (prompt server "focus")
          (is (equal "snapshot" (event-name (next-event prompt))))
          (with-event-stream (slow server)
            (is (equal "snapshot" (event-name (next-event slow))))
            (let ((subscribers (await-subscribers server 2))
                  (begun (sb-thread:make-semaphore))
                  (stopped nil))
              (is (equal '(nil ("focus")) (mapcar #'orrery.session::subscriber-events subscribers))
                  "the slow subscriber is not the first listed")
              (begin-long-line a slow)
              (let ((reader
                      (sb-thread:make-thread
                       (lambda ()
                         (with-output-to-string (text)
                           (loop with part = (make-string 1000)
                                 for count = (read-sequence part slow)
                                 do (write-string part text :end count)
                                    (sb-thread:signal-semaphore begun)
                                 while (= count (length part))
                                 do (unless stopped (sleep 0.01)))))
                       :name "slow client")))
                (is-true (sb-thread:wait-on-semaphore begun :timeout 10)
                         "the slow client read nothing")
                (destructuring-bind (settled report) (stop-and-report server)
                  (is-true (sb-thread:thread-alive-p reader) "the slow client had read it all")
                  (setf stopped t)
                  (is (null settled) "the stop settled")
                  (is (= 1 (length (report-lines report))) "the report was ~S" report)
                  (is (search "subscriber" report) "the report was ~S" report))
                (let ((text (result-of reader)))
                  (is (and (stringp text) (not (find #\Newline text)))
                      "the slow client got a whole line")))
              (is (equal '("stopping") (read-event-names prompt)))
              (is (every #'thread-ended-p (mapcar #'subscriber-thread subscribers)))
              (is (null (listed-subscribers server)) "the server lists a subscriber"))))
        (check-no-state-subscriber wm a)))))

(test a-stop-meets-a-subscriber-at-each-edge
  "A stop that meets a subscriber on its way in, or on its way out, settles and
reports nothing, and no subscriber is left on the list."
  (flet ((check (edge lines join-floor function)
           ;; FUNCTION answers the stop's outcome and the names of the lines.
           (with-saved-wm (wm a b calls)
             (with-running-wm (wm)
               (publish-first-state)
               (with-control-socket (server :write-deadline 20 :join-floor join-floor)
                 (multiple-value-bind (outcome names) (funcall function server a)
                   (is (equal '(t "") outcome) "~A: the stop answered ~S" edge outcome)
                   (is (equal lines names) "~A: the client got ~S" edge names))
                 (is (null (listed-subscribers server)) "~A: one is still listed" edge))))))
    (check "a hand-over that has the lock when the stop ends admission"
           '("snapshot" "stopping") 2
           (lambda (server window)
             (declare (ignore window))
             (let ((handing-over (sb-thread:make-semaphore))
                   (stopping (sb-thread:make-semaphore))
                   (locked nil) (met nil))
               (with-steps-before
                   ((start-subscriber (subscriber)
                      (declare (ignore subscriber))
                      (setf locked (sb-thread:holding-mutex-p (control-server-lock server)))
                      (sb-thread:signal-semaphore handing-over)
                      (setf met (sb-thread:wait-on-semaphore stopping :timeout 10)))
                    ;; Before the real one, which waits for the hand-over's lock.
                    (orrery.session::stop-admission (server)
                      (declare (ignore server))
                      (sb-thread:signal-semaphore stopping)))
                 (with-event-stream (stream server)
                   (is-true (sb-thread:wait-on-semaphore handing-over :timeout 10)
                            "there was no hand-over")
                   (let ((outcome (result-of (stopping-thread server))))
                     (is-true locked "the hand-over did not hold the server's lock")
                     (is-true met "the stop did not come during the hand-over")
                     (values outcome (read-event-names stream))))))))
    (check "a subscriber that ends between the stop's copy of the list and its close"
           '("snapshot") 2
           (lambda (server window)
             (with-event-stream (stream server)
               (let ((first (event-name (next-event stream)))
                     (thread (subscriber-thread (first (await-subscribers server 1))))
                     (ended nil))
                 (with-steps-before
                     ((change-queue-close (queue reason)
                        (declare (ignore queue))
                        ;; The subscriber's own close is :ENDED.
                        (when (eq reason :finishing)
                          (end-direction stream :input)
                          (change-title window "a title no one receives")
                          (setf ended (thread-ended-p thread)))))
                   (let ((outcome (stop-and-report server)))
                     (is-true ended "the subscriber did not end before the close")
                     (values outcome (cons first (read-event-names stream)))))))))
    (check "a subscriber that leaves between the bound and the stop's last hold"
           '("snapshot" "window_title" "stopping") 0.05
           (lambda (server window)
             (with-event-stream (stream server)
               (let ((first (event-name (next-event stream)))
                     (thread (subscriber-thread (first (await-subscribers server 1))))
                     (late nil) (names '()) (ended nil))
                 (begin-long-line window stream)
                 (with-steps-before
                     ((orrery.session::shut-down-listed-subscribers (server)
                        (declare (ignore server))
                        (setf late (sb-thread:thread-alive-p thread)
                              names (read-event-names stream)
                              ended (thread-ended-p thread))))
                   (let ((outcome (stop-and-report server)))
                     (is-true late "the subscriber ended within the bound")
                     (is-true ended "the subscriber did not end before the last hold")
                     (values outcome (cons first names))))))))))

(test a-stalled-subscriber-delays-no-one
  "A client that stops reading is dropped, and delays neither the WM thread, another
subscriber, a request, nor a stop past its bound: the WM thread only puts changes in
queues, and works out no event, makes no line and writes none."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      ;; No test waits as long as the write deadline: whoever waited for the
      ;; stalled client would miss its own, shorter, timeout.
      (with-control-socket (server :table (fine-table) :write-deadline 20
                                   :join-floor 0.2 :queue-limit 4)
        (with-event-stream (stalled server)
          (is (equal "snapshot" (event-name (next-event stalled))))
          (with-event-stream (prompt server)
            (is (equal "snapshot" (event-name (next-event prompt))))
            (let* ((subscribers (await-subscribers server 2))
                   (threads (mapcar #'subscriber-thread subscribers))
                   (dropped (second subscribers))
                   (noted (list nil)))
              (flet ((note (name)
                       (sb-ext:atomic-push (cons name sb-thread:*current-thread*)
                                           (car noted)))
                     (inside-write-p ()
                       (sb-thread:thread-alive-p (subscriber-thread dropped))))
                (with-steps-before
                    ((change-events (&rest arguments)
                       (declare (ignore arguments))
                       (note :events))
                     (event-line (&rest arguments)
                       (declare (ignore arguments))
                       (note :line))
                     (orrery.session::write-reply-line (&rest arguments)
                       (declare (ignore arguments))
                       (note :write)))
                  (begin-long-line a stalled)
                  (is (equal "window_title" (event-name (next-event prompt))))
                  (dolist (title '("one" "two" "three" "four"))
                    (change-title a title)
                    (is (equal "window_title" (event-name (next-event prompt))))))
                (is-true (succeeded-p (exchange server (request-line "fine"))))
                (dolist (name '(:events :line :write))
                  (let ((on (loop for (step . thread) in (car noted)
                                  when (eq step name) collect thread)))
                    (is (not (member (wm-thread wm) on)) "~A on the WM thread" name)
                    (is (subsetp threads on) "~A was not seen on a subscriber's thread" name)))
                (is (eq :overflowed
                        (orrery.model::change-queue-closed (subscriber-queue dropped))))
                (is (= 2 (wm-state-subscriber-count wm)) "the WM still has the stalled one")
                (is-true (inside-write-p) "the stalled client was waited for")
                (with-steps-before ((orrery.session::shut-down-listed-subscribers (server)
                                      (declare (ignore server))
                                      (note (if (inside-write-p) :in-time :late))))
                  (destructuring-bind (settled report) (stop-and-report server)
                    (is (null settled) "the stop settled")
                    (is (= 1 (length (report-lines report))) "the report was ~S" report)))
                (is (assoc :in-time (car noted)) "the stop waited for the stalled client")
                (is (null (read-lines-to-end stalled)) "the stalled client got a whole line")
                (is (equal '("stopping") (read-event-names prompt)))
                (is (every #'thread-ended-p threads))))))))))

(test a-slow-request-holds-no-subscriber
  "A subscriber ends and leaves the list while the accepting thread waits for a client
that sends no line, or does not take its reply."
  (with-saved-wm (wm a b calls)
    (with-running-wm (wm)
      ;; Deadlines longer than any wait here: waiting one out fails the test.
      (with-control-socket (server :read-deadline 20 :write-deadline 20
                                   :table (big-reply-table (* 2 (socket-buffer-capacity))))
        (flet ((check (description occupy)
                 (with-event-stream (stream server)
                   (is (equal "snapshot" (event-name (next-event stream))))
                   (let ((thread (subscriber-thread (first (await-subscribers server 1))))
                         (reading (sb-thread:make-semaphore)))
                     (with-steps-before ((orrery.session::read-request-line (&rest arguments)
                                           (declare (ignore arguments))
                                           (sb-thread:signal-semaphore reading)))
                       ;; Closed before the server stops, which would wait for it.
                       (with-socket-client (slow (control-server-path server))
                         (is-true (sb-thread:wait-on-semaphore reading :timeout 10)
                                  "~A: the read was not reached" description)
                         (funcall occupy slow)
                         (close stream)
                         (change-title a description)
                         (is-true (thread-ended-p thread 5)
                                  "~A: the subscriber waited for it" description)
                         (is (null (listed-subscribers server))
                             "~A: the subscriber is still listed" description)
                         (is-true (orrery.session::served-connection server)
                                  "~A: the accepting thread was not busy" description)))))))
          (check "a client that sends no line" #'identity)
          (check "a client that does not take its reply"
                 (lambda (slow)
                   (write-line (request-line "socket-big-reply") slow)
                   (finish-output slow)
                   (is-true (await-readable-byte slow) "the write was not reached"))))))))
