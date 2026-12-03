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
