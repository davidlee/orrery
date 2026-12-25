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

;;; What a launched program is not given (ISS-013)

(test a-spawned-client-does-not-inherit-orrerys-own-environment
  (with-launch-site (root)
    (let ((record (merge-pathnames "record" root))
          (own '("LD_LIBRARY_PATH" "ASDF" "CL_SOURCE_REGISTRY"
                 "ASDF_OUTPUT_TRANSLATIONS" "WAYLAND_PROTOCOL_DIRS")))
      (with-spawning-wm (wm)
        (let ((given (call-with-environment-variables
                      (acons "ORRERY_TEST_OTHER" "the user's"
                             (loop for name in own collect (cons name "orrery's")))
                      (lambda ()
                        (launched-record
                         record (format nil "env -0 >'~A'" (uiop:native-namestring record)))))))
          (flet ((given-p (name)
                   (find-if (lambda (word) (uiop:string-prefix-p (uiop:strcat name "=") word))
                            given)))
            (dolist (name own)
              (is (null (given-p name)) "the client was given ~A" (given-p name)))
            (is (equal "ORRERY_TEST_OTHER=the user's" (given-p "ORRERY_TEST_OTHER")))
            (is (equal "WAYLAND_DISPLAY=wayland-9" (given-p "WAYLAND_DISPLAY")))))))))
