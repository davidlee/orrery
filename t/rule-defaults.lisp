;;;; Rule defaults: the table, its setters, and where a default stands among the
;;;; sources of a param.

(in-package #:orrery/tests)

(def-suite* rule-default-params :in :unit)

(defun a-b-widths (tree)
  "The widths of the windows a and b in the plan of TREE."
  (let ((plan (evaluated-plan tree)))
    (mapcar (lambda (window)
              (rect-width (placement-rect (plan-placement plan window))))
            '(a b))))

(test a-changed-default-shows-in-the-next-plan
  (with-rule-defaults '((master-stack :ratio 1/2 :left-max 0))
    (let ((following (stamped '(master-stack () a b)))
          (storing (stamped '(master-stack (:ratio 3/4) a b))))
      (is (equal '(60 60) (a-b-widths following)))
      (setf (rule-default 'master-stack :ratio) 1/4)
      (is (equal '(30 90) (a-b-widths following)))
      (is (equal '(90 30) (a-b-widths storing)))
      (setf (rule-defaults 'master-stack) '(:ratio 1/3))
      (is (equal '(40 80) (a-b-widths following)))
      (is (equal '(90 30) (a-b-widths storing))))))

(test a-default-setter-leaves-earlier-values-alone
  (with-rule-defaults '((run-h :width 1/2 :margin 32) (accordion :duration 220))
    (let* ((table *rule-defaults*)
           (earlier (copy-tree table))
           (given (list :width 0.25d0 :margin 8)))
      (is (null (rule-defaults 'share-h)) "a rule without defaults")
      (setf (rule-defaults 'run-h) given)
      (is (equal '(:width 0.25d0 :margin 8) given) "the list handed in changed")
      (setf (getf given :margin) 99)
      (is (equal '(:width 1/4 :margin 8) (rule-defaults 'run-h)))
      ;; copied even with nothing to make exact
      (let ((exact (list :duration 150)))
        (setf (rule-defaults 'accordion) exact
              (getf exact :duration) 99)
        (is (equal '(:duration 150) (rule-defaults 'accordion))))
      (let ((set (rule-defaults 'run-h)))
        (setf (rule-default 'run-h :margin) 2.5)
        (is (equal '(:width 1/4 :margin 8) set) "a list read before changed"))
      (is (eql 5/2 (getf (rule-defaults 'run-h) :margin)))
      (is (eql 1/4 (getf (rule-defaults 'run-h) :width)))
      (is (equal '(:duration 150) (rule-defaults 'accordion)))
      (is (equal earlier table) "an earlier value of the table changed")
      (setf (rule-default 'share-h :gap) 3)
      (is (equal '(:gap 3) (rule-defaults 'share-h))))))

;;; The sources of a param: stored, then style, then default

(defparameter *param-sources*
  ;; stored style default, and the value in effect; :absent is a source without
  ;; the key
  '((10      20      30      10)
    (:absent 20      30      20)
    (10      :absent 30      10)
    (10      20      :absent 10)
    (:absent :absent 30      30)
    (nil     20      30      nil)
    (:absent nil     30      nil)))

(defun source-params (key value)
  "The plist a source holds: VALUE as KEY, or nothing for :absent."
  (unless (eq value :absent)
    (list key value)))

(test stored-wins-over-style-wins-over-default
  (loop for (stored style default expected) in *param-sources*
        for sources = (list stored style default)
        do (let ((from-style (source-params :size style)))
             ;; the params a rule is called with: the rule is as high as :size,
             ;; 7 for a nil one
             (with-rules ((sized :style-params (constantly from-style)))
               (with-rule-functions
                   ((sized (lambda (children params rect active)
                             (declare (ignore children active))
                             (list (placement
                                    (rect (rect-x rect) (rect-y rect)
                                          (rect-width rect)
                                          (or (getf params :size) 7)))))))
                 (with-rule-defaults
                     (list (cons sized (source-params :size default)))
                   (let ((plan (evaluated-plan
                                `(,sized ,(source-params :size stored) a))))
                     (is (eql (or expected 7)
                              (rect-height
                               (placement-rect (plan-placement plan 'a))))
                         "rule, sources ~S" sources))))))
           ;; the bar a rule that knows nothing of them is given: the content
           ;; of the minimised child starts below it
           (with-rules ((plain))
             (with-rule-functions
                 ((plain (lambda (children params rect active)
                           (declare (ignore children params active))
                           (list (placement rect))))
                  ('bar-params (constantly (source-params :bar-height style))))
               (with-rule-defaults
                   (list (cons plain (source-params :bar-height default)))
                 (flet ((bar-height ()
                          (- (rect-y (placement-rect
                                      (plan-placement
                                       (evaluated-plan
                                        `(,plain ,(source-params :bar-height stored)
                                                 (:minimised a)))
                                       'a)))
                             (rect-y *tile*))))
                   (if expected
                       (is (eql expected (bar-height))
                           "bars, sources ~S" sources)
                       ;; a stored nil reaches the bar, which has no use for
                       ;; it: no later source stands in
                       (signals type-error (bar-height)))))))))

;;; A tab bar's reserve, which tabbed cuts before its rule is called

(test a-tab-bars-reserve-takes-the-params-in-effect
  (with-defaults-of ('tabbed '(:bar-height 30))
    (flet ((bar-height (params)
             (fourth (first (reserve-form
                             (evaluated-plan `(tabbed ,params a b)
                                             :style (test-style :bar-height 8)))))))
      (is (eql 8 (bar-height '())) "the style beats a default")
      (is (eql 15 (bar-height '(:bar-height 15))) "a stored height beats both"))))

;;; The column rule, whose stored nil is not an absent param (DEC-503)

(test an-absent-column-rule-takes-the-default-and-nil-does-not
  (with-column-rule ('tabbed)
    (loop for (params rule) in '((() tabbed) ((:column-rule nil) share-v))
          do (is-tree `(run-h ,params (,rule () a x) b)
                      (tree-insert (tree-of `(run-h ,params a b))
                                   'x '(:beside a :bottom))))))

;;; A default acts as the same value stored (DEC-504). Each decision that reads a
;;; tabled key runs on a tree that stores nothing and on the same tree with the
;;; table's value stored.

(defparameter *unusual-defaults*
  '((master-stack :ratio 3/5 :left-max 1)
    (run-h :width 2/5 :margin 17 :duration 70 :easing :linear
           :column-rule tabbed)
    (accordion :duration 130 :easing :cubic-in-out))
  "A table with a value for every key the decisions read, none of them shipped.")

(defparameter *hardcoded-values*
  '((master-stack :ratio 1/2 :left-max 0)
    (run-h :width 1/2 :margin 32 :duration 180 :easing :cubic-out
           :column-rule share-v)
    (accordion :duration 220 :easing :expo-in-out))
  "What a reader with a default of its own would take, written out here: a
decision must tell these from the values of its table.")

(defstruct (decision
            (:constructor decision (name rule key value tree
                                    &key edit observe stores))
            (:copier nil))
  "One decision that reads param KEY of RULE, by default VALUE. TREE is a tree
literal with $ for the params of the container under test. EDIT, a function of the
tree, answers the edited one, which stores the key STORES, nil for none; else
OBSERVE, a function of the literal, answers what the decision shows."
  name rule key value tree edit observe stores)

(defun call-under-decision (row thunk)
  "Call THUNK under *UNUSUAL-DEFAULTS* with ROW's value as the default of its key."
  (with-rule-defaults *unusual-defaults*
    (setf (rule-default (decision-rule row) (decision-key row))
          (decision-value row))
    (funcall thunk)))

(defmacro do-decisions ((row rows) &body body)
  "Run BODY for each ROW of ROWS under its table, the minimum share bound."
  `(dolist (,row ,rows)
     (with-minimum-share
       (call-under-decision ,row (lambda () ,@body)))))

(defun sorted-params (params)
  "The plist PARAMS as an alist in the order of its keys."
  (sort (alexandria:plist-alist params) #'string< :key #'car))

(defun stored-entries (tree)
  "Every param a container of TREE stores, as (KEY . VALUE)."
  (when (container-p tree)
    (append (sorted-params (stored-rule-params tree))
            (mapcan #'stored-entries (child-items tree)))))

(defun decision-edited (row &optional params)
  "The tree ROW's edit answers for its tree with PARAMS stored."
  (values (funcall (decision-edit row)
                   (tree-of (subst params '$ (decision-tree row))))))

(defun decision-outcome (row params)
  "What ROW's decision gives on its tree with PARAMS stored: (values FULL EFFECT).
FULL is what it shows, after an edit with the params in effect. EFFECT leaves out
the params the tree was given, which tell two trees apart whatever the decision
did: after an edit, the shape and what the edit stored."
  (if (decision-edit row)
      (let ((edited (decision-edited row params)))
        (values (item-form edited (lambda (container)
                                    (sorted-params (rule-params container))))
                (list (item-form edited (constantly nil))
                      (set-difference (stored-entries edited) (sorted-params params)
                                      :test #'equal))))
      (let ((seen (funcall (decision-observe row)
                           (subst params '$ (decision-tree row)))))
        (values seen seen))))

(defun rule-windows (form)
  "The window placements the rule of FORM gives, as data."
  (windows-literal (evaluated-plan form :style (test-style))))

(defun camera-after (form history previous)
  "Where the camera of the strip FORM, focused by HISTORY and shown from
PREVIOUS, moves the origin's rect to."
  (rect-form (camera-rect (plan-camera
                           (show-camera (strip-plan form history) previous))
                          (rect 0 0 1 1))))

(defun motion-timings (motions)
  "The (DURATION EASING) pairs of MOTIONS, nils passed over, each once."
  (remove-duplicates
   (loop for motion in motions
         when motion
           collect (list (orrery.model::motion-duration motion)
                         (orrery.model::motion-easing motion)))
   :test #'equal))

(defun slide-timings (form)
  "The timings of the slide of the strip FORM as its focus goes from a to d."
  (let* ((before (show-camera (strip-plan form '(a)) (origin-camera)))
         (after (show-camera (strip-plan form '(d)) (plan-camera before))))
    (motion-timings (list (drawn-strip-motion
                           (strip-after (strip-after nil before 0) after 0))))))

(defun fold-timings (form)
  "The timings of the fold of the accordion FORM as its open child goes from a
to c."
  (motion-timings (drawn-fold-motions
                   (cdr (first (turned-folds (stamped form)))))))

(defparameter *default-decisions*
  (list
   ;; master-stack :left-max
   (decision "the master-stack rule reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m a b)
             :observe #'rule-windows)
   (decision "a move to a column's top lands by :left-max"
             'master-stack :left-max 1
             '(master-stack $ m a b)
             :edit (lambda (tree) (tree-insert tree 'x '(:beside m :left))))
   (decision "a move past a bar reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m c (:minimised b))
             :edit (lambda (tree) (tree-move tree 'c :bottom))
             :stores :left-max)
   (decision "a hop into the other column reads :left-max"
             'master-stack :left-max 1
             '(master-stack $ m a b c)
             :edit (lambda (tree) (tree-move tree 'b :top))
             :stores :left-max)
   (decision "a join beside the master reads :left-max"
             'master-stack :left-max 1
             '(master-stack $ (share-v () m n) a b)
             :edit (lambda (tree) (tree-join tree 'n :right)))
   (decision "the mirror reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m a b c)
             :edit #'master-stack-mirror
             :stores :left-max)
   (decision "the refit when an item enters reads :left-max"
             'master-stack :left-max 1
             '(share-h () x (master-stack $ m a b))
             :edit (lambda (tree) (tree-join tree 'x :right))
             :stores :left-max)
   (decision "the refit when an item enters past a column of bars reads :left-max"
             'master-stack :left-max 2
             '(share-h () x (master-stack $ m (:minimised a) (:minimised b) c))
             :edit (lambda (tree) (tree-join tree 'x :right))
             :stores :left-max)
   (decision "the refit when an item leaves reads :left-max"
             'master-stack :left-max 1
             '(master-stack $ (share-v () m n) a b)
             :edit (lambda (tree) (tree-move tree 'n :left))
             :stores :left-max)
   (decision "the refit when children are grouped reads :left-max"
             'master-stack :left-max 2
             '(master-stack $ m a b c d)
             :edit (lambda (tree) (tree-join tree 'a :bottom))
             :stores :left-max)
   (decision "the refit when children are spread reads :left-max"
             'master-stack :left-max 1
             '(master-stack $ m (share-v () a b) c)
             :edit (lambda (tree)
                     (tree-unwrap-spread tree (second (child-items tree))))
             :stores :left-max)
   (decision "left-max-adjusted up reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m a b c)
             :edit (lambda (tree) (left-max-adjusted tree 1))
             :stores :left-max)
   (decision "left-max-adjusted down reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m a b c)
             :edit (lambda (tree) (left-max-adjusted tree -1))
             :stores :left-max)
   (decision "the vertical edge move reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m a b c)
             :edit (lambda (tree) (tree-move-edge tree 'b :top 1/10)))
   (decision "an edge facing the master is found by :left-max"
             'master-stack :left-max 1
             '(master-stack $ m a b c)
             :edit (lambda (tree) (tree-move-edge tree 'a :right 1/10))
             :stores :ratio)
   (decision "weight-sharers reads :left-max" 'master-stack :left-max 1
             '(master-stack $ m a b c)
             :observe (lambda (form)
                        (let ((tree (tree-of form)))
                          (mapcar #'child-item
                                  (weight-sharers
                                   tree (find 'c (container-children tree)
                                              :key #'child-item)
                                   :top)))))
   (decision "the edge of a run across columns reads :left-max"
             'master-stack :left-max 2
             '(master-stack $ m a b c)
             :observe (lambda (form)
                        (orrery.model::master-stack-run-edge
                         (tree-of form) '(a m) :left)))
   ;; master-stack :ratio
   (decision "the master-stack rule reads :ratio" 'master-stack :ratio 3/4
             '(master-stack $ m a)
             :observe #'rule-windows)
   (decision "the divider's move reads :ratio" 'master-stack :ratio 3/5
             '(master-stack $ m a)
             :edit (lambda (tree) (tree-move-edge tree 'm :right 1/20))
             :stores :ratio)
   ;; run-h
   (decision "the run-h rule reads :width" 'run-h :width 2/5
             '(run-h $ a b c)
             :observe #'rule-windows)
   (decision "the camera's extent reads :width" 'run-h :width 2/5
             '(run-h $ a b c d)
             :observe (lambda (form) (camera-after form '() (camera-at 5000))))
   (decision "a camera that centres reads :width" 'run-h :width 2/5
             '(run-h (:centre :always . $) a b c d)
             :observe (lambda (form) (camera-after form '(c) (origin-camera))))
   (decision "a column's edge move reads :width" 'run-h :width 2/5
             '(run-h $ a b c)
             :edit (lambda (tree) (tree-move-edge tree 'b :right 1/10)))
   (decision "the column width cycle reads :width" 'run-h :width 2/5
             '(run-h $ a b)
             :edit (lambda (tree)
                     (tree-cycle-column-width tree 'a '(1/5 2/5 3/5))))
   (decision "the camera reads :margin" 'run-h :margin 17
             '(run-h $ a b c d)
             :observe (lambda (form) (camera-after form '(c) (origin-camera))))
   (decision "a window put below a column reads :column-rule"
             'run-h :column-rule 'tabbed
             '(run-h $ a b)
             :edit (lambda (tree) (tree-insert tree 'x '(:beside a :bottom))))
   (decision "a join in a strip reads :column-rule" 'run-h :column-rule 'tabbed
             '(run-h $ a b c)
             :edit (lambda (tree) (tree-join tree 'a :right)))
   ;; motions
   (decision "the slide of a strip reads :duration" 'run-h :duration 70
             '(run-h $ a b c d)
             :observe #'slide-timings)
   (decision "the slide of a strip reads :easing" 'run-h :easing :linear
             '(run-h $ a b c d)
             :observe #'slide-timings)
   (decision "the fold of an accordion reads :duration" 'accordion :duration 130
             '(accordion $ a b c)
             :observe #'fold-timings)
   (decision "the fold of an accordion reads :easing"
             'accordion :easing :cubic-in-out
             '(accordion $ a b c)
             :observe #'fold-timings))
  "Every decision that reads a tabled key.")

(test a-default-acts-as-the-same-value-stored
  (do-decisions (row *default-decisions*)
    (let* ((key (decision-key row))
           (hardcoded (getf (rest (assoc (decision-rule row) *hardcoded-values*))
                            key)))
      (multiple-value-bind (full effect) (decision-outcome row '())
        (let ((stored (decision-outcome row (list key (decision-value row)))))
          (is (equal stored full)
              "~A: with the value stored ~S, by default ~S"
              (decision-name row) stored full))
        (is (not (equal effect (nth-value 1 (decision-outcome
                                             row (list key hardcoded)))))
            "~A: cannot tell its table from a hardcoded ~S: ~S"
            (decision-name row) hardcoded effect)))))

(test an-edit-stores-only-the-key-it-changes
  (do-decisions (row (remove nil *default-decisions* :key #'decision-edit))
    (let ((keys (mapcar #'car (stored-entries (decision-edited row)))))
      (is (equal (and (decision-stores row) (list (decision-stores row))) keys)
          "~A: stored ~S" (decision-name row) keys))))

(defparameter *unchanging-edits*
  ;; (decision, the default set afterwards)
  (list
   (list (decision "a bar passed with the columns unchanged"
                   'master-stack :left-max 2
                   '(master-stack $ m c (:minimised b) d)
                   :edit (lambda (tree) (tree-move tree 'c :bottom)))
         :all)
   (list (decision "a left count already as asked" 'master-stack :left-max :all
                   '(master-stack $ m a b)
                   :edit (lambda (tree) (left-max-adjusted tree 1)))
         1)
   (list (decision "a mirror with as many windows a side" 'master-stack :left-max 1
                   '(master-stack $ m a b)
                   :edit #'master-stack-mirror)
         :all)
   (list (decision "a ratio already as asked" 'master-stack :ratio 9/10
                   '(master-stack $ m a)
                   :edit (lambda (tree) (tree-move-edge tree 'm :right 1/20)))
         1/4)))

(test an-edit-that-changes-no-param-stores-nothing
  (loop for (row later) in *unchanging-edits*
        do (do-decisions (row (list row))
             (let ((edited (decision-edited row)))
               (is (null (stored-entries edited))
                   "~A: stored ~S" (decision-name row) (stored-entries edited))
               (setf (rule-default (decision-rule row) (decision-key row)) later)
               (is (equal later (getf (rule-params edited) (decision-key row)))
                   "~A: did not follow the changed default" (decision-name row))))))

;;; A rule derived from a built-in, as config writes one (DEC-506)

(defmacro with-derived-rule ((rule base) &body body)
  "Run BODY with RULE a new rule that calls BASE and has its traits, and no
defaults of its own."
  (alexandria:once-only (base)
    `(with-rules ((,rule))
       (setf (rule-traits ,rule) (rule-traits ,base))
       (with-rule-functions ((,rule (fdefinition ,base)))
         ,@body))))

(test a-derived-rule-keeps-the-defaults-it-copied
  (loop for (base key other children) in '((master-stack :ratio 1/4 (m a b))
                                           (run-h :width 1/5 (a b c)))
        do (with-rule-defaults *unusual-defaults*
             (with-derived-rule (derived base)
               (with-defaults-of (derived (rule-defaults base))
                 (flet ((laid-out (rule)
                          (rule-windows `(,rule () ,@children))))
                   (let ((copied (laid-out base)))
                     (is (equal copied (laid-out derived)) "~S" base)
                     (setf (rule-default base key) other)
                     (is (not (equal copied (laid-out base))) "~S" base)
                     (is (equal copied (laid-out derived)) "~S" base))))))))

(test a-derived-rule-without-defaults-fails-in-its-cell-alone
  ;; a strip is read by its rule, for the width, and then by the camera, for the
  ;; margin: each row but run-h's first lacks one of the two
  (loop for (base params) in '((master-stack ()) (run-h ())
                               (run-h (:margin 16)) (run-h (:width 1/3)))
        do (with-derived-rule (derived base)
             (let ((*style* (strip-style)))
               (multiple-value-bind (wm) (strip-over-pin-wm (list derived params))
                 (let ((reports (contained-in (arranged wm))))
                   (is (equal '(type-error) (mapcar #'second reports))
                       "~S ~S: ~S" base params reports))
                 (is (null (plan-windows (cell-plan (presented-cell wm))))
                     "~S ~S: the failing cell kept a plan" base params)
                 (is (plan-windows (cell-plan (pinned-cell wm)))
                     "~S ~S: the other cell was not arranged" base params))))))
