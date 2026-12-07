(in-package #:orrery.model)

;;;; The built-in rules and their traits. A rule is a pure function
;;;; (children params rect active) -> one placement per child, in exact
;;;; rationals. Their handlers (resize.lisp, direction.lisp) are named here
;;;; only as symbols. See design § Rules → Built-in rules.

;;; share-h, share-v

(defun share (axis children rect)
  "Placements for CHILDREN side by side (AXIS :horizontal) or top to bottom
(:vertical) in RECT, sized by weight."
  (let ((weights (mapcar #'child-weight children)))
    (ecase axis
      (:horizontal
       (loop for (x . width) in (split-weighted (rect-x rect) (rect-width rect)
                                                weights)
             collect (placement (rect x (rect-y rect) width (rect-height rect)))))
      (:vertical
       (loop for (y . height) in (split-weighted (rect-y rect) (rect-height rect)
                                                 weights)
             collect (placement (rect (rect-x rect) y (rect-width rect) height)))))))

(defun share-h (children params rect active)
  "Place CHILDREN side by side, widths by weight."
  (declare (ignore params active))
  (share (rule-axis 'share-h) children rect))

(defun share-v (children params rect active)
  "Place CHILDREN top to bottom, heights by weight."
  (declare (ignore params active))
  (share (rule-axis 'share-v) children rect))

;;; master-stack

(defun master-ratio (params)
  "The master's share of the width in PARAMS; 1/2 when unset."
  (getf params :ratio 1/2))

(defun master-and-stack (children)
  "The master (the first child) and the stack (the rest) of CHILDREN."
  (values (first children) (rest children)))

(defun master-stack (children params rect active)
  "Place the first child, the master, on the left at :ratio of the width and
the rest stacked on the right by weight. The master's own weight is ignored;
a lone child gets all of RECT."
  (declare (ignore active))
  (multiple-value-bind (master stack) (master-and-stack children)
    (declare (ignore master))
    (if (null stack)
        (list (placement rect))
        (let* ((ratio (master-ratio params))
               (master-width (* (rect-width rect) ratio))
               (stack-rect (rect (+ (rect-x rect) master-width) (rect-y rect)
                                 (* (rect-width rect) (- 1 ratio))
                                 (rect-height rect))))
          (cons (placement (rect (rect-x rect) (rect-y rect) master-width
                                 (rect-height rect)))
                (share :vertical stack stack-rect))))))

;;; run-h

(defun run-width (params)
  "The width of a run's column as a fraction of the viewport, :width in
PARAMS; 1/2 when unset."
  (getf params :width 1/2))

(defun run-margin (params)
  "How far inside the viewport's edge, in pixels, the camera lands a run's
tile it moves, :margin in PARAMS; 32 when unset. Read by the camera step, not
by the rule."
  (getf params :margin 32))

(defun run-h (children params rect active)
  "Place CHILDREN left to right from RECT's left edge, each RUN-WIDTH of RECT's
width wide and RECT's full height; weights are ignored. The strip may run past
RECT's right edge; the camera (SHOW-CAMERA) shows the part around the focus.
Allowed only at a cell's root (root-only-p). New windows join its end when the
context's new-window policy is :last."
  (declare (ignore active))
  (let ((width (* (rect-width rect) (run-width params))))
    (loop for child in children
          for i from 0
          collect (placement (rect (+ (rect-x rect) (* i width)) (rect-y rect)
                                   width (rect-height rect))))))

;;; overlay

(defun overlay (children params rect active)
  "Give every child all of RECT; only the ACTIVE child is visible."
  (declare (ignore params))
  (loop for child in children
        collect (placement rect (eq child active))))

;;; tabbed

(defun tabbed (children params rect active)
  "Place CHILDREN as overlay does; the tab bar is reserved by tab-reserve."
  (overlay children params rect active))

(defun tab-reserve (params rect style)
  "Split RECT into the tab bar on top and the content below, as
\(values reserve content). The bar is :bar-height in PARAMS high, else STYLE's
bar height, and at most as high as RECT."
  (let ((bar (min (getf params :bar-height (style-bar-height style))
                  (rect-height rect))))
    (values (rect (rect-x rect) (rect-y rect) (rect-width rect) bar)
            (rect (rect-x rect) (+ (rect-y rect) bar) (rect-width rect)
                  (- (rect-height rect) bar)))))

;;; traits

(setf (rule-traits 'share-h)
      (make-rule-traits :axis :horizontal :transparent-p t)
      (rule-traits 'share-v)
      (make-rule-traits :axis :vertical :transparent-p t)
      (rule-traits 'master-stack)
      (make-rule-traits :transparent-p t :move-edge 'master-stack-move-edge
                        :step 'master-stack-step :beside 'master-stack-beside
                        :entry 'master-stack-entry)
      (rule-traits 'overlay)
      (make-rule-traits)
      (rule-traits 'tabbed)
      (make-rule-traits :reserve 'tab-reserve)
      (rule-traits 'run-h)
      (make-rule-traits :axis :horizontal :root-only-p t
                        :move-edge 'run-move-edge))
