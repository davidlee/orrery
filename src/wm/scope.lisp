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
                                     (conc-name (concatenate 'string (symbol-name type) "-")))
  "Declare TYPE's classification, after its definition. OWNED lists the slots a
rollback restores, read and written through their accessors, named CONC-NAME
and the slot. EXCLUDED lists (SLOT REASON), each REASON one of
+EXCLUSION-REASONS+, checked here. A slot that cannot change is in neither."
  (dolist (entry excluded)
    (unless (member (second entry) +exclusion-reasons+)
      (error "orrery: ~S: ~S is not an exclusion reason (one of ~S)."
             type entry +exclusion-reasons+)))
  (let ((accessors (mapcar (lambda (slot)
                              (intern (concatenate 'string (string conc-name) (symbol-name slot))
                                      (symbol-package type)))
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
  ;; CONTEXT's DEFSTRUCT comes after this file: a cold build warns of a call it
  ;; could not inline, as at the use in wm.lisp (ISS-040).
  (declare (notinline context-cell))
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

;;; The scope: one unit of work that either completes or leaves no trace in what
;;; the WM owns (DEC-443). CALL-ATOMICALLY's body is the model phase; what a unit
;;; defers to its commit (AT-COMMIT) is the effect phase, which runs after the
;;; binding of *SCOPE* is left.

(declaim (ftype function check-wm-thread)
         (special *wm*))

(defvar *scope* nil
  "The scope open on this thread, or NIL: the one a nested CALL-ATOMICALLY joins.")

(defstruct (scope (:constructor make-scope (image)))
  "An open scope: IMAGE, what WM-IMAGE read when it opened, GLOBALS, what
OWN-GLOBAL recorded: a list of (SYMBOL . GLOBAL-VALUE), the newest first, and
ACTIONS, what AT-COMMIT deferred: a list of (WHAT . ACTION), the newest first."
  image
  (globals '())
  (actions '()))

(defun at-commit (what action)
  "Defer ACTION, a function of no arguments, to the commit of the open scope,
named by the string WHAT in the report of its failure. With no scope open (off
the WM thread, outside a unit, or in a commit action) it calls ACTION at once."
  (if *scope*
      (push (cons what action) (scope-actions *scope*))
      (funcall action)))

(defun own-global (symbol)
  "Record SYMBOL's global value in the open scope, the first time the scope sees
SYMBOL, so a rollback writes it back (DEC-445). Call it before a write to SYMBOL.
It records the global value, not the one a dynamic binding gives, so a rollback
never writes a config's temporary binding into the session; a symbol with no
global value is recorded unbound, so the first registration of a name is undone
too. With no scope open it does nothing."
  (when *scope*
    (unless (assoc symbol (scope-globals *scope*))
      (push (cons symbol (handler-case (sb-ext:symbol-global-value symbol)
                           (unbound-variable () (sb-kernel:make-unbound-marker))))
            (scope-globals *scope*)))))

(defun restore-scope (scope)
  "Put back what SCOPE owns: RESTORE-IMAGE, then each recorded global value,
newest record first. A recorded unbound marker, written as a global value, makes
the symbol's global value unbound again and leaves any dynamic binding as it
is, where MAKUNBOUND would unbind the binding. Only writes."
  (restore-image (scope-image scope))
  (loop for (symbol . value) in (scope-globals scope)
        do (setf (sb-ext:symbol-global-value symbol) value)))

(defvar *restore-failed* nil
  "True once a rollback has signalled: the WM's state is not to be trusted and
the WM thread is ending. MANAGE binds it to NIL for its own extent and its cleanup
publishes nothing while it is set. It is stored in no slot.")

(defun restore-or-end-thread (scope)
  "RESTORE-SCOPE, contained: a restore that signals sets *RESTORE-FAILED*,
reports once to the sink, and ends this thread as END-WM-THREAD does. River's
init then starts a fresh orrery, which restores from the last saved state."
  (unless (call-contained "restoring a failed unit"
                          (lambda () (restore-scope scope) t)
                          :kind :restore-failed)
    (setf *restore-failed* t)
    (sb-thread:abort-thread)))

(defun call-atomically (thunk)
  "Call THUNK as one unit of the WM's owned state and return its values. If THUNK
leaves by any non-local exit (a condition caught further out, a throw, a restart,
an interrupt), the state is put back (RESTORE-SCOPE) before the exit goes on.
Inside an open scope it only calls THUNK: scopes do not nest. A scope opens only
on the WM thread (CHECK-WM-THREAD); a WM no thread runs, as a test builds one, is
every thread's. The body is interruptible; the restore, and the step from the
body's return to the commit, run with interrupts disabled. A restore that fails
ends the thread (RESTORE-OR-END-THREAD).
After a commit, with no scope open and interrupts still disabled, each action
AT-COMMIT deferred runs in registration order, alone with interrupts enabled and
in its own CALL-CONTAINED of kind :EFFECT: one that fails, an interrupt included,
is reported and the next still runs, and the unit stays committed. A last
contained step only enables interrupts, so one pending since the commit is
reported as an :EFFECT failure here, not delivered at the exit from
WITHOUT-INTERRUPTS, where the unit's caller would see a committed unit fail.
One arriving after that step is delivered at that exit."
  (if *scope*
      (funcall thunk)
      (let ((scope (progn (check-wm-thread *wm*) (make-scope (wm-image *wm*))))
            (committed nil)
            (results nil))
        (sb-sys:without-interrupts
          (let ((*scope* scope))
            (unwind-protect
                 (progn
                   (setf results (sb-sys:with-local-interrupts
                                  (multiple-value-list (funcall thunk))))
                   (setf committed t))
              (unless committed
                (restore-or-end-thread scope))))
          (when committed
            ;; WITH-LOCAL-INTERRUPTS is valid only lexically inside WITHOUT-INTERRUPTS
            (flet ((effect (what action)
                     (call-contained what
                                     (lambda () (sb-sys:with-local-interrupts (funcall action)))
                                     :kind :effect)))
              (loop for (what . action) in (reverse (scope-actions scope))
                    do (effect what action))
              (effect "draining interrupts at a commit" (constantly nil)))))
        (values-list results))))

(defun call-unit (what thunk &rest keys &key actor &allow-other-keys)
  "CALL-CONTAINED, with KEYS less ACTOR, around CALL-ATOMICALLY of THUNK: the
unit of DEC-441. A failed unit is reported to the sink after its restore. ACTOR
is whose act the unit is (NOTE-ACTOR), noted inside it, so only a unit that
commits leaves the note. Inside an open scope it only calls THUNK, as a
same-thread CALL-IN-WM does: a joined unit has no containment of its own, so its
failure fails the open unit whole (RV-298 F-3), and no actor but that unit's."
  (if *scope*
      (funcall thunk)
      (apply #'call-contained what
             (lambda ()
               (call-atomically (lambda ()
                                  (note-actor *wm* actor)
                                  (funcall thunk))))
             (alexandria:remove-from-plist keys :actor))))
