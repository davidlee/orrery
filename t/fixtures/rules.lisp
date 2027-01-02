;;;; Rule traits read across the whole test suite, and what a rule gives its children.

(in-package #:orrery/tests)

(defparameter *built-in-rules* '(share-h share-v master-stack overlay tabbed)
  "The baseline rules, the five the shipped set held before the accordion.
Subsets are functions of it, so a new rule reaches them all; kept fixed so a
rule added later does not widen the baseline corpus the oracle draws from.")

(defun rules-without-reserve ()
  "The built-in rules that declare no reserve."
  (remove-if #'rule-reserve *built-in-rules*))

(defparameter *share-axes*
  '((share-h :left :right :top :bottom)
    (share-v :top :bottom :left :right))
  "Each share rule, the edges before and after a window along its axis, and
the two edges across it.")

(defmacro with-minimum-share (&body body)
  "Run BODY with *MINIMUM-SHARE* bound to the tests' own floor, 1/10. Edge-move
tests read it back through *MINIMUM-SHARE* to say what the floor leaves, so no
expectation is written down from the shipped floor."
  `(let ((*minimum-share* 1/10))
     ,@body))

;;; A test supplies the rule defaults it reads (STD-001).

(defmacro with-rule-defaults (table &body body)
  "Run BODY with TABLE, a form answering an alist of rule symbol to params
plist, as the whole table of rule defaults."
  `(let ((*rule-defaults* ,table))
     ,@body))

(defmacro with-defaults-of ((rule plist) &body body)
  "Run BODY with PLIST as the defaults of RULE, the rest of the table kept."
  `(with-rule-defaults *rule-defaults*
     (setf (rule-defaults ,rule) ,plist)
     ,@body))

(defmacro with-column-rule ((rule) &body body)
  "Run BODY with RULE as the default column rule of run-h, every other default
kept."
  `(with-rule-defaults *rule-defaults*
     (setf (rule-default 'run-h :column-rule) ,rule)
     ,@body))

(defparameter *master-params* '(:ratio 1/2 :left-max 0)
  "The master on the left at half the width, every other window in the right
column.")

(defmacro with-master-left (&body body)
  "Run BODY with *MASTER-PARAMS* as the master-stack defaults."
  `(with-defaults-of ('master-stack *master-params*)
     ,@body))

(defun columns (left master right &key params)
  "The master-stack tree literal that shows the forms LEFT in the column left
of MASTER and the forms RIGHT in the column right of it. PARAMS, a flat plist
such as (:ratio 2/5), is kept; the :left-max that gives those columns is added:
none when LEFT is empty (WITH-MASTER-LEFT's layout), (length LEFT) when RIGHT
holds a window, :all when only LEFT does (the master on the right)."
  (let ((cap (cond ((null left) '())
                   (right (list :left-max (length left)))
                   (t (list :left-max :all)))))
    `(master-stack (,@params ,@cap) ,master ,@left ,@right)))

(defun column-items (reader container)
  "The columns READER, MASTER-COLUMNS or MASTER-STACK-COLUMNS, reads of the
master-stack CONTAINER, as (LEFT MASTER RIGHT): the items of its left column, its
master item or nil, and the items of its right column."
  (multiple-value-bind (left master right)
      (funcall reader (container-children container) (rule-params container))
    (list (mapcar #'child-item left) (and master (child-item master))
          (mapcar #'child-item right))))

(defun columns-of (form)
  "The columns the master-stack literal FORM deals its children to, as
COLUMN-ITEMS answers them; they are the ones it shows while nothing is minimised."
  (column-items #'master-columns (tree-of form)))

(defun shown-columns (container)
  "The columns the master-stack CONTAINER lays out, as COLUMN-ITEMS answers them."
  (column-items #'master-stack-columns container))

(defun shown-master (container)
  "The item of the master of the master-stack CONTAINER, nil with nothing open."
  (second (shown-columns container)))

(defun shown-layout (container)
  "The columns the master-stack CONTAINER shows, as item literals, and the
:left-max in effect, its own or the default: (LEFT MASTER RIGHT LEFT-MAX)."
  (destructuring-bind (left master right) (shown-columns container)
    (list (mapcar #'item-form left)
          (and master (item-form master))
          (mapcar #'item-form right)
          (getf (rule-params container) :left-max))))

;;; Rules written as data in the tests, and a reserve, that ask for bars
;;; (SL-024). A bar request rides a placement, so a rule may ask for one for any
;;; child it places, leaf or container. These leave container children alone
;;; unless asked, so a test says which child carries the request.

(defun requesting-bars (rule request &key containers)
  "A rule function: RULE's placements, a bar request from (FUNCALL REQUEST)
riding each leaf child's, and each container child's too when CONTAINERS."
  (lambda (children params rect active)
    (loop for child in children
          for placed in (funcall rule children params rect active)
          collect (if (or containers (not (container-p (child-item child))))
                      (placement-with placed :request (funcall request))
                      placed))))

(defun requesting-placements (request &key containers)
  "A rule function giving each leaf child the whole rect and a bar request from
(FUNCALL REQUEST); with CONTAINERS, each container child carries one too."
  (requesting-bars (lambda (children params rect active)
                (declare (ignore params active))
                (mapcar (lambda (child)
                          (declare (ignore child))
                          (placement rect))
                        children))
              request :containers containers))

(defun titled-placements (height &key containers)
  "A rule function giving each leaf child the whole rect and a title bar HEIGHT
high; with CONTAINERS, each container child carries one too."
  (requesting-placements (lambda () (title-request height)) :containers containers))

(defun folded-placements (&key containers)
  "A rule function giving each leaf child the whole rect and a folded strip;
with CONTAINERS, each container child carries one too."
  (requesting-placements #'folded-request :containers containers))

(defun bar-reserving (height)
  "A reserve function cutting a bar HEIGHT high off the top of the rect."
  (lambda (params rect style)
    (declare (ignore params style))
    (values (rect (rect-x rect) (rect-y rect) (rect-width rect) height)
            (rect (rect-x rect) (+ (rect-y rect) height) (rect-width rect)
                  (- (rect-height rect) height)))))

(defun fold-params (&key (duration 100) (easing :linear))
  "An accordion's params: a fold of DURATION and EASING."
  (list :duration duration :easing easing))

(defun placements-of (rule child-forms &key params (rect *tile*) (active 0))
  "The placements that RULE gives the children written as CHILD-FORMS
\(tree-literal child forms). ACTIVE indexes the active child. master-stack is
given *MASTER-PARAMS* under PARAMS."
  (let ((children (container-children (tree-of (list* 'host nil child-forms)))))
    (funcall rule children
             (if (eq rule 'master-stack) (append params *master-params*) params)
             rect (nth active children))))

(defun rule-placements (&rest arguments)
  "The PLACEMENTS-OF ARGUMENTS as data."
  (mapcar #'placement-form (apply #'placements-of arguments)))

(defun root-placements (form &key (rect *tile*))
  "The placements, as data, that the rule of the container literal FORM gives
its own children in RECT, under its own params."
  (destructuring-bind (rule params &rest child-forms) form
    (rule-placements rule child-forms :params params :rect rect)))

(defparameter *cycle-rules* '(master-stack share-h share-v overlay tabbed)
  "The rule order the cycle-rule and cycle-root-rule tests bind to *RULES*: a
test that cycles a rule supplies the order it steps through.")

(defun request-plan (form-of-rule request &key containers history
                                            (layout #'share-v)
                                            (area *wide-area*)
                                            (style (barred-style)))
  "The plan of the tree FORM-OF-RULE builds around the rule symbol REQUESTED,
a rule laying its children out by LAYOUT and giving each leaf child a bar
request from (FUNCALL REQUEST), and each container child one too when
CONTAINERS."
  (with-rules ((requested))
    (with-rule-functions ((requested (requesting-bars
                                      layout request :containers containers)))
      (evaluated-plan (funcall form-of-rule requested)
                      :area area :history history :style style))))
