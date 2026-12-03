(in-package #:orrery.commands)

;;; Commands: functions of no arguments that act on the current seat, and the
;;; default root keymap that binds them. See design § Default commands.

(defun spawn-terminal ()
  "Start a terminal, foot. Safe to call from any thread."
  (spawn "foot"))

(defun focus-previous ()
  "Focus the current seat's previous window, if it has one. Runs on the WM
thread: bind it to a key, or call (call-in-wm #'focus-previous)."
  (let ((seat (current-seat)))
    (when seat
      (let ((window (previous-window seat)))
        (when window
          (focus-window seat window))))))

(defun close-window ()
  "Ask river to close the current seat's focused window, if it has one. Runs
on the WM thread: bind it to a key, or call
(call-in-wm #'close-window)."
  (let ((seat (current-seat)))
    (when seat
      (let ((window (seat-focus seat)))
        (when window
          (request-close window))))))

;; Super+Tab is a placeholder: IMP-006's MRU switcher takes it over.
(defkeymap *root-keymap*
  ("Super+Return" spawn-terminal)
  ("Super+Tab" focus-previous)
  ("Super+Shift+q" close-window))
