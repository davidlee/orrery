;;;; Reloading the declaration file: a whole new registry and its exports, or
;;;; nothing.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(test a-valid-file-is-published-and-exported
  (with-site
    (declare-projects '("a" :related ("b")) '("b" :active nil))
    (let ((snapshot (reload-site)))
      (is (eq snapshot (registry-snapshot)))
      (is (= 1 (registry-generation snapshot)))
      (is (equal '("a" "b") (ids (list-projects snapshot))))
      (is (equal '("b") (related-project-ids "a" snapshot))))
    (is (equal '("projects.json" "projects.toml") (exported-names)))))

(test a-reload-replaces-everything-before-it
  (with-site
    (declare-projects '("a") '("b"))
    (reload-site)
    (declare-projects '("c"))
    (is (= 2 (registry-generation (reload-site))))
    (is (equal '("c") (published-ids)))
    (is (equal '("projects.json" "projects.toml") (exported-names)))
    (dolist (format '("json" "toml"))
      (let ((text (file-text (export-path format))))
        (is (search "\"c\"" text))
        (is (not (search "\"a\"" text)))))))

(test a-missing-file-is-reported-and-changes-nothing
  (with-site
    (flet ((missing-path ()
             (let ((condition (changes-nothing
                               (signalled missing-declarations-error (reload-site)))))
               (and condition (missing-declarations-error-path condition)))))
      (is (equal (site-path "projects.lisp") (missing-path)))
      (is (not (uiop:directory-exists-p (site-path "exports/"))))
      (declare-projects '("a"))
      (reload-site)
      (delete-file (native-pathname (site-path "projects.lisp")))
      (is (equal (site-path "projects.lisp") (missing-path))))))

(test an-empty-file-publishes-an-empty-registry
  (with-site
    (declare-projects '("a"))
    (reload-site)
    (declare-projects)
    (is (= 2 (registry-generation (reload-site))))
    (is (null (published-ids)))
    (is (not (search "\"a\"" (file-text (export-path "json")))))))

(defparameter *bad-files*
  '(("(define-project" reader-error)
    (")" reader-error)
    ("(error \"No.\")" simple-error)
    ("(funcall 'no-such-operator)" undefined-function)
    ("(define-project \"c\" :colour \"red\")" declaration-error)
    ("(define-project \"b\")" declaration-error)
    ("(define-project \"c\" :related '(\"nobody\"))" declaration-error))
  "Ends for a file that declares b, and what each signals.")

(test a-bad-file-changes-nothing
  (with-site
    (declare-projects '("a"))
    (reload-site)
    (loop for (end type) in *bad-files*
          do (write-file (site-path "projects.lisp")
                         (format nil "(define-project \"b\")~%~A" end))
             (let ((condition (changes-nothing (signalled error (reload-site)))))
               (is (typep condition type) "~S signalled ~S" end condition)))))

(test the-file-is-read-in-the-declaration-package
  (with-site
    (let ((*package* (find-package '#:keyword)))
      (write-file (site-path "projects.lisp")
                  "(define-project \"a\" :description (package-name *package*))
                   (in-package #:cl-user)")
      (reload-site)
      (is (equal "ORRERY.PROJECTS.DECLARATIONS"
                 (project-description (find-project "a"))))
      (is (eq (find-package '#:keyword) *package*)))))

(test files-are-utf-8-whatever-the-default
  (with-site
    (let ((text (with-code "caf" #xE9)))
      (declare-projects `("a" :description ,text))
      (let ((sb-ext:*default-external-format* :latin-1))
        (reload-site))
      (is (equal text (project-description (find-project "a"))))
      (dolist (format '("json" "toml"))
        (is (search text (file-text (export-path format))))))))

(test the-file-defaults-to-the-configuration-directory
  (with-site
    (let ((home (uiop:getenv "XDG_CONFIG_HOME")))
      (write-file (site-path "config/projects/projects.lisp") "(define-project \"a\")")
      (unwind-protect
           (progn
             (setf (uiop:getenv "XDG_CONFIG_HOME") (site-path "config"))
             (reload-projects))
        ;; UIOP takes an empty value for an unset one
        (setf (uiop:getenv "XDG_CONFIG_HOME") (or home ""))))
    (is (equal '("a") (published-ids)))))

(test a-reload-is-of-the-handle-it-names
  (with-site
    (declare-projects '("a"))
    (let ((other (make-registry)))
      (reload-site :registry other)
      (is (equal '("a") (ids (list-projects (registry-snapshot other)))))
      (is (null (published-ids))))))

(test a-discarded-candidate-leaves-nothing
  (with-site
    (declare-projects '("a"))
    (reload-site)
    (declare-projects '("b"))
    (changes-nothing
     (let ((candidate (prepare-site)))
       (is (< 2 (length (exported-names))))
       (discard-project-reload candidate)
       (discard-project-reload candidate)))))
