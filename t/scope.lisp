;;;; The atomic scope's model of owned state: every writable slot of each
;;;; participating type is classified where the type is defined, and an image of
;;;; the WM restores into the same objects. The MOP is read here only; the
;;;; shipped code has no generic slot loop.

(in-package #:orrery/tests)

(def-suite* scope :in :unit)

(defparameter *participating-types*
  '(orrery.wm::wm orrery.wm::window orrery.wm::cell orrery.wm::seat
    orrery.wm::context orrery.wm::monitor orrery.wm::window-claim)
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

;;;; The fault fixture's own checks: a trial that proves nothing must say so.

(defvar *toy-writes* '()
  "What TOY-OP has written, newest first.")

(defun toy-step (value)
  "A named internal step for the fixture's controls: returns VALUE."
  value)

(defun toy-op ()
  "A write between two calls of the step: (:WRITTEN) after the first."
  (toy-step :a)
  (push :written *toy-writes*)
  (toy-step :b))

(defun toy-fault-problems (&rest keys)
  "The problems of a fault at TOY-STEP with KEYS, its witness reading *TOY-WRITES*,
after TOY-OP ran under it with the fault's own failure caught."
  (let ((*toy-writes* '()))
    (let ((fault (apply #'make-fault 'toy-step
                        :witness (lambda () (copy-list *toy-writes*)) keys)))
      (call-with-fault fault (lambda () (handler-case (toy-op) (injected-fault () nil))))
      (fault-problems fault))))

(test a-wrapping-definition-runs-the-one-it-replaces-and-gives-it-back
  (let ((old #'toy-step))
    (call-with-definitions
     (list (cons 'toy-step (lambda (old value) (list :wrapped (funcall old value)))))
     (lambda () (is (equal '(:wrapped 1) (toy-step 1))))
     :wrapping t)
    (is (eq old #'toy-step))
    (is (eql 1 (toy-step 1)))))

(test a-fault-after-the-first-write-proves-something
  (is (null (toy-fault-problems :call 2 :at :before))))

(test a-fault-at-a-step-the-trial-never-reaches-proves-nothing
  (let ((problems (toy-fault-problems :call 3)))
    (is (search "never called" (first problems)))
    (is (search "fired 0 times" (second problems)))))

(test a-fault-that-fires-twice-proves-nothing
  (let ((problems (toy-fault-problems :repeat t :action (lambda ()))))
    (is (= 1 (length problems)))
    (is (search "fired 2 times" (first problems)))))

(test a-fault-before-the-first-write-proves-nothing
  (is (equal '("no edit was visible at the fault point")
             (toy-fault-problems :call 1 :at :before))))

;;;; The atomic scope: a unit that does not return normally leaves the WM's owned
;;;; state as it was.

(defun scope-fixture ()
  "A fresh WM of two contexts: the first holds the windows :A and :B, :A in focus,
the second :C."
  (destructuring-bind (a b c) (adopted-windows :a :b :c)
    (contexts-wm (list a b) (list :windows (list c) :name "other"))))

(defun window-named (wm name)
  "The window of WM whose proxy is NAME."
  (find name (wm-windows wm) :key #'window-proxy))

(defun rollback-trial (step write read)
  "Run WRITE, a function of a fresh WM, in a unit that fails just after STEP, one
of its steps, returns; assert on what READ, a function of the WM, reports: the
fault fired once with an edit already made, the state is as before the unit, and
the same WRITE in a unit that commits changes it (the control)."
  (let* ((*wm* (scope-fixture))
         (before (funcall read *wm*)))
    (is-fault-sound
     (with-fault (step :witness (lambda () (funcall read *wm*)))
       (handler-case (call-atomically (lambda () (funcall write *wm*)))
         (injected-fault () nil))))
    (is (null *scope*))
    (is (equal before (funcall read *wm*)) "~S left the state changed" step))
  (let* ((*wm* (scope-fixture))
         (before (funcall read *wm*)))
    (call-atomically (lambda () (funcall write *wm*)))
    (is (not (equal before (funcall read *wm*))) "~S changed nothing" step)))

(defun attributes-of-a (wm)
  "The attributes of the window :A of WM."
  (window-attributes (window-named wm :a)))

(defun write-attribute-to-a (wm)
  "Give the window :A of WM an attribute, through its writer."
  (write-window-attributes (window-named wm :a)
                           (orrery.model::make-attribute-payload :map '(("k" . "v")))))

(test a-failed-unit-puts-back-a-cells-tree
  (rollback-trial 'edit-tree
                  (lambda (wm)
                    (edit-tree (presented-cell wm)
                               (lambda (tree)
                                 (tree-remove-windows tree (list (window-named wm :a))))))
                  (lambda (wm) (cell-tree-form (presented-cell wm)))))

(test a-failed-unit-puts-back-a-seats-focus-history
  (rollback-trial 'take-focus
                  (lambda (wm) (take-focus (wm-seat wm) (window-named wm :b) wm))
                  (lambda (wm) (seat-history-names (wm-seat wm) (presented-cell wm)))))

(test a-failed-unit-puts-back-the-context-list
  (rollback-trial 'add-context
                  (lambda (wm) (add-context wm))
                  (lambda (wm) (mapcar #'context-id (all-contexts wm)))))

(test a-failed-unit-puts-back-a-windows-attributes
  (rollback-trial 'write-window-attributes
                  #'write-attribute-to-a
                  #'attributes-of-a))

;;; The table of SL-058's design § What a rollback puts back. A phase that adds a slot to
;;; it adds the slot here: a fact, and a write that changes it.

(test a-failed-unit-puts-back-every-fact-about-two-monitors-and-a-hidden-contexts-cells
  (let* ((wm (two-monitor-wm :contexts '((:name "other"))))
         (*wm* wm)
         (dp-1 (monitor-on wm "DP-1"))
         (dp-2 (monitor-on wm "DP-2"))
         (other (find-context wm "other"))
         (far (cell-of wm other "DP-2"))
         (claim (add-window-claim :notes (constantly t) other :wm wm)))
    (flet ((facts ()
             (list (cons "the order of the monitors" (copy-list (wm-monitors wm)))
                   (cons "output" (monitor-output dp-2))
                   (cons "description" (monitor-description dp-2))
                   (cons "connector" (monitor-connector dp-2))
                   (cons "held-context" (monitor-held-context dp-2))
                   (cons "host" (monitor-host dp-2))
                   (cons "current-pad" (list (monitor-current-pad dp-1)
                                             (monitor-current-pad dp-2)))
                   (cons "pad-shown-p" (list (monitor-pad-shown-p dp-1)
                                             (monitor-pad-shown-p dp-2)))
                   (cons "pad-summoner" (list (monitor-pad-summoner dp-1)
                                              (monitor-pad-summoner dp-2)))
                   (cons "a hidden context's cells" (copy-alist (orrery.wm::context-cells other)))
                   (cons "last-monitor" (orrery.wm::context-last-monitor other))
                   (cons "a hidden cell's tree" (cell-tree far))
                   (cons "a hidden cell's floats" (cell-floating far))
                   (cons "a hidden cell's guests" (cell-guests far))
                   (cons "a hidden cell's displacement" (cell-displacement far))
                   (cons "the copied monitor's id" (wm-copied-monitor-id wm))
                   (cons "a claim's monitor" (orrery.wm::window-claim-monitor claim)))))
      (let ((before (facts))
            (changed nil))
        (ignore-errors
         (call-atomically
          (lambda ()
            (add-monitor wm)
            (setf (wm-monitors wm) (mru-raise (wm-monitors wm) dp-2)
                  (monitor-output dp-2) (sized-output 300 100)
                  (monitor-description dp-2) "A display"
                  (monitor-connector dp-2) "DP-3"
                  (monitor-held-context dp-2) other
                  (monitor-host dp-2) dp-1
                  (monitor-current-pad dp-1) other
                  (monitor-current-pad dp-2) other
                  (monitor-pad-shown-p dp-1) t
                  (monitor-pad-shown-p dp-2) t
                  (monitor-pad-summoner dp-1) (list 'seat nil nil)
                  (monitor-pad-summoner dp-2) (list 'seat nil nil)
                  (orrery.wm::context-last-monitor other) dp-2
                  (orrery.wm::window-claim-monitor claim) dp-2)
            (tile-last far 'a)
            (add-floats far (floats-in-box 'b))
            (setf (cell-guests far) (list (guest 'a (list (monitor-id dp-1))))
                  (cell-displacement far) (displacement (cell-tree far) (cell-floating far))
                  (wm-copied-monitor-id wm) (monitor-id dp-2))
            (setf changed (facts))
            (error "boom"))))
        (loop for (name . was) in before
              for (nil . then) in changed
              for (nil . now) in (facts)
              do (is (not (equal was then)) "the unit did not change ~A" name)
                 (is (equal was now) "~A is not as it was" name))))))

(test a-window-only-in-a-displacement-is-held-by-no-cell
  (destructuring-bind (tiled floating) (adopted-windows :tiled :floating)
    (let* ((wm (register-windows (two-monitor-wm :contexts '((:name nil))) tiled floating))
           (*wm* wm)
           (context (second (all-contexts wm)))
           (near (cell-of wm context "DP-1"))
           (before (state-snapshot wm)))
      (setf (cell-displacement near)
            (displacement (tree-of (list 'share-h nil tiled))
                          (boxed-floating-list (floats-in-box floating))))
      (dolist (window (list tiled floating))
        (is (null (window-contexts wm window)))
        (is (null (window-cells wm window))))
      (is (null (context-windows context)))
      (is-true (context-blank-p context))
      (is (null (mapcan #'cell-windows (orrery.wm::wm-cells wm))))
      ;; a snapshot holds the record itself, and nothing else of it differs
      (let ((after (state-snapshot wm))
            (monitor (monitor-id (monitor-on wm "DP-1"))))
        (is (eq (cell-displacement near)
                (cell-facts-displacement
                 (monitor-cell (find (context-id context) (snapshot-contexts after)
                                     :key #'live-context-id :test #'equal)
                               monitor))))
        (is-true (snapshot-equal before (with-cell after (context-id context) monitor
                                          :displacement nil)))))))

(test a-restore-keeps-the-identity-of-what-a-unit-changed
  (let* ((*wm* (scope-fixture))
         (cell (presented-cell *wm*))
         (tree (cell-tree cell))
         (window (window-named *wm* :a)))
    (ignore-errors
     (call-atomically (lambda ()
                        (edit-tree cell (lambda (tree)
                                          (tree-remove-windows tree (list window))))
                        (write-attribute-to-a *wm*)
                        (error "boom"))))
    (is (eq tree (cell-tree cell)) "the cell holds the tree it held")
    (is (null (window-attributes window)) "a reference held before sees the old value")
    (is (eq window (window-named *wm* :a)))))

(test a-context-made-in-a-failed-unit-is-gone-and-its-id-stays-issued
  (let ((*wm* (scope-fixture))
        (made nil))
    (ignore-errors
     (call-atomically (lambda ()
                        (setf made (add-context *wm*))
                        (error "boom"))))
    (let ((later (add-context *wm*)))
      (is (not (member made (all-contexts *wm*))) "the context is unreachable")
      (is (not (equal (context-id made) (context-id later))) "its id was issued again"))))

(defun scope-writer-wm ()
  "A fresh WM and a function of no arguments that writes in it: it names its
first context, through the real operation."
  (let ((wm (scope-fixture)))
    (values wm (lambda () (name-context wm (current-context wm) "renamed")))))

(defun is-unit-rolled-back (wm outcome)
  "Check that the unit that ended in OUTCOME left the first context of WM unnamed,
and no scope open."
  (is (null (first (context-names wm))) "~S left the context named" outcome)
  (is (null *scope*)))

(test a-throw-out-of-a-unit-rolls-back
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (is (eq :thrown (catch 'out
                        (call-atomically (lambda () (funcall write) (throw 'out :thrown))))))
      (is-unit-rolled-back wm :throw))))

(test a-restart-out-of-a-unit-rolls-back
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (is (eq :restarted (restart-case
                             (call-atomically (lambda ()
                                                (funcall write)
                                                (invoke-restart 'leave)))
                           (leave () :restarted))))
      (is-unit-rolled-back wm :restart))))

(test a-timeout-in-a-unit-rolls-back
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (is (eq :timed-out
              (handler-case
                  (sb-ext:with-timeout 0.05
                    (call-atomically (lambda ()
                                       (funcall write)
                                       (sb-thread:wait-on-semaphore
                                        (sb-thread:make-semaphore)))))
                (sb-ext:timeout () :timed-out))))
      (is-unit-rolled-back wm :timeout))))

(defun interrupted-unit-outcome (interruption)
  "Run a unit that writes, in another thread, and deliver INTERRUPTION, a function
of no arguments run in that thread, once the write is made and the unit waits.
Return (values WM the thread's outcome): the interruption's own signal caught
outside the unit, or :THROWN."
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let* ((written (sb-thread:make-semaphore))
           (thread (sb-thread:make-thread
                    (lambda ()
                      (let ((*wm* wm))
                        (catch 'out
                          (handler-case
                              (call-atomically
                               (lambda ()
                                 (funcall write)
                                 (sb-thread:signal-semaphore written)
                                 (sb-thread:wait-on-semaphore (sb-thread:make-semaphore))))
                            (sb-sys:interactive-interrupt () :interrupted))))))))
      (sb-thread:wait-on-semaphore written)
      (sb-thread:interrupt-thread thread interruption)
      (values wm (sb-thread:join-thread thread :timeout 10 :default :hung)))))

(test an-interactive-interrupt-in-a-unit-rolls-back
  (multiple-value-bind (wm outcome)
      (interrupted-unit-outcome (lambda () (error 'sb-sys:interactive-interrupt)))
    (is (eq :interrupted outcome))
    (is-unit-rolled-back wm :interrupt)))

(test an-unwind-delivered-into-a-unit-rolls-back
  (multiple-value-bind (wm outcome)
      (interrupted-unit-outcome (lambda () (throw 'out :thrown)))
    (is (eq :thrown outcome))
    (is-unit-rolled-back wm :unwind)))

(test a-committed-unit-keeps-its-writes-and-returns-every-value
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (is (equal '(1 2 3)
                 (multiple-value-list
                  (call-atomically (lambda () (funcall write) (values 1 2 3)))))
          "every value comes back")
      (is (equal "renamed" (first (context-names wm))))
      (is (null *scope*)))))

(test a-joined-call-opens-no-scope-of-its-own
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm)
          (images 0)
          (inside nil))
      (call-with-definitions
       (list (cons 'wm-image (lambda (old wm) (incf images) (funcall old wm))))
       (lambda ()
         (call-atomically
          (lambda ()
            (setf inside *scope*)
            ;; a failure the outer unit handles itself: no inner restore
            (catch 'out
              (call-atomically (lambda () (funcall write) (throw 'out nil))))
            (is (eq inside *scope*) "the inner call left the scope open")
            (is (equal "renamed" (first (context-names wm)))
                "the inner write stands until the outer unit ends"))))
       :wrapping t)
      (is (= 1 images) "the image was read once")
      (is (equal "renamed" (first (context-names wm))) "the outer unit committed"))))

(test a-unit-opens-only-on-the-wms-thread
  (let ((*wm* (scope-fixture)))
    (setf (wm-thread *wm*) (sb-thread:make-thread (lambda ())))
    (sb-thread:join-thread (wm-thread *wm*))
    (signals error (call-atomically (lambda () 1)))))

;;; call-unit: containment around the scope

(defun report-timeline (thunk wm)
  "The context names of WM at the moment each failure THUNK's containment points
report is reported, oldest first."
  (nth-value 1 (call-recording-reports
                thunk (lambda (&rest report)
                        (declare (ignore report))
                        (first (context-names wm))))))

(test a-failed-unit-is-reported-after-its-restore
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (is (equal '(nil)
                 (report-timeline
                  (lambda () (call-unit "a unit" (lambda () (funcall write) (error "boom"))))
                  wm))
          "the report saw the state already put back")
      (is (equal '((:contained "a unit" simple-error))
                 (mapcar #'butlast
                         (nth-value 1 (contained-reports
                          (lambda ()
                            (call-unit "a unit" (lambda () (error "boom"))))))))))))

(test a-unit-inside-an-open-unit-fails-the-outer-one-whole
  ;; RV-298 F-3: scopes do not nest, so neither does containment; a joined unit
  ;; that failed and was stopped would leave the outer unit to commit its edit
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let* ((*wm* wm)
           (outer-went-on nil)
           (reports (nth-value 1 (contained-reports
                                  (lambda ()
                                    (call-unit "the outer unit"
                                               (lambda ()
                                                 (call-unit "the inner unit"
                                                            (lambda ()
                                                              (funcall write)
                                                              (error "boom")))
                                                 (setf outer-went-on t))))))))
      (is-false outer-went-on "the outer unit went on past the inner failure")
      (is-unit-rolled-back wm :joined-failure)
      (is (equal '((:contained "the outer unit" simple-error))
                 (mapcar #'butlast reports))
          "expected one report, the outer unit's: ~S" reports))))

(test a-unit-returns-its-values-and-passes-keys-to-containment
  (let ((*wm* (scope-fixture)))
    (is (equal '(1 2) (multiple-value-list (call-unit "a unit" (lambda () (values 1 2))))))
    (is (eq :failed (call-unit "a unit" (lambda () (error "boom"))
                               :on-failure (constantly :failed))))))

(test a-unit-that-commits-notes-its-actor-and-one-that-fails-does-not
  (let* ((wm (scope-fixture))
         (*wm* wm))
    (contained-reports
     (lambda () (call-unit "a failing unit" (lambda () (error "boom")) :actor :user)))
    (is (null (wm-actors wm)))
    (call-unit "a unit" (constantly nil) :actor :agent)
    (call-unit "a unit with no actor" (constantly nil))
    (is (equal '(:agent) (wm-actors wm)))))

(test a-joined-unit-notes-no-actor-of-its-own
  (let* ((wm (scope-fixture))
         (*wm* wm))
    (call-unit "the outer unit"
               (lambda () (call-unit "the inner unit" (constantly nil) :actor :user))
               :actor :agent)
    (is (equal '(:agent) (wm-actors wm)))))

(test a-post-from-another-thread-survives-a-rollback-and-runs
  (let* ((*wm* (scope-fixture))
         (box (wm-mailbox *wm*))
         (ran '()))
    (is-fault-sound
     (with-fault ('write-window-attributes :witness (lambda () (attributes-of-a *wm*)))
       (handler-case
           (call-atomically
            (lambda ()
              (sb-thread:join-thread
               (sb-thread:make-thread
                (lambda () (post box (lambda () (push :ran ran))))))
              (write-attribute-to-a *wm*)))
         (injected-fault () nil))))
    (is (null (attributes-of-a *wm*)) "the unit rolled back")
    (is (null ran) "the post waits for the drain")
    (drain box)
    (is (equal '(:ran) ran) "the post survived and ran")))

;;; The owned globals: a unit that writes the style or a keymap variable and fails
;;; leaves the global value as it was. These trials set and read the global value
;;; itself, outside WITH-MANAGE-CONFIG, whose dynamic *STYLE* would hide a global
;;; that was not restored.

(defun attempt-unit (thunk &key fail)
  "Run THUNK as a unit of a fresh WM that this thread runs, so the REPL API
writes inline. With FAIL the unit then signals, and the signal is caught here."
  (let ((*wm* (scope-fixture)))
    (setf (wm-thread *wm*) sb-thread:*current-thread*)
    (ignore-errors
     (call-atomically (lambda ()
                        (funcall thunk)
                        (when fail (error "boom")))))))

(defun keymap-names ()
  "The keymap variables the REPL API has set."
  orrery.session::*keymap-names*)

(test a-failed-unit-puts-back-the-global-style
  (with-saved-style
    (setf *style* (make-style))
    (let ((before *style*))
      (attempt-unit (lambda () (set-style :inner-gap 9)) :fail t)
      (is (eq before *style*) "the failed unit left the style changed")
      (attempt-unit (lambda () (set-style :inner-gap 9)))
      (is (= 9 (style-inner-gap *style*)) "the control: a committed unit changes it"))))

(test a-failed-unit-puts-back-a-bound-key-and-the-keymap-names
  (with-saved-values (*test-keymap* orrery.session::*keymap-names*)
    (setf *test-keymap* (empty-keymap)
          orrery.session::*keymap-names* '())
    (flet ((bind-a () (bind "Super+a" 'foo :keymap '*test-keymap*)))
      (attempt-unit #'bind-a :fail t)
      (is (null (lookup *test-keymap* "Super+a")) "the key stayed bound")
      (is (null (keymap-names)) "the name stayed listed")
      (attempt-unit #'bind-a)
      (is (eq 'foo (lookup *test-keymap* "Super+a")) "the control: a committed unit binds")
      (is (equal '(*test-keymap*) (keymap-names))))))

(test a-failed-first-registration-leaves-the-name-unbound
  (with-saved-values (orrery.session::*keymap-names*)
    (let ((name (make-symbol "FRESH-KEYMAP")))
      (flet ((register () (eval (defkeymap-form name '("Super+a" foo)))))
        (attempt-unit #'register :fail t)
        (is (not (boundp name)) "the name was bound by a unit that failed")
        (attempt-unit #'register)
        (is (eq 'foo (lookup (symbol-value name) "Super+a"))
            "the control: a committed unit registers the keymap")))))

(test a-failed-unit-inside-a-config-binding-leaves-the-global-value
  (with-saved-values (*style* *test-keymap*)
    (setf *style* (make-style)
          *test-keymap* (empty-keymap))
    (let ((style *style*)
          (keymap *test-keymap*))
      (let ((*style* (make-style :inner-gap 3))
            (*test-keymap* (test-keymap "Super+b" 'bar)))
        (attempt-unit (lambda ()
                        (set-style :inner-gap 9)
                        (bind "Super+a" 'foo :keymap '*test-keymap*))
                      :fail t))
      (is (eq style *style*) "the global style was written")
      (is (eq keymap *test-keymap*) "the global keymap was written")
      (is (null (lookup *test-keymap* "Super+a")))
      (is (null (lookup *test-keymap* "Super+b"))))))

;;; A restore that fails ends the WM thread, and nothing is published from the
;;; state it left.

(defun failed-unit-trial (&key fail-restore)
  "Run, on the WM thread of a running WM, a unit that renames the first context
and fails; with FAIL-RESTORE the restore signals too. Answer (values the caller's
outcome, the (KIND WHAT CONDITION-TYPE) of each report, the publishes the WM's
subscriber saw). The thread is joined."
  (with-manage-config
    (multiple-value-bind (wm a b calls) (saved-wm)
      (declare (ignore a b))
      (multiple-value-bind (outcome reports)
          (call-recording-global-reports
           (lambda ()
             (with-running-wm (wm :may-abort fail-restore)
               (flet ((fail-the-unit ()
                        (call-in-wm-outcome
                         (lambda ()
                           (call-atomically
                            (lambda ()
                              (name-context wm (current-context wm) "renamed")
                              (error "boom")))))))
                 (if fail-restore
                     (let (outcome)
                       (is-fault-sound
                        (with-fault ('restore-image :at :before
                                                    :witness (lambda ()
                                                               (first (context-names wm))))
                          (setf outcome (fail-the-unit))))
                       outcome)
                     (fail-the-unit))))))
        (values outcome reports (call-count calls))))))

(test a-restore-that-signals-ends-the-wm-thread-and-publishes-nothing
  (multiple-value-bind (outcome reports published) (failed-unit-trial :fail-restore t)
    (is (typep outcome 'call-unwound) "the waiting caller got ~S" outcome)
    (is (equal '((:restore-failed "restoring a failed unit" injected-fault)) reports)
        "reported ~S" reports)
    (is (zerop published) "a subscriber saw the state the failed restore left")))

(test a-restore-that-works-leaves-the-wm-thread-running-and-publishes
  (multiple-value-bind (outcome reports published) (failed-unit-trial)
    (is (typep outcome 'simple-error) "the caller got ~S" outcome)
    (is (equal '((:contained "a call into the WM thread" simple-error)) reports)
        "reported ~S" reports)
    (is (= 1 published) "the sequence did not publish")))

;;; A call into the WM thread is one unit (DEC-441): the caller hears of it, its
;;; values or its error, only once it has committed or been put back, and its
;;; commit actions have run.

(test call-in-wm-puts-back-a-failed-calls-edit-before-the-caller-hears-the-error
  (let ((wm (scope-fixture))
        (name-the-caller-saw :unset))
    (call-recording-global-reports
     (lambda ()
       (with-running-wm (wm)
         (let ((outcome (call-in-wm-outcome
                         (lambda () (rename-current-context wm) (error "boom")))))
           (setf name-the-caller-saw (first (context-names wm)))
           (is (typep outcome 'simple-error) "the caller got ~S" outcome)))))
    (is (null name-the-caller-saw) "the failed call's edit was still there: ~S"
        name-the-caller-saw)))

(test call-in-wm-returns-multiple-values-and-keeps-a-committed-edit
  (let ((wm (scope-fixture)))
    (with-running-wm (wm)
      (is (equal '(1 2 "renamed")
                 (multiple-value-list
                  (call-in-wm (lambda ()
                                (rename-current-context wm)
                                (values 1 2 (first (context-names wm)))))))))
    (is (equal "renamed" (first (context-names wm))) "the committed edit was undone")))

(test call-in-wm-runs-commit-actions-after-the-call-and-before-the-caller-returns
  (let ((wm (scope-fixture))
        (log '()))
    (with-running-wm (wm)
      (call-in-wm (lambda ()
                    (at-commit "an action" (lambda () (push (if *scope* :in-scope :action) log)))
                    (push :body log)))
      (setf log (reverse log)))
    (is (equal '(:body :action) log) "the order was ~S" log)))

(test call-in-wm-runs-no-commit-action-of-a-failed-call
  (let ((wm (scope-fixture))
        (log '()))
    (call-recording-global-reports
     (lambda ()
       (with-running-wm (wm)
         (call-in-wm-outcome (lambda ()
                               (at-commit "an action" (lambda () (push :action log)))
                               (error "boom"))))))
    (is (null log) "a failed call ran ~S" log)))

;;; Commit actions: what a unit defers runs after its commit, with no scope open.

(defun deferred-requests ()
  "Defer, through AT-COMMIT, a window close and a drag's op_start: two of the
requests a unit reaches."
  (at-commit "close" (lambda () (rwm:river-window-v1-close (make-instance 'rwm:river-window-v1))))
  (at-commit "op-start" (lambda () (rwm:river-seat-v1-op-start-pointer (make-instance 'rwm:river-seat-v1)))))

(defun unit-sent (thunk)
  "The requests one CALL-UNIT of THUNK sends on a fresh WM, as REQUESTS-SENT
records them."
  (let ((*wm* (scope-fixture)))
    (requests-sent *manage-requests* (lambda () (call-unit "a unit" thunk)))))

(test a-failed-unit-sends-no-deferred-request
  (let ((calls (unit-sent (lambda () (deferred-requests) (error "boom")))))
    (is (equal '(("a unit" simple-error)) (contained-in calls)) "the unit's failure")
    (is (null (remove :contained calls :key #'first))
        "a request went out while the unit was open or after its rollback")))

(test a-committed-unit-sends-its-deferred-requests-after-the-commit-in-order
  (let ((calls (unit-sent #'deferred-requests)))
    (is (equal '(:close :op-start-pointer) (kinds calls)))
    (is (notany #'sent-in-scope-p calls) "a request went out inside the scope")))

(test a-failed-unit-posts-nothing-and-a-committed-one-posts-after-its-commit
  (let* ((*wm* (scope-fixture))
         (box (wm-mailbox *wm*))
         (posted '()))
    (flet ((defer-post ()
             (at-commit "post" (lambda () (post box (lambda () (push :posted posted)))))))
      (call-unit "failing" (lambda () (defer-post) (error "boom")))
      (drain box)
      (is (null posted) "the failed unit posted")
      (call-unit "committing" #'defer-post)
      (drain box)
      (is (equal '(:posted) posted) "the committed unit's post did not arrive"))))

(test commit-actions-run-in-registration-order-with-no-scope-open
  (let ((*wm* (scope-fixture))
        (log '()))
    (call-unit "a unit"
               (lambda ()
                 (at-commit "first" (lambda () (push (list :first *scope*) log)))
                 (at-commit "second" (lambda () (push (list :second *scope*) log)))))
    (is (equal '((:first nil) (:second nil)) (reverse log)))))

(test an-action-that-defers-runs-the-deferred-one-at-once
  (let ((*wm* (scope-fixture))
        (log '()))
    (call-unit "a unit"
               (lambda ()
                 (at-commit "outer"
                            (lambda ()
                              (push :outer-begins log)
                              (at-commit "inner" (lambda () (push :inner log)))
                              (push :outer-ends log)))))
    (is (equal '(:outer-begins :inner :outer-ends) (reverse log)))))

(test with-no-scope-open-at-commit-calls-the-action-at-once
  (let ((ran nil))
    (at-commit "now" (lambda () (setf ran t)))
    (is-true ran)))

(test a-joined-call-defers-onto-the-outer-units-commit
  (let ((*wm* (scope-fixture))
        (log '()))
    (call-unit "outer"
               (lambda ()
                 (call-atomically (lambda () (at-commit "inner" (lambda () (push :ran log)))))
                 (is (null log) "the joined call ran its action at its own end")))
    (is (equal '(:ran) log))))

;;; The sites that defer: a request, a post and a latch each go out at the commit.

(defun deferred-close ()
  "Close the first window of the WM, as a unit does."
  (request-close (window-named *wm* :a)))

(test a-failed-unit-closes-no-window-and-a-committed-one-closes-it-after-the-commit
  (let ((failed (unit-sent (lambda () (deferred-close) (error "boom"))))
        (committed (unit-sent #'deferred-close)))
    (is (null (calls-named :close failed)) "a failed unit closed a window")
    (is (equal '(:close) (kinds committed)))
    (is (notany #'sent-in-scope-p committed) "the close went out inside the scope")))

(defun post-to-manage-in-unit (thunk)
  "Run THUNK, which calls POST-TO-MANAGE, in a unit on a fresh WM with river
stubbed. Return (values the river requests sent, each (KEYWORD IN-SCOPE-P), and
the items left on the mailbox)."
  (let ((*wm* (scope-fixture))
        (sent '()))
    (call-with-river-stubbed *wm* (lambda () (call-unit "a unit" thunk))
                             :record (lambda (keyword)
                                       (push (list keyword (and *scope* t)) sent)))
    (values (nreverse sent) (queued-items (wm-mailbox *wm*)))))

(test a-failed-unit-posts-nothing-to-manage-and-a-committed-one-posts-after-the-commit
  (flet ((post-item ()
           (orrery.session:post-to-manage *wm* (lambda () :item))))
    (multiple-value-bind (sent queued)
        (post-to-manage-in-unit (lambda () (post-item) (error "boom")))
      (is (null sent) "a failed unit sent ~S" sent)
      (is (null queued) "a failed unit posted ~S" queued))
    (multiple-value-bind (sent queued) (post-to-manage-in-unit #'post-item)
      (is (equal '((:manage-dirty nil) (:flush nil)) sent))
      (is (= 1 (length queued)) "the committed unit posted ~S" queued))))

;;; A posted item is its own unit when the mailbox runs it, whatever posted it.

(defun context-name-after-posted-item (item-of)
  "Post to the WM, with POST-TO-MANAGE, the item ITEM-OF makes of the function that
names the WM's first context, drain its mailbox, and return (values that context's
name, the WM's open scope after the drain)."
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (call-with-river-stubbed
       wm (lambda () (orrery.session:post-to-manage wm (funcall item-of write))))
      (contained-reports (lambda () (drain (wm-mailbox wm))))
      (values (first (context-names wm)) *scope*))))

(test a-posted-item-that-fails-leaves-the-wm-as-it-was
  (multiple-value-bind (name scope)
      (context-name-after-posted-item
       (lambda (write) (lambda () (funcall write) (error "boom"))))
    (is (null name) "the failed item left the context named ~S" name)
    (is (null scope)))
  (is (equal "renamed"
             (context-name-after-posted-item (lambda (write) write)))
      "the item that returns did not keep its edit"))

(test a-posted-item-run-by-manage-puts-back-a-global-keymap
  ;; The unit a posted item opens is inside MANAGE's *RESTORE-FAILED* binding, and
  ;; its OWN-GLOBAL takes effect there, not only in a test's own unit.
  (with-saved-values (*test-keymap* orrery.session::*keymap-names*)
    (let ((before (empty-keymap)))
      (setf *test-keymap* before
            orrery.session::*keymap-names* '())
      (flet ((manage-item (item)
               (let ((wm (scope-fixture)))
                 (call-with-river-stubbed
                  wm (lambda () (orrery.session:post-to-manage wm item)))
                 (manage-sent wm))))
        (manage-item (lambda ()
                       (orrery.session::store-keymap '*test-keymap* (empty-keymap))
                       (error "boom")))
        (is (eq before *test-keymap*) "the failed item left the keymap changed")
        (is (null (keymap-names)) "the failed item left the name listed")
        (manage-item (lambda ()
                       (orrery.session::store-keymap '*test-keymap* (empty-keymap))))
        (is (not (eq before *test-keymap*)) "the control: a committed item changes it")))))

;;; The lifecycle posts are not part of a unit (DEC-441): made at once, even inside
;;; a unit that then fails.

(test the-lifecycle-posts-are-made-at-once-inside-a-failing-unit
  (dolist (post (list #'orrery.session:release-restore-hold
                      #'orrery.session::record-init-file-load))
    (multiple-value-bind (sent queued)
        (post-to-manage-in-unit (lambda ()
                                  (funcall post *wm*)
                                  (error "boom")))
      (is (equal '(:manage-dirty :flush) (mapcar #'first sent))
          "~S requested no manage sequence: ~S" post sent)
      (is (= 1 (length queued)) "~S left ~S queued" post queued))))

;;; A commit action that fails is logged :effect, and the unit stays committed.

(defun committed-unit-outcome (thunk)
  "Run THUNK, which defers actions, in a unit that names the first context of a
fresh WM, with the sink recording. Return (values the unit's value, the
(KIND WHAT CONDITION-TYPE) of each report, the first context's name)."
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm))
      (multiple-value-bind (value reports)
          (contained-reports
           (lambda ()
             (call-unit "a unit" (lambda () (funcall write) (funcall thunk) :done))))
        (values value (mapcar #'butlast reports) (first (context-names wm)))))))

(test a-failing-action-is-logged-as-an-effect-and-the-next-action-runs
  (let ((log '()))
    (multiple-value-bind (value reports name)
        (committed-unit-outcome
         (lambda ()
           (at-commit "first" (lambda () (error "boom")))
           (at-commit "second" (lambda () (push :second log)))))
      (is (eq :done value) "the caller saw ~S" value)
      (is (equal "renamed" name) "the unit's write was rolled back")
      (is (equal '((:effect "first" simple-error)) reports))
      (is (equal '(:second) log) "the next action did not run"))))

(test an-interrupt-pending-at-the-first-actions-entry-is-logged-as-an-effect
  (let ((log '()))
    (multiple-value-bind (value reports name)
        (committed-unit-outcome
         (lambda ()
           (leave-interrupt-pending)
           (at-commit "first" (lambda () (push :first log)))
           (at-commit "second" (lambda () (push :second log)))))
      (is (eq :done value) "the caller saw ~S" value)
      (is (equal "renamed" name) "the committed unit was undone")
      (is (equal '((:effect "first" sb-sys:interactive-interrupt)) reports))
      (is (equal '(:second) log) "the later action did not run"))))

(test an-interrupt-inside-an-action-is-logged-as-an-effect
  (let ((log '()))
    (multiple-value-bind (value reports name)
        (committed-unit-outcome
         (lambda ()
           (at-commit "first" (lambda () (error 'sb-sys:interactive-interrupt)))
           (at-commit "second" (lambda () (push :second log)))))
      (is (eq :done value) "the caller saw ~S" value)
      (is (equal "renamed" name) "the committed unit was undone")
      (is (equal '((:effect "first" sb-sys:interactive-interrupt)) reports))
      (is (equal '(:second) log) "the later action did not run"))))

(test an-interrupt-pending-at-a-commit-with-no-actions-is-logged-not-raised
  (multiple-value-bind (value reports name)
      (committed-unit-outcome #'leave-interrupt-pending)
    (is (eq :done value) "the caller saw ~S" value)
    (is (equal "renamed" name) "the committed unit was undone")
    (is (equal '((:effect "draining interrupts at a commit" sb-sys:interactive-interrupt))
               reports))))

;;; The fixtures that run production code open its units (EX-5): a unit asked for
;;; inside them finds *WM* bound, as it is on the WM thread.

(defun scope-seen-from (run)
  "Whether a CALL-ATOMICALLY made inside RUN opened a scope. RUN is a function
of a probe thunk and runs it where production code would."
  (let ((seen nil))
    (funcall run (lambda ()
                   (call-atomically (lambda () (setf seen (and *scope* t))))))
    seen))

(test the-manage-fixtures-run-a-mailbox-item-inside-a-scope-it-can-open
  (flet ((mailbox-item-run-by (sent)
           (scope-seen-from (lambda (probe)
                              (let ((wm (scope-fixture)))
                                (post-all wm probe)
                                (funcall sent wm))))))
    (is-true (mailbox-item-run-by #'manage-sent) "MANAGE-SENT opened no scope")
    (is-true (mailbox-item-run-by #'manage-recorded) "MANAGE-RECORDED opened no scope")))

(test the-adoption-fixture-runs-a-claims-callback-inside-a-scope-it-can-open
  (is-true
   (scope-seen-from
    (lambda (probe)
      (let ((wm (make-pad-wm :pads '())))
        (orrery.wm::add-window-claim
         :claim (app-id-p "claimed") (find-context wm "pad") :box '(0 0 1/2 1/2)
         :callback (lambda (window) (declare (ignore window)) (funcall probe))
         :lifetime 100 :wm wm)
        (arriving-window wm "claimed")
        (adopt-windows wm))))
   "ADOPT-WINDOWS opened no scope"))

;;; What a unit does not undo, and where it does not open (DEC-441, DEC-287)

(test a-subscriber-added-in-a-failed-unit-stays-registered
  ;; The subscriber list is no owned state: a socket subscription whose call is
  ;; put back leaves its subscriber to its own lifecycle (SUBSCRIBE closes the
  ;; queue; the next publish removes a closed subscriber).
  (let ((wm (scope-fixture))
        (subscriber (lambda (&rest arguments) (declare (ignore arguments)) nil)))
    (let ((*wm* wm))
      (contained-reports
       (lambda ()
         (call-unit "a subscription"
                    (lambda ()
                      (add-state-subscriber wm subscriber)
                      (error "orrery test: the unit fails after the add"))))))
    (is (member subscriber (wm-state-subscribers wm) :test #'eq)
        "the rollback removed the subscriber")))

(test a-call-in-wm-on-the-wm-thread-joins-the-open-unit
  ;; A same-thread call-in-wm opens no second scope: its write is put back with the
  ;; outer unit's, and the image is read once.
  (multiple-value-bind (wm write) (scope-writer-wm)
    (let ((*wm* wm)
          (images 0))
      (setf (wm-thread wm) sb-thread:*current-thread*)
      (call-with-definitions
       (list (cons 'wm-image (lambda (old wm) (incf images) (funcall old wm))))
       (lambda ()
         (contained-reports
          (lambda ()
            (call-unit "outer" (lambda ()
                                 (call-in-wm write)
                                 (error "orrery test: the outer unit fails"))))))
       :wrapping t)
      (is (= 1 images) "the joined call read an image of its own")
      (is (null (first (context-names wm))) "the joined call's write was not put back"))))

(test a-call-in-wm-with-no-wm-running-opens-no-scope-and-acts-at-once
  ;; Off the WM thread there is no unit: the function runs here and a deferred
  ;; action runs where it is deferred, not at a commit.
  (let ((log '()))
    (let ((*wm* nil))
      (call-in-wm-if-running
       (lambda ()
         (push *scope* log)
         (at-commit "an action" (lambda () (push :action log)))
         (push :body log))))
    (is (equal '(:body :action nil) log) "the order was ~S" log)))

;;;; The command oracle (EX-3): a command that fails part-way, entered through the
;;;; boundary that makes it a unit, leaves what independent readers read as it was,
;;;; whichever of its writes the fault falls before or after, and publishes nothing.

(defun two-seat-moving-wm (&rest container-move-wm-keys)
  "A CONTAINER-MOVE-WM of CONTAINER-MOVE-WM-KEYS with a second seat and an output
a fresh plan is evaluated in, so the readers have two seats' focus and a geometry
to read."
  (let ((wm (apply #'container-move-wm :seats (list (make-seat :one) (make-seat :two))
                   container-move-wm-keys)))
    (push (sized-output 100 100 :monitor (focused-monitor wm)) (wm-outputs wm))
    wm))

(defun detach-oracle-wm ()
  "A two-seat WM whose source context tiles :a :b :c, :b the first seat's focus
and :c before it the second's, with an insertion hint on :b; the destination
context tiles :x and :b."
  (let* ((wm (two-seat-moving-wm :source-tree '(share-h () :a :b :c)
                                 :source-focus '(:a :b)
                                 :destination-tree '(share-h () :x :b)
                                 :destination-focus '(:x :b)))
         (cell (presented-cell wm)))
    (focus-in-order (second (wm-seats wm)) cell (registered-windows wm :c :b))
    (set-hint cell (first (registered-windows wm :b)) :bottom)
    wm))

(defun press-bound-to (wm command)
  "The reports one press of Super+x makes on the first seat of WM, with COMMAND
bound to it in the root keymap: the press is posted and WM runs one sequence."
  (let ((*root-keymap* (test-keymap "Super+x" command)))
    (contained-in (manage-after-posting
                   wm (orrery.wm::press-work wm (first (wm-seats wm)) (parse-key "Super+x"))))))

(test detach-from-context-through-a-key-binding-is-all-or-nothing
  ;; IMP-099: DETACH-WINDOW's writes, one after another: the stale plan and the hint,
  ;; the cell's tree, every seat's occurrences, the sequence. The press runs its target
  ;; as one unit, so a failure between any two puts them all back.
  (check-command-oracle #'detach-oracle-wm
                        (lambda (wm) (press-bound-to wm 'detach-window))
                        '(orrery.wm::expect-departure orrery.wm::store-collections
                          orrery.wm::forget-occurrences orrery.wm::tidy-contexts)
                        :unwritten '((orrery.wm::expect-departure :before))))

(defun move-oracle-wm ()
  "A two-seat WM whose source context outlines the container of :b :c :d :g, the
first seat on :b and the second on :c, and whose destination context tiles :x
under an insertion hint on it."
  (let ((wm (two-seat-moving-wm :source-focus '(:b)
                                :destination-tree '(share-h () :x)
                                :destination-focus '(:x))))
    (focus-in-order (second (wm-seats wm)) (presented-cell wm) (registered-windows wm :g :c))
    (set-hint (destination-cell wm) (first (registered-windows wm :x)) :bottom)
    (select-up wm 1)))

(defun reports-of-posted-item (wm item)
  "The reports made when ITEM is posted to WM with POST-TO-MANAGE, as a command
posts its work, and one sequence runs it."
  (call-with-river-stubbed wm (lambda () (orrery.session:post-to-manage wm item)))
  (contained-in (manage-sent wm)))

(test the-container-move-through-a-posted-item-is-all-or-nothing
  ;; RV-078 F-3: the moved windows stand in the destination's tree before they leave
  ;; the source's, and a failure between the two must leave neither done.
  (check-command-oracle #'move-oracle-wm
                        (lambda (wm)
                          (reports-of-posted-item wm (lambda () (move-to-next-context))))
                        '(orrery.wm::entry-position orrery.wm::expect-departure
                          orrery.wm::store-edited-trees orrery.wm::remember-windows
                          orrery.wm::forget-cell-windows orrery.wm::tidy-contexts)
                        :unwritten '((orrery.wm::entry-position :before))))

(defun activation-oracle-wm ()
  "A two-seat WM publishing its workspaces to a bar, whose current context tiles
:a and :b, :b the first seat's focus and :a the second's, and whose context named
\"web\" tiles :c, which both seats last had in focus. A third context follows."
  (destructuring-bind (a b c) (adopted-windows :a :b :c)
    (let* ((seats (list (make-seat :one) (make-seat :two)))
           (wm (make-test-wm :workspace-manager :workspace-manager :seats seats
                             :tree (list 'share-h nil a b) :focus (list a b)
                             :contexts (list (list :name "web" :tree (list 'share-h nil c)
                                                   :focus (list c))))))
      (register-windows wm a b c)
      (focus-in-order (second seats) (presented-cell wm) (list b a))
      (focus-in-order (second seats) (cell-of wm "web") (list c))
      (let ((output (sized-output 100 100 :monitor (focused-monitor wm))))
        (setf (output-proxy output) :output
              (wm-outputs wm) (list output)))
      wm)))

(defun published-workspace (wm context-name)
  "The proxy of the workspace WM's bar shows for the context named CONTEXT-NAME,
after WM publishes its workspaces."
  (first (find context-name (bar-view (workspaces-sent wm)) :key #'second :test #'equal)))

(test a-context-switch-through-a-workspace-activation-is-all-or-nothing
  ;; The bar's request runs as one unit (DEC-441): a failure between the writes of
  ;; the switch puts back the sequence, both seats' keyboards and the focus they keep.
  (let (web)
    (check-command-oracle (lambda ()
                            (let ((wm (activation-oracle-wm)))
                              (setf web (published-workspace wm "web"))
                              wm))
                          (lambda (wm)
                            (reports-made-by (lambda () (request-activation wm web))))
                          '(orrery.wm::enter-context (orrery.wm::end-gesture 1)
                            (orrery.wm::end-gesture 2) orrery.wm::tidy-contexts)
                          :settle (lambda (wm) (let ((*wm* wm)) (publish-state wm)))
                          :unwritten '((orrery.wm::enter-context :before)))))

(defun keymap-readings (wm)
  "What the first seat of WM, whose mode is *TEST-KEYMAP*, reads of it: what a
press of Super+a would run, and the triggers reconciliation would bind."
  (let ((keymap (orrery.wm::live-keymap wm (first (wm-seats wm)))))
    (list (keymap-lookup keymap (parse-key "Super+a"))
          (sort (mapcar #'key-string (orrery.wm::bindable-triggers wm keymap)) #'string<))))

(defun keymap-oracle-wm ()
  "A two-seat WM tiling :a :b :c whose first seat is in the mode *TEST-KEYMAP*,
left empty and unlisted, as a session that has bound nothing."
  (setf *test-keymap* (empty-keymap)
        orrery.session::*keymap-names* '())
  (let ((wm (two-seat-moving-wm :source-tree '(share-h () :a :b :c) :source-focus '(:a :b)
                                :destination-tree '(share-h () :x))))
    (setf (seat-keymap (first (wm-seats wm))) '*test-keymap*)
    wm))

(defun wm-thread-reports (wm thunk)
  "The reports made when THUNK, called into the WM thread of WM from a helper
thread, ends in a failure, as RUN-TRIAL's ENTER answers them."
  (declare (ignore wm))
  (reports-made-by (lambda () (call-in-wm-outcome thunk)) :global t))

(test a-keymap-edit-through-call-in-wm-is-all-or-nothing
  ;; The call is one unit on the WM thread: a failure after the bind puts back the
  ;; keymap variable, its name in the list and what the seat would bind, with the
  ;; context the call renamed.
  (with-saved-values (*test-keymap* orrery.session::*keymap-names*)
    (apply #'check-command-oracle #'keymap-oracle-wm
           (lambda (wm)
             (wm-thread-reports wm (lambda ()
                                     (bind "Super+a" 'foo :keymap '*test-keymap*)
                                     (rename-current-context wm))))
           '(bind name-context)
           :unwritten '((bind :before))
           (on-wm-thread (lambda (wm) (append (oracle-readings wm) (keymap-readings wm)))))))

(defun register-test-keymap (name)
  "Register NAME, a symbol with no value, as a keymap binding Super+a, as a config's
DEFKEYMAP does."
  (eval (defkeymap-form name '("Super+a" foo))))

(test a-first-registration-through-call-in-wm-is-undone-with-the-call
  (let ((name (make-symbol "FRESH-KEYMAP")))
    (with-saved-values (orrery.session::*keymap-names*)
      (flet ((registered-p (wm)
               (declare (ignore wm))
               (list (boundp name) (member name orrery.session::*keymap-names*))))
        (apply #'check-command-oracle #'keymap-oracle-wm
               (lambda (wm)
                 (wm-thread-reports wm (lambda ()
                                         (register-test-keymap name)
                                         (rename-current-context wm))))
               '(register-test-keymap name-context)
               :unwritten '((register-test-keymap :before))
               (on-wm-thread (lambda (wm) (append (oracle-readings wm) (registered-p wm)))))))))

(defun style-oracle-wm ()
  "A two-seat WM tiling :a :b :c, under the zero style as the global style."
  (setf *style* (make-style))
  (two-seat-moving-wm :source-tree '(share-h () :a :b :c) :source-focus '(:a :b)
                      :destination-tree '(share-h () :x)))

(test a-style-edit-through-call-in-wm-is-all-or-nothing
  ;; The WM thread here reads the global style (:GLOBAL-STYLE), as the session's
  ;; does: a binding of its own would hide a style a rollback left written.
  (with-saved-style
    (apply #'check-command-oracle #'style-oracle-wm
           (lambda (wm)
             (wm-thread-reports wm (lambda ()
                                     (set-style :inner-gap 9)
                                     (rename-current-context wm))))
           '(set-style name-context)
           :unwritten '((set-style :before))
           (on-wm-thread #'oracle-readings :global-style t))))

(test a-failed-call-in-a-config-binding-leaves-the-global-style-and-keymap-for-the-next-sequence
  ;; An init file edits through bindings of its own; the call that fails there must
  ;; not write the global values, which the next sequence on the WM thread reads.
  (with-saved-values (*style* *test-keymap* orrery.session::*keymap-names*)
    (setf *style* (make-style)
          *test-keymap* (empty-keymap)
          orrery.session::*keymap-names* '())
    (let ((style *style*)
          (keymap *test-keymap*)
          (wm (scope-fixture)))
      (call-recording-global-reports
       (lambda ()
         (with-running-wm (wm)
           (call-in-wm-outcome
            (lambda ()
              (let ((*style* (make-style :inner-gap 3))
                    (*test-keymap* (test-keymap "Super+b" 'bar)))
                (set-style :inner-gap 9)
                (bind "Super+a" 'foo :keymap '*test-keymap*)
                (error "orrery test: the call fails"))))
           (destructuring-bind (global-style global-keymap names)
               (call-in-wm (lambda ()
                             (list (sb-ext:symbol-global-value '*style*)
                                   *test-keymap*
                                   orrery.session::*keymap-names*)))
             (is (eq style global-style) "the global style was written")
             (is (eq keymap global-keymap) "the next sequence reads another keymap")
             (is (null (lookup global-keymap "Super+a")) "the key stayed bound")
             (is (null names) "the name stayed listed"))))))))

;;;; SL-052 PHASE-07: a command that spawns and then fails keeps the launch and
;;;; loses the claim (ADR-006 invariant 6).

(defun spawn-claiming-command ()
  (spawn "cmd" :attributes '(("project" . "acme"))))

(defun spawn-then-fail-command ()
  (spawn-claiming-command)
  (error "orrery test: the command fails after the spawn"))

(defmacro with-spawn-wm ((wm) &body body)
  "Run BODY with WM a spawnable CLAIM-WM running as *WM* on this thread."
  `(with-claim-wm (,wm now)
     (make-spawnable ,wm)
     (setf (wm-thread ,wm) sb-thread:*current-thread*)
     (let ((*wm* ,wm))
       ,@body)))

(defun arrives-of-pid (wm pid)
  "A window of PID that arrives in WM and goes through one manage sequence."
  (let ((window (arriving-window wm "foot")))
    (setf (orrery.wm::window-pid window) pid)
    (manage-sent wm)
    window))

(test a-command-that-fails-after-a-spawn-keeps-the-launch-and-loses-the-claim
  (let ((recorded nil))
    (call-with-definitions
     ;; the activations as the release step finds them, after the failed unit
     (list (cons 'orrery.wm::bind-activations
                 (lambda (old wm now)
                   (setf recorded (copy-list (orrery.wm::wm-activations wm)))
                   (funcall old wm now))))
     (lambda ()
       (with-spawn-wm (wm)
         (let ((earlier (first (wm-windows wm))))
           (send-activation wm earlier "earlier")
           (multiple-value-bind (requests reports)
               (spawn-sent (lambda () (press-bound-to wm 'spawn-then-fail-command)))
             (is (= 1 (length reports)) "reported ~S" reports)
             (is (equal '(:add-token :flush :launch) (kinds requests))
                 "sent ~S" requests))
           (is (equal (list (cons earlier "earlier")) recorded)
               "the release step found ~S" recorded)
           (is (null (orrery.wm::wm-window-claims wm)))
           (is (null (orrery.wm::wm-holds wm)))
           ;; neither the launched process's window nor a stranger's waits
           (dolist (pid (list *launched-pid* nil))
             (let ((window (arrives-of-pid wm pid)))
               (is-true (placed-in-p wm (current-context wm) window))
               (is (null (orrery.wm::window-attributes window))))))))
     :wrapping t)))

(test a-command-that-spawns-leaves-its-claim
  (with-spawn-wm (wm)
    (multiple-value-bind (requests reports)
        (spawn-sent (lambda () (press-bound-to wm 'spawn-claiming-command)))
      (is (null reports) "reported ~S" reports)
      (is (equal '(:add-token :flush :launch) (kinds requests)) "sent ~S" requests))
    (is (= 1 (length (orrery.wm::wm-window-claims wm))))
    (is (equal '(("project" . "acme"))
               (orrery.wm::window-attributes (arrives-of-pid wm *launched-pid*))))))

(test a-failed-settling-of-the-displays-leaves-no-output-matched-and-the-next-does-it-all
  ;; (EVENT STEP): PLUG returns the display whose windows DP-1 has, UNPLUG takes it; STEP
  ;; fails once the unit has given or taken the output.
  (loop for (event step) in '((:plug orrery.wm::take-windows-back)
                              (:unplug orrery.wm::displace-monitor))
        do (multiple-value-bind (wm seat near far a b) (two-display-wm)
             (declare (ignore seat))
             (let* ((*wm* wm)
                    (display (monitor-on wm "DP-2"))
                    (host (and (eq event :plug) (monitor-on wm "DP-1"))))
               (when host
                 (unplug wm "DP-2"))
               (let ((before (list (cell-windows near) (cell-windows far))))
                 (if host
                     (setf (output-identity (announce wm "DP-2")) (display-identity "DP-2" ""))
                     (orrery.wm::forget-output wm (monitor-output display)))
                 (multiple-value-bind (fault reports)
                     (contained-reports
                      (lambda ()
                        (with-fault (step) (is (null (settle-monitors wm))))))
                   (declare (ignore fault))
                   (is (= 1 (length reports)) "~A reported ~S" event reports))
                 (is (null (monitor-output display)) "~A" event)
                 (is (eq host (monitor-host display)) "~A" event)
                 (is (equal before (list (cell-windows near) (cell-windows far))) "~A" event))
               (settle-displays wm)
               (is (equal (if host (list (list a) (list b)) (list (list a b) '()))
                          (list (cell-windows near) (cell-windows far)))
                   "~A" event)))))
