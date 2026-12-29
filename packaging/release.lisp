;;;; The ASDF registry of a release tree (SL-057): the tree itself, lib/ and
;;;; vendor/, and nothing of the system's or the user's. Load it, then load
;;;; system orrery.

(require :asdf)

(let ((root (uiop:pathname-parent-directory-pathname
             (uiop:pathname-directory-pathname *load-truename*))))
  (asdf:initialize-source-registry
   `(:source-registry (:directory ,root)
                      (:tree ,(merge-pathnames "lib/" root))
                      (:tree ,(merge-pathnames "vendor/" root))
                      :ignore-inherited-configuration)))
