;;;; Snapshots: immutable through the public readers, published whole.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defun facts (project)
  (mapcar (lambda (reader) (funcall reader project))
          (list #'project-id #'project-name #'project-description #'project-root
                #'project-additional-roots #'project-active #'project-colour)))

(defun observe (snapshot)
  "Everything the readers answer about SNAPSHOT."
  (list (registry-generation snapshot)
        (mapcar #'facts (list-projects snapshot))
        (list-projects snapshot)
        (active-projects snapshot)
        (projects-for-path "~/p/f" snapshot)
        (related-projects "a" snapshot)
        (related-project-ids "a" snapshot)))

(defun scribble (value)
  "Overwrite every string and cons reachable in VALUE."
  (typecase value
    (string (fill value #\!))
    (cons (mapc #'scribble value)
          (fill value nil))))

(test changing-what-a-reader-returns-changes-nothing
  (let* ((inputs (list (copy-seq "a") (copy-seq "A thing") (copy-seq "~/p")
                       (copy-seq "~/q") (copy-seq "#abcdef") (copy-seq "b")))
         (snapshot
           (destructuring-bind (id description root extra colour other) inputs
             (declared (list id :description description :root root
                                :additional-roots (list extra) :colour colour
                                :related (list other))
                       '("b"))))
         (before (prin1-to-string (observe snapshot))))
    (scribble (observe snapshot))
    (scribble inputs)
    (is (equal before (prin1-to-string (observe snapshot))))
    (is (equal '("b") (related-project-ids "a" snapshot)))))

(test no-exported-name-is-a-setf-writer
  (do-external-symbols (symbol :orrery.projects)
    (is (not (fboundp `(setf ,symbol))) "~S can be set" symbol)))

(test a-new-handle-is-empty
  (let ((snapshot (registry-snapshot (make-registry))))
    (is (zerop (registry-generation snapshot)))
    (is (null (list-projects snapshot)))))

(test generations-increase-within-a-handle-and-handles-are-independent
  (let* ((one (make-registry))
         (other (make-registry))
         (first (progn (publish one '("a")) (registry-snapshot one))))
    (publish one '("b"))
    (is (= 1 (registry-generation first)))
    (is (= 2 (registry-generation (registry-snapshot one))))
    (is (equal '("a") (ids (list-projects first))))
    (is (equal '("b") (ids (list-projects (registry-snapshot one)))))
    (is (zerop (registry-generation (registry-snapshot other))))
    (signals error
      (orrery.projects::publish-snapshot first one))))

(test queries-default-to-the-default-handle
  (let ((*registry* (make-registry)))
    (publish *registry* '("a" :root "~/p" :related ("b")) '("b" :active nil))
    (is (= 1 (registry-generation (registry-snapshot))))
    (is (equal '("a" "b") (ids (list-projects))))
    (is (equal '("a") (ids (active-projects))))
    (is (equal "a" (project-id (find-project "a"))))
    (is (equal '("a") (ids (projects-for-path "~/p/f"))))
    (is (equal "a" (project-id (project-for-path "~/p"))))
    (is (equal '("b") (ids (related-projects "a"))))
    (is (equal '("b") (related-project-ids "a")))))
