(in-package #:orrery.session)

;;; Changing keymaps from the REPL. store-keymap is the one writer of keymap
;;; variables, through update-keymap or register-keymap; bind, bind-keys, unbind
;;; and defkeymap parse their keys first, in the caller's thread, so an invalid
;;; key is an error at the REPL and nothing is posted (DEC-013). See design § Changing keymaps from the REPL.

(defvar *keymap-names* '()
  "The variable of every keymap STORE-KEYMAP has set, the latest to be added first.
Written there alone.")

(defun store-keymap (name keymap)
  "Set NAME to KEYMAP, a keymap, and list NAME in *KEYMAP-NAMES*, the one place
either is written. Both are owned by the unit it runs in (OWN-GLOBAL), the name's
first registration included: it is unbound again after a rollback."
  (check-type keymap keymap)
  (own-global name)
  (own-global '*keymap-names*)
  (pushnew name *keymap-names*)
  (setf (symbol-value name) keymap))

(defun update-keymap (name function)
  "Set NAME's keymap to FUNCTION applied to it, and list NAME in *KEYMAP-NAMES*, on
the WM thread when orrery is running, else directly. FUNCTION must return a
keymap: anything else signals a TYPE-ERROR and leaves NAME as it was."
  (call-in-wm-if-running
   (lambda () (store-keymap name (funcall function (symbol-value name))))))

(defun register-keymap (name keymap)
  "As UPDATE-KEYMAP, setting NAME, which may be unbound, to KEYMAP."
  (call-in-wm-if-running (lambda () (store-keymap name keymap))))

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

(defun bind-each (keymap keys target heading &rest options)
  "KEYMAP with each key of KEYS, already parsed, bound to TARGET under HEADING with
OPTIONS, a plist such as (:locked t), as for KEYMAP-BIND."
  (reduce (lambda (keymap key)
            (apply #'keymap-bind keymap key target :heading heading options))
          keys :initial-value keymap))

(defun unbind-each (keymap keys)
  "KEYMAP without each key of KEYS, already parsed."
  (reduce #'keymap-unbind keys :initial-value keymap))

(defun binds-adder (binds)
  "A function from a keymap to that keymap with BINDS, each (KEYS TARGET HEADING
. OPTIONS), made in order. The keys are parsed and broken targets warned of here, in the thread
of whoever wrote them, not where the function is called (DEC-013)."
  (let ((parsed (loop for (keys . rest) in binds
                      collect (cons (mapcar #'parse-key keys) rest))))
    (loop for (nil target) in parsed
          do (warn-broken-target target))
    (lambda (keymap)
      (reduce (lambda (keymap bind) (apply #'bind-each keymap bind)) parsed
              :initial-value keymap))))

(defun bind (keys target &key (keymap '*root-keymap*) heading (locked nil locked-p))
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
keymap. Without one, a key keeps the heading it has.

LOCKED true keeps the keys live while the session is locked, as media and
brightness keys are; by default no bind is (RSK-007). Without it, a key keeps
the mark it has.

See BIND-KEYS for several targets at once."
  (update-keymap keymap (binds-adder (list (list* (key-list keys) target heading
                                                   (and locked-p (list :locked locked)))))))

(defun unbind (keys &key (keymap '*root-keymap*))
  "Remove KEYS from the keymap variable KEYMAP. Return the new keymap. KEYS is
parsed as for BIND, and parsed whole before anything changes."
  (let ((parsed (mapcar #'parse-key (key-list keys))))
    (update-keymap keymap (lambda (old) (unbind-each old parsed)))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun row-options (row)
    "ROW, a row of BIND-KEYS, split as two values: the row up to its first keyword,
and the plist of options from there, each of (:locked). A target is never a
keyword, so the split is unambiguous."
    (let ((options (member-if #'keywordp row)))
      (unless (and (evenp (length options))
                   (loop for (option) on options by #'cddr
                         always (member option '(:locked))))
        (error "orrery: ~S does not end in row options: expected :locked VALUE." row))
      (values (ldiff row options) options)))

  (defun bind-form (row heading)
    "A form for the bind, as BINDS-ADDER takes it, that ROW, a (KEY... TARGET
OPTION...) row of BIND-KEYS, makes under HEADING."
    (multiple-value-bind (row options) (row-options row)
      (let ((keys (butlast row))
            (target (first (last row))))
        (unless (and keys (or (null (rest keys)) (every #'stringp keys)))
          (error "orrery: ~S is not (KEY TARGET), nor (KEY... TARGET) with ~
every KEY a string." row))
        `(list ',keys ,(if (evaluated-target-p target) target `',target) ,heading
               ,@options))))

  (defun binds-form (rows)
    "A form for the binds that ROWS, the body of a BIND-KEYS, make: each is under the
last string before it."
    (let ((heading nil))
      `(list ,@(loop for row in rows
                     if (stringp row) do (setf heading row)
                     else collect (bind-form row heading))))))

(defmacro bind-keys (keymap &body rows)
  "Add ROWS to the keymap variable KEYMAP, not evaluated, and keep its other
bindings and its mode options. Return the new keymap.

Each row is (KEY TARGET), or a string: the heading the rows after it are listed
under in a description of the keymap, up to the next string. A row may end with
:locked T, evaluated, to keep its keys live while the session is locked (see
BIND); by default they are not. A key bound already
keeps its heading when no string comes before its row.

KEY is a string such as \"Super+Return\" (see PARSE-KEY for the syntax). Several
keys may share a target, (KEY... TARGET). TARGET is as for BIND, and taken
literally: a symbol, or a call such as (switch-context 1). Only a form headed by
a macro or a special operator is evaluated, such as (lambda () ...) or
#'function. A target that names nothing, or has the wrong number of arguments,
warns and is bound all the same.

Every key is parsed before anything changes: an invalid one signals INVALID-KEY
and leaves KEYMAP as it was. The rows land in one update. A row taken out of the
form stays bound when the form is evaluated again: see UNBIND."
  `(update-keymap ',keymap (binds-adder ,(binds-form rows))))

(defmacro defkeymap (name &body rows)
  "Define the keymap variable NAME, and set it to exactly the bindings of ROWS, as
for BIND-KEYS. Return NAME.

NAME is a symbol, or (SYMBOL &key EXIT CANCEL EAT THROUGH DOCUMENTATION) to set
the keymap's mode options (see KEYMAP). EXIT is parsed with PARSE-EXIT-RULE (default :one-shot): a
(:release NAME...) list is taken literally, any other form is evaluated;
CANCEL and EAT are evaluated (default true). THROUGH, evaluated (default false), says
that a key the mode does not bind does what it does at root now.
DOCUMENTATION, evaluated, becomes the variable's documentation, which a description
of the keymap shows; without it the variable keeps what it has.

Like DEFPARAMETER, re-evaluating resets the keymap, dropping keys bound at the
REPL. All keys and options are parsed when the form is evaluated, before
anything changes: an invalid key signals INVALID-KEY, an invalid EXIT
INVALID-EXIT-RULE, and either leaves an existing NAME as it was."
  (destructuring-bind (name &key (exit :one-shot) (cancel t) (eat t) through
                              (documentation nil documentation-p))
      (if (listp name) name (list name))
    (let ((keymap (gensym "KEYMAP"))
          (exit-form (if (and (consp exit) (eq (first exit) :release))
                         `',exit
                         exit)))
      `(progn
         (defvar ,name)
         (let ((,keymap (funcall (binds-adder ,(binds-form rows))
                                 (empty-keymap :exit ,exit-form
                                               :cancel-p ,cancel :eats-p ,eat
                                               :through-p ,through))))
           ,@(when documentation-p
               `((setf (documentation ',name 'variable) ,documentation)))
           (register-keymap ',name ,keymap))
         ',name))))
