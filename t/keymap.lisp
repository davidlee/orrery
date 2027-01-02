;;;; Keymaps: immutable values from keys to targets, and target kinds.

(in-package #:orrery/tests)

(def-suite* keymap :in :unit)

(test bind-then-lookup
  (let* ((km (empty-keymap))
         (key (parse-key "Super+Return"))
         (bound (keymap-bind km key 'spawn-terminal)))
    (is (keymap-p km))
    (is (keymap-p bound))
    (is (eq 'spawn-terminal (keymap-lookup bound key)))
    (is (eq 'spawn-terminal (keymap-lookup bound (parse-key "Super+Return"))))
    (is (null (keymap-lookup bound (parse-key "Super+x"))))
    (is (null (keymap-lookup km key)))
    (is (equalp (list key) (keymap-keys bound)))
    (is (= 1 (length (keymap-keys bound))))))

(test bind-replaces-target
  (let* ((km (empty-keymap))
         (first-key (parse-key "Super+a"))
         (second-key (parse-key "Super+b"))
         (two (keymap-bind (keymap-bind km first-key 'one) second-key 'two))
         (rebound (keymap-bind two (parse-key "Super+a") 'three)))
    (is (eq 'three (keymap-lookup rebound first-key)))
    (is (eq 'two (keymap-lookup rebound second-key)))
    (is (= 2 (length (keymap-keys rebound))))
    ;; replaces in place: one entry for the key, in its original position (D3)
    (is (equalp (list first-key second-key) (keymap-keys rebound)))
    ;; the keymap passed in is untouched (C-28)
    (is (eq 'one (keymap-lookup two first-key)))
    (is (equalp (list first-key second-key) (keymap-keys two)))))

(test unbind-removes-and-is-idempotent
  (let* ((km (empty-keymap))
         (a (parse-key "Super+a"))
         (b (parse-key "Super+b"))
         (bound (keymap-bind (keymap-bind km a 'one) b 'two))
         (unbound (keymap-unbind bound (parse-key "Super+a")))
         (again (keymap-unbind unbound (parse-key "Super+a"))))
    (is (null (keymap-lookup unbound a)))
    (is (eq 'two (keymap-lookup unbound b)))
    (is (equalp (list b) (keymap-keys unbound)))
    (is (equalp (list b) (keymap-keys again)))
    (is (eq 'two (keymap-lookup again b)))
    ;; the old keymap keeps the binding (C-28)
    (is (eq 'one (keymap-lookup bound a)))
    ;; unbinding an unbound key, even from the empty keymap, is a no-op
    (is (null (keymap-keys (keymap-unbind km a))))
    (is (null (keymap-lookup (keymap-unbind km a) a)))))

(test keymaps-are-values
  (let* ((km (empty-keymap))
         (a (parse-key "Super+a"))
         (bound (keymap-bind km a 'one)))
    ;; keymap-bind leaves its argument alone
    (is (null (keymap-keys km)))
    (is (null (keymap-lookup km a)))
    (is (= 1 (length (keymap-keys bound))))
    ;; rebinding leaves the earlier value alone
    (let ((rebound (keymap-bind bound a 'two)))
      (is (eq 'one (keymap-lookup bound a)))
      (is (eq 'two (keymap-lookup rebound a)))
      (is (= 1 (length (keymap-keys bound)))))
    ;; unbinding leaves the earlier value alone
    (let ((unbound (keymap-unbind bound (parse-key "Super+a"))))
      (is (eq 'one (keymap-lookup bound a)))
      (is (null (keymap-lookup unbound a)))
      (is (equalp (list a) (keymap-keys bound))))))

(test target-kinds
  (setf *test-keymap* (empty-keymap))
  (let ((unbound (gensym "UNBOUND-"))
        (value-bound (gensym "VALUE-BOUND-"))
        (no-function (intern "NO-SUCH-COMMAND" :orrery/tests)))
    (set value-bound (empty-keymap))
    ;; a symbol whose global value is a keymap
    (is (eq :keymap (target-kind '*test-keymap*)))
    (is (eq :keymap (target-kind value-bound)))
    ;; function names and function objects are commands
    (is (eq :command (target-kind 'identity)))
    (is (eq :command (target-kind #'identity)))
    (is (eq :command (target-kind (lambda () 1))))
    ;; ... as are symbols naming no function and unbound symbols
    (is (eq :command (target-kind no-function)))
    (is (not (fboundp no-function)))
    (is (eq :command (target-kind unbound)))
    (is (not (boundp unbound)))
    ;; a symbol whose global value is not a keymap is a command
    (is (eq :command (target-kind '*print-circle*)))
    ;; a call is a command, even when its head names a keymap
    (is (eq :command (target-kind '(identity 1))))
    (is (eq :command (target-kind '(*test-keymap*))))
    ;; only symbols, functions and calls are targets
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") "not-a-target"))
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") 42))
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") '("identity" 1)))
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") '(nil 1)))
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") '(identity . 1)))))

(test target-calls
  (loop for (target . call) in `((identity identity ())
                                 (,#'identity ,#'identity ())
                                 ((identity) identity ())
                                 ((list 1 :two tabbed) list (1 :two tabbed)))
        do (is (equal call (multiple-value-list (target-call target)))
               "~S calls ~S" target (multiple-value-list (target-call target)))))

(test accepted-argument-counts
  (loop for (lambda-list accepted refused)
          in '((()                        (0)     (1))
               ((a b)                     (2)     (1 3))
               ((a &optional (b 1))       (1 2)   (0 3))
               ((a &rest more)            (1 2 9) (0))
               ((a &key b)                (1 3)   (0)))
        do (dolist (count accepted)
             (is (accepts-argument-count-p lambda-list count)
                 "~S refused ~D" lambda-list count))
           (dolist (count refused)
             (is (not (accepts-argument-count-p lambda-list count))
                 "~S accepted ~D" lambda-list count))))

(test nil-target-rejected
  ;; NIL is a symbol, but names no command and no keymap.
  (signals type-error (keymap-bind (empty-keymap) (parse-key "Super+a") nil)))

;;;; Mode options: exit rule, held modifiers, cancel injection, eating.

(defun option-keymap (&key (exit :one-shot) (cancel-p t) (eats-p t) through-p bindings)
  "A keymap with the given mode options and BINDINGS, a list of (KEY-STRING
TARGET). EXIT is an exit-rule designator."
  (let ((keymap (empty-keymap :exit exit :cancel-p cancel-p :eats-p eats-p
                              :through-p through-p)))
    (dolist (binding bindings keymap)
      (setf keymap (keymap-bind keymap (parse-key (first binding))
                                (second binding))))))

(test keymap-defaults
  (is (equal '(:one-shot 0 t t nil) (keymap-options (empty-keymap)))
      "empty-keymap options (exit held cancel-p eats-p through-p) were ~S"
      (keymap-options (empty-keymap))))

(test bind-and-unbind-keep-options
  (let* ((km (option-keymap :exit '(:release "Super") :cancel-p nil :eats-p nil
                            :through-p t :bindings '(("Super+a" one))))
         (bound (keymap-bind km (parse-key "Super+b") 'two))
         (rebound (keymap-bind km (parse-key "Super+a") 'three))
         (unbound (keymap-unbind km (parse-key "Super+a")))
         (expected '(:release 64 nil nil t)))
    (is (equal expected (keymap-options km))
        "fixture: option keymap read back ~S" (keymap-options km))
    (is (equal expected (keymap-options bound))
        "keymap-bind dropped the options: ~S" (keymap-options bound))
    (is (equal expected (keymap-options rebound))
        "keymap-bind (replacing) dropped the options: ~S" (keymap-options rebound))
    (is (equal expected (keymap-options unbound))
        "keymap-unbind dropped the options: ~S" (keymap-options unbound))
    (is (eq km (keymap-unbind km (parse-key "Super+z")))
        "unbinding an unbound key did not return the same keymap")))

(defun exit-rule-of (designator)
  "PARSE-EXIT-RULE's two values for DESIGNATOR as a list (EXIT HELD)."
  (multiple-value-list (parse-exit-rule designator)))

(test parse-exit-rule-designators
  (is (equal '(:one-shot 0) (exit-rule-of :one-shot)))
  (is (equal '(:sticky 0) (exit-rule-of :sticky)))
  (is (equal '(:release 64) (exit-rule-of '(:release "Super"))))
  (is (equal '(:release 72) (exit-rule-of '(:release "Super" "Alt")))
      "Super+Alt held bits: ~S" (exit-rule-of '(:release "Super" "Alt")))
  (is (equal '(:release 64) (exit-rule-of '(:release "super")))
      "modifier names are case-insensitive: ~S" (exit-rule-of '(:release "super"))))

(test parse-exit-rule-refuses
  (dolist (bad '((:release "Hyper") :toggle (:release) 42 (:release "Super" . "x")))
    (let ((designator bad))             ; through a variable: no compile-time fold
      (handler-case
          (progn (parse-exit-rule designator)
                 (fail "~S was accepted as an exit rule" designator))
        (invalid-exit-rule (c)
          (is (equal designator (invalid-exit-rule-designator c))
              "condition designator was ~S, expected ~S"
              (invalid-exit-rule-designator c) designator)
          (is (search (prin1-to-string designator) (princ-to-string c))
              "report ~S does not name ~S" (princ-to-string c) designator))))))

(test cancel-keys-are-injected
  (let ((out (keymap-with-cancel-keys
              (option-keymap :bindings '(("Left" own)))
              (test-cancel-keys) 'leave)))
    (is (eq 'own (lookup out "Left")))
    (is (eq 'leave (lookup out "F12")) "F12 not injected")
    (is (eq 'leave (lookup out "Ctrl+F12")) "Ctrl+F12 not injected")
    (is (equalp (mapcar #'parse-key '("Left" "F12" "Ctrl+F12")) (keymap-keys out))
        "cancel keys not appended after the mode's own: ~S" (keymap-keys out))))

(test cancel-keys-or-in-held-bits
  (let ((out (keymap-with-cancel-keys
              (option-keymap :exit '(:release "Super")
                             :bindings '(("Super+Tab" next)))
              (test-cancel-keys) 'leave)))
    (is (eq 'leave (lookup out "Super+F12")) "Super+F12 not injected")
    (is (eq 'leave (lookup out "Super+Ctrl+F12")) "Super+Ctrl+F12 not injected")
    (is (null (lookup out "F12")) "plain F12 injected into a held-Super mode")
    (is (eq 'next (lookup out "Super+Tab")))))

(test the-injected-cancel-keys-are-those-the-mode-does-not-bind
  (flet ((injected (&rest options)
           (mapcar #'key-string
                   (injected-cancel-keys (apply #'option-keymap options)
                                         (test-cancel-keys)))))
    (is (equal '("Ctrl+F12") (injected :bindings '(("F12" own)))))
    (is (equal '("Super+F12" "Super+Ctrl+F12") (injected :exit '(:release "Super"))))
    (is (equal '() (injected :cancel-p nil)))))

(test cancel-keys-keep-mode-binding
  (let ((out (keymap-with-cancel-keys
              (option-keymap :bindings '(("F12" own)))
              (test-cancel-keys) 'leave)))
    (is (eq 'own (lookup out "F12"))
        "mode's own F12 binding overwritten: ~S" (lookup out "F12"))
    (is (eq 'leave (lookup out "Ctrl+F12")) "the other cancel key was not injected")))

(test cancel-keys-keep-mode-binding-with-held
  (let ((out (keymap-with-cancel-keys
              (option-keymap :exit '(:release "Super")
                             :bindings '(("Super+F12" own)))
              (test-cancel-keys) 'leave)))
    (is (eq 'own (lookup out "Super+F12"))
        "mode's own Super+F12 binding overwritten: ~S" (lookup out "Super+F12"))))

(test a-passthrough-keymap-is-sticky-with-no-cancel-keys-and-takes-no-other-key
  (flet ((passthrough-p (&rest options)
           (and (keymap-passthrough-p
                 (apply #'option-keymap
                        (append options '(:exit :sticky :cancel-p nil :eats-p nil))))
                t)))
    (is (passthrough-p))
    (is (not (passthrough-p :exit :one-shot)) "the next key leaves it")
    (is (not (passthrough-p :cancel-p t)) "cancel keys leave it")
    (is (not (passthrough-p :eats-p t)) "no key reaches the window")
    (is (not (passthrough-p :through-p t)) "the root keys still work")))

(test a-keymap-fact-says-whether-the-mode-is-passthrough
  (flet ((passthrough (&optional mode)
           (getf (keymap-fact 'some-keymap :mode mode) :passthrough :missing)))
    (is (eq t (passthrough (option-keymap :exit :sticky :cancel-p nil :eats-p nil))))
    (is (null (passthrough (option-keymap :exit :sticky))) "another mode")
    (is (null (passthrough)) "at root")))

(test cancel-p-nil-returns-keymap
  (let ((km (option-keymap :cancel-p nil :bindings '(("Left" own)))))
    (is (eq km (keymap-with-cancel-keys km (test-cancel-keys) 'leave))
        "cancel-p nil did not return the keymap itself")))

(test cancel-keys-keep-options
  (let* ((km (option-keymap :exit '(:release "Super") :eats-p nil))
         (out (keymap-with-cancel-keys km (test-cancel-keys) 'leave)))
    (is (equal (keymap-options km) (keymap-options out))
        "injection changed the options: ~S -> ~S"
        (keymap-options km) (keymap-options out))))

;;;; Falling through to another keymap (IMP-044).

(test a-mode-falls-through-for-the-keys-it-does-not-bind
  (let ((out (keymap-with-fallthrough
              (option-keymap :through-p t :bindings '(("Left" own) ("Super+a" own)))
              (test-keymap "Super+a" 'under "Super+b" 'under))))
    (is (eq 'own (lookup out "Left")))
    (is (eq 'own (lookup out "Super+a")) "the mode's own binding gave way")
    (is (eq 'under (lookup out "Super+b")) "Super+b did not fall through")
    (is (= 3 (length (keymap-keys out))) "a key is listed twice")))

(test a-mode-without-through-is-left-as-it-is
  (let ((mode (option-keymap :bindings '(("Left" own)))))
    (is (eq mode (keymap-with-fallthrough mode (test-keymap "Super+b" 'under))))))

(test falling-through-keeps-the-modes-options
  (let ((mode (option-keymap :exit :sticky :eats-p nil :through-p t)))
    (is (equal (keymap-options mode)
               (keymap-options
                (keymap-with-fallthrough mode (test-keymap "Super+b" 'under)))))))

(test empty-keymap-options-from-designator
  (let ((km (empty-keymap :exit '(:release "Super" "Alt")))
        (bad :toggle))                  ; through a variable: no compile-time fold
    (is (eq :release (keymap-exit km)) "exit was ~S" (keymap-exit km))
    (is (= 72 (keymap-held km)) "held bits were ~S" (keymap-held km))
    (is (eq :sticky (keymap-exit (empty-keymap :exit :sticky))))
    (is (null (keymap-cancel-p (empty-keymap :cancel-p nil)))
        ":cancel-p nil was not kept")
    (is (null (keymap-eats-p (empty-keymap :eats-p nil)))
        ":eats-p nil was not kept")
    (signals invalid-exit-rule (empty-keymap :exit bad))))

;;; A button is a cancel key like any other: held modifiers are ORed into it.

(defun button-cancel-keys ()
  "Cancel keys holding a keyboard key and a button."
  (list (parse-key "F12") (make-button 272 0)))

(test a-button-cancel-key-gains-the-held-modifiers
  (let* ((*cancel-keys* (button-cancel-keys))
         (out (keymap-with-cancel-keys
               (option-keymap :exit '(:release "Super") :bindings '(("Super+Tab" next)))
               *cancel-keys* 'leave)))
    (is (eq 'leave (lookup out "Super+MouseLeft")) "Super+MouseLeft not injected")
    (is (null (lookup out "MouseLeft")) "the bare button was injected into a held-Super mode")
    (is (eq 'leave (lookup out "Super+F12")) "the keyboard cancel key lost its held bits")
    (is (eq 'next (lookup out "Super+Tab")))))

(test a-button-cancel-key-is-injected-as-is-without-held-modifiers
  (let* ((*cancel-keys* (button-cancel-keys))
         (out (keymap-with-cancel-keys (option-keymap :bindings '(("Left" own)))
                                       *cancel-keys* 'leave)))
    (is (eq 'leave (lookup out "MouseLeft")) "MouseLeft not injected")
    (is (eq 'leave (lookup out "F12")) "F12 not injected")
    (is (eq 'own (lookup out "Left")))
    (is (equalp (list (parse-key "Left") (parse-key "F12") (make-button 272 0))
                (keymap-keys out))
        "cancel keys not appended after the mode's own: ~S" (keymap-keys out))))

(test a-mode-binding-of-a-cancel-button-is-kept
  (let* ((*cancel-keys* (button-cancel-keys))
         (out (keymap-with-cancel-keys
               (option-keymap :exit '(:release "Super")
                              :bindings '(("Super+MouseLeft" own)))
               *cancel-keys* 'leave)))
    (is (eq 'own (lookup out "Super+MouseLeft"))
        "the mode's own Super+MouseLeft was overwritten: ~S" (lookup out "Super+MouseLeft"))))

;;; Headings (IMP-193)

(test a-binding-keeps-its-heading-until-another-is-given
  (let* ((key (parse-key "Super+a"))
         (headed (keymap-bind (empty-keymap) key 'one :heading "Focus")))
    (is (null (keymap-heading (keymap-bind (empty-keymap) key 'one) key)))
    (is (equal "Focus" (keymap-heading headed key)))
    (is (eq 'one (keymap-lookup headed key)))
    (let ((rebound (keymap-bind headed key 'two)))
      (is (equal '(two "Focus")
                 (list (keymap-lookup rebound key) (keymap-heading rebound key)))))
    (is (equal "Move" (keymap-heading (keymap-bind headed key 'two :heading "Move")
                                      key)))))

(test keymap-rows-groups-keys-by-heading-and-target
  "Headings come in the order first bound, with the rows that have none last."
  (let ((keymap (empty-keymap)))
    (loop for (key target heading) in '(("a" one "Focus") ("b" (call 1) "Move")
                                        ("c" loose nil) ("d" one "Move")
                                        ("e" two "Focus") ("f" (call 1) "Move")
                                        ("g" (call 2) "Move"))
          do (setf keymap (keymap-bind keymap (parse-key key) target
                                       :heading heading)))
    (is (equal '(("Focus" one "a") ("Focus" two "e")
                 ("Move" (call 1) "b" "f") ("Move" one "d") ("Move" (call 2) "g")
                 (nil loose "c"))
               (loop for (heading target . keys) in (keymap-rows keymap)
                     collect (list* heading target (mapcar #'key-string keys)))))))

;;; Binds that stay live under a session lock (RSK-007)

(test a-binding-is-live-under-a-lock-only-when-marked
  (let* ((marked (parse-key "XF86AudioMute"))
         (plain (parse-key "Super+Return"))
         (keymap (keymap-bind (keymap-bind (empty-keymap :exit :sticky) plain 'spawn)
                              marked 'mute :locked t))
         (locked (keymap-while-locked keymap)))
    (is (equal (list marked) (keymap-keys locked)))
    (is (eq 'mute (keymap-lookup locked marked)))
    (is (equal (keymap-options keymap) (keymap-options locked))
        "the filtered keymap lost its options")))

(test a-binding-keeps-its-lock-mark-until-another-is-given
  (let* ((key (parse-key "XF86AudioMute"))
         (marked (keymap-bind (empty-keymap) key 'one :locked t)))
    (flet ((live-p (keymap) (keymap-keys (keymap-while-locked keymap))))
      (is-true (live-p (keymap-bind marked key 'two)) "a rebind dropped the mark")
      (is (null (live-p (keymap-bind marked key 'two :locked nil))))
      (is (null (live-p (keymap-bind (empty-keymap) key 'one)))
          "a bind is live under a lock by default"))))

;;; Wheels on a river without river_axis_bindings_v1, as stock river is (SL-057):
;;; they are not bound, and each is named once a connection.

(test wheel-bindings-river-lacks-are-named-once-a-connection
  (let ((*root-keymap* (test-keymap "Super+WheelUp" 'record-seat
                                    "Super+x" 'record-seat
                                    "Ctrl+WheelLeft" 'record-other)))
    (flet ((connection (&rest initargs)
             (apply #'make-test-wm
                    :seats (list (make-seat :seat-proxy) (make-seat :seat-proxy-2))
                    initargs))
           (named (requests)
             (mapcar #'second (calls-named :warning requests))))
      (let* ((wm (connection))
             (requests (wheel-requests wm))
             (warnings (named requests)))
        (is (= 1 (length warnings)) "not one warning for two seats: ~S" warnings)
        (is (search "river_axis_bindings_v1" (first warnings)) "~S" warnings)
        (is (search "Super+WheelUp, Ctrl+WheelLeft." (first warnings)) "~S" warnings)
        (is (equal '(:get-binding :enable-binding :get-binding :enable-binding)
                   (remove :warning (kinds requests))))
        (dolist (seat (wm-seats wm))
          (is (equalp (list (parse-key "Super+x"))
                      (alexandria:hash-table-keys (seat-bindings seat)))))
        (is (null (wheel-requests wm)) "the same bindings were named or sent again")
        (setf *root-keymap*
              (keymap-bind *root-keymap* (parse-key "Super+WheelRight") 'record-seat))
        (let ((later (named (wheel-requests wm))))
          (is (= 1 (length later)) "~S" later)
          (is (search "out: Super+WheelRight." (first later))
              "a wheel first bound later is not named alone: ~S" later)))
      (is (= 1 (length (named (wheel-requests (connection)))))
          "a new connection was not told")
      (is (null (named (wheel-requests
                        (connection :axis-bindings :axis-bindings))))))))
