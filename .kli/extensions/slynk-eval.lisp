;;;; Evaluate forms in a remote SLYNK image over its native wire protocol.

(defconstant +slynk-frame-limit+ (* 1024 1024))

(defun slynk-octets (string)
  (sb-ext:string-to-octets string :external-format :utf-8))

(defun slynk-string (octets)
  (sb-ext:octets-to-string octets :external-format :utf-8))

(defun read-slynk-octets (stream length)
  (let ((octets (make-array length :element-type '(unsigned-byte 8))))
    (loop for start = 0 then end
          for end = (read-sequence octets stream :start start)
          when (= end length) return octets
          when (= end start) do (error "SLYNK closed the connection mid-frame."))))

(defun write-slynk-frame (stream payload)
  (let ((octets (slynk-octets payload)))
    (when (> (length octets) +slynk-frame-limit+)
      (error "SLYNK request is larger than ~:D bytes." +slynk-frame-limit+))
    (write-sequence (slynk-octets (format nil "~6,'0X" (length octets))) stream)
    (write-sequence octets stream)
    (finish-output stream)))

(defun read-slynk-frame (stream)
  (let* ((header (slynk-string (read-slynk-octets stream 6)))
         (length (parse-integer header :radix 16)))
    (when (> length +slynk-frame-limit+)
      (error "SLYNK response frame is larger than ~:D bytes." +slynk-frame-limit+))
    (slynk-string (read-slynk-octets stream length))))

(defun read-slynk-event (stream)
  (let ((*read-eval* nil))
    (multiple-value-bind (event end)
        (read-from-string (read-slynk-frame stream))
      (declare (ignore end))
      event)))

(defun slynk-result (reply)
  (destructuring-bind (status &optional value) reply
    (ecase status
      (:ok
       (destructuring-bind (output printed-value) value
         (cond ((zerop (length output)) printed-value)
               ((zerop (length printed-value)) output)
               (t (format nil "~A~&=> ~A" output printed-value)))))
      (:abort
       (error "Remote evaluation aborted~@[: ~A~]." value)))))

(defun call-slynk (form package host port timeout)
  (let ((socket (usocket:socket-connect host port
                                        :element-type '(unsigned-byte 8)
                                        :timeout timeout)))
    (unwind-protect
         (sb-ext:with-timeout timeout
           (let* ((stream (usocket:socket-stream socket))
                  (request-id 1)
                  (request (format nil
                                   "(:emacs-rex (slynk:eval-and-grab-output ~S) ~S t ~D)"
                                   form package request-id)))
             (write-slynk-frame stream request)
             (loop for event = (read-slynk-event stream)
                   do (cond
                        ((and (consp event)
                              (eq (first event) :return)
                              (eql (third event) request-id))
                         (return (slynk-result (second event))))
                        ((and (consp event) (eq (first event) :debug))
                         (error "Remote evaluation entered the debugger."))))))
      (usocket:socket-close socket))))

(defun slynk-tool-error (condition)
  (kli/ext:make-tool-result
   :content (list (kli/ext:make-tool-text-content
                   (format nil "SLYNK evaluation failed: ~A" condition)))
   :error-p t))

(defextension slynk-eval
  (:provides
   (tool slynk-eval
     :label "SLYNK Eval"
     :description "Evaluate Common Lisp in a SLYNK image. Defaults to Orrery at 127.0.0.1:4008. Orrery WM state is thread-owned: wrap every state read or mutation in (orrery:call-in-wm (lambda () ...))."
     :parameters '(:object
                   (:form :string)
                   (:package :string :optional t)
                   (:host :string :optional t)
                   (:port :integer :optional t)
                   (:timeout :integer :optional t))
     :runner (lambda (tool parameters context &key call-id on-update)
               (declare (ignore tool context call-id on-update))
               (handler-case
                   (call-slynk
                    (kli/ext:tool-parameter parameters :form)
                    (or (kli/ext:tool-parameter parameters :package)
                        "COMMON-LISP-USER")
                    (or (kli/ext:tool-parameter parameters :host)
                        "127.0.0.1")
                    (or (kli/ext:tool-parameter parameters :port) 4008)
                    (or (kli/ext:tool-parameter parameters :timeout) 10))
                 (condition (condition)
                   (slynk-tool-error condition)))))))
