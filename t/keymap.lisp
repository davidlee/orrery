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
    ;; only symbols and functions are targets
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") "not-a-target"))
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") 42))
    (signals type-error
      (keymap-bind (empty-keymap) (parse-key "Super+a") (list 'identity)))))

(test nil-target-rejected
  ;; NIL is a symbol, but names no command and no keymap.
  (signals type-error (keymap-bind (empty-keymap) (parse-key "Super+a") nil)))

;;;; Mode options: exit rule, held modifiers, cancel injection, eating.

(defun option-keymap (&key (exit :one-shot) (cancel-p t) (eats-p t) bindings)
  "A keymap with the given mode options and BINDINGS, a list of (KEY-STRING
TARGET). EXIT is an exit-rule designator."
  (let ((keymap (empty-keymap :exit exit :cancel-p cancel-p :eats-p eats-p)))
    (dolist (binding bindings keymap)
      (setf keymap (keymap-bind keymap (parse-key (first binding))
                                (second binding))))))

(test keymap-defaults
  (is (equal '(:one-shot 0 t t) (keymap-options (empty-keymap)))
      "empty-keymap options (exit held cancel-p eats-p) were ~S"
      (keymap-options (empty-keymap))))

(test bind-and-unbind-keep-options
  (let* ((km (option-keymap :exit '(:release "Super") :cancel-p nil :eats-p nil
                            :bindings '(("Super+a" one))))
         (bound (keymap-bind km (parse-key "Super+b") 'two))
         (rebound (keymap-bind km (parse-key "Super+a") 'three))
         (unbound (keymap-unbind km (parse-key "Super+a")))
         (expected '(:release 64 nil nil)))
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

(defun cancel-keys-fixture ()
  "The cancel keys a test injects: Escape and Ctrl+g."
  (list (parse-key "Escape") (parse-key "Ctrl+g")))

(test cancel-keys-are-injected
  (let ((out (keymap-with-cancel-keys
              (option-keymap :bindings '(("Left" own)))
              (cancel-keys-fixture) 'leave)))
    (is (eq 'own (lookup out "Left")))
    (is (eq 'leave (lookup out "Escape")) "Escape not injected")
    (is (eq 'leave (lookup out "Ctrl+g")) "Ctrl+g not injected")
    (is (equalp (mapcar #'parse-key '("Left" "Escape" "Ctrl+g")) (keymap-keys out))
        "cancel keys not appended after the mode's own: ~S" (keymap-keys out))))

(test cancel-keys-or-in-held-bits
  (let ((out (keymap-with-cancel-keys
              (option-keymap :exit '(:release "Super")
                             :bindings '(("Super+Tab" next)))
              (cancel-keys-fixture) 'leave)))
    (is (eq 'leave (lookup out "Super+Escape")) "Super+Escape not injected")
    (is (eq 'leave (lookup out "Super+Ctrl+g")) "Super+Ctrl+g not injected")
    (is (null (lookup out "Escape")) "plain Escape injected into a held-Super mode")
    (is (eq 'next (lookup out "Super+Tab")))))

(test cancel-keys-keep-mode-binding
  (let ((out (keymap-with-cancel-keys
              (option-keymap :bindings '(("Escape" own)))
              (cancel-keys-fixture) 'leave)))
    (is (eq 'own (lookup out "Escape"))
        "mode's own Escape binding overwritten: ~S" (lookup out "Escape"))
    (is (eq 'leave (lookup out "Ctrl+g")) "the other cancel key was not injected")))

(test cancel-keys-keep-mode-binding-with-held
  (let ((out (keymap-with-cancel-keys
              (option-keymap :exit '(:release "Super")
                             :bindings '(("Super+Escape" own)))
              (cancel-keys-fixture) 'leave)))
    (is (eq 'own (lookup out "Super+Escape"))
        "mode's own Super+Escape binding overwritten: ~S" (lookup out "Super+Escape"))))

(test cancel-p-nil-returns-keymap
  (let ((km (option-keymap :cancel-p nil :bindings '(("Left" own)))))
    (is (eq km (keymap-with-cancel-keys km (cancel-keys-fixture) 'leave))
        "cancel-p nil did not return the keymap itself")))

(test cancel-keys-keep-options
  (let* ((km (option-keymap :exit '(:release "Super") :eats-p nil))
         (out (keymap-with-cancel-keys km (cancel-keys-fixture) 'leave)))
    (is (equal (keymap-options km) (keymap-options out))
        "injection changed the options: ~S -> ~S"
        (keymap-options km) (keymap-options out))))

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
