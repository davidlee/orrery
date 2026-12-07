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
