;;;; Named trees: the one catalogue of test trees, used by every test file.
;;;; See design § Verification → Named trees.

(in-package #:orrery/tests)

(defparameter *named-trees*
  '(:flat-row (share-h () a b c)
    :column-in-row (share-h () a ((share-v () (b 2) c) 3) d)
    :row-in-row (share-h () a (share-h () b c) d)
    :tabs-in-row (share-h () a (overlay () b c) d)
    :three-deep (share-h () a (share-v () b (share-h () c d)))
    :master-stack (master-stack () m s1 s2 s3)
    :centred (share-h () (share-v () l1 l2) m (share-v () r1 r2 r3)))
  "The catalogue: a plist from a keyword to a tree literal.")

(defun named-form (name)
  "The tree literal called NAME in *NAMED-TREES*; an error for an unknown NAME."
  (or (getf *named-trees* name)
      (error "No named tree ~S; known: ~S" name
             (loop for key in *named-trees* by #'cddr collect key))))

(defun named-tree (name)
  "A fresh tree built from the literal called NAME."
  (tree-of (named-form name)))

;;; Rows for a run of siblings

(defparameter *row* '(share-h () (a 1) (b 2) (c 3) (d 4))
  "Four children of a row, the middle two weighted apart: a run of them weighs
5 of the row's 10.")

(defparameter *unwrapping-row* '(share-h () (share-v () a b) (share-v () c d) e)
  "Two containers side by side in a row: a run over both, or over one and e.")
