;;;; The cell: the tree and its latest plan, and the WM's operations on it.
;;;; Hand-built WMs, no compositor. Windows are symbols, so any request a test
;;;; provokes by mistake signals: a symbol has no proxy.

(in-package #:orrery/tests)

(def-suite* cell :in :unit)

(defun stale-plan ()
  "A non-empty plan, of the sort a failed or skipped arrange must discard."
  (plan-from-literal '((a 0 0 10 10))))

(define-condition orrery-test-grave (serious-condition) ()
  (:documentation "A serious condition that is not an ERROR, to escape a rule."))

;;; Defaults

(test cell-defaults
  "A new cell's root takes the first of the rules, which the test binds to a
list led by a rule other than master-stack; its plan starts empty."
  (let* ((*rules* '(share-v share-h overlay tabbed master-stack))
         (cell (make-cell :minter (counting-minter))))
    (is-tree '(share-v ()) (cell-tree cell))
    (is (null (plan-windows (cell-plan cell))))
    (is (null (plan-containers (cell-plan cell))))
    (is (null (plan-style (cell-plan cell))))
    (is (equalp (origin-camera) (cell-camera cell)))))

;;; The insertion hint

(test a-new-cell-has-no-hint-and-set-hint-replaces-it
  (let ((cell (make-cell :minter (counting-minter))))
    (is (null (cell-hint cell)))
    (is (equal '(a :bottom) (hint-data (set-hint cell 'a :bottom))))
    (is (equal '(a :bottom) (hint-data (cell-hint cell))))
    (set-hint cell 'b :left)
    (is (equal '(b :left) (hint-data (cell-hint cell))))))

(test take-hint-returns-the-hint-and-clears-it
  (let ((cell (make-cell :minter (counting-minter))))
    (is (null (take-hint cell)))
    (set-hint cell 'a :bottom)
    (is (equal '(a :bottom) (hint-data (take-hint cell))))
    (is (null (cell-hint cell)))
    (is (null (take-hint cell)))))

;;; edit-tree

(test edit-tree-stores-and-returns-the-new-tree
  (let* ((cell (make-cell :tree (tree-of '(share-h () a)) :minter (counting-minter)))
         (seen nil)
         (result (edit-tree cell (lambda (tree)
                                   (setf seen tree)
                                   (tree-of '(share-v () b))))))
    (is-tree '(share-h () a) seen)
    (is-tree '(share-v () b) result)
    (is (eq result (cell-tree cell)))))

;;; The minter: ids of a cell's containers

(defun make-cell-without-a-minter ()
  "Call MAKE-CELL with no minter. Through FUNCALL of the name, so that the
compiler does not warn about the missing argument at this call."
  (funcall 'make-cell))

(test make-cell-without-a-minter-is-an-error
  (signals error (make-cell-without-a-minter))
  (is (string= "A cell needs a minter."
               (handler-case (make-cell-without-a-minter)
                 (error (condition) (princ-to-string condition))))))

(test a-new-cells-root-has-an-id
  (is-ids '(1) (cell-tree (make-cell :minter (counting-minter))))
  (is-ids '(1 a (2 b c))
          (cell-tree (make-cell :tree (tree-of '(share-h () a (share-v () b c)))
                                :minter (counting-minter)))))

(test edit-tree-leaves-no-container-without-an-id
  (let* ((cell (make-cell :tree (tree-of '(master-stack () a b c))
                          :minter (counting-minter)))
         (result (edit-tree cell (lambda (tree) (tree-group tree 'b '(b c) 'share-v)))))
    (is-ids '(1 a (2 b c)) result)
    (is (eq result (cell-tree cell)))))

(test an-edit-that-changes-nothing-leaves-the-tree-eq
  (let* ((cell (make-cell :tree (tree-of '(master-stack () a b))
                          :minter (counting-minter)))
         (before (cell-tree cell)))
    (is (eq before (edit-tree cell #'identity)))
    (is (eq before (cell-tree cell)))))

(test an-edit-that-returns-a-different-root-keeps-the-id-that-root-carries
  (let* ((minter (counting-minter))
         (cell (make-cell :tree (tree-of '(share-h () a)) :minter minter))
         (other (stamped '(share-v () b) minter)))
    (edit-tree cell (constantly other))
    (is-ids '(2 b) (cell-tree cell))
    (is (eq other (cell-tree cell)))))

(test an-edit-that-returns-a-root-with-no-id-gets-a-new-one
  (let ((cell (make-cell :tree (tree-of '(share-h () a)) :minter (counting-minter))))
    (edit-tree cell (lambda (tree)
                      (declare (ignore tree))
                      (tree-of '(share-v () b))))
    (is-ids '(2 b) (cell-tree cell))))

;;; The minter: the WM owns it, and windows and containers draw from it

(test the-default-context-and-cell-use-the-wms-minter
  (let* ((minter (counting-minter))
         (wm (wm-with-minter minter)))
    (is (eq minter (wm-minter wm)))
    (is-ids '(2) (cell-tree (presented-cell wm)))
    (is (= 5 (funcall minter))
        "construction took exactly four ids from the WM's minter: the context's, then its cell's root, then the pinned context's and its cell's root")))

(test a-window-id-and-a-container-id-from-one-wm-never-collide
  (let* ((wm (wm-with-minter (counting-minter)))
         (window (announce-window wm nil nil)))
    (edit-tree (presented-cell wm)
               (lambda (tree)
                 (declare (ignore tree))
                 (tree-of '(master-stack () a (share-v () b c)))))
    ;; construction draws 4 ids (the context, its cell's root, the pinned context,
    ;; its cell's root), so the window takes the 5th.
    (is (= 5 (window-id window)))
    (is-ids '(6 a (7 b c)) (cell-tree (presented-cell wm)))))

(test announce-window-gives-each-window-a-distinct-id-and-adds-it-last
  (let* ((wm (wm-with-minter (counting-minter)))
         (first-window (announce-window wm :p1 :n1))
         (second-window (announce-window wm :p2 :n2)))
    (is (not (eql (window-id first-window) (window-id second-window))))
    (is (equal (list first-window second-window) (wm-windows wm)))
    (is (eq :p2 (window-proxy second-window)))))

(test an-id-issued-to-a-closed-window-is-not-issued-to-a-container
  ;; The context takes w and its cell's root x, the pinned context p and its
  ;; cell's root q. The generator offers y again after the window that holds it
  ;; has gone; a minter that forgot issued ids would give that y to the new
  ;; container.
  (let* ((wm (wm-with-minter (make-minter :generate (scripted-generator '("w" "x" "p" "q" "y" "y" "z")))))
         (window (announce-window wm nil nil)))
    (is (equal "y" (window-id window)))
    (setf (wm-windows wm) '())
    (edit-tree (presented-cell wm) (lambda (tree)
                                   (declare (ignore tree))
                                   (tree-of '(share-v () a))))
    (is-ids '("z" a) (cell-tree (presented-cell wm)))))

(test a-window-has-the-id-it-is-given-and-none-by-default
  (is (null (window-id (make-window nil nil))))
  (is (eql 7 (window-id (make-window :proxy :node 7)))))

;;; cell-remove-windows

(test cell-remove-windows-empties-the-plan-and-edits-the-tree
  (let ((cell (make-cell :tree (tree-of '(master-stack () a b c))
                         :plan (stale-plan)
                         :minter (counting-minter))))
    (cell-remove-windows cell '(a z))
    (is-tree '(master-stack () b c) (cell-tree cell))
    (is (null (plan-windows (cell-plan cell))) "the stale plan survived the removal")))

;;; cell-remove-windows and the hint

(test cell-remove-windows-clears-a-hint-on-a-removed-window
  (let ((cell (make-cell :tree (tree-of '(master-stack () a b c))
                         :plan (stale-plan)
                         :minter (counting-minter))))
    (set-hint cell 'b :bottom)
    (cell-remove-windows cell '(b z))
    (is (null (cell-hint cell)) "the hint on a removed window survived")
    (is (null (plan-windows (cell-plan cell))))
    (is-tree '(master-stack () a c) (cell-tree cell))))

(test cell-remove-windows-keeps-a-hint-on-a-window-that-stays
  (let ((cell (make-cell :tree (tree-of '(master-stack () a b c)) :minter (counting-minter))))
    (set-hint cell 'a :bottom)
    (cell-remove-windows cell '(b))
    (is (equal '(a :bottom) (hint-data (cell-hint cell))))))

;;; reap-closed-windows

(test reap-empties-the-plan-before-it-destroys-any-proxy
  ;; The window has no proxy, so destroying it signals; the tree and plan must
  ;; already be clean by then.
  (let* ((closed (make-window nil nil))
         (wm (make-test-wm :tree (list 'master-stack nil 'a closed)
                           :plan (make-plan :windows (list (cons closed (placement (rect 0 0 10 10)))))
                           :seats '())))
    (setf (window-closed-p closed) t
          (wm-windows wm) (list closed))
    (handler-case (orrery.wm::reap-closed-windows wm)
      (error () nil))
    (is (null (plan-windows (cell-plan (presented-cell wm))))
        "the plan still names the closed window")
    (is-tree '(master-stack () a) (cell-tree (presented-cell wm)))))

(test reap-destroys-the-proxies-after-the-chrome-and-leaves-no-history-of-the-window
  (let* ((closed (make-window :closed-window :closed-node))
         (staying (make-window :staying-window :staying-node))
         (seats (list (make-seat :one) (make-seat :two)))
         (wm (make-test-wm :tree (list 'master-stack nil closed staying) :seats seats))
         (cell (presented-cell wm)))
    (dolist (seat seats)
      (focus-in-order seat cell (list staying closed))
      (setf (seat-focus seat :another-cell) closed))
    (setf (window-closed-p closed) t
          (wm-windows wm) (list closed staying))
    (let ((named-at-destroy :unset))
      (is (equal (list (list :chrome wm closed)
                       (list :destroy-node :closed-node)
                       (list :destroy-window :closed-window))
                 (requests-sent
                  (cons (cons :chrome 'orrery.wm::destroy-window-chrome)
                        *manage-requests*)
                  (lambda () (orrery.wm::reap-closed-windows wm))
                  ;; at the first proxy request, does any history name it?
                  :results (list (cons :destroy-node
                                       (lambda (&rest arguments)
                                         (declare (ignore arguments))
                                         (setf named-at-destroy
                                               (some (lambda (seat)
                                                       (find closed (seat-history seat)
                                                             :key #'occurrence-window))
                                                     seats))
                                         nil))))))
      (is (null named-at-destroy)
          "a seat's history still named the window when its proxy went"))
    (dolist (seat seats)
      (is (notany (lambda (entry) (eq closed (occurrence-window entry)))
                  (seat-history seat))
          "a seat's history still names the reaped window")
      (is (eq staying (seat-focus seat cell))))))

;;; presented-cell

(test presented-cell-is-the-current-contexts-cell
  (let* ((wm (make-test-wm :tree '(share-h () a)))
         (cell (presented-cell wm)))
    (is-tree '(share-h () a) (cell-tree cell))
    (is (eq cell (presented-cell wm)))
    (let ((*wm* wm))
      (is (eq cell (presented-cell))))
    (is (not (eq cell (presented-cell (make-test-wm)))))))

;;; The WM thread guard: PRESENTED-CELL and CURRENT-SEAT

(test presented-cell-and-current-seat-off-thread-name-call-in-wm
  (let ((wm (wm-on-another-thread)))
    (dolist (reader (list #'presented-cell #'current-seat))
      (let ((text (error-text reader wm)))
        (is (and text (search "call-in-wm" text))
            "~S off the WM thread signalled ~S" reader text)))))

(test showing-cell-off-thread-names-call-in-wm
  ;; SHOWING-CELL reads PRESENTED-CELL, so the guard runs before the membership
  ;; test: a window this WM does not hold still signals.
  (let* ((wm (wm-on-another-thread))
         (window (adopted-window 'a :a))
         (text (error-text (lambda (wm) (showing-cell window wm)) wm)))
    (is (and text (search "call-in-wm" text))
        "SHOWING-CELL off the WM thread signalled ~S" text)))

(test presented-cell-and-current-seat-pass-on-the-wm-thread-or-without-one
  (let ((wm (make-test-wm)))
    (is (null (wm-thread wm)))
    (let ((cell (presented-cell wm))
          (seat (current-seat wm)))
      (is (eq seat (first (wm-seats wm))))
      (setf (wm-thread wm) sb-thread:*current-thread*)
      (is (eq cell (presented-cell wm)))
      (is (eq seat (current-seat wm))))))

;;; place-in-context

(defun place-into (form &key seat-focus (policy :after-focused) windows hint)
  "Place each of WINDOWS, in order, into a cell holding the tree FORM, with
*NEW-WINDOW-POLICY* bound to POLICY, the cell's hint set to HINT, a list
\(TARGET SIDE), when given, and, when SEAT-FOCUS, one seat focused there.
Return the tree form, the seat's focus (NIL without a seat), and, when HINT
was given, the cell's hint afterwards (NIL: it lapsed)."
  (let ((wm (make-test-wm :tree form
                          :seats (and seat-focus (list (make-seat :seat)))
                          :focus (and seat-focus (list seat-focus))))
        (*new-window-policy* policy))
    (when hint
      (apply #'set-hint (presented-cell wm) hint))
    (dolist (window windows)
      (place-in-context wm (current-seat wm) (list window) (current-context wm)))
    (values (cell-form wm)
            (seat-focus (first (wm-seats wm)) (presented-cell wm))
            (and hint (hint-data (cell-hint (presented-cell wm)))))))

(test place-in-context-inserts-after-the-focused-window-and-focuses-it
  (multiple-value-bind (form focus)
      (place-into '(master-stack () a b c) :seat-focus 'a :windows '(x y))
    (is (equal '(master-stack () a x y b c) form))
    (is (eq 'y focus))))

(test place-in-context-without-a-seat-lands-last
  (is (equal '(master-stack () a b x)
             (place-into '(master-stack () a b) :windows '(x)))))

(test place-in-context-honours-the-position-policy
  (is (equal '(master-stack () x a b)
             (place-into '(master-stack () a b) :seat-focus 'b :policy :first
                                                :windows '(x))))
  (is (equal '(master-stack () a b x)
             (place-into '(master-stack () a b) :seat-focus 'a :policy :last
                                                :windows '(x)))))

;;; place-in-context and a run-h strip

(test place-in-context-with-policy-last-makes-a-run-h-roots-new-window-its-last-column
  (multiple-value-bind (form focus)
      (place-into '(run-h (:width 1/3) a b c) :seat-focus 'a :policy :last
                                              :windows '(x y))
    (is (equal '(run-h (:width 1/3) a b c x y) form))
    (is (eq 'y focus))))

;;; place-in-context and the hint

(test place-in-context-uses-a-hint-on-the-focused-window-once
  (multiple-value-bind (form focus hint)
      (place-into '(share-h () a b) :seat-focus 'a :hint '(a :bottom)
                                    :windows '(x))
    (is (equal '(share-h () (share-v () a x) b) form))
    (is (eq 'x focus))
    (is (null hint) "the hint outlived the adopt")))

(test place-in-context-ignores-a-hint-on-a-window-that-is-not-focused
  (multiple-value-bind (form focus hint)
      (place-into '(share-h () a b) :seat-focus 'a :hint '(b :bottom)
                                    :windows '(x))
    (is (equal '(share-h () a x b) form))
    (is (eq 'x focus))
    (is (null hint) "an unused hint survived the adopt")))

(test place-in-context-gives-the-hint-to-the-first-of-several-windows
  (multiple-value-bind (form focus hint)
      (place-into '(share-h () a b) :seat-focus 'a :hint '(a :bottom)
                                    :windows '(x y))
    (is (equal '(share-h () (share-v () a x y) b) form))
    (is (eq 'y focus))
    (is (null hint) "the hint outlived the first adopt")))

(test place-in-context-without-a-seat-takes-the-hint-and-lands-last
  (multiple-value-bind (form focus hint)
      (place-into '(master-stack () a b) :hint '(a :bottom) :windows '(x))
    (is (equal '(master-stack () a b x) form))
    (is (null focus))
    (is (null hint) "the hint survived an adopt with no seat")))

;;; The hint as cell state: the real split command, place-in-context and
;;; cell-remove-windows, with explicit focus changes. See design § Verification.

(defun split-wm (form focus split)
  "A WM whose cell holds the tree FORM and whose one seat focuses FOCUS, after
the command SPLIT (split-down, say) has run."
  (let ((wm (make-test-wm :tree form :focus (list focus))))
    (run-command wm split)
    wm))

(defun form-after-placing (wm window)
  "Place WINDOW into WM's current context as a new window under the placement
policy this function binds; return the literal for the cell's tree."
  (let ((*new-window-policy* :after-focused))
    (place-in-context wm (current-seat wm) (list window) (current-context wm))
    (cell-form wm)))

(test an-unused-hint-lapses-at-the-next-adopt
  (let* ((wm (split-wm (named-form :flat-row) 'a 'split-down))
         (seat (first (wm-seats wm))))
    (setf (seat-focus seat (presented-cell wm)) 'b)
    (is (equal '(share-h () a b x c) (form-after-placing wm 'x)))
    (setf (seat-focus seat (presented-cell wm)) 'a)
    ;; the hint persisting would give (share-h () (share-v () a y) b x c)
    (is (equal '(share-h () a y b x c) (form-after-placing wm 'y)))))

(test a-focus-change-leaves-the-hint-in-place
  (let* ((wm (split-wm (named-form :flat-row) 'a 'split-down))
         (seat (first (wm-seats wm))))
    (setf (seat-focus seat (presented-cell wm)) 'b)
    (setf (seat-focus seat (presented-cell wm)) 'a)
    (is (equal '(share-h () (share-v () a x) b c) (form-after-placing wm 'x)))))

(test a-second-split-replaces-the-hint
  (let ((wm (split-wm (named-form :flat-row) 'a 'split-down)))
    (run-command wm 'split-up)
    (is (equal '(share-h () (share-v () x a) b c) (form-after-placing wm 'x)))))

(test removing-the-split-target-clears-the-hint
  (let ((wm (split-wm (named-form :flat-row) 'a 'split-down)))
    (is (equal '(a :bottom) (hint-data (cell-hint (presented-cell wm)))))
    (cell-remove-windows (presented-cell wm) '(a))
    (is (null (cell-hint (presented-cell wm))))))

(defun split-by-second-seat (primary-focus)
  "A WM over (share-h () a b) with two seats, the primary focused on
PRIMARY-FOCUS and the second on b, after the second ran split-down."
  (let* ((primary (make-seat :primary))
         (second (make-seat :second))
         (wm (make-test-wm :tree '(share-h () a b)
                           :seats (list primary second))))
    (focus-in-order primary (presented-cell wm) (list primary-focus))
    (focus-in-order second (presented-cell wm) '(b))
    (run-command-as wm second 'split-down)
    wm))

(test a-hint-from-another-seats-focus-is-not-honoured-and-lapses
  ;; honouring it would give (share-h () a (share-v () b x))
  (let ((wm (split-by-second-seat 'a)))
    (is (equal '(share-h () a x b) (form-after-placing wm 'x)))
    (is (null (cell-hint (presented-cell wm))))))

(test a-hint-from-another-seat-on-the-primary-focus-is-honoured
  (let ((wm (split-by-second-seat 'b)))
    (is (equal '(share-h () a (share-v () b x)) (form-after-placing wm 'x)))))

(test a-hint-is-taken-once
  (let* ((wm (split-wm (named-form :flat-row) 'a 'split-up))
         (seat (first (wm-seats wm))))
    (is (equal '(share-h () (share-v () x a) b c) (form-after-placing wm 'x)))
    (setf (seat-focus seat (presented-cell wm)) 'a)
    ;; taking the hint again would give (share-v () x y a)
    (is (equal '(share-h () (share-v () x a y) b c) (form-after-placing wm 'y)))))

;;; replan

(defparameter *replan-area* (rect 0 0 800 600)
  "The area the replan tests evaluate in.")

(defun replanned-with (rule-function &key (area *replan-area*))
  "Replan, twice, a cell holding a stale plan and a one-rule tree over (a b)
whose rule is RULE-FUNCTION, in AREA. Return the text of the error each replan
signals, or NIL, and the cell."
  (with-rules ((root))
    (let ((cell (make-cell :tree (tree-of (list root nil 'a 'b))
                           :plan (stale-plan)
                           :minter (counting-minter))))
      (with-rule-functions ((root rule-function))
        (flet ((replan-error ()
                 (error-text (lambda () (replan cell (cell-inputs cell area))))))
          (let ((first (replan-error)))
            (values first (replan-error) cell)))))))

(test replan-stores-and-returns-the-plan-of-the-tree-in-the-area
  (let* ((cell (make-cell :tree (tree-of '(share-h () a b))
                          :plan (stale-plan)
                          :minter (counting-minter)))
         (style (make-style))
         (plan (replan cell (cell-inputs cell (rect 0 0 100 50) :style style))))
    (is (eq plan (cell-plan cell)))
    (is-plan '((a 0 0 50 50) (b 50 0 50 50)) plan)
    (is (eq style (plan-style plan)))))

(test replan-with-a-failing-rule-signals-and-leaves-the-plan-empty
  (multiple-value-bind (first second cell)
      (replanned-with (lambda (children params rect active)
                        (declare (ignore children params rect active))
                        (error "orrery-test-rule-boom")))
    (is (search "orrery-test-rule-boom" first)
        "the replan did not signal the rule's condition: ~S" first)
    (is (search "orrery-test-rule-boom" second)
        "a second replan should signal again, got ~S" second)
    (is (null (plan-windows (cell-plan cell))))))

(test replan-of-a-share-rule-with-no-axis-signals-and-leaves-the-plan-empty
  ;; the rule signals, as any rule failure does
  (with-rule-traits (('share-h :transparent-p t))
    (let* ((cell (make-cell :tree (tree-of '(share-h () a b)) :plan (stale-plan)
                            :minter (counting-minter))))
      (is-true (error-text (lambda () (replan cell (cell-inputs cell *replan-area*))))
               "the share rule with no axis did not signal")
      (is (null (plan-windows (cell-plan cell)))))))

(test replan-without-an-area-empties-the-plan-and-calls-no-rule
  (let ((calls 0))
    (multiple-value-bind (first second cell)
        (replanned-with (lambda (children params rect active)
                          (declare (ignore children params rect active))
                          (incf calls)
                          '())
                        :area nil)
      (is (null first) "signalled without an area: ~S" first)
      (is (null second) "signalled without an area: ~S" second)
      (is (null (plan-windows (cell-plan cell))))
      (is (zerop calls) "the rule ran ~D time~:P without an area" calls))))

(test replan-empties-the-plan-when-a-non-error-condition-escapes-a-rule
  (with-rules ((root))
    (let ((cell (make-cell :tree (tree-of (list root nil 'a 'b))
                           :plan (stale-plan)
                           :minter (counting-minter))))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore children params rect
                                                     active))
                                    (error 'orrery-test-grave))))
        (handler-case (replan cell (cell-inputs cell *replan-area*))
          (serious-condition () nil)))
      (is (null (plan-windows (cell-plan cell)))
          "the stale plan survived an escaping condition"))))

;;; evaluate-cell: a plan without storing it

(test evaluate-cell-returns-the-plan-of-the-tree-and-stores-nothing
  (let* ((stale (stale-plan))
         (cell (make-cell :tree (tree-of '(share-h () a b)) :plan stale :minter (counting-minter)))
         (tree (cell-tree cell))
         (style (make-style))
         (plan (evaluate-cell (cell-inputs cell (rect 0 0 100 50) :style style))))
    (is-plan '((a 0 0 50 50) (b 50 0 50 50)) plan)
    (is (eq style (plan-style plan)))
    (is (eq stale (cell-plan cell)) "evaluate-cell stored a plan")
    (is (eq tree (cell-tree cell)))))

(test evaluate-cell-without-an-area-is-empty-and-stores-nothing
  (let* ((stale (stale-plan))
         (cell (make-cell :tree (tree-of '(share-h () a b)) :plan stale :minter (counting-minter)))
         (plan :unset)
         (warnings (warnings-from
                    (lambda ()
                      (setf plan (evaluate-cell (cell-inputs cell nil)))))))
    (is (plan-p plan))
    (is (null (plan-windows plan)))
    (is (null (plan-containers plan)))
    (is (null (plan-style plan)))
    (is (null warnings) "evaluate-cell without an area warned: ~S" warnings)
    (is (eq stale (cell-plan cell)))))

(test evaluate-cell-with-a-failing-rule-signals-and-stores-nothing
  (with-rules ((root))
    (let* ((stale (stale-plan))
           (cell (make-cell :tree (tree-of (list root nil 'a 'b)) :plan stale :minter (counting-minter))))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore children params rect active))
                                    (error "orrery-test-rule-boom"))))
        (is (search "orrery-test-rule-boom"
                    (error-text #'evaluate-cell (cell-inputs cell *replan-area*)))))
      (is (eq stale (cell-plan cell))))))

;; a reserve result that cannot be used fails like a rule's
(test evaluate-cell-with-an-invalid-reserve-signals-and-stores-nothing
  (with-rules ((root :reserve reserve) (reserve))
    (let* ((stale (stale-plan))
           (cell (make-cell :tree (tree-of (list root nil 'a 'b)) :plan stale :minter (counting-minter))))
      (with-rule-functions ((reserve (lambda (params rect style)
                                       (declare (ignore params style))
                                       ;; a single value: no content
                                       (values rect)))
                            (root (lambda (children params rect active)
                                    (declare (ignore params active))
                                    (mapcar (lambda (child)
                                              (declare (ignore child))
                                              (placement rect))
                                            children))))
        (let ((text (error-text #'evaluate-cell (cell-inputs cell *replan-area*))))
          (is (search "ROOT" text) "the condition does not name the rule: ~S" text)))
      (is (eq stale (cell-plan cell))))))

;;; plan-inputs and fresh-plan

(test plan-inputs-are-the-wms-area-and-the-primary-seats-history
  (let ((wm (make-test-wm :seats (list (make-seat :one) (make-seat :two))
                          :focus '(a b)
                          :area '(0 0 800 600))))
    (setf (seat-focus (second (wm-seats wm)) (presented-cell wm)) 'c)
    (let ((inputs (plan-inputs wm)))
      (is (equalp (rect 0 0 800 600) (plan-inputs-area inputs)))
      (is (equal '(b a) (plan-inputs-history inputs))))
    (setf (seat-removed-p (first (wm-seats wm))) t)
    (let ((inputs (plan-inputs wm)))
      (is (equalp (rect 0 0 800 600) (plan-inputs-area inputs)))
      (is (equal '(c) (plan-inputs-history inputs))
          "a removed first seat did not yield the primary seat to the second"))))

(test plan-inputs-answer-the-current-style
  (let ((wm (make-test-wm :area '(0 0 800 600)))
        (mine (test-style :inner-gap 3)))
    (with-saved-style
      (setf *style* mine)
      (is (eq mine (plan-inputs-style (plan-inputs wm)))))))

(test plan-inputs-answer-the-cells-own-forest
  (destructuring-bind (a b f) (adopted-windows :a :b :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a f b)
                             :floating (floats-in-box (list f :minimised :on))
                             :area '(0 0 800 600)))
           (cell (presented-cell wm))
           (inputs (plan-inputs wm cell)))
      (is (equal (list b a) (plan-inputs-history inputs))
          "the focus history keeps the minimised float")
      (is (eq (cell-tree cell) (plan-inputs-tree inputs)))
      (is (eq (cell-floating cell) (plan-inputs-floating inputs))))))

(test the-stacking-reaches-the-stored-plan-and-a-change-of-it-makes-it-stale
  (destructuring-bind (a b f) (adopted-windows :a :b :f)
    (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a f b)
                             :floating (floats-in-box (list f :minimised :on))
                             :area '(0 0 800 600)))
           (cell (presented-cell wm))
           (inputs (plan-inputs wm cell))
           (stacking (plan-inputs-stacking inputs)))
      (is (equal (list b f a) stacking) "the windows the cell owns, shaded ones too")
      (flet ((replanned (given)
               (replan cell (plan-inputs-with inputs :stacking given))))
        (is (equal (list f a b) (plan-stacking (replanned (list f a b)))))
        (is-false (orrery.wm::cell-plan-current-p wm cell)
                  "a plan of another stacking is current")
        (replanned (copy-list stacking))
        (is-true (orrery.wm::cell-plan-current-p wm cell))))))

(test fresh-plan-evaluates-the-cell-and-stores-nothing
  (with-zero-style
    (let* ((stale (stale-plan))
           (wm (make-test-wm :tree '(share-h () a b) :plan stale
                             :area '(0 0 100 50)))
           (cell (presented-cell wm)))
      (is-plan '((a 0 0 50 50) (b 50 0 50 50)) (fresh-plan wm))
      (is (eq stale (cell-plan cell)) "fresh-plan stored a plan")
      (edit-tree cell (lambda (tree)
                        (declare (ignore tree))
                        (tree-of '(share-h () a b c d))))
      (is-plan '((a 0 0 25 50) (b 25 0 25 50) (c 50 0 25 50) (d 75 0 25 50))
               (fresh-plan wm) "fresh-plan did not see the tree edit")
      (is (eq stale (cell-plan cell)))
      (is-plan '((a 0 0 25 50) (b 25 0 25 50) (c 50 0 25 50) (d 75 0 25 50))
               (run-command wm #'fresh-plan) "fresh-plan did not default to *wm*"))))

(test a-fresh-plan-shows-no-zoom-where-the-stored-plan-shows-one
  ;; A drag holds a fresh plan of the state it leaves (DRAG-START), not the plan
  ;; ARRANGE stored: ARRANGE stores the zoom a maximised tile shows, the fresh
  ;; plan shows none, so a drag moves the tiles that zoom hides (SL-029
  ;; PHASE-12, EX-1). Real windows, as ARRANGE records each window's informed
  ;; zoom.
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-test-wm :tree (list 'share-h nil a b) :focus (list a)
                               :area '(0 0 100 50)))
             (cell (presented-cell wm)))
        (mark-in-cell cell a :maximized :on)
        (arranged wm)
        (is (eq :maximized (plan-zoom-of (cell-plan cell) a))
            "fixture: ARRANGE stored no zoom for the maximised tile")
        (is (null (plan-zooms (fresh-plan wm cell)))
            "the fresh plan shows the zoom: a drag would start with the tiles hidden")
        (is (eq :maximized (plan-zoom-of (cell-plan cell) a))
            "fresh-plan stored its plan")))))

(test fresh-plan-off-the-wm-thread-names-call-in-wm
  (let ((text (error-text #'fresh-plan (wm-on-another-thread))))
    (is (and text (search "call-in-wm" text))
        "fresh-plan off the WM thread signalled ~S" text)))

(test fresh-plan-passes-on-the-wm-thread-or-without-one
  (let ((wm (make-test-wm :tree '(share-h () a b) :area '(0 0 100 50))))
    (is (null (error-text #'fresh-plan wm)))
    (setf (wm-thread wm) sb-thread:*current-thread*)
    (is (null (error-text #'fresh-plan wm)))))

;;; arrange: the focus a rule sees

(defun active-item-seen (&rest focused)
  "The name of the window a rule is given as the active child's item when
arranging (rule () a b) in a WM whose primary seat focuses, in order, the
window each of FOCUSED names (no seat if none). Real windows, where the rest
of this file uses symbols: arranging records each window's informed zoom."
  (with-rules ((root))
    (let* ((windows (adopted-windows :a :b))
           (wm (make-test-wm :tree (list* root nil windows)
                             :seats (and focused (list (make-seat :seat)))
                             :focus (mapcar (lambda (name)
                                              (find name windows :key #'window-proxy))
                                            focused)
                             :area '(0 0 800 600)))
           (seen :unset))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore params rect))
                                    (setf seen (child-item active))
                                    (loop repeat (length children)
                                          collect (placement (rect 0 0 0 0))))))
        (run-command wm #'arrange wm))
      (window-proxy seen))))

(test arrange-activates-the-child-the-primary-seat-focused-last
  (is (eq :b (active-item-seen :a :b)))
  (is (eq :a (active-item-seen :b :a))))

(test arrange-without-a-seat-activates-the-first-child
  (is (eq :a (active-item-seen))))

;;; adopt-new-windows

(test adopt-new-windows-keeps-a-window-new-when-adopting-it-fails
  (let* ((window (make-window nil nil))
         (wm (make-test-wm :seats '()))
         (*new-window-policy* :bogus))
    (setf (wm-windows wm) (list window))
    (handler-case (orrery.wm::adopt-new-windows wm)
      (error () nil))
    (is (orrery.wm::window-new-p window)
        "the window was marked adopted though adoption failed")))

;;; Window labels

(test window-label-is-the-title-else-the-app-id-else-empty
  (flet ((label (title app-id)
           (let ((window (make-window nil nil)))
             (setf (window-title window) title
                   (window-app-id window) app-id)
             (window-label window))))
    (is (string= "" (window-label (make-window nil nil))))
    (is (string= "notes" (label "notes" nil)))
    (is (string= "foot" (label nil "foot")))
    (is (string= "" (label nil nil)))
    (is (string= "notes" (label "notes" "foot")))))

;;; A style that is not a style

(test arrange-reports-and-stores-the-empty-plan-when-the-style-is-not-a-style
  (let* ((wm (make-test-wm :tree '(master-stack () a b)
                           :plan (stale-plan)
                           :area '(0 0 800 600)))
         (not-a-style :not-a-style)
         (reports (let ((*style* not-a-style))
                    (nth-value 1 (contained-reports (lambda () (arrange wm)))))))
    (is (= (length (shown-cells wm)) (length reports))
        "expected one contained failure per shown cell, got ~S" reports)
    (let ((plan (cell-plan (presented-cell wm)))
          (empty (make-plan)))
      (is (and (null (plan-windows plan))
               (null (plan-containers plan))
               (eq (plan-style empty) (plan-style plan)))
          "the stored plan is not the empty plan"))))

;;; render

(test render-with-an-empty-plan-sends-nothing
  (let ((wm (make-test-wm :tree '(master-stack () a b))))
    (finishes (render wm))))

(test render-records-the-cell-it-drew-even-with-an-empty-plan
  (let ((wm (make-test-wm :tree '(master-stack () a b))))
    (is (null (wm-rendered-layers wm)) "nothing has been drawn yet")
    (render wm)
    (is (equal (cons (presented-cell wm) :tiled) (first (wm-rendered-layers wm))))))

;;; The appliers: the river requests arrange and render send

(test render-sends-each-operation
  (with-zero-style
    ;; An 800x600 output at (100 50). W2 is smaller on both axes, so render
    ;; centres it: (100 + 200, 50 + 150).
    (let* ((w1 (sized-window :w1 :w1-node 800 600))
           (w2 (sized-window :w2 :w2-node 400 300))
           (w3 (sized-window :w3 :w3-node 800 300))
           (wm (make-test-wm :tree (list 'overlay nil w1 w2 w3)
                             :focus (list w1)
                             :area '(100 50 800 600)))
           (proposals '((:propose-dimensions :w1 800 600)
                        (:propose-dimensions :w2 800 600)
                        (:propose-dimensions :w3 800 600))))
      (is (equal (append proposals
                         '((:show :w1) (:set-position :w1-node 100 50)
                           (:set-content-clip-box :w1 0 0 800 600)
                           (:hide :w2) (:hide :w3)
                           (:place-top :w1-node)))
                 (requests-sent *render-requests* (lambda () (arrange wm) (render wm)))))
      (setf (seat-focus (first (wm-seats wm)) (presented-cell wm)) w2)
      ;; the clip is the tile in the window's own frame: W2 draws from (300
      ;; 200) in a tile from (100 50), so the tile starts 200 left, 150 up
      (is (equal (append proposals
                         '((:hide :w1)
                           (:show :w2) (:set-position :w2-node 300 200)
                           (:set-content-clip-box :w2 -200 -150 800 600)
                           (:hide :w3)
                           (:place-top :w2-node)))
                 (requests-sent *render-requests* (lambda () (arrange wm) (render wm))))))))

;;; set_content_clip_box is since version 3, and river makes each window object
;;; at the version its manager is bound at (RV-096 F-1). The tests below bind the
;;; manager's version, never *CONTENT-CLIP-SINCE*, as the exit-session ones do.

(defun content-clip-boxes-sent (river-version)
  "The set-content-clip-box requests one arrange and render send to a river whose
window manager global is bound at RIVER-VERSION, with one window tiling the
output."
  (with-zero-style
    (let* ((w (sized-window :w :w-node 800 600))
           (wm (make-test-wm :tree (list 'overlay nil w)
                             :focus (list w)
                             :manager (river-manager river-version)
                             :area '(100 50 800 600))))
      (calls-named :set-content-clip-box
                   (requests-sent *render-requests*
                                  (lambda () (arrange wm) (render wm)))))))

(test render-trims-a-client-on-a-river-at-the-version-that-offers-the-content-clip
  (is (equal '((:set-content-clip-box :w 0 0 800 600))
             (content-clip-boxes-sent 3))))

(test render-lets-a-client-draw-unclipped-on-a-river-below-that-version
  (is (null (content-clip-boxes-sent 2))))

(test adopt-new-windows-sends-use-ssd-and-capabilities-once-beside-set-tiled
  (let* ((a (make-window :a-proxy :a-node))
         (b (make-window :b-proxy :b-node))
         (wm (make-test-wm :seats '())))
    (setf (wm-windows wm) (list a b))
    (let ((adopted (requests-sent *adoption-requests*
                                  (lambda () (orrery.wm::adopt-new-windows wm))))
          (again (requests-sent *adoption-requests*
                                (lambda () (orrery.wm::adopt-new-windows wm)))))
      (dolist (kind '(:set-tiled :use-ssd :set-capabilities))
        (is (equal '(:a-proxy :b-proxy)
                   (mapcar #'second (calls-named kind adopted)))
            "~S requests: ~S" kind adopted))
      (is (null again) "a second manage step sent ~S" again))))

;;; Floating: a cell's floating list sits beside its tree. A window that floats
;;; needs a box (BOXED-WINDOW); a cell is read through FLOATING-FORM and
;;; CELL-WINDOWS.

(test cell-remove-windows-drops-a-floating-windows-entry-and-leaves-the-tree-eq
  (with-rules ((op) (tr :transparent-p t))
    (destructuring-bind (f g) (adopted-windows :f :g)
      ;; normalising this tree would collapse the one-child container
      (let* ((cell (cell-with-floats `(,op () a (,tr () b))
                                     (floats-in-box f g)))
             (tree (cell-tree cell)))
        (cell-remove-windows cell (list f))
        (is (equal (list (list g)) (floating-form cell)))
        (is (eq tree (cell-tree cell)) "removing a float rebuilt the tree")))))

(test cell-remove-windows-drops-tiles-and-floats-together-and-keeps-the-other-floats
  (with-rules ((op))
    (destructuring-bind (f g) (adopted-windows :f :g)
      (let ((cell (cell-with-floats `(,op () a b)
                                    (floats-in-box f (list g :maximized :on)))))
        (cell-remove-windows cell (list 'a f 'z))
        (is-tree `(,op () b) (cell-tree cell))
        (is (equal `((,g :maximized :on)) (floating-form cell)))))))

(test add-floating-appends-an-entry-with-its-marks-and-its-box
  (destructuring-bind (f g) (adopted-windows :f :g)
    (let ((cell (cell-with-floats '(master-stack () a) (floats-in-box f))))
      (add-floating cell (child g 1 '(:maximized :on) nil (rect 0 0 1 1)))
      (is (equal `((,f) (,g :maximized :on)) (floating-form cell)))
      (is (equalp (rect 0 0 1 1) (floating-box cell g))))))

(test add-floating-refuses-a-child-with-no-box
  (let ((cell (cell-with-floats '(master-stack () a) '()))
        (boxed (boxed-window :boxed)))
    (signals error (add-floating cell (child boxed)))
    (is (null (floating-form cell)))))

(defun float-container (cell form)
  "Float the container of the literal FORM in *FLOAT-BOX* in CELL; return it, as CELL
holds it."
  (add-floating cell (child (tree-of form) 1 nil nil (apply #'rect *float-box*)))
  (child-item (first (last (cell-floating cell)))))

(test a-floating-container-is-a-member-of-the-cell-with-an-id-on-each-container
  (let* ((cell (cell-with-floats '(share-h () a) '()))
         (container (float-container cell '(share-h () b (share-v () c d)))))
    (is (equal '(a b c d) (cell-windows cell)))
    (dolist (window '(a b d))
      (is-true (cell-holds-window-p cell window)))
    (is-false (cell-holds-window-p cell 'z))
    (is (= 3 (length (remove-duplicates
                      (mapcar #'container-id
                              (append (tree-containers (cell-tree cell))
                                      (tree-containers container))))))
        "each container has an id of its own")))

(test windows-leaving-a-floating-container-leave-a-plain-float-in-its-box
  (destructuring-bind (b c) (adopted-windows :b :c)
    (let* ((cell (cell-with-floats '(share-h () a) '()))
           (box (rect 1/8 1/8 3/4 3/4)))
      (float-container cell `(tabbed () ,b ,c))
      (setf (floating-box cell c) box)
      (cell-remove-windows cell (list b))
      (is (equal `((,c)) (floating-form cell)))
      (is (equalp box (floating-box cell c)))
      (is (null (orrery.wm::window-remembered-box b)) "b had no box of its own to remember")
      (cell-remove-windows cell (list c))
      (is (null (floating-form cell)))
      (is (equalp box (orrery.wm::window-remembered-box c))))))

(test an-edit-of-the-holding-tree-is-stored-where-the-item-is
  (let* ((cell (cell-with-floats '(share-h () a b) '()))
         (tree (cell-tree cell)))
    (float-container cell '(share-h () c d))
    (edit-holding-tree cell 'c (lambda (held) (tree-swap held 'c :next)))
    (is (equal '(((share-h () d c))) (floating-form cell)))
    (is (eq tree (cell-tree cell)))
    (let ((floating (cell-floating cell)))
      (edit-holding-tree cell 'a (lambda (held) (tree-swap held 'a :next)))
      (is-tree '(share-h () b a) (cell-tree cell))
      (is (eq floating (cell-floating cell))))))

(test a-new-root-for-a-floating-container-keeps-its-box
  ;; An edit may put the root in a new container, so nothing may find the entry by id
  (let ((cell (cell-with-floats '(share-h () a) '())))
    (float-container cell '(share-h () b c))
    (edit-holding-tree cell 'b (lambda (held)
                                 (container 'share-v :children (list (child held) (child 'd)))))
    (is (equal '(((share-v () (share-h () b c) d))) (floating-form cell)))
    (is (equalp (apply #'rect *float-box*) (floating-box cell 'd)))))

(test float-item-without-a-box-signals-and-changes-nothing
  (let* ((boxless (adopted-window :boxless :boxless-node))
         (cell (cell-with-floats `(master-stack () ,boxless) '()))
         (tree (cell-tree cell)))
    (signals error (float-item cell boxless nil))
    (is (eq tree (cell-tree cell)))
    (is (null (floating-form cell)))))

(test a-box-set-through-floating-box-is-the-floats-in-that-cell-alone
  (destructuring-bind (w) (adopted-windows :w)
    (let ((one (cell-with-floats '(master-stack () a) (floats-in-box w)))
          (other (cell-with-floats '(master-stack () b) (floats-in-box w)))
          (tiled (cell-with-floats `(master-stack () ,w) '()))
          (box (rect 1/8 1/8 3/4 3/4)))
      (dolist (cell (list one tiled))
        (is (eq box (setf (floating-box cell w) box))))
      (is (eq box (floating-box one w)))
      (is (equalp (apply #'rect *float-box*) (floating-box other w)))
      (is (null (floating-box tiled w)) "a tile was given a box")
      (is (null (floating-form tiled))))))

(test a-box-write-keeps-a-floating-containers-item-eq
  (let* ((cell (cell-with-floats '(share-h () a) '()))
         (container (float-container cell '(share-h () b c)))
         (box (rect 1/8 1/8 3/4 3/4)))
    (setf (floating-box cell 'b) box)
    (let ((entry (holding-entry (cell-floating cell) 'b)))
      (is (eq container (child-item entry))
          "the box write rebuilt the float's container item")
      (is (equalp box (child-box entry))))))

(test float-item-moves-a-tile-with-its-marks-to-the-floats-and-unfloat-window-moves-it-back
  (with-rules ((op))
    (let* ((b (boxed-window :b))
           (cell (cell-with-floats `(,op () a ,b c) (floats-in-box (boxed-window :f)))))
      (mark-in-cell cell b :maximized :on)
      (float-item cell b (rect 0 0 1 1))
      (is-tree `(,op () a c) (cell-tree cell))
      (is (equal `((,b :maximized :on)) (cdr (floating-form cell)))
          "a float goes after the floats it joins")
      (unfloat-item cell b '(:after a))
      (is-tree `(,op () a ,b c) (cell-tree cell))
      (is (equal '(:maximized :on) (window-marks (cell-tree cell) b)))
      (is (= 1 (length (floating-form cell)))))))

(test float-item-leaves-a-window-the-cell-does-not-tile-and-unfloat-window-one-that-does-not-float
  (with-rules ((op))
    (let* ((a (boxed-window :a))
           (f (boxed-window :f))
           (cell (cell-with-floats `(,op () ,a) (floats-in-box f)))
           (tree (cell-tree cell))
           (floats (floating-form cell)))
      (float-item cell f (rect 0 0 1 1))
      (unfloat-item cell a :last)
      (is (eq tree (cell-tree cell)))
      (is (equal floats (floating-form cell))))))

(defun members-once-p (cell names)
  "True when CELL holds each window named NAMES, by proxy, exactly once and holds
no other."
  (let ((proxies (mapcar #'window-proxy (cell-windows cell))))
    (and (= (length proxies) (length names))
         (every (lambda (name) (= 1 (count name proxies))) names))))

(test a-window-is-in-the-cell-exactly-once-across-floats-unfloats-adds-and-removals
  (with-rules ((op))
    (destructuring-bind (a b c f) (mapcar #'boxed-window '(:a :b :c :f))
      (let ((cell (cell-with-floats `(,op () ,a ,b ,c) '())))
        (flet ((check (step names)
                 (is (members-once-p cell names) "after ~A: ~S" step
                     (mapcar #'window-proxy (cell-windows cell)))))
          (float-item cell a (rect 0 0 1 1))
          (check "float a" '(:a :b :c))
          (float-item cell a (rect 0 0 1 1))
          (check "float a again" '(:a :b :c))
          (add-floats cell (floats-in-box f))
          (check "add f" '(:a :b :c :f))
          (unfloat-item cell a :last)
          (check "unfloat a" '(:a :b :c :f))
          (unfloat-item cell a :last)
          (check "unfloat a again" '(:a :b :c :f))
          (float-item cell c (rect 0 0 1 1))
          (check "float c" '(:a :b :c :f))
          (cell-remove-windows cell (list f b))
          (check "remove f and b" '(:a :c))
          (cell-remove-windows cell (list c))
          (check "remove c" '(:a)))))))

(test cell-windows-lists-the-tree-in-tree-order-then-the-floats-in-stored-order
  (with-rules ((op) (tr :transparent-p t))
    (destructuring-bind (f g) (adopted-windows :f :g)
      (let ((cell (cell-with-floats `(,op () a (,tr () b c) d)
                                    (floats-in-box g f))))
        (is (equal `(a b c d ,g ,f) (cell-windows cell)))
        (is (equal '(a) (cell-windows (cell-with-floats '(master-stack () a) '()))))))))

(test edit-marks-on-a-float-changes-its-entry-and-leaves-the-tree-eq
  (with-rules ((op))
    (destructuring-bind (f g) (adopted-windows :f :g)
      (let* ((cell (cell-with-floats `(,op () a b) (floats-in-box f g)))
             (tree (cell-tree cell)))
        (edit-marks cell g (lambda (marks) (with-mark marks :fullscreen :on)))
        (is (equal `((,f) (,g :fullscreen :on)) (floating-form cell)))
        (is (eq tree (cell-tree cell)))))))

(test edit-marks-on-a-tile-changes-its-child-and-leaves-the-floats-alone
  (with-rules ((op))
    (destructuring-bind (f) (adopted-windows :f)
      (let* ((cell (cell-with-floats `(,op () a b) (floats-in-box f)))
             (entries (cell-floating cell)))
        (edit-marks cell 'a (lambda (marks) (with-mark marks :fullscreen :on)))
        (is (equal '(:fullscreen :on) (window-marks (cell-tree cell) 'a)))
        (is (equal entries (cell-floating cell))
            "a tile's mark edit rewrote a floating entry")))))

(test edit-marks-on-a-window-the-cell-lacks-changes-nothing
  (with-rules ((op))
    (destructuring-bind (f) (adopted-windows :f)
      (let* ((cell (cell-with-floats `(,op () a) (floats-in-box (list f :maximized :on))))
             (tree (cell-tree cell))
             (entries (cell-floating cell)))
        (edit-marks cell 'z (lambda (marks) (with-mark marks :fullscreen :on)))
        (is (eq tree (cell-tree cell)))
        (is (equal entries (cell-floating cell)))))))

;;; evaluate-cell with floats: tiles, then floats

(defparameter *floating-cell-style* (worked-float-style)
  "The style of the floating cell tests: insets of 7, so a tile in a 396 wide
cell half is placed (11 11 382 578).")

(test evaluate-cell-answers-the-tiles-then-the-floats-and-records-the-floating
  ;; *REPLAN-AREA* (0 0 800 600), padded (4 4 792 592): a and b are 396 wide;
  ;; f's box (1/4 1/4 1/2 1/2) gives the tile (202 152 396 296).
  (destructuring-bind (f) (adopted-windows :f)
    (let* ((cell (cell-with-floats '(share-h () a b) (floats-in-box f)))
           (plan (evaluate-cell (cell-inputs cell *replan-area* :style *floating-cell-style*))))
      (is-plan `((a 11 11 382 578) (b 407 11 382 578) (,f 209 159 382 282)) plan)
      (is (plan-current-p plan (cell-inputs cell *replan-area*
                                            :style *floating-cell-style*))))))

(test evaluate-cell-without-an-area-has-no-entry-for-a-float
  (destructuring-bind (f) (adopted-windows :f)
    (let* ((cell (cell-with-floats '(share-h () a b) (floats-in-box f)))
           (plan :unset)
           (warnings (warnings-from
                      (lambda ()
                        (setf plan (evaluate-cell (cell-inputs cell nil
                                                               :style *floating-cell-style*)))))))
      (is (null warnings))
      (is (null (plan-windows plan)))
      (is (null (plan-placement plan f))))))

(test evaluate-cell-with-a-failing-rule-signals-and-answers-no-entry-for-a-float
  (with-rules ((root))
    (destructuring-bind (f) (adopted-windows :f)
      (let ((cell (cell-with-floats (list root nil 'a 'b) (floats-in-box f))))
        (with-rule-functions ((root (lambda (children params rect active)
                                      (declare (ignore children params rect active))
                                      (error "orrery-test-rule-boom"))))
          (is-true (error-text #'evaluate-cell
                               (cell-inputs cell *replan-area* :style *floating-cell-style*))
                   "a failing rule did not signal"))))))

(test evaluate-cell-with-an-unsendable-float-signals
  ;; the tree is empty, so no rule can be the cause; the same cell in an
  ;; ordinary area gives the float's entry
  (destructuring-bind (f) (adopted-windows :f)
    (let ((cell (cell-with-floats '(share-h ()) (floats-in-box f))))
      (is (plan-placement (evaluate-cell (cell-inputs cell *replan-area*
                                                      :style *floating-cell-style*))
                          f)
          "fixture: the float has an entry in an ordinary area")
      (is-true (error-text #'evaluate-cell
                           (cell-inputs cell (rect 0 0 5000000000 600)
                                        :style *floating-cell-style*))
               "an unsendable float did not signal"))))

(test the-clamp-is-recomputed-for-each-area-and-the-stored-box-is-kept
  ;; box (1 1/4 1/2 1/2) hangs off the right edge. In (0 30 1920 1050) the
  ;; placement is moved to x 1920 - 32 = 1888; in (0 0 1001 601) its tile
  ;; (997 152 497 297) has placement x 1004, moved to 1001 - 32 = 969.
  (destructuring-bind (f) (adopted-windows :f)
    (let* ((cell (cell-with-floats '(share-h ()) `((,f (1 1/4 1/2 1/2) ()))))
           (box (floating-box cell f)))
      (is (equal '(1888 301 942 508)
                 (window-form (evaluate-cell (cell-inputs cell (rect 0 30 1920 1050)
                                                          :style *floating-cell-style*))
                              f)))
      (is (equal '(969 159 483 283)
                 (window-form (evaluate-cell (cell-inputs cell (rect 0 0 1001 601)
                                                          :style *floating-cell-style*))
                              f)))
      (is (eq box (floating-box cell f)))
      (is (equalp (rect 1 1/4 1/2 1/2) (floating-box cell f))))))

;;; replan and the camera (SL-020)

(defun strip-wm (&key focus)
  "A WM whose cell is a run-h of six of *STRIP-AREA*'s columns, the first
seat's focus history FOCUS. Six columns of 320 fill more than the viewport
20..980: the windows a b e sit at x 27, 347 and 667, in view, f g h at 987, 1307
and 1627, out of it (see STRIP-STYLE); the strip ends at 1940, so the camera
ranges over 0..960. Read the plan inputs under STRIP-STYLE: bind *STYLE* to it."
  (make-test-wm :tree '(run-h (:width 1/3 :margin 16) a b e f g h)
                :focus focus :area (rect-form *strip-area*)))

(test replan-follows-the-focus-off-screen-and-plan-inputs-are-current-for-what-it-stored
  ;; g's window is 1307..1613, off the viewport 20..980 at the origin camera:
  ;; following it lands the camera at 1613 - (980 - 16) = 649 and shows g at
  ;; 658..964. The plan a further arrange would store is current for the inputs
  ;; PLAN-INPUTS answers, camera included.
  (let* ((*style* (strip-style))
         (wm (strip-wm :focus '(g)))
         (cell (presented-cell wm))
         (stored (replan cell (plan-inputs wm))))
    (is (equalp (camera-at 649) (plan-camera stored)))
    (is-true (orrery.wm::cell-plan-current-p wm cell)
             "the plan a further arrange stores is not current")
    (is (equalp (plan-camera stored) (cell-camera cell))
        "the cell's camera is not the stored plan's")
    (is-false (equalp (origin-camera) (cell-camera cell))
              "the cell kept the origin camera")
    (let* ((rect (placement-rect (plan-placement stored 'g)))
           (viewport (padded-area (plan-area stored) (plan-style stored))))
      (is (equal '(658 17 306 566) (rect-form rect)))
      (is (<= (rect-x viewport) (rect-x rect))
          "the focused window is left of the viewport")
      (is (<= (+ (rect-x rect) (rect-width rect))
              (+ (rect-x viewport) (rect-width viewport)))
          "the focused window hangs over the viewport's right edge"))
    (cell-remove-windows cell '(a))
    (is (equalp (camera-at 649) (cell-camera cell))
        "removing a window reset the cell's camera")))

(test evaluate-cell-evaluates-the-forest-it-is-given
  (let* ((cell (cell-with-floats '(share-h () a b) '()))
         (plan (evaluate-cell (cell-inputs cell (rect 0 0 100 50)
                                           :tree (tree-of '(share-h () a))))))
    (is (placement-visible-p (plan-placement plan 'a)))
    (is (null (plan-placement plan 'b)) "the cell's own tree was evaluated")))

(test evaluate-cell-moves-a-strip-and-not-its-floats
  ;; following g, whose window is 987..1293, moves every tile 329 left
  ;; (1293 - (980 - 16); h keeps the strip running past it); f floats where it
  ;; floats from the origin camera
  (destructuring-bind (f) (adopted-windows :f)
    (let* ((cell (cell-with-floats '(run-h (:width 1/3 :margin 16) a b e g h)
                                   (floats-in-box f)))
           (still (evaluate-cell (cell-inputs cell *strip-area* :style (strip-style))))
           (moved (evaluate-cell (cell-inputs cell *strip-area*
                                              :history '(g) :style (strip-style)
                                              :stacking '(g)))))
      (is (equalp (camera-at 329) (plan-camera moved)))
      (is (equal '(658 17 306 566) (window-form moved 'g)))
      (is (equal (window-form still f) (window-form moved f))))))

(test a-failed-evaluation-between-two-good-ones-leaves-the-strip-where-it-was
  ;; the first replan follows g to 649. A rule that fails empties the plan but
  ;; leaves the cell's camera alone: the next good replan, focused on f, whose
  ;; window 987..1293 is out of view at the origin camera and in view at 649
  ;; (338..644), keeps 649 and does not slide back to the origin's 329.
  (let* ((*style* (strip-style))
         (wm (strip-wm :focus '(g)))
         (cell (presented-cell wm))
         (first (replan cell (plan-inputs wm))))
    (is (equalp (camera-at 649) (plan-camera first)))
    (setf (seat-focus (first (wm-seats wm)) cell) 'f)
    (with-rule-functions
        (('run-h (lambda (&rest arguments)
                   (declare (ignore arguments))
                   (error "orrery-test-rule-boom"))))
      (is-true (error-text #'replan cell (plan-inputs wm)) "the failing rule did not signal")
      (is (null (plan-windows (cell-plan cell))) "the failed plan is not empty"))
    (is (equalp (camera-at 649) (cell-camera cell))
        "a failed evaluation reset the cell's camera")
    (let ((again (replan cell (plan-inputs wm))))
      (is (equalp (camera-at 649) (plan-camera again))
          "f, in view at 649, was not shown from the camera the cell kept")
      (is (equal '(338 17 306 566) (window-form again 'f)))
      (is (equalp (camera-at 649) (cell-camera cell))))))

;;; A cell that fails among the shown cells (SL-051 PHASE-06)

(defun strip-over-pin-wm ()
  "A WM whose base cell is the six columns of STRIP-WM, real windows, focused on
g, over the pinned cell that floats :p: two shown cells, the base first. Read
under STRIP-STYLE: bind *STYLE* to it. (values WM F G)."
  (destructuring-bind (a b e f g h) (adopted-windows :a :b :e :f :g :h)
    (values (make-pinned-wm :tree (list 'run-h '(:width 1/3 :margin 16) a b e f g h)
                            :focus (list g) :area (rect-form *strip-area*))
            f g)))

(defun stale-the-pin-and-the-focus (wm f)
  "Make the plans WM last stored stale for the next arrange: move the pinned
cell's float, and focus F in the base cell, which the sequence must tell river."
  (let ((pinned (pinned-cell wm))
        (seat (first (wm-seats wm))))
    (orrery.wm::write-float-box wm pinned (pinned-window wm)
                                (floating-box pinned (pinned-window wm))
                                (lambda (box area style)
                                  (declare (ignore box area style))
                                  (rect 1/10 1/10 1/2 1/2)))
    (setf (seat-focus seat (presented-cell wm)) f)))

(defun is-base-failed-and-the-rest-of-the-sequence-ran (wm f sent pinned-before)
  "Check what a MANAGE of WM that SENT its requests did after its base cell failed
in arrange: one failure contained, the base plan empty with its camera kept, the
pinned plan fresh, and the focus on F sent."
  (let ((base (presented-cell wm))
        (pinned (pinned-cell wm)))
    (is (= 1 (length (contained-in sent)))
        "expected one contained failure, got ~S" (calls-named :contained sent))
    (is (null (plan-windows (cell-plan base))) "the failed cell kept a plan")
    (is (equalp (camera-at 649) (cell-camera base)) "the failed cell lost its camera")
    (is-true (orrery.wm::cell-plan-current-p wm pinned) "the pinned plan is stale")
    (is (not (eq pinned-before (cell-plan pinned))) "the pinned cell was not replanned")
    (is (member (window-proxy f) (mapcar #'third (calls-named :focus sent)))
        "the focus change was not sent: ~S" (kinds sent))))

(defun call-with-strip-over-pin-stale (thunk)
  "Call THUNK with WM, F and the pinned cell's plan before, for a WM as
STRIP-OVER-PIN-WM makes it, its camera followed to g and then made stale."
  (let ((*style* (strip-style)))
    (multiple-value-bind (wm f) (strip-over-pin-wm)
      (arranged wm)
      (is (equalp (camera-at 649) (cell-camera (presented-cell wm)))
          "fixture: the base camera did not follow g")
      (let ((pinned-before (cell-plan (pinned-cell wm))))
        (stale-the-pin-and-the-focus wm f)
        (funcall thunk wm f pinned-before)))))

(test a-rule-failing-in-one-shown-cell-leaves-the-others-and-the-sequence-whole
  (call-with-strip-over-pin-stale
   (lambda (wm f pinned-before)
     (let ((sent (with-rule-functions (('run-h (lambda (&rest arguments)
                                                 (declare (ignore arguments))
                                                 (error "orrery-test-rule-boom"))))
                   (manage-recorded wm))))
       (is-base-failed-and-the-rest-of-the-sequence-ran wm f sent pinned-before)))))

(test inputs-failing-in-one-shown-cell-leave-the-others-and-the-sequence-whole
  (call-with-strip-over-pin-stale
   (lambda (wm f pinned-before)
     (let ((sent '()))
       (with-fault ('orrery.wm::shown-plan-inputs :at :before)
         (setf sent (manage-recorded wm)))
       (is-base-failed-and-the-rest-of-the-sequence-ran wm f sent pinned-before)))))

(test advance-folds-gives-a-failing-cell-a-fresh-empty-entry-never-the-stale-one
  (call-with-strip-over-pin-stale
   (lambda (wm f pinned-before)
     (declare (ignore f pinned-before))
     (let* ((base (presented-cell wm))
            (pinned (pinned-cell wm))
            (stale (orrery.wm::make-folded-cell :target :drawn-before :plan (stale-plan)))
            (entry (lambda (cell) (cdr (assoc cell (orrery.wm::wm-drawn-folds wm))))))
       (setf (orrery.wm::wm-drawn-folds wm) (list (cons base stale) (cons pinned stale)))
       (let ((reports (nth-value 1
                                 (contained-reports
                                  (lambda ()
                                    (with-rule-functions (('run-h (lambda (&rest arguments)
                                                                    (declare (ignore arguments))
                                                                    (error "orrery-test-rule-boom"))))
                                      (orrery.wm::advance-folds wm 0)))))))
         (is (= 1 (length reports)) "expected one contained failure, got ~S" reports))
       (is (not (eq stale (funcall entry base))) "the failing cell kept the stale entry")
       (is (null (plan-windows (orrery.wm::folded-cell-plan (funcall entry base)))))
       (is (null (orrery.wm::folded-cell-folds (funcall entry base))))
       (is (not (eq stale (funcall entry pinned))) "the healthy cell kept the stale entry")
       (is (plan-windows (orrery.wm::folded-cell-plan (funcall entry pinned)))
           "the healthy cell's entry is empty")))))

;; Widths of 1 and 2 in a viewport 1000000000 wide, without padding, gap or ring.
;; Each column's own size fits a signed 32-bit integer, 2147483647 at most; only
;; the far edge of the third column of width 1, 3000000000, passes it. The
;; history names that column: the camera that follows it would bring it back in
;; range, and is not asked.
(test a-strip-too-long-to-send-signals-and-keeps-its-widths
  (flet ((replanned (form)
           "The text of the error replanning a cell holding FORM signals, or NIL,
and the windows of the plan it stores: the cell keeps its tree."
           (let* ((tree (tree-of form))
                  (cell (make-cell :tree tree :minter (counting-minter)))
                  (before (cell-tree cell))
                  (text (error-text #'replan cell
                                    (cell-inputs cell (rect 0 0 1000000000 600)
                                                 :history '(c) :style (test-style)
                                                 :stacking '(c)))))
             (is (eq before (cell-tree cell)) "~S: the tree was replaced" form)
             (is-tree form (cell-tree cell))
             (values text (windows-literal (cell-plan cell))))))
    (multiple-value-bind (text windows)
        (replanned '(run-h (:width 1/3) (a 1 1) (b 1 1) (c 1 1)))
      (is-true text "the strip too long to send did not signal")
      (is (null windows)))
    ;; the same columns one fewer, and one column as wide as those two, are shown
    (loop for (form expected)
            in '(((run-h (:width 1/3) (a 1 1) (b 1 1))
                  ((a 0 0 1000000000 600) (b 1000000000 0 1000000000 600)))
                 ((run-h (:width 1/3) (a 1 2))
                  ((a 0 0 2000000000 600))))
          do (multiple-value-bind (text windows) (replanned form)
               (is (null text) "~S: ~S" form text)
               (is (equal expected windows))))))

;;; Shaded floats, the keyboard and a preview together (SL-036 PHASE-07)

(defun stacked-names (wm)
  "The names of the floats of WM's current cell as ARRANGE stacks them, bottom to
top."
  (arranged wm)
  (loop for (window) in (plan-windows (cell-plan (presented-cell wm)))
        when (floating-entry (cell-floating (presented-cell wm)) window)
          collect (window-proxy window)))

(test a-shaded-float-keeps-its-rank-while-the-keyboard-passes-it
  (let* ((wm (seated-wm '(((:base :a :f :g :h)) ((:base :f :h :g)))
                        :tree '(share-h () :a) :floats '(:h :f :g)))
         (seat (first (wm-seats wm))))
    (is (equal '(:f :g :h) (stacked-names wm)) "fixture: stacked by the first seat")
    (minimise-in wm :base :g)
    (is (equal '(:f :g :h) (stacked-names wm)))
    (is (equal '(:h :h) (keyboards wm)))
    (is-true (orrery.wm::cell-plan-current-p wm (presented-cell wm))
             "the plan ARRANGE stored is out of date at once")
    ;; a preview of f raises it over g, which keeps its place under h
    (enter-mode seat '*test-release-keymap* (start-switch (switch-occurrences seat wm)))
    (step-switch seat :next)
    (is (equal '(:f :h) (keyboards wm)) "fixture: the switch previews f, not g")
    (is (equal '(:g :h :f) (stacked-names wm)))
    (is-true (orrery.wm::cell-plan-current-p wm (presented-cell wm)))))

(test a-previewed-float-is-still-raised
  (let ((wm (seated-wm '(((:base :f :g :h))) :tree '(share-h ()) :floats '(:f :g :h))))
    (start-switching (first (wm-seats wm)) (presented-cell wm))
    (is (equal '(:f :h :g) (stacked-names wm)))))

;;; The first proposal (SL-036 PHASE-08): river starts a window once a size is
;;; proposed for it.

(test a-window-never-sent-a-size-is-sent-0-by-0-once
  (let* ((wm (seated-wm '(((:base :a))) :tree '(share-h () :a (:minimised (share-v () :m :n)))
                                        :floats '(:f) :pins '(:p) :pads '(:q :r)))
         (orphan (first (adopted-windows :o)))
         (new (make-window :new :new-node))
         (closed (first (adopted-windows :z))))
    (setf (orrery.wm::window-closed-p closed) t)
    (apply #'register-windows wm (append (wm-windows wm) (list orphan new closed)))
    (setf (tier-shown-p :pad wm) nil)
    (mark-minimised wm :pad :r)
    (setf (tier-shown-p :floats wm) nil
          (tier-shown-p :pinned wm) nil)
    (let ((sent (arranged wm)))
      (is (same-set-p '(:m :n :f :p :q :r :o) (first-proposals sent))
          "0 x 0 went to ~S" (first-proposals sent))
      (is (= 7 (length (first-proposals sent))) "one was sent 0 x 0 twice"))
    (is (equal '() (first-proposals (arranged wm))) "0 x 0 was sent again")
    (is-true (window-proposed-p (called wm :a)) "a, sent its slot's size, is not marked")
    (is-false (window-proposed-p new) "a window not adopted is marked")
    ;; one that had its slot's size is sent nothing once it is minimised
    (mark-minimised wm :base :a)
    (is (equal '() (calls-named :propose-dimensions (arranged wm))))
    ;; and one started hidden gets its slot's size when it is shown
    (setf (tier-shown-p :floats wm) t)
    (is (equal '(:f) (mapcar #'second (calls-named :propose-dimensions (arranged wm)))))))

;;; A client asks to be minimised (SL-036 PHASE-09)

(defun places-minimised (wm)
  "The names suppressed in each place of WM: (PLACE NAME...), where there are any."
  (loop for place in '(:base :pins :pad)
        for names = (suppressed-names (place-cell wm place))
        when names collect (cons place names)))

(test a-request-minimises-the-occurrence-in-view
  (loop for (keys hidden expected) in '((() nil :base) ((:pins) nil :pins)
                                        ((:pins :pads) nil :pad) ((:pads) :pad :base)
                                        ((:pins) :pinned :base))
        for wm = (apply #'seated-wm '(((:base :a)) ((:base :b)))
                        (loop for key in keys append (list key '(:b))))
        do (when hidden (setf (tier-shown-p hidden wm) nil))
           (act-on-minimise wm (called wm :b))
           (is (equal `((,expected :b)) (places-minimised wm)) "~S, ~S hidden" keys hidden)
           (is (equal '(:a nil) (keyboards wm)) "~S: the keyboards" keys)
           (is-false (orrery.wm::window-minimize-requested-p (called wm :b)) "kept")))

(test a-request-with-no-occurrence-in-view-is-ignored
  (let* ((wm (seated-wm '(((:base :a))) :floats '(:f) :pins '(:p) :pads '(:q)))
         (orphan (first (adopted-windows :o)))
         (home (current-context wm)))
    (apply #'register-windows wm (append (wm-windows wm) (list orphan)))
    (dolist (tier '(:floats :pinned :pad)) (setf (tier-shown-p tier wm) nil))
    (dolist (name '(:f :p :q :o)) (act-on-minimise wm (called wm name)))
    (is (equal '() (places-minimised wm)))
    (switch-to-context wm (trailing-context wm))
    (act-on-minimise wm (called wm :b))
    (is (equal '() (suppressed-names (context-cell home))) "another context's b")
    (is (notany #'orrery.wm::window-minimize-requested-p (wm-windows wm)) "kept")))

(test a-request-is-acted-on-after-the-commands-queued-before-it
  "The occurrence in view is the one the display shows once they have run."
  (let* ((wm (seated-wm '(((:base :b :a)))))
         (previous (current-context wm))
         (next (trailing-context wm)))
    (attach-to-context wm (wm-seat wm) (list (called wm :b)) next)
    (post (wm-mailbox wm) (lambda () (switch-to-context wm next)))
    (act-on-minimise wm (called wm :b))
    (is (eq next (current-context wm)) "fixture")
    (is (equal '((:b) nil) (list (suppressed-names (context-cell next))
                                 (suppressed-names (context-cell previous)))))))

(test an-early-request-marks-the-occurrence-before-its-first-size
  ;; placed by the rules, or claimed by the pad a seat has just summoned
  (dolist (claimed-p '(nil t))
    (let* ((wm (seated-wm '(((:base :a)) ((:base :b :a)))))
           (seat (first (wm-seats wm)))
           (pad (find-context wm "pad"))
           (cell (if claimed-p (context-cell pad) (presented-cell wm)))
           (window (arriving-window wm "notes" :proxy :n))
           (history (seat-stored-history seat)))
      (when claimed-p
        (pad-arrival-claim pad wm)
        (summon-pad pad seat wm))
      (ask-minimise wm window)
      (is-true (orrery.wm::window-minimize-requested-p window))
      (let ((sizes (remove :n (calls-named :propose-dimensions
                                           (append (adopt-windows wm) (arranged wm)))
                           :key #'second :test-not #'eq)))
        (is (equal '((:propose-dimensions :n 0 0)) sizes) "~S: ~S" claimed-p sizes))
      (is (equal (list (if claimed-p :pad :base) :n) (first (places-minimised wm))))
      (is (equal '(:a :a) (keyboards wm)) "~S: focused" claimed-p)
      (is (equal (append history (unless claimed-p (list (occurrence cell window))))
                 (seat-stored-history seat))
          "~S: the history" claimed-p)
      (is-false (orrery.wm::window-minimize-requested-p window) "~S: kept" claimed-p)
      ;; it is asked once, not a preference
      (restore-item cell window wm)
      (attach-to-context wm seat (list window) (trailing-context wm))
      (adopt-windows wm)
      (is (equal '() (mapcan #'suppressed-names (context-cells wm)))
          "~S: minimised again" claimed-p))))

(test minimise-is-advertised-and-maximise-follows-its-variable
  (loop for (client-maximize expected) in '((nil (:fullscreen :minimize))
                                            (t (:fullscreen :minimize :maximize)))
        for wm = (make-test-wm :seats '())
        for *client-maximize* = client-maximize
        do (setf (wm-windows wm) (list (make-window :a-proxy :a-node)))
           (let ((sent (calls-named :set-capabilities (adopt-windows wm))))
             (is (= 1 (length sent)))
             (is (same-set-p expected (third (first sent)))
                 "~S: ~S" client-maximize sent))))
