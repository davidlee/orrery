;;;; bin/orrery-project-files, the file picker's source (SL-053 design § 5): the
;;;; rows and pages it prints, and what it refuses with nothing on stdout.

(in-package #:orrery/tests)

(def-suite* project-files :in :unit)

;;; A scratch directory holds a root to list, the places a run may write and the
;;; stand-ins: no run can reach the user's state or fd ignore file.

(defvar *scratch*)

(defun in-scratch (name)
  "NAME below the scratch directory, as native text."
  (uiop:strcat (uiop:native-namestring *scratch*) name))

(defun scratch-pathname (name &key directory)
  (orrery.projects:native-pathname (in-scratch name) :directory directory))

(defun scratch-directory (name)
  "Make the directory NAME in the scratch directory, and answer its native text."
  (ensure-directories-exist (scratch-pathname name :directory t))
  (in-scratch name))

(defun scratch-file (name &optional (text ""))
  "Make TEXT the whole of the file NAME in the scratch directory, and answer its
native text."
  (write-text (scratch-pathname name) text)
  (in-scratch name))

(defun scratch-script (name text)
  (write-script (scratch-pathname name) text)
  (in-scratch name))

(defun call-with-scratch-root (function)
  (let ((*scratch* (fresh-temporary-directory "orrery-project-files")))
    (unwind-protect (funcall function (scratch-directory "root"))
      (uiop:delete-directory-tree *scratch* :validate t :if-does-not-exist :ignore))))

(defmacro with-scratch-root ((root) &body body)
  "Run BODY in a fresh scratch directory, with ROOT the native text of the empty
directory root/ in it."
  `(call-with-scratch-root (lambda (,root) (declare (ignorable ,root)) ,@body)))

(defun listing-fd (name paths)
  "A stand-in fd at NAME that lists PATHS, whatever it is asked."
  (scratch-script
   name (format nil "exec cat '~A'"
                (scratch-file (uiop:strcat name ".list")
                              (format nil "~{~A~C~}"
                                      (loop for path in paths
                                            append (list path (code-char 0))))))))

(defun tool-path (directory &rest tools)
  "A PATH that has only TOOLS, in the scratch DIRECTORY: each a wrapper of the
program of that name on the test's own PATH."
  (dolist (tool tools (in-scratch directory))
    (let ((program (loop for place in (uiop:split-string (uiop:getenv "PATH") :separator ":")
                         for path = (format nil "~A/~A" place tool)
                         when (probe-file path) return path)))
      (scratch-script (format nil "~A/~A" directory tool)
                      (format nil "exec '~A' \"$@\"" program)))))

(defun run-source (arguments &key (path (uiop:getenv "PATH")) fd)
  "RUN-BOUNDED's values for orrery-project-files on ARGUMENTS, with PATH and
with ORRERY_FD FD. No run may leave its staging behind."
  (let ((tmp (scratch-directory "tmp")))
    (multiple-value-prog1
        (run-bounded (uiop:native-namestring
                      (asdf:system-relative-pathname "orrery" "bin/orrery-project-files"))
                     arguments
                     :clean t
                     :environment `(("PATH" . ,path)
                                    ("TMPDIR" . ,tmp)
                                    ("HOME" . ,(in-scratch "home"))
                                    ("XDG_CONFIG_HOME" . ,(in-scratch "config"))
                                    ("XDG_STATE_HOME" . ,(in-scratch "state"))
                                    ("ORRERY_FD" . ,fd)))
      (is (null (uiop:subdirectories (scratch-pathname "tmp/")))
          "~S left its staging" arguments))))

(defun source-output (arguments &rest keys)
  "What a run that must succeed prints."
  (multiple-value-bind (status out err) (apply #'run-source arguments keys)
    (is (eql 0 status) "~S exited ~S: ~A" arguments status err)
    out))

(defun rows (json)
  "The rows of the array JSON, each (ID . TITLE), in the order of their ids."
  (sort (map 'list (lambda (row) (cons (gethash "id" row) (gethash "title" row)))
             (com.inuoe.jzon:parse json))
        #'string< :key #'car))

(defun rows-under (root titles)
  "The rows ROWS gives for the files TITLES below ROOT."
  (sort (mapcar (lambda (title) (cons (format nil "~A/~A" root title) title)) titles)
        #'string< :key #'car))

(defun hidden-remembered-p ()
  (and (probe-file (in-scratch "state/orrery/project-files-hidden")) t))

(defun page-files ()
  "What the pages directory holds: anything but pages is a leftover."
  (let ((pages (scratch-pathname "pages/")))
    (append (uiop:directory-files pages) (uiop:subdirectories pages))))

;;; Listing

(test project-files-rows-carry-the-literal-path-and-its-part-below-the-root
  (with-scratch-root (root)
    (let ((names (list "plain" "with space" "it's \"quoted\"" "a[b]" "star*" "-n"
                       (format nil "two~%lines") "naïve-λ" "sub/deeper/file")))
      (dolist (name names)
        (scratch-file (uiop:strcat "root/" name)))
      (dolist (given (list root (uiop:strcat root "//")))
        (is (equal (rows-under root names) (rows (source-output (list given)))) "~A" given)))))

(test project-files-shows-hidden-files-on-request-and-remembers-it
  (with-scratch-root (root)
    (dolist (name '("seen" ".dot" ".git/config" "ignored"))
      (scratch-file (uiop:strcat "root/" name)))
    (scratch-file "root/.gitignore" (format nil "ignored~%"))
    (is (equal (rows-under root '("seen")) (rows (source-output (list root)))))
    (is-false (hidden-remembered-p))
    (let ((shown (rows-under root '("seen" ".dot" ".gitignore"))))
      (is (equal shown (rows (source-output (list root "hidden")))))
      (is-true (hidden-remembered-p))
      (is (equal (format nil "1~%")
                 (source-output (list root "hidden" (scratch-directory "pages")))))
      (is (equal shown (rows (file-text (in-scratch "pages/1.json"))))))
    (source-output (list root))
    (is-false (hidden-remembered-p))))

(test project-files-answers-an-empty-root-with-no-rows-and-no-pages
  (with-scratch-root (root)
    (is (equalp #() (com.inuoe.jzon:parse (source-output (list root)))))
    (is (equal (format nil "0~%")
               (source-output (list root (scratch-directory "pages")))))
    (is (null (page-files)))))

(test project-files-lists-the-filesystem-root-as-such
  (with-scratch-root (root)
    (let ((fd (scratch-script "slash-fd" "for last; do :; done
[ \"$last\" = / ] || exit 1
printf '/etc/hosts\\0/swap\\0'")))
      (is (equal '(("/etc/hosts" . "etc/hosts") ("/swap" . "swap"))
                 (rows (source-output '("/") :fd fd)))))))

(defun long-names (root)
  "400 names whose rows below ROOT, a path of odd length, are 657 bytes each with
their comma: 399 of them fill a page to 262145 bytes, one more than the picker
takes."
  ;; a row and its comma are 22 bytes, ROOT and the name twice
  (let ((width (floor (- 657 22 (length root)) 2)))
    (loop for n below 400 collect (format nil "~v,'0D" width n))))

(test project-files-pages-hold-the-whole-list-in-order-within-both-limits
  (with-scratch-root (root)
    (when (evenp (length root))
      (setf root (scratch-directory "rootr")))
    (let ((pages (scratch-directory "pages")))
      (loop for (what names) in `(("rows" ,(loop for n below 1025
                                                 collect (format nil "~4,'0D" n)))
                                  ("bytes" ,(long-names root)))
            for paths = (mapcar (lambda (name) (format nil "~A/~A" root name)) names)
            for count = (parse-integer
                         (source-output (list root pages) :fd (listing-fd what paths)))
            for listed = (loop for n from 1 to count
                               for file = (in-scratch (format nil "pages/~D.json" n))
                               for page = (com.inuoe.jzon:parse (file-text file))
                               do (is (<= (length page) 512) "~A page ~D: ~D rows"
                                      what n (length page))
                                  (is (<= (sb-posix:stat-size (sb-posix:stat file)) (* 256 1024))
                                      "~A page ~D is too large" what n)
                               append (map 'list (lambda (row) (gethash "id" row)) page))
            do (is (= count (length (page-files))) "~A: ~D pages counted" what count)
               (is (equal paths listed) "~A: the pages are not the list" what)
               (mapc #'delete-file (page-files))))))

;;; Choosing fd

(test project-files-takes-orrery-fd-then-fd-then-fdfind
  (with-scratch-root (root)
    (let ((path (tool-path "bin" "cat" "jq" "mkdir" "mktemp" "rm" "touch")))
      (flet ((stand-in (name)
               ;; lists one file, named as the stand-in is
               (listing-fd name (list (format nil "~A/~A" root (file-namestring name)))))
             (chosen (fd)
               (cdar (rows (source-output (list root) :path path :fd fd)))))
        (stand-in "bin/fdfind")
        (is (equal "fdfind" (chosen "")))
        (stand-in "bin/fd")
        (is (equal "fd" (chosen nil)))
        (is (equal "other" (chosen (stand-in "other"))))))))

;;; Refusals

(test project-files-refuses-arguments-it-does-not-take
  (with-scratch-root (root)
    (dolist (arguments (list '() '("") (list root "x" "y") (list root "hidden" "x" "y")))
      (multiple-value-bind (status out err) (run-source arguments)
        (is (eql 2 status) "~S exited ~S" arguments status)
        (is (equal "" out) "~S printed ~S" arguments out)
        (is (search "usage:" err) "~S said ~S" arguments err)))))

(test project-files-fails-with-a-message-and-prints-nothing
  (with-scratch-root (root)
    (let* ((file (scratch-file "file"))
           (stub (listing-fd "stub-fd" (list (uiop:strcat root "/a"))))
           ;; prints some paths, then fails
           (broken (scratch-script "broken-fd" (format nil "'~A'; exit 1" stub)))
           (no-fd (tool-path "no-fd" "jq" "mkdir" "mktemp" "rm" "touch"))
           (no-jq (tool-path "no-jq" "cat" "mkdir" "mktemp" "rm" "touch"))
           (bad-jq (tool-path "bad-jq" "cat" "mkdir" "mktemp" "rm" "touch"))
           (locked (loop for (name mode) in '(("unlisted/" #o300) ("unsearched/" #o600))
                         for directory = (in-scratch name)
                         do (sb-posix:mkdir directory mode)
                         collect directory)))
      (scratch-script "bad-jq/jq" "exit 5")
      (unwind-protect
           ;; rows (ROOT SAYS KEYS): with ORRERY_FD a stand-in that succeeds
           ;; unless KEYS say otherwise, only the check in question can fail
           (loop for (given says . keys)
                   in `((,(in-scratch "missing") "not a directory")
                        (,file "not a directory")
                        ,@(mapcar (lambda (directory) (list directory "unreadable")) locked)
                        ("." "not absolute")
                        (,root "ORRERY_FD" :fd ,(in-scratch "no-such-fd"))
                        (,root "fdfind" :fd nil :path ,no-fd)
                        (,root "jq" :path ,no-jq)
                        (,root "pages is not a directory" :modes ((,file)))
                        ;; last: the failures that come after every check
                        (,root "enumeration failed" :fd ,broken :checked t)
                        (,root "cannot make the rows" :path ,bad-jq :checked t))
                 do (destructuring-bind (&key (fd stub) (path (uiop:getenv "PATH"))
                                              (modes (list '()
                                                           (list (scratch-directory "pages"))))
                                              checked)
                        keys
                      (dolist (mode modes)
                        (multiple-value-bind (status out err)
                            (run-source (list* given "hidden" mode) :fd fd :path path)
                          (is (eql 1 status) "~A ~S exited ~S" says mode status)
                          (is (equal "" out) "~A ~S printed ~S" says mode out)
                          (is (search says err) "~A ~S said ~S" says mode err)
                          (is (null (page-files)) "~A left pages" says))
                        ;; the flag is remembered only once every check has passed
                        (unless checked
                          (is-false (hidden-remembered-p) "~A remembered hidden" says)))))
        (dolist (directory locked)
          (sb-posix:chmod directory #o700))))))
