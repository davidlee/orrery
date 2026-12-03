;;;; Focus history: the pure MRU list operations (L1) and the seat accessors
;;;; that read them (L2). See design § Focus.

(in-package #:orrery/tests)

(def-suite* focus-history :in :unit)

(test raise-moves-to-front
  ;; raising a window already in the list moves it to the front, once
  (let ((history '(a b c)))
    (is (equal '(c a b) (history-raise history 'c)))
    (is (equal '(b a c) (history-raise history 'b)))
    ;; no duplicates: raising the head changes nothing
    (is (equal '(a b c) (history-raise history 'a)))
    ;; pure: the argument is unchanged (L1)
    (is (equal '(a b c) history))
    (is (= 3 (length history))))
  ;; a one-entry history raised on itself is unchanged
  (is (equal '(a) (history-raise '(a) 'a))))

(test raise-new-window
  ;; a window not in the list is pushed onto the front
  (let ((history '(a b)))
    (is (equal '(n a b) (history-raise history 'n)))
    (is (= 3 (length (history-raise history 'n))))
    ;; pure: the argument is unchanged (L1)
    (is (equal '(a b) history))
    (is (= 2 (length history))))
  ;; raising onto the empty history works
  (is (equal '(n) (history-raise '() 'n)))
  (is (= 1 (length (history-raise '() 'n)))))

(test remove-drops-window
  (let ((history '(a b c)))
    (is (equal '(a c) (history-remove history 'b)))
    ;; the head too
    (is (equal '(b c) (history-remove history 'a)))
    (is (equal '(a b) (history-remove history 'c)))
    ;; pure: the argument is unchanged (L1)
    (is (equal '(a b c) history))
    (is (= 3 (length history))))
  ;; an absent window leaves an equal list, with no duplicates left behind
  (is (equal '(a b c) (history-remove '(a b c) 'z)))
  (is (= 3 (length (history-remove '(a b c) 'z))))
  ;; removing the only entry empties the history
  (is (null (history-remove '(a) 'a)))
  (is (null (history-remove '() 'a))))

(test previous-is-second
  (let ((seat (make-seat :proxy)))
    ;; a fresh seat has no focus and no previous window
    (is (null (seat-focus seat)))
    (is (null (previous-window seat)))
    ;; the first focused window is the focus; there is no previous yet
    (focus-window seat 'w1)
    (is (eq 'w1 (seat-focus seat)))
    (is (null (previous-window seat)))
    ;; the second focused window becomes the focus; the first is previous
    (focus-window seat 'w2)
    (is (eq 'w2 (seat-focus seat)))
    (is (eq 'w1 (previous-window seat)))
    ;; focus is MRU, not arrival order: raising w1 swaps the two
    (focus-window seat 'w1)
    (is (eq 'w1 (seat-focus seat)))
    (is (eq 'w2 (previous-window seat)))))
