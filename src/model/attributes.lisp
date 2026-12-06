(in-package #:orrery.model)

;;;; A window's attribute record and the merge a write applies to it. See
;;;; SL-015 design § The record on the window. Pure: two alists in, one alist
;;;; out, no WM state.

(defstruct attribute-payload
  "The parsed attributes of one write: MAP, an alist of key string to a string,
a list of strings, or NIL for a key the write deletes."
  (map nil))

(defun merge-attributes (old payload)
  "OLD, a window's record, merged with PAYLOAD's map: a key PAYLOAD names takes
its value, a key PAYLOAD deletes is removed, and the result is a new alist
sorted by key. PAYLOAD naming no key returns OLD itself. Neither argument is
modified, and keys stay strings."
  (if (null payload)
      old
      (let ((merged (copy-list old)))
        (loop for (key . value) in payload
              do (setf merged (remove key merged :key #'car :test #'equal))
              when value
                do (push (cons key value) merged))
        (sort merged #'string< :key #'car))))
