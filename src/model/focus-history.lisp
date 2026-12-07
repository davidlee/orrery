;;;; Focus history: the pure occurrence operations.
;;;;
;;;; A seat's focus history is one list of occurrences in most-recently-used
;;;; order: the first is the seat's focus. An occurrence is one window in one
;;;; cell, the cons `(cell . window)`; the cell is an opaque value here, and two
;;;; occurrences are the same when `equal` says so. Each operation returns a new
;;;; list and leaves its argument alone, so the WM thread reads a history with
;;;; no lock.
;;;; See design § Focus history (DEC-008, DEC-095).

(in-package #:orrery.model)

;;; Occurrences: a window in a cell

(defun occurrence (cell window)
  "The occurrence of WINDOW in CELL."
  (cons cell window))

(defun occurrence-cell (occurrence)
  "The cell of OCCURRENCE."
  (car occurrence))

(defun occurrence-window (occurrence)
  "The window of OCCURRENCE."
  (cdr occurrence))

(defun history-in (history cell)
  "The occurrences of CELL in HISTORY, in order."
  (remove-if-not (lambda (entry) (equal (occurrence-cell entry) cell)) history))

(defun history-windows (history cell)
  "The windows of the occurrences of CELL in HISTORY, in order."
  (mapcar #'occurrence-window (history-in history cell)))

(defun history-append (history occurrence)
  "HISTORY itself when it holds OCCURRENCE; otherwise a new list with
OCCURRENCE last. HISTORY itself is unchanged."
  (if (member occurrence history :test #'equal)
      history
      (append history (list occurrence))))

(defun history-drop (history predicate)
  "A new list without the occurrences PREDICATE accepts. HISTORY itself is
unchanged."
  (remove-if predicate history))

;;; Arrival order

(defun recent-first (windows history)
  "WINDOWS ordered by HISTORY, a list of windows, most recent first: those
HISTORY holds, in its order, then the rest in their own order."
  (append (remove-if-not (lambda (window) (member window windows :test #'eq))
                         history)
          (remove-if (lambda (window) (member window history :test #'eq))
                     windows)))
