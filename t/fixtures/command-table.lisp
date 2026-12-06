;;;; The command table in tests: a table the test owns, and definitions made
;;;; to overlap on two threads with no sleep (SL-011 PHASE-03).

(in-package #:orrery/tests)

;;; The tests' own table

(defun shipped-commands-entry ()
  "The entry the session ships for the COMMANDS query, to put into a table the
test builds. Call it outside WITH-FRESH-COMMAND-TABLE."
  (find-entry *command-table* "commands"))

(defun shipped-string-type ()
  "The STRING parameter type the session ships, to put into a table the test
builds. Call it outside WITH-FRESH-COMMAND-TABLE."
  (find-type *command-table* 'string))

(defmacro with-fresh-command-table (&body body)
  "Run BODY with *COMMAND-TABLE* holding only the STRING type, then restore the
global. The table is SETF, never LET-bound: threads see only global values, and
a definition made in a thread must reach the table BODY reads."
  (let ((string-type (gensym "STRING-TYPE")))
    `(let ((,string-type (shipped-string-type)))
       (with-saved-values (*command-table*)
         (setf *command-table* (table-add-type (make-table) ,string-type))
         ,@body))))

(defun published-entry (wire-name)
  "The entry named WIRE-NAME in the table now published, or NIL."
  (find-entry *command-table* wire-name))

;;; Definitions on threads. Every wait is bounded, so a wrong implementation
;;; fails a test instead of hanging it.

(defun await-semaphore (semaphore)
  "Wait for SEMAPHORE at most ten seconds; signal an error when it never comes."
  (or (sb-thread:wait-on-semaphore semaphore :timeout 10)
      (error "A definition thread did not reach its stage within ten seconds.")))

(defun definition-thread (form &key hook)
  "A thread that evaluates FORM with *DEFINITION-STAGE-HOOK* bound to HOOK. Its
value is :DONE, or the error FORM signalled."
  (sb-thread:make-thread
   (lambda ()
     (let ((*definition-stage-hook* hook))
       (handler-case (progn (eval form) :done)
         (error (condition) condition))))
   :name "definition"))

(defun join-definition-thread (thread)
  "THREAD's value, or :TIMED-OUT when it has not finished in ten seconds."
  (sb-thread:join-thread thread :default :timed-out :timeout 10))

(defun overlapping-definitions (first-form second-form)
  "Evaluate FIRST-FORM on a thread held between its check and its publish; start
SECOND-FORM on another; release the first when the second can go no further
(blocked on the definition lock, or at its own publish when there is no lock).
Return the two threads' values: :DONE or the error."
  (let ((held (sb-thread:make-semaphore))
        (release (sb-thread:make-semaphore))
        (settled (sb-thread:make-semaphore))
        (first-thread nil)
        (second-thread nil))
    (unwind-protect
         (progn
           (setf first-thread
                 (definition-thread
                  first-form
                  :hook (lambda (stage)
                          (when (eq stage :publish)
                            (sb-thread:signal-semaphore held)
                            (sb-thread:wait-on-semaphore release :timeout 10)))))
           (await-semaphore held)
           (setf second-thread
                 (definition-thread
                  second-form
                  :hook (lambda (stage)
                          (when (member stage '(:blocked :publish))
                            (sb-thread:signal-semaphore settled)))))
           (await-semaphore settled))
      (sb-thread:signal-semaphore release))
    (values (join-definition-thread first-thread)
            (join-definition-thread second-thread))))
