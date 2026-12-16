;;;; Work split over processes forked from this image. The image is loaded once,
;;;; and no worker compiles anything, so none can meet another in the fasl cache.

(in-package #:orrery/tests)

(defun forkable-p ()
  "True when this image can fork: SBCL refuses while other threads run."
  (null (rest (sb-thread:list-all-threads))))

(defun claim (index directory)
  "True for the one caller, of every process that asks, that claims INDEX: the
one that makes its file in DIRECTORY."
  (let ((file (open (merge-pathnames (format nil "~D.claim" index) directory)
                    :direction :output :if-exists nil :if-does-not-exist :create)))
    (when file
      (close file)
      t)))

(defun work (items function directory results)
  "Call FUNCTION on each of ITEMS this process claims in DIRECTORY, and write
(ITEM . VALUE) to the file RESULTS as each is done."
  (with-open-file (out results :direction :output)
    (loop for item in items
          for index from 0
          when (claim index directory)
            do (let ((result (cons item (funcall function item))))
                 (with-standard-io-syntax (print result out))
                 (finish-output out)))))

(defun fork-worker (function log)
  "Fork a process that calls FUNCTION and ends, its output, and that of the
programs it starts, going to the file LOG. Answer its process id."
  (finish-output)
  (finish-output *error-output*)
  (let ((pid (sb-posix:fork)))
    (when (zerop pid)
      (unwind-protect
           (let ((fd (sb-posix:open log (logior sb-posix:o-wronly sb-posix:o-creat
                                                sb-posix:o-append)
                                    #o600)))
             (sb-posix:dup2 fd 1)
             (sb-posix:dup2 fd 2)
             (sb-ext:disable-debugger)
             (setf *random-state* (make-random-state t)
                   *directory-random-state* (make-random-state t))
             (funcall function)
             (finish-output)
             (finish-output *error-output*))
        ;; Not a plain exit: that would unwind into the parent's frames.
        (sb-ext:exit :abort t)))
    pid))

(defun read-forms (file)
  "Every form in FILE, or NIL when it is missing. A last form cut short is left
out."
  (when (probe-file file)
    (with-standard-io-syntax
      (uiop:with-input-file (in file)
        (loop for form = (ignore-errors (read in nil nil))
              while form collect form)))))

(defun run-in-workers (items function count)
  "Call FUNCTION on each of ITEMS in COUNT forked processes, each taking the next
item as it becomes free, and answer the list of (ITEM . VALUE). Items and values
must be readable when printed. An item whose worker ended early has no entry.
Prints each worker's output, in turn, once all have ended."
  (let ((directory (fresh-temporary-directory "orrery-workers")))
    (flet ((file (worker type)
             (merge-pathnames (format nil "~D.~A" worker type) directory)))
      (unwind-protect
           (let ((pids (loop for worker below count
                             collect (let ((results (file worker "results")))
                                       (fork-worker
                                        (lambda () (work items function directory results))
                                        (uiop:native-namestring (file worker "log")))))))
             (dolist (pid pids) (sb-posix:waitpid pid 0))
             (loop for worker below count
                   do (write-string (uiop:read-file-string (file worker "log")))
                   append (read-forms (file worker "results"))))
        (uiop:delete-directory-tree directory :validate t)))))
