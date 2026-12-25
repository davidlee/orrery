;;;; Control: one request in, one reply line out. REPLY-FROM-WM is the one place a
;;;; condition from the WM thread becomes an error name, and *command-table*'s
;;;; provider is how a server reads the table now published. See SL-011 design
;;;; § The socket server → Serving.

(in-package #:orrery.session)

;;; The socket server's bounds. start-control-socket reads each once, in its
;;; caller's dynamic environment, and the server keeps the values: binding them
;;; around a start configures that server.

(defvar *read-deadline* 1
  "Seconds a server allows for reading one request line, the whole line.")

(defvar *write-deadline* 1
  "Seconds a server allows for writing one reply, the whole reply.")

(defvar *line-limit* 65536
  "Octets in one request line, newline excluded (64 kB), that a server reads.")

(defvar *call-timeout* 5
  "Seconds a server allows the WM thread to start a request's call, after which
the request is answered no-answer and the call never runs.")

(defvar *join-floor* 2
  "Seconds stop waits for a server's thread at least (JOIN-BOUND), and then for
the threads of all its subscribers together.")

(defvar *subscriber-limit* 16
  "Subscribers to the event stream a server has at once, at most.")

(defvar *queue-limit* 1024
  "Changes waiting for one subscriber that make a server drop it.")

(defun current-command-table ()
  "The command table now published: *command-table*, read when called."
  *command-table*)

(defun reply-from-wm (function timeout actor reply)
  "Call FUNCTION on the WM thread as ACTOR's act, which has TIMEOUT seconds to
start it, and
answer what REPLY, called here, makes of its value. When the call does not return
one, answer an error reply: not-running, no-answer, or failed for a call that
signalled a serious condition or left without returning."
  (handler-case (call-in-wm function :timeout timeout :actor actor)
    ;; Outside the handlers: a fault in REPLY is not the call's, so it is not
    ;; failed (the serving loop's internal).
    (:no-error (value) (funcall reply value))
    (not-running (condition)
      (error-reply "not-running" (princ-to-string condition)))
    (no-answer (condition)
      (error-reply "no-answer" (princ-to-string condition)))
    ((or call-unwound serious-condition) (condition)
      (error-reply "failed" (condition-report condition)))))

(defun answer (request provider &key (call-timeout *call-timeout*))
  "The reply line to REQUEST, what PARSE-REQUEST answers for a request line other
than a subscription's, against the table PROVIDER returns. Provider is called
once, and that table serves lookup, validation and the call.
A request that is malformed, names no command or has bad arguments is answered
here, posting nothing to the WM thread; the rest is called on the WM thread, as
the act of the actor REQUEST declares, which has CALL-TIMEOUT seconds to start
it (REPLY-FROM-WM)."
  (let* ((table (funcall provider))
         (call (if (request-error-p request)
                   request
                   (validate-request request table))))
    (encode-reply
     (if (request-error-p call)
         (request-error-reply call)
         (reply-from-wm (lambda () (perform-call call table))
                        call-timeout
                        (request-actor request)
                        (lambda (outcome) (outcome-reply call outcome)))))))

(defvar *start-step-hook* nil
  "A test seam: NIL, or a function of one keyword (:bound, :listening or
:serving), called on the starting thread after that step of start-control-socket.
A condition it signals is a start failure.")

;;; The socket server: one thread accepts one connection at a time and answers
;;; one request line on it, so a client of the same user gets what a key could
;;; have. A subscription's connection goes to a thread of its own (subscribers.lisp). main starts it after the WM and stops it after the WM thread ends;
;;; tests start their own on a path of their own. See SL-011 design § The
;;; socket server.

(defparameter +socket-path-limit+ 107
  "Characters a socket path may have: the sun_path of a local socket's address,
leaving its terminating null.")

(defparameter +socket-path-letters+
  "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/._-+@"
  "The characters a socket path may hold; the client honours the same grammar.")

(defun default-socket-path (orrery-socket xdg-runtime-dir wayland-display)
  "The control socket path ORRERY_SOCKET, XDG_RUNTIME_DIR and WAYLAND_DISPLAY
choose: ORRERY_SOCKET as given when it is set; else, when both others are set,
XDG_RUNTIME_DIR/orrery-WAYLAND_DISPLAY.sock; else NIL. An empty string is
unset."
  (or (given-string orrery-socket)
      (runtime-file-path xdg-runtime-dir wayland-display "sock")))

(defun environment-socket-path ()
  "The control socket path the process's environment chooses (DEFAULT-SOCKET-PATH)."
  (default-socket-path (uiop:getenv "ORRERY_SOCKET")
                       (uiop:getenv "XDG_RUNTIME_DIR")
                       (uiop:getenv "WAYLAND_DISPLAY")))

(defun socket-path-problem (path)
  "What is wrong with PATH as a control socket's path, or NIL when nothing is:
an absolute path of at most 107 characters, all of them in +SOCKET-PATH-LETTERS+.
A NIL path's problem says how to give one."
  (cond ((null path)
         "no control socket path: set ORRERY_SOCKET, or XDG_RUNTIME_DIR and WAYLAND_DISPLAY")
        ((or (zerop (length path)) (char/= (char path 0) #\/))
         (format nil "~A is not absolute" path))
        ((> (length path) +socket-path-limit+)
         (format nil "~A is longer than ~D characters" path +socket-path-limit+))
        ((find-if (lambda (character)
                    (not (find character +socket-path-letters+)))
                  path)
         (format nil "~A holds a character outside letters, digits and /._-+@"
                 path))))

(defun directory-problem (owner mode user)
  "What is wrong with the directory a socket would be made in, whose uid is
OWNER and st_mode MODE, for USER the caller: NIL when USER owns it and its
permission bits are 0700, else a message."
  (let ((permissions (logand mode #o777)))
    (cond ((/= owner user)
           (format nil "its directory is owned by user ~D, not by you (~D)"
                   owner user))
          ((/= permissions #o700)
           (format nil "its directory has mode ~O, not 700" permissions)))))

(defun report-control-socket (control &rest arguments)
  "Report on *ERROR-OUTPUT* what CONTROL and ARGUMENTS say, as a line of the
control socket's: one beginning `orrery: control socket: `."
  (format *error-output* "~&orrery: control socket: ~?~%" control arguments))

(defun stat-file (path)
  "The stat of PATH, following a link; NIL when there is no such file."
  (handler-case (sb-posix:stat path)
    (sb-posix:syscall-error () nil)))

(defun file-identity (path)
  "The device and inode of the file at PATH, as two values, without following a
link; NIL when there is no such file."
  (handler-case (let ((status (sb-posix:lstat path)))
                  (values (sb-posix:stat-dev status)
                          (sb-posix:stat-ino status)))
    (sb-posix:syscall-error () nil)))

(defun path-directory-problem (path)
  "What is wrong with the directory holding PATH, or NIL when it exists, is owned
by the caller and has permission bits 0700: \"its directory D is not there\"
when it is missing, else DIRECTORY-PROBLEM's text."
  (let* ((directory (uiop:pathname-directory-pathname path))
         (status (stat-file (uiop:native-namestring directory))))
    (if (null status)
        (format nil "its directory ~A is not there" directory)
        (directory-problem (sb-posix:stat-uid status)
                           (sb-posix:stat-mode status)
                           (sb-posix:getuid)))))

;;; The launcher's stale socket (SL-049, DEC-426). Only scripts/session calls
;;; this; START-CONTROL-SOCKET never removes a file.

(defun stale-socket-p (socket-p owner user connect)
  "True when a file is a stale control socket: a socket (SOCKET-P) whose uid
OWNER is USER, and whose non-blocking connect was :REFUSED, so that nothing
listens on it. CONNECT, a function of no arguments, makes the connect and
answers its outcome (CONNECT-OUTCOME); it is called only for a socket of the
user's own, since a connect to any other file proves nothing. :AGAIN (a live
server with a full backlog), :CONNECTED and :OTHER leave it."
  (and socket-p (eql owner user) (eq (funcall connect) :refused)))

(defun connect-outcome (path)
  "What a non-blocking connect to the socket at PATH came to: :REFUSED when
nothing listens (ECONNREFUSED), :AGAIN when the listener's backlog is full
(EAGAIN), :CONNECTED, or :OTHER. The probe is closed again."
  (let ((probe (make-instance 'sb-bsd-sockets:local-socket :type :stream)))
    (unwind-protect
         (handler-case (progn (setf (sb-bsd-sockets:non-blocking-mode probe) t)
                              (sb-bsd-sockets:socket-connect probe path)
                              :connected)
           (sb-bsd-sockets:connection-refused-error () :refused)
           ;; SBCL signals EAGAIN, and EINTR, as INTERRUPTED-ERROR; either
           ;; leaves the file.
           (sb-bsd-sockets:interrupted-error () :again)
           (error () :other))
      (sb-bsd-sockets:socket-close probe))))

(defun remove-stale-control-socket (&key (path (environment-socket-path)))
  "Remove the file at PATH, the control socket path the environment chooses, when
a crash left it: a socket of the user's own that refuses a connection. Anything
else is left, and so is a path or directory START-CONTROL-SOCKET would refuse. The
file is removed only if it is still the file that was examined. Report the one
removal; return true then."
  (unless (or (socket-path-problem path) (path-directory-problem path))
    (let* ((status (handler-case (sb-posix:lstat path)
                     (sb-posix:syscall-error () nil)))
           (socket-p (and status
                          (= (logand (sb-posix:stat-mode status) sb-posix:s-ifmt)
                             sb-posix:s-ifsock))))
      (when (and socket-p
                 (stale-socket-p socket-p (sb-posix:stat-uid status) (sb-posix:getuid)
                                 (lambda () (connect-outcome path)))
                 (equal (list (sb-posix:stat-dev status) (sb-posix:stat-ino status))
                        (multiple-value-list (file-identity path)))
                 ;; A file gone meanwhile is no error: the launcher must not fail.
                 (handler-case (progn (sb-posix:unlink path) t)
                   (sb-posix:syscall-error () nil)))
        (report-control-socket "~A: removed a stale socket file, nothing listened on it"
                               path)
        t))))

(defstruct control-server
  "A control socket server, and what its thread shares with its starter: the
path it bound and that file's identity (NIL once a stop has ended its waits), the
listener and the accepting thread, the bounds it reads once, the one connection it
serves, and its subscribers. LOCK guards STOPPING, CONNECTION and SUBSCRIBERS."
  (path nil)
  (device nil)
  (inode nil)
  (table nil)
  (read-deadline 1)
  (write-deadline 1)
  (line-limit 65536)
  (call-timeout 5)
  (join-floor 2)
  (subscriber-limit 16)
  (queue-limit 1024)
  (listener nil)
  (thread nil)
  (lock (sb-thread:make-mutex :name "orrery control"))
  (stopping nil)
  (connection nil)
  (subscribers nil))

(defun stopping-p (server)
  "True once stop-control-socket has marked SERVER stopping: admission has
ended, so no connection is accepted after that."
  (sb-thread:with-mutex ((control-server-lock server))
    (control-server-stopping server)))

(defun stop-admission (server)
  "End admission on SERVER. A request already handed to call-in-wm is not
cancelled."
  (sb-thread:with-mutex ((control-server-lock server))
    (setf (control-server-stopping server) t)))

(defun served-connection (server)
  "The connection SERVER is serving now, or NIL."
  (sb-thread:with-mutex ((control-server-lock server))
    (control-server-connection server)))

(defun (setf served-connection) (connection server)
  "Record CONNECTION as the one SERVER is serving."
  (sb-thread:with-mutex ((control-server-lock server))
    (setf (control-server-connection server) connection)))

(defun finish-serving (server)
  "Record that SERVER serves no connection. True when it still served one; NIL
when HAND-OVER has given it to a subscriber's thread, which then owns it."
  (sb-thread:with-mutex ((control-server-lock server))
    (shiftf (control-server-connection server) nil)))

;;; Serving

(defun connection-stream (socket)
  "An octet stream over SOCKET: fully buffered, not closing the socket. The
request's UTF-8 decoding is READ-REQUEST-LINE's, the reply's encoding
WRITE-REPLY-LINE's. The socket is in non-blocking mode, without which a write
under back-pressure would outlast its deadline; a read waits there all the
same, so the read deadline bounds that."
  (sb-bsd-sockets:socket-make-stream socket
                                     :input t :output t
                                     :element-type '(unsigned-byte 8)
                                     :buffering :full
                                     :serve-events nil
                                     :auto-close nil))

(defun decode-request-line (octets)
  "OCTETS as a string, UTF-8, or NIL when they are not UTF-8."
  (handler-case (sb-ext:octets-to-string octets :external-format :utf-8)
    (sb-int:character-decoding-error () nil)))

(defun read-request-line (server stream)
  "One request line from STREAM, its octets before the newline decoded from
UTF-8, read whole within the server's read deadline. A second value says why
there is no line: :closed when the deadline passed or the input ended (always
when the server is stopping, a partial line being no line then), :too-long when
the line passed the limit's octets before a newline, :malformed when its octets
are not UTF-8."
  (block read
    (handler-case
        (sb-sys:with-deadline (:seconds (control-server-read-deadline server))
          (let ((octets (make-array 64 :element-type '(unsigned-byte 8)
                                       :adjustable t :fill-pointer 0))
                (limit (control-server-line-limit server)))
            (flet ((decoded-line ()
                     (let ((line (decode-request-line octets)))
                       (if line (values line nil) (values nil :malformed)))))
              (loop
                (let ((octet (read-byte stream nil nil)))
                  (cond ((null octet)
                         (return-from read
                           (if (and (plusp (fill-pointer octets))
                                    (not (stopping-p server)))
                               (decoded-line)
                               (values nil :closed))))
                        ((= octet 10) (return-from read (decoded-line)))
                        ((>= (fill-pointer octets) limit)
                         (return-from read (values nil :too-long)))
                        (t (vector-push-extend octet octets))))))))
      (sb-sys:deadline-timeout ()
        (values nil :closed)))))

(defun write-reply-line (server stream text)
  "Write TEXT and a newline to STREAM, as UTF-8 octets, the whole reply within
the server's write deadline."
  (sb-sys:with-deadline (:seconds (control-server-write-deadline server))
    (write-sequence (sb-ext:string-to-octets text :external-format :utf-8) stream)
    (write-byte 10 stream)
    (finish-output stream)))

(defun write-internal-reply (server stream condition)
  "Answer CONDITION, a fault of the server's rather than a command's, on STREAM
as the internal error, within the write deadline. A failure, the deadline
included, is ignored: a client that will not take the reply is closed on
instead."
  (handler-case
      (write-reply-line server stream
                        (encode-reply (error-reply "internal"
                                                   (princ-to-string condition))))
    (serious-condition () nil)))

;;; Subscribing. Until HAND-OVER answers true the accepting thread owns the
;;; connection; from then on the subscriber's thread does. Only the accepting
;;; thread adds a subscriber, so a place free at the check is free at the
;;; hand-over. See SL-033 design § Subscribing.

(defun subscription-refusal (server names)
  "The error reply to a subscription to NAMES that SERVER refuses at once, or NIL:
a name that is no event's, or no place for one subscriber more."
  (let ((unknown (unknown-event names))
        (limit (control-server-subscriber-limit server)))
    (cond (unknown
           (error-reply "unknown-event" (format nil "no such event: ~A" unknown)))
          ((<= limit (length (listed-subscribers server)))
           (error-reply "too-many-subscribers"
                        (format nil "there are ~D subscribers already" limit))))))

(defun hand-over (server subscriber)
  "Give the connection SERVER is serving to SUBSCRIBER's thread, started here, in
one hold of the lock. True when done; NIL, with nothing done, when SERVER is
stopping. A thread that cannot be started signals, with nothing done."
  (sb-thread:with-mutex ((control-server-lock server))
    (unless (control-server-stopping server)
      (start-subscriber subscriber)
      (setf (control-server-connection server) nil)
      t)))

(defun subscribe (server socket stream names)
  "Subscribe the client on SOCKET and STREAM to the events NAMES, wire names, or to
all when NIL. Answer NIL once its thread has the connection, else an error reply.
Closing the queue is all there is to undo: the next change published then removes
the state subscriber."
  (or (subscription-refusal server names)
      (let ((queue (make-change-queue (control-server-queue-limit server)))
            (handed-over nil))
        (unwind-protect
             (reply-from-wm
              (lambda ()
                (add-state-subscriber *wm* (state-queueing-subscriber *wm* queue)))
              (control-server-call-timeout server)
              nil                       ; watching is no one's act
              (lambda (added)
                (declare (ignore added))
                (setf handed-over
                      (hand-over server (make-subscriber :server server
                                                         :socket socket :stream stream
                                                         :queue queue :events names)))
                (unless handed-over
                  (error-reply "not-running" "the control socket is stopping"))))
          (unless handed-over
            (change-queue-close queue :ended))))))

(defun reply-line (server socket stream line)
  "The reply line to the request LINE, read from STREAM over SOCKET; NIL for a
subscription that is accepted, whose first line is its snapshot."
  (let ((request (parse-request line)))
    (if (subscription-p request)
        (let ((refusal (subscribe server socket stream (subscription-events request))))
          (and refusal (encode-reply refusal)))
        (answer request (control-server-table server)
                :call-timeout (control-server-call-timeout server)))))

(defun serve-request (server socket stream)
  "Serve one request on STREAM, over SOCKET: read a line and write the reply to it,
if it has one (REPLY-LINE). A client that gives no line in time is closed on; a
line over the limit is answered too-long, and one whose octets are not UTF-8
malformed."
  (multiple-value-bind (line problem) (read-request-line server stream)
    (cond ((eq problem :closed))
          ((null problem)
           (let ((reply (reply-line server socket stream line)))
             (when reply
               (write-reply-line server stream reply))))
          (t (write-reply-line
              server stream
              (encode-reply
               (ecase problem
                 (:too-long
                  (error-reply "too-long"
                               (format nil "a request line is at most ~D octets"
                                       (control-server-line-limit server))))
                 (:malformed
                  (error-reply "malformed" "the request line is not UTF-8")))))))))

(defun serve-connection (server socket)
  "Serve one connection on SOCKET until it is answered or given up: read a line,
answer it, write the reply, and close. A fault here is the server's, not a
command's: it is answered internal where the connection still takes a reply,
and the connection is closed either way. One that a subscriber's thread has been
given is left alone."
  (let ((stream nil))
    (unwind-protect
         (handler-case
             (progn (setf (served-connection server) socket
                          (sb-bsd-sockets:non-blocking-mode socket) t
                          stream (connection-stream socket))
                    (serve-request server socket stream))
           ;; The write deadline passed: the client is not reading, so it
           ;; gets nothing more and costs the others no second deadline.
           (sb-sys:deadline-timeout () nil)
           (serious-condition (condition)
             (when stream
               (write-internal-reply server stream condition))))
      ;; Cleared before either descriptor is closed: while the lock is held
      ;; with a slot that is not NIL, stop may shut down what it names.
      (when (finish-serving server)
        (when stream
          ;; Aborted: a flush here would wait on a client that is not reading.
          (ignore-errors (close stream :abort t)))
        ;; A failed close must not leave the loop, which would lose the server:
        ;; the stream is closed already and the descriptor is the OS's.
        (ignore-errors (sb-bsd-sockets:socket-close socket))))))

(defun serve-loop (server)
  "The accepting thread: serve one connection at a time, until SERVER is marked
stopping. An interrupted accept waits again; an accept that fails while
stopping ends the loop, and one that fails while serving is reported."
  (loop
    (when (stopping-p server) (return))
    (let ((socket (handler-case
                      (sb-bsd-sockets:socket-accept (control-server-listener server))
                    (sb-bsd-sockets:socket-error (condition)
                      (when (stopping-p server) (return))
                      (report-control-socket "~A: accepting a connection failed: ~A"
                                             (control-server-path server) condition)
                      nil))))
      ;; A failure that persists (EMFILE) is not to spin on.
      (cond ((null socket) (sleep 0.1))
            ((stopping-p server) (sb-bsd-sockets:socket-close socket))
            (t (serve-connection server socket))))))

;;; Starting and stopping

(defun unlink-if-ours (server)
  "Remove SERVER's socket file when the file at its path is the one its listener
bound: the same device and inode. Leave it when it is gone, or is something
else's. The listener is still open: open, its file keeps the recorded inode, so
a replacement bound at the path cannot pass this check."
  (let ((path (control-server-path server)))
    (multiple-value-bind (device inode) (file-identity path)
      (when (and device (control-server-device server)
                 (= device (control-server-device server))
                 (= inode (control-server-inode server)))
        ;; Gone between the check and the unlink is gone all the same.
        (ignore-errors (sb-posix:unlink path))))))

(defun close-listener (server)
  "Close SERVER's listener, which is closed only here: after the ownership check
and unlink, in stop and in a failed start's rollback alike."
  (sb-bsd-sockets:socket-close (control-server-listener server)))

(defun call-start-step (step)
  "Report STEP of a start to *START-STEP-HOOK*: a condition the hook signals is
a start failure."
  (when *start-step-hook*
    (funcall *start-step-hook* step)))

(defun wake-accepting-thread (server)
  "Wake SERVER's accepting thread, which the shutdown of the listener reaches;
closing the listener does not, and the accept that fails with is one the loop
leaves on."
  (let ((thread (control-server-thread server)))
    (when (and thread (sb-thread:thread-alive-p thread))
      (ignore-errors (sb-bsd-sockets:socket-shutdown (control-server-listener server)
                                                    :direction :io)))))

(defun join-bound (server)
  "Seconds stop waits for SERVER's accepting thread: its join floor, or longer
when its read and write deadlines together are longer, so that a client costing
only those deadlines is not reported in flight."
  (max (control-server-join-floor server)
       (+ (control-server-read-deadline server)
          (control-server-write-deadline server))))

(defun join-accepting-thread (server)
  "Wait up to JOIN-BOUND seconds for SERVER's accepting thread; true when it
ended."
  (let ((thread (control-server-thread server)))
    (or (null thread)
        (not (eq :hung (sb-thread:join-thread thread :timeout (join-bound server)
                                                     :default :hung))))))

(defun shut-down-served-connection (server)
  "Shut down the connection SERVER is serving, so its client sees the end of the
connection and gets no reply. Under the lock: the serving thread clears the slot
before it closes the descriptor, so a slot that is not NIL names an open one, and
this cannot reach a number reused after that close. Not closed from here: the
serving thread owns it and closes it itself, and closing the number here could
let it be reused under that thread."
  (sb-thread:with-mutex ((control-server-lock server))
    (let ((connection (control-server-connection server)))
      (when connection
        (ignore-errors (sb-bsd-sockets:socket-shutdown connection :direction :io))))))

(defun stop-control-socket (server)
  "Stop SERVER in the design's order: end admission, remove its socket file when
that file is still the one it bound, wake the accepting thread and wait for it
for JOIN-BOUND seconds, shutting down the connection of a request still in flight;
then end the subscribers (FINISH-SUBSCRIBERS), and close the listener. True when
the server settled, and true for a second stop of a stopped server, which
touches nothing; NIL after a report, saying that a request was still in flight and
may still run, or that a subscriber was still being written to."
  ;; No recorded file marks a stopped server: a second stop stops here, and
  ;; touches nothing, its listener being closed. A stop that unwinds while it
  ;; waits leaves the server marked as not stopped, and the next stop does it
  ;; all again; every step allows that.
  (unless (control-server-device server)
    (return-from stop-control-socket t))
  (stop-admission server)
  (unlink-if-ours server)
  (wake-accepting-thread server)
  (let ((answered (join-accepting-thread server)))
    (unless answered
      (shut-down-served-connection server))
    ;; Only now: no subscriber is added once admission has ended.
    (let ((finished (finish-subscribers server)))
      ;; Forgotten while the listener is still open, for UNLINK-IF-OURS's reason.
      (setf (control-server-device server) nil
            (control-server-inode server) nil)
      (close-listener server)
      (unless answered
        (report-control-socket "~A: a request was still in flight and may still run"
                               (control-server-path server)))
      (unless finished
        (report-control-socket "~A: a subscriber was still being written to, and was cut off"
                               (control-server-path server)))
      (and answered finished))))

(defun start-control-socket
    (&key (path (environment-socket-path))
          (table #'current-command-table))
  "Bind a control socket at PATH and start the thread that answers requests on
it, with TABLE, a function of no arguments returning the table for a request
(the session's live table by default). Return the server, or NIL after a report
on *ERROR-OUTPUT*: the session then runs without a socket.

An existing file at PATH is never touched, whatever it is: bind fails, so it is
also the exclusive claim on a path. A failure after the bind removes the file
again, then closes the listener, so a second start in the same process can
succeed. The server's bounds (*READ-DEADLINE* and those after it) are read now,
in the caller's dynamic environment, and the server keeps them."
  (block start
    (flet ((fail (control &rest arguments)
             (apply #'report-control-socket control arguments)
             (return-from start nil)))
      (let ((problem (socket-path-problem path)))
        (when problem (fail "~A" problem)))
      (let ((problem (path-directory-problem path)))
        (when problem (fail "~A: ~A" path problem)))
      (let ((listener (make-instance 'sb-bsd-sockets:local-socket :type :stream)))
        (handler-case (sb-bsd-sockets:socket-bind listener path)
          (sb-bsd-sockets:address-in-use-error ()
            (sb-bsd-sockets:socket-close listener)
            (fail "~A exists, and nothing was touched; remove it with: rm ~A"
                  path path))
          (sb-bsd-sockets:socket-error (condition)
            (sb-bsd-sockets:socket-close listener)
            (fail "cannot bind ~A: ~A" path condition)))
        (let ((server (make-control-server :path path :listener listener :table table
                                           :read-deadline *read-deadline*
                                           :write-deadline *write-deadline*
                                           :line-limit *line-limit*
                                           :call-timeout *call-timeout*
                                           :join-floor *join-floor*
                                           :subscriber-limit *subscriber-limit*
                                           :queue-limit *queue-limit*))
              (releases '()))
          (flet ((register (release) (push release releases))
                 (rollback ()
                   (dolist (release releases)
                     (ignore-errors (funcall release)))))
            (handler-case
                (progn
                  ;; Registered before the identity is read, so that a file
                  ;; whose identity cannot be read is still closed on.
                  (register (lambda ()
                              (unlink-if-ours server)
                              (close-listener server)))
                  (multiple-value-bind (device inode) (file-identity path)
                    (unless device
                      (error "~A is not the file just bound there" path))
                    (setf (control-server-device server) device
                          (control-server-inode server) inode))
                  (call-start-step :bound)
                  (sb-posix:chmod path #o600)
                  (sb-bsd-sockets:socket-listen listener 8)
                  (call-start-step :listening)
                  (setf (control-server-thread server)
                        (sb-thread:make-thread (lambda () (serve-loop server))
                                               :name "orrery control"))
                  ;; Stop releases the listener and its file too, in its
                  ;; order: it replaces their release, which run after it
                  ;; would check the path with the listener already closed.
                  (setf releases (list (lambda () (stop-control-socket server))))
                  (call-start-step :serving)
                  server)
              (serious-condition (condition)
                (rollback)
                (fail "starting on ~A failed: ~A" path condition)))))))))
