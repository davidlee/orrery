(in-package #:orrery.wm)

;;; The atomic scope's model of what a unit owns (design § The atomic scope,
;;; § What a unit owns; DEC-443, DEC-445). Each type that holds owned state
;;; declares, beside its definition, which writable slots a rollback puts back
;;; (OWNED) and which it leaves alone, each with the reason (EXCLUDED).
;;; WM-IMAGE reads every owned slot of the WM into one vector; RESTORE-IMAGE
;;; writes it back into the same objects.

(defparameter +exclusion-reasons+
  '(:e1 :e2 :e3 :e4 :e5 :e6 :e7 :lifecycle)
  "Why a slot is not owned. :E1 to :E7 are DEC-445's tags: identity or protocol
object, a fact river reported, a projection a later step derives again, a memo
cache checked by EQ, monotonic issuance, consumed input, machinery with its own
lifecycle. :LIFECYCLE is the dash tag: excluded for command units.")

(defstruct (owned-type (:conc-name owned-))
  "What one type declared: its OWNED slots, its EXCLUDED (slot reason) list, and
the functions that read its owned slots into a simple vector (IMAGE, of the
object) and write such a vector back (RESTORE, of the object and the vector)."
  owned excluded image restore)

(defvar *owned-types* (make-hash-table :test 'eq)
  "Each type with a declaration, by name, to its OWNED-TYPE.")

(defun owned-classification (type)
  "(values owned excluded) as TYPE's DEFINE-OWNED-SLOTS declared them."
  (let ((declared (gethash type *owned-types*)))
    (values (owned-owned declared) (owned-excluded declared))))

(defmacro define-owned-slots (type &key owned excluded
                                     (conc-name (format nil "~A-" type)))
  "Declare TYPE's classification, after its definition. OWNED lists the slots a
rollback restores, read and written through their accessors, named CONC-NAME
and the slot. EXCLUDED lists (SLOT REASON), each REASON one of
+EXCLUSION-REASONS+, checked here. A slot that cannot change is in neither."
  (dolist (entry excluded)
    (unless (member (second entry) +exclusion-reasons+)
      (error "orrery: ~S: ~S is not an exclusion reason (one of ~S)."
             type entry +exclusion-reasons+)))
  (let ((accessors (mapcar (lambda (slot) (intern (format nil "~A~A" conc-name slot)))
                           owned)))
    `(setf (gethash ',type *owned-types*)
           (make-owned-type
            :owned ',owned :excluded ',excluded
            :image (lambda (object)
                     (vector ,@(loop for accessor in accessors
                                     collect `(,accessor object))))
            :restore (lambda (object image)
                       (declare (type simple-vector image))
                       ,@(loop for accessor in accessors
                               for index from 0
                               collect `(setf (,accessor object) (svref image ,index)))
                       nil)))))

(declaim (ftype function all-contexts context-cell wm-seats wm-windows
                wm-window-claims))

(defun image-objects (wm)
  "The objects of WM that hold owned slots: WM, each context and its cell, each
seat, each window and each window claim."
  (let ((contexts (all-contexts wm)))
    (append (list wm)
            contexts
            (mapcar #'context-cell contexts)
            (wm-seats wm)
            (wm-windows wm)
            (wm-window-claims wm))))

(defun wm-image (wm)
  "A simple vector of (OBJECT . VALUES), one per object of WM that holds owned
slots, VALUES the simple vector of that object's owned slots. It copies
pointers and reads nothing else."
  (map 'simple-vector
       (lambda (object)
         (cons object (funcall (owned-image (gethash (type-of object) *owned-types*))
                               object)))
       (image-objects wm)))

(defun restore-image (image)
  "Write IMAGE, a WM-IMAGE, back into the objects it was read from, in order. It
only writes: no ordinary mutator, no user code, nothing sent, nothing reported."
  (declare (type simple-vector image))
  (loop for (object . values) across image
        do (funcall (owned-restore (gethash (type-of object) *owned-types*))
                    object values)))
