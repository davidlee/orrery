(in-package #:orrery.model)

;;;; Processes as /proc describes them (design SL-052 § The window's pid and
;;;; descent): the parse of a stat text, and whether one pid descends from
;;;; another, the parent lookup passed in.

(defun stat-fields (text)
  "The fields of a /proc/PID/stat TEXT after the command, as strings: the
state first, then the parent pid. The command is in parentheses and may itself
hold spaces and parentheses, so the split is after the last ')'. NIL when TEXT
has no ')'."
  (let ((end (position #\) text :from-end t)))
    (when end
      (remove "" (uiop:split-string (subseq text (1+ end))
                                    :separator '(#\Space #\Newline))
              :test #'string=))))

(defun pid-p (value)
  "True when VALUE can name a process: a positive integer."
  (typep value '(integer 1)))

(defun stat-parent-pid (text)
  "The parent pid in a /proc/PID/stat TEXT, a positive integer, or NIL when
TEXT does not parse or its parent field is missing, malformed or not
positive."
  (let ((field (second (stat-fields text))))
    (when (and field (every #'digit-char-p field))
      (let ((pid (parse-integer field)))
        (and (pid-p pid) pid)))))

(defun process-ancestry (pid parent-of &key (limit 64))
  "PID, then each ancestor of it, nearest first: following PARENT-OF, a function
of a pid to its parent's pid or NIL, for at most LIMIT steps. The walk ends
after pid 1, and before anything PARENT-OF answers that is not a positive
integer (NIL, 0, a negative number or a non-integer) or that it has passed. NIL
when PID is not a positive integer."
  (loop repeat (1+ limit)               ; PID itself, then LIMIT parents
        for current = pid then (funcall parent-of current)
        while (and (pid-p current) (not (member current ancestry)))
        collect current into ancestry
        until (= current 1)
        finally (return ancestry)))

(defun descends-from-p (pid ancestor parent-of &key (limit 64))
  "True when PID is ANCESTOR or descends from it: ANCESTOR, a positive integer,
is in PID's PROCESS-ANCESTRY by PARENT-OF within LIMIT steps."
  (and (pid-p ancestor)
       (member ancestor (process-ancestry pid parent-of :limit limit))
       t))
