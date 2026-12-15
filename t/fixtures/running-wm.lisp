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

(defun call-with-running-wm (wm function)
  "Call FUNCTION with WM running without river: *WM* is WM and one thread
stands for river and the WM thread, running one MANAGE of WM for each request
for a sequence, under WITH-MANAGE-CONFIG's configuration and a test's root
keymap. However FUNCTION leaves, WM's gate closes, as when RUN ends, and the
thread ends before the stubs and *WM* are put back. A request for a sequence
still unserved then is dropped."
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
                      (with-manage-config
                        (with-test-root ((test-keymap))
                          (handler-case
                              (loop
                                (sb-thread:wait-on-semaphore asked)
                                (unless (gate-open-p (wm-gate wm))
                                  (return))
                                (manage wm))
                            (serious-condition (condition) condition))))))
                  :name "orrery test WM")))
           (setf (wm-thread wm) thread)
           (unwind-protect
                (progn (setf *wm* wm)
                       (funcall function))
             (close-gate (wm-gate wm))
             (sb-thread:signal-semaphore asked)
             (let ((result (sb-thread:join-thread thread :timeout 10 :default :hung)))
               (setf (wm-thread wm) nil)
               (cond ((eq result :hung)
                      (sb-thread:terminate-thread thread)
                      (fail "The WM thread did not end within 10 seconds."))
                     (result
                      (fail "A serious condition escaped MANAGE: ~S" result)))))))
       :record (lambda (keyword)
                 (when (eq keyword :manage-dirty)
                   (sb-thread:signal-semaphore asked)))))))

(defmacro with-running-wm ((wm) &body body)
  "Run BODY with WM running as CALL-WITH-RUNNING-WM does."
  `(call-with-running-wm ,wm (lambda () ,@body)))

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
