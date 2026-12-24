(in-package #:orrery/tests)

;;;; Loads of the project registry in a launched session. Only a real one shows that
;;;; MAIN asks for the load once the init file has loaded, that neither the restore
;;;; nor the end of the process waits on a declaration file, and where the default
;;;; settings lead. What a load can end in, case by case, is t/project-host.lisp's.

(def-suite* projects-headless :in :integration)

(defun declare-in-session (text)
  "Make TEXT the declaration file of the launched session."
  (write-text (session-declarations-file) text))

(defun session-exports ()
  "The texts of the session's exports, JSON then TOML, NIL for one that is not there."
  (mapcar (lambda (type) (file-text (session-export-file type))) '("json" "toml")))

(defun session-registry (socket)
  "The item of project-registry-status over SOCKET."
  (first (session-items socket "project-registry-status")))

(defun await-registry (socket state)
  "Wait until the newest load of the session at SOCKET is in STATE; the status item."
  (is-eventually (equal state (gethash "state" (session-registry socket)))
                 "the projects never were ~A" state)
  (session-registry socket))

(defun reload-session (socket state text)
  "Have the session at SOCKET load the declarations TEXT, or find no file for NIL,
and wait until that has ended in STATE; the status item."
  (if text
      (declare-in-session text)
      (delete-file (session-declarations-file)))
  (is (succeeded-p (session-call socket "reload-project-registry")))
  (await-registry socket state))

(defun is-usable-session (socket)
  "Check that the session at SOCKET has loaded its init file, released the restore
hold, before which it publishes no snapshot, and carries out a command."
  (is-eventually (integerp (gethash "config_loaded"
                                    (first (session-items socket "run"))))
                 "the init file never finished")
  (with-socket-client (stream socket)
    (ask-for-events stream '())
    (is (equal "snapshot" (event-name (next-event stream :timeout 10)))
        "the restore hold was not released"))
  (is (succeeded-p (session-call socket "rename-context" "usable")))
  (is-true (session-context socket "usable")))

(test malformed-declarations-spoil-nothing-else
  "At startup, and again once projects are published: a malformed file and a missing
one then leave the exports byte for byte, and an empty one empties them."
  (with-fixture-session ("records-pid" marker socket pid display-name status-file
                         :prepare (lambda () (declare-in-session "(define-project")))
    (is (equal 0 (gethash "generation" (await-registry socket "failed"))))
    (is-usable-session socket)
    (is (equal '(nil nil) (session-exports)))
    (reload-session socket "ready" (declaring "kept"))
    (let ((exports (session-exports)))
      (is (every (lambda (text) (search "\"kept\"" text)) exports))
      (dolist (text '("(define-project \"kept\" :root 3)" nil))
        (is (equal '(1 1) (let ((item (reload-session socket "failed" text)))
                            (list (gethash "generation" item) (gethash "active" item)))))
        (is (equal exports (session-exports)))))
    (is (equal 0 (gethash "active" (reload-session socket "ready" ""))))
    (is (notany (lambda (text) (search "kept" text)) (session-exports)))
    (is (null (session-items socket "skipped-errors")))
    ;; startup, then the five reloads
    (is-eventually (= 5 (length (session-noctalia-calls))))))

(test a-session-without-declarations-keeps-the-last-exports
  (let ((exports '("a populated projects.json" "a populated projects.toml")))
    (with-fixture-session ("records-pid" marker socket pid display-name status-file
                           :prepare (lambda ()
                                      (mapc (lambda (type text)
                                              (write-text (session-export-file type) text))
                                            '("json" "toml") exports)))
      (let ((item (await-registry socket "no-file")))
        (is (equal (uiop:native-namestring (session-declarations-file))
                   (gethash "path" item)))
        (is (search (gethash "path" item) (gethash "message" item))))
      (is-usable-session socket)
      (is (equal exports (session-exports))))))

(test an-export-that-cannot-be-written-leaves-a-usable-session
  (with-fixture-session ("records-pid" marker socket pid display-name status-file
                         :prepare (lambda ()
                                    (declare-in-session (declaring "unexported"))
                                    ;; a file where their directory should be
                                    (write-text (session-path "cache/orrery") "")))
    (let ((item (await-registry socket "failed")))
      (is (equal '(0 0) (list (gethash "generation" item) (gethash "active" item))))
      (is (search (gethash "message" item)
                  (uiop:read-file-string (session-path "river.log")))
          "the session's log does not say so"))
    (is-usable-session socket)
    (delete-file (session-path "cache/orrery"))
    (reload-session socket "ready" (declaring "exported"))
    (is (search "\"exported\"" (first (session-exports))))))

(test declarations-that-never-return-hold-nothing-up
  "Neither the start, a corrected file, nor the end of the process, which exits as it
does without them."
  (with-fixture-session ("records-pid" marker socket pid display-name status-file
                         :prepare (lambda ()
                                    (declare-in-session "(loop (sleep 1))")))
    (await-registry socket "loading")
    (is-usable-session socket)
    (is (equal 1 (gethash "generation"
                          (reload-session socket "ready" (declaring "corrected")))))
    (ignore-errors (session-call socket "quit"))
    (is (eql 0 (session-exit-code status-file)))))

(test a-quit-waits-for-the-projects-to-be-published
  "The first load reads the file that the init file set, and is held as it commits.
MAIN's cleanup removes the socket, then waits for the commit: let go only after
that, it still publishes."
  (with-fixture-session ("holds-commit" marker socket pid display-name status-file
                         :prepare (lambda ()
                                    (write-text (session-path "orrery-pid.projects")
                                                (declaring "admitted"))))
    (is-true (await-marker-file marker ".committing") "no load came to its commit")
    (is-usable-session socket)
    (is (equal "refused" (err-of (session-call socket "reload-project-registry"))))
    (ignore-errors (session-call socket "quit"))
    (is-eventually (not (path-identity socket)))
    (is (equal '(nil nil) (session-exports)))
    (touch-marker-file marker ".release")
    (is (eql 0 (session-exit-code status-file)))
    (is (every (lambda (text) (search "\"admitted\"" text)) (session-exports)))))
