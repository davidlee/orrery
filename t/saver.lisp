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

;;; Reports and the size check

(test a-report-is-one-line-that-starts-on-a-fresh-line
  (is (string= (format nil "partial~%orrery: restart state: it is ~A~%" 42)
               (with-output-to-string (*error-output*)
                 (write-string "partial" *error-output*)
                 (report-restart-state "it is ~A" 42)))))

(test a-report-to-a-failing-stream-is-silent
  (let ((stream (make-string-output-stream)))
    (close stream)
    (finishes (let ((*error-output* stream))
                (report-restart-state "unheard")))))

(test the-size-bound-is-inclusive
  (is-true (restart-state-fits-p +restart-state-max-bytes+))
  (is-false (restart-state-fits-p (1+ +restart-state-max-bytes+))))

(defun text-of-octets (count)
  "A text of COUNT ASCII characters, hence COUNT octets in UTF-8."
  (make-string count :element-type 'base-char :initial-element #\a))

(test a-text-over-the-size-bound-has-a-size-problem-and-one-at-it-does-not
  ;; the text at the bound fails only the decode check
  (let ((over (restart-text-problem (text-of-octets (1+ +restart-state-max-bytes+))))
        (at (restart-text-problem (text-of-octets +restart-state-max-bytes+))))
    (is (stringp over))
    (is (search "size" over))
    (is (not (equal over at)) "the text at the bound was refused for its size")
    (is (not (null at)) "a text that is no restart file passed")))

(test a-text-the-codec-wrote-has-no-problem
  (is (null (restart-text-problem (encode-snapshot (varied-snapshot))))))

(test a-text-the-codec-wrote-past-the-depth-bound-has-a-problem
  (let ((problem (restart-text-problem (encode-snapshot (too-deep-snapshot)))))
    (is (stringp problem))
    (is (search "depth bound" problem))))

;;; Writing the file

(test a-write-replaces-the-file-and-leaves-an-open-reader-the-old-bytes
  ;; rejects: a writer that truncates and rewrites PATH in place
  (with-state-path (path)
    (let ((old (windows-snapshot 2))
          (new (windows-snapshot 3)))
      (write-restart-state old *saved-session* path)
      (let ((old-bytes (file-octets path))
            (old-inode (file-inode path)))
        (with-open-file (reader path :element-type '(unsigned-byte 8))
          (write-restart-state new *saved-session* path)
          (is (not (eql old-inode (file-inode path))) "PATH kept its inode")
          (is (equalp old-bytes (stream-octets reader))
              "a reader that opened the old file did not read it whole")
          (is (equal (snapshot-state-form new) (file-state-form path))))))))

(test the-file-and-the-temporary-file-have-mode-0600
  (with-state-path (path)
    (let (seen)
      ;; the set-aside question is asked after the temporary file is written
      ;; and before it is renamed
      (write-restart-state (windows-snapshot 2) *saved-session* path
                           :set-aside (lambda ()
                                        (setf seen
                                              (loop for name in (directory-entry-names path)
                                                    when (search ".tmp." name)
                                                      collect (let ((file (beside path name)))
                                                                (list (permission-bits file)
                                                                      (file-size file)))))
                                        nil))
      (is (= 1 (length seen)) "temporary files seen: ~S" seen)
      (is (= #o600 (first (first seen))))
      (is (plusp (second (first seen))) "the temporary file was empty")
      (is (= #o600 (permission-bits path)))
      (is (equal (list (file-namestring path)) (directory-entry-names path))
          "the write left something beside the file"))))

(test a-write-that-fails-leaves-no-temporary-file
  (with-state-path (path)
    (make-nonempty-directory-at path)
    (signals error (write-restart-state (windows-snapshot 2) *saved-session* path))
    (is (equal (list (file-namestring path)) (directory-entry-names path)))))

(test a-text-that-does-not-decode-is-refused-before-the-file-system-is-touched
  (with-state-path (path)
    (signals restart-text-refused
      (write-restart-state (too-deep-snapshot) *saved-session* path))
    (is (null (directory-entry-names path)))))

;;; The saver

(test a-put-is-written-after-the-delay-and-decodes-to-the-same-state
  (with-state-path (path)
    (with-saver (saver path :delay 0.3)
      (let ((snapshot (windows-snapshot 3)))
        (multiple-value-bind (appeared seconds)
            (call-timed (lambda ()
                          (publish saver snapshot)
                          (wait-for (lambda () (probe-file path)) :interval 0.01)))
          (is-true appeared "no file was written")
          (is (>= seconds 0.15) "the file appeared after ~A s, inside the delay" seconds))
        (is (equal (snapshot-state-form snapshot) (file-state-form path)))))))

(test a-burst-is-one-write-of-the-last-state
  ;; rejects: a saver that writes each put at once (the first file would
  ;; appear early, holding the first state)
  (with-state-path (path)
    (with-saver (saver path :delay 0.3)
      (let ((last (windows-snapshot 4)))
        (multiple-value-bind (appeared seconds)
            (call-timed (lambda ()
                          (publish saver (windows-snapshot 2))
                          (publish saver (windows-snapshot 3))
                          (publish saver last)
                          (wait-for (lambda () (probe-file path)) :interval 0.01)))
          (is-true appeared "no file was written")
          (is (>= seconds 0.15) "the file appeared after ~A s, inside the delay" seconds))
        (is (equal (snapshot-state-form last) (file-state-form path))
            "the first file held an earlier state")
        (let ((inode (file-inode path)))
          ;; pacing, not a wait for an outcome: a second write would come
          ;; within two delays of the first
          (sleep 0.6)
          (is (eql inode (file-inode path)) "the burst was written more than once"))))))

(test stop-writes-at-once-what-is-left
  (with-state-path (path)
    (with-saver (saver path :delay 30)
      (let ((snapshot (windows-snapshot 3)))
        (publish saver snapshot)
        (is-true (stop-saver saver) "the saver did not end")
        (is (equal (snapshot-state-form snapshot) (file-state-form path)))))))

(test stop-with-an-empty-slot-writes-nothing
  (with-state-path (path)
    (with-saver (saver path :delay 30)
      (is-true (stop-saver saver))
      (is (null (directory-entry-names path))))))

(test the-codecs-notes-are-reported-when-their-set-changes
  ;; four writes: two with a left-out param, then two without
  (with-state-path (path)
    (with-saver (saver path)
      (publish-and-await saver path (windows-snapshot 2 :params (left-out-params)))
      (is-true (await-report "hook") "the note was not reported")
      (publish-and-await saver path (windows-snapshot 3 :params (left-out-params)))
      (publish-and-await saver path (windows-snapshot 4))
      (publish-and-await saver path (windows-snapshot 5))
      ;; every report of a write is made before the next write
      (is (= 1 (reported-count "hook")) "reports: ~S" (reported-lines)))))

(test a-failing-write-is-reported-once-and-once-on-recovery
  (with-state-path (path)
    (with-saver (saver path)
      (let ((later (windows-snapshot 3)))
        (publish-and-await saver path (windows-snapshot 2))
        (remove-directory-of path)
        (publish saver later)
        (is-true (await-report (format nil "could not write ~A" path)))
        ;; pacing: the saver retries during this, silently
        (sleep 0.15)
        (restore-directory-of path)
        (is-true (await-file-state path later))
        (is-true (await-report (format nil "writing ~A again" path)))
        (is (= 1 (reported-count "could not write")) "reports: ~S" (reported-lines))
        (is (= 1 (reported-count "again")) "reports: ~S" (reported-lines))))))

(test a-failed-write-is-retried-without-a-further-put
  (with-state-path (path)
    (with-saver (saver path)
      (let ((later (windows-snapshot 3)))
        (publish-and-await saver path (windows-snapshot 2))
        (remove-directory-of path)
        (publish saver later)
        (is-true (await-report "could not write"))
        (restore-directory-of path)
        (is-true (await-file-state path later)
                 "the snapshot was not written once the directory was back")))))

(test stop-writes-an-unwritten-snapshot-left-by-a-failed-write
  ;; the retry comes a delay after the failure; stop comes at once after the
  ;; directory is back, and must write the snapshot the failure left
  (with-state-path (path)
    (with-saver (saver path :delay 0.3)
      (let ((later (windows-snapshot 3)))
        (publish-and-await saver path (windows-snapshot 2))
        (remove-directory-of path)
        (publish saver later)
        (is-true (await-report "could not write"))
        (restore-directory-of path)
        (is-true (stop-saver saver))
        (is (equal (snapshot-state-form later) (file-state-form path)))))))

(test a-snapshot-whose-text-does-not-decode-is-not-written
  ;; rejects: a writer without the decode check (the file would be replaced
  ;; and nothing reported)
  (with-state-path (path)
    (with-saver (saver path)
      (let ((later (windows-snapshot 3)))
        (publish-and-await saver path (windows-snapshot 2))
        (let ((bytes (file-octets path))
              (inode (file-inode path)))
          (publish saver (too-deep-snapshot))
          (is-true (await-report "could not write"))
          (is (= 1 (reported-count "depth bound")) "reports: ~S" (reported-lines))
          ;; pacing: the saver retries during this, silently
          (sleep 0.15)
          (is (eql inode (file-inode path)) "the old file was replaced")
          (is (equalp bytes (file-octets path)))
          (is (= 1 (reported-count "could not write")) "reports: ~S" (reported-lines))
          (publish saver later)
          (is-true (await-file-state path later))
          (is-true (await-report "again"))
          (is (= 1 (reported-count "again")) "reports: ~S" (reported-lines)))))))

(test set-aside-keeps-the-old-bytes-at-bad-and-writes-the-new-state
  (with-state-path (path)
    (with-saver (saver path)
      (let ((bad (concatenate 'string path ".bad")))
        (publish-and-await saver path (windows-snapshot 2))
        (let ((old-bytes (file-octets path)))
          (saver-set-aside saver)
          (publish-and-await saver path (windows-snapshot 3))
          (is (equalp old-bytes (file-octets bad)))
          (is (= 1 (reported-count (format nil "set the old file aside at ~A" bad)))
              "reports: ~S" (reported-lines))
          ;; the mark was cleared: the next write leaves .bad alone
          (publish-and-await saver path (windows-snapshot 4))
          (is (equalp old-bytes (file-octets bad))))))))

(test a-set-aside-that-fails-is-reported-and-the-state-is-still-written
  (with-state-path (path)
    (with-saver (saver path)
      (let ((bad (concatenate 'string path ".bad")))
        (publish-and-await saver path (windows-snapshot 2))
        (make-nonempty-directory-at bad)
        (saver-set-aside saver)
        (publish-and-await saver path (windows-snapshot 3))
        (is (= 1 (reported-count (format nil "could not set the old file aside at ~A" bad)))
            "reports: ~S" (reported-lines))))))
