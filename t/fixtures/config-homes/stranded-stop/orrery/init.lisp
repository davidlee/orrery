;;;; Init file for a-stranded-stop-exits-through-mains-cleanup
;;;; (t/session-script.lisp). Read by the session's own SBCL, in CL-USER.
;;;; Writes orrery's process id, a newline and the display name river gave
;;;; its init command to the file $ORRERY_TEST_MARKER. Once the test creates
;;;; the file $ORRERY_TEST_MARKER.cue, a thread of this process renames the
;;;; current context, waits for the saver to have attempted a write of the new
;;;; name, stops orrery with no manage sequence to answer it, and so strands
;;;; the stop. What then writes the new name is main's cleanup alone.
;;;;
;;;; It reaches, because nothing public offers a way to hold a write or to
;;;; swallow a manage request:
;;;;   orrery.session::write-restart-state  fails while the hold is set, so
;;;;     the saver keeps its snapshot unwritten, and records each snapshot's
;;;;     context names;
;;;;   orrery.session::stop-saver  releases the hold, then stops the saver:
;;;;     only main's cleanup calls it;
;;;;   orrery.session::send-manage-request  sends nothing, so the stop's
;;;;     calls into the WM thread are never answered.

(defvar *marker* (uiop:getenv "ORRERY_TEST_MARKER"))
(defvar *held* t "True while the saver's writes fail.")
(defvar *attempts* '() "The context names of each snapshot a write was tried for.")
(defvar *attempts-lock* (sb-thread:make-mutex))

(with-open-file (stream *marker* :direction :output)
  (format stream "~D~%~A" (sb-unix:unix-getpid) (uiop:getenv "WAYLAND_DISPLAY")))

(sb-int:encapsulate
 'orrery.session::write-restart-state 'hold
 (lambda (write snapshot &rest arguments)
   (cond (*held*
          (sb-thread:with-mutex (*attempts-lock*)
            (push (mapcar #'orrery.model:live-context-name
                          (orrery.model:snapshot-contexts snapshot))
                  *attempts*))
          (error "The stranded-stop fixture holds the saver's writes."))
         (t (apply write snapshot arguments)))))

(sb-int:encapsulate
 'orrery.session::stop-saver 'release
 (lambda (stop-saver &rest arguments)
   (setf *held* nil)
   (apply stop-saver arguments)))

(defun await (ready)
  "Call READY until it is true, for up to two minutes; its value."
  (loop repeat 2400
        thereis (funcall ready)
        do (sleep 0.05)))

(defun attempted-p (name)
  "True when a held write was tried for a snapshot with a context named NAME."
  (sb-thread:with-mutex (*attempts-lock*)
    (some (lambda (names) (member name names :test #'equal)) *attempts*)))

(sb-thread:make-thread
 (lambda ()
   (await (lambda () (probe-file (concatenate 'string *marker* ".cue"))))
   (let ((name "kept-by-the-cleanup"))
     (orrery:call-in-wm
      (lambda () (orrery.wm:name-context orrery:*wm* (orrery.wm:current-context) name)))
     (await (lambda () (attempted-p name)))
     (sb-int:encapsulate 'orrery.session::send-manage-request 'swallow
                         (lambda (send &rest arguments)
                           (declare (ignore send arguments))
                           t))
     ;; Reported, not left to the disabled debugger, which ends the process.
     (handler-case (orrery:stop :timeout 1)
       (error (condition)
         (format *error-output* "~&stranded-stop fixture: the stop failed: ~A~%"
                 condition)))))
 :name "stranded-stop fixture")
