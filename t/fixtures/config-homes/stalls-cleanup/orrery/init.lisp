;;;; Init file for an-exit-request-leaves-a-natural-cleanup-to-finish and
;;;; a-second-sigterm-leaves-the-cleanup-to-finish (t/session-script.lisp).
;;;; Read by the session's own SBCL, in CL-USER. Writes orrery's process id, a
;;;; newline and the display name river gave its init command to the file
;;;; $ORRERY_TEST_MARKER. All its other files are named for that one by a
;;;; suffix:
;;;;   .in-cleanup    written when main's cleanup enters finish-subscribers,
;;;;                  where it stalls until the file .release exists;
;;;;   .request-exit  a cue: a thread then asks for the process to end, and
;;;;                  queues an interrupt on main that writes .interrupted.
;;;;                  Interrupts run in order, so that file shows the request
;;;;                  has been handled.
;;;;
;;;; It reaches, because nothing public offers a way to stall the cleanup or to
;;;; ask for the process to end:
;;;;   orrery.session::finish-subscribers  the stall: a step of the cleanup that
;;;;     the stopping line of a client's stream waits for;
;;;;   orrery.session::request-process-exit  the call under test.

(defvar *marker* (uiop:getenv "ORRERY_TEST_MARKER"))
(defvar *main* sb-thread:*current-thread* "The thread that loads this file: main's.")

(defun marker-file (suffix)
  (concatenate 'string *marker* suffix))

(defun write-marker-file (suffix)
  (with-open-file (stream (marker-file suffix) :direction :output)
    (write-line "done" stream)))

(defun await-marker-file (suffix)
  "Wait until the file named for SUFFIX exists, for up to two minutes."
  (loop repeat 2400
        thereis (probe-file (marker-file suffix))
        do (sleep 0.05)))

(with-open-file (stream *marker* :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))

(sb-int:encapsulate
 'orrery.session::finish-subscribers 'stall
 (lambda (finish-subscribers &rest arguments)
   (write-marker-file ".in-cleanup")
   (await-marker-file ".release")
   (apply finish-subscribers arguments)))

(sb-thread:make-thread
 (lambda ()
   (await-marker-file ".request-exit")
   (orrery.session::request-process-exit)
   (sb-thread:interrupt-thread *main* (lambda () (write-marker-file ".interrupted"))))
 :name "stalls-cleanup fixture")
