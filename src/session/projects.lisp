;;;; The project host: it loads the shared project registry (projects/) for the
;;;; running WM, off the WM thread, at startup and on request, and says what came
;;;; of it. A declaration file is any Lisp: its errors, its unwinding and its never
;;;; returning stay on the thread of its own load. What acts on the whole process is
;;;; not confined: a call of SB-EXT:EXIT, an exhausted heap, a global value it sets.
;;;; See SL-053 design § Host settings and reload control, and ADR-002 for what the
;;;; threads share.
;;;;
;;;;   WM thread               task thread
;;;;   request ─► newest load ─► prepare the candidate, for as long as it takes
;;;;                             enter the gate; still the newest, host live?
;;;;                             commit in the gate, or discard
;;;;                             free the slot
;;;;   status, report ◄─ mailbox ─ outcome

(in-package #:orrery.session)

;;; Settings, read when a load is requested

(defvar *project-registry-file* (uiop:xdg-config-home "projects/projects.lisp")
  "The file of project declarations, a string or a pathname. A change takes
effect at the next load.")

(defvar *project-json-export-file* (uiop:xdg-cache-home "orrery/projects.json")
  "Where each load writes the projects as JSON, or NIL to write none. A change
takes effect at the next load.")

(defvar *project-toml-export-file* (uiop:xdg-cache-home "orrery/projects.toml")
  "Where each load writes the projects as TOML, or NIL to write none. A change
takes effect at the next load.")

(defun path-text (path)
  "PATH, a setting, for the user to read, usable or not."
  (or (ignore-errors (uiop:native-namestring path))
      (princ-to-string path)))

(defstruct (project-load (:constructor make-project-load (initial-p path options)))
  "One request to load the registry, and the ticket that lets it publish. PATH
names the declaration file to the user; OPTIONS are PREPARE-PROJECT-RELOAD's, the
settings as they were at the request: a thread sees no binding of them."
  (initial-p nil :read-only t)
  (path nil :read-only t)
  (options nil :read-only t))

(defun requested-load (initial-p)
  "A load by the present settings; INITIAL-P for the one at startup."
  (make-project-load initial-p (path-text *project-registry-file*)
                     (list :registry orrery.projects:*registry*
                           :file *project-registry-file*
                           :json-path *project-json-export-file*
                           :toml-path *project-toml-export-file*)))

;;; The host

(defconstant +unfinished-load-limit+ 2
  "The most loads a host has unfinished: the newest, and one that a declaration
file still keeps.")

(defstruct (project-host (:constructor make-project-host ()))
  "What the loads of one WM share. LOCK guards the four slots after it and is held
for no more than reading or writing them. A commit runs inside GATE, whose lock is
taken first, and only off the WM thread. STATE and MESSAGE are the WM thread's."
  (lock (sb-thread:make-mutex :name "orrery project host") :read-only t)
  (newest nil)                          ; the load that may publish
  (committing nil)                      ; the load that is publishing, or NIL
  (unfinished 0)                        ; threads, whichever load they run
  (retired-p nil)
  (gate (make-gate) :read-only t)
  (state :idle)
  (message nil))

(defmacro with-host-lock ((host) &body body)
  `(sb-thread:with-mutex ((project-host-lock ,host)) ,@body))

(defun accept-load (host load)
  "Make LOAD the newest of HOST, so that no earlier one can publish; or change
nothing and answer why not."
  (with-host-lock (host)
    (cond ((project-host-committing host)
           "a reload is being published; try again")
          ((= (project-host-unfinished host) +unfinished-load-limit+)
           (format nil "~D reloads are unfinished; one must finish, or orrery ~
                        be restarted, before another can start"
                   +unfinished-load-limit+))
          (t (setf (project-host-newest host) load)
             (incf (project-host-unfinished host))
             nil))))

(defun admit-commit (host load)
  "True, and LOAD is then committing, if it is HOST's newest and HOST is live."
  (with-host-lock (host)
    (when (and (eq load (project-host-newest host))
               (not (project-host-retired-p host)))
      (setf (project-host-committing host) load))))

(defun release-load (host load)
  "Give back the place LOAD took among HOST's unfinished loads."
  (with-host-lock (host)
    (decf (project-host-unfinished host))
    (when (eq load (project-host-committing host))
      (setf (project-host-committing host) nil))))

(defun retire-project-host (host)
  "Admit no commit to HOST from now on. Waits for none."
  (with-host-lock (host)
    (setf (project-host-retired-p host) t)))

(defun close-project-host (host &key (timeout 5))
  "Retire HOST and wait, at most TIMEOUT seconds, for a commit already admitted.
Not on the WM thread. True when none is left; else say so. A declaration file
that is still loading is not waited for."
  (retire-project-host host)
  (handler-case (sb-sys:with-deadline (:seconds timeout)
                  (close-gate (project-host-gate host))
                  t)
    (sb-sys:deadline-timeout ()
      (say-guarded "publishing the projects did not finish within ~A s" timeout)
      nil)))

;;; Reporting

(defun program-file-p (path)
  "True when PATH, a native namestring, is a regular file this process may run."
  (ignore-errors
   (and (= sb-posix:s-ifreg (logand sb-posix:s-ifmt
                                    (sb-posix:stat-mode (sb-posix:stat path))))
        (sb-posix:access path sb-posix:x-ok)
        t)))

(defun program-on-path (name)
  "The absolute path of the first program called NAME in the directories of PATH,
or NIL. A relative entry of PATH is passed over."
  (loop for directory in (uiop:split-string (or (uiop:getenv "PATH") "") :separator ":")
        for path = (uiop:strcat directory "/" name)
        when (and (uiop:string-prefix-p "/" directory) (program-file-p path))
          return path))

(defun report-to-user (message &key (popup t) (wm *wm*))
  "Say MESSAGE, one line, on stderr and, with POPUP, in a notification from
noctalia when that is on PATH. Waits for nothing, and signals nothing: a noctalia
that cannot be launched is a line on stderr, and what one does once launched is
not looked at."
  (say-guarded "~A" message)
  (when popup
    (handler-case
        ;; launched by the path found: a second search could find another
        (let ((noctalia (program-on-path "noctalia")))
          (when noctalia
            (launch-client wm (list noctalia "msg" "notification-show"
                                    "orrery" message))))
      (serious-condition (condition)
        (say-guarded "no notification was sent: ~A" (condition-report condition)))))
  nil)

;;; A load, on a thread of its own

(defun publish-load (host load)
  "Prepare LOAD and commit it inside HOST's gate: the snapshot published, or NIL
when LOAD is not the newest any more or HOST has retired."
  (let ((candidate (apply #'orrery.projects:prepare-project-reload
                          (project-load-options load)))
        (snapshot nil))
    (unwind-protect
         (through-gate (project-host-gate host)
                       (lambda ()
                         (when (admit-commit host load)
                           (setf snapshot (orrery.projects:commit-project-reload
                                           candidate)))))
      (orrery.projects:discard-project-reload candidate))
    snapshot))

(defun cause-text (condition)
  "CONDITION's report, with room for the paths of a failed export: each may be long,
and those already replaced come last."
  (let ((*report-length-limit* 4000))
    (condition-report condition)))

(defun failed-outcome (load cause)
  (list :failed (format nil "the projects in ~A were not loaded: ~A"
                        (project-load-path load) cause)))

(defun stopped-outcome (load condition)
  "The outcome of LOAD when CONDITION stopped it. Before any project is declared
the lack of a file is no failure, until a load is asked for."
  (if (and (project-load-initial-p load)
           (typep condition 'orrery.projects:missing-declarations-error))
      (list :no-file (cause-text condition))
      (failed-outcome load (cause-text condition))))

(defun ready-outcome (snapshot)
  (list :ready (format nil "~D active project~:P, generation ~D"
                       (length (orrery.projects:active-projects snapshot))
                       (orrery.projects:registry-generation snapshot))))

(defun load-outcome (host load)
  "Carry out LOAD: the (STATE MESSAGE) it ends in, or NIL when it was not to
publish. No CALL-CONTAINED: a bad declaration is the user's to read, not an entry
for the error log, and that would let a BREAK into the debugger, which ends the
session's process."
  (flet ((stop (condition &optional hook)
           (declare (ignore hook))
           (return-from load-outcome (stopped-outcome load condition))))
    (let ((sb-ext:*invoke-debugger-hook* #'stop))
      (handler-case (let ((snapshot (publish-load host load)))
                      (and snapshot (ready-outcome snapshot)))
        (serious-condition (condition) (stop condition))))))

(defun take-outcome (wm load outcome)
  "Make OUTCOME, a (STATE MESSAGE), WM's status and tell the user, unless a later
load than LOAD was requested. On the WM thread, which alone changes the newest."
  (let ((host (wm-project-host wm)))
    (when (eq load (project-host-newest host))
      (destructuring-bind (state message) outcome
        (setf (project-host-state host) state
              (project-host-message host) message)
        (report-to-user message :popup (not (eq state :no-file)) :wm wm)))))

(defun end-load (wm load outcome)
  "Give back LOAD's place in WM's host and then have the WM thread take OUTCOME,
so that whoever sees it can request the next load at once. When river has just
gone, asking it for the sequence signals: contained, since a debugger here would
keep WM's gate from the teardown."
  (release-load (wm-project-host wm) load)
  (when outcome
    (call-contained "reporting the load of the projects"
                    (lambda ()
                      (post-now wm (lambda () (take-outcome wm load outcome)))))))

(defun run-load (wm load)
  "The body of LOAD's thread. A declaration file that throws, or ends the thread,
leaves the first outcome."
  (let ((outcome (failed-outcome load "the load was cut short")))
    (unwind-protect (setf outcome (load-outcome (wm-project-host wm) load))
      (end-load wm load outcome))))

;;; Requests and the status, on the WM thread

(defun request-project-load (wm &key initial-p)
  "Have the registry loaded off the WM thread, in place of any load that is still
preparing; or refuse, and leave that one be. Returns at once. An immediate effect
(ADR-006): a unit that fails after this does not take the load back. INITIAL-P is
for the load at startup, which may find no file."
  (check-wm-thread wm)
  (let* ((host (wm-project-host wm))
         (load (requested-load initial-p))
         (problem (accept-load host load)))
    (if problem
        (refuse "orrery: the projects are not reloaded: ~A." problem)
        (progn
          (setf (project-host-state host) :loading
                (project-host-message host) (format nil "loading ~A"
                                                    (project-load-path load)))
          (handler-case (make-reporting-thread "orrery projects"
                                               (lambda () (run-load wm load)))
            (error (condition) (end-load wm load (stopped-outcome load condition))))
          nil))))

(defun request-initial-project-load (wm)
  "Post the load of the registry at startup to WM. A lifecycle post, by POST-NOW."
  (post-now wm (lambda () (request-project-load wm :initial-p t))))

(defun project-status (wm)
  "How the registry stands in WM, as a plist: the STATE and MESSAGE of the newest
load, the PATH it reads, or the next would, and the GENERATION published, with
its number of ACTIVE projects."
  (check-wm-thread wm)
  (let* ((host (wm-project-host wm))
         (newest (project-host-newest host))
         (snapshot (orrery.projects:registry-snapshot)))
    (list :state (project-host-state host)
          :path (if newest
                    (project-load-path newest)
                    (path-text *project-registry-file*))
          :generation (orrery.projects:registry-generation snapshot)
          :active (length (orrery.projects:active-projects snapshot))
          :message (project-host-message host))))
