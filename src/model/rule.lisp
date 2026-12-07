(in-package #:orrery.model)

;;;; The rule form: what a rule returns for a leaf, and what a rule symbol
;;;; declares about itself. See design § Rules.

(defstruct (placement (:constructor placement (rect &optional (visible-p t))))
  "Where a leaf goes: its RECT, and whether it is shown. A hidden window keeps
its rect, ready to be shown."
  (rect nil :type rect :read-only t)
  (visible-p t :read-only t))

(defun placement-with (placed &key (rect (placement-rect placed))
                             (visible-p (placement-visible-p placed)))
  "PLACED, a placement, with the slots named in the keyword arguments
replaced. The one place, with PLACEMENT, that names a placement's slots for a
copy."
  (placement rect visible-p))

(defun hidden-placement (placed)
  "PLACED, a placement, with its visible-p nil and every other slot kept."
  (placement-with placed :visible-p nil))

(defstruct rule-traits
  "What a rule symbol declares about itself.
AXIS is :horizontal, :vertical or nil. TRANSPARENT-P: a container of this rule
with one child collapses into that child. ROOT-ONLY-P: the commands never apply
the rule below a cell's root. MOVE-EDGE, STEP, BESIDE and ENTRY name the
handlers answering the four direction questions, or are nil for the default.
MIRROR names the function (container to container) that mirrors a container of
this rule, or is nil for CONTAINER-MIRRORED. RESERVE names the function (params
rect style) -> (values reserve content) that cuts a reserve from the
container's rect, or is nil for none."
  (axis nil :read-only t)
  (transparent-p nil :read-only t)
  (root-only-p nil :read-only t)
  (move-edge nil :read-only t)
  (step nil :read-only t)
  (beside nil :read-only t)
  (entry nil :read-only t)
  (mirror nil :read-only t)
  (reserve nil :read-only t))

(defun rule-traits (rule)
  "The traits declared for the symbol RULE; the defaults when none were."
  (or (get rule 'rule-traits) (make-rule-traits)))

(defun (setf rule-traits) (traits rule)
  "Declare TRAITS for the symbol RULE."
  (setf (get rule 'rule-traits) traits))

(defun rule-axis (rule)
  "The axis trait of the symbol RULE: :horizontal, :vertical or nil."
  (rule-traits-axis (rule-traits rule)))

(defun rule-root-only-p (rule)
  "True when the symbol RULE may be applied only at a cell's root."
  (rule-traits-root-only-p (rule-traits rule)))

(defun rule-reserve (rule)
  "The name of the reserve function of the symbol RULE, or nil for none."
  (rule-traits-reserve (rule-traits rule)))

(defun rule-mirror (rule)
  "The name of the mirror function of the symbol RULE: its trait, else
CONTAINER-MIRRORED."
  (or (rule-traits-mirror (rule-traits rule)) 'container-mirrored))

(defun rule-handler (rule question)
  "The name of the handler of the symbol RULE for QUESTION (:move-edge, :step,
:beside or :entry): the trait slot when set, else the default handler."
  (let ((traits (rule-traits rule)))
    (ecase question
      (:move-edge (or (rule-traits-move-edge traits) 'default-move-edge))
      (:step (or (rule-traits-step traits) 'default-step))
      (:beside (or (rule-traits-beside traits) 'default-beside))
      (:entry (or (rule-traits-entry traits) 'default-entry)))))
