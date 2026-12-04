;;;; The cell: the tree and its latest plan, and the WM's operations on it.
;;;; Hand-built WMs, no compositor. Windows are symbols, so any request a test
;;;; provokes by mistake signals: a symbol has no proxy.

(in-package #:orrery/tests)

(def-suite* cell :in :unit)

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

;;; Defaults

(test cell-defaults
  (let ((cell (make-cell)))
    (is-tree '(master-stack ()) (cell-tree cell))
    (is (null (cell-plan cell))))
  (is (equal '(master-stack share-h share-v overlay) *rules*))
  (is (eq :after-focused *new-window-position*)))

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
         (wm (make-test-wm :tree (list 'master-stack nil 'a closed)
                           :plan (list (cons closed (placement (rect 0 0 10 10))))
                           :seats '())))
    (setf (window-closed-p closed) t
          (wm-windows wm) (list closed))
    (handler-case (orrery.wm::reap-closed-windows wm)
      (error () nil))
    (is (null (cell-plan (current-cell wm))) "the plan still names the closed window")
    (is-tree '(master-stack () a) (cell-tree (current-cell wm)))))

;;; current-cell

(test current-cell-is-the-wms-one-cell
  (let* ((wm (make-test-wm :tree '(share-h () a)))
         (cell (current-cell wm)))
    (is-tree '(share-h () a) (cell-tree cell))
    (is (eq cell (current-cell wm)))
    (let ((*wm* wm))
      (is (eq cell (current-cell))))
    (is (not (eq cell (current-cell (make-test-wm)))))))

;;; The WM thread guard: CURRENT-CELL and CURRENT-SEAT

(defun error-text (function &rest arguments)
  "The text of the error calling FUNCTION on ARGUMENTS signals, or NIL."
  (handler-case (progn (apply function arguments) nil)
    (error (condition) (princ-to-string condition))))

(defun wm-on-another-thread ()
  "A test WM whose thread is another thread, already finished."
  (let ((wm (make-test-wm))
        (thread (sb-thread:make-thread (lambda ()))))
    (sb-thread:join-thread thread)
    (setf (wm-thread wm) thread)
    wm))

(test current-cell-and-current-seat-off-thread-name-call-in-wm
  (let ((wm (wm-on-another-thread)))
    (dolist (reader (list #'current-cell #'current-seat))
      (let ((text (error-text reader wm)))
        (is (and text (search "call-in-wm" text))
            "~S off the WM thread signalled ~S" reader text)))))

(test current-cell-and-current-seat-pass-on-the-wm-thread-or-without-one
  (let ((wm (make-test-wm)))
    (is (null (wm-thread wm)))
    (let ((cell (current-cell wm))
          (seat (current-seat wm)))
      (is (eq seat (first (wm-seats wm))))
      (setf (wm-thread wm) sb-thread:*current-thread*)
      (is (eq cell (current-cell wm)))
      (is (eq seat (current-seat wm))))))

;;; adopt-window

(defun adopt-into (form &key seat-focus (policy :after-focused) windows)
  "Adopt each of WINDOWS, in order, into a cell holding the tree FORM, with
*NEW-WINDOW-POSITION* bound to POLICY and, when SEAT-FOCUS, one seat focused
there. Return the tree form, and the seat's focus (NIL without a seat)."
  (let ((wm (make-test-wm :tree form
                          :seats (and seat-focus (list (make-seat :seat)))
                          :focus (and seat-focus (list seat-focus))))
        (*new-window-position* policy))
    (dolist (window windows)
      (adopt-window wm window))
    (values (tree-form (cell-tree (current-cell wm)))
            (seat-focus (first (wm-seats wm))))))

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

;;; replan

(defparameter *replan-area* (rect 0 0 800 600)
  "The area the replan tests evaluate in.")

(defun replanned-with (rule-function &key (area *replan-area*))
  "Replan, twice, a cell holding a stale plan and a one-rule tree over (a b)
whose rule is RULE-FUNCTION, in AREA. Return the warnings of each replan, and
the cell."
  (with-rules ((root))
    (let ((cell (make-cell :tree (tree-of (list root nil 'a 'b))
                           :plan (stale-plan))))
      (with-rule-functions ((root rule-function))
        (flet ((replan-warnings ()
                 (warnings-from (lambda () (replan cell area '())))))
          (let ((first (replan-warnings)))
            (values first (replan-warnings) cell)))))))

(test replan-stores-and-returns-the-plan-of-the-tree-in-the-area
  (let* ((cell (make-cell :tree (tree-of '(share-h () a b))
                          :plan (stale-plan)))
         (plan (replan cell (rect 0 0 100 50) '())))
    (is (eq plan (cell-plan cell)))
    (is (equal '((a 0 0 50 50) (b 50 0 50 50)) (plan-literal plan)))))

(test replan-with-a-failing-rule-warns-and-empties-the-plan
  (multiple-value-bind (first second cell)
      (replanned-with (lambda (children params rect active)
                        (declare (ignore children params rect active))
                        (error "orrery-test-rule-boom")))
    (is (= 1 (length first)) "expected one warning, got ~S" first)
    (is (search "orrery-test-rule-boom" (first first))
        "the warning does not name the condition: ~S" first)
    (is (= 1 (length second))
        "a second replan should warn again, got ~S" second)
    (is (null (cell-plan cell)))))

(test replan-of-a-share-rule-with-no-axis-warns-and-empties-the-plan
  ;; the rule signals; the evaluator contains it like any rule failure
  (with-rule-traits (('share-h :transparent-p t))
    (let* ((cell (make-cell :tree (tree-of '(share-h () a b)) :plan (stale-plan)))
           (warnings (warnings-from (lambda () (replan cell *replan-area* '())))))
      (is (= 1 (length warnings)) "expected one warning, got ~S" warnings)
      (is (null (cell-plan cell))))))

(test replan-without-an-area-empties-the-plan-and-calls-no-rule
  (let ((calls 0))
    (multiple-value-bind (first second cell)
        (replanned-with (lambda (children params rect active)
                          (declare (ignore children params rect active))
                          (incf calls)
                          '())
                        :area nil)
      (is (null first) "warned without an area: ~S" first)
      (is (null second) "warned without an area: ~S" second)
      (is (null (cell-plan cell)))
      (is (zerop calls) "the rule ran ~D time~:P without an area" calls))))

(test replan-empties-the-plan-when-a-non-error-condition-escapes-a-rule
  (with-rules ((root))
    (let ((cell (make-cell :tree (tree-of (list root nil 'a 'b))
                           :plan (stale-plan))))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore children params rect
                                                     active))
                                    (error 'orrery-test-grave))))
        (handler-case (replan cell *replan-area* '())
          (serious-condition () nil)))
      (is (null (cell-plan cell))
          "the stale plan survived an escaping condition"))))

;;; arrange: the focus a rule sees

(defun active-item-seen (&rest focused)
  "The item of the active child a rule is given when arranging (rule () a b) in
a WM whose primary seat focuses each of FOCUSED in order (no seat if none)."
  (with-rules ((root))
    (let ((wm (make-test-wm :tree (list root nil 'a 'b)
                            :seats (and focused (list (make-seat :seat)))
                            :focus focused
                            :area '(0 0 800 600)))
          (seen :unset))
      (with-rule-functions ((root (lambda (children params rect active)
                                    (declare (ignore params rect))
                                    (setf seen (child-item active))
                                    (loop repeat (length children)
                                          collect (placement (rect 0 0 0 0))))))
        (run-command wm #'arrange wm))
      seen)))

(test arrange-activates-the-child-the-primary-seat-focused-last
  (is (eq 'b (active-item-seen 'a 'b)))
  (is (eq 'a (active-item-seen 'b 'a))))

(test arrange-without-a-seat-activates-the-first-child
  (is (eq 'a (active-item-seen))))

;;; adopt-new-windows

(test adopt-new-windows-keeps-a-window-new-when-adopting-it-fails
  (let* ((window (make-window nil nil))
         (wm (make-test-wm :seats '()))
         (*new-window-position* :bogus))
    (setf (wm-windows wm) (list window))
    (handler-case (orrery.wm::adopt-new-windows wm)
      (error () nil))
    (is (orrery.wm::window-new-p window)
        "the window was marked adopted though adoption failed")))

;;; render

(test render-with-an-empty-plan-sends-nothing
  (let ((wm (make-test-wm :tree '(master-stack () a b))))
    (finishes (render wm))))

;;; The appliers: the river requests arrange and render send

(defun requests-sent (thunk)
  "Call THUNK with the five river requests SEND-OPERATION makes recording
instead of sending; return the requests, oldest first, each as
(REQUEST TARGET . ARGUMENTS)."
  (let ((sent '()))
    (flet ((recorder (request)
             (lambda (target &rest arguments)
               (push (list* request target arguments) sent))))
      (with-rule-functions
          (('rwm:river-window-v1-propose-dimensions
            (recorder :propose-dimensions))
           ('rwm:river-window-v1-show (recorder :show))
           ('rwm:river-window-v1-hide (recorder :hide))
           ('rwm:river-node-v1-set-position (recorder :set-position))
           ('rwm:river-node-v1-place-top (recorder :place-top)))
        (funcall thunk)))
    (nreverse sent)))

(defun sized-window (proxy node width height)
  "A window whose proxy is PROXY and node NODE, sized WIDTH by HEIGHT."
  (let ((window (make-window proxy node)))
    (setf (window-width window) width
          (window-height window) height)
    window))

(test render-sends-each-operation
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
                         (:hide :w2) (:hide :w3)
                         (:place-top :w1-node)))
               (requests-sent (lambda () (arrange wm) (render wm)))))
    (focus-window (first (wm-seats wm)) w2)
    (is (equal (append proposals
                       '((:hide :w1)
                         (:show :w2) (:set-position :w2-node 300 200)
                         (:hide :w3)
                         (:place-top :w2-node)))
               (requests-sent (lambda () (arrange wm) (render wm)))))))
