(in-package #:orrery/tests)

;;; ISS-002: a generated protocol system loads on its own from a cold cache.
;;; A child SBCL sends only the wayland bindings' output to an empty directory,
;;; so they are generated afresh while the other dependencies' fasls are reused.

(def-suite* cold-cache :in :integration)

(defun load-alone-on-cold-cache (system)
  "Load SYSTEM in a fresh SBCL whose cl-wayland-client output cache is empty.
Return its output and exit code."
  (let* ((root (asdf:system-source-directory "orrery"))
         (cache (fresh-temporary-directory "orrery-cold-cache"))
         (forms
           `((require :asdf)
             (asdf:initialize-output-translations
              '(:output-translations
                ((,(uiop:native-namestring
                    (uiop:subpathname root "vendor/cl-wayland-client/"))
                  :**/ :*.*.*)
                 (,(uiop:native-namestring cache) :**/ :*.*.*))
                :inherit-configuration))
             (asdf:load-system ,system))))
    (unwind-protect
         (multiple-value-bind (output error-output code)
             (uiop:run-program
              `("env"
                ,(format nil "CL_SOURCE_REGISTRY=~A:~Avendor//"
                         (uiop:native-namestring root) (uiop:native-namestring root))
                "sbcl" "--noinform" "--non-interactive"
                ,@(loop for form in forms
                        collect "--eval"
                        collect (with-standard-io-syntax (prin1-to-string form))))
              :output :string :error-output :string :ignore-error-status t)
           (values (concatenate 'string output error-output) code))
      (uiop:delete-directory-tree cache :validate t :if-does-not-exist :ignore))))

(test extension-protocol-loads-alone-on-cold-cache
  (multiple-value-bind (output code)
      (load-alone-on-cold-cache
       "com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1")
    (is (zerop code) "Cold load failed:~%~A" output)))
