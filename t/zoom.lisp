;;;; What river is told of a zoom, and the plan arrange stores (SL-013 PHASE-03),
;;;; and the client requests that ask for one (PHASE-04).
;;;;
;;;; The PHASE-03 suite sets the window's request flag directly, on adopted
;;;; windows with keyword proxies; the laid-out output's proxy is :OUT. The
;;;; PHASE-04 suite delivers river's events through the handlers, so its windows
;;;; and outputs have proxies of the protocol's classes (PROXIED-WINDOW).

(in-package #:orrery/tests)

(def-suite* zoom-client-state :in :unit)

(defun zoom-wm (home-windows &rest other-contexts)
  "A WM as CONTEXTS-WM builds it, with one laid-out output whose proxy is :OUT."
  (wm-with-output (apply #'contexts-wm home-windows other-contexts) :out))

(defun fullscreen-start (window output)
  "The calls that tell WINDOW's client it is fullscreen on OUTPUT."
  (let ((proxy (window-proxy window)))
    `((:inform-fullscreen ,proxy) (:fullscreen ,proxy ,output))))

(defun told-fullscreen (wm &optional (output (first (wm-outputs wm))))
  "The informed zoom of a window of WM whose client was told it is fullscreen on OUTPUT,
by default WM's first."
  (cons :fullscreen output))

(defun fullscreen-end (window)
  "The calls that end WINDOW's fullscreen zoom."
  (let ((proxy (window-proxy window)))
    `((:inform-not-fullscreen ,proxy) (:exit-fullscreen ,proxy))))

;;; Starting a zoom

(test arrange-tells-a-fullscreen-client-so-and-makes-river-draw-it-on-the-output
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (is (equal (fullscreen-start a :out)
                 (zoom-calls (arranged wm)))))))

(test arrange-tells-a-maximising-client-so
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-maximize-requested-p a) t)
      (is (equal '((:inform-maximized :a)) (zoom-calls (arranged wm)))))))

(test arrange-stores-the-shown-plan
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (b (adopted-window :b :b-node))
           (wm (zoom-wm (list a b))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (is (eq :fullscreen (plan-zoom-of (on-screen-plan wm) a)))
      (is-true (placement-visible-p (plan-placement (on-screen-plan wm) a)))
      (is-false (placement-visible-p (plan-placement (on-screen-plan wm) b))))))

(test arrange-without-a-zoom-stores-the-rule-plan-and-sends-no-zoom-operation
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (is (null (zoom-calls (arranged wm))))
      (is (null (plan-zooms (on-screen-plan wm)))))))

(test a-request-for-a-window-that-is-not-active-is-not-shown-until-it-is
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (b (adopted-window :b :b-node))
           (wm (zoom-wm (list a b))))
      (setf (window-fullscreen-requested-p b) t)
      (is (null (zoom-calls (arranged wm))))
      (is (null (window-informed-zoom b)))
      (setf (seat-focus (first (wm-seats wm)) (presented-cell wm)) b)
      (is (equal '((:inform-fullscreen :b) (:fullscreen :b :out))
                 (zoom-calls (arranged wm)))))))

;;; Informing once

(test arrange-records-the-zoom-it-told-each-window
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (b (adopted-window :b :b-node))
           (wm (zoom-wm (list a b))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (is (equal (told-fullscreen wm) (window-informed-zoom a)))
      (is (null (window-informed-zoom b))))))

(test a-second-arrange-with-nothing-changed-sends-no-zoom-operation
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (is (null (zoom-calls (arranged wm))))
      (is (equal (told-fullscreen wm) (window-informed-zoom a))))))

(test a-zoom-river-was-not-sent-is-not-recorded-and-is-sent-again
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (requests-sent *render-requests* (lambda () (arrange wm))
                     :signals '(:fullscreen))
      (is (null (window-informed-zoom a)))
      (is (equal (fullscreen-start a :out)
                 (zoom-calls (arranged wm)))))))

(test render-sends-no-zoom-operation
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      ;; Forget what arrange told A: a second sender would now tell it again.
      (setf (window-informed-zoom a) nil)
      (is (null (zoom-calls (rendered wm)))))))

;;; Ending and changing a zoom

(test arrange-ends-a-fullscreen-zoom-the-client-no-longer-asks-for
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (setf (window-fullscreen-requested-p a) nil)
      (let ((requests (arranged wm)))
        (is (equal (fullscreen-end a)
                   (zoom-calls requests)))
        ;; exit_fullscreen wants the tiled size in the same manage sequence.
        (is (member '(:propose-dimensions :a 50 50) requests :test #'equal)))
      (is (null (window-informed-zoom a)))
      (is (null (plan-zooms (on-screen-plan wm)))))))

(test arrange-ends-a-maximised-zoom-the-client-no-longer-asks-for
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-maximize-requested-p a) t)
      (arranged wm)
      (setf (window-maximize-requested-p a) nil)
      (is (equal '((:inform-unmaximized :a)) (zoom-calls (arranged wm))))
      (is (null (window-informed-zoom a))))))

(test arrange-ends-a-maximised-zoom-before-it-starts-a-fullscreen-one
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-maximize-requested-p a) t)
      (arranged wm)
      (setf (window-fullscreen-requested-p a) t)
      (is (equal `((:inform-unmaximized :a) ,@(fullscreen-start a :out))
                 (zoom-calls (arranged wm))))
      (is (equal (told-fullscreen wm) (window-informed-zoom a))))))

;;; Context switches (DEC-152)

(test a-window-that-leaves-the-shown-plan-is-sent-nothing-and-keeps-its-informed-zoom
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (c (adopted-window :c :c-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)) (list :windows (list c)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (switch-to-context wm (find-context wm 2))
      (is (null (zoom-calls (arranged wm))))
      (is (equal (told-fullscreen wm) (window-informed-zoom a))))))

(test switching-away-and-back-informs-the-client-nothing
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (c (adopted-window :c :c-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)) (list :windows (list c)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (switch-to-context wm (find-context wm 2))
      (arranged wm)
      (switch-to-context wm (find-context wm 1))
      (is (null (zoom-calls (arranged wm))))
      (is (eq :fullscreen (plan-zoom-of (on-screen-plan wm) a))))))

(test a-zoom-that-ended-while-its-window-was-hidden-ends-when-a-plan-holds-it-again
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (c (adopted-window :c :c-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)) (list :windows (list c)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (switch-to-context wm (find-context wm 2))
      (setf (window-fullscreen-requested-p a) nil)
      (arranged wm)
      (switch-to-context wm (find-context wm 1))
      (is (equal (fullscreen-end a)
                 (zoom-calls (arranged wm))))
      (is (null (window-informed-zoom a))))))

;;; The fullscreen rect

(test a-fullscreen-window-is-shown-over-the-whole-output-not-the-area-panels-leave
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (output-non-exclusive-area (first (wm-outputs wm))) (rect 0 10 100 40))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (is (equalp (rect 0 0 100 50)
                  (placement-rect (plan-placement (on-screen-plan wm) a)))))))

(test a-restored-fullscreen-reads-its-proxy-its-rect-and-the-free-area-from-the-one-output
  (with-zero-style
    (multiple-value-bind (wm windows)
        (restored-wm (saved-state-named
                      (list (context-literal :id "cxa"
                                             :tree (container-literal "ka2" '("a"))))
                      '(("a" :fullscreen-requested t)) :focus '(("cxa" . "a")))
                     '("a"))
      (destructuring-bind (a) windows
        (wm-with-output wm :out 0 0)
        (is (null (zoom-calls (arranged wm))) "no output is sized: no proxy to name")
        (is (null (monitor-rect (focused-monitor wm) wm)) "nor a whole rect")
        (is (null (monitor-area (focused-monitor wm) wm)) "nor a free area")
        (let ((output (first (wm-outputs wm))))
          (setf (output-width output) 100
                (output-height output) 50
                (output-non-exclusive-area output) (rect 0 10 100 40)))
        (is (equal (fullscreen-start a :out) (zoom-calls (arranged wm))) "the proxy")
        (is (equalp (rect 0 0 100 50)
                   (placement-rect (plan-placement (on-screen-plan wm) a)))
            "the whole rect, not the area a panel leaves")
        (is (equalp (rect 0 10 100 40) (monitor-area (focused-monitor wm) wm))
            "the free area")))))

;;; Client requests (SL-013 PHASE-04). A test that involves maximise binds
;;; *client-maximize* itself, with LET: river's handlers run on the test's
;;; thread here.

(def-suite* zoom-client-requests :in :unit)

(defun ask-fullscreen (wm window)
  "Deliver WINDOW's fullscreen request, with no output preference, to WM."
  (deliver-window-event wm #'rwm:river-window-v1-fullscreen-requested window nil))

(defun ask-exit-fullscreen (wm window)
  "Deliver WINDOW's request to leave fullscreen to WM."
  (deliver-window-event wm #'rwm:river-window-v1-exit-fullscreen-requested window))

(defun ask-maximize (wm window)
  "Deliver WINDOW's maximise request to WM."
  (deliver-window-event wm #'rwm:river-window-v1-maximize-requested window))

(defun ask-unmaximize (wm window)
  "Deliver WINDOW's unmaximise request to WM."
  (deliver-window-event wm #'rwm:river-window-v1-unmaximize-requested window))

;;; What a request sets and clears

(test a-fullscreen-request-clears-fullscreen-marks-in-every-cell-and-keeps-maximise-marks
  (let* ((a (proxied-window :a-node))
         (wm (contexts-wm (list a (proxied-window :b-node))
                          (list :windows (list a (proxied-window :c-node))))))
    (mark-in-every-cell wm a :fullscreen :off)
    (mark-in-every-cell wm a :maximized :on)
    (ask-fullscreen wm a)
    (is-true (window-fullscreen-requested-p a))
    (is (equal '(nil nil) (marks-in-cells wm a :fullscreen)))
    (is (equal '(:on :on) (marks-in-cells wm a :maximized)))))

(test an-exit-fullscreen-request-clears-the-flag-and-the-fullscreen-marks
  (let* ((a (proxied-window :a-node))
         (wm (contexts-wm (list a (proxied-window :b-node))
                          (list :windows (list a (proxied-window :c-node))))))
    (ask-fullscreen wm a)
    (mark-in-every-cell wm a :fullscreen :on)
    (mark-in-every-cell wm a :maximized :on)
    (ask-exit-fullscreen wm a)
    (is-false (window-fullscreen-requested-p a))
    (is (equal '(nil nil) (marks-in-cells wm a :fullscreen)))
    (is (equal '(:on :on) (marks-in-cells wm a :maximized)))))

(test a-maximise-request-clears-maximise-marks-in-every-cell-and-keeps-fullscreen-marks
  (let* ((a (proxied-window :a-node))
         (wm (contexts-wm (list a (proxied-window :b-node))
                          (list :windows (list a (proxied-window :c-node))))))
    (mark-in-every-cell wm a :maximized :off)
    (mark-in-every-cell wm a :fullscreen :on)
    (let ((*client-maximize* t))
      (ask-maximize wm a))
    (is-true (window-maximize-requested-p a))
    (is (equal '(nil nil) (marks-in-cells wm a :maximized)))
    (is (equal '(:on :on) (marks-in-cells wm a :fullscreen)))))

(test an-unmaximise-request-clears-the-flag-and-the-maximise-marks
  (let* ((a (proxied-window :a-node))
         (wm (contexts-wm (list a (proxied-window :b-node))
                          (list :windows (list a (proxied-window :c-node))))))
    (setf (window-maximize-requested-p a) t)
    (mark-in-every-cell wm a :maximized :on)
    (mark-in-every-cell wm a :fullscreen :on)
    (let ((*client-maximize* t))
      (ask-unmaximize wm a))
    (is-false (window-maximize-requested-p a))
    (is (equal '(nil nil) (marks-in-cells wm a :maximized)))
    (is (equal '(:on :on) (marks-in-cells wm a :fullscreen)))))

(test maximise-requests-are-dropped-unless-the-policy-honours-them
  (let* ((a (proxied-window :a-node))
         (wm (contexts-wm (list a (proxied-window :b-node)))))
    (mark-in-every-cell wm a :maximized :on)
    (let ((*client-maximize* nil))
      (ask-maximize wm a)
      (is-false (window-maximize-requested-p a))
      (is (equal '(:on) (marks-in-cells wm a :maximized)))
      (setf (window-maximize-requested-p a) t)
      (ask-unmaximize wm a)
      (is-true (window-maximize-requested-p a))
      (is (equal '(:on) (marks-in-cells wm a :maximized))))))

(test client-requests-send-nothing-and-request-no-manage-sequence
  (let* ((a (proxied-window :a-node))
         (wm (contexts-wm (list a (proxied-window :b-node)))))
    (let ((*client-maximize* t))
      (dolist (ask (list #'ask-fullscreen #'ask-exit-fullscreen
                         #'ask-maximize #'ask-unmaximize))
        (is (null (requests-sent *manage-requests* (lambda () (funcall ask wm a)))))))))

;;; Stored until shown

(test a-fullscreen-request-for-a-window-that-is-not-active-is-stored-and-shown-when-it-is
  (with-zero-style
    (let* ((a (proxied-window :a-node))
           (b (proxied-window :b-node))
           (wm (zoom-wm (list a b))))
      (ask-fullscreen wm b)
      (is-true (window-fullscreen-requested-p b))
      (is (null (zoom-calls (arranged wm))))
      (setf (seat-focus (first (wm-seats wm)) (presented-cell wm)) b)
      (is (equal (fullscreen-start b :out) (zoom-calls (arranged wm)))))))

(test a-fullscreen-request-before-adoption-is-shown-by-the-first-plan-that-holds-the-window
  (with-zero-style
    (let* ((wm (zoom-wm nil))
           (window (announce-through-river wm (make-instance 'rwm:river-window-v1))))
      (ask-fullscreen wm window)
      (requests-sent *adoption-requests* (lambda () (orrery.wm::adopt-new-windows wm)))
      (is (equal (fullscreen-start window :out) (zoom-calls (arranged wm))))
      (is (eq :fullscreen (plan-zoom-of (on-screen-plan wm) window))))))

(test a-browser-the-user-maximised-shows-maximised-fullscreen-then-maximised
  (with-zero-style
    (let* ((a (proxied-window :a-node))
           (wm (zoom-wm (list a (proxied-window :b-node))))
           (proxy (window-proxy a)))
      (mark-in-every-cell wm a :maximized :on)
      (is (equal `((:inform-maximized ,proxy)) (zoom-calls (arranged wm))))
      (is (eq :maximized (plan-zoom-of (on-screen-plan wm) a)))
      (ask-fullscreen wm a)
      (is (equal `((:inform-unmaximized ,proxy) ,@(fullscreen-start a :out))
                 (zoom-calls (arranged wm))))
      (is (eq :fullscreen (plan-zoom-of (on-screen-plan wm) a)))
      (ask-exit-fullscreen wm a)
      (is (equal `(,@(fullscreen-end a) (:inform-maximized ,proxy))
                 (zoom-calls (arranged wm))))
      (is (eq :maximized (plan-zoom-of (on-screen-plan wm) a))))))

;;; Output removal (DEC-157)

(defparameter *removal-requests* (append *manage-requests* *layer-output-requests*)
  "What an output's removal could send: the layer-shell output's requests, and
any a manage sequence sends, a zoom's and manage_dirty included.")

(defun removal-sends-beyond-the-output (wm output)
  "The requests WM sends when river reports OUTPUT removed, other than those that
destroy the output and its layer-shell output."
  (remove-if (lambda (call) (assoc (first call) *layer-output-requests*))
             (output-removal-sent wm output *removal-requests*)))

;; Both displays of TWO-MONITOR-WM are laid out, each showing its own fullscreen.

(defun output-on (wm connector)
  "The output WM's monitor on CONNECTOR is connected by."
  (monitor-output (monitor-on wm connector)))

(defun rect-on (wm window connector)
  "The rect the plan of WM's current cell on CONNECTOR gives WINDOW."
  (placement-rect (plan-placement (cell-plan (cell-of wm (current-context wm) connector))
                                  window)))

(defun calls-about (window calls)
  "The CALLS that name WINDOW."
  (remove-if-not (lambda (call) (eq (window-proxy window) (second call))) calls))

(defun fullscreen-on-two-displays (&key shared contexts)
  "A WM on two connected displays (TWO-MONITOR-WM, CONTEXTS as its further ones) whose
current context tiles A on DP-1, which has the focus, and B on DP-2; with SHARED, B is A,
which both displays' cells then hold. Each asks to be fullscreen, and one arrange tells it
so. Values: the WM, A, B and the zoom calls of that arrange."
  (let* ((a (proxied-window :a-node))
         (b (if shared a (proxied-window :b-node)))
         (wm (two-monitor-wm :tree (list 'share-h nil a) :focus (list a) :contexts contexts)))
    (apply #'register-windows wm (if shared (list a) (list a b)))
    (tile-last (cell-of wm (current-context wm) "DP-2") b)
    (setf (window-fullscreen-requested-p a) t
          (window-fullscreen-requested-p b) t)
    (values wm a b (zoom-calls (arranged wm)))))

(defun remove-output (wm connector)
  "River removes the output of the display on CONNECTOR; return what WM sends beyond the
requests that destroy it."
  (removal-sends-beyond-the-output wm (output-on wm connector)))

(defun disconnect (wm connector)
  ;; Settling does this from PHASE-12; until then removing an output leaves its monitor.
  (setf (monitor-output (monitor-on wm connector)) nil))

(test each-display-shows-its-own-fullscreen-on-its-own-output
  (with-zero-style
    (multiple-value-bind (wm a b calls) (fullscreen-on-two-displays)
      (is (= 4 (length calls)))
      (loop for (window connector rect)
              in (list (list a "DP-1" (rect 0 0 100 100)) (list b "DP-2" (rect 100 0 200 100)))
            for output = (output-on wm connector)
            do (is (equal (fullscreen-start window (output-proxy output))
                          (calls-about window calls)))
               (is (equal (told-fullscreen wm output) (window-informed-zoom window)))
               (is (equalp rect (rect-on wm window connector)))))))

(test a-fullscreen-window-that-another-display-now-shows-is-told-the-new-output-alone
  (with-zero-style
    (multiple-value-bind (wm a) (fullscreen-on-two-displays :shared t)
      (setf (wm-monitors wm) (reverse (wm-monitors wm)))
      (is (equal `((:fullscreen ,(window-proxy a) ,(output-proxy (output-on wm "DP-2"))))
                 (zoom-calls (arranged wm))))
      (is (equal (told-fullscreen wm (output-on wm "DP-2")) (window-informed-zoom a))))))

(test a-fullscreen-window-shown-again-is-told-an-output-only-if-it-is-another
  (with-zero-style
    (loop for moved in '(nil t)
          do (multiple-value-bind (wm a)
                 (fullscreen-on-two-displays :shared t :contexts '((:name "other")))
               (let ((home (current-context wm)))
                 (switch-to-context wm (find-context wm 2))
                 (arranged wm)
                 (when moved
                   (setf (wm-monitors wm) (reverse (wm-monitors wm))))
                 (switch-to-context wm home)
                 (is (equal (and moved
                                 `((:fullscreen ,(window-proxy a)
                                                ,(output-proxy (output-on wm "DP-2")))))
                            (zoom-calls (arranged wm)))))))))

;; RECORD-LOST-FULLSCREEN, through river's removed event.

(test removing-an-output-records-fullscreen-lost-for-what-was-told-of-it-alone
  (with-zero-style
    (loop for (removed kept) in '(("DP-1" "DP-2") ("DP-2" "DP-1"))
          do (multiple-value-bind (wm a b) (fullscreen-on-two-displays)
               (let ((lost (if (equal removed "DP-1") a b))
                     (other (if (equal removed "DP-1") b a))
                     (kept-output (output-on wm kept)))
                 (is (null (remove-output wm removed)))
                 (is (eq :fullscreen-lost (window-informed-zoom lost)) "~A" removed)
                 (is (equal (told-fullscreen wm kept-output) (window-informed-zoom other)))
                 (disconnect wm removed)
                 (is (null (calls-about other (zoom-calls (arranged wm))))))))))

(test removing-an-output-records-fullscreen-lost-for-a-window-in-a-hidden-context
  (with-zero-style
    (multiple-value-bind (wm a b)
        (fullscreen-on-two-displays :contexts '((:name "other")))
      (let ((far (output-on wm "DP-2")))
        (switch-to-context wm (find-context wm 2))
        (arranged wm)
        (remove-output wm "DP-1")
        (is (eq :fullscreen-lost (window-informed-zoom a)))
        (is (equal (told-fullscreen wm far) (window-informed-zoom b)))))))

(test a-lost-fullscreen-ends-with-inform-not-fullscreen-alone-when-the-client-stops-asking
  (with-zero-style
    (multiple-value-bind (wm a) (fullscreen-on-two-displays :shared t)
      (remove-output wm "DP-1")
      (disconnect wm "DP-1")
      (ask-exit-fullscreen wm a)
      (is (equal `((:inform-not-fullscreen ,(window-proxy a))) (zoom-calls (arranged wm))))
      (is (null (window-informed-zoom a))))))

(test a-lost-fullscreen-the-client-still-asks-for-starts-again-on-the-surviving-display
  (with-zero-style
    (multiple-value-bind (wm a) (fullscreen-on-two-displays :shared t)
      (remove-output wm "DP-1")
      (disconnect wm "DP-1")
      (let ((output (output-on wm "DP-2")))
        (is (equal `((:inform-not-fullscreen ,(window-proxy a))
                     ,@(fullscreen-start a (output-proxy output)))
                   (zoom-calls (arranged wm))))
        (is (equal (told-fullscreen wm output) (window-informed-zoom a)))
        (is (equalp (rect 100 0 200 100) (rect-on wm a "DP-2")))))))

;; Until PHASE-13 a running orrery has one monitor, connected by no output: it is laid
;; out on the first output river has sized.

(test a-monitor-that-is-not-connected-moves-to-the-surviving-output
  (with-zero-style
    (let* ((a (proxied-window :a-node))
           (laid-out (make-instance 'rwm:river-output-v1))
           (other (make-instance 'rwm:river-output-v1))
           (wm (contexts-wm (list a (proxied-window :b-node)))))
      (wm-with-output (wm-with-output wm other) laid-out)
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (destructuring-bind (first second) (wm-outputs wm)
        (is (equal (told-fullscreen wm first) (window-informed-zoom a)))
        (is (null (removal-sends-beyond-the-output wm first)))
        (is (eq :fullscreen-lost (window-informed-zoom a)))
        (is (equal `((:inform-not-fullscreen ,(window-proxy a))
                     ,@(fullscreen-start a other))
                   (zoom-calls (arranged wm))))
        (is (equal (told-fullscreen wm second) (window-informed-zoom a)))))))

;;; The user's toggles and what they touch (SL-013 PHASE-05). The tests bind no
;;; keys: they call the commands, with the WM's primary seat as the invoker.

(def-suite* zoom-commands :in :unit)

(defun focused-pair-wm ()
  "A zoom WM whose home cell holds A, then B, side by side, A focused: (values wm
a b)."
  (let* ((a (adopted-window :a :a-node))
         (b (adopted-window :b :b-node)))
    (values (zoom-wm (list a b)) a b)))

(defun current-marks (wm window)
  "The marks of WINDOW in WM's current cell, as (FULLSCREEN MAXIMIZED)."
  (let ((marks (window-marks (cell-tree (presented-cell wm)) window)))
    (list (getf marks :fullscreen) (getf marks :maximized))))

(defun shown-zoom (wm window)
  "The zoom WM's next arrange shows WINDOW in: nil, :maximized or :fullscreen."
  (arranged wm)
  (plan-zoom-of (on-screen-plan wm) window))

(defun set-current-marks (wm window fullscreen maximized)
  "Give WINDOW's occurrence in WM's current cell the marks FULLSCREEN and
MAXIMIZED, each a zoom-mark or NIL."
  (mark-in-cell (presented-cell wm) window :fullscreen fullscreen)
  (mark-in-cell (presented-cell wm) window :maximized maximized))

;;; The toggle table (design § Commands and focus → The toggles): each row is
;;; a command, the marks the focused occurrence starts with, the marks it ends
;;; with and what it then shows, both marks as (FULLSCREEN MAXIMIZED).

(defparameter *toggle-rows*
  '((toggle-fullscreen (nil nil) (:on nil)  :fullscreen)
    (toggle-fullscreen (nil :on) (:on :on)  :fullscreen)
    (toggle-fullscreen (:on nil) (:off nil) nil)
    (toggle-fullscreen (:on :on) (:off :on) :maximized)
    (toggle-maximized  (nil nil) (nil :on)  :maximized)
    (toggle-maximized  (nil :on) (nil :off) nil)
    (toggle-maximized  (:on nil) (:off :on) :maximized))
  "The rows of the toggle table, with the cases around them: leaving fullscreen
returns to a maximise still marked.")

(test each-toggle-row-sets-the-focused-occurrences-marks-and-shows-the-result
  (with-zero-style
    (loop for (command start end shown) in *toggle-rows*
          do (multiple-value-bind (wm a) (focused-pair-wm)
               (apply #'set-current-marks wm a start)
               (run-command wm command)
               (is (equal end (current-marks wm a))
                   "~(~A~) from ~S left the marks ~S" command start (current-marks wm a))
               (is (eq shown (shown-zoom wm a))
                   "~(~A~) from ~S showed ~S" command start (shown-zoom wm a))))))

(test fullscreen-off-over-a-client-request-stops-showing-it
  (with-zero-style
    (multiple-value-bind (wm a) (focused-pair-wm)
      (setf (window-fullscreen-requested-p a) t)
      (is (equal (fullscreen-start a :out) (zoom-calls (arranged wm))))
      (run-command wm #'toggle-fullscreen)
      (is (equal '(:off nil) (current-marks wm a)))
      (is (equal (fullscreen-end a) (zoom-calls (arranged wm))))
      (is (null (plan-zooms (on-screen-plan wm))))
      (is-true (window-fullscreen-requested-p a) "the client's request stays"))))

(test a-toggle-changes-only-the-focused-occurrences-marks
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node))
                        (list :windows (list a (adopted-window :c :c-node))))))
      (mark-in-every-cell wm a :maximized :on)
      (run-command wm #'toggle-fullscreen)
      (is (equal '(:on nil) (marks-in-cells wm a :fullscreen)))
      (run-command wm #'toggle-fullscreen)
      (is (equal '(:off nil) (marks-in-cells wm a :fullscreen)))
      (run-command wm #'toggle-maximized)
      (is (equal '(:off :on) (marks-in-cells wm a :maximized))))))

(test the-toggles-do-nothing-without-a-focused-window
  (dolist (command '(toggle-fullscreen toggle-maximized))
    (let ((a (adopted-window :a :a-node)))
      (dolist (seats (list (list (make-seat :seat)) '()))
        (let* ((wm (make-test-wm :tree (list 'share-h nil a) :seats seats))
               (before (cell-tree (presented-cell wm))))
          (run-command wm command)
          (is (eq before (cell-tree (presented-cell wm)))
              "~(~A~) changed the tree with ~D seat~:P" command (length seats)))))))

;;; Directional focus and moves while a zoom is shown (DEC-137)

(test focus-from-a-zoom-goes-to-its-tiled-neighbour-and-back-shows-the-zoom-again
  (with-zero-style
    (multiple-value-bind (wm a b) (focused-pair-wm)
      (run-command wm #'toggle-fullscreen)
      (is (eq :fullscreen (shown-zoom wm a)))
      (run-command wm #'focus-right)
      (is (eq b (primary-focus wm)))
      (is (null (shown-zoom wm a)))
      (run-command wm #'focus-left)
      (is (eq a (primary-focus wm)))
      (is (eq :fullscreen (shown-zoom wm a))))))

(test a-directional-move-of-a-window-showing-a-zoom-keeps-it-focused-and-shown
  (with-zero-style
    (multiple-value-bind (wm a b) (focused-pair-wm)
      (run-command wm #'toggle-fullscreen)
      (run-command wm #'move-right)
      (is (equal (list b a) (tree-windows (cell-tree (presented-cell wm)))) "the move happened")
      (is (eq a (primary-focus wm)))
      (is (eq :fullscreen (shown-zoom wm a)))
      (is (equal '(:on nil) (current-marks wm a))))))

;;; The switcher's preview counts as focus (DEC-155)

(test a-pending-switch-onto-a-marked-window-shows-its-zoom-and-stepping-away-ends-it
  (with-test-switcher ()
    (with-zero-style
      (multiple-value-bind (wm a b) (focused-pair-wm)
        (let ((seat (first (wm-seats wm))))
          (mark-in-every-cell wm b :fullscreen :on)
          (is (null (shown-zoom wm b)) "B is not active")
          (run-command-as wm seat #'switch-window)
          (is (equal (fullscreen-start b :out) (zoom-calls (arranged wm))))
          (is (eq :fullscreen (plan-zoom-of (on-screen-plan wm) b)))
          (step-switch seat :next)
          (is (equal (fullscreen-end b) (zoom-calls (arranged wm))))
          (is (null (plan-zooms (on-screen-plan wm))))
          (is (eq a (seat-focus seat (presented-cell wm)))))))))

(test cancelling-a-switch-restores-the-zoom-the-preview-ended
  (with-test-switcher ()
    (with-zero-style
      (multiple-value-bind (wm a) (focused-pair-wm)
        (let ((seat (first (wm-seats wm))))
          (mark-in-every-cell wm a :fullscreen :on)
          (is (equal (fullscreen-start a :out) (zoom-calls (arranged wm))))
          (run-command-as wm seat #'switch-window)
          (is (equal (fullscreen-end a) (zoom-calls (arranged wm))))
          (run-command-as wm seat #'leave-keymap)
          (is (equal (fullscreen-start a :out) (zoom-calls (arranged wm))))
          (is (eq :fullscreen (plan-zoom-of (on-screen-plan wm) a))))))))

;;; REQ-015, tiled case

(test leaving-fullscreen-restores-the-placement-the-window-had
  (with-zero-style
    (multiple-value-bind (wm a b) (focused-pair-wm)
      (arranged wm)
      (let ((tiled (plan-placement (on-screen-plan wm) a))
            (neighbour (plan-placement (on-screen-plan wm) b)))
        (run-command wm #'toggle-fullscreen)
        (arranged wm)
        (is (not (equalp tiled (plan-placement (on-screen-plan wm) a))) "fullscreen moved A")
        (run-command wm #'toggle-fullscreen)
        (arranged wm)
        (is (equalp tiled (plan-placement (on-screen-plan wm) a)))
        (is (equalp neighbour (plan-placement (on-screen-plan wm) b)))))))

;;; A new window ends the shown zoom

(test a-new-window-ends-the-shown-zoom-and-focusing-the-marked-window-shows-it-again
  (with-zero-style
    (multiple-value-bind (wm a) (focused-pair-wm)
      (run-command wm #'toggle-fullscreen)
      (is (eq :fullscreen (shown-zoom wm a)))
      (let ((new (announce-through-river wm (make-instance 'rwm:river-window-v1))))
        (requests-sent *adoption-requests* (lambda () (orrery.wm::adopt-new-windows wm)))
        (is (eq new (primary-focus wm)) "the new window took the focus")
        (is (equal (fullscreen-end a) (zoom-calls (arranged wm))))
        (is (null (plan-zooms (on-screen-plan wm)))))
      (setf (seat-focus (first (wm-seats wm)) (presented-cell wm)) a)
      (is (equal (fullscreen-start a :out) (zoom-calls (arranged wm)))))))

;;; Marks through move-window-to-context (DEC-153)

(defun move-a-to-the-second-context (wm window)
  "Move WINDOW from WM's current context to its second, as the command does."
  (move-window-to-context wm (current-seat wm) window (find-context wm 2) (current-context wm)))

(test move-window-to-context-carries-the-marks-to-a-new-occurrence
  (let* ((a (adopted-window :a :a-node))
         (wm (contexts-wm (list a (adopted-window :b :b-node))
                          (list :windows (list (adopted-window :c :c-node))))))
    (mark-in-every-cell wm a :fullscreen :on)
    (mark-in-every-cell wm a :maximized :off)
    (move-a-to-the-second-context wm a)
    (is (equal '(:on) (marks-in-cells wm a :fullscreen)))
    (is (equal '(:off) (marks-in-cells wm a :maximized)))))

(test move-window-to-context-leaves-an-existing-destination-occurrence-its-own-marks
  (let* ((a (adopted-window :a :a-node))
         (wm (contexts-wm (list a (adopted-window :b :b-node))
                          (list :windows (list a (adopted-window :c :c-node))))))
    (mark-in-cell (presented-cell wm) a :fullscreen :on)
    (mark-in-cell (second (wm-cells wm)) a :maximized :on)
    (move-a-to-the-second-context wm a)
    (is (equal '(nil) (marks-in-cells wm a :fullscreen)))
    (is (equal '(:on) (marks-in-cells wm a :maximized)))))

;;; Zoom across both layers (SL-016 PHASE-04). A plan's zoom is the active
;;; occurrence's, a tile or a float; the maximised rect comes from the plan's
;;; area, so a plan of an empty tree shows a float's zoom.

(def-suite* zoom-across-layers :in :unit)

(defun layered-plan (&key history tile-marks (style (make-style)))
  "A plan, on *WIDE-AREA*, of the tile A, carrying TILE-MARKS, and the float F, in
*FLOAT-BOX*, with focus HISTORY."
  (marked-plan '(share-h () a) (list (cons 'a tile-marks))
               :history history :area *wide-area* :style style
               :floating (floats-in-box 'f)))

(defun active-item (plan)
  "The window of PLAN's active occurrence, or NIL when it has none."
  (let ((occurrence (active-occurrence plan)))
    (and occurrence (child-item occurrence))))

(test the-active-occurrence-is-the-most-recently-focused-window-with-an-entry-in-either-layer
  (is (eq 'f (active-item (layered-plan :history '(f a)))))
  (is (eq 'a (active-item (layered-plan :history '(a f)))))
  (is (eq 'f (active-item (layered-plan :history '(gone f a))))
      "a window of the history with no entry is skipped"))

(test with-no-history-the-active-occurrence-is-the-trees-active-leaf-else-the-topmost-float
  (is (eq 'a (active-item (layered-plan))))
  (is (eq 'g (active-item (evaluated-plan '(share-h ())
                                          :floating (floats-in-box 'f 'g))))
      "the last float in stacking order")
  (is (null (active-occurrence (make-plan)))))

(test a-maximised-float-in-a-plan-of-an-empty-tree-gets-the-placement-a-maximised-lone-tile-gets
  ;; padding, gap and a reserved ring are all non-zero: a rect from anywhere but
  ;; the padded area and the leaf step would differ. No history: the float is
  ;; the active occurrence as the topmost float. A lone tile's placement is its
  ;; maximised placement (t/plan.lisp, show-zoom: maximised).
  (let* ((style (padded-style))
         (floated (evaluated-plan '(share-h ())
                                  :floating (floats-in-box '(f :maximized :on))
                                  :area *wide-area* :style style))
         (lone (evaluated-plan '(share-h () a) :area *wide-area* :style style))
         (shown (show-in-output floated)))
    (is (equal (window-form lone 'a) (window-form shown 'f)))
    (is (eq :maximized (plan-zoom-of shown 'f)))))

(test a-fullscreen-float-takes-the-output-rect-and-every-other-entry-is-hidden
  (let* ((plan (marked-plan '(share-h () a b) '()
                            :history '(f) :area *wide-area* :style (padded-style)
                            :floating (floats-in-box '(f :fullscreen :on) 'g)))
         (shown (show-in-output plan)))
    (is (equal (rect-form *output-rect*) (rect-form (placement-rect (plan-placement shown 'f)))))
    (is-true (placement-visible-p (plan-placement shown 'f)))
    (is (eq :fullscreen (plan-zoom-of shown 'f)))
    (is-false (some (lambda (window) (placement-visible-p (plan-placement shown window)))
                    '(a b g)))
    (is (plan-containers shown) "fixture: the plan has container entries")
    (is-false (some #'container-entry-visible-p (plan-containers shown)))))

(test a-float-with-the-focus-over-a-maximised-tile-keeps-the-tiles-zoom
  ;; SL-029 PHASE-14: the float's focus does not end the tile's maximised zoom;
  ;; the float shows none of its own and keeps the rule plan's placement.
  (let* ((style (padded-style))
         (plan (layered-plan :history '(f a) :tile-marks '(:maximized :on)
                             :style style))
         (alone (evaluated-plan '(share-h () a) :area *wide-area* :style style))
         (shown (show-in-output plan)))
    (is (eq :maximized (plan-zoom-of shown 'a)))
    (is (equal (window-form alone 'a) (window-form shown 'a))
        "a has the maximised placement")
    (is (null (plan-zoom-of shown 'f)))
    (is (null (differing-slots (plan-placement plan 'f)
                               (plan-placement shown 'f)))
        "f keeps the placement the rule plan gave it")
    (is (placement-visible-p (plan-placement shown 'f)))))

(test a-maximised-tile-with-the-focus-leaves-the-floats-drawn
  ;; SL-029: the zoom hides the tile's own layer only, so the float keeps the
  ;; placement the rule plan gave it and stays drawn.
  (let* ((plan (layered-plan :history '(a f) :tile-marks '(:maximized :on)))
         (shown (show-in-output plan)))
    (is (eq :maximized (plan-zoom-of shown 'a)))
    (is-true (placement-visible-p (plan-placement shown 'a)))
    (is (null (differing-slots (plan-placement plan 'f)
                               (plan-placement shown 'f))))
    (is-true (placement-visible-p (plan-placement shown 'f)))))

(test the-active-occurrence-of-a-plan-of-an-empty-tree-and-no-floats-shows-no-zoom
  (let ((plan (evaluated-plan '(share-h ()) :history '(f))))
    (is (null (active-occurrence plan)))
    (is (eq plan (show-in-output plan)))))

;;; No room: the zoom hides a float whose box has lost its area

(defparameter *tiny-box* '(0 0 1/50 1/50)
  "A box of 20 by 12 pixels on *WIDE-AREA*.")

(defun tiny-float-plan (style &optional marks)
  "The rule plan of the empty tree and one float F, in *TINY-BOX* carrying MARKS,
on *WIDE-AREA* under STYLE."
  (evaluated-plan '(share-h ()) :history '(f) :area *wide-area* :style style
                                :floating `((f ,*tiny-box* ,marks))))

(defun operations-for (window operations)
  "The kinds of the operations of OPERATIONS that name WINDOW, in order."
  (loop for operation in operations
        when (eq window (second operation))
          collect (first operation)))

(defparameter *no-room-style* (test-style :rings '((15 0 0)))
  "A reserved ring that leaves the tiny box no area.")

(test ending-a-fullscreen-float-that-has-no-area-exits-and-hides-it-without-proposing-or-positioning
  (let* ((zoomed (show-in-output (tiny-float-plan *no-room-style* '(:fullscreen :on))))
         (ended (show-in-output (tiny-float-plan *no-room-style*))))
    (is (eq :fullscreen (plan-zoom-of zoomed 'f)) "the zoom covers the lost area")
    (is-false (has-area-p (placement-rect (plan-placement ended 'f)))
              "fixture: the box has no area after the insets")
    (is (equal '((:inform-not-fullscreen f) (:exit-fullscreen f))
               (zoom-operations ended (informing '(f :fullscreen . out)) 'out)))
    (is (null (operations-for 'f (arrange-operations ended))))
    (is (equal '(:hide)
               (operations-for 'f (render-operations ended '(f) (reported-sizes ended)))))))

(test the-float-is-proposed-then-shown-and-positioned-once-its-area-is-restored
  (let ((ended (show-in-output (tiny-float-plan (make-style)))))
    (is-true (has-area-p (placement-rect (plan-placement ended 'f)))
             "fixture: the box has area")
    (is (equal '(:propose) (operations-for 'f (arrange-operations ended))))
    (is (equal '(:show :position :clip)
               (operations-for 'f (render-operations
                                   ended '(f) (reported-sizes ended)))))))

;;; Rings

(test a-fullscreen-float-has-no-ring-strips-as-a-fullscreen-tile-has-none
  (let* ((plan (marked-plan '(share-h () a) '()
                            :history '(f) :area *wide-area* :style (padded-style)
                            :floating (floats-in-box '(f :fullscreen :on))))
         (strips (strips-of (show-in-output plan))))
    (is (null (ring-edges-of 'a strips)) "the hidden tile keeps no rings")
    (is (null (ring-edges-of 'f strips)))))

;;; Through the WM

(def-suite* zoom-of-floats :in :unit)

(defun floating-zoom-wm (&key (extra-tiles '()) (focus '(:a :f)))
  "(values wm a f b): a WM whose current cell tiles A and each window named in
EXTRA-TILES, and floats F, the primary seat focusing the names FOCUS, the most
recent last; one laid-out output whose proxy is :OUT. The windows are the
adopted :A, :B and :F; B is NIL unless EXTRA-TILES tiles :b."
  (destructuring-bind (a b f) (adopted-windows :a :b :f)
    (flet ((named (name) (ecase name (:a a) (:b b) (:f f))))
      (let ((tiles (cons a (mapcar #'named extra-tiles))))
        (values (apply #'register-windows
                       (wm-with-output
                        (make-test-wm :tree (list* 'share-h nil tiles)
                                      :floating (floats-in-box f)
                                      :focus (mapcar #'named focus))
                        :out)
                       (append tiles (list f)))
                a f (and (member :b extra-tiles) b))))))

(test toggling-fullscreen-on-a-float-marks-it-tells-its-client-and-the-second-toggle-ends-it
  (with-zero-style
    (multiple-value-bind (wm a f) (floating-zoom-wm)
      (run-command wm #'toggle-fullscreen)
      (is (equal '(:on) (marks-in-cells wm f :fullscreen)))
      (is (equal `((,f :fullscreen :on)) (floating-form (presented-cell wm)))
          "f still floats, its entry marked")
      (is (equal '(nil) (marks-in-cells wm a :fullscreen)) "the tile is untouched")
      (is (equal (fullscreen-start f :out) (zoom-calls (arranged wm))))
      (run-command wm #'toggle-fullscreen)
      (is (equal (fullscreen-end f) (zoom-calls (arranged wm)))))))

(test toggling-maximised-on-a-float-tells-its-client-it-is-maximised
  (with-zero-style
    (multiple-value-bind (wm a f) (floating-zoom-wm)
      (run-command wm #'toggle-maximized)
      (is (equal '(:on) (marks-in-cells wm f :maximized)))
      (is (equal '(nil) (marks-in-cells wm a :maximized)))
      (is (equal '((:inform-maximized :f)) (zoom-calls (arranged wm)))))))

(test maximising-a-tile-leaves-its-floats-shown-and-their-clients-told-no-zoom
  ;; SL-029: a maximised tile hides only the tiles: b goes, f stays drawn, and
  ;; f's client hears nothing of its neighbour's zoom.
  (with-zero-style
    (multiple-value-bind (wm a f b) (floating-zoom-wm :extra-tiles '(:b)
                                                      :focus '(:a))
      (run-command wm #'toggle-maximized)
      (is (equal `((:inform-maximized ,(window-proxy a)))
                 (zoom-calls (arranged wm))))
      (let ((hidden (mapcar #'second (calls-named :hide (rendered wm)))))
        (is (member (window-proxy b) hidden) "b, the other tile, is hidden")
        (is (not (member (window-proxy f) hidden)) "f, the float, is not"))
      (is (eq :maximized (plan-zoom-of (on-screen-plan wm) a)))
      (is (null (plan-zoom-of (on-screen-plan wm) f))))))

(test a-maximised-tile-stays-maximised-when-a-float-takes-the-focus
  ;; SL-029: the float's focus neither ends the tile's maximised zoom nor tells
  ;; the tile's client anything: nothing is sent to it.
  (with-zero-style
    (multiple-value-bind (wm a f) (floating-zoom-wm :focus '(:f :a))
      (run-command wm #'toggle-maximized)
      (arranged wm)
      (is (eq :maximized (plan-zoom-of (on-screen-plan wm) a))
          "fixture: the tile is maximised and focused")
      (is (null (command-warnings wm #'focus-window f)))
      (is (eq f (primary-focus wm)) "fixture: the float has the focus")
      (is (equal '() (zoom-calls (arranged wm)))
          "nothing is sent to the tile's client")
      (is (eq :maximized (plan-zoom-of (on-screen-plan wm) a))))))

(test a-maximised-floats-zoom-ends-when-a-tile-takes-the-focus
  ;; the float's zoom shows only while it is the active occurrence
  (with-zero-style
    (multiple-value-bind (wm a f) (floating-zoom-wm)
      (run-command wm #'toggle-maximized)
      (is (equal `((:inform-maximized ,(window-proxy f)))
                 (zoom-calls (arranged wm)))
          "fixture: the float is maximised and focused")
      (is (null (command-warnings wm #'focus-window a)))
      (is (equal `((:inform-unmaximized ,(window-proxy f)))
                 (zoom-calls (arranged wm))))
      (is (null (plan-zoom-of (on-screen-plan wm) f))))))

(test a-clients-fullscreen-request-clears-the-mark-on-a-tiled-occurrence-and-on-a-floating-one
  ;; A floats in the current context and is tiled in the second
  (destructuring-bind (a b c) (adopted-windows :a :b :c)
    (let ((wm (register-windows
               (make-test-wm :tree (list 'share-h nil b)
                             :floating (floats-in-box (list a :fullscreen :on :maximized :on))
                             :contexts (list (list :tree (list 'share-h nil a c))))
               a b c)))
      (mark-in-cell (second (wm-cells wm)) a :fullscreen :on)
      (mark-in-cell (second (wm-cells wm)) a :maximized :on)
      (is (equal '(:on :on) (marks-in-cells wm a :fullscreen)) "fixture")
      (run-command wm #'orrery.wm::client-requests wm a :fullscreen nil)
      (is (equal '(nil nil) (marks-in-cells wm a :fullscreen)))
      (is (equal '(:on :on) (marks-in-cells wm a :maximized))))))

;;; One window, floated and zoomed (SL-016 PHASE-05, design § Zoom). Under the
;;; bare float style the padded area is the whole 800 by 600 output, and the
;;; window's first box lifts its tile by (16 16).

(defun shown-window-form (wm window)
  "WINDOW's placement in the plan WM arranges for its current cell, as (x y
width height)."
  (arranged wm)
  (window-form (on-screen-plan wm) window))

(test a-lone-window-floated-zoomed-and-tiled-again-is-shown-right-at-every-step
  (let ((*style* (bare-float-style)))
    (destructuring-bind (w) (adopted-windows :w)
      (let* ((wm (floatable-wm (list w) :focus (list w)))
             (cell (presented-cell wm))
             (whole '(0 0 800 600)))
        (is (equal whole (shown-window-form wm w)) "1: one tile")
        (run-command wm #'toggle-floating)
        (is (null (tree-windows (cell-tree cell))) "2: the tree is empty")
        (is (equal (list (list w)) (floating-form cell)))
        (is (equal '(16 16 800 600) (shown-window-form wm w)) "2: at its lifted box")
        (is (null (plan-containers (on-screen-plan wm))) "2: no container entry")
        (run-command wm #'toggle-maximized)
        (is (equal whole (shown-window-form wm w)) "3: maximised, as at step 1")
        (is (null (plan-containers (on-screen-plan wm))) "3: no container entry")
        (run-command wm #'toggle-maximized)
        (is (equal '(16 16 800 600) (shown-window-form wm w)) "4: back at its box")
        (run-command wm #'toggle-floating)
        (is (equal (list w) (tree-windows (cell-tree cell))) "5: the only tile")
        (is (null (floating-form cell)))
        (is (equal whole (shown-window-form wm w)) "5: as at step 1")))))

(test an-unsendable-float-is-tiled-by-focusing-it-and-toggling
  ;; the box is 10 million times the area wide: its tile overflows 32 bits, and
  ;; the cell's plan fails while it floats
  (let ((*style* (bare-float-style)))
    (destructuring-bind (w) (adopted-windows :w)
      (let ((wm (floatable-wm '() :floating (list (list w '(0 0 10000000 1) '())))))
        (is-true (error-text #'fresh-plan wm) "fixture: the float is unsendable")
        (is (null (primary-focus wm)) "fixture: no focus in the cell")
        (is (null (command-warnings wm #'focus-window w)))
        (run-command wm #'toggle-floating)
        (is (equal (list w) (tree-windows (cell-tree (presented-cell wm)))))
        (is (null (floating-form (presented-cell wm))))
        (is-true (placement-visible-p (plan-placement (fresh-plan wm) w))
                 "the cell has a plan again")))))

(test a-minimised-fullscreen-window-shows-no-zoom
  ;; fullscreen by a mark, then by the client's request
  (dolist (ask (list (lambda (wm a) (set-current-marks wm a :on nil))
                     (lambda (wm a) (declare (ignore wm))
                       (setf (window-fullscreen-requested-p a) t))))
    (multiple-value-bind (wm a b) (focused-pair-wm)
      (let ((cell (presented-cell wm)))
        (focus-in-order (wm-seat wm) cell (list b a))
        (funcall ask wm a)
        (is (eq :fullscreen (shown-zoom wm a)) "fixture: a is fullscreen")
        (let ((marks (current-marks wm a))
              (requested-p (window-fullscreen-requested-p a)))
          (minimise-item wm cell a)
          (is (null (shown-zoom wm a)))
          (is (null (plan-zooms (on-screen-plan wm))))
          (is (equal marks (current-marks wm a)) "the zoom marks are kept")
          (is (eq requested-p (window-fullscreen-requested-p a))))
        (minimise-item wm cell b)
        (is (null (shown-zoom wm a)) "nothing is open, and nothing is zoomed")
        (mark-in-cell cell a :minimised nil)
        (is (eq :fullscreen (shown-zoom wm a)) "open again, it is fullscreen again")))))
