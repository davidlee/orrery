(in-package #:orrery.model)

;;;; The rule form: what a rule returns for a child, and what a rule symbol
;;;; declares about itself. See design § Rules.

(defstruct (bar-request (:constructor make-bar-request
                                      (kind height
                                       &optional (orientation :horizontal)))
                        (:copier nil))
  "What a placement asks for: a bar of KIND :title, HEIGHT high, or a :strip,
which takes the whole tile and folds the child away. ORIENTATION says which way
the bar lies. See design § Rules and published bars."
  (kind nil :type (member :title :strip) :read-only t)
  (height nil :read-only t)
  (orientation :horizontal :type (member :horizontal :vertical) :read-only t))

(defun title-request (height)
  "A request for a title bar HEIGHT high above the child's content. A request
rides a placement, so a child that is a container asks for one too."
  (make-bar-request :title height))

(defun folded-request (&optional (orientation :horizontal))
  "A request for a folded strip: the tile's whole inset box as a bar lying in
ORIENTATION, the child's own content invisible. Place the child visible: a
placement's VISIBLE-P says whether its slot is shown at all, and a strip on an
unshown slot publishes nothing."
  (make-bar-request :strip nil orientation))

(defun folded-along (axis)
  "A request for a folded strip for a child that collapsed along AXIS: its bar
lies across it."
  (folded-request (ecase axis (:horizontal :vertical) (:vertical :horizontal))))

(defun valid-request-p (request)
  "True when REQUEST is nil, or a bar request a placement may carry: a title's
height is non-negative, a folded strip needs none."
  (or (null request)
      (and (bar-request-p request)
           (ecase (bar-request-kind request)
             (:title (let ((height (bar-request-height request)))
                       (and (realp height) (not (minusp height)))))
             (:strip t)))))

(defstruct (placement (:constructor placement
                                    (rect &optional (visible-p t) request
                                          (lines '(0 0 0 0)) suppressed-p)))
  "Where a child goes: its RECT, whether it is shown, and the bar REQUEST it
carries, if any. A hidden window keeps its rect, ready to be shown. In a plan,
LINES, (top right bottom left), is the room that the borders of the containers
around a window take between its box and its inner border, and SUPPRESSED-P says
that the client is minimised here, or inside a minimised container."
  (rect nil :type rect :read-only t)
  (visible-p t :read-only t)
  (request nil :read-only t)
  (lines '(0 0 0 0) :read-only t)
  (suppressed-p nil :read-only t))

(defun placement-with (placed &key (rect (placement-rect placed))
                             (visible-p (placement-visible-p placed))
                             (request (placement-request placed))
                             (lines (placement-lines placed))
                             (suppressed-p (placement-suppressed-p placed)))
  "PLACED, a placement, with the slots named in the keyword arguments
replaced. The one place, with PLACEMENT, that names a placement's slots for a
copy."
  (placement rect visible-p request lines suppressed-p))

(defun hidden-placement (placed)
  "PLACED, a placement, with its visible-p nil and every other slot kept."
  (placement-with placed :visible-p nil))

(defstruct rule-traits
  "What a rule symbol declares about itself.
AXIS is :horizontal, :vertical or nil. TRANSPARENT-P: a container of this rule
with one child collapses into that child. ROOT-ONLY-P: the commands never apply
the rule below a cell's root. MOVE-EDGE, STEP, BESIDE and ENTRY name the
handlers answering the four direction questions, or are nil for the default.
CROSS-RULE names the function (params) -> rule that answers the rule of a
container made beside a child of one of this rule, or is nil for the default of
whoever makes it (see BESIDE-RULE).
MIRROR names the function (container to container) that mirrors a container of
this rule, or is nil for CONTAINER-MIRRORED. RESERVE names the function (params
rect style) -> (values reserve content) that cuts a reserve from the
container's rect, or is nil for none. STYLE-PARAMS names the function
\(style) -> plist that derives the rule's call-local layout parameters from the
effective style, or is nil for none: the container's own params win key by
key. CHILD-INSETS names the function (params style) -> (top right bottom left),
or nil, that says what a container of this rule gives up at its own edge in
place of its children's leaf insets, or is nil for none. STACKED-P: a
container of this rule shows one child at a time, in one place. REFIT names
the function (container from &key exit &allow-other-keys) -> container that keeps
the leaves of CONTAINER where FROM shows them, when FROM's children were gathered
into one child or one was spread out, an item entered, or an item left one of the
children towards the side EXIT (see RULE-REFITTED), or is nil for none needed.
RUN-EDGE names the function (container run edge) -> item that says whose EDGE is that of RUN,
items of the container, or is nil when it is always the run's as one child's.
RUN-RULE names the function (container run) -> rule that says which rule keeps RUN
arranged as it is in a container of its own, or is nil for the container's (see
RUN-RULE).
WEIGHTLESS-P: T when the rule ignores its children's weights, or the name of the
function (container items) that is true when it ignores that of one of ITEMS;
grouping such children lets no weight into the group (see GROUP-CHILDREN).
COLLAPSES: the rule places its minimised children itself; the evaluator puts a
bar in the slot of each minimised child of any other."
  (axis nil :read-only t)
  (transparent-p nil :read-only t)
  (root-only-p nil :read-only t)
  (move-edge nil :read-only t)
  (step nil :read-only t)
  (beside nil :read-only t)
  (entry nil :read-only t)
  (cross-rule nil :read-only t)
  (mirror nil :read-only t)
  (reserve nil :read-only t)
  (style-params nil :read-only t)
  (child-insets nil :read-only t)
  (stacked-p nil :read-only t)
  (weightless-p nil :read-only t)
  (refit nil :read-only t)
  (run-edge nil :read-only t)
  (run-rule nil :read-only t)
  (collapses nil :read-only t))

(defun rule-traits-with (traits &rest changes)
  "TRAITS with the slots CHANGES names, as MAKE-RULE-TRAITS keywords, replaced,
and every other slot kept: those added later too, which a copy that names its
slots would drop. For a config that changes one trait of a rule (IMP-181)."
  (apply #'make-rule-traits
         (append changes
                 (loop for slot in (sb-mop:class-slots (find-class 'rule-traits))
                       for name = (sb-mop:slot-definition-name slot)
                       collect (intern (symbol-name name) :keyword)
                       collect (slot-value traits name)))))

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

(defun nestable-rule (rule)
  "RULE, or, when it is root-only, the share along its axis: what a container
below a root may have in its place."
  (cond ((not (rule-root-only-p rule)) rule)
        ((eq :vertical (rule-axis rule)) 'share-v)
        (t 'share-h)))

(defun rule-stacked-p (rule)
  "True when a container of the symbol RULE shows one child at a time."
  (rule-traits-stacked-p (rule-traits rule)))

(defun rule-weightless-p (rule)
  "True when the symbol RULE ignores the weights of all its children."
  (eq t (rule-traits-weightless-p (rule-traits rule))))

(defun rule-collapses-p (rule)
  "True when the symbol RULE places its minimised children itself."
  (rule-traits-collapses (rule-traits rule)))

(defun rule-style-params (rule)
  "The name of the function of the symbol RULE that derives its call-local
layout parameters from the effective style, or nil for none."
  (rule-traits-style-params (rule-traits rule)))

(defun rule-child-insets (rule)
  "The name of the child-insets function of the symbol RULE, or nil for none."
  (rule-traits-child-insets (rule-traits rule)))

(defun rule-reserve (rule)
  "The name of the reserve function of the symbol RULE, or nil for none."
  (rule-traits-reserve (rule-traits rule)))

(defun rule-cross-rule (rule)
  "The name of the cross-rule function of the symbol RULE, or nil for none."
  (rule-traits-cross-rule (rule-traits rule)))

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
