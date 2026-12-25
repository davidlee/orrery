;;;; Classifiers: the defining form, the registry, and the derivation of a set of
;;;; windows under them, with its guard and budget (SL-056). The windows are
;;;; symbols: the kind treats them as opaque values.

(in-package #:orrery/tests)

(def-suite* classifiers :in :unit)

(defmacro with-no-classifiers (&body body)
  "Run BODY with an empty classifier registry, then restore it, muffling the
warning each redefinition of a toy gives."
  `(with-saved-global *classifiers*
     (setf *classifiers* '())
     (handler-bind ((sb-kernel:redefinition-warning #'muffle-warning))
       ,@body)))

(defun derive-untimed (&rest windows)
  "The derivation of WINDOWS under the registry, no pass over its budget."
  (classify-windows windows :budget 1 :clock (constantly 0)))

(defun scripted-clock (&rest durations)
  "A clock for passes that take DURATIONS, milliseconds, in turn: each pass reads
it as it starts and as it ends."
  (let ((instants (loop for duration in durations append (list 0 duration))))
    (lambda () (pop instants))))

(defun registered-names ()
  "The names in the registry, in its order."
  (mapcar #'classifier-name (registered-classifiers)))

(defun only-classifier ()
  "The one registered classifier."
  (destructuring-bind (classifier) (registered-classifiers)
    classifier))

;;; The defining form and the registry

(test defclassifier-defines-a-function-and-an-entry
  (with-no-classifiers
    (let ((name (defclassifier toy-state (window)
                  "The state of WINDOW."
                  (values window "toy/state"))))
      (is (eq 'toy-state name)))
    (is (equal '("busy" "toy/state")
               (multiple-value-list (funcall 'toy-state "busy"))))
    (let ((entry (only-classifier)))
      (is (equal "toy-state" (classifier-name entry)))
      (is (equal "The state of WINDOW." (classifier-documentation entry)))
      (is (classifier-enabled-p entry)))
    ;; a docstring and no body answers nothing, not the docstring
    (handler-bind ((style-warning #'muffle-warning))  ; WINDOW goes unused
      (eval '(defclassifier toy-nothing (window) "Nothing.")))
    (is (null (funcall 'toy-nothing :a)))))

(test a-classifier-definition-is-checked-at-macroexpansion
  (with-no-classifiers
    (signals error (macroexpand-1 '(defclassifier toy () "Doc." nil)))
    (signals error (macroexpand-1 '(defclassifier toy (a b) "Doc." nil)))
    (signals error (macroexpand-1 '(defclassifier toy (&rest) "Doc." nil)))
    (signals error (macroexpand-1 '(defclassifier toy ((window string)) "Doc." nil)))
    (signals error (macroexpand-1 '(defclassifier toy (window) (list window))))
    (signals error (macroexpand-1 '(defclassifier |a b| (window) "Doc." window)))
    (is (null (registered-classifiers)))))

(test a-redefinition-replaces-the-entry-in-place-with-fresh-health
  (with-no-classifiers
    (defclassifier toy-first (window)
      "First."
      (error "boom ~A" window))
    (defclassifier toy-second (window) "Second." window)
    (reports-made-by (lambda () (derive-untimed :a)))
    (is-false (classifier-enabled-p (first (registered-classifiers))))
    (defclassifier toy-first (window) "First, again." (string window))
    (is (equal '("toy-first" "toy-second") (registered-names)))
    (let ((entry (first (registered-classifiers))))
      (is (classifier-enabled-p entry))
      (is (equal "First, again." (classifier-documentation entry)))
      (is (equal "A" (funcall (classifier-function entry) :a))))))

(test two-packages-with-one-name-are-one-entry
  (with-no-classifiers
    (defclassifier toy-shared (window) "Ours." (declare (ignore window)) "ours")
    (defclassifier cl-user::toy-shared (window)
      "Theirs."
      (declare (ignore window))
      "theirs")
    (is (equal '("toy-shared") (registered-names)))
    (is (equal "Theirs." (classifier-documentation (only-classifier))))))

(test a-rolled-back-unit-restores-the-registry
  (with-no-classifiers
    (let ((*wm* (make-test-wm)))
      (defclassifier toy-kept (window) "Old." (declare (ignore window)) "old")
      (let ((before (registered-classifiers)))
        (flet ((redefine-and-add ()
                 (defclassifier toy-kept (window) "New." (declare (ignore window)) "new")
                 (defclassifier toy-added (window) "Added." window)))
          (handler-case (call-atomically (lambda () (redefine-and-add) (error "boom")))
            (simple-error () nil))
          (is (equal before (registered-classifiers)))
          (is (equal "old" (funcall (classifier-function (only-classifier)) :a)))
          ;; the control: a unit that commits keeps what it registered
          (call-atomically #'redefine-and-add)
          (is (equal '("toy-kept" "toy-added") (registered-names))))))))

;;; The derivation

(test a-derivation-holds-records-sorted-by-classifier-name
  (with-no-classifiers
    (defclassifier toy-z (window)
      "Answers for :A and :B."
      (values "z" (and (eq window :a) "z/source")))
    (defclassifier toy-a (window)
      "Answers a source for every window, a value for :A alone."
      (values (and (eq window :a) "a") "a/source"))
    (let ((derivation (derive-untimed :a :b)))
      (is (equal '((:a ("toy-a" . "a") ("toy-z" . "z"))
                   (:b ("toy-z" . "z")))
                 (derivation-values derivation)))
      (is (equal '((:a ("toy-a" . "a/source") ("toy-z" . "z/source")))
                 (derivation-sources derivation))
          "a source without a value is dropped"))))

(test a-returned-string-is-copied
  (with-no-classifiers
    (let ((value (copy-seq "busy"))
          (source (copy-seq "key")))
      (defclassifier toy-held (window)
        "Answers strings it holds."
        (declare (ignore window))
        (values value source))
      (let ((derivation (derive-untimed :a)))
        (nstring-upcase value)
        (nstring-upcase source)
        (is (equal '((:a ("toy-held" . "busy"))) (derivation-values derivation)))
        (is (equal '((:a ("toy-held" . "key"))) (derivation-sources derivation)))))))

(test more-classifications-than-a-record-may-hold-are-served
  (with-no-classifiers
    (loop for i below 33
          do (eval `(defclassifier ,(intern (format nil "TOY-~D" i)) (window)
                      "One of many."
                      (declare (ignore window))
                      (values "on" "source"))))
    (let ((derivation (derive-untimed :a)))
      (dolist (records (list (derivation-values derivation)
                             (derivation-sources derivation)))
        (is (= 33 (length (rest (assoc :a records)))))))))

;;; The guard

(test a-failing-classifier-is-disabled-and-its-pass-discarded
  (with-no-classifiers
    (let ((calls 0))
      (defclassifier toy-failing (window)
        "Signals on :B."
        (incf calls)
        (if (eq window :b) (error "boom") "fine"))
      (defclassifier toy-standing (window)
        "Answers for every window."
        (declare (ignore window))
        "up")
      (let (derivation)
        (is (equal '(("classifier toy-failing" simple-error))
                   (reports-made-by
                    (lambda () (setf derivation (derive-untimed :a :b))))))
        (is (equal '((:a ("toy-standing" . "up")) (:b ("toy-standing" . "up")))
                   (derivation-values derivation))))
      (let ((entry (first (registered-classifiers))))
        (is (equal "boom" (classifier-failure entry)))
        (is-false (classifier-enabled-p entry)))
      (setf calls 0)
      (is (null (reports-made-by (lambda () (derive-untimed :a :b)))))
      (is (zerop calls) "a disabled classifier was called")
      (defclassifier toy-failing (window) "Mended." (string window))
      (is (equal '((:a ("toy-failing" . "A") ("toy-standing" . "up")))
                 (derivation-values (derive-untimed :a)))))))

(test a-wrong-typed-value-or-source-disables
  (with-no-classifiers
    (dolist (wrong (list 42 t '("a") "" (make-string 257 :initial-element #\x)))
      (loop for (value source) in (list (list wrong "source") (list "value" wrong))
            do (defclassifier toy-wrong (window)
                 "Answers what it is told."
                 (declare (ignore window))
                 (values value source))
               (let (derivation)
                 (is (equal '(("classifier toy-wrong" simple-error))
                            (reports-made-by
                             (lambda () (setf derivation (derive-untimed :a)))))
                     "~S ~S was accepted" value source)
                 (is (null (derivation-values derivation)))
                 (is (null (derivation-sources derivation)))
                 (is-false (classifier-enabled-p (only-classifier))))))))

(test a-condition-whose-report-signals-is-still-contained
  (with-no-classifiers
    (defclassifier toy-unprintable (window)
      "Signals a condition that cannot be printed."
      (declare (ignore window))
      (error 'failing-report))
    (is (equal '(("classifier toy-unprintable" failing-report))
               (reports-made-by (lambda () (derive-untimed :a)))))
    (is (equal "FAILING-REPORT" (classifier-failure (only-classifier))))))

;;; A serious condition that is no ERROR, and what reaches the debugger without
;;; being serious, under the session's SKIP-EVENT restart and hook.

(define-condition unserious-condition () ()
  (:documentation "A condition that ERROR signals and no handler for
SERIOUS-CONDITION sees."))

(test a-failure-no-error-handler-sees-disables-and-skips-nothing
  (with-no-classifiers
    (loop for (fail report)
            in (list (list #'break "it entered the debugger")
                     (list (lambda () (error 'unserious-condition))
                           "it entered the debugger")
                     (list (lambda () (recurse-forever 0))
                           "CONTROL-STACK-EXHAUSTED"))
          do (defclassifier toy-escaping (window)
               "Fails as it is told."
               (declare (ignore window))
               (funcall fail))
             (defclassifier toy-standing (window)
               "Answers for every window."
               (declare (ignore window))
               "up")
             (let (outcome)
               (is (equal '("classifier toy-escaping")
                          (mapcar #'first
                                  (reports-made-by
                                   (lambda ()
                                     (setf outcome
                                           (call-unhandled
                                            (lambda () (derive-untimed :a))))))))
                   "~A was not reported once" report)
               (is (not (eq :skipped outcome)) "~A skipped the event" report)
               (unless (eq :skipped outcome)
                 (is (equal '((:a ("toy-standing" . "up")))
                            (derivation-values outcome)))))
             (is (search report
                         (or (classifier-failure (first (registered-classifiers))) ""))))))

;;; The budget

(test an-overrun-is-reported-at-the-third-in-a-row-once
  (with-no-classifiers
    (labels ((define ()
               (defclassifier toy-slow (window) "Takes what the clock says." (string window)))
             (reports-of (&rest durations)
               (let ((clock (apply #'scripted-clock durations)))
                 (reports-made-by
                  (lambda ()
                    (loop repeat (length durations)
                          do (classify-windows '(:a) :budget 2 :clock clock))))))
             (health ()
               (let ((entry (only-classifier)))
                 (list (classifier-worst-time entry) (classifier-overruns entry)))))
      (define)
      (is (null (reports-of 1)))
      (is (equal '(1 0) (health)))
      (is (null (reports-of 5 3 2)) "a pass at the budget did not end the run")
      (is (null (reports-of 3 3)))
      (is (equal '(("classifier toy-slow" classifier-overrun)) (reports-of 3)))
      (is (null (reports-of 3)))
      (is (equal '(5 6) (health)))
      (is (classifier-enabled-p (only-classifier)))
      (is (equal '((:a ("toy-slow" . "A")))
                 (derivation-values
                  (classify-windows '(:a) :budget 2 :clock (scripted-clock 9)))))
      (define)
      (is (equal '(0 0) (health)))
      (is (null (reports-of 3 3)))
      (let ((text (reported-text
                   (lambda ()
                     (classify-windows '(:a) :budget 2 :clock (scripted-clock 3))))))
        (is (equal '("classifier toy-slow failed: a pass took 3.00 ms, over the budget of 2.00 ms")
                   text))))))

(test a-budget-that-is-no-real-number-is-no-limit
  (with-no-classifiers
    (dolist (budget '(nil :none))
      (defclassifier toy-unbounded (window) "Takes what the clock says." (string window))
      (let ((clock (scripted-clock 7 9 8))
            derivations)
        (is (null (reports-made-by
                   (lambda ()
                     (loop repeat 3
                           do (push (classify-windows '(:a) :budget budget :clock clock)
                                    derivations))))))
        (is (equal (make-list 3 :initial-element '((:a ("toy-unbounded" . "A"))))
                   (mapcar #'derivation-values derivations)))
        (let ((entry (only-classifier)))
          (is (= 9 (classifier-worst-time entry)))
          (is (zerop (classifier-overruns entry))))))))

(test a-pass-is-timed-by-default
  (with-no-classifiers
    (defclassifier toy-timed (window) "Answers its window." (string window))
    (is (equal '((:a ("toy-timed" . "A")))
               (derivation-values (classify-windows '(:a) :budget nil))))))

;;; The reader

(test window-attribute-answers-a-value-or-nil
  (let ((window (adopted-window :proxy :node)))
    (setf (window-attributes window) '(("tags" "one" "two") ("zmux/state" . "busy")))
    (is (equal "busy" (window-attribute window "zmux/state")))
    (is (equal '("one" "two") (window-attribute window "tags")))
    (is (null (window-attribute window "absent")))))

;;; The derive step: a whole manage sequence (SL-056)

(defmacro with-classifying-manage (&body body)
  "Run BODY with an empty classifier registry, the globals a manage sequence
reads bound to the tests' own, an empty root keymap and no classifier budget."
  `(with-no-classifiers
     (with-manage-config
       (let ((*classifier-budget* nil)
             (*root-keymap* (empty-keymap)))
         ,@body))))

(defun classifying-wm (windows &rest tiled)
  "A WM with one output, its tree tiling TILED of WINDOWS, which it registers."
  (apply #'register-windows
         (make-test-wm :tree (list* 'share-h nil tiled) :area '(0 0 800 600))
         windows))

(defun stored-classifications (wm)
  "The classifications of the plan WM's current cell stores."
  (plan-classifications (on-screen-plan wm)))

(defmacro define-counting-classifiers (calls &rest names)
  "Define each of NAMES, a classifier that pushes (NAME window) on CALLS and
answers its name."
  `(progn
     ,@(loop for name in names
             collect `(defclassifier ,name (window)
                        "Counts its calls."
                        (push (list ',name (window-proxy window)) ,calls)
                        ,(string-downcase name)))))

(defun calls-once-each-p (calls names proxies)
  "True when CALLS holds each of NAMES with each of PROXIES exactly once."
  (and (= (length calls) (* (length names) (length proxies)))
       (null (set-exclusive-or calls (alexandria:map-product #'list names proxies)
                               :test #'equal))))

(test each-window-is-classified-once-per-sequence
  (with-classifying-manage
    (let ((calls '()))
      (define-counting-classifiers calls toy-one toy-two)
      (destructuring-bind (a b closed) (adopted-windows :a :b :closed)
        (let* ((new (make-window :new :new-node nil))
               (wm (classifying-wm (list a b closed new) a b closed)))
          (flet ((calls-of-a-sequence ()
                   (setf calls '())
                   (manage-sent wm)
                   calls))
            (setf (window-closed-p closed) t
                  (wm-held-p wm) t)
            (is (calls-once-each-p (calls-of-a-sequence) '(toy-one toy-two) '(:a :b))
                "a held or closed window was classified, or one twice")
            (is (null (window-classifications wm new)))
            (setf (wm-held-p wm) nil)
            (is (calls-once-each-p (calls-of-a-sequence)
                                   '(toy-one toy-two) '(:a :b :new))
                "a window adopted in the sequence was not classified in it")
            (is (equal '(("toy-one" . "toy-one") ("toy-two" . "toy-two"))
                       (window-classifications wm new))))
          ;; no plan made between sequences calls a classifier
          (setf calls '())
          (dolist (classifications
                   (list (plan-classifications (fresh-plan wm))
                         (plan-classifications (display-plan wm))
                         (plan-inputs-classifications (plan-inputs wm))))
            (is (equal (stored-classifications wm) classifications)))
          (is (null calls))
          (dolist (phase '(:leaving :stopped))
            (setf (wm-stopping wm) phase)
            (manage-sent wm)
            (is (null calls) "the ~S phase classified" phase)))))))

(test a-disabled-classifier-is-not-called-again
  (with-classifying-manage
    (let ((calls 0))
      (defclassifier toy-failing (window)
        "Signals on :B."
        (incf calls)
        (if (eq (window-proxy window) :b) (error "boom") "fine"))
      (defclassifier toy-standing (window)
        "Answers for every window."
        (declare (ignore window))
        "up")
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let ((wm (classifying-wm (list a b) a b))
              (standing '(("toy-standing" . "up"))))
          (flet ((is-standing-alone ()
                   (dolist (window (list a b))
                     (is (equal standing (window-classifications wm window)))
                     (is (equal standing
                                (cdr (assoc window (stored-classifications wm))))))))
            (is (equal '(("classifier toy-failing" simple-error))
                       (contained-in (manage-sent wm))))
            (is-standing-alone)
            (setf calls 0)
            (is (null (contained-in (manage-sent wm))))
            (is (zerop calls) "a disabled classifier was called")
            (is-standing-alone))
          (defclassifier toy-failing (window)
            "Mended."
            (declare (ignore window))
            (incf calls)
            "mended")
          (manage-sent wm)
          (is (= 2 calls))
          (is (equal '(("toy-failing" . "mended") ("toy-standing" . "up"))
                     (window-classifications wm a))))))))

(defun define-toy-state ()
  "Define toy-state, which answers a window's attribute \"k\", sourced from it."
  (defclassifier toy-state (window)
    "The attribute k."
    (values (window-attribute window "k") "k")))

(defun write-k (window value)
  "Set WINDOW's attribute \"k\" to VALUE, through its writer."
  (write-window-attributes
   window (orrery.model::make-attribute-payload :map `(("k" . ,value)))))

(test an-attribute-write-is-classified-in-its-own-sequence
  (with-classifying-manage
    (define-toy-state)
    (let ((*style* (classified-style '(((toy-state "blocked") :bar-focused (1 2))))))
      (destructuring-bind (a) (adopted-windows :a)
        (let ((wm (classifying-wm (list a) a)))
          (manage-sent wm)
          (is (null (window-classifications wm a)))
          (manage-after-posting wm (lambda () (write-k a "blocked")))
          (is (equal '((("toy-state" . "blocked")) (("toy-state" . "k")))
                     (multiple-value-list (window-classifications wm a))))
          (is (equal (list (cons a '(("toy-state" . "blocked"))))
                     (stored-classifications wm)))
          (is (equal '(1 2) (style-bar-focused
                             (subject-style (on-screen-plan wm) a)))))))))

(test the-derivation-is-excluded-from-rollback
  (with-classifying-manage
    (define-toy-state)
    (destructuring-bind (a) (adopted-windows :a)
      (let* ((wm (classifying-wm (list a) a))
             (*wm* wm))
        (flet ((derivation () (orrery.wm::wm-derived-classifications wm))
               (fail-after (thunk)
                 (handler-case (call-atomically
                                (lambda () (funcall thunk) (error "boom")))
                   (simple-error () nil))))
          (write-k a "kept")
          (manage-sent wm)
          (let ((before (derivation)))
            (fail-after (lambda () (write-k a "lost")))
            (is (equal "kept" (window-attribute a "k")))
            (is (eq before (derivation)))
            ;; and what a failed unit derived stands: no image holds the slot
            (fail-after (lambda () (orrery.wm::derive-classifications wm)))
            (is (not (eq before (derivation))))))))))

(test a-fault-outside-a-classifier-keeps-the-previous-derivation
  (with-classifying-manage
    (define-toy-state)
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (classifying-wm (list a) a)))
        (write-k a "old")
        (manage-sent wm)
        (let ((before (orrery.wm::wm-derived-classifications wm))
              (plan (on-screen-plan wm))
              sent)
          (write-k a "new")
          ;; records of no window are made as usual, so that only a step that
          ;; has windows to classify fails
          (call-with-definitions
           (list (cons 'orrery.wm::window-records
                       (lambda (old windows &rest arguments)
                         (when windows (error "boom"))
                         (apply old windows arguments))))
           (lambda () (setf sent (manage-sent wm)))
           :wrapping t)
          (is (= 1 (length (calls-named :error sent))) "the fault was contained")
          (is (eq before (orrery.wm::wm-derived-classifications wm)))
          (is (eq plan (on-screen-plan wm)) "the sequence went on to arrange")
          (is (classifier-enabled-p (only-classifier))))))))

(test with-no-classifier-nothing-is-classified
  (with-classifying-manage
    (destructuring-bind (a) (adopted-windows :a)
      (let ((wm (classifying-wm (list a) a)))
        (is (null (plan-inputs-classifications (plan-inputs wm)))
            "before any sequence")
        (manage-sent wm)
        (is (null (stored-classifications wm)))
        (is (null (plan-subject-styles (on-screen-plan wm))))
        (is (equal '(nil nil)
                   (multiple-value-list (window-classifications wm a))))))))
