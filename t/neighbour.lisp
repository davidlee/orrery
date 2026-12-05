;;;; Directional focus over a plan. See design § Directional focus and the
;;;; fresh plan.
;;;;
;;;; PLAN-FROM-LITERAL comes from the tree-literal file.

(in-package #:orrery/tests)

(def-suite* directional-focus :in :unit)

(defun neighbour-in (literal window side)
  "The window PLAN-NEIGHBOUR answers for WINDOW towards SIDE in the plan of the
literal LITERAL ((window x y width height [:hidden]) ...), in plan order."
  (plan-neighbour (plan-from-literal literal) window side))

(defparameter *figure*
  '((a 0 0 100 50) (b 120 0 100 50) (c 0 70 140 50) (d 160 70 60 50))
  "Design § Directional focus's figure, as a plan literal: a and b on top, c
under a and into b's columns, d under b.")

(test side-span-is-the-extent-along-the-side-signed-towards-it
  (let ((rect (rect 10 20 30 40)))
    (loop for (side near far) in '((:right 10 40) (:left -40 -10)
                                   (:bottom 20 60) (:top -60 -20))
          do (is (equal (list near far) (multiple-value-list (side-span rect side)))
                 "~S" side))))

(test plan-neighbour-in-the-figure-from-a-right-is-b
  ;; b and d are strict (c overlaps a's columns); b has the nearer centre
  (is (eq 'b (neighbour-in *figure* 'a :right)))
  ;; with b gone the strict d beats the merely beyond c
  (is (eq 'd (neighbour-in (remove 'b *figure* :key #'first) 'a :right)))
  ;; with b and d gone only c is beyond, and it is not strict: the fallback
  (is (eq 'c (neighbour-in (remove-if (lambda (w) (member w '(b d))) *figure*
                                      :key #'first)
                           'a :right))))

(test plan-neighbour-in-the-figure-from-c-top-is-a
  ;; a and b are strict; a has the nearer centre
  (is (eq 'a (neighbour-in *figure* 'c :top)))
  (is (eq 'b (neighbour-in (remove 'a *figure* :key #'first) 'c :top)))
  (is (eq 'c (neighbour-in *figure* 'a :bottom)))
  (is (eq 'a (neighbour-in *figure* 'b :left))))

(test plan-neighbour-prefers-a-farther-strict-candidate-to-a-nearer-diagonal
  (is (eq 'strict
          (neighbour-in '((diagonal 60 100 100 100) (strict 300 0 100 100)
                          (me 0 0 100 100))
                        'me :right))))

(test plan-neighbour-falls-back-to-the-nearest-beyond-without-a-strict-candidate
  (is (eq 'near (neighbour-in '((far 80 200 100 100) (near 60 100 100 100)
                                (behind -200 0 100 100) (me 0 0 100 100))
                              'me :right))))

(test plan-neighbour-has-no-wrap-at-the-edge
  (let ((plan '((a 0 0 100 50) (b 120 0 100 50) (c 0 70 100 50))))
    (is (null (neighbour-in plan 'b :right)))
    (is (null (neighbour-in plan 'a :left)))
    (is (null (neighbour-in plan 'a :top)))
    (is (null (neighbour-in plan 'c :bottom)))))

(test plan-neighbour-never-answers-a-hidden-entry
  (is (eq 'far (neighbour-in '((me 0 0 100 100) (tab 100 0 100 100 :hidden)
                               (far 300 0 100 100))
                             'me :right)))
  (is (null (neighbour-in '((me 0 0 100 100) (tab 100 0 100 100 :hidden))
                          'me :right))))

(test plan-neighbour-starts-from-a-hidden-window
  (is (eq 'b (neighbour-in '((me 0 0 100 100 :hidden) (b 100 0 100 100))
                           'me :right))))

(test plan-neighbour-of-a-window-with-no-entry-is-nil
  (is (null (neighbour-in *figure* 'absent :right)))
  (is (null (neighbour-in '() 'a :right)))
  (is (null (plan-neighbour (make-plan) 'a :right))))

(test plan-neighbour-never-answers-the-window-itself
  (is (null (neighbour-in '((me 0 0 100 100)) 'me :right))))

(test plan-neighbour-tie-goes-to-the-earlier-entry
  ;; above and below are mirrored about me's centre line
  (let ((me '(me 0 100 100 100))
        (above '(above 200 0 100 100))
        (below '(below 200 200 100 100)))
    (is (eq 'above (neighbour-in (list me above below) 'me :right)))
    (is (eq 'below (neighbour-in (list below me above) 'me :right)))))
