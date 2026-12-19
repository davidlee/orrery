;;;; Shared drop helpers for the pure drop tests (SL-040 PHASE-02).

(in-package #:orrery/tests)

(defun floating-entries (&rest entries)
  "A floating list from (ITEM MARKS BOX) triples."
  (loop for (item marks box) in entries
        collect (child-with (first (floating-list-of (list (cons item marks))))
                            :box box)))
