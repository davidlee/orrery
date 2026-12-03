(in-package #:orrery.session)

;;; Changing keymaps from the REPL. update-keymap is the one writer of keymap
;;; variables; bind, unbind and defkeymap parse their keys first, in the
;;; caller's thread, so an invalid key is an error at the REPL and nothing is
;;; posted (DEC-013). See design § Changing keymaps from the REPL.

(defun update-keymap (name function)
  "Set NAME's keymap to FUNCTION applied to it, on the WM thread when orrery
is running, else directly."
  (flet ((update () (setf (symbol-value name) (funcall function (symbol-value name)))))
    (if *wm* (call-in-wm #'update) (update))))

(defun bind (key target &key (keymap '*root-keymap*))
  "Bind KEY to TARGET in the keymap variable KEYMAP. Return the new keymap.
KEY is a key or a string such as \"Super+Return\"; see PARSE-KEY for the
syntax. An invalid KEY signals INVALID-KEY and changes nothing."
  (let ((key (parse-key key)))
    (update-keymap keymap (lambda (old) (keymap-bind old key target)))))

(defun unbind (key &key (keymap '*root-keymap*))
  "Remove KEY from the keymap variable KEYMAP. Return the new keymap. KEY is
parsed as for BIND."
  (let ((key (parse-key key)))
    (update-keymap keymap (lambda (old) (keymap-unbind old key)))))

(defmacro defkeymap (name &body bindings)
  "Define the keymap variable NAME, and set it to exactly BINDINGS. Return NAME.

Each binding is (KEY TARGET). KEY is evaluated: a key or a string such as
\"Super+Return\" (see PARSE-KEY for the syntax). TARGET is a symbol, taken
literally, or any other form, which is evaluated, such as (lambda () ...) or
#'function. Like DEFPARAMETER, re-evaluating resets the keymap, dropping keys
bound at the REPL. All keys are parsed when the form is evaluated, before
anything changes: an invalid key signals INVALID-KEY and leaves NAME as it was."
  (let ((keymap (gensym "KEYMAP")))
    `(progn
       (defvar ,name (empty-keymap))
       (update-keymap ',name
                      (constantly
                       (let ((,keymap (empty-keymap)))
                         ,@(loop for binding in bindings
                                 collect (destructuring-bind (key target) binding
                                           `(setf ,keymap (keymap-bind
                                                           ,keymap (parse-key ,key)
                                                           ,(if (symbolp target) `',target target)))))
                         ,keymap)))
       ',name)))
