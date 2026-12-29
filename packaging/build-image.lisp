;;;; Save orrery as an executable (SL-057). packaging/build-image loads this in
;;;; an SBCL without site or user files, under a name that is no path, with this
;;;; file, OUTPUT and SOURCE-DIRECTORY, where the release will be installed, on
;;;; the command line. Nothing here may stay in a global: the build's own paths
;;;; must not reach the image.

(require :asdf)

;; A definition records the file it came from. Name each file of the release, .asd
;; files included, as it will be installed: that is, load and compile it so.
(let ((release (uiop:pathname-parent-directory-pathname
                (uiop:pathname-directory-pathname *load-truename*)))
      (installed (uiop:parse-native-namestring (fourth sb-ext:*posix-argv*)
                                               :ensure-directory t)))
  (flet ((naming-installed (function file &rest arguments)
           (let ((root (and (pathnamep file)
                            ;; The generated bindings are in the fasl cache.
                            (find-if (lambda (root) (uiop:subpathp file root))
                                     (list release (asdf:apply-output-translations
                                                    release))))))
             (if root
                 (with-compilation-unit
                     (:source-namestring
                      (uiop:native-namestring
                       (merge-pathnames (enough-namestring file root) installed)))
                   (apply function file arguments))
                 (apply function file arguments)))))
    (sb-int:encapsulate 'load 'installed-name #'naming-installed)
    (sb-int:encapsulate 'compile-file 'installed-name #'naming-installed)))

(load (merge-pathnames "release.lisp" *load-truename*))

;; SLY's slynk needs these, and the image has no SBCL to take them from.
(mapc #'require
      '(:sb-cltl2 :sb-introspect :sb-posix :sb-bsd-sockets :sb-concurrency))
(asdf:load-system "orrery")
(load (merge-pathnames "image.lisp" *load-truename*))

(sb-int:unencapsulate 'load 'installed-name)
(sb-int:unencapsulate 'compile-file 'installed-name)

;; A user's system that needs a newer version must not replace a loaded one.
(mapc #'asdf:register-immutable-system (asdf:already-loaded-systems))

;; SBCL reopens an open library before any handler of ours is in force.
(mapc #'cffi:close-foreign-library (cffi:list-foreign-libraries))
(assert (null sb-sys:*shared-objects*) ()
        "a shared object is still open: ~s" sb-sys:*shared-objects*)

;; Forget release.lisp's registry: a user who has ASDF read its registry again,
;; with INITIALIZE-SOURCE-REGISTRY, would get that one back in place of their own.
(asdf:initialize-source-registry nil)
(uiop:call-image-dump-hook)
(sb-ext:save-lisp-and-die (uiop:parse-native-namestring (third sb-ext:*posix-argv*))
                          :executable t
                          :save-runtime-options :accept-runtime-options
                          :toplevel #'orrery-image:start)
