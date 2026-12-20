;;;; Focus history: the pure occurrence operations (L1) and the seat accessors
;;;; that read them (L2). See design § Focus.

(in-package #:orrery/tests)

(def-suite* focus-history :in :unit)

(test previous-is-second
  (let ((seat (make-seat :proxy))
        (cell *bare-cell*))
    ;; a fresh seat has no focus and no previous window
    (is (null (seat-focus seat cell)))
    (is (null (previous-window seat cell)))
    ;; the first focused window is the focus; there is no previous yet
    (setf (seat-focus seat cell) 'w1)
    (is (eq 'w1 (seat-focus seat cell)))
    (is (null (previous-window seat cell)))
    ;; the second focused window becomes the focus; the first is previous
    (setf (seat-focus seat cell) 'w2)
    (is (eq 'w2 (seat-focus seat cell)))
    (is (eq 'w1 (previous-window seat cell)))
    ;; focus is MRU, not arrival order: raising w1 swaps the two
    (setf (seat-focus seat cell) 'w1)
    (is (eq 'w1 (seat-focus seat cell)))
    (is (eq 'w2 (previous-window seat cell)))))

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

;;; The recent tile: the tile a new window enters beside.

(test recent-tile-answers-the-first-history-window-in-the-tree
  (let ((tree (tree-of '(share-h () a b c))))
    (is (eq 'b (recent-tile '(b c a) tree)))
    (is (eq 'c (recent-tile '(c a) tree)))))

(test recent-tile-skips-a-float-ahead-of-the-tile
  (let ((tree (tree-of '(share-h () a b))))
    (is (eq 'a (recent-tile '(float-1 float-2 a b) tree))
        "a window the tree does not hold, a float, was the most recent")))

(test recent-tile-is-nil-for-a-history-with-no-tile-and-for-an-empty-one
  (let ((tree (tree-of '(share-h () a b))))
    (is (null (recent-tile '(float-1 float-2) tree)))
    (is (null (recent-tile '() tree)))))

;;; recent-first: the arrival order of windows

(test recent-first-puts-the-windows-the-history-holds-first-in-its-order
  (is (equal '(c a b d) (recent-first '(a b c d) '(c a)))))

(test recent-first-leaves-out-history-windows-that-are-not-given
  (is (equal '(b a c) (recent-first '(a b c) '(z b y a)))))

(test recent-first-orders-occurrences-by-cell-and-window
  (is (equal '((2 . a) (1 . b) (1 . a))
             (recent-first (list (cons 1 'a) (cons 1 'b) (cons 2 'a))
                           (list (cons 2 'a) (cons 2 'b) (cons 1 'b))))))

(test recent-first-with-an-empty-history-keeps-the-given-order
  (is (equal '(a b c) (recent-first '(a b c) '()))))
