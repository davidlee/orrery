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

(defparameter +subscribe-name+ "subscribe"
  "The wire name reserved for a subscription.")

(defun wire-name (symbol)
  "SYMBOL's name in lower case, as it appears on the wire."
  (string-downcase (symbol-name symbol)))

(defun table-add-entry (table entry)
  "TABLE with ENTRY added. Signal an error when its wire name is reserved or
taken by a different symbol or kind."
  (let* ((name (entry-name entry))
         (wire (wire-name name))
         (old (find-entry table wire)))
    (when (equal wire +subscribe-name+)
      (error "Cannot add ~A ~A: ~S is a reserved wire name."
             (entry-kind entry) name +subscribe-name+))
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

;; in attributes.lisp, which loads after this file
(declaim (ftype function parse-attribute-designator))

(defun parse-process-designator (text)
  "TEXT as (:process PID) when it is process=PID, PID a positive integer in
ASCII digits (IMP-244), else NIL."
  (let ((digits (and (uiop:string-prefix-p "process=" text)
                     (subseq text (length "process=")))))
    (when (and digits (ascii-digits-p digits) (plusp (parse-integer digits)))
      (list :process (parse-integer digits)))))

(defun parse-window-designator (value)
  "VALUE as a window designator: (:id ID) for @ID, (:process PID) for
process=PID, (:attribute KEY OP VALUE) for any other KEY=VALUE, or NIL. A
picker line designates by its last tab-separated field."
  (when (stringp value)
    (let ((text (text-after-last #\Tab value)))
      (or (parse-id-designator text)
          (parse-process-designator text)
          (parse-attribute-designator text)))))

(defun parse-string-argument (value)
  "VALUE when it is a string, whole and unchanged; otherwise NIL."
  (and (stringp value) value))

(defparameter *tier-names* '(:floats :pinned :pad)
  "The names of the display's tiers that can be hidden, bottom to top. The tiles
have none: they cannot be hidden.")

(defparameter *pad-modes* '(:skip :show)
  "What a command that raises windows does with one only a hidden pad holds: pass
over it, or show the pad.")

(defparameter *minimise-scopes* '(:others :all)
  "What a command that minimises a layer takes of it: every window but the focused
one, or every window.")

(defparameter *output-directions* '(:next :previous :left :right :up :down)
  "The designators of a display that are not a connector's name: a step round the
displays, or a side.")

(defun find-by-wire-name (value names)
  "The member of NAMES whose wire name is VALUE, or NIL."
  (find value names :key #'wire-name :test #'equal))

(defun parse-tier-name (value)
  "The member of *TIER-NAMES* whose wire name is VALUE, or NIL."
  (find-by-wire-name value *tier-names*))

(defun parse-pad-mode (value)
  "The member of *PAD-MODES* whose wire name is VALUE, or NIL."
  (find-by-wire-name value *pad-modes*))

(defun parse-minimise-scope (value)
  "The member of *MINIMISE-SCOPES* whose wire name is VALUE, or NIL."
  (find-by-wire-name value *minimise-scopes*))

(defun parse-output-designator (value)
  "VALUE, a string, as an output designator: the member of *OUTPUT-DIRECTIONS* whose wire
name it is, else a connector's name; NIL for an empty one and for no string. A picker line
designates by its last tab-separated field."
  (when (stringp value)
    (let ((text (text-after-last #\Tab value)))
      (or (find-by-wire-name text *output-directions*)
          (and (plusp (length text)) text)))))

;;; Actors (IMP-247)

(defparameter *actors* '(:user :agent :application :system)
  "Who can be the actor of a change, the one that wins first: a publication has
one actor, and the user's act outranks any it shares a manage sequence with.")

(defun winning-actor (noted)
  "The actor of a publication in whose manage sequence the actors NOTED acted:
the first of *ACTORS* among them. What no actor claimed is the system's."
  (or (find-if (lambda (actor) (member actor noted)) *actors*)
      :system))

;;; Requests

(defstruct request
  "A request read from the wire: command, arguments, whether it wants lines, and
the actor it declares itself to be."
  command arguments lines-p actor)

(defstruct subscription
  "A request for the event stream: the wanted EVENTS, their names as the client
sent them, or NIL for every event."
  events)

(defstruct request-error
  "A request that cannot be served: NAME and a human-readable MESSAGE."
  name message)

(defun malformed-request (message)
  "A :MALFORMED request error with MESSAGE."
  (make-request-error :name :malformed :message message))

(defun json-array-p (value)
  "True when VALUE is a JSON array."
  (and (vectorp value) (not (stringp value))))

(defun request-keys-p (object keys)
  "True when every key of OBJECT is one of KEYS."
  (loop for key being the hash-keys of object
        always (member key keys :test #'equal)))

(defun valid-arguments-p (arguments)
  "True when ARGUMENTS is a JSON array of strings and integers."
  (and (json-array-p arguments)
       (every (lambda (argument)
                (or (stringp argument) (integerp argument)))
              arguments)))

(defun parse-subscription-object (object)
  "OBJECT, whose command is subscribe, as a subscription, or a :MALFORMED
request error."
  (unless (request-keys-p object '("cmd" "events"))
    (return-from parse-subscription-object
      (malformed-request "not a request object")))
  (multiple-value-bind (events present) (gethash "events" object)
    (when (and present
               (not (and (json-array-p events)
                         (plusp (length events))
                         (every #'stringp events))))
      (return-from parse-subscription-object
        (malformed-request "events are not a non-empty array of strings")))
    (make-subscription :events (and present (coerce events 'list)))))

(defun parse-command-object (object command)
  "OBJECT, whose command string is COMMAND, as a request, or a :MALFORMED
request error."
  (unless (request-keys-p object '("cmd" "args" "lines" "actor"))
    (return-from parse-command-object
      (malformed-request "not a request object")))
  (multiple-value-bind (arguments arguments-p) (gethash "args" object)
    (when (and arguments-p (not (valid-arguments-p arguments)))
      (return-from parse-command-object
        (malformed-request "arguments are not strings and integers")))
    (multiple-value-bind (lines lines-p) (gethash "lines" object)
      (when (and lines-p (not (or (eq lines t) (null lines))))
        (return-from parse-command-object
          (malformed-request "lines is not true or false")))
      ;; A caller that declares nothing is taken for the user: a bound key's
      ;; script and a picker arrive here too, and are the user's act.
      (multiple-value-bind (declared declared-p) (gethash "actor" object)
        (let ((actor (if declared-p
                         (and (stringp declared)
                              (find-by-wire-name declared *actors*))
                         :user)))
          (unless actor
            (return-from parse-command-object
              (malformed-request
               (format nil "actor is not one of ~{~(~A~)~^, ~}" *actors*))))
          (make-request :command command
                        :arguments (if arguments-p
                                       (coerce arguments 'list)
                                       '())
                        :lines-p (eq lines t)
                        :actor actor))))))

(defun parse-request-object (object)
  "OBJECT as a request, a subscription, or a :MALFORMED request error."
  (unless (hash-table-p object)
    (return-from parse-request-object (malformed-request "not a request object")))
  (let ((command (gethash "cmd" object)))
    (unless (stringp command)
      (return-from parse-request-object (malformed-request "no command string")))
    (if (equal command +subscribe-name+)
        (parse-subscription-object object)
        (parse-command-object object command))))

(defun parse-request (line)
  "LINE as a request, a subscription, or a :MALFORMED request error."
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

(defun encode-object (plist &optional (encode-value #'encode-plain-value))
  "PLIST as an object with snake-case keys in order, each value through
ENCODE-VALUE."
  (apply #'json-object
         (loop for (key value) on plist by #'cddr
               append (list (snake-case key) (funcall encode-value value)))))

(defun encode-param-value (value)
  "VALUE, a stored rule param, as JSON: an integer as an integer, any other
rational or float as a double, a string as it is, T true, another symbol as
its wire name, NIL the empty array, and a proper list an array of encoded
values."
  (cond ((integerp value) value)
        ((or (rationalp value) (floatp value))
         (coerce value 'double-float))
        ((stringp value) value)
        ((eq value t) t)
        ((null value) #())
        ((symbolp value) (wire-name value))
        ((consp value) (map 'vector #'encode-param-value value))
        (t (error "Cannot encode param value ~S." value))))

(defun encode-field (type value &optional time-text)
  "VALUE encoded as field TYPE. TIME-TEXT is a function from an instant to its
text, which only a :TIME field needs. (:ITEM . FIELDS) is one item, or null, and
(:ITEMS . FIELDS) an array of them."
  (if (consp type)
      (destructuring-bind (shape . fields) type
        (flet ((encode (item) (encode-item fields item time-text)))
          (ecase shape
            (:item (if value (encode value) 'null))
            (:items (map 'vector #'encode value)))))
      (ecase type
        ((:id :string :integer) (or value 'null))
        (:number (if value (coerce value 'double-float) 'null))
        (:time (if value (funcall time-text value) 'null))
        (:symbol (if value (wire-name value) 'null))
        (:boolean (not (null value)))
        ((:ids :strings) (coerce (or value '()) 'vector))
        (:objects (coerce (mapcar #'encode-object (or value '())) 'vector))
        (:params (if value (encode-object value #'encode-param-value) 'null))
        (:attributes (encode-attributes value)))))

(defun encode-item (fields item &optional time-text)
  "ITEM encoded as an object of FIELDS in field order. TIME-TEXT is as in
ENCODE-FIELD."
  (apply #'json-object
         (loop for (name type) in fields
               append (list (snake-case name)
                            (encode-field type (field-value item name)
                                          time-text)))))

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
    (:strings (clean-line-text (join-strings value #\Space)))
    (:symbol (if value (clean-line-text (wire-name value)) ""))
    (:boolean (if value "true" "false"))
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
