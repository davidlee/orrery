(in-package #:orrery/tests)

;;;; Projects as commands and queries (src/commands/projects.lisp): what a context's
;;;; "project" attribute means, and the commands that write it.

(def-suite* projects :in :unit)

;;; The declarations and contexts the tests share

(defun root-text (name)
  (uiop:native-namestring (site-path name)))

(defun world-declarations ()
  (format nil "(define-project \"id-demo\" :name \"demo\" :root ~S :description \"A demo\")
(define-project \"id-plain\" :name \"plain\")
(define-project \"id-off\" :name \"off\" :active nil)
(define-project \"id-file\" :name \"file\" :root ~S)
(define-project \"id-gone\" :name \"gone\" :root \"/nonexistent-orrery\")
(define-project \"id-full\" :name \"full\")
(define-project \"id-pad\" :name \"pad\")"
          (root-text "demo/") (root-text "afile")))

(defun set-attributes (wm designator &rest keys-and-values)
  (run-command wm #'set-context-attributes designator
               (loop for (key value) on keys-and-values by #'cddr
                     collect (cons key value))))

(defun attributes-of (wm designator)
  (run-command wm #'context-attributes designator))

(defun held-project (wm designator)
  (cdr (assoc "project" (attributes-of wm designator) :test #'string=)))

(defun current-name (wm)
  (orrery.wm::context-name (current-context wm)))

(defun unnamed-context (wm)
  "The one context of the world's sequence that has windows and no name, but the
current one."
  (find-if (lambda (context)
             (and (null (orrery.wm::context-name context))
                  (orrery.wm::cell-windows (context-cell context))))
           (rest (context-sequence wm))))

(defun project-world ()
  "A WM on an unnamed context with a note, beside \"work\", with no project;
\"plain\", of project id-demo; \"file\", whose project is a list; \"full\", whose
record is full; an unnamed context of id-demo; and a pad \"pad\" of id-demo."
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let ((wm (make-pad-wm :minter (string-minter)
                           :tree (list 'share-h nil a)
                           :contexts (list (list :name "work")
                                           (list :name "plain")
                                           (list :name "file")
                                           (list :name "full")
                                           (list :tree (list 'share-h nil b))))))
      (set-attributes wm (current-context wm) "note" "keep")
      (set-attributes wm "plain" "project" "id-demo")
      (set-attributes wm "file" "project" '("a" "b"))
      (apply #'set-attributes wm "full"
             (loop for n below 32 collect (format nil "k~D" n) collect "v"))
      (set-attributes wm (unnamed-context wm) "project" "id-demo")
      (set-attributes wm "pad" "project" "id-demo")
      ;; this thread is its WM thread, so the readers run here
      (setf (wm-thread wm) sb-thread:*current-thread*)
      wm)))

(defmacro with-project-world ((wm) &body body)
  `(with-declared-projects ((world-declarations))
     (ensure-directories-exist (site-path "demo/"))
     (write-text (site-path "afile") "")
     (let ((,wm (project-world)))
       ,@body)))

;;; Reading (VT-1)

(defun readings (wm)
  "What the four readers answer in WM, the project by its name."
  (let* ((*wm* wm)
         (project (orrery.commands::current-project)))
    (list (orrery.commands::current-project-id)
          (and project (orrery.projects:project-name project))
          (orrery.commands::current-project-root)
          (orrery.commands::current-working-directory))))

(test the-readers-follow-the-current-context
  "current-working-directory answers only a root a program can be started in."
  (with-project-world (wm)
    (let ((demo (string-right-trim "/" (root-text "demo/")))
          (file (root-text "afile")))
      (loop for (value expected)
              in `((nil (nil nil nil nil))
                   ("id-demo" ("id-demo" "demo" ,demo ,demo))
                   ("id-plain" ("id-plain" "plain" nil nil))
                   ("id-off" ("id-off" "off" nil nil))
                   ("id-gone" ("id-gone" "gone" "/nonexistent-orrery" nil))
                   ("id-file" ("id-file" "file" ,file nil))
                   ("id-nope" ("id-nope" nil nil nil))
                   (("id-demo" "id-plain") (nil nil nil nil)))
            do (set-attributes wm (current-context wm) "project" value)
               (is (equal expected (readings wm)) "~S" value)))))

(test the-readers-answer-on-any-thread-and-without-a-wm
  (with-project-world (wm)
    (set-attributes wm (current-context wm) "project" "id-demo")
    (with-running-wm ((make-spawnable wm))
      (is (equal "id-demo" (orrery.commands::current-project-id))))
    (is (equal '(nil nil nil nil) (readings nil)))))

(defun item-values (items &rest keys)
  "The fields KEYS of each of ITEMS, JSON's null as NIL."
  (mapcar (lambda (item)
            (mapcar (lambda (key)
                      (let ((value (item-field item key)))
                        (if (eq value 'null) nil value)))
                    keys))
          items))

(defun item-keys (item)
  (sort (alexandria:hash-table-keys item) #'string<))

(defun lines (wm query &rest arguments)
  (served-items wm query :lines-p t :arguments arguments))

(test available-projects-lists-the-active-projects-for-a-picker
  (with-project-world (wm)
    (let ((items (served-items wm "available-projects"))
          (demo (string-right-trim "/" (root-text "demo/"))))
      (is (equal '("demo" "plain" "file" "gone" "full" "pad")
                 (mapcar #'first (item-values items "name"))))
      (is (equal '("id" "name" "root" "subtitle" "title") (item-keys (first items))))
      (is (equal `(("id-demo" ,demo "demo" "A demo") ("id-plain" nil "plain" nil))
                 (item-values (subseq items 0 2) "id" "root" "title" "subtitle")))
      (is (equal "/nonexistent-orrery"
                 (item-field (fourth items) "subtitle")))
      (is (equal (tab-joined "demo" demo "id-demo")
                 (first (lines wm "available-projects")))))))

(test project-association-serves-the-project-a-context-holds
  (with-project-world (wm)
    (let ((demo (string-right-trim "/" (root-text "demo/"))))
      (loop for (value expected)
              in `((nil nil)
                   (("a" "b") nil)
                   ("id-demo" (("id-demo" "demo" ,demo t)))
                   ("id-off" (("id-off" "off" nil nil)))
                   ("id-nope" (("id-nope" nil nil nil))))
            do (set-attributes wm (current-context wm) "project" value)
               (is (equal expected
                          (item-values (served-items wm "project-association")
                                       "id" "name" "root" "active"))
                   "~S" value))
      (set-attributes wm (current-context wm) "project" "id-demo")
      (is (equal (list (tab-joined "id-demo" "demo" demo))
                 (lines wm "project-association")))
      (set-attributes wm (current-context wm) "project" "id-off")
      (is (equal '(("id-demo"))
                 (item-values (served-items wm "project-association"
                                            :arguments '("plain"))
                              "id"))))))

(test project-contexts-serves-the-contexts-of-exactly-that-project
  "The pad holds it too, and is not listed."
  (with-project-world (wm)
    (let ((items (served-items wm "project-contexts" :arguments '("id-demo"))))
      (is (equal '(("plain") ("Unnamed context")) (item-values items "name")))
      (is (equal (item-keys (first (served-items wm "contexts")))
                 (item-keys (first items))))
      (is (equal (mapcar (lambda (item) (tab-joined (item-field item "name")
                                                    (format nil "@~A" (item-field item "id"))))
                         items)
                 (lines wm "project-contexts" "id-demo")))
      (is (null (served-items wm "project-contexts" :arguments '("id-dem")))))))

(defun inspected (wm)
  "What inspect-project says on stderr in WM."
  (let ((*wm* wm))
    (with-output-to-string (*error-output*)
      (inspect-project))))

(test inspect-project-reports-what-the-context-holds
  (with-project-world (wm)
    (make-spawnable wm)
    (let ((demo (string-right-trim "/" (root-text "demo/")))
          (unloaded (format nil "the projects in ~A are not loaded yet"
                            (uiop:native-namestring *project-registry-file*))))
      (loop for (value expected)
              in `((nil "this context has no project")
                   ("id-demo" ,(format nil "project demo (id-demo) at ~A" demo))
                   ("id-off" "project off (id-off), inactive")
                   ("id-nope" ,(format nil "unknown project \"id-nope\"; ~A" unloaded))
                   (("a" "b") "this context's project is not a string: \"a\" \"b\""))
            do (set-attributes wm (current-context wm) "project" value)
               (is (equal (format nil "orrery: ~A~%" expected) (inspected wm))
                   "~S" value))
      (is-eventually (find "this context has no project"
                           (recorded-noctalia-calls *project-site*)
                           :key (lambda (call) (car (last call))) :test #'equal)
                     "no notification was sent"))))

(test an-unknown-id-is-answered-with-how-the-registry-stands
  "Until the newest load is ready, and naming its file once."
  (with-project-site
    (with-barriers (:load)
      (let ((path (uiop:native-namestring *project-registry-file*))
            (wm (make-spawnable (make-test-wm)))
            (*error-output* (make-broadcast-stream)))
        (with-running-wm (wm)
          (labels ((refusal ()
                     (first (call-in-wm
                             (lambda ()
                               (command-warnings wm #'visit-project-context
                                                 "id-nope" "x")))))
                   (load-as (text &rest keys)
                     (if text
                         (write-text *project-registry-file* text)
                         (delete-file *project-registry-file*))
                     (call-in-wm (lambda ()
                                   (apply #'orrery.session:request-project-load wm keys))))
                   (says (&rest fragments)
                     (let ((refusal (refusal)))
                       (dolist (fragment fragments)
                         (is (search fragment refusal) "~S in ~S" fragment refusal))
                       (is (eql (search path refusal) (search path refusal :from-end t))
                           "the path twice in ~S" refusal))))
            (says "no project has the ID \"id-nope\"" "are not loaded yet" path)
            (load-as "(orrery/tests::pass-barrier :load)")
            (await-barrier :load)
            (says (format nil "; loading ~A" path))
            (open-barrier :load)
            (await-project-loads)
            (is (equal "orrery: no project has the ID \"id-nope\"." (refusal)))
            (load-as "(error \"bad\")")
            (await-project-loads)
            (says "were not loaded" path)
            (load-as nil :initial-p t)
            (await-project-loads)
            (says "no declaration file" path)))))))

;;; Changing (VT-2)

(test a-refused-command-changes-nothing
  (with-project-world (wm)
    (run-command wm #'switch-context "brief")
    (let ((retired (format nil "@~A" (orrery.wm::context-id (current-context wm)))))
      (run-command wm #'close-context)
      (flet ((id-of (name)
               (format nil "@~A" (orrery.wm::context-id (find-context wm name)))))
        (loop for (fragment function . arguments)
                in `(;; no active project of that ID
                     ,@(loop for (id fragment) in '(("id-off" "is inactive")
                                                    ("id-nope" "no project has the ID"))
                             append `((,fragment ,#'associate-project ,id)
                                      (,fragment ,#'associate-project-to "work" ,id)
                                      (,fragment ,#'setup-project-context ,id)
                                      (,fragment ,#'create-project-context ,id "new")
                                      (,fragment ,#'visit-project-context ,id "new")
                                      (,fragment ,#'visit-project ,id)))
                     ;; no context to associate
                     ("outside the sequence" ,#'associate-project-to "pad" "id-demo")
                     ("names no context" ,#'associate-project-to "nowhere" "id-demo")
                     ;; a full attribute record
                     ("exceed" ,#'associate-project-to "full" "id-demo")
                     ("exceed" ,#'setup-project-context "id-full")
                     ;; a context of the project's name that is not its own
                     ("already has the project \"id-demo\"" ,#'setup-project-context "id-plain")
                     ("already has the project (\"a\" \"b\")" ,#'setup-project-context "id-file")
                     ("pad \"pad\", outside the sequence" ,#'setup-project-context "id-pad")
                     ;; a new context's name
                     ("needs a name" ,#'create-project-context "id-demo" "")
                     ("needs a name" ,#'visit-project-context "id-demo" "")
                     ("already has the name" ,#'create-project-context "id-demo" "work")
                     ("already has the name" ,#'create-project-context "id-demo" "pad")
                     ("already has the name" ,#'visit-project-context "id-demo" "plain")
                     ;; an existing context that cannot be visited
                     ("names no context" ,#'visit-project-context "id-demo" "@")
                     ("names no context" ,#'visit-project-context "id-demo" "@nope")
                     ("names no context" ,#'visit-project-context "id-demo" ,retired)
                     ("outside the sequence" ,#'visit-project-context "id-demo" ,(id-of "pad"))
                     ("is not of project" ,#'visit-project-context "id-demo" ,(id-of "work"))
                     ("is not of project" ,#'visit-project-context "id-plain" ,(id-of "plain")))
              do (apply #'is-refused-unchanged wm fragment function arguments))))))

(test setup-makes-one-context-and-then-reuses-it
  (with-project-world (wm)
    (run-command wm #'setup-project-context "id-demo")
    (let ((made (current-context wm))
          (names (context-names wm)))
      (is (equal '("demo" "id-demo") (list (current-name wm) (held-project wm made))))
      (run-command wm #'switch-context "work")
      (run-command wm #'setup-project-context "id-demo")
      (is (eq made (current-context wm)))
      (is (equal names (context-names wm))))))

(test setup-adopts-an-unassociated-context-of-the-projects-name
  (with-project-world (wm)
    (run-command wm #'switch-context "demo")
    (set-attributes wm "demo" "note" "mine")
    (run-command wm #'switch-context "work")
    (let ((adopted (find-context wm "demo")))
      (run-command wm #'setup-project-context "id-demo")
      (is (eq adopted (current-context wm)))
      (is (equal '(("note" . "mine") ("project" . "id-demo"))
                 (attributes-of wm adopted)))
      (is (equal '("a" "b") (held-project wm "file"))))))

(test a-new-context-is-made-from-the-trailing-blank-one-even-when-current
  (with-project-world (wm)
    (loop for (name command . arguments)
            in `(("new" ,#'create-project-context "id-demo" "new")
                 ("plain-old" ,#'visit-project-context "id-plain" "plain-old")
                 ;; digits are a name, though a context has that position
                 ("3" ,#'visit-project-context "id-demo" "3")
                 ("gone" ,#'setup-project-context "id-gone"))
          do (run-command wm #'switch-context (trailing-context wm))
             (let ((blank (current-context wm)))
               (apply #'run-command wm command arguments)
               (is (eq blank (current-context wm)) "~S" name)
               (is (equal name (current-name wm)))
               (is (equal (first arguments) (held-project wm blank)))
               (is (not (eq blank (trailing-context wm))))))))

(test visiting-by-id-switches-to-that-context
  (with-project-world (wm)
    (let ((target (unnamed-context wm)))
      (run-command wm #'visit-project-context "id-demo"
                   (format nil "@~A" (orrery.wm::context-id target)))
      (is (eq target (current-context wm))))))

(test associate-project-to-changes-the-context-it-names-alone
  "As a picker's action does after the user has moved on."
  (with-project-world (wm)
    (let ((current (current-context wm)))
      (run-command wm #'associate-project-to "file" "id-plain")
      (is (eq current (current-context wm)))
      (is (equal "id-plain" (held-project wm "file")) "a list value is replaced")
      (is (null (held-project wm current))))))

(test associate-and-clear-project-write-only-the-project-key
  (with-project-world (wm)
    (flet ((attributes () (attributes-of wm (current-context wm))))
      (run-command wm #'associate-project "id-demo")
      (is (equal '(("note" . "keep") ("project" . "id-demo")) (attributes)))
      (loop repeat 2
            do (run-command wm #'clear-project)
               (is (equal '(("note" . "keep")) (attributes)))))))

;;; The picker's requests (VT-3)

(defmacro with-picker-world ((wm) &body body)
  "WITH-PROJECT-WORLD, WM able to spawn, a stand-in orrery beside the noctalia on
PATH, and no cursor theme (STD-001)."
  `(with-project-world (,wm)
     (make-spawnable ,wm)
     (write-script (site-path "bin/orrery") "exit 0")
     (let ((*cursor-theme* nil))
       ,@body)))

(defun site-program (name)
  "The site's stand-in NAME, as a request and a launch name it."
  (uiop:native-namestring (site-path (format nil "bin/~A" name))))

(defun path-with-only (program)
  "A directory holding a stand-in PROGRAM, \"orrery\" or \"noctalia\", and nothing
else, for the whole of a PATH."
  (let ((directory (site-path (format nil "only-~A/" program))))
    (if (equal program "noctalia")
        (install-recording-noctalia directory)
        (let ((script (uiop:merge-pathnames* program directory)))
          (write-script script "exit 0")
          (directory-of script)))))

(defun launched-by (wm command &rest arguments)
  "What COMMAND, run on WM, launches: the argv of each, less the env it runs under;
and as a second value the refusals."
  (let ((refusals '()))
    (values (mapcar (lambda (argv)
                      (member-if-not (lambda (word) (or (equal word "env") (find #\= word)))
                                     argv))
                    (launched-argvs
                     (spawn-sent
                      (lambda ()
                        (setf refusals (apply #'command-warnings wm command arguments))))))
            refusals)))

(defun json-data (value)
  "VALUE, decoded JSON, as data EQUAL compares: an object as the (KEY VALUE) of its
keys in order, an array as a list."
  (typecase value
    (hash-table (loop for key in (item-keys value)
                      collect (list key (json-data (gethash key value)))))
    (string value)
    (vector (map 'list #'json-data value))
    (t value)))

(defun opened-picker (wm command &rest arguments)
  "The panel and the request, as JSON-DATA, that COMMAND run on WM opens, which is
all it launches."
  (let ((launches (apply #'launched-by wm command arguments)))
    (is (= 1 (length launches)) "~S launched ~S" command launches)
    (destructuring-bind (&optional noctalia msg panel-open panel request) (first launches)
      (is (equal (list (site-program "noctalia") "msg" "panel-open")
                 (list noctalia msg panel-open)))
      (list panel (and request (json-data (com.inuoe.jzon:parse request)))))))

(defun in-a-mode (wm)
  "WM's seat, put in a sticky mode."
  (let ((seat (current-seat wm)))
    (setf (seat-keymap seat) '*test-sticky-keymap*)
    seat))

(defun choosing-commands (&optional id)
  "The commands that open a picker when typed without an ID, each a list to apply;
and, given ID, visit-project of it."
  (append (list (list #'associate-project) (list #'setup-project-context)
                (list #'visit-project))
          (and id (list (list #'visit-project id)))))

(test without-an-id-the-project-picker-opens
  "The context to associate is the one current when it was asked for."
  (with-picker-world (wm)
    (let ((orrery (site-program "orrery"))
          (here (format nil "@~A" (orrery.wm::context-id (current-context wm)))))
      (loop for (command prompt . action)
              in `((,#'associate-project "Associate a project"
                    "associate-project-to" ,here)
                   (,#'setup-project-context "Set up a project context"
                    "setup-project-context")
                   (,#'visit-project "Visit a project" "visit-project"))
            do (is (equal `("orrery/picker:pick"
                            (("action" (,orrery ,@action))
                             ("kind" "rows")
                             ("prompt" ,prompt)
                             ("source" (,orrery "--json" "available-projects"))))
                          (opened-picker wm command)))))))

(test visit-project-opens-that-projects-contexts
  "The ID goes as one word, whatever it holds: no shell reads it."
  (with-picker-world (wm)
    (let ((orrery (site-program "orrery"))
          (id "id \"odd\" $HOME"))
      (declare-projects (format nil "(define-project ~S :name \"odd\")" id))
      (is (equal `("orrery/picker:pick-preview"
                   (("action" (,orrery "visit-project-context" ,id))
                    ("kind" "context")
                    ("preview" t)
                    ("prompt" "Visit odd")
                    ("source" (,orrery "--json" "project-contexts" ,id))))
                 (opened-picker wm #'visit-project id))))))

(test the-mode-is-left-before-the-picker-opens
  (with-picker-world (wm)
    (loop for (command . arguments) in (choosing-commands "id-demo")
          do (let ((seat (in-a-mode wm))
                   (modes '()))
               (spawn-sent (lambda () (apply #'run-command wm command arguments))
                           :on-launch (lambda () (push (seat-keymap seat) modes)))
               (is (equal '(*root-keymap*) modes) "~S" command)))))

(test the-picker-is-refused-without-noctalia-or-orrery
  "A command given its ID needs neither."
  (with-picker-world (wm)
    (let ((seat (in-a-mode wm))
          (before (context-state wm)))
      (loop for (present missing) in '(("orrery" "noctalia") ("noctalia" "orrery"))
            do (with-environment-variable ("PATH" (path-with-only present))
                 (loop for (command . arguments) in (choosing-commands "id-demo")
                       do (multiple-value-bind (launches refusals)
                              (apply #'launched-by wm command arguments)
                            (is (null launches))
                            (is (= 1 (length refusals)) "~S: ~S" command refusals)
                            (is (uiop:string-prefix-p "orrery: " (first refusals)))
                            (is (search missing (first refusals)))
                            (is (eq '*test-sticky-keymap* (seat-keymap seat)))))
               (is (equal before (context-state wm)))))
      (with-environment-variable ("PATH" (path-with-only "orrery"))
        (run-command wm #'associate-project "id-plain")
        (is (equal "id-plain" (held-project wm (current-context wm))))))))

(test with-no-active-project-the-registry-is-reported-and-nothing-opens
  "Whether or not noctalia is there to open a picker."
  (with-picker-world (wm)
    (declare-projects "(define-project \"id-off\" :name \"off\" :active nil)")
    (let ((seat (in-a-mode wm))
          (path "/declarations/projects.lisp"))
      (loop for (state message said)
              in `((:idle nil ,(format nil "the projects in ~A are not loaded yet" path))
                   (:loading "loading P" "loading P")
                   (:failed "P was not loaded" "P was not loaded")
                   (:no-file "no declaration file P" "no declaration file P")
                   (:ready "0 active projects" "there are no active projects"))
            do (call-with-definitions
                (list (cons 'orrery.session:project-status
                            (lambda (wm)
                              (declare (ignore wm))
                              (list :state state :path path :message message))))
                (lambda ()
                  (loop for (command . arguments) in (choosing-commands)
                        do (loop for (directory notified)
                                   in `((,(uiop:getenv "PATH")
                                         ((,(site-program "noctalia") "msg"
                                           "notification-show" "orrery" ,said)))
                                        (,(path-with-only "orrery") ()))
                                 do (with-environment-variable ("PATH" directory)
                                      (let* ((launches nil)
                                             (stderr (with-output-to-string (*error-output*)
                                                       (setf launches
                                                             (apply #'launched-by wm
                                                                    command arguments)))))
                                        (is (equal notified launches) "~S ~S" state launches)
                                        (is (equal (format nil "orrery: ~A~%" said) stderr)
                                            "~S ~S" state stderr)
                                        (is (eq '*test-sticky-keymap*
                                                (seat-keymap seat)))))))))))))

(test a-failed-reload-leaves-the-projects-to-choose-from
  (with-picker-world (wm)
    (let* ((*wm* wm)
           (before (available-projects)))
      (signals error (declare-projects "(define-project"))
      (is (equal before (available-projects)))
      (is (equal "orrery/picker:pick"
                 (first (opened-picker wm #'setup-project-context)))))))
