;;;; Keys: a keysym plus modifier bits, parsing designators, printing them.
;;;;
;;;; A key is its identity (DEC-003): two designators that resolve to the same
;;;; keysym and bits are the same key, and keys compare with EQUALP. See
;;;; design § Keys and keymaps (DEC-012, DEC-013).

(in-package #:orrery.model)

;;; Modifier names and bits. The bits are the protocol's own values
;;; (river_seat_v1.modifiers), kept here so that the model does not depend on
;;; the generated protocol package (C-23). Each entry is (BITS . NAMES): the
;;; first name is the one KEY-STRING writes, and the entries are in printing
;;; order, Super, Ctrl, Alt, Shift, Mod3, Mod5 (C-27).

(defparameter *modifiers*
  '((64 "Super" "Mod4")
    (4 "Ctrl" "Control")
    (8 "Alt" "Mod1")
    (1 "Shift")
    (32 "Mod3")
    (128 "Mod5"))
  "Modifier bits in printing order, each with the names that denote it.")

(defparameter *invalid-key-descriptions*
  '((:unknown-keysym . "unknown keysym")
    (:unknown-modifier . "unknown modifier")
    (:empty-token . "empty key token"))
  "How INVALID-KEY describes each reason, in its report.")

(defstruct (key (:constructor make-key (keysym modifiers)))
  "A keysym and the river_seat_v1.modifiers bits pressed with it."
  (keysym 0 :type (unsigned-byte 32) :read-only t)
  (modifiers 0 :type (unsigned-byte 32) :read-only t))

(defun report-invalid-key (condition stream)
  "Report CONDITION, e.g. unknown keysym \"Retrun\" in \"Super+Retrun\"."
  (let ((token (invalid-key-token condition)))
    (if (eq :not-a-designator (invalid-key-reason condition))
        (format stream "~S is not a key designator" token)
        (format stream "~A ~S in ~S"
                (or (cdr (assoc (invalid-key-reason condition)
                                *invalid-key-descriptions*))
                    "invalid key")
                token
                (invalid-key-text condition)))))

(define-condition invalid-key (error)
  ((text :initarg :text :reader invalid-key-text)
   (token :initarg :token :reader invalid-key-token)
   (reason :initarg :reason :reader invalid-key-reason))
  (:report report-invalid-key)
  (:documentation
   "A designator that does not name a key: its TEXT, the offending TOKEN, and
one of the reasons :unknown-keysym, :unknown-modifier, :empty-token and
:not-a-designator (DEC-013)."))

(defun %invalid-key (text token reason)
  "Signal INVALID-KEY for TEXT, TOKEN and REASON."
  (error 'invalid-key :text text :token token :reason reason))

(defun modifier-bits (name)
  "The modifier bit NAME denotes, matched case-insensitively, or NIL."
  (loop for (bits . names) in *modifiers*
        when (member name names :test #'string-equal)
          return bits))

(defun split-on-plus (text)
  "Split TEXT on #\\+, keeping empty tokens: \"Super++x\" gives three tokens."
  (loop with tokens = '()
        with start = 0
        for plus = (position #\+ text :start start)
        do (push (subseq text start plus) tokens)
        if plus
          do (setf start (1+ plus))
        else
          return (nreverse tokens)))

(defun parse-modifiers (text tokens)
  "The bits ORed from the modifier TOKENS of TEXT; signal INVALID-KEY otherwise."
  (let ((bits 0))
    (dolist (token tokens bits)
      (let ((bit (modifier-bits token)))
        (unless bit
          (%invalid-key text token :unknown-modifier))
        (setf bits (logior bits bit))))))

(defun parse-key-string (text)
  "Parse TEXT into a KEY; signal INVALID-KEY when it does not name one."
  (let* ((tokens (split-on-plus text))
         (empty (find "" tokens :test #'string=)))
    (when empty
      (%invalid-key text empty :empty-token))
    (let* ((modifiers (parse-modifiers text (butlast tokens)))
           (name (car (last tokens)))
           (keysym (keysym-from-name name)))
      (unless keysym
        (%invalid-key text name :unknown-keysym))
      ;; river matches the base-level keysym first, so Shift normalises to the
      ;; lower-case keysym; the modifier bits stay (C-25).
      (when (logtest 1 modifiers)
        (setf keysym (keysym-to-lower keysym)))
      (make-key keysym modifiers))))

(defun parse-key (designator)
  "The KEY DESIGNATOR names: a KEY passes through, a string is parsed.

Modifier names are case-insensitive, the keysym name is not, and a string
joins them with +: \"Super+Return\", \"Ctrl+Alt+Shift+x\". Write a shifted
symbol as \"Super+exclam\" or \"Super+Shift+1\", because Shift normalises a
letter to lower case but cannot know what a layout puts on a shifted key.
Write the + key itself as \"Super+plus\". Signals INVALID-KEY naming the
whole text, the offending token and the reason, for an unknown keysym, an
unknown modifier, an empty token, or a designator that is neither a key nor a
string (DEC-012, DEC-013)."
  (cond ((key-p designator) designator)
        ((stringp designator) (parse-key-string designator))
        (t (%invalid-key designator designator :not-a-designator))))

(defun key-string (key)
  "KEY as a designator, e.g. \"Super+Shift+q\"; PARSE-KEY reads it back.

The modifiers come in a fixed order, Super, Ctrl, Alt, Shift, Mod3, Mod5, and
each prints as its first name in *MODIFIERS*; a modifier bit with no name in
that table is not printed."
  (with-output-to-string (stream)
    (dolist (entry *modifiers*)
      (when (logtest (car entry) (key-modifiers key))
        (write-string (cadr entry) stream)
        (write-char #\+ stream)))
    (write-string (keysym-name (key-keysym key)) stream)))

(defmethod print-object ((object key) stream)
  (print-unreadable-object (object stream :type t)
    (write-string (key-string object) stream)))
