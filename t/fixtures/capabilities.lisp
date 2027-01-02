;;;; What a test needs of the machine it runs on.

(in-package #:orrery/tests)

(defun lacking (capability)
  "Skip the running test for want of CAPABILITY, which the report names. The only
way to skip."
  (skip "~A" capability))
