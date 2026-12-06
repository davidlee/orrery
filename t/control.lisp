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

(defun reply-json (call outcome)
  (encode-reply (outcome-reply call outcome)))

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

(defun parsed-as-expected-p (parser cases)
  (loop for (input expected) in cases
        always (or (equal expected (funcall parser input))
                   (progn (format t "~&~S: ~S is not ~S~%" input
                                  (funcall parser input) expected)
                          nil))))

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

(test the-context-parser-reads-only-the-text-before-the-first-tab
  (is (parsed-as-expected-p
       #'parse-context-designator
       `((,(format nil "@a~Cx" #\Tab) (:id "a"))
         (,(format nil "work~Ctitle" #\Tab) "work")
         (,(format nil "3~Cfoo" #\Tab) 3)
         (,(format nil "@~Cx" #\Tab) nil)
         (,(format nil "~Cfoo" #\Tab) nil)))))

(test the-window-parser-accepts-only-ids
  (is (parsed-as-expected-p
       #'parse-window-designator
       `(("@w" (:id "w")) ("foot" nil) (3 nil) ("@" nil) ("" nil)
         (,(format nil "@w~Cfoot" #\Tab) (:id "w"))
         (,(format nil "foot~C@w" #\Tab) nil)))))

(test the-string-parser-keeps-the-whole-string
  (let ((text (format nil "a~Cb" #\Tab)))
    (is (string= text (parse-string-argument text))))
  (is (string= "" (parse-string-argument "")))
  (is (null (parse-string-argument 3))))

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

(test lines-reply-gives-the-line-fields-joined-by-tabs
  (is (string= "{\"ok\":[\"@w1\\tfoot\\t3\",\"@w2\\t\\t\"]}"
               (reply-json (table-call "ctl-listing" nil :lines-p t)
                           '(:done ((:id "w1" :app-id "foot" :n 3)
                                    (:id "w2" :app-id nil :n nil))
                             nil)))))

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
