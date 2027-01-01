;;;; Layer shell (IMP-039): binding the global when river offers it, one
;;;; layer-shell seat per live seat, and focus a layer surface can hold. No
;;;; compositor: requests are recorded, events are called as river would.

(in-package #:orrery/tests)

(def-suite* layer-shell :in :unit)

(defparameter *layer-requests*
  (append '((:get-layer-seat . layer-shell:river-layer-shell-v1-get-seat)
            (:destroy-layer-seat . layer-shell:river-layer-shell-seat-v1-destroy))
          (mapcar (lambda (keyword) (assoc keyword *manage-requests*))
                  '(:destroy-seat)))
  "The river requests the layer-shell steps and a reap send, by the keyword
REQUESTS-SENT records them under.")

(defun layer-seats-sent (wm)
  "The requests one RECONCILE-LAYER-SEATS of WM sends, oldest first."
  (requests-sent *layer-requests* (lambda () (reconcile-layer-seats wm))))

(defmacro with-layer-seat ((seat layer wm) &body body)
  "Run BODY with SEAT, a seat focused on window :W1, holding LAYER, a fresh
layer-shell seat, in WM, a WM of that seat alone whose focus is already sent."
  `(let* ((,seat (make-seat :seat))
          (,layer (fresh-layer-seat))
          (,wm (make-test-wm :seats (list ,seat))))
     (setf (seat-layer-seat ,seat) ,layer)
     (setf (seat-focus ,seat (presented-cell ,wm)) (make-window :w1 :n1))
     (focus-sent ,wm)
     ,@body))

;;; Binding the global

(test absent-optional-global-binds-nothing
  (let ((registry (make-instance 'orrery.session::registry)))
    (is (null (orrery.session::bind-global registry "river_layer_shell_v1"
                                           'layer-shell:river-layer-shell-v1
                                           :if-absent nil)))
    (signals error (orrery.session::bind-global registry "river_layer_shell_v1"
                                                'layer-shell:river-layer-shell-v1))
    ;; A misspelt IF-ABSENT must not pass for one of the two words it may be.
    (signals error (orrery.session::bind-global registry "river_layer_shell_v1"
                                                'layer-shell:river-layer-shell-v1
                                                :if-absent :eror))))

;;; Focus: sent when it changes, so a layer surface river focused keeps the
;;; keyboard until orrery's focus changes or river reports focus_none.

(test focus-is-sent-only-when-it-changes
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (is (null (focus-sent wm)) "a seat with no focus sends nothing")
    (setf (seat-focus seat (presented-cell wm)) (make-window :w1 :n1))
    (is (equal '((:focus :seat :w1)) (focus-sent wm)))
    (is (null (focus-sent wm)) "the same focus was sent again")
    (setf (seat-focus seat (presented-cell wm)) (make-window :w2 :n2))
    (is (equal '((:focus :seat :w2)) (focus-sent wm)))))

(test a-focus-window-that-failed-is-sent-again
  ;; focus_window is idempotent, so a failed send is tried again (RV-027 F-2).
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (setf (seat-focus seat (presented-cell wm)) (make-window :w1 :n1))
    (requests-sent *focus-requests* (lambda () (send-focus wm)) :signals '(:focus))
    (is (equal '((:focus :seat :w1)) (focus-sent wm))
        "the focus whose send failed was not sent again")))

(test a-seat-without-focus-sends-one-clear-after-its-sent-focus-was-forgotten
  (loop for (description event) in
        (list (list "forget-sent-focus" nil)
              (list "focus_none" #'layer-shell:river-layer-shell-seat-v1-focus-none))
        do (with-layer-seat (seat layer wm)
             (orrery.wm::settle-keyboards wm) ; the window has the keyboard
             (if event (send-river-event wm event layer) (forget-sent-focus seat))
             (forget-occurrences wm (constantly t))
             (is (equal '((:clear-focus :seat)) (focus-sent wm))
                 "~A: the window kept the keyboard" description)
             (is (null (focus-sent wm)) "~A: the clear was sent again" description)
             (setf (seat-focus seat (presented-cell wm)) (make-window :w2 :n2))
             (is (equal '((:focus :seat :w2)) (focus-sent wm))
                 "~A: the new focus was not sent" description))))

(test nothing-is-cleared-when-no-window-has-the-keyboard
  ;; holds today, and must go on holding: a clear_focus would take the keyboard
  ;; from a launcher that has it
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (session-event-work wm #'rwm:river-window-manager-v1-session-unlocked)
    (is (null (focus-sent wm)) "the unlock cleared a keyboard no window had")
    (setf (seat-focus seat (presented-cell wm)) (make-window :w1 :n1))
    (is (equal '((:focus :seat :w1)) (focus-sent wm)))))

(test the-window-with-the-keyboard-after-a-sequence-is-rivers
  ;; W had the keyboard and the request was REQUESTED; river's manageFinish,
  ;; case by case
  (loop for (layer-focus locked-p requested expected-window expected-held) in
        '((nil            nil :f    :f   :none)
          (nil            nil nil   nil  :none)
          (nil            nil :none :w   :none)
          (nil            t   :f    :w   :f)
          (nil            t   nil   :w   nil)
          (nil            t   :none :w   :none)
          (:non-exclusive nil :f    :f   :none)
          (:non-exclusive nil nil   nil  :none)
          (:non-exclusive nil :none nil  :none)
          (:non-exclusive t   :f    :w   :f)
          (:non-exclusive t   nil   :w   nil)
          (:non-exclusive t   :none :w   :none)
          (:exclusive     nil :f    nil  :none)
          (:exclusive     nil nil   nil  :none)
          (:exclusive     nil :none nil  :none)
          (:exclusive     t   :f    :w   :f)
          (:exclusive     t   nil   :w   nil)
          (:exclusive     t   :none :w   :none))
        do (multiple-value-bind (keyboard held)
               (orrery.wm::keyboard-window-after :w requested layer-focus locked-p)
             (is (eq expected-window keyboard)
                 "layer ~S, locked ~S, requested ~S: window ~S, not ~S"
                 layer-focus locked-p requested keyboard expected-window)
             (is (eq expected-held held)
                 "layer ~S, locked ~S, requested ~S: held ~S, not ~S"
                 layer-focus locked-p requested held expected-held))))

(test layer-focus-is-kept-until-focus-none
  (with-layer-seat (seat layer wm)
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-non-exclusive layer))
    (is (null (focus-sent wm)) "orrery took the keyboard from the layer surface")
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-exclusive layer))
    (is (null (focus-sent wm)) "orrery took the keyboard from the layer surface")
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-none layer))
    (is (equal '((:focus :seat :w1)) (focus-sent wm))
        "orrery's window did not get the keyboard back")))

(test an-unlock-sends-the-unchanged-focus-again
  ;; river's unlock clears every seat's keyboard focus (ISS-039)
  (with-layer-seat (seat layer wm)
    (session-event-work wm #'rwm:river-window-manager-v1-session-locked)
    (is (null (focus-sent wm)) "the lock sent the unchanged focus again")
    (session-event-work wm #'rwm:river-window-manager-v1-session-unlocked)
    (is (equal '((:focus :seat :w1)) (focus-sent wm))
        "the unlock left the window without the keyboard")))

(test changed-focus-takes-the-keyboard-from-a-layer-surface
  (with-layer-seat (seat layer wm)
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-non-exclusive layer))
    (setf (seat-focus seat (presented-cell wm)) (make-window :w2 :n2))
    (is (equal '((:focus :seat :w2)) (focus-sent wm)))))

(test focus-none-for-no-seat-changes-nothing
  (with-layer-seat (seat layer wm)
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-seat-v1-focus-none (fresh-layer-seat)))
    (is (null (focus-sent wm)))))

(test a-layer-focus-event-sets-the-seat-layer-focus
  (with-layer-seat (seat layer wm)
    (is (null (seat-layer-focus seat))
        "the seat's layer focus is set before any event")
    (flet ((is-left-by (description event expected)
             (send-river-event wm event layer)
             (is (eq expected (seat-layer-focus seat))
                 "~A left the layer focus ~S, not ~S"
                 description (seat-layer-focus seat) expected)))
      (let ((exclusive #'layer-shell:river-layer-shell-seat-v1-focus-exclusive)
            (non-exclusive #'layer-shell:river-layer-shell-seat-v1-focus-non-exclusive)
            (none #'layer-shell:river-layer-shell-seat-v1-focus-none))
        (is-left-by "focus_exclusive" exclusive :exclusive)
        (is-left-by "focus_none after focus_exclusive" none nil)
        (is-left-by "focus_non_exclusive" non-exclusive :non-exclusive)
        (is-left-by "focus_exclusive after focus_non_exclusive" exclusive :exclusive)
        (is-left-by "focus_non_exclusive after focus_exclusive" non-exclusive :non-exclusive)
        (is-left-by "focus_none after focus_non_exclusive" none nil)))))

(test a-sent-focus-does-not-change-the-layer-state
  (loop for (description event kind) in
        (list (list "exclusive"
                    #'layer-shell:river-layer-shell-seat-v1-focus-exclusive :exclusive)
              (list "non-exclusive"
                    #'layer-shell:river-layer-shell-seat-v1-focus-non-exclusive :non-exclusive))
        do (with-layer-seat (seat layer wm)
             (send-river-event wm event layer)
             (is (eq kind (seat-layer-focus seat))
                 "~A: the event left the layer focus ~S" description (seat-layer-focus seat))
             (setf (seat-focus seat (presented-cell wm)) (make-window :w2 :n2))
             (let ((sent (focus-sent wm)))
               (is (equal '((:focus :seat :w2)) sent)
                   "~A: a changed focus sent ~S" description sent))
             (is (eq kind (seat-layer-focus seat))
                 "~A: sending a focus changed the layer focus to ~S"
                 description (seat-layer-focus seat))
             (forget-occurrences wm (constantly t))
             (let ((sent (focus-sent wm)))
               (is (equal '((:clear-focus :seat)) sent)
                   "~A: a cleared focus sent ~S" description sent))
             (is (eq kind (seat-layer-focus seat))
                 "~A: sending clear_focus changed the layer focus to ~S"
                 description (seat-layer-focus seat)))))

(test a-layer-event-for-an-unheld-proxy-leaves-the-slot
  (loop for (description event initial) in
        (list (list "focus_exclusive"
                    #'layer-shell:river-layer-shell-seat-v1-focus-exclusive nil)
              (list "focus_non_exclusive"
                    #'layer-shell:river-layer-shell-seat-v1-focus-non-exclusive :exclusive)
              (list "focus_none"
                    #'layer-shell:river-layer-shell-seat-v1-focus-none :exclusive))
        do (with-layer-seat (seat layer wm)
             (is (eq layer (seat-layer-seat seat))
                 "fixture: the seat does not hold LAYER")
             (setf (seat-layer-focus seat) initial)
             (send-river-event wm event (fresh-layer-seat))
             (is (eq initial (seat-layer-focus seat))
                 "~A: an unheld proxy changed the layer focus from ~S to ~S"
                 description initial (seat-layer-focus seat)))))

;;; The layer-shell seat: one per live seat, while the global is bound

(test one-layer-seat-per-live-seat
  (let* ((live (make-seat :seat-live))
         (gone (make-seat :seat-gone))
         (wm (make-test-wm :seats (list live gone) :layer-shell :layer-shell)))
    (mark-seat-removed gone)
    (let ((sent (layer-seats-sent wm)))
      (is (equal (list (list :get-layer-seat :layer-shell (seat-layer-seat live) :seat-live))
                 sent)))
    (is (typep (seat-layer-seat live) 'layer-shell:river-layer-shell-seat-v1))
    (is (null (seat-layer-seat gone)) "a removed seat got a layer-shell seat")
    (is (null (layer-seats-sent wm)) "a seat got a second layer-shell seat")))

(test no-layer-seat-without-the-global
  (let* ((seat (make-seat :seat))
         (wm (make-test-wm :seats (list seat))))
    (is (null (layer-seats-sent wm)))
    (is (null (seat-layer-seat seat)))))

(test reap-destroys-layer-seat-before-seat
  (let* ((gone (make-seat :seat-gone))
         (layer (fresh-layer-seat))
         (wm (make-test-wm :seats (list gone))))
    (setf (seat-layer-seat gone) layer)
    (mark-seat-removed gone)
    (is (equal (list (list :destroy-layer-seat layer) (list :destroy-seat :seat-gone))
               (requests-sent *layer-requests* (lambda () (reap-removed-seats wm)))))
    (is (null (seat-layer-seat gone)))))

;;; The layer-shell output: one per output while the global is bound. Its
;;; non-exclusive area is where windows are laid out (REQ-019, IMP-031).

(defun layer-outputs-sent (wm &key signals)
  "The requests one RECONCILE-LAYER-OUTPUTS of WM sends, oldest first, those
SIGNALS names failing (REQUESTS-SENT)."
  (requests-sent *layer-output-requests* (lambda () (reconcile-layer-outputs wm))
                 :signals signals))

(test one-layer-output-per-output-and-the-focused-monitors-is-default
  (let* ((wm (make-test-wm :layer-shell :layer-shell))
         (unsized (proxied-output 0 0))
         (sized (proxied-output 1000 800 :monitor (focused-monitor wm))))
    (setf (wm-outputs wm) (list unsized sized))
    (let ((sent (layer-outputs-sent wm)))
      (is (equal (list (list :get-layer-output :layer-shell
                             (output-layer-output unsized) (output-proxy unsized))
                       (list :get-layer-output :layer-shell
                             (output-layer-output sized) (output-proxy sized))
                       (list :set-default (output-layer-output sized)))
                 sent)))
    (is (typep (output-layer-output sized) 'layer-shell:river-layer-shell-output-v1))
    (is (null (layer-outputs-sent wm)) "a request was sent again")))

(test failed-get-layer-output-not-resent
  (let ((wm (make-test-wm :layer-shell :layer-shell)))
    (setf (wm-outputs wm) (list (proxied-output 1000 800 :monitor (focused-monitor wm))))
    (is (equal '(:get-layer-output :error)
               (kinds (layer-outputs-sent wm :signals '(:get-layer-output)))))
    (is (equal '(:set-default) (kinds (layer-outputs-sent wm))))))

(test no-layer-output-without-the-global
  (let ((wm (make-test-wm :area '(0 0 1000 800))))
    (is (null (layer-outputs-sent wm)))
    (is (null (output-layer-output (first (wm-outputs wm)))))))

(test default-follows-the-focused-monitor
  (let* ((wm (two-monitor-wm :layer-shell :layer-shell :workspace-manager :workspace-manager))
         (dp-1 (monitor-output (monitor-on wm "DP-1")))
         (dp-2 (monitor-output (monitor-on wm "DP-2"))))
    (flet ((default (output)
             (list :set-default (output-layer-output output)))
           (is-sent (&rest requests)
             (is (equal requests (layer-outputs-sent wm)))))
      (let ((sent (layer-outputs-sent wm)))
        (is (equal (append (loop for output in (list dp-1 dp-2)
                                 collect (list :get-layer-output :layer-shell
                                               (output-layer-output output)
                                               (output-proxy output)))
                           (list (default dp-1)))
                   sent)))
      (use-other-display wm)
      (is-sent (default dp-2))
      (is-sent)
      (is (equal (list (output-proxy dp-1) (output-proxy dp-2))
                 (mapcar #'third (calls-named :output-add (workspaces-sent wm))))
          "the workspace group holds both")
      (output-removal-sent wm dp-2)
      (is (null (orrery.wm::wm-default-layer-output wm)) "names an output that has gone")
      (settle-displays wm)
      (is-sent (default dp-1)))))

(test windows-are-laid-out-in-the-non-exclusive-area
  (let* ((wm (make-test-wm :area '(0 0 1000 800) :layer-shell :layer-shell))
         (output (first (wm-outputs wm))))
    (layer-outputs-sent wm)
    (is (equalp (rect 0 0 1000 800) (monitor-area (focused-monitor wm))) "no area sent: the whole output")
    (let ((*wm* wm))
      (layer-shell:river-layer-shell-output-v1-non-exclusive-area
       (output-layer-output output) 0 30 1000 770))
    (is (equalp (rect 0 30 1000 770) (monitor-area (focused-monitor wm))))))

(test removed-output-destroys-its-layer-output-first
  (let* ((output (proxied-output 1000 800))
         (wm (make-test-wm :layer-shell :layer-shell)))
    (setf (wm-outputs wm) (list output))
    (layer-outputs-sent wm)
    (let ((layer (output-layer-output output)))
      (is (equal (list (list :destroy-layer-output layer)
                       (list :destroy-output (output-proxy output)))
                 (output-removal-sent wm output))))
    (is (null (wm-outputs wm)))))

(test ready-only-when-managing-with-layer-shell
  "SL-049 PHASE-05: river's answer to the first sync means ready only for a WM
river has not finished with, that is not stopping, and that holds the layer shell."
  (dolist (finished-p '(nil t))
    (dolist (stopping '(nil :requested :leaving :stopped))
      (dolist (layer-shell '(nil :layer-shell))
        (let ((wm (make-test-wm :layer-shell layer-shell)))
          (setf (wm-finished-p wm) finished-p
                (wm-stopping wm) stopping)
          (is (eq (and (not finished-p) (not stopping) layer-shell t)
                  (orrery.river::ready-p wm))
              "finished ~S stopping ~S layer shell ~S" finished-p stopping layer-shell))))))
