;;;; Building snapshots from declarations written as data, and a site: a
;;;; directory of its own with a declaration file and that file's exports.

(in-package #:orrery.projects/tests)

(defun snapshot-of (generation declarations)
  (orrery.projects::build-snapshot
   (lambda ()
     (dolist (arguments declarations)
       (apply #'define-project arguments)))
   generation))

(defun declared (&rest declarations)
  "A snapshot of DECLARATIONS, each a DEFINE-PROJECT argument list."
  (snapshot-of 1 declarations))

(defun publish (registry &rest declarations)
  "Publish DECLARATIONS as REGISTRY's next snapshot."
  (orrery.projects::publish-snapshot
   (snapshot-of (1+ (registry-generation (registry-snapshot registry)))
                declarations)
   registry))

(defun only-project (&rest arguments)
  "The project that DEFINE-PROJECT makes of ARGUMENTS."
  (first (list-projects (declared arguments))))

(defmacro signalled (type form)
  "The condition of TYPE that FORM signals, or NIL when it signals none."
  `(handler-case (progn ,form nil)
     (,type (condition) condition)))

(defun refusal (&rest declarations)
  "The declaration error that DECLARATIONS signal, or NIL when they are accepted."
  (signalled declaration-error (apply #'declared declarations)))

(defun ids (projects)
  (mapcar #'project-id projects))

(defun home-path (&optional relative)
  "RELATIVE, or nothing, below the home directory, as text."
  (format nil "~A~@[/~A~]"
          (string-right-trim "/" (uiop:native-namestring (user-homedir-pathname)))
          relative))

(defun with-code (string code)
  "STRING followed by the character numbered CODE."
  (format nil "~A~C" string (code-char code)))

;;; Files

(defun call-with-temporary-directory (function)
  (let ((directory (native-pathname
                    (format nil "~Aorrery-projects-~36R"
                            (uiop:native-namestring (uiop:temporary-directory))
                            (random (expt 2 64) (make-random-state t)))
                    :directory t)))
    (ensure-directories-exist directory)
    (unwind-protect (funcall function directory)
      (uiop:delete-directory-tree directory :validate t))))

(defmacro with-temporary-directory ((directory) &body body)
  "Run BODY with DIRECTORY bound to the pathname of a new, empty directory, which
is deleted afterwards."
  `(call-with-temporary-directory (lambda (,directory) ,@body)))

(defun path-in (directory relative)
  "The literal path of RELATIVE below DIRECTORY."
  (uiop:strcat (uiop:native-namestring directory) relative))

(defun write-file (path text)
  "Make TEXT, as UTF-8, the whole of the file at PATH."
  (with-open-file (stream (ensure-directories-exist (native-pathname path))
                          :direction :output :if-exists :supersede
                          :external-format :utf-8)
    (write-string text stream)))

(defun file-text (path)
  "The text of the file at PATH, or NIL when there is no file."
  (let ((file (uiop:file-exists-p (native-pathname path))))
    (and file (uiop:read-file-string file :external-format :utf-8))))

;;; A site

(defvar *site*)

(defmacro with-site (&body body)
  "Run BODY in a new site, with a new handle as the default registry."
  `(with-temporary-directory (*site*)
     (let ((*registry* (make-registry)))
       ,@body)))

(defun site-path (relative)
  (path-in *site* relative))

(defun export-path (format)
  (site-path (uiop:strcat "exports/projects." format)))

(defun write-declarations (&rest forms)
  "Make FORMS the site's declaration file."
  (write-file (site-path "projects.lisp")
              (with-standard-io-syntax
                (let ((*package* (find-package '#:orrery.projects.declarations)))
                  (format nil "~{~S~%~}" forms)))))

(defun declare-projects (&rest declarations)
  "Make the site's declaration file declare DECLARATIONS, each a DEFINE-PROJECT
argument list."
  (apply #'write-declarations
         (loop for arguments in declarations
               collect `(apply #'define-project ',arguments))))

(defun export-options ()
  (list :json-path (export-path "json") :toml-path (export-path "toml")))

(defun reload-options ()
  (list* :file (site-path "projects.lisp") (export-options)))

(defun reload-site (&rest options)
  "RELOAD-PROJECTS from the site's file to its exports, but for OPTIONS."
  (apply #'reload-projects (append options (reload-options))))

(defun prepare-site (&rest options)
  "PREPARE-PROJECT-RELOAD from the site's file to its exports, but for OPTIONS."
  (apply #'prepare-project-reload (append options (reload-options))))

(defun export-site (&rest options)
  "EXPORT-PROJECTS to the site's exports, but for OPTIONS."
  (apply #'export-projects (append options (export-options))))

(defun published-ids ()
  (ids (list-projects)))

(defun exported-names ()
  "The names of the files in the exports' directory, staged ones included."
  (sort (mapcar #'file-namestring
                (uiop:directory-files (native-pathname (site-path "exports/"))))
        #'string<))

(defun site-state ()
  "All that a reload may change: the snapshot, the exports and what lies beside
them."
  (list (registry-snapshot) (exported-names)
        (file-text (export-path "json")) (file-text (export-path "toml"))))

(defmacro changes-nothing (form)
  "Check that FORM leaves the site's state as it was; answer FORM's value."
  (let ((before (gensym "BEFORE")))
    `(let ((,before (site-state)))
       (prog1 ,form
         (is (equal ,before (site-state)))))))
