;;;; What river is told of a zoom, and the plan arrange stores (SL-013 PHASE-03).
;;;;
;;;; The client's requests have no handler yet, so a test sets the window's
;;;; request flag directly. Windows are adopted ones with keyword proxies; the
;;;; laid-out output's proxy is :OUT.

(in-package #:orrery/tests)

(def-suite* zoom-client-state :in :unit)

(defun zoom-wm (home-windows &rest other-contexts)
  "A WM as CONTEXTS-WM builds it, with one laid-out output whose proxy is :OUT."
  (wm-with-output (apply #'contexts-wm home-windows other-contexts) :out))

(defun shown-plan (wm)
  "The plan WM's current cell stores: what is on screen."
  (cell-plan (current-cell wm)))

;;; Starting a zoom

(test arrange-tells-a-fullscreen-client-so-and-makes-river-draw-it-on-the-output
  (with-zero-style
    (let* ((a (adopted-window :a :a-node))
           (wm (zoom-wm (list a (adopted-window :b :b-node)))))
      (setf (window-fullscreen-requested-p a) t)
      (is (equal '((:inform-fullscreen :a) (:fullscreen :a :out))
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
      (is (equal '((:inform-fullscreen :a) (:fullscreen :a :out))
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
        (is (equal '((:inform-not-fullscreen :a) (:exit-fullscreen :a))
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
      (is (equal '((:inform-unmaximized :a) (:inform-fullscreen :a) (:fullscreen :a :out))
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
      (is (equal '((:inform-not-fullscreen :a) (:exit-fullscreen :a))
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
