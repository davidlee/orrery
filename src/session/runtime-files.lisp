;;;; Runtime files: the names orrery gives the files it keeps in
;;;; XDG_RUNTIME_DIR. This is the one place that joins the runtime directory and
;;;; a name, and the one place that says an empty string is unset. See SL-017
;;;; design § The path.

(in-package #:orrery.session)

(defun given-string (value)
  "VALUE when it is a string with characters, else NIL: an empty string is
unset."
  (and value (plusp (length value)) value))

(defun runtime-directory-file (xdg-runtime-dir name)
  "The path XDG-RUNTIME-DIR/NAME, a trailing slash on the directory not
doubled; NIL when either is NIL or the empty string."
  (let ((directory (given-string xdg-runtime-dir)))
    (when (and directory (given-string name))
      (format nil "~A/~A" (string-right-trim "/" directory) name))))

(defun runtime-file-path (xdg-runtime-dir wayland-display extension)
  "The path of orrery's file of EXTENSION for the session on WAYLAND-DISPLAY:
XDG-RUNTIME-DIR/orrery-WAYLAND-DISPLAY.EXTENSION, a trailing slash on the
directory not doubled; NIL when either variable is NIL or the empty string."
  (when (given-string wayland-display)
    (runtime-directory-file xdg-runtime-dir
                            (format nil "orrery-~A.~A" wayland-display extension))))
