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

(defun descends-from-p (pid ancestor parent-of &key (limit 64))
  "True when PID is ANCESTOR or descends from it: following PARENT-OF, a
function of a pid to its parent's pid or NIL, from PID reaches ANCESTOR within
LIMIT steps. False when PID or ANCESTOR is not a positive integer, when
PARENT-OF answers anything but a positive integer (NIL, 0, a negative number
or a non-integer), when the walk reaches a pid it has seen or reaches 1
without meeting ANCESTOR, or when it runs out of steps."
  (and (pid-p pid)
       (pid-p ancestor)
       (loop repeat (1+ limit)         ; PID itself, then LIMIT parents
             for current = pid then (funcall parent-of current)
             while (and (pid-p current) (not (member current seen)))
             thereis (= current ancestor)
             until (= current 1)
             collect current into seen)))
