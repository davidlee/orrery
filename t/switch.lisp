;;;; The pending switch (L1).

(in-package #:orrery/tests)

(def-suite* switch :in :unit)

(defun switch-at (history position)
  "A pending switch over HISTORY standing at POSITION, reached by stepping from
the start position 1."
  (let ((switch (start-switch history)))
    (if (zerop position)
        (switch-step switch :previous)
        (dotimes (i (1- position) switch)
          (setf switch (switch-step switch :next))))))

(test start-switch-by-length
  (is (null (start-switch '())) "no windows gave a switch")
  (is (null (start-switch '(:a))) "one window gave a switch")
  (is (eq :b (switch-candidate (start-switch '(:a :b)))))
  (is (eq :b (switch-candidate (start-switch '(:a :b :c))))
      "the candidate is the previous window, not the one after it"))

(test switch-step-wraps
  (let ((history '(:a :b :c)))
    (is (eq :c (switch-candidate (switch-step (start-switch history) :next)))
        ":next moves one place older")
    (is (eq :a (switch-candidate (switch-step (switch-at history 2) :next)))
        ":next from the last wraps to the first")
    (is (eq :a (switch-candidate (switch-step (start-switch history) :previous)))
        ":previous moves one place newer")
    (is (eq :c (switch-candidate (switch-step (switch-at history 0) :previous)))
        ":previous from the first wraps to the last")))

(test a-step-passes-over-a-candidate-the-predicate-refuses
  ;; (position direction refused candidate), over a b c d
  (loop for (position direction refused expected)
          in '((1 :next (:c) :d)
               (2 :previous (:b) :a)
               (2 :next (:d) :a)
               (1 :previous (:a) :d)
               (1 :next (:c :d) :a)
               (1 :previous (:a :d) :c)
               ;; no other is accepted: it stays, itself accepted or not
               (1 :next (:a :c :d) :b)
               (1 :previous (:a :c :d) :b)
               (1 :next (:a :b :c :d) :b)
               (1 :previous (:a :b :c :d) :b))
        do (is (eq expected
                   (switch-candidate
                    (switch-step (switch-at '(:a :b :c :d) position) direction
                                 (lambda (entry) (not (member entry refused))))))
               "~S from place ~D, refusing ~S" direction position refused)))

(test switch-forget-cases
  (let ((history '(:a :b :c :d)))
    (flet ((candidate-after-forgetting (position window)
             (let ((switch (switch-forget (switch-at history position) window)))
               (and switch (switch-candidate switch)))))
      (is (eq :c (candidate-after-forgetting 2 :a))
          "forgetting an earlier window moved the candidate")
      (is (eq :c (candidate-after-forgetting 2 :d))
          "forgetting a later window moved the candidate")
      (is (eq :d (candidate-after-forgetting 2 :c))
          "forgetting the candidate did not promote the next window")
      (is (eq :a (candidate-after-forgetting 3 :d))
          "forgetting the last candidate did not wrap")
      (is (eq :b (candidate-after-forgetting 0 :a))
          "forgetting the candidate at position 0 did not promote the next window"))
    (let ((switch (switch-at history 2)))
      (is (eq switch (switch-forget switch :z))
          "forgetting a window outside the snapshot changed the switch"))
    ;; down to one window, then none
    (let ((one (switch-forget (start-switch '(:a :b)) :a)))
      (is (eq :b (switch-candidate one)) "one window left is still a switch")
      (is (null (switch-forget one :b)) "an empty snapshot is NIL"))))

(test effective-history-nil-candidate
  (let ((history (list :a :b :c)))
    (is (eq history (effective-history history nil))
        "with no candidate the history was copied or changed")))

(test effective-history-raises-candidate
  (let ((history '(:a :b :c)))
    (is (equal '(:b :a :c) (effective-history history :b)))
    (is (equal '(:c :a :b) (effective-history history :c))
        "a candidate later in the history was not raised")))

(test effective-history-keeps-adopted-window-second
  (let ((live '(:n :a :b :c)))          ; :n was adopted during the switch
    (is (equal '(:b :n :a :c) (effective-history live :b))
        "the adopted window should stand second, after the candidate")))

(test effective-history-raises-a-candidate-absent-from-history
  (let ((live (list :a :c)))            ; :b pinned while it is the candidate
    (is (equal '(:b :a :c) (effective-history live :b))
        "a candidate absent from the history was not raised")))

(test switch-drop-keeps-the-candidate-and-empties-to-nil
  (let* ((history (list (occurrence 'x :a) (occurrence 'x :b) (occurrence 'y :c)))
         (switch (start-switch history))
         (dropped (switch-drop switch (lambda (o) (eq :c (occurrence-window o))))))
    (is (equal (occurrence 'x :b) (switch-candidate switch)))
    (is (equal (occurrence 'x :b) (switch-candidate dropped))
        "dropping another entry moved the candidate")
    (is (null (switch-drop dropped (constantly t)))
        "an emptied snapshot is NIL")))
