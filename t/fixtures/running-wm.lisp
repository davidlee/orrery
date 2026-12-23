;;;; A WM without river: the river requests stubbed, and a thread that runs one
;;;; manage sequence for each one asked for.

(in-package #:orrery/tests)

(defun call-with-river-stubbed (wm function &key record)
  "Call FUNCTION with every request of *MANAGE-REQUESTS* and the display flush
replaced by a function that passes the request's keyword, :FLUSH for the flush,
to RECORD when given, and answers NIL. When WM is not NIL it first gets a
stand-in display, as SEND reads the slot before it flushes. Answers FUNCTION's
values."
  (when wm
    (setf (slot-value wm 'orrery.wm::display) :display))
  (flet ((stub (keyword)
           (lambda (&rest arguments)
             (declare (ignore arguments))
             (when record (funcall record keyword))
             nil)))
    (call-with-definitions
     (cons (cons 'wl:wl-display-flush (stub :flush))
           (loop for (keyword . symbol) in *manage-requests*
                 collect (cons symbol (stub keyword))))
     function)))

(defun recorded-send (wm function)
  "Call FUNCTION with WM given a display so SEND can flush, river's manage-dirty
and the display flush recorded; return the keywords recorded, oldest first."
  (let ((sent '()))
    (call-with-river-stubbed wm function
                             :record (lambda (keyword)
                                       (push keyword sent)))
    (nreverse sent)))

(defun call-recording-global-reports (thunk)
  "Call THUNK with the global containment sink recording, as the WM thread reads
it: that thread sees no binding of *REPORT-CONTAINED*. Return (values THUNK's
value, the (KIND WHAT CONDITION-TYPE) of each report, oldest first)."
  (let ((reports '()))
    (with-saved-values (*report-contained*)
      (setf *report-contained* (lambda (kind what condition frames)
                                 (declare (ignore frames))
                                 (push (list kind what (type-of condition)) reports)))
      (let ((value (funcall thunk)))
        (values value (reverse reports))))))

(defun call-with-running-wm (wm function &key may-abort global-style)
  "Call FUNCTION with WM running without river: *WM* is WM and one thread
stands for river and the WM thread, running one MANAGE of WM for each request
for a sequence, under WITH-MANAGE-CONFIG's configuration and a test's root
keymap. However FUNCTION leaves, WM's gate closes, as when RUN ends, and the
thread ends before the stubs and *WM* are put back. A request for a sequence
still unserved then is dropped. A thread that aborts itself, as a failed restore
ends it, is a failure unless MAY-ABORT. With GLOBAL-STYLE the thread reads the
global *STYLE*, as the session's does, not a binding of its own: a style written
there is the global one (set it with WITH-SAVED-STYLE)."
  (let ((asked (sb-thread:make-semaphore :name "orrery test manage"))
        (cursor-theme (theme-manage-runs-with wm))
        (error-output *error-output*))
    (with-saved-values (*wm*)
      (call-with-river-stubbed
       wm
       (lambda ()
         (let ((thread
                 (sb-thread:make-thread
                  (lambda ()
                    (let ((*cursor-theme* cursor-theme)
                          (*error-output* error-output))
                      (flet ((serve ()
                               (with-test-root ((test-keymap))
                                 (handler-case
                                     (loop
                                       (sb-thread:wait-on-semaphore asked)
                                       (unless (gate-open-p (wm-gate wm))
                                         (return))
                                       (manage wm))
                                   (serious-condition (condition) condition)))))
                        (if global-style
                            (with-manage-rules (serve))
                            (with-manage-config (serve))))))
                  :name "orrery test WM")))
           (setf (wm-thread wm) thread)
           (unwind-protect
                (progn (setf *wm* wm)
                       (funcall function))
             (close-gate (wm-gate wm))
             (sb-thread:signal-semaphore asked)
             (let ((result (sb-thread:join-thread thread :timeout 10 :default :hung)))
               (setf (wm-thread wm) nil)
               (cond ((sb-thread:thread-alive-p thread)
                      (sb-thread:terminate-thread thread)
                      (fail "The WM thread did not end within 10 seconds."))
                     ((and (eq result :hung) may-abort))
                     ((eq result :hung)
                      (fail "The WM thread aborted."))
                     (result
                      (fail "A serious condition escaped MANAGE: ~S" result)))))))
       :record (lambda (keyword)
                 (when (eq keyword :manage-dirty)
                   (sb-thread:signal-semaphore asked)))))))

(defmacro with-running-wm ((wm &rest keys) &body body)
  "Run BODY with WM running as CALL-WITH-RUNNING-WM does, with KEYS."
  `(call-with-running-wm ,wm (lambda () ,@body) ,@keys))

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

;;; Holding the WM thread

(defun call-with-held-wm (function)
  "Call FUNCTION while the WM thread is busy inside a call, then release it."
  (let* ((held (sb-thread:make-semaphore))
         (release (sb-thread:make-semaphore))
         (holder (sb-thread:make-thread
                  (lambda ()
                    (call-in-wm (lambda ()
                                  (sb-thread:signal-semaphore held)
                                  (sb-thread:wait-on-semaphore release :timeout 15)))))))
    (unwind-protect
         (progn
           (is-true (sb-thread:wait-on-semaphore held :timeout 10)
                    "the WM thread was not held")
           (funcall function))
      (sb-thread:signal-semaphore release)
      (sb-thread:join-thread holder :timeout 10 :default nil))))

(defmacro with-held-wm (&body body)
  `(call-with-held-wm (lambda () ,@body)))

;;; CONNECT without a display: a registry whose globals the test states.

(defun connect-requests (interfaces function)
  "Call FUNCTION where CONNECT reaches no display: the registry advertises
INTERFACES, each at version 1, so every proxy is released by WAYLAND-DESTROY
alone. Return the :BIND and :DESTROY requests sent, as REQUESTS-SENT records
them."
  (requests-sent
   '((:bind . wl:wl-registry-bind) (:destroy . wl:wayland-destroy))
   (lambda ()
     (call-with-definitions
      (list (cons 'wl:wl-display-connect (constantly :display))
            (cons 'wl:wl-display-get-registry
                  (lambda (display registry)
                    (declare (ignore display))
                    (setf (orrery.session::registry-globals registry)
                          (loop for interface in interfaces
                                for name from 1
                                collect (list interface name 1)))
                    registry))
            (cons 'wl:wl-display-roundtrip (constantly nil))
            (cons 'wl:wl-display-disconnect (constantly nil)))
      function))))
