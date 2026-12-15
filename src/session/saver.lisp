;;;; The saver: one thread that writes the newest published snapshot with a
;;;; change to what the state file holds, coalescing a burst into one write,
;;;; retrying a failed one, and writing what is left when it is stopped. It shares two things with
;;;; the threads above it: the handoff and the set-aside mark. See SL-017 design
;;;; § The saver and its state diagram, § Writing the file and § Invariants.

(in-package #:orrery.session)

(defstruct (saver (:constructor make-saver (&key path session (delay 1))))
  "The saver's own state: its THREAD, the HANDOFF the WM thread puts snapshots
into, the PATH it writes and the SESSION it writes them for, the DELAY it
coalesces changes for, and the set-aside MARK (a boolean, T or NIL) that the
next write reads and clears."
  (thread nil)
  (handoff (make-handoff) :read-only t)
  (path nil :read-only t)
  (session nil :read-only t)
  (delay 1 :read-only t)
  (mark nil))

(defun saver-subscriber (saver)
  "A state subscriber that puts NEW into SAVER's handoff when OLD is NIL or NEW
holds different saved facts, on the WM thread and with no I/O. A change only to
a title, an app id, the keyboard or the run is skipped, which loses nothing:
SAVER already has, or has written, a snapshot with the same saved facts."
  (let ((handoff (saver-handoff saver)))
    (lambda (old new)
      (when (or (null old) (not (same-saved-state-p old new)))
        (handoff-put handoff new)))))

(defun saver-set-aside (saver)
  "Mark SAVER's next write to keep the present file as PATH.bad, for the WM
thread or the main thread; the saver thread clears the mark as it reads it."
  (setf (saver-mark saver) t))

(defun take-mark (saver)
  "True once when SAVER's set-aside mark is set, clearing it; NIL when it is
not. A compare-and-swap, so that two takers cannot both see one mark."
  (sb-ext:compare-and-swap (saver-mark saver) t nil))

(defun same-notes-p (left right)
  "True when LEFT and RIGHT hold the same note strings, in any order."
  (null (set-exclusive-or left right :test #'string=)))

(defun saver-loop (saver)
  "SAVER's thread body: the state machine of design § The saver. Idle waits on
the handoff until it is closed; Coalescing waits one DELAY, or less if the
handoff closes; Writing attempts the newest snapshot, or the one a failed write
left unwritten. A closed handoff ends the loop, and Final makes one last
attempt at whatever the saver holds.

An attempt keeps its snapshot unwritten until a write succeeds. A failure is
reported once, and silence follows until a write succeeds; a success after
failures is the recovery report, and the codec's notes are reported when their
set changes."
  (let ((handoff (saver-handoff saver))
        (unwritten nil)
        (failing nil)
        (notes '()))
    (flet ((attempt (snapshot)
             (setf unwritten snapshot)
             (handler-case
                 (let ((written (write-restart-state
                                 snapshot (saver-session saver) (saver-path saver)
                                 :set-aside (lambda () (take-mark saver)))))
                   (setf unwritten nil)
                   (when failing
                     (report-restart-state "writing ~A again" (saver-path saver))
                     (setf failing nil))
                   (unless (same-notes-p notes written)
                     (dolist (note written)
                       (report-restart-state "~A" note))
                     (setf notes written)))
               (serious-condition (condition)
                 (unless failing
                   (setf failing t)
                   (report-restart-state "could not write ~A: ~A"
                                         (saver-path saver) condition))))))
      (block saving
        (loop
          (unless unwritten
            (when (eq :closed (handoff-wait handoff))
              (return-from saving)))
          (when (handoff-wait-closed handoff (saver-delay saver))
            (return-from saving))
          (attempt (or (handoff-take handoff) unwritten))))
      (let ((left (or (handoff-take handoff) unwritten)))
        (when left
          (attempt left))))))

(defun start-saver (&key path session (delay 1))
  "Start the saver thread for PATH and SESSION, coalescing changes for DELAY
seconds: the saver. Its reports go to the stream that is *ERROR-OUTPUT* now,
not to whatever a later caller binds, so a session or a test chooses the
destination. No condition escapes the thread."
  (let ((saver (make-saver :path path :session session :delay delay))
        (error-output *error-output*))
    (setf (saver-thread saver)
          (sb-thread:make-thread
           (lambda ()
             (let ((*error-output* error-output))
               (handler-case (saver-loop saver)
                 (serious-condition (condition)
                   (report-restart-state "the saver stopped: ~A" condition)))))
           :name "orrery saver"))
    saver))

(defun stop-saver (saver &key (timeout 2))
  "Close SAVER's handoff, so that it writes what it holds and ends, and wait at
most TIMEOUT seconds for the thread. Report when it has not ended. True when it
has ended; calling this again on a stopped saver is harmless and answers true."
  (handoff-close (saver-handoff saver))
  (let ((thread (saver-thread saver))
        (not-ended (list :not-ended)))
    (cond ((null thread) t)
          ((eq not-ended (sb-thread:join-thread thread :timeout timeout
                                                :default not-ended))
           (report-restart-state "the saver did not end within ~A s" timeout)
           nil)
          (t t))))
