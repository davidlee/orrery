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
