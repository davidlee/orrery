;;;; Keymap fixtures and the modifier bits tests spell.

(in-package #:orrery/tests)

;;; Keymap helpers, shared by the keymap and session tests.

;;; Commands the session tests bind. Binding a target that names nothing warns
;;; (IMP-045), so a fixture that cares about binding and not about resolution
;;; names a real command.

(defun foo () :foo)

(defun bar () :bar)

(defun baz () :baz)

(defun failing-command ()
  "A command for tests that signals: a binding that breaks when pressed."
  (error "orrery test: this command always fails"))

(defun failing-call (rule delta &optional pads)
  "A command for tests that takes two arguments or three, and signals."
  (error "orrery test: called with ~{~S~^, ~}" (list rule delta pads)))

(defun lookup (keymap string)
  "The target KEYMAP gives the key spelled STRING, or NIL."
  (keymap-lookup keymap (parse-key string)))

(defun keymap-options (keymap)
  "KEYMAP's mode options as a list (EXIT HELD CANCEL-P EATS-P THROUGH-P)."
  (list (keymap-exit keymap) (keymap-held keymap)
        (keymap-cancel-p keymap) (keymap-eats-p keymap) (keymap-through-p keymap)))

(defun test-keymap (&rest key-target-pairs)
  "A keymap binding each KEY-STRING to its TARGET in KEY-TARGET-PAIRS."
  (let ((keymap (empty-keymap)))
    (loop for (key-string target) on key-target-pairs by #'cddr
          do (setf keymap (keymap-bind keymap (parse-key key-string) target)))
    keymap))

(defun test-cancel-keys ()
  "The cancel keys tests use, never *CANCEL-KEYS*'s default: F12 and Ctrl+F12."
  (list (parse-key "F12") (parse-key "Ctrl+F12")))

(defmacro with-test-cancel-keys (&body body)
  "Run BODY with *CANCEL-KEYS* bound to TEST-CANCEL-KEYS, never its default."
  `(let ((*cancel-keys* (test-cancel-keys)))
     ,@body))

(defmacro with-test-root ((root-keymap) &body body)
  "Run BODY with *ROOT-KEYMAP* bound to ROOT-KEYMAP and the test cancel keys."
  `(with-test-cancel-keys
     (let ((*root-keymap* ,root-keymap))
       ,@body)))

(defmacro with-test-switcher ((&key (root '(test-keymap))
                                    (switcher '(empty-keymap :exit '(:release "Super")))
                                    (reach '(empty-keymap :exit '(:release "Super" "Alt"))))
                              &body body)
  "Run BODY with *ROOT-KEYMAP* set to ROOT, *SWITCHER-KEYMAP* to SWITCHER and
*REACH-KEYMAP* to REACH (by default a test root, an empty on-release keymap for
Super and an empty on-release keymap for Super and Alt) and *CANCEL-KEYS* to
TEST-CANCEL-KEYS, never the shipped ones. They are set globally, so the WM
thread sees them, and restored after (WITH-SAVED-VALUES)."
  `(with-saved-values (*root-keymap* *switcher-keymap* *reach-keymap* *cancel-keys*)
     (setf *root-keymap* ,root
           *switcher-keymap* ,switcher
           *reach-keymap* ,reach
           *cancel-keys* (test-cancel-keys))
     ,@body))

;;; Test keymaps. Targets that are keymaps are symbols whose value is one.

(defvar *test-release-keymap* (empty-keymap :exit '(:release "Super"))
  "An on-release keymap for Super (held bit 64).")
(defvar *test-alt-release-keymap* (empty-keymap :exit '(:release "Alt"))
  "An on-release keymap for Alt (held bit 8).")
(defvar *test-sticky-keymap* (empty-keymap :exit :sticky)
  "A sticky keymap: held bits 0.")

(defparameter *super* 64)
(defparameter *alt* 8)
(defparameter *shift* 1)

(defmacro with-entered-keymap ((command keymap-symbol) &body body)
  "Run BODY with COMMAND's entered-keymap trait set to KEYMAP-SYMBOL, then clear it."
  `(unwind-protect
        (progn (setf (entered-keymap ,command) ,keymap-symbol) ,@body)
     (setf (entered-keymap ,command) nil)))

(defun defkeymap-form (name &rest bindings)
  "A (defkeymap NAME . BINDINGS) form, for EVAL at run time. NAME may be a
symbol or a (SYMBOL . OPTIONS) list."
  `(defkeymap ,name ,@bindings))
