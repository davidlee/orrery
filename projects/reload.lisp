;;;; Publication: the declaration file becomes a candidate, a whole snapshot with
;;;; its exports staged, and the candidate becomes the registry's snapshot.

(in-package #:orrery.projects)

(define-condition missing-declarations-error (error)
  ((path :initarg :path :reader missing-declarations-error-path))
  (:report (lambda (condition stream)
             (format stream "There is no declaration file at ~A."
                     (missing-declarations-error-path condition)))))

(define-condition superseded-error (error)
  ((base :initarg :base :reader superseded-error-base
         :documentation "The generation the work started from.")
   (current :initarg :current :reader superseded-error-current))
  (:report (lambda (condition stream)
             (format stream "Generation ~D of the registry was published since ~
                             this work started from generation ~D."
                     (superseded-error-current condition)
                     (superseded-error-base condition)))))

(defstruct (candidate (:copier nil) (:predicate nil))
  "A snapshot to publish in REGISTRY if generation BASE is still the current one,
and the staged FILES that go with it."
  (registry nil :read-only t)
  (base nil :read-only t)
  (snapshot nil :read-only t)
  (files nil :read-only t)
  (spent nil))

;;; Preparation: no lock is held

(defun export-writers (json-path toml-path &optional file)
  "The (destination . writer) of each format that has a path, in the order of their
replacement: JSON, the older format, last. An error when two of the destinations
and FILE, the declaration file if given, are one path."
  (let* ((writers (loop for (path . writer) in `((,toml-path . ,#'write-toml)
                                                 (,json-path . ,#'write-json))
                        when path collect (cons (usable-path path) writer)))
         (paths (append (and file (list (usable-path file))) (mapcar #'car writers)))
         (shared (find-if (lambda (path) (< 1 (count path paths :test #'string=)))
                          paths)))
    (when shared
      (error "~A is named twice: the declaration file and each export need a ~
              path of their own."
             shared))
    writers))

(defun declarations-file ()
  "The user's declaration file."
  (uiop:xdg-config-home "projects/projects.lisp"))

(defun load-declarations (file)
  "Load FILE in the package for declarations."
  (let ((path (usable-path file))
        (*package* (find-package '#:orrery.projects.declarations)))
    (or (load (native-pathname path) :if-does-not-exist nil :external-format :utf-8)
        (error 'missing-declarations-error :path path))))

(defun prepare-project-reload (&key (registry *registry*)
                                 (file (declarations-file))
                                 json-path toml-path)
  "A candidate made from the declarations in FILE, with an export staged beside
each path given. The caller must commit or discard it, once. An error, such as
MISSING-DECLARATIONS-ERROR or DECLARATION-ERROR, leaves nothing behind."
  (let* ((base (registry-generation (registry-snapshot registry)))
         (writers (export-writers json-path toml-path file))
         (snapshot (build-snapshot (lambda () (load-declarations file)) (1+ base))))
    (make-candidate :registry registry :base base :snapshot snapshot
                    :files (stage-files writers snapshot))))

;;; Commit

(defun check-current (registry base)
  "Signal unless BASE is still REGISTRY's generation."
  (let ((current (registry-generation (registry-snapshot registry))))
    (unless (= base current)
      (error 'superseded-error :base base :current current))))

(defun install (files registry base &optional snapshot)
  "Replace the destinations of the staged FILES and then publish SNAPSHOT, if
given, in REGISTRY, all provided that BASE is still its generation. No staged file
is left. An error is signalled only after that and with the commit mutex free, so
that no handler or debugger runs while others wait for it."
  (handler-case
      (unwind-protect
           (bt2:with-lock-held ((%registry-commit-mutex registry))
             (check-current registry base)
             (replace-destinations files)
             (when snapshot (publish-snapshot snapshot registry)))
        (remove-staged files))
    (error (condition) (error condition))))

(defun claim (candidate)
  "True for the first caller only: CANDIDATE is then its to commit or discard."
  (null (sb-ext:compare-and-swap (candidate-spent candidate) nil t)))

(defun commit-project-reload (candidate)
  "Replace the exports of CANDIDATE, publish its snapshot and return that. Signals
SUPERSEDED-ERROR, with nothing replaced, when another was published since it was
prepared, and REPLACEMENT-ERROR when an export cannot be replaced: the registry
then keeps its snapshot. However it ends, CANDIDATE is spent."
  (unless (claim candidate)
    (error "This candidate has already been committed or discarded."))
  (install (candidate-files candidate) (candidate-registry candidate)
           (candidate-base candidate) (candidate-snapshot candidate)))

(defun discard-project-reload (candidate)
  "Remove what CANDIDATE staged. Does nothing to a candidate already spent, so it
is always safe as an unwind's cleanup."
  (when (claim candidate)
    (remove-staged (candidate-files candidate)))
  (values))

(defun reload-projects (&rest options &key registry file json-path toml-path)
  "Prepare a candidate as PREPARE-PROJECT-RELOAD does with OPTIONS, commit it and
return the snapshot published. Each half cleans up after itself."
  (declare (ignore registry file json-path toml-path))
  (commit-project-reload (apply #'prepare-project-reload options)))

(defun export-projects (&key (registry *registry*) json-path toml-path)
  "Write REGISTRY's published snapshot to each path given, publish nothing and
return that snapshot. Signals as COMMIT-PROJECT-RELOAD does."
  (let ((snapshot (registry-snapshot registry)))
    (install (stage-files (export-writers json-path toml-path) snapshot)
             registry (registry-generation snapshot))
    snapshot))
