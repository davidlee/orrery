;;;; Control: the refusal, the command table as a value, the argument parsers,
;;;; requests, calls and replies. Pure: every table is built here (STD-001).
;;;; See SL-011 design § The wire, § The command table.

(in-package #:orrery/tests)

(def-suite* control :in :unit)

;;; Fixture: a table of three parameter types and two entries.
;;;
;;;   ctl-probe  (command)  (from window) &optional (to window) (label string)
;;;   ctl-listing (query)   fields id, app-id, n, focused, tags, members, parts
;;;                         line  id, app-id, n
;;;
;;; The window type resolves (:id "goneN") by refusing, any other id to
;;; (:live ID), so a test sees both resolution and refusal.

(defun resolve-test-window (designator)
  (let ((id (second designator)))
    (if (eql 0 (search "gone" id))
        (refuse "no window ~A" id)
        (list :live id))))

(defparameter *test-listing-fields*
  '((id :id) (app-id :string) (n :integer) (focused :boolean)
    (tags :strings) (members :ids) (parts :objects)))

(defun control-table (&key (function #'identity))
  "A table whose command CTL-PROBE calls FUNCTION."
  (table-add-entry
   (table-add-entry
    (reduce #'table-add-type
            (list (make-parameter-type 'context #'parse-context-designator)
                  (make-parameter-type 'window #'parse-window-designator
                                       #'resolve-test-window)
                  (make-parameter-type 'string #'parse-string-argument))
            :initial-value (make-table))
    (make-entry :name 'ctl-probe :kind :command :function function
                :parameters (list (make-parameter 'from 'window)
                                  (make-parameter 'to 'window t)
                                  (make-parameter 'label 'string t))))
   (make-entry :name 'ctl-listing :kind :query :function #'identity
               :fields *test-listing-fields* :line '(id app-id n))))

(defun table-call (name arguments &key lines-p (table (control-table)))
  "A call of TABLE's entry NAME with parsed ARGUMENTS."
  (make-call :entry (find-entry table name) :arguments arguments
             :lines-p lines-p))

(defun request-error-named-p (name result)
  (and (request-error-p result) (eq name (request-error-name result))))

;;; refuse

(test refuse-signals-a-warning-that-handlers-see-as-a-refusal
  (let ((seen (handler-case (refuse "no ~A ~D" "window" 3)
                (refusal (c) c))))
    (is (typep seen 'simple-warning))
    (is (string= "no window 3" (princ-to-string seen)))))

(test refuse-returns-nil-when-muffled
  (is (null (handler-bind ((warning #'muffle-warning))
              (refuse "nothing")))))

;;; the table

(test adding-an-entry-gives-a-new-table-and-leaves-the-old-one
  (let* ((old (make-table))
         (entry (make-entry :name 'ctl-add :kind :command
                            :function #'identity))
         (new (table-add-entry old entry)))
    (is (null (find-entry old "ctl-add")))
    (is (eq entry (find-entry new "ctl-add")))))

(test find-entry-looks-up-the-lower-case-wire-name
  (is (string= "ctl-probe" (wire-name 'ctl-probe)))
  (let ((table (control-table)))
    (is (eq 'ctl-probe (entry-name (find-entry table "ctl-probe"))))
    (is (null (find-entry table "no-such-command")))))

(test an-entry-keeps-what-it-was-given
  (let* ((function (lambda ()))
         (entry (make-entry :name 'ctl-keep :kind :query :function function
                            :documentation "doc" :fields '((id :id))
                            :line '(id)))
         (found (find-entry (table-add-entry (make-table) entry) "ctl-keep")))
    (is (eq function (entry-function found)))
    (is (string= "doc" (entry-documentation found)))
    (is (eq :query (entry-kind found)))
    (is (equal '((id :id)) (entry-fields found)))
    (is (equal '(id) (entry-line found)))))

(test two-symbols-with-the-same-name-clash
  (let* ((original (make-entry :name 'ctl-twin :kind :command
                               :function #'identity))
         (table (table-add-entry (make-table) original)))
    (signals error
      (table-add-entry table (make-entry :name :ctl-twin :kind :command
                                         :function #'identity)))
    (is (eq original (find-entry table "ctl-twin")))))

(test a-command-and-a-query-of-one-symbol-clash
  (let* ((original (make-entry :name 'ctl-both :kind :command
                               :function #'identity))
         (table (table-add-entry (make-table) original)))
    (signals error
      (table-add-entry table (make-entry :name 'ctl-both :kind :query
                                         :function #'identity)))
    (is (eq original (find-entry table "ctl-both")))))

(test re-adding-an-entry-of-the-same-symbol-and-kind-replaces-it
  (let* ((old (make-entry :name 'ctl-redo :kind :command :function #'car))
         (new (make-entry :name 'ctl-redo :kind :command :function #'cdr))
         (first (table-add-entry (make-table) old))
         (second (table-add-entry first new)))
    (is (eq new (find-entry second "ctl-redo")))
    (is (eq old (find-entry first "ctl-redo")))))

(test subscribe-is-a-reserved-name
  "No entry, command or query, of any symbol package, may take subscribe."
  (dolist (kind '(:command :query))
    (dolist (name (list 'subscribe :subscribe (make-symbol "subscribe")))
      (let ((entry (make-entry :name name :kind kind :function #'identity)))
        (signals error (table-add-entry (make-table) entry))
        (signals error (table-add-entry (control-table) entry)))))
  (is (eq 'subscribed
          (entry-name (find-entry
                       (table-add-entry
                        (make-table)
                        (make-entry :name 'subscribed :kind :command
                                    :function #'identity))
                       "subscribed")))))

(test adding-a-type-gives-a-new-table-and-replaces-a-type-of-the-same-name
  (let* ((old-type (make-parameter-type 'ctl-type #'identity))
         (new-type (make-parameter-type 'ctl-type #'list))
         (empty (make-table))
         (first (table-add-type empty old-type))
         (second (table-add-type first new-type)))
    (is (null (find-type empty 'ctl-type)))
    (is (eq old-type (find-type first 'ctl-type)))
    (is (eq new-type (find-type second 'ctl-type)))
    (is (eq #'list (type-parse (find-type second 'ctl-type))))
    (is (eq 'ctl-type (type-name new-type)))))

;;; parsers

(test the-context-parser-accepts-ids-positions-and-names
  (is (parsed-as-expected-p
       #'parse-context-designator
       '(("@abc" (:id "abc")) ("3" 3) ("12" 12) (3 3) ("work" "work")
         ("@a b" (:id "a b"))))))

(test the-context-parser-rejects-what-names-nothing
  (is (parsed-as-expected-p
       #'parse-context-designator
       '(("@" nil) ("0" nil) ("00" nil) (0 nil) (-2 nil) ("" nil)
         (1.5 nil) (nil nil) (:work nil)))))

(test the-context-parser-reads-only-the-text-after-the-last-tab
  (is (parsed-as-expected-p
       #'parse-context-designator
       `((,(tab-joined "x" "@a") (:id "a"))
         (,(tab-joined "title" "work") "work")
         (,(tab-joined "foo" "3") 3)
         (,(tab-joined "work" "1" "@k") (:id "k"))
         (,(tab-joined "x" "@") nil)
         (,(tab-joined "foo" "") nil)))))

(test the-window-parser-reads-an-id-and-rejects-text-that-is-neither-form
  (is (parsed-as-expected-p
       #'parse-window-designator
       `(("@w" (:id "w")) ("foot" nil) (3 nil) ("@" nil) ("" nil)
         (,(tab-joined "foot" "@w") (:id "w"))
         (,(tab-joined "@w" "foot") nil)))))

(test the-window-parser-reads-a-process-and-leaves-other-values-to-the-attribute
  ;; rejects: a pid kept as text, and process=VALUE refused as malformed when
  ;; VALUE is no pid, though it is a sound attribute designator
  (is (parsed-as-expected-p
       #'parse-window-designator
       `(("process=42" (:process 42))
         (,(tab-joined "foot" "process=42") (:process 42))
         ("process=0" (:attribute "process" "=" "0"))
         ("process=4x" (:attribute "process" "=" "4x"))
         ("process=" nil)))))

(test the-string-parser-keeps-the-whole-string
  (let ((text (format nil "a~Cb" #\Tab)))
    (is (string= text (parse-string-argument text))))
  (is (string= "" (parse-string-argument "")))
  (is (null (parse-string-argument 3))))

(test parse-pad-mode-takes-the-two-modes-and-nothing-else
  (is (parsed-as-expected-p
       #'parse-pad-mode
       '(("skip" :skip) ("show" :show)
         ("hide" nil) ("SHOW" nil) (":show" nil) ("" nil) (1 nil) (nil nil)
         (:show nil)))))

(test parse-minimise-scope-takes-the-two-scopes-and-nothing-else
  (is (parsed-as-expected-p
       #'parse-minimise-scope
       '(("others" :others) ("all" :all)
         ("none" nil) ("ALL" nil) (":all" nil) ("" nil) (1 nil) (nil nil)
         (:all nil)))))

(test parse-tier-name-takes-the-three-names-and-nothing-else
  (is (parsed-as-expected-p
       #'parse-tier-name
       '(("floats" :floats) ("pinned" :pinned) ("pad" :pad)
         ("tiles" nil) ("FLOATS" nil) ("floats " nil) (":floats" nil)
         ("" nil) ("@pad" nil) (1 nil) (nil nil) (:floats nil)))))

;;; parse-request

(test parse-request-reads-cmd-with-defaults
  (let ((request (parse-request "{\"cmd\":\"ctl-probe\"}")))
    (is (request-p request))
    (is (string= "ctl-probe" (request-command request)))
    (is (null (request-arguments request)))
    (is (null (request-lines-p request)))))

(test parse-request-reads-args-and-lines
  (let ((request
          (parse-request
           (format nil "{\"cmd\":\"c\",\"args\":[\"@a\",3,\"s\"],\
                        \"lines\":true}~%"))))
    (is (request-p request))
    (is (equal '("@a" 3 "s") (request-arguments request)))
    (is (eq t (request-lines-p request)))
    (is (null (request-lines-p
               (parse-request "{\"cmd\":\"c\",\"lines\":false}"))))))

(test a-request-declares-its-actor-and-an-undeclared-one-is-the-users
  (is (eq :user (request-actor (parse-request "{\"cmd\":\"c\"}"))))
  (dolist (actor *actors*)
    (is (eq actor (request-actor
                   (parse-request (format nil "{\"cmd\":\"c\",\"actor\":\"~(~A~)\"}"
                                          actor)))))))

(test an-actor-outside-the-vocabulary-is-malformed
  (dolist (actor '("\"robot\"" "\"User\"" "\"\"" "1" "null" "true" "[\"agent\"]"))
    (let ((line (format nil "{\"cmd\":\"c\",\"actor\":~A}" actor)))
      (is (request-error-named-p :malformed (parse-request line)) "~S" line))))

(test parse-request-calls-each-malformed-shape-malformed
  (dolist (line '("not json" "{\"cmd\":\"x\"} extra" "{\"cmd\":\"x\"}{}"
                  "[]" "\"x\"" "3"
                  "{}" "{\"cmd\":1}" "{\"cmd\":null}"
                  "{\"cmd\":\"x\",\"bogus\":1}"
                  "{\"cmd\":\"x\",\"args\":\"a\"}" "{\"cmd\":\"x\",\"args\":{}}"
                  "{\"cmd\":\"x\",\"args\":[1.5]}"
                  "{\"cmd\":\"x\",\"args\":[true]}"
                  "{\"cmd\":\"x\",\"args\":[false]}"
                  "{\"cmd\":\"x\",\"args\":[null]}"
                  "{\"cmd\":\"x\",\"args\":[{}]}"
                  "{\"cmd\":\"x\",\"args\":[[]]}"
                  "{\"cmd\":\"x\",\"lines\":\"yes\"}"
                  "{\"cmd\":\"x\",\"lines\":1}"
                  "{\"cmd\":\"x\",\"lines\":null}"))
    (let ((result (parse-request line)))
      (is (request-error-named-p :malformed result) "~S gave ~S" line result)
      (when (request-error-p result)
        (is (stringp (request-error-message result)))))))

(test a-subscription-names-the-events-it-wants
  "A subscription keeps the event names in the order sent, or NIL for all."
  (let ((wanted (parse-request
                 "{\"cmd\":\"subscribe\",\"events\":[\"focus\",\"context_opened\"]}")))
    (is (subscription-p wanted) "~S is not a subscription" wanted)
    (when (subscription-p wanted)
      (is (not (request-p wanted)))
      (is (equal '("focus" "context_opened")
                 (subscription-events wanted)))))
  ;; one name, and a string that names no event: both are subscriptions
  (dolist (name '("focus" ""))
    (is (equal (list name)
               (subscription-events
                (parse-request
                 (format nil "{\"cmd\":\"subscribe\",\"events\":[\"~A\"]}" name))))))
  (is (request-p (parse-request "{\"cmd\":\"Subscribe\"}")))
  (let ((all (parse-request "{\"cmd\":\"subscribe\"}")))
    (is (subscription-p all) "~S is not a subscription" all)
    (when (subscription-p all)
      (is (null (subscription-events all))))))

(test each-malformed-subscription-is-malformed
  "Events must be a non-empty array of strings, and no other key is allowed."
  (dolist (line '("{\"cmd\":\"subscribe\",\"events\":\"focus\"}"
                  "{\"cmd\":\"subscribe\",\"events\":null}"
                  "{\"cmd\":\"subscribe\",\"events\":1}"
                  "{\"cmd\":\"subscribe\",\"events\":true}"
                  "{\"cmd\":\"subscribe\",\"events\":false}"
                  "{\"cmd\":\"subscribe\",\"events\":{}}"
                  "{\"cmd\":\"subscribe\",\"events\":[]}"
                  "{\"cmd\":\"subscribe\",\"events\":[1]}"
                  "{\"cmd\":\"subscribe\",\"events\":[\"focus\",1]}"
                  "{\"cmd\":\"subscribe\",\"events\":[\"focus\",null]}"
                  "{\"cmd\":\"subscribe\",\"events\":[\"focus\",false]}"
                  "{\"cmd\":\"subscribe\",\"EVENTS\":[\"focus\"]}"
                  "{\"cmd\":\"subscribe\",\"args\":[]}"
                  "{\"cmd\":\"subscribe\",\"lines\":false}"
                  "{\"cmd\":\"subscribe\",\"bogus\":1}"))
    (let ((result (parse-request line)))
      (is (request-error-named-p :malformed result) "~S gave ~S" line result)
      (when (request-error-p result)
        (is (stringp (request-error-message result)))))))

(test events-on-another-command-is-malformed
  "An events key is malformed on any command but subscribe."
  (dolist (line '("{\"cmd\":\"ctl-probe\",\"events\":[\"focus\"]}"
                  "{\"cmd\":\"no-such-command\",\"events\":[]}"))
    (let ((result (parse-request line)))
      (is (request-error-named-p :malformed result) "~S gave ~S" line result))))

;;; validate-request

(defun validated (command &rest arguments)
  (validate-request (make-request :command command :arguments arguments)
                    (control-table)))

(test validate-request-parses-arguments-into-a-call
  (let ((call (validated "ctl-probe" "@a" "@b" "text")))
    (is (call-p call))
    (is (eq 'ctl-probe (entry-name (call-entry call))))
    (is (equal '((:id "a") (:id "b") "text") (call-arguments call)))))

(test validate-request-omits-omitted-optionals
  (is (= 1 (length (call-arguments (validated "ctl-probe" "@a")))))
  (is (= 2 (length (call-arguments (validated "ctl-probe" "@a" "@b"))))))

(test validate-request-carries-lines-p-to-the-call
  (let ((request (make-request :command "ctl-probe" :arguments '("@a")
                               :lines-p t)))
    (is (call-lines-p (validate-request request (control-table))))))

(test validate-request-refuses-an-unknown-command
  (is (request-error-named-p :unknown-command (validated "no-such-command"))))

(test validate-request-counts-arguments-both-ways
  (let ((few (validated "ctl-probe"))
        (many (validated "ctl-probe" "@a" "@b" "x" "y")))
    (is (request-error-named-p :bad-arguments few))
    (is (request-error-named-p :bad-arguments many))
    (is (search "ctl-probe" (request-error-message few)))
    (is (search "ctl-probe" (request-error-message many)))))

(test validate-request-names-the-parameter-it-cannot-parse
  (let ((result (validated "ctl-probe" "@a" "foot")))
    (is (request-error-named-p :bad-arguments result))
    (is (alexandria:starts-with-subseq "to:" (request-error-message result)))
    (is (search "foot" (request-error-message result))))
  (is (alexandria:starts-with-subseq
       "from:" (request-error-message (validated "ctl-probe" "foot")))))

(test a-bad-tier-name-is-a-bad-argument
  (let ((table (table-add-type (table-add-entry (make-table)
                                               (shipped-entry "hide-tier"))
                               (shipped-type "tier-name"))))
    (let ((bad (validate-request (make-request :command "hide-tier"
                                               :arguments '("tiles"))
                                 table)))
      (is (request-error-named-p :bad-arguments bad))
      (when (request-error-p bad)
        (is (search "tier-name" (request-error-message bad)))))
    (let ((call (validate-request (make-request :command "hide-tier"
                                                :arguments '("pinned"))
                                  table)))
      (is (call-p call))
      (when (call-p call)
        (is (equal '(:pinned) (call-arguments call)))))))

(test validate-request-does-not-resolve-arguments
  (is (call-p (validated "ctl-probe" "@gone1"))))

;;; perform-call

(test perform-call-returns-the-value-of-the-function-on-resolved-arguments
  (let* ((received nil)
         (table (control-table :function (lambda (&rest arguments)
                                           (setf received arguments)
                                           :result))))
    (is (equal '(:done :result nil)
               (perform-call (table-call "ctl-probe"
                                         '((:id "a") (:id "b") "text")
                                         :table table)
                             table)))
    (is (equal '((:live "a") (:live "b") "text") received))))

(test perform-call-resolves-every-argument-through-its-type
  (let* ((received nil)
         (table (table-add-type
                 (control-table :function (lambda (&rest arguments)
                                            (setf received arguments)))
                 (make-parameter-type 'string #'parse-string-argument
                                      #'string-upcase))))
    (perform-call (table-call "ctl-probe" '((:id "a") (:id "b") "text")
                              :table table)
                  table)
    (is (equal '((:live "a") (:live "b") "TEXT") received))))

(test perform-call-serves-the-function-from-the-table-it-was-given
  (let* ((served :unset)
         (table (control-table :function (lambda (&rest arguments)
                                           (declare (ignore arguments))
                                           (setf served *serving-table*)))))
    (perform-call (table-call "ctl-probe" '((:id "a")) :table table) table)
    (is (eq table served))
    (is (null *serving-table*))))

(test perform-call-collects-and-muffles-warnings
  (let* ((escaped nil)
         (table (control-table :function (lambda (&rest arguments)
                                           (declare (ignore arguments))
                                           (warn "careful ~D" 1)
                                           (warn "again")
                                           7)))
         (outcome (handler-bind ((warning (lambda (c) (setf escaped c))))
                    (perform-call
                     (table-call "ctl-probe" '((:id "a")) :table table)
                     table))))
    (is (null escaped))
    (is (equal '(:done 7 ("careful 1" "again")) outcome))))

(test perform-call-refuses-without-calling-when-resolution-refuses
  (let* ((called nil)
         (table (control-table :function (lambda (&rest arguments)
                                           (declare (ignore arguments))
                                           (setf called t))))
         (outcome (perform-call
                   (table-call "ctl-probe" '((:id "gone1") (:id "gone2"))
                               :table table)
                   table)))
    (is (not called))
    (is (equal '(:refused ("no window gone1" "no window gone2")) outcome))))

(test perform-call-reports-a-refusal-the-function-makes
  (let* ((table (control-table :function (lambda (&rest arguments)
                                           (declare (ignore arguments))
                                           (warn "just a note")
                                           (refuse "not ~A" "now"))))
         (outcome (perform-call
                   (table-call "ctl-probe" '((:id "a")) :table table)
                   table)))
    (is (equal '(:refused ("not now")) outcome))))

(test perform-call-does-not-catch-errors
  (let ((table (control-table :function (lambda (&rest arguments)
                                          (declare (ignore arguments))
                                          (error "boom")))))
    (signals error
      (perform-call (table-call "ctl-probe" '((:id "a")) :table table) table))))

;;; replies

(test a-command-reply-acknowledges-with-null-whatever-it-returned
  (is (string= "{\"ok\":null}"
               (reply-json (table-call "ctl-probe" nil) '(:done 42 nil)))))

(test warnings-ride-on-ok
  (is (string= "{\"ok\":null,\"warnings\":[\"a\",\"b \\\"q\\\"\"]}"
               (reply-json (table-call "ctl-probe" nil)
                           '(:done nil ("a" "b \"q\""))))))

(test refusals-join-into-one-message-a-line-each
  (is (string= "{\"err\":\"refused\",\"message\":\"a\\nb\"}"
               (reply-json (table-call "ctl-probe" nil)
                           '(:refused ("a" "b"))))))

(test error-replies-name-the-error-in-lower-case
  (is (string= "{\"err\":\"unknown-command\",\"message\":\"no such: x\"}"
               (encode-reply (error-reply :unknown-command "no such: x"))))
  (is (string= "{\"err\":\"malformed\",\"message\":\"bad\"}"
               (encode-reply (request-error-reply
                              (make-request-error :name :malformed
                                                  :message "bad"))))))

(test a-call-that-finds-the-wm-still-running-replies-failed
  ;; Any error the call signals is failed; still-running is one (SL-049).
  (sb-int:encapsulate 'call-in-wm 'still-running
                      (lambda (function &rest arguments)
                        (declare (ignore function arguments))
                        (error 'still-running)))
  (unwind-protect
       (let ((reply (orrery.session::reply-from-wm (lambda () nil) 1 :user #'identity)))
         (is (search "\"err\":\"failed\"" (encode-reply reply))))
    (sb-int:unencapsulate 'call-in-wm 'still-running)))

(define-condition not-an-error (serious-condition) ()
  (:report "orrery test: a serious condition that is not an error"))

(test a-socket-call-failing-with-a-serious-condition-replies-failed
  ;; DEC-444 item 2: the socket answers failed for any serious condition, not
  ;; only an ERROR. The call fails once, on the WM thread, and is reported once;
  ;; the caller's failed reply is its outcome, not a second report.
  (let ((table (table-of (command-entry 'not-erroring (lambda () (error 'not-an-error)))
                         (command-entry 'fine (constantly nil))))
        (reports '()))
    (with-saved-values (*report-contained*)
      ;; The global value: the WM thread reports through it, not through a
      ;; binding of this thread.
      (setf *report-contained* (lambda (kind what condition frames)
                                 (declare (ignore frames))
                                 (push (list kind what (type-of condition)) reports)))
      (with-running-wm ((make-test-wm))
        (with-control-socket (server :table table)
          (let ((reply (exchange server (request-line "not-erroring"))))
            (is (equal "failed" (err-of reply)) "the reply was ~S" reply)
            (is (search "not an error" (gethash "message" reply))
                "the reply does not carry the report: ~S" reply))
          (is (succeeded-p (exchange server (request-line "fine")))
              "the next call was not served"))))
    (is (equal '((:contained "a call into the WM thread" not-an-error)) reports))))

(test snake-case-turns-hyphens-into-underscores
  (is (string= "app_id" (snake-case 'app-id)))
  (is (string= "id" (snake-case 'id))))

(defparameter *test-item*
  '(:id "w1" :app-id nil :n 3 :focused t :tags ("x" "y") :members nil
    :parts ((:name "p" :size 2 :on t :off nil))))

(test a-query-reply-encodes-each-field-by-type-in-field-order
  (is (string= (concatenate
                'string
                "{\"ok\":[{\"id\":\"w1\",\"app_id\":null,\"n\":3,"
                "\"focused\":true,\"tags\":[\"x\",\"y\"],\"members\":[],"
                "\"parts\":[{\"name\":\"p\",\"size\":2,\"on\":true,"
                "\"off\":false}]}]}")
               (reply-json (table-call "ctl-listing" nil)
                           (list :done (list *test-item*) nil)))))

(test a-query-reply-encodes-empty-arrays-and-nils-as-the-field-type-says
  (is (string= (concatenate
                'string
                "{\"ok\":[{\"id\":\"w2\",\"app_id\":\"foot\",\"n\":null,"
                "\"focused\":false,\"tags\":[],\"members\":[\"a\",\"b\"],"
                "\"parts\":[]}]}")
               (reply-json (table-call "ctl-listing" nil)
                           (list :done
                                 (list '(:id "w2" :app-id "foot" :n nil
                                         :focused nil :tags nil
                                         :members ("a" "b") :parts nil))
                                 nil)))))

(test a-query-with-no-items-replies-with-an-empty-array
  (is (string= "{\"ok\":[]}"
               (reply-json (table-call "ctl-listing" nil) '(:done nil nil))))
  (is (string= "{\"ok\":[],\"warnings\":[\"w\"]}"
               (reply-json (table-call "ctl-listing" nil)
                           '(:done nil ("w"))))))

(test encode-item-writes-the-bare-id
  (let ((json (encode-reply (encode-item '((id :id)) '(:id "w1")))))
    (is (string= "{\"id\":\"w1\"}" json))))

(test encode-item-encodes-items-within-items
  "A nested item, a list of them and the times in both use one function of time."
  (let ((fields '((one (:item (at :time))) (none (:item (at :time)))
                  (many (:items (at :time) (rule :symbol)))))
        (item '(:one (:at 1) :none nil
                :many ((:at 0 :rule share-h) (:at nil :rule :pad)))))
    (is (string= (concatenate
                  'string
                  "{\"one\":{\"at\":\"t1\"},\"none\":null,"
                  "\"many\":[{\"at\":\"t0\",\"rule\":\"share-h\"},"
                  "{\"at\":null,\"rule\":\"pad\"}]}")
                 (encode-reply
                  (encode-item fields item
                               (lambda (instant) (format nil "t~D" instant))))))))

(test a-number-field-is-a-double-and-nil-is-null
  ;; rejects: writing integer 2 as 2 (not 2.0), a rational as a ratio or
  ;; single float, or nil as false
  (flet ((encoded (value)
           (encode-reply (encode-item '((n :number)) (list :n value)))))
    (is (string= "{\"n\":2.0}" (encoded 2)))
    (is (string= "{\"n\":0.3333333333333333}" (encoded 1/3)))
    (is (string= "{\"n\":0.5}" (encoded 0.5)))
    (is (string= "{\"n\":null}" (encoded nil)))))

(test params-encode-each-value-by-its-type
  ;; rejects: encoding every param as a double or a plain value, encoding
  ;; symbols as Lisp syntax, or dropping t
  (is (eql 8 (orrery.model::encode-param-value 8)))
  (let ((fields '((p :params)))
        (item '(:p (:margin 8 :ratio 1/2 :whole 1 :scale 1.5
                    :label "text" :enabled t :easing :cubic-out
                    :rule share-h :widths (1/4 1/2)))))
    (is (string= (concatenate
                  'string
                  "{\"p\":{\"margin\":8,\"ratio\":0.5,\"whole\":1,"
                  "\"scale\":1.5,\"label\":\"text\",\"enabled\":true,"
                  "\"easing\":\"cubic-out\",\"rule\":\"share-h\","
                  "\"widths\":[0.25,0.5]}}")
                 (encode-reply (encode-item fields item))))))

(test a-nil-param-is-an-empty-array-not-an-absent-key
  ;; rejects: encoding nil as null or false, or adding a widths key where the
  ;; plist has none
  (let ((fields '((p :params))))
    (let ((nil-widths (encode-reply (encode-item fields '(:p (:widths nil)))))
          (no-widths (encode-reply (encode-item fields '(:p (:margin 8))))))
      (is (string= "{\"p\":{\"widths\":[]}}" nil-widths))
      (is (string= "{\"p\":{\"margin\":8}}" no-widths))
      (is (not (string= nil-widths no-widths))))))

(test params-keys-are-snake-case-in-plist-order
  ;; rejects: camelCase or hyphen keys, or sorting the keys
  (is (string= "{\"p\":{\"z_key\":1,\"a_key\":2}}"
               (encode-reply (encode-item '((p :params))
                                          '(:p (:z-key 1 :a-key 2)))))))

(test a-nil-params-plist-is-null
  ;; rejects: encoding no params as an empty object {}
  (is (string= "{\"p\":null}"
               (encode-reply (encode-item '((p :params)) '(:p nil))))))

(test a-nil-symbol-field-is-null
  ;; rejects: leaving nil to jzon, which writes false, or lower-casing
  ;; away the name of a symbol
  (is (string= "{\"r\":null}"
               (encode-reply (encode-item '((r :symbol)) '(:r nil)))))
  (is (string= "{\"r\":\"share-h\"}"
               (encode-reply (encode-item '((r :symbol)) '(:r share-h))))))

(test lines-reply-gives-the-line-fields-joined-by-tabs
  (is (string= "{\"ok\":[\"@w1\\tfoot\\t3\",\"@w2\\t\\t\"]}"
               (reply-json (table-call "ctl-listing" nil :lines-p t)
                           '(:done ((:id "w1" :app-id "foot" :n 3)
                                    (:id "w2" :app-id nil :n nil))
                             nil)))))

(test a-boolean-line-field-reads-true-or-false
  (let ((fields '((name :string) (shown :boolean))))
    (is (string= (tab-joined "pad" "true")
                 (item-line fields '(name shown) '(:name "pad" :shown t))))
    (is (string= (tab-joined "pad" "false")
                 (item-line fields '(name shown) '(:name "pad" :shown nil))))))

(test a-symbol-and-strings-in-a-line-are-a-wire-name-and-words
  (let ((fields '((command :symbol) (keys :strings))))
    (is (string= (tab-joined "share-h" "Super+a b")
                 (item-line fields '(command keys)
                            '(:command share-h :keys ("Super+a" "b")))))
    (is (string= (tab-joined "" "")
                 (item-line fields '(command keys) '(:command nil :keys nil))))))

(test a-title-with-a-tab-and-a-newline-is-one-line
  (let* ((title (format nil "a~Cb~%c~C" #\Tab #\Tab))
         (line (item-line *test-listing-fields* '(id app-id n)
                          (list :id "w1" :app-id title :n 3))))
    (is (string= (format nil "@w1~Ca b c ~C3" #\Tab #\Tab) line))
    (is (not (find #\Newline line)))
    (is (= 2 (count #\Tab line)))))

(test a-line-reply-with-a-title-with-a-tab-and-a-newline-is-one-json-line
  (let ((json (reply-json (table-call "ctl-listing" nil :lines-p t)
                          (list :done
                                (list (list :id "w1"
                                            :app-id (format nil "a~Cb~%c" #\Tab)
                                            :n 3))
                                nil))))
    (is (string= "{\"ok\":[\"@w1\\ta b c\\t3\"]}" json))
    (is (not (find #\Newline json)))))

(test other-control-characters-in-a-line-value-become-spaces
  (is (string= (format nil "@w1~Ca b c~C" #\Tab #\Tab)
               (item-line *test-listing-fields* '(id app-id n)
                          (list :id "w1"
                                :app-id (coerce '(#\a #\Return #\b #\Rubout #\c)
                                                'string))))))

;;; SL-011 PHASE-03: defining commands. Definitions are evaluated at run time
;;; (EVAL of a quoted form) in a table the test owns, so a macro's compile-time
;;; checks see that table and no test publishes into the shipped one.

(defun rejects-p (form)
  "True when evaluating FORM signals an error."
  (handler-case (progn (eval form) nil)
    (error () t)))

(defun expansion-error-p (form)
  "True when expanding the macro call FORM signals an error."
  (handler-case (progn (macroexpand-1 form) nil)
    (error () t)))

(defun parameter-summary (entry)
  "ENTRY's parameters as (name type optional-p) lists."
  (mapcar (lambda (parameter)
            (list (parameter-name parameter)
                  (parameter-type parameter)
                  (and (parameter-optional-p parameter) t)))
          (entry-parameters entry)))

;;; defcommand and defquery (EX-1)

(test a-defined-command-is-called-as-before
  (with-fresh-command-table
    (is (eq 'ctl-def-join
            (eval '(defcommand ctl-def-join
                       ((first string) &optional (second string "-"))
                     "Join FIRST and SECOND."
                     (concatenate 'string first second)))))
    (is (string= "a-" (funcall 'ctl-def-join "a")))
    (is (string= "ab" (funcall 'ctl-def-join "a" "b")))
    (is (string= "Join FIRST and SECOND." (documentation 'ctl-def-join 'function)))))

(test a-defined-command-has-an-entry-with-its-parameters
  (with-fresh-command-table
    (eval '(defcommand ctl-def-three
               ((from string) &optional (to string "x") (label string nil))
             "Three arguments."
             (list from to label)))
    (let ((entry (published-entry "ctl-def-three")))
      (is (eq 'ctl-def-three (entry-name entry)))
      (is (eq :command (entry-kind entry)))
      (is (string= "Three arguments." (entry-documentation entry)))
      (is (equal '((from string nil) (to string t) (label string t))
                 (parameter-summary entry)))
      (is (equal '("a" "x" nil) (funcall (entry-function entry) "a"))))))

(test a-defined-query-keeps-its-fields-and-line
  (with-fresh-command-table
    (eval '(defquery ctl-def-items ()
             "Some items."
             (:line id title)
             (:fields (id :id) (title :string))
             (list (list :id "a" :title "t"))))
    (let ((entry (published-entry "ctl-def-items")))
      (is (eq :query (entry-kind entry)))
      (is (string= "Some items." (entry-documentation entry)))
      (is (equal '((id :id) (title :string)) (entry-fields entry)))
      (is (equal '(id title) (entry-line entry)))
      (is (equal '((:id "a" :title "t")) (funcall (entry-function entry)))))))

(test a-malformed-definition-is-an-error-when-it-is-expanded
  (with-fresh-command-table
    (dolist (form '((defcommand ctl-bad (&rest more) more)
                    (defcommand ctl-bad (&rest (more string)) more)
                    (defcommand ctl-bad ((x string) &key (y string "a")) x)
                    (defcommand ctl-bad ((x string) &aux (y 1)) x)
                    (defcommand ctl-bad (x) x)
                    (defcommand ctl-bad (&optional (x string)) x)
                    (defcommand ctl-bad ((x string "d")) x)
                    (defcommand ctl-bad (&optional (x string "a") &optional (y string "b")) x)
                    (defcommand ctl-bad ((x ctl-no-such-type)) x)
                    (defquery ctl-bad () (:line id) nil)
                    (defquery ctl-bad () (:fields (id :id)) nil)
                    (defquery ctl-bad () (:fields (id :id)) (:line title) nil)
                    (define-parameter-type ctl-bad-type :resolve #'identity)))
      (is (expansion-error-p form) "~S expanded without an error" form))))

(test a-parameter-type-defined-earlier-is-usable-by-a-later-definition
  (with-fresh-command-table
    (eval '(progn
            (define-parameter-type ctl-def-shout
              :parse #'parse-string-argument
              :resolve #'string-upcase)
            (defcommand ctl-def-echo ((word ctl-def-shout)) word)))
    (let ((type (find-type *command-table* 'ctl-def-shout)))
      (is (string= "AB" (funcall (type-resolve type)
                                 (funcall (type-parse type) "ab"))))
      (is (equal '((word ctl-def-shout nil))
                 (parameter-summary (published-entry "ctl-def-echo")))))))

;;; Generations and the single writer (EX-2)

(test publishing-gives-a-new-table-and-readers-keep-the-old-one
  (with-fresh-command-table
    (eval '(defcommand ctl-def-gen () :old))
    (let ((before *command-table*)
          (old-function (entry-function (published-entry "ctl-def-gen"))))
      (eval '(defcommand ctl-def-other () nil))
      (eval '(defcommand ctl-def-gen () :new))
      (is (not (eq before *command-table*)))
      (is (null (find-entry before "ctl-def-other")))
      (is (eq old-function (entry-function (find-entry before "ctl-def-gen"))))
      (is (eq :old (funcall old-function)))
      (is (eq :new (funcall (entry-function (published-entry "ctl-def-gen"))))))))

(test redefining-a-command-replaces-its-entry
  (with-fresh-command-table
    (eval '(defcommand ctl-def-redo () :one))
    (let ((one (entry-function (published-entry "ctl-def-redo"))))
      (eval '(defcommand ctl-def-redo () :two))
      (let ((two (entry-function (published-entry "ctl-def-redo"))))
        (is (not (eq one two)))
        (is (eq :two (funcall two)))))))

(test a-rejected-definition-leaves-the-previous-function-and-entry
  (with-fresh-command-table
    (eval '(defcommand ctl-same () :first))
    (let ((entry (published-entry "ctl-same"))
          (table *command-table*))
      (is (rejects-p '(defquery ctl-same ()
                       (:fields (id :id))
                       (:line id)
                       :second)))
      (is (rejects-p '(defcommand |ctl-same| () :third)))
      (is (eq entry (published-entry "ctl-same")))
      (is (eq table *command-table*))
      (is (eq :first (funcall 'ctl-same)))
      (is (not (fboundp '|ctl-same|))))))

(test a-plain-defun-over-a-commands-name-changes-the-keys-not-the-socket
  (with-fresh-command-table
    (eval '(defcommand ctl-def-keyed () :command))
    (eval '(defun ctl-def-keyed () :plain))
    (is (eq :plain (funcall 'ctl-def-keyed)))
    (is (eq :command (funcall (entry-function (published-entry "ctl-def-keyed")))))))

;;; Writers are serialised (EX-3, RV-047 F-4 arm b)

(test two-overlapping-definitions-both-land
  (with-fresh-command-table
    (multiple-value-bind (first-outcome second-outcome)
        (overlapping-definitions '(defcommand ctl-lap-a () :a)
                                 '(defcommand ctl-lap-b () :b))
      (is (eq :done first-outcome))
      (is (eq :done second-outcome))
      (is (published-entry "ctl-lap-a"))
      (is (published-entry "ctl-lap-b"))
      (is (eq :a (funcall 'ctl-lap-a)))
      (is (eq :b (funcall 'ctl-lap-b))))))

(test of-two-clashing-overlapping-definitions-exactly-one-lands
  (with-fresh-command-table
    (multiple-value-bind (winner loser)
        (overlapping-definitions '(defcommand ctl-lap-same () :winner)
                                 '(defcommand |ctl-lap-same| () :loser))
      (is (eq :done winner))
      (is (typep loser 'error))
      (is (eq :winner (funcall (entry-function (published-entry "ctl-lap-same")))))
      (is (not (fboundp '|ctl-lap-same|))))))

(test a-definition-waits-while-the-definition-lock-is-held
  (with-fresh-command-table
    (let ((blocked (sb-thread:make-semaphore))
          (thread nil))
      (with-definition-lock
        (setf thread
              (definition-thread '(defcommand ctl-lock-wait () :ok)
                                 :hook (lambda (stage)
                                         (when (eq stage :blocked)
                                           (sb-thread:signal-semaphore blocked)))))
        (await-semaphore blocked)
        (is (null (published-entry "ctl-lock-wait"))))
      (is (eq :done (join-definition-thread thread)))
      (is (published-entry "ctl-lock-wait")))))

;;; The commands query (EX-3, EX-4)

(defun commands-table ()
  "The control-table fixture with the shipped COMMANDS query added."
  (table-add-entry (control-table) (shipped-entry "commands")))

(defun commands-reply (table &key lines-p)
  "The decoded reply to the COMMANDS query served from TABLE."
  (let ((call (make-call :entry (find-entry table "commands")
                         :arguments '() :lines-p lines-p)))
    (com.inuoe.jzon:parse (reply-json call (perform-call call table)))))

(defun item-named (name items)
  (find name items :key (lambda (item) (gethash "name" item)) :test #'string=))

(test commands-lists-exactly-the-table-it-is-served-from
  (let ((table (commands-table))
        (smaller (table-add-entry (make-table) (shipped-entry "commands"))))
    (with-fresh-command-table
      (is (equal '("commands" "ctl-listing" "ctl-probe")
                 (mapcar (lambda (item) (gethash "name" item))
                         (reply-items (commands-reply table)))))
      (is (equal '("commands")
                 (mapcar (lambda (item) (gethash "name" item))
                         (reply-items (commands-reply smaller)))))
      (is (null *serving-table*)))))

(test the-commands-reply-describes-each-entry
  (let ((table (table-add-entry
                (commands-table)
                (make-entry :name 'ctl-doc :kind :command :function #'identity
                            :documentation (format nil "First line.~%Second line.")))))
    (with-fresh-command-table
      (let* ((items (reply-items (commands-reply table)))
             (probe (item-named "ctl-probe" items))
             (listing (item-named "ctl-listing" items))
             (documented (item-named "ctl-doc" items)))
        (is (string= "command" (gethash "kind" probe)))
        (is (equal '(("from" "window" nil) ("to" "window" t) ("label" "string" t))
                   (map 'list (lambda (parameter)
                                (list (gethash "name" parameter)
                                      (gethash "type" parameter)
                                      (and (gethash "optional" parameter) t)))
                        (gethash "parameters" probe))))
        (is (eq 'null (gethash "doc" probe)))
        (is (string= "query" (gethash "kind" listing)))
        (is (zerop (length (gethash "parameters" listing))))
        (is (string= (format nil "First line.~%Second line.") (gethash "doc" documented)))
        (is (string= "First line." (gethash "summary" documented)))
        (is (eq 'null (gethash "summary" probe)))))))

(test the-commands-lines-start-with-the-name-and-the-kind
  (let ((table (table-add-entry
                (commands-table)
                (make-entry :name 'ctl-doc :kind :command :function #'identity
                            :documentation (format nil "First line.~%Second line.")))))
    (with-fresh-command-table
      (let ((lines (reply-items (commands-reply table :lines-p t))))
        (is (member (format nil "ctl-doc~Ccommand~CFirst line." #\Tab #\Tab)
                    lines :test #'string=))
        (is (member (format nil "ctl-listing~Cquery~C" #\Tab #\Tab)
                    lines :test #'string=))))))

(test the-string-type-takes-text-whole-and-needs-no-resolution
  (let* ((type (shipped-type "string"))
         (table (table-add-entry
                 (table-add-type (make-table) type)
                 (make-entry :name 'ctl-echo :kind :command
                             :parameters (list (make-parameter 'text 'string))
                             :function #'identity))))
    (with-fresh-command-table
      (is (string= (format nil "a~Cb" #\Tab)
                   (funcall (type-parse type) (format nil "a~Cb" #\Tab))))
      (is (null (funcall (type-parse type) 3)))
      (is (equal '(:done "a b" nil)
                 (perform-call (make-call :entry (find-entry table "ctl-echo")
                                          :arguments '("a b"))
                               table))))))

;;; The contexts and windows queries (SL-011 PHASE-05)

(test contexts-are-listed-in-sequence-order-not-recency-order
  ;; rejects: iterating wm-contexts (the current one would come first)
  (let* ((wm (query-world))
         (items (served-items wm "contexts")))
    (is (not (equal (context-ids wm)
                    (mapcar #'orrery.wm::context-id (orrery.wm::wm-contexts wm)))))
    (is (equal (context-ids wm)
               (mapcar (lambda (item) (item-field item "id")) items)))))

(test contexts-carry-their-one-based-position
  ;; rejects: 0-based positions, or positions in recency order
  (let ((items (served-items (query-world) "contexts")))
    (is (equal '(1 2 3 4) (mapcar (lambda (item) (item-field item "position")) items)))))

(test only-the-current-context-is-marked-current
  ;; rejects: marking the first item (home), or every item, current
  (let* ((wm (query-world))
         (items (served-items wm "contexts")))
    (is (equal (list nil t nil nil)
               (mapcar (lambda (item) (item-field item "current")) items)))
    (is (eq (second (context-sequence wm)) (current-context wm)))))

(test an-unnamed-context-has-a-null-name
  ;; rejects: "" or the string "NIL" for an unnamed context
  (let ((items (served-items (query-world) "contexts")))
    (is (equal '("work")
               (remove 'null (mapcar (lambda (item) (item-field item "name")) items))))
    (is (eq 'null (item-field (first items) "name")))))

(test a-context-lists-the-windows-of-its-cell
  ;; rejects: listing every window, or only the focused one; empty must be []
  (let* ((wm (query-world))
         (items (served-items wm "contexts"))
         (ids (context-ids wm)))
    (flet ((windows-of (id)
             (sort (array-list (field-of items id "windows")) #'string<)))
      (is (equal '("a" "b" "x") (windows-of (first ids))))
      (is (equal '("c" "d" "x") (windows-of (second ids))))
      (is (equal '("e") (windows-of (third ids))))
      (is (equal '() (windows-of (fourth ids)))))
    (is (vectorp (field-of items (fourth ids) "windows")))))

(test a-contexts-line-is-name-position-and-id
  ;; rejects: omitting the empty name column, a 0-based position, or the id
  ;; anywhere but last
  (let* ((wm (query-world))
         (ids (context-ids wm)))
    (is (equal (list (tab-joined "" "1" (format nil "@~A" (first ids)))
                     (tab-joined "work" "2" (format nil "@~A" (second ids)))
                     (tab-joined "" "3" (format nil "@~A" (third ids)))
                     (tab-joined "" "4" (format nil "@~A" (fourth ids))))
               (served-items wm "contexts" :lines-p t)))))

(test contexts-rank-the-current-first-and-the-previous-second
  ;; rejects: ranking by sequence position (home 1, work 2), or not ordering
  ;; by recent use
  (let* ((wm (query-world))
         (items (served-items wm "contexts"))
         (ids (context-ids wm)))
    (is (= 1 (field-of items (second ids) "recency")))
    (is (= 2 (field-of items (first ids) "recency")))))

(test never-visited-contexts-rank-after-visited-ones-in-creation-order
  ;; rejects: ranking never-visited contexts before visited ones, or by id.
  ;; QUERY-WORLD initializes only home visited and switches only to work, so
  ;; unnamed and blank were never current and follow in creation order.
  (let* ((wm (query-world))
         (items (served-items wm "contexts"))
         (ids (context-ids wm)))
    (is (= 3 (field-of items (third ids) "recency")))
    (is (= 4 (field-of items (fourth ids) "recency")))))

(test recent-contexts-answers-a-copy
  ;; rejects: returning wm-contexts itself, so a caller's edit reorders the
  ;; WM, or returning it in sequence order rather than most recent first
  (let* ((wm (query-world))
         (answer (recent-contexts wm))
         (order (mapcar #'context-id answer))
         (wm-order (mapcar (lambda (context) (orrery.wm::context-id context))
                           (orrery.wm::wm-contexts wm))))
    (is (equal wm-order order))
    (is (equal (list (second (context-ids wm)) (first (context-ids wm))
                     (third (context-ids wm)) (fourth (context-ids wm)))
               order))
    (setf (first answer) nil)
    (is (equal order (mapcar #'context-id (recent-contexts wm))))
    (setf answer (nreverse answer))
    (is (equal order (mapcar #'context-id (recent-contexts wm))))))

(test recency-survives-a-swap-and-a-tidy
  ;; rejects: reordering recency with the sequence on a swap, or rebuilding
  ;; it from sequence order in a tidy
  (let* ((wm (query-world))
         (ids (context-ids wm))
         (recencies (lambda ()
                      (let ((items (served-items wm "contexts")))
                        (loop for id in ids
                              collect (cons id (field-of items id "recency"))))))
         (before (funcall recencies)))
    (swap-contexts wm (find-context wm 1) (find-context wm 2))
    (is (not (equal ids (context-ids wm))) "fixture: the swap changed the sequence")
    (is (equal before (funcall recencies)))
    (tidy-contexts wm)
    (is (equal before (funcall recencies)))))

(test every-picker-line-designates-its-own-item
  ;; rejects: a line order and a parser that disagree about where the
  ;; designator sits (ISS-014)
  (let ((wm (query-world)))
    (loop for (query parser) in '(("contexts" parse-context-designator)
                                  ("windows" parse-window-designator)
                                  ("orphans" parse-window-designator))
          do (loop for item in (served-items wm query)
                   for line in (served-items wm query :lines-p t)
                   do (is (equal (list :id (item-field item "id"))
                                 (funcall parser line)))))))

(test windows-lists-only-adopted-open-windows
  ;; rejects: listing wm-windows unfiltered (n not adopted, z closed), or only
  ;; windows that sit in a context (o is an orphan)
  (let ((items (served-items (query-world) "windows")))
    (is (equal '("a" "b" "x" "c" "d" "e" "o")
               (mapcar (lambda (item) (item-field item "id")) items)))))

(test a-window-reports-its-app-id-and-title
  ;; rejects: camelCase or hyphen keys, the window-label fallback for a missing
  ;; title (e has an app id and no title)
  (let ((items (served-items (query-world) "windows")))
    (is (string= "alpha" (field-of items "a" "app_id")))
    (is (string= "Alpha" (field-of items "a" "title")))
    (is (string= "term" (field-of items "e" "app_id")))
    (is (eq 'null (field-of items "e" "title")))))

(test a-window-reports-its-pid-or-null
  ;; rejects: the pid left out, and 0 or false for a window river gave none
  (let ((wm (query-world)))
    (setf (orrery.wm::window-pid (window-by-id wm "a")) 4242)
    (let ((items (served-items wm "windows")))
      (is (eql 4242 (field-of items "a" "pid")))
      (is (eq 'null (field-of items "b" "pid"))))))

(test only-the-window-the-primary-seat-focuses-in-the-presented-cell-is-focused
  ;; rejects: focus from another cell (b at home), the first window of the
  ;; current cell (c), or every window of the current cell
  (let ((items (served-items (query-world) "windows")))
    (is (equal '("d")
               (loop for item in items
                     when (item-field item "focused")
                       collect (item-field item "id"))))))

(test a-window-lists-every-context-holding-it-in-sequence-order
  ;; rejects: recency order (work before home), only the first context, NIL
  ;; instead of [] for an orphan
  (let* ((wm (query-world))
         (items (served-items wm "windows"))
         (ids (context-ids wm)))
    (is (equal (list (first ids) (second ids))
               (array-list (field-of items "x" "contexts"))))
    (is (equal (list (first ids)) (array-list (field-of items "a" "contexts"))))
    (is (equal (list (third ids)) (array-list (field-of items "e" "contexts"))))
    (let ((orphan (field-of items "o" "contexts")))
      (is (and (vectorp orphan) (zerop (length orphan)))))))

(test a-window-serves-its-identifier-and-reported-size
  ;; rejects: leaving identifier or size off the item, reporting nil as false,
  ;; or appending them to the picker line
  (let* ((wm (query-world))
         (plain-lines (served-items wm "windows" :lines-p t)))
    (report-window-identity (window-by-id wm "a") "alpha-window" 800 600)
    (let ((items (served-items wm "windows")))
      (is (string= "alpha-window" (field-of items "a" "identifier")))
      (is (= 800 (field-of items "a" "width")))
      (is (= 600 (field-of items "a" "height")))
      (is (eq 'null (field-of items "b" "identifier")))
      (is (zerop (field-of items "b" "width")))
      (is (zerop (field-of items "b" "height"))))
    (is (equal plain-lines (served-items wm "windows" :lines-p t)))))

(test a-windows-line-is-title-app-id-and-id
  ;; rejects: a missing empty title column, the label fallback in the line, or
  ;; the id anywhere but last
  (let ((lines (served-items (query-world) "windows" :lines-p t)))
    (is (equal (tab-joined "Alpha" "alpha" "@a") (first lines)))
    (is (equal (tab-joined "" "term" "@e") (sixth lines)))))

;;; The outputs query (SL-058)

(test the-outputs-query-serves-each-connected-display-by-position
  "Each with the context it shows, held or not, and the pad it shows; the connector ends the
line, so a picked line names the output to a command."
  (let* ((wm (app-pad-wm :outputs '(("DP-1" (100 0 200 100)) ("DP-2" (0 10 90 80))
                                    ("DP-3" (0 200 50 60)))
                         :contexts '((:name "web"))))
         (here (context-id (current-context wm)))
         (web (context-id (find-context wm "web")))
         (pad (find-context wm "app")))
    (setf (orrery.wm::monitor-description (monitor-on wm "DP-2")) "Far")
    (hold wm "web" "DP-2")
    (show-on wm pad "DP-2")
    (unplug wm "DP-3")
    (use-monitor wm (monitor-on wm "DP-1"))
    (flet ((item-form (item)
             (mapcar (lambda (key) (item-field item key))
                     '("name" "description" "x" "y" "width" "height" "context" "held"
                       "focused" "pad"))))
      (is (equal `(("DP-2" "Far" 0 10 90 80 ,web t nil ,(context-id pad))
                   ("DP-1" null 100 0 200 100 ,here nil t null))
                 (mapcar #'item-form (served-items wm "outputs")))))
    (let ((lines (served-items wm "outputs" :lines-p t)))
      (is (equal (tab-joined "Far" "0" "10" "90" "80" (format nil "@~A" web) "true" "false"
                             (format nil "@~A" (context-id pad)) "DP-2")
                 (first lines)))
      (is (equal "DP-2" (orrery.model:parse-output-designator (first lines)))))))

(test the-outputs-query-serves-nothing-when-no-display-is-connected
  (let ((wm (two-monitor-wm)))
    (unplug wm "DP-1" "DP-2")
    (is (null (served-items wm "outputs")))))

(test the-fields-of-an-output-are-the-same-in-the-query-and-the-feed
  (flet ((signature (fields)
           (mapcar (lambda (field) (mapcar #'snake-case field)) fields)))
    (dolist (event '(:snapshot :outputs))
      (is (equal (signature (entry-fields (shipped-entry "outputs")))
                 (signature (rest (second (assoc :outputs
                                                 (rest (assoc event *event-table*)))))))
          "~S" event))))

;;; The orphans query: PRD-001's reachability invariant (IMP-057)

(defun item-ids (items)
  "The id of each of ITEMS, in order."
  (mapcar (lambda (item) (item-field item "id")) items))

(test orphans-lists-only-the-adopted-open-windows-in-no-context
  ;; rejects: serving the windows query (a, x, ...), or the unfiltered
  ;; wm-windows (n not adopted, z closed)
  (is (equal '("o") (item-ids (served-items (query-world) "orphans")))))

(test an-orphan-is-the-same-item-the-windows-query-serves
  ;; rejects: a narrower item, a different id or a different picker line, so
  ;; one picker pipeline serves both queries
  (let ((wm (query-world)))
    (is (equalp (remove "o" (served-items wm "windows")
                        :key (lambda (item) (item-field item "id"))
                        :test-not #'string=)
                (served-items wm "orphans")))
    (is (equal (last (served-items wm "windows" :lines-p t))
               (served-items wm "orphans" :lines-p t)))))

(test closing-a-context-lists-its-sole-members-as-orphans-and-not-its-shared-one
  ;; home holds a, b and x; x is in work too
  (let ((wm (query-world)))
    (is (equal '("orrery: a context was removed; 2 windows now in no context.")
               (command-warnings wm #'close-context (first (context-sequence wm)))))
    (is (equal '("a" "b" "o") (item-ids (served-items wm "orphans"))))))

(test attach-window-recovers-one-chosen-orphan-into-a-chosen-context
  ;; rejects: recovering every orphan, or recovering into the current context
  (let* ((wm (query-world))
         (target (third (context-sequence wm))))
    (command-warnings wm #'close-context (first (context-sequence wm)))
    (run-command wm #'attach-window (orrery.wm::window-by-id wm "a") target)
    (is (equal '("b" "o") (item-ids (served-items wm "orphans"))))
    (is (equal (list (orrery.wm::context-id target))
               (array-list (field-of (served-items wm "windows") "a" "contexts"))))))

(test a-title-with-a-tab-and-a-newline-is-still-one-line
  ;; rejects: passing control characters through, which splits the item
  (let ((lines (served-items (query-world) "windows" :lines-p t)))
    (is (= 7 (length lines)))
    (is (equal (tab-joined "one two three" "foot" "@c") (fourth lines)))))

(test an-orphan-serves-its-identifier-and-size
  ;; rejects: adding the fields only to WINDOWS and not to ORPHANS, whose
  ;; item is the same shape
  (let* ((wm (query-world))
         (plain-lines (served-items wm "orphans" :lines-p t)))
    (report-window-identity (window-by-id wm "o") "orphan-window" 320 240)
    (let ((items (served-items wm "orphans")))
      (is (string= "orphan-window" (field-of items "o" "identifier")))
      (is (= 320 (field-of items "o" "width")))
      (is (= 240 (field-of items "o" "height"))))
    (is (equal plain-lines (served-items wm "orphans" :lines-p t)))))

;;; The record on the window, read through the shipped windows query (SL-015
;;; PHASE-02, EX-6). The world is QUERY-WORLD, written through the production
;;; command; the windows no write names keep no record.

(defun attribute-query-world ()
  "QUERY-WORLD with records written through SET-WINDOW-ATTRIBUTES: \"a\" holds a
verbatim key and a two-element list, \"b\" a one-element list."
  (let ((wm (query-world)))
    (dolist (sent '(("a" . "{\"org.acme/Project\":[\"acme\",\"orrery\"],\"role\":\"editor\"}")
                    ("b" . "{\"target\":[\"one\"]}")))
      (run-command wm #'set-window-attributes
                   (window-by-id wm (first sent))
                   (parse-attributes (rest sent))))
    wm))

(test every-windows-item-carries-an-attributes-object
  ;; rejects: null for a window with no record, and leaving the field out, so a
  ;; caller would have to guard the type or discover the field by experiment
  (let* ((wm (attribute-query-world))
         (items (served-items wm "windows")))
    (dolist (item items)
      (let ((attributes (item-field item "attributes")))
        (is (hash-table-p attributes)
            "~A carries ~S, not an object" (item-field item "id") attributes)))
    (is (zerop (hash-table-count (field-of items "e" "attributes"))))
    (is (plusp (hash-table-count (field-of items "a" "attributes"))))))

(test an-attribute-list-value-is-a-json-array-of-its-strings
  ;; rejects: ENCODE-PLAIN-VALUE (a list becomes false), and a one-element list
  ;; written as a bare string
  (let* ((items (served-items (attribute-query-world) "windows"))
         (one (gethash "target" (field-of items "b" "attributes")))
         (many (gethash "org.acme/Project" (field-of items "a" "attributes"))))
    (is (and (vectorp one) (not (stringp one))) "a one-element list became ~S" one)
    (is (= 1 (length one)))
    (is (equal "one" (aref one 0)))
    (is (vectorp many) "a multi-element list became ~S" many)
    (is (equal '("acme" "orrery") (array-list many)))))

(test an-attribute-key-in-the-windows-item-round-trips-verbatim
  ;; rejects: ENCODE-OBJECT, which snake-cases keys, so a caller's
  ;; org.acme/Project would come back renamed
  (let* ((items (served-items (attribute-query-world) "windows"))
         (attributes (field-of items "a" "attributes")))
    (is (= 2 (hash-table-count attributes)))
    (is (equal "editor" (gethash "role" attributes)))
    (is (equal '("acme" "orrery")
               (array-list (gethash "org.acme/Project" attributes))))))

(test the-windows-picker-line-is-the-same-with-or-without-a-record
  ;; rejects: appending the record to the picker line, which a dmenu cannot
  ;; align and the tab-separated line shape admits no nesting for
  (let ((plain (served-items (query-world) "windows" :lines-p t))
        (recorded (served-items (attribute-query-world) "windows" :lines-p t)))
    (is (equal plain recorded))
    (is (equal (tab-joined "Alpha" "alpha" "@a") (first recorded)))
    (is (equal (tab-joined "one two three" "foot" "@c") (fourth recorded)))
    (is (equal (tab-joined "" "term" "@e") (sixth recorded)))))

(test a-window-item-names-the-contexts-where-the-window-is-minimised
  "The ids are in display order, the sequence then the overlays, whatever was used
last; a window held open, or in no context, has an empty array."
  (let* ((wm (query-world))
         (window (window-by-id wm "x")))
    (add-floats (pinned-cell wm) (floats-in-box window))
    (flet ((minimised (id &optional (query "windows"))
             (array-list (item-field (or (find id (served-items wm query)
                                               :key (lambda (item) (item-field item "id"))
                                               :test #'string=)
                                         (error "No item ~S." id))
                                     "minimised"))))
      (is (equal '() (minimised "x")))
      (is (equal '() (minimised "o" "orphans")))
      (let ((holding (append (context-sequence wm) (wm-overlays wm))))
        (dolist (context (reverse holding))
          (when (cell-holds-window-p (cell-of wm context) window)
            (mark-in-cell (cell-of wm context) window :minimised :on)))
        (is (equal (loop for context in holding
                         when (cell-holds-window-p (cell-of wm context) window)
                           collect (context-id context))
                   (minimised "x"))))
      (is (= 3 (length (minimised "x"))))
      (mark-in-cell (cell-of wm) window :minimised nil)
      (is (= 2 (length (minimised "x"))))
      (is (not (member (context-id (current-context wm)) (minimised "x")
                       :test #'string=)))
      (is (equal '() (minimised "c"))))))

(test a-window-item-of-a-minimised-container-is-minimised
  (let ((wm (named-tree-wm '(share-h () a (:minimised (share-v () b c))) 'a)))
    (apply #'register-windows wm (tree-windows (cell-tree (presented-cell wm))))
    (loop with here = (list (context-id (current-context wm)))
          for item in (served-items wm "windows")
          for expected in (list '() here here)
          do (is (equal expected (array-list (item-field item "minimised")))))))

(test the-windows-query-docstring-advertises-the-attributes-field
  ;; rejects: a field whose shape is only in a design document; COMMANDS
  ;; publishes each entry's doc, which is all a caller sees. The query's name is
  ;; not exported, so it is named by the symbol the shipped table carries.
  (let ((doc (documentation 'orrery.commands::windows 'function)))
    (is (stringp doc) "the WINDOWS query publishes no doc: ~S" doc)
    (when (stringp doc)
      (is (search "attributes" doc)
          "the WINDOWS doc does not name the field: ~A" doc))))

;;; The tree query's structured fields (SL-042 PHASE-02, DEC-369).

(test tree-items-serve-each-items-rule-params-and-window
  ;; rejects: omitting any of the eight fields, reading an absent key as false,
  ;; a window serving its rule, a container's params as {}, the root weighing
  ;; something, or a container's own width
  (let* ((wm (named-tree-wm
              '(run-h (:widths (1/4 1/2))
                      (a 2 1/3)
                      ((tabbed (:active 1) (share-v () b)) 1/2)
                      c)
              'a))
         (items (served-items wm "tree"))
         (context (first items))
         (root (second items))
         (by-rule (lambda (rule)
                    (find rule items
                          :key (lambda (item) (item-field item "rule"))
                          :test #'equal)))
         (by-id (lambda (id)
                  (find id items
                        :key (lambda (item) (item-field item "id"))
                        :test #'equal)))
         (window-a (funcall by-id "a"))
         (tabbed (funcall by-rule "tabbed"))
         (share-v (funcall by-rule "share-v"))
         (window-c (funcall by-id "c")))
    (dolist (key '("rule" "params" "app_id" "title" "weight" "width"))
      (is (eq 'null (item-field context key)) "context ~A is ~S"
          key (item-field context key)))
    (is (null (item-field context "focused")))
    (is (null (item-field context "minimised")))
    (is (equal "run-h" (item-field root "rule")))
    (let* ((params (item-field root "params"))
           (widths (and (hash-table-p params) (gethash "widths" params))))
      (is (hash-table-p params))
      (is (vectorp widths) "widths is ~S" widths)
      (is (= 2 (length widths)))
      (is (= 1/4 (aref widths 0)))
      (is (= 1/2 (aref widths 1))))
    (dolist (key '("app_id" "title" "weight" "width"))
      (is (eq 'null (item-field root key)) "root ~A is ~S"
          key (item-field root key)))
    (is (null (item-field root "focused")))
    (is (null (item-field root "minimised")))
    (is (eq 'null (item-field window-a "rule")))
    (is (eq 'null (item-field window-a "params")))
    (is (equal "editor" (item-field window-a "app_id")))
    (is (equal "a" (item-field window-a "title")))
    (is (eql 2.0d0 (item-field window-a "weight")) "a whole weight is a double")
    (is (eql (coerce 1/3 'double-float) (item-field window-a "width")))
    (is (item-field window-a "focused"))
    (is (null (item-field window-a "minimised")))
    (is (equal "tabbed" (item-field tabbed "rule")))
    (let* ((params (item-field tabbed "params"))
           (active (and (hash-table-p params) (gethash "active" params))))
      (is (hash-table-p params))
      (is (eql 1 active)))
    (dolist (key '("app_id" "title" "width"))
      (is (eq 'null (item-field tabbed key)) "tabbed ~A is ~S"
          key (item-field tabbed key)))
    (is (eql 0.5d0 (item-field tabbed "weight")))
    (is (null (item-field tabbed "focused")))
    (is (null (item-field tabbed "minimised")))
    (is (equal "share-v" (item-field share-v "rule")))
    (is (eq 'null (item-field share-v "params")))
    (is (eq 'null (item-field window-c "params")))
    (is (null (item-field window-c "focused")))
    (is (eql 1.0d0 (item-field window-c "weight")))))

(test the-tree-query-reports-stored-params-only
  (with-rule-defaults '((share-h :size 3) (tabbed :size 4))
    (let ((items (rest (served-items
                        (named-tree-wm '(share-h () (tabbed (:active 1) a b)) 'a)
                        "tree"))))
      (is (eq 'null (item-field (first items) "params")))
      (let ((params (item-field (second items) "params")))
        (is (equal '("active") (alexandria:hash-table-keys params)))))))

(test a-minimised-containers-window-is-not-itself-minimised
  ;; rejects: minimised derived from the enclosing containers rather than the
  ;; item's own child record
  (let* ((wm (named-tree-wm '(share-h () ((:minimised (share-v () b)) 3) a) 'a))
         (items (served-items wm "tree"))
         (share-v (find "share-v" items
                        :key (lambda (item) (item-field item "rule"))
                        :test #'equal))
         (by-id (lambda (id)
                  (find id items
                        :key (lambda (item) (item-field item "id"))
                        :test #'equal))))
    (is (eq t (item-field share-v "minimised")))
    (is (null (item-field (funcall by-id "b") "minimised")))
    (is (null (item-field (funcall by-id "a") "minimised")))))

(test tree-lines-are-unchanged-by-the-fields
  ;; rejects: changing a line while adding the fields, or serving a different
  ;; text in the JSON items than the lines reply
  (let* ((wm (named-tree-wm
              '(share-h () ((:minimised a) 2 1/2)
                ((:minimised (share-v () b)) 3) (c 1 1/3))
              'c))
         (expected
           (list (format nil "context @~a  camera 0  floats 0"
                         (context-id (current-context wm)))
                 "share-h"
                 "   editor  \"a\"  @a  ×2  width 0.5  minimised"
                 "  share-v  ×3  minimised"
                 "     editor  \"b\"  @b"
                 "  *editor  \"c\"  @c  width 0.33")))
    (is (equal expected (served-items wm "tree" :lines-p t)))
    (is (equal expected (mapcar (lambda (item) (item-field item "text"))
                                (served-items wm "tree"))))))

;;; id-resolver: the :resolve of the context and window types

(defun resolver-call (value &key (lookup-table '(("k1" . :found))) (wm :the-wm))
  "Perform a call of a test command whose one parameter has a type parsed by
identity and resolved by ID-RESOLVER over LOOKUP-TABLE, an alist of id and
object, with *WM* bound to WM. Return the outcome, the arguments the command
received (a list of lists) and the WMs the lookup was given."
  (let* ((received '())
         (wms '())
         (type (make-parameter-type
                'thing #'identity
                (orrery.commands::id-resolver (lambda (wm id)
                               (push wm wms)
                               (cdr (assoc id lookup-table :test #'equal)))
                             "thing")))
         (entry (make-entry :name 'resolver-probe :kind :command
                            :function (lambda (&rest arguments)
                                        (push arguments received)
                                        :ran)
                            :parameters (list (make-parameter 'x 'thing))))
         (table (table-add-entry (table-add-type (make-table) type) entry))
         (*wm* wm))
    (values (perform-call (make-call :entry entry :arguments (list value)) table)
            (reverse received) wms)))

(test a-known-id-reaches-the-command-as-the-object-its-lookup-finds-in-the-wm
  ;; the id comes from the real parsers, a fresh string
  (dolist (parse (list #'parse-context-designator #'parse-window-designator))
    (multiple-value-bind (outcome received wms)
        (resolver-call (funcall parse (tab-joined "mail" "@k1")))
      (is (equal '(:done :ran ()) outcome))
      (is (equal '((:found)) received) "the command did not get the live object")
      (is (equal '(:the-wm) wms) "the lookup was not given *wm*"))))

(test an-id-that-names-nothing-is-refused-and-the-command-is-not-called
  (multiple-value-bind (outcome received)
      (resolver-call (parse-window-designator "@zz9"))
    (is (eq :refused (first outcome)) "~S" outcome)
    (is (= 1 (length (second outcome))))
    (is (and (search "thing" (first (second outcome)))
             (search "zz9" (first (second outcome))))
        "the refusal names neither the noun nor the id: ~S" (second outcome))
    (is (null received) "the command ran after a refusal")))

(test a-position-or-a-name-passes-through-the-resolver-unchanged
  (dolist (value (list 3 "web" "k1"))
    (multiple-value-bind (outcome received wms) (resolver-call value)
      (is (eq :done (first outcome)) "~S: ~S" value outcome)
      (is (equal (list (list value)) received))
      (is (null wms) "~S was looked up as an id" value))))

;;; The window type by attribute, over the socket (SL-052 PHASE-02)

(test a-window-argument-over-the-socket-names-one-window-by-attribute
  ;; rejects: an unparsed designator answered as a refusal, a designator that
  ;; names none or several acting on some window, and a fall back to the
  ;; focused one. The shipped window type and command serve it.
  (let ((wm (tagged-wm)))
    (with-running-wm (wm)
      (with-control-socket (server)
        (flet ((ask (designator)
                 (exchange server (request-line "set-window-attributes" designator
                                                "{\"seen\":\"yes\"}")))
               (seen ()
                 (loop for window in (wm-windows wm)
                       when (attribute-matches-p
                             (window-attributes window) "seen" "yes")
                         collect (window-id window))))
          (dolist (text '("project^=acme" "project=" "acme"))
            (is (equal "bad-arguments" (err-of (ask text))) "~S" text))
          (dolist (text '("project=nope" "project=orrery"))
            (is (equal "refused" (err-of (ask text))) "~S" text))
          (is (null (seen)) "a failed request wrote a record")
          (is (succeeded-p (ask "project=acme")))
          (is (equal '("b") (seen))))))))

;;; The socket's path and its parent directory: pure decisions (SL-011
;;; PHASE-06/EX-1). The deciders are given their inputs, never the environment.

(test default-socket-path-prefers-orrery-socket-as-given
  (is (equal "/x/o.sock" (default-socket-path "/x/o.sock" "/run/user/1" "wayland-1")))
  (is (equal "/x/o.sock" (default-socket-path "/x/o.sock" nil nil)))
  (is (equal "rel/o.sock" (default-socket-path "rel/o.sock" nil "wayland-1"))))

(test default-socket-path-builds-from-runtime-dir-and-display
  (dolist (orrery-socket '(nil ""))
    (is (equal "/run/user/1/orrery-wayland-1.sock"
               (default-socket-path orrery-socket "/run/user/1" "wayland-1")))
    (is (equal "/run/user/1/orrery-wayland-1.sock"
               (default-socket-path orrery-socket "/run/user/1/" "wayland-1"))
        "the trailing slash was doubled")))

(test default-socket-path-is-nil-without-both-runtime-dir-and-display
  (dolist (orrery-socket '(nil ""))
    (loop for (xdg wayland) in '((nil nil) ("" "") (nil "wayland-1") ("" "wayland-1")
                                 ("/run/user/1" nil) ("/run/user/1" ""))
          do (is (null (default-socket-path orrery-socket xdg wayland))
                 "~S ~S gave a path" xdg wayland))))

(defun path-of-length (bytes)
  "A path in the grammar of exactly BYTES characters."
  (let ((prefix "/tmp/"))
    (concatenate 'string prefix (make-string (- bytes (length prefix))
                                             :initial-element #\a))))

(test a-path-in-the-grammar-up-to-107-bytes-has-no-problem
  (is (null (socket-path-problem "/run/user/1000/orrery-wayland-1.sock")))
  (is (null (socket-path-problem (path-of-length 107)))))

(test a-path-of-108-bytes-is-a-problem
  (is (stringp (socket-path-problem (path-of-length 108)))))

(test each-punctuation-the-grammar-allows-is-accepted
  (dolist (character (coerce "/._-+@" 'list))
    (is (null (socket-path-problem (format nil "/tmp/a~Ab" character)))
        "~A was refused" character)))

(test a-character-outside-the-grammar-is-a-problem-naming-the-path
  (dolist (character (list #\, #\! #\Space #\é #\Tab))
    (let* ((path (format nil "/tmp/a~Ab" character))
           (problem (socket-path-problem path)))
      (is (stringp problem) "~S was accepted" path)
      (when (stringp problem)
        (is (search path problem) "the problem does not name ~S: ~A" path problem)))))

(test a-relative-path-is-refused
  ;; A client honours an absolute path only, so a relative one names no socket
  ;; the server and its clients could agree on.
  (dolist (path '("s.sock" "run/s.sock"))
    (is (stringp (socket-path-problem path)) "~S was accepted" path)))

(test no-path-is-a-problem-saying-how-to-give-one
  (let ((problem (socket-path-problem nil)))
    (is (stringp problem))
    (when (stringp problem)
      (is (search "ORRERY_SOCKET" problem)))))

(test a-directory-the-user-owns-with-mode-0700-is-fine
  (is (null (directory-problem 1000 #o700 1000)))
  (is (null (directory-problem 1000 #o40700 1000))
      "the file-type bits of st_mode counted against the directory"))

(test a-directory-of-another-owner-is-a-problem
  (is (stringp (directory-problem 0 #o700 1000)))
  (is (stringp (directory-problem 0 #o40700 1000))))

(test a-directory-of-any-mode-but-0700-is-a-problem
  (dolist (mode '(#o750 #o755 #o600 #o770 #o701 #o40755 #o40750))
    (is (stringp (directory-problem 1000 mode 1000)) "mode ~O was accepted" mode)))

;;; SL-015 PHASE-01: the attributes payload (VT-2) and its wire (VT-3).
;;;
;;; The payload text is built and measured by t/fixtures/attributes.lisp,
;;; independently of the size predicate under test.

(defun attribute-32-key-pairs (&rest last-values)
  "Thirty keys of three characters holding a 256-character value each, then one
key per member of LAST-VALUES, a string or :NULL, numbered onwards from k30."
  (append
   (loop for n below 30
         collect (cons (format nil "k~2,'0D" n)
                       (make-string 256 :initial-element #\a)))
   (loop for value in last-values
         for n from 30
         collect (cons (format nil "k~2,'0D" n) value))))

(defun attribute-spaced-text (text)
  "TEXT with a space after every comma and colon, and around it: the same JSON
object with different input whitespace."
  (concatenate 'string
               "  "
               (with-output-to-string (out)
                 (loop for character across text
                       do (write-char character out)
                       when (member character '(#\, #\:))
                         do (write-char #\Space out)))
               "  "))

(defun attribute-maps-equal-p (expected actual)
  "True when EXPECTED and ACTUAL hold the same pairs, in any order."
  (and (= (length expected) (length actual))
       (every (lambda (pair)
                (equal pair (assoc (car pair) actual :test #'equal)))
              expected)))

;;; The fixture table: t/fixtures/attributes.lisp

(defun attribute-call (command &rest arguments)
  "The fixture table's validated CALL of COMMAND on ARGUMENTS, or the request
error validation answers."
  (validate-request (make-request :command command :arguments arguments)
                    *command-table*))

(defun attribute-outcome (command &rest arguments)
  "PERFORM-CALL's outcome for COMMAND on ARGUMENTS over the fixture table, or
the request error validation answers before any call is made."
  (let* ((table *command-table*)
         (call (apply #'attribute-call command arguments)))
    (if (request-error-p call)
        call
        (perform-call call table))))

(defun attribute-listing-items ()
  "The decoded items of the fixture's ATTR-LISTING query."
  (let* ((table *command-table*)
         (call (attribute-call "attr-listing")))
    (is (call-p call) "the fixture listing did not validate: ~S" call)
    (reply-items
     (com.inuoe.jzon:parse (reply-json call (perform-call call table))))))

(defun bad-attributes-arguments-p (result)
  "True when RESULT refuses the arguments as :BAD-ARGUMENTS naming ATTRIBUTES."
  (and (request-error-p result)
       (eq :bad-arguments (request-error-name result))
       (search "attributes: expected attributes" (request-error-message result))))

;;; Parsing a payload (VT-2)

(test an-object-parses-to-a-payload-with-its-key-value-pairs
  ;; rejects: returning the parsed jzon hash table, the text, or a map whose
  ;; pair order is the payload's
  (let ((payload (parse-attributes
                  (attribute-payload-text '(("role" . "editor")
                                            ("target" . ("1" "2")))))))
    (is (typep payload 'attribute-payload))
    (is (attribute-maps-equal-p '(("role" . "editor") ("target" "1" "2"))
                                (attribute-payload-map payload)))))

(test an-empty-object-parses-as-a-payload-not-a-failure
  ;; rejects: returning NIL for {}, which parse-arguments reads as "did not
  ;; parse" and so refuses a legal no-op
  (let ((payload (parse-attributes "{}")))
    (is (typep payload 'attribute-payload))
    (is (null (attribute-payload-map payload)))))

(test null-in-a-payload-is-a-delete-marker-not-a-value
  ;; rejects: testing (NULL VALUE), which would also turn false into a delete,
  ;; and keeping the NULL token instead of a NIL cdr
  (let ((payload (parse-attributes "{\"k\":null}")))
    (is (typep payload 'attribute-payload))
    (is (equal '(("k" . nil)) (attribute-payload-map payload))))
  (is (null (parse-attributes "{\"k\":false}")))
  (is (null (parse-attributes "{\"k\":[]}"))))

(test an-integer-argument-is-not-a-payload
  ;; rejects: handing a non-string to the JSON reader, which signals outside the
  ;; handler's answer and replies internal instead of bad-arguments
  (is (null (parse-attributes 42)))
  (is (null (parse-attributes nil))))

(test a-payload-at-each-shape-bound-parses
  ;; rejects: off-by-one limits on the key length, the value length, the array
  ;; length or the key count
  (flet ((parses-p (text)
           (typep (parse-attributes text) 'attribute-payload)))
    (is (parses-p (attribute-payload-text
                   (list (cons (make-string 64 :initial-element #\k) "v")))))
    (is (parses-p (attribute-payload-text
                   (list (cons "k" (make-string 256 :initial-element #\v))))))
    (is (parses-p (attribute-payload-text
                   (list (cons "k" (make-list 16 :initial-element "x"))))))
    (is (parses-p (attribute-payload-text
                   (loop for n below 32
                         collect (cons (format nil "k~2,'0D" n) "v")))))))

(test a-payload-of-exactly-8192-serialized-bytes-parses
  ;; rejects: a bound of 8,191 bytes, or one counted in characters
  (let ((text (attribute-payload-text
               (attribute-32-key-pairs (make-string 222 :initial-element #\a)
                                       "x"))))
    (is (= 8192 (compact-json-octets text)))
    (is (typep (parse-attributes text) 'attribute-payload))))

(test a-payload-of-exactly-8193-serialized-bytes-is-rejected
  ;; rejects: a bound off by one at 8,192 UTF-8 bytes, in either unit
  (let ((text (attribute-payload-text
               (attribute-32-key-pairs (make-string 223 :initial-element #\a)
                                       "x"))))
    (is (= 8193 (compact-json-octets text)))
    (is (null (parse-attributes text)))))

(test a-payload-of-8193-bytes-with-a-null-is-rejected-not-measured-after-normalization
  ;; rejects: sizing the object after deletion normalization, where null becomes
  ;; [] and the same payload would measure 8,191 bytes and be falsely accepted
  (let* ((long (make-string 222 :initial-element #\a))
         (text (attribute-payload-text (attribute-32-key-pairs long :null)))
         (wrong-path (attribute-payload-text (attribute-32-key-pairs long '()))))
    (is (= 8193 (compact-json-octets text)))
    (is (= 8191 (compact-json-octets wrong-path)))
    (is (null (parse-attributes text)))))

(test a-payload-under-8192-characters-but-over-8192-utf8-bytes-is-rejected
  ;; rejects: counting Lisp characters instead of UTF-8 bytes
  (let* ((value (make-string 128 :initial-element #\é))
         (text (attribute-payload-text
                (loop for n below 32
                      collect (cons (format nil "k~2,'0D" n) value)))))
    (is (= 4385 (compact-json-characters text)))
    (is (< (compact-json-characters text) 8192))
    (is (= 8481 (compact-json-octets text)))
    (is (> (compact-json-octets text) 8192))
    (is (null (parse-attributes text)))))

(test input-whitespace-does-not-change-a-payloads-size-verdict
  ;; rejects: measuring the raw argument text instead of the parsed object
  (let* ((compact (attribute-payload-text
                   (attribute-32-key-pairs (make-string 223 :initial-element #\a)
                                           "x")))
         (spaced (attribute-spaced-text compact)))
    (is (not (string= compact spaced)))
    (is (= 8193 (compact-json-octets compact)))
    (is (= 8193 (compact-json-octets spaced)))
    (is (null (parse-attributes compact)))
    (is (null (parse-attributes spaced)))))

;;; Each invalid shape is refused on the request path (VT-2)

(test an-invalid-payload-answers-bad-arguments-naming-attributes
  ;; rejects: a parser that accepts a non-object, a numeric or nested value, an
  ;; over-long key, value or array, a key with a space, a 33rd key or an
  ;; over-size object; and any failure that is not bad-arguments on the socket
  ;; thread
  (with-attribute-table
    (is (eq :done (first (attribute-outcome "attr-set" "@12"
                                            "{\"role\":\"editor\"}"))))
    (dolist (text (list "not json"
                        "[]"
                        "\"x\""
                        "{\"k\":3}"
                        "{\"k\":[[\"a\"]]}"
                        (attribute-payload-text
                         (list (cons (make-string 65 :initial-element #\k) "v")))
                        (attribute-payload-text (list (cons "a b" "v")))
                        (attribute-payload-text
                         (list (cons "k" (make-string 257 :initial-element #\v))))
                        (attribute-payload-text
                         (list (cons "k" (make-list 17 :initial-element "x"))))
                        (attribute-payload-text
                         (loop for n below 33
                               collect (cons (format nil "k~2,'0D" n) "v")))
                        (attribute-payload-text
                         (attribute-32-key-pairs
                          (make-string 223 :initial-element #\a) "x"))))
      (let ((result (attribute-outcome "attr-set" "@12" text)))
        (is (bad-attributes-arguments-p result) "~S gave ~S" text result)))))

;;; The payload over the fixture's table (VT-3)

(test a-payload-request-answers-done-and-the-listing-carries-the-object
  ;; rejects: a table without the attributes type, a command that does not
  ;; store the payload's map, and a listing that drops the field
  (with-attribute-table
    (let ((call (attribute-call "attr-set" "@12" "{\"role\":\"editor\"}")))
      (is (call-p call) "~S" call)
      (let ((reply (com.inuoe.jzon:parse
                    (reply-json call (perform-call call *command-table*)))))
        (is (null (nth-value 1 (gethash "err" reply))) "~S" reply)
        (is (eq 'null (gethash "ok" reply)) "~S" reply)))
    (let ((attributes (field-of (attribute-listing-items) "12" "attributes")))
      (is (hash-table-p attributes))
      (is (equal "editor" (gethash "role" attributes))))))

(test a-key-with-a-dot-and-a-slash-round-trips-unchanged
  ;; rejects: encoding the record with ENCODE-OBJECT, which snake-cases keys
  (with-attribute-table
    (attribute-outcome "attr-set" "@12" "{\"org.acme/Project\":\"acme\"}")
    (let ((attributes (field-of (attribute-listing-items) "12" "attributes")))
      (is (= 1 (hash-table-count attributes)))
      (is (equal "acme" (gethash "org.acme/Project" attributes))))))

(test a-list-value-comes-back-as-a-json-array
  ;; rejects: ENCODE-PLAIN-VALUE (a list becomes false), and a one-element list
  ;; written as a bare string
  (with-attribute-table
    (attribute-outcome "attr-set" "@12" "{\"target\":[\"1\",\"2\"],\"one\":[\"x\"]}")
    (let ((attributes (field-of (attribute-listing-items) "12" "attributes")))
      (let ((target (gethash "target" attributes))
            (one (gethash "one" attributes)))
        (is (vectorp target))
        (is (equal '("1" "2") (coerce target 'list)))
        (is (and (vectorp one) (not (stringp one))))
        (is (= 1 (length one)))
        (is (equal "x" (aref one 0)))))))

(test an-attribute-less-item-carries-an-empty-object
  ;; rejects: null, or an absent field, for an item with no record
  (with-attribute-table
    (let* ((items (attribute-listing-items))
           (attributes (field-of items "13" "attributes")))
      (is (hash-table-p attributes))
      (is (= 0 (hash-table-count attributes))))))

(test a-malformed-payload-request-answers-bad-arguments-naming-attributes
  ;; rejects: a parser that signals out of the request path (the reply would be
  ;; internal), or one that accepts a non-object argument
  (with-attribute-table
    (dolist (text '("not json" "[]" "{\"k\":3}"))
      (let ((result (attribute-outcome "attr-set" "@12" text)))
        (is (bad-attributes-arguments-p result) "~S gave ~S" text result)))))

;;; The record bound the funnel shares (VT-1 support)

(test the-record-bound-counts-keys-and-utf8-bytes
  ;; rejects: a bound counted in characters, and one that ignores the key count
  (is (within-record-bounds-p
       (loop for n below 32 collect (cons (format nil "k~2,'0D" n) "v"))))
  (is (null (within-record-bounds-p
             (loop for n below 33 collect (cons (format nil "k~2,'0D" n) "v")))))
  (let ((wide (loop for n below 32
                    collect (cons (format nil "k~2,'0D" n)
                                  (make-string 128 :initial-element #\é)))))
    (is (= 4385 (compact-json-characters (attribute-payload-text wide))))
    (is (= 8481 (compact-json-octets (attribute-payload-text wide))))
    (is (null (within-record-bounds-p wide)))))

;;; Context attributes: the shipped command and query (SL-048 PHASE-03).

(defun context-record-of (wm designator)
  "The attribute record of the context DESIGNATOR names in WM, read natively."
  (run-command wm #'context-attributes designator))

(defun valid-key-count-payload (count)
  "The JSON text of an object of COUNT distinct keys, each holding \"v\"."
  (attribute-payload-text
   (loop for n below count collect (cons (format nil "k~2,'0D" n) "v"))))

(test context-attribute-parameter-errors
  ;; rejects: a payload the attributes type should refuse reaching the writer
  ;; (a written record, or a reply that is not bad-arguments); a refused merge
  ;; or an unknown context answering ok, or creating a context for the name
  (let* ((wm (query-world))
         (count (length (context-sequence wm))))
    (dolist (text (list "not json" "[]" "\"x\"" "{\"k\":3}"
                        "{\"a b\":\"v\"}"
                        (valid-key-count-payload 33)
                        (attribute-payload-text
                         (attribute-32-key-pairs
                          (make-string 223 :initial-element #\a) "x"))))
      (let ((result (wire-reply wm "set-context-attributes" "work" text)))
        (is (bad-attributes-arguments-p result) "~S gave ~S" text result)))
    (is (null (context-record-of wm "work")) "a bad payload wrote a record")
    ;; the merged record, not the payload, overflows
    (let ((reply (wire-reply wm "set-context-attributes" "work"
                             (valid-key-count-payload 32))))
      (is (eq 'null (gethash "ok" reply)) "~S" reply))
    (let ((reply (wire-reply wm "set-context-attributes" "work"
                             "{\"extra\":\"v\"}")))
      (is (equal "refused" (gethash "err" reply)) "~S" reply))
    (is (= 32 (length (context-record-of wm "work")))
        "the overflowing merge changed the record")
    (dolist (designator '("nowhere" "@no-such-id"))
      (let ((reply (wire-reply wm "set-context-attributes" designator
                               "{\"k\":\"v\"}")))
        (is (equal "refused" (gethash "err" reply)) "~S: ~S" designator reply)))
    (is (= count (length (context-sequence wm))) "a name made a context")
    (is (null (find-context wm "nowhere")))
    ;; a valid write answers the ordinary command ack, {"ok":null}
    (let ((reply (wire-reply wm "set-context-attributes" "3"
                             "{\"role\":\"editor\"}")))
      (is (eq 'null (gethash "ok" reply)) "~S" reply)
      (is (equal '("ok") (alexandria:hash-table-keys reply))))
    (is (equal "editor" (cdr (assoc "role" (context-record-of wm 3)
                                    :test #'equal))))))

(defun set-query-world-attributes (wm)
  "Write records on WM's second and third contexts, through the production
command: a verbatim key with a string and with an array on \"work\", one on the
unnamed context."
  (run-command wm #'set-context-attributes "work"
               '(("org.acme/Project" "acme" "orrery") ("role" . "editor")))
  (run-command wm #'set-context-attributes 3 '(("tag" . "x"))))

(defun shared-conses-p (a b)
  "True when the trees A and B have a cons in common."
  (let ((seen (make-hash-table :test 'eq)))
    (labels ((mark (tree)
               (when (consp tree)
                 (setf (gethash tree seen) t)
                 (mark (car tree))
                 (mark (cdr tree))))
             (hit (tree)
               (and (consp tree)
                    (or (gethash tree seen) (hit (car tree)) (hit (cdr tree))))))
      (mark a)
      (hit b))))

(test contexts-query-attributes-and-targets
  ;; rejects: an item without attributes, null for none, a snake-cased key, a
  ;; changed ordinal listing or picker line, a designator that is ignored or
  ;; served as the whole sequence, an overlay given a position or recency, an
  ;; unknown designator answering ok, and a plist that aliases the live record
  (let* ((wm (query-world))
         (ids (context-ids wm)))
    (set-query-world-attributes wm)
    (let ((items (served-items wm "contexts")))
      (is (equal ids (mapcar (lambda (item) (item-field item "id")) items)))
      (dolist (item items)
        (is (hash-table-p (item-field item "attributes"))))
      (is (zerop (hash-table-count (field-of items (first ids) "attributes"))))
      (let ((work (field-of items (second ids) "attributes")))
        (is (equal "editor" (gethash "role" work)))
        (is (equal '("acme" "orrery")
                   (array-list (gethash "org.acme/Project" work)))))
      (is (equal "x" (gethash "tag" (field-of items (third ids) "attributes")))))
    (is (equal (list (tab-joined "" "1" (format nil "@~A" (first ids)))
                     (tab-joined "work" "2" (format nil "@~A" (second ids)))
                     (tab-joined "" "3" (format nil "@~A" (third ids)))
                     (tab-joined "" "4" (format nil "@~A" (fourth ids))))
               (served-items wm "contexts" :lines-p t)))
    ;; a designator serves one item, whatever names it
    (dolist (designator (list "work" 2 (parse-context-designator
                                        (format nil "@~A" (second ids)))))
      (let ((items (served-items wm "contexts" :arguments (list designator))))
        (is (= 1 (length items)) "~S gave ~D items" designator (length items))
        (let ((item (first items)))
          (is (equal (second ids) (item-field item "id")))
          (is (= 2 (item-field item "position")))
          (is (= 1 (item-field item "recency")))
          (is (eq t (item-field item "current")))
          (is (equal '("c" "d" "x")
                     (sort (array-list (item-field item "windows")) #'string<)))
          (is (equal "editor" (gethash "role" (item-field item "attributes")))))))
    (is (equal '("a" "b" "x")
               (sort (array-list
                      (item-field (first (served-items wm "contexts"
                                                       :arguments '(1)))
                                  "windows"))
                     #'string<))))
  (let* ((a (identified-window "a"))
         (p (identified-window "p"))
         (q (identified-window "q"))
         (wm (make-pad-wm :minter (string-minter)
                          :tree `(share-h nil ,a)
                          :focus (list a)
                          :pinned (floats-in-box q)
                          :pads (floats-in-box p)
                          :area '(0 0 100 100))))
    (run-command wm #'set-context-attributes (pinned-context wm)
                 '(("tier" . "pinned")))
    (run-command wm #'set-context-attributes "pad" '(("tier" . "pad")))
    (loop for (overlay window tier) in (list (list (pinned-context wm) "q" "pinned")
                                             (list (find-context wm "pad") "p" "pad"))
          do (let* ((designator (parse-context-designator
                                 (format nil "@~A" (context-id overlay))))
                    (items (served-items wm "contexts"
                                         :arguments (list designator))))
               (is (= 1 (length items)))
               (let ((item (first items)))
                 (is (equal (context-id overlay) (item-field item "id")))
                 (is (eq 'null (item-field item "position")))
                 (is (eq 'null (item-field item "recency")))
                 (is (null (item-field item "current")))
                 (is (equal (list window)
                            (array-list (item-field item "windows"))))
                 (is (equal tier (gethash "tier" (item-field item "attributes")))))))
    ;; a position selects sequence contexts only, never an overlay
    (is (equal "refused"
               (gethash "err" (served-reply wm "contexts" :arguments '(9))))))
  (let ((wm (query-world)))
    (dolist (designator '("nowhere" 9))
      (let ((reply (served-reply wm "contexts" :arguments (list designator))))
        (is (equal "refused" (gethash "err" reply)) "~S: ~S" designator reply)
        (is (null (reply-items reply)))))
    (is (equal "refused" (gethash "err" (wire-reply wm "contexts" "@no-such-id"))))
    (is (= 4 (length (context-sequence wm))) "a query created a context"))
  ;; natively the result shares nothing with the live record
  (let ((wm (query-world)))
    (set-query-world-attributes wm)
    (let* ((work (find-context wm "work"))
           (live (context-extension-record work))
           (copy (getf (second (run-command wm #'contexts)) :attributes)))
      (is (equal live copy))
      (is (not (eq live copy)))
      (is (not (shared-conses-p live copy)))
      (let ((targeted (getf (first (run-command wm #'contexts work)) :attributes)))
        (is (equal live targeted))
        (is (not (shared-conses-p live targeted)))))))

;;; The plan query (SL-042 PHASE-03, DEC-365).

(test plan-serves-the-output-area-containers-and-windows-in-plan-order
  ;; rejects: any order but output, area, containers pre-order, tiles then
  ;; floats; a missing output or area item; a null output id carrying a value;
  ;; an area id that is not the context's; a container without its visible
  ;; windows or with them unordered; a float without tier float.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (b (identified-window "b"))
           (c (identified-window "c"))
           (f (identified-window "f"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,a (share-v nil ,b ,c))
                             :focus (list a b c)
                             :floating (floats-in-box f)
                             :area '(0 0 100 100)))
           (context (current-context wm))
           (plan (fresh-plan wm (presented-cell wm)))
           (containers (mapcar (lambda (entry)
                                 (container-id (container-entry-container entry)))
                               (plan-containers plan)))
           (expected
             (list (list "output" nil 0 0 100 100 nil '())
                   (list "area" (context-id context) 0 0 100 100 nil '())
                   (list "container" (first containers) 0 0 100 100 nil
                         '("a" "b" "c"))
                   (list "container" (second containers) 50 0 50 100 nil
                         '("b" "c"))
                   (list "window" "a" 0 0 50 100 "tile" '())
                   (list "window" "b" 50 0 50 50 "tile" '())
                   (list "window" "c" 50 50 50 50 "tile" '())
                   (list "window" "f" 25 25 50 50 "float" '()))))
      (let* ((items (served-items wm "plan"))
             (forms (mapcar #'plan-item-form items)))
        (is (equal expected forms))
        (is (equal '("output" "area" "container" "container"
                     "window" "window" "window" "window")
                   (mapcar #'first forms)))
        (is (eq 'null (item-field (first items) "id")))
        (is (equal (context-id context)
                   (item-field (second items) "id")))
        (dolist (item items)
          (dolist (key '("x" "y" "width" "height"))
            (is (integerp (item-field item key))
                "~A is ~S" key (item-field item key))))))))

(test plan-serves-a-designated-unshown-context
  ;; rejects: always serving the current context; resolving a name but not an
  ;; @id; returning the current context's items for another context.
  (with-zero-style
    (let* ((home (identified-window "home"))
           (w1 (identified-window "w1"))
           (w2 (identified-window "w2"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,home)
                             :focus (list home)
                             :area '(0 0 100 100)
                             :contexts (list (list :name "work"
                                                   :tree `(share-h nil ,w1 ,w2)
                                                   :focus (list w1 w2)))))
           (other (find-context wm "work"))
           (expected
             (list (list "output" nil 0 0 100 100 nil '())
                   (list "area" (context-id other) 0 0 100 100 nil '())
                   (list "container"
                         (container-id (cell-tree (cell-of wm other)))
                         0 0 100 100 nil '("w1" "w2"))
                   (list "window" "w1" 0 0 50 100 "tile" '())
                   (list "window" "w2" 50 0 50 100 "tile" '())))
           (by-name (served-items wm "plan" :arguments (list "work")))
           (by-id (served-items wm "plan"
                                :arguments
                                (list (parse-context-designator
                                       (format nil "@~A" (context-id other)))))))
      (is (not (eq other (current-context wm))))
      (is (equal expected (mapcar #'plan-item-form by-name)))
      (is (equal expected (mapcar #'plan-item-form by-id)))
      (is (not (equal expected
                      (mapcar #'plan-item-form (served-items wm "plan"))))))))

(test plan-refuses-a-pad-and-the-pinned-context
  ;; rejects: serving a pad's or the pinned context's plan instead of refusing
  ;; a context outside the sequence, or returning items with the refusal.
  (with-zero-style
    (destructuring-bind (a p q)
        (mapcar #'identified-window '("a" "p" "q"))
      (let* ((wm (make-pad-wm :minter (string-minter)
                              :tree `(share-h nil ,a)
                              :focus (list a)
                              :pinned (floats-in-box q)
                              :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (pinned (pinned-context wm)))
        (dolist (arguments
                 (list (list "pad")
                       (list (parse-context-designator
                              (format nil "@~A" (context-id pinned))))))
          (let ((reply (served-reply wm "plan" :arguments arguments)))
            (is (equal '() (reply-items reply)))
            (is (equal "refused" (gethash "err" reply)))
            (is (search "outside the sequence" (gethash "message" reply))
                "the refusal does not say why: ~S" reply)))))))

(test plan-serves-nothing-without-a-laid-out-output
  ;; rejects: serving output/area items when no output is laid out, or
  ;; warning about the missing area.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,a)
                             :focus (list a))))
      (multiple-value-bind (items warnings)
          (served-items wm "plan")
        (is (equal '() items))
        (is (equal '() warnings))))))

(test plan-replies-failed-when-evaluation-fails
  ;; rejects: serving output/area items after an empty plan, or answering a
  ;; failed evaluation with anything but the call's failure.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(run-h nil ,a)
                             :focus (list a)
                             :area '(0 0 100 100))))
      (with-rule-functions
          (('run-h (lambda (&rest arguments)
                     (declare (ignore arguments))
                     (error "orrery-test-rule-boom"))))
        (let ((reply (answered-reply wm "plan")))
          (is (equal "failed" (gethash "err" reply)))
          (is (search "orrery-test-rule-boom" (gethash "message" reply))
              "the reply does not name the failure: ~S" reply))))))

(test a-plan-line-ends-in-its-designator
  ;; rejects: omitting the designator from the output line, putting a value
  ;; where its null id belongs, or printing id before tier.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,a)
                             :focus (list a)
                             :area '(0 0 100 100)))
           (lines (served-items wm "plan" :lines-p t)))
      (is (equal
           (list (tab-joined "output" "0" "0" "100" "100" "" "@")
                 (tab-joined "area" "0" "0" "100" "100" ""
                             (format nil "@~A"
                                     (context-id (current-context wm))))
                 (tab-joined "container" "0" "0" "100" "100" ""
                             (format nil "@~A"
                                     (container-id (cell-tree (presented-cell wm)))))
                 (tab-joined "window" "0" "0" "100" "100" "tile" "@a"))
           lines))
      (is (alexandria:ends-with-subseq
           (format nil "~C@" #\Tab) (first lines)))
      (is (alexandria:ends-with-subseq "@a" (fourth lines))))))

(test plan-leaves-out-what-is-not-drawn
  ;; rejects: serving a minimised window, an inactive tab's window or an
  ;; inactive tab's container, or listing any of them in a container's windows.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (m (identified-window "m"))
           (b (identified-window "b"))
           (c (identified-window "c"))
           (d (identified-window "d"))
           (e (identified-window "e"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,a (:minimised ,m)
                                       (tabbed nil ,b ,c (share-v nil ,d ,e)))
                             :focus (list a c d e b)
                             :area '(0 0 100 100)))
           (context (current-context wm))
           (plan (fresh-plan wm (presented-cell wm)))
           (visible-containers
             (mapcar (lambda (entry)
                       (container-id (container-entry-container entry)))
                     (remove-if-not #'container-entry-visible-p
                                    (plan-containers plan))))
           (expected
             (list (list "output" nil 0 0 100 100 nil '())
                   (list "area" (context-id context) 0 0 100 100 nil '())
                   (list "container" (first visible-containers) 0 0 100 100 nil
                         '("a" "b"))
                   (list "container" (second visible-containers) 50 0 50 100 nil
                         '("b"))
                   (list "window" "a" 0 0 50 100 "tile" '())
                   (list "window" "b" 50 0 50 100 "tile" '())))
           (forms (mapcar #'plan-item-form (served-items wm "plan"))))
      (is (= 3 (length (plan-containers plan))))
      (is (equal expected forms))
      (is (equal '("output" "area" "container" "container" "window" "window")
                 (mapcar #'first forms)))
      (let ((listed (loop for form in forms
                          when (equal "container" (first form))
                            append (eighth form))))
        (dolist (id '("m" "c" "d" "e"))
          (is (not (member id listed :test #'equal))
              "~A was listed in a container's windows" id))))))

(test plan-serves-floats-whatever-the-tier-shows
  ;; rejects: hiding the floats with the floats tier; serving a window of a
  ;; floating container as a tile; putting that container among the tiled ones.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (b (identified-window "b"))
           (f (identified-window "f"))
           (g (identified-window "g"))
           (h (identified-window "h"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,a ,b)
                             :focus (list a b f g h)
                             :floating (list (list `(share-v nil ,g ,h)
                                                   *float-box*)
                                             (list f *float-box*))
                             :area '(0 0 100 100)))
           (context (current-context wm))
           (containers (mapcar (lambda (entry)
                                 (container-id (container-entry-container entry)))
                               (plan-containers (fresh-plan wm))))
           (expected
             (list (list "output" nil 0 0 100 100 nil '())
                   (list "area" (context-id context) 0 0 100 100 nil '())
                   (list "container" (first containers) 0 0 100 100 nil
                         '("a" "b"))
                   (list "container" (second containers) 25 25 50 50 nil
                         '("g" "h"))
                   (list "window" "a" 0 0 50 100 "tile" '())
                   (list "window" "b" 50 0 50 100 "tile" '())
                   ;; floats bottom to top; hidden, they stack in the
                   ;; floating list's order
                   (list "window" "g" 25 25 50 25 "float" '())
                   (list "window" "h" 25 50 50 25 "float" '())
                   (list "window" "f" 25 25 50 50 "float" '()))))
      (setf (tier-shown-p :floats wm) nil)
      (is (not (tier-shown-p :floats wm)))
      (let ((forms (mapcar #'plan-item-form (served-items wm "plan"))))
        (is (equal expected forms))
        (is (equal '("output" "area" "container" "container"
                     "window" "window" "window" "window" "window")
                   (mapcar #'first forms)))))))

(test plan-serves-a-fullscreen-window-as-drawn
  ;; rejects: serving the rule plan's tiled rect for a fullscreen window,
  ;; keeping the windows or containers it covers, or keeping an unshown
  ;; context's zoom unapplied.
  (with-zero-style
    (let* ((a (identified-window "a"))
           (b (identified-window "b"))
           (c (identified-window "c"))
           (d (identified-window "d"))
           (wm (make-test-wm :minter (string-minter)
                             :tree `(share-h nil ,a ,b)
                             :focus (list b a)
                             :area '(0 0 100 100)
                             :contexts (list (list :name "other"
                                                   :tree `(share-h nil ,c ,d)
                                                   :focus (list c)))))
           (other (find-context wm "other"))
           (current-expected
             (list (list "output" nil 0 0 100 100 nil '())
                   (list "area" (context-id (current-context wm))
                         0 10 100 40 nil '())
                   (list "window" "a" 0 0 100 100 "tile" '())))
           (other-expected
             (list (list "output" nil 0 0 100 100 nil '())
                   (list "area" (context-id other) 0 10 100 40 nil '())
                   (list "window" "c" 0 0 100 100 "tile" '()))))
      (setf (output-non-exclusive-area (first (wm-outputs wm)))
            (rect 0 10 100 40))
      (setf (window-fullscreen-requested-p a) t)
      (setf (window-fullscreen-requested-p c) t)
      (flet ((check (cell arguments expected)
               (let* ((items (served-items wm "plan" :arguments arguments))
                      (forms (mapcar #'plan-item-form items))
                      (plan (display-plan wm cell)))
                 (is (equal expected forms))
                 (is (equal '("output" "area" "window")
                            (mapcar #'first forms)))
                 (is (equal
                      (loop for (window . placed) in (plan-windows plan)
                            when (placement-visible-p placed)
                              collect (list (window-id window)
                                            (rect-form (placement-rect placed))))
                      (loop for form in forms
                            when (equal "window" (first form))
                              collect (list (second form)
                                            (subseq form 2 6))))))))
        (check (presented-cell wm) '() current-expected)
        (check (cell-of wm other) (list "other") other-expected)))))

;;; Tree and plan of a chosen display, and what the queries say of two (SL-058)

(defun embedding-display-wm ()
  "A string-id WM on one display, whose current context tiles a, focused and a third
wide, b at weight 2, an embed of \"web\" and one of an unnamed context, and whose pad
floats p."
  (destructuring-bind (a b p u w) (mapcar #'identified-window '("a" "b" "p" "u" "w"))
    (let* ((*default-rule* 'master-stack) ; the pad's tree
           (wm (make-pad-wm :minter (string-minter) :pads (floats-in-box p) :pinned '()
                             :tree `(share-h nil (,a 1 1/3) (,b 2)) :focus (list b a)
                             :outputs '(("DP-1" (0 0 100 100)))
                             :contexts (list (list :name "web" :tree `(share-h nil ,w)
                                                   :focus (list w))
                                             (list :tree `(share-h nil ,u) :focus (list u))))))
      (tile-last (presented-cell wm)
                 (embed-of wm "web")
                 (embed-of wm (third (context-sequence wm))))
      wm)))

(test one-display-tree-and-plan-answer-as-before
  (with-zero-style
    (let* ((wm (embedding-display-wm))
           (home-tree '("context @id3  camera 0  floats 0"
                        "share-h"
                        "  *NIL  NIL  @a  width 0.33"
                        "   NIL  NIL  @b  ×2"
                        "  embed \"web\"  @id9"
                        "     NIL  NIL  @w"
                        "  embed \"\"  @id13"
                        "     NIL  NIL  @u")))
      (flet ((lines (query &rest arguments)
               (served-items wm query :arguments arguments :lines-p t)))
        (is (equal home-tree (lines "tree")))
        (is (equal '("context @id9  camera 0  floats 0" "share-h" "   NIL  NIL  @w")
                   (lines "tree" "web")))
        (is (equal '("context @id13  camera 0  floats 0" "share-h" "   NIL  NIL  @u")
                   (lines "tree" (third (context-sequence wm)))))
        (is (equal '("context @id16  camera 0  floats 1" "master-stack")
                   (lines "tree" (find-context wm "pad"))))
        (is (equal (list (tab-joined "output" "0" "0" "100" "100" "" "@")
                         (tab-joined "area" "0" "0" "100" "100" "" "@id3")
                         (tab-joined "container" "0" "0" "100" "100" "" "@id1")
                         (tab-joined "container" "60" "0" "20" "100" "" "@id8")
                         (tab-joined "container" "80" "0" "20" "100" "" "@id12")
                         (tab-joined "window" "0" "0" "20" "100" "tile" "@a")
                         (tab-joined "window" "20" "0" "40" "100" "tile" "@b")
                         (tab-joined "window" "60" "0" "20" "100" "tile" "@w")
                         (tab-joined "window" "80" "0" "20" "100" "tile" "@u"))
                   (lines "plan")))
        (is (equal "{\"ok\":[{\"depth\":0,\"kind\":\"context\",\"id\":\"id3\",\"text\":\"context @id3  camera 0  floats 0\",\"name\":null,\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":null,\"width\":null,\"focused\":false,\"minimised\":false},{\"depth\":0,\"kind\":\"container\",\"id\":\"id1\",\"text\":\"share-h\",\"name\":null,\"rule\":\"share-h\",\"params\":null,\"app_id\":null,\"title\":null,\"weight\":null,\"width\":null,\"focused\":false,\"minimised\":false},{\"depth\":1,\"kind\":\"window\",\"id\":\"a\",\"text\":\"  *NIL  NIL  @a  width 0.33\",\"name\":null,\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":1.0,\"width\":0.3333333333333333,\"focused\":true,\"minimised\":false},{\"depth\":1,\"kind\":\"window\",\"id\":\"b\",\"text\":\"   NIL  NIL  @b  ×2\",\"name\":null,\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":2.0,\"width\":null,\"focused\":false,\"minimised\":false},{\"depth\":1,\"kind\":\"embed\",\"id\":\"id9\",\"text\":\"  embed \\\"web\\\"  @id9\",\"name\":\"web\",\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":1.0,\"width\":null,\"focused\":false,\"minimised\":false},{\"depth\":2,\"kind\":\"window\",\"id\":\"w\",\"text\":\"     NIL  NIL  @w\",\"name\":null,\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":1.0,\"width\":null,\"focused\":false,\"minimised\":false},{\"depth\":1,\"kind\":\"embed\",\"id\":\"id13\",\"text\":\"  embed \\\"\\\"  @id13\",\"name\":null,\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":1.0,\"width\":null,\"focused\":false,\"minimised\":false},{\"depth\":2,\"kind\":\"window\",\"id\":\"u\",\"text\":\"     NIL  NIL  @u\",\"name\":null,\"rule\":null,\"params\":null,\"app_id\":null,\"title\":null,\"weight\":1.0,\"width\":null,\"focused\":false,\"minimised\":false}]}"
                   (served-text wm "tree")))
        (is (equal "{\"ok\":[{\"kind\":\"output\",\"id\":null,\"x\":0,\"y\":0,\"width\":100,\"height\":100,\"tier\":null,\"windows\":[]},{\"kind\":\"area\",\"id\":\"id3\",\"x\":0,\"y\":0,\"width\":100,\"height\":100,\"tier\":null,\"windows\":[]},{\"kind\":\"container\",\"id\":\"id1\",\"x\":0,\"y\":0,\"width\":100,\"height\":100,\"tier\":null,\"windows\":[\"a\",\"b\",\"w\",\"u\"]},{\"kind\":\"container\",\"id\":\"id8\",\"x\":60,\"y\":0,\"width\":20,\"height\":100,\"tier\":null,\"windows\":[\"w\"]},{\"kind\":\"container\",\"id\":\"id12\",\"x\":80,\"y\":0,\"width\":20,\"height\":100,\"tier\":null,\"windows\":[\"u\"]},{\"kind\":\"window\",\"id\":\"a\",\"x\":0,\"y\":0,\"width\":20,\"height\":100,\"tier\":\"tile\",\"windows\":[]},{\"kind\":\"window\",\"id\":\"b\",\"x\":20,\"y\":0,\"width\":40,\"height\":100,\"tier\":\"tile\",\"windows\":[]},{\"kind\":\"window\",\"id\":\"w\",\"x\":60,\"y\":0,\"width\":20,\"height\":100,\"tier\":\"tile\",\"windows\":[]},{\"kind\":\"window\",\"id\":\"u\",\"x\":80,\"y\":0,\"width\":20,\"height\":100,\"tier\":\"tile\",\"windows\":[]}]}"
                   (served-text wm "plan")))
        ;; with no display connected the tree is the same, and there is no plan
        (setf (monitor-output (focused-monitor wm)) nil)
        (is (equal home-tree (lines "tree")))
        (is (equal '() (lines "plan")))))))

(defun current-designator (wm)
  "The current context of WM as a client of the socket names it."
  (format nil "@~A" (context-id (current-context wm))))

(defun tree-texts (reply)
  "The text of each item of REPLY, a decoded reply of the tree query."
  (mapcar (lambda (item) (item-field item "text")) (reply-items reply)))

(defun plan-rects (reply)
  "(kind id x y width height) of each item of REPLY, a decoded reply of the plan query,
the containers left out."
  (loop for item in (reply-items reply)
        for form = (plan-item-form item)
        unless (equal "container" (first form))
          collect (subseq form 0 6)))

(defun ab-display-wm ()
  "A TWO-MONITOR-WM whose current context tiles the window a, focused, on DP-1 and the
window b on DP-2."
  (destructuring-bind (a b) (mapcar #'identified-window '("a" "b"))
    (let* ((*default-rule* 'master-stack) ; DP-2's tree
           (wm (register-windows (two-monitor-wm :tree `(share-h nil ,a) :focus (list a))
                                 a b)))
      (tile-last (cell-of wm (current-context wm) "DP-2") b)
      wm)))

(test tree-answers-for-the-display-it-is-given
  (with-zero-style
    (let* ((wm (ab-display-wm))
           (id (context-id (current-context wm))))
      (labels ((texts (&rest arguments)
                 (tree-texts (apply #'wire-reply wm "tree" (current-designator wm) arguments)))
               (head (connector)
                 (format nil "context @~A · ~A  camera 0  floats 0" id connector))
               (near () (list (head "DP-1") "share-h" "  *NIL  NIL  @a"))
               (far () (list (head "DP-2") "master-stack" "   NIL  NIL  @b")))
        ;; the window in the keyboard's focus is marked
        (is (equal (near) (texts)))
        (is (equal (far) (texts "DP-2")))
        (is (equal (far) (texts "right")))
        (use-other-display wm)
        (is (equal (head "DP-2") (first (texts))) "the focused display by default")
        (is (equal (head "DP-1") (first (texts "next")))
            "reckoned from the focused display")))))

(test plan-answers-for-the-display-it-is-given
  (with-zero-style
    (let* ((wm (ab-display-wm))
           (id (context-id (current-context wm))))
      (flet ((rects (&rest arguments)
               (plan-rects (apply #'wire-reply wm "plan" (current-designator wm) arguments)))
             (on (window x width)
               (list (list "output" nil x 0 width 100)
                     (list "area" id x 0 width 100)
                     (list "window" window x 0 width 100))))
        (is (equal (on "a" 0 100) (rects)))
        (is (equal (on "b" 100 200) (rects "DP-2")))
        (is (equal (on "b" 100 200) (rects "next")))))))

(test tree-and-plan-refuse-a-display-that-is-not-there
  (with-zero-style
    (let ((wm (two-display-wm)))
      (flet ((is-refused (query connector)
               (let ((reply (wire-reply wm query (current-designator wm) connector)))
                 (is (equal '() (reply-items reply)))
                 (is (equal "refused" (gethash "err" reply)))
                 (is (equal (format nil "orrery: there is no output ~A; nothing changed."
                                    connector)
                            (gethash "message" reply))))))
        (is-refused "tree" "DP-9")
        (is-refused "plan" "DP-9")
        (setf (monitor-output (monitor-on wm "DP-2")) nil)
        (is-refused "tree" "DP-2")
        (is-refused "plan" "DP-2")))))

(test tree-names-an-embed-by-its-title
  (with-zero-style
    (destructuring-bind (u w) (adopted-windows :u :w)
      (let* ((wm (register-windows
                  (two-monitor-wm :contexts (list '(:name "web")
                                                  (list :tree `(share-h nil ,u))))
                  u w))
             (unnamed (third (context-sequence wm))))
        (tile-last (cell-of wm "web" "DP-2") w)
        (tile-last (presented-cell wm)
                   (embed-of wm "web" "DP-2") (embed-of wm unnamed "DP-1"))
        (flet ((embeds ()
                 (loop for item in (served-items wm "tree")
                       when (equal "embed" (item-field item "kind"))
                         collect (list (item-field item "text") (item-field item "name"))))
               (line (caption context)
                 (format nil "  embed ~S  @~A" caption (context-id context))))
          (is (equal (list (list (line "web · DP-2" (find-context wm "web")) "web")
                           (list (line " · DP-1" unnamed) 'null))
                     (embeds)))
          (setf (monitor-output (monitor-on wm "DP-2")) nil)
          (is (equal (list (list (line "web" (find-context wm "web")) "web")
                           (list (line "" unnamed) 'null))
                     (embeds))))))))

(test contexts-join-the-windows-and-embeds-of-every-display
  (destructuring-bind (w) (adopted-windows :w)
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :contexts '((:name "web") (:name "mail")))
      (declare (ignore seat))
      (register-windows wm w)
      (tile-last (cell-of wm "web" "DP-2") w)
      (tile-last near (embed-of wm "web" "DP-1"))
      (tile-last far (embed-of wm "web" "DP-2") (embed-of wm "mail" "DP-2"))
      (let ((item (first (served-items wm "contexts"))))
        (is (equal (list (window-id a) (window-id b))
                   (array-list (item-field item "windows"))))
        (is (equal (list (context-id (find-context wm "web"))
                         (context-id (find-context wm "mail")))
                   (array-list (item-field item "embeds"))))))))

(test pads-and-tiers-answer-for-the-focused-display
  (let ((wm (make-pad-wm :outputs *two-outputs*)))
    (show-on wm (find-context wm "pad") "DP-2")
    (flet ((shown ()
             (list (item-field (first (served-items wm "pads")) "shown")
                   (item-field (find "pad" (served-items wm "tiers")
                                     :key (lambda (item) (item-field item "tier"))
                                     :test #'equal)
                               "shown"))))
      (is (equal '(nil nil) (shown)) "the pad is on the other display")
      (use-other-display wm)
      (is (equal '(t t) (shown))))))

;;; The launcher's stale socket (SL-049 PHASE-04)

(test only-a-refused-own-socket-is-stale
  ;; The connect is made only to a socket of the user's own (RV-287 F-1).
  (loop for socket-p in '(t nil)
        do (loop for own-p in '(t nil)
                 do (dolist (outcome '(:refused :again :connected :other))
                      (let ((connected nil))
                        (is (eq (and socket-p own-p (eq outcome :refused))
                                (stale-socket-p socket-p (if own-p 1000 0) 1000
                                                (lambda () (setf connected t) outcome)))
                            "socket ~S own ~S outcome ~S" socket-p own-p outcome)
                        (is (eq (and socket-p own-p) connected)
                            "socket ~S own ~S: connected ~S" socket-p own-p connected))))))

(test the-launcher-removes-only-a-stale-socket
  (with-socket-path (path)
    (stale-socket-file path)
    (multiple-value-bind (value report)
        (call-capturing-report (lambda () (remove-stale-control-socket :path path)))
      (declare (ignore value))
      (is (null (path-identity path)) "a stale socket was left")
      (is (search path report) "the removal did not name the file")))
  (with-socket-path (path)
    (let ((listener (make-bound-socket path :listen t))
          (identity (path-identity path)))
      (unwind-protect
           (progn (remove-stale-control-socket :path path)
                  (is (equal identity (path-identity path)) "a live listener was removed")
                  (is-true (connectable-p path)))
        (sb-bsd-sockets:socket-close listener))))
  (with-socket-path (path)
    (with-open-file (stream path :direction :output)
      (write-line "x" stream))
    (let ((identity (path-identity path)))
      (remove-stale-control-socket :path path)
      (is (equal identity (path-identity path)) "a regular file was removed")))
  (with-socket-path (path)
    (is (null (remove-stale-control-socket :path path)))
    (is (null (remove-stale-control-socket :path nil)))))
