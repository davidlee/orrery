;;;; DEFINE-PROJECT, the builder it declares into and the validation of a whole
;;;; candidate.

(in-package #:orrery.projects)

(define-condition declaration-error (error)
  ((record :initarg :record :reader declaration-error-record
           :documentation "The ID, else the name, else the root, as declared.")
   (field :initarg :field :reader declaration-error-field)
   (problem :initarg :problem :reader declaration-error-problem)
   (other-record :initarg :other-record :initform nil
                 :reader declaration-error-other-record
                 :documentation "The record that already has the name or ID."))
  (:report (lambda (condition stream)
             (format stream "Project~@[ ~A~]~@[, ~(~A~)~]: ~A"
                     (declaration-error-record condition)
                     (declaration-error-field condition)
                     (declaration-error-problem condition)))))

(defstruct (entry (:copier nil) (:predicate nil))
  "A project as declared, before the whole candidate is validated."
  (label nil :read-only t)
  (project nil :read-only t)
  (related nil :read-only t))

;; The entries declared so far, newest first; bound only inside BUILD-SNAPSHOT,
;; so unbound means there is nothing to declare into.
(defvar *declarations*)

(defvar *record* nil
  "The label of the declaration being checked.")

(defun refuse (field problem &rest arguments)
  "Signal that FIELD of the declaration *RECORD* is bad."
  (error 'declaration-error :record *record* :field field
         :problem (apply #'format nil problem arguments)))

;;; Options

(defun list-of (predicate)
  "A predicate true of a proper list whose elements all satisfy PREDICATE."
  (lambda (value)
    (and (listp value)
         (null (cdr (last value)))
         (every predicate value))))

(defun path-designator-p (value)
  (typep value '(or string pathname)))

(defparameter *option-types*
  `((:id . ,#'stringp)
    (:name . ,#'stringp)
    (:description . ,#'stringp)
    (:root . ,#'path-designator-p)
    (:additional-roots . ,(list-of #'path-designator-p))
    (:active . ,(lambda (value) (typep value 'boolean)))
    (:colour . ,#'stringp)
    (:related . ,(list-of #'stringp)))
  "Each option of DEFINE-PROJECT and what its value must satisfy.")

(defun parse-options (options)
  "OPTIONS, checked for shape and types, as a plist of those given a value: NIL
is no value, except to :ACTIVE."
  (loop with seen = '()
        for (key . rest) on options by #'cddr
        for type = (cdr (assoc key *option-types*))
        for value = (first rest)
        do (cond ((not type) (refuse key "is not an option"))
                 ((member key seen) (refuse key "is given twice"))
                 ((not rest) (refuse key "has no value")))
           (push key seen)
        when (or value (eq key :active))
          append (if (funcall type value)
                     (list key value)
                     (refuse key "~S has the wrong type" value))))

(defun record-label (options)
  "What names the declaration OPTIONS to the user: the ID, else the name, else
the root, as declared."
  (loop for key in '(:id :name :root)
        thereis (second (member key options))))

;;; Fields

(defun checked-path (field path)
  (or (normalise-path path)
      (refuse field "~S is not a usable path" path)))

(defun checked-description (description)
  (if (encodable-p description)
      description
      (refuse :description "a surrogate has no place in UTF-8 text")))

(defun checked-id (id)
  (if (id-p id)
      id
      (refuse :id "an ID is 1 to ~D characters, none of them a control"
              +max-id-length+)))

(defun choose-name (explicit root id)
  "The name EXPLICIT gives, else one folded from ROOT's basename or from ID."
  (let ((name (if explicit
                  (ascii-downcase explicit)
                  (fold-name (or (root-basename root) id
                                 (refuse :name "a name or an ID is needed"))))))
    (if (name-p name)
        name
        (refuse :name "~S is not a name: a-z, 0-9, _ and -, with a letter or digit"
                name))))

(defun checked-colour (colour)
  (if (colour-p colour)
      (ascii-downcase colour)
      (refuse :colour "~S is not #RRGGBB" colour)))

(defun project-from (options)
  "The project that the parsed OPTIONS describe."
  (destructuring-bind (&key id name description root additional-roots
                            (active t) colour &allow-other-keys)
      options
    (let* ((root (and root (checked-path :root root)))
           (additional (mapcar (lambda (path) (checked-path :additional-roots path))
                               additional-roots))
           (id (and id (checked-id id)))
           (name (choose-name name root id)))
      (make-project :id (or id (checked-id name))
                    :name name
                    :description (and description (checked-description description))
                    :root root
                    :additional-roots (remove root
                                              (remove-duplicates additional
                                                                 :test #'string=
                                                                 :from-end t)
                                              :test #'equal)
                    :active active
                    :colour (and colour (checked-colour colour))))))

(defun define-project (&rest options)
  "Declare a project in the registry being built: an optional ID string, then
:ID :NAME :DESCRIPTION :ROOT :ADDITIONAL-ROOTS :ACTIVE :COLOUR and :RELATED."
  (let* ((options (if (stringp (first options)) (cons :id options) options))
         (*record* (record-label options)))
    (unless (boundp '*declarations*)
      (refuse nil "DEFINE-PROJECT declares only while a registry is being built"))
    (let ((given (parse-options options)))
      (push (make-entry :label *record*
                        :project (project-from given)
                        :related (detached (getf given :related)))
            *declarations*)))
  (values))

;;; The whole candidate

(defun check-unique (entries field reader)
  "Signal when two of ENTRIES have projects that READER answers alike."
  (let ((seen (make-hash-table :test 'equal)))
    (dolist (entry entries)
      (let* ((key (funcall reader (entry-project entry)))
             (earlier (gethash key seen)))
        (when earlier
          (error 'declaration-error
                 :record (entry-label entry)
                 :other-record (entry-label earlier)
                 :field field
                 :problem (format nil "~S is also that of project ~A"
                                  key (entry-label earlier))))
        (setf (gethash key seen) entry)))))

(defun declared-id (entry)
  (%project-id (entry-project entry)))

(defun check-related (entries)
  "Signal when a relation names its own project or no declared one."
  (let ((ids (mapcar #'declared-id entries)))
    (dolist (entry entries)
      (let ((*record* (entry-label entry)))
        (dolist (other (entry-related entry))
          (cond ((string= other (declared-id entry))
                 (refuse :related "~S is the project itself" other))
                ((not (member other ids :test #'string=))
                 (refuse :related "~S is no declared project" other))))))))

(defun adjacency (entries)
  "A table from each ID to those of its neighbours, in declaration order: a
relation declared on either side holds for both."
  (let ((table (make-hash-table :test 'equal)))
    (flet ((names-p (from to)
             (member (declared-id to) (entry-related from) :test #'string=)))
      (dolist (one entries table)
        (setf (gethash (declared-id one) table)
              (loop for other in entries
                    when (or (names-p one other) (names-p other one))
                      collect (declared-id other)))))))

(defun build-snapshot (thunk generation)
  "The snapshot, of GENERATION, of the projects that THUNK declares; signals
DECLARATION-ERROR when one of them, or the whole, is bad."
  (let ((*declarations* '()))
    (funcall thunk)
    (let ((entries (reverse *declarations*)))
      (check-unique entries :name #'%project-name)
      (check-unique entries :id #'%project-id)
      (check-related entries)
      (make-snapshot generation
                     (mapcar #'entry-project entries)
                     (adjacency entries)))))
