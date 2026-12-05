(in-package #:orrery/tests)

;;;; orrery as the session's window manager, end to end: river's init command
;;;; runs scripts/session.lisp in a fresh SBCL, which starts orrery and then
;;;; loads the user's init file (REQ-003, QUE-001).

(def-suite* session-script :in :integration)

(defun session-script-command (config-home)
  "River's init command for the session script, with XDG_CONFIG_HOME at
CONFIG-HOME."
  (format nil "XDG_CONFIG_HOME='~A' exec sbcl --script '~A'"
          (uiop:native-namestring config-home)
          (uiop:native-namestring
           (asdf:system-relative-pathname "orrery" "scripts/session.lisp"))))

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
      (write-init-file config-home
                       `(with-open-file (stream ,(uiop:native-namestring marker)
                                                :direction :output)
                          (princ (if orrery:*wm* "running" "not running") stream)))
      (let ((river (launch-headless-river (session-script-command config-home)
                                          (merge-pathnames "river.log" *session-directory*))))
        (unwind-protect
             ;; A fresh SBCL loads orrery from its fasls first: allow for it.
             (progn
               (is-true (wait-for (lambda () (probe-file marker)) :timeout 180)
                        "the init file never ran; see river.log")
               (is (string= "running" (uiop:read-file-string marker))
                   "the init file ran before orrery started"))
          (uiop:terminate-process river)
          (uiop:wait-process river))))))
