;;;; Temporary directories: test runs started together must not share one.
;;;; Log files: only a failure leaves one behind.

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

(test a-log-file-is-deleted-when-its-user-returns
  (let ((log-file nil))
    (is (equal '(1 2)
               (multiple-value-list
                (call-with-log-file (lambda (path)
                                      (setf log-file (probe-file path))
                                      (values 1 2))))))
    (is-true log-file)
    (is-false (probe-file log-file))))

(test a-log-file-is-kept-when-its-user-fails
  (let ((log-file nil))
    (signals error
      (call-with-log-file (lambda (path)
                            (setf log-file path)
                            (error "A failure."))))
    (unwind-protect (is-true (probe-file log-file))
      (uiop:delete-file-if-exists log-file))))
