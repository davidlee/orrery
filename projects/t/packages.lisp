;;;; The project library's tests run in an image of their own, without Orrery.

(defpackage #:orrery.projects/tests
  (:use #:cl #:fiveam #:orrery.projects)
  (:export #:run-tests))
(in-package #:orrery.projects/tests)

(def-suite :projects)

(defun run-tests ()
  "Run the library's tests; signal an error when any check fails, so that
scripts exit non-zero."
  (unless (run! :projects)
    (error "The project library's tests failed.")))
