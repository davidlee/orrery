(in-package #:orrery/tests)

;;; A headless river to drive orrery against: no window on the desktop, and
;;; its own Wayland socket, which the init command writes to a file.

(defun wait-for (thunk &key (timeout 10) (interval 0.05))
  "Call THUNK until it returns true or TIMEOUT seconds pass. Return its value."
  (loop with deadline = (+ (get-internal-real-time)
                           (* timeout internal-time-units-per-second))
        for value = (funcall thunk)
        until (or value (> (get-internal-real-time) deadline))
        do (sleep interval)
        finally (return value)))

(defun launch-headless-river (socket-file log-file)
  (uiop:launch-program
   (list "env" "-u" "WAYLAND_DISPLAY" "-u" "DISPLAY"
         "WLR_BACKENDS=headless" "WLR_RENDERER=pixman"
         "river" "-no-xwayland" "-log-level" "info"
         "-c" (format nil "printf %s \"$WAYLAND_DISPLAY\" > '~A'"
                      (uiop:native-namestring socket-file)))
   :output log-file :error-output :output :if-output-exists :supersede))

(defun call-with-headless-river (function)
  "Call FUNCTION with the Wayland display name of a fresh headless river."
  (uiop:with-temporary-file (:pathname socket-file)
    (let* ((log-file (uiop:tmpize-pathname
                      (uiop:merge-pathnames* "orrery-river.log" (uiop:temporary-directory))))
           (river (launch-headless-river socket-file log-file)))
      (unwind-protect
           (let ((display (wait-for (lambda ()
                                      (let ((name (uiop:read-file-string socket-file)))
                                        (and (plusp (length name)) name))))))
             (unless display
               (error "Headless river did not start; see ~A" log-file))
             (funcall function display))
        (uiop:terminate-process river)
        (uiop:wait-process river)))))

(defmacro with-headless-river ((display) &body body)
  `(call-with-headless-river (lambda (,display) ,@body)))

(defmacro with-orrery ((display) &body body)
  "Run BODY with orrery managing DISPLAY."
  `(progn
     (start :display ,display)
     (unwind-protect (progn ,@body)
       (stop))))
