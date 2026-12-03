;;;; Focus history: the pure MRU list operations.
;;;;
;;;; A seat's focus history is a list of windows in most-recently-used order:
;;;; the first is the seat's focus. Each operation returns a new list and
;;;; leaves its argument alone, so the WM thread reads a history with no lock.
;;;; See design § Focus (DEC-008).

(in-package #:orrery.model)

(defun history-raise (history window)
  "HISTORY with WINDOW first: the most recently used window.

WINDOW appears once, whether it was in HISTORY already or not. HISTORY itself
is unchanged."
  (cons window (remove window history :test #'eq)))

(defun history-remove (history window)
  "HISTORY without WINDOW. HISTORY itself is unchanged."
  (remove window history :test #'eq))
