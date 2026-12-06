(in-package #:orrery/tests)

;;; ANSWER against a headless WM (SL-011 PHASE-09): one request line, one reply
;;; line. Every table is the test's own (STD-001); the one shipped entry is the
;;; commands query, since EX-2 is about what it lists.

(def-suite* control-headless :in :integration)

;;; Tables, requests and replies

(defun command-entry (name function &rest parameters)
  "A command entry called NAME that calls FUNCTION, over PARAMETERS."
  (make-entry :name name :kind :command :function function
              :parameters parameters))

(defun table-of (&rest entries)
  "A table of the string type and ENTRIES."
  (reduce #'table-add-entry entries
          :initial-value (table-add-type (make-table) (shipped-string-type))))

(defun ask (line provider)
  "ANSWER's reply to LINE under PROVIDER, parsed."
  (com.inuoe.jzon:parse (answer line provider)))

(defun ask-table (line table)
  "ASK of LINE over a provider that always gives TABLE."
  (ask line (lambda () table)))

(defun err-of (reply)
  "The error name of REPLY, or NIL for a success."
  (gethash "err" reply))

(defun listed-names (reply)
  "The names the commands query's REPLY lists."
  (map 'list (lambda (item) (gethash "name" item)) (gethash "ok" reply)))

;;; Holding the WM thread

(defun call-with-held-wm (function)
  "Call FUNCTION while the WM thread is busy inside a call, then release it."
  (let* ((held (sb-thread:make-semaphore))
         (release (sb-thread:make-semaphore))
         (holder (sb-thread:make-thread
                  (lambda ()
                    (in-wm (sb-thread:signal-semaphore held)
                           (sb-thread:wait-on-semaphore release :timeout 15))))))
    (unwind-protect
         (progn
           (is-true (sb-thread:wait-on-semaphore held :timeout 10)
                    "the WM thread was not held")
           (funcall function))
      (sb-thread:signal-semaphore release)
      (sb-thread:join-thread holder :timeout 10 :default nil))))

(defmacro with-held-wm (&body body)
  `(call-with-held-wm (lambda () ,@body)))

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
  (with-session ()
    (let* ((ran nil)
           (table (table-of (command-entry 'late (lambda () (setf ran t)))))
           (reply nil))
      (with-held-wm
        (setf reply (sb-thread:join-thread
                     (sb-thread:make-thread
                      (lambda ()
                        (handler-case (ask-table "{\"cmd\":\"late\"}" table)
                          (error (condition) condition))))
                     :timeout 15 :default :hung)))
      (is (equal "no-answer" (and (hash-table-p reply) (err-of reply))))
      (in-wm nil)
      (in-wm nil)
      (is (null ran)))))

(test requests-failing-before-the-call-post-nothing
  (with-session ()
    (let ((table (table-of (command-entry 'takes-text (constantly nil)
                                          (make-parameter 'text 'string)))))
      (with-held-wm
        (loop for (line name) in '(("not json" "malformed")
                                   ("{\"cmd\":\"no-such\"}" "unknown-command")
                                   ("{\"cmd\":\"takes-text\"}" "bad-arguments"))
              for started = (get-internal-real-time)
              do (is (equal name (err-of (ask-table line table))))
                 (is (< (- (get-internal-real-time) started)
                        (* 2 internal-time-units-per-second))
                     "~A was not answered promptly" name))
        (is (null (take-all (wm-mailbox *wm*))))))))

(test a-fault-building-the-reply-is-not-failed
  ;; failed is the command's own error; a reply the server cannot build is a
  ;; fault of the server, left to the serving loop.
  (with-session ()
    (let ((table (table-of (make-entry :name 'not-a-list :kind :query
                                       :function (constantly 42)))))
      (signals type-error (answer "{\"cmd\":\"not-a-list\"}" (lambda () table))))))

(test no-wm-replies-not-running
  (let ((table (table-of (command-entry 'fine (constantly nil)))))
    (is (equal "not-running" (err-of (ask-table "{\"cmd\":\"fine\"}" table))))))

;;; Success replies

(test lines-on-a-command-is-ignored
  (with-session ()
    (let* ((ran nil)
           (table (table-of (command-entry 'ran (lambda () (setf ran t))))))
      (is (equal "{\"ok\":null}"
                 (answer "{\"cmd\":\"ran\",\"lines\":true}" (lambda () table))))
      (is-true ran))))

(test warning-rides-an-ok-reply
  (with-session ()
    (let* ((table (table-of (command-entry 'warns (lambda () (warn "careful")))))
           (reply (ask-table "{\"cmd\":\"warns\"}" table)))
      (is (eq 'null (gethash "ok" reply)))
      (is (equalp #("careful") (gethash "warnings" reply))))))
