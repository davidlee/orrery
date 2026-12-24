(in-package #:orrery/tests)

;;; The noctalia that stands in for the user's in a launched session
;;; (t/fixtures/stand-ins.lisp).

(def-suite* noctalia :in :unit)

(defun run-noctalia (bin &rest arguments)
  "Start the noctalia in BIN with ARGUMENTS; return the process."
  (uiop:launch-program (cons (format nil "~A/noctalia" bin) arguments)))

(test each-call-is-recorded-with-its-argument-boundaries
  (with-runtime-directory (directory)
    (let ((bin (install-recording-noctalia directory))
          (calls (list '("msg" "panel-open" "a picker" "{\"a\": 1}")
                       (list "two
lines" "" "  " "-n")
                       '())))
      (is (null (recorded-noctalia-calls directory)))
      (dolist (arguments calls)
        (uiop:wait-process (apply #'run-noctalia bin arguments)))
      (install-recording-noctalia directory)    ; again: nothing is lost
      (is (equal calls (recorded-noctalia-calls directory))))))

(test concurrent-calls-do-not-mix
  (with-runtime-directory (directory)
    (let* ((bin (install-recording-noctalia directory))
           (calls (loop for letter across "abcdefgh"
                        collect (list (make-string 100000 :initial-element letter)
                                      (string letter)))))
      (mapc #'uiop:wait-process
            (mapcar (lambda (arguments) (apply #'run-noctalia bin arguments)) calls))
      (is (null (set-exclusive-or calls (recorded-noctalia-calls directory)
                                  :test #'equal)))
      (is (= (length calls) (length (recorded-noctalia-calls directory)))))))
