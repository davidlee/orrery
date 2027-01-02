(in-package #:orrery/tests)

;;;; The application roles and terminal adapters (src/commands/applications.lisp;
;;;; SL-053 design § Application roles and launching). The programs are recording
;;;; stand-ins on a PATH of the test's own (t/fixtures/stand-ins.lisp), so none of
;;;; the machine's can run.

(def-suite* applications :in :unit)

;;; Adapters and roles (VT-1)

(defparameter *adapter-rows*
  '((orrery.commands::foot-terminal "foot"
     ("foot" "--app-id=foot") ("--working-directory=/a b") ())
    (orrery.commands::ghostty-terminal "com.mitchellh.ghostty"
     ("ghostty" "--class=com.mitchellh.ghostty") ("--working-directory=/a b") ("-e"))
    (orrery.commands::kitty-terminal "kitty"
     ("kitty" "--app-id" "kitty") ("--directory" "/a b") ()))
  "(ADAPTER APP-ID HEAD DIRECTORY-WORDS BEFORE-COMMAND)")

(test the-terminal-adapters-give-their-argv-and-app-id
  (loop for (adapter app-id head directory-words before) in *adapter-rows*
        do (dolist (directory '(nil "/a b"))
             (dolist (command '(nil ("cmd" "-x y")))
               (multiple-value-bind (argv id)
                   (funcall adapter :directory directory :command command)
                 (is (equal (append head (and directory directory-words)
                                    (and command (append before command)))
                            argv)
                     "~S ~S ~S" adapter directory command)
                 (is (equal app-id id)))))))

(test a-role-is-a-program-an-argv-or-a-function
  (flet ((argv (value)
           (let ((orrery.commands::*file-manager* value))
             (orrery.commands::role-argv 'orrery.commands::*file-manager* '("/d d")
                                         :directory "/d d"))))
    (is (equal '("fm" "/d d") (argv "fm")))
    (is (equal '("fm" "-n" "/d d") (argv '("fm" "-n"))))
    (is (equal '("own" "/d d")
               (argv (lambda (&key directory) (list "own" directory)))))))

(defun terminal-giving (argv &optional (app-id "app"))
  "An adapter that answers ARGV and APP-ID whatever it is given."
  (lambda (&key directory command)
    (declare (ignore directory command))
    (values argv app-id)))

(defun bad-roles ()
  "Rows (FRAGMENT SETTING VALUE THUNK): what is refused when SETTING holds VALUE
and THUNK launches by it."
  (flet ((files () (orrery.commands::launch-file-manager "/"))
         (terminal () (orrery.commands::open-terminal)))
    (append
     (loop for value in (list 5 nil '("fm" . "x") (alexandria:circular-list "fm") 'orrery-no-such-function
                              (constantly "fm x") (constantly 5) (constantly nil))
           collect (list "*file-manager*" 'orrery.commands::*file-manager* value #'files))
     (loop for value in (list "foot" (terminal-giving "foot x") (terminal-giving nil)
                              (terminal-giving '("foot") nil)
                              (terminal-giving '("foot") "")
                              (terminal-giving '("foot") 5))
           collect (list "*terminal*" 'orrery.commands::*terminal* value #'terminal)))))

(test a-malformed-role-or-adapter-return-launches-nothing
  (with-stand-ins (root)
    (loop for (fragment setting value thunk) in (bad-roles)
          for row from 0
          do (setf orrery.commands::*terminal* 'orrery.commands::foot-terminal
                   (symbol-value setting) value)
             (let ((sent (launches thunk)))
               (is (and (equal :error (first (first sent)))
                        (null (rest sent))
                        (search fragment (second (first sent))))
                   "row ~D sent ~S" row sent)))))

(test open-terminal-takes-its-command-as-an-argv-it-can-run
  (with-stand-ins (root)
    (setf orrery.commands::*terminal* 'orrery.commands::foot-terminal)
    (let ((directory (unslashed root)))
      (is (equal `((,(uiop:strcat directory "/") "foot" "--app-id=foot"
                    ,(uiop:strcat "--working-directory=" directory) "vi" "a b"))
                 (launches (lambda ()
                             (orrery.commands::open-terminal :directory directory
                                                             :command #("vi" "a b")))))))
    (loop for (command fragment) in '(("vi x" "command") (("orrery-none") "was not found"))
          do (let ((sent (launches (lambda ()
                                     (orrery.commands::open-terminal :command command)))))
               (is (search fragment (second (first sent))) "~S sent ~S" command sent)
               (is (= 1 (length sent)))))
    ;; the terminal may have another PATH than orrery, which checked the command
    (let ((given nil))
      (setf orrery.commands::*terminal* (lambda (&key directory command)
                                          (declare (ignore directory))
                                          (setf given command)
                                          (values '("foot") "foot")))
      (launches (lambda () (orrery.commands::open-terminal :command '("vi" "a b"))))
      (is (equal (list (program-on-path "vi") "a b") given)))))

;;; EDITOR (VT-2)

(defparameter *splitter-rows*
  `(("" ())
    ("  
 " ())
    ("vi" ("vi"))
    (" emacsclient  -nc " ("emacsclient" "-nc"))
    ("a 'b \"c\\' d" ("a" "b \"c\\" "d"))
    ("\"\\$\\`\\\"\\\\\\
\\n '\"" (,(format nil "$`\"\\~%\\n '")))
    ("a\\ b \\'c\\| \\\\" ("a b" "'c|" "\\"))
    ("$HOME ~ * ` #x" ("$HOME" "~" "*" "`" "#x"))
    ("a\"b c\"d '' \"\"" ("ab cd" "" ""))
    ("'|&;<>()' \"|\"" ("|&;<>()" "|")))
  "(TEXT WORDS)")

(test editor-is-split-into-words-with-no-expansion
  (loop for (text words) in *splitter-rows*
        do (is (equal words (orrery.commands::split-words text)) "~S" text)))

(test editor-that-would-need-a-shell-is-refused
  (loop for text in '("'a" "\"a" "\"a\\" "a\\" "a|b" "a &" "a;" "<a" "a>b" "(a" "a)")
        do (is (search "EDITOR"
                       (handler-case (progn (orrery.commands::split-words text) "")
                         (error (condition) (princ-to-string condition))))
               "~S" text)))

(test the-stock-editor-runs-editor-or-vi-in-the-terminal
  (with-stand-ins (root)
    (setf orrery.commands::*terminal* 'orrery.commands::kitty-terminal)
    (flet ((argv (editor &rest keys)
             (with-environment-variable ("EDITOR" editor)
               (by-name (apply #'orrery.commands::terminal-editor keys)))))
      (let ((head '("kitty" "--app-id" "kitty")))
        (loop for (editor words) in '((nil ("vi")) (" " ("vi")) ("ed -x 'a b'" ("ed" "-x" "a b")))
              do (is (equal (append head words) (argv editor)) "~S" editor))
        (is (equal (append head (list "--directory" (unslashed root) "vi" "/d/a b;$x*'\""))
                   (argv nil :directory (unslashed root) :file "/d/a b;$x*'\""))
            "a file is one word"))
      (signals error (argv "orrery-none"))
      (signals error (argv "vi |")))))

;;; The commands (VT-3)

(defun hold-project (wm id)
  "Make ID the project of WM's current context, or with NIL give it none."
  (run-command wm #'set-context-attributes (current-context wm)
               (orrery.commands::project-patch id)))

(defun terminal-named (name)
  "An adapter that runs the stand-in NAME on the directory and command."
  (lambda (&key directory command)
    (values (list* name (or directory "-") command) name)))

(test a-role-changes-every-command-that-uses-it
  (with-project-site
    (with-stand-ins (root)
      (with-environment-variable ("EDITOR" nil)
        (let ((file (uiop:strcat (unslashed root) "/projects.lisp"))
              (directory (unslashed root)))
          (setf *project-registry-file* file
                orrery.commands::*terminal* (terminal-named "term")
                orrery.commands::*editor* 'orrery.commands::terminal-editor
                orrery.commands::*file-manager* "fm")
          (let ((here (unslashed (uiop:getcwd)))
                (home (uiop:strcat directory "/home")))
            (flet ((ran (command) (by-name (stand-in-ran root command))))
              (is (equal `("term" ,here "-") (ran #'spawn-terminal)))
              (is (equal `("term" ,here "-" "vi") (ran #'open-project-editor)))
              (is (equal `("term" ,directory ,directory "vi" ,file)
                         (ran #'edit-projects)))
              (is (equal `("fm" ,home ,home) (ran #'open-project-files)))
              (setf orrery.commands::*editor* '("ed" "-n")
                    orrery.commands::*file-manager* "xdg-open")
              (is (equal `("ed" ,here "-n") (ran #'open-project-editor)))
              (is (equal `("ed" ,directory "-n" ,file) (ran #'edit-projects)))
              (is (equal `("xdg-open" ,home ,home) (ran #'open-project-files))))))))))

(test a-function-editor-is-given-the-directory-and-the-file
  (with-project-site
    (with-stand-ins (root)
      (let ((file (uiop:strcat (unslashed root) "/projects.lisp"))
            (given '()))
        (setf *project-registry-file* file
              orrery.commands::*editor* (lambda (&rest keys)
                                          (push keys given)
                                          '("ed")))
        (launches #'open-project-editor)
        (launches #'edit-projects)
        (is (equal `((:directory nil :file nil)
                     (:directory ,(unslashed root) :file ,file))
                   (reverse given)))))))

(test the-commands-start-in-the-projects-directory-when-it-has-one
  "Else the terminal and editor where orrery is, and the file manager at home."
  (with-declared-projects ((format nil "(define-project \"here\" :root ~S)
(define-project \"gone\" :root \"/nonexistent-orrery\")"
                                   (uiop:native-namestring (site-path "demo/"))))
    (ensure-directories-exist (site-path "demo/"))
    (with-stand-ins (root wm)
      (setf orrery.commands::*terminal* (terminal-named "term")
            orrery.commands::*editor* "ed"
            orrery.commands::*file-manager* "fm")
      (let ((demo (unslashed (site-path "demo/")))
            (home (uiop:strcat (unslashed root) "/home")))
        (loop for (project directory)
                in `(("here" ,demo) ("gone" nil) (nil nil))
              do (hold-project wm project)
                 (let ((child (and directory (uiop:strcat directory "/")))
                       (shown (or directory home)))
                   (is (equal `((,child "term" ,(or directory "-")))
                              (launches #'spawn-terminal))
                       "~S" project)
                   (is (equal `((,child "ed")) (launches #'open-project-editor))
                       "~S" project)
                   (is (equal `((,(uiop:strcat shown "/") "fm" ,shown))
                              (launches #'open-project-files))
                       "~S" project)))))))

(test edit-projects-makes-the-declarations-directory
  (with-project-site
    (with-stand-ins (root)
      (let* ((directory (uiop:strcat (unslashed root) "/a[b]*c"))
             (file (uiop:strcat directory "/projects.lisp")))
        (setf *project-registry-file* file
              orrery.commands::*editor* "ed")
        (is (equal `((,(uiop:strcat directory "/") "ed" ,file))
                   (launches #'edit-projects)))
        (is-true (uiop:directory-exists-p
                  (orrery.projects:native-pathname directory :directory t)))))
    (is (equal '("/a b" "/") (mapcar #'orrery.commands::containing-directory
                                     '("/a b/c" "/x"))))))

(test open-terminal-claims-only-when-asked-and-then-with-the-app-id
  (with-stand-ins (root wm)
    (setf orrery.commands::*terminal* 'orrery.commands::foot-terminal)
    (flet ((held (&rest keys)
             (setf (orrery.wm::wm-window-claims wm) '())
             (launches (lambda () (apply #'orrery.commands::open-terminal keys)))
             (mapcar #'orrery.wm::window-claim-hold-app-ids
                     (orrery.wm::wm-window-claims wm))))
      (is (null (held)))
      (is (equal '(("foot")) (held :attributes '(("role" . "x")))))
      (is (equal '(("foot")) (held :lifetime 5)))
      (is (equal '(("foot")) (held :match (constantly nil))))
      (is (equal '(("mine")) (held :app-id "mine"))))))

(test a-command-names-the-program-its-setting-cannot-run
  "On screen and as a refusal; the functions it launches by signal."
  (with-project-site
    (with-stand-ins (root wm)
      (setf *project-registry-file* (uiop:strcat (unslashed root) "/projects.lisp")
            orrery.commands::*terminal* (terminal-named "orrery-none")
            orrery.commands::*editor* "orrery-none"
            orrery.commands::*file-manager* "orrery-none")
      (dolist (command '(spawn-terminal open-project-editor open-project-files
                         edit-projects))
        (let ((said (format nil "~(~A~) needs orrery-none, which was not found" command))
              (refusals '()))
          (is (null (launches (lambda ()
                                (setf refusals (command-warnings wm command))))))
          (is (equal (list (format nil "orrery: ~A." said)) refusals))
          (is (equal said (posted-message wm)))))
      (signals orrery.session::program-unusable
        (orrery.commands::open-terminal)))))
