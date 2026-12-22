;;;; Attributes: the merge of a payload's map into a window's record (SL-015
;;;; design § The record on the window, § Verification). Pure: two alists in,
;;;; one alist out, no WM state.
;;;
;;;; A payload map is an alist of key to a string, a list of strings, or NIL
;;;; (the delete marker). A record is the same alist with no NIL cdr, sorted by
;;;; key. Both are compared with EQUAL.

(in-package #:orrery/tests)

(def-suite* attributes :in :unit)

(test a-payload-sets-new-keys-and-the-result-is-sorted-by-key
  ;; rejects: keeping the payload's order, the old map's order, or the old
  ;; record alone
  (let ((merged (merge-attributes '(("zeta" . "z"))
                                  '(("mu" . "m") ("alpha" . "a")))))
    (is (equal '(("alpha" . "a") ("mu" . "m") ("zeta" . "z")) merged)))
  (let ((one (merge-attributes nil '(("gamma" . "3") ("alpha" . "1")
                                     ("beta" . "2"))))
        (other (merge-attributes nil '(("beta" . "2") ("gamma" . "3")
                                       ("alpha" . "1")))))
    (is (equal '(("alpha" . "1") ("beta" . "2") ("gamma" . "3")) one))
    (is (equal one other) "two payload orders gave two records")))

(test a-payload-overwrites-a-value-and-the-record-stays-canonical
  ;; rejects: appending the new pair beside the old one, or leaving the old
  ;; value; an unsorted old record must come back sorted
  (let ((merged (merge-attributes '(("b" . "old") ("a" . "kept"))
                                  '(("b" . "new")))))
    (is (equal '(("a" . "kept") ("b" . "new")) merged))))

(test a-nil-value-deletes-that-key-and-leaves-the-rest
  ;; rejects: storing NIL as a value, deleting the key's neighbours, or
  ;; dropping the payload's other pairs
  (let ((merged (merge-attributes '(("a" . "1") ("b" . "2") ("c" . "3"))
                                  '(("b" . nil) ("d" . "4")))))
    (is (equal '(("a" . "1") ("c" . "3") ("d" . "4")) merged))))

(test an-empty-payload-returns-the-map-it-was-given
  ;; rejects: returning a copy, NIL, or a fresh empty map: the {} no-op must be
  ;; the very map it was given
  (let ((old (list (cons "role" "editor") (list "target" "1" "2"))))
    (is (eq old (merge-attributes old nil)))
    (is (eq old (merge-attributes old '())))
    (is (equal '(("role" . "editor") ("target" "1" "2")) old)))
  (is (eq nil (merge-attributes nil nil))))

(test applying-the-same-payload-twice-equals-applying-it-once
  ;; rejects: a merge that appends a pair it already holds, or that reorders on
  ;; the second application
  (let* ((payload '(("b" . "2") ("a" . "1")))
         (once (merge-attributes '(("c" . "3")) payload)))
    (is (equal once (merge-attributes once payload)))))

(test deleting-then-re-adding-a-key-yields-the-map-a-fresh-set-would
  ;; rejects: a delete that leaves a tombstone, and a re-add that keeps the
  ;; old position
  (let* ((start '(("a" . "1") ("b" . "2") ("c" . "3")))
         (deleted (merge-attributes start '(("b" . nil))))
         (readded (merge-attributes deleted '(("b" . "9"))))
         (fresh (merge-attributes nil '(("c" . "3") ("b" . "9") ("a" . "1")))))
    (is (equal '(("a" . "1") ("c" . "3")) deleted))
    (is (equal fresh readded))))

(test a-32-key-payload-beside-a-32-key-record-keeps-all-64-keys
  ;; rejects: a merge that bounds the record itself; only the funnel bounds it
  (let ((old (loop for n below 32
                   collect (cons (format nil "key-~2,'0D" n) "old")))
        (payload (loop for n below 32
                       collect (cons (format nil "new-~2,'0D" n) "new"))))
    (let ((merged (merge-attributes old payload)))
      (is (= 64 (length merged)))
      (is (equal merged (sort (copy-list merged) #'string< :key #'car)))
      (is (equal (make-list 32 :initial-element "new")
                 (mapcar #'cdr (last merged 32)))))))

(test the-merge-leaves-both-inputs-alone
  ;; rejects: a destructive sort or a destructive delete on either input
  (let* ((old (list (cons "b" "2") (cons "a" "1") (cons "c" "3")))
         (payload (list (cons "c" "9") (cons "a" nil) (cons "d" "4")))
         (old-before (copy-tree old))
         (payload-before (copy-tree payload)))
    (merge-attributes old payload)
    (is (equal old-before old))
    (is (equal payload-before payload))))

(test the-merged-keys-are-strings-never-interned-symbols
  ;; rejects: reading the keys as symbols, which would intern one per client
  ;; key and grow the image for the session
  (let ((merged (merge-attributes '(("a" . "1")) '(("b" . "2")))))
    (is (every #'stringp (mapcar #'car merged)))
    (is (notany #'symbolp (mapcar #'car merged)))))

;;; The checked merge: a native patch and a supplied record, validated and
;;; copied (SL-048 § Record grammar, preview and mutation)

(defun surrogate-string ()
  "A fresh one-character string holding a surrogate code point."
  (string (code-char #xD800)))

(defun circular-list (&rest items)
  "A fresh circular list of ITEMS."
  (let ((list (copy-list items)))
    (setf (cdr (last list)) list)
    list))

(defun problem-p (record patch)
  "True when merging PATCH into RECORD is refused with a string problem and no
merged record, without signalling."
  (multiple-value-bind (merged problem) (checked-merge-attributes record patch)
    (and (null merged) (stringp problem))))

(test checked-merge-validates-native-patches
  ;; rejects: an encoder condition, or a merge, on a malformed native patch; a
  ;; grammar looser than the wire's
  (multiple-value-bind (merged problem)
      (checked-merge-attributes '(("a" . "1") ("c" "x"))
                                (list (cons "b" "2") (cons "c" nil)
                                      (cons "d" (list "p" "q"))))
    (is (equal '(("a" . "1") ("b" . "2") ("d" "p" "q")) merged))
    (is (null problem)))
  (dolist (bad (list "text" 5 :key '(1 . 2)
                     (list* (cons "a" "1") "tail")
                     (circular-list (cons "a" "1"))
                     (list "a")
                     (list (cons "k" (circular-list "x")))
                     (list (cons "k" (list* "a" "b")))
                     (list (cons "" "1"))
                     (list (cons (make-string 65 :initial-element #\k) "1"))
                     (list (cons "bad key" "1"))
                     (list (cons 5 "1"))
                     (list (cons :a "1"))
                     (list (cons "k" ""))
                     (list (cons "k" (make-string 257 :initial-element #\v)))
                     (list (cons "k" (list "" "x")))
                     (list (cons "k" (loop repeat 17 collect "v")))
                     (list (cons "k" (list "a" 5)))
                     (list (cons "k" 5))
                     (list (cons "k" t))
                     (list (cons "k" #("a")))
                     (list (cons "a" "1") (cons "a" "2"))
                     (list (cons "a" nil) (cons "a" "2"))))
    (is (problem-p '(("z" . "1")) bad) "accepted ~S" bad))
  (is (null (nth-value 1 (checked-merge-attributes
                          nil (list (cons "k" (make-string 256 :initial-element #\v))
                                    (cons "l" (loop repeat 16 collect "v")))))))
  (dolist (bad-record (list "text"
                            (list (cons "a" "1") (cons "a" "2"))
                            (list (cons "a" nil))
                            (list (cons "bad key" "1"))
                            (list (cons "a" ""))
                            (list* (cons "a" "1") "tail")
                            (circular-list (cons "a" "1"))))
    (is (problem-p bad-record '(("b" . "2"))) "accepted record ~S" bad-record)))

(test checked-merge-rejects-non-scalar-strings
  ;; rejects: encoding or measuring a surrogate (an encoder condition), or
  ;; admitting one into a record
  (is (problem-p nil (list (cons "k" (surrogate-string)))))
  (is (problem-p nil (list (cons "k" (concatenate 'string "ab" (surrogate-string))))))
  (is (problem-p nil (list (cons "k" (list "ok" (surrogate-string))))))
  (is (problem-p (list (cons "a" (surrogate-string))) '(("b" . "2"))))
  (is (problem-p (list (cons "a" (list "ok" (surrogate-string)))) nil))
  (is (null (nth-value 1 (checked-merge-attributes
                          nil (list (cons "k" (string (code-char #x10FFFF)))
                                    (cons "l" (string (code-char #xE000)))))))))

(test checked-merge-checks-payload-and-record-bounds
  ;; rejects: bounding characters not bytes, leaving a deletion out of the
  ;; payload's count, an off-by-one at either limit, or letting two valid
  ;; inputs merge into an oversized record
  (flet ((keys (prefix count value)
           (loop for n below count
                 collect (cons (format nil "~A~2,'0D" prefix n) value))))
    (is (null (nth-value 1 (checked-merge-attributes nil (keys "k" 32 "v")))))
    (is (problem-p nil (keys "k" 33 "v")))
    (is (null (nth-value 1 (checked-merge-attributes nil (keys "k" 32 nil)))))
    (is (problem-p nil (keys "k" 33 nil)))
    (is (problem-p (keys "a" 20 "1") (keys "b" 20 "2"))
        "a 20-key record and a 20-key patch merged to 40 keys")
    (is (null (nth-value 1 (checked-merge-attributes
                            (keys "a" 20 "1") (append (keys "a" 20 nil)
                                                      (keys "b" 12 "2"))))))
    (is (null (nth-value 1 (checked-merge-attributes (keys "a" 20 "1")
                                                     (keys "b" 12 "2"))))))
  (let ((exact (attribute-pairs-of-octets "k" 32 8192))
        (over (attribute-pairs-of-octets "k" 32 8193)))
    (is (< (compact-json-characters (attribute-payload-text exact)) 8192)
        "the exact patch must differ in characters and bytes")
    (is (= 8192 (patch-octets exact)))
    (is (= 8193 (patch-octets over)))
    (is (null (nth-value 1 (checked-merge-attributes nil exact))))
    (is (problem-p nil over)))
  (let* ((deletions (list (cons "gone-a" nil) (cons "gone-b" nil)))
         (exact (attribute-pairs-of-octets "k" 16 8192 deletions))
         (over (attribute-pairs-of-octets "k" 16 8193 deletions)))
    (is (null (nth-value 1 (checked-merge-attributes nil exact)))
        "a deletion counts as JSON null in the payload")
    (is (problem-p nil over)))
  (let ((record (attribute-pairs-of-octets "a" 16 5000))
        (patch (attribute-pairs-of-octets "b" 16 5000)))
    (is (null (nth-value 1 (checked-merge-attributes record nil))))
    (is (null (nth-value 1 (checked-merge-attributes nil patch))))
    (is (problem-p record patch) "two 5000-byte halves merged past 8192")))

(test checked-merge-distinguishes-empty-record-from-refusal
  ;; rejects: reading a NIL merged record as a refusal, or a refusal that
  ;; returns a record or a non-string problem
  (is (equal '(nil nil) (multiple-value-list (checked-merge-attributes nil nil))))
  (is (equal '(nil nil)
             (multiple-value-list
              (checked-merge-attributes '(("a" . "1")) '(("a" . nil))))))
  (let ((values (multiple-value-list
                 (checked-merge-attributes nil '(("a" . ""))))))
    (is (null (first values)))
    (is (stringp (second values))))
  (let ((record (list (cons "b" "2") (cons "a" "1") (cons "c" (list "x" "y")))))
    (is (equal '(("a" . "1") ("b" . "2") ("c" "x" "y"))
               (checked-merge-attributes record nil)))
    (is (equal '(("a" . "1") ("b" . "9") ("c" "x" "y"))
               (checked-merge-attributes record '(("b" . "9")))))
    (is (equal '(("a" . "1") ("c" "x" "y"))
               (checked-merge-attributes record '(("b" . nil) ("z" . nil)))))))

(defun owned-parts (tree)
  "Every cons and string in TREE, to show two trees share no mutable part."
  (let ((parts '()))
    (labels ((walk (node)
               (typecase node
                 (cons (push node parts) (walk (car node)) (walk (cdr node)))
                 (string (push node parts)))))
      (walk tree))
    parts))

(test checked-merge-returns-owned-data
  ;; rejects: a result holding the caller's conses, key strings, value strings or
  ;; lists, so that a later mutation of either side reaches the other
  (flet ((record () (list (cons (copy-seq "b") (copy-seq "2"))
                          (cons (copy-seq "a") (list (copy-seq "x") (copy-seq "y")))
                          (cons (copy-seq "c") (copy-seq "3"))))
         (patch () (list (cons (copy-seq "c") nil)
                         (cons (copy-seq "d") (copy-seq "4"))
                         (cons (copy-seq "e") (list (copy-seq "p"))))))
    (let* ((record (record)) (patch (patch))
           (record-before (record)) (patch-before (patch))
           (result (checked-merge-attributes record patch)))
      (is (equal '(("a" "x" "y") ("b" . "2") ("d" . "4") ("e" "p")) result))
      (is (equal record-before record))
      (is (equal patch-before patch))
      (is (null (intersection (owned-parts result)
                              (append (owned-parts record) (owned-parts patch))
                              :test #'eq)))
      (setf (char (car (first result)) 0) #\Z
            (char (second (first result)) 0) #\Z
            (car (cdr (first result))) "other"
            (cdr (second result)) "changed")
      (is (equal record-before record))
      (is (equal patch-before patch)))
    (let* ((record (record)) (patch (patch))
           (result (checked-merge-attributes record patch))
           (result-before (copy-tree result)))
      (setf (char (car (first record)) 0) #\Z
            (char (cadr (second record)) 0) #\Z
            (char (cdr (second patch)) 0) #\Z)
      (setf (car (cdr (second record))) "other")
      (is (equal result-before result)))
    (let* ((record (record))
           (result (checked-merge-attributes record nil)))
      (is (equal (sort (copy-tree record) #'string< :key #'car) result))
      (is (null (intersection (owned-parts result) (owned-parts record)
                              :test #'eq))))))
