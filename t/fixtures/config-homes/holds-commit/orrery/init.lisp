;;;; Init file for a-quit-waits-for-the-projects-to-be-published
;;;; (t/projects-headless.lisp). Read by the session's own SBCL, in CL-USER. Writes
;;;; orrery's process id, a newline and the display name river gave its init command
;;;; to the file $ORRERY_TEST_MARKER. It holds the commit of a load of the projects:
;;;; the file named for the marker with the suffix .committing says that one has
;;;; begun, and it goes on once the file .release exists. The projects are
;;;; declared in the file with the suffix .projects.
;;;;
;;;; It encapsulates orrery.projects:commit-project-reload, because nothing public
;;;; offers a way to hold a commit.

(defvar *marker* (uiop:getenv "ORRERY_TEST_MARKER"))

(defun marker-file (suffix)
  (concatenate 'string *marker* suffix))

(sb-int:encapsulate
 'orrery.projects:commit-project-reload 'hold
 (lambda (commit candidate)
   (with-open-file (stream (marker-file ".committing") :direction :output)
     (write-line "done" stream))
   (loop repeat 2400
         until (probe-file (marker-file ".release"))
         do (sleep 0.05))
   (funcall commit candidate)))

;; A load requested before this file began has read the settings once this returns.
(orrery:call-in-wm (constantly nil))
(setf orrery.session:*project-registry-file* (marker-file ".projects"))

(with-open-file (stream *marker* :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))
