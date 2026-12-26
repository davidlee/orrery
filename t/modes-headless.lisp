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
ends in river's finished, and the error is contained and reported, so none
reaches skip-event (skipped-errors stays empty, contained-errors holds it).
Control: the cancel's error passed on, by CANCEL-EATING and LEAVE-FOR-STOP
both (mutant M-C), leaves it in skipped-errors, and finished never comes."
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
        (is (null (skipped-errors)) "an error reached skip-event: ~S" (skipped-errors))
        (is-true (contained-errors) "the cancel's failure was not reported")))))

;;; The switcher and passthrough (design § The switcher, § Passthrough mode).
;;; The keymaps are the test's own, built with DEFKEYMAP in the shipped shapes;
;;; the shipped ones are never read. The rows set *SWITCHER-KEYMAP* and
;;; *CANCEL-KEYS* globally through WITH-SAVED-VALUES.

(defkeymap (*test-switcher-keymap* :exit (:release "Super"))
  ("Super+Tab" switch-next)
  ("Super+Shift+Tab" switch-previous))

(defkeymap (*test-passthrough-keymap* :exit :sticky :cancel nil :eat nil)
  ("Super+F9" leave-keymap))

(defun enter-test-switcher ()
  "A command for tests: SWITCH-WINDOW, then note the keymap the seat is in
\(RECORD-MODE). The note shows a dropped first Tab: nothing entered, no mark."
  (switch-window)
  (record-mode))

(defmacro with-switcher-on-super-tab (&body body)
  "Run BODY with Super+Tab at root running ENTER-TEST-SWITCHER, declared to enter
*SWITCHER-KEYMAP*, and *TEST-SWITCHER-KEYMAP* as the switcher (WITH-TEST-SWITCHER)."
  `(with-entered-keymap ('enter-test-switcher '*switcher-keymap*)
     (with-test-switcher (:root (test-keymap "Super+Tab" 'enter-test-switcher)
                          :switcher *test-switcher-keymap*)
       ,@body)))

(defun seat-focus-and-history ()
  "The primary seat's focus and focus history, as a list (focus history)."
  (in-wm (let ((seat (current-seat))
               (cell (presented-cell)))
           (list (seat-focus seat cell) (seat-focus-history seat cell)))))

(defun run-switcher-gesture (display steps &key (entry-modes '(*switcher-keymap*)))
  "Type STEPS, then wait until the switcher was entered (its mark) and the seat
is back at root; return the seat's focus and history, now stored (the pending
switch is gone). A dropped first Tab fails at the mark. ENTRY-MODES are the
modes the one mark may show: a fast tap can commit inside SWITCH-WINDOW, so
the mark is then *ROOT-KEYMAP*; a gesture whose release is separated from the
Tab (cancel) keeps the strict default."
  (with-recordings
    (gesture display steps)
    (is-true (await-marks 1) "the switcher was never entered; marks ~S" (marks))
    (is (and (null (cdr (marks)))
             (eq :mode (car (first (marks))))
             (member (second (first (marks))) entry-modes))
        "Super+Tab did not enter the switcher; marks ~S" (marks))
    (await-root)
    (is (null (in-wm (seat-switch (current-seat)))) "a pending switch outlived the mode")
    (seat-focus-and-history)))

(defun check-types-only-into (display file others)
  "Type z, wait for it in FILE, and check it reached none of OTHERS' files."
  (type-line display "z")
  (await-text file "z")
  (dolist (other others)
    (is-false (search "z" (typed-text other))
              "text reached a window that does not have the focus: ~S" (typed-text other))))

(test switcher-commit
  "Super held, Tab, Tab, Super released: the third window in the focus history
\(a of c b a) has the focus, is stored first, and gets the text typed next.
Control: SWITCHER-COMMIT-CONTROL, one Tab."
  (with-switcher-on-super-tab
    (with-session (display)
      (wait-for-seat)
      (await-binding "Super+Tab")
      (destructuring-bind ((a-file . a) (b-file . b) (c-file . c)) (spawn-recording-windows 3)
        (is (equal (list c (list c b a)) (seat-focus-and-history)))
        (destructuring-bind (focus history)
            (run-switcher-gesture display '((:hold "Super") (:key "Tab") (:key "Tab")
                                            (:release "Super"))
                                  :entry-modes '(*switcher-keymap* *root-keymap*))
          (is (eq a focus) "the second Tab did not reach the third window")
          (is (equal (list a c b) history) "history after the commit: ~S" history))
        (check-types-only-into display a-file (list b-file c-file))))))

(test switcher-commit-control
  "One Tab commits the second window in the history: a second Tab that never
arrived cannot pass SWITCHER-COMMIT, and this row shows one Tab alone stops at b."
  (with-switcher-on-super-tab
    (with-session (display)
      (wait-for-seat)
      (await-binding "Super+Tab")
      (destructuring-bind ((a-file . a) (b-file . b) (c-file . c)) (spawn-recording-windows 3)
        (destructuring-bind (focus history)
            (run-switcher-gesture display '((:hold "Super") (:key "Tab") (:release "Super"))
                                  :entry-modes '(*switcher-keymap* *root-keymap*))
          (is (eq b focus) "one Tab did not reach the second window")
          (is (equal (list b c a) history) "history after the commit: ~S" history))
        (check-types-only-into display b-file (list a-file c-file))))))

(test switcher-cancel
  "Super held, Tab, Super+F12 (the test cancel key the mode injects, held bit
ORed in), Super released: the switch is discarded, the focus and the stored
history are as before, and text goes to the window that had the focus."
  (with-switcher-on-super-tab
    ;; The injected cancel is Super+F12 and not Escape: pure, on the test's own keymap.
    (let ((injected (keymap-with-cancel-keys *test-switcher-keymap* (test-cancel-keys)
                                             'leave-keymap)))
      (is (eq 'leave-keymap (keymap-lookup injected (parse-key "Super+F12"))))
      (is (null (keymap-lookup injected (parse-key "Super+Escape")))))
    (with-session (display)
      (wait-for-seat)
      (await-binding "Super+Tab")
      (destructuring-bind ((a-file . a) (b-file . b) (c-file . c)) (spawn-recording-windows 3)
        (destructuring-bind (focus history)
            (run-switcher-gesture display '((:hold "Super") (:key "Tab") (:key "F12")
                                            (:release "Super")))
          (is (eq c focus) "the cancel did not restore the focus")
          (is (equal (list c b a) history) "the cancel changed the history: ~S" history))
        (check-types-only-into display c-file (list a-file b-file))))))

(defkeymap (*test-reach-keymap* :exit (:release "Super" "Alt"))
  ("Super+Alt+Left" reach-left)
  ("Super+Alt+Right" reach-right)
  ("Super+Alt+Up" reach-up)
  ("Super+Alt+Down" reach-down))

(test reach-releases-onto-a-minimised-window
  "Super+Alt+Left, onto a minimised window's bar and then released, leaves that
window restored and holding the keyboard: river delivers the release and the
focus. The row waits for the focus event, not for a time."
  (with-saved-values (*default-rule*)
    (setf *default-rule* 'share-h)
    (with-test-switcher (:root (test-keymap "Super+Alt+Left" 'reach-left)
                         :reach *test-reach-keymap*)
      (with-session (display (chrome-test-style))
        (wait-for-seat)
        (await-binding "Super+Alt+Left")
        (destructuring-bind ((a-file . a) (b-file . b))
            (spawn-recording-windows 2)
          (await-plan-sizes)
          (in-wm (minimise-item *wm* (presented-cell) a))
          (is-eventually (and (member a (in-wm (cell-suppressed-windows
                                                (presented-cell))))
                              (eq b (in-wm (seat-focus (current-seat)
                                                       (presented-cell)))))
                         "a is not minimised with the focus still on b: suppressed ~S, focus ~S"
                         (in-wm (cell-suppressed-windows (presented-cell)))
                         (in-wm (seat-focus (current-seat) (presented-cell))))
          (gesture display '((:hold "Super") (:hold "Alt") (:key "Left")
                             (:release "Alt") (:release "Super")))
          (is-eventually (eq a (in-wm (seat-focus (current-seat)
                                                  (presented-cell))))
                         "the release left the focus on ~S, not the minimised window"
                         (in-wm (seat-focus (current-seat) (presented-cell))))
          (await-root)
          (is (null (in-wm (seat-pending (current-seat))))
              "a gesture is still pending after the release")
          (is (null (in-wm (cell-suppressed-windows (presented-cell))))
              "the window is still suppressed: ~S"
              (in-wm (cell-suppressed-windows (presented-cell))))
          (check-types-only-into display a-file (list b-file)))))))

(test passthrough
  "From root, a toggle key enters a sticky mode built with no cancel keys and no
eating: the seat holds one binding object, the toggle; a root-bound key does not
fire; text reaches the window, a text key set as *CANCEL-KEYS* included, which
neither leaves the mode nor is eaten; the toggle leaves, and the root key fires
again. Control (step 1, step 4): the same root key fires at root."
  (with-saved-values (*root-keymap* *cancel-keys*)
    (setf *root-keymap* (test-keymap "Super+F9" '*test-passthrough-keymap*
                                     "Super+u" 'record-other)
          *cancel-keys* (list (parse-key "q")))
    (with-session (display)
      (wait-for-seat)
      (await-binding "Super+u")
      (let ((file (spawn-recording-window)))
        (with-recordings
          (press display "Super+u")
          (is-true (await-marks 1) "Super+u did not fire at root; marks ~S" (marks))
          (press display "Super+F9")
          (await-mode '*test-passthrough-keymap*)
          (is-eventually (and (= 1 (seat-binding-count))
                              (binding-object-p (seat-binding "Super+F9"))
                              (null (seat-binding "Super+u")))
                         "the seat does not hold the toggle alone; it holds ~D binding~:P"
                         (seat-binding-count))
          (press display "Super+u")
          (type-line display "q")
          (await-text file "q")
          (is (equal '(:other) (marks)) "a root key fired in passthrough: ~S" (marks))
          (is (eq '*test-passthrough-keymap* (current-seat-keymap))
              "the text key left passthrough")
          (is (= 1 (seat-binding-count)))
          (press display "Super+F9")
          (await-root)
          (await-binding "Super+u")
          (press display "Super+u")
          (is-true (await-marks 2) "Super+u did not fire again at root; marks ~S" (marks)))))))
