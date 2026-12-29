;;;; The lock attempt: the pure step, over a fake clock, and the applier on a test
;;;; WM, whose lockers are scripts on a PATH that holds nothing else.

(in-package #:orrery/tests)

(def-suite* lock :in :unit)

;;; The pure step

(defun lock-run (installed events &key (wait 2))
  "Drive LOCK-ATTEMPT-AFTER through EVENTS over a fake clock, with the programs
INSTALLED and WAIT seconds for each locker: (values LAUNCHES MESSAGES), each (TIME
TEXT), a locker's name or a message. An event is (TIME WHAT &optional WHICH), TIME
in seconds: :PRESS; :LOCKED or :UNLOCKED, river's word; :RIVER-LOCKED, river's word
of a lock that the step is not told; :FAILS, the locker of the WHICHth attempt
failed; :OVER, the time of the attempt WHICH is up; or :WAKES-END, after which no
time is waited for."
  (let ((queue (copy-list events))
        (attempt nil) (locked-p nil) (wakes-p t)
        (attempts '()) (launches '()) (messages '()))
    (flet ((instant (time) (round (* time internal-time-units-per-second)))
           (due (time what which)
             (setf queue (merge 'list queue (list (list time what which)) #'< :key #'first))))
      (loop while queue
            do (destructuring-bind (time what &optional which) (pop queue)
                 (flet ((move (event)
                          (multiple-value-bind (next message)
                              (lock-attempt-after
                               attempt event :locked-p locked-p :now (instant time) :seconds wait
                               :installed-p (lambda (name) (member name installed :test #'equal)))
                            (when message
                              (push (list time message) messages))
                            (when (and next (not (eq next attempt)))
                              (setf attempts (append attempts (list next)))
                              (push (list time (lock-attempt-locker next)) launches)
                              (due (if wakes-p
                                       (/ (lock-attempt-deadline next)
                                          internal-time-units-per-second)
                                       time)
                                   :over next))
                            (setf attempt next))))
                   (ecase what
                     (:press (move :press))
                     (:locked (setf locked-p t) (move :locked))
                     (:river-locked (setf locked-p t))
                     (:unlocked (setf locked-p nil))
                     (:fails (move (nth (1- which) attempts)))
                     (:over (move which))
                     (:wakes-end
                      (setf wakes-p nil
                            queue (mapcar (lambda (entry)
                                            (if (eq :over (second entry))
                                                (cons time (rest entry))
                                                entry))
                                          queue)))))))
      (values (nreverse launches) (nreverse messages)))))

(defparameter *lock-unconfirmed* "Lock unconfirmed")

(defparameter *no-locker* "Screen still unlocked. Start Noctalia or install swaylock.")

(test a-lock-attempt-launches-and-says-exactly-this
  "Each row: what happens, the programs installed, the events, and then every launch
and every message with its time. Noctalia's client succeeding is no event."
  (let ((n "noctalia") (s "swaylock"))
    (loop for (what installed events launches messages)
            in `(("confirmed just before the fallback"
                  (,n ,s) ((0 :press) (199/100 :locked))
                  ((0 ,n)) ())
                 ("noctalia confirmed during the fallback"
                  (,n ,s) ((0 :press) (5/2 :locked))
                  ((0 ,n) (2 ,s)) ())
                 ("an acknowledgement without a lock, which swaylock then confirms"
                  (,n ,s) ((0 :press) (21/10 :locked))
                  ((0 ,n) (2 ,s)) ())
                 ("noctalia fails early, and swaylock has a full wait of its own"
                  (,n ,s) ((0 :press) (3/10 :fails 1))
                  ((0 ,n) (3/10 ,s)) ((23/10 ,*lock-unconfirmed*)))
                 ("noctalia is missing"
                  (,s) ((0 :press))
                  ((0 ,s)) ((2 ,*lock-unconfirmed*)))
                 ("swaylock is missing when noctalia has failed"
                  (,n) ((0 :press) (3/10 :fails 1))
                  ((0 ,n)) ((3/10 ,*no-locker*)))
                 ("swaylock is missing when noctalia stayed silent"
                  (,n) ((0 :press))
                  ((0 ,n)) ((2 ,*no-locker*)))
                 ("both are missing"
                  () ((0 :press))
                  () ((0 ,*no-locker*)))
                 ("a press while an attempt is pending or the session locked does nothing"
                  (,n ,s) ((0 :press) (1 :press) (5/2 :press) (3 :locked) (7/2 :press))
                  ((0 ,n) (2 ,s)) ())
                 ("a time that is up after a lock and an unlock"
                  (,n ,s) ((0 :press) (1 :locked) (3/2 :unlocked))
                  ((0 ,n)) ())
                 ("a time up and a failure of the attempt before an unlock"
                  (,n ,s) ((0 :press) (1 :locked) (6/5 :unlocked) (3/2 :press)
                           (17/10 :fails 1) (4 :locked))
                  ((0 ,n) (3/2 ,n) (7/2 ,s)) ())
                 ("noctalia fails after its time"
                  (,n ,s) ((0 :press) (5/2 :fails 1))
                  ((0 ,n) (2 ,s)) ((4 ,*lock-unconfirmed*)))
                 ("silence from both, after which a press starts afresh"
                  (,n ,s) ((0 :press) (5 :press) (6 :locked))
                  ((0 ,n) (2 ,s) (5 ,n)) ((4 ,*lock-unconfirmed*)))
                 ("river's word is read again when a time is up"
                  (,n ,s) ((0 :press) (1 :river-locked))
                  ((0 ,n)) ())
                 ("the wakes end, and each time is up at once"
                  (,n ,s) ((0 :press) (1/2 :wakes-end))
                  ((0 ,n) (1/2 ,s)) ((1/2 ,*lock-unconfirmed*))))
          do (multiple-value-bind (launched said) (lock-run installed events)
               (is (equal launches launched) "~A: launched ~S" what launched)
               (is (equal messages said) "~A: said ~S" what said)))))

;;; The applier

(defun call-with-lockers (function &key (noctalia "") (swaylock ""))
  "Call FUNCTION with a spawnable test WM, its river stubbed and this thread its WM
thread, and with a function that answers the lockers run so far, oldest first, each
its name and arguments as one line, once every one has ended and been heard from. On
PATH are env and, for each of NOCTALIA and SWAYLOCK that is not NIL, a script of that
name that notes its line and then does what the text says. No timed call comes due:
*LOCK-WAIT* is far off."
  (with-project-site
    (let ((bin (unslashed (ensure-directories-exist (site-path "lockers/"))))
          (ran (site-path "ran"))
          (before (live-children))
          (orrery.session:*lock-wait* 30))
      (write-text ran "")
      (link-program "env" bin)
      (loop for (name body) in `(("noctalia" ,noctalia) ("swaylock" ,swaylock))
            when body
              do (write-line-script (format nil "~A/~A" bin name) ran
                                    (format nil "~A \"$@\"" name) body))
      (with-environment-variable ("PATH" bin)
        (with-spawning-wm (wm)
          (call-with-river-stubbed
           wm
           (lambda ()
             (funcall function wm
                      (lambda ()
                        (await-children before)
                        (await-lock-watchers)
                        (uiop:read-file-lines ran))))))))))

(defmacro with-lockers ((wm ran &rest scripts) &body body)
  "Run BODY as CALL-WITH-LOCKERS describes; SCRIPTS are its keys."
  `(call-with-lockers (lambda (,wm ,ran)
                        (flet ((,ran () (funcall ,ran)))
                          ,@body))
                      ,@scripts))

(defun await-lock-watchers ()
  "Wait until every noctalia asked to lock has ended or been given up on. What its
watcher then posted to the WM thread is in its mailbox."
  (mapc #'result-of (threads-named "orrery lock")))

(defun message-asked-for (wm)
  "The text WM has been asked to show as orrery's own message, or NIL."
  (car (orrery.wm::wm-message wm)))

(defun locker-of (wm)
  "The locker WM's pending attempt has asked, or NIL when none is pending."
  (let ((attempt (orrery.wm::wm-lock-attempt wm)))
    (and attempt (lock-attempt-locker attempt))))

(defun heard (wm ran)
  "The lockers run once those running have been heard from and WM has acted on it."
  (funcall ran)
  (drain (wm-mailbox wm))
  (funcall ran))

(defparameter *asked-noctalia* "noctalia msg session lock")

(test the-lock-command-makes-a-lock-attempt
  (with-lockers (wm ran)
    (run-command wm #'lock-session)
    (is (equal "noctalia" (locker-of wm)))
    (is (equal (list *asked-noctalia*) (ran)))))

(test a-noctalia-that-fails-brings-swaylock-and-one-that-succeeds-does-not
  (loop for (script lockers locker)
          in `(("exit 1" (,*asked-noctalia* "swaylock") "swaylock")
               ("exit 0" (,*asked-noctalia*) "noctalia"))
        do (with-lockers (wm ran :noctalia script)
             (request-lock)
             (is (equal lockers (heard wm #'ran)) "noctalia: ~A" script)
             (is (equal locker (locker-of wm)) "noctalia: ~A" script)
             (is (null (message-asked-for wm))))))

(test a-noctalia-that-cannot-be-launched-has-failed
  (with-lockers (wm ran)
    (with-steps-before ((uiop:launch-program (command &rest options)
                          (declare (ignore options))
                          (when (find "lock" command :test #'equal)
                            (error "orrery test: no process"))))
      (let ((said (nth-value 1 (call-capturing-report #'request-lock))))
        (is (search "noctalia was not asked to lock: orrery test: no process" said))))
    (is (equal '("swaylock") (heard wm #'ran)))))

(test what-the-lock-says-is-orrerys-own
  "Said on stderr and shown by orrery, with no notification asked of noctalia: here
the wakes are closed, so that each time is up at once."
  (loop for (swaylock lockers message)
          in `((nil (,*asked-noctalia*) ,*no-locker*)
               ("" (,*asked-noctalia* "swaylock") ,*lock-unconfirmed*))
        do (with-lockers (wm ran :swaylock swaylock)
             (close-wakes (wm-wakes wm))
             (let ((said (nth-value 1 (call-capturing-report
                                       (lambda ()
                                         (request-lock)
                                         (loop repeat 2 do (manage-sent wm)))))))
               (is (search (format nil "orrery: ~A" message) said) "said ~S" said))
             (is (equal message (message-asked-for wm)))
             (is (null (locker-of wm)))
             (is (equal lockers (heard wm #'ran))))))

(test session-locked-ends-the-attempt-as-it-arrives
  (with-lockers (wm ran)
    (request-lock)
    (orrery.river::record-session-lock t)
    (is (null (locker-of wm)))))

(test a-stale-timer-or-reply-starts-no-locker
  "The session is locked and unlocked before noctalia's failure is acted on and
before its time is up."
  (with-lockers (wm ran :noctalia "exit 1")
    (request-lock)
    (orrery.river::record-session-lock t)
    (orrery.river::record-session-lock nil)
    (ran)
    (close-wakes (wm-wakes wm))
    (manage-sent wm)
    (is (equal (list *asked-noctalia*) (heard wm #'ran)))
    (is (null (locker-of wm)))
    (is (null (message-asked-for wm)))))

(test a-lock-attempt-survives-a-unit-that-fails-after-it
  "And so does the end of its time: without it the attempt would stay pending."
  (with-lockers (wm ran)
    (contained-reports (lambda ()
                         (call-unit "a command" (lambda ()
                                                  (request-lock)
                                                  (error "orrery test: after the press")))))
    (is (equal "noctalia" (locker-of wm)))
    (close-wakes (wm-wakes wm))
    (manage-sent wm)
    (is (equal "swaylock" (locker-of wm)))))
