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

;;; Binding objects: reconciliation makes river's view of a seat match its
;;; keymap, and the REPL API (bind, unbind) drives it.

(defun seat-binding (key-string)
  "The river-xkb-binding-v1 the current seat holds for KEY-STRING, or NIL."
  (in-wm (let ((seat (current-seat)))
           (and seat (gethash (parse-key key-string) (seat-bindings seat))))))

(defun seat-binding-count ()
  "How many binding objects the current seat holds, or NIL without a seat."
  (in-wm (let ((seat (current-seat)))
           (and seat (hash-table-count (seat-bindings seat))))))

(defun binding-object-p (object)
  "True when OBJECT is a river-xkb-binding-v1 proxy."
  (typep object
         'com.andrewsoutar.cl-wayland-client.protocol/stable/river-xkb-bindings-v1:river-xkb-binding-v1))

(defun wait-for-seat ()
  "Wait until the WM has a seat; fail the test if none arrives."
  (is-true (wait-for (lambda () (in-wm (current-seat))))
           "river announced no seat"))

(test bind-creates-binding-object
  (with-saved-root-keymap
    (with-session (display)
      (declare (ignore display))
      (wait-for-seat)
      (bind "Super+x" 'record-seat)
      (is-true (wait-for (lambda () (binding-object-p (seat-binding "Super+x"))))
               "no binding object after bind, got ~S" (seat-binding "Super+x"))
      (let ((remembered (seat-binding "Super+x")))
        (bind "Super+x" 'other-command)
        (is (eq remembered (seat-binding "Super+x"))
            "rebinding replaced the binding object: ~S then ~S"
            remembered (seat-binding "Super+x")))
      (unbind "Super+x")
      (is-true (wait-for (lambda () (null (seat-binding "Super+x"))))
               "the seat still holds a binding object after unbind: ~S"
               (seat-binding "Super+x"))
      (is (eql 0 (seat-binding-count))
          "expected no binding objects, got ~S" (seat-binding-count)))))

(test invalid-key-raises-in-caller
  (with-saved-root-keymap
    (with-session (display)
      (declare (ignore display))
      (let ((before (in-wm (symbol-value '*root-keymap*))))
        (signals invalid-key (bind "Super+Retrun" 'record-seat))
        (is (eq before (in-wm (symbol-value '*root-keymap*)))
            "an invalid key changed the root keymap")
        (is (eq :alive (in-wm :alive))
            "the WM did not answer after the invalid key")))))

(test keymap-survives-restart
  (with-saved-root-keymap
    (with-headless-river (display)
      (with-orrery (display)
        (wait-for-seat)
        (bind "Super+x" 'record-seat)
        (is-true (wait-for (lambda () (binding-object-p (seat-binding "Super+x"))))
                 "no binding object for Super+x in the first run"))
      (is (null *wm*) "fixture: orrery is still running after stop")
      (bind "Super+y" 'record-seat)
      (with-orrery (display)
        (is-true (wait-for (lambda () (in-wm (current-seat))))
                 "the second WM never got a seat: river did not announce one ~
                  after a reconnect (the EX-5 assumption)")
        (is-true (wait-for (lambda ()
                             (and (binding-object-p (seat-binding "Super+x"))
                                  (binding-object-p (seat-binding "Super+y")))))
                 "after restart the seat holds ~S for Super+x and ~S for Super+y"
                 (seat-binding "Super+x") (seat-binding "Super+y"))))))

(test bind-runs-on-the-wm-thread
  "ADR-002: with orrery running, a keymap update from another thread runs on
the WM thread, and a bind made on the WM thread itself (as a command would)
takes effect without waiting on the mailbox."
  (with-saved-root-keymap
    (with-session (display)
      (declare (ignore display))
      (wait-for-seat)
      (let ((seen nil))
        (update-keymap '*root-keymap*
                       (lambda (keymap)
                         (setf seen sb-thread:*current-thread*)
                         keymap))
        (is (eq (wm-thread *wm*) seen)
            "the update ran on ~S, not the WM thread" seen))
      (in-wm (bind "Super+z" 'record-seat))
      (is-true (wait-for (lambda () (binding-object-p (seat-binding "Super+z"))))
               "no binding object after a bind on the WM thread"))))
