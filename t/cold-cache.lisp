(in-package #:orrery/tests)

;;; ISS-002: a generated protocol system loads on its own from a cold cache.
;;; A child SBCL sends only the wayland bindings' output to an empty directory,
;;; so they are generated afresh while the other dependencies' fasls are reused.
;;; Its environment names no protocol, so they come from protocols/ (SL-057).

(def-suite* cold-cache :in :integration)

(defun orrery-root ()
  (asdf:system-source-directory "orrery"))

(defparameter *no-protocol-environment*
  '("WAYLAND_PROTOCOL_DIRS=" "XDG_DATA_HOME=/var/empty" "XDG_DATA_DIRS=/var/empty")
  "Variables under which the environment offers the generator no protocol.")

(defun run-in-child-sbcl (forms &key environment)
  "Evaluate FORMS in a fresh SBCL that finds orrery and vendor/ in its source
registry, with ENVIRONMENT, a list of NAME=VALUE strings, set. Return its output
and error output as one string, and its exit code."
  (let ((root (orrery-root)))
    (multiple-value-bind (output error-output code)
        (uiop:run-program
         `("env"
           ,(format nil "CL_SOURCE_REGISTRY=~A:~Avendor//"
                    (uiop:native-namestring root) (uiop:native-namestring root))
           ,@environment
           "sbcl" "--noinform" "--non-interactive"
           ,@(loop for form in forms
                   collect "--eval"
                   collect (with-standard-io-syntax (prin1-to-string form))))
         :output :string :error-output :string :ignore-error-status t)
      (values (concatenate 'string output error-output) code))))

(defun load-alone-on-cold-cache (system)
  "Load SYSTEM in a fresh SBCL whose cl-wayland-client output cache is empty.
Return its output and exit code."
  (let ((cache (fresh-temporary-directory "orrery-cold-cache")))
    (unwind-protect
         (run-in-child-sbcl
          `((require :asdf)
            (asdf:initialize-output-translations
             '(:output-translations
               ((,(uiop:native-namestring
                   (uiop:subpathname (orrery-root) "vendor/cl-wayland-client/"))
                 :**/ :*.*.*)
                (,(uiop:native-namestring cache) :**/ :*.*.*))
               :inherit-configuration))
            (asdf:load-system ,system))
          :environment *no-protocol-environment*)
      (uiop:delete-directory-tree cache :validate t :if-does-not-exist :ignore))))

(test extension-protocol-loads-alone-on-cold-cache
  (multiple-value-bind (output code)
      (load-alone-on-cold-cache
       "com.andrewsoutar.cl-wayland-client.protocol/stable/river-window-management-v1")
    (is (zerop code) "Cold load failed:~%~A" output)))

;;; SL-011 PHASE-03 (RV-047 F-4, second arm): a file that defines a command and
;;; calls it directly compiles with no warning. The file is compiled into an
;;; empty directory by a child SBCL that has only loaded orrery, so no earlier
;;; proclamation can hide an undefined-function note, and the type defined at
;;; the top of the file is known to the commands below it only if the type's
;;; definition registers at compile time.

(defparameter *cold-command-file*
  "(defpackage #:cold-probe (:use #:cl))
(in-package #:cold-probe)
(orrery.session:define-parameter-type cold-text
  :parse #'orrery.model:parse-string-argument)
(orrery.session:defcommand cold-join ((first cold-text) &optional (second cold-text \"-\"))
  \"Join FIRST and SECOND.\"
  (concatenate 'string first second))
(orrery.session:defquery cold-items ()
  \"Some items.\"
  (:fields (id :id) (title :string))
  (:line id title)
  (list (list :id \"a\" :title (cold-join \"x\"))))
(defun cold-caller ()
  (list (cold-join \"a\") (cold-join \"a\" \"b\") (cold-items)))
"
  "The text of a file that defines a type, a command and a query, and calls them.")

(defun compile-on-cold-cache (source)
  "Compile SOURCE, the text of a Lisp file, into an empty directory in a fresh
SBCL that has loaded orrery. Return its output and exit code."
  (let* ((directory (fresh-temporary-directory "orrery-cold-compile"))
         (probe (uiop:merge-pathnames* "probe.lisp" directory))
         (fasl (uiop:merge-pathnames* "probe.fasl" directory)))
    (unwind-protect
         (progn
           (with-open-file (out probe :direction :output :if-exists :supersede)
             (write-string source out))
           (run-in-child-sbcl
            `((require :asdf)
              (asdf:load-system "orrery")
              ;; Counts every warning, style warnings included (compile-file's
              ;; warnings-p ignores those), and prints failure-p. Symbols are
              ;; CL-USER's: the child has no test package to read them into.
              (let* ((cl-user::warnings 0)
                     (cl-user::failure-p
                       (handler-bind ((warning (lambda (cl-user::condition)
                                                 (declare (ignore cl-user::condition))
                                                 (incf cl-user::warnings))))
                         (nth-value 2 (compile-file ,(uiop:native-namestring probe)
                                                    :output-file ,(uiop:native-namestring fasl))))))
                (format t "~&COLD-COMPILE ~D ~S~%" cl-user::warnings cl-user::failure-p)))))
      (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore))))

(test a-defcommand-file-compiles-from-a-cold-cache-without-warnings
  (multiple-value-bind (output code) (compile-on-cold-cache *cold-command-file*)
    (is (zerop code) "Cold compile failed:~%~A" output)
    (is (search "COLD-COMPILE 0 NIL" output)
        "The compile gave warnings or failed:~%~A" output)))
