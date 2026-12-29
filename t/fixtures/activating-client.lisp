(in-package #:orrery/tests)

;;; A gated xdg-shell client (SL-052 design § Tests by layer, River tests): one
;;; toplevel of 1x1 on a connection of its own, as CALL-WITH-VIRTUAL-POINTER's
;;; client is, that sends xdg_activation_v1.activate only when the test asks. A
;;; real client cannot be gated, and what it does with a token and when is its
;;; own affair.
;;;
;;; One thread owns the connection. It waits in poll(2) for river's events or
;;; for the test's requests, so it answers configures and pings however long the
;;; test waits elsewhere, and nothing else ever dispatches the connection. Every
;;; object is made before that thread starts: the bindings' table of proxies has
;;; no lock.

(defparameter *activator-timeout* 5
  "Seconds the client's thread has to do what a test asks, or to end. A guard
against a hang only.")

(defstruct (activator (:constructor %make-activator (connection)))
  "An activating client: its CONNECTION and protocol objects; SIZE, the
\(width . height) of the last configure it completed, river's 0 x 0 while it may
choose; ERROR, the condition that ended its thread, or NIL; and its thread, with
the requests the test posted to it and the pipe that wakes it."
  connection activation surface xdg-surface toplevel buffer wm-base
  (size nil)
  (pending '(0 . 0))                    ; the toplevel configure not yet acked
  (error nil)
  (thread nil)
  (lock (sb-thread:make-mutex :name "orrery test client"))
  (requests '())                        ; thunks, newest first
  (stopping nil)
  (wake-read nil)
  (wake-write nil))

;;; What river sends, on the client's thread. Each proxy knows its client, so
;;; no method here touches another client of the same interface.

(defclass activator-wm-base (xdg:xdg-wm-base) ())

(defclass activator-xdg-surface (xdg:xdg-surface)
  ((owner :initarg :owner :reader owner)))

(defclass activator-toplevel (xdg:xdg-toplevel)
  ((owner :initarg :owner :reader owner)))

(defmethod xdg:xdg-wm-base-ping ((wm-base activator-wm-base) serial)
  (xdg:xdg-wm-base-pong wm-base serial))

(defmethod xdg:xdg-toplevel-configure ((toplevel activator-toplevel) width height states)
  (declare (ignore states))
  (setf (activator-pending (owner toplevel)) (cons width height)))

(defun show-buffer (client)
  "Attach, damage and commit CLIENT's one buffer."
  (let ((surface (activator-surface client)))
    (wl:wl-surface-attach surface (activator-buffer client) 0 0)
    (wl:wl-surface-damage-buffer surface 0 0 1 1)
    (wl:wl-surface-commit surface)))

(defmethod xdg:xdg-surface-configure ((xdg-surface activator-xdg-surface) serial)
  (let ((client (owner xdg-surface)))
    (xdg:xdg-surface-ack-configure xdg-surface serial)
    (show-buffer client)
    (setf (activator-size client) (activator-pending client))))

;;; The thread

(cffi:defcstruct poll-slot
  (fd :int)
  (events :short)
  (revents :short))

(defun await-input (&rest descriptors)
  "Block until one of DESCRIPTORS has input or has failed; answer, for each,
whether it has."
  (let ((count (length descriptors)))
    (cffi:with-foreign-object (slots '(:struct poll-slot) count)
      (loop for descriptor in descriptors
            for index from 0
            for slot = (cffi:mem-aptr slots '(:struct poll-slot) index)
            do (setf (cffi:foreign-slot-value slot '(:struct poll-slot) 'fd) descriptor
                     (cffi:foreign-slot-value slot '(:struct poll-slot) 'events) 1)) ; POLLIN
      (loop while (minusp (cffi:foreign-funcall "poll" :pointer slots
                                                       :unsigned-long count :int -1 :int)))
      (loop for index below count
            collect (plusp (cffi:foreign-slot-value
                            (cffi:mem-aptr slots '(:struct poll-slot) index)
                            '(:struct poll-slot) 'revents))))))

(defun drain-pipe (descriptor)
  "Read what waits on DESCRIPTOR, a pipe's read end."
  (cffi:with-foreign-object (bytes :char 64)
    (cffi:foreign-funcall "read" :int descriptor :pointer bytes :unsigned-long 64 :long)))

(defun run-activator (client)
  "Dispatch CLIENT's connection and run what is posted to it until told to stop.
A protocol error or a lost connection ends it, noted in ACTIVATOR-ERROR."
  (handler-case
      (let* ((connection (activator-connection client))
             (socket (cffi:foreign-funcall "wl_display_get_fd"
                                           :pointer (wl-core:pointer connection) :int)))
        (loop until (activator-stopping client)
              do (destructuring-bind (from-river from-test)
                     (await-input socket (activator-wake-read client))
                   (when from-river
                     ;; A roundtrip, which always returns: a dispatch would
                     ;; block on input that queues no event.
                     (wl:wl-display-roundtrip connection))
                   (when from-test
                     (drain-pipe (activator-wake-read client))
                     (mapc #'funcall
                           (reverse (sb-thread:with-mutex ((activator-lock client))
                                      (shiftf (activator-requests client) '()))))))
                 (wl:wl-display-flush connection)))
    (error (condition)
      (setf (activator-error client) condition))))

(defun activator-call (client function)
  "Call FUNCTION on CLIENT's thread and answer its value; signal when the thread
does not answer in time."
  (let ((done (sb-thread:make-semaphore :name "orrery test client call"))
        (value nil))
    (sb-thread:with-mutex ((activator-lock client))
      (push (lambda ()
              (setf value (funcall function))
              (sb-thread:signal-semaphore done))
            (activator-requests client)))
    (cffi:with-foreign-object (byte :char)
      (cffi:foreign-funcall "write" :int (activator-wake-write client)
                                    :pointer byte :unsigned-long 1 :long))
    (unless (sb-thread:wait-on-semaphore done :timeout *activator-timeout*)
      (error "The test client did not answer~@[: ~A~]." (activator-error client)))
    value))

(defun activator-activate (client token)
  "Send xdg_activation_v1.activate for CLIENT's window with TOKEN."
  (activator-call client
                  (lambda ()
                    (xa:xdg-activation-v1-activate (activator-activation client) token
                                                   (activator-surface client)))))

(defun activator-roundtrip (client)
  "Wait until river has handled all CLIENT sent. Signal when the connection has
failed, as after a protocol error."
  (activator-call client (lambda () (wl:wl-display-roundtrip (activator-connection client)))))

;;; Setting up and tearing down

(defun make-activator-objects (client min-size)
  "Bind the globals and make CLIENT's toplevel of app id \"activating-client\", its
minimum size MIN-SIZE, (width . height), or unset when NIL, ending with its
initial, bufferless commit, which river answers with a configure."
  (let* ((connection (activator-connection client))
         (registry (wl:wl-display-get-registry connection
                                               (make-instance 'orrery.session::registry))))
    (wl:wl-display-roundtrip connection)
    (flet ((bind (name class)
             (orrery.session::bind-global registry name class)))
      (let* ((compositor (bind "wl_compositor" 'wl:wl-compositor))
             (pixels (bind "wp_single_pixel_buffer_manager_v1"
                           'spb:wp-single-pixel-buffer-manager-v1))
             (wm-base (bind "xdg_wm_base" 'activator-wm-base))
             (surface (wl:wl-compositor-create-surface compositor (make-instance 'wl:wl-surface)))
             (xdg-surface (xdg:xdg-wm-base-get-xdg-surface
                           wm-base (make-instance 'activator-xdg-surface :owner client) surface))
             (toplevel (xdg:xdg-surface-get-toplevel
                        xdg-surface (make-instance 'activator-toplevel :owner client))))
        (setf (activator-activation client) (bind "xdg_activation_v1" 'xa:xdg-activation-v1)
              (activator-wm-base client) wm-base
              (activator-surface client) surface
              (activator-xdg-surface client) xdg-surface
              (activator-toplevel client) toplevel
              (activator-buffer client)
              (spb:wp-single-pixel-buffer-manager-v1-create-u32-rgba-buffer
               pixels (make-instance 'wl:wl-buffer) 0 0 0 #xffffffff))
        (xdg:xdg-toplevel-set-app-id toplevel "activating-client")
        (when min-size
          (xdg:xdg-toplevel-set-min-size toplevel (car min-size) (cdr min-size)))
        (wl:wl-surface-commit surface)
        (wl:wl-display-flush connection)))))

(defun start-activator (client)
  "Start CLIENT's thread, woken through a pipe of its own."
  (multiple-value-bind (read write) (sb-posix:pipe)
    (setf (activator-wake-read client) read
          (activator-wake-write client) write
          (activator-thread client)
          (sb-thread:make-thread #'run-activator :arguments (list client)
                                                 :name "orrery test client"))))

(defun stop-activator (client)
  "End CLIENT's thread, if it started, then close what it had."
  (let ((thread (activator-thread client)))
    (when thread
      (when (sb-thread:thread-alive-p thread)
        (ignore-errors
         (activator-call client (lambda () (setf (activator-stopping client) t)))))
      (when (eq :hung (sb-thread:join-thread thread :timeout *activator-timeout* :default :hung))
        (sb-thread:terminate-thread thread))
      (sb-posix:close (activator-wake-read client))
      (sb-posix:close (activator-wake-write client)))
    ;; The thread is gone, so the test's thread may destroy what it dispatched.
    (when (activator-buffer client)
      (xdg:xdg-toplevel-destroy (activator-toplevel client))
      (xdg:xdg-surface-destroy (activator-xdg-surface client))
      (wl:wl-surface-destroy (activator-surface client))
      (wl:wl-buffer-destroy (activator-buffer client))
      (xa:xdg-activation-v1-destroy (activator-activation client))
      (xdg:xdg-wm-base-destroy (activator-wm-base client)))
    (wl:wl-display-disconnect (activator-connection client))))

(defun call-with-activating-client (display function &key min-size)
  "Connect an activating client to DISPLAY, whose window river is offered at
once, its minimum size MIN-SIZE when given, (width . height), and call FUNCTION
with it; end it and disconnect on every exit."
  (let ((client (%make-activator (wl:wl-display-connect display))))
    (unwind-protect
         (progn (make-activator-objects client min-size)
                (start-activator client)
                (funcall function client))
      (stop-activator client))))

(defmacro with-activating-client ((client display &key min-size) &body body)
  "Run BODY with CLIENT an activating client of DISPLAY. See
CALL-WITH-ACTIVATING-CLIENT."
  `(call-with-activating-client ,display (lambda (,client) ,@body) :min-size ,min-size))
