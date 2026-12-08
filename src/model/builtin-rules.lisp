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

(defun left-count (left-max n)
  "How many of N stack children sit left of the master under LEFT-MAX: N for
:all; min(LEFT-MAX, N − 1), not below 0, for a non-negative integer; 0 for
anything else."
  (cond ((eq left-max :all) n)
        ((typep left-max '(integer 0)) (min left-max (max 0 (1- n))))
        (t 0)))

;; LEFT-MAX-ADJUSTED lives here, not in tree.lisp, because tree.lisp compiles
;; first in the system and LEFT-COUNT is defined below it (POL-001 allows no
;; forward reference).

(defun left-max-adjusted (container delta)
  "CONTAINER, a master-stack, with its left count moved by DELTA and stored as
:left-max: the visible left count clamped to the stack, kept as :all at the
top so the master stays on the right as the stack grows. CONTAINER itself when
nothing changes or it has no stack."
  (let* ((n (length (rest (container-children container))))
         (params (rule-params container))
         (visible (left-count (getf params :left-max 0) n))
         (left (min n (max 0 (+ visible delta)))))
    (if (= left visible)
        container
        (container-with-rule-params
         container (params-with params :left-max (if (= left n) :all left))))))

(defun master-columns (children params)
  "The columns of a master-stack with CHILDREN and its PARAMS entry, as
\(values left master right): two lists of children, in order, around the master
child. All three nil when CHILDREN is empty."
  (let* ((stack (rest children))
         (count (left-count (getf params :left-max 0) (length stack))))
    (values (subseq stack 0 count) (first children) (nthcdr count stack))))

(defun master-stack (children params rect active)
  "Place CHILDREN in the columns MASTER-COLUMNS reads. The columns that hold a
window share the width, from one split in screen order: the master at :ratio
and each side column (1 − :ratio) / 2, so only :all puts the master on the
right, and a lone master fills RECT. A side column shares its height among its
windows by weight; the master's own weight is ignored. One placement per child,
the master first, then the side columns in child order."
  (declare (ignore active))
  (multiple-value-bind (left master right) (master-columns children params)
    (when master
      (let* ((ratio (master-ratio params))
             (sides (count-if #'identity (list left right)))
             (side (if (zerop sides) 0 (/ (- 1 ratio) sides)))
             (weights (list (if left side 0)
                            (if (zerop sides) 1 ratio)
                            (if right side 0)))
             (rects (loop for (x . width) in (split-weighted (rect-x rect)
                                                            (rect-width rect)
                                                            weights)
                          collect (rect x (rect-y rect) width
                                        (rect-height rect)))))
        (destructuring-bind (left-rect master-rect right-rect) rects
          (append (list (placement master-rect))
                  (and left (share :vertical left left-rect))
                  (and right (share :vertical right right-rect))))))))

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

(defun run-column-width (params rect)
  "The width of each column of a run in RECT under PARAMS."
  (* (rect-width rect) (run-width params)))

(defun run-extent (params rect count)
  "The canvas rect COUNT columns of a run in RECT take under PARAMS: from RECT's
left edge, RECT's full height."
  (rect (rect-x rect) (rect-y rect)
        (* count (run-column-width params rect)) (rect-height rect)))

(defun run-h (children params rect active)
  "Place CHILDREN left to right from RECT's left edge, each RUN-WIDTH of RECT's
width wide and RECT's full height; weights are ignored. The strip may run past
RECT's right edge; the camera (SHOW-CAMERA) shows the part around the focus.
Allowed only at a cell's root (root-only-p). New windows join its end when the
context's new-window policy is :last."
  (declare (ignore active))
  (let ((width (run-column-width params rect)))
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
                        :entry 'master-stack-entry :mirror 'master-stack-mirror)
      (rule-traits 'overlay)
      (make-rule-traits)
      (rule-traits 'tabbed)
      (make-rule-traits :reserve 'tab-reserve)
      (rule-traits 'run-h)
      (make-rule-traits :axis :horizontal :root-only-p t
                        :move-edge 'run-move-edge))
