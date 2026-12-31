;;;; Projects as commands and queries: the registry's reload and status, whose
;;;; work is the session's (src/session/projects.lisp), and the project a context
;;;; holds.

(in-package #:orrery.commands)

(defcommand reload-project-registry ()
  "Load the project declarations again, in the background, and export them. Done
means scheduled, not loaded: PROJECT-REGISTRY-STATUS, and a notification, say what
came of it. A load still under way gives up its place to this one. Refused while a
load is being published, and while two are unfinished."
  (request-project-load *wm*))

(defquery project-registry-status ()
  "How the project registry stands, as one item: the state of the latest load,
idle, loading, no-file, ready or failed; the path of its declaration file; the
generation of the projects now published and how many of them are active; and what
the load said, null before the first. A failed load leaves the projects published
before it."
  (:fields (state :symbol) (path :string) (generation :integer) (active :integer)
           (message :string))
  (:line state path generation active message)
  (list (project-status *wm*)))

;;; A context's project is the string value of its "project" attribute (SL-053
;;; design § Context association and resolution). It may name no declared
;;; project; a list of strings names none at all. Every other attribute is left
;;; alone, and only the commands here write it.

(defun project-value (context)
  "What CONTEXT's record holds under \"project\": NIL, a string, or a list of
strings. On the WM thread."
  (cdr (assoc "project" (context-attributes context) :test #'string=)))

(defun project-patch (id)
  "The attribute patch that makes ID the project, or with NIL removes it."
  (list (cons "project" id)))

(defun context-project-id (context)
  "The project ID CONTEXT holds, or NIL. On the WM thread."
  (let ((value (project-value context)))
    (and (stringp value) value)))

;;; The readers, callable from any thread.

(defun current-project-id ()
  "The project ID of the current context, though no project may have it; NIL when
it has none, or orrery is not running."
  (when *wm*
    (call-in-wm (lambda () (context-project-id (current-context))))))

(defun current-project ()
  "The current context's project, inactive ones too, or NIL."
  (orrery.projects:find-project (current-project-id)))

(defun current-project-root ()
  "The primary root declared for the current project, there or not, or NIL."
  (when-let ((project (current-project)))
    (orrery.projects:project-root project)))

(defun current-working-directory ()
  "The current project's primary root when a program can be started there, as
SPAWN's :directory takes it; else NIL."
  (let ((root (current-project-root)))
    (and (directory-text-p root) root)))

;;; Queries

(defquery available-projects ()
  "The active projects, in declaration order: the name, primary root and ID of
each, and for a picker's row its name as title and, as subtitle, its description,
else its root."
  (:fields (name :string) (root :string) (id :string)
           (title :string) (subtitle :string))
  (:line name root id)
  (loop for project in (orrery.projects:active-projects)
        for name = (orrery.projects:project-name project)
        for root = (orrery.projects:project-root project)
        collect (list :name name :root root
                      :id (orrery.projects:project-id project)
                      :title name
                      :subtitle (or (orrery.projects:project-description project)
                                    root))))

(defquery project-association (&optional (context context nil))
  "The project of the current context, or of the one CONTEXT names: at most one
item, none when the context holds no project ID. ACTIVE is true for a declared,
active project. Otherwise a null name means no project has the ID, and a name
that the project is inactive."
  (:fields (id :string) (name :string) (root :string) (active :boolean))
  (:line id name root)
  (with-contexts ((target (or context (current-context))))
    (when-let ((id (context-project-id target)))
      (let ((project (orrery.projects:find-project id)))
        (list (list :id id
                    :name (and project (orrery.projects:project-name project))
                    :root (and project (orrery.projects:project-root project))
                    :active (and project
                                 (orrery.projects:project-active project))))))))

(define-context-query project-contexts ((id string))
  "The contexts of the sequence whose project is ID, in sequence order, each as
the CONTEXTS query serves it, but that an unnamed one is called
\"Unnamed context\"."
  (name id)
  (loop for context in (context-sequence *wm*)
        when (equal id (context-project-id context))
          collect (let ((item (ranked-context-item context)))
                    (setf (getf item :name)
                          (or (getf item :name) "Unnamed context"))
                    item)))

(defun registry-trouble ()
  "Why the published projects may not be the declared ones, naming the
declaration file; NIL when the newest load is ready. On the WM thread."
  (destructuring-bind (&key state path message &allow-other-keys)
      (project-status *wm*)
    (unless (eq state :ready)
      ;; every message there is holds the path; before the first load there is none
      (or message (format nil "the projects in ~A are not loaded yet" path)))))

(defun project-report (context)
  "One line on CONTEXT's project, for the user."
  (let* ((value (project-value context))
         (project (and (stringp value) (orrery.projects:find-project value))))
    (cond ((null value) "this context has no project")
          ((consp value)
           (format nil "this context's project is not a string: ~{~S~^ ~}" value))
          (project
           (format nil "project ~A (~A)~@[ at ~A~]~:[, inactive~;~]"
                   (orrery.projects:project-name project)
                   value
                   (orrery.projects:project-root project)
                   (orrery.projects:project-active project)))
          (t (format nil "unknown project ~S~@[; ~A~]" value (registry-trouble))))))

(defcommand inspect-project ()
  "Say which project the current context holds: its name, ID and primary root,
and whether it is inactive or unknown."
  (report-to-user (project-report (current-context))))

;;; Picker requests (contrib/noctalia/README.md § The picker's request): argvs
;;; and JSON, so no shell reads a project ID or a context's name

(defun resolved-program (program)
  "The path the picker is to run PROGRAM by, or NIL and why there is none. A name
is looked up on PATH; with a slash it is a path, which must be absolute."
  (cond ((not (find #\/ program))
         (let ((path (program-on-path program)))
           (values path (unless path "is not on PATH"))))
        ((not (uiop:string-prefix-p "/" program))
         (values nil "is not an absolute path"))
        (t (let ((problem (program-problem program "/")))
             (values (unless problem program) problem)))))

(defun resolved-argvs (argvs)
  "Each of ARGVS with its program, the first word, made the path RESOLVED-PROGRAM
gives it, so that the picker, whose PATH may be another, runs the same. Signals
PROGRAM-UNUSABLE when one of them has none."
  (loop for (program . arguments) in argvs
        collect (multiple-value-bind (path why) (resolved-program program)
                  (unless path (program-unusable program why))
                  (cons path arguments))))

(defun open-picker (kind prompt source action
                    &key actions flags paged (asked prompt))
  "Open orrery/picker on a request of KIND, \"rows\" or \"context\", under PROMPT:
SOURCE, ACTION and ACTIONS are argvs, FLAGS a list of JSON-OBJECTs and PAGED a
boolean. Refused, with nothing done, when a program cannot be found, naming ASKED,
what the picker was opened for; else any mode is left first, so that the picker
gets the keys."
  (with-programs (asked)
    (destructuring-bind ((noctalia) source action &optional actions)
        (resolved-argvs (list* '("noctalia") source action (and actions (list actions))))
      ;; a context row has a preview, which needs the wide panel: as
      ;; PICKER-PANEL-LINE (commands.lisp) says in shell text
      (let* ((previewed (equal kind "context"))
             (request (apply #'json-object
                             "kind" kind "prompt" prompt
                             "source" (coerce source 'vector)
                             "action" (coerce action 'vector)
                             (append (and previewed (list "preview" t))
                                     (and actions (list "actions" (coerce actions 'vector)))
                                     (and flags (list "flags" (coerce flags 'vector)))
                                     (and paged (list "paged" t))))))
        (leave-keymap)
        (spawn (list noctalia "msg" "panel-open"
                     (if previewed "orrery/picker:pick-preview" "orrery/picker:pick")
                     (encode-reply request)))))))

(defun pick-project (prompt &rest command)
  "Open the picker on the active projects: the ID of the one chosen is added to
the orrery COMMAND, words. With none to choose, say why instead."
  (if (orrery.projects:active-projects)
      (open-picker "rows" prompt
                   '("orrery" "--json" "available-projects")
                   (cons "orrery" command))
      (report-to-user (or (registry-trouble) "there are no active projects"))))

;;; Commands: each checks everything it can refuse for, then changes (ADR-006)

(defun require-active-project (id)
  "The active project with ID, or NIL after a refusal."
  (let ((project (orrery.projects:find-project id)))
    (cond ((null project)
           (refuse "orrery: no project has the ID ~S~@[; ~A~]." id (registry-trouble)))
          ((not (orrery.projects:project-active project))
           (refuse "orrery: project ~S is inactive." id))
          (t project))))

(defun enter-project-context (context id &optional name)
  "Make ID CONTEXT's project, name it NAME when one is given, and switch to it.
Refused before anything when no display can show it (CHECK-SWITCH). Then the record is
written: it alone can still refuse, and then nothing has changed. The caller has checked
NAME."
  (when (and (check-switch *wm*)
             (set-context-attributes context (project-patch id)))
    (when name
      (name-context *wm* context name))
    (switch-context context)))

(defun new-project-context (id name)
  "Make the trailing blank context one called NAME, of project ID, and switch to
it; refuse an empty name, or one any context has."
  (cond ((zerop (length name))
         (refuse "orrery: a new context needs a name."))
        ((find-context *wm* name)
         (refuse "orrery: a context already has the name ~S." name))
        (t (enter-project-context (trailing-context *wm*) id name))))

(defcommand associate-project-to ((context context) (id string))
  "Make the active project ID the project of CONTEXT, a context of the sequence,
in place of any it holds."
  (with-sequence-contexts ((target context))
    (when (require-active-project id)
      (set-context-attributes target (project-patch id)))))

(defcommand associate-project (&optional (id string nil))
  "Make the active project ID the project of the current context. Without an ID,
choose it in the picker: it goes to the context that was current when asked."
  (if id
      (associate-project-to (current-context) id)
      (pick-project "Associate a project" "associate-project-to"
                    (format nil "@~A" (context-id (current-context))))))

(defcommand clear-project ()
  "Remove the current context's project, keeping its other attributes."
  (set-context-attributes (current-context) (project-patch nil)))

(defun set-up-project (project)
  "Switch to PROJECT's own context, the one that has its name, as
SETUP-PROJECT-CONTEXT describes."
  (let* ((id (orrery.projects:project-id project))
         (name (orrery.projects:project-name project))
         (existing (find-context *wm* name)))
    (cond ((null existing) (new-project-context id name))
          ((not (sequence-context-p *wm* existing))
           (refuse "orrery: ~S is the name of ~A, outside the sequence."
                   name (overlay-description existing)))
          ((member (project-value existing) (list nil id) :test #'equal)
           (enter-project-context existing id))
          (t (refuse "orrery: context ~S already has the project ~S."
                     name (project-value existing))))))

(defcommand setup-project-context (&optional (id string nil))
  "Switch to the context named for the active project ID, making it, or giving an
unassociated one of that name the project. A context of that name which is a pad,
or holds another project, is refused. Without an ID, choose the project in the
picker."
  (if id
      (when-let ((project (require-active-project id)))
        (set-up-project project))
      (pick-project "Set up a project context" "setup-project-context")))

(defcommand visit-project (&optional (id string nil))
  "Choose in the picker among the contexts of the active project ID, or type the
name of a new one. Without an ID, choose the project first."
  (if id
      (when-let ((project (require-active-project id)))
        (open-picker "context"
                     (format nil "Visit ~A" (orrery.projects:project-name project))
                     (list "orrery" "--json" "project-contexts" id)
                     (list "orrery" "visit-project-context" id)))
      (pick-project "Visit a project" "visit-project")))

(defcommand create-project-context ((id string) (name string))
  "Make a context called NAME for the active project ID, and switch to it."
  (when (require-active-project id)
    (new-project-context id name)))

(defcommand visit-project-context ((id string) (choice string))
  "Switch to a context of the active project ID: CHOICE is @ and the ID of one of
its contexts, or else the name of a new one, taken as it stands, digits
included."
  (when (require-active-project id)
    (if (uiop:string-prefix-p "@" choice)
        ;; SWITCH-CONTEXT refuses one outside the sequence
        (if-let ((target (context-by-id *wm* (subseq choice 1))))
          (if (equal id (context-project-id target))
              (switch-context target)
              (refuse "orrery: context ~A is not of project ~S." choice id))
          (unresolved-context choice))
        (new-project-context id choice))))
