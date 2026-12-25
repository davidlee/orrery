;;;; A path in a linked git worktree or a secondary jj workspace is resolved as
;;;; the same path in the main checkout. The layouts here are written by hand,
;;;; as git and jj leave them: no test runs either tool.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defun make-directory (path)
  (ensure-directories-exist (native-pathname path :directory t)))

(defun git-worktree (main worktree)
  "Lay out WORKTREE as a linked git worktree of the checkout at MAIN."
  (let ((gitdir (uiop:strcat main "/.git/worktrees/w")))
    (write-file (uiop:strcat gitdir "/commondir") (format nil "../..~%"))
    (write-file (uiop:strcat worktree "/.git") (format nil "gitdir: ~A~%" gitdir))))

(defun jj-workspace (main workspace &key (pointer (uiop:strcat main "/.jj/repo")))
  "Lay out WORKSPACE as a secondary jj workspace of the one at MAIN, its pointer
file holding POINTER."
  (make-directory (uiop:strcat main "/.jj/repo"))
  (write-file (uiop:strcat workspace "/.jj/repo") pointer))

(defmacro with-checkouts ((main other) &body body)
  "Run BODY with MAIN and OTHER bound to the paths of two sibling directories
that do not exist yet."
  (let ((top (gensym "TOP")))
    `(with-temporary-directory (,top)
       (let ((,main (path-in ,top "main")) (,other (path-in ,top "other")))
         ,@body))))

(defun resolved (path &rest declarations)
  "The id of the project PATH resolves to under DECLARATIONS, or NIL."
  (let ((project (resolve-project path (apply #'declared declarations))))
    (and project (project-id project))))

(test a-plain-path-resolves-as-project-for-path-does
  (with-checkouts (main other)
    (make-directory (uiop:strcat main "/.git"))
    (is (equal "main" (resolved (uiop:strcat main "/src/f") `(:root ,main))))
    (is (null (resolved (uiop:strcat other "/f") `(:root ,main))))))

(test a-linked-git-worktree-resolves-through-its-main-checkout
  (with-checkouts (main other)
    (git-worktree main other)
    (is (equal "main" (resolved (uiop:strcat other "/src/f") `(:root ,main))))
    (is (equal "main" (resolved other `(:root ,main))))))

(test a-secondary-jj-workspace-resolves-through-its-main-workspace
  (with-checkouts (main other)
    (jj-workspace main other)
    (is (equal "main" (resolved (uiop:strcat other "/src/f") `(:root ,main))))))

(test a-jj-pointer-may-be-relative-to-its-own-directory
  (with-checkouts (main other)
    (jj-workspace main other :pointer "../../main/.jj/repo")
    (is (equal "main" (resolved (uiop:strcat other "/f") `(:root ,main))))))

(test a-worktree-keeps-the-path-below-it
  (with-checkouts (main other)
    (git-worktree main other)
    (let ((declarations `((:root ,main) (:name "deep" :root ,(uiop:strcat main "/a/b")))))
      (is (equal "deep" (apply #'resolved (uiop:strcat other "/a/b/f") declarations)))
      (is (equal "main" (apply #'resolved (uiop:strcat other "/a/f") declarations))))))

(test the-path-as-given-is-tried-when-the-main-checkout-is-undeclared
  (with-checkouts (main other)
    (git-worktree main other)
    (is (equal "own" (resolved (uiop:strcat other "/f") `(:name "own" :root ,other))))
    (is (null (resolved (uiop:strcat other "/f"))))))

(test the-nearest-checkout-decides
  (with-checkouts (main other)
    (git-worktree main other)
    ;; A checkout of its own inside the worktree is not part of it.
    (make-directory (uiop:strcat other "/vendored/.git"))
    (is (null (resolved (uiop:strcat other "/vendored/f") `(:root ,main))))))

(test a-git-file-that-names-no-worktree-is-left-alone
  (with-checkouts (main other)
    ;; A submodule has a .git file too, and no commondir behind it.
    (make-directory (uiop:strcat main "/.git/modules/m"))
    (write-file (uiop:strcat other "/.git")
                (format nil "gitdir: ~A/.git/modules/m~%" main))
    (is (null (resolved (uiop:strcat other "/f") `(:root ,main))))))

;;; The command

(defun answer (path)
  "What the command prints for PATH with the site's declarations, and its value."
  (let (value)
    (values (with-output-to-string (stream)
              (setf value (print-project-for path :file (site-path "projects.lisp")
                                                  :stream stream)))
            value)))

(test the-command-prints-the-project-as-the-export-does
  (with-site
    (declare-projects `("a" :root ,(site-path "a") :name "alpha"))
    (multiple-value-bind (text value) (answer (site-path "a/f"))
      (is-true value)
      (let ((record (com.inuoe.jzon:parse text)))
        (is (equal "a" (gethash "id" record)))
        (is (equal "alpha" (gethash "name" record)))
        (is (equal (string-right-trim "/" (site-path "a")) (gethash "root" record)))))))

(test the-command-prints-nothing-for-a-path-in-no-project
  (with-site
    (declare-projects `("a" :root ,(site-path "a")))
    (multiple-value-bind (text value) (answer (site-path "b/f"))
      (is (equal "" text))
      (is (null value)))))

(test the-command-reports-declarations-it-cannot-load
  (with-site
    (signals missing-declarations-error (answer (site-path "a/f")))
    (declare-projects '("a") '("a"))
    (signals declaration-error (answer (site-path "a/f")))))
