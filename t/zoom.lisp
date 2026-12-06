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

(defun shown-plan (wm)
  "The plan WM's current cell stores: what is on screen."
  (cell-plan (current-cell wm)))

(defun fullscreen-start (window output)
  "The calls that tell WINDOW's client it is fullscreen on OUTPUT."
  (let ((proxy (window-proxy window)))
    `((:inform-fullscreen ,proxy) (:fullscreen ,proxy ,output))))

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
      (is (eq :fullscreen (plan-zoom-of (shown-plan wm) a)))
      (is-true (placement-visible-p (plan-placement (shown-plan wm) a)))
      (is-false (placement-visible-p (plan-placement (shown-plan wm) b))))))

(test arrange-without-a-zoom-stores-the-rule-plan-and-sends-no-zoom-operation
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (is (null (zoom-calls (arranged wm))))
      (is (null (plan-zoom (shown-plan wm)))))))

(test a-request-for-a-window-that-is-not-active-is-not-shown-until-it-is
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (b (adopted-window :b :b-node))
           (wm (zoom-wm (list a b))))
      (setf (window-fullscreen-requested-p b) t)
      (is (null (zoom-calls (arranged wm))))
      (is (null (window-informed-zoom b)))
      (focus-window (first (wm-seats wm)) (current-cell wm) b)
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
      (is (eq :fullscreen (window-informed-zoom a)))
      (is (null (window-informed-zoom b))))))

(test a-second-arrange-with-nothing-changed-sends-no-zoom-operation
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (arranged wm)
      (is (null (zoom-calls (arranged wm))))
      (is (eq :fullscreen (window-informed-zoom a))))))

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
      (is (null (plan-zoom (shown-plan wm)))))))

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
      (is (eq :fullscreen (window-informed-zoom a))))))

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
      (is (eq :fullscreen (window-informed-zoom a))))))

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
      (is (eq :fullscreen (plan-zoom-of (shown-plan wm) a))))))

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
                  (placement-rect (plan-placement (shown-plan wm) a)))))))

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

(defun same-capabilities-p (expected actual)
  "True when ACTUAL, a list of capability keywords, names those of EXPECTED."
  (null (set-exclusive-or expected actual)))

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
      (focus-window (first (wm-seats wm)) (current-cell wm) b)
      (is (equal (fullscreen-start b :out) (zoom-calls (arranged wm)))))))

(test a-fullscreen-request-before-adoption-is-shown-by-the-first-plan-that-holds-the-window
  (with-zero-style
    (let* ((wm (zoom-wm nil))
           (window (announce-through-river wm (make-instance 'rwm:river-window-v1))))
      (ask-fullscreen wm window)
      (requests-sent *adoption-requests* (lambda () (orrery.wm::adopt-new-windows wm)))
      (is (equal (fullscreen-start window :out) (zoom-calls (arranged wm))))
      (is (eq :fullscreen (plan-zoom-of (shown-plan wm) window))))))

(test a-browser-the-user-maximised-shows-maximised-fullscreen-then-maximised
  (with-zero-style
    (let* ((a (proxied-window :a-node))
           (wm (zoom-wm (list a (proxied-window :b-node))))
           (proxy (window-proxy a)))
      (mark-in-every-cell wm a :maximized :on)
      (is (equal `((:inform-maximized ,proxy)) (zoom-calls (arranged wm))))
      (is (eq :maximized (plan-zoom-of (shown-plan wm) a)))
      (ask-fullscreen wm a)
      (is (equal `((:inform-unmaximized ,proxy) ,@(fullscreen-start a :out))
                 (zoom-calls (arranged wm))))
      (is (eq :fullscreen (plan-zoom-of (shown-plan wm) a)))
      (ask-exit-fullscreen wm a)
      (is (equal `(,@(fullscreen-end a) (:inform-maximized ,proxy))
                 (zoom-calls (arranged wm))))
      (is (eq :maximized (plan-zoom-of (shown-plan wm) a))))))

;;; Adoption advertises what orrery honours

(defun adoption-capabilities (client-maximize)
  "The capabilities one adoption of a window sends, with *CLIENT-MAXIMIZE* set to
CLIENT-MAXIMIZE: a list of keywords."
  (let ((window (make-window :a-proxy :a-node))
        (wm (make-test-wm :seats '())))
    (setf (wm-windows wm) (list window))
    (let ((adopted (let ((*client-maximize* client-maximize))
                     (requests-sent *adoption-requests*
                                    (lambda () (orrery.wm::adopt-new-windows wm))))))
      (is (= 1 (length (calls-named :set-capabilities adopted))))
      (third (first (calls-named :set-capabilities adopted))))))

(test adoption-advertises-fullscreen-alone-unless-the-policy-honours-maximise
  (is-true (same-capabilities-p '(:fullscreen) (adoption-capabilities nil))))

(test adoption-advertises-maximise-too-when-the-policy-honours-it
  (is-true (same-capabilities-p '(:fullscreen :maximize) (adoption-capabilities t))))

;;; Output removal (DEC-157)

(defparameter *removal-requests* (append *manage-requests* *layer-output-requests*)
  "What an output's removal could send: the layer-shell output's requests, and
any a manage sequence sends, a zoom's and manage_dirty included.")

(defun removal-sends-beyond-the-output (wm output)
  "The requests WM sends when river reports OUTPUT removed, other than those that
destroy the output and its layer-shell output."
  (remove-if (lambda (call) (assoc (first call) *layer-output-requests*))
             (output-removal-sent wm output *removal-requests*)))

(defun fullscreen-on-two-outputs (&rest other-contexts)
  "A WM whose active window A is fullscreen and informed so, on the laid-out
output, with a second sized output after it, which is not the laid-out one; its
contexts after the first are OTHER-CONTEXTS, as CONTEXTS-WM takes them. Values:
the WM, A, the laid-out output and the other."
  (let* ((a (proxied-window :a-node))
         (laid-out (make-instance 'rwm:river-output-v1))
         (other (make-instance 'rwm:river-output-v1))
         (wm (apply #'contexts-wm (list a (proxied-window :b-node)) other-contexts)))
    (wm-with-output (wm-with-output wm other) laid-out)
    (setf (window-fullscreen-requested-p a) t)
    (arranged wm)
    (flet ((output-of (proxy) (find proxy (wm-outputs wm) :key #'output-proxy)))
      (values wm a (output-of laid-out) (output-of other)))))

(test removing-the-laid-out-output-records-fullscreen-lost-and-sends-no-zoom
  (with-zero-style
    (multiple-value-bind (wm a laid-out) (fullscreen-on-two-outputs)
      (is (eq :fullscreen (window-informed-zoom a)))
      (is (null (removal-sends-beyond-the-output wm laid-out)))
      (is (eq :fullscreen-lost (window-informed-zoom a))))))

(test removing-the-laid-out-output-records-fullscreen-lost-for-a-window-in-a-hidden-context
  (with-zero-style
    (multiple-value-bind (wm a laid-out)
        (fullscreen-on-two-outputs (list :windows (list (proxied-window :c-node))))
      (switch-to-context wm (find-context wm 2))
      (arranged wm)
      (is (eq :fullscreen (window-informed-zoom a)))
      (output-removal-sent wm laid-out *removal-requests*)
      (is (eq :fullscreen-lost (window-informed-zoom a))))))

(test a-lost-fullscreen-ends-with-inform-not-fullscreen-alone-when-the-client-stops-asking
  (with-zero-style
    (multiple-value-bind (wm a laid-out) (fullscreen-on-two-outputs)
      (output-removal-sent wm laid-out *removal-requests*)
      (ask-exit-fullscreen wm a)
      (is (equal `((:inform-not-fullscreen ,(window-proxy a))) (zoom-calls (arranged wm))))
      (is (null (window-informed-zoom a))))))

(test a-lost-fullscreen-the-client-still-asks-for-starts-again-on-the-surviving-output
  (with-zero-style
    (multiple-value-bind (wm a laid-out other) (fullscreen-on-two-outputs)
      (output-removal-sent wm laid-out *removal-requests*)
      (is (equal `((:inform-not-fullscreen ,(window-proxy a)) ,@(fullscreen-start a (output-proxy other)))
                 (zoom-calls (arranged wm))))
      (is (eq :fullscreen (window-informed-zoom a))))))

(test removing-another-output-changes-no-informed-zoom
  (with-zero-style
    (multiple-value-bind (wm a laid-out other) (fullscreen-on-two-outputs)
      (declare (ignore laid-out))
      (is (null (removal-sends-beyond-the-output wm other)))
      (is (eq :fullscreen (window-informed-zoom a)))
      (is (null (zoom-calls (arranged wm)))))))
