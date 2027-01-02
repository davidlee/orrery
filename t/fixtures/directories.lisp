;;;; Temporary directories unique across processes, log files, and links.

(in-package #:orrery/tests)

(defvar *directory-random-state* (make-random-state t)
  "Seeded from the system's entropy, unlike the default *random-state*, which
every fresh SBCL starts from the same: test runs started together in one second
would otherwise name the same directory.")

(defun fresh-temporary-directory (prefix &key (root (uiop:temporary-directory)))
  "A new, empty directory under ROOT (default: the temporary directory), named
from PREFIX."
  (ensure-directories-exist
   (uiop:merge-pathnames* (format nil "~A-~D-~D/" prefix (get-universal-time)
                                  (random most-positive-fixnum *directory-random-state*))
                          root)))

(defun private-directory (directory)
  "DIRECTORY, made if missing, with mode 0700 as an XDG_RUNTIME_DIR must have."
  (ensure-directories-exist directory)
  (sb-posix:chmod (uiop:native-namestring directory) #o700)
  directory)

(defun runtime-directory-in (directory)
  "DIRECTORY's private subdirectory runtime/. A river launched with it keeps its
socket, and the orrery it runs keeps its files, out of the user's runtime
directory (ISS-022)."
  (private-directory (uiop:merge-pathnames* "runtime/" directory)))

(defun call-with-runtime-directory (function)
  "Call FUNCTION with a fresh private directory on a tmpfs (/dev/shm), as the
user's runtime directory is; delete it afterwards."
  (let ((directory (private-directory
                    (fresh-temporary-directory "orrery-runtime" :root #p"/dev/shm/"))))
    (unwind-protect (funcall function directory)
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))

(defmacro with-runtime-directory ((directory) &body body)
  "Run BODY with DIRECTORY bound as CALL-WITH-RUNTIME-DIRECTORY gives it."
  `(call-with-runtime-directory (lambda (,directory) ,@body)))

(defun unslashed (path)
  "PATH, a pathname, as text without a final slash."
  (string-right-trim "/" (uiop:native-namestring path)))

(defun directory-of (path)
  "The directory of the file at PATH, as text without its final slash."
  (string-right-trim "/" (directory-namestring path)))

(defun write-text (path text)
  "Make TEXT the whole of the file at PATH, whose directory is made if missing."
  (with-open-file (out (ensure-directories-exist path) :direction :output
                                                       :if-exists :supersede
                                                       :external-format :utf-8)
    (write-string text out)))

(defun file-text (path)
  "The text of the file at PATH, or NIL when there is none."
  (and (probe-file path) (uiop:read-file-string path :external-format :utf-8)))

(defun call-with-log-file (function)
  "Call FUNCTION with the path of a fresh, empty log file. Delete the file when
FUNCTION returns; keep it on any other exit, as evidence of what went wrong."
  (let ((log-file (uiop:tmpize-pathname
                   (uiop:merge-pathnames* "orrery-river.log" (uiop:temporary-directory)))))
    (multiple-value-prog1 (funcall function log-file)
      (uiop:delete-file-if-exists log-file))))

(defmacro with-log-file ((log-file) &body body)
  "Run BODY with LOG-FILE bound as CALL-WITH-LOG-FILE gives it."
  `(call-with-log-file (lambda (,log-file) ,@body)))

(defun link-to (target name)
  "Make the symbolic link NAME, a pathname, point at TARGET. A link that does
already is left alone: a running session may be reading through it."
  (let ((target (unslashed target))
        (name (uiop:native-namestring (ensure-directories-exist name))))
    (unless (equal target (ignore-errors (sb-posix:readlink name)))
      (ignore-errors (sb-posix:unlink name))
      (sb-posix:symlink target name))))
