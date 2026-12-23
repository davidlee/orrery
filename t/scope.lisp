;;;; The atomic scope's model of owned state: every writable slot of each
;;;; participating type is classified where the type is defined, and an image of
;;;; the WM restores into the same objects. The MOP is read here only; the
;;;; shipped code has no generic slot loop.

(in-package #:orrery/tests)

(def-suite* scope :in :unit)

(defparameter *participating-types*
  '(orrery.wm::wm orrery.wm::window orrery.wm::cell orrery.wm::seat
    orrery.wm::context orrery.wm::window-claim)
  "The types whose slots a unit may change, each with a DEFINE-OWNED-SLOTS.")

(defun slot-names (type)
  "The names of TYPE's slots, as strings, with whether each can change: a list of
(NAME . WRITABLE-P). A structure slot is writable unless declared :READ-ONLY; a
class slot when it has a writer."
  (let ((class (find-class type)))
    (sb-mop:finalize-inheritance class)
    (if (typep class 'structure-class)
        (loop for slot in (sb-kernel:dd-slots (sb-kernel:find-defstruct-description type))
              collect (cons (symbol-name (sb-kernel:dsd-name slot))
                            (not (sb-kernel:dsd-read-only slot))))
        (loop for slot in (sb-mop:class-direct-slots class)
              collect (cons (symbol-name (sb-mop:slot-definition-name slot))
                            (and (sb-mop:slot-definition-writers slot) t))))))

(defun classified-names (type)
  "The slot names TYPE's declaration owns or excludes, as strings."
  (multiple-value-bind (owned excluded) (owned-classification type)
    (mapcar #'symbol-name (append owned (mapcar #'first excluded)))))

(defun unclassified-slots (type)
  "The writable slots of TYPE that its declaration neither owns nor excludes."
  (let ((classified (classified-names type)))
    (loop for (name . writable-p) in (slot-names type)
          when (and writable-p (not (member name classified :test #'string=)))
            collect name)))

(defun phantom-slots (type)
  "The slots TYPE's declaration names that TYPE does not have."
  (let ((slots (mapcar #'car (slot-names type))))
    (remove-if (lambda (name) (member name slots :test #'string=))
               (classified-names type))))

(defstruct (sample-record (:constructor make-sample-record ()))
  "A type with one slot its declaration leaves out: the check's negative control."
  (classified 0)
  (forgotten 0)
  (fixed 0 :read-only t))

(define-owned-slots sample-record :owned (classified))

(test every-writable-slot-of-a-participating-type-is-classified
  (dolist (type *participating-types*)
    (is (null (unclassified-slots type))
        "~S has writable slots with no classification: ~S"
        type (unclassified-slots type))))

(test the-coverage-check-fails-on-a-slot-a-declaration-leaves-out
  (is (equal '("FORGOTTEN") (unclassified-slots 'sample-record))
      "a read-only slot is exempt and a classified one passes"))

(test a-classification-names-only-slots-its-type-has
  (dolist (type *participating-types*)
    (is (null (phantom-slots type)) "~S names slots it lacks: ~S" type
        (phantom-slots type))))

(test an-exclusion-needs-one-of-the-known-reasons
  (signals error
    (macroexpand-1 '(define-owned-slots sample-record
                     :excluded ((forgotten :because-i-said-so))))))

(test an-image-restores-owned-state-into-the-same-objects
  (let* ((window (adopted-window :proxy :node 0 0 1))
         (wm (register-windows
              (make-test-wm :tree '(share-h () a b) :focus '(a) :contexts '((:name "web")))
              window))
         (seat (first (wm-seats wm)))
         (context (current-context wm))
         (cell (presented-cell wm))
         (tree (cell-tree cell))
         (contexts (orrery.wm::wm-contexts wm))
         (history (seat-history seat wm))
         (image (wm-image wm)))
    (setf (orrery.wm::cell-%tree cell) (tree-of '(share-v () c))
          (orrery.wm::window-attributes window) '(("k" . "v"))
          (orrery.wm::context-name context) "renamed"
          (wm-copied-windows wm) (list window)
          (orrery.wm::wm-contexts wm) '()
          (seat-focus seat cell) (quote b))
    (restore-image image)
    (is (eq tree (cell-tree cell)))
    (is (null (orrery.wm::window-attributes window)))
    (is (null (context-name context)))
    (is (null (wm-copied-windows wm)))
    (is (equal contexts (orrery.wm::wm-contexts wm)))
    (is (eq context (first (orrery.wm::wm-contexts wm))) "the context kept its identity")
    (is (equal history (seat-history seat wm)))))

(test an-image-leaves-an-excluded-slot-as-it-then-stands
  (let* ((window (adopted-window :proxy :node 0 0 1))
         (wm (register-windows (make-test-wm) window))
         (image (wm-image wm)))
    (setf (window-title window) "later"
          (window-width window) 40)
    (restore-image image)
    (is (equal "later" (window-title window)))
    (is (= 40 (window-width window)))))
