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

;;; A wheel on the pinned river (IMP-064): the protocol end to end, from a
;;; scroll with Super held to the command of its direction.

(test a-wheel-step-runs-the-command-of-its-direction
  (with-saved-values (*root-keymap* *scroll-cooldown*)
    (setf *root-keymap* (empty-keymap)
          *scroll-cooldown* 0)
    (with-session (display)
      (needing-global (display "river_axis_bindings_v1")
        (wait-for-seat)
        (with-held-modifiers (display "Super")
          (bind-and-wait "Super+WheelUp" 'record-other)
          (bind-and-wait "Super+WheelDown" 'record-mode)
          (with-virtual-pointer (display)
            (with-recordings
              (scroll-notches :vertical-scroll 1)
              (is-true (await-marks 1) "scrolling down ran nothing")
              (scroll-notches :vertical-scroll -1)
              (is-true (await-marks 2) "scrolling up ran nothing; marks ~S" (marks))
              (is (equal '((:mode *root-keymap*) :other) (marks))))))))))

;;; A click on a float lying over a tile (SL-016 PHASE-07, design § Stacking and
;;; render): river's stack, after the place_tops of a render, puts the float
;;; above the tile that the focus last raised, so the window river reports the
;;; click on is the float. The test binds nothing and supplies its style and rule.

(test a-click-where-a-float-lies-over-a-tile-focuses-the-float
  (with-saved-values (*default-rule*)
    (setf *default-rule* 'share-h)
    (with-session (display (bare-float-style))
      (with-observer
        (multiple-value-bind (float tile) (tile-two-windows)
          (in-wm-settled (toggle-floating))
          (await-plan-sizes)
          (in-wm-settled (setf (seat-focus (current-seat) (presented-cell)) tile))
          (await-plan-sizes)
          (is (eq tile (primary-seat-focus)) "fixture: the tile has the focus")
          (with-held-modifiers (display)
            (with-virtual-pointer (display)
              (click-window float)
              (await-interaction-with float)
              (is-eventually (eq float (primary-seat-focus))
                             "the click did not focus the float; focus is ~S"
                             (primary-seat-focus)))))))))

;;; A click on a float's shadow (SL-016 PHASE-08, design § The shadow): the
;;; shadow's input region is empty, so river routes the click to the tile that
;;; lies beneath it, not to the float whose strip it is. The style's shadow is
;;; the test's own, 24 px wide, so a strip is easy to hit.

(defparameter *shadow-width* 24)

(defun shadow-only-point (float)
  "A point (x . y) in the right shadow strip of the float FLOAT, whose border
box is its rect (the style has no ring): beside the float, below its top edge
by the shadow's width, at its middle height."
  (destructuring-bind (x y width height) (shown-rect float)
    (cons (+ x width (floor *shadow-width* 2))
          (+ y *shadow-width* (floor height 2)))))

(defun point-in-rect-p (point rect-form)
  "True when POINT, (x . y), lies in RECT-FORM, (x y width height)."
  (destructuring-bind (x y width height) rect-form
    (and (<= x (car point) (+ x width -1)) (<= y (cdr point) (+ y height -1)))))

(test a-click-on-a-floats-shadow-focuses-the-tile-beneath-it
  (with-saved-values (*default-rule*)
    (setf *default-rule* 'share-h)
    (with-session (display (bare-float-style
                            :float-shadow (list (list *shadow-width*) #x000000ff)))
      (with-observer
        (multiple-value-bind (float tile) (tile-two-windows)
          (in-wm-settled (toggle-floating))
          (await-plan-sizes)
          (is (eq float (primary-seat-focus)) "fixture: the float has the focus")
          (let ((point (shadow-only-point float)))
            (is (point-in-rect-p point (shown-rect tile)) "fixture: the tile lies beneath")
            (is (not (point-in-rect-p point (shown-rect float)))
                "fixture: the point is outside the float")
            (with-held-modifiers (display)
              (with-virtual-pointer (display)
                (click-at (car point) (cdr point))
                (await-interaction-with tile)
                (is-eventually (eq tile (primary-seat-focus))
                               "the click on the shadow did not focus the tile; focus is ~S"
                               (primary-seat-focus))))))))))

;;; Idleness (IMP-251): the bind, the notification and input's end of it.

(test the-feed-says-when-input-stops-and-comes-back
  (with-saved-values (*idle-timeout*)
    (setf *idle-timeout* 200)
    (with-session (display)
      (wait-for-seat)
      (with-control-socket (server)
        (with-virtual-pointer (display)
          (with-event-stream (stream server "idle")
            (labels ((next (idle-p)
                       (loop for event = (next-event stream :timeout 10)
                             while event
                             when (and (equal "idle" (event-name event))
                                       (eq idle-p (and (fact event "idle") t)))
                               return event)))
              (is-true (next t) "input stopped and the feed never said so")
              (pointer-move-to 40 50)
              (let ((back (next nil)))
                (is-true back "input came back and the feed never said so")
                (is (equal "user" (fact back "actor")))
                (is (<= 200 (fact back "lasted")))))))))))
