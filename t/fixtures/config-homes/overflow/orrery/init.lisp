;;;; Init file for session-script-starts-orrery-then-loads-the-init-file
;;;; (t/session-script.lisp). Read by the session's own SBCL, in CL-USER.
;;;; Writes to the file $ORRERY_TEST_MARKER whether orrery was running, then
;;;; replays the IMP-005 live check: it sets the global debugger hook from a
;;;; thread that is not the WM's, as slynk does when Emacs connects, to one
;;;; that ends the process. Then work on the WM thread exhausts the stack. The
;;;; WM thread must skip it with its own hook and answer the next call.

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (princ (if orrery:*wm* "running" "not running") stream)
  (finish-output stream)
  (setf sb-ext:*invoke-debugger-hook*
        (lambda (condition hook)
          (declare (ignore condition hook))
          (sb-ext:exit :code 3 :abort t)))
  (labels ((recurse (depth)
             (1+ (recurse (1+ depth)))))
    (orrery.model:post (orrery.session::wm-mailbox orrery:*wm*)
                       (lambda () (recurse 0)))
    (orrery:refresh)
    ;; A call taken with the overflowing work is skipped with it (ISS-009).
    (princ (dotimes (try 6)
             (handler-case
                 (return (orrery:call-in-wm (lambda () " survived-overflow")))
               (orrery.session:no-answer ())))
           stream)))
