;;;; The control socket in tests: a path of the test's own, a server on it, and
;;;; a client that cannot hang the run (SL-011 PHASE-06). The server reads its
;;;; deadlines and line limit when it starts, so a test gives them to the start
;;;; (STD-001), and the start binds them.

(in-package #:orrery/tests)

;;; Paths

(defun call-with-socket-path (function)
  "Call FUNCTION with a path for a socket in a fresh directory of mode 0700,
short enough for the 107-byte limit; delete the directory afterwards."
  (let ((directory (fresh-temporary-directory "oc")))
    (unwind-protect
         (progn
           (sb-posix:chmod (uiop:native-namestring directory) #o700)
           (funcall function (concatenate 'string (uiop:native-namestring directory)
                                          "s.sock")))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))

(defmacro with-socket-path ((path) &body body)
  "Run BODY with PATH bound as CALL-WITH-SOCKET-PATH gives it; nothing listens
there yet."
  `(call-with-socket-path (lambda (,path) ,@body)))

(defun path-identity (path)
  "The device and inode of the file at PATH, without following a link, as a
list; NIL when there is no such file."
  (handler-case (let ((status (sb-posix:lstat path)))
                  (list (sb-posix:stat-dev status) (sb-posix:stat-ino status)))
    (sb-posix:syscall-error () nil)))

;;; A server

(defun start-bounded-socket (path &key table (read-deadline 5) (write-deadline 5)
                                       (line-limit 65536) (call-timeout 5) (join-floor 2)
                                       (subscriber-limit 16) (queue-limit 1024))
  "Start a server on PATH with the bounds the test gives (generous by default),
and return it, or NIL after the report. TABLE is a table, or a function of no
arguments that returns one; by default, the table the session publishes. The
server reads the bounds now, here, so it is here that they are bound."
  (let ((*read-deadline* read-deadline)
        (*write-deadline* write-deadline)
        (*line-limit* line-limit)
        (*call-timeout* call-timeout)
        (*join-floor* join-floor)
        (*subscriber-limit* subscriber-limit)
        (*queue-limit* queue-limit))
    (apply #'start-control-socket :path path
           (when table
             (list :table (if (typep table 'table)
                              (constantly table)
                              table))))))

(defun call-with-control-socket (function &rest options)
  "Call FUNCTION with a server started on a fresh path as START-BOUNDED-SOCKET
starts it, given OPTIONS. Stop the server afterwards when it is still running."
  (with-socket-path (path)
    (let ((server (apply #'start-bounded-socket path options)))
      (unless server
        (error "The control socket did not start at ~A." path))
      (unwind-protect (funcall function server)
        (when (sb-thread:thread-alive-p (control-server-thread server))
          (stop-control-socket server))))))

(defmacro with-control-socket ((server &rest options) &body body)
  "Run BODY with SERVER bound to a control server on a path of its own, as
CALL-WITH-CONTROL-SOCKET describes; OPTIONS are START-BOUNDED-SOCKET's keys."
  `(call-with-control-socket (lambda (,server) ,@body) ,@options))

(defun call-capturing-report (function)
  "FUNCTION's value, then what it wrote to *ERROR-OUTPUT*, as two values."
  (let* ((value nil)
         (report (with-output-to-string (*error-output*)
                   (setf value (funcall function)))))
    (values value report)))

;;; Sockets of the test's own

(defun make-bound-socket (path &key listen)
  "A local stream socket the test bound at PATH, listening when LISTEN. The
caller closes it; the file stays until removed."
  (let ((socket (make-instance 'sb-bsd-sockets:local-socket :type :stream)))
    (handler-case (progn (sb-bsd-sockets:socket-bind socket path)
                         (when listen
                           (sb-bsd-sockets:socket-listen socket 5))
                         socket)
      (error (condition)
        (sb-bsd-sockets:socket-close socket)
        (error condition)))))

(defun stale-socket-file (path)
  "A socket file at PATH that nothing listens on: bound, then closed, never
unlinked."
  (sb-bsd-sockets:socket-close (make-bound-socket path)))

(defun connect-socket (path)
  "A local stream socket connected to PATH. Signal an error when it cannot be."
  (let ((socket (make-instance 'sb-bsd-sockets:local-socket :type :stream)))
    (handler-case (progn (sb-bsd-sockets:socket-connect socket path)
                         socket)
      (error (condition)
        (sb-bsd-sockets:socket-close socket)
        (error condition)))))

(defun connectable-p (path)
  "True when a connection to the socket at PATH is accepted by the kernel: it
is listening, whether or not anything accepts."
  (handler-case (let ((socket (connect-socket path)))
                  (sb-bsd-sockets:socket-close socket)
                  t)
    (error () nil)))

(defun call-with-connected-pair (function)
  "Call FUNCTION with the accepted and client ends of a connected local stream
socket pair; close both afterwards."
  (with-socket-path (path)
    (let ((listener (make-bound-socket path :listen t)))
      (unwind-protect
           (let ((client (connect-socket path)))
             (unwind-protect
                  (let ((accepted (sb-bsd-sockets:socket-accept listener)))
                    (unwind-protect (funcall function accepted client)
                      (ignore-errors (sb-bsd-sockets:socket-close accepted))))
               (ignore-errors (sb-bsd-sockets:socket-close client))))
        (sb-bsd-sockets:socket-close listener)))))

;;; A client

(defun call-with-socket-client (path function)
  "Call FUNCTION with a character stream connected to PATH; close it afterwards."
  (let ((socket (connect-socket path)))
    (unwind-protect
         (funcall function
                  (sb-bsd-sockets:socket-make-stream
                   socket :input t :output t :element-type 'character
                          :external-format :utf-8 :buffering :full))
      (ignore-errors (sb-bsd-sockets:socket-close socket)))))

(defmacro with-socket-client ((stream path) &body body)
  "Run BODY with STREAM connected to the socket at PATH."
  `(call-with-socket-client ,path (lambda (,stream) ,@body)))

(defun read-reply-line (stream &key (timeout 5))
  "The next line of STREAM, or NIL at end of input (or when the peer reset the
connection). Give up with an error after TIMEOUT seconds, so a wrong server
fails a test instead of hanging it."
  (handler-case (sb-sys:with-deadline (:seconds timeout)
                  (read-line stream nil nil))
    (stream-error () nil)
    (sb-sys:deadline-timeout ()
      (error "Nothing to read within ~A seconds." timeout))))

(defun socket-exchange (path line &key (timeout 5))
  "Send LINE and a newline to the socket at PATH and return the one line it
replies, or NIL when the server closes the connection without one."
  (with-socket-client (stream path)
    (write-line line stream)
    (finish-output stream)
    (read-reply-line stream :timeout timeout)))

(defun err-of (reply)
  "The error name of REPLY, or NIL for a success or no reply."
  (and (hash-table-p reply) (gethash "err" reply)))

(defun exchange (server line &key (timeout 5))
  "SERVER's reply to LINE over its socket, parsed; NIL when the server closed
the connection without one."
  (let ((text (socket-exchange (control-server-path server) line :timeout timeout)))
    (and text (com.inuoe.jzon:parse text))))

(defun client-thread (server line)
  "A thread that sends LINE to SERVER; its value is the reply, parsed, or NIL."
  (sb-thread:make-thread (lambda () (exchange server line :timeout 20))
                         :name "socket client"))

(defun thread-ended-p (thread &optional (timeout 10))
  "True when THREAD ends within TIMEOUT seconds."
  (not (eq :hung (sb-thread:join-thread thread :timeout timeout :default :hung))))

;;; A client that is not a character stream

(defun socket-octet-exchange (path octets &key (timeout 5))
  "Send OCTETS, a vector of octets, to the socket at PATH and return the one
line it replies as a string, or NIL when the server closes the connection
without one. Give up with an error after TIMEOUT seconds. The connection stays
open while the reply is read, for a request whose bytes are not text."
  (let ((socket (connect-socket path)))
    (unwind-protect
         (let ((stream (sb-bsd-sockets:socket-make-stream
                        socket :input t :output t
                               :element-type '(unsigned-byte 8)
                               :buffering :full)))
           (write-sequence octets stream)
           (finish-output stream)
           (handler-case
               (sb-sys:with-deadline (:seconds timeout)
                 (let ((line (make-array 64 :element-type '(unsigned-byte 8)
                                            :adjustable t :fill-pointer 0)))
                   (loop for octet = (read-byte stream nil nil)
                         while (and octet (/= octet 10))
                         do (vector-push-extend octet line))
                   (when (plusp (fill-pointer line))
                     (sb-ext:octets-to-string line :external-format :utf-8))))
             (stream-error () nil)
             (sb-sys:deadline-timeout ()
               (error "Nothing to read within ~A seconds." timeout))))
      (ignore-errors (sb-bsd-sockets:socket-close socket)))))

;;; What a connection holds

(defun socket-buffer-capacity ()
  "Bytes a local stream connection takes before a writer blocks, at most: the
writer's send buffer and the reader's receive buffer, measured on a connected
pair made here."
  (call-with-connected-pair
   (lambda (accepted client)
     (+ (sb-bsd-sockets:sockopt-send-buffer accepted)
        (sb-bsd-sockets:sockopt-receive-buffer client)))))

(defun request-line (name &rest arguments)
  "The request line for command NAME with ARGUMENTS (strings or integers)."
  (let ((request (make-hash-table :test 'equal)))
    (setf (gethash "cmd" request) name
          (gethash "args" request) (coerce arguments 'vector))
    (com.inuoe.jzon:stringify request)))

(defun succeeded-p (reply)
  "True when REPLY is a success."
  (and (hash-table-p reply) (nth-value 1 (gethash "ok" reply)) t))

(defun request-error-named-p (name result)
  (and (request-error-p result) (eq name (request-error-name result))))
