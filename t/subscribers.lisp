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
  "The cleanup steps when the queue overflowed before start, FAILING signaling if non-NIL."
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
    (let ((*error-output* (make-string-output-stream)))
      (call-with-cleanup-records record
        (lambda ()
          (sb-thread:with-mutex ((control-server-lock server)) (start-subscriber subscriber))
          (result-of (subscriber-thread subscriber))
          (reverse steps))))))

(test a-fault-in-one-cleanup-step-skips-no-other
  "The cleanup is queue, list, stream with :abort true and socket, each guarded."
  (dolist (failing '(nil :queue :list :stream :socket))
    (let ((steps (cleanup-steps failing)))
      (is (equal '((:queue :ended) (:list) (:stream t) (:socket)) steps)
          "with ~S failing the cleanup steps were ~S" failing steps))))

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
