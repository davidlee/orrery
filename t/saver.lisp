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

(test equal-identities-alone-have-equal-tokens
  (is (null (session-token nil)))
  (is (equal (session-token (list 38 1042 1796629000 512000000))
             (session-token (list 38 1042 1796629000 512000000))))
  (let ((tokens (mapcar #'session-token
                        '((38 1042 1796629000 512000000)
                          (3 1042 1796629000 512000000)
                          (38 104 1796629000 512000000)
                          (38 1042 1796629001 512000000)
                          (38 1042 1796629000 512000001)
                          ;; the same digits, divided elsewhere
                          (381 42 1796629000 512000000)))))
    (is (every #'stringp tokens))
    (is (equal tokens (remove-duplicates tokens :test #'equal))
        "two identities share a token: ~S" tokens)))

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

(test a-change-to-nothing-saved-is-not-written
  (let ((base (comparison-snapshot)))
    (loop for (description changed) in (unsaved-changes base)
          do (with-state-path (path)
               (with-saver (saver path :delay 30)
                 (multiple-value-bind (state exists)
                     (file-after-publish saver path changed base)
                   (declare (ignore state))
                   (is (null exists)
                       "~A: the saver wrote a file for a change the file does not hold"
                       description)))))))

(test a-change-to-each-saved-fact-is-written
  (let ((base (comparison-snapshot)))
    (loop for (description changed) in (saved-changes base)
          do (with-state-path (path)
               (with-saver (saver path :delay 30)
                 (multiple-value-bind (state exists)
                     (file-after-publish saver path changed base)
                   (is-true exists
                            "~A: the saver wrote no file for a saved change"
                            description)
                   (is (equal (snapshot-state-form changed) state)
                       "~A: the file does not hold the changed state"
                       description)))))))

(test a-saved-change-then-an-unsaved-one-writes-the-saved-change
  (with-state-path (path)
    (with-saver (saver path :delay 30)
      (let* ((base (comparison-snapshot))
             (saved (second (first (saved-changes base))))
             (unsaved (second (first (unsaved-changes saved)))))
        (publish saver saved base)
        (publish saver unsaved saved)
        (is-true (stop-saver saver) "the saver did not end")
        (is (equal (snapshot-state-form saved) (file-state-form path))
            "the file does not hold the saved change")))))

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

;;; Degraded starts (SL-017 PHASE-09): the store from the environment, and the
;;; file read at start. The environment is never touched: restart-store is
;;; given its variables as arguments, and the reader is given a set-aside
;;; function that records its calls.

(defun output-lines (text)
  "The non-empty lines of TEXT."
  (remove "" (uiop:split-string text :separator '(#\Newline)) :test #'string=))

(defun capturing-lines (thunk)
  "Call THUNK with *ERROR-OUTPUT* captured: (values its first value, the lines it
wrote, the serious condition that escaped it or NIL). It never lets a serious
condition through: a STORAGE-CONDITION is not an ERROR, and the framework would
not catch it. It asserts nothing, so it may run on a thread."
  (let ((output (make-string-output-stream)))
    (handler-case
        (let ((value (let ((*error-output* output)) (funcall thunk))))
          (values value (output-lines (get-output-stream-string output)) nil))
      (serious-condition (condition)
        (values nil nil condition)))))

(defun reporting-lines (thunk)
  "As CAPTURING-LINES, but an escaped condition fails the test: (values value
lines)."
  (multiple-value-bind (value lines escaped) (capturing-lines thunk)
    (when escaped
      (fail "a ~S escaped" (type-of escaped)))
    (values value lines)))

(defun store-result (&key xdg-runtime-dir wayland-display wayland-socket)
  "What restart-store answers for the given variables: (values path session
lines), the lines it reported."
  (multiple-value-bind (answers lines)
      (reporting-lines (lambda ()
                         (multiple-value-list
                          (restart-store :xdg-runtime-dir xdg-runtime-dir
                                         :wayland-display wayland-display
                                         :wayland-socket wayland-socket))))
    (values (first answers) (second answers) lines)))

(defun read-result (path set-aside &optional (session *saved-session*))
  "What read-restart-state answers for PATH and SESSION, calling SET-ASIDE to
mark: (values saved-state lines)."
  (reporting-lines (lambda () (read-restart-state path session set-aside))))

(defun counting-set-aside (&optional (action (constantly nil)))
  "A set-aside function that calls ACTION and counts its calls: (values the
function, a function that answers the count)."
  (let ((calls 0))
    (values (lambda (&rest arguments)
              (declare (ignore arguments))
              (incf calls)
              (funcall action))
            (lambda () calls))))

(defun bad-path-of (path)
  "Where the saver keeps the file it sets aside from PATH."
  (concatenate 'string path ".bad"))

(defun octets-or-nil (path)
  "The octets of the file at PATH, NIL when there is none."
  (and (probe-file path) (file-octets path)))

(defun mentions-p (line &rest fragments)
  "True when LINE contains every one of FRAGMENTS."
  (every (lambda (fragment) (search fragment line)) fragments))

(defun entries-of (directory)
  "The names in DIRECTORY, sorted."
  (directory-entry-names (concatenate 'string directory "/entry")))

(defun call-with-listening-display (function &key (display "wayland-t"))
  "Call FUNCTION with a fresh directory of mode 0700 and DISPLAY, the name of a
socket with a real listener in it (in a subdirectory when DISPLAY has a slash).
The listener is closed and the directory deleted afterwards."
  (with-socket-path (anchor)
    (let* ((directory (directory-of anchor))
           (socket (concatenate 'string directory "/" display)))
      (ensure-directories-exist socket)
      (let ((listener (make-bound-socket socket :listen t)))
        (unwind-protect (funcall function directory display)
          (ignore-errors (sb-bsd-sockets:socket-close listener)))))))

(defmacro with-listening-display ((directory display &rest keys) &body body)
  "Run BODY with DIRECTORY and DISPLAY as CALL-WITH-LISTENING-DISPLAY gives them."
  `(call-with-listening-display (lambda (,directory ,display) ,@body) ,@keys))

;;; restart-store

(test restart-store-answers-the-path-and-the-identity-of-the-socket-and-touches-nothing
  (with-listening-display (directory display)
    (let ((before (entries-of directory)))
      (multiple-value-bind (path session lines)
          (store-result :xdg-runtime-dir directory :wayland-display display)
        (is (equal (default-state-path directory display) path))
        (is (= 4 (length session)))
        (is (equal (session-identity directory display) session))
        (is (null lines) "reported ~S" lines)
        (is (equal before (entries-of directory)))))))

(test restart-store-gives-no-store-and-one-line-when-a-variable-is-unset-or-empty
  (with-listening-display (directory display)
    (let ((before (entries-of directory)))
      (dolist (case (list (list nil display) (list "" display)
                          (list directory nil) (list directory "")))
        (destructuring-bind (given-directory given-display) case
          (multiple-value-bind (path session lines)
              (store-result :xdg-runtime-dir given-directory :wayland-display given-display)
            (is (null path) "~S gave a path" case)
            (is (null session) "~S gave a session" case)
            (is (= 1 (length lines)) "~S reported ~S" case lines)
            (is (every (lambda (line) (mentions-p line "XDG_RUNTIME_DIR" "WAYLAND_DISPLAY"))
                       lines)
                "~S: the line names neither variable: ~S" case lines))))
      (is (equal before (entries-of directory)) "something was created"))))

(test restart-store-gives-no-store-when-the-runtime-directory-is-missing
  (with-state-path (path)
    (let* ((directory (directory-of path))
           (gone (concatenate 'string directory "/gone")))
      (multiple-value-bind (store-path session lines)
          (store-result :xdg-runtime-dir gone :wayland-display "wayland-t")
        (is (null store-path))
        (is (null session))
        (is (= 1 (length lines)) "reported ~S" lines)
        (is (every (lambda (line) (mentions-p line "gone" "its directory")) lines) "~S" lines))
      (is (null (directory-entry-names path)) "something was created"))))

(test restart-store-gives-no-store-when-the-runtime-directory-fails-directory-problem
  ;; the socket is real, so the directory's mode is the only thing wrong
  (with-listening-display (directory display)
    (sb-posix:chmod directory #o755)
    (let ((problem (directory-problem (sb-posix:getuid) #o755 (sb-posix:getuid)))
          (before (entries-of directory)))
      (is (stringp problem) "the control proves nothing")
      (multiple-value-bind (path session lines)
          (store-result :xdg-runtime-dir directory :wayland-display display)
        (is (null path))
        (is (null session))
        (is (= 1 (length lines)) "reported ~S" lines)
        (is (every (lambda (line) (mentions-p line problem)) lines)
            "the line does not give the reason ~S: ~S" problem lines))
      (is (equal before (entries-of directory))))))

(test restart-store-gives-no-store-for-a-display-that-names-no-socket
  (with-state-path (path)
    (let ((directory (directory-of path)))
      (put-text (concatenate 'string directory "/a-file") "x")
      (dolist (display '("missing" "a-file"))
        (multiple-value-bind (store-path session lines)
            (store-result :xdg-runtime-dir directory :wayland-display display)
          (is (null store-path) "~A gave a path" display)
          (is (null session))
          (is (= 1 (length lines)) "~A reported ~S" display lines)
          (is (every (lambda (line) (mentions-p line display "not a socket")) lines) "~S" lines)))
      (is (equal '("a-file") (entries-of directory)) "something was created"))))

(test restart-store-gives-no-store-for-a-display-that-is-a-path
  ;; a socket really is at DIR/a/b; the state path's directory, DIR/orrery-a/,
  ;; is not there
  (with-listening-display (directory display :display "a/b")
    (let ((before (entries-of directory)))
      (is (session-identity directory display) "the control proves nothing")
      (multiple-value-bind (path session lines)
          (store-result :xdg-runtime-dir directory :wayland-display display)
        (is (null path))
        (is (null session))
        (is (= 1 (length lines)) "reported ~S" lines)
        (is (every (lambda (line) (mentions-p line "orrery-a")) lines) "~S" lines))
      (is (equal before (entries-of directory))))))

(test restart-store-gives-no-store-whenever-WAYLAND_SOCKET-is-present-and-leaves-the-file-alone
  ;; every other check passes: a real listener, a usable directory, a file
  ;; whose header matches the listener (RV-074 F-11)
  (with-listening-display (directory display)
    (let* ((path (default-state-path directory display))
           (identity (session-identity directory display)))
      (put-text path (restart-file-text (body-literal) (header-for :session identity)))
      (is (equal path (store-result :xdg-runtime-dir directory :wayland-display display))
          "without WAYLAND_SOCKET the store was refused: the control proves nothing")
      (let ((bytes (file-octets path))
            (inode (file-inode path))
            (before (entries-of directory)))
        (dolist (value '("3" ""))
          (multiple-value-bind (store-path session lines)
              (store-result :xdg-runtime-dir directory :wayland-display display
                            :wayland-socket value)
            (is (null store-path) "WAYLAND_SOCKET ~S gave a path" value)
            (is (null session))
            (is (= 1 (length lines)) "WAYLAND_SOCKET ~S reported ~S" value lines)
            (is (every (lambda (line) (mentions-p line "WAYLAND_SOCKET")) lines)
                "~S" lines)
            (is (equalp bytes (file-octets path)) "the file was replaced")
            (is (eql inode (file-inode path)) "the file was replaced")
            (is (equal before (entries-of directory)))))))))

;;; read-restart-state: files that are not read

(test no-file-is-a-fresh-start-with-one-line-and-nothing-created
  (with-state-path (path)
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (multiple-value-bind (saved lines) (read-result path set-aside)
        (is (null saved))
        (is (= 1 (length lines)) "reported ~S" lines)
        (is (every (lambda (line) (mentions-p line path)) lines) "~S" lines)
        (is (= 0 (funcall calls)) "a missing file was marked")
        (is (null (directory-entry-names path)) "something was created")))))

(test a-valid-file-for-the-session-is-returned-and-nothing-is-reported
  (with-state-path (path)
    (put-text path (restart-file-text (body-literal)))
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (multiple-value-bind (saved lines) (read-result path set-aside)
        (is (equal (body-literal) (and saved (saved-state-form saved))))
        (is (null lines) "reported ~S" lines)
        (is (= 0 (funcall calls)))))))

(defun check-unreadable (path description)
  "Check that read-restart-state, given the file at PATH, answers NIL, reports
one line that names PATH and its .bad, marks the file once, and leaves it where
it is."
  (let ((bytes (file-octets path)))
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (multiple-value-bind (saved lines) (read-result path set-aside)
        (is (null saved) "~A: the file was read" description)
        (is (= 1 (length lines)) "~A: reported ~S" description lines)
        (is (every (lambda (line) (mentions-p line path (bad-path-of path))) lines)
            "~A: the line names no .bad: ~S" description lines)
        (is (= 1 (funcall calls)) "~A: marked ~D times" description (funcall calls))
        (is (equalp bytes (file-octets path)) "~A: the file changed" description)
        (is (equal (list (file-namestring path)) (directory-entry-names path))
            "~A: the directory changed" description)))))

(test an-unreadable-file-is-reported-once-marked-once-and-kept-under-its-own-name
  (dolist (case (list (cons "an empty file" "")
                      (cons "a truncated header" "(:orrery-restart-state :format")
                      (cons "a header of something else"
                            (restart-file-text (body-literal)
                                               '(:something-else :format 1 :session (1))))
                      (cons "a truncated body"
                            (format nil "~A~%(:contexts (" (printed (header-for))))
                      (cons "a malformed body"
                            (restart-file-text '(:contexts "no" :windows 7)))
                      (cons "a hash form"
                            (format nil "~A~%#.(error \"read-time evaluation\")"
                                    (printed (header-for))))))
    (with-state-path (path)
      (put-text path (cdr case))
      (check-unreadable path (car case)))))

(test a-path-that-is-not-a-regular-file-is-unreadable
  (with-state-path (path)
    (ensure-directories-exist (uiop:ensure-directory-pathname path))
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (multiple-value-bind (saved lines) (read-result path set-aside)
        (is (null saved))
        (is (= 1 (length lines)) "reported ~S" lines)
        (is (every (lambda (line) (mentions-p line path "regular")) lines) "~S" lines)
        (is (= 1 (funcall calls)))))))

(defun read-result-within (seconds path set-aside)
  "As READ-RESULT, run on a thread that is joined for SECONDS: (values saved lines
finished-p). A reader that blocks, on a FIFO say, is released and reported as
unfinished, so it cannot hang the suite."
  (flet ((join (thread) (sb-thread:join-thread thread :timeout seconds :default :timeout)))
    (let* ((thread (sb-thread:make-thread
                    (lambda ()
                      (multiple-value-list
                       (capturing-lines (lambda () (read-restart-state path *saved-session*
                                                                       set-aside)))))
                    :name "read-restart-state under test"))
           (answers (join thread)))
      (when (eq answers :timeout)
        ;; opening the FIFO for reading and writing does not block, and
        ;; releases a reader blocked in its open
        (sb-posix:close (sb-posix:open path sb-posix:o-rdwr))
        (setf answers (join thread)))
      (if (eq answers :timeout)
          (values nil nil nil)
          (destructuring-bind (saved lines escaped) answers
            (when escaped
              (fail "a ~S escaped" (type-of escaped)))
            (values saved lines t))))))

(test a-fifo-is-reported-as-unreadable-and-does-not-block
  (with-state-path (path)
    (sb-posix:mkfifo path #o600)
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (multiple-value-bind (saved lines finished-p) (read-result-within 5 path set-aside)
        (is-true finished-p "the reader blocked on the FIFO")
        (is (null saved))
        (when finished-p
          (is (= 1 (length lines)) "reported ~S" lines)
          (is (every (lambda (line) (mentions-p line path "regular")) lines) "~S" lines)
          (is (= 1 (funcall calls))))))))

(defun make-sparse-file (path size)
  "Make a file at PATH of SIZE octets that takes no room, all zero."
  (let ((descriptor (sb-posix:open path (logior sb-posix:o-wronly sb-posix:o-creat) #o600)))
    (unwind-protect (sb-posix:ftruncate descriptor size)
      (sb-posix:close descriptor))))

(test a-file-over-the-size-bound-is-unreadable-because-of-its-size
  ;; a file read for its content would fail its header instead
  (with-state-path (path)
    (make-sparse-file path (1+ +restart-state-max-bytes+))
    ;; nor can it be opened: a reader that opens before the size check fails
    ;; on the open, not on the bound (unless the suite runs as root)
    (sb-posix:chmod path 0)
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (multiple-value-bind (saved lines) (read-result path set-aside)
        (is (null saved))
        (is (= 1 (length lines)) "reported ~S" lines)
        (is (every (lambda (line) (mentions-p line path "size bound")) lines) "~S" lines)
        (is (= 1 (funcall calls)))))))

;;; read-restart-state: files read and refused, and the set-aside

(defun check-foreign-file-is-replaced (header &rest fragments)
  "Check that a file with HEADER, valid for another format or session, and a
malformed body is answered as fresh with one line naming PATH and FRAGMENTS, is
not marked, and is replaced by the first save with no .bad."
  (with-state-path (path)
    (put-text path (restart-file-text '(:contexts "no" :windows 7) header))
    (with-saver (saver path)
      (multiple-value-bind (set-aside calls)
          (counting-set-aside (lambda () (saver-set-aside saver)))
        (multiple-value-bind (saved lines) (read-result path set-aside)
          (is (null saved))
          (is (= 1 (length lines)) "reported ~S" lines)
          (is (every (lambda (line)
                       (and (mentions-p line path)
                            (apply #'mentions-p
                                   (let ((start (search path line)))
                                     (concatenate 'string (subseq line 0 start)
                                                  (subseq line (+ start (length path)))))
                                   fragments)))
                     lines)
              "the line lacks ~S: ~S" fragments lines)
          (is (= 0 (funcall calls)) "the file was marked")))
      (let ((fresh (windows-snapshot 2)))
        (publish-and-await saver path fresh)
        (is (equal (list (file-namestring path)) (directory-entry-names path))
            "the first save left something beside the file")))))

(test a-file-of-another-format-is-refused-with-both-numbers-and-replaced
  (check-foreign-file-is-replaced (header-for :format 99)
                                  "99" (princ-to-string +restart-state-format+)))

(test a-file-of-another-session-is-refused-and-replaced
  (check-foreign-file-is-replaced (header-for :session '(1 2 3 4)) "session"))

(test the-format-is-checked-before-the-session
  (check-foreign-file-is-replaced (header-for :format 99 :session '(1 2 3 4))
                                  "99" (princ-to-string +restart-state-format+)))

(test a-format-2-file-is-reported-and-starts-fresh
  ;; the header is checked first, so the reported line names both numbers; the
  ;; malformed body the helper writes is never decoded (DEC-262)
  (check-foreign-file-is-replaced (header-for :format 2)
                                  "2" (princ-to-string +restart-state-format+)))

(test a-format-7-file-is-reported-and-starts-fresh
  ;; the header is checked first, so the reported line names both numbers; the
  ;; malformed body the helper writes is never decoded (DEC-262)
  (check-foreign-file-is-replaced (header-for :format 7)
                                  "7" (princ-to-string +restart-state-format+)))

(test an-older-readable-file-is-read
  ;; a context there has no :style, and follows the global style; nor
  ;; :attributes, which it reads as none
  (dolist (format '(8 9))
    (with-state-path (path)
      (flet ((body (context)
               (body-literal
                :contexts (list context)
                :windows (list (window-literal)
                               (window-literal :identifier "f" :id "wf"
                                               :box '(1/4 1/4 1/2 1/2))))))
        (let ((context (context-literal :floating (list (floating-literal "f")))))
          (put-text path (restart-file-text
                          (body (alexandria:remove-from-plist context :style :attributes))
                          (header-for :format format)))
          (multiple-value-bind (saved lines) (read-result path (constantly nil))
            (is (equal (body context) (and saved (saved-state-form saved)))
                "format ~D" format)
            (is (null lines) "format ~D: ~S" format lines)))))))

(test an-unreadable-file-is-set-aside-at-the-first-save
  (with-state-path (path)
    (put-text path (format nil "~A~%(:contexts (" (printed (header-for))))
    (let ((old (file-octets path))
          (bad (bad-path-of path)))
      (with-saver (saver path)
        (multiple-value-bind (set-aside calls)
            (counting-set-aside (lambda () (saver-set-aside saver)))
          (multiple-value-bind (saved lines) (read-result path set-aside)
            (is (null saved))
            (is (= 1 (funcall calls)))
            (is (= 1 (length lines)) "reported ~S" lines)
            (is (every (lambda (line) (mentions-p line bad)) lines) "~S" lines))
          (let ((fresh (windows-snapshot 2)))
            (publish-and-await saver path fresh)
            (is (equalp old (octets-or-nil bad)) ".bad does not hold the old bytes")))))))

(test an-unreadable-file-stays-under-its-own-name-and-is-reported-again-before-a-save
  (with-state-path (path)
    (put-text path "(:orrery-restart-state :format")
    (multiple-value-bind (set-aside calls) (counting-set-aside)
      (dotimes (attempt 2)
        (multiple-value-bind (saved lines) (read-result path set-aside)
          (is (null saved))
          (is (= 1 (length lines)) "read ~D reported ~S" attempt lines)))
      (is (= 2 (funcall calls)) "each read marks the file")
      (is (equal (list (file-namestring path)) (directory-entry-names path))))))

(test one-bad-file-is-kept-a-second-set-aside-replaces-it
  (with-state-path (path)
    (let ((bad (bad-path-of path)))
      (with-saver (saver path)
        (multiple-value-bind (set-aside calls)
            (counting-set-aside (lambda () (saver-set-aside saver)))
          (declare (ignore calls))
          (flet ((set-aside-garbage (text snapshot)
                   (put-text path text)
                   (let ((bytes (file-octets path)))
                     (multiple-value-bind (saved lines) (read-result path set-aside)
                       (is (null saved))
                       (is (= 1 (length lines)) "reported ~S" lines)
                       (is (every (lambda (line) (mentions-p line bad)) lines) "~S" lines))
                     (publish-and-await saver path snapshot)
                     (is (equalp bytes (octets-or-nil bad))
                         ".bad does not hold the bytes just set aside")
                     bytes)))
            (let ((first (set-aside-garbage "first (garbage" (windows-snapshot 2)))
                  (second (set-aside-garbage "second )garbage" (windows-snapshot 3))))
              (is (equalp second (octets-or-nil bad)))
              (is (not (equalp first (octets-or-nil bad))) "the first .bad was kept"))))))))

;;; read-restart-state: stack exhaustion (RV-074 F-1)

(defun deeply-nested-file-text (depth)
  "A file with a valid header for *SAVED-SESSION*, then a body of DEPTH open
parentheses: nested deeper than the control stack allows the reader's recursion,
and still inside the size bound."
  (with-output-to-string (stream)
    (format stream "~A~%" (printed (header-for)))
    (write-string (make-string depth :initial-element #\() stream)))

(test a-file-that-exhausts-the-stack-is-unreadable-set-aside-and-never-escapes
  ;; rejects: a reader whose handler-case catches only ERROR. A
  ;; storage-condition is a serious-condition and not an error: READ-RESULT
  ;; catches whatever escapes, and fails.
  (with-state-path (path)
    (put-text path (deeply-nested-file-text 1000000))
    (is (restart-state-fits-p (file-size path)) "the file is over the size bound")
    (let ((old (file-octets path))
          (bad (bad-path-of path)))
      (with-saver (saver path)
        (multiple-value-bind (set-aside calls)
            (counting-set-aside (lambda () (saver-set-aside saver)))
          (dotimes (attempt 2)
            (multiple-value-bind (saved lines) (read-result path set-aside)
              (is (null saved) "read ~D returned a state" attempt)
              (is (= 1 (length lines)) "read ~D reported ~S" attempt lines)
              (is (every (lambda (line) (mentions-p line path bad)) lines) "~S" lines)))
          (is (= 2 (funcall calls)))
          (is (equalp old (file-octets path)) "the file moved before the first save")
          (let ((fresh (windows-snapshot 3)))
            (publish-and-await saver path fresh)
            (is (equalp old (octets-or-nil bad)) ".bad does not hold the old bytes")
            (multiple-value-bind (saved lines) (read-result path set-aside)
              (is (equal (snapshot-state-form fresh) (and saved (saved-state-form saved)))
                  "the second read did not find the new file")
              (is (null lines) "reported ~S" lines)
              (is (= 2 (funcall calls))))))))))

;;; A restore that fails sets the file aside (RV-076 F-3)

(test a-failed-restore-sets-the-file-aside-and-the-first-save-replaces-it
  (with-state-path (path)
    (with-saver (saver path)
      (publish-and-await saver path (windows-snapshot 2))
      (let* ((old (file-octets path))
             (old-form (file-state-form path))
             (wm (make-test-wm :minter (alphabet-minter) :pending-restore (saved-state-of)
                               :subscribers (list (saver-subscriber saver))
                               :on-restore-failed (lambda () (saver-set-aside saver)))))
        (let ((*error-output* (make-string-output-stream)))
          (with-manage-config
            (with-test-root ((test-keymap))
              (call-with-definitions
               (list (cons 'orrery.wm::build-restore
                           (lambda (&rest arguments)
                             (declare (ignore arguments))
                             (error "orrery test: the build failed"))))
               (lambda () (manage-sent wm))))))
        (let ((fresh (state-snapshot wm)))
          (is (not (equal old-form (snapshot-state-form fresh))) "the control proves nothing")
          (is-true (await-file-state path fresh) "the path never held the fresh state")
          (is (equalp old (octets-or-nil (bad-path-of path)))
              ".bad does not hold the old bytes"))))))

;;; What a state file keeps of the monitors and of each cell

(defun two-cell-comparison-snapshot ()
  "A snapshot of two monitors, each with every fact, and one context with a cell for
each. The second cell is the one not shown: its monitor is away."
  (snapshot-of
   :contexts '((:cells ((:tree (share-h () a))
                        (:monitor "manb" :tree (share-h () b) :floating (f)))))
   :monitors (list (list :description "Near" :connector "DP-1" :held "ctxa"
                         :pad (pad-literal) :rect (rect 0 0 100 100))
                   (list :id "manb" :description "Far" :connector "DP-2" :host "mana"
                         :connected-p nil))))

(defun far-changes (base)
  "Each change to BASE that alters one saved fact of a monitor, their order, or what the
cell of the second monitor holds, as (description snapshot)."
  (let ((far (monitor-cell (first (snapshot-contexts base)) "manb")))
    (flet ((monitor (&rest overrides) (apply #'with-monitor base "mana" overrides))
           (cell (&rest overrides) (apply #'with-cell base "ctxa" "manb" overrides)))
      (list
       (list "a monitor's id" (monitor :id "manc"))
       (list "a description" (monitor :description "Other"))
       (list "a connector" (monitor :connector "DP-3"))
       (list "a hold" (monitor :held nil))
       (list "a host" (monitor :host "manb"))
       (list "no pad" (monitor :pad nil))
       (list "another pad" (monitor :pad (pad-literal :id "b8r5y3z")))
       (list "a pad's shown flag" (monitor :pad (pad-literal :shown nil)))
       (list "a pad's keyboard flag" (monitor :pad (pad-literal :keyboard nil)))
       (list "the pad of the monitor without the focus"
             (with-monitor base "manb" :pad (pad-literal)))
       (list "the monitors in another order"
             (snapshot-with base :monitors (reverse (snapshot-monitors base))))
       (list "a tree not shown" (cell :tree (copied-tree (cell-facts-tree far))))
       (list "a floating list not shown"
             (cell :floating (copy-list (cell-facts-floating far))))
       (list "guests" (cell :guests (list (orrery.model::guest 'b '("mana")))))
       (list "a displacement"
             (cell :displacement (orrery.model::displacement (cell-facts-tree far) '())))
       (list "a cell's monitor" (cell :monitor "manc"))
       (list "a cell fewer"
             (with-first-context
              base :cells (butlast (live-context-cells (first (snapshot-contexts base))))))))))

(test a-change-of-a-monitor-or-of-a-cell-not-shown-is-a-change-to-save
  (let ((base (two-cell-comparison-snapshot)))
    (is-true (same-saved-state-p base (fresh-copy base)) "fixture: a copy differs")
    (loop for (description changed) in (far-changes base)
          do (is-false (same-saved-state-p base changed) "~A: the same" description)
             (is-false (same-saved-state-p changed base)
                       "~A: the same the other way" description))))

(test a-monitors-rect-and-connection-are-published-and-not-saved
  (let ((base (two-cell-comparison-snapshot)))
    (loop for (description changed)
            in (list (list "a rect" (with-monitor base "mana" :rect (rect 0 0 200 100)))
                     (list "no rect" (with-monitor base "mana" :rect nil))
                     (list "a connection" (with-monitor base "manb" :connected-p t)))
          do (is-true (same-saved-state-p base changed) "~A: saved" description)
             (is-false (snapshot-equal base changed) "~A: not published" description))
    (is-true (snapshot-equal base (with-monitor base "mana" :rect (rect 0 0 100 100)))
             "a rect compares by its numbers")))

(test a-float-changed-on-the-display-without-the-focus-is-a-change-to-save
  (with-manage-config
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore seat near a b))
      (let ((window (identified-window "f" :identifier "river-f")))
        (register-windows wm window)
        (add-floats far (floats-in-box window))
        (let ((before (state-snapshot wm)))
          (is-true (same-saved-state-p before (state-snapshot wm))
                   "fixture: two snapshots of one state differ")
          (edit-floating far (lambda (floating)
                               (list (child-with (first floating)
                                                 :box (rect 0 0 1/2 1/2)))))
          (is-false (same-saved-state-p before (state-snapshot wm))))))))

(test a-float-changed-on-a-display-without-the-focus-is-in-the-file
  (let* (;; a monitor with a host holds no window, so this one has none
         (base (with-monitor (two-cell-comparison-snapshot) "manb" :host nil))
         (entry (first (cell-facts-floating
                        (monitor-cell (first (snapshot-contexts base)) "manb"))))
         (moved (with-cell base "ctxa" "manb"
                  :floating (list (child-with entry :box (rect 0 0 1/2 1/2))))))
    (with-state-path (path)
      (with-saver (saver path)
        (publish saver base)
        (publish saver moved base)
        (stop-saver saver)
        (let ((state (file-state path)))
          (is (equal '((0 0 1/2 1/2))
                     (and state
                          (mapcar #'third (cell-facts-floating
                                           (second (context-facts-cells
                                                    (first (saved-state-contexts state))))))))
              "the file does not hold the float where it is: ~S" (reported-lines)))))))
