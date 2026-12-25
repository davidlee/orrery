;;;; Classifier fixtures: a registry of the test's own, a WM whose manage
;;;; sequences classify its windows, a toy classifier of an attribute and its
;;;; writer, and a clock that takes what a test says (SL-056).

(in-package #:orrery/tests)

(defmacro with-no-classifiers (&body body)
  "Run BODY with an empty classifier registry, then restore it, muffling the
warning each redefinition of a toy gives."
  `(with-saved-global *classifiers*
     (setf *classifiers* '())
     (handler-bind ((sb-kernel:redefinition-warning #'muffle-warning))
       ,@body)))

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

(defun define-toy-state ()
  "Define toy-state, which answers a window's attribute \"k\", sourced from it."
  (defclassifier toy-state (window)
    "The attribute k."
    (values (window-attribute window "k") "k")))

(defun write-k (window value)
  "Set WINDOW's attribute \"k\" to VALUE, through its writer."
  (write-window-attributes
   window (orrery.model::make-attribute-payload :map `(("k" . ,value)))))

(defun scripted-clock (&rest durations)
  "A clock for passes that take DURATIONS, milliseconds, in turn: each pass reads
it as it starts and as it ends."
  (let ((instants (loop for duration in durations append (list 0 duration))))
    (lambda () (pop instants))))
