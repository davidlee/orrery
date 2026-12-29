;;;; Locking on a real river, with lockers that lock nothing: stand-ins on a PATH
;;;; that holds nothing else, so the user's desktop is never reached.

(in-package #:orrery/tests)

(def-suite* lock-headless :in :integration)

(test a-silent-noctalia-falls-back-to-one-locker
  "A press, a noctalia that succeeds and locks nothing, and a swaylock that ends
without locking: one fallback, to the test river's display, and then the warning.
Only river shows that the chain runs with no event but orrery's own wakes, so
nothing is asked of the WM between the press and the message."
  (with-saved-values (*root-keymap* *message-seconds* *lock-wait*)
    (setf *root-keymap* (test-keymap "Super+p" 'lock-session)
          *message-seconds* 1/4
          *lock-wait* 1/2)
    (with-session (display)
      (wait-for-seat)
      (let* ((path (path-holding))
             (ran (format nil "~A/ran" path))
             (before (live-children)))
        (write-line-script (format nil "~A/noctalia" path) ran "noctalia \"$@\"")
        (write-line-script (format nil "~A/swaylock" path) ran
                           "swaylock \"$WAYLAND_DISPLAY\" \"$@\"")
        ;; what types the key
        (link-program "env" path)
        (link-program "wtype" path)
        (with-environment-variable ("PATH" path)
          (unwind-protect
               (call-watching-message
                (lambda (shown gone seen)
                  (declare (ignore gone))
                  (press display "Super+p")
                  (is-true (sb-thread:wait-on-semaphore shown :timeout 5) "no message surface")
                  (is (equal "Lock unconfirmed" (car (funcall seen))))
                  (await-children before)
                  (is (equal (list "noctalia msg session lock"
                                   (format nil "swaylock ~A" display))
                             (uiop:read-file-lines ran)))))
            ;; a time still to come up after a failure must not look for a locker
            ;; on the PATH that is restored here
            (in-wm (setf (orrery.wm::wm-lock-attempt *wm*) nil))))))))
