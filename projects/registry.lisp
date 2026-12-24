;;;; The registry handle, its immutable snapshots and the queries on them.

(in-package #:orrery.projects)

(defstruct (project-snapshot (:constructor %make-snapshot) (:conc-name %snapshot-)
                             (:copier nil) (:predicate nil))
  "One whole generation of declared projects."
  (generation 0 :read-only t)
  ;; in declaration order
  (projects '() :read-only t)
  ;; ID to project, and ID to the IDs of its neighbours in declaration order
  (by-id (make-hash-table :test 'equal) :read-only t)
  (related (make-hash-table :test 'equal) :read-only t))

(defun make-snapshot (generation projects related)
  "The snapshot of PROJECTS, whose neighbours the table RELATED holds by ID."
  (let ((by-id (make-hash-table :test 'equal)))
    (dolist (project projects)
      (setf (gethash (%project-id project) by-id) project))
    (%make-snapshot :generation generation :projects projects
                    :by-id by-id :related related)))

(defstruct (registry (:constructor make-registry ()) (:conc-name %registry-)
                     (:copier nil) (:predicate nil))
  "A handle on the last published snapshot. MAKE-REGISTRY makes an empty one."
  (snapshot (%make-snapshot))
  (lock (bt2:make-lock :name "project snapshot") :read-only t)
  ;; held while a candidate is installed or exports are replaced
  (commit-mutex (bt2:make-lock :name "project commit") :read-only t))

(defvar *registry* (make-registry)
  "The registry a caller uses when it names no other.")

(defun registry-snapshot (&optional (registry *registry*))
  "REGISTRY's published snapshot."
  (bt2:with-lock-held ((%registry-lock registry))
    (%registry-snapshot registry)))

(defun registry-generation (snapshot)
  "SNAPSHOT's generation: it grows with each publication in a handle."
  (%snapshot-generation snapshot))

(defun publish-snapshot (snapshot registry)
  "Make SNAPSHOT, of a later generation, REGISTRY's published one."
  (bt2:with-lock-held ((%registry-lock registry))
    (assert (> (%snapshot-generation snapshot)
               (%snapshot-generation (%registry-snapshot registry)))
            () "A snapshot must be newer than the published one.")
    (setf (%registry-snapshot registry) snapshot)))

;;; Queries

(defun list-projects (&optional (snapshot (registry-snapshot)))
  "Every project, in declaration order."
  (copy-list (%snapshot-projects snapshot)))

(defun active-projects (&optional (snapshot (registry-snapshot)))
  "The active projects, in declaration order."
  (remove-if-not #'%project-active (list-projects snapshot)))

(defun find-project (id &optional (snapshot (registry-snapshot)))
  "The project with ID, or NIL."
  (values (gethash id (%snapshot-by-id snapshot))))

(defun match-length (project path)
  "The length of PROJECT's longest root containing PATH, or NIL."
  (let ((lengths (loop for root in (project-roots project)
                       when (contains-p root path)
                         collect (length root))))
    (and lengths (reduce #'max lengths))))

(defun projects-for-path (path &optional (snapshot (registry-snapshot)))
  "The projects with a root containing PATH, the longest such root first and
declaration order between equals."
  (let ((path (or (normalise-path path)
                  (error "~S is not a usable path." path))))
    (mapcar #'cdr
            (stable-sort (loop for project in (%snapshot-projects snapshot)
                               for length = (match-length project path)
                               when length collect (cons length project))
                         #'> :key #'car))))

(defun project-for-path (path &optional (snapshot (registry-snapshot)))
  "The most specific project containing PATH, or NIL."
  (first (projects-for-path path snapshot)))

(defun related-project-ids (id &optional (snapshot (registry-snapshot)))
  "The IDs of the projects directly related to ID, in declaration order."
  (detached (values (gethash id (%snapshot-related snapshot)))))

(defun related-projects (id &optional (snapshot (registry-snapshot)))
  "The projects directly related to ID, in declaration order."
  (mapcar (lambda (other) (find-project other snapshot))
          (related-project-ids id snapshot)))
