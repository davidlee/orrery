;;;; The rule form: placement and rule traits. See design § Rules.

(in-package #:orrery/tests)

(def-suite* rule-form :in :unit)

(test rule-traits-default-for-an-untraited-symbol
  (let ((traits (rule-traits (make-symbol "UNTRAITED"))))
    (is (rule-traits-p traits))
    (is (null (rule-traits-axis traits)))
    (is (null (rule-traits-transparent-p traits)))
    (is (null (rule-traits-move-edge traits)))))

(test rule-traits-set-is-read-back-on-the-next-call
  (let ((rule (make-symbol "TRAITED")))
    (setf (rule-traits rule)
          (make-rule-traits :axis :horizontal :transparent-p t
                            :move-edge 'some-handler))
    (let ((traits (rule-traits rule)))
      (is (eq :horizontal (rule-traits-axis traits)))
      (is-true (rule-traits-transparent-p traits))
      (is (eq 'some-handler (rule-traits-move-edge traits))))
    ;; traits belong to the symbol: another symbol keeps the defaults
    (is (null (rule-traits-axis (rule-traits (make-symbol "OTHER")))))))

(test rule-traits-set-again-replaces-the-traits
  (let ((rule (make-symbol "CHANGED")))
    (setf (rule-traits rule) (make-rule-traits :axis :horizontal))
    (setf (rule-traits rule) (make-rule-traits :axis :vertical))
    (is (eq :vertical (rule-traits-axis (rule-traits rule))))))

(test placement-visible-defaults-to-true
  (let* ((r (rect 0 0 10 10))
         (p (placement r)))
    (is (placement-p p))
    (is (eq r (placement-rect p)))
    (is-true (placement-visible-p p))))

(test placement-takes-an-explicit-visibility
  (let ((r (rect 0 0 10 10)))
    (is-false (placement-visible-p (placement r nil)))
    (is-true (placement-visible-p (placement r t)))))
