;;;; Init file for the-first-snapshot-has-the-init-files-load
;;;; (t/events-headless.lisp). Read by the session's own SBCL, in CL-USER.
;;;; Writes the file $ORRERY_TEST_MARKER, then waits until the test deletes it,
;;;; so the test can subscribe while this load is under way. It gives up after
;;;; a minute, with a load that fails.

(let ((marker (uiop:getenv "ORRERY_TEST_MARKER")))
  (with-open-file (stream marker :direction :output)
    (write-line "loading" stream))
  (loop repeat 1200
        while (probe-file marker)
        do (sleep 0.05)
        finally (when (probe-file marker)
                  (error "The test never let the init file finish."))))
