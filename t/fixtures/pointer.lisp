(in-package #:orrery/tests)

;;; A virtual pointer and a held keyboard on a real compositor (SL-012 design
;;; § New fixtures): wlr's zwlr_virtual_pointer_v1 drives motion and buttons as
;;; a device river sees, and wtype holds modifiers from one probe key to
;;; another. Buttons are named as designators are, from the model's *BUTTONS*
;;; table. Both reuse the session helpers of t/headless.lisp.

;;; The virtual pointer: one client of its own, as CALL-WITH-BAR is.

(defvar *virtual-pointer* nil
  "The innermost virtual pointer client's pointer, or NIL.")

(defvar *pointer-connection* nil
  "The display connection of the innermost virtual pointer client.")

(defvar *pointer-extent* nil
  "The innermost pointer's motion extent: (WIDTH . HEIGHT) of the layout.")

(defun button-code-of (designator)
  "The Linux input event code DESIGNATOR names: a BUTTON, or a string PARSE-KEY
reads, such as \"MouseLeft\". Buttons live in one table, the model's *BUTTONS*."
  (let ((parsed (parse-key designator)))
    (check-type parsed button)
    (button-code parsed)))

(defun layout-extent ()
  "The WM's layout size: (WIDTH . HEIGHT), the bounding box of its outputs."
  (in-wm (reduce (lambda (extent output)
                   (cons (max (car extent) (+ (output-x output) (output-width output)))
                         (max (cdr extent) (+ (output-y output) (output-height output)))))
                 (wm-outputs *wm*) :initial-value (cons 0 0))))

(defun pointer-time ()
  "Milliseconds from a monotonic clock, truncated to the protocol's uint32."
  (logand #xffffffff (round (* 1000 (get-internal-real-time))
                            internal-time-units-per-second)))

(defun pointer-queue (&rest requests)
  "Send REQUESTS, thunks, then flush the pointer's connection once."
  (dolist (request requests) (funcall request))
  (wl:wl-display-flush *pointer-connection*))

(defun pointer-frame ()
  (vp:zwlr-virtual-pointer-v1-frame *virtual-pointer*))

(defun pointer-motion-to (x y)
  "Queue absolute motion to global logical (X . Y)."
  (vp:zwlr-virtual-pointer-v1-motion-absolute
   *virtual-pointer* (pointer-time) x y (car *pointer-extent*) (cdr *pointer-extent*)))

(defun pointer-move-to (x y)
  "Move the pointer to (X . Y), sent with one flush."
  (pointer-queue (lambda () (pointer-motion-to x y)) #'pointer-frame))

(defun pointer-button-request (code state)
  "Queue a CODE button event in STATE, :pressed or :released."
  (vp:zwlr-virtual-pointer-v1-button *virtual-pointer* (pointer-time) code state))

(defun pointer-button (code state)
  (pointer-queue (lambda () (pointer-button-request code state)) #'pointer-frame))

(defun pointer-press (designator)
  "Press the button DESIGNATOR names, sent with one flush."
  (pointer-button (button-code-of designator) :pressed))

(defun pointer-release (designator)
  "Release the button DESIGNATOR names, sent with one flush."
  (pointer-button (button-code-of designator) :released))

(defun window-centre (window)
  "The centre (X . Y) of WINDOW's tile in the stored plan, read on the WM
thread: a point the pointer is over WINDOW at."
  (let ((rect (placement-rect (plan-placement (current-plan) window))))
    (cons (+ (rect-x rect) (floor (rect-width rect) 2))
          (+ (rect-y rect) (floor (rect-height rect) 2)))))

(defun scroll-notches (axis notches)
  "Scroll a wheel NOTCHES steps along AXIS, :vertical-scroll or :horizontal-scroll,
positive down or right, sent with one flush."
  (pointer-queue
   (lambda () (vp:zwlr-virtual-pointer-v1-axis-source *virtual-pointer* :wheel))
   (lambda () (vp:zwlr-virtual-pointer-v1-axis-discrete
               *virtual-pointer* (pointer-time) axis (* 15 notches) notches))
   #'pointer-frame))

(defun click-at (x y &optional (designator "MouseLeft"))
  "Move the pointer to (X . Y) and press and release the button DESIGNATOR names."
  (pointer-move-to x y)
  (pointer-press designator)
  (pointer-release designator))

(defun click-window (window &optional (designator "MouseLeft"))
  "Click the button DESIGNATOR names at the centre of WINDOW's tile."
  (let ((centre (window-centre window)))
    (click-at (car centre) (cdr centre) designator)))

(defun release-drag-at (designator point)
  "Send the motion to POINT, (X . Y), the release of the button DESIGNATOR names
and the frame in one flush, so river sees them in one manage sequence (design
§ New fixtures)."
  (let ((code (button-code-of designator)))
    (pointer-queue (lambda () (pointer-motion-to (car point) (cdr point)))
                   (lambda () (pointer-button-request code :released))
                   #'pointer-frame)))

(defun drag (designator from waypoints)
  "Drag the button DESIGNATOR names from FROM through WAYPOINTS, each (X . Y).
The last waypoint's motion, the release and the frame go out in one flush
(RELEASE-DRAG-AT)."
  (pointer-move-to (car from) (cdr from))
  (pointer-press designator)
  (loop for (x . y) in (butlast waypoints) do (pointer-move-to x y))
  (release-drag-at designator (car (last waypoints))))

(defun call-with-virtual-pointer (display function)
  "Connect a virtual pointer client to DISPLAY and call FUNCTION with
*VIRTUAL-POINTER* bound; destroy the pointer and manager afterwards."
  (let ((connection (wl:wl-display-connect display)))
    (unwind-protect
         (let ((registry (wl:wl-display-get-registry
                          connection (make-instance 'orrery.session::registry))))
           (wl:wl-display-roundtrip connection)
           (let* ((manager (orrery.session::bind-global
                            registry "zwlr_virtual_pointer_manager_v1"
                            'vp:zwlr-virtual-pointer-manager-v1))
                  (pointer (vp:zwlr-virtual-pointer-manager-v1-create-virtual-pointer
                            manager nil (make-instance 'vp:zwlr-virtual-pointer-v1))))
             (unwind-protect
                  (progn
                    ;; One roundtrip, so a protocol error surfaces here.
                    (wl:wl-display-roundtrip connection)
                    (let ((*pointer-connection* connection)
                          (*virtual-pointer* pointer)
                          (*pointer-extent* (layout-extent)))
                      (funcall function)))
               (vp:zwlr-virtual-pointer-v1-destroy pointer)
               (vp:zwlr-virtual-pointer-manager-v1-destroy manager)
               (wl:wl-display-flush connection))))
      (wl:wl-display-disconnect connection))))

(defmacro with-virtual-pointer ((display) &body body)
  "Run BODY with a virtual pointer on its own connection to DISPLAY. See
CALL-WITH-VIRTUAL-POINTER."
  `(call-with-virtual-pointer ,display (lambda () ,@body)))

;;; The held keyboard: one wtype run, from a start probe to an end probe. wtype
;;; blocks on its stdin between the two, so the hold lasts as long as the body.

(defparameter *probe-timeout* 10
  "Seconds a held keyboard's probe has to reach orrery.")

(defstruct (probe (:constructor make-probe (name)))
  "One held keyboard probe: its name, and the lock, semaphore and flag its
command and the waiting test share."
  name
  (lock (sb-thread:make-mutex :name "orrery held keyboard probe"))
  (semaphore (sb-thread:make-semaphore))
  (fired nil))

(defstruct (hold (:constructor make-hold ()))
  "One WITH-HELD-MODIFIERS run's start and end probes."
  (start (make-probe "start"))
  (end (make-probe "end")))

(defvar *hold* nil
  "The innermost WITH-HELD-MODIFIERS run, or NIL.")

(defun probe-fired-p (probe)
  (sb-thread:with-mutex ((probe-lock probe)) (probe-fired probe)))

(defun hold-started-p ()
  "Whether the innermost hold's start probe has fired. Usable from BODY."
  (and *hold* (probe-fired-p (hold-start *hold*))))

(defun hold-ended-p ()
  "Whether the innermost hold's end probe has fired. Usable from BODY."
  (and *hold* (probe-fired-p (hold-end *hold*))))

(defun note-probe (probe)
  "Note on the WM thread that PROBE fired, and wake its waiter."
  (sb-thread:with-mutex ((probe-lock probe)) (setf (probe-fired probe) t))
  (sb-thread:signal-semaphore (probe-semaphore probe)))

(defun probe-key (key modifiers)
  "KEY with MODIFIERS held, as a key designator."
  (if modifiers (format nil "~{~A+~}~A" modifiers key) key))

(defun await-probe (probe)
  "Wait for PROBE; error naming it when it does not fire in time."
  (unless (sb-thread:wait-on-semaphore (probe-semaphore probe)
                                       :timeout *probe-timeout*)
    (error "The held keyboard's ~A probe never fired." (probe-name probe))))

(defun launch-holding-keyboard (display modifiers &key (start-key "F12") (end-key "F11"))
  "Start one wtype client holding MODIFIERS, typing START-KEY once it is held and
END-KEY once its stdin closes (END-HOLD), when each is given."
  (uiop:launch-program
   (wtype-command display
                  (append (loop for modifier in modifiers collect (list :hold modifier))
                          (when start-key (list (list :key start-key)))
                          '((:until-stdin-closes))
                          (when end-key (list (list :key end-key)))
                          (loop for modifier in (reverse modifiers)
                                collect (list :release modifier))))
   :input :stream :output nil :error-output nil))

(defun launch-held-keyboard (display modifiers)
  "Start one wtype client holding MODIFIERS from a F12 press to a F11 press,
which it types once its stdin closes (END-HOLD)."
  (launch-holding-keyboard display modifiers))

(defun end-hold (keyboard)
  "Close the held KEYBOARD's stdin, so it releases its modifiers and exits."
  (close (uiop:process-info-input keyboard)))

(defun call-with-held-modifiers (display modifiers function)
  "Call FUNCTION while a wtype client holds MODIFIERS down on DISPLAY, from
its start probe to its end probe."
  (let* ((hold (make-hold))
         (*hold* hold)
         (start (hold-start hold))
         (end (hold-end hold))
         (start-key (probe-key "F12" modifiers))
         (end-key (probe-key "F11" modifiers))
         (keyboard nil))
    (unwind-protect
         (progn
           (bind-and-wait start-key (lambda () (note-probe start)))
           (bind-and-wait end-key (lambda () (note-probe end)))
           (setf keyboard (launch-held-keyboard display modifiers))
           (await-probe start)
           (multiple-value-prog1 (funcall function)
             (end-hold keyboard)
             (await-probe end)))
      (when keyboard
        (end-hold keyboard)
        (uiop:wait-process keyboard))
      (unbind start-key)
      (unbind end-key))))

(defmacro with-held-modifiers ((display &rest modifiers) &body body)
  "Run BODY while MODIFIERS, orrery names such as \"Super\", are held on
DISPLAY. See CALL-WITH-HELD-MODIFIERS."
  `(call-with-held-modifiers ,display ',modifiers (lambda () ,@body)))

(defun primary-seat-focus ()
  "The window the primary seat has in focus in the current cell, or NIL."
  (in-wm (seat-focus (current-seat) (presented-cell))))

(defun await-interaction-with (window)
  "Wait until river has reported a pointer interaction with WINDOW (the
window_interaction event); fail the test if it never does."
  (is-eventually (member (window-proxy window) (observed-interactions))
                 "river reported no window_interaction for ~S" window))
