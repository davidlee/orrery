;;;; Mode decisions: pure functions over a mode keymap, or NIL for root.
;;;;
;;;; Whether a mode leaves, what it asks river to eat, which modifiers orrery
;;;; must watch. The WM layer applies these; nothing here knows a seat. See
;;;; design § Mode transitions (The decisions), § The bindings-seat (Eating,
;;;; Watching modifiers); DEC-055, DEC-056, DEC-061.

(in-package #:orrery.model)

(defun exits-on-release-p (mode-keymap)
  "True when MODE-KEYMAP is a keymap with the :release exit rule."
  (and mode-keymap (eq :release (keymap-exit mode-keymap))))

(defun leaves-on-command-p (mode-keymap)
  "True when a command runs after leaving MODE-KEYMAP: a one-shot mode. NIL
for sticky and on-release modes, and for root (NIL)."
  (and mode-keymap (eq :one-shot (keymap-exit mode-keymap))))

(defun leaves-on-unbound-p (mode-keymap)
  "True when an unbound key ends MODE-KEYMAP: a one-shot mode. NIL for sticky
and on-release modes, and for root (NIL)."
  (leaves-on-command-p mode-keymap))

(defun released-p (mode-keymap modifiers known)
  "True when MODE-KEYMAP exits on release, every modifier it holds is in the
bit set KNOWN, and one of them is up in MODIFIERS, the bits now down. An unknown
bit is neither up nor down, so a mode with one stays (DEC-055)."
  (and (exits-on-release-p mode-keymap)
       (let ((held (keymap-held mode-keymap)))
         (and (= held (logand held known))
              (/= held (logand held modifiers))))))

(defun entered-keymap (command)
  "The keymap symbol COMMAND declares it enters, or NIL. A trait stored on the
command's symbol, as rule traits are (PRD-002); NIL for a function object.

The declaration lets orrery watch the modifiers of an on-release keymap before
it is entered, so a fast tap is seen (DEC-061). A command that enters an
on-release keymap without declaring the trait gets no early watch."
  (and (symbolp command) (get command 'entered-keymap)))

(defun (setf entered-keymap) (keymap-symbol command)
  "Declare that COMMAND enters the keymap named KEYMAP-SYMBOL; NIL clears it."
  (setf (get command 'entered-keymap) keymap-symbol))

(defun entered-release-keymap (target)
  "The on-release keymap a binding to TARGET enters, or NIL. A keymap target
enters itself; a command enters what its trait names, when that symbol holds a
keymap. A function enters nothing."
  (let ((symbol (if (and (symbolp target) (eq :command (target-kind target)))
                    (entered-keymap target)
                    target)))
    (when (and (symbolp symbol) symbol (eq :keymap (target-kind symbol)))
      (let ((keymap (symbol-value symbol)))
        (and (exits-on-release-p keymap) keymap)))))

(defun watched-modifiers (mode-keymap active-keymap)
  "The held bits of MODE-KEYMAP when it exits on release, ORed with the held
bits of every on-release keymap that a binding of ACTIVE-KEYMAP enters (a
keymap target, or a command whose ENTERED-KEYMAP trait names one)."
  (reduce #'logior (keymap-entries active-keymap)
          :key (lambda (entry)
                 (let ((entered (entered-release-keymap (cdr entry))))
                   (if entered (keymap-held entered) 0)))
          :initial-value (if (exits-on-release-p mode-keymap)
                             (keymap-held mode-keymap)
                             0)))

(defun eat-request (eats-p armed-p)
  "What to ask river to do with the next key: :ENSURE when the mode eats
(EATS-P; every sequence, as river disarms after any key), :CANCEL when it does
not but the last request was ensure (ARMED-P), else NIL (DEC-056)."
  (cond (eats-p :ensure)
        (armed-p :cancel)))
