(in-package #:orrery/tests)

;;; The cell's plan reaches real clients, through river. Each test covers what
;;; a unit test cannot: what river and the clients do with the requests sent.

(def-suite* arrangement :in :integration)

(test sizes-reach-clients
  (with-session (display)
    (declare (ignore display))
    (is-true (wait-for (lambda () (in-wm (wm-area *wm*)))) "river reported no area")
    (spawn-windows 3)
    (await-plan-sizes)
    (multiple-value-bind (plan-windows tree-windows)
        (in-wm (values (mapcar #'car (cell-plan (current-cell *wm*)))
                       (tree-windows (cell-tree (current-cell *wm*)))))
      (is (= 3 (length plan-windows)))
      (is (null (set-exclusive-or plan-windows tree-windows))
          "the plan names ~S, the tree holds ~S" plan-windows tree-windows))))

(defun check-redefinition-applies (rule new-rule)
  "Redefine RULE, the root's rule, as NEW-RULE's function, call REFRESH, and
check that the windows report the sizes NEW-RULE gives them. Needs an
observer. The sizes are computed first, from what the WM held once quiet;
then nothing but REFRESH can start a manage sequence (RV-007 F-4)."
  (multiple-value-bind (tree area)
      (in-wm-settled (values (cell-tree (current-cell)) (wm-area *wm*)))
    (let ((expected (sizes-under tree area new-rule))
          (manage-count (observed-manage-count)))
      (is-false (observed-sizes-p expected) "the windows already report ~S" expected)
      ;; The F-4 window runs from the redefinition to the end of this form. It
      ;; holds only the redefinition, the passive checks, REFRESH and the
      ;; passive wait.
      (with-rule-functions ((rule (fdefinition new-rule)))
        (sleep *manage-quiet*)
        (is (= manage-count (observed-manage-count))
            "a manage sequence ran before REFRESH")
        (is-false (observed-sizes-p expected) "a manage sequence ran before REFRESH")
        (refresh)
        (is-true (await-observed-sizes expected)
                 "after REFRESH the windows never reported ~S" expected)))))

(test overlay-and-back
  "Under overlay every window, hidden ones too, takes the whole area; back
under master-stack each takes its earlier size, and river kept the
connection through the hides and shows."
  (with-session (display)
    (declare (ignore display))
    (with-observer
      (spawn-windows 3)
      (in-wm (edit-tree (current-cell) (lambda (tree) (tree-set-param tree nil :ratio 1/3))))
      (await-plan-sizes)
      (let* ((before (in-wm (plan-sizes (cell-plan (current-cell)))))
             (area (in-wm (wm-area *wm*)))
             (whole (loop for (proxy) in before
                          collect (list proxy (rect-width area) (rect-height area)))))
        (is (= 3 (length before)))
        (is (null (intersection before whole :test #'equal))
            "some window already had the whole area: ~S" before)
        (in-wm (set-layout 'overlay))
        (is-true (await-observed-sizes whole)
                 "under overlay the windows never reported the whole area ~S" whole)
        (in-wm (set-layout 'master-stack))
        (is-true (await-observed-sizes before)
                 "back under master-stack the windows never reported ~S" before)
        (is-true (wm-alive-p) "river ended the session")))))

(test live-redefinition
  "REQ-001: redefine a rule function, call REFRESH, and the sizes clients
report change. REFRESH is the only thing that can start the manage sequence
that changes them (RV-007 F-4)."
  (with-session (display)
    (declare (ignore display))
    (with-observer
      (with-rules ((rule))
        (with-rule-functions ((rule #'share-h))
          (spawn-windows 2)
          (in-wm (set-layout rule))
          (await-plan-sizes)
          (check-redefinition-applies rule 'share-v))))))

(defun failing-on-children (count)
  "A rule that lays children out as share-h, but fails when it is given COUNT."
  (lambda (children params rect active)
    (if (= count (length children))
        (error "orrery test: this rule fails on ~D children" count)
        (share-h children params rect active))))

(test close-with-failing-rule
  "Closing W leaves a rule that fails in the manage sequence that reaps W. W
leaves the tree, the stored plan is empty and the WM keeps running; once the
rule works again, REFRESH alone lays the rest out (RV-007 F-4)."
  (with-session (display)
    (declare (ignore display))
    (with-observer
      (with-rules ((rule))
        (with-rule-functions ((rule (failing-on-children 2)))
          (spawn-windows 3)
          ;; The root takes the rule once all three windows are in the tree,
          ;; so it first sees two children in the sequence that reaps W.
          (in-wm (set-layout rule))
          (await-plan-sizes)
          (let ((w (in-wm (first (tree-windows (cell-tree (current-cell)))))))
            (is-true (in-wm (plan-placement (cell-plan (current-cell)) w))
                     "the published plan does not name W")
            (in-wm (request-close w))
            (is-eventually (in-wm (not (member w (tree-windows (cell-tree (current-cell))))))
                           "W never left the tree")
            ;; Reap empties the plan and a working rule would refill it.
            (is (null (in-wm (cell-plan (current-cell)))) "the stored plan is not empty")
            (is-true (wm-alive-p) "river ended the session")
            (check-redefinition-applies rule 'share-h)))))))

(defun injected-error-p (condition datum)
  "True when CONDITION is the type error a keymap variable holding DATUM, not
a keymap, makes RECONCILE-BINDINGS signal."
  (and (typep condition 'type-error)
       (eq datum (type-error-datum condition))))

(test close-before-arrange
  "Closing W while every manage sequence fails before ARRANGE: reap has
already emptied the plan, so no render sends to W's destroyed proxies, the
only errors are the injected one, and the WM keeps running. Each error is
skipped through river.lisp's skip-event restart (WITH-SKIPPED-WM-ERRORS)."
  (with-saved-root-keymap
    (with-skipped-wm-errors
      (let ((not-a-keymap (make-symbol "NOT-A-KEYMAP")))
        (flet ((only-injected-errors-p ()
                 (every (lambda (condition) (injected-error-p condition not-a-keymap))
                        (skipped-errors))))
          (with-session (display)
            (declare (ignore display))
            (spawn-windows 2)
            (await-plan-sizes)
            (let ((w (in-wm (first (tree-windows (cell-tree (current-cell))))))
                  (keymap (symbol-value '*root-keymap*)))
              (is-true (in-wm (plan-placement (cell-plan (current-cell)) w))
                       "the published plan does not name W")
              ;; Set the variable directly: UPDATE-KEYMAP would refuse a non-keymap.
              (in-wm (setf (symbol-value '*root-keymap*) not-a-keymap))
              (in-wm (request-close w))
              (is-eventually (in-wm (not (member w (wm-windows *wm*)))) "W was never reaped")
              (is (null (in-wm (plan-placement (cell-plan (current-cell)) w)))
                  "the stored plan still names W")
              (is (plusp (length (skipped-errors))) "the injected error was never skipped")
              (is-true (only-injected-errors-p) "other errors were skipped: ~S" (skipped-errors))
              (is-true (wm-alive-p) "river ended the session")
              (in-wm (setf (symbol-value '*root-keymap*) keymap))
              (refresh)
              (await-plan-sizes)
              (is-true (only-injected-errors-p) "other errors were skipped: ~S" (skipped-errors))
              (is-true (wm-alive-p) "river ended the session")))
          (is-true (only-injected-errors-p)
                   "errors while orrery stopped were not the injected one: ~S"
                   (skipped-errors)))))))
