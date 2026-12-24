;;;; Publication: whole snapshots to readers, one winner between rivals, and
;;;; what is left when a replacement fails.

(in-package #:orrery.projects/tests)
(in-suite :projects)

;;; Threads. A test's bindings are not seen by the threads it starts, so each
;;; is given its registry and paths.

(defvar *load-hook*)

(defun run-load-hook ()
  "For a declaration file to call: what the test does while the file loads."
  (funcall *load-hook*))

(defun result-of (thread)
  "THREAD's value; an error when it fails or has not ended within the deadline."
  (sb-thread:join-thread thread :timeout 10))

(defun wait-until (predicate)
  "Return once PREDICATE is true; an error when the deadline passes first."
  (loop repeat 1000
        when (funcall predicate) return t
        do (sleep 0.01)
        finally (error "The awaited condition never came.")))

(defun await (semaphore)
  (or (sb-thread:wait-on-semaphore semaphore :timeout 10)
      (error "~A was never signalled." semaphore)))

;;; Readers and rivals

(test readers-see-the-old-registry-whole-and-then-the-new
  (with-site
    (declare-projects '("old-a") '("old-b"))
    (reload-site)
    (write-declarations '(define-project "new-a") '(run-load-hook)
                        '(define-project "new-b"))
    (let* ((half-loaded (sb-thread:make-semaphore))
           (released (sb-thread:make-semaphore))
           (options (list* :registry *registry* (reload-options)))
           (preparation (sb-thread:make-thread
                         (lambda ()
                           (let ((*load-hook* (lambda ()
                                                (sb-thread:signal-semaphore half-loaded)
                                                (await released))))
                             (apply #'prepare-project-reload options))))))
      (await half-loaded)
      (is (equal '("old-a" "old-b") (published-ids)))
      (sb-thread:signal-semaphore released)
      (let ((candidate (result-of preparation)))
        (is (equal '("old-a" "old-b") (published-ids)))
        (is (= 1 (registry-generation (registry-snapshot))))
        (is (eq (commit-project-reload candidate) (registry-snapshot)))
        (is (equal '("new-a" "new-b") (published-ids)))
        (is (= 2 (registry-generation (registry-snapshot))))))))

(test a-rival-may-publish-while-the-file-loads
  (with-site
    (write-file (site-path "rival.lisp") "(define-project \"rival\")")
    (write-declarations '(define-project "late") '(run-load-hook))
    ;; on one thread, so that a lock held around the load would be taken twice
    (let ((candidate (let ((*load-hook* (lambda ()
                                          (reload-site :file (site-path "rival.lisp")))))
                       (prepare-site))))
      (is (equal '("rival") (published-ids)))
      (signals superseded-error (commit-project-reload candidate))
      (is (equal '("rival") (published-ids))))))

(test a-superseded-candidate-replaces-nothing
  (with-site
    (declare-projects '("stale"))
    (let ((stale (prepare-site)))
      (declare-projects '("fresh"))
      (reload-site)
      (let* ((json (file-text (export-path "json")))
             (toml (file-text (export-path "toml")))
             (condition (signalled superseded-error (commit-project-reload stale))))
        (is (equal '(0 1) (and condition
                               (list (superseded-error-base condition)
                                     (superseded-error-current condition)))))
        (is (equal (list (registry-snapshot) '("projects.json" "projects.toml") json toml)
                   (site-state)))
        (is (equal '("fresh") (published-ids)))))))

(test a-superseded-export-replaces-nothing
  (with-site
    (publish *registry* '("stale"))
    (write-file (export-path "json") "untouched")
    (let* ((options (list* :registry *registry* (export-options)))
           ;; holding the mutex stops the export between staging and the check
           (export (bt2:with-lock-held
                       ((orrery.projects::%registry-commit-mutex *registry*))
                     (prog1 (sb-thread:make-thread
                             (lambda ()
                               (signalled superseded-error
                                 (apply #'export-projects options))))
                       (wait-until (lambda () (rest (exported-names))))
                       (publish *registry* '("fresh"))))))
      (is (typep (result-of export) 'superseded-error))
      (is (equal '("projects.json") (exported-names)))
      (is (equal "untouched" (file-text (export-path "json")))))))

;;; Which files are written

(test an-export-writes-the-published-registry-and-publishes-nothing
  (with-site
    (publish *registry* '("a"))
    (let ((snapshot (registry-snapshot)))
      (is (eq snapshot (export-site)))
      (is (eq snapshot (registry-snapshot)))
      (is (= 1 (registry-generation snapshot))))
    (dolist (format '("json" "toml"))
      (is (search "\"a\"" (file-text (export-path format)))))))

(test a-format-without-a-path-is-not-written
  (dolist (write (list #'reload-site #'export-site
                       (lambda (&rest options)
                         (commit-project-reload (apply #'prepare-site options)))))
    (loop for (options names) in '(((:toml-path nil) ("projects.json"))
                                   ((:json-path nil) ("projects.toml"))
                                   ((:json-path nil :toml-path nil) ()))
          do (with-site
               (declare-projects '("a"))
               (apply write options)
               (is (equal names (exported-names))))))
  (with-site
    (declare-projects '("a"))
    (reload-projects :file (site-path "projects.lisp"))
    (export-projects)
    (is (null (exported-names)))))

(test a-destination-is-literal-and-needs-no-type
  (with-site
    (declare-projects '("a"))
    (let ((bare (site-path "exports/bare"))
          (odd (site-path "exports/a[b]*c/d?.json")))
      (reload-site :toml-path bare :json-path (native-pathname odd))
      (is (search "\"a\"" (file-text bare)))
      (is (search "\"a\"" (file-text odd))))))

(test coincident-destinations-are-refused-before-staging
  (with-site
    (declare-projects '("a"))
    (let ((options (list :toml-path (site-path "exports/./same")
                         :json-path (site-path "other/../exports//same"))))
      (dolist (write (list #'reload-site #'export-site))
        (changes-nothing (signals error (apply write options)))
        (is (not (uiop:directory-exists-p (site-path "exports/"))))))))

(test a-destination-that-is-the-declaration-file-is-refused
  ;; rejects: a reload that writes an export over the only copy of the
  ;; declarations, or that loads or stages before it looks
  (with-site
    (let ((declarations (site-path "projects.lisp"))
          (contents "(error \"The file was loaded.\")"))
      (write-file declarations contents)
      (dolist (options (list (list :json-path (site-path "exports/../projects.lisp"))
                             (list :toml-path (site-path "./projects.lisp"))))
        (dolist (reload (list #'prepare-site #'reload-site))
          (let ((condition (changes-nothing
                            (signalled error (apply reload options)))))
            (is (search declarations (princ-to-string condition))
                "~S signalled ~A" options condition))
          (is (equal contents (file-text declarations)))
          (is (not (uiop:directory-exists-p (site-path "exports/")))))))))

(test an-unusable-destination-is-refused
  (with-site
    (declare-projects '("a"))
    (changes-nothing (signals error (reload-site :json-path "")))))

;;; A candidate is spent once

(defun refused-as-spent-p (candidate)
  "True when committing CANDIDATE is refused as the caller's mistake, not for a
failure on the way."
  (typep (signalled error (commit-project-reload candidate)) 'simple-error))

(test a-candidate-is-committed-or-discarded-once
  (dolist (spend (list #'commit-project-reload #'discard-project-reload))
    ;; without exports, no lost file would stop a second commit
    (dolist (options '(() (:json-path nil :toml-path nil)))
      (with-site
        (declare-projects '("a"))
        (let ((candidate (apply #'prepare-site options)))
          (funcall spend candidate)
          (is-true (changes-nothing (refused-as-spent-p candidate)))
          (changes-nothing (discard-project-reload candidate)))))))

(test a-discard-does-not-disturb-a-commit-under-way
  (with-site
    (declare-projects '("a"))
    (let* ((candidate (prepare-site))
           ;; holding the mutex stops the commit once the candidate is its own
           (commit (bt2:with-lock-held
                       ((orrery.projects::%registry-commit-mutex *registry*))
                     (prog1 (sb-thread:make-thread
                             (lambda () (commit-project-reload candidate)))
                       (wait-until (lambda ()
                                     (orrery.projects::candidate-spent candidate)))
                       (discard-project-reload candidate)))))
      (is (eq (result-of commit) (registry-snapshot)))
      (is (equal '("projects.json" "projects.toml") (exported-names))))))

;;; Failure

(defun block-export (format)
  "Put a directory where the export in FORMAT goes: it can be staged, but its
replacement fails."
  (ensure-directories-exist (native-pathname (export-path format) :directory t)))

(defun unblock-export (format)
  (uiop:delete-empty-directory (native-pathname (export-path format) :directory t)))

(defun failure-report (condition)
  "The destination that failed and those replaced before it, as CONDITION tells."
  (and condition
       (typep (replacement-error-cause condition) 'error)
       (list (replacement-error-destination condition)
             (replacement-error-replaced condition))))

(defun check-repair (ids)
  "Check that a reload now publishes IDS and writes both exports."
  (reload-site)
  (is (equal ids (published-ids)))
  (is (equal '("projects.json" "projects.toml") (exported-names)))
  (dolist (format '("json" "toml"))
    (is (search (first ids) (file-text (export-path format))))))

(test a-failure-of-the-first-replacement-changes-nothing
  (with-site
    (declare-projects '("old"))
    (reload-site :toml-path nil)
    (declare-projects '("new"))
    (block-export "toml")
    (is (equal (list (export-path "toml") '())
               (failure-report
                (changes-nothing (signalled replacement-error (reload-site))))))
    (unblock-export "toml")
    (check-repair '("new"))))

(test a-failure-of-the-last-replacement-keeps-the-registry
  (with-site
    (declare-projects '("old"))
    (let ((snapshot (reload-site :json-path nil)))
      (declare-projects '("new"))
      (block-export "json")
      (is (equal (list (export-path "json") (list (export-path "toml")))
                 (failure-report (signalled replacement-error (reload-site)))))
      (is (eq snapshot (registry-snapshot)))
      (is (equal '("projects.toml") (exported-names)))
      ;; the file replaced is whole, and ahead of the registry
      (is (search "new" (file-text (export-path "toml"))))
      (unblock-export "json")
      (check-repair '("new")))))

(test an-export-reports-a-failed-replacement
  (with-site
    (publish *registry* '("a"))
    (block-export "json")
    (is (equal (list (export-path "json") (list (export-path "toml")))
               (failure-report (signalled replacement-error (export-site)))))
    (is (equal '("projects.toml") (exported-names)))))

(test a-failure-to-stage-changes-nothing
  (with-site
    (declare-projects '("old"))
    (reload-site)
    (declare-projects '("new"))
    ;; a file where the directory should be: TOML is staged, JSON cannot be
    (let ((path (site-path "projects.lisp/projects.json")))
      (changes-nothing (signals error (reload-site :json-path path)))
      (changes-nothing (signals error (export-site :json-path path))))))

(test an-abandoned-reload-leaves-no-staged-file
  (with-site
    (declare-projects '("a"))
    (changes-nothing
     (catch 'abandoned
       (let ((candidate (prepare-site)))
         (unwind-protect (throw 'abandoned nil)
           (discard-project-reload candidate)))))
    (block-export "toml")
    (changes-nothing
     (catch 'abandoned
       (handler-bind ((error (lambda (condition) (throw 'abandoned condition))))
         (reload-site))))))

(test a-failure-is-signalled-once-everything-is-released
  ;; a handler, or a debugger, may stay in the signal for as long as it likes
  (with-site
    (declare-projects '("a"))
    (block-export "json")
    (let ((names :unsignalled))
      (signals replacement-error
        (handler-bind ((replacement-error
                         (lambda (condition)
                           (declare (ignore condition))
                           (setf names (exported-names))
                           (reload-site :json-path nil))))
          (reload-site)))
      (is (equal '("projects.toml") names))
      (is (equal '("a") (published-ids))))))
