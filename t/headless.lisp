(in-package #:orrery/tests)

;;; Integration helpers: a headless river to drive orrery against, keys typed
;;; with wtype, and what the tests observe of the result.

;;; A headless river: no window on the desktop, and its own Wayland socket,
;;; which the init command writes to a file.

(defun launch-headless-river (init-command log-file &key xdg-runtime-dir (outputs 1))
  "Launch a headless river with OUTPUTS outputs that runs the shell command
INIT-COMMAND, logging to LOG-FILE. Given XDG-RUNTIME-DIR, river and what it runs
use that directory for XDG_RUNTIME_DIR instead of the caller's."
  (uiop:launch-program
   (append (list "env" "-u" "WAYLAND_DISPLAY" "-u" "DISPLAY"
                 "WLR_BACKENDS=headless" "WLR_RENDERER=pixman"
                 (format nil "WLR_HEADLESS_OUTPUTS=~D" outputs))
           (when xdg-runtime-dir
             (list (format nil "XDG_RUNTIME_DIR=~A" (unslashed xdg-runtime-dir))))
           (list "river" "-no-xwayland" "-log-level" "info" "-c" init-command))
   :output log-file :error-output :output :if-output-exists :supersede))

(defun write-display-command (socket-file)
  "An init command that writes river's display name to SOCKET-FILE."
  (format nil "printf %s \"$WAYLAND_DISPLAY\" > '~A'"
          (uiop:native-namestring socket-file)))

(defun end-children-since (before)
  "Kill every live child process not in BEFORE, and reap it. SIGKILL: foot
ignores SIGTERM once its compositor is gone (ISS-028)."
  (dolist (process (set-difference (live-children) before))
    (sb-ext:process-kill process 9)
    (sb-ext:process-wait process)))

(defvar *headless-river* nil
  "The process of the innermost CALL-WITH-HEADLESS-RIVER's river: what a test
signals to make river unresponsive.")

(defun call-with-headless-river (function &key xdg-runtime-dir (outputs 1))
  "Call FUNCTION with the Wayland display name of a fresh headless river. Given
XDG-RUNTIME-DIR, river runs in that directory and FUNCTION gets the absolute
path of its socket, which a client connects to as it would to a name. The
river's teardown ends every client started meanwhile: clients do not exit when
their compositor does. River's log outlives it only when FUNCTION, or starting
river, fails. River has OUTPUTS outputs."
  (uiop:with-temporary-file (:pathname socket-file)
    (with-log-file (log-file)
      (let* ((before (live-children))
             (river (launch-headless-river (write-display-command socket-file) log-file
                                           :xdg-runtime-dir xdg-runtime-dir
                                           :outputs outputs)))
        (unwind-protect
             (let ((name (wait-for (lambda ()
                                     (let ((name (uiop:read-file-string socket-file)))
                                       (and (plusp (length name)) name))))))
               (unless name
                 (error "Headless river did not start; see ~A" log-file))
               (let ((*headless-river* river))
                 (funcall function
                          (if xdg-runtime-dir
                              (uiop:native-namestring (uiop:merge-pathnames* name xdg-runtime-dir))
                              name))))
          (uiop:terminate-process river)
          (uiop:wait-process river)
          (end-children-since before))))))

(defmacro with-headless-river ((display &key xdg-runtime-dir (outputs 1)) &body body)
  "Run BODY with DISPLAY bound as CALL-WITH-HEADLESS-RIVER gives it, in a project
site, for an orrery started in this image."
  `(with-project-site
     (call-with-headless-river (lambda (,display) ,@body)
                               :xdg-runtime-dir ,xdg-runtime-dir
                               :outputs ,outputs)))

(defun switch-output (display name on-p)
  "Switch the output NAME of the river on DISPLAY on, or off unless ON-P, with
wlr-randr. An error when that fails."
  (wlr-randr display "--output" name (if on-p "--on" "--off")))

(defun call-with-river-stopped (function)
  "Call FUNCTION with the test's own river (*HEADLESS-RIVER*) stopped by
SIGSTOP, so it answers no request, and continued again afterwards however
FUNCTION ends."
  (let ((pid (uiop:process-info-pid *headless-river*)))
    (sb-posix:kill pid sb-posix:sigstop)
    (unwind-protect (funcall function)
      (sb-posix:kill pid sb-posix:sigcont))))

(defmacro with-river-stopped (&body body)
  "Run BODY as CALL-WITH-RIVER-STOPPED describes."
  `(call-with-river-stopped (lambda () ,@body)))

(defmacro with-orrery ((display &key (style '(make-style))) &body body)
  "Run BODY with orrery managing DISPLAY, under STYLE (default: the zero style)
as the global *STYLE* for the whole run, start to stop."
  `(with-saved-values (*style*)
     (setf *style* ,style)
     (start :display ,display)
     (unwind-protect (progn ,@body)
       (stop))))

;;; A client of the test's own, beside orrery.

(defun call-with-registry (display function)
  "Connect a client to DISPLAY and call FUNCTION with the connection and its
registry, the advertised globals in it; disconnect afterwards."
  (let ((connection (wl:wl-display-connect display)))
    (unwind-protect
         (let ((registry (wl:wl-display-get-registry
                          connection (make-instance 'orrery.session::registry))))
           (wl:wl-display-roundtrip connection)
           (funcall function connection registry))
      (wl:wl-display-disconnect connection))))

(defun global-offered-p (display interface)
  "True when a client of DISPLAY is offered the global INTERFACE: asked of river
itself, not of what orrery bound."
  (call-with-registry
   display
   (lambda (connection registry)
     (declare (ignore connection))
     (and (find interface (orrery.session::registry-globals registry)
                :key #'first :test #'string=)
          t))))

(defmacro needing-global ((display interface) &body body)
  "Run BODY when river offers DISPLAY's clients the global INTERFACE, else skip the
test for want of it."
  (let ((name (gensym "INTERFACE")))
    `(let ((,name ,interface))
       (if (global-offered-p ,display ,name)
           (progn ,@body)
           (lacking ,name)))))

;;; A session: the two fixtures above, plus a temporary directory of our own
;;; for the files the test windows record what is typed into them.

(defvar *session-directory* nil
  "The temporary directory of the innermost WITH-SESSION body.")

(defvar *launches* '()
  "In an external run, the file each session launched in *SESSION-DIRECTORY*
reports its executable to, newest first.")

(defun call-with-session-directory (function)
  "Call FUNCTION, of no arguments, with *SESSION-DIRECTORY* bound to a fresh
temporary directory, deleted afterwards. In an external run, check then that
every session launched in it was of the image."
  (let ((*session-directory* (fresh-temporary-directory "orrery-session"))
        (*launches* '()))
    (unwind-protect (multiple-value-prog1 (funcall function)
                      (check-launch-identities))
      (uiop:delete-directory-tree *session-directory*
                                  :validate t :if-does-not-exist :ignore))))

(defmacro with-session-directory (&body body)
  "Run BODY as CALL-WITH-SESSION-DIRECTORY describes. Wrap it around two
WITH-ORRERY runs to keep recording windows' files across a restart."
  `(call-with-session-directory (lambda () ,@body)))

;;; A launched session reads and writes only below *SESSION-DIRECTORY*: the
;;; declarations in config/, the exports in cache/, and, instead of the user's
;;; noctalia, a script that records its calls.

(defun session-path (relative)
  (uiop:merge-pathnames* relative *session-directory*))

(defun session-declarations-file ()
  "Where a launched session looks for the project declarations."
  (session-path "config/projects/projects.lisp"))

(defun session-export-file (type)
  "Where a launched session writes the export of TYPE, \"json\" or \"toml\"."
  (session-path (format nil "cache/orrery/projects.~A" type)))

(defun session-noctalia-calls ()
  "What the launched sessions have run noctalia with (RECORDED-NOCTALIA-CALLS)."
  (recorded-noctalia-calls *session-directory*))

(defun session-environment (config-home)
  "Make the places of a launched session that runs the fixture
t/fixtures/config-homes/CONFIG-HOME, and answer the shell assignments that give
it them. Another session in the same directory finds what the last one left."
  (install-config-home config-home)
  ;; the user's fasls, so that a session does not compile orrery anew
  (link-to (ensure-directories-exist
            (uiop:merge-pathnames* "common-lisp/" (uiop:xdg-cache-home)))
           (session-path "cache/common-lisp"))
  (format nil "XDG_CONFIG_HOME='~A' XDG_CACHE_HOME='~A' XDG_STATE_HOME='~A' PATH='~A':\"$PATH\""
          (unslashed (session-path "config/"))
          (unslashed (session-path "cache/"))
          (unslashed (session-path "state/"))
          (install-recording-noctalia *session-directory*)))

(defun config-home-directory (config-home)
  "The orrery/ directory of the fixture t/fixtures/config-homes/CONFIG-HOME."
  (asdf:system-relative-pathname
   "orrery" (format nil "t/fixtures/config-homes/~A/orrery/" config-home)))

(defun install-config-home (config-home)
  "Give the launched session the fixture CONFIG-HOME. In an external run its init
file first reports what the process runs, and then loads the fixture's."
  (let ((fixture (config-home-directory config-home)))
    (if *external-run*
        (write-once (session-path "config/orrery/init.lisp")
                    (identity-init-file (merge-pathnames "init.lisp" fixture)))
        (link-to fixture (session-path "config/orrery")))))

(defun register-launch ()
  "In an external run, the file the session about to be launched reports its
executable to, which CALL-WITH-SESSION-DIRECTORY then checks; else NIL."
  (when *external-run*
    (first (push (uiop:native-namestring
                  (session-path (format nil "identity-~D" (length *launches*))))
                 *launches*))))

(defun await-launch-identities ()
  "Wait until every launched session has reported what it runs: one ended before
its init file began could not."
  (dolist (report *launches*)
    (wait-for (lambda () (reported-executable report)) :timeout 60)))

(defun check-launch-identities ()
  (dolist (report (reverse *launches*))
    (let ((problem (identity-problem (reported-executable report)
                                     (external-run-image *external-run*))))
      (is (null problem) "~A" problem))))

(defun session-command (config-home marker socket &key status-file)
  "The shell command that runs SESSION-PROGRAM, scripts/session or the executable
of an external run, in the places of SESSION-ENVIRONMENT, with CONFIG-HOME's init
file, which writes to the file MARKER. orrery's control socket goes at SOCKET,
never in the user's runtime directory (ISS-015). Given STATUS-FILE, the command
does not become the session, and writes its exit code there once it has ended.
Every launch comes through here, so every test that launches is an external case."
  (assert-external-case)
  (format nil "~A ORRERY_TEST_MARKER='~A' ORRERY_SOCKET='~A' ~
               ~@[ORRERY_TEST_IDENTITY='~A' ~]~:[exec ~;~]'~A'~@[; echo $? > '~A'~]"
          (session-environment config-home)
          (uiop:native-namestring marker)
          socket
          (register-launch)
          status-file
          (session-program)
          (and status-file (uiop:native-namestring status-file))))

(defun launch-session (config-home marker socket &key status-file)
  "Launch a headless river whose init command runs a session
(SESSION-COMMAND), logging to river.log in *SESSION-DIRECTORY*. River's socket
and orrery's state file go in *SESSION-DIRECTORY*'s runtime directory (ISS-022)."
  (launch-headless-river (session-command config-home marker socket :status-file status-file)
                         (merge-pathnames "river.log" *session-directory*)
                         :xdg-runtime-dir (runtime-directory-in *session-directory*)))

(defun launch-session-process (config-home marker socket display)
  "Launch a fresh session process, as river's init command would
(SESSION-COMMAND), against the river LAUNCH-SESSION launched, whose display name
is DISPLAY: same runtime directory, so the same session identity and state file.
It logs to session-process.log in *SESSION-DIRECTORY*, overwriting the last."
  (uiop:launch-program
   (list "env"
         (format nil "XDG_RUNTIME_DIR=~A"
                 (unslashed (runtime-directory-in *session-directory*)))
         (format nil "WAYLAND_DISPLAY=~A" display)
         "sh" "-c" (session-command config-home marker socket))
   :output (merge-pathnames "session-process.log" *session-directory*)
   :error-output :output :if-output-exists :supersede))

(defun session-wm-answering-p (socket)
  "True when the control socket at SOCKET answers a query: an orrery manages
windows there. A process river refused the window manager binding has the socket
for a moment, but answers not-running."
  (let ((text (ignore-errors
               (socket-exchange socket (request-line "contexts") :timeout 2))))
    (and text (succeeded-p (com.inuoe.jzon:parse text)))))

(defun launch-managing-session-process (config-home marker socket display &key (timeout 60))
  "LAUNCH-SESSION-PROCESS, until the process manages windows, for up to TIMEOUT
seconds: return it, or NIL after ending it. River frees the binding of a window
manager that quit only once it has handled the client's hang-up; until then it
answers a new binding with unavailable, and the process loads its init file and
exits with code 1. Each refused process is replaced, after MARKER is deleted so
that what the init file writes there is the answer's."
  (let ((deadline (+ (get-internal-real-time) (* timeout internal-time-units-per-second))))
    (loop
      (ignore-errors (delete-file marker))
      (let* ((process (launch-session-process config-home marker socket display))
             (state (wait-for (lambda ()
                                (cond ((not (uiop:process-alive-p process)) :refused)
                                      ((session-wm-answering-p socket) :managing)))
                              :timeout (/ (- deadline (get-internal-real-time))
                                          internal-time-units-per-second))))
        (when (eq state :managing)
          (return process))
        (when (uiop:process-alive-p process)    ; out of time, not refused
          (uiop:terminate-process process :urgent t))
        (uiop:wait-process process)
        (when (> (get-internal-real-time) deadline)
          (return nil))))))

(defun end-launched-session (river socket)
  "End RIVER, which LAUNCH-SESSION launched with SOCKET, then wait for its orrery,
which outlives it for a moment: orrery's last file goes with the socket, so the
test's directories can be deleted after that."
  (await-launch-identities)
  (uiop:terminate-process river)
  (uiop:wait-process river)
  (wait-for (lambda () (not (path-identity socket)))))

(defun process-alive-p (pid)
  "True while process PID exists and is not a zombie."
  (let ((text (ignore-errors
                (uiop:read-file-string (format nil "/proc/~D/stat" pid)))))
    (and text (stat-text-alive-p text))))

(defun quit-and-await-release (socket pid)
  "Send the ordinary quit command over SOCKET, then wait for the process PID to
be gone and the socket file with it; true when both are."
  (ignore-errors (socket-exchange socket (request-line "quit")))
  (and (wait-for (lambda () (not (process-alive-p pid))) :timeout 20)
       (wait-for (lambda () (not (path-identity socket))) :timeout 20)))

(defun call-with-session (function &key (style (make-style)))
  "Call FUNCTION with the display name of a fresh headless river that orrery
manages under STYLE (see WITH-ORRERY), and a fresh temporary
*SESSION-DIRECTORY*, deleted afterwards: the river, orrery and directory
parts, nested."
  (with-headless-river (display)
    (with-orrery (display :style style)
      (with-session-directory (funcall function display)))))

(defmacro with-session ((&optional display (style '(make-style))) &body body)
  "Run BODY as CALL-WITH-SESSION describes, with DISPLAY, when given, bound to
the display name, under STYLE. (An &optional pair, not &key: SBCL warns of
both in one lambda list.)"
  (let ((variable (or display (gensym "DISPLAY"))))
    `(call-with-session (lambda (,variable)
                          ,@(unless display `((declare (ignore ,variable))))
                          ,@body)
                        :style ,style)))

(defmacro in-wm (&body body)
  "Run BODY on the WM thread, inside a manage sequence."
  `(call-in-wm (lambda () ,@body)))

(defun wait-for-pid-and-display (marker)
  "The orrery pid and river display name the init file of records-pid wrote to
MARKER, as (pid display); NIL until both are there."
  (wait-for (lambda ()
              (when (probe-file marker)
                (let* ((lines (uiop:split-string (uiop:read-file-string marker)
                                                 :separator '(#\Newline)))
                       (pid (parse-integer (first lines) :junk-allowed t)))
                  (and pid (second lines) (plusp (length (second lines)))
                       (list pid (second lines))))))
            :timeout 180))

(defun call-with-fixture-session (config-home function &key (prepare (constantly nil)))
  "Call FUNCTION with the marker, control socket path, orrery's pid and display
name, and the status file of a session that runs the fixture CONFIG-HOME, after
its init file has begun; end the session after. FUNCTION is not called when the
init file never ran. PREPARE is called before the launch, to write what the session
is to find in its places."
  (with-session-directory
    (funcall prepare)
    (with-socket-path (socket)
      (let* ((marker (merge-pathnames "orrery-pid" *session-directory*))
             (status-file (merge-pathnames "orrery-status" *session-directory*))
             (river (launch-session config-home marker socket :status-file status-file)))
        (unwind-protect
             (destructuring-bind (&optional pid display-name) (wait-for-pid-and-display marker)
               (if pid
                   (funcall function marker socket pid display-name status-file)
                   (is-true nil "the init file never ran; see river.log")))
          (end-launched-session river socket))))))

(defmacro with-fixture-session ((config-home marker socket pid display-name status-file
                                 &key (prepare '(constantly nil)))
                                &body body)
  "Run BODY as CALL-WITH-FIXTURE-SESSION describes, with its arguments bound."
  `(call-with-fixture-session ,config-home
                              (lambda (,marker ,socket ,pid ,display-name ,status-file)
                                (declare (ignorable ,marker ,socket ,pid ,display-name
                                                    ,status-file))
                                ,@body)
                              :prepare ,prepare))

;;; Asking a launched session, and its fixture's files. A fixture config home names
;;; its cues and reports for the marker's file, by a suffix.

(defun session-call (socket name &rest arguments)
  "The reply, parsed, of the session at SOCKET to the request for NAME with ARGUMENTS."
  (decoded-line (socket-exchange socket (apply #'request-line name arguments))))

(defun session-items (socket name &rest arguments)
  "The items, a list of hash tables, of the query NAME over SOCKET."
  (let ((reply (apply #'session-call socket name arguments)))
    (is-true (succeeded-p reply) "~A ~S failed: ~S" name arguments reply)
    (and (succeeded-p reply) (coerce (gethash "ok" reply) 'list))))

(defun session-context (socket name)
  "The contexts item named NAME over SOCKET, or NIL."
  (find name (session-items socket "contexts")
        :key (lambda (item) (gethash "name" item)) :test #'equal))

(defun marker-file (marker suffix)
  "The path of the file the fixtures name for MARKER by SUFFIX."
  (concatenate 'string (uiop:native-namestring marker) suffix))

(defun touch-marker-file (marker suffix)
  "Create the file named for MARKER by SUFFIX: the test's cue to the fixture."
  (with-open-file (stream (marker-file marker suffix) :direction :output
                                                      :if-exists :supersede)
    (write-line "cue" stream)))

(defun await-marker-file (marker suffix)
  "Wait until the file named for MARKER by SUFFIX exists: the fixture's report."
  (wait-for (lambda () (probe-file (marker-file marker suffix))) :timeout 60))

(defun session-exit-code (status-file)
  "The exit code of the session whose command writes STATUS-FILE, once it has
ended: waited for."
  (wait-for (lambda ()
              (and (probe-file status-file)
                   (parse-integer (uiop:read-file-string status-file) :junk-allowed t)))
            :timeout 60))

(def-suite :external :in :integration
  :description "The tests that launch orrery, which an external run selects.")

(defun assert-external-case ()
  "Signal an error when a suite runs a test that is not in the :external suite."
  (unless (or (null *running-test*)
              (member *running-test* (suite-tests :external) :key #'cdr))
    (error "~A launches orrery: declare it (test (~:*~A :suite :external) ...)."
           *running-test*)))

(def-suite* headless :in :integration)

(test (a-launched-session-is-isolated :suite :external)
  ;; Only a launched process shows the environment it got, and which noctalia
  ;; the shell lines orrery spawns reach.
  (with-fixture-session ("records-pid" marker socket pid display-name status-file)
    (is (member (format nil "XDG_CACHE_HOME=~A" (unslashed (session-path "cache/")))
                (uiop:split-string
                 (uiop:read-file-string (format nil "/proc/~D/environ" pid)
                                        :external-format :utf-8)
                 :separator (list (code-char 0)))
                :test #'string=))
    (is (succeeded-p (com.inuoe.jzon:parse
                      (socket-exchange socket (request-line "raise-volume")))))
    (is-eventually (equal '(("msg" "volume-up")) (session-noctalia-calls))
                   "the recording noctalia has no such call")))

;;; Typing keys: wtype uploads a one-level keymap and injects the events. A
;;; gesture is a list of steps, each (:hold MODIFIER), (:key KEY), (:sleep
;;; MILLISECONDS), (:until-stdin-closes) or (:release MODIFIER), typed in one
;;; wtype run: one virtual keyboard, so one keyboard group, and no pauses
;;; between steps unless a step asks for one (river holds input while a manage
;;; sequence is due).

(defparameter *wtype-modifier-names*
  '(("Super" . "logo") ("Ctrl" . "ctrl") ("Alt" . "alt") ("Shift" . "shift"))
  "orrery's modifier names, and the names wtype takes for them.")

(defun wtype-modifier-name (name)
  "The name wtype takes for orrery's modifier NAME; signal an error if none."
  (or (cdr (assoc name *wtype-modifier-names* :test #'string=))
      (error "wtype has no modifier ~S." name)))

(defun gesture-arguments (steps)
  "The wtype arguments that type STEPS, after the program name itself. The
leading -s 100 is GESTURE's guard against a dropped first key; a (:sleep
MILLISECONDS) step waits that long before the next; an (:until-stdin-closes)
step waits until wtype's stdin closes, typing nothing written to it."
  (append (list "-s" "100")
          (loop for (kind name) in steps
                append (ecase kind
                         (:hold (list "-M" (wtype-modifier-name name)))
                         (:key (list "-k" name))
                         (:sleep (list "-s" (princ-to-string name)))
                         (:until-stdin-closes (list "-"))
                         (:release (list "-m" (wtype-modifier-name name)))))))

(defun key-string-steps (key-string)
  "The gesture steps of KEY-STRING, such as \"Super+Shift+q\": hold each
modifier in order, type the key, release the modifiers in reverse."
  (let* ((tokens (uiop:split-string key-string :separator "+"))
         (modifiers (butlast tokens)))
    (append (loop for modifier in modifiers collect (list :hold modifier))
            (list (list :key (car (last tokens))))
            (loop for modifier in (reverse modifiers) collect (list :release modifier)))))

(defun wtype-command (display steps)
  "The command line that types the gesture STEPS into DISPLAY."
  (apply #'tool-command display "wtype" (gesture-arguments steps)))

(defun gesture (display steps)
  "Type the gesture STEPS into DISPLAY in one wtype run.

Each wtype run is a new virtual keyboard, and river drops about one first key
in three when it arrives at once; waiting 100 ms first (-s 100) lost none in
40 runs."
  (uiop:run-program (wtype-command display steps) :output :string :error-output :string))

(defun press (display key-string)
  "Type KEY-STRING, such as \"Super+Shift+q\", into DISPLAY: one GESTURE."
  (gesture display (key-string-steps key-string)))

;;; The WM's windows and its primary seat, read on the WM thread.

(defun window-count ()
  "How many windows the WM manages."
  (in-wm (length (wm-windows *wm*))))

(defun current-tree ()
  "The current cell's tree, read on the WM thread."
  (in-wm (cell-tree (presented-cell))))

(defun current-plan ()
  "The current cell's stored plan, read on the WM thread."
  (in-wm (cell-plan (presented-cell))))

(defun shown-rect (window)
  "The rect WINDOW has in the current cell's stored plan, as (x y width height),
or NIL when the plan does not place it. Read on the WM thread."
  (let ((placement (plan-placement (current-plan) window)))
    (and placement (rect-form (placement-rect placement)))))

(defun tree-window-count ()
  "How many windows the current cell's tree holds."
  (length (tree-windows (current-tree))))

(defun spawn-windows (count &optional (command "foot"))
  "Spawn COUNT windows, each by COMMAND, and wait until the current cell's tree
holds that many more; fail the test run if they do not all arrive."
  (let ((target (+ (tree-window-count) count)))
    (loop repeat count do (spawn command))
    (unless (wait-for (lambda () (>= (tree-window-count) target)))
      (error "Expected ~D window~:P in the tree, found ~D."
             target (tree-window-count)))))

(defun plan-sizes-reported-p ()
  "True when the stored plan has window entries, every entry has a positive
area, and every window has reported the size its entry gives it."
  (in-wm (let ((windows (plan-windows (current-plan))))
           (and windows
                (every (lambda (entry)
                         (let ((rect (placement-rect (cdr entry)))
                               (window (car entry)))
                           (and (plusp (rect-width rect))
                                (plusp (rect-height rect))
                                (= (rect-width rect) (window-width window))
                                (= (rect-height rect) (window-height window)))))
                       windows)))))

(defun await-plan-sizes ()
  "Wait until the windows' reported sizes equal the stored plan's."
  (is-eventually (plan-sizes-reported-p)
                 "windows never reported the planned sizes"))

(defun plan-sizes (plan &key (key #'window-proxy))
  "The size PLAN gives each window: ((proxy width height) ...) in plan order.
KEY names each window in the result; by default its proxy."
  (loop for (window . placed) in (plan-windows plan)
        for rect = (placement-rect placed)
        collect (list (funcall key window) (rect-width rect) (rect-height rect))))

(defun sizes-under (tree area rule)
  "The sizes TREE's windows get in AREA with RULE at its root, as PLAN-SIZES
gives them. Pure: it reads nothing from the WM. It evaluates with an empty
focus history and is meant for flat trees; overlay or nested trees can differ
from what arrange computes."
  (plan-sizes (evaluate (tree-set-rule tree :root rule) area '() (make-style))))

;;; Tree literals over real windows: a named-tree form whose symbols stand
;;; for windows, or for their proxies when predicting sizes. LEAVES is an
;;; alist of (symbol . leaf).

(defun leaf (name leaves)
  "The leaf LEAVES gives NAME."
  (cdr (assoc name leaves)))

(defun named-windows (names)
  "The current tree's windows in tree order, as LEAVES: (name . window) for
each of NAMES."
  (mapcar #'cons names (tree-windows (current-tree))))

(defun literal-tree (form leaves)
  "The tree the literal FORM builds, each symbol LEAVES names replaced by its
leaf."
  (tree-of (sublis leaves form)))

(defun install-tree (form leaves)
  "Make the current cell's tree the literal FORM over LEAVES, windows. On the
WM thread, once every window LEAVES names is adopted: adoption would insert a
window the literal holds a second time."
  (edit-tree (presented-cell) (constantly (literal-tree form leaves))))

(defun literal-sizes (form leaves area)
  "The sizes ((leaf width height) ...) the literal FORM over LEAVES gives each
leaf in AREA. Pure: an empty focus history, so meant for trees without an
overlay, as SIZES-UNDER."
  (plan-sizes (evaluate (literal-tree form leaves) area '() (make-style))
              :key #'identity))

(defun leaf-proxies (leaves)
  "LEAVES, windows, with each window replaced by its proxy, as the observer
keys sizes."
  (loop for (name . window) in leaves collect (cons name (window-proxy window))))

(defun wm-alive-p ()
  "True while orrery is running and river has not finished with it. Reads a
flag only: it asks for no manage sequence.

A protocol error signals outside DISPATCH-WAYLAND-EVENT, with no SKIP-EVENT
restart, so under `just integration` (debugger disabled) it ends the process.
The process surviving is the real witness; in a REPL this flag alone would not
show it."
  (let ((wm *wm*))
    (and wm (not (wm-finished-p wm)))))

;;; A passive observer of river's events, for tests that must see what REFRESH
;;; alone causes (RV-007 F-4). IN-WM sends manage_dirty, the same request as
;;; REFRESH, so a test that polls through it re-arranges the windows itself.
;;; The observer instead records, on the WM thread and after orrery's own
;;; handler, each size river reports, each manage sequence that finishes, and
;;; what river sends a bindings-seat: the modifier bits of each modifiers_update
;;; (OBSERVER-MODIFIERS, newest first) and how many ate_unbound_key events came
;;; (OBSERVER-EATEN-COUNT); each window_interaction's window proxy
;;; (OBSERVED-INTERACTIONS, oldest first), each shell surface_interaction's
;;; surface proxy (OBSERVED-SURFACE-INTERACTIONS, oldest first); each op event
;;; river sends, each modifiers_update's bits and each manage_start, in one
;;; ordered record (OBSERVER-EVENTS, newest first, which OBSERVED-SEQUENCES groups
;;; into finished sequences); and whether river sent finished, which ends a
;;; graceful stop (OBSERVER-FINISHED).
;;; The test thread reads the record under its lock, which asks river for
;;; nothing. The methods stay defined but record only while an observer is
;;; installed.

(defstruct (observer (:constructor make-observer ()))
  (lock (sb-thread:make-mutex :name "orrery test observer"))
  (sizes (make-hash-table :test 'eq))   ; window proxy -> (width height), latest
  (manage-count 0)                      ; manage sequences finished
  (sequences 0)                         ; manage and render sequences seen
  (settling nil)                        ; semaphore to signal once river is idle
  (modifiers '())                       ; NEW bits of each modifiers_update, newest first
  (eaten-count 0)                       ; ate_unbound_key events
  (interactions '())                    ; window proxies, newest first
  (surfaces '())                        ; shell surface proxies, newest first
  (events '())                          ; op, modifier and manage_start events, newest first
  (finished nil))                       ; true once river sent finished

(defvar *observer* nil
  "The installed observer, or NIL. Set globally, not bound: the WM thread
reads it.")

(defun call-observing (observer function)
  "Call FUNCTION with OBSERVER's lock held and OBSERVER as its argument; do
nothing when OBSERVER is NIL."
  (when observer
    (sb-thread:with-mutex ((observer-lock observer))
      (funcall function observer))))

(defmethod rwm:river-window-v1-dimensions :after ((proxy rwm:river-window-v1) width height)
  (call-observing *observer*
                  (lambda (observer)
                    (setf (gethash proxy (observer-sizes observer)) (list width height)))))

(defmethod rwm:river-window-manager-v1-manage-start :after
    ((manager rwm:river-window-manager-v1))
  ;; After orrery's method, which has sent manage_finish: the sequence is over.
  ;; A sequence an error ended early (skip-event) is not counted.
  (call-observing *observer*
                  (lambda (observer)
                    (incf (observer-manage-count observer))
                    (push '(:manage-start) (observer-events observer)))))

(defmethod rwm:river-window-manager-v1-finished :after
    ((manager rwm:river-window-manager-v1))
  (call-observing *observer* (lambda (observer) (setf (observer-finished observer) t))))

(defmethod xkb-bindings:river-xkb-bindings-seat-v1-modifiers-update :after
    ((proxy xkb-bindings:river-xkb-bindings-seat-v1) old new)
  ;; What river sent, whatever orrery's handler made of it. NEW arrives
  ;; unmarshalled as a bitfield: (bits . keywords); the record keeps the bits.
  (declare (ignore old))
  (call-observing *observer*
                  (lambda (observer)
                    (let ((bits (car new)))
                      (push bits (observer-modifiers observer))
                      (push (list :modifiers bits) (observer-events observer))))))

(defmethod xkb-bindings:river-xkb-bindings-seat-v1-ate-unbound-key :after
    ((proxy xkb-bindings:river-xkb-bindings-seat-v1))
  (call-observing *observer* (lambda (observer) (incf (observer-eaten-count observer)))))

(defmethod rwm:river-seat-v1-window-interaction :after
    ((proxy rwm:river-seat-v1) window)
  (declare (ignore proxy))
  (call-observing *observer*
                  (lambda (observer) (push window (observer-interactions observer)))))

(defmethod rwm:river-seat-v1-shell-surface-interaction :after
    ((proxy rwm:river-seat-v1) surface)
  (declare (ignore proxy))
  (call-observing *observer*
                  (lambda (observer) (push surface (observer-surfaces observer)))))

(defmethod rwm:river-seat-v1-op-delta :after
    ((proxy rwm:river-seat-v1) dx dy)
  (declare (ignore proxy))
  (call-observing *observer*
                  (lambda (observer)
                    (push (list :op-delta dx dy) (observer-events observer)))))

(defmethod rwm:river-seat-v1-op-release :after
    ((proxy rwm:river-seat-v1))
  (declare (ignore proxy))
  (call-observing *observer*
                  (lambda (observer) (push '(:op-release) (observer-events observer)))))

(defmacro with-observer (&body body)
  "Run BODY with a fresh observer installed; uninstall it afterwards."
  `(progn
     (setf *observer* (make-observer))
     (unwind-protect (progn ,@body)
       (setf *observer* nil))))

(defun observed (function)
  "FUNCTION called on the installed observer, under its lock."
  (call-observing (or *observer* (error "No observer is installed.")) function))

(defun observed-sizes-p (expected)
  "True when the latest size river reported for each (proxy width height) of
EXPECTED is that width and height."
  (observed (lambda (observer)
              (every (lambda (entry)
                       (equal (rest entry)
                              (gethash (first entry) (observer-sizes observer))))
                     expected))))

(defun await-observed-sizes (expected)
  "Wait passively until OBSERVED-SIZES-P holds for EXPECTED; true if it did."
  (wait-for (lambda () (observed-sizes-p expected))))

(defun await-new-proxy (known)
  "Wait passively until river reports a size for a window proxy not among
KNOWN; return that proxy, or NIL if none came."
  (wait-for (lambda ()
              (observed (lambda (observer)
                          (loop for proxy being the hash-keys of (observer-sizes observer)
                                unless (member proxy known) return proxy))))))

(defun observed-manage-count ()
  "How many manage sequences have finished since the observer was installed."
  (observed #'observer-manage-count))

(defun observed-surface-interactions ()
  "The shell surface proxies river reported interacting with since the observer
was installed, oldest first."
  (observed (lambda (observer) (reverse (observer-surfaces observer)))))

(defun observed-interactions ()
  "The window proxies river reported interacting with since the observer was
installed, oldest first."
  (observed (lambda (observer) (reverse (observer-interactions observer)))))

(defun observed-sequences ()
  "The manage sequences river finished since the observer was installed, oldest
first: each a list, oldest first, of the events ((:op-delta dx dy),
(:op-release) and (:modifiers bits)) river delivered before that sequence's
manage_start. Events after the last manage_start belong to no finished
sequence yet and are left out."
  (observed
   (lambda (observer)
     (let ((sequences '())
           (current '()))
       (dolist (event (reverse (observer-events observer)))
         (if (eq (first event) :manage-start)
             (progn (push (reverse current) sequences)
                    (setf current '()))
             (push event current)))
       (reverse sequences)))))

;;; Knowing that river is idle. river starts a sequence only as the next step of
;;; an open one, or from an idle callback of its event loop, which runs at the
;;; end of the pass that read the request; its replies go out after that. So once
;;; a render sequence has ended, send a sync, and a second when the first is
;;; answered: river reads the second only after any sequence it owed has started,
;;; and that start reaches orrery before the second answer (CHR-028). This says
;;; nothing of what a client may yet do.

(defclass test-sync (wl:wl-callback)
  ((then :initarg :then :reader sync-then))
  (:documentation "A wl_display.sync that calls THEN once river answers."))

(defmethod wl:wl-callback-done ((sync test-sync) serial)
  (declare (ignore serial))
  (wl:wayland-destroy sync)             ; wl-callback-destroy is broken (ISS-047)
  (funcall (sync-then sync)))

(defun call-after-syncs (count observer function)
  "Call FUNCTION after COUNT syncs, each sent once the one before is answered, or
never, if OBSERVER sees a sequence first. On the WM thread only: the bindings'
table of proxies has no lock."
  (let ((sequences (observer-sequences observer)))
    (labels ((next (left)
               (when (= sequences (observer-sequences observer))
                 (if (zerop left)
                     (funcall function)
                     (wl:wl-display-sync
                      (wm-display *wm*)
                      (make-instance 'test-sync :then (lambda () (next (1- left)))))))))
      (next count))))

(defmethod rwm:river-window-manager-v1-manage-start :before
    ((manager rwm:river-window-manager-v1))
  (call-observing *observer* (lambda (observer) (incf (observer-sequences observer)))))

(defmethod rwm:river-window-manager-v1-render-start :after
    ((manager rwm:river-window-manager-v1))
  ;; After orrery's method, which has sent render_finish: the sequence is over.
  (let* ((observer *observer*)
         (settling (and observer (observer-settling observer))))
    (when observer
      (incf (observer-sequences observer)))
    (when settling
      (call-after-syncs 2 observer (lambda ()
                                     (setf (observer-settling observer) nil)
                                     (sb-thread:signal-semaphore settling))))))

(defun call-in-wm-settled (function)
  "Call FUNCTION on the WM thread, as CALL-IN-WM does, and answer as it did once
river is idle: no sequence is open and none is owed. Needs an observer.

The last IN-WM before an F-4 step needs this. IN-WM returns once its thunk
ran, but the same manage sequence then runs ARRANGE: a rule redefined at once
could be used by that sequence, and a test would pass without REFRESH.

FUNCTION waits until its sequence has been asked for: when river had already
started one, the request could otherwise come after river was found idle. No
other sequence is asked for, so a test may count the ones it causes."
  (let ((observer (or *observer* (error "No observer is installed.")))
        (asked (sb-thread:make-semaphore :name "orrery test asked"))
        (idle (sb-thread:make-semaphore :name "orrery test idle"))
        (answer nil))
    (orrery.session::post-to-manage
     (or *wm* (error 'not-running))
     (lambda ()
       (sb-thread:wait-on-semaphore asked :timeout 10)
       (setf answer (handler-case (let ((values (multiple-value-list (funcall function))))
                                    (lambda () (values-list values)))
                      (serious-condition (condition) (lambda () (error condition))))
             (observer-settling observer) idle)))
    (sb-thread:signal-semaphore asked)
    (unless (sb-thread:wait-on-semaphore idle :timeout 10)
      (error "The WM never went idle."))
    (funcall answer)))

(defmacro in-wm-settled (&body body)
  "Run BODY on the WM thread as IN-WM does; return once the WM is idle. See
CALL-IN-WM-SETTLED."
  `(call-in-wm-settled (lambda () ,@body)))

(defun await-idle-after (count)
  "Wait until more than COUNT manage sequences have finished, then until the WM
is idle, which takes a sequence of its own; true if they finished in time."
  (when (wait-for (lambda () (> (observed-manage-count) count)))
    (in-wm-settled nil)
    t))

(defun tile-two-windows (&key (focus 'a))
  "Spawn two foot windows, tile them as (share-h () a b), focus the one named
FOCUS and wait for both to report their planned sizes; return (values a b), the
windows. Needs an observer (IN-WM-SETTLED)."
  (spawn-windows 2)
  (await-plan-sizes)
  (let ((leaves (named-windows '(a b))))
    (in-wm-settled (install-tree '(share-h () a b) leaves)
                   (setf (seat-focus (current-seat) (presented-cell))
                         (first (windows-named (list focus) leaves))))
    (await-plan-sizes)
    (values (leaf 'a leaves) (leaf 'b leaves))))

;;; A passive observer of the requests orrery sends, for tests that check what
;;; orrery asked river for and in what order (EX-6). The generated request
;;; functions are plain functions, and src/ has no test hook (ADR-003), so while
;;; installed the observer swaps the global definition of each request function
;;; it wraps for a recorder, which records and then calls the original, and it
;;; puts every original back afterwards.
;;;
;;; The record is a list of entries, oldest first. An entry is one of:
;;;
;;;   (REQUEST PROXY . ARGUMENTS)  a request sent. REQUEST is the request
;;;                                function's symbol, PROXY the object it was
;;;                                sent on, ARGUMENTS the rest of the call's
;;;                                arguments as passed. A new_id is among them:
;;;                                the caller makes the new proxy and passes it,
;;;                                so get_node is recorded as
;;;                                (RWM:RIVER-WINDOW-V1-GET-NODE WINDOW NODE).
;;;                                Return values are not kept; a constructor
;;;                                returns the proxy it was passed.
;;;   (:RENDER-START MANAGER)      the render-start mark: river began a render
;;;                                sequence on MANAGER.
;;;
;;; The render-finish mark is the entry of the render_finish request,
;;; (RWM:RIVER-WINDOW-MANAGER-V1-RENDER-FINISH MANAGER), which is recorded
;;; whatever interfaces a test names. A render bracket is the entries between
;;; a render-start mark and the first render-finish after it.
;;;
;;; Requests are sent from the WM thread and, through the gate, from others.
;;; Each entry is recorded under the observer's lock, before the request is
;;; sent, so entries are in the order their senders took the lock, and a
;;; request whose sending then fails is still recorded.

(defstruct (request-observer (:constructor make-request-observer ()))
  (lock (sb-thread:make-mutex :name "orrery request observer"))
  (entries '())                         ; newest first
  (times (make-hash-table :test 'eq)))  ; entry -> time noted for it (see NOTE-TIME)

(defvar *request-observer* nil
  "The installed request observer, or NIL. Set globally, not bound: the WM
thread reads it.")

(defun record-request (entry)
  "Record ENTRY in the installed request observer; do nothing when none is."
  (let ((observer *request-observer*))
    (when observer
      (sb-thread:with-mutex ((request-observer-lock observer))
        (push entry (request-observer-entries observer))))))

(defmethod rwm:river-window-manager-v1-render-start :before
    ((manager rwm:river-window-manager-v1))
  ;; :before, not :after: orrery's method sends render_finish, so a mark
  ;; recorded after it would follow its render-finish and no request of the
  ;; sequence would lie between the two (RV-019 F-5).
  (record-request (list :render-start manager)))

(defun interface-requests (interface)
  "The protocol name of INTERFACE, a Wayland interface's class symbol, and the
names of its requests in opcode order: (values name requests)."
  (destructuring-bind (name version requests events)
      (read-interface (proxy-interface interface))
    (declare (ignore version events))
    (values name (mapcar #'first requests))))

(defun interface-request-functions (interface)
  "The functions that send the requests of INTERFACE, a Wayland interface's
class symbol: one per INTERFACE-REQUESTS name, named as the generator names
it; then <interface>-destroy, which the generator defines when the interface
has no destroy request (except wl_display). Signals an error for a name that
is not a plain function, so an event's generic function is never wrapped."
  (multiple-value-bind (name requests) (interface-requests interface)
    (flet ((request-function (request)
             (let ((symbol (find-symbol (com.andrewsoutar.cl-wayland-client/utils:lispify
                                         name request)
                                        (symbol-package interface))))
               (unless (and symbol (fboundp symbol)
                            (not (typep (fdefinition symbol) 'generic-function)))
                 (error "~A::~A has no request function: found ~S." name request symbol))
               symbol)))
      (mapcar #'request-function
              ;; wl_display has neither: libwayland destroys it on disconnect.
              (if (or (member "destroy" requests :test #'string=)
                      (string= name "wl_display"))
                  requests
                  (append requests (list "destroy")))))))

(defun observed-request-functions (interfaces)
  "The request functions an observer of INTERFACES wraps: each one's
INTERFACE-REQUEST-FUNCTIONS, then render_finish, the render-finish mark."
  (remove-duplicates
   (append (mapcan #'interface-request-functions interfaces)
           (list 'rwm:river-window-manager-v1-render-finish))
   :from-end t))

(defun now-microseconds ()
  "The monotonic clock's reading, in microseconds. GET-INTERNAL-REAL-TIME ticks
about once a millisecond here, too coarse to time a switch that takes a few."
  (multiple-value-bind (seconds nanoseconds)
      (sb-unix:clock-gettime sb-unix:clock-monotonic)
    (+ (* seconds 1000000) (floor nanoseconds 1000))))

(defun note-time (entry)
  "Note the time now, in microseconds, for ENTRY, one of the installed request
observer's entries."
  (let ((observer *request-observer*)
        (now (now-microseconds)))
    (when observer
      (sb-thread:with-mutex ((request-observer-lock observer))
        (setf (gethash entry (request-observer-times observer)) now)))))

(defun entry-time (entry)
  "The time noted for ENTRY, or NIL: none yet, or never noted."
  (let ((observer (or *request-observer* (error "No request observer is installed."))))
    (sb-thread:with-mutex ((request-observer-lock observer))
      (gethash entry (request-observer-times observer)))))

(defun recording-request (request original)
  "A function that records a call as an entry for REQUEST, then returns what
ORIGINAL returns for the same arguments. The render-finish entry is also timed,
after the send: the entry is recorded before it, so its time is noted apart."
  (lambda (proxy &rest arguments)
    (let ((entry (list* request proxy arguments)))
      (record-request entry)
      (multiple-value-prog1 (apply original proxy arguments)
        (when (eq request 'rwm:river-window-manager-v1-render-finish)
          (note-time entry))))))

(defmethod xkb-bindings:river-xkb-binding-v1-pressed :before
    ((proxy xkb-bindings:river-xkb-binding-v1))
  ;; Receipt of river's pressed event, before orrery's method posts the work:
  ;; the start of the timing measurement (design § Tier 4).
  (let ((entry (list :pressed proxy)))
    (record-request entry)
    (note-time entry)))

(defun call-with-request-observer (interfaces thunk)
  "Call THUNK with a fresh request observer installed and the request functions
of INTERFACES (OBSERVED-REQUEST-FUNCTIONS) recording; afterwards, also on a
non-local exit, uninstall it and restore every original definition."
  (when *request-observer*
    (error "A request observer is already installed."))
  (let ((wrapped (observed-request-functions interfaces)))
    (call-with-definitions
     (loop for request in wrapped
           collect (cons request (recording-request request (fdefinition request))))
     (lambda ()
       (setf *request-observer* (make-request-observer))
       (unwind-protect (funcall thunk)
         (setf *request-observer* nil))))))

(defmacro with-request-observer ((&rest interfaces) &body body)
  "Run BODY observing the requests sent on INTERFACES, unevaluated class
symbols such as RWM:RIVER-WINDOW-V1 or the core WL-SURFACE. See
CALL-WITH-REQUEST-OBSERVER; read the record with OBSERVED-REQUESTS."
  `(call-with-request-observer ',interfaces (lambda () ,@body)))

(defun observed-requests ()
  "A copy of the installed request observer's entries, oldest first, read
under its lock."
  (let ((observer (or *request-observer* (error "No request observer is installed."))))
    (sb-thread:with-mutex ((request-observer-lock observer))
      (reverse (request-observer-entries observer)))))

(defun requests-named (request entries)
  "The entries of ENTRIES for REQUEST, a request function's symbol, in order."
  (remove request entries :key #'first :test-not #'eq))

(defun render-mark-p (entry)
  "True when ENTRY is a render-start or render-finish mark."
  (member (first entry) '(:render-start rwm:river-window-manager-v1-render-finish)))

(defun render-brackets (entries)
  "The render brackets of ENTRIES, in order: for each render-start mark that
a render-finish follows before the next render-start, the list of entries
between the two, in order. A render-finish no start opened, and the entries of
a sequence no render-finish closed, are in no bracket. Second value: the
render-finish entry that closes each bracket, in the same order."
  (let ((brackets '())
        (closes '())
        (open nil))
    (dolist (entry entries (values (nreverse brackets) (nreverse closes)))
      (case (first entry)
        (:render-start (setf open (list '())))
        (rwm:river-window-manager-v1-render-finish
         (when open
           (push (nreverse (car open)) brackets)
           (push entry closes)
           (setf open nil)))
        (t (when open (push entry (car open))))))))

(defun in-render-bracket-p (entry entries)
  "True when ENTRY, itself one of ENTRIES (compared with EQ), lies in one of
their render brackets."
  (some (lambda (bracket) (member entry bracket :test #'eq))
        (render-brackets entries)))

;;; Timing a context switch (design § Verification → Tier 4; RV-040 F-5). The
;;; start is the pressed mark above; the finish is the render_finish of the
;;; first render sequence after it that shows exactly the incoming windows and
;;; hides the outgoing ones. The sets are proxies, from the test's own record of
;;; which windows it put in each context, never from a stored plan.

(defun requested-proxies (request bracket)
  "The proxies REQUEST (a request function's symbol) was sent on in BRACKET."
  (mapcar #'second (requests-named request bracket)))

(defun switch-render-p (bracket incoming outgoing)
  "True when BRACKET, a render bracket, sends show to exactly the INCOMING
proxies and hide to every one of OUTGOING, proxies, that INCOMING lacks."
  (and (null (set-exclusive-or incoming
                               (requested-proxies 'rwm:river-window-v1-show bracket)))
       (subsetp (set-difference outgoing incoming)
                (requested-proxies 'rwm:river-window-v1-hide bracket))))

(defun switch-finish-time (entries pressed incoming outgoing)
  "The time the render_finish of the first render bracket after PRESSED, an
entry of ENTRIES, that SWITCH-RENDER-P accepts was sent; NIL when there is none
yet, or its send has not finished."
  (multiple-value-bind (brackets closes)
      (render-brackets (rest (member pressed entries :test #'eq)))
    (let ((match (position-if (lambda (bracket) (switch-render-p bracket incoming outgoing))
                              brackets)))
      (and match (entry-time (nth match closes))))))

(defun percentile (fraction values)
  "The FRACTION percentile of VALUES by nearest rank: the ceiling(FRACTION * n)th
smallest."
  (let ((sorted (sort (copy-list values) #'<)))
    (nth (1- (ceiling (* fraction (length sorted)))) sorted)))

(defun microseconds-ms (microseconds)
  "MICROSECONDS in milliseconds."
  (/ microseconds 1000.0))

(defparameter *switch-timeout* 1
  "Seconds after the pressed event within which a switch's render must match.")

(defun measure-step (display binding key incoming outgoing)
  "Press KEY, whose river binding object is BINDING, and measure the switch
from OUTGOING to INCOMING, proxies: (values milliseconds nil) from pressed to the
matching render's finish, or (values nil reason) when no pressed event comes or no
matching render finishes within *SWITCH-TIMEOUT*. Reads only the record; it
asks river for nothing while it waits."
  (let ((before (length (observed-requests))))
    (press display key)
    (flet ((pressed ()
             (find-if (lambda (entry) (and (eq :pressed (first entry))
                                           (eq binding (second entry))))
                      (nthcdr before (observed-requests)))))
      (let ((pressed (wait-for #'pressed)))
        (if (null pressed)
            (values nil (format nil "no pressed event for ~A" key))
            (let* ((start (entry-time pressed))
                   (finish (wait-for (lambda ()
                                       (switch-finish-time (observed-requests) pressed
                                                           incoming outgoing))
                                     :timeout *switch-timeout* :interval 0.005)))
              (if (and finish (<= (- finish start)
                                  (* *switch-timeout* 1000000)))
                  (values (microseconds-ms (- finish start)) nil)
                  (values nil (format nil "no render matched within ~D s after pressed for ~A"
                                      *switch-timeout* key)))))))))

(defun measure-switches (display steps)
  "Run STEPS, each (KEY BINDING INCOMING OUTGOING TIMED-P), in order with
MEASURE-STEP: (values samples failure), SAMPLES the milliseconds of the timed
steps. The first step that fails ends the run with FAILURE, its reason."
  (loop for (key binding incoming outgoing timed-p) in steps
        for (ms reason) = (multiple-value-list
                           (measure-step display binding key incoming outgoing))
        unless ms return (values samples reason)
        when timed-p collect ms into samples
        finally (return (values samples nil))))

(defun timing-problems (samples failure bound)
  "What makes SAMPLES, the milliseconds MEASURE-SWITCHES measured, or its FAILURE,
fail BOUND, the allowed p95 in milliseconds: a list of strings, empty when it
holds. A failed sample fails; so does a measurement with no sample."
  (append (and failure (list failure))
          (and (null samples) (list "no successful sample"))
          (and samples (> (percentile 0.95 samples) bound)
               (list (format nil "p95 ~,1F ms is over the ~D ms bound"
                             (percentile 0.95 samples) bound)))))

;;; Stopping: after stop, orrery sends river nothing but the manage_finish that
;;; closes the stopping sequence and, once river has sent finished, the
;;; destructors of its teardown (design § Stopping; ISS-005).

;;; The interfaces orrery sends requests on, by class symbol: what an observer
;;; must wrap for "nothing else was sent" to mean what it says.

(defparameter *render-side-interfaces*
  '(com.andrewsoutar.cl-wayland-client:wl-surface
    com.andrewsoutar.cl-wayland-client:wl-buffer
    com.andrewsoutar.cl-wayland-client:wl-shm-pool
    com.andrewsoutar.cl-wayland-client:wl-shm
    com.andrewsoutar.cl-wayland-client:wl-compositor
    com.andrewsoutar.cl-wayland-client:wl-region
    rwm:river-window-manager-v1 rwm:river-window-v1
    rwm:river-decoration-v1 rwm:river-shell-surface-v1
    rwm:river-node-v1 rwm:river-seat-v1 rwm:river-output-v1
    orrery.wm::wp-viewporter orrery.wm::wp-viewport
    orrery.wm::wp-single-pixel-buffer-manager-v1
    idle:ext-idle-notifier-v1 idle:ext-idle-notification-v1)
  "The window manager and every interface the manage and render steps and the
chrome send requests on: all but the xkb bindings.")

(defparameter *all-interfaces*
  (append *render-side-interfaces*
          '(xkb-bindings:river-xkb-bindings-v1
            xkb-bindings:river-xkb-bindings-seat-v1
            xkb-bindings:river-xkb-binding-v1
            layer-shell:river-layer-shell-v1
            layer-shell:river-layer-shell-seat-v1))
  "Every interface orrery sends requests on.")

(defmacro with-all-requests-observed (&body body)
  "Run BODY as WITH-REQUEST-OBSERVER does, observing *ALL-INTERFACES*."
  `(call-with-request-observer *all-interfaces* (lambda () ,@body)))

(defparameter *teardown-requests*
  '(rwm:river-output-v1-destroy
    com.andrewsoutar.cl-wayland-client:wl-compositor-release
    com.andrewsoutar.cl-wayland-client:wl-shm-release
    layer-shell:river-layer-shell-v1-destroy
    orrery.wm::wp-viewporter-destroy
    idle:ext-idle-notifier-v1-destroy
    orrery.wm::wp-single-pixel-buffer-manager-v1-destroy
    xkb-bindings:river-xkb-bindings-v1-destroy
    rwm:river-window-manager-v1-destroy)
  "The requests orrery may send after the manage_finish that closes the
stopping sequence. River announces its outputs removed once the window manager
has stopped, and the removed handler destroys each one; then RUN releases the
globals, wl_compositor and wl_shm by their release requests when bound at a
version that has one. The destructors of the manage steps (a binding, a
bindings-seat, a layer-shell seat, a seat, a window, a node) are not among
them: those steps never run after stop. With chrome, RUN's teardown would
destroy its surfaces too; no stop row has any (the zero style).")

(defun teardown-request-p (entry)
  "True when ENTRY is one of the *TEARDOWN-REQUESTS*."
  (member (first entry) *teardown-requests*))

(defun check-quiet-after-stop (entries)
  "Check that ENTRIES, a request observer's record of a whole orrery run, hold
exactly one stop, that the next entry is the manage_finish closing its
sequence, that no render sequence starts after it, and that every later entry
is a teardown request (TEARDOWN-REQUEST-P)."
  (let* ((stops (requests-named 'rwm:river-window-manager-v1-stop entries))
         (after (rest (member (first stops) entries :test #'eq)))
         (names (mapcar #'first after)))
    (is (= 1 (length stops)) "~D stop requests were sent" (length stops))
    (is (eq 'rwm:river-window-manager-v1-manage-finish (first names))
        "the stopping sequence did not end at stop; after it: ~S" names)
    (is (not (member :render-start names))
        "river started a render sequence after stop: ~S" names)
    (is (every #'teardown-request-p (rest after))
        "orrery sent more than its teardown after stop: ~S" names)))

(defmacro with-quiet-stop-checked (&body body)
  "Run BODY, which starts and stops orrery, with every request observed
\(WITH-ALL-REQUESTS-OBSERVED); then CHECK-QUIET-AFTER-STOP on the record.
Return the record, oldest first."
  (let ((entries (gensym "ENTRIES")))
    `(let ((,entries (with-all-requests-observed
                       ,@body
                       (observed-requests))))
       (check-quiet-after-stop ,entries)
       ,entries)))

(defun await-wm-thread-end (wm)
  "Wait until WM's thread has ended; fail the test if it does not."
  (is (wait-for (lambda () (not (sb-thread:thread-alive-p (wm-thread wm)))))
      "the WM thread is still alive"))

;;; A passive observer of wl_buffer.release, which river sends once it no
;;; longer reads a buffer: the witness that a buffer was attached and committed
;;; (design § Headless river test, step 2). A :before method records the
;;; released wl_buffer proxy before orrery's own handler runs, so what river
;;; sent is recorded whatever that handler does, or whether it exists. The
;;; method stays defined but records only while an observer is installed.

(defstruct (release-observer (:constructor make-release-observer ()))
  (lock (sb-thread:make-mutex :name "orrery release observer"))
  (buffers '()))                        ; wl_buffer proxies released, newest first

(defvar *release-observer* nil
  "The installed release observer, or NIL. Set globally, not bound: the WM
thread reads it.")

(defmethod com.andrewsoutar.cl-wayland-client:wl-buffer-release :before
    ((proxy com.andrewsoutar.cl-wayland-client:wl-buffer))
  (let ((observer *release-observer*))
    (when observer
      (sb-thread:with-mutex ((release-observer-lock observer))
        (push proxy (release-observer-buffers observer))))))

(defmacro with-release-observer (&body body)
  "Run BODY with a fresh release observer installed; uninstall it afterwards."
  `(progn
     (setf *release-observer* (make-release-observer))
     (unwind-protect (progn ,@body)
       (setf *release-observer* nil))))

(defun released-buffers ()
  "The wl_buffer proxies river released since the release observer was
installed, oldest first, read under its lock."
  (let ((observer (or *release-observer* (error "No release observer is installed."))))
    (sb-thread:with-mutex ((release-observer-lock observer))
      (reverse (release-observer-buffers observer)))))

(defun await-release-of (proxy)
  "Wait passively until river releases the wl_buffer PROXY; true if it did."
  (wait-for (lambda () (member proxy (released-buffers) :test #'eq))))

;;; Skipping WM-thread errors. `just integration` runs SBCL with the debugger
;;; disabled, so an error nothing handles on the WM thread ends the process.
;;; These tests install the session's own hook (src/session/skipping.lisp),
;;; which skips every error in an event handler, not only an expected one
;;; (RV-009 F-2), so a test asserts on what was recorded.

(defun call-skipping-wm-errors (function)
  "Call FUNCTION with the WM thread skipping errors, as the session WM does, into
a fresh, unbounded error log. Set globally, not bound: the WM thread reads them."
  (let ((log *error-log*)
        (skip *skip-wm-errors*))
    (setf *error-log* (make-error-log :capacity most-positive-fixnum)
          *skip-wm-errors* t)
    (unwind-protect (funcall function)
      (setf *skip-wm-errors* skip
            *error-log* log))))

(defmacro with-skipped-wm-errors (&body body)
  "Run BODY skipping and recording every error in a WM-thread event handler.
Wrap it outside WITH-SESSION, so errors while orrery stops are skipped too."
  `(call-skipping-wm-errors (lambda () ,@body)))

;;; A fault in the ordinary steps of a manage sequence, for tests that skip
;;; the errors it causes.

(defun inject-keymap-failure (not-a-keymap)
  "Make every manage sequence fail before ARRANGE: set *ROOT-KEYMAP* on the WM
thread to NOT-A-KEYMAP, which RECONCILE-BINDINGS refuses with a type error.
It is set directly, as UPDATE-KEYMAP would refuse it. Return a function of no
arguments that puts the keymap back."
  (let ((keymap (in-wm (shiftf (symbol-value '*root-keymap*) not-a-keymap))))
    (lambda () (in-wm (setf (symbol-value '*root-keymap*) keymap)))))

(defun injected-error-p (condition datum)
  "True when CONDITION is the type error a keymap variable holding DATUM, not
a keymap, makes RECONCILE-BINDINGS signal."
  (and (typep condition 'type-error)
       (eq datum (type-error-datum condition))))

(defun wait-for-seat ()
  "Wait until the WM has a seat; fail the test if none arrives."
  (is-eventually (in-wm (current-seat)) "river announced no seat"))

(defun primary-seat-value (reader)
  "READER applied to the primary seat on the WM thread, or NIL while the WM
has no seat."
  (in-wm (let ((seat (current-seat)))
           (and seat (funcall reader seat)))))

(defun current-seat-proxy ()
  "The proxy of the primary seat."
  (in-wm (seat-proxy (current-seat))))

(defun current-seat-keymap ()
  "The keymap symbol of the primary seat: *ROOT-KEYMAP* at root, else its mode."
  (in-wm (seat-keymap (current-seat))))

(defun await-mode (keymap-symbol)
  "Wait until the primary seat's keymap symbol is KEYMAP-SYMBOL; fail the test
if it never is."
  (is-eventually (eq keymap-symbol (current-seat-keymap))
                 "the seat never reached ~S; it is in ~S"
                 keymap-symbol (current-seat-keymap)))

(defun await-root ()
  "Wait until the primary seat is back at root (see AWAIT-MODE)."
  (await-mode '*root-keymap*))

(defun await-watched (mask)
  "Wait until the primary seat watches the modifier bits MASK, then for one
more manage sequence, so the one that sent modifiers_watch has ended."
  (is-eventually (eql mask (in-wm (seat-watched (current-seat))))
                 "the seat never watched ~S; it watches ~S"
                 mask (in-wm (seat-watched (current-seat))))
  (in-wm nil))

(defun await-eating ()
  "Wait until the primary seat has eating armed, then for one more manage
sequence, so the one that sent ensure_next_key_eaten has ended."
  (is-eventually (in-wm (seat-eating-p (current-seat)))
                 "the seat never armed eating")
  (in-wm nil))

(defun press-and-await-focus-change (display key-string)
  "Press KEY-STRING, then wait until the primary seat's focus is another
window, so text typed next goes to it. River applies the focus after orrery
decides it."
  (let ((before (in-wm (seat-focus (current-seat) (presented-cell)))))
    (press display key-string)
    (is-eventually (let ((now (in-wm (seat-focus (current-seat) (presented-cell)))))
                     (and now (not (eq now before))))
                   "~A never moved the focus from ~S" key-string before)))

;;; Binding objects: the river proxies a seat holds per key or button.

(defun seat-binding (key-string)
  "The binding object the current seat holds for KEY-STRING, a key, a button or a
wheel, or NIL."
  (primary-seat-value
   (lambda (seat)
     (gethash (designator-trigger (parse-key key-string)) (seat-bindings seat)))))

(defun seat-binding-count ()
  "How many binding objects the current seat holds, or NIL without a seat."
  (primary-seat-value (lambda (seat) (hash-table-count (seat-bindings seat)))))

(defun binding-object-p (object)
  "True when OBJECT is a proxy of one of river's three binding interfaces."
  (typep object '(or xkb-bindings:river-xkb-binding-v1 rwm:river-pointer-binding-v1
                  axis-bindings:river-axis-binding-v1)))

(defun await-binding (key-string)
  "Wait until the seat holds a binding object for KEY-STRING; fail the test if
it never does."
  (is-eventually (binding-object-p (seat-binding key-string))
                 "no binding object for ~A, got ~S"
                 key-string (seat-binding key-string)))

(defun bind-and-wait (key-string command)
  "Bind KEY-STRING to COMMAND and wait until the seat holds its binding object."
  (bind key-string command)
  (await-binding key-string))

;;; Recording windows: a foot running cat, with a file of its own, so a test
;;; can see from the client side which window river gave the keyboard to.

(defvar *recording-windows* 0
  "How many recording windows this image has made, for unique file names.")

(defun spawn-recording-window ()
  "Spawn a foot running cat > FILE and wait until the current cell's tree holds
its window. Return FILE, which gets typed text, and the window."
  (let ((file (merge-pathnames (format nil "window-~D.txt" (incf *recording-windows*))
                               *session-directory*))
        (before (tree-windows (current-tree))))
    (spawn (format nil "foot sh -c ~A"
                   (uiop:escape-shell-token
                    (format nil "cat > ~A"
                            (uiop:escape-shell-token
                             (uiop:native-namestring file))))))
    (values file
            (or (wait-for (lambda ()
                            (find-if-not (lambda (window) (member window before))
                                         (tree-windows (current-tree)))))
                (error "No recording window appeared: the tree still holds ~D window~:P."
                       (length before))))))


(defun spawn-recording-windows (count)
  "Spawn COUNT recording windows, one after another, and wait until the last
has the focus. Return ((file . window) ...), oldest first."
  (let ((spawned (loop repeat count
                       collect (multiple-value-bind (file window) (spawn-recording-window)
                                 (cons file window)))))
    (is-eventually (eq (cdr (car (last spawned)))
                       (in-wm (seat-focus (current-seat) (presented-cell))))
                   "the newest window never took the focus")
    spawned))

(defun typed-text (file)
  "What has been typed into FILE so far, or \"\" when there is no file yet."
  (if (probe-file file) (uiop:read-file-string file) ""))

(defun type-line (display key)
  "Press KEY, then Return, so a recording window writes the line to its file."
  (press display key)
  (press display "Return"))

(defun await-text (file text)
  "Wait until FILE contains TEXT; fail the test if it never does."
  (is-eventually (search text (typed-text file))
                 "~S never reached the file, which holds ~S" text (typed-text file)))

;;; Recording commands: test commands that note each run, so a binding test
;;; can see a press reach orrery. RECORD-SEAT notes into one list; the others
;;; note into MARKS. Both are WM thread only.

(defvar *recorded-seats* '()
  "Proxies of the seats RECORD-SEAT ran for, newest first.")

(defvar *marks* '()
  "What RECORD-OTHER, RECORD-MODE and RECORD-CONTEXT noted, newest first.")

(defun record-seat ()
  "A command for tests: record the proxy of the seat it runs for."
  (push (seat-proxy *seat*) *recorded-seats*))

(defun record-other ()
  "A command for tests, other than RECORD-SEAT: note that it ran."
  (push :other *marks*))

(defun record-mode ()
  "A command for tests: note the keymap symbol of *SEAT*, its mode or root."
  (push (list :mode (seat-keymap *seat*)) *marks*))

(defun record-context ()
  "A command for tests: note the thread it ran on and the proxy of *SEAT*."
  (push (list :context sb-thread:*current-thread* (and *seat* (seat-proxy *seat*)))
        *marks*))


(defun recorded-seats ()
  "The seat proxies RECORD-SEAT has recorded, oldest first."
  (in-wm (reverse *recorded-seats*)))

(defun marks ()
  "What RECORD-OTHER, RECORD-MODE and RECORD-CONTEXT noted, oldest first."
  (in-wm (reverse *marks*)))

(defmacro with-recordings (&body body)
  "Run BODY with nothing recorded by any recording command. Inside WITH-SESSION."
  `(progn (in-wm (setf *recorded-seats* '() *marks* '()))
          ,@body))

(defun await-recorded (count)
  "Wait until RECORD-SEAT has recorded COUNT times; true if it did."
  (wait-for (lambda () (= count (length (recorded-seats))))))

(defun await-marks (count)
  "Wait until the other recording commands have noted COUNT times."
  (wait-for (lambda () (= count (length (marks))))))

;;; The chrome of a live WM, and the rule its windows arrive under.

(defparameter *spawn-rule* 'share-h
  "The default rule the chrome sessions supply while they spawn: the four windows
arrive in one share-h container, so each is tiled and reports its size before the
test installs the tree it means to read. Supplied, not read: the shipped default
is config (STD-001).")

(defmacro with-spawn-rule (&body body)
  "Run BODY with *DEFAULT-RULE* supplied by *SPAWN-RULE* for the window spawn:
every chrome test that spawns without installing a tree first takes its spawn
shape from here, not from the shipped default (STD-001)."
  `(with-saved-values (orrery.wm:*default-rule*)
     (setf orrery.wm:*default-rule* *spawn-rule*)
     ,@body))

(defun settled-bar-of (subject)
  "The placed bar of the settled plan whose bar's subject is SUBJECT, or nil."
  (in-wm (find subject (placed-bars (current-plan))
               :key (lambda (placed) (bar-subject (placed-bar-bar placed))))))
