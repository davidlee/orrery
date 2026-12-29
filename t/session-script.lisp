(in-package #:orrery/tests)

;;;; orrery as the session's window manager, end to end: river's init command
;;;; runs scripts/session, a fresh SBCL loading scripts/session.lisp, which starts orrery and then
;;;; loads the user's init file (REQ-003, QUE-001).

(def-suite* session-script :in :integration)

(test (session-script-starts-orrery-then-loads-the-init-file :suite :external)
  ;; The init file reports whether orrery was running, then whether the WM
  ;; thread survived a stack overflow under a global hook set as slynk sets it.
  (with-session-directory
    (with-socket-path (socket)
      (let* ((marker (merge-pathnames "init-ran" *session-directory*))
             (river (launch-session "overflow" marker socket)))
        (unwind-protect
             ;; A fresh SBCL loads orrery from its fasls first: allow for it.
             (progn
               (is-true (wait-for (lambda () (probe-file marker)) :timeout 180)
                        "the init file never ran; see river.log")
               ;; main starts the socket before it loads the init file.
               (is-true (path-identity socket)
                        "the control socket is not at the test's path (ISS-015)")
               (let ((report (wait-for (lambda ()
                                         (let ((text (uiop:read-file-string marker)))
                                           (and (search "survived" text) text)))
                                       :timeout 10)))
                 (is (string= "running survived-overflow"
                              (or report (uiop:read-file-string marker)))
                     "the init file ran before orrery started, or the session's SBCL ~
                      did not survive a stack overflow")))
          (end-launched-session river socket))))))

(defun process-alive-p (pid)
  "True while process PID exists and is not a zombie."
  (let ((text (ignore-errors
                (uiop:read-file-string (format nil "/proc/~D/stat" pid)))))
    (and text (stat-text-alive-p text))))

(test (session-script-exits-when-river-dies :suite :external)
  ;; Found when a nested river crashed: dispatch failed outside any event,
  ;; and orrery waited for good in the debugger slynk had made global.
  (with-session-directory
    (with-socket-path (socket)
      (let* ((marker (merge-pathnames "orrery-pid" *session-directory*))
             (river (launch-session "stuck-debugger" marker socket))
             (pid (unwind-protect
                       (wait-for (lambda ()
                                   (and (probe-file marker)
                                        (parse-integer (uiop:read-file-string marker)
                                                       :junk-allowed t)))
                                 :timeout 180)
                    (uiop:terminate-process river :urgent t)
                    (uiop:wait-process river))))
        (is-true pid "the init file never ran; see river.log")
        (when pid
          (is-true (wait-for (lambda () (not (process-alive-p pid))) :timeout 20)
                   "orrery outlived river by 20 seconds")
          (when (process-alive-p pid)
            (sb-unix:unix-kill pid sb-unix:sigkill)))))))

(defun start-restored-once-river-lets-go (path session display &key (timeout 5))
  "START-RESTORED for PATH and SESSION on DISPLAY, started again, for up to
TIMEOUT seconds, while river refuses window management. River frees a killed
window manager's binding only once it has handled the client's hang-up, which
can come after the process is gone; until then it answers a new binding with
unavailable, and the WM ends at once. A refused start runs no manage sequence,
so its saver writes nothing."
  (let ((deadline (+ (get-internal-real-time)
                     (* timeout internal-time-units-per-second))))
    (loop
      (multiple-value-bind (wm saver) (start-restored path session :display display)
        (if (and (wait-for (lambda () (wm-finished-p wm)) :timeout 0.2)
                 (< (get-internal-real-time) deadline))
            (progn (stop) (stop-saver saver))
            (return (values wm saver)))))))

(test (a-kill-recovers-recent-state :suite :external)
  "A session runs with XDG_RUNTIME_DIR set to the test's directory, orrery as
shipped (production delay). (1) The init file reports orrery's pid. (2) An
edit, a rename of the current context, goes through the control socket. (3) The
state file decodes with the new name within 5 s of the reply. (4) orrery is
killed with SIGKILL, so nothing is written at exit. (5) A new orrery in this
image restores from the same path, and its current context has the new name."
  (with-saved-values (*default-rule* *new-window-policy*)
    (setf *default-rule* 'master-stack
          *new-window-policy* :after-focused)
    (with-session-directory
      (with-socket-path (socket)
        (let* ((marker (merge-pathnames "orrery-pid" *session-directory*))
               (runtime (runtime-directory-in *session-directory*))
               (name "recovered-by-the-saver")
               (river (launch-session "records-pid" marker socket)))
          (unwind-protect
               (destructuring-bind (&optional pid display-name)
                   (wait-for-pid-and-display marker)
                 (is-true pid "the init file never ran; see river.log")
                 (when pid
                   (let ((display (uiop:native-namestring
                                   (uiop:merge-pathnames* display-name runtime))))
                     (multiple-value-bind (path session)
                         (restart-store
                          :xdg-runtime-dir (unslashed runtime)
                          :wayland-display display-name
                          :wayland-socket nil)
                       (is-true session "river gave no session identity")
                       (let ((reply (com.inuoe.jzon:parse
                                     (socket-exchange
                                      socket (request-line "rename-context" name)))))
                         (is-true (succeeded-p reply) "the rename failed: ~S" reply))
                       (multiple-value-bind (decoded seconds)
                           (call-timed (lambda ()
                                         (wait-for (lambda ()
                                                     (member name (file-context-names path)
                                                             :test #'equal))
                                                   :timeout 5)))
                         (format t "~&kill test: rename to decoded file in ~,2F s~%" seconds)
                         (is-true decoded
                                  "the state file never decoded with the new name within 5 s")
                         (is (<= seconds 5)))
                       (sb-unix:unix-kill pid sb-unix:sigkill)
                       (is-true (wait-for (lambda () (not (process-alive-p pid))) :timeout 20)
                                "orrery outlived SIGKILL")
                       (with-project-site
                         (call-with-started-orrery
                          (lambda () (start-restored-once-river-lets-go path session display))
                          (lambda (wm saver)
                            (declare (ignore saver))
                            (release-restore-hold wm)
                            (is-eventually (equal name (in-wm (context-name (current-context wm))))
                                           "the restored current context lacks the new name"))))))))
            (uiop:terminate-process river)
            (uiop:wait-process river)))))))

;;; A project-aware config as an integration example (SL-048 PHASE-04). The
;;; fixture t/fixtures/config-homes/project-attributes/orrery/init.lisp keeps a
;;; registry and declarations of its own and defines, over the facade alone,
;;; commands to associate, clear and set up projects, and a query for a
;;; context's project directory. The session runs it; these tests drive it over
;;; the control socket.

(defun call-with-project-session (function)
  "Call FUNCTION with the control socket path of a fresh session that runs the
project-attributes fixture, after its init file has run; end the session after."
  (with-session-directory
    (with-socket-path (socket)
      (let* ((marker (merge-pathnames "orrery-pid" *session-directory*))
             (river (launch-session "project-attributes" marker socket)))
        (unwind-protect
             (if (wait-for-pid-and-display marker)
                 (funcall function socket)
                 (is-true nil "the init file never ran; see river.log"))
          (end-launched-session river socket))))))

(defmacro with-project-session ((socket) &body body)
  "Run BODY with SOCKET bound as CALL-WITH-PROJECT-SESSION gives it."
  `(call-with-project-session (lambda (,socket) ,@body)))

(defun session-contexts (socket)
  "The contexts query's items over SOCKET, as compact JSON text: whatever differs
between two reads, a name, an id, an attribute, shows."
  (com.inuoe.jzon:stringify (coerce (session-items socket "contexts") 'vector)))

(defun attributes-text (alist)
  "ALIST of key to string as the JSON text of an object."
  (let ((object (make-hash-table :test 'equal)))
    (loop for (key . value) in alist do (setf (gethash key object) value))
    (com.inuoe.jzon:stringify object)))

(defun project-of (socket name)
  "The value of the \"project\" attribute of the context NAME over SOCKET."
  (gethash "project" (gethash "attributes" (session-context socket name))))

(defun refusal-mentioning-p (reply &optional mention)
  "True when REPLY is a refusal whose message contains MENTION, when given."
  (and (equal "refused" (err-of reply))
       (or (null mention) (search mention (gethash "message" reply)))
       t))

(test (fixture-project-setup-preflights-all-contexts :suite :external)
  ;; rejects: a setup that creates, names or writes before it has checked every
  ;; declaration, or checks a new context against anything but an empty record
  (with-project-session (socket)
    (progn
      (is (null (session-context socket "work"))
          "the init file created a declared context")
      (is (every (lambda (item) (zerop (hash-table-count (gethash "attributes" item))))
                 (session-items socket "contexts"))
          "the init file associated a project")
      ;; A full record: 32 keys leave no room for the project key.
      (is (succeeded-p (session-call socket "rename-context" "full")))
      (is (succeeded-p
           (session-call socket "set-context-attributes" "full"
                         (attributes-text (loop for n below 32
                                                collect (cons (format nil "k~2,'0D" n) "v"))))))
      (is (succeeded-p (session-call socket "project-declare" "full" "alpha")))
      (let ((full (session-contexts socket)))
        (is (refusal-mentioning-p (session-call socket "project-setup") "full"))
        (is (equal full (session-contexts socket))
            "a refused setup changed a context, or made one"))
      ;; An invalid id for a context that does not exist: checked against NIL.
      (is (succeeded-p (session-call socket "set-context-attributes" "full"
                                     "{\"k00\":null}")))
      (is (succeeded-p (session-call socket "project-declare" "bad" "")))
      (let ((room (session-contexts socket)))
        (is (refusal-mentioning-p (session-call socket "project-setup") "bad"))
        (is (equal room (session-contexts socket))
            "a refused setup changed a context, or made one")))))

(test (fixture-project-setup-accepts-empty-result-and-reruns :suite :external)
  ;; rejects: a rerun that makes a second context or loses an unrelated key, an
  ;; association or clear that replaces the whole record, and a refusal of the
  ;; empty record that clearing a sole key leaves
  (with-project-session (socket)
    (is (succeeded-p (session-call socket "rename-context" "work")))
    (is (succeeded-p (session-call socket "set-context-attributes" "work"
                                   "{\"note\":\"keep\"}")))
    (let ((id (gethash "id" (session-context socket "work"))))
      (flet ((work-attributes ()
               (gethash "attributes" (session-context socket "work"))))
        ;; Association and clear touch only the project key.
        (is (succeeded-p (session-call socket "project-associate" "alpha" "work")))
        (is (equal "keep" (gethash "note" (work-attributes))))
        (is (equal "alpha" (project-of socket "work")))
        (is (succeeded-p (session-call socket "project-clear" "work")))
        (is (equal "keep" (gethash "note" (work-attributes))))
        (is (null (project-of socket "work")))
        ;; Setup associates the named context it finds and creates the rest.
        (let ((reply (session-call socket "project-setup")))
          (is (succeeded-p reply) "setup was refused: ~A" (com.inuoe.jzon:stringify reply)))
        (is (equal id (gethash "id" (session-context socket "work"))))
        (is (equal "alpha" (project-of socket "work")))
        (is (equal "ghost" (project-of socket "play")))
        ;; A rerun with a changed declaration changes only the project value.
        (let ((contexts (length (session-items socket "contexts"))))
          (is (succeeded-p (session-call socket "project-declare" "work" "ghost")))
          (is (succeeded-p (session-call socket "project-setup")))
          (is (equal id (gethash "id" (session-context socket "work"))))
          (is (equal "keep" (gethash "note" (work-attributes))))
          (is (equal "ghost" (project-of socket "work")))
          (is (= contexts (length (session-items socket "contexts")))
              "a rerun made a context"))))
    ;; The sole key of "play" goes: the empty record is a success, not a refusal.
    (let ((reply (session-call socket "project-clear" "play")))
      (is (succeeded-p reply) "clearing the only key was refused: ~S" reply))
    (is (zerop (hash-table-count (gethash "attributes" (session-context socket "play")))))
    (is (succeeded-p (session-call socket "project-clear" "play"))
        "clearing an absent project was refused")))

(defun project-resolution (socket)
  "The project-directory item, a hash table, of the current context over SOCKET."
  (first (session-items socket "project-directory")))

(defun fixture-project-root ()
  "The directory the fixture's registry gives the project alpha."
  (uiop:native-namestring
   (truename (asdf:system-relative-pathname
              "orrery" "t/fixtures/config-homes/project-attributes/orrery/"))))

(test (fixture-project-directory-resolution-fallbacks :suite :external)
  ;; rejects: a resolver that finds a directory the registry has not, one that
  ;; takes a non-string value or a nonexistent root for a project, and a fallback
  ;; reported as a project
  (with-project-session (socket)
    (flet ((resolves-to (project directory)
             (let ((item (project-resolution socket)))
               (is (equal project (let ((value (gethash "project" item)))
                                    (and (stringp value) value))))
               (is (equal directory (let ((value (gethash "directory" item)))
                                      (and (stringp value) value))))
               (is (eq (null directory) (gethash "fallback" item))))))
      (resolves-to nil nil)                                   ; absent
      (session-call socket "project-associate" "alpha")
      (resolves-to "alpha" (fixture-project-root))            ; a registered root
      (session-call socket "project-associate" "ghost")
      (resolves-to "ghost" nil)                               ; the root does not exist
      (session-call socket "project-associate" "nowhere")
      (resolves-to "nowhere" nil)                             ; not in the registry
      (session-call socket "set-context-attributes" 1 "{\"project\":[\"alpha\"]}")
      (resolves-to nil nil)                                   ; not a string
      (session-call socket "project-clear")
      (resolves-to nil nil))))

;;; The association across two real processes (SL-048 PHASE-04, VT-2)

(defun session-state-path (display-name)
  "The path of the state file of the session LAUNCH-SESSION launched, on the
display DISPLAY-NAME its orrery's marker gives, as that orrery finds it."
  (values (restart-store
           :xdg-runtime-dir (unslashed (runtime-directory-in *session-directory*))
           :wayland-display display-name
           :wayland-socket nil)))

(defun project-of-record (attributes)
  "The \"project\" value in ATTRIBUTES, a decoded record (an alist), or NIL."
  (cdr (assoc "project" attributes :test #'equal)))

(defun await-event-changing (stream id)
  "Read STREAM until a context_changed event for the context ID, for up to 20
events; that event, or NIL."
  (loop repeat 20
        for event = (ignore-errors (next-event stream :timeout 10)) ; timed out: none
        while event
        when (and (equal "context_changed" (event-name event))
                  (equal id (fact event "context" "id")))
          return event))

(defun quit-and-await-release (socket pid)
  "Send the ordinary quit command over SOCKET, then wait for the process PID to
be gone and the socket file with it; true when both are."
  (ignore-errors (socket-exchange socket (request-line "quit")))
  (and (wait-for (lambda () (not (process-alive-p pid))) :timeout 20)
       (wait-for (lambda () (not (path-identity socket))) :timeout 20)))

(test (project-association-survives-a-fresh-orrery-process :suite :external)
  "VT-2 of PHASE-04 (SL-048): a project association made by one orrery process
reaches the state file as metadata alone, and a fresh process in the same river
restores it, by the context's stable id, and resolves its directory. (1) The
first orrery, river's init process, names a context: its state file holds it.
(2) A subscriber has the initial snapshot; project-associate alone, no other
state-changing command, sets the project of that context; the event stream
carries it and the state file gains it. (3) quit, not exit-session: the first
process and its socket go, river stays. (4) A fresh process, another pid, same
display, runtime directory and socket path, restores: the contexts query shows
the id with the attribute. (5) The restored context, switched to, resolves to
the fixture's directory without a fallback; an unassociated one falls back; the
declared contexts were never set up."
  (with-session-directory
    (with-socket-path (socket)
      (let* ((marker (merge-pathnames "orrery-pid" *session-directory*))
             (second-marker (merge-pathnames "orrery-pid-2" *session-directory*))
             (river (launch-session "project-attributes" marker socket))
             (second nil))
        (unwind-protect
             (destructuring-bind (&optional pid display-name) (wait-for-pid-and-display marker)
               (is-true pid "the init file never ran; see river.log")
               (when pid
                 (let* ((path (session-state-path display-name))
                        (id nil))
                   ;; (1) a named context, saved
                   (is (succeeded-p (session-call socket "rename-context" "scratch")))
                   (is-true (wait-for (lambda () (member "scratch" (file-context-names path)
                                                         :test #'equal))
                                      :timeout 10)
                            "the state file never held the named context")
                   (setf id (gethash "id" (session-context socket "scratch")))
                   (is (stringp id))
                   ;; (2) the association alone, seen on the stream, then in the file
                   (with-socket-client (stream socket)
                     (ask-for-events stream '())
                     (let ((first-line (next-event stream :timeout 10)))
                       (is (equal "snapshot" (and first-line (event-name first-line)))))
                     (is (succeeded-p (session-call socket "project-associate" "alpha" "scratch")))
                     (let ((event (await-event-changing stream id)))
                       (is-true event "no context_changed event for the association")
                       (is (equal "alpha" (and event (fact event "context" "attributes" "project"))))))
                   (is-true (wait-for (lambda ()
                                        (equal "alpha"
                                               (project-of-record
                                                (file-context-attributes path id))))
                                      :timeout 10)
                            "the state file never gave the context its project")
                   ;; (3) an ordinary quit: river stays, the socket goes
                   (is-true (quit-and-await-release socket pid)
                            "the first process, or its socket, outlived quit")
                   (is-true (uiop:process-alive-p river) "river ended with the first orrery")
                   ;; (4) a fresh process restores
                   (setf second (launch-managing-session-process
                                 "project-attributes" second-marker socket display-name))
                   (is-true second "no fresh process came to manage windows in 60 s")
                   (when second
                     (destructuring-bind (&optional pid2 display2) (wait-for-pid-and-display second-marker)
                       (is (and pid2 (/= pid pid2)) "the second process has the first's pid")
                       (is (equal display-name display2)))
                     (is-true (wait-for (lambda () (session-context socket "scratch"))
                                        :timeout 20)
                              "the restored process never showed the context")
                     (is (equal id (gethash "id" (session-context socket "scratch")))
                         "the restored context has another id")
                     (is (equal "alpha" (project-of socket "scratch")))
                     ;; (5) resolution, fallbacks, nothing auto-associated
                     (is (succeeded-p (session-call socket "switch-context" "scratch")))
                     (let ((item (project-resolution socket)))
                       (is (equal "alpha" (gethash "project" item)))
                       (is (equal (fixture-project-root) (gethash "directory" item)))
                       (is (eq nil (gethash "fallback" item))))
                     (is (succeeded-p (session-call socket "switch-context" "unassociated")))
                     (let ((item (project-resolution socket)))
                       (is (eq t (gethash "fallback" item)))
                       (is (member (gethash "directory" item) '(nil null))))
                     (is (null (session-context socket "work")))
                     (is (null (session-context socket "play")))
                     (is (every (lambda (item)
                                  (or (equal id (gethash "id" item))
                                      (zerop (hash-table-count (gethash "attributes" item)))))
                                (session-items socket "contexts"))
                         "a context other than the associated one has attributes")))))
          (when second                  ; SIGTERM: main unwinds, the socket goes
            (uiop:terminate-process second)
            (uiop:wait-process second))
          (end-launched-session river socket))))))

;;; Ending the process under main (SL-049 PHASE-03). Each test runs a session
;;; whose scripts/session is not exec'd, so that the exit code is the test's to
;;; read, and drives it through files its fixture config home names for the
;;; marker's (t/fixtures/config-homes/stranded-stop, stalls-cleanup).

(defun sigterm-ignored-p (pid)
  "True when process PID ignores SIGTERM: its bit is set in the SigIgn mask of
/proc/PID/status."
  (let ((line (find-if (lambda (line) (uiop:string-prefix-p "SigIgn:" line))
                       (ignore-errors
                        (uiop:read-file-lines (format nil "/proc/~D/status" pid))))))
    (and line (logbitp (1- sb-unix:sigterm) (parse-integer line :start 7 :radix 16)))))

(test (a-stranded-stop-exits-through-mains-cleanup :suite :external)
  "R1. A stop that outlives its deadline ends the process by way of main's
cleanup: the saver's writes are held, and released only by stop-saver, which
only main's cleanup calls here. Once the test cues it, a thread renames a
context, waits for the saver to have tried to write the name, and stops orrery
with no manage sequence to answer it. The process exits 1, its state file holds
the name, and the socket file is gone."
  (with-fixture-session ("stranded-stop" marker socket pid display-name status-file)
    (let ((path (session-state-path display-name)))
      (touch-marker-file marker ".cue")
      (is (eql 1 (session-exit-code status-file))
          "the process did not exit with code 1; see river.log")
      (is (member "kept-by-the-cleanup" (file-context-names path) :test #'equal)
          "the state file lacks the name: main's cleanup did not run")
      (is (null (path-identity socket)) "the socket file is still there"))))

(test (a-second-sigterm-leaves-the-cleanup-to-finish :suite :external)
  "R4. A SIGTERM makes main's cleanup begin, stalled in finish-subscribers by
the fixture. The process then ignores SIGTERM: a second one does not cut the
cleanup short. A client's stream gets its stopping line last, and the process
exits 1, river's window manager not having finished."
  (with-fixture-session ("stalls-cleanup" marker socket pid display-name status-file)
    (with-socket-client (stream socket)
      (ask-for-events stream '())
      (is (equal "snapshot" (event-name (next-event stream :timeout 10))))
      (sb-unix:unix-kill pid sb-unix:sigterm)
      (is-true (await-marker-file marker ".in-cleanup") "the cleanup never began")
      (is-true (sigterm-ignored-p pid) "the cleanup does not ignore SIGTERM")
      (sb-unix:unix-kill pid sb-unix:sigterm)
      (touch-marker-file marker ".release")
      (is (equal "stopping" (car (last (read-event-names stream))))
          "the stream did not end with stopping"))
    (is (eql 1 (session-exit-code status-file)))))

(test (an-exit-request-leaves-a-natural-cleanup-to-finish :suite :external)
  "R7. A quit ends the WM thread, and main's cleanup begins on its own, stalled
by the fixture. A request for the process to end, from another thread, is then
handled and does nothing; so is a SIGTERM, which the cleanup's start already
ignores. A client's stream gets its stopping line last, and the process exits
0, river's window manager having finished."
  (with-fixture-session ("stalls-cleanup" marker socket pid display-name status-file)
    (with-socket-client (stream socket)
      (ask-for-events stream '())
      (is (equal "snapshot" (event-name (next-event stream :timeout 10))))
      (ignore-errors (socket-exchange socket (request-line "quit")))
      (is-true (await-marker-file marker ".in-cleanup") "the cleanup never began")
      (touch-marker-file marker ".request-exit")
      (is-true (await-marker-file marker ".interrupted") "the exit request was not handled")
      (is-true (sigterm-ignored-p pid) "the cleanup does not ignore SIGTERM")
      (sb-unix:unix-kill pid sb-unix:sigterm)
      (touch-marker-file marker ".release")
      (is (equal "stopping" (car (last (read-event-names stream))))
          "the stream did not end with stopping"))
    (is (eql 0 (session-exit-code status-file)))))

(defun log-has-managing-line-p (log)
  "True when LOG holds the line a session prints once it is ready."
  (search "orrery: managing" (uiop:read-file-string log)))

(test (a-refused-bind-is-never-ready :suite :external)
  "SL-049 PHASE-05: the ready line means river has processed this instance's
binds and the WM is managing. A second session process against the same river
is refused window management, exits, and prints no such line; the first one,
which manages, printed it to river.log."
  (with-fixture-session ("records-pid" marker socket pid display-name status-file)
    (let ((river-log (merge-pathnames "river.log" *session-directory*))
          (second-log (merge-pathnames "session-process.log" *session-directory*)))
      (is-true (wait-for (lambda () (log-has-managing-line-p river-log)) :timeout 60)
               "the first session never printed its ready line; see river.log")
      (let ((second (launch-session-process "records-pid"
                                            (merge-pathnames "orrery-pid-2"
                                                             *session-directory*)
                                            socket display-name)))
        (is-true (wait-for (lambda () (not (uiop:process-alive-p second))) :timeout 60)
                 "the second session process did not exit")
        (when (uiop:process-alive-p second)
          (uiop:terminate-process second))
        (is (search "refused window management" (uiop:read-file-string second-log))
            "the second session was not refused; see session-process.log")
        (is (not (log-has-managing-line-p second-log))
            "the refused process printed its ready line")))))

;;; The start every session shares, RUN-SESSION, and the lines it prints

(test (a-session-starts-over-a-stale-socket :suite :external)
  ;; A crash left a socket file; the session's start removes it, so orrery's own
  ;; start, which never removes a file, can bind (IMP-082).
  (with-session-directory
    (with-socket-path (socket)
      (stale-socket-file socket)
      ;; A second name keeps the stale file's inode from being used again.
      (sb-posix:link socket (concatenate 'string socket ".stale"))
      (let* ((stale (path-identity socket))
             (marker (merge-pathnames "init-ran" *session-directory*))
             (river (launch-session "overflow" marker socket)))
        (unwind-protect
             (progn
               (is-true (wait-for (lambda () (session-wm-answering-p socket)) :timeout 180)
                        "the session did not answer on its control socket; see river.log")
               (is (not (equal stale (path-identity socket)))))
          (end-launched-session river socket))))))

(defun socket-found-by-main (socket)
  "Run RUN-SESSION with SOCKET for the control socket and a MAIN that starts
nothing; the identity of the file MAIN found there, or NIL for none."
  (let ((found :main-not-called))
    (with-environment-variable ("ORRERY_SOCKET" socket)
      (call-with-definitions
       (list (cons 'main (lambda () (setf found (path-identity socket)))))
       (lambda () (call-capturing-report #'run-session))))
    found))

(test a-session-start-keeps-a-live-owners-socket
  (with-socket-path (socket)
    (let ((listener (make-bound-socket socket :listen t)))
      (unwind-protect
           (let ((identity (path-identity socket)))
             (is (equal identity (socket-found-by-main socket)))
             (is-true (connectable-p socket)))
        (sb-bsd-sockets:socket-close listener)))))

(test a-session-start-removes-a-stale-socket-before-main
  (with-socket-path (socket)
    (stale-socket-file socket)
    (is (null (socket-found-by-main socket)))))

(defun river-log ()
  "What the session LAUNCH-SESSION launched, and its river, have printed."
  (uiop:read-file-string (merge-pathnames "river.log" *session-directory*)))

(test (startup-is-complete-once-the-init-file-has-returned :suite :external)
  (with-fixture-session ("reports-done" marker socket pid display-name status-file)
    (is-true (wait-for (lambda () (search "orrery: startup-complete" (river-log)))
                       :timeout 60)
             "the session never said startup was complete; see river.log")
    (let* ((log (river-log))
           (places (mapcar (lambda (line) (search line log))
                           '("orrery: managing" "init file: done"
                             "orrery: startup-complete"))))
      (is-true (and (every #'identity places) (apply #'< places))
               "the lines are missing or out of order: ~S" places))))

(test (a-stop-from-the-init-file-leaves-startup-incomplete :suite :external)
  (with-fixture-session ("stops-orrery" marker socket pid display-name status-file)
    (is (eql 0 (session-exit-code status-file)))
    (is (search "orrery: managing" (river-log)))
    (is (not (search "orrery: startup-complete" (river-log))))))

;;; A client of an installed orrery (SL-057, EX-7)

(test (a-launched-session-maps-a-real-terminal :suite :external)
  "Only a launched session shows that the program under test starts a real
terminal and takes its window."
  (with-fixture-session ("real-terminal" marker socket pid display-name status-file)
    (is (succeeded-p (session-call socket "spawn-terminal")))
    (is-eventually (find "orrery-test-terminal" (session-items socket "windows")
                         :key (lambda (window) (gethash "app_id" window)) :test #'equal)
                   "no terminal window came; see river.log")))

;;; What an external run runs (SL-057, EX-5, RV-317 F-6)

(test an-external-run-needs-an-absolute-executable
  (let ((shell (program-on-path "sh")))
    (dolist (refused `((nil nil) ("" nil) ("bin/orrery" nil) ("/nonexistent/orrery-wm" nil)
                       (,(uiop:native-namestring
                          (asdf:system-relative-pathname "orrery" "orrery.asd"))
                        nil)
                       (,shell "relative/image") (,shell "/nonexistent/image")))
      (signals error (apply #'external-selection refused)))
    (is (equal (resolved-path shell)
               (external-run-image (external-selection shell ""))))))

(defun reports-as (program report)
  "Have PROGRAM, a shell or a wrapper that becomes one, write the executable its
process runs to the file REPORT, and answer what an external run reads there."
  (multiple-value-bind (code output errors)
      (run-bounded program (list "-c" "readlink /proc/$$/exe > \"$1\"" "sh"
                                 (uiop:native-namestring report)))
    (declare (ignore output))
    (is (eql 0 code) "~A exited ~A: ~A" program code errors))
  (reported-executable report))

(test an-external-run-refuses-a-process-that-is-not-the-image
  "The image here is a stand-in, a copy of the shell: the default suite has no
saved image."
  (with-session-directory
    (let* ((shell (resolved-path (program-on-path "sh")))
           (stand-in (uiop:native-namestring (session-path "image/sh")))
           (image (uiop:native-namestring (session-path "image-link")))
           (wrapper (uiop:native-namestring (session-path "wraps-image")))
           (source-wrapper (uiop:native-namestring (session-path "wraps-source")))
           (report (session-path "report")))
      (uiop:copy-file shell (ensure-directories-exist stand-in))
      (sb-posix:chmod stand-in #o755)
      (sb-posix:symlink stand-in image)         ; the image is compared resolved
      (loop for (path target) in `((,wrapper ,stand-in) (,source-wrapper ,shell))
            do (write-text path (format nil "#!~A~%exec '~A' \"$@\"~%" shell target))
               (sb-posix:chmod path #o755))
      (dolist (program (list stand-in wrapper))
        (is (null (identity-problem (reports-as program report) image))
            "~A was refused" program))
      (dolist (program (list shell source-wrapper))
        (let ((problem (identity-problem (reports-as program report) image)))
          (is-true (and problem (search shell problem) (search stand-in problem))
                   "~A was not refused with what it runs: ~S" program problem)))
      (is (search "never reported" (identity-problem nil image))))))
