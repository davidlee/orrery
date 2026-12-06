;;;; Throwaway measurement tool: which FiveAM tests eat the wall clock?
;;;;
;;;; sbcl --noinform --non-interactive --eval '(require :asdf)'
;;;;      --load scripts/time-tests.lisp SYSTEM SUITE
;;;;
;;;; Loads SYSTEM, then runs every leaf test under SUITE individually.
;;;; Tab-separated lines, '#'-prefixed headers.

(in-package :cl-user)

(defun arg-from-end (n)
  "The Nth command line argument counted from the end."
  (car (last sb-ext:*posix-argv* n)))

;; Before anything below is read: the FIVEAM package is a dependency.
;; Compiler chatter goes to stderr, stdout stays TSV.
(let ((*standard-output* *error-output*))
  (asdf:load-system (arg-from-end 2)))

(defun collect-tests (suite &optional (acc '()))
  "Every (PARENT . TEST-NAME) leaf below SUITE, PARENT being its immediate suite."
  (let ((parent (fiveam::name suite)))
    (maphash (lambda (name test)
               (if (typep test 'fiveam::test-suite)
                   (setf acc (collect-tests test acc))
                   (push (cons parent name) acc)))
             (fiveam::%tests (fiveam::tests suite)))
    acc))

(defun time-test (name)
  "Seconds spent in (fiveam:run NAME), and the number of failed checks."
  (let* ((start (get-internal-real-time))
         (results (fiveam:run name))
         (secs (/ (- (get-internal-real-time) start)
                  (float internal-time-units-per-second))))
    (values secs
            (count-if (lambda (r) (typep r 'fiveam::test-failure)) results))))

(let* ((suite (intern (string-upcase (arg-from-end 1)) :keyword))
       (fiveam::*test-dribble* *error-output*)  ; keep stdout TSV-clean
       (tree (or (fiveam::get-test suite)
                 (error "No suite ~S; top-level suites are ~S."
                        suite fiveam::*toplevel-suites*)))
       (rows (loop for (parent . name) in (collect-tests tree)
                   collect (multiple-value-bind (secs failed) (time-test name)
                             (list secs parent name failed))))
       (totals (make-hash-table)))
  (dolist (row rows)
    (incf (gethash (second row) totals 0) (first row)))
  (format t "# seconds	testsuite	test	failed~%")
  (dolist (row (sort (copy-list rows) #'> :key #'first))
    (format t "~,4F	~A	~A	~D~%" (first row) (second row)
            (third row) (fourth row)))
  (format t "~%# seconds	testsuite (totals)~%")
  (loop for name being the hash-keys of totals using (hash-value secs)
        collect (cons secs name) into per-suite
        finally (dolist (cell (sort per-suite #'> :key #'car))
                  (format t "~,4F	~A~%" (car cell) (cdr cell))))
  (format t "~%# grand total = ~,4F s over ~D tests~%"
          (reduce #'+ rows :key #'first :initial-value 0)
          (length rows)))
