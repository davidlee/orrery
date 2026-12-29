(in-package #:orrery/tests)

;;;; The file picker and its actions (src/commands/file-actions.lisp; SL-053
;;;; design § File picker, file actions and optional tools). Every program is a
;;;; recording stand-in, and the hidden toggle is read below the test's own
;;;; XDG_STATE_HOME.

(def-suite* file-actions :in :unit)

(defun action-ids (file)
  (mapcar (lambda (item) (getf item :id)) (orrery.commands::file-actions file)))

(defparameter *default-action-ids*
  '("edit" "open" "browse-parent" "terminal-parent" "copy-absolute" "copy-relative"))

(defmacro with-default-actions (&body body)
  `(with-saved-values (orrery.commands::*file-actions*)
     (setf orrery.commands::*file-actions* (orrery.commands::default-file-actions))
     ,@body))

;;; The menu (VT-1)

(test file-actions-are-served-in-the-configured-order-the-preferred-first
  (with-default-actions
    (dolist (file '("/d/notes.txt" "/d/Makefile" "/d.png/readme" "/d/png" "/d/a.pngx"))
      (is (equal *default-action-ids* (action-ids file)) "~S" file))
    (dolist (extension '("png" "jpg" "jpeg" "gif" "webp" "svg" "pdf" "mp4" "mkv" "webm"
                         "mp3" "flac" "PNG" "Pdf"))
      (is (equal (cons "open" (remove "open" *default-action-ids* :test #'equal))
                 (action-ids (format nil "/d/a.b.~A" extension)))
          "~S" extension))
    (is (every (lambda (item) (plusp (length (getf item :title))))
               (orrery.commands::file-actions "/d/x")))))

(test a-configured-action-list-has-its-own-preferences
  (with-saved-values (orrery.commands::*file-actions*)
    (setf orrery.commands::*file-actions*
          '(("a" "A" identity) ("b" "B" identity ("txt"))
            ("c" "C" identity) ("d" "D" identity ("txt" "md"))))
    (is (equal '("b" "d" "a" "c") (action-ids "/x.TXT")))
    (is (equal '("d" "a" "b" "c") (action-ids "/x.md")))
    (is (equal '("a" "b" "c" "d") (action-ids "/x.png")))))

;;; Acting (VT-1)

(defmacro with-file-actions ((root &optional (wm (gensym "WM"))) &body body)
  "WITH-STAND-INS with the default actions, and stand-ins in each role."
  `(with-default-actions
     (with-stand-ins (,root ,wm)
       (setf orrery.commands::*terminal* 'orrery.commands::foot-terminal
             orrery.commands::*editor* "ed"
             orrery.commands::*file-manager* "fm")
       ,@body)))

(defun acted (wm root file action)
  "What act-on-file launches, as LAUNCHES gives it, and its refusals."
  (let ((refusals '()))
    (values (launches (lambda ()
                        (setf refusals (command-warnings wm #'orrery.commands::act-on-file
                                                         root file action))))
            refusals)))

(test each-action-launches-its-program-on-the-file
  (with-file-actions (stand-ins wm)
    (let* ((root (unslashed stand-ins))
           (sub (uiop:strcat root "/home"))
           (file (uiop:strcat sub "/f.txt")))
      (loop for (top path parent relative) in `((,root ,file ,sub "home/f.txt")
                                                ("/" "/x" "/" "x"))
            for at-top = (if (equal top "/") top (uiop:strcat top "/"))
            for at-parent = (if (equal parent "/") parent (uiop:strcat parent "/"))
            do (loop for (action . launch)
                       in `(("edit" ,at-top "ed" ,path)
                            ("open" ,at-top "xdg-open" ,path)
                            ("browse-parent" ,at-parent "fm" ,parent)
                            ("terminal-parent" ,at-parent "foot" "--app-id=foot"
                             ,(uiop:strcat "--working-directory=" parent))
                            ("copy-absolute" ,at-top "wl-copy" "--" ,path)
                            ("copy-relative" ,at-top "wl-copy" "--" ,relative))
                     do (multiple-value-bind (launched refusals) (acted wm top path action)
                          (is (equal (list launch) launched) "~A on ~A" action path)
                          (is (null refusals))))))))

(test names-reach-the-programs-literally
  "Below a root that is itself literal; the programs really run."
  (with-file-actions (stand-ins)
    (let ((root (uiop:strcat (unslashed stand-ins) "/a[b]*c")))
      (ensure-directories-exist (orrery.projects:native-pathname root :directory t))
      ;; an option to a careless program, and then every character a shell reads
      (dolist (name (list (format nil "-n a'b\"c [x] $HOME~%d") "*"))
        (let ((file (uiop:strcat root "/" name))
              (before (live-children)))
          (orrery.commands::act-on-file root file "copy-relative")
          (orrery.commands::act-on-file root file "edit")
          (await-children before)
          (is (equal `("wl-copy" ,root "--" ,name) (stand-in-report stand-ins)))
          (is (equal `("ed" ,root ,file) (stand-in-report stand-ins))))))))

(test act-on-file-refuses-before-anything-is-launched
  "The root first, then the file, then the action."
  (with-file-actions (stand-ins wm)
    (let* ((top (unslashed stand-ins))
           (root (uiop:strcat top "/r"))
           (program (uiop:strcat top "/program")))
      (ensure-directories-exist (merge-pathnames "r/" stand-ins))
      ;; a file that has the permission to enter a directory
      (write-script (merge-pathnames "program" stand-ins) "exit 0")
      (flet ((refused (fragment root file &optional (action "edit"))
               (multiple-value-bind (launched refusals) (acted wm root file action)
                 (is (and (null launched)
                          (= 1 (length refusals))
                          (uiop:string-prefix-p "orrery: " (first refusals))
                          (search fragment (first refusals)))
                     "~S ~S ~S: launched ~S, refused ~S" root file action launched refusals))))
        (dolist (file (list (uiop:strcat root "-x/f") (uiop:strcat root "/../x")
                            (uiop:strcat root "/a/../b") (uiop:strcat root "/./a")
                            (uiop:strcat root "//a") (uiop:strcat root "/a/")
                            root (uiop:strcat root "/") "a" "~/x" "" "/elsewhere/f"
                            (format nil "~A/a~Cb" root (code-char 0))
                            (format nil "~A/a~Cb" root (code-char #xD800))))
          (refused "not a file below" root file))
        (dolist (unusable (list "/nonexistent-orrery" program "" "r"
                                (format nil "~A~C" root (code-char 0))))
          (refused "root" unusable (uiop:strcat unusable "/f")))
        (refused "not a file below" "/" "/")
        (refused "/nonexistent-orrery" "/nonexistent-orrery" "a" "zap")
        (refused "not a file below" root "a" "zap")
        (refused "no file action \"zap\"" root (uiop:strcat root "/f") "zap")
        ;; an action the menu offered before the setting changed
        (setf orrery.commands::*file-actions*
              (remove "open" orrery.commands::*file-actions* :key #'first :test #'equal))
        (refused "no file action \"open\"" root (uiop:strcat root "/f") "open")))))

(test a-missing-wl-copy-fails-the-copies-alone
  (with-file-actions (stand-ins wm)
    (delete-file (merge-pathnames "bin/wl-copy" stand-ins))
    (let ((root (unslashed stand-ins)))
      (dolist (action *default-action-ids*)
        (multiple-value-bind (launched refusals)
            (acted wm root (uiop:strcat root "/f") action)
          (if (uiop:string-prefix-p "copy-" action)
              (let ((said (format nil "~A needs wl-copy, which was not found"
                                  (second (assoc action orrery.commands::*file-actions*
                                                 :test #'equal)))))
                (is (null launched) "~A: ~S" action launched)
                (is (equal (list (format nil "orrery: ~A." said)) refusals))
                (is (equal said (posted-message wm))))
              (is (stringp (first (first launched))) "~A: ~S" action launched)))))))

(test a-configured-action-is-given-the-file-and-the-captured-root
  (with-saved-values (orrery.commands::*file-actions*)
    (with-stand-ins (stand-ins wm)
      (let ((root (unslashed stand-ins))
            (given '()))
        (setf orrery.commands::*file-actions*
              (list (list "mine" "Mine" (lambda (&rest arguments) (push arguments given)))))
        (acted wm root (uiop:strcat root "/a b") "mine")
        (is (equal (list (list (uiop:strcat root "/a b") root)) given))))))

;;; The picker (VT-2)

(defun hold-current (wm id)
  "Make ID the project of WM's current context, or with NIL give it none."
  (set-attributes wm (current-context wm) "project" id))

(defmacro with-file-picker ((wm) &body body)
  "WITH-PICKER-WORLD on a context of project id-demo, with a stand-in source on
PATH and the hidden toggle's state below the site."
  `(with-saved-values (orrery.commands::*project-file-source*)
     (with-picker-world (,wm)
       (setf orrery.commands::*project-file-source* '("orrery-project-files"))
       (write-script (site-path "bin/orrery-project-files") "exit 0")
       (hold-current ,wm "id-demo")
       (with-environment-variable ("XDG_STATE_HOME" (root-text "state"))
         ,@body))))

(defun file-request (wm)
  "The request find-project-file opens on WM, its parts by name."
  (destructuring-bind (panel request) (opened-picker wm #'orrery.commands::find-project-file)
    (is (equal "orrery/picker:pick" panel))
    request))

(defun request-part (request name)
  (second (assoc name request :test #'equal)))

(test find-project-file-opens-the-rows-picker-on-the-projects-root
  (with-file-picker (wm)
    (let ((root (unslashed (site-path "demo/"))))
      (is (equal `(("action" (,(site-program "orrery") "act-on-file" ,root))
                   ("actions" (,(site-program "orrery") "--json" "file-actions"))
                   ("flags" ((("arg" "hidden") ("key" "ctrl+h") ("label" "hidden")
                              ("on" nil))))
                   ("kind" "rows")
                   ("paged" t)
                   ("prompt" "demo")
                   ("source" (,(site-program "orrery-project-files") ,root)))
                 (file-request wm))))))

(test a-source-given-as-a-path-is-run-by-it
  (with-file-picker (wm)
    (write-script (site-path "own/list") "exit 0")
    (setf orrery.commands::*project-file-source* (vector (root-text "own/list") "-x"))
    (is (equal (list (root-text "own/list") "-x" (unslashed (site-path "demo/")))
               (request-part (file-request wm) "source")))))

(test the-captured-root-outlasts-a-context-switch-and-a-reload
  (with-file-picker (wm)
    (with-saved-values (orrery.commands::*file-actions*)
      (let ((given '())
            (root (unslashed (site-path "demo/"))))
        (setf orrery.commands::*file-actions*
              (list (list "mine" "Mine" (lambda (file root) (push (list file root) given)))))
        (let ((action (request-part (file-request wm) "action"))
              (file (uiop:strcat root "/f")))
          (run-command wm #'switch-context "work")
          (declare-projects (format nil "(define-project \"id-demo\" :name \"demo\" :root ~S)"
                                    (root-text "moved/")))
          (destructuring-bind (program name &rest arguments) action
            (declare (ignore program))
            (is (equal "act-on-file" name))
            (apply #'run-command wm #'orrery.commands::act-on-file
                   (append arguments (list file "mine"))))
          (is (equal (list (list file root)) given)))))))

(defun is-refused-a-file-picker (wm &rest fragments)
  "Check that find-project-file launches nothing, leaves WM's mode, and refuses
once, saying each of FRAGMENTS."
  (let ((seat (in-a-mode wm)))
    (multiple-value-bind (launched told refusals)
        (launched-and-told wm #'orrery.commands::find-project-file)
      (declare (ignore told))
      (is (null launched) "~S: launched ~S" fragments launched)
      (is (and (= 1 (length refusals))
               (uiop:string-prefix-p "orrery: " (first refusals))
               (every (lambda (fragment) (search fragment (first refusals))) fragments))
          "~S: refused ~S" fragments refusals)
      (is (eq '*test-sticky-keymap* (seat-keymap seat))))))

(test a-source-that-cannot-be-run-opens-nothing
  (with-file-picker (wm)
    (write-text (site-path "own/plain") "")
    (loop for (program why) in `(("orrery-none" "not on PATH")
                                 (,(root-text "own/none") "was not found")
                                 (,(root-text "own/plain") "is not executable")
                                 (,(root-text "own") "is not executable")
                                 ;; there, seen from where the tests run
                                 ("bin/orrery-project-files" "not an absolute path"))
          do (setf orrery.commands::*project-file-source* (list program))
             (is-refused-a-file-picker wm program why))
    (dolist (value (list "orrery-project-files" nil #() '("orrery-project-files" 5)))
      (setf orrery.commands::*project-file-source* value)
      (let ((sent (launches (lambda ()
                              (run-command wm #'orrery.commands::find-project-file)))))
        (is (and (null (rest sent))
                 (eq :error (first (first sent)))
                 (search "*project-file-source*" (second (first sent))))
            "~S sent ~S" value sent)))))

(test without-a-usable-root-find-project-file-opens-nothing
  (with-file-picker (wm)
    (loop for (id . said) in `((nil "no project")
                               ("nope" "nope")
                               ("id-plain" "plain")
                               ("id-gone" "gone" "/nonexistent-orrery")
                               ("id-file" "file" ,(root-text "afile")))
          do (hold-current wm id)
             (apply #'is-refused-a-file-picker wm said))))

(test the-hidden-toggle-is-on-when-the-source-last-left-it-on
  (with-file-picker (wm)
    (flet ((on () (request-part (first (request-part (file-request wm) "flags")) "on")))
      (is (null (on)))
      (write-text (site-path "state/orrery/project-files-hidden") "")
      (is (eq t (on)))
      ;; unset, as the source counts an empty one: below HOME
      (with-environment-variable ("XDG_STATE_HOME" "")
        (with-environment-variable ("HOME" (root-text "home"))
          (is (null (on)))
          (write-text (site-path "home/.local/state/orrery/project-files-hidden") "")
          (is (eq t (on))))))))
