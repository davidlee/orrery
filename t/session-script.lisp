(in-package #:orrery/tests)

;;;; orrery as the session's window manager, end to end: river's init command
;;;; runs scripts/session, a fresh SBCL loading scripts/session.lisp, which starts orrery and then
;;;; loads the user's init file (REQ-003, QUE-001).

(def-suite* session-script :in :integration)

(defun launch-session (config-home marker socket)
  "Launch a headless river whose init command runs scripts/session, logging to
river.log in *SESSION-DIRECTORY*. The session's init file is the fixture
t/fixtures/config-homes/CONFIG-HOME/orrery/init.lisp, which writes to the
file MARKER. orrery's control socket goes at SOCKET, never in the user's
runtime directory (ISS-015); river's socket and orrery's state file go in
*SESSION-DIRECTORY*'s runtime directory (ISS-022)."
  (flet ((path (relative)
           (uiop:native-namestring (asdf:system-relative-pathname "orrery" relative))))
    (launch-headless-river
     (format nil "XDG_CONFIG_HOME='~A' ORRERY_TEST_MARKER='~A' ORRERY_SOCKET='~A' exec '~A'"
             (path (format nil "t/fixtures/config-homes/~A/" config-home))
             (uiop:native-namestring marker)
             socket
             (path "scripts/session"))
     (merge-pathnames "river.log" *session-directory*)
     :xdg-runtime-dir (runtime-directory-in *session-directory*))))

(test session-script-starts-orrery-then-loads-the-init-file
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
          (uiop:terminate-process river)
          (uiop:wait-process river))))))

(defun process-alive-p (pid)
  "True while process PID exists and is not a zombie."
  (let ((stat (probe-file (format nil "/proc/~D/stat" pid))))
    (and stat
         (let ((text (ignore-errors (uiop:read-file-string stat))))
           (and text
                (char/= #\Z (char text (+ 2 (position #\) text :from-end t)))))))))

(test session-script-exits-when-river-dies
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

(test a-kill-recovers-recent-state
  "A session runs with XDG_RUNTIME_DIR set to the test's directory, orrery as
shipped (production delay). (1) The init file reports orrery's pid. (2) An
edit, a rename of the current context, goes through the control socket. (3) The
state file decodes with the new name within 5 s of the reply. (4) orrery is
killed with SIGKILL, so nothing is written at exit. (5) A new orrery in this
image restores from the same path, and its current context has the new name."
  (with-saved-values (*rules* *new-window-policy*)
    (setf *rules* '(master-stack share-h share-v overlay tabbed)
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
                          :xdg-runtime-dir (string-right-trim
                                            "/" (uiop:native-namestring runtime))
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
                       (call-with-started-orrery
                        (lambda () (start-restored-once-river-lets-go path session display))
                        (lambda (wm saver)
                          (declare (ignore saver))
                          (release-restore-hold wm)
                          (is-eventually (equal name (in-wm (context-name (current-context wm))))
                                         "the restored current context lacks the new name")))))))
            (uiop:terminate-process river)
            (uiop:wait-process river)))))))
