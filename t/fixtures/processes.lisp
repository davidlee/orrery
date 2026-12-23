;;;; Processes without /proc: a parent lookup from a table, and what a
;;;; /proc/PID/stat text says of its process.

(in-package #:orrery/tests)

(defun parent-table (&rest entries)
  "A parent lookup, pid to parent pid, over ENTRIES, each a cons of the two.
NIL for a pid with no entry."
  (lambda (pid) (cdr (assoc pid entries))))

(defun stat-text-alive-p (text)
  "True when the /proc/PID/stat TEXT parses and is not a zombie's."
  (let ((state (first (stat-fields text))))
    (and state (string/= "Z" state))))
