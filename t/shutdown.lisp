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
has created the seat's bindings. A test that sends the stop request itself,
as END-BY-RIVER does, needs this: MANAGE then goes on to create bindings, river
leaves a binding created after the stop uncreated, and enabling it is a
protocol error (ISS-005)."
  (prog1 (start :display display)
    (wait-for-seat)))

(defun end-by-river (wm)
  "End WM's session as river would on its own, and wait for the WM thread to
end. The stop request bypasses END-SESSION, so orrery sees only river
finishing with it."
  (in-wm (rwm:river-window-manager-v1-stop (wm-manager wm)))
  (await-wm-thread-end wm))

(test senders-refuse-after-river-finishes
  ;; river ends the session on its own: the WM thread destroys its proxies
  ;; and disconnects its display. Sending then would use freed memory.
  (with-headless-river (display)
    (let ((wm (start-settled display)))
      (unwind-protect
           (progn
             (end-by-river wm)
             (signals not-running (refresh))
             (signals not-running (call-in-wm (lambda () t))))
        (stop))
      (is (null *wm*)))))

(test bind-after-river-ends-sets-directly
  ;; ISS-004: once river has ended the session, orrery is not running, so a
  ;; keymap change sets the variable directly.
  (with-saved-root-keymap
    (with-headless-river (display)
      (let ((wm (start-settled display)))
        (unwind-protect
             (progn
               (end-by-river wm)
               (is (null *wm*) "orrery still counts as running: ~S" *wm*)
               (bind "Super+F11" 'spawn-terminal)
               (is (eq 'spawn-terminal
                       (keymap-lookup *root-keymap* (parse-key "Super+F11")))))
          (stop))))))

(test start-after-river-ends
  (with-headless-river (display)
    (let ((wm (start-settled display)))
      (end-by-river wm)
      (unwind-protect
           (is (typep (start :display display) 'wm))
        (stop))
      (is (null *wm*)))))

(test stop-with-new-binding-ends-cleanly
  ;; ISS-005: a stop asked for in the same manage sequence as a new binding.
  ;; A stop takes two sequences: the binding is created in this one, the
  ;; first, and stop is sent in the next. Creating the binding after the stop
  ;; would be a protocol error.
  (with-saved-root-keymap
    (with-headless-river (display)
      (let ((wm (start-settled display)))
        (in-wm (bind "Super+F12" 'spawn-terminal)
               (stop))
        (await-wm-thread-end wm)
        (is (null *wm*))))))

(test timed-out-call-does-not-run-later
  (with-session ()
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

(defun call-in-wm-outcome (function)
  "Call FUNCTION on the WM thread from a helper thread, bounded by a join
timeout so a caller that is never answered fails the test instead of hanging
the suite. Return the condition the call signalled, else :RETURNED; :HUNG if
the caller was not answered in time."
  (sb-thread:join-thread
   (sb-thread:make-thread
    (lambda ()
      (handler-case (progn (call-in-wm function :timeout 10) :returned)
        (error (condition) condition))))
   :timeout 5 :default :hung))

(test call-leaving-by-restart-fails-promptly
  ;; RV-047 F-2: a function that leaves the WM thread through a restart
  ;; (skip-event) neither returns nor signals; its caller must still hear.
  (with-session ()
    (let* ((started (get-internal-real-time))
           (outcome (call-in-wm-outcome
                     (lambda ()
                       (invoke-restart (find-restart 'orrery.river:skip-event))))))
      (is (typep outcome 'call-unwound) "the caller got ~S" outcome)
      (is (< (- (get-internal-real-time) started)
             (* 3 internal-time-units-per-second)))
      (is (eq :alive (in-wm :alive))
          "the WM did not answer a call after the unwound one"))))

(test call-returns-its-values-and-signals-its-errors
  (with-session ()
    (is (equal '(1 2) (multiple-value-list (call-in-wm (lambda () (values 1 2))))))
    (let ((outcome (call-in-wm-outcome (lambda () (error "boom")))))
      (is (and (typep outcome 'error) (not (typep outcome 'call-unwound)))
          "the caller got ~S" outcome))))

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

(test layer-shell-is-bound-and-released
  "IMP-039: river shows layer surfaces only while the window manager binds
river_layer_shell_v1. Headless river offers it: orrery binds it, gives the seat
a layer-shell seat, and releases the global at teardown, after stop."
  (with-headless-river (display)
    (let ((entries (with-quiet-stop-checked
                     (with-orrery (display)
                       (wait-for-seat)
                       (is (typep (in-wm (wm-layer-shell *wm*))
                                  'layer-shell:river-layer-shell-v1))
                       (is-eventually (in-wm (seat-layer-seat (current-seat)))
                                      "the seat got no layer-shell seat")))))
      (is (= 1 (length (requests-named 'layer-shell:river-layer-shell-v1-get-seat
                                       entries))))
      (is (= 1 (length (requests-named 'layer-shell:river-layer-shell-v1-destroy
                                       entries)))))))

(test on-ready-runs-once-river-has-the-binds
  "SL-049 PHASE-05: with :on-ready, start has the WM thread ask river to answer
a sync first. The function runs on the WM thread, once, with the layer shell
bound: river has then processed the binds."
  (with-headless-river (display)
    (let ((calls '())
          (called (sb-thread:make-semaphore)))
      (start :display display
             :on-ready (lambda (wm)
                         (push (list (wm-layer-shell wm) sb-thread:*current-thread*)
                               calls)
                         (sb-thread:signal-semaphore called)))
      (unwind-protect
           (progn
             (is-true (sb-thread:wait-on-semaphore called :timeout 20)
                      "on-ready was not called")
             (wait-for-seat)            ; river has gone on: no second call
             (is (= 1 (length calls)))
             (when calls
               (destructuring-bind (layer-shell thread) (first calls)
                 (is (typep layer-shell 'layer-shell:river-layer-shell-v1))
                 (is (eq thread (wm-thread *wm*))))))
        (stop)))))

(test single-pixel-globals-are-bound-and-released
  "SL-030 PHASE-07: headless river offers wp_viewporter and
wp_single_pixel_buffer_manager_v1; orrery binds both and destroys each at
teardown, after stop."
  (with-headless-river (display)
    (let ((entries (with-quiet-stop-checked
                     (with-orrery (display)
                       (wait-for-seat)
                       (is (typep (in-wm (wm-viewporter *wm*))
                                  'orrery.wm::wp-viewporter))
                       (is (typep (in-wm (wm-single-pixel-buffers *wm*))
                                  'orrery.wm::wp-single-pixel-buffer-manager-v1))))))
      (is (= 1 (length (requests-named 'orrery.wm::wp-viewporter-destroy entries))))
      (is (= 1 (length (requests-named
                        'orrery.wm::wp-single-pixel-buffer-manager-v1-destroy
                        entries)))))))

;;; ISS-028: foot outlives its compositor, so a session's clients pile up
;;; across runs unless the river's teardown ends them.

(test river-teardown-ends-the-clients-its-session-started
  (let ((started nil))
    (with-session ()
      (let ((before (live-children)))
        (spawn-windows 1)
        (setf started (set-difference (live-children) before))))
    (is (plusp (length started)))
    (is (notany #'sb-ext:process-alive-p started))))

(test an-unwound-stop-sequence-still-stops
  ;; ISS-021: the one sequence that marks the stop :requested is unwound
  ;; before it can send manage_dirty. Nothing else is queued, so only the
  ;; stop's own re-request can carry the stop through.
  (with-headless-river (display)
    (let ((wm (start-settled display)))
      (unwind-protect
           (progn
             (call-in-wm-outcome
              (lambda ()
                (orrery::end-session wm)
                (invoke-restart (find-restart 'orrery.river:skip-event))))
             (await-wm-thread-end wm)
             (is (null *wm*) "orrery still counts as running: ~S" *wm*))
        (stop)))))

;;; SL-049: a stop is one deadline, and says what became of it.

(test a-stop-that-cannot-finish-says-so
  ;; river is stopped, so the stop's call is never answered and the deadline
  ;; passes. The WM stays reachable, and under main (the hook) the stop exits.
  (with-headless-river (display)
    (let ((wm (start-settled display))
          (exits 0))
      (unwind-protect
           (progn
             (with-river-stopped
               (let ((log (make-string-output-stream))
                     (started (get-internal-real-time)))
                 (signals still-running
                   (let ((*error-output* log)) (stop :timeout 0.5)))
                 (is (< (/ (- (get-internal-real-time) started)
                           internal-time-units-per-second)
                        2)
                     "the stop outlasted its deadline")
                 (is (search "orrery: the stop timed out" (get-output-stream-string log))
                     "the stop wrote no log line")
                 (is (eq wm *wm*) "the stop cleared *wm*")
                 (let ((*stranded-stop-hook* (lambda () (incf exits))))
                   (is (eq :exiting (stop :timeout 0.3))))
                 (is (= 1 exits) "the hook was called ~D times" exits)))
             (is (eq :stopped (stop)))
             (is (null *wm*)))
        (ignore-errors (stop))))))

(test a-stop-whose-join-times-out-keeps-the-wm
  ;; ISS-020: the WM thread answers the stop's call, then stalls in the
  ;; publication that ends the :leaving-marking sequence, past the stop's
  ;; deadline. The stop gives up on the join but must not clear *wm*.
  (with-headless-river (display)
    (let* ((wm (start-settled display))
           (entered (sb-thread:make-semaphore))
           (release (sb-thread:make-semaphore)))
      (sb-int:encapsulate
       'orrery.wm::publish-state 'stall
       (lambda (function &rest arguments)
         (when (and (eq wm (first arguments)) (eq :leaving (wm-stopping wm)))
           (sb-thread:signal-semaphore entered)
           (sb-thread:wait-on-semaphore release :timeout 10))
         (apply function arguments)))
      (unwind-protect
           (progn
             (signals still-running
               (let ((*error-output* (make-broadcast-stream))) (stop :timeout 1)))
             (is (sb-thread:try-semaphore entered)
                 "the WM thread never stalled")
             (is (eq wm *wm*) "the stop cleared *wm*")
             (sb-thread:signal-semaphore release)
             (await-wm-thread-end wm)
             (is (null *wm*))
             (is (null (stop))))
        (sb-int:unencapsulate 'orrery.wm::publish-state 'stall)
        (sb-thread:signal-semaphore release)
        (ignore-errors (stop))))))
