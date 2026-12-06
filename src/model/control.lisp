;;;; Control: the refusal, the command table value, the argument parsers,
;;;; requests and replies. Pure: every table is built here. See SL-011 design
;;;; § The wire, § The command table.

(in-package #:orrery.model)

;;; Refusal

(define-condition refusal (simple-warning)
  ()
  (:documentation "A warning that refuses a request."))

(defun refuse (control &rest arguments)
  "Signal a refusal formatted from CONTROL and ARGUMENTS; return NIL."
  (warn 'refusal :format-control control :format-arguments arguments))

;;; Table values

(defstruct (parameter (:constructor make-parameter (name type &optional optional-p)))
  "One parameter of an entry: NAME, its type, and whether it is optional."
  name type optional-p)

(defstruct (parameter-type
            (:conc-name type-)
            (:constructor make-parameter-type (name parse &optional resolve)))
  "A named type: PARSE a JSON argument value, then RESOLVE the parsed value."
  name parse resolve)

(defstruct entry
  "One command or query: its name, kind, parameters, function, fields and line."
  name kind parameters documentation function fields line)

(defstruct table
  "An immutable command table: entries by wire name and types by name."
  (entries '())
  (types '()))

(defvar *serving-table* nil
  "The table the current call is served from.")

(defun wire-name (symbol)
  "SYMBOL's name in lower case, as it appears on the wire."
  (string-downcase (symbol-name symbol)))

(defun table-add-entry (table entry)
  "TABLE with ENTRY added. Signal an error when its wire name is taken by a
different symbol or kind."
  (let* ((name (entry-name entry))
         (wire (wire-name name))
         (old (find-entry table wire)))
    (when (and old
               (or (not (eq (entry-name old) name))
                   (not (eq (entry-kind old) (entry-kind entry)))))
      (error "Cannot add ~A ~A: the wire name ~S already holds ~A ~A."
             (entry-kind entry) name wire
             (entry-kind old) (entry-name old)))
    (make-table
     :entries (acons wire entry
                     (remove wire (table-entries table)
                             :key #'car :test #'equal))
     :types (table-types table))))

(defun table-add-type (table type)
  "TABLE with TYPE added; a type of the same name is replaced."
  (let ((name (type-name type)))
    (make-table
     :entries (table-entries table)
     :types (acons name type
                   (remove name (table-types table)
                           :key #'car :test #'eq)))))

(defun find-entry (table wire-name)
  "The entry of TABLE named WIRE-NAME, or NIL."
  (cdr (assoc wire-name (table-entries table) :test #'equal)))

(defun table-entry-list (table)
  "TABLE's entries, in wire-name order."
  (sort (mapcar #'cdr (table-entries table))
        #'string< :key (lambda (entry) (wire-name (entry-name entry)))))

(defun find-type (table type-name)
  "The type of TABLE named TYPE-NAME, or NIL."
  (cdr (assoc type-name (table-types table) :test #'eq)))

;;; Parsers

(defun text-before (character string)
  "STRING up to its first CHARACTER, or all of it."
  (subseq string 0 (or (position character string) (length string))))

(defun text-after-last (character string)
  "STRING after its last CHARACTER, or all of it."
  (subseq string (1+ (or (position character string :from-end t) -1))))

(defun ascii-digits-p (string)
  "True when every character of STRING is an ASCII digit."
  (and (plusp (length string))
       (every (lambda (char)
                (char<= #\0 char #\9))
              string)))

(defun parse-id-designator (text)
  "TEXT as (:id ID) when it is @ID with a non-empty ID, else NIL."
  (when (and (plusp (length text))
             (char= #\@ (char text 0)))
    (let ((id (subseq text 1)))
      (when (plusp (length id))
        (list :id id)))))

(defun parse-context-designator (value)
  "VALUE as a context designator: (:id ID), a positive position, a name, or NIL.
A picker line designates by its last tab-separated field."
  (cond ((stringp value)
         (let ((text (text-after-last #\Tab value)))
           (cond ((zerop (length text)) nil)
                 ((char= #\@ (char text 0)) (parse-id-designator text))
                 ((ascii-digits-p text)
                  (let ((number (parse-integer text)))
                    (and (>= number 1) number)))
                 (t text))))
        ((and (integerp value) (>= value 1)) value)
        (t nil)))

(defun parse-window-designator (value)
  "VALUE as a window designator, (:id ID), or NIL. A picker line designates by
its last tab-separated field."
  (when (stringp value)
    (parse-id-designator (text-after-last #\Tab value))))

(defun parse-string-argument (value)
  "VALUE when it is a string, whole and unchanged; otherwise NIL."
  (and (stringp value) value))

;;; Requests

(defstruct request
  "A request read from the wire: command, arguments and whether it wants lines."
  command arguments lines-p)

(defstruct request-error
  "A request that cannot be served: NAME and a human-readable MESSAGE."
  name message)

(defun malformed-request (message)
  "A :MALFORMED request error with MESSAGE."
  (make-request-error :name :malformed :message message))

(defun json-array-p (value)
  "True when VALUE is a JSON array."
  (and (vectorp value) (not (stringp value))))

(defun request-keys-p (object)
  "True when every key of OBJECT is a request key."
  (loop for key being the hash-keys of object
        always (member key '("cmd" "args" "lines") :test #'equal)))

(defun valid-arguments-p (arguments)
  "True when ARGUMENTS is a JSON array of strings and integers."
  (and (json-array-p arguments)
       (every (lambda (argument)
                (or (stringp argument) (integerp argument)))
              arguments)))

(defun parse-request-object (object)
  "OBJECT as a request, or a :MALFORMED request error."
  (when (or (not (hash-table-p object))
            (not (request-keys-p object)))
    (return-from parse-request-object (malformed-request "not a request object")))
  (let ((command (gethash "cmd" object)))
    (unless (stringp command)
      (return-from parse-request-object (malformed-request "no command string")))
    (multiple-value-bind (arguments arguments-p) (gethash "args" object)
      (when (and arguments-p (not (valid-arguments-p arguments)))
        (return-from parse-request-object
          (malformed-request "arguments are not strings and integers")))
      (multiple-value-bind (lines lines-p) (gethash "lines" object)
        (when (and lines-p (not (or (eq lines t) (null lines))))
          (return-from parse-request-object
            (malformed-request "lines is not true or false")))
        (make-request :command command
                      :arguments (if arguments-p
                                     (coerce arguments 'list)
                                     '())
                      :lines-p (eq lines t))))))

(defun parse-request (line)
  "LINE as a request, or a :MALFORMED request error."
  (handler-case
      (parse-request-object (com.inuoe.jzon:parse line))
    (com.inuoe.jzon:json-error () (malformed-request "malformed JSON"))))

;;; Validation

(defun unknown-command-error (request)
  "The :UNKNOWN-COMMAND error for REQUEST."
  (make-request-error
   :name :unknown-command
   :message (format nil "no such command: ~A" (request-command request))))

(defun bad-count-error (request required maximum)
  "The :BAD-ARGUMENTS error for REQUEST's wrong argument count."
  (make-request-error
   :name :bad-arguments
   :message (format nil "~A: expected ~D to ~D arguments, got ~D"
                    (request-command request) required maximum
                    (length (request-arguments request)))))

(defun bad-argument-error (parameter value)
  "The :BAD-ARGUMENTS error for VALUE that does not parse as PARAMETER."
  (make-request-error
   :name :bad-arguments
   :message (format nil "~(~A~): expected ~(~A~), got ~S"
                    (parameter-name parameter)
                    (parameter-type parameter)
                    value)))

(defun parse-argument (table parameter value)
  "VALUE parsed through PARAMETER's type, or NIL when it cannot parse."
  (let ((type (find-type table (parameter-type parameter))))
    (and type (funcall (type-parse type) value))))

(defun parse-arguments (table parameters values)
  "VALUES parsed through PARAMETERS types, or NIL and the failing
(PARAMETER . VALUE)."
  (loop for parameter in parameters
        for value in values
        for parsed = (parse-argument table parameter value)
        if (null parsed)
          do (return (values nil (cons parameter value)))
        else collect parsed into parsed-values
        finally (return (values parsed-values nil))))

(defun validate-request-arguments (request table entry)
  "ENTRY's parsed arguments for REQUEST, or a :BAD-ARGUMENTS request error."
  (let* ((parameters (entry-parameters entry))
         (arguments (request-arguments request))
         (count (length arguments))
         (required (count-if-not #'parameter-optional-p parameters))
         (maximum (length parameters)))
    (if (or (< count required) (> count maximum))
        (bad-count-error request required maximum)
        (multiple-value-bind (parsed failure)
            (parse-arguments table parameters arguments)
          (if failure
              (bad-argument-error (car failure) (cdr failure))
              (make-call :entry entry
                         :arguments parsed
                         :lines-p (request-lines-p request)))))))

(defun validate-request (request table)
  "The call REQUEST names in TABLE, or a request error."
  (let ((entry (find-entry table (request-command request))))
    (if (null entry)
        (unknown-command-error request)
        (validate-request-arguments request table entry))))

;;; Calls

(defstruct call
  "A validated call: the entry, the parsed arguments and whether it wants lines."
  entry arguments lines-p)

(defun resolve-argument (table parameter value)
  "VALUE resolved through PARAMETER's type; NIL resolve is identity."
  (let* ((type (find-type table (parameter-type parameter)))
         (resolve (and type (type-resolve type))))
    (if resolve (funcall resolve value) value)))

(defun resolve-arguments (table parameters values)
  "Each of VALUES resolved through the matching PARAMETERS type."
  (loop for parameter in parameters
        for value in values
        collect (resolve-argument table parameter value)))

(defun warning-texts (warnings)
  "The text of WARNINGS, which were collected in reverse signal order."
  (mapcar #'princ-to-string (reverse warnings)))

(defun perform-call (call table)
  "Perform CALL against TABLE: resolve every argument, collect warnings, and
apply the entry's function unless a refusal was collected. Errors are not
caught."
  (let ((*serving-table* table)
        (refusals '())
        (warnings '()))
    (handler-bind ((warning
                    (lambda (condition)
                      (if (typep condition 'refusal)
                          (push condition refusals)
                          (push condition warnings))
                      (muffle-warning condition))))
      (let* ((entry (call-entry call))
             (arguments (resolve-arguments table (entry-parameters entry)
                                           (call-arguments call))))
        (if refusals
            (list :refused (warning-texts refusals))
            (let ((value (apply (entry-function entry) arguments)))
              (if refusals
                  (list :refused (warning-texts refusals))
                  (list :done value (warning-texts warnings)))))))))

;;; Replies

(defun join-strings (strings separator)
  "STRINGS joined by SEPARATOR."
  (with-output-to-string (out)
    (loop for string in strings
          for separator-p = nil then t
          when separator-p do (write-char separator out)
          do (write-string string out))))

(defun json-object (&rest keys-and-values)
  "A jzon object built from KEYS-AND-VALUES in field order."
  (let ((object (make-hash-table :test 'equal)))
    (loop for (key value) on keys-and-values by #'cddr
          do (setf (gethash key object) value))
    object))

(defun add-warnings (object warnings)
  "OBJECT with WARNINGS in a \"warnings\" array when there are any."
  (when warnings
    (setf (gethash "warnings" object) (coerce warnings 'vector)))
  object)

(defun snake-case (symbol)
  "SYMBOL's name in snake case."
  (substitute #\_ #\- (string-downcase (symbol-name symbol))))

(defun field-value (item field)
  "The value of FIELD in ITEM, a plist keyed by keywords."
  (getf item (intern (symbol-name field) :keyword)))

(defun field-type (fields field)
  "The type of FIELD in FIELDS."
  (second (assoc field fields :test #'eq)))

(defun encode-plain-value (value)
  "VALUE as JSON: strings and integers as they are, T true, else false."
  (if (or (stringp value) (integerp value))
      value
      (eq value t)))

(defun encode-object (plist)
  "PLIST as an object with snake-case keys in order."
  (apply #'json-object
         (loop for (key value) on plist by #'cddr
               append (list (snake-case key) (encode-plain-value value)))))

(defun encode-field (type value)
  "VALUE encoded as field TYPE."
  (ecase type
    ((:id :string :integer) (or value 'null))
    (:boolean (not (null value)))
    ((:ids :strings) (coerce (or value '()) 'vector))
    (:objects (coerce (mapcar #'encode-object (or value '())) 'vector))
    (:attributes (encode-attributes value))))

(defun encode-item (fields item)
  "ITEM encoded as an object of FIELDS in field order."
  (apply #'json-object
         (loop for (name type) in fields
               append (list (snake-case name)
                            (encode-field type (field-value item name))))))

(defun control-character-p (character)
  "True when CHARACTER is a control character: below 32 or 127."
  (or (< (char-code character) 32)
      (= (char-code character) 127)))

(defun clean-line-text (text)
  "TEXT with every control character replaced by a space."
  (substitute-if #\Space #'control-character-p text))

(defun line-field (type value)
  "VALUE as a line field of TYPE, without control characters."
  (ecase type
    (:id (concatenate 'string "@" (clean-line-text (or value ""))))
    (:string (clean-line-text (or value "")))
    (:integer (if value (format nil "~D" value) ""))))

(defun item-line (fields line item)
  "ITEM's LINE fields as text joined by tabs."
  (join-strings
   (loop for field in line
         collect (line-field (field-type fields field)
                             (field-value item field)))
   #\Tab))

(defun query-items (call value)
  "VALUE encoded for CALL: item lines when it asks for lines, else objects."
  (let* ((entry (call-entry call))
         (fields (entry-fields entry))
         (encode (if (call-lines-p call)
                     (lambda (item) (item-line fields (entry-line entry) item))
                     (lambda (item) (encode-item fields item)))))
    (coerce (mapcar encode value) 'vector)))

(defun done-reply (call value warnings)
  "The successful reply for CALL: null for a command, items or lines for a
query."
  (let ((object
          (if (eq (entry-kind (call-entry call)) :command)
              (json-object "ok" 'null)
              (json-object "ok" (query-items call value)))))
    (add-warnings object warnings)))

(defun outcome-reply (call outcome)
  "The jzon-ready reply for CALL and OUTCOME."
  (ecase (first outcome)
    (:refused
     (json-object "err" "refused"
                  "message" (join-strings (second outcome) #\Newline)))
    (:done
     (done-reply call (second outcome) (third outcome)))))

(defun error-reply (name message)
  "The reply for error NAME with MESSAGE."
  (json-object "err" (string-downcase (string name))
               "message" message))

(defun request-error-reply (request-error)
  "The reply for REQUEST-ERROR."
  (error-reply (request-error-name request-error)
               (request-error-message request-error)))

(defun encode-reply (data)
  "DATA as a one-line JSON string."
  (com.inuoe.jzon:stringify data))

;;; Attributes

(defun encode-attributes (map)
  "MAP as a JSON object with its keys verbatim, so a key another tool chose
comes back unchanged."
  (apply #'json-object
         (loop for (key . value) in map
               append (list key (encode-attribute-value value)))))

(defun encode-attribute-value (value)
  "VALUE as JSON: a string, or an array of strings. The record holds no
deletion marker, so the else branch sees only a list of strings."
  (if (stringp value) value (coerce value 'vector)))

(defun attribute-key-p (key)
  "True when KEY is 1 to +MAX-ATTRIBUTE-KEY-LENGTH+ characters from
A-Za-z0-9._-/, the set a rule can match and a shell carries unquoted. ASCII
ranges, because ALPHANUMERICP admits every Unicode letter."
  (and (stringp key)
       (<= 1 (length key) +max-attribute-key-length+)
       (every (lambda (character)
                (or (char<= #\a character #\z)
                    (char<= #\A character #\Z)
                    (char<= #\0 character #\9)
                    (find character "._-/" :test #'char=)))
              key)))

(defun attribute-value-p (value)
  "True when VALUE is a string of 1 to +MAX-ATTRIBUTE-VALUE-LENGTH+ characters,
or an array of 1 to +MAX-ATTRIBUTE-ARRAY-LENGTH+ of them. Nothing else: a
number, a boolean or a nested array is refused, not coerced."
  (flet ((string-of-length-p (string)
           (and (stringp string)
                (<= 1 (length string) +max-attribute-value-length+))))
    (or (string-of-length-p value)
        (and (json-array-p value)
             (<= 1 (length value) +max-attribute-array-length+)
             (every #'string-of-length-p value)))))

(defun within-attribute-bounds-p (key-count object)
  "True when KEY-COUNT is at most +MAX-ATTRIBUTE-KEYS+ and OBJECT, a jzon
object, is at most +MAX-ATTRIBUTE-BYTES+ UTF-8 bytes of compact JSON:
punctuation and escaping count, and bytes, not Lisp characters."
  (and (<= key-count +max-attribute-keys+)
       (<= (length (sb-ext:string-to-octets (encode-reply object)
                                            :external-format :utf-8))
           +max-attribute-bytes+)))

(defun parse-attributes (value)
  "VALUE, a string of JSON text, as an attribute-payload; NIL when it is not
one: not a string, not JSON, not an object, a key or value outside the grammar,
or over the attribute bounds, measured as parsed and before a deletion
normalizes to an empty array. Never signals."
  (when (stringp value)
    (handler-case
        (let ((object (com.inuoe.jzon:parse value)))
          (when (and (hash-table-p object)
                     (within-attribute-bounds-p (hash-table-count object)
                                                object))
            (let ((pairs '())
                  (legal-p t))
              (loop for key being the hash-keys of object
                      using (hash-value attribute-value)
                    do (cond ((not (attribute-key-p key)) (setf legal-p nil))
                             ((eq attribute-value 'null) (push (cons key nil) pairs))
                             ((attribute-value-p attribute-value)
                              (push (cons key (if (json-array-p attribute-value)
                                                  (coerce attribute-value 'list)
                                                  attribute-value))
                                    pairs))
                             (t (setf legal-p nil))))
              (when legal-p (make-attribute-payload :map pairs)))))
      (com.inuoe.jzon:json-error () nil))))

(defun within-record-bounds-p (map)
  "True when MAP, a window's record, is within the attribute bounds."
  (within-attribute-bounds-p (length map) (encode-attributes map)))
