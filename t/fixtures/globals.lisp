;;;; Global-value save and restore for tests that change a global.

(in-package #:orrery/tests)

;;; Tests that change a global the WM thread reads put it back afterwards.

(defmacro with-saved-global (symbol &body body)
  "Run BODY, then restore the global value of SYMBOL, an unevaluated symbol, by
a direct SETF. Wrap it outside WITH-SESSION / WITH-HEADLESS-RIVER, so the
restore happens after orrery has stopped and no WM thread is reading it."
  (let ((saved (gensym "SAVED")))
    `(let ((,saved (symbol-value ',symbol)))
       (unwind-protect (progn ,@body)
         (setf (symbol-value ',symbol) ,saved)))))

(defmacro with-saved-values ((&rest symbols) &body body)
  "Run BODY, then restore the global value of each of SYMBOLS, unevaluated, in
reverse order (nested WITH-SAVED-GLOBAL). BODY sets them with SETF, never LET:
the WM thread sees only global values. Wrap it outside WITH-SESSION, so the
restore runs after orrery has stopped."
  (if symbols
      `(with-saved-global ,(first symbols)
         (with-saved-values ,(rest symbols) ,@body))
      `(progn ,@body)))

(defmacro with-saved-root-keymap (&body body)
  "Run BODY, then restore the global *ROOT-KEYMAP* (see WITH-SAVED-VALUES)."
  `(with-saved-values (*root-keymap*) ,@body))

(defmacro with-saved-style (&body body)
  "Run BODY, then restore the global *STYLE* (see WITH-SAVED-VALUES)."
  `(with-saved-values (*style*) ,@body))

(defmacro with-zero-style (&body body)
  "Run BODY with the global *STYLE* the zero style, then restore it."
  `(with-saved-values (*style*)
     (setf *style* (make-style))
     ,@body))

(defun call-with-environment-variable (name value function)
  "Call FUNCTION with the environment variable NAME set to VALUE, or unset for NIL,
in this image and in what it launches; then restore it."
  (let ((old (uiop:getenv name)))
    (flet ((put (value)
             (if value (sb-posix:setenv name value 1) (sb-posix:unsetenv name))))
      (unwind-protect (progn (put value) (funcall function))
        (put old)))))

(defmacro with-environment-variable ((name value) &body body)
  "Run BODY as CALL-WITH-ENVIRONMENT-VARIABLE describes."
  `(call-with-environment-variable ,name ,value (lambda () ,@body)))

(defun call-with-environment-variables (variables function)
  "Call FUNCTION with each of VARIABLES, conses of a name and its value, as
CALL-WITH-ENVIRONMENT-VARIABLE does for one."
  (if variables
      (destructuring-bind ((name . value) . others) variables
        (with-environment-variable (name value)
          (call-with-environment-variables others function)))
      (funcall function)))
