(in-package #:orrery.session)

;;; The wake service: the one thread through which orrery wakes itself, for what no
;;; event of river's will bring: a deadline (WAKE-AT), or each frame of a slide or a
;;; fold (SIGNAL-MOTION). All it does is ask for manage sequences; the WM thread
;;; decides, from the clock, what each one is for. See SL-037 design § The ticker
;;; and DEC-453.
;;;
;;; A deadline is an internal real time, the clock that the decisions about it read,
;;; so its wake never comes early. Ticks keep their cadence on the finer clock slides
;;; run by, MOTION-INSTANT, and only the seconds left until the next one cross over.
;;;
;;; The session can do without it, so its failure must not harm the session: once the
;;; wakes are closed nothing slides, folds or waits, and the service closes them as it
;;; ends.

(defun run-wake-service (wm)
  "Ask for a manage sequence whenever one of WM's wakes is due: at once when it
starts to tick and then at each tick, and at each instant set. Return once the wakes
are closed, or a request finds the gate closed."
  (loop with tick = 0
        for due = (await-wake (wm-wakes wm) (/ (- tick (motion-instant)) 1000))
        until (eq :closed due)
        while (send-manage-request wm)
        when (eq :tick due)
          do (setf tick (next-tick tick (motion-instant)))))

(defun start-wake-service (wm)
  "Start WM's wake service and return its thread. However the thread ends, it closes
WM's wakes and then asks for one last manage sequence, so that a strip stopped in
mid-slide goes to rest and a window that waits is placed. A thread that cannot be
created is reported and closes the wakes too, and NIL is returned."
  (let ((wakes (wm-wakes wm)))
    (or (call-contained "starting the wake service"
                        (lambda ()
                          (make-reporting-thread
                           "orrery wake service"
                           (lambda ()
                             (unwind-protect
                                  (call-contained "the wake service"
                                                  (lambda () (run-wake-service wm)))
                               (close-wakes wakes)
                               (call-contained "the wake service's last request"
                                               (lambda () (send-manage-request wm))))))))
        (progn (close-wakes wakes) nil))))
