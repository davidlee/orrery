;;;; Lexical normalisation, containment and the native pathname of a path.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defun root-of (path)
  (project-root (only-project :name "p" :root path)))

(test paths-normalise-lexically
  (loop for (given expected)
          in `(("/a/b" "/a/b")
               ("/a//./b/c/../d/" "/a/b/d")
               ("/../../a" "/a")
               ("/a/.." "/")
               ("//" "/")
               ("/Nonexistent/Case" "/Nonexistent/Case")
               ("~" ,(home-path))
               ("~/x/" ,(home-path "x"))
               ("x/y" ,(home-path "x/y"))
               ("~x" ,(home-path "~x"))
               ("~/a[b]*c" ,(home-path "a[b]*c"))
               (,(uiop:parse-native-namestring "/n/a[b]*c") "/n/a[b]*c")
               (#p"rel/dir/" ,(home-path "rel/dir")))
        do (is (equal expected (root-of given)) "~S gave ~S" given (root-of given))))

(test queries-refuse-an-unusable-path
  (dolist (path (list "" (with-code "/a" 0) (make-pathname :name :wild) 5))
    (signals error (projects-for-path path (declared)))
    (signals error (project-for-path path (declared)))))

(test additional-roots-are-distinct-from-each-other-and-the-root
  (is (equal (list (home-path "q") (home-path "r"))
             (project-additional-roots
              (only-project :root "~/p"
                            :additional-roots '("~/p/" "~/q" "~/p/../q" "~/r"))))))

(defun matches (path &rest declarations)
  (ids (projects-for-path path (apply #'declared declarations))))

(test the-most-specific-project-comes-first
  (let ((declarations '((:root "~/.local/src") (:root "~/.local/src/river"))))
    (is (equal '("river" "src")
               (apply #'matches "~/.local/src/river/build.zig" declarations)))
    (is (equal '("river" "src") (apply #'matches "~/.local/src/river" declarations)))
    (is (equal '("src") (apply #'matches "~/.local/src/river-other/x" declarations)))
    (is (null (apply #'matches "~/.local/other" declarations)))
    (is (equal "river" (project-id (project-for-path "~/.local/src/river/x"
                                                     (apply #'declared declarations)))))
    (is (null (project-for-path "/elsewhere" (apply #'declared declarations))))))

(test a-shared-root-keeps-declaration-order
  (is (equal '("b" "a")
             (matches "~/x/file" '(:root "~/x" :name "b") '(:root "~/x" :name "a")))))

(test the-filesystem-root-contains-every-path
  (is (equal '("all") (matches "/etc/x" '(:root "/" :name "all"))))
  (is (equal '("all") (matches "/" '(:root "/" :name "all")))))

(test a-project-is-ranked-once-by-its-longest-root
  (let ((declarations '((:name "a" :root "~/p" :additional-roots ("~/p/deep/er"))
                        (:name "b" :root "~/p/deep" :active nil))))
    (is (equal '("a" "b") (apply #'matches "~/p/deep/er/f" declarations)))
    (is (equal '("b" "a") (apply #'matches "~/p/deep/f" declarations)))))

(test pattern-characters-are-literal
  (let ((declarations '((:name "odd" :root "~/a[b]*c"))))
    (is (equal '("odd") (apply #'matches "~/a[b]*c/f" declarations)))
    (is (null (apply #'matches "~/abc/f" declarations)))))

(test native-pathname-reads-literal-text
  (is (equal (uiop:parse-native-namestring "/n/a[b]*c") (native-pathname "/n/a[b]*c")))
  (is (equal (uiop:parse-native-namestring "/n/a[b]*c/")
             (native-pathname "/n/a[b]*c" :directory t)))
  (is (equal (uiop:parse-native-namestring "/") (native-pathname "/" :directory t))))

(test native-pathname-reaches-a-directory-with-pattern-characters
  (with-temporary-directory (top)
    (let ((odd (native-pathname (path-in top "a[b]*c") :directory t)))
      (ensure-directories-exist odd)
      (is (uiop:directory-exists-p odd)))))

(test path-below-is-what-follows-the-root-and-a-slash
  (loop for (root path below)
          in '(("/r" "/r/a" "a")
               ("/r" "/r/a/b c" "a/b c")
               ("/" "/f" "f")
               ("/r/a[b]*c" "/r/a[b]*c/-x" "-x")
               ("/r" "/r" nil)
               ("/" "/" nil)
               ("/r" "/r-x/f" nil)
               ("/r" "/q/f" nil)
               ("/r/a" "/r" nil))
        do (is (equal below (orrery.projects:path-below root path))
               "~S below ~S" path root)))
