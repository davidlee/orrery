(in-package #:orrery/tests)

;;;; The event stream against a real river (SL-033 PHASE-09): a subscriber
;;;; records the stream while a script of commands runs, and the lines match the
;;;; script. What a bar and a metrics script need comes from the lines alone
;;;; (REQ-026).

(def-suite* events-headless :in :integration)

;;; What a client works out from the lines

(defun event-said (event)
  "EVENT, a decoded line, as its name and what a script can foretell of its facts:
titles for windows, (name position) for contexts, rules for containers."
  (flet ((has (key) (nth-value 1 (gethash key event))))
    (append (list (event-name event))
            (when (has "window") (list (fact event "window" "title")))
            (when (has "context") (list (list (fact event "context" "name")
                                              (fact event "context" "position"))))
            (when (has "containers")
              (list (map 'list (lambda (container) (fact container "rule"))
                         (fact event "containers"))))
            (when (has "container") (list (fact event "container" "rule"))))))

(defun current-contexts (events)
  "The current context, a decoded CONTEXT object with its name of the time, after
each of EVENTS, decoded lines that begin with a snapshot."
  (loop with current = nil
        for event in events
        for name = (event-name event)
        for context = (fact event "context")
        do (cond ((equal name "snapshot")
                  (setf current (fact event "current")))
                 ((or (equal name "context_switched")
                      (and (equal name "context_renamed")
                           (equal (fact context "id") (fact current "id"))))
                  (setf current context)))
        collect current))

(defun remove-repeats (items)
  "ITEMS without those EQUAL to the one before."
  (loop for (item . more) on items
        unless (and more (equal item (first more)))
          collect item))

(defun instant-of (text)
  "The time TEXT, as a line has it, in milliseconds since the Unix epoch."
  (flet ((field (start end) (parse-integer text :start start :end end)))
    (let ((offset (* (if (char= #\- (char text 23)) -1 1)
                     (+ (* 60 (field 24 26)) (field 27 29)))))
      (+ (field 20 23)
         (* 1000 (- (encode-universal-time (field 17 19) (field 14 16) (field 11 13)
                                           (field 8 10) (field 5 7) (field 0 4) 0)
                    (encode-universal-time 0 0 0 1 1 1970 0)
                    (* 60 offset)))))))

(defun context-totals (events)
  "For each context that is current at some point of EVENTS, in order of first
visit: (last-name events milliseconds). An event counts for the context that is
current once it is read, as does the time until the next one."
  (let ((totals '()))
    (loop for (event next) on events
          for current in (current-contexts events)
          for id = (fact current "id")
          for total = (or (assoc id totals :test #'equal)
                          (first (push (list id nil 0 0) totals)))
          do (setf (second total) (fact current "name"))
             (incf (third total))
             (when next
               (incf (fourth total) (- (instant-of (fact next "ts"))
                                       (instant-of (fact event "ts"))))))
    (mapcar #'rest (reverse totals))))

(defun context-name-in (events id)
  "The name EVENTS last gave the context ID; an error when none tells of it."
  (loop for event in (reverse events)
        when (equal id (fact event "context" "id"))
          return (fact event "context" "name")
        finally (error "No event tells of the context ~S." id)))

(defun window-designator (events title)
  "The designator of the window that EVENTS say opened with TITLE."
  (let ((opened (find-if (lambda (event)
                           (equal (list "window_opened" title) (event-said event)))
                         events)))
    (format nil "@~A" (fact opened "window" "id"))))

;;; Before a subscription

(defun await-one-display ()
  "Wait for the seat and for river's one display. A subscriber that came before the
display was matched would be told of it in an outputs event, among the script's."
  (wait-for-seat)
  (await-displays '("HEADLESS-1")))

;;; The script

(defun read-step (stream what count)
  "The next COUNT events STREAM sends, for the step WHAT of a script; an error
that names the step when one does not arrive in time."
  (loop for number from 1 to count
        collect (or (handler-case (next-event stream :timeout 10)
                      (error (condition)
                        (error "Event ~D of ~D for the step ~S: ~A"
                               number count what condition)))
                    (error "The stream ended at event ~D of ~D for the step ~S."
                           number count what))))

(test the-stream-matches-the-commands
  "REQ-026: every event a script of commands causes arrives, in order, and no
other; the current context and the events and time per context come from the
lines alone."
  (with-saved-values (*default-rule* *rules* *new-window-policy* *resize-step*)
    (setf *default-rule* 'share-h
          *rules* '(share-h share-v run-h)
          *new-window-policy* :after-focused
          *resize-step* 1/10)
    (with-session ()
      (await-one-display)
      (with-control-socket (server)
        (with-event-stream (stream server)
          (let ((events '()) (times '()))
            (labels ((command (name &rest arguments)
                       (let ((reply (exchange server (apply #'request-line name arguments))))
                         (is-true (succeeded-p reply) "~A was refused" name)))
                     (open-window (title)
                       (spawn (format nil "foot --title=~A sleep infinity" title)))
                     (play (what action &rest expected)
                       (let ((before (clock-instant)))
                         (funcall action)
                         (let ((got (read-step stream what (length expected))))
                           (is (equal expected (mapcar #'event-said got))
                               "~A:~%  expected ~S~%  got      ~S"
                               what expected (mapcar #'event-said got))
                           (push (list what before (clock-instant)) times)
                           (setf events (append events got)))))
                     (started (what) (second (assoc what times :test #'equal)))
                     (ended (what) (third (assoc what times :test #'equal))))
              (play "subscribe" (constantly nil) '("snapshot"))
              (play "open red" (lambda () (open-window "red"))
                   '("context_opened" (nil 2))
                   '("window_opened" "red")
                   '("layout_changed" (nil 1) ("share-h"))
                   '("focused_container" "share-h")
                   '("focus" "red" (nil 1)))
              (play "name alpha" (lambda () (command "rename-context" "alpha"))
                   '("context_renamed" ("alpha" 1)))
              (play "enter beta" (lambda () (command "switch-context" "beta"))
                   '("context_opened" (nil 3))
                   '("outputs")
                   '("context_renamed" ("beta" 2))
                   '("context_switched" ("beta" 2))
                   '("focused_container" nil)
                   '("focus" nil ("beta" 2)))
              (play "open blue" (lambda () (open-window "blue"))
                   '("window_opened" "blue")
                   '("layout_changed" ("beta" 2) ("share-h"))
                   '("focused_container" "share-h")
                   '("focus" "blue" ("beta" 2)))
              (play "open green" (lambda () (open-window "green"))
                   '("window_opened" "green")
                   '("layout_changed" ("beta" 2) ("share-h"))
                   '("focus" "green" ("beta" 2)))
              (play "focus blue"
                   (lambda () (command "focus-window" (window-designator events "blue")))
                   '("focus" "blue" ("beta" 2)))
              (play "change the layout" (lambda () (command "cycle-root-rule"))
                   '("layout_changed" ("beta" 2) ("share-v"))
                   '("focused_container" "share-v"))
              (play "make a strip" (lambda () (command "cycle-root-rule"))
                   '("layout_changed" ("beta" 2) ("run-h"))
                   '("focused_container" "run-h"))
              ;; only a column's width changes
              (play "widen a column" (lambda () (command "grow-right"))
                   '("layout_changed" ("beta" 2) ("run-h")))
              (play "move beta before alpha" (lambda () (command "swap-context-previous"))
                   '("contexts_reordered"))
              (is (equal '("beta" "alpha" nil)
                         (map 'list (lambda (id) (context-name-in events id))
                              (fact (first (last events)) "contexts"))))
              (play "leave beta" (lambda () (command "switch-context" "alpha"))
                   '("outputs")
                   '("context_switched" ("alpha" 2))
                   '("focused_container" "share-h")
                   '("focus" "red" ("alpha" 2)))
              ;; The blank context at the end is taken into use, so one more opens.
              (play "carry red on" (lambda () (command "carry-to-next-context"))
                   '("context_opened" (nil 4))
                   '("outputs")
                   '("window_attached" "red" (nil 3))
                   '("window_detached" "red" ("alpha" 2))
                   '("layout_changed" ("alpha" 2) ("share-h"))
                   '("layout_changed" (nil 3) ("share-h"))
                   '("context_switched" (nil 3))
                   '("focused_container" "share-h")
                   '("focus" "red" (nil 3)))
              ;; It is left blank, so it closes.
              (play "carry red back" (lambda () (command "carry-to-previous-context"))
                   '("outputs")
                   '("window_attached" "red" ("alpha" 2))
                   '("window_detached" "red" (nil 3))
                   '("layout_changed" ("alpha" 2) ("share-h"))
                   '("context_closed" (nil 3))
                   '("context_switched" ("alpha" 2))
                   '("focused_container" "share-h")
                   '("focus" "red" ("alpha" 2)))
              (play "close red" (lambda () (command "close-window"))
                   '("layout_changed" ("alpha" 2) ("share-h"))
                   '("window_closed" "red")
                   '("focused_container" nil)
                   '("focus" nil ("alpha" 2)))
              (play "close beta" (lambda () (command "close-context" "beta"))
                   '("window_detached" "blue" ("beta" 1))
                   '("window_detached" "green" ("beta" 1))
                   '("context_closed" ("beta" 1)))
              (is (equal '(t "") (stop-and-report server)))
              (is (equal '("stopping") (read-event-names stream)))
              (is (equal '(nil "alpha" "beta" "alpha" nil "alpha")
                         (remove-repeats (mapcar (lambda (context) (fact context "name"))
                                                 (current-contexts events)))))
              ;; Counted by hand from the script. The blank context is the one
              ;; RED was carried to.
              (let ((totals (context-totals events)))
                (is (equal '(("alpha" 29) ("beta" 18) (nil 8))
                           (mapcar (lambda (total) (subseq total 0 2)) totals)))
                ;; BETA is visited once: its time is bounded by the test's clock.
                (is (<= (- (started "leave beta") (ended "enter beta"))
                        (third (assoc "beta" totals :test #'equal))
                        (- (ended "leave beta") (started "enter beta"))))))))))))

;;; The first line at startup

(test (the-first-snapshot-has-the-init-files-load :suite :external)
  "orrery loads the init file before it lets the first state out: a client that
subscribes during the load gets a snapshot with the time of the load, and no
config_loaded event."
  (with-session-directory
    (with-socket-path (socket)
      (let* ((marker (merge-pathnames "loading" *session-directory*))
             (river (launch-session "waits" marker socket)))
        (unwind-protect
             (progn
               (is-true (wait-for (lambda () (probe-file marker)) :timeout 180)
                        "the init file never ran; see river.log")
               (with-socket-client (stream socket)
                 (ask-for-events stream '())
                 ;; Requests are served one at a time, so this reply says that the
                 ;; subscription before it is in place.
                 (is-true (succeeded-p (decoded-line
                                        (socket-exchange socket (request-line "contexts")))))
                 (let ((finished (clock-instant)))
                   (delete-file marker)
                   (let ((first-line (first (read-step stream "the first snapshot" 1))))
                     (is (equal "snapshot" (event-name first-line)))
                     (is (stringp (fact first-line "config_loaded")))
                     (is (<= finished (instant-of (fact first-line "config_loaded"))
                             (instant-of (fact first-line "ts"))))))
                 (uiop:terminate-process river)
                 (is (not (member "config_loaded" (read-event-names stream)
                                  :test #'equal)))))
          (end-launched-session river socket))))))

;;; Context attributes (SL-048 PHASE-03, VT-4): the writes go through the
;;; socket's shipped table, and what the stream says of them is read back. The
;;; stream is ordered, so an event that follows a write is the barrier that
;;; shows nothing came between: no guessed wait (STD-004).

(defun event-attribute (event key)
  "The value of KEY in the attributes of the context EVENT tells of."
  (fact event "context" "attributes" key))

(defun write-attributes (server designator json)
  "Ask SERVER to set the attributes JSON, text, on DESIGNATOR; the reply."
  (exchange server (request-line "set-context-attributes" designator json)))

(test context-attribute-changes-reach-the-event-stream
  ;; rejects: no event for a metadata-only write, one per write that changed
  ;; nothing or was refused, and the rename and the change out of order
  (with-session ()
    (await-one-display)
    (with-control-socket (server)
      (with-event-stream (stream server)
        (read-step stream "subscribe" 1)
        (is (succeeded-p (exchange server (request-line "rename-context" "alpha"))))
        (let* ((named (read-step stream "name alpha" 2))
               (alpha-id (fact (second named) "context" "id")))
          (is (equal '("context_opened" "context_renamed") (mapcar #'event-name named)))
          ;; a metadata-only write: exactly one context_changed, with the record
          (is (succeeded-p (write-attributes server "alpha" "{\"a\":\"1\"}")))
          (let ((changed (read-step stream "set a" 1)))
            (is (equal '("context_changed") (mapcar #'event-name changed)))
            (is (equal alpha-id (fact (first changed) "context" "id")))
            (is (equal "1" (fact (first changed) "context" "attributes" "a"))))
          ;; an equal write and two refused ones say nothing
          (is (succeeded-p (write-attributes server "alpha" "{\"a\":\"1\"}")))
          (is (equal "refused" (err-of (write-attributes server "nosuch" "{\"a\":\"1\"}"))))
          (is (equal "bad-arguments" (err-of (write-attributes server "alpha" "[1]"))))
          ;; so the rename that follows is the next event, and still carries the record
          (is (succeeded-p (exchange server (request-line "rename-context" "beta"))))
          (let ((renamed (read-step stream "name beta" 1)))
            (is (equal '("context_renamed") (mapcar #'event-name renamed)))
            (is (equal "1" (fact (first renamed) "context" "attributes" "a"))))
          ;; a rename and a write together: the rename is told first
          (is (succeeded-p (exchange server (request-line "rename-context" "gamma"))))
          (is (succeeded-p (write-attributes server "gamma" "{\"a\":\"2\"}")))
          (let ((both (read-step stream "rename and set" 2)))
            (is (equal '("context_renamed" "context_changed") (mapcar #'event-name both)))
            (is (equal "gamma" (fact (second both) "context" "name")))
            (is (equal "2" (event-attribute (second both) "a")))))))))

(test context-attribute-lifecycle-events-through-socket
  ;; rejects: a blank that gains attributes without a new blank opening, the
  ;; changed event before the opened one, and a context_changed told for a
  ;; context that clearing its last key closes
  (with-session ()
    (await-one-display)
    (with-control-socket (server)
      (with-event-stream (stream server)
        (read-step stream "subscribe" 1)
        (is (succeeded-p (exchange server (request-line "rename-context" "alpha"))))
        (let* ((named (read-step stream "name alpha" 2))
               (blank-id (fact (first named) "context" "id")))
          (is (equal '("context_opened" "context_renamed") (mapcar #'event-name named)))
          ;; attributing the trailing blank: a new blank opens, then it changes
          (is (succeeded-p (write-attributes server "2" "{\"k\":\"v\"}")))
          (let ((events (read-step stream "attribute the blank" 2)))
            (is (equal '("context_opened" "context_changed") (mapcar #'event-name events)))
            (is (not (equal blank-id (fact (first events) "context" "id"))))
            (is (equal blank-id (fact (second events) "context" "id")))
            (is (equal "v" (event-attribute (second events) "k"))))
          ;; clearing the last key of that noncurrent, empty context closes it
          (is (succeeded-p (write-attributes server "2" "{\"k\":null}")))
          (let ((closed (read-step stream "clear the blank" 1)))
            (is (equal '("context_closed") (mapcar #'event-name closed)))
            (is (equal blank-id (fact (first closed) "context" "id")))
            (is (hash-table-p (fact (first closed) "context" "attributes"))))
          ;; and nothing came between: the next event is the barrier's
          (is (succeeded-p (exchange server (request-line "rename-context" "beta"))))
          (let ((renamed (read-step stream "name beta" 1)))
            (is (equal '("context_renamed") (mapcar #'event-name renamed)))
            (is (hash-table-p (fact (first renamed) "context" "attributes")))))))))
