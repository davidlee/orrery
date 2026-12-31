;;;; Restart state: the path the session's state file takes, beside its control
;;;; socket, the identity of the session the socket stands for — what a start
;;;; checks before it trusts a file — the way a start reads that file, and the
;;;; one way the state is written to it. PHASE-06 adds the report, the text
;;;; check and the write; PHASE-09 adds the store and the reader. See SL-017
;;;; design § The path, § Session identity, § Degraded starts, § Writing the
;;;; file and § Failures.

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

(defun session-token (identity)
  "IDENTITY, a SESSION-IDENTITY, as the string subscribers are given: equal for
equal identities alone, and otherwise without meaning to them. NIL for NIL."
  (and identity (format nil "~{~D~^-~}" identity)))

;;; The store: what a start may read, and what it may write, or nothing

(defun restart-store (&key (xdg-runtime-dir (uiop:getenv "XDG_RUNTIME_DIR"))
                           (wayland-display (uiop:getenv "WAYLAND_DISPLAY"))
                           (wayland-socket (uiop:getenv "WAYLAND_SOCKET")))
  "The path of the session's state file and the identity of the river session
it belongs to, from the given variables or the environment: (values path
session), or NIL after one report on *ERROR-OUTPUT* when the session has no
usable store. An inherited connection, WAYLAND_SOCKET present whatever its
value, gives none: the descriptor may lead to another compositor than
DIR/DISPLAY names. So does either variable unset or empty, a state path whose
directory is missing or fails DIRECTORY-PROBLEM, and a display name that leads
to no socket. Nothing is created, read or written here."
  (cond
    (wayland-socket
     (report-restart-state
      "not saving or restoring state: WAYLAND_SOCKET is set, so the compositor may not be the one WAYLAND_DISPLAY names")
     nil)
    ((or (null (given-string xdg-runtime-dir))
         (null (given-string wayland-display)))
     (report-restart-state
      "not saving or restoring state: XDG_RUNTIME_DIR and WAYLAND_DISPLAY must both be set")
     nil)
    (t
     (let ((path (default-state-path xdg-runtime-dir wayland-display)))
       (let ((problem (path-directory-problem path)))
         (cond
           (problem
            (report-restart-state "not saving or restoring state: ~A: ~A"
                                  path problem)
            nil)
           (t
            (let ((session (session-identity xdg-runtime-dir wayland-display)))
              (if session
                  (values path session)
                  (progn
                    (report-restart-state
                     "not saving or restoring state: ~A/~A is not a socket"
                     xdg-runtime-dir wayland-display)
                    nil))))))))))

;;; Reading the file: every bad case is reported and leaves a fresh start

(defun unreadable-restart-state (path reason set-aside)
  "Call SET-ASIDE to mark PATH, then report that PATH is unreadable for REASON,
a string or a condition's type, and answer NIL. Neither the call nor the report
may end the start: each is guarded. The reason may quote the file, so its
control characters are replaced: a report is one line."
  (handler-case (funcall set-aside)
    (serious-condition () nil))
  (report-restart-state
   "~A is unreadable (~A); starting fresh, and it is set aside at ~A at the first save"
   path (clean-line-text (princ-to-string reason)) (concatenate 'string path ".bad"))
  nil)

(defun reading-silently (function)
  "Call FUNCTION with *ERROR-OUTPUT* discarded. The read itself reports
nothing: READ-RESTART-STATE reports its outcome afterwards, outside this
binding, and SBCL's own notice of an exhausted control stack is not a report."
  (let ((*error-output* (make-broadcast-stream)))
    (funcall function)))

(defun restart-file-status (path)
  "The lstat of PATH, or NIL when there is no file there. Any other failure
signals."
  (handler-case (sb-posix:lstat path)
    (sb-posix:syscall-error (condition)
      (if (= (sb-posix:syscall-errno condition) sb-posix:enoent)
          nil
          (error condition)))))

(defun read-restart-file (path session unreadable)
  "Read the regular file at PATH: its header, then, when the header is of a format
read here (RESTART-FORMAT-READABLE-P) and of SESSION, its body. Answer the saved
state, or NIL after one report; UNREADABLE, a function of the reason, answers for a bad
header or body."
  (with-open-file (stream path :direction :input :external-format :utf-8)
    (multiple-value-bind (format stored-session problem)
        (reading-silently (lambda () (read-restart-header stream)))
      (cond
        (problem (funcall unreadable problem))
        ((not (restart-format-readable-p format))
         (report-restart-state "~A has format ~D, not ~D; starting fresh"
                               path format +restart-state-format+)
         nil)
        ((not (equal stored-session session))
         (report-restart-state "~A is from another river session; starting fresh"
                               path)
         nil)
        (t
         (multiple-value-bind (saved problem)
             (reading-silently (lambda () (decode-restart-state stream format)))
           (if problem
               (funcall unreadable problem)
               saved)))))))

(defun read-restart-state (path session set-aside)
  "Read the restart state at PATH for SESSION and answer the saved state, or
NIL after one report on *ERROR-OUTPUT*. A missing file is a fresh start; a file
that is not a regular file, is over the size bound, has a bad header or body,
or signals a RESTART-STATE-FAULT while it is read is unreadable, and SET-ASIDE,
a function of no arguments, is called for it. A file of a format not read here or from
another river session is refused before its body is read and is not marked.
The lstat decides before anything is opened. Nothing here signals but an
interrupt, which leaves the file as it was: everything from the lstat on is
inside one handler-case for RESTART-STATE-FAULT."
  (flet ((unreadable (reason)
           (unreadable-restart-state path reason set-aside)))
    (handler-case
        (let ((status (restart-file-status path)))
          (cond
            ((null status)
             (report-restart-state "no saved state at ~A; starting fresh" path)
             nil)
            ((/= (logand (sb-posix:stat-mode status) sb-posix:s-ifmt) sb-posix:s-ifreg)
             (unreadable "not a regular file"))
            ((not (restart-state-fits-p (sb-posix:stat-size status)))
             (unreadable "over the size bound"))
            (t (read-restart-file path session #'unreadable))))
      (restart-state-fault (condition)
        (unreadable (type-of condition))))))

;;; The report, shared by the saver, the store and the reader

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
              (declare (ignore session))
              (if problem
                  problem
                  (multiple-value-bind (saved problem)
                      (decode-restart-state stream format)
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

;;; Writing the file: encode, check, write a temporary file, rename it.
;;; projects/staging.lisp also writes beside a file and renames, but for several
;;; files at once, with other work between the two steps and without the fsync.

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
