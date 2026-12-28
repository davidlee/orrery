;;;; What a rule's params are where its container stores none. The table is
;;;; never modified in place: each setter builds a new list and stores it whole,
;;;; so a LET binding does not leak and another thread sees no part of a change.

(in-package #:orrery.model)

(defvar *rule-defaults*
  '((master-stack :ratio 1/2 :left-max :auto)
    (run-h :width 1/2 :margin 32 :duration 180 :easing :cubic-out
           :column-rule share-v)
    (accordion :duration 220 :easing :expo-in-out))
  "What each rule's params are where its container stores none: an alist of rule
symbol to params plist.")

(defun rule-defaults (rule)
  "The default params of RULE, a plist; empty when it has none. The table's own
list: read it, never modify it."
  (rest (assoc rule *rule-defaults*)))

(defun (setf rule-defaults) (defaults rule)
  "Give RULE the params plist DEFAULTS in place of all it had, copied, each
float made a rational."
  (let ((defaults (exact-params defaults)))
    (setf *rule-defaults*
          (acons rule defaults (remove rule *rule-defaults* :key #'first)))
    defaults))

(defun (setf rule-default) (value rule key)
  "Make VALUE the default of RULE's param KEY, its other defaults kept."
  (setf (rule-defaults rule) (params-with (rule-defaults rule) key value))
  value)
