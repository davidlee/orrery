;;;; Restart state: the path the session's state file takes, beside its control
;;;; socket, the identity of the session the socket stands for — what a start
;;;; checks before it trusts a file — and the one way the state is written to
;;;; it. PHASE-06 adds the report, the text check and the write, and PHASE-09
;;;; adds the store. See SL-017 design § The path, § Session identity,
;;;; § Writing the file and § Failures.

(in-package #:orrery.session)

(defun default-state-path (xdg-runtime-dir wayland-display)
  "The path of the session's state file: beside its control socket,
XDG-RUNTIME-DIR/orrery-WAYLAND-DISPLAY.state, or NIL when either variable is
NIL or the empty string. No environment is read here and there is no override."
  (runtime-file-path xdg-runtime-dir wayland-display "state"))

(defun session-identity (xdg-runtime-dir wayland-display)
  "The identity of the river session whose Wayland socket is
XDG-RUNTIME-DIR/WAYLAND-DISPLAY: the list (device inode ctime-seconds
ctime-nanoseconds) of the file that name leads to, links followed as connect
follows them, read by one statx call. NIL when either variable is NIL or the
empty string, when there is no such file, or when it is not a socket. Never
signals for a missing or odd file."
  (let ((path (runtime-directory-file xdg-runtime-dir wayland-display)))
    (when path
      (multiple-value-bind (type device inode seconds nanoseconds)
          (file-status path)
        (when (eq type :socket)
          (list device inode seconds nanoseconds))))))

;;; The report, shared by the saver and the store

(defun report-restart-state (control &rest arguments)
  "Say CONTROL, a format control string, and ARGUMENTS on *ERROR-OUTPUT* as one
line beginning with a fresh line. The line starts \"orrery: restart state: \".
A failing stream is silent: a report must not be the fault it reports."
  (handler-case
      (let ((*print-pretty* nil))     ; no pprint dispatch: no user code
        (fresh-line *error-output*)
        (write-string "orrery: restart state: " *error-output*)
        (write-string (apply #'format nil control arguments) *error-output*)
        (terpri *error-output*))
    (serious-condition () nil)))

;;; The text check: nothing reaches the file system before it passes

(defun utf-8-octet-count (text)
  "The number of octets TEXT takes written as UTF-8."
  (length (sb-ext:string-to-octets text :external-format :utf-8)))

(defun restart-text-problem (text)
  "A problem string when TEXT cannot be a restart-state file: over the size
bound, or a text the reader refuses. NIL when it can. TEXT is read back through
the same restricted reader as a store does, and the header's or the decoder's
problem is the answer; a condition the read itself signals answers its type."
  (if (not (restart-state-fits-p (utf-8-octet-count text)))
      "the text is over the size bound"
      (handler-case
          (with-input-from-string (stream text)
            (multiple-value-bind (format session problem)
                (read-restart-header stream)
              (declare (ignore format session))
              (if problem
                  problem
                  (multiple-value-bind (saved problem)
                      (decode-restart-state stream)
                    (declare (ignore saved))
                    problem))))
        (serious-condition (condition)
          (princ-to-string (type-of condition))))))

(define-condition restart-text-refused (error)
  ((problem :initarg :problem :reader restart-text-refused-problem))
  (:report report-restart-text-refused)
  (:documentation
   "Encoding a snapshot produced text that would not decode, so it was not
written. PROBLEM says what the reader made of it."))

(defun report-restart-text-refused (condition stream)
  "Say that CONDITION's text was not written, with the problem it has."
  (format stream "the state does not decode: ~A"
          (restart-text-refused-problem condition)))

;;; Writing the file: encode, check, write a temporary file, rename it

(defun set-aside-file (path)
  "Give the file at PATH a second name, PATH.bad, replacing an older one of that
name, and report where it is. Nothing to do when PATH does not exist. A file
that cannot be set aside is reported, not signalled: it must not stop a write."
  (let ((bad (concatenate 'string path ".bad")))
    (handler-case
        (when (probe-file path)
          (when (probe-file bad)
            (sb-posix:unlink bad))
          (sb-posix:link path bad)
          (report-restart-state "set the old file aside at ~A" bad))
      (serious-condition (condition)
        (report-restart-state "could not set the old file aside at ~A: ~A"
                              bad condition)))))

(defun write-restart-state (snapshot session path &key set-aside)
  "Write the restart state of SNAPSHOT for SESSION to PATH, and answer the
codec's NOTES. The text is checked before the file system is touched: a text
that would not decode signals RESTART-TEXT-REFUSED and PATH keeps its file.
The text is then written as UTF-8 to a new temporary file beside PATH, which is
fsynced and renamed over PATH; PATH itself is never opened. SET-ASIDE, when
given, is called after the temporary file is written, and true means give the
present file the second name PATH.bad first. Any failure after the temporary
file is made closes it and removes it."
  (let* ((notes '())
         (text (with-output-to-string (stream)
                 (setf notes (encode-restart-state snapshot session stream)))))
    (let ((problem (restart-text-problem text)))
      (when problem
        (error 'restart-text-refused :problem problem)))
    (multiple-value-bind (fd temporary)
        (sb-posix:mkstemp (concatenate 'string path ".tmp.XXXXXX"))
      (let ((stream nil)
            (closedp nil)
            (renamedp nil))
        (unwind-protect
             (progn
               (setf stream (sb-sys:make-fd-stream
                             fd :output t :element-type 'character
                             :external-format :utf-8 :buffering :full))
               (write-string text stream)
               (finish-output stream)
               (sb-posix:fsync fd)
               (close stream)
               (setf closedp t)
               (when (and set-aside (funcall set-aside))
                 (set-aside-file path))
               (sb-posix:rename temporary path)
               (setf renamedp t)
               notes)
          (unless closedp
            (if stream
                (ignore-errors (close stream :abort t))
                (ignore-errors (sb-posix:close fd))))
          (unless renamedp
            (ignore-errors (sb-posix:unlink temporary))))))))
