;;;; Temporary directories unique across processes.

(in-package #:orrery/tests)

(defvar *directory-random-state* (make-random-state t)
  "Seeded from the system's entropy, unlike the default *random-state*, which
every fresh SBCL starts from the same: test runs started together in one second
would otherwise name the same directory.")

(defun fresh-temporary-directory (prefix)
  "A new, empty directory under the temporary directory, named from PREFIX."
  (ensure-directories-exist
   (uiop:merge-pathnames* (format nil "~A-~D-~D/" prefix (get-universal-time)
                                  (random most-positive-fixnum *directory-random-state*))
                          (uiop:temporary-directory))))

(defun runtime-directory-in (directory)
  "DIRECTORY's subdirectory runtime/, made if missing, with mode 0700 as an
XDG_RUNTIME_DIR must have. A river launched with it keeps its socket, and the
orrery it runs keeps its files, out of the user's runtime directory (ISS-022)."
  (let ((runtime (uiop:merge-pathnames* "runtime/" directory)))
    (ensure-directories-exist runtime)
    (sb-posix:chmod (uiop:native-namestring runtime) #o700)
    runtime))

(defun directory-of (path)
  "The directory of the file at PATH, as text without its final slash."
  (string-right-trim "/" (directory-namestring path)))
