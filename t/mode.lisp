;;;; Mode decisions (L1).

(in-package #:orrery/tests)

(def-suite* mode :in :unit)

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

(test leaves-predicates-per-exit-rule
  (let ((one-shot (empty-keymap))
        (sticky *test-sticky-keymap*)
        (release *test-release-keymap*))
    (is (leaves-on-command-p one-shot) "a one-shot mode does not leave on a command")
    (is (leaves-on-unbound-p one-shot) "a one-shot mode does not leave on an unbound key")
    (dolist (keymap (list sticky release nil))
      (is (not (leaves-on-command-p keymap))
          "~S leaves on a command" (and keymap (keymap-exit keymap)))
      (is (not (leaves-on-unbound-p keymap))
          "~S leaves on an unbound key" (and keymap (keymap-exit keymap))))))

(test released-p-per-rule
  (let ((release *test-release-keymap*)
        (both (empty-keymap :exit '(:release "Super" "Alt"))))
    ;; (mode-keymap modifiers known expected)
    (dolist (row `((,release ,*super* ,*super* nil)  ; held bit down
                   (,release 0 ,*super* t)           ; held bit up
                   (,release 0 0 nil)                ; held bit unknown
                   (,release ,*super* 0 nil)         ; unknown, reported down
                   (,release ,*shift* ,(logior *super* *shift*) t) ; other bits irrelevant
                   (,both ,(logior *super* *alt*) ,(logior *super* *alt*) nil)
                   (,both ,*alt* ,(logior *super* *alt*) t)        ; one bit up
                   (,both ,*alt* ,*alt* nil)         ; one bit unknown, other down
                   (,both 0 ,*alt* nil)              ; one bit up but one unknown
                   (,*test-sticky-keymap* 0 ,*super* nil)
                   (,(empty-keymap) 0 ,*super* nil)
                   (nil 0 ,*super* nil)))
      (destructuring-bind (keymap modifiers known expected) row
        (is (eq expected (and (released-p keymap modifiers known) t))
            "released-p ~S modifiers ~D known ~D: expected ~S"
            (and keymap (list (keymap-exit keymap) (keymap-held keymap)))
            modifiers known expected)))))

(test entered-keymap-defaults-to-nil
  (let ((command (make-symbol "TEST-COMMAND")))
    (is (null (entered-keymap command)) "an undeclared command enters ~S"
        (entered-keymap command))
    (with-entered-keymap (command '*test-release-keymap*)
      (is (eq '*test-release-keymap* (entered-keymap command))))
    (is (null (entered-keymap command)) "the trait was not cleared")
    (is (null (entered-keymap #'identity)) "a function object declares nothing")))

(test watched-modifiers
  (let ((entering (make-symbol "TEST-ENTERING"))
        (plain (make-symbol "TEST-PLAIN"))
        (sleepy (make-symbol "TEST-SLEEPY"))
        (unbound (make-symbol "TEST-UNBOUND-KEYMAP")))
    (flet ((watched (mode active)
             (watched-modifiers mode active)))
      ;; the mode itself
      (is (= *super* (watched *test-release-keymap* (empty-keymap)))
          "an on-release mode watches its held bits")
      (is (= 0 (watched *test-sticky-keymap* (empty-keymap))))
      (is (= 0 (watched nil (empty-keymap))) "root with no bindings watches nothing")
      ;; a binding that enters a keymap
      (is (= *super* (watched nil (test-keymap "Super+Tab" '*test-release-keymap*)))
          "a keymap target adds its held bits at root")
      (is (= (logior *super* *alt*)
             (watched *test-release-keymap*
                      (test-keymap "Alt+Tab" '*test-alt-release-keymap*)))
          "the mode's bits are ORed with those of an entered keymap")
      (is (= 0 (watched nil (test-keymap "Tab" '*test-sticky-keymap*)))
          "an entered keymap that does not exit on release adds nothing")
      ;; commands declaring the trait
      (with-entered-keymap (entering '*test-alt-release-keymap*)
        (is (= *alt* (watched nil (test-keymap "Alt+Tab" entering)))
            "a command declaring an on-release keymap adds its held bits"))
      (with-entered-keymap (sleepy '*test-sticky-keymap*)
        (is (= 0 (watched nil (test-keymap "Tab" sleepy)))
            "a command declaring a non-release keymap adds nothing"))
      (with-entered-keymap (sleepy unbound)
        (is (= 0 (watched nil (test-keymap "Tab" sleepy)))
            "a trait naming an unbound symbol adds nothing"))
      (is (= 0 (watched nil (test-keymap "Tab" plain)))
          "a command without the trait adds nothing")
      (is (= 0 (watched nil (test-keymap "Tab" #'identity)))
          "a function target adds nothing"))))

(test eat-request-truth-table
  (loop for (eats-p armed-p expected) in '((t t :ensure) (t nil :ensure)
                                           (nil t :cancel) (nil nil nil))
        do (is (eq expected (eat-request eats-p armed-p))
               "eat-request eats-p ~S armed-p ~S: expected ~S, got ~S"
               eats-p armed-p expected (eat-request eats-p armed-p))))
