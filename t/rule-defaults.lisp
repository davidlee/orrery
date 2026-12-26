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
