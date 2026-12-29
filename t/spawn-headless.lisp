(in-package #:orrery/tests)

;;;; SPAWN's claim against a real river (SL-052 design § Tests by layer, River
;;;; tests). Only river shows what these do: an activation that wlroots forwards
;;;; for a token orrery registered, river's pid for a client, and a held window
;;;; released with nothing but its own wake to ask for a manage sequence.

(def-suite* spawn-headless :in :integration)

;; The waits the tests state (STD-001): TOKEN-WAIT outlasts every step of a test
;; that activates, HOLD-WAIT is one a test sits out, and no claim or token ends
;; before either.
(defparameter *token-wait* 30)
(defparameter *hold-wait* 1)
(defparameter *claim-lifetime* 60)

(defmacro with-spawn-session ((display wait) &body body)
  "Run BODY in a session with DISPLAY bound, where a window waits for a token up
to WAIT seconds."
  `(with-saved-values (*activation-wait*)
     (setf *activation-wait* ,wait)
     (with-session (,display)
       (wait-for-seat)
       ,@body)))

;;; What the tests observe

(defun window-of-app (app-id)
  "The adopted window of app id APP-ID, or NIL, on the WM thread."
  (in-wm (find-if (lambda (window)
                    (and (window-of-app-p window app-id) (not (window-new-p window))))
                  (wm-windows *wm*))))

(defun planned-size (window)
  "The (width . height) the current cell's plan gives WINDOW, or NIL."
  (let ((rect (shown-rect window)))
    (and rect (cons (third rect) (fourth rect)))))

(defun completes-planned-size-p (client window)
  "True once CLIENT has completed a configure of the size the plan gives WINDOW."
  (let ((size (planned-size window)))
    (and size (equal size (activator-size client)))))

;;; The client fixture's own witness (EX-5)

(test the-activating-client-is-adopted-and-configured-again-once-placed
  "The fixture before it is relied on: its window maps under orrery, is adopted,
and completes a configure sent after it was placed."
  (with-session (display)
    (with-activating-client (client display)
      (is-eventually (window-of-app "activating-client") "the client was not adopted")
      (let ((window (window-of-app "activating-client")))
        (is-eventually (completes-planned-size-p client window) "no configure of its tile")
        (let ((alone (activator-size client)))
          ;; A neighbour shrinks its tile, so this configure follows placement.
          (spawn-windows 1)
          (is-eventually (and (completes-planned-size-p client window)
                              (not (equal alone (activator-size client))))
                         "no configure after placement"))
        (activator-roundtrip client)
        (is (null (activator-error client)))))))

;;; The event stream: the passive view, which asks river for nothing

(defun read-until (stream predicate)
  "The events STREAM sends up to and including the first PREDICATE accepts."
  (loop for event = (or (next-event stream :timeout 10)
                        (error "The event stream ended."))
        collect event
        until (funcall predicate event)))

(defun named-p (name)
  (lambda (event) (equal name (event-name event))))

(defun window-event-p (name app-id)
  "A predicate of events: a NAME event for a window of app id APP-ID."
  (lambda (event)
    (and (equal name (event-name event))
         (equal app-id (fact event "window" "app_id")))))

(defun await-window-event (stream name app-id)
  "The next NAME event STREAM sends for a window of app id APP-ID."
  (car (last (read-until stream (window-event-p name app-id)))))

(defun events-within (stream seconds)
  "The events STREAM sends until it is silent for SECONDS."
  (loop for event = (ignore-errors (next-event stream :timeout seconds))
        while event
        collect event))

(defun role (event)
  (fact event "window" "attributes" "role"))

(defun context-count (event)
  "How many contexts the window EVENT tells of is in."
  (length (fact event "window" "contexts")))

(defun socket-command (server name &rest arguments)
  "Run the command NAME with ARGUMENTS over SERVER's socket, and check that it
succeeded."
  (is (succeeded-p (exchange server (apply #'request-line name arguments)))
      "~A was refused" name))

;;; The token path (EX-2)

(defun token-command (file)
  "A shell command that leaves in FILE the activation token it was given, whole."
  (format nil "printf %s \"$XDG_ACTIVATION_TOKEN\" > '~A.part' && mv '~:*~A.part' '~A'"
          (uiop:native-namestring file) (uiop:native-namestring file)))

(defun spawned-token ()
  "Spawn, with attributes and a :match nothing passes, a command that opens no
window, and answer the token it was given."
  (let ((file (merge-pathnames "token" *session-directory*)))
    (spawn (token-command file)
           :attributes '(("role" . "activated"))
           :match (constantly nil)
           :lifetime *claim-lifetime*)
    (or (wait-for (lambda () (and (probe-file file) (uiop:read-file-string file))))
        (error "The spawned command left no token."))))

(defun held-and-hidden-p (window)
  "True when WINDOW is in no context and river was last told to hide it. Needs a
request observer."
  (and (null (in-wm (window-contexts *wm* window)))
       (let ((shown (remove (window-proxy window) (observed-requests)
                            :key #'second :test-not #'eq)))
         (eq 'rwm:river-window-v1-hide
             (first (find-if (lambda (entry)
                               (member (first entry) '(rwm:river-window-v1-show
                                                       rwm:river-window-v1-hide)))
                             shown :from-end t))))))

(test activation-places-a-held-window-in-the-spawns-context
  "Only river shows that wlroots forwards an activation for a token orrery
registered. The client is gated, so this shows the mechanism given an activation
after mapping, not that real clients send one then (ASM-007)."
  (with-spawn-session (display *token-wait*)
    (needing-global (display "river_activation_manager_v1")
      (with-control-socket (server)
        ;; The spawn's context is "alpha"; "beta", which has a window of its own
        ;; to keep the focus, is current when the activation arrives.
        (socket-command server "rename-context" "alpha")
        (spawn-windows 1)
        (socket-command server "switch-context" "beta")
        (spawn-windows 1)
        (socket-command server "switch-context" "alpha")
        (with-event-stream (stream server)
          (read-until stream (named-p "snapshot"))
          (let ((token (spawned-token)))
            (with-request-observer (rwm:river-window-v1)
              (with-activating-client (client display)
                (let ((opened (await-window-event stream "window_opened" "activating-client")))
                  (is (zerop (context-count opened)))
                  (is (null (role opened))))
                (let ((window (window-of-app "activating-client")))
                  (is-eventually (held-and-hidden-p window) "the window is not held")
                  (socket-command server "switch-context" "beta")
                  (read-until stream (named-p "focus"))
                  (is (held-and-hidden-p window))
                  (let ((focus (primary-seat-focus)))
                    (activator-activate client token)
                    (let ((placed (read-until stream (window-event-p "window_attached"
                                                                    "activating-client"))))
                      ;; A later event of the same stream: whatever a second
                      ;; placement or tag would have said comes before it.
                      (socket-command server "rename-context" "gamma")
                      (let ((events (append placed
                                            (read-until stream (named-p "context_renamed")))))
                        (flet ((all (name)
                                 (remove-if-not (window-event-p name "activating-client")
                                                events)))
                          (is (equal '("activated") (mapcar #'role (all "window_changed"))))
                          (is (equal '("alpha") (mapcar (lambda (event)
                                                          (fact event "context" "name"))
                                                        (all "window_attached"))))
                          (is (null (all "window_detached"))))
                        (is (notany (named-p "focus") events))
                        (is (notany (named-p "context_switched") events))))
                    (is (eq focus (primary-seat-focus))))
                  (is (equal "gamma" (in-wm (context-name (current-context *wm*)))))
                  (activator-roundtrip client)
                  (is (null (activator-error client)))
                  (is-true (wm-alive-p)))))))))))

;;; The pid path and the bounded hold (EX-3)

(defun claim-nothing ()
  "A claim with a token pending that no window passes and nothing sends."
  (spawn "true" :match (constantly nil) :lifetime *claim-lifetime*))

(defmacro with-held-stranger ((display stream) &body body)
  "Run BODY once STREAM has told that a client of DISPLAY, which never activates,
is held: opened in no context."
  (let ((client (gensym "CLIENT")))
    `(with-activating-client (,client ,display)
       (declare (ignorable ,client))
       (is (zerop (context-count
                   (await-window-event ,stream "window_opened" "activating-client"))))
       ,@body)))

(test spawned-foot-is-claimed-by-pid-and-a-stranger-is-released-by-its-wake
  "Only river shows the pid it reports for a client of the launched shell, and a
held window released when nothing else runs: no command, timer or animation, and
the stream asks river for nothing."
  (with-spawn-session (display *hold-wait*)
    (needing-global (display "river_activation_manager_v1")
      (with-control-socket (server)
        (with-event-stream (stream server)
          (read-until stream (named-p "snapshot"))
          ;; The shell waits for GO, so an unrelated window arrives first, while
          ;; the claim is pending; and it stays foot's parent, so only the walk up
          ;; /proc finds it.
          (let ((go (uiop:native-namestring (merge-pathnames "go" *session-directory*))))
            (spawn (format nil "while [ ! -e '~A' ]; do sleep 0.02; done; ~
                                foot --app-id=spawned sleep infinity; :" go)
                   :attributes '(("role" . "spawned"))
                   :app-id "spawned"
                   :lifetime *claim-lifetime*)
            (spawn "foot --app-id=bystander sleep infinity")
            (let ((bystander (await-window-event stream "window_opened" "bystander")))
              (is (null (role bystander)))
              (is (= 1 (context-count bystander))))
            (with-open-file (out go :direction :output))
            (let ((opened (await-window-event stream "window_opened" "spawned")))
              (is (equal "spawned" (role opened)))
              (is (= 1 (context-count opened)))))
          ;; A literal argv started in a directory, with no shell between.
          (spawn '("foot" "--app-id=argv" "sleep" "infinity")
                 :directory (unslashed *session-directory*)
                 :attributes '(("role" . "argv"))
                 :lifetime *claim-lifetime*)
          (let ((opened (await-window-event stream "window_opened" "argv")))
            (is (equal "argv" (role opened))))
          (claim-nothing)
          (let ((started (get-internal-real-time))
                (delays '()))
            ;; The delay until the wake shows a wake set too late. The
            ;; time a release takes cannot: the clock starts with the image, so a
            ;; deadline taken for a delay is only seconds long in a young one.
            (with-steps-before ((wake-at (wm deadline)
                                  (declare (ignore wm))
                                  (push (seconds-until deadline) delays)))
              (with-held-stranger (display stream)
                (let ((placed (await-window-event stream "window_attached" "activating-client")))
                  ;; The hold began after STARTED, so this cannot measure short.
                  (is (>= (- (get-internal-real-time) started)
                          (* *hold-wait* internal-time-units-per-second)))
                  (is (null (role placed)))
                  (is (= 1 (length delays)))
                  (is (<= (first delays) *hold-wait*)))))))))))

(test a-held-window-is-not-released-when-its-wake-asks-for-nothing
  "The negative control: the wake is set and falls due, but its manage
request is dropped. Only river shows that nothing else then releases the window."
  (with-spawn-session (display *hold-wait*)
    (needing-global (display "river_activation_manager_v1")
      (with-control-socket (server)
        (with-event-stream (stream server)
          (read-until stream (named-p "snapshot"))
          ;; The other test's neighbours, so that nothing they cause is missed.
          (dotimes (i 2)
            (spawn "foot --app-id=bystander sleep infinity")
            (await-window-event stream "window_opened" "bystander"))
          (claim-nothing)
          (let ((woke (sb-thread:make-semaphore))
                (suppressing t))
            ;; From here until SUPPRESSING is cleared the test sends no command,
            ;; so only the wake can be asking.
            (call-with-definitions
             (list (cons 'send-manage-request
                         (lambda (real wm)
                           (if suppressing
                               (progn (sb-thread:signal-semaphore woke) t)
                               (funcall real wm)))))
             (lambda ()
               (with-held-stranger (display stream)
                 (is-true (sb-thread:wait-on-semaphore woke :timeout 10) "no wake fired")
                 ;; The wake fired, so the deadline has passed. No event proves
                 ;; that no release follows; a release would come from a sequence
                 ;; river runs unasked, at once or not at all (STD-004).
                 (is (notany (window-event-p "window_attached" "activating-client")
                             (events-within stream 0.3)))
                 (setf suppressing nil)
                 (in-wm)
                 (is (= 1 (context-count
                           (await-window-event stream "window_attached"
                                               "activating-client"))))))
             :wrapping t)))))))
