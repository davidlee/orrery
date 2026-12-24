;;;; The library loads alone, in a fresh image, and writes nothing.

(in-package #:orrery.projects/tests)
(in-suite :projects)

(defparameter *image-report*
  "(flet ((foreign-p (name)
           (or (search \"cffi\" name :test (function char-equal))
               (search \"wayland\" name :test (function char-equal))
               (and (eql 0 (search \"orrery\" name :test (function char-equal)))
                    (not (search \"projects\" name :test (function char-equal)))))))
     (prin1 (list :foreign
                  (append (remove-if-not (function foreign-p)
                                         (mapcar (function package-name)
                                                 (list-all-packages)))
                          (remove-if-not (function foreign-p)
                                         (asdf:already-loaded-systems)))
                  :library (not (null (find-package \"ORRERY.PROJECTS\")))
                  :generation
                  (funcall (find-symbol \"REGISTRY-GENERATION\" \"ORRERY.PROJECTS\")
                           (funcall (find-symbol \"REGISTRY-SNAPSHOT\" \"ORRERY.PROJECTS\")))
                  :projects
                  (length (funcall (find-symbol \"LIST-PROJECTS\" \"ORRERY.PROJECTS\"))))))"
  "A form that prints what a fresh image holds: any WM, CFFI or Wayland package
or system, and what *registry* starts with.")

(defun fresh-image (directory system)
  "What a fresh SBCL reports after loading SYSTEM, its HOME and XDG directories
below DIRECTORY. Compiled files go to this image's cache, outside DIRECTORY."
  (flet ((under (variable name)
           (format nil "~A=~A~A" variable (uiop:native-namestring directory) name)))
    (read-from-string
     (uiop:run-program
      (list "env"
            (under "HOME" "home")
            (under "XDG_CONFIG_HOME" "config")
            (under "XDG_DATA_HOME" "data")
            (under "XDG_STATE_HOME" "state")
            (under "XDG_CACHE_HOME" "cache")
            (under "XDG_RUNTIME_DIR" "runtime")
            "sbcl" "--noinform" "--non-interactive"
            "--eval" "(require :asdf)"
            "--eval" (format nil "(setf asdf:*user-cache* (uiop:parse-native-namestring ~S))"
                             (uiop:native-namestring
                              (asdf:apply-output-translations #p"/")))
            "--eval" (format nil "(let ((*standard-output* (make-broadcast-stream)))
                                    (asdf:load-system ~S))"
                             system)
            "--eval" *image-report*)
      :directory directory :output :string :error-output :string))))

(test the-library-loads-alone-and-writes-nothing
  (let ((directory (uiop:ensure-directory-pathname
                    (format nil "~Aorrery-projects-image-~D"
                            (uiop:native-namestring (uiop:temporary-directory))
                            (random (expt 2 32) (make-random-state t))))))
    (ensure-directories-exist directory)
    (unwind-protect
         (dolist (system '("orrery/projects" "orrery/projects-tests"))
           (is (equal '(:foreign nil :library t :generation 0 :projects 0)
                      (fresh-image directory system)))
           (is (null (append (uiop:subdirectories directory)
                             (uiop:directory-files directory)))))
      (uiop:delete-directory-tree directory :validate t))))
