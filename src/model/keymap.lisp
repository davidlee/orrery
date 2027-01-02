;;;; Keymaps: immutable values from designators, keys, buttons or wheels, to targets.
;;;;
;;;; A keymap is a value: binding or unbinding returns a new keymap and leaves
;;;; the old one alone, so the WM thread reads a keymap with no lock (C-28).
;;;; Functions here take parsed designators, not strings (D2). See design
;;;; § Keys and keymaps (DEC-004) and § Buttons and bindings (DEC-114).

(in-package #:orrery.model)

(defstruct (keymap (:constructor %make-keymap
                       (entries &key (exit :one-shot) (held 0)
                                     (cancel-p t) (eats-p t) through-p)))
  "Keys, buttons and wheels with their targets, as a list of (KEY TARGET HEADING
LOCKED) in insertion order, HEADING the string KEY is listed under or NIL, LOCKED
true when KEY stays live under a session lock (see KEYMAP-WHILE-LOCKED), with the
options that
say how the keymap behaves as a mode (DEC-054, DEC-056): ignored
at root.

EXIT is :one-shot, :sticky or :release; HELD the modifier bits whose release
ends an :release mode (nonzero only then; see PARSE-EXIT-RULE); CANCEL-P says
cancel keys are injected (see KEYMAP-WITH-CANCEL-KEYS); EATS-P that unbound
keys are eaten; THROUGH-P that keys it does not bind are looked up in the keymap
below it (see KEYMAP-WITH-FALLTHROUGH)."
  (entries '() :type list :read-only t)
  (exit :one-shot :type (member :one-shot :sticky :release) :read-only t)
  (held 0 :type (unsigned-byte 32) :read-only t)
  (cancel-p t :read-only t)
  (eats-p t :read-only t)
  (through-p nil :read-only t))

(defun empty-keymap (&key (exit :one-shot) (cancel-p t) (eats-p t) through-p)
  "A keymap with no bindings and the given mode options. EXIT is an exit-rule
designator, as for PARSE-EXIT-RULE (which also gives the held modifiers); by
default the keymap is one-shot, has cancel keys injected, eats unbound keys and
does not fall through. Signals INVALID-EXIT-RULE for a bad EXIT."
  (multiple-value-bind (exit held) (parse-exit-rule exit)
    (%make-keymap '() :exit exit :held held
                      :cancel-p cancel-p :eats-p eats-p :through-p through-p)))

(defun command-call-p (object)
  "True when OBJECT has the shape of a call: a list of a command's name and its
arguments, such as (switch-context 1)."
  (and (consp object) (first object) (symbolp (first object))
       (alexandria:proper-list-p object)))

(deftype target ()
  "What a key is bound to: a symbol, a function, or a call (DEC-004). A symbol
whose value is a keymap is a keymap target; any other target is a command."
  '(and (or symbol function (satisfies command-call-p)) (not null)))

(defun keymap-with-entries (keymap entries)
  "A keymap with ENTRIES and the options of KEYMAP."
  (%make-keymap entries
                :exit (keymap-exit keymap) :held (keymap-held keymap)
                :cancel-p (keymap-cancel-p keymap)
                :eats-p (keymap-eats-p keymap)
                :through-p (keymap-through-p keymap)))

(defun keymap-lookup (keymap key)
  "The target KEY is bound to in KEYMAP, or NIL."
  (second (assoc key (keymap-entries keymap) :test #'equalp)))

(defun keymap-heading (keymap key)
  "The heading KEY is listed under in KEYMAP, or NIL."
  (third (assoc key (keymap-entries keymap) :test #'equalp)))

(defun keymap-keys (keymap)
  "The designators, keys, buttons and wheels, KEYMAP binds, in insertion order."
  (mapcar #'first (keymap-entries keymap)))

(defun keymap-targets (keymap)
  "The target of each designator KEYMAP binds, in insertion order."
  (mapcar #'second (keymap-entries keymap)))

(defun keymap-rows (keymap)
  "KEYMAP's binds as a list of (HEADING TARGET KEY...): the keys bound to one target
under one heading, in insertion order. The rows of a heading come together, in the
order the headings were first bound, and the rows with no heading last."
  (let ((rows '())
        (headings (remove-duplicates (remove nil (mapcar #'third (keymap-entries keymap)))
                                     :test #'equal :from-end t)))
    (loop for (key target heading) in (keymap-entries keymap)
          for row = (find-if (lambda (row)
                               (and (equal heading (first row))
                                    (equal target (second row))))
                             rows)
          do (if row
                 (push key (cddr row))
                 (push (list heading target key) rows)))
    (stable-sort (loop for (heading target . keys) in (nreverse rows)
                       collect (list* heading target (reverse keys)))
                 #'<
                 :key (lambda (row)
                        (or (position (first row) headings :test #'equal)
                            (length headings))))))

(defun keymap-triggers (keymap)
  "What river is to bind for KEYMAP: the trigger of each designator, once, in
insertion order."
  (remove-duplicates (mapcar #'designator-trigger (keymap-keys keymap))
                     :test #'equalp :from-end t))

(defun unnamed-wheels (keymaps named)
  "The wheels that KEYMAPS bind and NAMED does not hold, each once, in the order
the keymaps bind them."
  (remove-if (lambda (designator)
               (or (not (wheel-p designator))
                   (member designator named :test #'equalp)))
             (remove-duplicates (mapcan #'keymap-keys keymaps)
                                :test #'equalp :from-end t)))

(defun keymap-bind (keymap key target &key heading (locked nil locked-p))
  "A keymap like KEYMAP but with KEY bound to TARGET, under HEADING, a string, and
live under a session lock when LOCKED.

KEY's target is replaced in place when KEY is bound already, and its heading and
LOCKED are kept unless given; a new key is appended. KEYMAP itself is unchanged,
and the new keymap keeps its options. TARGET must be of type TARGET."
  (check-type target target)
  (let* ((entries (keymap-entries keymap))
         (bound (assoc key entries :test #'equalp)))
    (keymap-with-entries
     keymap
     (if bound
         (mapcar (lambda (entry)
                   (if (eq entry bound)
                       (list key target (or heading (third bound))
                             (if locked-p locked (fourth bound)))
                       entry))
                 entries)
         (append entries (list (list key target heading locked)))))))

(defun keymap-while-locked (keymap)
  "KEYMAP with only the binds that stay live under a session lock, those bound
LOCKED (see KEYMAP-BIND), keeping its options (RSK-007)."
  (keymap-with-entries keymap (remove-if-not #'fourth (keymap-entries keymap))))

(defun keymap-unbind (keymap key)
  "A keymap like KEYMAP but with KEY unbound, keeping its options; KEYMAP itself
when KEY is unbound."
  (let ((entries (keymap-entries keymap)))
    (if (assoc key entries :test #'equalp)
        (keymap-with-entries keymap (remove key entries :test #'equalp :key #'first))
        keymap)))

(define-condition invalid-exit-rule (error)
  ((designator :initarg :designator :reader invalid-exit-rule-designator))
  (:report (lambda (condition stream)
             (format stream "~S does not name an exit rule: expected :one-shot, ~
:sticky or (:release MODIFIER...)"
                     (invalid-exit-rule-designator condition))))
  (:documentation "A designator that is no exit rule, kept as DESIGNATOR."))

(defun parse-exit-rule (designator)
  "The exit rule DESIGNATOR names, as two values: :one-shot, :sticky or
:release, and the modifier bits held (0 unless :release). DESIGNATOR is
:one-shot, :sticky or (:release NAME...), one or more modifier names matched
as in PARSE-KEY. Anything else signals INVALID-EXIT-RULE."
  (flet ((refuse () (error 'invalid-exit-rule :designator designator)))
    (cond ((member designator '(:one-shot :sticky)) (values designator 0))
          ((and (consp designator) (eq (first designator) :release)
                (rest designator) (alexandria:proper-list-p designator))
           (values :release
                   (reduce #'logior (rest designator)
                           :key (lambda (name)
                                  (or (and (stringp name) (modifier-bits name))
                                      (refuse))))))
          (t (refuse)))))

(defun keymap-passthrough-p (keymap)
  "Whether KEYMAP, as a mode, leaves the keyboard to the window: it is sticky, and
neither cancel keys nor the keymap below nor eating takes a key it does not bind."
  (and (eq :sticky (keymap-exit keymap))
       (not (or (keymap-cancel-p keymap)
                (keymap-eats-p keymap)
                (keymap-through-p keymap)))))

(defun injected-cancel-keys (keymap cancel-keys)
  "The keys that leave KEYMAP, as a mode, beside its own binds: each of CANCEL-KEYS,
a key or a button, with the keymap's held modifiers ORed in, because river matches
modifiers exactly (DEC-054). One KEYMAP binds itself is left out. None when its
CANCEL-P is false."
  (when (keymap-cancel-p keymap)
    (only-in (mapcar (lambda (cancel)
                       (designator-with-modifiers cancel (keymap-held keymap)))
                     cancel-keys)
             (keymap-keys keymap)
             :test #'equalp)))

(defun keymap-with-cancel-keys (keymap cancel-keys target)
  "The keymap a mode actually binds: KEYMAP with each of its INJECTED-CANCEL-KEYS
bound to TARGET, appended after its own keys. KEYMAP itself when there are none."
  (reduce (lambda (keymap key) (keymap-bind keymap key target))
          (injected-cancel-keys keymap cancel-keys)
          :initial-value keymap))

(defun keymap-with-fallthrough (keymap below)
  "KEYMAP with each binding of the keymap BELOW for a key KEYMAP does not bind,
appended after its own. KEYMAP itself when its THROUGH-P is false."
  (if (keymap-through-p keymap)
      (let ((entries (keymap-entries keymap)))
        (keymap-with-entries
         keymap
         (append entries
                 (only-in (keymap-entries below) entries :key #'first :test #'equalp))))
      keymap))

(defun keymap-fact (name &key mode cancel-keys documentation)
  "The keymap fact for the keymap variable NAME, NIL without a seat: (:name NAME
:exit EXIT-or-NIL :cancel STRINGS :passthrough BOOLEAN :doc DOCUMENTATION). MODE is
the keymap when it is up as a mode, and NIL at root, where a keymap's mode options mean
nothing: EXIT, the cancel keys, those of CANCEL-KEYS injected in MODE, and whether it is
passthrough (KEYMAP-PASSTHROUGH-P) come from it."
  (list :name name
        :exit (and mode (keymap-exit mode))
        :cancel (and mode (mapcar #'key-string (injected-cancel-keys mode cancel-keys)))
        :passthrough (and mode (keymap-passthrough-p mode))
        :doc documentation))

(defun keymap-target-p (target)
  "Whether TARGET names a keymap value, which makes it a keymap target rather
than a command (DEC-004)."
  (and (symbolp target)
       (boundp target)
       (keymap-p (symbol-value target))))

(defun target-kind (target)
  "What TARGET is: :keymap for a symbol whose value is a keymap, else :command."
  (if (keymap-target-p target) :keymap :command))

(defun target-call (target)
  "The call a press of a key bound to TARGET, a command, makes: the command, a
symbol or a function, and the list of its arguments, which are data and not
evaluated."
  (if (consp target)
      (values (first target) (rest target))
      (values target '())))

(defun accepts-argument-count-p (lambda-list count)
  "True when a function of LAMBDA-LIST can be called with COUNT arguments. What
follows &REST or &KEY is not checked."
  (multiple-value-bind (required optional rest keys allow-other-keys-p aux keys-p)
      (alexandria:parse-ordinary-lambda-list lambda-list)
    (declare (ignore keys allow-other-keys-p aux))
    (<= (length required)
        count
        (if (or rest keys-p) count (+ (length required) (length optional))))))
