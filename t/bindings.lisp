(in-package #:orrery/tests)

(def-suite* bindings :in :integration)

;;; Keys are typed with wtype; what happened to them is read back from the
;;; windows themselves, so these tests see keyboard focus as a client does.

(test unbound-text-reaches-newest-window
  (with-session (display)
    (flet ((sized-p ()
             (in-wm (and (= 2 (length (wm-windows *wm*)))
                         (every (lambda (window)
                                  (and (plusp (window-width window))
                                       (plusp (window-height window))))
                                (wm-windows *wm*))))))
      (let ((older (spawn-recording-window))
            (newest (spawn-recording-window)))
        (is-true (wait-for #'sized-p)
                 "the two windows never took a size: ~S"
                 (in-wm (mapcar (lambda (window)
                                  (list (window-width window) (window-height window)))
                                (wm-windows *wm*))))
        (type-line display "x")
        (is-true (wait-for (lambda () (search "x" (typed-text newest))))
                 "the newest window got no text. Older: ~S Newest: ~S"
                 (typed-text older) (typed-text newest))
        (is (string= "" (typed-text older))
            "the older window got the text. Older: ~S Newest: ~S"
            (typed-text older) (typed-text newest))))))

(test call-in-wm-resignals-error
  (with-session (display)
    (declare (ignore display))
    (let ((condition (handler-case
                         (progn (call-in-wm (lambda () (error "boom"))) nil)
                       (error (condition) condition))))
      (is-true condition "call-in-wm did not signal the error in the caller")
      (is (search "boom" (princ-to-string condition))
          "the condition ~S does not mention boom" condition)
      (is (eq :alive (in-wm :alive))
          "the WM did not answer call-in-wm after the error"))))

(test recording-command-records-seat
  (with-session (display)
    (declare (ignore display))
    (let ((proxy (wait-for (lambda () (in-wm (let ((seat (current-seat)))
                                               (and seat (seat-proxy seat))))))))
      (is-true proxy "river announced no seat")
      (with-recording
        (in-wm (let ((*seat* (current-seat))) (record-seat)))
        (is (equal (list proxy) (recorded-seats)))))))
