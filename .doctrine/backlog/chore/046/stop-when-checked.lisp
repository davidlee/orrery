;;;; Load this in the REPL of the old orrery, with to-format-8 READY (CHR-046).
;;;; The new orrery takes every restored window as started; a window that has
;;;; reported no size may not be. When there is one it is named and nothing is
;;;; stopped; otherwise the windows are written down and orrery stops, in one
;;;; message to the WM thread, so that none arrives in between. Nothing is stopped
;;;; either while the script does not wait for this orrery, or before the promotion
;;;; has ended.
(let* ((path (format nil "~A/orrery-~A.state.checked" (uiop:getenv "XDG_RUNTIME_DIR")
                     (uiop:getenv "WAYLAND_DISPLAY")))
       (ready (and (probe-file path) (ignore-errors (uiop:read-file-form path))))
       (stable (and (consp ready) (eql (sb-posix:getpid) (first ready)) (second ready))))
  (flet ((promoted-p ()
           (and (search "+restart-state-format+ 8"
                        (uiop:read-file-string (format nil "~A/src/model/restart-state.lisp" stable)))
                (not (probe-file (format nil "~A/../promote.lock" stable)))))
         (described (window)
           (format nil "~S (@~A), in ~:[no context~;~:*~{~A~^, ~}~]"
                   (orrery.wm::window-label window) (orrery.wm::window-id window)
                   (loop for context in (orrery.wm::window-contexts orrery.wm::*wm* window)
                         collect (format nil "~(~A~) ~@[~S ~]@~A" (orrery.wm::context-role context)
                                         (orrery.wm::context-name context)
                                         (orrery.wm::context-id context)))))
         (check-and-stop ()
           (let* ((windows (remove-if #'orrery.wm::window-closed-p
                                      (orrery.wm::wm-windows orrery.wm::*wm*)))
                  (unstarted (remove-if #'plusp windows :key #'orrery.wm::window-width)))
             (if unstarted
                 (values "NOT STOPPED: show each of these until it is drawn, then load this again:"
                         unstarted)
                 (progn
                   (with-open-file (stream path :direction :output :if-exists :supersede)
                     (with-standard-io-syntax
                       (print (remove nil (mapcar #'orrery.wm::window-identifier windows)) stream)))
                   (orrery:stop)
                   (format nil "~D windows checked; orrery stops." (length windows)))))))
    (multiple-value-bind (answer unstarted)
        (cond ((null stable) "NOT STOPPED: to-format-8 is not READY for this orrery.")
              ((not (promoted-p)) (format nil "NOT STOPPED: the promotion of ~A has not ended." stable))
              (t (orrery:call-in-wm #'check-and-stop)))
      (format t "~&~A~{~%  ~A~}~%" answer
              (and unstarted (orrery:call-in-wm (lambda () (mapcar #'described unstarted))))))))
