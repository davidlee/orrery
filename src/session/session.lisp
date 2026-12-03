(in-package #:orrery.session)

;;; Starting and stopping the WM thread, and reaching it from other threads.
;;;
;;; The WM thread blocks in wl_display_dispatch. Another thread changes WM
;;; state by posting a closure to the mailbox and sending manage_dirty;
;;; libwayland lets any thread send requests. river answers with manage_start,
;;; which wakes the WM thread to run the closure inside a manage sequence,
;;; the only place the protocol allows window management changes.

(defclass registry (wl-registry)
  ((globals :initform '() :accessor registry-globals))
  (:documentation "Records the globals the compositor advertises."))

(defmethod wl-registry-global ((registry registry) name interface version)
  (push (list interface name version) (registry-globals registry)))

(defun bind-global (registry interface class)
  "Bind the advertised global named INTERFACE to a new proxy of CLASS, at the
version advertised, capped at the version of the protocol XML."
  (destructuring-bind (&optional name version)
      (rest (assoc interface (registry-globals registry) :test #'string=))
    (unless name
      (error "The compositor does not offer ~A. Is it river, and is no other ~
              window manager running?" interface))
    (wl-registry-bind registry name (make-instance class :version version))))

(defun connect (display-name)
  "Connect to DISPLAY-NAME and bind window management. Return a WM."
  (let* ((display (wl-display-connect display-name))
         (registry (wl-display-get-registry display (make-instance 'registry))))
    (wl-display-roundtrip display)
    (make-instance 'wm
                   :display display
                   :display-name display-name
                   :manager (bind-global registry "river_window_manager_v1"
                                         'river-window-manager-v1)
                   :xkb-bindings (bind-global registry "river_xkb_bindings_v1"
                                              'river-xkb-bindings-v1))))

(defun run (wm)
  "The WM thread: dispatch events until river finishes with us."
  (unwind-protect
       (loop until (wm-finished-p wm)
             do (wl-display-dispatch (wm-display wm)))
    (river-xkb-bindings-v1-destroy (wm-xkb-bindings wm))
    (river-window-manager-v1-destroy (wm-manager wm))
    (wl-display-disconnect (wm-display wm))))

(defun start (&key (display (uiop:getenv "WAYLAND_DISPLAY")))
  "Manage the river session on Wayland DISPLAY from a new thread."
  (when *wm*
    (error "orrery is already running on ~A." (wm-display-name *wm*)))
  (let ((wm (connect display)))
    (setf *wm* wm
          (wm-thread wm) (sb-thread:make-thread #'run :name "orrery" :arguments (list wm)))
    wm))

(defun request-manage (wm)
  (river-window-manager-v1-manage-dirty (wm-manager wm))
  (wl-display-flush (wm-display wm)))

(defun refresh ()
  "Lay windows out again, for example after redefining the layout."
  (request-manage *wm*))

(defun stop (&key (timeout 5))
  "Ask river to end window management, and wait for the WM thread."
  (let ((wm *wm*))
    (when wm
      (unwind-protect
           (when (sb-thread:thread-alive-p (wm-thread wm))
             (river-window-manager-v1-stop (wm-manager wm))
             (wl-display-flush (wm-display wm))
             (sb-thread:join-thread (wm-thread wm) :default nil :timeout timeout))
        (setf *wm* nil)))))

(defun call-in-wm (function &key (timeout 5))
  "Call FUNCTION on the WM thread during the next manage sequence and return
its values. An error FUNCTION signals is signalled again in the caller."
  (let ((wm *wm*))
    (if (eq sb-thread:*current-thread* (wm-thread wm))
        (funcall function)
        (let ((done (sb-thread:make-semaphore :name "orrery call"))
              (outcome nil))
          (post (wm-mailbox wm)
                (lambda ()
                  (setf outcome (handler-case (cons :values (multiple-value-list (funcall function)))
                                  (error (condition) (cons :error condition))))
                  (sb-thread:signal-semaphore done)))
          (request-manage wm)
          (unless (sb-thread:wait-on-semaphore done :timeout timeout)
            (error "The WM thread did not answer within ~D seconds." timeout))
          (destructuring-bind (kind . payload) outcome
            (ecase kind
              (:values (values-list payload))
              (:error (error payload))))))))

(defun spawn (command)
  "Run the shell COMMAND as a client of the managed river session."
  (uiop:launch-program
   (list "env" (format nil "WAYLAND_DISPLAY=~A" (wm-display-name *wm*)) "sh" "-c" command)))
