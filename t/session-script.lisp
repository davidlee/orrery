(in-package #:orrery/tests)

;;;; orrery as the session's window manager, end to end: river's init command
;;;; runs scripts/session, a fresh SBCL loading scripts/session.lisp, which starts orrery and then
;;;; loads the user's init file (REQ-003, QUE-001).

(def-suite* session-script :in :integration)

(defun session-script-command (config-home)
  "River's init command for the session script, with XDG_CONFIG_HOME at
CONFIG-HOME."
  (format nil "XDG_CONFIG_HOME='~A' exec '~A'"
          (uiop:native-namestring config-home)
          (uiop:native-namestring
           (asdf:system-relative-pathname "orrery" "scripts/session"))))

(defun write-init-file (config-home form)
  "Write FORM as the orrery init file under CONFIG-HOME."
  (with-open-file (stream (ensure-directories-exist
                           (merge-pathnames "orrery/init.lisp" config-home))
                          :direction :output)
    (with-standard-io-syntax (prin1 form stream))))

(test session-script-starts-orrery-then-loads-the-init-file
  (with-session-directory
    (let ((config-home (merge-pathnames "config/" *session-directory*))
          (marker (merge-pathnames "init-ran" *session-directory*)))
      ;; The init file records whether orrery is running, then replays the
      ;; live check (IMP-005): it sets the global debugger hook from a thread
      ;; that is not the WM's, as slynk does when Emacs connects, to one that
      ;; ends the process. Then work on the WM thread exhausts the stack. The
      ;; WM thread must skip it with its own hook and answer the next call.
      (write-init-file
       config-home
       `(with-open-file (stream ,(uiop:native-namestring marker) :direction :output)
          (princ (if orrery:*wm* "running" "not running") stream)
          (finish-output stream)
          (setf sb-ext:*invoke-debugger-hook*
                (lambda (&rest cl-user::arguments)
                  (declare (ignore cl-user::arguments))
                  (sb-ext:exit :code 3 :abort t)))
          (labels ((cl-user::recurse (cl-user::depth)
                     (1+ (cl-user::recurse (1+ cl-user::depth)))))
            (orrery.model:post (orrery.session::wm-mailbox orrery:*wm*)
                               (lambda () (cl-user::recurse 0)))
            (orrery:refresh)
            ;; A call taken with the overflowing work is skipped with it.
            (princ (dotimes (cl-user::try 6)
                     (handler-case
                         (return (orrery:call-in-wm (lambda () " survived-overflow")))
                       (orrery.session:no-answer ())))
                   stream))))
      (let ((river (launch-headless-river (session-script-command config-home)
                                          (merge-pathnames "river.log" *session-directory*))))
        (unwind-protect
             ;; A fresh SBCL loads orrery from its fasls first: allow for it.
             (progn
               (is-true (wait-for (lambda () (probe-file marker)) :timeout 180)
                        "the init file never ran; see river.log")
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
