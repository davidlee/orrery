;;;; Classifiers: functions config defines to say what state a window is in, their
;;;; registry, and the derivation of a set of windows under them, each classifier's
;;;; pass contained and timed. Windows are opaque values here (SL-056).

(in-package #:orrery.wm)

;; The default clock is defined in wm.lisp, which comes after this file.
(declaim (ftype function motion-instant))

(defvar *classifier-budget* 1
  "The milliseconds one classifier's pass over all windows may take, or NIL, or
anything else that is no real number, for no limit. The third pass in a row over
it is reported, once for each definition.")

;;; The registry

(defstruct (classifier (:copier nil))
  "A registered classifier. NAME, DOCUMENTATION and FUNCTION are its
definition and never change. The rest is its health, which only the derive
step writes, on the WM thread."
  (name "" :type string :read-only t)
  (documentation "" :type string :read-only t)
  (function nil :type function :read-only t)
  (failure nil)          ; NIL, or the report of the condition that disabled it
  (worst-time 0)         ; the longest pass, in milliseconds
  (overruns 0)           ; every pass over the budget
  (overrun-run 0)        ; the passes over the budget in a row, now
  (overrun-reported-p nil))

(defvar *classifiers* '()
  "The registered classifiers, in the order first defined. The list is never
modified: REGISTER-CLASSIFIER replaces it.")

(defvar *classifiers-lock* (sb-thread:make-mutex :name "orrery classifiers")
  "Held while *CLASSIFIERS* is replaced.")

(defun register-classifier (classifier)
  "Put CLASSIFIER in *CLASSIFIERS*, in the place of the entry of its name or else
at the end. A unit that fails puts the old list back."
  (let ((name (classifier-name classifier)))
    (sb-thread:with-mutex (*classifiers-lock*)
      (own-global '*classifiers*)
      (setf *classifiers*
            (if (find name *classifiers* :key #'classifier-name :test #'string=)
                (substitute classifier name *classifiers*
                            :key #'classifier-name :test #'string=)
                (append *classifiers* (list classifier)))))))

(defun registered-classifiers ()
  "The registered classifiers now."
  *classifiers*)

(defun classifier-enabled-p (classifier)
  "True unless a failure has disabled CLASSIFIER."
  (null (classifier-failure classifier)))

(defmacro defclassifier (name lambda-list &body body)
  "Define NAME, of one window, as a function and register it as a classifier under
its name in lower case. Return NAME.

The body, after the required docstring, answers the window's classification, an
attribute string or NIL, and as a second value the source, what decided it, an
attribute string or NIL. It must not change WM state. A classifier that signals,
or answers anything else, is disabled until it is defined again."
  (flet ((refuse-definition (control &rest arguments)
           (error "DEFCLASSIFIER ~S: ~?." name control arguments)))
    (unless (and (symbolp name) (attribute-key-p (string-downcase name)))
      (refuse-definition "the name is not a legal attribute key"))
    (unless (and (consp lambda-list)
                 (null (rest lambda-list))
                 (symbolp (first lambda-list))
                 (not (constantp (first lambda-list)))
                 (not (member (first lambda-list) lambda-list-keywords)))
      (refuse-definition "the lambda list is not one required parameter"))
    (unless (stringp (first body))
      (refuse-definition "a docstring is required")))
  (destructuring-bind (doc &rest forms) body
    `(progn
       (defun ,name ,lambda-list ,doc ,@(or forms '(nil)))
       (register-classifier
        (make-classifier :name ,(string-downcase name)
                         :documentation ,doc
                         :function #',name))
       ',name)))

;;; The derivation

(define-condition classifier-overrun ()
  ((elapsed :initarg :elapsed :reader classifier-overrun-elapsed)
   (budget :initarg :budget :reader classifier-overrun-budget))
  (:report (lambda (condition stream)
             (format stream "a pass took ~,2F ms, over the budget of ~,2F ms"
                     (classifier-overrun-elapsed condition)
                     (classifier-overrun-budget condition))))
  (:documentation "A classifier's passes ran over *CLASSIFIER-BUDGET*. It is
reported, never signalled."))

(defstruct (derivation (:copier nil))
  "What one derive step found. VALUES and SOURCES are alists of window to an
attribute record of classifier name to string, sorted by name. A window with
no classification is in neither. Immutable."
  (values '() :read-only t)
  (sources '() :read-only t))

(defun kept-answer (answer role)
  "A copy of ANSWER, the ROLE a classifier gave a window, or NIL; an error when it
is neither NIL nor an attribute string."
  (cond ((null answer) nil)
        ((attribute-string-p answer) (copy-seq answer))
        (t (error "the ~A ~S is not NIL or an attribute string" role answer))))

(defun classifier-rows (classifier windows)
  "A list of (WINDOW VALUE SOURCE) for each of WINDOWS that CLASSIFIER gives a
value."
  (loop for window in windows
        for row = (multiple-value-bind (value source)
                      (funcall (classifier-function classifier) window)
                    (let ((value (kept-answer value "value"))
                          (source (kept-answer source "source")))
                      (and value (list window value source))))
        when row collect row))

(defun note-pass-time (classifier step elapsed budget)
  "Record that a pass of CLASSIFIER, the step STEP, took ELAPSED milliseconds, and
report the third in a row over BUDGET, once."
  (setf (classifier-worst-time classifier)
        (max elapsed (classifier-worst-time classifier)))
  (cond ((and (realp budget) (> elapsed budget))
         (incf (classifier-overruns classifier))
         (when (and (>= (incf (classifier-overrun-run classifier)) 3)
                    (not (classifier-overrun-reported-p classifier)))
           (setf (classifier-overrun-reported-p classifier) t)
           (report-contained :contained step
                             (make-condition 'classifier-overrun
                                             :elapsed elapsed :budget budget)
                             nil)))
        (t (setf (classifier-overrun-run classifier) 0))))

(defun fail-at-debugger (condition hook)
  "An SB-EXT:*INVOKE-DEBUGGER-HOOK* that signals an error for CONDITION. (BREAK),
and ERROR of a condition that is not serious, pass CALL-CONTAINED's handler and
reach the debugger, where the session skips the whole event and the classifier
stays enabled. The error takes a failed pass's one path instead."
  (declare (ignore hook))
  (error "it entered the debugger: ~A" condition))

(defun run-classifier (classifier windows budget clock)
  "CLASSIFIER-ROWS as one contained step, timed by CLOCK. A pass that fails
disables CLASSIFIER and answers no rows."
  (let ((step (format nil "classifier ~A" (classifier-name classifier)))
        (start (funcall clock)))
    (multiple-value-bind (rows completed-p)
        (call-contained
         step
         (lambda ()
           (let ((sb-ext:*invoke-debugger-hook* #'fail-at-debugger))
             (values (classifier-rows classifier windows) t)))
         :on-failure (lambda (condition)
                       (setf (classifier-failure classifier)
                             (condition-report condition))
                       nil))
      (when completed-p
        (note-pass-time classifier step (- (funcall clock) start) budget)
        rows))))

(defun window-records (windows passes answer)
  "An alist of window to record, for each of WINDOWS with one: PASSES, conses of a
classifier's name and its rows, give it what ANSWER reads from its row."
  (loop for window in windows
        for record = (loop for (name . rows) in passes
                           for string = (funcall answer (assoc window rows))
                           when string collect (cons name string))
        when record collect (cons window record)))

(defun classify-windows (windows &key (classifiers (registered-classifiers))
                                      (budget *classifier-budget*)
                                      (clock #'motion-instant))
  "The DERIVATION of WINDOWS under CLASSIFIERS. Writes each classifier's
health and nothing else."
  (let ((passes (sort (loop for classifier in classifiers
                            when (classifier-enabled-p classifier)
                              collect (cons (classifier-name classifier)
                                            (run-classifier classifier windows
                                                            budget clock)))
                      #'string< :key #'car)))
    (make-derivation :values (window-records windows passes #'second)
                     :sources (window-records windows passes #'third))))
