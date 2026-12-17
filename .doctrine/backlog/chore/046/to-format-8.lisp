;;;; The work of to-format-8, which see: load the new orrery, stop the loop that
;;;; restarts the old one, wait for the old one to end, and convert its file with
;;;; new-code.lisp. Nothing replaces the file unless every window in it was
;;;; checked and the new decoder accepts the result.
;; Quiet: loading says much.
(let ((*error-output* (make-broadcast-stream)))
  (require :asdf)
  (require :sb-posix))

;; From new-code.lisp, loaded below, where a fault in it is a reason to give up.
(defvar *tree*)
(declaim (ftype (function (t t) t) convert-file))

(defparameter *loop* (parse-integer (uiop:getenv "LOOP")))
(defparameter *pid* (parse-integer (uiop:getenv "PID")))
(defparameter *started* (uiop:getenv "STARTED"))
(defparameter *file* (uiop:getenv "FILE"))
(defparameter *stable* (uiop:getenv "STABLE"))
(defparameter *guard* (parse-integer (uiop:getenv "GUARD")))
(defparameter *checked* (concatenate 'string *file* ".checked"))

(defun process-field (pid n)
  "Field N, counted from 0 at the state, of /proc/PID/stat; NIL without PID."
  (let ((line (ignore-errors (uiop:read-file-line (format nil "/proc/~D/stat" pid)))))
    (and line (nth n (uiop:split-string (subseq line (+ 2 (position #\) line :from-end t))))))))

(defun alive-p (pid)
  (not (member (process-field pid 0) '(nil "Z" "X") :test #'equal)))

(defun finish (code)
  "End with CODE. The guard resumes the loop then; without a guard, resume it here."
  (unless (alive-p *guard*)
    (sb-posix:kill *loop* sb-posix:sigcont))
  (finish-output)
  (uiop:quit code))

(defun give-up (control &rest arguments)
  (ignore-errors (format t "~&GIVING UP: ~?~%" control arguments))
  (finish 1))

(defun ended-p ()
  "True when the old orrery has ended. Its parent is stopped and cannot collect it,
so it stays as a zombie."
  (not (and (alive-p *pid*) (equal *started* (process-field *pid* 19)))))

(defun loop-stopped-p () (equal "T" (process-field *loop* 0)))

(defun octet-text (path)
  "The octets of PATH, each as a character."
  (uiop:read-file-string path :external-format :latin-1))

(defun git (checkout &rest arguments)
  (string-trim '(#\Newline)
               (uiop:run-program (list* "git" "-C" (namestring checkout) arguments) :output :string)))

(defun checked-identifiers ()
  "What stop-when-checked.lisp wrote; NIL when it did not run to its end."
  (let ((list (ignore-errors (with-standard-io-syntax
                               (let ((*read-eval* nil)) (uiop:read-file-form *checked*))))))
    (and (consp list) (every #'stringp list) list)))

(defun kept-path ()
  "A new path for a copy of the old file, named by the time."
  (multiple-value-bind (second minute hour day) (get-decoded-time)
    (format nil "~A.format-7-~2,'0D-~2,'0D~2,'0D~2,'0D" *file* day hour minute second)))

(defun convert ()
  (let ((kept (kept-path))
        (checked (checked-identifiers))
        (new (concatenate 'string *file* ".format-8")))
    (unless checked (give-up "orrery ended, and its windows were not checked"))
    (unless (search "+restart-state-format+ 8" (octet-text (concatenate 'string *stable* "/src/model/restart-state.lisp")))
      (give-up "~A has not been promoted" *stable*))
    (uiop:copy-file *file* kept)
    (let* ((windows (convert-file *file* new))
           (unchecked (set-difference windows checked :test #'string=)))
      (when unchecked (give-up "~D window~:P came after the check: ~{~A~^, ~}" (length unchecked) unchecked))
      (unless (loop-stopped-p) (give-up "the loop ~D went on by itself" *loop*))
      (sb-posix:chmod new (logand #o777 (sb-posix:stat-mode (sb-posix:stat *file*))))
      (sb-posix:rename new *file*)
      (format t "~&CONVERTED: ~A, ~D windows; the old file is ~A~%" *file* (length windows) kept))))

(handler-case
    (progn
      (format t "~&Loading the new orrery~%")
      (finish-output)
      (load (merge-pathnames "new-code.lisp" *load-truename*))
      (unless (alive-p *guard*) (give-up "the guard is gone"))
      (sb-posix:kill *loop* sb-posix:sigstop)
      (loop repeat 100 until (loop-stopped-p) do (sleep 0.02))
      (unless (loop-stopped-p) (give-up "the loop ~D did not stop" *loop*))
      (when (ended-p) (give-up "orrery ended before the loop was stopped"))
      (with-open-file (stream *checked* :direction :output :if-exists :supersede)
        (print (list *pid* *stable*) stream))
      (format t "~&READY. The loop ~D waits.~@
                 ~%1. In a second terminal, and wait for its end:~@
                 ~%  cd ~A && just promote ~A~@
                 ~%2. In orrery's REPL:~@
                 ~%  (load ~S)~@
                 ~%To call it off, press Ctrl-C here. If no key works and nothing comes back:~@
                 Ctrl-Alt-F3, log in, kill -CONT ~D~%"
              *loop*
              (namestring (uiop:pathname-parent-directory-pathname
                           (uiop:ensure-directory-pathname (git *tree* "rev-parse" "--git-common-dir"))))
              (git *tree* "rev-parse" "HEAD")
              (namestring (merge-pathnames "stop-when-checked.lisp" *load-truename*))
              *loop*)
      (finish-output)
      (loop until (ended-p) do (sleep 0.02))
      (unless (alive-p *guard*) (give-up "the guard is gone"))
      (convert)
      (finish 0))
  (serious-condition (condition) (give-up "~A" condition)))
