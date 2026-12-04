Hit while prototyping the cairo + shm drawing layer (IDE-001 prototype/render.lisp):

- `(defcfun "ftruncate" …)` defines `FTRUNCATE`, a CL function: SYMBOL-PACKAGE-LOCKED-ERROR. Name the Lisp side explicitly: `(defcfun ("ftruncate" %ftruncate) …)`. Same for `close`. Also avoid CL symbols such as `length` as parameter names.
- CFFI `:double` arguments refuse integers (TYPE-ERROR "1 is not DOUBLE-FLOAT"). cairo takes doubles everywhere; define a coercing type once:
  `(define-foreign-type real-double () () (:actual-type :double) (:simple-parser real))`
  `(defmethod expand-to-foreign (v (type real-double)) `(float ,v 1d0))`
- `(defstruct chrome …)` defines `MAKE-CHROME`; a later `(defun make-chrome …)` silently replaces it, and the struct constructor call then fails with "odd number of &KEY arguments". Give the struct `(:constructor %make-chrome)`.