(in-package #:orrery/tests)

;;;; The application roles and terminal adapters (src/commands/applications.lisp;
;;;; SL-053 design § Application roles and launching). The programs are recording
;;;; stand-ins on a PATH of the test's own, so none of the machine's can run.

(def-suite* applications :in :unit)

(defparameter *stand-ins* '("foot" "ghostty" "kitty" "xdg-open" "vi" "ed" "fm" "term"))

(defun call-with-stand-ins (function)
  "Call FUNCTION with a fresh directory whose bin/ is the whole PATH: a recorder
for each of *STAND-INS*, leaving NAME.record in the directory, and env. HOME is
its home/."
  (let ((root (fresh-temporary-directory "orrery-applications")))
    (dolist (name *stand-ins*)
      (let ((path (merge-pathnames (uiop:strcat "bin/" name) root)))
        (ensure-directories-exist path)
        (write-recorder path (stand-in-record root name))))
    (sb-posix:symlink (program-on-path "env")
                      (uiop:native-namestring (merge-pathnames "bin/env" root)))
    (ensure-directories-exist (merge-pathnames "home/" root))
    (unwind-protect
         (with-environment-variable ("PATH" (unslashed (merge-pathnames "bin/" root)))
           (with-environment-variable ("HOME" (unslashed (merge-pathnames "home/" root)))
             (funcall function root)))
      (uiop:delete-directory-tree root :validate t :if-does-not-exist :ignore))))

(defun stand-in-record (root name)
  (merge-pathnames (uiop:strcat name ".record") root))

(defmacro with-stand-ins ((root &optional (wm (gensym "WM"))) &body body)
  "Run BODY as CALL-WITH-STAND-INS describes, with WM a spawnable *WM* and each
role setting saved."
  `(with-saved-values (orrery.commands::*terminal* orrery.commands::*editor*
                       orrery.commands::*file-manager*)
     (with-spawning-wm (,wm)
       ,wm
       (call-with-stand-ins (lambda (,root) (declare (ignorable ,root)) ,@body)))))

(defun launches (thunk)
  "What THUNK sends: for each launch (DIRECTORY . ARGV), DIRECTORY as text or
NIL and ARGV without its env words; (:ERROR TEXT) for an error that escapes."
  (loop for (kind value . keys) in (spawn-sent thunk)
        when (eq kind :launch)
          collect (let ((directory (getf keys :directory)))
                    (cons (and directory (uiop:native-namestring directory))
                          (cddr value)))
        when (eq kind :error)
          collect (list :error value)))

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
     (loop for value in (list 5 nil '("fm" . "x") (circular "fm") 'orrery-no-such-function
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
               (is (= 1 (length sent)))))))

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
               (apply #'orrery.commands::terminal-editor keys))))
      (let ((head '("kitty" "--app-id" "kitty")))
        (loop for (editor words) in '((nil ("vi")) (" " ("vi")) ("ed -x 'a b'" ("ed" "-x" "a b")))
              do (is (equal (append head words) (argv editor)) "~S" editor))
        (is (equal (append head (list "--directory" (unslashed root) "vi" "/d/a b;$x*'\""))
                   (argv nil :directory (unslashed root) :file "/d/a b;$x*'\""))
            "a file is one word"))
      (signals error (argv "orrery-none"))
      (signals error (argv "vi |")))))

;;; The commands (VT-3)

(defun stand-in-ran (root thunk)
  "Call THUNK, which answers a launched process, and wait for it to end: (NAME
DIRECTORY . ARGUMENTS) of the stand-in under ROOT that ran."
  (uiop:wait-process (funcall thunk))
  (loop for name in *stand-ins*
        for record = (stand-in-record root name)
        when (probe-file record)
          return (destructuring-bind (directory display token &rest arguments)
                     (recorded-words record)
                   (declare (ignore display token))
                   (delete-file record)
                   (list* name directory arguments))))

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
            (flet ((ran (command) (stand-in-ran root command)))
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
