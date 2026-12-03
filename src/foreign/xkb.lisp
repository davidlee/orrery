;;;; libxkbcommon: keysym names to numbers and back.
;;;;
;;;; orrery uses libxkbcommon only to translate between keysym names and
;;;; numbers; river owns the keymap and the keyboard state. These are pure
;;;; table lookups, so any thread may call them (DEC-013).

(in-package #:orrery.foreign)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (define-foreign-library libxkbcommon
    (:linux (:or "libxkbcommon.so.0" (:default "libxkbcommon")))
    (t (:default "libxkbcommon"))))
(use-foreign-library libxkbcommon)

;;; XKB_KEYSYM_NAME_MAX_SIZE is 27; 64 leaves room to spare.
(defparameter *keysym-name-size* 64
  "The buffer size KEYSYM-NAME gives xkb_keysym_get_name.")

(defcfun ("xkb_keysym_from_name" %keysym-from-name) :uint32
  (name :string)
  (flags :int))

(defcfun ("xkb_keysym_get_name" %keysym-get-name) :int
  (keysym :uint32)
  (buffer :pointer)
  (size :size))

(defcfun ("xkb_keysym_to_lower" %keysym-to-lower) :uint32
  (keysym :uint32))

(defun keysym-from-name (name)
  "The keysym NAME denotes, matched case-sensitively, or NIL."
  (let ((keysym (%keysym-from-name name 0)))
    (unless (zerop keysym)
      keysym)))

(defun keysym-name (keysym)
  "The canonical name of KEYSYM, e.g. \"Return\"."
  (with-foreign-pointer (buffer *keysym-name-size*)
    (let ((length (%keysym-get-name keysym buffer *keysym-name-size*)))
      (unless (minusp length)
        (foreign-string-to-lisp buffer :count length)))))

(defun keysym-to-lower (keysym)
  "The lower-case keysym of KEYSYM; KEYSYM itself if it has none."
  (%keysym-to-lower keysym))
