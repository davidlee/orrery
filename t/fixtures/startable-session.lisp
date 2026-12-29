;;;; START and the teardown without river, and a log of what the threads of a test
;;;; did.

(in-package #:orrery/tests)

;;; What other threads did, in order

(defstruct (action-log (:constructor make-action-log ()))
  "What the threads of a test did, newest first. NEWS counts the actions the test
has yet to wait for; only the test's own thread waits."
  (actions '())
  (news (sb-thread:make-semaphore :name "test action log")))

(defun log-action (log action)
  (sb-ext:atomic-push action (action-log-actions log))
  (sb-thread:signal-semaphore (action-log-news log)))

(defun is-ended (thread)
  "Check that THREAD ends, by a return or an abort."
  (sb-thread:join-thread thread :timeout 5 :default nil)
  (is (not (sb-thread:thread-alive-p thread)) "~A did not end" thread)
  (result-of thread))

(defun wake-services ()
  "The threads of the wake services alive now."
  (remove "orrery wake service" (sb-thread:list-all-threads)
          :key #'sb-thread:thread-name :test-not #'equal))

(defun call-with-startable-session (function)
  "Call FUNCTION where START runs without river, with no WM running: it connects to
a hand-built WM, whose thread waits for river's finish in its one dispatch. FUNCTION
gets a log, of :REQUEST, :RELEASE for each global and :DISCONNECT, and a function
that lets river finish with *WM* and waits for the WM thread. What FUNCTION started
ends before this returns."
  (is (null *wm*) "fixture: a WM is running in a unit test")
  (let ((log (make-action-log))
        (finished (sb-thread:make-semaphore :name "test river finished")))
    (flet ((logging (action)
             (lambda (proxy)
               (declare (ignore proxy))
               (log-action log action)))
           (finish ()
             (let ((thread (and *wm* (wm-thread *wm*))))
               (when thread
                 (sb-thread:signal-semaphore finished)
                 (is-ended thread)))))
      (with-saved-values (*wm*)
        (call-with-river-stubbed
         nil
         (lambda ()
           (call-with-definitions
            (list (cons 'orrery.session::connect
                        (lambda (display &rest initargs)
                          (declare (ignore display))
                          (let ((wm (apply #'make-test-wm initargs)))
                            (setf (slot-value wm 'orrery.wm::display) :display)
                            wm)))
                  (cons 'wl:wl-display-dispatch
                        (lambda (display)
                          (declare (ignore display))
                          (sb-thread:wait-on-semaphore finished)
                          (setf (wm-finished-p *wm*) t)))
                  (cons 'orrery.session::release-global (logging :release))
                  (cons 'wl:wl-display-disconnect (logging :disconnect)))
            (lambda ()
              (unwind-protect (funcall function log #'finish)
                (finish)
                (mapc #'result-of (wake-services))))))
         :record (lambda (request)
                   (when (eq :manage-dirty request)
                     (log-action log :request))))))))

(defmacro with-startable-session ((log finish) &body body)
  "Run BODY with LOG and the local function FINISH as CALL-WITH-STARTABLE-SESSION
describes."
  (let ((function (gensym "FINISH")))
    `(call-with-startable-session
      (lambda (,log ,function)
        (declare (ignorable ,log))
        (flet ((,finish () (funcall ,function)))
          (declare (ignorable #',finish))
          ,@body)))))
