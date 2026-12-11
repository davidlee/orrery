(in-package #:orrery.session)

;;; Changing keymaps from the REPL. update-keymap is the one writer of keymap
;;; variables; bind, unbind and defkeymap parse their keys first, in the
;;; caller's thread, so an invalid key is an error at the REPL and nothing is
;;; posted (DEC-013). See design § Changing keymaps from the REPL.

(defun update-keymap (name function)
  "Set NAME's keymap to FUNCTION applied to it, on the WM thread when orrery
is running, else directly. FUNCTION must return a keymap: anything else
signals a TYPE-ERROR and leaves NAME as it was."
  (flet ((update ()
           (let ((new (funcall function (symbol-value name))))
             (check-type new keymap)
             (setf (symbol-value name) new))))
    (call-in-wm-if-running #'update)))

(defun warn-unresolved-target (target)
  "Warn when TARGET is a symbol naming neither a command nor a keymap: the
binding points at nothing until that name is defined. A warning rather than an
error, so a config may bind a command it defines later. Returns TARGET."
  (when (and (symbolp target)
             (not (fboundp target))
             (not (keymap-target-p target)))
    (warn "orrery: ~S names neither a command nor a keymap; the binding points ~
at nothing." target))
  target)

(defun key-list (keys)
  "KEYS, a key or a list of them, as a list."
  (if (listp keys) keys (list keys)))

(defun bind-keys (keymap keys target)
  "KEYMAP with each key of KEYS, already parsed, bound to TARGET."
  (reduce (lambda (keymap key) (keymap-bind keymap key target)) keys
          :initial-value keymap))

(defun unbind-keys (keymap keys)
  "KEYMAP without each key of KEYS, already parsed."
  (reduce #'keymap-unbind keys :initial-value keymap))

(defun bind (keys target &key (keymap '*root-keymap*))
  "Bind KEYS to TARGET in the keymap variable KEYMAP. Return the new keymap.
KEYS is a key, a string such as \"Super+Return\" (see PARSE-KEY for the syntax),
or a list of them. Every key of a list is parsed before anything changes, so an
invalid one signals INVALID-KEY and leaves the keymap as it was; the list then
lands in one update. A TARGET that names nothing yet warns and is bound all the
same."
  (let ((parsed (mapcar #'parse-key (key-list keys))))
    (warn-unresolved-target target)
    (update-keymap keymap (lambda (old) (bind-keys old parsed target)))))

(defun unbind (keys &key (keymap '*root-keymap*))
  "Remove KEYS from the keymap variable KEYMAP. Return the new keymap. KEYS is
parsed as for BIND, and parsed whole before anything changes."
  (let ((parsed (mapcar #'parse-key (key-list keys))))
    (update-keymap keymap (lambda (old) (unbind-keys old parsed)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun key-binding (binding)
    "BINDING, a (KEY... TARGET) form of DEFKEYMAP, as (KEYS . TARGET)."
    (let ((keys (butlast binding))
          (target (first (last binding))))
      (unless (and keys (or (null (rest keys)) (every #'stringp keys)))
        (error "defkeymap: ~S is not (KEY TARGET), nor (KEY... TARGET) with ~
every KEY a string." binding))
      (cons keys target))))

(defmacro defkeymap (name &body bindings)
  "Define the keymap variable NAME, and set it to exactly BINDINGS. Return NAME.

NAME is a symbol, or (SYMBOL &key EXIT CANCEL EAT) to set the keymap's mode
options (see KEYMAP). EXIT is parsed with PARSE-EXIT-RULE (default :one-shot): a
(:release NAME...) list is taken literally, any other form is evaluated;
CANCEL and EAT are evaluated (default true).

Each binding is (KEY TARGET). KEY is evaluated: a key or a string such as
\"Super+Return\" (see PARSE-KEY for the syntax). Several keys may share a target,
\(KEY... TARGET), each then a string. TARGET is a symbol, taken
literally, or any other form, which is evaluated, such as (lambda () ...) or
#'function. A symbol target that names neither a command nor a keymap warns,
and is bound all the same. Like DEFPARAMETER, re-evaluating resets the keymap,
dropping keys bound at the REPL. All keys and options are parsed when the form
is evaluated,
before anything changes: an invalid key signals INVALID-KEY, an invalid EXIT
INVALID-EXIT-RULE, and either leaves an existing NAME as it was."
  (destructuring-bind (name &key (exit :one-shot) (cancel t) (eat t))
      (if (listp name) name (list name))
    (let ((keymap (gensym "KEYMAP"))
          (exit-form (if (and (consp exit) (eq (first exit) :release))
                         `',exit
                         exit)))
      `(progn
         (defvar ,name (empty-keymap))
         ;; A symbol target that names nothing warns here, in the caller's
         ;; thread, where the user evaluating the form will see it: UPDATE-KEYMAP
         ;; runs its function on the WM thread (DEC-013).
         ,@(loop for target in (mapcar (lambda (binding) (first (last binding)))
                                       bindings)
                 when (symbolp target)
                   collect `(warn-unresolved-target ',target))
         (update-keymap ',name
                        (constantly
                         (let ((,keymap (empty-keymap :exit ,exit-form
                                                      :cancel-p ,cancel :eats-p ,eat)))
                           ,@(loop for (keys . target) in (mapcar #'key-binding bindings)
                                   collect `(setf ,keymap
                                                  (bind-keys
                                                   ,keymap (mapcar #'parse-key ',keys)
                                                   ,(if (symbolp target)
                                                        `',target
                                                        target))))
                           ,keymap)))
         ',name))))
