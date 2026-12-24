;;;; DEFINE-PROJECT: the forms it accepts, the identity it derives and the
;;;; declarations it refuses.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defun identity-of (&rest arguments)
  (let ((project (apply #'only-project arguments)))
    (list (project-id project) (project-name project))))

(test name-and-id-default-to-the-root-basename
  (is (equal '("orrery" "orrery") (identity-of :root "~/dev/orrery")))
  (is (equal '("my_proj-v2" "my_proj-v2") (identity-of :root "~/dev/My.Proj v2/")))
  (is (equal '("caf-" "caf-")
             (identity-of :root (format nil "~~/CAF~C" (code-char #xC9)))))
  (is (equal '("caf-" "caf-") (identity-of :root (format nil "~~/caf~C" (code-char #xE9))))))

(test an-explicit-name-is-lowercased-and-names-the-id
  (is (equal '("acme-site" "acme-site")
             (identity-of :root "~/clients/acme/site" :name "Acme-Site"))))

(test an-explicit-id-is-kept-whatever-the-name-or-root
  (is (equal '("Existing ID" "new-name")
             (identity-of "Existing ID" :root "~/dev/renamed" :name "new-name")))
  (is (equal '("Existing ID" "moved") (identity-of :id "Existing ID" :root "~/moved")))
  (let ((longest (make-string 256 :initial-element #\i)))
    (is (equal longest (first (identity-of longest :name "n"))))))

(test a-rootless-project-takes-its-name-from-its-name-or-id
  (let ((project (only-project "remote-only" :active nil)))
    (is (equal "remote-only" (project-name project)))
    (is (null (project-root project)))
    (is (not (project-active project))))
  (is (project-active (only-project "remote-only")))
  (is (equal '("Remote.Only" "remote_only") (identity-of "Remote.Only")))
  (is (equal '("x" "x") (identity-of :name "X"))))

(test the-filesystem-root-needs-a-name-or-an-id
  (is (equal '("all" "all") (identity-of :root "/" :name "all")))
  (is (equal '("Every" "every") (identity-of :root "/" :id "Every"))))

(test optional-fields
  (let ((project (only-project :root "~/p" :description "A thing" :colour "#AaBbCc"
                               :additional-roots '("~/q"))))
    (is (equal "A thing" (project-description project)))
    (is (equal "#aabbcc" (project-colour project)))
    (is (equal (list (home-path "q")) (project-additional-roots project)))
    (is (project-active project)))
  (let ((project (only-project :root "~/p" :active nil)))
    (is (equal (home-path "p") (project-root project)))
    (is (not (project-active project)))))

(test an-option-given-as-nil-is-absent
  (let ((project (only-project :root "~/p" :id nil :name nil :description nil
                               :colour nil :additional-roots nil :related nil)))
    (is (equal "p" (project-id project)))
    (is (null (project-description project)))
    (is (null (project-colour project)))))

(defparameter *bad-declarations*
  ;; (declarations record field)
  `(;; shape
    (((:root "a" :bogus 1)) "a" :bogus)
    (((:name "a" :name "b")) "a" :name)
    (((:name "a" :root)) "a" :root)
    ((("a" "b" 1)) "a" "b")
    (((5 :name "a")) "a" 5)
    ((("a" :id "b")) "a" :id)
    ((("a" :id nil)) "a" :id)
    ;; types
    (((:id 5 :name "a")) 5 :id)
    (((:name a)) a :name)
    (((:name "a" :description 5)) "a" :description)
    (((:root 5)) 5 :root)
    (((:name "a" :additional-roots "~/x")) "a" :additional-roots)
    (((:name "a" :additional-roots (5))) "a" :additional-roots)
    (((:name "a" :active "yes")) "a" :active)
    (((:name "a" :colour 5)) "a" :colour)
    (((:name "a" :related "b")) "a" :related)
    (((:name "a" :related (5))) "a" :related)
    (((:name "a" :related ("b" . "c"))) "a" :related)
    ;; identity
    ((("" :name "a")) "" :id)
    (((:id "x" :name "")) "x" :name)
    (((:id ,(with-code "a" 10) :name "a")) ,(with-code "a" 10) :id)
    (((:id ,(with-code "a" 127) :name "a")) ,(with-code "a" 127) :id)
    (((:id ,(with-code "a" #x85) :name "a")) ,(with-code "a" #x85) :id)
    (((:id ,(with-code "a" #xD800) :name "a")) ,(with-code "a" #xD800) :id)
    (((:id ,(make-string 257 :initial-element #\i) :name "a"))
     ,(make-string 257 :initial-element #\i) :id)
    (((:name ,(make-string 257 :initial-element #\n)))
     ,(make-string 257 :initial-element #\n) :id)
    (((:name "a b")) "a b" :name)
    (((:name "a.b")) "a.b" :name)
    (((:name "-_-")) "-_-" :name)
    (((:name ,(with-code "a" #xE9))) ,(with-code "a" #xE9) :name)
    (((:root "~/...")) "~/..." :name)
    ((("!!!")) "!!!" :name)
    (((:description "nameless")) nil :name)
    (((:root "/")) "/" :name)
    ;; paths
    (((:name "a" :root "")) "a" :root)
    (((:name "a" :root ,(with-code "/a" 0))) "a" :root)
    (((:name "a" :root ,(make-pathname :directory '(:absolute "a") :name :wild)))
     "a" :root)
    (((:name "a" :additional-roots (""))) "a" :additional-roots)
    ;; text that UTF-8 cannot hold
    (((:name "a" :root ,(with-code "/a" #xD800))) "a" :root)
    (((:name "a" :additional-roots (,(with-code "/a" #xDFFF)))) "a" :additional-roots)
    (((:name "a" :description ,(with-code "a" #xD800))) "a" :description)
    ;; colour
    (((:name "a" :colour "red")) "a" :colour)
    (((:name "a" :colour "#12345")) "a" :colour)
    (((:name "a" :colour "#12345g")) "a" :colour)
    (((:name "a" :colour "1234567")) "a" :colour)
    (((:name "a" :colour ,(with-code "#12345" #xFF11))) "a" :colour)))

(test bad-declarations-name-their-record-and-field
  (loop for (declarations record field) in *bad-declarations*
        for condition = (apply #'refusal declarations)
        do (is (not (null condition)) "~S was accepted" declarations)
           (when condition
             (is (equal record (declaration-error-record condition))
                 "~S: record ~S" declarations (declaration-error-record condition))
             (is (equal field (declaration-error-field condition))
                 "~S: field ~S" declarations (declaration-error-field condition)))))

(test the-report-names-record-field-and-problem
  (let* ((condition (refusal '(:name "ink" :colour "red")))
         (report (princ-to-string condition)))
    (dolist (part (list "ink" "colour" (declaration-error-problem condition)))
      (is (search part report) "~S lacks ~S" report part))))

(test duplicate-names-and-ids-name-both-records
  (loop for (declarations field record other)
          in '((((:root "~/a/site") (:root "~/b/site")) :name "~/b/site" "~/a/site")
               (((:name "Site") (:name "site")) :name "site" "Site")
               (((:root "~/a.b") (:root "~/a_b")) :name "~/a_b" "~/a.b")
               ((("x" :name "a") ("x" :name "b")) :id "x" "x")
               (((:name "x") ("x" :name "y")) :id "x" "x"))
        for condition = (apply #'refusal declarations)
        do (is (not (null condition)) "~S was accepted" declarations)
           (when condition
             (is (equal (list field record other)
                        (list (declaration-error-field condition)
                              (declaration-error-record condition)
                              (declaration-error-other-record condition)))))))

(test ids-are-case-sensitive
  (is (equal '("X" "x")
             (ids (list-projects (declared '("X" :name "a") '("x" :name "b")))))))

(test define-project-outside-a-builder-signals
  (signals declaration-error (define-project :root "~/p")))

(test declarations-read-in-the-declaration-package
  (is (equal '("p")
             (ids (list-projects
                   (orrery.projects::build-snapshot
                    (lambda ()
                      (eval (let ((*package* (find-package "ORRERY.PROJECTS.DECLARATIONS")))
                              (read-from-string "(define-project :root \"~/p\")"))))
                    1))))))
