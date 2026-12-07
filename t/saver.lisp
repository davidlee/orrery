;;;; Session-level runtime paths and identity (SL-017 PHASE-05): the state path
;;;; beside the control socket, and the identity of a river session read from
;;;; its Wayland socket. From PHASE-06 this file also holds the saver tests.
;;;; Identity tests use real Unix listeners in a temporary directory.

(in-package #:orrery/tests)

(def-suite* saver :in :unit)

;;; Helpers local to this file

(defun beside (path name)
  "The path of NAME in the directory of the file at PATH."
  (concatenate 'string (directory-namestring path) name))

(defun link-to (target name)
  "Make a symbolic link NAME that points at TARGET."
  (sb-posix:symlink target name))

(defun change-time-stamp (path)
  "The change time of the file PATH leads to, as coreutils' stat prints it to
the nanosecond: \"SECONDS.NNNNNNNNN\". A reading independent of the statx
binding under test."
  (string-trim '(#\Newline)
               (uiop:run-program (list "stat" "-L" "-c" "%.9Z" path)
                                 :output :string)))

(defun call-with-listener-behind-link (function)
  "Call FUNCTION with a directory, a target path, and the display name of a
link in that directory to the target, with a listener bound at the target. The
listener is closed and the files removed afterwards."
  (with-socket-path (target)
    (let ((directory (directory-of target))
          (display "wl-link"))
      (link-to target (beside target display))
      (let ((listener (make-bound-socket target :listen t)))
        (unwind-protect (funcall function directory target display)
          (ignore-errors (sb-bsd-sockets:socket-close listener)))))))

;;; The state path

(test the-state-path-is-nil-unless-both-variables-are-given
  (dolist (directory '(nil "" "/run/user/1" "/run/user/1/"))
    (dolist (display '(nil "" "wayland-1" "a/b"))
      (let ((path (default-state-path directory display)))
        (if (and (member directory '("/run/user/1" "/run/user/1/") :test #'equal)
                 (member display '("wayland-1" "a/b") :test #'equal))
            (is (stringp path) "~S ~S gave no path" directory display)
            (is (null path) "~S ~S gave ~S" directory display path))))))

(test the-state-path-sits-beside-the-socket-and-is-not-doubled-by-a-trailing-slash
  (is (equal "/run/user/1/orrery-wayland-1.state"
             (default-state-path "/run/user/1" "wayland-1")))
  (is (equal "/run/user/1/orrery-wayland-1.state"
             (default-state-path "/run/user/1/" "wayland-1"))))

(test a-display-name-with-a-slash-is-kept-in-the-state-path
  (is (equal "/run/user/1/orrery-a/b.state" (default-state-path "/run/user/1" "a/b"))))

(test a-runtime-file-with-the-socket-extension-is-the-default-socket-path
  (is (equal "/run/user/1/orrery-wayland-1.sock"
             (runtime-file-path "/run/user/1/" "wayland-1" "sock")))
  (is (equal (default-socket-path nil "/run/user/1/" "wayland-1")
             (runtime-file-path "/run/user/1/" "wayland-1" "sock")))
  (is (equal "/run/user/1/orrery-wayland-1.bad"
             (runtime-file-path "/run/user/1" "wayland-1" "bad"))))

;;; The session identity

(test the-identity-of-a-listener-behind-a-link-is-the-listeners-own
  (call-with-listener-behind-link
   (lambda (directory target display)
     (let ((identity (session-identity directory display))
           (status (sb-posix:stat target)))
       (is (= 4 (length identity)))
       (destructuring-bind (device inode seconds nanoseconds) identity
         (is (= (sb-posix:stat-dev status) device))
         (is (= (sb-posix:stat-ino status) inode))
         (is (= (sb-posix:stat-ctime status) seconds))
         (is (equal (change-time-stamp target)
                    (format nil "~D.~9,'0D" seconds nanoseconds))
             "the nanoseconds are not the change time's"))))))

(test a-listener-replaced-behind-a-stable-link-changes-the-identity
  (with-socket-path (target)
    (let* ((directory (directory-of target))
           (display "wl-link")
           (link (beside target display))
           (listener nil))
      (link-to target link)
      (unwind-protect
           (progn
             (setf listener (make-bound-socket target :listen t))
             (let ((followed (session-identity directory display))
                   (link-itself (path-identity link)))
               (sb-bsd-sockets:socket-close listener)
               (setf listener nil)
               (sb-posix:unlink target)
               (setf listener (make-bound-socket target :listen t))
               (let ((replaced (session-identity directory display)))
                 (is (and followed replaced) "a listener behind the link had no identity")
                 (is (not (equal followed replaced))
                     "the followed identity did not change"))
               (is (equal link-itself (path-identity link))
                   "the link itself changed, so the control proves nothing")))
        (when listener
          (ignore-errors (sb-bsd-sockets:socket-close listener)))))))

(test a-path-that-is-not-a-socket-has-no-identity
  (with-socket-path (path)
    (let ((directory (directory-of path)))
      (with-open-file (stream (beside path "regular")
                              :direction :output)
        (write-line "x" stream))
      (ensure-directories-exist (beside path "subdirectory/"))
      (link-to (beside path "missing") (beside path "dangling"))
      (dolist (name '("regular" "subdirectory" "dangling" "missing"))
        (is (null (session-identity directory name)) "~A had an identity" name)))))

(test no-identity-without-both-variables
  (call-with-listener-behind-link
   (lambda (directory target display)
     (declare (ignore target))
     (is (session-identity directory display))
     (dolist (empty '(nil ""))
       (is (null (session-identity empty display)))
       (is (null (session-identity directory empty)))))))

(test file-status-names-the-type-of-a-file
  (with-socket-path (path)
    (let ((directory (directory-of path))
          (regular (beside path "regular")))
      (with-open-file (stream regular :direction :output)
        (write-line "x" stream))
      (is (eq :regular (file-status regular)))
      (is (eq :directory (file-status directory)))
      (is (null (file-status (beside path "missing")))))))
