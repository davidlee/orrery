;;;; Keymaps: immutable values from keys to targets.
;;;;
;;;; A keymap is a value: binding or unbinding returns a new keymap and leaves
;;;; the old one alone, so the WM thread reads a keymap with no lock (C-28).
;;;; Functions here take parsed keys, not strings (D2). See design § Keys and
;;;; keymaps (DEC-004).

(in-package #:orrery.model)

(defstruct (keymap (:constructor %make-keymap (entries)))
  "Keys and their targets, as an alist in insertion order."
  (entries '() :type list :read-only t))

(defun empty-keymap ()
  "A keymap with no bindings."
  (%make-keymap '()))

(defun keymap-lookup (keymap key)
  "The target KEY is bound to in KEYMAP, or NIL."
  (cdr (assoc key (keymap-entries keymap) :test #'equalp)))

(defun keymap-keys (keymap)
  "The keys KEYMAP binds, in insertion order."
  (mapcar #'car (keymap-entries keymap)))

(defun keymap-bind (keymap key target)
  "A keymap like KEYMAP but with KEY bound to TARGET.

KEY's target is replaced in place when KEY is bound already; a new key is
appended. KEYMAP itself is unchanged. TARGET must be a non-NIL symbol or a
function (a symbol whose value is a keymap is a keymap target, any other target
is a command; DEC-004)."
  (check-type target (and (or symbol function) (not null)))
  (let* ((entries (keymap-entries keymap))
         (bound (assoc key entries :test #'equalp)))
    (%make-keymap
     (if bound
         (mapcar (lambda (entry)
                   (if (eq entry bound) (cons key target) entry))
                 entries)
         (append entries (list (cons key target)))))))

(defun keymap-unbind (keymap key)
  "A keymap like KEYMAP but with KEY unbound; KEYMAP itself when KEY is unbound."
  (let ((entries (keymap-entries keymap)))
    (if (assoc key entries :test #'equalp)
        (%make-keymap (remove key entries :test #'equalp :key #'car))
        keymap)))

(defun target-kind (target)
  "What TARGET is: :keymap for a symbol whose value is a keymap, else :command."
  (if (and (symbolp target)
           (boundp target)
           (keymap-p (symbol-value target)))
      :keymap
      :command))
