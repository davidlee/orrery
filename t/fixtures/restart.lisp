;;;; A restored orrery for integration tests (SL-017): the composition main
;;;; makes, START-RESTORED, around a test's own state path.

(in-package #:orrery/tests)

(defun call-with-started-orrery (start function &key (style (make-style)))
  "Call FUNCTION with the WM and the saver that START, a function of no
arguments answering (values wm saver), makes, under STYLE as the global *STYLE*
for the whole run. Stop the WM, then the saver (when there is one), afterwards."
  (with-saved-values (*style*)
    (setf *style* style)
    (multiple-value-bind (wm saver) (funcall start)
      (unwind-protect (funcall function wm saver)
        (stop)
        (when saver
          (stop-saver saver))))))

(defun call-with-restored-orrery (function display path session delay style)
  "Call FUNCTION with the WM and the saver START-RESTORED makes for PATH and
SESSION on DISPLAY (the saver is NIL when PATH is), under STYLE as the global
*STYLE* for the whole run. The hold is left on: FUNCTION releases it, as main
does once its init file has loaded. Stop the WM, then the saver, afterwards."
  (call-with-started-orrery
   (lambda () (start-restored path session :display display :delay delay))
   function :style style))

(defmacro with-restored-orrery (((wm saver) display path
                                 &key (session '*saved-session*) (delay 0.05)
                                   (style '(make-style)))
                                &body body)
  "Run BODY with WM and SAVER bound as CALL-WITH-RESTORED-ORRERY gives them, for
the state file at PATH, written for SESSION and saved with DELAY seconds of
quiet, with orrery on DISPLAY under STYLE (default: the zero style). The hold is
on until BODY calls RELEASE-RESTORE-HOLD."
  `(call-with-restored-orrery (lambda (,wm ,saver)
                                (declare (ignorable ,wm ,saver))
                                ,@body)
                              ,display ,path ,session ,delay ,style))
