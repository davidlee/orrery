(in-package #:orrery/tests)

;;; Headless mode tests (SL-006): prefix keys, cancel keys, eating, and the
;;; modifiers_update check (ASM-001).

(def-suite* modes :in :integration)

;;; The gesture argument builder: one wtype run per gesture, with no river.

(test gesture-arguments-build-one-wtype-run
  (is (equal '("-s" "100" "-M" "logo" "-k" "Tab" "-m" "logo")
             (gesture-arguments '((:hold "Super") (:key "Tab") (:release "Super")))))
  (signals error (gesture-arguments '((:hold "Hyper") (:key "Tab"))))
  (is (equal '((:hold "Super") (:hold "Shift") (:key "q")
               (:release "Shift") (:release "Super"))
             (key-string-steps "Super+Shift+q")))
  (is (equal '("-s" "100" "-k" "q")
             (gesture-arguments (key-string-steps "q")))))

;;; The rows below build their own keymaps and set *CANCEL-KEYS* to F12 and
;;; Ctrl+F12, all globally through WITH-SAVED-VALUES around WITH-SESSION: the
;;; WM thread sees only global values. Each row keeps a control that turns a
;;; dropped first key into a failure, and asserts an absence only after a later
;;; positive event.

(test prefix-key
  "A prefix key enters a one-shot mode; its bound key runs once, the seat is
back at root, and the next key reaches the window."
  (with-saved-values (*root-keymap* *test-keymap* *cancel-keys*)
    (setf *root-keymap* (test-keymap "Super+p" '*test-keymap*)
          *test-keymap* (test-keymap "a" 'record-other)
          *cancel-keys* (test-cancel-keys))
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window)))
        (with-recordings
          (press display "Super+p")
          (await-mode '*test-keymap*)
          (press display "a")
          (is-true (await-marks 1) "the mode's key never ran; marks ~S" (marks))
          (is (equal '(:other) (marks)))
          (await-root)
          (type-line display "b")
          (await-text file "b")
          (is-false (search "a" (typed-text file))
                    "the mode's key reached the window: ~S" (typed-text file)))))))

(test cancel-keys
  "F12 and Ctrl+F12, the global *CANCEL-KEYS*, each leave a sticky mode, and a
root-bound key then runs. The Ctrl+F12 pass's mode binds bare F12 to a command
that stays in the mode, so only Ctrl+F12 itself leaves it. Set with SETF inside
WITH-SAVED-VALUES, never LET: the WM thread sees only global values (RV-023
F-9)."
  (with-saved-values (*root-keymap* *test-sticky-keymap* *cancel-keys*)
    (setf *root-keymap* (test-keymap "Super+p" '*test-sticky-keymap* "r" 'record-other)
          *test-sticky-keymap* (empty-keymap :exit :sticky)
          *cancel-keys* (test-cancel-keys))
    (with-session (display)
      (wait-for-seat)
      (with-recordings
        (loop for (key sticky-keymap)
                in `(("F12" ,(empty-keymap :exit :sticky))
                     ("Ctrl+F12" ,(keymap-bind (empty-keymap :exit :sticky)
                                               (parse-key "F12") 'record-context)))
              for count from 1
              do (setf *test-sticky-keymap* sticky-keymap)
                 (press display "Super+p")
                 (await-mode '*test-sticky-keymap*)
                 (press display key)
                 (await-root)
                 ;; In the sticky mode r is unbound and would be eaten.
                 (press display "r")
                 (is-true (await-marks count)
                          "r did not run after ~A; marks ~S" key (marks))
                 (is (equal (make-list count :initial-element :other) (marks))
                     "after ~A, expected only r's marks, got ~S" key (marks)))))))

(test unbound-key-eaten
  "In a mode, river eats a key the mode does not bind: typed between two bound
keys in one gesture, river reports it eaten and it never reaches the window."
  (with-saved-values (*root-keymap* *test-sticky-keymap* *cancel-keys*)
    (setf *root-keymap* (test-keymap "Super+p" '*test-sticky-keymap*)
          *test-sticky-keymap* (keymap-bind (empty-keymap :exit :sticky)
                                            (parse-key "a") 'record-other)
          *cancel-keys* (test-cancel-keys))
    (with-session (display)
      (wait-for-seat)
      (let ((file (spawn-recording-window)))
        (with-recordings
          (press display "Super+p")
          (await-mode '*test-sticky-keymap*)
          (with-observer
            ;; Both bound presses running shows no first key was dropped, and
            ;; one key eaten shows u arrived between them, with eating armed
            ;; again after the first.
            (gesture display '((:key "a") (:key "u") (:key "a")))
            (is-true (await-marks 2) "the bound key did not run twice; marks ~S" (marks))
            (is-eventually (= 1 (observed #'observer-eaten-count))
                           "river did not report u eaten; eaten count ~S"
                           (observed #'observer-eaten-count))
            (press display "F12")
            (await-root)
            (type-line display "z")
            (await-text file "z")
            (is-false (search "u" (typed-text file))
                      "the unbound key reached the window: ~S" (typed-text file))))))))

;;; ASM-001: river sends modifiers_update for modifiers wtype -m releases. The
;;; trait is set outside WITH-SESSION so Super is watched from the first manage
;;; sequence, before it is held.

(defun enter-test-release-keymap ()
  "A command for tests: enter *TEST-RELEASE-KEYMAP*, then note the keymap the
seat is in (RECORD-MODE)."
  (enter-keymap '*test-release-keymap*)
  (record-mode))

(defparameter *super-tap-steps* '((:hold "Super") (:key "x") (:release "Super"))
  "The gesture of the ASM-001 rows: Super held, x typed, Super released.")

(test wtype-modifiers-update
  "Super+x enters an on-release mode, river reports Super down and up while
it is watched, and the seat is back at root after the release (ASM-001)."
  (with-entered-keymap ('enter-test-release-keymap '*test-release-keymap*)
    (with-saved-values (*root-keymap* *test-release-keymap* *cancel-keys*)
      (setf *root-keymap* (test-keymap "Super+x" 'enter-test-release-keymap)
            *test-release-keymap* (empty-keymap :exit '(:release "Super"))
            *cancel-keys* (test-cancel-keys))
      (with-session (display)
        (wait-for-seat)
        (await-watched *super*)
        (with-recordings
          (with-observer
            (gesture display *super-tap-steps*)
            (is-true (await-marks 1) "Super+x never ran; marks ~S" (marks))
            (is (equal '((:mode *test-release-keymap*)) (marks))
                "Super+x did not enter the on-release mode; marks ~S" (marks))
            (is-eventually (equal (list 0 *super*) (observed #'observer-modifiers))
                           "river sent no Super down and up; observed-modifiers ~S"
                           (observed #'observer-modifiers))
            (await-root)))))))

(test wtype-modifiers-update-control
  "With nothing watched, the same gesture gets no modifiers_update: the
observer records what river sends, not what wtype types."
  (with-saved-values (*root-keymap* *cancel-keys*)
    (setf *root-keymap* (test-keymap "Super+x" 'record-other "y" 'record-other)
          *cancel-keys* (test-cancel-keys))
    (with-session (display)
      (wait-for-seat)
      (await-binding "Super+x")
      (with-recordings
        (with-observer
          (gesture display *super-tap-steps*)
          (is-true (await-marks 1) "Super+x never ran; marks ~S" (marks))
          (press display "y")
          (is-true (await-marks 2) "y never ran; marks ~S" (marks))
          (is (null (observed #'observer-modifiers))
              "river sent modifiers_update with nothing watched: ~S"
              (observed #'observer-modifiers)))))))

;;; Stopping while eating (design § Stopping). An eat request lives on river's
;;; seat, so a stop that leaves it armed costs the next window manager its first
;;; key. Each row stops orrery with eating armed, inside a request observer, and
;;; checks that nothing but the closing manage_finish and the teardown follows
;;; stop. The sticky test mode eats unbound keys and watches no modifiers.

(defmacro with-eating-test-mode (&body body)
  "Run BODY with an empty root keymap, *TEST-STICKY-KEYMAP* an empty sticky
mode, which eats, and the test cancel keys; all set globally and restored
after (WITH-SAVED-VALUES)."
  `(with-saved-values (*root-keymap* *test-sticky-keymap* *cancel-keys*)
     (setf *root-keymap* (test-keymap)
           *test-sticky-keymap* (empty-keymap :exit :sticky)
           *cancel-keys* (test-cancel-keys))
     ,@body))

(defun arm-eating ()
  "Put the primary seat in *TEST-STICKY-KEYMAP* and wait until river has been
asked to eat its next key."
  (in-wm (enter-mode (current-seat) '*test-sticky-keymap*))
  (await-eating))

(defun check-first-key-arrives (display)
  "Start orrery again on DISPLAY and check that the first key typed into a
fresh recording window reaches it: no eat request outlived the last orrery."
  (with-orrery (display)
    (wait-for-seat)
    ;; One sequence more, so a window the last orrery left is in the tree
    ;; before the recording window is looked for beside it.
    (in-wm nil)
    (let ((file (spawn-recording-window)))
      (type-line display "k")
      (await-text file "k"))))

(test stop-while-eating
  "Stopping with eating armed cancels it: a second orrery on the same river
gets the first key typed into a window. The first orrery manages a window, so
the ordinary steps have a focus and sizes to send around the stop, and the
quiet check would see them. Control: the one-sequence stop (mutant M-A) loses
the cancel, so river eats that key."
  (with-eating-test-mode
    (with-headless-river (display)
      (with-session-directory
        (with-quiet-stop-checked
          (with-orrery (display)
            (wait-for-seat)
            (spawn-recording-window)
            (arm-eating)))
        (check-first-key-arrives display)))))

(test stop-while-eating-step-failing
  "As STOP-WHILE-EATING, with RECONCILE-BINDINGS failing in the stop's first
sequence (INJECT-KEYMAP-FAILURE) and its errors skipped: the cancel does not
wait behind the ordinary steps. The seat's mode does not read the root keymap,
so the failure bites only once the stop has returned the seat to root.
Control: the cancel behind reconcile (mutant M-B) is never sent, so river eats
the first key."
  (with-eating-test-mode
    (with-skipped-wm-errors
      (let ((not-a-keymap (make-symbol "NOT-A-KEYMAP")))
        (with-headless-river (display)
          (with-session-directory
            (with-quiet-stop-checked
              (with-orrery (display)
                (wait-for-seat)
                (arm-eating)
                ;; Its restore runs through IN-WM, which a stopped orrery
                ;; cannot answer: the keymap is put back below instead.
                (inject-keymap-failure not-a-keymap)))
            (is-true (skipped-errors) "the injected failure never bit")
            (is (every (lambda (condition) (injected-error-p condition not-a-keymap))
                       (skipped-errors))
                "an error other than the injected one: ~S" (skipped-errors))
            ;; orrery is not running: no WM thread reads it.
            (setf *root-keymap* (test-keymap))
            (check-first-key-arrives display)))))))

(test stop-with-cancel-failing
  "A cancel that fails does not hold up the stop: with the seat's bindings-seat
replaced by NOT-A-PROXY, which no request can be sent on, END-SESSION still
ends in river's finished, and the error is contained, so none reaches
skip-event (skipped-errors stays empty). Control: the cancel's error passed on,
by CANCEL-EATING and LEAVE-FOR-STOP both (mutant M-C), leaves it in
skipped-errors, and finished never comes."
  (with-eating-test-mode
    (with-skipped-wm-errors
      (with-headless-river (display)
        ;; Not NIL: NIL means "not yet made", and reconcile would send a second
        ;; get_seat, which kills the connection.
        (let* ((not-a-proxy (make-symbol "NOT-A-PROXY"))
               (entries
                 (with-quiet-stop-checked
                   (with-observer
                     (with-orrery (display)
                       (wait-for-seat)
                       (arm-eating)
                       (let ((wm (in-wm (setf (seat-xkb-seat (current-seat)) not-a-proxy)
                                        (end-session *wm*)
                                        *wm*)))
                         (is-eventually (observed #'observer-finished)
                                        "river never sent finished")
                         ;; Torn down, so WITH-ORRERY's own stop sends nothing more.
                         (await-wm-thread-end wm))))))
               (cancels (requests-named
                         'xkb-bindings:river-xkb-bindings-seat-v1-cancel-ensure-next-key-eaten
                         entries)))
          ;; The observer records a request before sending it, so the failed
          ;; cancel is in the record, ahead of the stop.
          (is (equal (list not-a-proxy) (mapcar #'second cancels))
              "the stop did not try one cancel, on the stand-in: ~S" cancels)
          (is-true (requests-named 'rwm:river-window-manager-v1-stop
                                   (member (first cancels) entries :test #'eq))
                   "no stop followed the cancel"))
        (is (null (skipped-errors)) "an error reached skip-event: ~S" (skipped-errors))))))
