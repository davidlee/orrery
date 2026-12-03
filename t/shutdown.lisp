(in-package #:orrery/tests)

;;; ISS-001: reaching the WM from other threads around start and shutdown.

(def-suite* shutdown :in :integration)

(test senders-refuse-when-not-started
  (is (null *wm*))
  (signals not-running (refresh))
  (signals not-running (call-in-wm (lambda () t))))

(test senders-refuse-after-stop
  (with-headless-river (display)
    (start :display display)
    (stop)
    (signals not-running (refresh))
    (signals not-running (call-in-wm (lambda () t)))))

(defun start-settled (display)
  "Start orrery on DISPLAY and return its WM once the first manage sequence
has created the seat's bindings. A test that stops river from inside a manage
sequence needs this: river leaves a binding created after the stop uncreated,
and enabling it is a protocol error (ISS-005)."
  (prog1 (start :display display)
    (wait-for-seat)))

(test senders-refuse-after-river-finishes
  ;; river ends the session on its own: *WM* stays set, but its proxies are
  ;; destroyed and its display disconnected. Sending then would use freed
  ;; memory.
  (with-headless-river (display)
    (let ((wm (start-settled display)))
      (unwind-protect
           (progn
             (in-wm (rwm:river-window-manager-v1-stop (wm-manager wm)))
             (is (wait-for (lambda () (not (sb-thread:thread-alive-p (wm-thread wm))))))
             (signals not-running (refresh))
             (signals not-running (call-in-wm (lambda () t))))
        (stop))
      (is (null *wm*)))))

(test timed-out-call-does-not-run-later
  (with-session (display)
    (declare (ignore display))
    (let* ((ran nil)
           (busy (sb-thread:make-semaphore))
           (blocker (sb-thread:make-thread
                     (lambda ()
                       (in-wm (sb-thread:signal-semaphore busy)
                              (sleep 1))))))
      (sb-thread:wait-on-semaphore busy)
      (signals no-answer (call-in-wm (lambda () (setf ran t)) :timeout 0.2))
      (sb-thread:join-thread blocker)
      ;; two more manage sequences: any leftover closure has had its chance
      (in-wm nil)
      (in-wm nil)
      (is (null ran)))))

(test pending-call-fails-promptly-when-wm-stops
  ;; A caller still waiting when the WM stops hears so at once, rather than
  ;; after its whole timeout.
  (with-headless-river (display)
    (let* ((wm (start-settled display))
           (busy (sb-thread:make-semaphore))
           (blocker (sb-thread:make-thread
                     (lambda ()
                       (in-wm (sb-thread:signal-semaphore busy)
                              (sleep 0.5)
                              (rwm:river-window-manager-v1-stop (wm-manager wm)))))))
      (unwind-protect
           (let ((started (get-internal-real-time)))
             (sb-thread:wait-on-semaphore busy)
             (signals not-running (call-in-wm (lambda () t) :timeout 10))
             (is (< (- (get-internal-real-time) started)
                    (* 3 internal-time-units-per-second))))
        (sb-thread:join-thread blocker)
        (stop)))))

(test refresh-racing-stop
  ;; Probabilistic: the gate's unit tests carry the proof; this shows the
  ;; real senders and teardown survive each other.
  (with-headless-river (display)
    (dotimes (i 10)
      (start :display display)
      (let ((spammer (sb-thread:make-thread
                      (lambda ()
                        (handler-case (loop (refresh) (sleep 0.001))
                          (not-running () :refused))))))
        (sleep 0.05)
        (stop)
        (is (eq :refused (sb-thread:join-thread spammer :timeout 5 :default :hung)))))))
