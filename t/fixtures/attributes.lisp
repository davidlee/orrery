;;;; The attributes wire fixture (SL-015): its own table, so CONTROL-TABLE and
;;;; the listing it asserts exactly stay untouched. The attributes parameter
;;;; type is the parser under test; the probe command stores a payload's map
;;;; and the listing query reads it back. The payload-text builder and its
;;;; size measures serve every attributes test file.

(in-package #:orrery/tests)

;;; What a write leaves behind

(defvar *attribute-store* '()
  "The fixture's records: an alist of id string to attribute map. Set by
WITH-ATTRIBUTE-TABLE, never shared with a shipped WM.")

(defparameter *attribute-fixture-ids* '("12" "13")
  "The ids the fixture's listing serves, whether or not a write named them.")

(defun attribute-target-id (target)
  "TARGET, the command's string target, without the leading @ the wire uses."
  (if (and (plusp (length target)) (char= #\@ (char target 0)))
      (subseq target 1)
      target))

(defun attribute-items ()
  "One item per fixture id, with its record or NIL when it has none."
  (loop for id in *attribute-fixture-ids*
        collect (list :id id
                      :attributes (cdr (assoc id *attribute-store*
                                              :test #'equal)))))

(defun store-attributes (target payload)
  "Record PAYLOAD's map under TARGET's id; return NIL, as a write command does."
  (let ((id (attribute-target-id target)))
    (setf *attribute-store*
          (acons id (attribute-payload-map payload)
                 (remove id *attribute-store* :key #'car :test #'equal)))
    nil))

;;; Payload text, and its size measured without the predicate under test

(defun attribute-payload-text (pairs)
  "The JSON text of PAIRS, an alist of key to a value designator: a string, a
list of strings, or :NULL for the delete marker."
  (let ((object (make-hash-table :test 'equal)))
    (loop for (key . value) in pairs
          do (setf (gethash key object)
                   (cond ((eq value :null) 'null)
                         ((listp value) (coerce value 'vector))
                         (t value))))
    (com.inuoe.jzon:stringify object)))

(defun compact-json-octets (text)
  "TEXT parsed and reserialized compactly, as UTF-8 bytes: the size the bound
counts, measured without the predicate under test."
  (length (sb-ext:string-to-octets
           (com.inuoe.jzon:stringify (com.inuoe.jzon:parse text))
           :external-format :utf-8)))

(defun compact-json-characters (text)
  "TEXT parsed and reserialized compactly, as characters, to show where
characters and UTF-8 bytes disagree."
  (length (com.inuoe.jzon:stringify (com.inuoe.jzon:parse text))))

;;; A native patch of a measured size

(defun patch-octets (patch)
  "The compact UTF-8 size of PATCH, an alist whose NIL values are deletions
counted as JSON null, measured without the predicate under test."
  (compact-json-octets
   (attribute-payload-text
    (loop for (key . value) in patch
          collect (cons key (or value :null))))))

(defun attribute-pairs-of-octets (prefix count octets &optional fixed)
  "A fresh alist of FIXED, then COUNT keys named PREFIX and a two-digit number,
whose compact JSON is exactly OCTETS bytes. The values mix two-byte and
one-byte characters, so characters and bytes differ."
  (let* ((pairs (loop for n below count
                      collect (cons (format nil "~A~2,'0D" prefix n) "x")))
         (size (patch-octets (append fixed pairs))))
    (loop for pair in pairs
          do (loop while (and (< size octets)
                              (< (length (cdr pair)) +max-attribute-value-length+))
                   do (let ((wide-p (<= (+ size 2) octets)))
                        (incf size (if wide-p 2 1))
                        (setf (cdr pair)
                              (concatenate 'string (cdr pair)
                                           (string (if wide-p
                                                       (code-char #xE9)
                                                       #\a)))))))
    (assert (= octets (patch-octets (append fixed pairs))))
    (append fixed pairs)))

;;; The table

(defun attribute-table ()
  "The fixture's table: its own attributes type, a probe command that stores a
payload's map, and a listing query that serves the store."
  (table-add-entry
   (table-add-entry
    (table-add-type
     (table-add-type (make-table)
                     (make-parameter-type 'string #'parse-string-argument))
     (make-parameter-type 'attributes #'parse-attributes))
    (make-entry :name 'attr-set :kind :command
                :function #'store-attributes
                :parameters (list (make-parameter 'target 'string)
                                  (make-parameter 'attributes 'attributes))))
   (make-entry :name 'attr-listing :kind :query
               :function #'attribute-items
               :fields '((id :id) (attributes :attributes))
               :line '(id))))

(defmacro with-attribute-table (&body body)
  "Run BODY with the fixture's table published and an empty store, then restore
both (see WITH-SAVED-VALUES)."
  `(with-saved-values (*command-table* *attribute-store*)
     (setf *command-table* (attribute-table))
     (setf *attribute-store* '())
     ,@body))

(defun surrogate-string ()
  "A fresh one-character string holding a surrogate code point."
  (string (code-char #xD800)))

(defparameter *context-attributes*
  '(("role" . "work") ("tags" "x" "y"))
  "A context attribute record with a string and a list value.")
