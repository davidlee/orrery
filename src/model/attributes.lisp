(in-package #:orrery.model)

;;;; A window's attribute record: its bounds, the grammar and parser of a
;;;; write's payload, the merge a write applies, and the record's JSON. See
;;;; SL-015 design § The record on the window. Pure, no WM state. Loads after
;;;; control.lisp, whose JSON helpers it uses.

(defconstant +max-attribute-key-length+ 64
  "The most characters in an attribute key.")

(defconstant +max-attribute-value-length+ 256
  "The most characters in an attribute string, alone or in an array.")

(defconstant +max-attribute-array-length+ 16
  "The most strings in an attribute array.")

(defconstant +max-attribute-keys+ 32
  "The most keys in a payload or in a window's record.")

(defconstant +max-attribute-bytes+ 8192
  "The most UTF-8 bytes of compact JSON in a payload or in a window's record.")

(defstruct attribute-payload
  "The parsed attributes of one write: MAP, an alist of key string to a string,
a list of strings, or NIL for a key the write deletes."
  (map nil))

(defun merge-attributes (old map)
  "OLD, a window's record, merged with MAP, the write's map: a key MAP names
takes its value, a key MAP deletes is removed, and the result is a new alist
sorted by key. MAP naming no key returns OLD itself. Neither argument is
modified, and keys stay strings."
  (if (null map)
      old
      (let ((merged (copy-list old)))
        (loop for (key . value) in map
              do (setf merged (remove key merged :key #'car :test #'equal))
              when value
                do (push (cons key value) merged))
        (sort merged #'string< :key #'car))))

;;; The grammar, the bounds and the wire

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

(defun attribute-string-p (string)
  "True when STRING is an attribute string: 1 to
+MAX-ATTRIBUTE-VALUE-LENGTH+ characters."
  (and (stringp string)
       (<= 1 (length string) +max-attribute-value-length+)))

(defun attribute-string-list-p (strings)
  "True when STRINGS is a sequence of 1 to +MAX-ATTRIBUTE-ARRAY-LENGTH+
attribute strings."
  (and (<= 1 (length strings) +max-attribute-array-length+)
       (every #'attribute-string-p strings)))

(defun attribute-value-p (value)
  "True when VALUE is a string of 1 to +MAX-ATTRIBUTE-VALUE-LENGTH+ characters,
or an array of 1 to +MAX-ATTRIBUTE-ARRAY-LENGTH+ of them. Nothing else: a
number, a boolean or a nested array is refused, not coerced."
  (or (attribute-string-p value)
      (and (json-array-p value)
           (attribute-string-list-p value))))

(defun attribute-record-value-p (value)
  "True when VALUE is what a window's record holds for one key: an attribute
string, or a non-empty list of them within the array bound."
  (or (attribute-string-p value)
      (and (alexandria:proper-list-p value)
           (attribute-string-list-p value))))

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

(defun attribute-record-p (record)
  "True when RECORD is a window's attribute record as the window holds it: an
alist whose keys pass ATTRIBUTE-KEY-P and are distinct, whose values are
strings or non-empty lists of strings within the length bounds, and which
passes WITHIN-RECORD-BOUNDS-P. The empty record a window starts with passes."
  (and (alexandria:proper-list-p record)
       (every (lambda (entry)
                (and (consp entry)
                     (attribute-key-p (car entry))
                     (attribute-record-value-p (cdr entry))))
              record)
       (= (length record)
          (length (remove-duplicates record :key #'car :test #'equal)))
       (within-record-bounds-p record)))
