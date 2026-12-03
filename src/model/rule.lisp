(in-package #:orrery.model)

;;;; The rule form: what a rule returns for a leaf, and what a rule symbol
;;;; declares about itself. See design § Rules.

(defstruct (placement (:constructor placement (rect &optional (visible-p t))))
  "Where a leaf goes: its RECT, and whether it is shown. A hidden window keeps
its rect, ready to be shown."
  (rect nil :type rect :read-only t)
  (visible-p t :read-only t))

(defstruct rule-traits
  "What a rule symbol declares about itself.
AXIS is :horizontal, :vertical or nil. TRANSPARENT-P: a container of this rule
with one child collapses into that child. MOVE-EDGE is the edge-move handler,
or nil for the default."
  (axis nil :read-only t)
  (transparent-p nil :read-only t)
  (move-edge nil :read-only t))

(defun rule-traits (rule)
  "The traits declared for the symbol RULE; the defaults when none were."
  (or (get rule 'rule-traits) (make-rule-traits)))

(defun (setf rule-traits) (traits rule)
  "Declare TRAITS for the symbol RULE."
  (setf (get rule 'rule-traits) traits))
