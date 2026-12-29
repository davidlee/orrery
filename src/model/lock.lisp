;;;; The attempt to lock the session: noctalia is asked, then swaylock is started
;;;; once, and only river says the session is locked. See SL-057 design § Missing
;;;; programs and DEC-514.

(in-package #:orrery.model)

(defstruct (lock-attempt (:constructor make-lock-attempt (locker deadline)))
  "One phase of an attempt to lock: LOCKER, the program asked, \"noctalia\" or
\"swaylock\", and DEADLINE, the internal real time it has until. Its identity is the
phase's: what was set up for one phase changes nothing in another."
  (locker "" :type string :read-only t)
  (deadline 0 :type integer :read-only t))

(defun lock-attempt-after (attempt event &key locked-p now seconds installed-p)
  "The attempt that follows ATTEMPT, NIL when none is pending, at EVENT: :PRESS, the
lock is asked for; :LOCKED, river says the session is locked, as LOCKED-P does at any
other event; or an attempt whose phase is over, its time up or its locker failed. A
second value is what to tell the user, if anything. A new attempt, whose locker the
caller is to launch, has SECONDS from NOW, an internal real time. INSTALLED-P says
whether a program named can be run."
  (labels ((ask (locker)
             (make-lock-attempt locker (seconds-after now seconds)))
           (fall-back ()
             (if (funcall installed-p "swaylock")
                 (ask "swaylock")
                 (values nil "Screen still unlocked. Start Noctalia or install swaylock."))))
    (cond ((or locked-p (eq event :locked)) nil)
          ((eq event :press)
           (cond (attempt)
                 ((funcall installed-p "noctalia") (ask "noctalia"))
                 (t (fall-back))))
          ((not (eq event attempt)) attempt)
          ((equal (lock-attempt-locker attempt) "noctalia") (fall-back))
          (t (values nil "Lock unconfirmed")))))
