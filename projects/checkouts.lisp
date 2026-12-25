;;;; Checkouts: a linked git worktree or a secondary jj workspace, read back to
;;;; the main checkout it belongs to, so that a path in one resolves as the same
;;;; path in the other (ISS-081). This reads the pointer files git and jj leave
;;;; and runs neither.

(in-package #:orrery.projects)

(defun first-line (path)
  "The first line of the file at PATH, without trailing whitespace; NIL when
PATH is no file or is empty."
  (let ((file (uiop:file-exists-p (native-pathname path))))
    (and file
         (with-open-file (stream file :external-format :utf-8)
           (let ((line (read-line stream nil)))
             (and line (string-right-trim '(#\Space #\Tab #\Return) line)))))))

(defun path-from (directory text)
  "The path TEXT, absolute or relative to DIRECTORY, normalised."
  (normalise-path (if (uiop:string-prefix-p "/" text)
                      text
                      (uiop:strcat directory "/" text))))

(defun without-prefix (prefix text)
  "TEXT after PREFIX, or NIL when it does not start with it."
  (and (uiop:string-prefix-p prefix text) (subseq text (length prefix))))

(defun without-suffix (suffix text)
  "TEXT before SUFFIX, or NIL when it does not end with it."
  (and (uiop:string-suffix-p text suffix)
       (subseq text 0 (- (length text) (length suffix)))))

(defun jj-main (root)
  "The main workspace of the secondary jj workspace at ROOT, or NIL. Such a
workspace's .jj/repo is a file that names the main one's .jj/repo directory."
  (let* ((store (uiop:strcat root "/.jj"))
         (pointer (first-line (uiop:strcat store "/repo"))))
    (and pointer (without-suffix "/.jj/repo" (path-from store pointer)))))

(defun git-main (root)
  "The main checkout of the linked git worktree at ROOT, or NIL. Such a
worktree's .git is a file that names its own directory in the main checkout's
.git, and the commondir file there names that .git. A submodule's .git file
leads to no commondir, and a bare repository has no main checkout."
  (let* ((line (first-line (uiop:strcat root "/.git")))
         (pointer (and line (without-prefix "gitdir: " line)))
         (directory (and pointer (path-from root pointer)))
         (common (and directory (first-line (uiop:strcat directory "/commondir")))))
    (and common (without-suffix "/.git" (path-from directory common)))))

(defun checkout-p (root)
  "True when ROOT is the top of a git or jj checkout of any sort."
  (some (lambda (name) (probe-file (native-pathname (uiop:strcat root name))))
        '("/.git" "/.jj")))

(defun path-and-above (path)
  "PATH, normalised, and each directory above it but /, the nearest first."
  (loop for end = (length path) then (position #\/ path :end end :from-end t)
        while (plusp end)
        collect (subseq path 0 end)))

(defun main-path (path)
  "PATH, normalised, as the same path in the main checkout, when the nearest
checkout holding PATH is a linked git worktree or a secondary jj workspace;
NIL otherwise."
  (dolist (root (path-and-above path))
    (let ((main (or (jj-main root) (git-main root))))
      (cond (main (return (path-from main (or (path-below root path) "."))))
            ((checkout-p root) (return nil))))))

(defun resolve-project (path &optional (snapshot (registry-snapshot)))
  "The most specific project of PATH, or NIL: of the same path in the main
checkout when PATH lies in a linked worktree or a secondary workspace, and
failing that of PATH as given."
  (let* ((path (usable-path path))
         (main (main-path path)))
    (or (and main (project-for-path main snapshot))
        (project-for-path path snapshot))))
