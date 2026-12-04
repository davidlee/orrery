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
