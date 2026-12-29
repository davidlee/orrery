(in-package #:orrery/tests)

;;;; SPAWN's literal argv and child directory (SL-053 design § Launch primitive
;;;; and errors): what it refuses before a launch or a claim, on a recorded
;;;; launcher, and what a launched stand-in is given.

(def-suite* spawn-launch :in :unit)

;;; A directory of things to launch, and to refuse

(defun text-below (root name)
  "NAME below the directory ROOT, as native text: pattern characters and all."
  (uiop:strcat (uiop:native-namestring root) name))

(defun file-below (root name)
  "The pathname of the literal NAME below the directory ROOT."
  (orrery.projects:native-pathname (text-below root name)))

(defun call-with-launch-site (function)
  "Call FUNCTION with a fresh directory holding plain, a file that cannot be run;
program, one that can;
folder/, a directory; locked/, one that cannot be entered; and a[b]*c/."
  (let* ((root (fresh-temporary-directory "orrery-spawn"))
         (locked (text-below root "locked/")))
    (write-text (file-below root "plain") "")
    (write-script (file-below root "program") "exit 0")
    (dolist (name '("folder/" "locked/" "a[b]*c/"))
      (ensure-directories-exist (file-below root name)))
    (sb-posix:chmod locked 0)
    (unwind-protect (funcall function root)
      (sb-posix:chmod locked #o700)
      (uiop:delete-directory-tree root :validate t :if-does-not-exist :ignore))))

(defmacro with-launch-site ((root) &body body)
  "Run BODY with ROOT bound as CALL-WITH-LAUNCH-SITE gives it."
  `(call-with-launch-site (lambda (,root) ,@body)))

;;; Refusals

(defun bad-launches (root)
  "Rows (FRAGMENTS COMMAND DIRECTORY): what SPAWN refuses, with the PATH being the
launch site ROOT, and what its error says."
  (let ((nul (string (code-char 0))))
    (append
     (loop for command in (list '() (vector) '("cmd" . "x") (circular "cmd")
                                '("cmd" 5) (list "cmd" nul) (list nul)
                                (list (uiop:strcat "plain" nul)))
           collect (list '("command must be" "strings without NUL.") command nil))
     (loop for directory in (list "relative" "" "." 42 (file-below root "folder/")
                                  (text-below root "missing") (text-below root "plain")
                                  (text-below root "program") (text-below root "locked")
                                  (uiop:strcat (text-below root "folder") nul))
           collect (list '("directory") "cmd" directory)
           collect (list '("directory") '("sh") directory))
     (loop for (name problem)
             in `(("orrery-no-such-program" "was not found")
                  ("" "is not executable")
                  (,(text-below root "missing") "was not found")
                  ("./missing" "was not found")
                  (,(text-below root "plain") "is not executable")
                  (,(text-below root "folder") "is not executable")
                  ("plain" "is not executable")
                  ("folder" "is not executable"))
           collect (list (list (format nil "program ~S" name) problem)
                         (list name) nil)))))

(test spawn-refuses-what-it-cannot-launch-before-a-launch-or-a-claim
  (with-launch-site (root)
    (with-environment-variable ("PATH" (unslashed root))
      (loop for (fragments command directory) in (bad-launches root)
            for row from 0
            do (dolist (claim '(() (:lifetime 10)))
                 (with-spawning-wm (wm)
                   (let ((requests (spawn-sent
                                    (lambda ()
                                      (apply #'spawn command :directory directory claim)))))
                     (is (record-names-p :error requests
                                         (cons "orrery: spawn's " fragments))
                         "row ~D ~S recorded ~:W" row claim (calls-named :error requests))
                     (is (equal '(:error) (kinds requests))
                         "row ~D ~S had effects: ~S" row claim (kinds requests))
                     (is (null (orrery.wm::wm-window-claims wm))
                         "row ~D ~S left a claim" row claim))))))))

(test spawn-with-only-a-directory-makes-no-claim
  (with-launch-site (root)
    (with-spawning-wm (wm)
      ;; no WM thread is this one: a call into it would not return at once
      (setf (wm-thread wm) nil)
      (let ((requests (spawn-sent
                       (lambda () (spawn "cmd" :directory (text-below root "folder"))))))
        (is (equal (list (list :launch (spawned-argv)
                               :directory (file-below root "folder/")))
                   requests)
            "sent ~S" requests)
        (is (null (orrery.wm::wm-window-claims wm)))))))

(test spawn-takes-a-nil-directory-as-none
  (with-spawning-wm (wm)
    (is (equal (list (list :launch (spawned-argv)))
               (spawn-sent (lambda () (spawn "cmd" :directory nil)))))))

;;; What a launched program is given

(defun launched-record (record command &rest keys)
  "SPAWN COMMAND with KEYS, wait for the process to end, and answer what the
stand-in left in RECORD."
  (uiop:delete-file-if-exists record)
  (is (eql 0 (uiop:wait-process (apply #'spawn command keys))) "~S failed" command)
  (recorded-words record))

(defparameter *awkward-words*
  (list "a b" "$HOME" "*" "'\"\\" (format nil "two~%lines") "" "-n" "x=y")
  "Arguments a shell, env or nice would change.")

(test spawn-gives-a-program-its-argv-its-directory-and-the-session
  (with-launch-site (root)
    (let* ((directory (text-below root "a[b]*c"))
           (record (merge-pathnames "record" root)))
      (dolist (name '("run" "a=b" "bin/on-path"))
        (write-recorder (file-below root (uiop:strcat "a[b]*c/" name)) record))
      ;; two relative entries, taken from the child's directory
      (with-environment-variable ("PATH" (format nil "bin:.:~A" (uiop:getenv "PATH")))
        (with-environment-variable ("XDG_ACTIVATION_TOKEN" nil)
          (with-spawning-wm (wm)
            (let ((here (uiop:getcwd))
                  (given (list* directory "wayland-9" "" *awkward-words*)))
              (dolist (program (list "./run" (uiop:strcat directory "/run")
                                     "on-path" "./a=b" "a=b"))
                (is (equal given
                           (launched-record record (cons program *awkward-words*)
                                            :directory directory))
                    "~A" program))
              (is (equal given
                         (launched-record record (coerce (cons "./run" *awkward-words*) 'vector)
                                          :directory (uiop:strcat directory "/"))))
              (is (equal (list directory "wayland-9" "" "one two")
                         (launched-record record "./run 'one two'" :directory directory)))
              (is (equal here (uiop:getcwd)) "the WM's directory changed")
              ;; with no :directory, the program is looked for from the WM's own
              (uiop:with-current-directory ((file-below root "a[b]*c/"))
                (is (equal (list directory "wayland-9" "")
                           (launched-record record '("./run"))))))))))))

(test a-claimed-argv-spawn-is-given-its-token-in-its-directory
  (with-launch-site (root)
    (let ((directory (text-below root "a[b]*c"))
          (record (merge-pathnames "record" root))
          (words nil))
      (write-recorder (file-below root "a[b]*c/run") record)
      (with-spawning-wm (wm)
        (let ((token (sent-token
                      (requests-sent
                       *activation-requests*
                       (lambda ()
                         (setf words (launched-record record '("./run" "a b")
                                                      :directory directory
                                                      :lifetime 10)))))))
          (is (stringp token))
          (is (equal (list directory "wayland-9" token "a b") words)))))))

;;; What a launched program is not given (ISS-013), and what it is given back

(defun saved-pair (name value)
  "The variables, as CALL-WITH-ENVIRONMENT-VARIABLES takes them, with which a
launcher says that NAME was VALUE before it changed it, or absent for NIL."
  (list (cons (uiop:strcat "ORRERY_HAD_" name) (if value "1" ""))
        (cons (uiop:strcat "ORRERY_OLD_" name) value)))

(test a-saved-pair-becomes-what-env-is-told
  (loop for (environment withheld settings)
          in `((() () ())
               (("A=1" "B=") () ())
               (("ORRERY_HAD_X=1" "ORRERY_OLD_X=/a:/b" "X=new")
                ("ORRERY_HAD_X" "ORRERY_OLD_X") ("X=/a:/b"))
               (("ORRERY_HAD_X=1" "ORRERY_OLD_X=")
                ("ORRERY_HAD_X" "ORRERY_OLD_X") ("X="))
               (("ORRERY_HAD_X=0" "X=new") ("ORRERY_HAD_X" "X") ())
               (("ORRERY_HAD_X=" "ORRERY_OLD_X=stale")
                ("ORRERY_HAD_X" "ORRERY_OLD_X" "X") ())
               (("ORRERY_OLD_X=a=b" ,(format nil "ORRERY_OLD_Y=two~%lines")
                 "ORRERY_HAD_Y=1" "ORRERY_HAD_X=1")
                ("ORRERY_OLD_X" "ORRERY_OLD_Y" "ORRERY_HAD_Y" "ORRERY_HAD_X")
                (,(format nil "Y=two~%lines") "X=a=b"))
               (("ORRERY_HAD_X=1") ("ORRERY_HAD_X") ("X="))
               (("ORRERY_OLD_X=1" "X=new") ("ORRERY_OLD_X") ()))
        do (let ((words (orrery.session::client-environment-words environment)))
             (multiple-value-bind (names set command) (read-env-words words)
               (is (null command) "~S gave env a program: ~S" environment words)
               (is (null (set-exclusive-or withheld names :test #'string=))
                   "~S withheld ~S" environment names)
               (is (null (set-exclusive-or settings set :test #'string=))
                   "~S set ~S" environment set)))))

(defun saving-shell (name)
  "The shell with which a launcher saves NAME and then changes it."
  (format nil "[ \"${ORRERY_HAD_~A+1}\" ] || ~
               export ORRERY_HAD_~:*~A=\"${~:*~A+1}\" ORRERY_OLD_~:*~A=\"${~:*~A-}\"; ~
               export ~:*~A=changed; " name))

(test the-shell-that-saves-a-variable-keeps-set-empty-and-absent-apart
  ;; run twice, as by a second launcher: what the first saved stands
  (multiple-value-bind (code output errors)
      (run-bounded
       (program-on-path "sh")
       (list "-c" (format nil "~{~A~}~:*~{~A~}exec ~A -0"
                          (mapcar #'saving-shell '("SET" "EMPTY" "ABSENT"))
                          (program-on-path "env")))
       :environment '(("SET" . "a b  *") ("EMPTY" . ""))
       :clean t)
    (is (eql 0 code) "sh exited ~A: ~A" code errors)
    (multiple-value-bind (withheld settings)
        (read-env-words (orrery.session::client-environment-words
                         (butlast (uiop:split-string
                                   output :separator (list (code-char 0))))))
      (is (null (set-exclusive-or '("SET=a b  *" "EMPTY=") settings :test #'string=))
          "set ~S" settings)
      (is (member "ABSENT" withheld :test #'string=) "withheld only ~S" withheld))))

(defun value-in (environment name)
  "The value of NAME in ENVIRONMENT, a list of \"NAME=value\", or NIL when absent."
  (let ((entry (find name environment :key #'entry-variable :test #'string=)))
    (and entry (subseq entry (1+ (length name))))))

(test a-client-gets-the-variables-the-wrapper-changed-as-they-were
  (with-launch-site (root)
    (let* ((record (merge-pathnames "record" root))
           (report (format nil "'~A' -0 >'~A'" (program-on-path "env")
                           (uiop:native-namestring record)))
           ;; the user's PATH, with no sh, env or report on it
           (users-path (text-below root "folder")))
      (dolist (name '("bin/report" "bin/re=port"))
        (write-script (ensure-directories-exist (file-below root name)) report))
      (with-spawning-wm (wm)
        (call-with-environment-variables
         (append (saved-pair "LD_LIBRARY_PATH" "/a:/b")
                 (saved-pair "ORRERY_TEST_EMPTY" "")
                 (saved-pair "ORRERY_TEST_ABSENT" nil)
                 (saved-pair "PATH" users-path)
                 (list (cons "LD_LIBRARY_PATH" "/the/wrapper's")
                       (cons "ORRERY_TEST_EMPTY" "the wrapper's")
                       (cons "ORRERY_TEST_ABSENT" "the wrapper's")
                       (cons "PATH" (format nil "~A:~A" (text-below root "bin")
                                            (uiop:getenv "PATH")))))
         (lambda ()
           ;; a bare program, a shell command and one env would read as a setting
           (dolist (command (list '("report") report '("re=port")))
             (let ((given (launched-record record command)))
               (is (equal "/a:/b" (value-in given "LD_LIBRARY_PATH")) "~S" command)
               (is (equal "" (value-in given "ORRERY_TEST_EMPTY")) "~S" command)
               (is (null (value-in given "ORRERY_TEST_ABSENT")) "~S" command)
               (is (equal users-path (value-in given "PATH")) "~S" command)
               (is (notany (lambda (entry) (private-variable-p (entry-variable entry))) given)
                   "~S was given a saved pair" command)))))))))

(defun session-script-environment (root)
  "The environment scripts/session leaves for its sbcl, run in an empty one with a
stand-in sbcl below ROOT, on a PATH where no other is."
  (let ((record (merge-pathnames "sbcl-environment" root))
        (bin (ensure-directories-exist (file-below root "script-bin/"))))
    (write-script (merge-pathnames "sbcl" bin)
                  (format nil "exec env -0 >'~A'" (uiop:native-namestring record)))
    (dolist (name '("env" "dirname"))
      (sb-posix:symlink (program-on-path name)
                        (uiop:native-namestring (merge-pathnames name bin))))
    (multiple-value-bind (code output errors)
        (run-bounded (uiop:native-namestring
                      (asdf:system-relative-pathname "orrery" "scripts/session"))
                     '()
                     :environment (list (cons "PATH" (unslashed bin)))
                     :clean t)
      (declare (ignore output))
      (is (eql 0 code) "scripts/session exited ~A: ~A" code errors))
    (recorded-words record)))

(test a-spawned-client-does-not-inherit-orrerys-own-environment
  (with-launch-site (root)
    (let* ((record (merge-pathnames "record" root))
           (own '("LD_LIBRARY_PATH" "ASDF" "CL_SOURCE_REGISTRY"
                  "ASDF_OUTPUT_TRANSLATIONS" "WAYLAND_PROTOCOL_DIRS"))
           (statements
             (loop for entry in (session-script-environment root)
                   for name = (entry-variable entry)
                   when (private-variable-p name)
                     collect (cons name (subseq entry (1+ (length name)))))))
      (with-spawning-wm (wm)
        (flet ((given (statements)
                 (call-with-environment-variables
                  (append statements
                          (acons "ORRERY_TEST_OTHER" "the user's"
                                 (loop for name in own collect (cons name "set"))))
                  (lambda ()
                    (launched-record
                     record (format nil "env -0 >'~A'" (uiop:native-namestring record)))))))
          (let ((from-the-script (given statements))
                (with-no-statement (given '())))
            (dolist (name own)
              (is (null (value-in from-the-script name))
                  "under scripts/session the client was given ~A" name)
              ;; a user's own, when no launcher says it added it
              (is (equal "set" (value-in with-no-statement name)) "~A" name))
            (is (equal "the user's" (value-in from-the-script "ORRERY_TEST_OTHER")))
            (is (equal "wayland-9" (value-in from-the-script "WAYLAND_DISPLAY")))))))))
