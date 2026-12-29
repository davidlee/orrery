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

(test (malformed-declarations-spoil-nothing-else :suite :external)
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

(test (a-session-without-declarations-keeps-the-last-exports :suite :external)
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

(test (an-export-that-cannot-be-written-leaves-a-usable-session :suite :external)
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

(test (declarations-that-never-return-hold-nothing-up :suite :external)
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

(test (a-quit-waits-for-the-projects-to-be-published :suite :external)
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

;;; Contexts and projects (SL-053 PHASE-05, VT-4)

(defun client-command (socket &rest arguments)
  "Run bin/orrery on ARGUMENTS against the session at SOCKET, and check that it
succeeds."
  (multiple-value-bind (code output errors)
      (run-client arguments :socket socket :timeout "10")
    (declare (ignore output))
    (is (eql 0 code) "orrery ~{~A~^ ~} exited ~A: ~A" arguments code errors)))

(defun held-by (socket name)
  "The id, project and note of the context NAME over SOCKET, and whether it is
current; NIL when there is none."
  (alexandria:when-let* ((context (session-context socket name))
                        (attributes (gethash "attributes" context)))
    (list :id (gethash "id" context)
          :project (values (gethash "project" attributes))
          :note (values (gethash "note" attributes))
          :current (eq t (gethash "current" context)))))

(defun session-context-names (socket)
  (mapcar (lambda (item) (gethash "name" item))
          (session-items socket "contexts")))

(test (a-projects-contexts-outlast-a-rename-and-a-restart :suite :external)
  "Only a session shows the commands reached by a key and by the CLI, and their
associations restored by a fresh process: setup-project-context makes one
context and then reuses it, visit-project-context makes a second and returns to
it, another attribute, set with set-context-attributes, survives, a renamed
project renames no context, and both associations come through a restart."
  (with-fixture-session ("project-commands" marker socket pid display-name status-file
                         :prepare (lambda ()
                                    (declare-in-session
                                     "(define-project \"id-demo\" :name \"demo\")")))
    (await-registry socket "ready")
    (press (uiop:native-namestring
            (uiop:merge-pathnames* display-name
                                   (runtime-directory-in *session-directory*)))
           "Super+F9")
    (is-eventually (getf (held-by socket "demo") :current)
                   "the key set up no project context")
    (let ((demo (getf (held-by socket "demo") :id)))
      (client-command socket "set-context-attributes" "demo" "{\"note\":\"keep\"}")
      (client-command socket "setup-project-context" "id-demo")
      (is (equal (list :id demo :project "id-demo" :note "keep" :current t)
                 (held-by socket "demo")))
      (is (= 1 (count "demo" (session-context-names socket) :test #'equal)))
      (client-command socket "visit-project-context" "id-demo" "3")
      (let ((second (getf (held-by socket "3") :id))
            (names (session-context-names socket)))
        (is (equal "id-demo" (getf (held-by socket "3") :project)))
        (client-command socket "setup-project-context" "id-demo")
        (client-command socket "visit-project-context" "id-demo"
                        (format nil "@~A" second))
        (is-true (getf (held-by socket "3") :current))
        (reload-session socket "ready" "(define-project \"id-demo\" :name \"renamed\")")
        (is (equal names (session-context-names socket)))
        (is-true (quit-and-await-release socket pid))
        (let ((restarted (launch-managing-session-process
                          "project-commands" marker socket display-name)))
          (is-true restarted "no fresh process came to manage windows")
          (when restarted
            (unwind-protect
                 (progn
                   (is-eventually (held-by socket "3")
                                  "the restart restored no second context")
                   (is (equal (list demo "id-demo" "keep")
                              (let ((held (held-by socket "demo")))
                                (list (getf held :id) (getf held :project)
                                      (getf held :note)))))
                   (is (equal (list second "id-demo")
                              (let ((held (held-by socket "3")))
                                (list (getf held :id) (getf held :project))))))
              (uiop:terminate-process restarted)
              (uiop:wait-process restarted))))))))

;;; The terminal adapters (SL-053 PHASE-06, VT-4)

(test open-terminals-foot-has-the-app-id-its-claim-waits-for
  "Only river shows the app ID real foot's window carries, the one the claim
holds windows for, and that the claim made through open-terminal is met."
  (with-saved-values (orrery.commands::*terminal*)
    (setf orrery.commands::*terminal* 'orrery.commands::foot-terminal)
    (with-session ()
      (wait-for-seat)
      (orrery.commands::open-terminal :command '("sleep" "infinity")
                                      :attributes '(("role" . "terminal")))
      (is-eventually (equal '("foot")
                            (in-wm (mapcar #'window-app-id
                                           (windows-with-attribute "role" "terminal"))))
                     "foot's window never carried the claim's attribute"))))

;;; The file picker (SL-053 PHASE-08, VT-3)

(defun session-panel-request ()
  "The request of the panel a launched session has had noctalia open, or NIL."
  (let ((call (find "panel-open" (session-noctalia-calls) :key #'second :test #'equal)))
    (and call (com.inuoe.jzon:parse (fourth call)))))

(defun run-argv (argv &rest environment)
  "What ARGV, the words of a request, prints when it is run as the picker would,
with ENVIRONMENT, an alist as RUN-BOUNDED takes; it must succeed."
  (multiple-value-bind (code output errors)
      (run-bounded (first argv) (rest argv) :environment environment)
    (is (eql 0 code) "~{~A~^ ~} exited ~A: ~A" argv code errors)
    output))

(defun recorded-launch (file)
  "(DIRECTORY . ARGUMENTS) of the launch a recorder left in FILE, without its
display and activation token; NIL when it has left none."
  (alexandria:when-let ((words (and (probe-file file) (recorded-words file))))
    (cons (first words) (nthcdr 3 words))))

(test (the-file-picker-acts-on-the-root-it-was-opened-on :suite :external)
  "Only a session shows the request's programs, found on its PATH, run by another
process: the source lists the root, and the action, act-on-file run after a switch
to another project's context, reaches the file there. The clipboard is a
stand-in's."
  (with-fixture-session
      ("records-pid" marker socket pid display-name status-file
       :prepare (lambda ()
                  (declare-in-session
                   (format nil "(define-project \"id-demo\" :name \"demo\" :root ~S)
(define-project \"id-other\" :name \"other\" :root ~S)"
                           (uiop:native-namestring (session-path "demo/"))
                           (uiop:native-namestring (session-path "other/"))))
                  (write-text (session-path "demo/sub/a file") "")
                  (ensure-directories-exist (session-path "other/"))
                  (dolist (name '("orrery" "orrery-project-files"))
                    (link-to (asdf:system-relative-pathname
                              "orrery" (uiop:strcat "bin/" name))
                             (session-path (uiop:strcat "bin/" name))))
                  (write-recorder (session-path "bin/wl-copy") (session-path "copied"))))
    (await-registry socket "ready")
    (client-command socket "associate-project" "id-demo")
    (client-command socket "find-project-file")
    (is-eventually (session-panel-request) "no panel was opened")
    (client-command socket "setup-project-context" "id-other")
    (is-true (getf (held-by socket "other") :current))
    (let ((request (session-panel-request)))
      (when request
        (flet ((words (name &rest more)
                 (append (coerce (gethash name request) 'list) more))
               (as-picker (argv)
                 (run-argv argv
                           (cons "ORRERY_SOCKET" socket)
                           (cons "ORRERY_TIMEOUT" "10")
                           (cons "HOME" (unslashed (session-path "home/")))
                           (cons "XDG_CONFIG_HOME" (unslashed (session-path "config/")))
                           (cons "XDG_STATE_HOME" (unslashed (session-path "state/"))))))
          (let* ((root (unslashed (session-path "demo/")))
                 (rows (com.inuoe.jzon:parse (as-picker (words "source"))))
                 (file (gethash "id" (aref rows 0))))
            (is (equal (uiop:strcat root "/sub/a file") file))
            (is (search "\"copy-absolute\"" (as-picker (words "actions" file))))
            (as-picker (words "action" file "copy-absolute"))
            (is-eventually (equal (list root "--" file)
                                  (recorded-launch (session-path "copied")))
                           "wl-copy was not given the file in the root")))))))

;;; A stock session (SL-053 PHASE-09, VT-3)

(test (a-stock-session-starts-serves-contexts-and-launches-the-terminal :suite :external)
  "No declaration file, and a PATH with no noctalia and no application: the
fixture's init file leaves only env and its terminal on it."
  (with-fixture-session
      ("stock" marker socket pid display-name status-file
       :prepare (lambda ()
                  (write-recorder (session-path "orrery-pid.path/stock-terminal")
                                  (session-path "launched"))
                  (link-to (program-on-path "env")
                           (session-path "orrery-pid.path/env"))))
    (is (equal "no-file" (gethash "state" (await-registry socket "no-file"))))
    (is-usable-session socket)
    (client-command socket "spawn-terminal")
    (is-eventually (and (probe-file (session-path "launched"))
                        ;; less the directory, display and activation token
                        (equal '("noctalia=NIL")
                               (nthcdr 3 (recorded-words (session-path "launched")))))
                   "the terminal was not launched with its adapter's words, no noctalia found")
    (is (null (session-noctalia-calls)))
    (is (null (session-items socket "skipped-errors")))))

;;; A config of the facade's names (SL-053 PHASE-10, VT-2)

(test (a-config-of-the-facades-names-writes-the-project-workflow :suite :external)
  "The fixture is in a package of its own and names no layer package. Only a
session shows its readers, roles, file action and project-mode key at work
through the CLI and the socket."
  (let ((text (uiop:read-file-string
               (asdf:system-relative-pathname
                "orrery" "t/fixtures/config-homes/shared-projects/orrery/init.lisp"))))
    (is (not (or (search "::" text)
                 (search "orrery." (uiop:frob-substrings text '("orrery.projects:") ""))))
        "the fixture reaches past the facade and the project library"))
  (with-fixture-session
      ("shared-projects" marker socket pid display-name status-file
       :prepare (lambda ()
                  (declare-in-session
                   (format nil "(define-project \"id-demo\" :name \"demo\" :root ~S)"
                           (uiop:native-namestring (session-path "demo/"))))
                  (write-text (session-path "demo/a file") "")
                  (dolist (name '("editor" "terminal" "files" "notes"))
                    (write-recorder (session-path (uiop:strcat "bin/stand-in-" name))
                                    (session-path name)))))
    (await-registry socket "ready")
    (client-command socket "associate-project" "id-demo")
    (let* ((root (unslashed (session-path "demo/")))
           (file (uiop:strcat root "/a file"))
           (state (first (session-items socket "shared-projects-state"))))
      (is (equal (list "id-demo" "demo" root root)
                 (mapcar (lambda (key) (gethash key state))
                         '("id" "name" "root" "cwd")))
          "the readers answered otherwise")
      (is (find "note" (session-items socket "file-actions" file)
                :key (lambda (item) (gethash "id" item)) :test #'equal))
      (is (find-if (lambda (item)
                     (and (equal "open-project-files" (gethash "command" item))
                          (find "o" (gethash "keys" item) :test #'equal)))
                   (session-items socket "keymap" "project-mode"))
          "the project mode has no such key")
      (client-command socket "act-on-file" root file "note")
      (client-command socket "open-project-editor")
      (client-command socket "spawn-terminal")
      (client-command socket "open-project-files")
      (loop for (record . words) in `(("notes" ,file)
                                      ("editor" "--in" ,root)
                                      ("terminal" ,root)
                                      ("files" ,root))
            do (is-eventually (equal (cons root words)
                                     (recorded-launch (session-path record)))
                              "the ~A stand-in was not launched so" record)))))
