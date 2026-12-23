(in-package #:orrery.session)

;;; The ticker: the thread that wakes the WM for each frame of a slide. Render
;;; keeps the motion handoff full while a drawn strip slides, and works out
;;; where the strip is from the clock, so all the ticker does is ask for manage
;;; sequences while the handoff is full. See SL-037 design § The ticker.
;;;
;;; Animation is optional, so its failure must not harm the session: a closed
;;; handoff means that nothing slides, and the ticker closes it as it ends.
;;;
;;; The WM's other self-wake is the timer of a held window (ARM-WAKE,
;;; src/wm/claims.lisp): at a third case, unify them into one wake service
;;; (SL-052 design, "The wake"; DEC-453).

(defun run-ticker (wm)
  "Ask for a manage sequence at once when WM's motion handoff fills, and then at
each tick while it is full. Return once the handoff is closed, or a request finds
the gate closed."
  (loop with handoff = (wm-motion-handoff wm)
        with due = 0
        while (and (eq :full (handoff-wait handoff))
                   (send-manage-request wm))
        do (setf due (next-tick due (motion-instant)))
        until (handoff-wait-closed handoff (/ (- due (motion-instant)) 1000))))

(defun start-ticker (wm)
  "Start WM's ticker and return its thread. However the thread ends, it closes the
motion handoff and then asks for one last manage sequence, so that a strip stopped
in mid-slide goes to rest. A thread that cannot be created is reported and closes
the handoff too, and NIL is returned."
  (let ((handoff (wm-motion-handoff wm)))
    (or (call-contained "starting the ticker"
                        (lambda ()
                          (make-reporting-thread
                           "orrery ticker"
                           (lambda ()
                             (unwind-protect
                                  (call-contained "the ticker" (lambda () (run-ticker wm)))
                               (handoff-close handoff)
                               (call-contained "the ticker's last request"
                                               (lambda () (send-manage-request wm))))))))
        (progn (handoff-close handoff) nil))))
