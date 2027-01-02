;;;; Processes without /proc: a parent lookup from a table, and what a
;;;; /proc/PID/stat text or a session's own report says of its process.

(in-package #:orrery/tests)

(defun parent-table (&rest entries)
  "A parent lookup, pid to parent pid, over ENTRIES, each a cons of the two.
NIL for a pid with no entry."
  (lambda (pid) (cdr (assoc pid entries))))

(defun stat-text-alive-p (text)
  "True when the /proc/PID/stat TEXT parses and is not a zombie's."
  (let ((state (first (stat-fields text))))
    (and state (string/= "Z" state))))

(defun reported-pid-and-display (text)
  "The pid and display name, as (pid display), that a fixture's init file reports in
TEXT, a line each; NIL when TEXT, NIL for no file yet, does not hold both."
  (unless (uiop:emptyp text)            ; of "", split-string makes no line
    (let* ((lines (uiop:split-string text :separator '(#\Newline)))
           (pid (parse-integer (first lines) :junk-allowed t))
           (display (second lines)))
      (and pid (plusp (length display)) (list pid display)))))
