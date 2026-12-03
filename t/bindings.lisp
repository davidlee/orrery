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

;;; Presses: a bound key runs its command on the WM thread with *seat* bound.
;;; "Records nothing" is only asserted after a later positive event (a sentinel
;;; press that records, or text that reaches a window's file), never a sleep.

(defvar *marks* '()
  "What the commands below ran, newest first. WM thread only.")

(defun record-other ()
  "A command for tests, other than RECORD-SEAT: note that it ran."
  (push :other *marks*))

(defun record-context ()
  "A command for tests: note the thread it ran on and the proxy of *SEAT*."
  (push (list :context sb-thread:*current-thread* (and *seat* (seat-proxy *seat*)))
        *marks*))

(defun fail-command ()
  "A command for tests that signals an error."
  (error "orrery test: this command always fails"))

(defun marks ()
  "What RECORD-OTHER and RECORD-CONTEXT noted, oldest first."
  (in-wm (reverse *marks*)))

(defmacro with-recordings (&body body)
  "Run BODY with nothing recorded by any recording command. Inside WITH-SESSION."
  `(with-recording
     (in-wm (setf *marks* '()))
     ,@body))

(defun current-seat-proxy ()
  (in-wm (seat-proxy (current-seat))))

(defun bind-and-wait (key-string command)
  "Bind KEY-STRING to COMMAND and wait until the seat holds its binding object."
  (bind key-string command)
  (is-true (wait-for (lambda () (binding-object-p (seat-binding key-string))))
           "no binding object for ~A after bind, got ~S"
           key-string (seat-binding key-string)))

(defun await-recorded (count)
  "Wait until RECORD-SEAT has recorded COUNT times; true if it did."
  (wait-for (lambda () (= count (length (recorded-seats))))))

(defun await-marks (count)
  "Wait until the other recording commands have noted COUNT times."
  (wait-for (lambda () (= count (length (marks))))))

(defun await-text (file text)
  "Wait until FILE contains TEXT; fail the test if it never does."
  (is-true (wait-for (lambda () (search text (typed-text file))))
           "~S never reached the file, which holds ~S" text (typed-text file)))

(test bound-key-runs-command
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window))
            (proxy (current-seat-proxy)))
        (bind-and-wait "x" 'record-seat)
        (bind-and-wait "t" 'record-context)
        (with-recordings
          ;; focus: unbound text reaches the window
          (type-line display "y")
          (await-text file "y")
          ;; x is bound with no modifier, so its text would reach the file if
          ;; it were not grabbed
          (press display "x")
          (is-true (await-recorded 1) "x recorded ~S, not once" (recorded-seats))
          (press display "t")
          (is-true (await-marks 1) "t noted ~S, not once" (marks))
          ;; a later positive event: unbound text reaches the file
          (type-line display "z")
          (await-text file "z")
          (is (not (search "x" (typed-text file)))
              "the bound key reached the window: ~S" (typed-text file))
          (is (equal (list proxy) (recorded-seats))
              "recorded ~S, expected exactly one press of x for ~S"
              (recorded-seats) proxy)
          (destructuring-bind (&optional tag thread seat-proxy) (first (marks))
            (is (eq :context tag) "no context noted: ~S" (marks))
            (is (eq (wm-thread *wm*) thread)
                "the command ran on ~S, not the WM thread" thread)
            (is (eq proxy seat-proxy)
                "*seat* held proxy ~S, expected ~S" seat-proxy proxy)))))))

(test modifiers-must-match
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window)))
        (bind-and-wait "Super+x" 'record-seat)
        (with-recordings
          ;; plain x is not Super+x: it reaches the window, and records nothing
          (type-line display "x")
          (await-text file "x")
          (press display "Super+x")
          (is-true (await-recorded 1)
                   "Super+x recorded ~S, not once" (recorded-seats))
          ;; the earlier plain x ran before this positive event
          (is (equal (list (current-seat-proxy)) (recorded-seats))
              "recorded ~S after x and Super+x" (recorded-seats)))))))

(test rebind-takes-effect-at-once
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+x" 'record-seat)
      (with-recordings
        (let ((before (seat-binding "Super+x")))
          (press display "Super+x")
          (is-true (await-recorded 1) "the first press recorded ~S" (recorded-seats))
          (bind "Super+x" 'record-other)
          (is (eq before (seat-binding "Super+x"))
              "rebinding replaced the binding object: ~S then ~S"
              before (seat-binding "Super+x"))
          (press display "Super+x")
          (is-true (await-marks 1) "the new command noted ~S, not once" (marks))
          (is (equal '(:other) (marks)) "the new command noted ~S" (marks))
          (is (= 1 (length (recorded-seats)))
              "the old command ran again: ~S" (recorded-seats)))))))

(test unbind-stops-key
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window)))
        ;; x is bound with no modifier, so once unbound its text reaches the
        ;; window: that text is the positive event proving the press arrived
        (bind-and-wait "x" 'record-seat)
        (with-recordings
          (press display "x")
          (is-true (await-recorded 1) "the bound key recorded ~S" (recorded-seats))
          (unbind "x")
          (is-true (wait-for (lambda () (null (seat-binding "x"))))
                   "the seat still holds ~S after unbind" (seat-binding "x"))
          (type-line display "x")
          (await-text file "x")
          (is (= 1 (length (recorded-seats)))
              "the unbound key still recorded: ~S" (recorded-seats)))))))

(test failing-command-is-contained
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+e" 'fail-command)
      (bind-and-wait "Super+x" 'record-seat)
      (with-recordings
        (press display "Super+e")
        (press display "Super+x")
        (is-true (await-recorded 1)
                 "the press after the failing command recorded ~S" (recorded-seats))
        (is (eq :alive (in-wm :alive))
            "the WM did not answer after the failing command")))))

(test shift-binding-fires
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+Shift+q" 'record-seat)
      (with-recordings
        (press display "Super+Shift+q")
        (is-true (await-recorded 1)
                 "Super+Shift+q recorded ~S, not once" (recorded-seats))
        (is (equal (list (current-seat-proxy)) (recorded-seats))
            "recorded ~S" (recorded-seats))))))
