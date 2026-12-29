;;;; The shared project library's packages (SL-053 design § Shared registry,
;;;; declarations and resolution). It knows nothing of the window manager.

(defpackage #:orrery.projects
  (:use #:cl)
  (:export
   ;; the handle and its snapshots
   #:make-registry #:*registry* #:registry-snapshot #:registry-generation
   ;; queries
   #:list-projects #:active-projects #:find-project
   #:projects-for-path #:project-for-path #:resolve-project
   #:related-projects #:related-project-ids
   ;; a project
   #:project-id #:project-name #:project-description #:project-root
   #:project-additional-roots #:project-active #:project-colour
   ;; declarations
   #:define-project
   #:declaration-error #:declaration-error-record #:declaration-error-field
   #:declaration-error-problem #:declaration-error-other-record
   ;; reloading and exporting
   #:reload-projects #:prepare-project-reload #:commit-project-reload
   #:discard-project-reload #:export-projects
   #:missing-declarations-error #:missing-declarations-error-path
   #:superseded-error #:superseded-error-base #:superseded-error-current
   #:replacement-error #:replacement-error-destination
   #:replacement-error-replaced #:replacement-error-cause
   ;; the command
   #:print-project-for #:main
   ;; paths
   #:declarations-file #:native-pathname #:usable-path #:path-below)
  (:documentation
   "Declared projects: their identity, roots and direct relations, held as
immutable snapshots in a registry handle."))

(defpackage #:orrery.projects.declarations
  (:use #:cl)
  (:import-from #:orrery.projects #:define-project)
  (:documentation "The package a declaration file is read in."))
