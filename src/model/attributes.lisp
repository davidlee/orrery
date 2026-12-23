(in-package #:orrery.model)

;;;; A window's attribute record: its bounds, the grammar and parser of a
;;;; write's payload, the merge a write applies, the checked merge of a native
;;;; patch, and the record's JSON. See SL-015 design § The record on the window
;;;; and SL-048 design § Record grammar, preview and mutation. Pure, no WM
;;;; state. Loads after control.lisp, whose JSON helpers it uses.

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
  "VALUE as JSON: a string, an array of strings, or null for the deletion
marker a patch holds and a record does not."
  (cond ((null value) 'null)
        ((stringp value) value)
        (t (coerce value 'vector))))

(defun attribute-key-char-p (character)
  "True when CHARACTER is one of A-Za-z0-9._-/. ASCII ranges, because
ALPHANUMERICP admits every Unicode letter."
  (or (char<= #\a character #\z)
      (char<= #\A character #\Z)
      (char<= #\0 character #\9)
      (find character "._-/" :test #'char=)))

(defun attribute-key-p (key)
  "True when KEY is 1 to +MAX-ATTRIBUTE-KEY-LENGTH+ ATTRIBUTE-KEY-CHAR-P
characters, the set a rule can match and a shell carries unquoted."
  (and (stringp key)
       (<= 1 (length key) +max-attribute-key-length+)
       (every #'attribute-key-char-p key)))

(defun attribute-string-p (string)
  "True when STRING is an attribute string: 1 to +MAX-ATTRIBUTE-VALUE-LENGTH+
Unicode scalar values. SBCL can hold a surrogate code point that no encoder
accepts, so it is refused here, before any encoding."
  (and (stringp string)
       (<= 1 (length string) +max-attribute-value-length+)
       (notany (lambda (character) (<= #xD800 (char-code character) #xDFFF))
               string)))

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

(defun attribute-patch-value-p (value)
  "True when VALUE is what a native patch holds for one key: NIL, which
deletes the key, or what a record holds."
  (or (null value) (attribute-record-value-p value)))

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
  "True when MAP, a window's record or a native patch, is within the attribute
bounds. A deletion counts as the JSON null it is on the wire."
  (within-attribute-bounds-p (length map) (encode-attributes map)))

(defun attribute-alist-p (alist value-p)
  "True when ALIST is a proper list of conses whose keys pass ATTRIBUTE-KEY-P
and are distinct, and whose values pass VALUE-P. Checks the list's shape before
it iterates, and judges every key and value before anything is encoded."
  (and (alexandria:proper-list-p alist)
       (every (lambda (entry)
                (and (consp entry)
                     (attribute-key-p (car entry))
                     (funcall value-p (cdr entry))))
              alist)
       (= (length alist)
          (length (remove-duplicates alist :key #'car :test #'equal)))))

(defun attribute-record-p (record)
  "True when RECORD is a window's attribute record as the window holds it: an
alist whose keys pass ATTRIBUTE-KEY-P and are distinct, whose values are
strings or non-empty lists of strings within the length bounds, and which
passes WITHIN-RECORD-BOUNDS-P. The empty record a window starts with passes."
  (and (attribute-alist-p record #'attribute-record-value-p)
       (within-record-bounds-p record)))

(defun copy-attribute-record (record)
  "A copy of RECORD, sorted by key, sharing no cons, key string, value string
or value list with it."
  (sort (loop for (key . value) in record
              collect (cons (copy-seq key)
                            (if (stringp value)
                                (copy-seq value)
                                (mapcar #'copy-seq value))))
        #'string< :key #'car))

(defun bounds-problem (subject)
  "The problem of SUBJECT over the attribute bounds."
  (format nil "~A exceed ~D keys or ~D UTF-8 bytes"
          subject +max-attribute-keys+ +max-attribute-bytes+))

(defun checked-merge-attributes (record patch)
  "RECORD, a window's attribute record, merged with PATCH, a native alist of
key to a string, a list of strings, or NIL to delete the key. Returns
\(values MERGED NIL) when accepted, MERGED being a new sorted record that is
NIL when the last key was deleted, and (values NIL PROBLEM), PROBLEM a string,
when RECORD is not a record, PATCH is outside the grammar or either bound, or
the merged record is over a bound. Pure; never signals; modifies neither
argument; MERGED shares no data with either."
  (cond ((not (attribute-record-p record))
         (values nil "the stored attribute record is not a valid record"))
        ((not (attribute-alist-p patch #'attribute-patch-value-p))
         (values nil "attributes must be an alist of valid keys to strings, lists of strings or NIL"))
        ((not (within-record-bounds-p patch))
         (values nil (bounds-problem "the attributes")))
        (t (let ((merged (merge-attributes record patch)))
             (if (within-record-bounds-p merged)
                 (values (copy-attribute-record merged) nil)
                 (values nil (bounds-problem "the merged attributes")))))))

;;; The designator of a window by attribute, and the match it asks for

(defparameter *attribute-operators* '(("=" . string=))
  "The operators an attribute designator may use, longest first when more are
added, and the test each names.")

(defun parse-attribute-designator (text)
  "TEXT as (:attribute KEY OP VALUE) when it is KEY OP VALUE (design § A window
designator by attribute), else NIL."
  (let* ((end (or (position-if-not #'attribute-key-char-p text) (length text)))
         (key (subseq text 0 end))
         (rest (subseq text end))
         (operator (find-if (lambda (operator)
                              (uiop:string-prefix-p operator rest))
                            (mapcar #'car *attribute-operators*))))
    (when operator
      (let ((value (subseq rest (length operator))))
        (when (and (attribute-key-p key) (attribute-string-p value))
          (list :attribute key operator value))))))

(defun attribute-matches-p (record key value &key (test #'string=))
  "True when RECORD, a window's attribute record, has KEY and its value
passes (funcall TEST VALUE stored) for the stored string, or for one of the
stored strings when it is an array."
  (let ((stored (cdr (assoc key record :test #'string=))))
    (some (lambda (string) (funcall test value string))
          (alexandria:ensure-list stored))))
