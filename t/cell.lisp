;;;; The cell: the tree and its latest plan, and the WM's operations on it.
;;;; Hand-built WMs, no compositor. Windows are symbols, so any request a test
;;;; provokes by mistake signals: a symbol has no proxy.

(in-package #:orrery/tests)

(def-suite* cell :in :unit)

(defun wm-with-cell (cell &rest seats)
  "A WM holding SEATS (see WM-WITH-SEATS) whose cell is CELL."
  (let ((wm (make-instance 'wm :cell cell)))
    (setf (wm-seats wm) seats)
    wm))

(defun sized-output (width height)
  "An output with no proxy that river has sized WIDTH by HEIGHT."
  (let ((output (make-output nil)))
    (setf (output-width output) width
          (output-height output) height)
    output))

(defun stale-plan ()
  "A non-empty plan, of the sort a failed or skipped arrange must discard."
  (list (cons 'a (placement (rect 0 0 10 10)))))

(define-condition orrery-test-grave (serious-condition) ()
  (:documentation "A serious condition that is not an ERROR, to escape a rule."))

(defun warnings-from (thunk)
  "Call THUNK, muffling every warning; return the text of each, oldest first."
  (let ((texts '()))
    (handler-bind ((warning (lambda (condition)
                              (push (princ-to-string condition) texts)
                              (muffle-warning condition))))
      (funcall thunk))
    (nreverse texts)))

;;; insert-position

(test insert-position-maps-each-policy
  (dolist (focused '(nil w))
    (is (eq :first (insert-position :first focused)))
    (is (eq :last (insert-position :last focused))))
  (is (equal '(:after w) (insert-position :after-focused 'w)))
  (is (eq :last (insert-position :after-focused nil))
      "with nothing focused, :after-focused falls back to :last"))

;;; Defaults

(test cell-defaults
  (let ((cell (make-cell)))
    (is-tree '(master-stack ()) (cell-tree cell))
    (is (null (cell-plan cell))))
  (is (equal '(master-stack share-h share-v overlay) *layouts*))
  (is (eq :after-focused *new-window-position*))
  (is (stringp (documentation '*layouts* 'variable)))
  (is (stringp (documentation '*new-window-position* 'variable))))

;;; edit-tree

(test edit-tree-stores-and-returns-the-new-tree
  (let* ((cell (make-cell :tree (tree-of '(share-h () a))))
         (seen nil)
         (result (edit-tree cell (lambda (tree)
                                   (setf seen tree)
                                   (tree-of '(share-v () b))))))
    (is-tree '(share-h () a) seen)
    (is-tree '(share-v () b) result)
    (is (eq result (cell-tree cell)))))

;;; cell-remove-windows

(test cell-remove-windows-empties-the-plan-and-edits-the-tree
  (let ((cell (make-cell :tree (tree-of '(master-stack () a b c))
                         :plan (stale-plan))))
    (cell-remove-windows cell '(a z))
    (is-tree '(master-stack () b c) (cell-tree cell))
    (is (null (cell-plan cell)) "the stale plan survived the removal")))

;;; reap-closed-windows

(test reap-empties-the-plan-before-it-destroys-any-proxy
  ;; The window has no proxy, so destroying it signals; the tree and plan must
  ;; already be clean by then.
  (let* ((closed (make-window nil nil))
         (cell (make-cell :tree (tree-of (list 'master-stack nil 'a closed))
                          :plan (list (cons closed (placement (rect 0 0 10 10))))))
         (wm (wm-with-cell cell)))
    (setf (window-closed-p closed) t
          (wm-windows wm) (list closed))
    (handler-case (orrery.wm::reap-closed-windows wm)
      (error () nil))
    (is (null (cell-plan cell)) "the plan still names the closed window")
    (is-tree '(master-stack () a) (cell-tree cell))))

;;; current-cell

(test current-cell-is-the-wms-one-cell
  (let* ((cell (make-cell))
         (wm (wm-with-cell cell)))
    (is (eq cell (current-cell wm)))
    (is (eq (current-cell wm) (current-cell wm)))
    (let ((*wm* wm))
      (is (eq cell (current-cell))))
    (is (not (eq cell (current-cell (wm-with-seats)))))))

;;; adopt-window

(defun adopt-into (form &key seat-focus (policy :after-focused) windows)
  "Adopt each of WINDOWS, in order, into a cell holding the tree FORM, with
*NEW-WINDOW-POSITION* bound to POLICY and, when SEAT-FOCUS, one seat focused
there. Return the tree form, and the seat's focus (NIL without a seat)."
  (let* ((cell (make-cell :tree (tree-of form)))
         (seat (and seat-focus (make-seat :seat)))
         (wm (apply #'wm-with-cell cell (and seat (list seat))))
         (*new-window-position* policy))
    (when seat (focus-window seat seat-focus))
    (dolist (window windows)
      (adopt-window wm window))
    (values (tree-form (cell-tree cell))
            (and seat (seat-focus seat)))))

(test adopt-window-inserts-after-the-focused-window-and-focuses-it
  (multiple-value-bind (form focus)
      (adopt-into '(master-stack () a b c) :seat-focus 'a :windows '(x y))
    (is (equal '(master-stack () a x y b c) form))
    (is (eq 'y focus))))

(test adopt-window-without-a-seat-lands-last
  (is (equal '(master-stack () a b x)
             (adopt-into '(master-stack () a b) :windows '(x)))))

(test adopt-window-honours-the-position-policy
  (is (equal '(master-stack () x a b)
             (adopt-into '(master-stack () a b) :seat-focus 'b :policy :first
                                                :windows '(x))))
  (is (equal '(master-stack () a b x)
             (adopt-into '(master-stack () a b) :seat-focus 'a :policy :last
                                                :windows '(x)))))

;;; arrange

(defun arranged-with (rule-function &key area-p)
  "Arrange a one-rule tree over (a b) in a WM holding a stale plan, whose rule
is RULE-FUNCTION; the WM has a sized output when AREA-P. Return the warnings of
two arranges in a row, and the cell."
  (with-rules ((root))
    (let* ((cell (make-cell :tree (tree-of (list root nil 'a 'b))
                            :plan (stale-plan)))
           (wm (wm-with-cell cell)))
      (when area-p
        (push (sized-output 800 600) (wm-outputs wm)))
      (with-rule-functions ((root rule-function))
        (let ((first (warnings-from (lambda () (arrange wm)))))
          (values first
                  (warnings-from (lambda () (arrange wm)))
                  cell))))))

(test arrange-with-a-failing-rule-warns-and-leaves-an-empty-plan
  (multiple-value-bind (first second cell)
      (arranged-with (lambda (children params rect active)
                       (declare (ignore children params rect active))
                       (error "orrery-test-rule-boom"))
                     :area-p t)
    (is (= 1 (length first)) "expected one warning, got ~S" first)
    (is (search "orrery-test-rule-boom" (first first))
        "the warning does not name the condition: ~S" first)
    (is (= 1 (length second)) "a second arrange should warn again, got ~S" second)
    (is (null (cell-plan cell)))))

(test arrange-without-an-area-empties-the-plan-and-calls-no-rule
  (let ((calls 0))
    (multiple-value-bind (first second cell)
        (arranged-with (lambda (children params rect active)
                         (declare (ignore children params rect active))
                         (incf calls)
                         '())
                       :area-p nil)
      (is (null first) "warned without an area: ~S" first)
      (is (null second) "warned without an area: ~S" second)
      (is (null (cell-plan cell)))
      (is (zerop calls) "the rule ran ~D time~:P without an area" calls))))

;;; arrange: failure and focus

(test arrange-empties-the-plan-when-a-non-error-condition-escapes-a-rule
  (with-rules ((root))
    (let* ((cell (make-cell :tree (tree-of (list root nil 'a 'b))
                            :plan (stale-plan)))
           (wm (wm-with-cell cell)))
      (push (sized-output 800 600) (wm-outputs wm))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore children params rect active))
                                    (error 'orrery-test-grave))))
        (handler-case (arrange wm)
          (serious-condition () nil)))
      (is (null (cell-plan cell)) "the stale plan survived an escaping condition"))))

(defun active-item-seen (&rest focused)
  "The item of the active child a rule is given when arranging (rule () a b) in
a WM whose primary seat focuses each of FOCUSED in order (no seat if none)."
  (with-rules ((root))
    (let* ((seat (make-seat :seat))
           (cell (make-cell :tree (tree-of (list root nil 'a 'b))))
           (wm (if focused (wm-with-cell cell seat) (wm-with-cell cell)))
           (seen :unset))
      (dolist (window focused)
        (focus-window seat window))
      (push (sized-output 800 600) (wm-outputs wm))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore params rect))
                                    (setf seen (child-item active))
                                    (loop repeat (length children)
                                          collect (placement (rect 0 0 0 0))))))
        (arrange wm))
      seen)))

(test arrange-activates-the-child-the-primary-seat-focused-last
  (is (eq 'b (active-item-seen 'a 'b)))
  (is (eq 'a (active-item-seen 'b 'a))))

(test arrange-without-a-seat-activates-the-first-child
  (is (eq 'a (active-item-seen))))

;;; adopt-new-windows

(test adopt-new-windows-keeps-a-window-new-when-adopting-it-fails
  (let* ((window (make-window nil nil))
         (wm (wm-with-cell (make-cell)))
         (*new-window-position* :bogus))
    (setf (wm-windows wm) (list window))
    (handler-case (orrery.wm::adopt-new-windows wm)
      (error () nil))
    (is (orrery.wm::window-new-p window)
        "the window was marked adopted though adoption failed")))

;;; render

(test render-with-an-empty-plan-sends-nothing
  (let ((wm (wm-with-cell (make-cell :tree (tree-of '(master-stack () a b)))
                          (make-seat :seat))))
    (finishes (render wm))))
