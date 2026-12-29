;;;; The wakes: when orrery is to wake itself, written by whoever needs a wake and
;;;; waited on by the wake service (src/session/wake-service.lisp). See DEC-453.

(in-package #:orrery.model)

(defstruct (wakes (:include waitable) (:constructor make-wakes ()))
  "The wakes one thread waits for: INSTANTS, the internal real times one is due at,
earliest first, and TICKING-P, true while something needs one at every tick. CLOSED-P
says that no thread waits, so that no wake will come. LOCK guards all three; the WM
thread reads the flags without it, since it alone writes TICKING-P and a close is
followed by one more manage sequence."
  (instants '() :type list)
  (ticking-p nil :type boolean)
  (closed-p nil :type boolean))

(defun set-wake (wakes instant)
  "Have WAKES wake at INSTANT, an internal real time, or at once when it has passed.
Answers true, or NIL when WAKES is closed."
  (waking (wakes)
    (unless (wakes-closed-p wakes)
      (setf (wakes-instants wakes) (merge 'list (list instant) (wakes-instants wakes) #'<))
      t)))

(defun set-ticking (wakes ticking-p)
  "Have WAKES wake at every tick from now on, or no longer."
  (waking (wakes)
    (setf (wakes-ticking-p wakes) ticking-p)))

(defun close-wakes (wakes)
  "Close WAKES for good and wake what waits on it."
  (waking (wakes)
    (setf (wakes-closed-p wakes) t)))

(defun take-due-wake (wakes tick now)
  "What WAKES is due to wake for at NOW, when the next tick is due at TICK: :CLOSED,
:TICK, :INSTANT, or NIL for nothing yet. The one wake serves every instant that has
passed, and they are forgotten."
  (let ((passed (loop while (and (wakes-instants wakes)
                                 (<= (first (wakes-instants wakes)) now))
                      collect (pop (wakes-instants wakes)))))
    (cond ((wakes-closed-p wakes) :closed)
          ((and (wakes-ticking-p wakes) (<= tick now)) :tick)
          (passed :instant))))

(defun await-wake (wakes seconds)
  "Wait until WAKES is closed or a wake is due, the next tick being due in SECONDS,
and answer which (TAKE-DUE-WAKE). An instant or a tick set meanwhile is waited for
like one set before."
  (let ((tick (deadline-after seconds)))
    (flet ((due (wakes)
             (take-due-wake wakes tick (get-internal-real-time)))
           (seconds-left (wakes)
             (let ((due (append (when (wakes-ticking-p wakes) (list tick))
                                (alexandria:ensure-list (first (wakes-instants wakes))))))
               (when due (seconds-until (reduce #'min due))))))
      ;; The wait answers NIL when a wake falls due after DUE looked.
      (loop thereis (await-waitable wakes #'due #'seconds-left)))))
