(in-package #:orrery.session)

;;; Changing keymaps from the REPL. update-keymap is the one writer of keymap
;;; variables; bind, unbind and defkeymap parse their keys first, in the
;;; caller's thread, so an invalid key is an error at the REPL and nothing is
;;; posted (DEC-013). See design § Changing keymaps from the REPL.

(defvar *keymap-names* '()
  "The variable of every keymap UPDATE-KEYMAP has set, the latest to be added first.
Written there alone.")

(defun update-keymap (name function)
  "Set NAME's keymap to FUNCTION applied to it, and list NAME in *KEYMAP-NAMES*, on
the WM thread when orrery is running, else directly. FUNCTION must return a
keymap: anything else signals a TYPE-ERROR and leaves NAME as it was."
  (flet ((update ()
           (let ((new (funcall function (symbol-value name))))
             (check-type new keymap)
             (pushnew name *keymap-names*)
             (setf (symbol-value name) new))))
    (call-in-wm-if-running #'update)))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun operator-name-p (name)
    "True when the symbol NAME names a macro or a special operator, which no key
can call."
    (or (macro-function name) (special-operator-p name)))

  (defun evaluated-target-p (form)
    "True when DEFKEYMAP evaluates the target FORM, such as (lambda () ...) or
#'function: one headed by a macro or a special operator. Any other is literal."
    (and (consp form) (symbolp (first form)) (operator-name-p (first form)))))

(defun target-problem (target)
  "What is wrong with TARGET, a command's name, a call of one or a keymap's name,
that would make every press fail, as a string; or NIL."
  (multiple-value-bind (command arguments) (target-call target)
    (cond ((keymap-target-p target) nil)
          ((or (not (fboundp command)) (operator-name-p command))
           (format nil "~S names no command~:[ and no keymap~;~]"
                   command (consp target)))
          (t
           (multiple-value-bind (lambda-list unknown-p)
               (sb-introspect:function-lambda-list command)
             (unless (or unknown-p
                         (accepts-argument-count-p lambda-list (length arguments)))
               (format nil "~S takes the arguments ~:S, not ~D of them"
                       command lambda-list (length arguments))))))))

(defun warn-broken-target (target)
  "Warn when TARGET cannot run as things stand: it names nothing, or it calls a
command with too few or too many arguments. A warning rather than an error, so a
config may bind a command it defines later. A function is not checked."
  (let* ((*print-pretty* nil)           ; on one line
         (problem (unless (functionp target) (target-problem target))))
    (when problem
      (warn "~A" (format nil "orrery: a key is bound to ~S, which will fail: ~A."
                         target problem)))))

(defun key-list (keys)
  "KEYS, a key or a list of them, as a list."
  (if (listp keys) keys (list keys)))

(defun bind-keys (keymap keys target heading)
  "KEYMAP with each key of KEYS, already parsed, bound to TARGET under HEADING, as
for KEYMAP-BIND."
  (reduce (lambda (keymap key) (keymap-bind keymap key target :heading heading)) keys
          :initial-value keymap))

(defun unbind-keys (keymap keys)
  "KEYMAP without each key of KEYS, already parsed."
  (reduce #'keymap-unbind keys :initial-value keymap))

(defun bind (keys target &key (keymap '*root-keymap*) heading)
  "Bind KEYS to TARGET in the keymap variable KEYMAP. Return the new keymap.
KEYS is a key, a string such as \"Super+Return\" (see PARSE-KEY for the syntax),
or a list of them. Every key of a list is parsed before anything changes, so an
invalid one signals INVALID-KEY and leaves the keymap as it was; the list then
lands in one update.

TARGET is the name of a command or a keymap, a function, or a call, such as
'(switch-context 1): a command's name and its arguments, which are not
evaluated. A TARGET that names nothing yet, or has the wrong number of
arguments, warns and is bound all the same.

HEADING is a string, what the keys are listed under in a description of the
keymap. Without one, a key keeps the heading it has."
  (let ((parsed (mapcar #'parse-key (key-list keys))))
    (warn-broken-target target)
    (update-keymap keymap (lambda (old) (bind-keys old parsed target heading)))))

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
      (cons keys target)))

  (defun headed-bindings (rows)
    "The bindings among ROWS, the body of a DEFKEYMAP, each as (HEADING KEYS .
TARGET), HEADING the last string before it or NIL."
    (let ((heading nil))
      (loop for row in rows
            if (stringp row) do (setf heading row)
            else collect (cons heading (key-binding row))))))

(defmacro defkeymap (name &body bindings)
  "Define the keymap variable NAME, and set it to exactly BINDINGS. Return NAME.

NAME is a symbol, or (SYMBOL &key EXIT CANCEL EAT) to set the keymap's mode
options (see KEYMAP). EXIT is parsed with PARSE-EXIT-RULE (default :one-shot): a
(:release NAME...) list is taken literally, any other form is evaluated;
CANCEL and EAT are evaluated (default true).

A string between bindings is the heading the bindings after it are listed under in a
description of the keymap, up to the next string.

Each binding is (KEY TARGET). KEY is evaluated: a key or a string such as
\"Super+Return\" (see PARSE-KEY for the syntax). Several keys may share a target,
\(KEY... TARGET), each then a string. TARGET is as for BIND, and taken
literally: a symbol, or a call such as (switch-context 1). Only a form headed by
a macro or a special operator is evaluated, such as (lambda () ...) or
#'function. A literal target that names nothing, or has the wrong number of
arguments, warns and is bound all the same.

Like DEFPARAMETER, re-evaluating resets the keymap, dropping keys bound at the
REPL. All keys and options are parsed when the form is evaluated, before
anything changes: an invalid key signals INVALID-KEY, an invalid EXIT
INVALID-EXIT-RULE, and either leaves an existing NAME as it was."
  (destructuring-bind (name &key (exit :one-shot) (cancel t) (eat t))
      (if (listp name) name (list name))
    (let ((keymap (gensym "KEYMAP"))
          (bindings (headed-bindings bindings))
          (exit-form (if (and (consp exit) (eq (first exit) :release))
                         `',exit
                         exit)))
      `(progn
         (defvar ,name (empty-keymap))
         ;; A literal target that cannot run warns here, in the caller's
         ;; thread, where the user evaluating the form will see it: UPDATE-KEYMAP
         ;; runs its function on the WM thread (DEC-013).
         ,@(loop for (nil nil . target) in bindings
                 unless (evaluated-target-p target)
                   collect `(warn-broken-target ',target))
         (update-keymap ',name
                        (constantly
                         (let ((,keymap (empty-keymap :exit ,exit-form
                                                      :cancel-p ,cancel :eats-p ,eat)))
                           ,@(loop for (heading keys . target) in bindings
                                   collect `(setf ,keymap
                                                  (bind-keys
                                                   ,keymap (mapcar #'parse-key ',keys)
                                                   ,(if (evaluated-target-p target)
                                                        target
                                                        `',target)
                                                   ,heading)))
                           ,keymap)))
         ',name))))
