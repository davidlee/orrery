;;;; Init file for session-script-exits-when-river-dies
;;;; (t/session-script.lisp). Read by the session's own SBCL, in CL-USER.
;;;; Sets a global debugger that never returns, as slynk's is with no Emacs
;;;; attached, then writes the process id to the file $ORRERY_TEST_MARKER.

(setf sb-ext:*invoke-debugger-hook*
      (lambda (condition hook)
        (declare (ignore condition hook))
        (loop (sleep 1))))

(with-open-file (stream (uiop:getenv "ORRERY_TEST_MARKER") :direction :output)
  (princ (sb-unix:unix-getpid) stream))
