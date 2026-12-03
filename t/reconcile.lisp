(in-package #:orrery/tests)

;;;; binding-operations: the pure decision of which binding objects to
;;;; destroy and create. See design § Reconciliation.

(def-suite* reconcile :in :unit)

(defun keys (&rest strings)
  "Fresh keys parsed from STRINGS. Equal keys from separate calls are
EQUALP but not EQ."
  (mapcar #'parse-key strings))

(defun ops (operation keys)
  "The operations (OPERATION . key) for KEYS."
  (mapcar (lambda (key) (cons operation key)) keys))

(test creates-missing
  (let ((operations (binding-operations '() (keys "Super+a" "Super+b"))))
    (is (equalp (ops :create (keys "Super+a" "Super+b")) operations)
        "expected creates of a then b, got ~S" operations)))

(test destroys-stale
  (let ((operations (binding-operations (keys "Super+a" "Super+b")
                                        (keys "Super+a"))))
    (is (equalp (ops :destroy (keys "Super+b")) operations)
        "expected only the destroy of b, got ~S" operations)))

(test unchanged-is-empty
  (let* ((live (keys "Super+a" "Super+b"))
         (desired (keys "Super+a" "Super+b")))
    (is (not (eq (first live) (first desired)))
        "fixture: the desired keys must be copies, not the live objects")
    (is (null (binding-operations live desired))
        "equalp-equal keys need no operations, got ~S"
        (binding-operations live desired))))

(test empty-desired-destroys-all
  (let ((operations (binding-operations (keys "Super+a" "Super+b") '())))
    (is (equalp (ops :destroy (keys "Super+a" "Super+b")) operations)
        "expected destroys of a and b and no creates, got ~S" operations)))

(test destroys-before-creates
  (let ((operations (binding-operations (keys "Super+a" "Super+b")
                                        (keys "Super+b" "Super+c"))))
    (is (equalp (append (ops :destroy (keys "Super+a"))
                        (ops :create (keys "Super+c")))
                operations)
        "expected destroy a then create c, got ~S" operations)
    (let ((last-destroy (position :destroy operations :key #'car :from-end t))
          (first-create (position :create operations :key #'car)))
      (is (and last-destroy first-create (< last-destroy first-create))
          "a :create precedes a :destroy in ~S" operations))))
