(in-package #:orrery/tests)

;;;; The REPL API with no window manager running: bind, bind-keys, unbind,
;;;; update-keymap and defkeymap set keymap variables directly.

(def-suite* session :in :unit)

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

(test bind-binds-every-key-of-a-list
  "IMP-140: several keys share a target, as in defkeymap's (KEY... TARGET)."
  (with-fresh-test-keymap
    (bind '("Super+a" "Super+b") 'foo :keymap '*test-keymap*)
    (let ((map (symbol-value '*test-keymap*)))
      (is (eq 'foo (lookup map "Super+a")))
      (is (eq 'foo (lookup map "Super+b"))))))

(test bind-parses-every-key-before-changing-anything
  "DEC-013 for a list: the valid members do not land when one member is bad."
  (with-fresh-test-keymap
    (let ((before (symbol-value '*test-keymap*)))
      (signals invalid-key
        (bind '("Super+a" "Super+Retrun") 'foo :keymap '*test-keymap*))
      (is (eq before (symbol-value '*test-keymap*))
          "an invalid member changed the keymap: ~S"
          (keymap-keys (symbol-value '*test-keymap*))))))

(test unbind-removes-every-key-of-a-list
  (with-fresh-test-keymap
    (bind '("Super+a" "Super+b" "Super+c") 'foo :keymap '*test-keymap*)
    (unbind '("Super+a" "Super+c") :keymap '*test-keymap*)
    (let ((map (symbol-value '*test-keymap*)))
      (is (null (lookup map "Super+a")))
      (is (eq 'foo (lookup map "Super+b")) "the key not listed was removed")
      (is (null (lookup map "Super+c"))))))

(defun defkeymap-form (name &rest bindings)
  "A (defkeymap NAME . BINDINGS) form, for EVAL at run time. NAME may be a
symbol or a (SYMBOL . OPTIONS) list."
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

(test binding-a-target-that-names-nothing-warns-and-still-binds
  "A config may bind a command it defines later (IMP-045): the binding points
at nothing yet, which is a warning, not an error."
  (with-fresh-test-keymap
    (let ((texts (warnings-from
                   (lambda () (bind "Super+u" 'no-such-command
                                    :keymap '*test-keymap*)))))
      (is (= 1 (length texts)) "expected one warning, got ~S" texts)
      (is (search "NO-SUCH-COMMAND" (first texts))
          "the warning does not name the target: ~S" texts)
      (is (eq 'no-such-command (lookup (symbol-value '*test-keymap*) "Super+u"))
          "the binding was not made: ~S" (keymap-keys (symbol-value '*test-keymap*))))))

(test binding-a-command-or-a-keymap-target-does-not-warn
  (with-fresh-test-keymap
    (dolist (row `(("Super+i" focus-next)
                   ("Super+o" ,(lambda () :ran))))
      (let ((texts (warnings-from
                      (lambda () (bind (first row) (second row)
                                       :keymap '*test-keymap*)))))
        (is (null texts) "a target that resolved warned: ~S" texts)))
    (is (null (warnings-from
                (lambda () (bind "Super+p" '*test-keymap*
                                 :keymap '*test-keymap*)))))))

(test defkeymap-warns-when-a-target-names-nothing
  (let* ((name (make-symbol "TEST-DEFKEYMAP-UNRESOLVED"))
         (texts (warnings-from
                  (lambda () (eval (defkeymap-form name '("Super+a" no-such-command)))))))
    (is (= 1 (length texts)) "expected one warning, got ~S" texts)
    (is (search "NO-SUCH-COMMAND" (first texts)) "the warning does not name the target: ~S" texts)
    (is (eq 'no-such-command (lookup (symbol-value name) "Super+a"))
        "the binding was not made")))

(test binding-a-call-keeps-it-as-data
  "IMP-019: a call is stored as written, its arguments not evaluated."
  (with-fresh-test-keymap
    (is (null (warnings-from
                (lambda () (bind "Super+a" '(failing-call tabbed 1)
                                 :keymap '*test-keymap*)))))
    (is (equal '(failing-call tabbed 1)
               (lookup (symbol-value '*test-keymap*) "Super+a"))))
  (let ((name (make-symbol "TEST-DEFKEYMAP-CALL")))
    (is (null (warnings-from
                (lambda ()
                  (eval (defkeymap-form name '("Super+a" (failing-call tabbed 1))))))))
    (is (equal '(failing-call tabbed 1) (lookup (symbol-value name) "Super+a")))))

(test binding-a-target-that-cannot-run-warns-and-still-binds
  "IMP-019: the arguments are counted when the key is bound, not on the press."
  (loop for (target mention) in '(((failing-call tabbed) "FAILING-CALL")
                                  ((failing-call tabbed 1 2 3) "FAILING-CALL")
                                  (failing-call "FAILING-CALL")
                                  ((foo 1) "FOO")
                                  ((no-such-command 1) "NO-SUCH-COMMAND")
                                  ((*test-keymap*) "*TEST-KEYMAP*")
                                  ((when 1) "WHEN"))
        do (with-fresh-test-keymap
             (let ((texts (warnings-from
                            (lambda () (bind "Super+a" target
                                             :keymap '*test-keymap*)))))
               (is (= 1 (length texts)) "~S gave the warnings ~S" target texts)
               (is (search mention (first texts))
                   "the warning does not name ~S: ~S" target texts)
               (is (equal target (lookup (symbol-value '*test-keymap*) "Super+a")))))))

(test defkeymap-counts-a-calls-arguments
  (let* ((name (make-symbol "TEST-DEFKEYMAP-COUNT"))
         (texts (warnings-from
                  (lambda () (eval (defkeymap-form name '("Super+a" (foo 1))))))))
    (is (= 1 (length texts)) "expected one warning, got ~S" texts)
    (is (equal '(foo 1) (lookup (symbol-value name) "Super+a")))))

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

(test defkeymap-evaluates-macro-and-special-forms
  "A symbol or a call is taken literally; a form headed by a macro or a special
operator, which no key could call, is evaluated."
  (let ((name (make-symbol "TEST-DEFKEYMAP-TARGETS")))
    (eval (defkeymap-form name '("Super+a" foo) '("Super+b" (lambda () :ran))
                          '("Super+c" #'foo)))
    (let ((map (symbol-value name)))
      (is (eq 'foo (lookup map "Super+a")))
      (is (eq :ran (funcall (lookup map "Super+b")))
          "the lambda target was not evaluated: ~S" (lookup map "Super+b"))
      (is (eq #'foo (lookup map "Super+c"))))))

(test defkeymap-rejects-malformed-binding
  "A binding is (KEY... TARGET), more than one KEY being strings; anything else
fails at expansion."
  (signals error (macroexpand-1 '(defkeymap *test-keymap* ("Super+a"))))
  (signals error (macroexpand-1 '(defkeymap *test-keymap* ("Super+a" foo bar)))))

(test defkeymap-binds-every-key-of-a-binding
  (let ((name (make-symbol "TEST-DEFKEYMAP-KEYS")))
    (eval (defkeymap-form name '("Super+a" "a" foo) '("Super+b" bar)))
    (let ((map (symbol-value name)))
      (is (eq 'foo (lookup map "Super+a")))
      (is (eq 'foo (lookup map "a")))
      (is (eq 'bar (lookup map "Super+b"))))))

(defun heading (keymap string)
  "The heading KEYMAP gives the key spelled STRING, or NIL."
  (keymap-heading keymap (parse-key string)))

(test defkeymap-heads-the-bindings-after-a-string
  "IMP-193: a bare string between bindings is the heading of those after it."
  (let ((name (make-symbol "TEST-DEFKEYMAP-HEADINGS")))
    (eval (defkeymap-form name '("Super+a" foo)
                          "Focus" '("Super+b" "b" bar) '("Super+c" baz)
                          "Move" '("Super+d" foo)))
    (let ((map (symbol-value name)))
      (is (equal '(nil "Focus" "Focus" "Focus" "Move")
                 (loop for key in '("Super+a" "Super+b" "b" "Super+c" "Super+d")
                       collect (heading map key))))
      (is (eq 'bar (lookup map "b"))))))

(test bind-takes-a-heading-and-keeps-the-one-a-key-has
  (with-fresh-test-keymap
    (bind '("Super+a" "a") 'foo :keymap '*test-keymap* :heading "Focus")
    (bind "Super+a" 'bar :keymap '*test-keymap*)
    (let ((map (symbol-value '*test-keymap*)))
      (is (eq 'bar (lookup map "Super+a")))
      (is (equal "Focus" (heading map "Super+a")))
      (is (equal "Focus" (heading map "a"))))))

(test defkeymap-option-rows
  (dolist (row `((()                                          (:one-shot 0 t t nil))
                 ((:exit :sticky)                             (:sticky 0 t t nil))
                 ((:exit (:release "Super"))                  (:release ,*super* t t nil))
                 ((:exit :sticky :cancel nil :eat nil)        (:sticky 0 nil nil nil))
                 ((:exit :sticky :through t)                  (:sticky 0 t t t))))
    (destructuring-bind (options expected) row
      (let ((name (make-symbol "TEST-DEFKEYMAP-OPTIONS")))
        (eval (defkeymap-form (cons name options) '("Super+a" foo)))
        (is (equal expected (keymap-options (symbol-value name)))
            "defkeymap options ~S gave (exit held cancel-p eats-p through-p) ~S, expected ~S"
            options (keymap-options (symbol-value name)) expected)
        (is (eq 'foo (lookup (symbol-value name) "Super+a"))
            "defkeymap options ~S lost the bindings" options)))))

(test defkeymap-explicit-nil-options
  (let ((name (make-symbol "TEST-DEFKEYMAP-NIL")))
    (eval (defkeymap-form (list name :cancel nil)))
    (is (null (keymap-cancel-p (symbol-value name))) ":cancel nil became true")
    (is (keymap-eats-p (symbol-value name)) "eating did not default on")
    (eval (defkeymap-form (list name :eat nil)))
    (is (null (keymap-eats-p (symbol-value name))) ":eat nil became true")
    (is (keymap-cancel-p (symbol-value name)) "cancel did not default on")))

(test defkeymap-evaluates-exit-form
  (let ((name (make-symbol "TEST-DEFKEYMAP-EXIT-FORM"))
        (rule (make-symbol "TEST-EXIT-RULE")))
    (set rule :sticky)
    (eval (defkeymap-form (list name :exit rule)))
    (is (eq :sticky (keymap-exit (symbol-value name)))
        ":exit given as a variable was not evaluated: ~S"
        (keymap-exit (symbol-value name)))))

(test defkeymap-bare-name-defaults
  (let ((name (make-symbol "TEST-DEFKEYMAP-BARE")))
    (eval (defkeymap-form name '("Super+a" foo)))
    (is (equal '(:one-shot 0 t t nil) (keymap-options (symbol-value name)))
        "a bare name gave options ~S" (keymap-options (symbol-value name)))))

(test defkeymap-invalid-exit-changes-nothing
  (let ((name (make-symbol "TEST-DEFKEYMAP-BAD-EXIT")))
    (eval (defkeymap-form name '("Super+a" foo)))
    (let ((before (symbol-value name)))
      (signals invalid-exit-rule
        (eval (defkeymap-form (list name :exit :toggle) '("Super+b" bar))))
      (is (eq before (symbol-value name))
          "an invalid :exit changed the keymap: ~S"
          (keymap-keys (symbol-value name))))))

(test defkeymap-documentation-is-the-variables
  "IMP-196: the keymap event reads it from there."
  (let ((name (make-symbol "TEST-DEFKEYMAP-DOCUMENTED")))
    (flet ((define (&rest options)
             (eval (defkeymap-form (cons name options) '("Super+a" foo))))
           (doc () (documentation name 'variable)))
      (define :documentation "Do a thing.")
      (is (equal "Do a thing." (doc)))
      (define)
      (is (equal "Do a thing." (doc)) "a form without the option changed the text")
      (signals invalid-key
        (eval (defkeymap-form (list name :documentation "Do another.")
                              '("Super+Retrun" foo))))
      (is (equal "Do a thing." (doc)) "a form that failed changed the text"))))

(defun bind-keys-form (&rest rows)
  "A (bind-keys *TEST-KEYMAP* . ROWS) form, for EVAL at run time."
  `(bind-keys *test-keymap* ,@rows))

(test bind-keys-adds-its-rows-to-a-keymap
  "IMP-197: defkeymap's rows, over what the keymap already binds."
  (with-fresh-test-keymap
    (bind "Super+a" 'foo :keymap '*test-keymap* :heading "Focus")
    (bind "Super+b" 'foo :keymap '*test-keymap* :heading "Focus")
    (bind "Super+c" 'foo :keymap '*test-keymap* :heading "Focus")
    (eval (bind-keys-form '("Super+a" bar)
                          "Move" '("Super+b" "b" (bar 1))))
    (let ((map (symbol-value '*test-keymap*)))
      (is (equal '((foo "Focus") (bar "Focus") ((bar 1) "Move") ((bar 1) "Move"))
                 (loop for key in '("Super+c" "Super+a" "Super+b" "b")
                       collect (list (lookup map key) (heading map key))))))))

(test bind-keys-keeps-the-mode-options
  (let ((name (make-symbol "TEST-BIND-KEYS-OPTIONS")))
    (eval (defkeymap-form (list name :exit :sticky :eat nil) '("Super+a" foo)))
    (eval `(bind-keys ,name ("Super+b" foo)))
    (is (equal '(:sticky 0 t nil nil) (keymap-options (symbol-value name))))))

(test bind-keys-invalid-key-changes-nothing
  (with-fresh-test-keymap
    (let ((before (symbol-value '*test-keymap*)))
      (signals invalid-key
        (eval (bind-keys-form '("Super+a" foo) '("Super+Retrun" foo))))
      (is (eq before (symbol-value '*test-keymap*))))))

(test bind-keys-warns-when-a-target-names-nothing
  (with-fresh-test-keymap
    (is (= 1 (length (warnings-from
                      (lambda ()
                        (eval (bind-keys-form '("Super+a" no-such-command))))))))
    (is (eq 'no-such-command (lookup (symbol-value '*test-keymap*) "Super+a")))))

;;; Spawning: SPAWN gives the child the managed session's display and, when the
;;; cursor theme is set, the theme as XCURSOR_THEME and XCURSOR_SIZE (EX-5).

(test spawn-environment-holds-only-the-display-by-default
  (let ((*cursor-theme* nil))
    (is (equal '("WAYLAND_DISPLAY=wayland-9")
               (spawn-environment "wayland-9"))
        "a NIL cursor theme gave the child more than the display")))

(test spawn-environment-adds-the-cursor-theme
  (let ((*cursor-theme* '("Adwaita" . 32)))
    (is (equal '("WAYLAND_DISPLAY=wayland-9"
                 "XCURSOR_THEME=Adwaita"
                 "XCURSOR_SIZE=32")
               (spawn-environment "wayland-9"))
        "the cursor theme did not reach the child")))


;;; SL-040 PHASE-07: binding a global by its name.

(defun bind-named-and-requests (registry name class)
  "The result of BIND-NAMED on REGISTRY for NAME and CLASS, and the requests it
sent, oldest first. An error the call signals escapes as itself instead of
being recorded as a request."
  (let (result)
    (let ((requests (requests-sent
                     *chrome-pointer-requests*
                     (lambda ()
                       (setf result
                             (orrery.session::bind-named registry name class))))))
      (when (and requests (eq :error (first (first requests))))
        (error (second (first requests))))
      (values result requests))))

(test bind-named-binds-a-wl-seat-by-its-global-name
  (let ((registry (make-instance 'orrery.session::registry)))
    (setf (orrery.session::registry-globals registry)
          '(("wl_seat" 11 9) ("wl_seat" 12 5)))
    (multiple-value-bind (result requests)
        (bind-named-and-requests registry 12 'wl:wl-seat)
      (is (= 1 (length requests))
          "bind-named sent ~S, not one wl_registry.bind" requests)
      (let ((call (first requests)))
        (is (eq :bind (first call))
            "bind-named sent ~S, not wl_registry.bind" (first call))
        (is (eq registry (second call))
            "bind-named bound on ~S, not the registry" (second call))
        (is (eql 12 (third call))
            "bind-named bound global name ~S, not 12" (third call))
        (let ((proxy (fourth call)))
          (is (eq proxy result)
              "bind-named answered ~S, not the proxy it bound" result)
          (is-true (typep proxy 'wl:wl-seat)
                   "bind-named bound ~S, not a wl-seat" proxy)
          (when (typep proxy 'wl:wl-seat)
            (is (eql 5 (com.andrewsoutar.cl-wayland-client/core:version proxy))
                "bind-named bound version ~S, not the second entry's 5"
                (com.andrewsoutar.cl-wayland-client/core:version proxy))))))))

(test bind-named-for-an-absent-name-answers-nil-and-sends-nothing
  (let ((registry (make-instance 'orrery.session::registry)))
    (setf (orrery.session::registry-globals registry)
          '(("wl_seat" 11 9) ("wl_seat" 12 5)))
    (multiple-value-bind (result requests)
        (bind-named-and-requests registry 99 'wl:wl-seat)
      (is-false result
                "bind-named for an absent name answered ~S" result)
      (is-false requests
                "bind-named for an absent name sent ~S" requests))))

;;; SL-052: CONNECT binds river_activation_manager_v1 when river offers it.

(defparameter *required-globals*
  '("river_window_manager_v1" "river_xkb_bindings_v1" "wl_compositor" "wl_shm")
  "The globals CONNECT cannot do without.")

(defun activation-proxy-of (requests)
  "The river_activation_manager_v1 proxy REQUESTS bound, or NIL."
  (find-if (lambda (proxy) (typep proxy 'activation:river-activation-manager-v1))
           (mapcar #'fourth (calls-named :bind requests))))

(defun destroyed-p (proxy requests)
  "True when REQUESTS destroy PROXY."
  (and (member proxy (mapcar #'second (calls-named :destroy requests))) t))

(test connect-binds-river_activation_manager_v1-and-tear-down-releases-it
  (let ((wm nil))
    (let ((requests (connect-requests
                     (cons "river_activation_manager_v1" *required-globals*)
                     (lambda () (setf wm (orrery.session::connect "test"))))))
      (is (and wm (activation-proxy-of requests)
               (eq (activation-proxy-of requests) (wm-activation-manager wm)))
          "the bound proxy is not the WM's: ~S" requests))
    (when wm
      (let ((requests (connect-requests
                       '() (lambda () (orrery.session::tear-down wm)))))
        (is-true (destroyed-p (wm-activation-manager wm) requests)
                 "tear-down did not release it: ~S" requests)))))

(test connect-succeeds-without-river_activation_manager_v1
  (let* ((wm nil)
         (requests (connect-requests
                    *required-globals*
                    (lambda () (setf wm (orrery.session::connect "test"))))))
    (is (and wm (null (wm-activation-manager wm)))
        "CONNECT without the global did not leave the proxy NIL: ~S" requests)))

(test a-failed-connect-releases-the-activation-proxy
  (let* ((requests (connect-requests
                    (cons "river_activation_manager_v1"
                          (remove "wl_shm" *required-globals* :test #'equal))
                    (lambda () (orrery.session::connect "test"))))
         (proxy (activation-proxy-of requests)))
    (is (calls-named :error requests) "fixture: CONNECT did not fail")
    (is (and proxy (destroyed-p proxy requests))
        "the failed CONNECT kept the activation proxy: ~S" requests)))

;;; RSK-007: a row or a bind marked :locked stays live under a session lock.

(defun live-under-a-lock (keymap)
  "The key strings KEYMAP binds that stay live under a lock, in order."
  (mapcar #'key-string (keymap-keys (keymap-while-locked keymap))))

(test bind-keys-marks-a-row-live-under-a-lock
  (with-fresh-test-keymap
    (eval (bind-keys-form '("Super+a" foo)
                          '("XF86AudioMute" "XF86AudioMicMute" bar :locked t)))
    (is (equal '("XF86AudioMute" "XF86AudioMicMute")
               (live-under-a-lock (symbol-value '*test-keymap*))))))

(test bind-marks-its-keys-live-under-a-lock
  (with-fresh-test-keymap
    (bind "XF86AudioMute" 'foo :keymap '*test-keymap* :locked t)
    (bind "Super+a" 'foo :keymap '*test-keymap*)
    (is (equal '("XF86AudioMute") (live-under-a-lock (symbol-value '*test-keymap*))))))

(test bind-keys-refuses-an-unknown-row-option
  (signals error (macroexpand-1 (bind-keys-form '("Super+a" foo :lokced t)))))
