(in-package #:orrery.model)

;;;; A window's attribute record and the merge a write applies to it. See
;;;; SL-015 design § The record on the window. Pure: two alists in, one alist
;;;; out, no WM state.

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
