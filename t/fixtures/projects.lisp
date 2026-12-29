;;;; A project site: a directory of its own for the declarations and exports of an
;;;; orrery that runs in this image, so that no test reads the user's declarations,
;;;; writes the user's exports or shows a notification on the user's desktop. A
;;;; launched session has its own (SESSION-ENVIRONMENT, t/headless.lisp).

(in-package #:orrery/tests)

(defvar *project-site* nil
  "The directory of the innermost WITH-PROJECT-SITE: a global value, for steps that
run on other threads.")

(defun site-path (relative)
  (uiop:merge-pathnames* relative *project-site*))

(defun site-export (type)
  "Where the site's projects are exported as TYPE, \"json\" or \"toml\"."
  (site-path (format nil "exports/projects.~A" type)))

(defun threads-named (name)
  "The live threads called NAME."
  (remove name (sb-thread:list-all-threads)
          :key #'sb-thread:thread-name :test-not #'equal))

(defun project-loads ()
  "The threads that load projects now."
  (threads-named "orrery projects"))

(defun await-project-loads (&optional (loads (project-loads)))
  "Wait until the threads LOADS have ended. What they posted to the WM thread is then
in its mailbox, before what the caller posts next."
  (mapc #'result-of loads))

(defun await-notifications ()
  "Wait until every noctalia run by REPORT-TO-USER has answered or been given up on.
What its thread then posted to the WM thread is in its mailbox."
  (mapc #'result-of (threads-named "orrery notification")))

(defun live-children ()
  "The live child processes this image started with run-program."
  (remove-if-not #'sb-ext:process-alive-p (copy-list sb-impl::*active-processes*)))

(defun await-children (&optional before)
  "Wait until every child process of this image but those of BEFORE has ended."
  (is-eventually (subsetp (live-children) before) "a child process never ended"))

(defun call-with-project-site (function)
  "Call FUNCTION with *PROJECT-SITE* a new directory, the project settings naming
files in it, the default registry a new one, and a noctalia first on PATH that
records its calls there, given time to under any load. All are global values, which
other threads see. The directory is deleted once no load, and no child process
FUNCTION left, can write in it."
  (with-saved-values (*project-site* *project-registry-file* *project-json-export-file*
                      *project-toml-export-file* *notification-wait*
                      orrery.projects:*registry*)
    (setf *notification-wait* 30
          *project-site* (fresh-temporary-directory "orrery-projects")
          *project-registry-file* (site-path "projects.lisp")
          *project-json-export-file* (site-export "json")
          *project-toml-export-file* (site-export "toml")
          orrery.projects:*registry* (orrery.projects:make-registry))
    (let ((before (live-children)))
      (unwind-protect
           (with-environment-variable
               ("PATH" (format nil "~A:~A" (install-recording-noctalia *project-site*)
                               (uiop:getenv "PATH")))
             (funcall function))
        (await-project-loads)
        (await-notifications)
        (await-children before)
        (uiop:delete-directory-tree *project-site*
                                    :validate t :if-does-not-exist :ignore)))))

(defmacro with-project-site (&body body)
  "Run BODY as CALL-WITH-PROJECT-SITE describes."
  `(call-with-project-site (lambda () ,@body)))

(defun declaring (&rest ids)
  "The text of a declaration file of a project for each of IDS."
  (format nil "~{(define-project ~S)~%~}" ids))

(defun published-ids ()
  "The IDs of the projects published in the default registry."
  (mapcar #'orrery.projects:project-id (orrery.projects:list-projects)))

(defun declare-projects (text)
  "Publish the projects TEXT declares, in the site's registry, on this thread."
  (write-text *project-registry-file* text)
  (orrery.projects:reload-projects :registry orrery.projects:*registry*
                                   :file *project-registry-file*))

(defmacro with-declared-projects ((text) &body body)
  "Run BODY in a project site whose published projects are those TEXT declares."
  `(with-project-site
     (declare-projects ,text)
     ,@body))

;;; A WM and a site with projects in each state a command meets.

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
       (call-with-river-stubbed ,wm (lambda () ,@body)))))

;;; The picker: what a command launches, and the request it opens.

(defun item-keys (item)
  (sort (alexandria:hash-table-keys item) #'string<))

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

(defun path-holding (&rest programs)
  "A new PATH, as text, that holds a stand-in for each of PROGRAMS and nothing
else: a noctalia records its calls, the others do nothing."
  (let* ((directory (ensure-directories-exist
                     (fresh-temporary-directory "path" :root *project-site*)))
         (path (unslashed directory)))
    (dolist (program programs path)
      (if (equal program "noctalia")
          (setf path (format nil "~A:~A" (install-recording-noctalia directory) path))
          (write-script (uiop:merge-pathnames* program directory) "exit 0")))))

(defmacro with-shipped-programs (&body body)
  "Run BODY in a project site, where the programs the shipped pickers need are
stand-ins, the whole of PATH."
  `(with-project-site
     (with-environment-variable ("PATH" (path-holding "orrery" "noctalia" "jq"))
       ,@body)))

(defun shipped-line (command)
  "The shell line the shipped COMMAND runs, on a new test WM at root."
  (with-shipped-programs
    (second (first (requests-sent
                    '((:spawn . spawn-on-own-path))
                    (lambda ()
                      (run-command-as (make-test-wm) (seat-in-mode '*root-keymap*)
                                      command)))))))

(defun launched-by (wm command &rest arguments)
  "What COMMAND, run on WM, launches: the argv of each, less the env it runs under;
and as a second value the refusals."
  (let ((refusals '()))
    (values (mapcar #'without-env-words
                    (launched-argvs
                     (spawn-sent
                      (lambda ()
                        (setf refusals (apply #'command-warnings wm command arguments))))))
            refusals)))

(defun posted-message (wm)
  "The text of the message that REPORT-TO-USER has had WM show itself, taken away, or
NIL when there is none."
  (await-notifications)
  (drain (wm-mailbox wm))
  (car (shiftf (orrery.wm::wm-message wm) nil)))

(defun notification-text (argv)
  "What ARGV, a launch's, has noctalia show, or NIL when it shows nothing."
  (and (equal '("msg" "notification-show" "orrery") (butlast (rest argv)))
       (car (last argv))))

(defun launched-and-told (wm command &rest arguments)
  "(values LAUNCHES TOLD REFUSALS) of COMMAND run on WM: what it launches but for
notifications, as LAUNCHED-BY gives it, what the user was shown on screen, by
noctalia or else by orrery itself, and the refusals."
  (multiple-value-bind (launches refusals)
      (apply #'launched-by wm command arguments)
    (values (remove-if #'notification-text launches)
            (or (some #'notification-text launches) (posted-message wm))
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
