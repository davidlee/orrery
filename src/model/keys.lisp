;;;; Keys, buttons and wheels: a keysym, a pointer button code or a side to
;;;; scroll towards, plus modifier bits; parsing designators, printing them.
;;;;
;;;; A key is its identity (DEC-003): two designators that resolve to the same
;;;; keysym and bits are the same key, and keys compare with EQUALP. A button is
;;;; its own type, so a key never equals a button (DEC-113), and so is a wheel.
;;;; See design § Keys and keymaps (DEC-012, DEC-013) and § The button designator.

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

;;; Buttons. A pointer button is written and bound like a key, but it is its own
;;; type, so a key never equals a button (DEC-113). The codes are the Linux
;;; input event codes river reports for river_seat_v1.get_pointer_binding. Each
;;; entry is (CODE NAME...): the first name is the one KEY-STRING writes.

(defparameter *buttons*
  '((272 "MouseLeft" "BTN_LEFT")
    (273 "MouseRight" "BTN_RIGHT")
    (274 "MouseMiddle" "BTN_MIDDLE")
    (275 "MouseBack" "BTN_SIDE")
    (276 "MouseForward" "BTN_EXTRA"))
  "Pointer buttons a designator may name: (CODE NAME...), CODE the Linux input
event code river reports, the first name printed.")

(defstruct (button (:constructor make-button (code modifiers)))
  "A pointer button code and the river_seat_v1.modifiers bits pressed with it."
  (code 0 :type (unsigned-byte 32) :read-only t)
  (modifiers 0 :type (unsigned-byte 32) :read-only t))

;;; Wheels (IMP-064). A wheel names the side scrolled towards, and is written and
;;; bound like a button. It stands for a touchpad's scroll too. River binds an
;;; axis, both directions at once (river_axis_bindings_v1), so the two wheels of
;;; an axis share one SCROLL-AXIS: see DESIGNATOR-TRIGGER.

(defparameter *wheels*
  '((:top "WheelUp")
    (:bottom "WheelDown")
    (:left "WheelLeft")
    (:right "WheelRight"))
  "The wheels a designator may name: (SIDE NAME), SIDE the one scrolled towards.")

(defstruct (wheel (:constructor make-wheel (side modifiers)))
  "A side to scroll towards and the river_seat_v1.modifiers bits held with it."
  (side :top :type (member :top :bottom :left :right) :read-only t)
  (modifiers 0 :type (unsigned-byte 32) :read-only t))

(defstruct (scroll-axis (:constructor make-scroll-axis (orientation modifiers)))
  "What river binds for a wheel: scrolling either way along ORIENTATION with
exactly the MODIFIERS bits held."
  (orientation :vertical :type (member :vertical :horizontal) :read-only t)
  (modifiers 0 :type (unsigned-byte 32) :read-only t))

(defgeneric designator-trigger (designator)
  (:documentation "What river binds for DESIGNATOR: a key or a button itself, a
wheel's SCROLL-AXIS.")
  (:method (designator) designator)
  (:method ((wheel wheel))
    (make-scroll-axis (if (axis-step :vertical (wheel-side wheel)) :vertical :horizontal)
                      (wheel-modifiers wheel))))

(defun scroll-axis-wheel (axis step)
  "The wheel that a STEP along AXIS scrolls: positive is down or right, as river
signs a distance."
  (make-wheel (ecase (scroll-axis-orientation axis)
                (:vertical (if (plusp step) :bottom :top))
                (:horizontal (if (plusp step) :right :left)))
              (scroll-axis-modifiers axis)))

(defun report-invalid-key (condition stream)
  "Report CONDITION, e.g. unknown keysym \"Retrun\" in \"Super+Retrun\"."
  (let ((token (invalid-key-token condition)))
    (if (eq :not-a-designator (invalid-key-reason condition))
        (format stream "~S is not a key, button or wheel designator" token)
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
   "A designator that does not name a key, a button or a wheel: its TEXT, the offending
TOKEN, and one of the reasons :unknown-keysym, :unknown-modifier, :empty-token
and :not-a-designator (DEC-013)."))

(defun %invalid-key (text token reason)
  "Signal INVALID-KEY for TEXT, TOKEN and REASON."
  (error 'invalid-key :text text :token token :reason reason))

(defun named-in (table name)
  "What NAME denotes in TABLE, entries (VALUE . NAMES), matched
case-insensitively, or NIL."
  (car (find-if (lambda (names) (member name names :test #'string-equal))
                table :key #'cdr)))

(defun modifier-bits (name)
  "The modifier bit NAME denotes, matched case-insensitively, or NIL."
  (named-in *modifiers* name))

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
  "Parse TEXT into a KEY, a BUTTON or a WHEEL; signal INVALID-KEY when it does
not name one. The last token is a button or wheel name first, then a keysym."
  (let* ((tokens (split-on-plus text))
         (empty (find "" tokens :test #'string=)))
    (when empty
      (%invalid-key text empty :empty-token))
    (let* ((modifiers (parse-modifiers text (butlast tokens)))
           (name (car (last tokens)))
           (code (named-in *buttons* name))
           (side (named-in *wheels* name))
           (keysym (keysym-from-name name)))
      (cond (code (make-button code modifiers))
            (side (make-wheel side modifiers))
            ((null keysym) (%invalid-key text name :unknown-keysym))
            ;; river matches the base-level keysym first, so Shift normalises to
            ;; the lower-case keysym; the modifier bits stay (C-25). A button or
            ;; a wheel has no keysym, so Shift leaves it alone.
            (t (make-key (if (logtest 1 modifiers) (keysym-to-lower keysym) keysym)
                         modifiers))))))

(defun parse-key (designator)
  "The designator DESIGNATOR names: a KEY, a BUTTON or a WHEEL passes through, a
string is parsed.

Modifier names are case-insensitive, the keysym name is not, and a string
joins them with +: \"Super+Return\", \"Ctrl+Alt+Shift+x\". Write a shifted
symbol as \"Super+exclam\" or \"Super+Shift+1\", because Shift normalises a
letter to lower case but cannot know what a layout puts on a shifted key.
Write a button by any of its names in *BUTTONS*, in any case:
\"Super+MouseLeft\" or \"super+btn_left\"; a wheel, or a touchpad's scroll, by the
side it scrolls towards: \"Super+WheelUp\" (see *WHEELS*). Signals INVALID-KEY naming the
whole text, the offending token and the reason, for an unknown button or
keysym name, an unknown modifier, an empty token, or a designator that is
none of these and no string (DEC-012, DEC-013)."
  (cond ((typep designator '(or key button wheel)) designator)
        ((stringp designator) (parse-key-string designator))
        (t (%invalid-key designator designator :not-a-designator))))

(defgeneric designator-with-modifiers (designator bits)
  (:documentation "DESIGNATOR, a key, a button or a wheel, with BITS ORed
into its modifiers."))

(defmethod designator-with-modifiers ((key key) bits)
  (make-key (key-keysym key) (logior (key-modifiers key) bits)))

(defmethod designator-with-modifiers ((button button) bits)
  (make-button (button-code button) (logior (button-modifiers button) bits)))

(defmethod designator-with-modifiers ((wheel wheel) bits)
  (make-wheel (wheel-side wheel) (logior (wheel-modifiers wheel) bits)))

(defgeneric designator-parts (designator)
  (:documentation "DESIGNATOR's modifier bits and printed name, two values."))

(defmethod designator-parts ((key key))
  (values (key-modifiers key) (keysym-name (key-keysym key))))

(defmethod designator-parts ((button button))
  (values (button-modifiers button) (button-name (button-code button))))

(defmethod designator-parts ((wheel wheel))
  (values (wheel-modifiers wheel) (second (assoc (wheel-side wheel) *wheels*))))

(defun button-name (code)
  "The name a button of CODE prints as: its first name in *BUTTONS*, or
ButtonCODE for a code the table lacks, which PARSE-KEY does not read back."
  (or (second (assoc code *buttons*))
      (format nil "Button~D" code)))

(defun key-string (designator)
  "DESIGNATOR, a key, a button or a wheel, as a designator string, e.g.
\"Super+Shift+q\" or \"Super+MouseLeft\"; PARSE-KEY reads it back.

The modifiers come in a fixed order, Super, Ctrl, Alt, Shift, Mod3, Mod5, and
each prints as its first name in *MODIFIERS*; a modifier bit with no name in
that table is not printed. Then comes the name of the keysym, button or wheel."
  (multiple-value-bind (bits name) (designator-parts designator)
    (with-output-to-string (stream)
      (dolist (entry *modifiers*)
        (when (logtest (car entry) bits)
          (write-string (cadr entry) stream)
          (write-char #\+ stream)))
      (write-string name stream))))

(defmethod print-object ((object key) stream)
  (print-unreadable-object (object stream :type t)
    (write-string (key-string object) stream)))

(defmethod print-object ((object button) stream)
  (print-unreadable-object (object stream :type t)
    (write-string (key-string object) stream)))

(defmethod print-object ((object wheel) stream)
  (print-unreadable-object (object stream :type t)
    (write-string (key-string object) stream)))
