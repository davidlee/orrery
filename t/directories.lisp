;;;; Temporary directories: test runs started together must not share one.

(in-package #:orrery/tests)

(def-suite* directories :in :unit)

(test fresh-directories-differ-across-identical-random-states
  ;; Fresh SBCLs share one default *random-state*; parallel test runs started
  ;; in the same second must still get directories of their own.
  (let* ((state (make-random-state nil))
         (first (let ((*random-state* (make-random-state state)))
                  (fresh-temporary-directory "orrery-test")))
         (second (let ((*random-state* (make-random-state state)))
                   (fresh-temporary-directory "orrery-test"))))
    (unwind-protect
         (progn
           (is (not (equal first second)))
           (is (uiop:directory-exists-p first))
           (is (null (uiop:directory-files first))))
      (dolist (directory (list first second))
        (uiop:delete-directory-tree directory :validate t :if-does-not-exist :ignore)))))
