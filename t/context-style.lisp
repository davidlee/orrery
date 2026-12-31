;;;; A context's own style settings: what a plan of its cell reads, the commands that
;;;; show and hide its gaps and title bars, and what a snapshot keeps of them.
(in-package #:orrery/tests)
(def-suite* context-style :in :unit)

(defun style-settings (style)
  "The settings of STYLE a context may have its own value for, as a list."
  (list (style-inner-gap style) (style-nested-gap style) (style-title-bars style)))

(defun planned-settings (wm &optional (context (current-context wm)))
  "STYLE-SETTINGS of the style a plan of CONTEXT's cell in WM reads."
  (style-settings (plan-inputs-style (plan-inputs wm (cell-of wm context)))))

(defun gap-of-20-style (&rest changes)
  "A style with an inner gap of 20, none between nested children, and CHANGES."
  (apply #'test-style (append changes '(:inner-gap 20 :nested-gap 0))))

(defun two-context-wm ()
  "A WM of two contexts, the current one and \"other\"."
  (make-test-wm :contexts '((:name "other"))))

(test a-context-with-no-style-of-its-own-reads-the-global-one
  (let ((*style* (gap-of-20-style))
        (wm (two-context-wm)))
    (is (eq *style* (plan-inputs-style (plan-inputs wm))))))

(test a-contexts-style-is-one-object-until-something-changes-it
  ;; plans and drags compare styles with EQ
  (let* ((*style* (gap-of-20-style))
         (wm (two-context-wm))
         (context (current-context wm)))
    (flet ((planned () (plan-inputs-style (plan-inputs wm))))
      (setf (context-style-changes context) '(:title-bars t))
      (let ((first (planned)))
        (is (eq first (planned)) "a second reading made a new style")
        (setf (context-style-changes context) '(:inner-gap 3))
        (is (equal '(3 0 nil) (planned-settings wm)) "the new changes were not read")
        (setf *style* (gap-of-20-style :nested-gap 7))
        (is (equal '(3 7 nil) (planned-settings wm)) "the new global style was not read")))))

(test toggle-gaps-closes-the-current-contexts-gaps-and-reopens-the-styles
  (let* ((*style* (gap-of-20-style :title-bars t))
         (wm (two-context-wm))
         (other (find-context wm "other")))
    (is (eq nil (run-command wm #'toggle-gaps)))
    (is (equal '(0 nil t) (planned-settings wm)))
    (is (equal '(20 0 t) (planned-settings wm other)) "another context lost its gaps")
    (setf *style* (gap-of-20-style :inner-gap 12 :nested-gap 4))
    (is (equal '(0 nil nil) (planned-settings wm)) "a new style opened the gaps")
    (is (eq t (run-command wm #'toggle-gaps)))
    (is (equal '(12 4 nil) (planned-settings wm)))))

(test toggle-gaps-closes-a-gap-only-nested-children-have
  (let ((*style* (gap-of-20-style :inner-gap 0 :nested-gap 6))
        (wm (two-context-wm)))
    (run-command wm #'toggle-gaps)
    (is (equal '(0 nil nil) (planned-settings wm)))
    (run-command wm #'toggle-gaps)
    (is (equal '(0 6 nil) (planned-settings wm)))))

(test toggle-gaps-with-no-gap-to-open-says-they-are-closed
  (let ((*style* (test-style))
        (wm (two-context-wm)))
    (is (eq nil (run-command wm #'toggle-gaps)))
    (is (eq *style* (plan-inputs-style (plan-inputs wm))))))

(test toggle-title-bars-holds-whatever-the-global-style-becomes
  (dolist (global '(t nil))
    (let* ((*style* (gap-of-20-style :title-bars global))
           (wm (two-context-wm))
           (other (find-context wm "other")))
      (is (eq (not global) (run-command wm #'toggle-title-bars)))
      (is (equal (list 20 0 (not global)) (planned-settings wm)))
      (is (equal (list 20 0 global) (planned-settings wm other)) "another context followed")
      (setf *style* (gap-of-20-style :title-bars (not global)))
      (is (equal (list 20 0 (not global)) (planned-settings wm)))
      (is (eq global (run-command wm #'toggle-title-bars)))
      (is (equal (list 20 0 global) (planned-settings wm))))))

(test the-two-toggles-leave-each-others-setting
  (let ((*style* (gap-of-20-style))
        (wm (two-context-wm)))
    (run-command wm #'toggle-title-bars)
    (run-command wm #'toggle-gaps)
    (is (equal '(0 nil t) (planned-settings wm)))
    (run-command wm #'toggle-gaps)
    (is (equal '(20 0 t) (planned-settings wm)))))

(test a-snapshot-holds-each-contexts-own-style
  (let* ((*style* (gap-of-20-style))
         (wm (two-context-wm)))
    (run-command wm #'toggle-title-bars)
    (destructuring-bind (current &rest others)
        (mapcar #'live-context-style-changes (snapshot-contexts (state-snapshot wm)))
      (is (equal '(:title-bars t) current))
      (is (every #'null others) "another context has a style: ~S" others))))

;;; The pinned context's plans read the global style's pinned changes (IMP-150);
;;; the sequence's do not, and a snapshot does not keep them.

(test the-pinned-contexts-plan-reads-the-pinned-changes
  (let* ((*style* (gap-of-20-style :bar-focused '(1 2)
                                   :pinned '(:bar-focused (5 6))))
         (wm (make-pinned-wm))
         (pinned (pinned-context wm)))
    (flet ((bar-of (context)
             (style-bar-focused
              (plan-inputs-style (plan-inputs wm (cell-of wm context))))))
      (is (equal '(5 6) (bar-of pinned)))
      (is (equal '(1 2) (bar-of (current-context wm))) "the sequence took the pin's look")
      (is (eq (plan-inputs-style (plan-inputs wm (cell-of wm pinned)))
              (plan-inputs-style (plan-inputs wm (cell-of wm pinned))))
          "a second reading made a new style")
      (setf (context-style-changes pinned) '(:inner-gap 3))
      (is (equal '((5 6) 3) (list (bar-of pinned)
                                  (style-inner-gap
                                   (plan-inputs-style
                                    (plan-inputs wm (cell-of wm pinned))))))
          "the pin's own changes and its look did not combine")
      (is (equal '(:inner-gap 3)
                 (live-context-style-changes
                  (find :pinned (snapshot-contexts (state-snapshot wm))
                        :key #'live-context-role)))
          "a snapshot kept the pin's look"))))

;;; With the keyboard in the pinned context or a pad, the toggles act on that
;;; context, not on the current one under it.

(test toggle-title-bars-acts-on-the-overlay-the-keyboard-is-in
  (dolist (place '(:pin :pad))
    (let ((*style* (gap-of-20-style :title-bars t)))
      (let* ((wm (placed-window-wm (list place) :focused-p t))
             (overlay (keyboard-context wm)))
        (is (overlay-context-p overlay) "fixture: the keyboard is not in the ~A" place)
        (is (eq nil (run-command wm #'toggle-title-bars)))
        (is (equal '(20 0 nil) (planned-settings wm overlay))
            "the ~A kept its title bars" place)
        (is (equal '(20 0 t) (planned-settings wm)) "the current context lost its title bars")))))

;;; Classified changes (SL-056) lie over the pinned changes and a context's own.

(test classified-changes-are-laid-over-pinned-and-a-contexts-own
  (let* ((*style* (gap-of-20-style
                   :bar-focused '(1 2) :bar-active '(3 4)
                   :pinned '(:bar-focused (5 6) :bar-active (7 8))
                   :classified '(((state "blocked") :bar-focused (9 10)))))
         (wm (make-pinned-wm :area '(0 0 100 100)))
         (pinned (pinned-context wm)))
    (setf (context-style-changes pinned) '(:inner-gap 3))
    (let* ((window (pinned-window wm))
           (plan (shown-plan
                  (plan-inputs-with (plan-inputs wm (cell-of wm pinned))
                                    :classifications
                                    (list (list window (cons "state" "blocked")))))))
      (is (eq (context-style pinned) (plan-style plan)))
      (let ((style (subject-style plan window)))
        (is (equal '((9 10) (7 8) 3)
                   (list (style-bar-focused style) (style-bar-active style)
                         (style-inner-gap style))))))))

(test toggle-title-bars-acts-on-the-context-of-the-keyboards-cell-on-another-display
  (let ((*style* (gap-of-20-style :title-bars t)))
    (multiple-value-bind (wm seat near far a b)
        (two-display-wm :contexts '((:name "other")))
      (declare (ignore far))
      (let* ((other (find-context wm "other"))
             (held (cell-of wm other "DP-2"))
             (window (identified-window "w")))
        (register-windows wm a b window)
        (tile-last held window)
        (setf (monitor-held-context (monitor-on wm "DP-2")) other)
        (focus-in-order seat near (list a))
        (let ((*wm* wm))
          (enter-mode seat '*test-release-keymap*
                      (start-switch (list (occurrence near a) (occurrence held window)))))
        (run-command wm #'toggle-title-bars)
        (is (not (style-title-bars (context-style other))) "other kept its title bars")
        (is-true (style-title-bars (context-style (current-context wm)))
                 "the current context lost its title bars")))))
