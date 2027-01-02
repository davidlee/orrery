(in-package #:orrery.session)

;;; Starting and stopping the WM thread, and reaching it from other threads.
;;;
;;; The WM thread blocks in wl_display_dispatch. Another thread changes WM
;;; state by posting a closure to the mailbox and sending manage_dirty;
;;; libwayland lets any thread send requests. river answers with manage_start,
;;; which wakes the WM thread to run the closure inside a manage sequence,
;;; the only place the protocol allows window management changes.

(define-condition not-running (error)
  ()
  (:report
   "orrery is not running: start it, or start it again after river ended the session."))

(define-condition no-answer (error)
  ((timeout :initarg :timeout :reader no-answer-timeout))
  (:report (lambda (condition stream)
             (format stream "The WM thread did not start the call within ~A seconds; ~
                             it was abandoned and will not run."
                     (no-answer-timeout condition)))))

(define-condition still-running (error)
  ()
  (:report
   "The WM thread is still running, and still holds river's one window manager binding: a new orrery cannot start until it ends."))

(defvar *stranded-stop-hook* nil
  "NIL, or a function of no arguments that STOP calls when the WM thread has
not ended by its deadline, in place of signalling STILL-RUNNING. main sets it to
end the process, which ends the thread; a REPL start leaves it NIL.")

(define-condition call-unwound (error)
  ()
  (:report "The call on the WM thread left without returning or signalling an error, for example through a restart."))

(defclass registry (wl-registry)
  ((globals :initform '() :accessor registry-globals))
  (:documentation "Records the globals the compositor advertises."))

(defmethod wl-registry-global ((registry registry) name interface version)
  (push (list interface name version) (registry-globals registry)))

(defun bind-advertised-global (registry global class)
  "Bind GLOBAL, an advertised global (INTERFACE NAME VERSION), to a new proxy of
CLASS at its version, capped at the protocol XML's; answer the proxy, or NIL when
GLOBAL is NIL."
  (when global
    (destructuring-bind (interface name version) global
      (declare (ignore interface))
      (let ((proxy (make-instance class :version version)))
        (wl-registry-bind registry name proxy)
        proxy))))

(defun bind-global (registry interface class &key (if-absent :error))
  "Bind the advertised global named INTERFACE to a new proxy of CLASS, at the
version advertised, capped at the version of the protocol XML. When the
compositor does not offer it, signal an error when IF-ABSENT is :ERROR; return
NIL when it is NIL."
  (or (bind-advertised-global registry
                              (find interface (registry-globals registry)
                                    :key #'first :test #'string=)
                              class)
      (ecase if-absent
        (:error (error "The compositor does not offer ~A. Is it river, and is ~
                        no other window manager running?" interface))
        ((nil) nil))))

(defun bind-named (registry name class)
  "Bind the advertised global with numeric NAME to a new proxy of CLASS at its
advertised version, capped at the protocol XML's; NIL when the registry holds no
such name."
  (bind-advertised-global
   registry
   (find name (registry-globals registry) :key #'second)
   class))

(defun release-global (proxy)
  "Release PROXY, a bound global, by its destructor request. wl_compositor has
one from version 7 and wl_shm from version 2; bound at a lower version, they are
destroyed on the client side only. wp_viewporter, ext_idle_notifier_v1 and
wp_single_pixel_buffer_manager_v1 send their destroy requests."
  (typecase proxy
    (wl-compositor (release-proxy proxy 7 #'wl-compositor-release))
    (wl-shm (release-proxy proxy 2 #'wl-shm-release))
    (wp-viewporter (wp-viewporter-destroy proxy))
    (ext-idle-notifier-v1 (ext-idle-notifier-v1-destroy proxy))
    (wp-single-pixel-buffer-manager-v1
     (wp-single-pixel-buffer-manager-v1-destroy proxy))
    (t (wayland-destroy proxy))))

;; Defined in projects.lisp, after this file; NOTINLINE since a structure's
;; constructor would else be open-coded from there on, which warns.
(declaim (ftype function make-project-host retire-project-host close-project-host)
         (notinline make-project-host))

(defun connect (display-name &rest wm-initargs)
  "Connect to DISPLAY-NAME and bind window management, layer shell when river
offers it, activation when it does, and what chrome needs. Pass WM-INITARGS to
the WM, which is what START gives its restore, hold, subscribers, and
failed-restore call. Return a WM. If a global cannot be bound, release those
bound, and the connection."
  (let ((display (wl-display-connect display-name))
        (bound '())
        (connected nil))
    (unwind-protect
         (let ((registry (wl-display-get-registry display (make-instance 'registry))))
           (wl-display-roundtrip display)
           (flet ((bind (&rest arguments)
                    (let ((proxy (apply #'bind-global registry arguments)))
                      (when proxy (push proxy bound))
                      proxy)))
             (prog1 (apply #'make-instance 'wm
                           :display display
                           :display-name display-name
                           :manager (bind "river_window_manager_v1"
                                          'river-window-manager-v1)
                           :global-binder (lambda (name class)
                                            (bind-named registry name class))
                           :xkb-bindings (bind "river_xkb_bindings_v1"
                                               'river-xkb-bindings-v1)
                           ;; Optional: without it wheels cannot be bound
                           ;; (stock river).
                           :axis-bindings (bind "river_axis_bindings_v1"
                                                'river-axis-bindings-v1
                                                :if-absent nil)
                           ;; Optional: without it no token is minted and
                           ;; nothing is held (stock river).
                           :activation-manager (bind "river_activation_manager_v1"
                                                     'river-activation-manager-v1
                                                     :if-absent nil)
                           ;; Optional: without it river closes layer
                           ;; surfaces, and orrery still runs.
                           :layer-shell (bind "river_layer_shell_v1"
                                              'river-layer-shell-v1
                                              :if-absent nil)
                           ;; Optional: without it bars show no contexts
                           ;; (river before 0.6).
                           :workspace-manager (bind "river_workspace_manager_v1"
                                                    'river-workspace-manager-v1
                                                    :if-absent nil)
                           ;; Optional: without it the feed does not say
                           ;; whether the user is idle.
                           :idle-notifier (bind "ext_idle_notifier_v1"
                                                'ext-idle-notifier-v1
                                                :if-absent nil)
                           ;; Optional: without either, the pad dim uses
                           ;; wl_shm rather than one pixel scaled.
                           :viewporter (bind "wp_viewporter"
                                             'wp-viewporter
                                             :if-absent nil)
                           :single-pixel-buffers
                           (bind "wp_single_pixel_buffer_manager_v1"
                                 'wp-single-pixel-buffer-manager-v1
                                 :if-absent nil)
                           :compositor (bind "wl_compositor" 'wl-compositor)
                           :shm (bind "wl_shm" 'wl-shm)
                           :project-host (make-project-host)
                           wm-initargs)
               (setf connected t))))
      (unless connected
        (mapc #'release-global bound)
        (wl-display-disconnect display)))))

;;; The threads beside the WM thread: the wake service, the saver, the event
;;; subscribers.

(defun make-reporting-thread (name function)
  "Start a thread called NAME that calls FUNCTION and reports to the stream that
is *ERROR-OUTPUT* now: a new thread would see the global value, not its
starter's. What FUNCTION signals is FUNCTION's to handle."
  (let ((error-output *error-output*))
    (sb-thread:make-thread
     (lambda ()
       (let ((*error-output* error-output))
         (funcall function)))
     :name name)))

;;; Other threads send to river through the WM's gate. The WM thread closes it
;;; when it stops dispatching, before it destroys the proxies and disconnects
;;; the display, so no send can use them after they are freed.
;;;
;;; orrery is running while *WM* is set: from start until the WM thread has
;;; stopped dispatching and torn down. The river handlers read *WM*, so only
;;; TEAR-DOWN, the WM thread's last step, or a start that could not make one,
;;; clears it. A stop never does: one that times out leaves *WM* set, so the
;;; REPL can still reach the thread.

(defun tear-down (wm)
  "Release WM's connection once nothing dispatches it, and clear *WM* unless
another WM has taken its place. No other thread sends once the gate is closed,
the wake service ends, and no load of the projects can publish any more; one that is
publishing is not waited for here, on the WM thread."
  (close-gate (wm-gate wm))
  (close-wakes (wm-wakes wm))
  (retire-project-host (wm-project-host wm))
  ;; The chrome before the globals it was made from; the disconnect and
  ;; clearing *WM* even when a release fails.
  (unwind-protect
       (progn (destroy-all-chrome wm)
              (mapc #'release-global (remove nil (list (wm-viewporter wm)
                                                       (wm-single-pixel-buffers wm)
                                                       (wm-compositor wm) (wm-shm wm)
                                                       (wm-layer-shell wm)
                                                       (wm-workspace-manager wm)
                                                       (wm-idle-notifier wm)
                                                       (wm-axis-bindings wm)
                                                       (wm-activation-manager wm)
                                                       (wm-xkb-bindings wm)
                                                       (wm-manager wm)))))
    (wl-display-disconnect (wm-display wm))
    (when (eq wm (sb-ext:compare-and-swap (symbol-value '*wm*) wm nil))
      (setf (sb-ext:symbol-global-value '*report-contained*) #'default-report))))

(defun run (wm)
  "The WM thread: with an on-ready function, ask river to answer first
(REQUEST-READY); then dispatch events until river finishes with us, and tear
down. Errors in event handlers are skipped when *SKIP-WM-ERRORS*."
  (call-with-wm-errors-skipped
   (lambda ()
     (unwind-protect
          (progn (when (wm-on-ready wm) (request-ready wm))
                 (loop until (wm-finished-p wm)
                       do (wl-display-dispatch (wm-display wm))))
       (tear-down wm)))))

;; START-WAKE-SERVICE is defined in wake-service.lisp, after this file.
(declaim (ftype (function (t) t) start-wake-service))
;; These in reports.lisp, likewise.
(declaim (ftype (function (t) t) context-name-subscriber passthrough-subscriber))

(defun make-wm-thread (wm)
  "Start the WM thread of WM."
  (sb-thread:make-thread #'run :name "orrery" :arguments (list wm)))

(defun start (&key (display (uiop:getenv "WAYLAND_DISPLAY"))
                river-session restore hold subscribers on-restore-failed on-ready)
  "Manage the river session on Wayland DISPLAY from a new thread. RIVER-SESSION
is the token subscribers are told it by, or NIL when it is unknown. RESTORE, a
saved state, is applied once the hold is released; HOLD keeps the WM held
until RELEASE-RESTORE-HOLD, so no window is adopted meanwhile. SUBSCRIBERS are
the state subscribers to start with, and ON-RESTORE-FAILED is called when the
restore fails. ON-READY, a function of the WM or NIL, is called on the WM
thread once river has processed the binds, unless the WM has finished, is
stopping or holds no layer shell; with NIL no callback is made. The minter is
seeded with the saved state's ids, so no id made now can collide with a restored
one. No file is read here, and no saver
starts. The wake service starts before the WM thread, so before anything is drawn; a
session can do without it. When the WM thread cannot be made, the WM is torn down
before the error goes on, and START can be called again."
  (when *wm*
    (error "orrery is already running on ~A." (wm-display-name *wm*)))
  (let ((wm (connect display
                     :river-session river-session
                     :pending-restore restore
                     :held-p hold
                     :subscribers subscribers
                     :on-restore-failed on-restore-failed
                     :on-ready on-ready
                     :minter (restored-minter restore))))
    (setf *wm* wm
          ;; global, not bound: every thread of the session reports through it
          (sb-ext:symbol-global-value '*report-contained*) #'session-report)
    (add-state-subscriber wm (context-name-subscriber wm))
    (add-state-subscriber wm (passthrough-subscriber wm))
    (start-wake-service wm)
    ;; On an error alone, not on any unwind: an interrupt can leave MAKE-WM-THREAD
    ;; with the thread running, and then the connection is the thread's to release.
    (handler-bind ((error (lambda (condition)
                            (declare (ignore condition))
                            (tear-down wm))))
      (setf (wm-thread wm) (make-wm-thread wm)))
    wm))

(defun running-wm ()
  (or *wm* (error 'not-running)))

(defun request-manage (wm)
  (unless (send-manage-request wm)
    (error 'not-running)))

(defun post-now (wm item)
  "Post ITEM to WM's mailbox and request the manage sequence that runs it, now.
When WM has stopped, post and send nothing, and signal nothing. Answers NIL."
  (when (gate-open-p (wm-gate wm))
    (post (wm-mailbox wm) item)
    (send-manage-request wm))
  nil)

(defun post-to-manage (wm item)
  "Post ITEM to WM's mailbox, as one unit (CALL-UNIT), and request the manage
sequence that runs it, by POST-NOW. A failed item leaves the WM as it was. Inside
a unit on the WM thread both happen at its commit (AT-COMMIT), so a failed unit
posts nothing; elsewhere at once. Posted rather than sent through
CALL-IN-WM, whose caller may abandon the call: the item is not dropped, with one exception: the sequence that sends the stop
(phase :LEAVING) drops what is still queued, and those callers get NOT-RUNNING
when tear-down closes the gate. When WM has stopped, post and send nothing,
and signal nothing. Answers NIL."
  (let ((unit (lambda () (call-unit "a posted item" item))))
    (at-commit "post to the manage sequence" (lambda () (post-now wm unit))))
  nil)

(defun release-restore-hold (wm)
  "Release WM's restore hold: post one item that releases it and request the
manage sequence that runs it, so windows are adopted and the saved state is
applied. A lifecycle post: made at once by POST-NOW, even inside a unit. When WM
has stopped, post and send nothing, and signal nothing. Answers NIL."
  (post-now wm (lambda () (release-restore wm))))

(defun refresh ()
  "Ask for one more manage sequence: every tree is evaluated into a plan and
rendered again, so a rule, its params or the style changed at the REPL takes
effect."
  (request-manage (running-wm)))

(defun thread-ended-p (thread deadline)
  "True when THREAD has ended, waiting for it while time is left before
DEADLINE. SBCL refuses a join timeout of zero or less, so one is not made."
  (let ((left (seconds-until deadline)))
    (when (and (plusp left) (sb-thread:thread-alive-p thread))
      (sb-thread:join-thread thread :default nil :timeout left))
    (not (sb-thread:thread-alive-p thread))))

(defun stranded-stop ()
  "What a stop does when the WM thread outlives its deadline: call
*STRANDED-STOP-HOOK* and answer :EXITING; with no hook, say so on
*ERROR-OUTPUT* and signal STILL-RUNNING."
  (cond (*stranded-stop-hook* (funcall *stranded-stop-hook*) :exiting)
        (t (format *error-output*
                   "~&orrery: the stop timed out; the WM thread is still running.~%")
           (error 'still-running))))

(defun stop (&key (timeout 5))
  "Ask orrery to end window management, and wait up to TIMEOUT seconds in all
for the WM thread to end. The stop takes two manage sequences: the next one
leaves every mode and cancels eating, and the one after sends river stop, so no
eat request outlives orrery. Projects being published then are waited for too.
Answer NIL when nothing was running, :STOPPED when the thread ended in time.
When it did not, call *STRANDED-STOP-HOOK* and answer :EXITING, or with no hook
log a line and signal STILL-RUNNING; *WM* stays set until the thread tears down.
Called on the WM thread itself, as a command would, return without waiting: the
thread ends once those sequences are over."
  (let ((wm *wm*)
        (deadline (deadline-after timeout)))
    (when wm
      ;; If river already finished with us, nothing is sent, but the WM
      ;; thread may still be tearing down.
      (handler-case (call-in-wm (lambda () (end-session wm)) :timeout timeout)
        ((or not-running no-answer) () nil))
      (unless (eq sb-thread:*current-thread* (wm-thread wm))
        (if (thread-ended-p (wm-thread wm) deadline)
            (progn (close-project-host (wm-project-host wm)
                                       :timeout (max 0 (seconds-until deadline)))
                   :stopped)
            (stranded-stop))))))

(defun await (semaphore gate timeout)
  "Wait up to TIMEOUT seconds for SEMAPHORE while GATE is open. Return true
if SEMAPHORE was signalled."
  (loop with deadline = (deadline-after timeout)
        for left = (seconds-until deadline)
        while (plusp left)
        thereis (sb-thread:wait-on-semaphore semaphore :timeout (min 0.1 left))
        while (gate-open-p gate)))

(defun call-in-wm (function &key (timeout 5) (actor :user))
  "Call FUNCTION on the WM thread during the next manage sequence and return
its values. An error FUNCTION signals, or any serious condition such as stack
exhaustion, is signalled again in the caller. A function that leaves without
returning or signalling, for example through a restart, gives the caller the
error call-unwound.

If the WM thread has not started FUNCTION within TIMEOUT seconds, or stops
first, FUNCTION is abandoned: it never runs, and the caller gets an error. On the
WM thread FUNCTION runs as one unit: an error puts back what it changed, and the
caller hears of it after that. Called on the WM thread, it joins the open unit.

ACTOR, one of *ACTORS*, is whose act the unit is, as the feed will say: the
user's unless the caller says otherwise, since a call from the REPL is. A call
that joins an open unit is that unit's actor's."
  (let ((wm (running-wm)))
    (if (eq sb-thread:*current-thread* (wm-thread wm))
        (funcall function)
        (let* ((done (sb-thread:make-semaphore :name "orrery call"))
               (outcome nil)
               ;; :pending, then :running (the WM thread) or :abandoned (the
               ;; caller), whichever claims it first.
               (state (list :pending)))
          (flet ((claim (to)
                   (eq :pending (sb-ext:compare-and-swap (car state) :pending to))))
            (post (wm-mailbox wm)
                  (lambda ()
                    (when (claim :running)
                      (unwind-protect
                           ;; One unit (DEC-441). Any serious condition, stack
                           ;; exhaustion too: left to skip-event on the WM
                           ;; thread, it would leave the caller waiting forever.
                           ;; Reported here, once, after the restore; the caller
                           ;; gets it as its outcome, not a second report. The
                           ;; outcome is set after the commit actions ran.
                           (setf outcome (call-unit
                                          "a call into the WM thread"
                                          (lambda ()
                                            (cons :values (multiple-value-list
                                                           (funcall function))))
                                          :actor actor
                                          :on-failure (lambda (condition)
                                                        (cons :error condition))))
                        ;; FUNCALL left without returning or signalling: a
                        ;; restart, say. An outcome already set stands.
                        (unless outcome
                          (setf outcome (cons :error (make-condition 'call-unwound))))
                        (sb-thread:signal-semaphore done)))))
            (request-manage wm)
            (unless (await done (wm-gate wm) timeout)
              (cond ((claim :abandoned)
                     (if (gate-open-p (wm-gate wm))
                         (error 'no-answer :timeout timeout)
                         (error 'not-running)))
                    ;; Already running: its answer is coming.
                    (t (sb-thread:wait-on-semaphore done)))))
          (destructuring-bind (kind . payload) outcome
            (ecase kind
              (:values (values-list payload))
              (:error (error payload))))))))

(defun call-in-wm-if-running (function)
  "Call FUNCTION on the WM thread, or here when orrery is not running: the WM
thread will then never run it, so this thread may. Return its values."
  (handler-case (call-in-wm function)
    (not-running () (funcall function))))

(defun spawn-environment (display)
  "The environment SPAWN gives a client on DISPLAY: WAYLAND_DISPLAY, and, when
*CURSOR-THEME* is set, XCURSOR_THEME and XCURSOR_SIZE, so the client draws the
theme river does."
  (list* (format nil "WAYLAND_DISPLAY=~A" display)
         (when *cursor-theme*
           (list (format nil "XCURSOR_THEME=~A" (car *cursor-theme*))
                 (format nil "XCURSOR_SIZE=~A" (cdr *cursor-theme*))))))

(defun proc-parent (pid)
  "The parent pid of process PID, read from /proc/PID/stat, or NIL when the
file cannot be read or parsed."
  (ignore-errors
    (stat-parent-pid (uiop:read-file-string
                      (format nil "/proc/~D/stat" pid)))))

(defun launch-client (wm argv &key token directory path)
  "Launch ARGV, a program and its arguments, literally, as a client of WM's river
session, in the environment CLIENT-ENVIRONMENT-WORDS says; with TOKEN, when
given, in XDG_ACTIVATION_TOKEN, PATH, when given, in place of the client's, and
DIRECTORY, a native namestring, as its working directory. ARGV's program is a
path, or env looks for it on the client's PATH. Return the process."
  (apply #'uiop:launch-program
         (list* "env" (append (client-environment-words (sb-ext:posix-environ))
                              (spawn-environment (wm-display-name wm))
                              (when token
                                (list (format nil "XDG_ACTIVATION_TOKEN=~A" token)))
                              ;; after what restores the client's, and so over it
                              (when path (list (format nil "PATH=~A" path)))
                              ;; env reads a first word holding = as one more
                              ;; assignment; nice, changing nothing, execs it
                              (when (find #\= (first argv))
                                (list (program-word "nice" directory) "-n" "0" "--"))
                              argv))
         (when directory
           (list :directory
                 (orrery.projects:native-pathname directory :directory t)))))

(defun launch-found (wm failure name &rest arguments)
  "Run the program NAME, found on PATH, with ARGUMENTS, as a client of WM's river
session: its process, or NIL when it is not on PATH or, after a line on stderr that
FAILURE heads, when it cannot be launched."
  (handler-case
      ;; launched by the path found: a second search could find another
      (let ((path (program-on-path name)))
        (when path
          (launch-client wm (cons path arguments))))
    (serious-condition (condition)
      (say-guarded "~A: ~A" failure (condition-report condition))
      nil)))

(defun post-if-failed (wm exit-code item)
  "Post ITEM to WM, as POST-NOW does, unless a program ended with EXIT-CODE 0: NIL
is one not run, or not watched. Contained: when river has just gone, asking it for
the sequence signals."
  (unless (eql 0 exit-code)
    (call-contained "posting what a failed program calls for"
                    (lambda () (post-now wm item)))))

(defun watch-program (wm process seconds thread-name item)
  "Give PROCESS SECONDS to end, after which it is killed, on a thread of its own
called THREAD-NAME, and then post ITEM to WM if it failed (POST-IF-FAILED). True
when the thread has started."
  (call-contained
   "watching a program"
   (lambda ()
     (make-reporting-thread
      thread-name
      (lambda ()
        (post-if-failed
         wm
         (call-contained "waiting for a program"
                         (lambda () (exit-code-within seconds process)))
         item))))))

(defun spawn-on-own-path (command-line)
  "Run the shell COMMAND-LINE as SPAWN does, but with orrery's PATH, not the
client's: a shipped line's programs are checked on that one. Return the process."
  (launch-client (running-wm) (checked-argv command-line nil)
                 :path (uiop:getenv "PATH")))

(defun app-id-list (app-id)
  "APP-ID with a string as a list of one, so one shape is checked and stored."
  (if (stringp app-id) (list app-id) app-id))

(defun claim-lifetime-p (lifetime)
  "True when a claim can expire LIFETIME seconds from now. The deadline is
computed here because an infinity passes PLUSP and fails only in that sum."
  (ignore-errors
   (and (realp lifetime) (plusp lifetime) (integerp (deadline-after lifetime)))))

(defun check-spawn-inputs (attributes match app-ids lifetime)
  "Signal, naming the input, for what SPAWN cannot claim with. Run before any
effect. No value is printed: a circular one would never finish."
  (let ((problem (nth-value 1 (checked-merge-attributes nil attributes))))
    (check-spawn-input (not problem) "attributes"
                       (format nil "cannot be written: ~A" problem)))
  (check-spawn-input (typep match '(or null function))
                     "match" "must be NIL or a function")
  (check-spawn-input (and (alexandria:proper-list-p app-ids) (every #'stringp app-ids))
                     "app-id" "must be a string or a proper list of strings")
  (check-spawn-input (claim-lifetime-p lifetime)
                     "lifetime" "must be a positive and finite number of seconds"))

(defun spawn-claiming (wm argv &key directory attributes match app-id lifetime)
  "Launch ARGV in DIRECTORY and claim its window for the current context of WM, as
SPAWN describes. On the WM thread only: the claim is made before any window can
be adopted. The token is registered before the launch, so river knows it when the
client sends it."
  (let ((app-ids (app-id-list app-id)))
    (check-spawn-inputs attributes match app-ids lifetime)
    (multiple-value-bind (token expiry) (mint-activation-token wm)
      (let* ((process (launch-client wm argv :token token :directory directory))
             (pid (uiop:process-info-pid process)))
        (add-window-claim (or token (funcall (wm-minter wm)))
                          (or match
                              (lambda (window)
                                (descends-from-p (window-pid window) pid
                                                 #'proc-parent)))
                          (current-context wm)
                          :attributes attributes
                          :token token :token-expiry expiry
                          :hold-app-ids app-ids :lifetime lifetime :wm wm)
        process))))

(defun spawn (command &key directory
                           (attributes nil attributes-p) (match nil match-p)
                           (app-id nil app-id-p) (lifetime 10 lifetime-p))
  "Run COMMAND as a client of the managed river session, and return the launched
process. A string is a shell command. A nonempty list or vector of strings is a
program and its arguments, passed on word for word with no shell: the program is
a pathname if its name holds a slash, and is otherwise searched for on PATH.

The client gets the environment as it was before orrery's launcher changed it
(see client-environment.lisp), so its PATH may not be orrery's. A bare program,
and the sh of a shell command, are found on orrery's PATH; what a shell command
names is looked for on the client's.

DIRECTORY, the absolute path of a directory as a string, is the command's working
directory, and a relative program is taken from it; with none it is the window
manager's own, which never changes.

Before anything is launched or claimed, SPAWN signals for a malformed command, a
directory that cannot be entered, and, for a list or vector, a program that is
not found or not executable. A shell command is not checked.

With none of the keywords below, that is all. With any of them, SPAWN also claims
the window the command opens. ATTRIBUTES, a native attribute patch (an alist of
key to a string or list of strings), is written to the window before it is
placed. The window goes to the context current at the spawn, and takes the focus
only if that context is still current. The window is recognised by MATCH, a
function of a window, if given, and otherwise by its process descending from the
launched one. Failing that, it is recognised by the activation token SPAWN gives
the command in XDG_ACTIVATION_TOKEN, if the client sends it back. APP-ID, a
string or list of strings, narrows which new windows wait for the token. The
claim ends after LIFETIME seconds.

Best effort: a window that is not recognised in time is placed as usual,
untagged. Called inside a command that then fails, the command's rollback
drops the claim while the process runs on (ADR-006), so its window arrives
untagged. pid descent can mis-tag a window when a pid is reused within the
claim's lifetime.

With one of those, SPAWN runs on the WM thread and signals when orrery is not
running."
  (let ((argv (checked-argv command directory)))
    (if (or attributes-p match-p app-id-p lifetime-p)
        (call-in-wm
         (lambda ()
           (spawn-claiming (running-wm) argv
                           :directory directory :attributes attributes
                           :match match :app-id app-id :lifetime lifetime)))
        (launch-client (running-wm) argv :directory directory))))
