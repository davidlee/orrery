;;;; Restart state: the path the session's state file takes, beside its control
;;;; socket, and the identity of the session the socket stands for — what a
;;;; start checks before it trusts a file. PHASE-06 adds the saver and PHASE-09
;;;; its store. See SL-017 design § The path and § Session identity.

(in-package #:orrery.session)

(defun default-state-path (xdg-runtime-dir wayland-display)
  "The path of the session's state file: beside its control socket,
XDG-RUNTIME-DIR/orrery-WAYLAND-DISPLAY.state, or NIL when either variable is
NIL or the empty string. No environment is read here and there is no override."
  (runtime-file-path xdg-runtime-dir wayland-display "state"))

(defun session-identity (xdg-runtime-dir wayland-display)
  "The identity of the river session whose Wayland socket is
XDG-RUNTIME-DIR/WAYLAND-DISPLAY: the list (device inode ctime-seconds
ctime-nanoseconds) of the file that name leads to, links followed as connect
follows them, read by one statx call. NIL when either variable is NIL or the
empty string, when there is no such file, or when it is not a socket. Never
signals for a missing or odd file."
  (let ((path (runtime-directory-file xdg-runtime-dir wayland-display)))
    (when path
      (multiple-value-bind (type device inode seconds nanoseconds)
          (file-status path)
        (when (eq type :socket)
          (list device inode seconds nanoseconds))))))
