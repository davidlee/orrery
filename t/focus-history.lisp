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

;;; Occurrences: a window in a cell

(defun occurrences (&rest pairs)
  "Occurrences from PAIRS, each (cell window)."
  (loop for (cell window) in pairs collect (occurrence cell window)))

(defun windows-of-occurrences (history)
  "The (cell window) pairs of HISTORY, in order."
  (mapcar (lambda (o) (list (occurrence-cell o) (occurrence-window o))) history))

(test raising-an-occurrence-leaves-other-cells-in-order
  (let* ((history (occurrences '(x a) '(y b) '(x c) '(y d)))
         (raised (mru-raise history (occurrence 'x 'c))))
    (is (equal '(c a) (history-windows raised 'x)))
    (is (equal (history-windows history 'y) (history-windows raised 'y)))
    (is (equal '(b d) (history-windows raised 'y)))))

(test history-windows-ignores-other-cells
  (let ((history (occurrences '(x a) '(y b) '(x c))))
    (is (equal '(a c) (history-windows history 'x)))
    (is (equal '(b) (history-windows history 'y)))
    (is (null (history-windows history 'z)))))

(test history-in-gives-a-cells-occurrences-in-order
  (let ((history (occurrences '(x a) '(y b) '(x c))))
    (is (equal '((x a) (x c)) (windows-of-occurrences (history-in history 'x))))
    (is (null (history-in history 'z)))))

(test history-append-leaves-a-present-occurrence-where-it-is
  (let ((history (occurrences '(x a) '(y b))))
    (is (eq history (history-append history (occurrence 'x 'a))))
    (is (eq history (history-append history (occurrence 'y 'b))))))

(test history-append-adds-an-absent-occurrence-last
  (let* ((history (occurrences '(x a) '(y b)))
         (appended (history-append history (occurrence 'y 'a))))
    (is (equal '((x a) (y b) (y a)) (windows-of-occurrences appended)))
    (is (= 2 (length history)) "the argument changed")))

(test history-drop-removes-by-window-by-cell-and-by-occurrence
  (let ((history (occurrences '(x a) '(y a) '(x b))))
    (is (equal '((x b))
               (windows-of-occurrences
                (history-drop history (lambda (o) (eq 'a (occurrence-window o)))))))
    (is (equal '((y a))
               (windows-of-occurrences
                (history-drop history (lambda (o) (eq 'x (occurrence-cell o)))))))
    (let ((victim (occurrence 'y 'a)))
      (is (equal '((x a) (x b))
                 (windows-of-occurrences
                  (history-drop history (lambda (o) (equal o victim)))))))))
