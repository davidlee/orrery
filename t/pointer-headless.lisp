(in-package #:orrery/tests)

;;; The virtual pointer and the held keyboard on a real compositor (RV-051 F-5,
;;; SL-012 design § Events and adapters and § Headless tests): a
;;; wlr-virtual-pointer client's motion and button reach the WM as
;;; pointer_position and window_interaction, while wtype holds a modifier.

(def-suite* pointer-headless :in :integration)

(defun primary-seat-modifiers ()
  (in-wm (seat-modifiers (current-seat))))

(test held-modifiers-surround-the-body
  "River reports modifiers only while one is watched, so the test's root
enters an on-release keymap for Super (STD-001: never the shipped root)."
  (with-test-switcher (:root (test-keymap "Super+x" '*switcher-keymap*))
    (with-session (display)
      (wait-for-seat)
      (await-watched *super*)
      (with-held-modifiers (display "Super")
        (is-true (hold-started-p))
        (is-false (hold-ended-p))
        (is-eventually (logtest *super* (primary-seat-modifiers))
                       "the seat never saw Super held")))))

(test held-nothing-leaves-modifiers-clear
  (with-session (display)
    (wait-for-seat)
    (with-held-modifiers (display)
      (is-true (hold-started-p))
      (is (eql 0 (primary-seat-modifiers))))))

(test the-hold-lasts-as-long-as-the-body
  "The modifiers stay held however long the body runs, and the hold ends when
it returns, not after a fixed time."
  (with-session (display)
    (wait-for-seat)
    (let ((start (get-internal-real-time)))
      (with-held-modifiers (display "Super")
        (sleep 0.5)
        (is-false (hold-ended-p) "the hold ended before the body returned"))
      (is (< (/ (- (get-internal-real-time) start) internal-time-units-per-second)
             1.5)
          "the hold outlived the body"))))

(test virtual-pointer-reaches-the-wm
  (with-session (display)
    (spawn-windows 1)
    (with-observer
      (let ((window (in-wm (window-proxy (first (tree-windows (current-tree)))))))
        (with-held-modifiers (display)
          (with-virtual-pointer (display)
            (pointer-move-to 123 321)
            (pointer-press "MouseLeft")
            (pointer-release "MouseLeft")
            (is-eventually (member window (observed-interactions))
                           "river reported no interaction with the window")
            (is-eventually (equal '(123 . 321)
                                  (in-wm (seat-pointer-position (current-seat))))
                           "the seat never learned the pointer position")))))))

;;; A click on a float lying over a tile (SL-016 PHASE-07, design § Stacking and
;;; render): river's stack, after the place_tops of a render, puts the float
;;; above the tile that the focus last raised, so the window river reports the
;;; click on is the float. The test binds nothing and supplies its style and rule.

(test a-click-where-a-float-lies-over-a-tile-focuses-the-float
  (with-saved-values (*rules*)
    (setf *rules* '(share-h))
    (with-session (display (bare-float-style))
      (with-observer
        (multiple-value-bind (float tile) (tile-two-windows)
          (in-wm-settled (toggle-floating))
          (await-plan-sizes)
          (in-wm-settled (setf (seat-focus (current-seat) (current-cell)) tile))
          (await-plan-sizes)
          (is (eq tile (primary-seat-focus)) "fixture: the tile has the focus")
          (with-held-modifiers (display)
            (with-virtual-pointer (display)
              (click-window float)
              (await-interaction-with float)
              (is-eventually (eq float (primary-seat-focus))
                             "the click did not focus the float; focus is ~S"
                             (primary-seat-focus)))))))))
