(in-package #:orrery.session)

;;; orrery as the session's window manager: river's init command runs
;;; scripts/session.lisp, which calls RUN-SESSION and so MAIN. MAIN starts slynk
;;; first when river configures a port, so Emacs can attach even if what follows
;;; hangs (QUE-001); the init file is where a user sets the style and keymaps.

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
  (call-contained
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
completely, in the manage sequence this asks of WM (POST-NOW: a lifecycle post, made
at once even inside a unit); do nothing when WM is NIL or has stopped."
  (when wm
    (let ((loaded (clock-instant)))
      (post-now wm (lambda () (setf (wm-config-loaded wm) loaded))))))

(defun load-init-file (&optional (path (init-file)))
  "Load PATH, if it exists, in CL-USER. A failure in it is reported (CALL-CONTAINED: the
sink, the error log and stderr), not signalled: the forms before it have run, and the session
goes on without the rest. A load that completes is recorded in the running WM,
if any (RECORD-INIT-FILE-LOAD); one that fails is not."
  (when (probe-file path)
    (when (call-contained (uiop:native-namestring path)
                          (lambda ()
                            (let ((*package* (find-package '#:cl-user)))
                              (load path))))
      (record-init-file-load *wm*))))

(defun start-restored (path session &key (display (uiop:getenv "WAYLAND_DISPLAY"))
                                     (delay 1) on-ready)
  "Start the WM for the river session on DISPLAY, restoring what was saved at
PATH for SESSION: start the saver for PATH, read the file, and start the WM
held, with what was read, with SESSION's token for the feed and with the saver
subscribed, so a failed restore marks the file to be set aside; ON-READY is START's. A NIL PATH starts a held
WM with no saver and reads nothing. A start that signals a serious condition stops the saver first,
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
                      :river-session (session-token session)
                      :restore saved
                      :hold t
                      :subscribers (and saver (list (saver-subscriber saver)))
                      :on-restore-failed set-aside
                      :on-ready on-ready))))
    (values wm saver)))

(defvar *shutdown-claimed* nil
  "True once one path has taken the right to end the process: CLAIM-SHUTDOWN.")

(defvar *main-thread* nil
  "The thread MAIN runs on, once it has installed the ways to end the process.")

(defvar *main-wm* nil
  "The WM MAIN manages: what the exit code reports, after *WM* is cleared.")

(defun claim-shutdown ()
  "Take the shutdown claim, by compare-and-swap. True for the one caller that
took it; everyone after finds it taken, and leaves the ending to that path."
  (null (sb-ext:compare-and-swap (symbol-value '*shutdown-claimed*) nil t)))

(defun ignore-sigterm ()
  "Ignore SIGTERM from now on: a second one cannot cut a shutdown short."
  (sb-sys:enable-interrupt sb-unix:sigterm :ignore))

(defun exit-code (wm)
  "The process's exit code for WM: 0 when river finished with it, else 1, so
that the init loop starts a fresh orrery."
  (if (wm-finished-p wm) 0 1))

(defun exit-process ()
  "End the process, unless a path already has: take the shutdown claim, and exit
with the code MAIN's WM gives. Called on MAIN's thread only, so that the exit
unwinds MAIN's stack and runs its cleanup before any other thread is killed."
  (when (claim-shutdown)
    (sb-ext:exit :code (exit-code *main-wm*) :timeout 2)))

(defun request-process-exit ()
  "Ask for the process to end, as MAIN ends it: EXIT-PROCESS on MAIN's thread,
here when this is that thread, by interrupt otherwise. Returns at once. This is
*STRANDED-STOP-HOOK* and what SIGTERM calls; a no-op once the claim is taken."
  (if (eq sb-thread:*current-thread* *main-thread*)
      (exit-process)
      (sb-thread:interrupt-thread *main-thread* #'exit-process)))

(defun handle-sigterm (signal info context)
  "SIGTERM's handler under MAIN: ignore any further SIGTERM, then request the
process to end. It does not wrap SBCL's own, which would exit on whatever thread
the signal reached."
  (declare (ignore signal info context))
  (ignore-sigterm)
  (request-process-exit))

(defun install-process-exit (wm)
  "From MAIN's thread, make REQUEST-PROCESS-EXIT end the process for WM: record
the thread and WM, make it the stranded-stop hook and SIGTERM's handler."
  (setf *main-thread* sb-thread:*current-thread*
        *main-wm* wm
        *stranded-stop-hook* #'request-process-exit)
  (sb-sys:enable-interrupt sb-unix:sigterm #'handle-sigterm))

(defconstant +stderr+ 2 "The descriptor of standard error.")

(defun write-session-line (descriptor control &rest arguments)
  "Write \"orrery: \" and CONTROL, formatted with ARGUMENTS, as a line of
DESCRIPTOR: a line that whoever runs the session acts on. It is one write, which a
pipe keeps whole, and starts with a newline, which ends a line that another thread
is in the middle of. *ERROR-OUTPUT* would not do: it has no lock, and mixes what
threads print at once."
  (let ((line (sb-ext:string-to-octets
               (format nil "~%orrery: ~?~%" control arguments)
               :external-format :utf-8)))
    (sb-sys:with-pinned-objects (line)
      (sb-posix:write descriptor (sb-sys:vector-sap line) (length line)))))

(defun announce-managing (descriptor)
  "A function of the WM that writes \"orrery: managing <display>\" to DESCRIPTOR.
START-RESTORED's ON-READY for MAIN: river has then processed the binds, so a
watcher that reads the line may rely on it."
  (lambda (wm)
    (write-session-line descriptor "managing ~A" (wm-display-name wm))))

(defun announce-startup-complete (wm descriptor)
  "Write \"orrery: startup-complete\" to DESCRIPTOR, unless WM has stopped or is
stopping. MAIN posts this once the init file has returned."
  (when (wm-running-p wm)
    (write-session-line descriptor "startup-complete")))

(defun main ()
  "Start slynk if ORRERY_SLYNK_PORT is set, then manage the river session on
$WAYLAND_DISPLAY until river finishes with orrery, skipping errors in event
handlers, then exit. The WM starts held, restoring the saved state the session
has, if any; the hold is released once the init file has loaded, so no window
is adopted before then, and a line then says that startup is complete, unless
the init file stopped orrery. The project registry loads in the background from
then on, by the settings the init file left, and nothing waits for it. The control
socket starts after the WM and before the init file, so a command the init file
defines is reachable at once, and stops once the WM thread has ended, or as MAIN
unwinds, so the socket file goes either way. The saver stops before the socket,
and projects being published are waited for last. The exit tells river no window
manager is running.

MAIN alone ends the process (REQUEST-PROCESS-EXIT), so that this cleanup runs
whichever way the end comes: river finishing, a SIGTERM, or a stop that
outlived its deadline, which exits 1. The cleanup begins by taking the shutdown
claim and ignoring SIGTERM, and the transition into it cannot be interrupted, so
a request that arrives in or after it does nothing."
  (setf *skip-wm-errors* t)
  (start-slynk)
  (multiple-value-bind (path session) (restart-store)
    (multiple-value-bind (wm saver)
        (start-restored path session :on-ready (announce-managing +stderr+))
      (let ((server (call-contained "starting the control socket"
                                       #'start-control-socket)))
        (install-process-exit wm)
        (sb-sys:without-interrupts
          (unwind-protect
               (sb-sys:with-local-interrupts
                 (load-init-file)
                 (request-initial-project-load wm)
                 (release-restore-hold wm)
                 (post-now wm (lambda () (announce-startup-complete wm +stderr+)))
                 (sb-thread:join-thread (wm-thread wm) :default nil))
            (claim-shutdown)
            (ignore-sigterm)
            (sb-sys:with-local-interrupts
              (when saver
                (stop-saver saver))
              (when server
                (stop-control-socket server))
              (close-project-host (wm-project-host wm)))))
        (sb-ext:exit :code (exit-code wm) :timeout 2)))))

(defun run-session ()
  "The start of a session, however orrery was loaded: remove the control socket
file a crash left, which orrery's own start never does (DEC-426), then run MAIN."
  (remove-stale-control-socket)
  (main))
