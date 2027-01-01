(in-package #:orrery/tests)

;;; ANSWER against a headless WM (SL-011 PHASE-09): one request line, one reply
;;; line. Every table is the test's own (STD-001); the one shipped entry is the
;;; commands query, since EX-2 is about what it lists.

(def-suite* control-headless :in :integration)

;;; Tables, requests and replies

(defun listed-names (reply)
  "The names the commands query's REPLY lists."
  (map 'list (lambda (item) (gethash "name" item)) (gethash "ok" reply)))

;;; The commands query lists what answer accepts (RV-047 F-4, arm a)

(test commands-lists-exactly-the-injected-table
  (let* ((fixture (table-of (shipped-entry "commands")
                            (command-entry 'fixture-a (constantly nil))
                            (command-entry 'fixture-b (constantly nil))))
         (provider (lambda () fixture)))
    (with-fresh-command-table
      (setf *command-table*
            (table-add-entry *command-table*
                             (command-entry 'only-global (constantly nil))))
      (with-session ()
        (let ((names (listed-names (ask "{\"cmd\":\"commands\"}" provider))))
          (is (equal '("commands" "fixture-a" "fixture-b") names))
          (dolist (name names)
            (is (null (err-of (ask (format nil "{\"cmd\":~S}" name) provider)))
                "~A was listed but not accepted" name)))
        (is (equal "unknown-command"
                   (err-of (ask "{\"cmd\":\"only-global\"}" provider))))
        (is (null (err-of (ask "{\"cmd\":\"only-global\"}"
                               #'current-command-table))))))))

(defvar *late-effect* nil
  "What the latest definition of answer-test-late did.")

(test live-redefinition-reaches-the-next-answer
  ;; The provider's value must be read per request: a table captured at the
  ;; first request would never list, accept or call the later definitions.
  (let ((commands (shipped-entry "commands")))
    (with-fresh-command-table
      (setf *command-table* (table-add-entry *command-table* commands))
      (unwind-protect
           (with-session ()
             (flet ((names ()
                      (listed-names (ask "{\"cmd\":\"commands\"}"
                                         #'current-command-table)))
                    (call (line)
                      (ask line #'current-command-table)))
               (setf *late-effect* nil)
               (is (equal '("commands") (names)))
               (eval '(defcommand answer-test-late ()
                       (setf *late-effect* :first)))
               (is (equal '("answer-test-late" "commands") (names)))
               (is (null (err-of (call "{\"cmd\":\"answer-test-late\"}"))))
               (is (eq :first *late-effect*))
               (eval '(defcommand answer-test-late ((text string))
                       (setf *late-effect* (list :second text))))
               (is (equal "bad-arguments"
                          (err-of (call "{\"cmd\":\"answer-test-late\"}"))))
               (is (null (err-of (call "{\"cmd\":\"answer-test-late\",\"args\":[\"x\"]}"))))
               (is (equal '(:second "x") *late-effect*))))
        (fmakunbound 'answer-test-late)))))

(test provider-is-called-once-per-request
  (with-session ()
    (let* ((calls 0)
           (table (table-of (command-entry 'counted (constantly nil))))
           (provider (lambda () (incf calls) table)))
      (is (null (err-of (ask "{\"cmd\":\"counted\"}" provider))))
      (is (= 1 calls)))))

;;; Conditions become error names

(test errors-and-unwound-calls-reply-failed
  (with-session ()
    (let ((table (table-of
                  (command-entry 'broken (lambda () (error "boom")))
                  (command-entry 'skipping
                                 (lambda ()
                                   (invoke-restart
                                    (find-restart 'orrery.river:skip-event))))
                  (command-entry 'fine (constantly nil)))))
      (is (equal "failed" (err-of (ask-table "{\"cmd\":\"broken\"}" table))))
      (is (equal "failed" (err-of (ask-table "{\"cmd\":\"skipping\"}" table))))
      (is (eq :alive (in-wm :alive)))
      (is (null (err-of (ask-table "{\"cmd\":\"fine\"}" table)))))))

(test held-wm-replies-no-answer-and-the-command-never-runs
  "The reply comes when the call timeout runs out: a short one gives it soon."
  (with-session ()
    (let* ((ran nil)
           (table (table-of (command-entry 'late (lambda () (setf ran t)))))
           (reply nil)
           (started (get-internal-real-time)))
      (with-held-wm
        (setf reply (sb-thread:join-thread
                     (sb-thread:make-thread
                      (lambda ()
                        (let ((*call-timeout* 0.3))
                          (handler-case (ask-table "{\"cmd\":\"late\"}" table)
                            (error (condition) condition)))))
                     :timeout 15 :default :hung)))
      (is (equal "no-answer" (and (hash-table-p reply) (err-of reply))))
      (is (< (/ (- (get-internal-real-time) started) internal-time-units-per-second) 2)
          "the reply waited past the call timeout")
      (in-wm nil)
      (in-wm nil)
      (is (null ran)))))

(test requests-failing-before-the-call-post-nothing
  (with-session ()
    (let ((table (table-of (command-entry 'takes-text (constantly nil)
                                          (make-parameter 'text 'string)))))
      (with-held-wm
        ;; The held WM thread dispatches no river event, so only a post from
        ;; another thread can change the queue. An event's work may already
        ;; wait behind the holding call: the drain takes one item at a time.
        (let ((queued (queued-items (wm-mailbox *wm*))))
          (loop for (line name) in '(("not json" "malformed")
                                     ("{\"cmd\":\"no-such\"}" "unknown-command")
                                     ("{\"cmd\":\"takes-text\"}" "bad-arguments"))
                for started = (get-internal-real-time)
                do (is (equal name (err-of (ask-table line table))))
                   (is (< (- (get-internal-real-time) started)
                          (* 2 internal-time-units-per-second))
                       "~A was not answered promptly" name))
          (is (equal queued (queued-items (wm-mailbox *wm*)))
              "a request that failed before the call posted work"))))))

(test a-fault-building-the-reply-is-not-failed
  ;; failed is the command's own error; a reply the server cannot build is a
  ;; fault of the server, left to the serving loop.
  (with-session ()
    (let ((table (table-of (make-entry :name 'not-a-list :kind :query
                                       :function (constantly 42)))))
      (signals type-error (answer (parse-request "{\"cmd\":\"not-a-list\"}") (lambda () table))))))

(test no-wm-replies-not-running
  (let ((table (table-of (command-entry 'fine (constantly nil)))))
    (is (equal "not-running" (err-of (ask-table "{\"cmd\":\"fine\"}" table))))))

;;; Success replies

(test lines-on-a-command-is-ignored
  (with-session ()
    (let* ((ran nil)
           (table (table-of (command-entry 'ran (lambda () (setf ran t))))))
      (is (equal "{\"ok\":null}"
                 (answer (parse-request "{\"cmd\":\"ran\",\"lines\":true}") (lambda () table))))
      (is-true ran))))

(test warning-rides-an-ok-reply
  (with-session ()
    (let* ((table (table-of (command-entry 'warns (lambda () (warn "careful")))))
           (reply (ask-table "{\"cmd\":\"warns\"}" table)))
      (is (eq 'null (gethash "ok" reply)))
      (is (equalp #("careful") (gethash "warnings" reply))))))

;;; The socket server (SL-011 PHASE-06). Each test starts its own server on a
;;; path of its own, with the bounds it depends on given to the start (STD-001).
;;; Tests that need no WM run without a session: a request that fails before
;;; the call never reaches it.

(defun socket-call (server name &rest arguments)
  "SERVER's reply, parsed, to the request for NAME with ARGUMENTS."
  (exchange server (apply #'request-line name arguments)))

(defun listed-items (server name)
  "The items, as a list of hash tables, of the query NAME over SERVER's socket."
  (coerce (gethash "ok" (socket-call server name)) 'list))

(defun window-attribute-table ()
  "A table of the shipped set-window-attributes and windows entries, over the
shipped types TABLE-OF gives."
  (table-of (shipped-entry "set-window-attributes")
            (shipped-entry "windows")))

(defun window-attribute-record (server id)
  "The attributes object of ID's windows item, from SERVER's socket."
  (let ((item (find id (listed-items server "windows")
                    :key (lambda (item) (gethash "id" item))
                    :test #'equal)))
    (and item (gethash "attributes" item))))

(defun file-mode (path)
  "The permission bits of the file at PATH."
  (logand (sb-posix:stat-mode (sb-posix:lstat path)) #o777))

(defun control-threads ()
  "The control servers' threads that are alive."
  (remove-if-not (lambda (thread)
                   (equal "orrery control" (sb-thread:thread-name thread)))
                 (sb-thread:list-all-threads)))

(defun start-reporting (path &rest options)
  "START-BOUNDED-SOCKET on PATH, given OPTIONS: the server or NIL, then the
report."
  (call-capturing-report (lambda () (apply #'start-bounded-socket path options))))

;;; The behaviours over the wire (EX-9, EX-5)

(test a-command-defined-after-start-is-reachable-on-the-default-table
  (let ((commands (shipped-entry "commands")))
    (with-fresh-command-table
      (setf *command-table* (table-add-entry *command-table* commands))
      (unwind-protect
           (with-session ()
             (with-control-socket (server)
               (setf *late-effect* nil)
               (is (equal "unknown-command"
                          (err-of (socket-call server "socket-test-late"))))
               (eval '(defcommand socket-test-late ()
                       (setf *late-effect* :ran)))
               (is (succeeded-p (socket-call server "socket-test-late")))
               (is (eq :ran *late-effect*))))
        (fmakunbound 'socket-test-late)))))

(test contexts-lists-the-contexts-and-switch-context-by-id-moves-the-current-flag
  (with-session ()
    (with-control-socket (server :table (table-of (shipped-entry "contexts")
                                                  (shipped-entry "switch-context")))
      (flet ((current-ids ()
               (loop for item in (listed-items server "contexts")
                     when (gethash "current" item) collect (gethash "id" item))))
        (is (succeeded-p (socket-call server "switch-context" "second")))
        (let* ((items (listed-items server "contexts"))
               (ids (mapcar (lambda (item) (gethash "id" item)) items))
               (first-id (first (current-ids)))
               (other-id (find first-id ids :test-not #'equal)))
          (is (= 2 (length items)) "the new name made no second context")
          (is (equal '("second") (mapcar (lambda (item) (gethash "name" item))
                                         (remove-if-not (lambda (item) (gethash "current" item))
                                                        items))))
          (is (succeeded-p (socket-call server "switch-context"
                                        (format nil "@~A" other-id))))
          (is (equal (list other-id) (current-ids))
              "the current flag did not follow the switch"))))))

(test an-unnamed-contexts-line-is-refused-once-the-context-is-collected
  (with-session ()
    (with-control-socket (server :table (table-of (shipped-entry "contexts")
                                                  (shipped-entry "switch-context")))
      (let* ((lines (gethash "ok" (exchange server "{\"cmd\":\"contexts\",\"lines\":true}")))
             (line (aref lines 0)))
        ;; Name it, un-name it behind the socket's back, and leave it: blank,
        ;; unnamed, neither current nor last, it is collected.
        (is (succeeded-p (socket-call server "switch-context" "keep")))
        (in-wm (name-context *wm* (find-context *wm* "keep") nil)
               (switch-context 2))
        (let ((before (in-wm (length (context-sequence *wm*)))))
          (is (null (in-wm (find-context *wm* 2)))
              "the context was not collected, so the test shows nothing")
          (is (equal "refused" (err-of (socket-call server "switch-context" line))))
          (is (= before (in-wm (length (context-sequence *wm*))))
              "the refused line created a context"))))))

(test detaching-the-last-context-of-a-window-warns-once-and-detaches-it
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (table-of (shipped-entry "contexts")
                                                  (shipped-entry "windows")
                                                  (shipped-entry "detach-window")))
      (let* ((window-id (gethash "id" (first (listed-items server "windows"))))
             (context-id (gethash "id" (find-if (lambda (item) (gethash "current" item))
                                                (listed-items server "contexts"))))
             (reply (socket-call server "detach-window"
                                 (format nil "@~A" window-id) (format nil "@~A" context-id))))
        (is (succeeded-p reply))
        (is (= 1 (length (gethash "warnings" reply))))
        (is (zerop (length (gethash "contexts" (first (listed-items server "windows")))))
            "the window is still in a context")))))

(test a-malformed-line-gets-malformed-and-the-next-request-is-served
  (with-session ()
    (with-control-socket (server :table (fine-table))
      (is (equal "malformed" (err-of (exchange server "not json"))))
      (is (succeeded-p (socket-call server "fine"))))))

(test a-new-context-name-creates-a-context-and-other-commands-refuse-an-unknown-name
  (with-session ()
    (with-control-socket (server :table (table-of (shipped-entry "contexts")
                                                  (shipped-entry "switch-context")
                                                  (shipped-entry "close-context")))
      (let ((count (length (listed-items server "contexts"))))
        (is (equal "refused" (err-of (socket-call server "close-context" "nowhere"))))
        (is (= count (length (listed-items server "contexts")))
            "an unknown name made or removed a context")
        (is (succeeded-p (socket-call server "switch-context" "nowhere")))
        (is (= (1+ count) (length (listed-items server "contexts")))
            "a new name made no context")
        (is (member "nowhere" (listed-items server "contexts")
                    :key (lambda (item) (gethash "name" item)) :test #'equal))))))

(test the-socket-file-is-mode-0600
  (with-control-socket (server)
    (is (= #o600 (file-mode (control-server-path server))))))

;;; The tree query over the socket (SPEC-001): the shipped query, so the lines
;;; are the ones `$ orrery tree` prints from a live session.

(test tree-lists-the-current-contexts-tree-as-lines
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (table-of (shipped-entry "tree")
                                                  (shipped-entry "windows")))
      (let* ((lines (coerce (gethash "ok" (exchange server
                                                    "{\"cmd\":\"tree\",\"lines\":true}"))
                            'list))
             (id (gethash "id" (first (listed-items server "windows"))))
             (window-line (car (last lines))))
        (is (search "context " (first lines)) "the first line is ~S" (first lines))
        (is (search "  camera " (first lines)) "the first line is ~S" (first lines))
        (is (some (lambda (line) (search (concatenate 'string "@" id) line))
                  (rest lines))
            "no line carries ~A as a designator: ~S" id lines)
        (is (search "*" window-line)
            "the focused window's line carries no mark: ~S" window-line)
        (is (not (find #\Tab window-line))
            "the line grew a designator column: ~S" window-line)))))

(test every-tree-item-carries-the-id-it-stands-for
  ;; rejects: an object whose id is absent, null or another item's, which no
  ;; caller could act on; and a line that repeats the id as a field, which
  ;; would change what `$ orrery tree` prints.
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (table-of (shipped-entry "tree")
                                                  (shipped-entry "windows")))
      (let* ((items (listed-items server "tree"))
             (window-id (gethash "id" (first (listed-items server "windows"))))
             (ids (mapcar (lambda (item) (gethash "id" item)) items))
             (kinds (remove-duplicates
                     (mapcar (lambda (item) (gethash "kind" item)) items)
                     :test #'equal)))
        (is (every #'stringp ids) "some item carries no id, or a null: ~S" ids)
        (is (= (length ids) (length (remove-duplicates ids :test #'equal)))
            "two items carry the same id: ~S" ids)
        (is (member "context" kinds :test #'equal)
            "no context item: ~S" kinds)
        (is (member "container" kinds :test #'equal)
            "no container item: ~S" kinds)
        (is (member window-id ids :test #'equal)
            "the window's item does not carry the window's id ~A: ~S"
            window-id ids)))))

;;; The record over the wire (SL-015 PHASE-03, EX-1 and EX-2). The requests go
;;; through the shipped entries and the shipped types, so the attributes type
;;; and the window type's resolver are the ones that run, and the window is a
;;; live one the WM announced.

(test setting-an-attributes-object-over-the-socket-shows-in-the-windows-query
  ;; rejects: answering done without storing the payload, and a windows item
  ;; whose attributes are null or left out. The success comes first on purpose:
  ;; without the attributes type in the table, every request here would answer
  ;; bad-arguments for the wrong reason and the cases below would prove nothing
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (window-attribute-table))
      (let* ((window-id (gethash "id" (first (listed-items server "windows"))))
             (reply (socket-call server "set-window-attributes"
                                 (format nil "@~A" window-id)
                                 "{\"role\":\"editor\"}")))
        (is (succeeded-p reply) "the write answered ~S" reply)
        (let ((record (window-attribute-record server window-id)))
          (is (hash-table-p record)
              "the item for ~A carries ~S, not an object" window-id record)
          (when (hash-table-p record)
            (is (equal "editor" (gethash "role" record))
                "the record is ~S" record)
            (is (= 1 (hash-table-count record))
                "the record holds more than the key written: ~S" record)))))))

(test a-null-attribute-value-deletes-the-key-and-leaves-an-empty-object
  ;; rejects: a NULL token left in the record, which encodes as null and so
  ;; keeps the key the caller deleted (RV-061 F-13)
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (window-attribute-table))
      (let ((window-id (gethash "id" (first (listed-items server "windows")))))
        (is (succeeded-p (socket-call server "set-window-attributes"
                                      (format nil "@~A" window-id)
                                      "{\"k\":\"present\"}")))
        (is (equal "present"
                   (let ((record (window-attribute-record server window-id)))
                     (and (hash-table-p record) (gethash "k" record))))
            "the key written did not read back")
        (is (succeeded-p (socket-call server "set-window-attributes"
                                      (format nil "@~A" window-id)
                                      "{\"k\":null}")))
        (let ((record (window-attribute-record server window-id)))
          (is (hash-table-p record)
              "the item for ~A carries ~S, not an object" window-id record)
          (when (hash-table-p record)
            ;; NULL on the present flag, not (is (not …)): IS binds the form's
            ;; primary value as its actual, so a nested NOT would test the
            ;; value's second value and pass either way.
            (is (null (nth-value 1 (gethash "k" record)))
                "the deleted key is still in the record: ~S" record)
            (is (zerop (hash-table-count record))
                "deleting the last key left ~S, not {}" record)))))))

(test an-attribute-payload-that-is-not-a-json-object-answers-bad-arguments
  ;; rejects: taking any JSON text for a record: an array, a string and a
  ;; number are each refused, and none of them is written
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (window-attribute-table))
      (let ((window-id (gethash "id" (first (listed-items server "windows")))))
        (dolist (payload '("[\"a\"]" "\"text\"" "3"))
          (let* ((reply (socket-call server "set-window-attributes"
                                     (format nil "@~A" window-id) payload))
                 (message (and (hash-table-p reply) (gethash "message" reply))))
            (is (equal "bad-arguments" (err-of reply)) "~A answered ~S" payload reply)
            (is (and (stringp message) (search "attributes" message))
                "~A: the refusal does not name the parameter: ~S" payload reply)))
        (let ((record (window-attribute-record server window-id)))
          (is (hash-table-p record)
              "the item for ~A carries ~S, not an object" window-id record)
          (when (hash-table-p record)
            (is (zerop (hash-table-count record))
                "a refused payload was written: ~S" record)))))))

(test an-unknown-window-id-is-refused-and-leaves-the-real-windows-record-alone
  ;; rejects: making a record for an id no window has, and a refusal that comes
  ;; from the test's own typing rather than the shipped window resolver
  (with-session ()
    (spawn-windows 1)
    (with-control-socket (server :table (window-attribute-table))
      (let ((window-id (gethash "id" (first (listed-items server "windows")))))
        (is (succeeded-p (socket-call server "set-window-attributes"
                                      (format nil "@~A" window-id)
                                      "{\"role\":\"editor\"}")))
        (let ((before (window-attribute-record server window-id)))
          (let* ((reply (socket-call server "set-window-attributes" "@999999"
                                     "{\"role\":\"intruder\"}"))
                 (message (and (hash-table-p reply) (gethash "message" reply))))
            (is (equal "refused" (err-of reply)) "the write answered ~S" reply)
            (is (and (stringp message) (search "no window has id" message))
                "the refusal does not come from the window resolver: ~S" reply))
          (is (equalp before (window-attribute-record server window-id))
              "the refusal changed the real window's record: ~S then ~S"
              before (window-attribute-record server window-id)))))))

;;; Serving: the three bounds and the fault net (EX-4)

(test a-line-over-the-limit-gets-too-long-and-one-at-the-limit-is-read
  (with-control-socket (server :table (fine-table) :line-limit 100)
    (flet ((padded (length)
             (concatenate 'string "{\"cmd\":\"fine\"}"
                          (make-string (- length 14) :initial-element #\Space))))
      (is (equal "too-long" (err-of (exchange server (padded 101)))))
      (is (not (equal "too-long" (err-of (exchange server (padded 100)))))
          "a line of exactly the limit was refused")
      (is (equal "unknown-command" (err-of (socket-call server "no-such")))
          "the next client was not served"))))

(test a-client-that-never-writes-is-dropped-at-the-read-deadline
  (with-control-socket (server :table (fine-table) :read-deadline 0.5)
    (with-socket-client (silent (control-server-path server))
      (let ((started (get-internal-real-time)))
        (is (equal "unknown-command" (err-of (socket-call server "no-such")))
            "the next client was not served")
        (is (< (/ (- (get-internal-real-time) started) internal-time-units-per-second)
               4)
            "the silent client held the server past the deadline"))
      (is (null (read-reply-line silent))
          "the silent client got a reply, not an end of file"))))

(test a-client-that-trickles-is-dropped-at-the-read-deadline
  ;; The deadline is for the whole line: a deadline per character would let a
  ;; client that never finishes a line hold the server for ever.
  (with-control-socket (server :table (fine-table) :read-deadline 0.5)
    (let ((trickler (sb-thread:make-thread
                     (lambda ()
                       (ignore-errors
                         (call-with-socket-client
                          (control-server-path server)
                          (lambda (stream)
                            (loop repeat 5
                                  do (ignore-errors
                                       (write-char #\{ stream)
                                       (finish-output stream))
                                     (sleep 0.2))))))
                     :name "trickling client")))
      (sleep 0.3)
      (let ((started (get-internal-real-time)))
        (is (equal "unknown-command" (err-of (socket-call server "no-such")))
            "the next client was not served")
        (is (< (/ (- (get-internal-real-time) started)
                  internal-time-units-per-second)
               2.5)
            "the trickling client held the server past the read deadline"))
      (is-true (thread-ended-p trickler) "the trickling client never ended"))))

(test a-fault-while-serving-gets-internal-and-the-next-client-is-served
  (let* ((table (fine-table))
         (calls 0)
         (provider (lambda ()
                     (if (= 1 (incf calls))
                         (error "boom")
                         table))))
    (with-control-socket (server :table provider)
      (is (equal "internal" (err-of (socket-call server "fine"))))
      (is (equal "unknown-command" (err-of (socket-call server "no-such")))))))

(test a-reply-the-client-never-reads-is-abandoned-at-the-write-deadline
  (let* ((capacity (socket-buffer-capacity))
         (table (big-reply-table (* 2 capacity))))
    (with-session ()
      (is (> (length (answer (parse-request (request-line "socket-big-reply")) (lambda () table)))
             capacity)
          "the reply fits the buffers, so the test shows nothing")
      (with-control-socket (server :table table :write-deadline 0.5)
        (with-socket-client (stalled (control-server-path server))
          (write-line (request-line "socket-big-reply") stalled)
          (finish-output stalled)
          (is (succeeded-p (socket-call server "fine"))
              "the next client was not served"))))))

(test a-request-leaving-through-skip-event-replies-failed-and-the-next-client-is-served
  (with-session ()
    (let ((table (table-of (command-entry 'skipping
                                          (lambda ()
                                            (invoke-restart
                                             (find-restart 'orrery.river:skip-event))))
                           (command-entry 'fine (constantly nil)))))
      (with-control-socket (server :table table)
        (is (equal "failed" (err-of (socket-call server "skipping"))))
        (is (succeeded-p (socket-call server "fine")))
        (is (eq :alive (in-wm :alive)))))))

;;; An existing path is never touched (RV-047 F-1, EX-6)

(defun is-start-refused-leaving (path identity)
  "Check that a start on PATH fails with a report naming the file and the command
that removes it, and that the file at PATH still has IDENTITY."
  (multiple-value-bind (server report) (start-reporting path)
    (is (null server) "start went on over an existing file")
    (is (search "orrery: control socket: " report))
    (is (search path report) "the report does not name the file: ~A" report)
    (is (search (format nil "rm ~A" path) report)
        "the report does not give the command that removes it: ~A" report)
    (is (equal identity (path-identity path)) "the file was changed")))

(test start-leaves-a-regular-file-as-it-is
  (with-socket-path (path)
    (with-open-file (out path :direction :output)
      (write-line "mine" out))
    (let ((identity (path-identity path)))
      (is-start-refused-leaving path identity)
      (is (equal "mine" (uiop:read-file-line path))))))

(test start-leaves-a-socket-nobody-listens-on-as-it-is
  (with-socket-path (path)
    (sb-bsd-sockets:socket-close (make-bound-socket path))
    (is-start-refused-leaving path (path-identity path))))

(test start-leaves-a-socket-bound-but-not-listening-as-it-is
  (with-socket-path (path)
    (let ((socket (make-bound-socket path)))
      (unwind-protect (is-start-refused-leaving path (path-identity path))
        (sb-bsd-sockets:socket-close socket)))))

(test start-leaves-a-live-listener-as-it-is-and-it-still-accepts
  (with-socket-path (path)
    (let ((listener (make-bound-socket path :listen t)))
      (unwind-protect
           (progn (is-start-refused-leaving path (path-identity path))
                  (is-true (connectable-p path) "the listener no longer accepts"))
        (sb-bsd-sockets:socket-close listener)))))

(test of-two-starts-at-once-on-a-free-path-exactly-one-succeeds
  (with-socket-path (path)
    (let* ((released (sb-thread:make-semaphore))
           (threads (loop repeat 2
                          collect (sb-thread:make-thread
                                   (lambda ()
                                     (sb-thread:wait-on-semaphore released :timeout 10)
                                     (handler-case (values (start-reporting path))
                                       (error (condition) condition)))))))
      (sb-thread:signal-semaphore released 2)
      (let ((started (remove-if-not
                      (lambda (result) (typep result 'control-server))
                      (loop for thread in threads
                            collect (sb-thread:join-thread thread :timeout 15
                                                                  :default nil)))))
        (unwind-protect (is (= 1 (length started)))
          (dolist (server started)
            (is-true (stop-control-socket server))))))))

(test start-refuses-a-path-with-a-problem-and-makes-no-file
  (with-socket-path (path)
    (let ((comma (concatenate 'string (subseq path 0 (1- (length path))) ",")))
      (multiple-value-bind (server report) (start-reporting comma)
        (is (null server))
        (is (search comma report))
        (is (null (path-identity comma))))))
  (with-socket-path (path)
    (sb-posix:chmod (directory-namestring path) #o755)
    (multiple-value-bind (server report) (start-reporting path)
      (is (null server))
      (is (search "orrery: control socket: " report))
      (is (null (path-identity path))))))

;;; A replacement at the path is never removed (RV-047 F-1, EX-6)

(test stop-leaves-a-replacement-bound-while-its-listener-was-open
  (with-control-socket (server)
    (let ((path (control-server-path server))
          (replacement nil))
      (sb-posix:unlink path)
      (setf replacement (make-bound-socket path :listen t))
      (unwind-protect
           (let ((identity (path-identity path)))
             (is (/= (control-server-inode server) (second identity))
                 "the replacement has the inode recorded at bind")
             (is-true (stop-control-socket server))
             (is (equal identity (path-identity path)) "stop removed the replacement")
             (is-true (connectable-p path) "the replacement no longer accepts"))
        (sb-bsd-sockets:socket-close replacement)))))

(test a-failed-starts-rollback-leaves-a-replacement-bound-at-the-bound-step
  (with-socket-path (path)
    (let ((replacement nil)
          (replacement-identity nil))
      (unwind-protect
           (let ((*start-step-hook*
                   (lambda (step)
                     (when (eq step :bound)
                       (sb-posix:unlink path)
                       (setf replacement (make-bound-socket path :listen t)
                             replacement-identity (path-identity path))
                       (error "forced failure after bind")))))
             (is (null (start-reporting path)))
             (is (and replacement-identity
                      (equal replacement-identity (path-identity path)))
                 "rollback removed the replacement")
             (is-true (connectable-p path) "the replacement no longer accepts"))
        (when replacement
          (sb-bsd-sockets:socket-close replacement))))))

;;; Rollback and stop (RV-047 F-5, EX-7)

(test a-start-failing-at-any-step-leaves-no-file-and-the-next-start-succeeds
  (dolist (failing '(:bound :listening :serving))
    (with-socket-path (path)
      (let ((threads-before (control-threads)))
        (let ((*start-step-hook* (lambda (step)
                                   (when (eq step failing)
                                     (error "forced failure at ~S" failing)))))
          (is (null (start-reporting path)) "start did not fail at ~S" failing))
        (is (null (path-identity path)) "a file was left after ~S" failing)
        (is (null (set-difference (control-threads) threads-before))
            "a thread was left after ~S" failing)
        (let ((server (start-reporting path)))
          (is-true server "the next start failed after ~S" failing)
          (when server
            (is-true (stop-control-socket server))))))))

(test stopping-an-idle-server-ends-its-thread-and-removes-the-file
  (with-control-socket (server :table (fine-table))
    ;; Served once and given time to block in accept again: a stop before the
    ;; thread reaches accept is seen at the loop's top and proves nothing.
    (is (equal "unknown-command" (err-of (socket-call server "no-such"))))
    (sleep 0.3)
    (let ((started (get-internal-real-time)))
      (is-true (stop-control-socket server))
      (is (< (/ (- (get-internal-real-time) started) internal-time-units-per-second) 3))
      (is-false (sb-thread:thread-alive-p (control-server-thread server)))
      (is (null (path-identity (control-server-path server)))))))

(test stopping-with-a-silent-client-connected-ends-the-thread-and-removes-the-file
  (with-control-socket (server :read-deadline 1)
    (with-socket-client (silent (control-server-path server))
      (declare (ignorable silent))
      (sleep 0.2)
      (let ((started (get-internal-real-time)))
        (is-true (stop-control-socket server))
        (is (< (/ (- (get-internal-real-time) started) internal-time-units-per-second) 5))
        (is-false (sb-thread:thread-alive-p (control-server-thread server)))
        (is (null (path-identity (control-server-path server))))))))

(test a-silent-client-past-the-join-floor-still-lets-stop-settle
  ;; RV-059 F-3: the join follows the deadlines the server started with, so a
  ;; client that only costs its read deadline is not reported in flight.
  (with-control-socket (server :read-deadline 0.5 :write-deadline 0.1 :join-floor 0.2)
    (with-socket-client (silent (control-server-path server))
      (declare (ignorable silent))
      (sleep 0.2)
      (is-true (stop-control-socket server)
               "stop reported a request in flight; none reached the WM thread")
      (is-false (sb-thread:thread-alive-p (control-server-thread server))))))

(test stopping-during-a-started-call-is-unsettled-and-the-thread-ends-with-the-call
  (with-session ()
    (let* ((started (sb-thread:make-semaphore))
           (release (sb-thread:make-semaphore))
           (table (table-of (command-entry 'blocking
                                           (lambda ()
                                             (sb-thread:signal-semaphore started)
                                             (sb-thread:wait-on-semaphore release :timeout 15)))))
           (client nil))
      ;; Deadlines of 0.1 s each keep stop's join at its 0.5 s floor.
      (with-control-socket (server :table table :read-deadline 0.1 :write-deadline 0.1
                                   :join-floor 0.5)
        (unwind-protect
             (progn
               (setf client (client-thread server (request-line "blocking")))
               (is-true (sb-thread:wait-on-semaphore started :timeout 10)
                        "the call never started")
               (let ((stopper (sb-thread:make-thread
                               (lambda ()
                                 (multiple-value-list
                                  (call-capturing-report
                                   (lambda () (stop-control-socket server)))))
                               :name "stopper")))
                 ;; Stop's join waits 0.5 s for an unsettled thread; the file
                 ;; must already be gone within it.
                 (sleep 0.2)
                 (is (null (path-identity (control-server-path server)))
                     "the file outlived admission")
                 (destructuring-bind (&optional settled report)
                     (sb-thread:join-thread stopper :timeout 10 :default nil)
                   (is (null settled))
                   (is (search "in flight" report) "the report: ~A" report))))
          (sb-thread:signal-semaphore release))
        (is-true (thread-ended-p (control-server-thread server))
                 "the thread did not end with the call")
        (is (null (and client (sb-thread:join-thread client :timeout 15 :default nil)))
            "the client got a reply from a stopped server")))))

(defun stop-during-pending-call (hold-seconds)
  "Hold the WM thread, send the request for a command that records it ran,
stop the server (unsettled), and keep holding for HOLD-SECONDS more. Return
whether the command ran once the hold was released."
  (let ((ran nil))
    (with-session ()
      ;; Deadlines of 0.1 s each keep stop's join at its 0.2 s floor, inside
      ;; the WM thread's 1 s to start the call.
      (with-control-socket (server :table (table-of (command-entry 'late
                                                                   (lambda () (setf ran t))))
                                   :read-deadline 0.1 :write-deadline 0.1
                                   :join-floor 0.2 :call-timeout 1)
        (let ((client nil))
          (with-held-wm
            (setf client (client-thread server (request-line "late")))
            (sleep 0.3)
            (multiple-value-bind (settled report)
                (call-capturing-report (lambda () (stop-control-socket server)))
              (is (null settled))
              (is (search "in flight" report)))
            (sleep hold-seconds))
          (in-wm nil)
          (in-wm nil)
          (is-true (thread-ended-p (control-server-thread server)))
          (when client
            (sb-thread:join-thread client :timeout 15 :default nil)))))
    ran))

(test a-pending-call-runs-when-the-wm-is-released-within-the-start-timeout
  (is-true (stop-during-pending-call 0.2)))

(test a-pending-call-never-runs-when-the-wm-is-held-past-the-start-timeout
  (is-false (stop-during-pending-call 1)))

;;; The bounds the server keeps, the octets of a line, and stopping twice
;;; (RV-047 F-2, F-3, F-6, F-7)

(test the-server-keeps-the-bounds-it-started-with
  ;; The globals say 30 s, the start 0.5 s: a thread that read the specials
  ;; (it sees only global values) would hold a bad client for 30 s.
  (with-saved-values (*read-deadline* *write-deadline*)
    (setf *read-deadline* 30 *write-deadline* 30)
    (with-control-socket (server :table (fine-table) :read-deadline 0.5)
      (with-socket-client (silent (control-server-path server))
        (declare (ignorable silent))
        (let ((started (get-internal-real-time)))
          (is (equal "unknown-command" (err-of (socket-call server "no-such")))
              "the next client was not served")
          (is (< (/ (- (get-internal-real-time) started)
                    internal-time-units-per-second)
                 4)
              "the server read a deadline other than the one it started with"))))
    (let* ((capacity (socket-buffer-capacity))
           (table (big-reply-table (* 2 capacity))))
      (with-session ()
        (is (> (length (answer (parse-request (request-line "socket-big-reply")) (lambda () table)))
               capacity)
            "the reply fits the buffers, so the test shows nothing")
        (with-control-socket (server :table table :write-deadline 0.5)
          (with-socket-client (stalled (control-server-path server))
            (write-line (request-line "socket-big-reply") stalled)
            (finish-output stalled)
            (is (succeeded-p (socket-call server "fine"))
                "the server read a deadline other than the one it started with")))))))

(test invalid-utf-8-gets-malformed
  (with-control-socket (server :table (fine-table) :read-deadline 5)
    (let ((octets (coerce (append (map 'list #'char-code "{\"cmd\":\"")
                                  (list #xff)
                                  (map 'list #'char-code "\"}")
                                  (list 10))
                          '(vector (unsigned-byte 8))))
          (reply nil))
      (setf reply (socket-octet-exchange (control-server-path server) octets
                                         :timeout 2))
      (is (stringp reply) "the client got no reply line")
      (is (equal "malformed" (err-of (and reply (com.inuoe.jzon:parse reply))))))))

(test the-line-limit-counts-octets
  (with-control-socket (server :table (fine-table) :line-limit 100)
    (let ((line (format nil "{\"cmd\":\"~A\"}"
                        (make-string 40 :initial-element #\€))))
      (is (> (length (sb-ext:string-to-octets line :external-format :utf-8))
             100)
          "the line fits the limit, so the test shows nothing")
      (is (equal "too-long" (err-of (exchange server line)))
          "a line of fewer characters than the limit was read, though its octets pass it"))))

(test stop-is-idempotent
  (with-control-socket (server)
    (let ((path (control-server-path server))
          (replacement nil))
      (is-true (stop-control-socket server))
      (setf replacement (make-bound-socket path :listen t))
      (unwind-protect
           (progn
             (is-true (stop-control-socket server) "the second stop was not settled")
             (is-true (connectable-p path) "the second stop touched the replacement"))
        (sb-bsd-sockets:socket-close replacement)))))

;;; The client, bin/orrery (SL-011 PHASE-07). Each run states every variable the
;;; client reads (STD-001), on a socket of its own, under a kill bound that a
;;; correct client never reaches.

(defun client-program ()
  "The path of bin/orrery."
  (uiop:native-namestring (asdf:system-relative-pathname "orrery" "bin/orrery")))

(defparameter *client-actor-variables*
  '("ORRERY_ACTOR" "CLAUDECODE" "PI_CODING_AGENT" "CODEX_VERSION")
  "The variables the client reads to say who is asking.")

(defun run-client (arguments &key socket (timeout "5") xdg-runtime-dir wayland-display
                               who input (bound 20))
  "RUN-BOUNDED's values for bin/orrery on ARGUMENTS. SOCKET, TIMEOUT,
XDG-RUNTIME-DIR and WAYLAND-DISPLAY give four of the variables the client reads,
and WHO, an alist, those of *CLIENT-ACTOR-VARIABLES*; a NIL or absent one is
unset, so a suite an agent runs is not taken for an agent's."
  (run-bounded (client-program) arguments
               :input input :bound bound
               :environment `(("ORRERY_SOCKET" . ,socket)
                              ("ORRERY_TIMEOUT" . ,timeout)
                              ("XDG_RUNTIME_DIR" . ,xdg-runtime-dir)
                              ("WAYLAND_DISPLAY" . ,wayland-display)
                              ,@(loop for name in *client-actor-variables*
                                      collect (cons name (cdr (assoc name who :test #'equal)))))))

(defun text-query (name function)
  "A query entry NAME that lists the strings FUNCTION returns, one per item."
  (make-entry :name name :kind :query
              :function (lambda ()
                          (mapcar (lambda (text) (list :text text)) (funcall function)))
              :fields '((text :string)) :line '(text)))

(defun client-table (&rest entries)
  "A table of the entries the client tests ask for: the query ITEMS (alpha, beta),
the command FINE, and ENTRIES, over a RAW type that takes an argument as it is."
  (table-add-type
   (apply #'table-of
          (text-query 'items (constantly '("alpha" "beta")))
          (command-entry 'fine (constantly nil))
          entries)
   (make-parameter-type 'raw #'identity)))

(defun recording-entry (name recorder &optional (count 3))
  "A command entry NAME taking up to COUNT optional arguments, as they came on
the wire, and calling RECORDER on the list of them."
  (apply #'command-entry name (lambda (&rest arguments) (funcall recorder arguments))
         (loop for index from 1 to count
               collect (make-parameter (intern (format nil "ARG~D" index)) 'raw t))))

(defmacro with-client-server ((path &rest entries) &body body)
  "Run BODY, in a session, with PATH bound to the socket of a real server over
CLIENT-TABLE of ENTRIES."
  (let ((server (gensym "SERVER")))
    `(with-session ()
       (with-control-socket (,server :table (client-table ,@entries))
         (let ((,path (control-server-path ,server)))
           ,@body)))))

;;; Sockets of the test's own, to show what the client does when a server
;;; does not answer, and that it did not connect

(defun accept-within (listener seconds)
  "The connection LISTENER accepts within SECONDS, or NIL."
  (setf (sb-bsd-sockets:non-blocking-mode listener) t)
  (let ((deadline (+ (get-internal-real-time) (* seconds internal-time-units-per-second))))
    (loop for socket = (sb-bsd-sockets:socket-accept listener)
          do (cond (socket (return socket))
                   ((> (get-internal-real-time) deadline) (return nil))
                   (t (sleep 0.02))))))

(defun pending-connection-p (listener)
  "True when a connection waits to be accepted by LISTENER."
  (let ((socket (accept-within listener 0)))
    (when socket (sb-bsd-sockets:socket-close socket) t)))

(defun call-with-listener (path function &key (backlog 5))
  "Call FUNCTION with a socket the test listens on at PATH, which never accepts
unless the test says; close it afterwards."
  (let ((listener (make-bound-socket path)))
    (unwind-protect (progn (sb-bsd-sockets:socket-listen listener backlog)
                           (funcall function listener))
      (sb-bsd-sockets:socket-close listener))))

(defmacro with-listener ((listener path &key (backlog 5)) &body body)
  "Run BODY with LISTENER, a socket of the test's own listening at PATH."
  `(call-with-listener ,path (lambda (,listener) ,@body) :backlog ,backlog))

(defun handle-one-connection (listener handler)
  "A thread that accepts one connection from LISTENER, calls HANDLER on a stream
to it, and closes it. Its value is :HANDLED, or NIL when none came in 20 s."
  (sb-thread:make-thread
   (lambda ()
     ;; A failing test may close LISTENER while this still waits for a client.
     (ignore-errors
      (let ((socket (accept-within listener 20)))
        (when socket
          (unwind-protect
               (progn (funcall handler
                               (sb-bsd-sockets:socket-make-stream
                                socket :input t :output t :element-type 'character
                                       :external-format :utf-8 :buffering :full))
                      :handled)
            (ignore-errors (sb-bsd-sockets:socket-close socket)))))))
   :name "raw listener"))

(defun handled-p (thread)
  "True when THREAD, from HANDLE-ONE-CONNECTION, handled a connection."
  (eq :handled (sb-thread:join-thread thread :timeout 10 :default nil)))

(defun try-connect-without-blocking (path)
  "A socket connected to PATH, or NIL when the connection would block."
  (let ((socket (make-instance 'sb-bsd-sockets:local-socket :type :stream)))
    (setf (sb-bsd-sockets:non-blocking-mode socket) t)
    (handler-case (progn (sb-bsd-sockets:socket-connect socket path) socket)
      (error () (sb-bsd-sockets:socket-close socket) nil))))

(defun fill-listen-queue (path)
  "Connect to the listener at PATH, which never accepts, until a further
connection would block. Return the sockets; the caller closes them."
  (loop for socket = (try-connect-without-blocking path)
        for count from 0
        while socket
        collect socket
        when (> count 100) do (error "The listen queue at ~A never filled." path)))

;;; Output, exit codes, arguments (EX-1)

(test the-client-prints-one-line-per-string-of-a-query-and-nothing-to-stderr
  (with-client-server (path)
    (multiple-value-bind (exit out err) (run-client '("items") :socket path)
      (is (eql 0 exit))
      (is (equal (format nil "alpha~%beta~%") out))
      (is (equal "" err)))))

(test the-client-prints-the-value-of-ok-as-json
  (with-client-server (path)
    (multiple-value-bind (exit out) (run-client '("--json" "items") :socket path)
      (is (eql 0 exit))
      (let ((value (ignore-errors (com.inuoe.jzon:parse out))))
        (is (and (vectorp value) (= 2 (length value))) "the output was ~S" out)
        (when (and (vectorp value) (= 2 (length value)))
          (is (equal '("alpha" "beta")
                     (map 'list (lambda (item) (gethash "text" item)) value))))))))

(test a-command-prints-nothing-and-exits-0
  (with-client-server (path)
    (multiple-value-bind (exit out err) (run-client '("fine") :socket path)
      (is (eql 0 exit))
      (is (equal "" out))
      (is (equal "" err)))))

(test warnings-go-to-stderr-one-per-line-and-the-exit-is-0
  (with-client-server (path (command-entry 'warns (lambda () (warn "careful") (warn "again"))))
    (multiple-value-bind (exit out err) (run-client '("warns") :socket path)
      (is (eql 0 exit))
      (is (equal "" out))
      (is (equal (format nil "careful~%again~%") err)))))

(test an-error-reply-exits-1-with-its-name-and-message-on-stderr
  (with-client-server (path (command-entry 'refuses (lambda () (refuse "nothing like ~A" "that"))))
    (multiple-value-bind (exit out err) (run-client '("refuses") :socket path)
      (is (eql 1 exit))
      (is (equal "" out))
      (is (equal "refused: nothing like that" (string-right-trim '(#\Newline) err))))))

;;; Who is asking (IMP-247)

(test the-client-says-who-is-asking
  "ORRERY_ACTOR names the actor; without it a coding agent's environment makes
the caller an agent, and any other leaves it the user."
  (let ((noted '()))
    (with-client-server (path (command-entry 'who (lambda ()
                                                    (push (first (wm-actors *wm*)) noted))))
      (dolist (who '((("ORRERY_ACTOR" . "system") ("CLAUDECODE" . "1"))
                     (("CLAUDECODE" . "1"))
                     (("PI_CODING_AGENT" . "true"))
                     (("CODEX_VERSION" . "1.2"))
                     ()))
        (is (eql 0 (run-client '("who") :socket path :who who))
            "~S: the client failed" who))
      (is (eql 1 (run-client '("who") :socket path
                                     :who '(("ORRERY_ACTOR" . "robot"))))))
    (is (equal '(:system :agent :agent :agent :user) (reverse noted)))))

(test arguments-arrive-as-strings-exactly-as-typed
  (let ((received :nothing))
    (with-client-server (path (recording-entry 'record (lambda (arguments)
                                                         (setf received arguments))))
      (multiple-value-bind (exit) (run-client (list "record" "1" "a b" "say \"hi\"")
                                              :socket path)
        (is (eql 0 exit))
        (is (equal (list "1" "a b" "say \"hi\"") received))))))

(test a-final-dash-is-replaced-by-the-first-line-of-stdin-only
  (let ((received :nothing))
    (with-client-server (path (recording-entry 'record (lambda (arguments)
                                                         (setf received arguments))))
      (multiple-value-bind (exit) (run-client '("record" "first" "-") :socket path
                                              :input (format nil "picked line~%not this~%"))
        (is (eql 0 exit))
        (is (equal '("first" "picked line") received))))))

(test a-final-dash-at-end-of-input-exits-1-and-sends-nothing
  (with-socket-path (path)
    (with-listener (listener path)
      (multiple-value-bind (exit out err) (run-client '("fine" "-") :socket path :input "")
        (is (eql 1 exit))
        (is (equal "" out))
        (is (equal "" err))
        (is-false (pending-connection-p listener) "the client connected")))))

(test no-socket-at-the-path-exits-2-with-a-message
  (with-socket-path (path)
    (multiple-value-bind (exit out err) (run-client '("fine") :socket path)
      (is (eql 2 exit))
      (is (equal "" out))
      (is (plusp (length err))))))

(test a-server-that-closes-without-a-reply-exits-2-saying-the-request-may-still-run
  (with-socket-path (path)
    (with-listener (listener path)
      (let ((handler (handle-one-connection listener #'read-reply-line)))
        (multiple-value-bind (exit out err) (run-client '("fine") :socket path)
          (is (eql 2 exit))
          (is (equal "" out))
          (is (search "may still run" err) "stderr was ~S" err)
          (is-true (handled-p handler)))))))

(test the-default-path-is-built-from-the-runtime-directory-and-display
  (with-socket-path (unused)
    (let ((default (format nil "~A/orrery-wl-test.sock" (directory-of unused))))
      (with-session ()
        (let ((server (start-bounded-socket default :table (client-table))))
          (is-true server)
          (when server
            (unwind-protect
                 (multiple-value-bind (exit out)
                     (run-client '("items") :xdg-runtime-dir (directory-of unused)
                                            :wayland-display "wl-test")
                   (is (eql 0 exit))
                   (is (equal (format nil "alpha~%beta~%") out)))
              (stop-control-socket server))))))))

;;; The wait and the path grammar (EX-2, RV-047 F-3)

(test a-reply-delayed-past-half-a-second-is-printed
  (with-client-server (path (text-query 'slow (lambda () (sleep 1) '("late"))))
    (multiple-value-bind (exit out) (run-client '("slow") :socket path :timeout "5")
      (is (eql 0 exit))
      (is (equal (format nil "late~%") out)))))

(test no-reply-within-the-wait-exits-2-saying-the-request-may-still-run
  (with-socket-path (path)
    (with-listener (listener path)
      (let* ((release (sb-thread:make-semaphore))
             (handler (handle-one-connection
                       listener (lambda (stream)
                                  (read-reply-line stream)
                                  (sb-thread:wait-on-semaphore release :timeout 20)))))
        (multiple-value-bind (exit out err elapsed)
            (run-client '("fine") :socket path :timeout "1")
          (sb-thread:signal-semaphore release)
          (is (eql 2 exit) "the client ended with ~S" exit)
          (is (equal "" out))
          (is (search "may still run" err) "stderr was ~S" err)
          (is (< elapsed 5) "the client took ~S s" elapsed)
          (is-true (handled-p handler)))))))

(test with-the-listen-queue-full-the-client-exits-2-within-its-wait
  (with-socket-path (path)
    (with-listener (listener path :backlog 1)
      (declare (ignorable listener))
      (let ((held (fill-listen-queue path)))
        (unwind-protect
             (progn
               (is (plusp (length held)))
               (is (null (try-connect-without-blocking path))
                   "a further connection would not block, so the test shows nothing")
               (multiple-value-bind (exit out err elapsed)
                   (run-client '("fine") :socket path :timeout "1")
                 (is (eql 2 exit) "the client ended with ~S" exit)
                 (is (equal "" out))
                 (is (plusp (length err)))
                 (is (< elapsed 4) "the client took ~S s" elapsed)))
          (mapc #'sb-bsd-sockets:socket-close held))))))

(test a-wait-outside-the-grammar-exits-2-and-makes-no-connection
  (with-socket-path (path)
    (with-listener (listener path)
      (dolist (timeout '("0" "-1" "inf" "1e309" "3601" "abc" "0.0" ".5"))
        (multiple-value-bind (exit out err) (run-client '("fine") :socket path :timeout timeout)
          (is (eql 2 exit) "ORRERY_TIMEOUT ~S: the client ended with ~S" timeout exit)
          (is (equal "" out))
          (is (plusp (length err)) "ORRERY_TIMEOUT ~S: no message" timeout)
          (is-false (pending-connection-p listener)
                    "ORRERY_TIMEOUT ~S: the client connected" timeout))))))

(test waits-of-10-and-2.5-complete-a-request
  (with-client-server (path)
    (dolist (timeout '("10" "2.5"))
      (multiple-value-bind (exit out) (run-client '("items") :socket path :timeout timeout)
        (is (eql 0 exit) "ORRERY_TIMEOUT ~S: the client ended with ~S" timeout exit)
        (is (equal (format nil "alpha~%beta~%") out))))))

(test a-socket-path-outside-the-grammar-exits-2-and-makes-no-connection
  (with-socket-path (unused)
    (let ((path (format nil "~A/s,.sock" (directory-of unused))))
      (with-listener (listener path)
        (multiple-value-bind (exit out err) (run-client '("fine") :socket path)
          (is (eql 2 exit))
          (is (equal "" out))
          (is (plusp (length err)))
          (is-false (pending-connection-p listener) "the client connected"))))))

;;; The installed form (EX-3, RV-047 F-6): the package runs bin/orrery under
;;; orrery-run, which carries the client's tools (CHR-021).

(test the-packaged-client-runs-with-neither-jq-nor-socat-on-the-path
  (let ((runner (uiop:getenv "ORRERY_RUN")))
    (is (plusp (length runner))
        "ORRERY_RUN is unset or empty; `just integration` sets it to orrery-run")
    (when (plusp (length runner))
      (let ((bare (fresh-temporary-directory "bare")))
        (unwind-protect
             (let ((bare-path (string-right-trim "/" (uiop:native-namestring bare))))
               (is (null (directory (merge-pathnames "*.*" bare)))
                   "the PATH given is not empty")
               (is (null (probe-file (format nil "~A/jq" bare-path))))
               (is (null (probe-file (format nil "~A/socat" bare-path))))
               (with-client-server (path)
                 (multiple-value-bind (exit out err)
                     (run-bounded runner (list (client-program) "items")
                                  :clean t :bound 20
                                  :environment `(("PATH" . ,bare-path)
                                                 ("ORRERY_SOCKET" . ,path)
                                                 ("ORRERY_TIMEOUT" . "5")))
                   (is (eql 0 exit) "the client ended with ~S; stderr ~S" exit err)
                   (is (equal (format nil "alpha~%beta~%") out)))))
          (uiop:delete-directory-tree bare :validate t :if-does-not-exist :ignore))))))

;;; The record through the packaged client (SL-015 PHASE-03, EX-3), run as the
;;; test above runs it: bin/orrery under orrery-run (CHR-021).

(test the-packaged-client-writes-an-attribute-and-reads-it-back-over-the-wire
  ;; rejects: a client that splits the payload over several arguments, and a
  ;; write that reports success without reaching the windows query
  (let ((runner (uiop:getenv "ORRERY_RUN")))
    (is (plusp (length runner))
        "ORRERY_RUN is unset or empty; `just integration` sets it to orrery-run")
    (when (plusp (length runner))
      (with-session ()
        (spawn-windows 1)
        (with-control-socket (server :table (window-attribute-table))
          (let* ((window-id (gethash "id" (first (listed-items server "windows"))))
                 ;; PATH is inherited: the packaged client needs the tools a
                 ;; container image may have put beside it.
                 (environment `(("ORRERY_SOCKET" . ,(control-server-path server))
                                ("ORRERY_TIMEOUT" . "5"))))
            (multiple-value-bind (exit out err)
                (run-bounded runner (list (client-program)
                                          "set-window-attributes"
                                          (format nil "@~A" window-id)
                                          "{\"project\":\"acme\"}")
                             :bound 20 :environment environment)
              (declare (ignore out))
              (is (eql 0 exit) "the write ended with ~S; stderr ~S" exit err))
            (multiple-value-bind (exit out err)
                (run-bounded runner (list (client-program) "--json" "windows")
                             :bound 20 :environment environment)
              (is (eql 0 exit) "the query ended with ~S; stderr ~S" exit err)
              (let* ((value (ignore-errors (com.inuoe.jzon:parse out)))
                     (item (and (vectorp value)
                                (find window-id value
                                      :key (lambda (item) (gethash "id" item))
                                      :test #'equal)))
                     (record (and (hash-table-p item) (gethash "attributes" item))))
                (is (hash-table-p item)
                    "the windows reply holds no item for ~A: ~S" window-id out)
                (is (equal "acme" (and (hash-table-p record)
                                        (gethash "project" record)))
                    "the record of ~A is ~S" window-id record)))))))))

;;; Context attributes through the CLI and the socket (SL-048 PHASE-03, VT-3).
;;; The table is the shipped entries the test names, over the shipped types, so
;;; the contexts type's resolver and the attributes parser are the ones that run.

(defun context-attribute-table ()
  "A table of the shipped entries the context attribute tests ask for."
  (table-of (shipped-entry "commands")
            (shipped-entry "contexts")
            (shipped-entry "set-context-attributes")
            (shipped-entry "rename-context")
            (shipped-entry "switch-context")
            (shipped-entry "swap-context-next")))

(defun context-item-over (server &optional designator)
  "The item of the contexts query over SERVER for DESIGNATOR, a string, or the
whole list when NIL."
  (let ((items (listed-items-of (if designator
                                    (socket-call server "contexts" designator)
                                    (socket-call server "contexts")))))
    (if designator (first items) items)))

(defun listed-items-of (reply)
  "The items of a query REPLY, a list; NIL for an error reply."
  (and (succeeded-p reply) (coerce (gethash "ok" reply) 'list)))

(defun item-attributes-text (item)
  "The attributes of the contexts ITEM as compact JSON, key order fixed by the
server, to compare two reads."
  (com.inuoe.jzon:stringify (gethash "attributes" item)))

(defun client-writes-attributes (path context json)
  "Run the CLI's set-context-attributes on CONTEXT with the JSON text; the exit
code, standard output and standard error."
  (run-client (list "set-context-attributes" context json) :socket path))

(test context-attributes-through-cli-and-socket
  ;; rejects: a write that does not reach the contexts query, a merge that
  ;; replaces, a null that keeps the key, a designator form that reads another
  ;; context's record, an overlay that reads as a sequence member, and a write
  ;; refused for the wrong reason
  (with-session ()
    (with-control-socket (server :table (context-attribute-table))
      (let ((path (control-server-path server)))
        (labels ((ok (&rest arguments)
                   (multiple-value-bind (exit out err)
                       (run-client arguments :socket path)
                     (is (eql 0 exit) "~S exited ~S: ~A" arguments exit err)
                     out))
                 (write-ok (context json)
                   (multiple-value-bind (exit out err)
                       (client-writes-attributes path context json)
                     (is (eql 0 exit) "~A ~A exited ~S: ~A" context json exit err)
                     (is (equal "" out))))
                 (attributes (designator)
                   (let ((item (context-item-over server designator)))
                     (is (hash-table-p item) "no item for ~A" designator)
                     (and (hash-table-p item) (gethash "attributes" item)))))
          (ok "rename-context" "alpha")
          (ok "switch-context" "beta")
          (ok "switch-context" "alpha")
          ;; a fresh context has an empty object, not null
          (let ((fresh (attributes "alpha")))
            (is (and (hash-table-p fresh) (zerop (hash-table-count fresh)))
                "a fresh context reads ~S" fresh))
          ;; set, merge, overwrite, delete one key
          (write-ok "alpha" "{\"role\":\"editor\",\"tags\":[\"a\",\"b\"]}")
          (write-ok "alpha" "{\"zone\":\"north\"}")
          (write-ok "alpha" "{\"role\":\"viewer\"}")
          (let ((record (attributes "alpha")))
            (is (equal "viewer" (gethash "role" record)))
            (is (equalp #("a" "b") (gethash "tags" record)))
            (is (equal "north" (gethash "zone" record)))
            (is (= 3 (hash-table-count record)) "the record is ~S" record))
          (write-ok "alpha" "{\"zone\":null}")
          (let ((record (attributes "alpha")))
            (is (null (nth-value 1 (gethash "zone" record))) "zone survived: ~S" record)
            (is (= 2 (hash-table-count record)) "the record is ~S" record))
          ;; the same record by name, position and @id; another context's is its own
          (let* ((item (context-item-over server "alpha"))
                 (id (gethash "id" item))
                 (text (item-attributes-text item)))
            (is (equal text (item-attributes-text (context-item-over server "1"))))
            (is (equal text (item-attributes-text (context-item-over server (format nil "@~A" id)))))
            (is (equal id (gethash "id" (context-item-over server "1"))))
            (is (zerop (hash-table-count (attributes "beta")))
                "beta reads alpha's record")
            ;; the default list carries every context's own record
            (let ((alpha (find id (context-item-over server) :key (lambda (i) (gethash "id" i))
                                                              :test #'equal)))
              (is (equal text (item-attributes-text alpha)))))
          ;; an overlay: the pinned context, null position and recency, not current
          (let* ((pinned-id (in-wm (context-id (pinned-context))))
                 (designator (format nil "@~A" pinned-id)))
            (write-ok designator "{\"pad\":\"x\"}")
            (let ((item (context-item-over server designator)))
              (is (equal pinned-id (gethash "id" item)))
              (is (eq 'null (gethash "position" item)))
              (is (eq 'null (gethash "recency" item)))
              (is (eq nil (gethash "current" item)))
              (is (equal "x" (gethash "pad" (gethash "attributes" item)))))
            ;; and it is not in the default list
            (is (notany (lambda (item) (equal pinned-id (gethash "id" item)))
                        (context-item-over server))))
          ;; the picker's text lines are the name, position and @id, tab-separated, and
          ;; carry no attributes
          (let* ((out (ok "contexts"))
                 (lines (uiop:split-string out :separator '(#\Newline)))
                 (alpha-id (gethash "id" (context-item-over server "alpha"))))
            (is (equal (format nil "alpha~C1~C@~A" #\Tab #\Tab alpha-id) (first lines))
                "the picker's first line is not `name position id`: ~S" out)
            (is (not (search "editor" out)) "attributes in the text lines: ~S" out)
            (is (not (search "viewer" out)) "attributes in the text lines: ~S" out))
          ;; refusals name their reason and leave the record alone
          (flet ((refused-with (reply error-name fragment)
                   (is (equal error-name (err-of reply)) "answered ~S" reply)
                   (is (search fragment (or (and (hash-table-p reply) (gethash "message" reply)) ""))
                       "the message does not say ~S: ~S" fragment reply)))
            (refused-with (socket-call server "set-context-attributes" "nosuch" "{\"a\":\"1\"}")
                          "refused" "names no context")
            (refused-with (socket-call server "set-context-attributes" "@nosuch" "{\"a\":\"1\"}")
                          "refused" "no context has id")
            (refused-with (socket-call server "contexts" "nosuch") "refused" "names no context")
            (refused-with (socket-call server "set-context-attributes" "alpha" "{")
                          "bad-arguments" "attributes")
            (refused-with (socket-call server "set-context-attributes" "alpha" "[1]")
                          "bad-arguments" "attributes")
            ;; a value over the bound is told as a bad payload ...
            (refused-with (socket-call server "set-context-attributes" "alpha"
                                       (attribute-payload-text
                                        (list (cons "big" (make-string 300 :initial-element #\x)))))
                          "bad-arguments" "attributes")
            ;; ... and a merge that overflows the key bound, as a refusal
            (flet ((keys (prefix count)
                     (attribute-payload-text
                      (loop for index below count
                            collect (cons (format nil "~A~D" prefix index) "v")))))
              (is (succeeded-p (socket-call server "set-context-attributes" "alpha" (keys "p" 15))))
              (refused-with (socket-call server "set-context-attributes" "alpha" (keys "q" 17))
                            "refused" "attributes")))
          (is (null (gethash "q0" (gethash "attributes" (context-item-over server "alpha"))))
              "a refused merge was partly written")
          (is (= (+ 2 15) (hash-table-count (gethash "attributes" (context-item-over server "alpha")))))
          ;; the record survives a rename, a reorder and a window attach
          (let ((record (item-attributes-text (context-item-over server "alpha"))))
            (ok "rename-context" "gamma" "alpha")
            (is (equal record (item-attributes-text (context-item-over server "gamma"))))
            (ok "switch-context" "gamma")
            (ok "swap-context-next")
            (let ((item (context-item-over server "gamma")))
              (is (eql 2 (gethash "position" item)) "gamma did not move: ~S" item)
              (is (equal record (item-attributes-text item))))
            (spawn-windows 1)
            (let ((item (context-item-over server "gamma")))
              (is (plusp (length (gethash "windows" item))) "no window attached")
              (is (equal record (item-attributes-text item))))))))))

(test public-context-readers-guard-the-wm-thread
  ;; rejects: a context reader or the setter that answers a thread that does not
  ;; own the WM state, a setter that writes before it refuses, and a guard that
  ;; also refuses the WM thread
  (with-session ()
    (let ((wm *wm*))
      (flet ((guarded-p (text) (and text (search "call-in-wm" text) t)))
        (is-true (guarded-p (error-text #'trailing-context wm)))
        (is-true (guarded-p (error-text #'sequence-context-p wm (in-wm (current-context)))))
        (is-true (guarded-p (error-text #'contexts)))
        (is-true (guarded-p (error-text #'context-attributes 1)))
        (is-true (guarded-p (error-text #'set-context-attributes 1 '(("a" . "1")))))
        (is (null (in-wm (context-attributes 1))) "the guarded setter wrote"))
      ;; the same five, through the WM thread, answer
      (let ((answers (in-wm (list (trailing-context wm)
                                  (sequence-context-p wm (current-context))
                                  (length (contexts))
                                  (set-context-attributes 1 '(("a" . "1")))
                                  (context-attributes 1)))))
        (is (typep (first answers) 'context))
        (is-true (second answers))
        (is (eql 1 (third answers)))
        (is-true (fourth answers))
        (is (equal '(("a" . "1")) (fifth answers)))))))

;;; The feed of two displays, as a client of the socket reads it

(defun await-said (stream name said expected)
  "Read STREAM until an event NAME of which SAID answers EXPECTED, and answer it; an error
when the stream ends or falls silent first."
  (loop for event = (or (next-event stream)
                        (error "The stream ended before ~A said ~S." name expected))
        when (and (equal name (event-name event))
                  (equal expected (funcall said event)))
          return event))

(defun outputs-said (event)
  "(name held focused) of each output EVENT lists."
  (map 'list (lambda (output)
               (list (fact output "name") (fact output "held") (fact output "focused")))
       (fact event "outputs")))

(test the-feed-tells-of-two-displays
  (with-two-displays (display)
    (with-orrery (display)
      (await-displays)
      (let ((window (open-window-on "HEADLESS-1")))
        (with-control-socket (server)
          (with-event-stream (stream server)
            (flet ((told (&rest outputs)
                     (is-true (await-said stream "outputs" #'outputs-said outputs))))
              (let ((snapshot (next-event stream)))
                (is (equal '(("HEADLESS-1" nil t) ("HEADLESS-2" nil nil))
                           (outputs-said snapshot)))
                (is (equal '("HEADLESS-1")
                           (map 'list (lambda (each) (fact each "output"))
                                (fact snapshot "windows")))))
              (in-wm (focus-output :next))
              (told '("HEADLESS-1" nil nil) '("HEADLESS-2" nil t))
              (in-wm (toggle-hold))
              (told '("HEADLESS-1" nil nil) '("HEADLESS-2" t t))
              (switch-output display "HEADLESS-2" nil)
              (told '("HEADLESS-1" nil t))
              (place-displays display "--output" "HEADLESS-2" "--on")
              ;; back, it is the one used last again
              (told '("HEADLESS-1" nil nil) '("HEADLESS-2" t t))
              (in-wm (focus-window window)
                     (move-to-output :next))
              (is-true (await-said stream "window_changed"
                                   (lambda (event) (fact event "window" "output"))
                                   "HEADLESS-2")))))))))
