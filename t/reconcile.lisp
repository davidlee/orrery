(in-package #:orrery/tests)

;;;; binding-plan: the pure decision of which binding objects to destroy and
;;;; create. See design § Reconciliation.

(def-suite* reconcile :in :unit)

(defun keys (&rest strings)
  "Fresh keys parsed from STRINGS. Equal keys from separate calls are
EQUALP but not EQ."
  (mapcar #'parse-key strings))

(defun ops (operation keys)
  "The plan entries (OPERATION . key) for KEYS."
  (mapcar (lambda (key) (cons operation key)) keys))

(test creates-missing
  (let ((plan (binding-plan '() (keys "Super+a" "Super+b"))))
    (is (equalp (ops :create (keys "Super+a" "Super+b")) plan)
        "expected creates of a then b, got ~S" plan)))

(test destroys-stale
  (let ((plan (binding-plan (keys "Super+a" "Super+b") (keys "Super+a"))))
    (is (equalp (ops :destroy (keys "Super+b")) plan)
        "expected only the destroy of b, got ~S" plan)))

(test unchanged-is-empty
  (let* ((live (keys "Super+a" "Super+b"))
         (desired (keys "Super+a" "Super+b")))
    (is (not (eq (first live) (first desired)))
        "fixture: the desired keys must be copies, not the live objects")
    (is (null (binding-plan live desired))
        "equalp-equal keys need no operations, got ~S"
        (binding-plan live desired))))

(test empty-desired-destroys-all
  (let ((plan (binding-plan (keys "Super+a" "Super+b") '())))
    (is (equalp (ops :destroy (keys "Super+a" "Super+b")) plan)
        "expected destroys of a and b and no creates, got ~S" plan)))

(test destroys-before-creates
  (let ((plan (binding-plan (keys "Super+a" "Super+b") (keys "Super+b" "Super+c"))))
    (is (equalp (append (ops :destroy (keys "Super+a"))
                        (ops :create (keys "Super+c")))
                plan)
        "expected destroy a then create c, got ~S" plan)
    (let ((last-destroy (position :destroy plan :key #'car :from-end t))
          (first-create (position :create plan :key #'car)))
      (is (and last-destroy first-create (< last-destroy first-create))
          "a :create precedes a :destroy in ~S" plan))))
