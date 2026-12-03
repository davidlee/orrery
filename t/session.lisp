(in-package #:orrery/tests)

;;;; The REPL API with no window manager running: bind, unbind, update-keymap
;;;; and defkeymap set keymap variables directly.

(def-suite* session :in :unit)

(defun lookup (keymap string)
  "The target KEYMAP gives the key spelled STRING, or NIL."
  (keymap-lookup keymap (parse-key string)))

(defmacro with-fresh-test-keymap (&body body)
  "Run BODY with *TEST-KEYMAP* reset to an empty keymap, and no WM running."
  `(progn (is (null *wm*) "fixture: a WM is running in a unit test")
          (setf (symbol-value '*test-keymap*) (empty-keymap))
          ,@body))

(test update-keymap-without-wm-sets-directly
  (with-fresh-test-keymap
    (let ((key (parse-key "Super+a")))
      (update-keymap '*test-keymap*
                     (lambda (map) (keymap-bind map key 'foo)))
      (is (eq 'foo (keymap-lookup (symbol-value '*test-keymap*) key))
          "the global value of *test-keymap* was not updated, keys: ~S"
          (keymap-keys (symbol-value '*test-keymap*))))))

(test update-keymap-refuses-non-keymap
  (with-fresh-test-keymap
    (let ((before (symbol-value '*test-keymap*)))
      (signals type-error (update-keymap '*test-keymap* (constantly 42)))
      (is (eq before (symbol-value '*test-keymap*))
          "a non-keymap replaced the keymap: ~S" (symbol-value '*test-keymap*)))))

(test bind-and-unbind-without-wm
  (with-fresh-test-keymap
    (let ((key (parse-key "Super+x")))
      (bind "Super+x" 'foo :keymap '*test-keymap*)
      (is (eq 'foo (keymap-lookup (symbol-value '*test-keymap*) key)))
      (unbind "Super+x" :keymap '*test-keymap*)
      (is (null (keymap-lookup (symbol-value '*test-keymap*) key)))
      (let ((before (symbol-value '*test-keymap*)))
        (signals invalid-key (bind "Super+Retrun" 'foo :keymap '*test-keymap*))
        (is (eq before (symbol-value '*test-keymap*))
            "an invalid key changed the keymap")))))

(defun defkeymap-form (name &rest bindings)
  "A (defkeymap NAME . BINDINGS) form, for EVAL at run time."
  `(defkeymap ,name ,@bindings))

(test defkeymap-resets-on-reevaluation
  (let* ((name (make-symbol "TEST-DEFKEYMAP"))
         (form (defkeymap-form name '("Super+a" foo) '("Super+b" bar))))
    (is (null *wm*) "fixture: a WM is running in a unit test")
    (eval form)
    (is (eq 'foo (lookup (symbol-value name) "Super+a")))
    (is (eq 'bar (lookup (symbol-value name) "Super+b")))
    (bind "Super+c" 'baz :keymap name)
    (is (eq 'baz (lookup (symbol-value name) "Super+c"))
        "fixture: the extra binding did not take")
    (eval form)
    (let ((map (symbol-value name)))
      (is (null (lookup map "Super+c"))
          "re-evaluation kept the REPL binding: ~S" (keymap-keys map))
      (is (eq 'foo (lookup map "Super+a")))
      (is (eq 'bar (lookup map "Super+b")))
      (is (= 2 (length (keymap-keys map)))
          "expected exactly two keys, got ~S" (keymap-keys map)))))

(test defkeymap-invalid-key-changes-nothing
  (let ((name (make-symbol "TEST-DEFKEYMAP-INVALID")))
    (is (null *wm*) "fixture: a WM is running in a unit test")
    (eval (defkeymap-form name '("Super+a" foo)))
    (let ((before (symbol-value name)))
      (is (eq 'foo (lookup before "Super+a")) "fixture: first defkeymap failed")
      (signals invalid-key
        (eval (defkeymap-form name '("Super+b" bar) '("Super+Retrun" baz))))
      (is (eq before (symbol-value name))
          "an invalid key changed the keymap: ~S"
          (keymap-keys (symbol-value name))))))

(test keys-are-parsed-before-posting
  "DEC-013: an invalid key signals in the caller before anything reaches the
WM. *WM* is bound to a non-WM, so any attempt to post fails differently."
  (with-fresh-test-keymap
    (let ((*wm* :not-a-wm))
      (signals invalid-key (bind "Super+Retrun" 'foo :keymap '*test-keymap*))
      (signals invalid-key (unbind "Super+Retrun" :keymap '*test-keymap*))
      (signals invalid-key
        (eval (defkeymap-form (make-symbol "TEST-DEFKEYMAP-POSTING")
                              '("Super+Retrun" foo)))))))

(test defkeymap-evaluates-non-symbol-targets
  "A symbol target is taken literally; any other target form is evaluated."
  (let ((name (make-symbol "TEST-DEFKEYMAP-TARGETS")))
    (eval (defkeymap-form name '("Super+a" foo) '("Super+b" (lambda () :ran))))
    (let ((map (symbol-value name)))
      (is (eq 'foo (lookup map "Super+a")))
      (is (eq :ran (funcall (lookup map "Super+b")))
          "the lambda target was not evaluated: ~S" (lookup map "Super+b")))))

(test defkeymap-rejects-malformed-binding
  "Each binding is exactly (KEY TARGET); anything else fails at expansion."
  (signals error (macroexpand-1 '(defkeymap *test-keymap* ("Super+a"))))
  (signals error (macroexpand-1 '(defkeymap *test-keymap* ("Super+a" foo bar)))))
