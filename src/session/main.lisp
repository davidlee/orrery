(in-package #:orrery.session)

;;; orrery as the session's window manager: river's init command runs
;;; scripts/session.lisp, which calls MAIN. MAIN starts slynk first when river
;;; configures a port, so Emacs can attach even if what follows hangs
;;; (QUE-001); the init file is where a user sets the style and keymaps.

(defun call-reporting-failure (what function)
  "Call FUNCTION and answer its value. A serious condition it signals is
reported on *ERROR-OUTPUT* as WHAT failing, not signalled, and NIL answered:
the session goes on without it."
  (handler-case (funcall function)
    (serious-condition (condition)
      (format *error-output* "~&orrery: ~A failed: ~A~%" what condition))))

(defun slynk-port (value)
  "The port VALUE, ORRERY_SLYNK_PORT's value, configures for slynk, or NIL when
VALUE is unset or empty. Signal an error if VALUE is not a TCP port number."
  (unless (or (null value) (string= value ""))
    (let ((port (parse-integer value)))
      (check-type port (integer 1 65535))
      port)))

(defun start-slynk (&key (port-value (uiop:getenv "ORRERY_SLYNK_PORT"))
                         (asd (uiop:xdg-data-home "sly/slynk/slynk.asd")))
  "Start slynk on localhost at the port PORT-VALUE configures, if any, loading
it from ASD, the user's SLY install, so its version matches the Emacs side. A
failure is reported, not signalled."
  (call-reporting-failure
   "starting slynk"
   (lambda ()
     (let ((port (slynk-port port-value)))
       (when port
         (asdf:load-asd asd)
         (asdf:load-system "slynk")
         (uiop:symbol-call '#:slynk '#:create-server :port port :dont-close t))))))

(defun init-file ()
  (uiop:xdg-config-home "orrery/init.lisp"))

(defun record-init-file-load (wm)
  "Record the present time as the one at which the init file last loaded
completely, in the manage sequence this asks of WM; do nothing when WM is NIL or
has stopped."
  (when wm
    (let ((loaded (clock-instant)))
      (post-to-manage wm (lambda () (setf (wm-config-loaded wm) loaded))))))

(defun load-init-file (&optional (path (init-file)))
  "Load PATH, if it exists, in CL-USER. A failure in it is reported on
*ERROR-OUTPUT*, not signalled: the forms before it have run, and the session
goes on without the rest. A load that completes is recorded in the running WM,
if any (RECORD-INIT-FILE-LOAD); one that fails is not."
  (when (probe-file path)
    (when (call-reporting-failure (uiop:native-namestring path)
                                  (lambda ()
                                    (let ((*package* (find-package '#:cl-user)))
                                      (load path))))
      (record-init-file-load *wm*))))

(defun start-restored (path session &key (display (uiop:getenv "WAYLAND_DISPLAY"))
                                     (delay 1))
  "Start the WM for the river session on DISPLAY, restoring what was saved at
PATH for SESSION: start the saver for PATH, read the file, and start the WM
held, with what was read and with the saver subscribed, so a failed restore
marks the file to be set aside. A NIL PATH starts a held WM with no saver and
reads nothing. A start that signals a serious condition stops the saver first,
so the caller sees that condition and no saver thread outlives the call.
Answers (values wm saver). The hold is released by RELEASE-RESTORE-HOLD."
  (let* ((saver (and path (start-saver :path path :session session :delay delay)))
         (set-aside (and saver (lambda () (saver-set-aside saver))))
         (saved (and path (read-restart-state path session set-aside)))
         (wm (handler-bind ((serious-condition
                             (lambda (condition)
                               (declare (ignore condition))
                               (when saver (stop-saver saver)))))
               (start :display display
                      :restore saved
                      :hold t
                      :subscribers (and saver (list (saver-subscriber saver)))
                      :on-restore-failed set-aside))))
    (values wm saver)))

(defun main ()
  "Start slynk if ORRERY_SLYNK_PORT is set, then manage the river session on
$WAYLAND_DISPLAY until river finishes with orrery, skipping errors in event
handlers, then exit. The WM starts held, restoring the saved state the session
has, if any; the hold is released once the init file has loaded, so no window
is adopted before then. The control socket starts after the WM and before the
init file, so a command the init file defines is reachable at once, and stops
once the WM thread has ended, or as MAIN unwinds (a SIGTERM, say), so the socket
file goes either way. The saver stops before the socket. The exit tells river
no window manager is running."
  (setf *skip-wm-errors* t)
  (start-slynk)
  (multiple-value-bind (path session) (restart-store)
    (multiple-value-bind (wm saver) (start-restored path session)
      (let ((server (call-reporting-failure "starting the control socket"
                                            #'start-control-socket)))
        (unwind-protect
             (progn
               (format *error-output* "~&orrery: managing ~A~%" (wm-display-name wm))
               (load-init-file)
               (release-restore-hold wm)
               (sb-thread:join-thread (wm-thread wm) :default nil))
          (when saver
            (stop-saver saver))
          (when server
            (stop-control-socket server)))
        (sb-ext:exit :code (if (wm-finished-p wm) 0 1) :timeout 2)))))
