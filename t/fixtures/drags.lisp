;;;; Drag values from tree literals, and the readings and drives tests make of them.

(in-package #:orrery/tests)

(defun grabbed-drag (kind tree window point
                     &key (area *wide-area*) history (style (make-style))
                       (cell :cell) (edges nil edges-p))
  "A drag of KIND (:resize or :swap) on WINDOW, grabbed at POINT, (x . y), in the
plan of TREE evaluated in AREA with HISTORY and STYLE. TREE is a named tree
keyword, a tree literal or a tree. A resize takes the edges RESIZE-EDGES picks
at POINT, unless EDGES gives them as (edge extent) specs."
  (let ((plan (evaluated-plan (if (keywordp tree) (named-form tree) tree)
                              :history history :area area :style style)))
    (make-drag :kind kind :cell cell :window window :start point :plan plan
               :edges (cond (edges-p
                             (loop for (edge extent) in edges
                                   collect (make-drag-edge :edge edge
                                                           :extent extent)))
                            ((eq kind :resize)
                             (resize-edges plan window point))))))

(defun drag-edge-forms (edges)
  "EDGES, drag-edges, as (edge extent) specs in the order :left :right :top
:bottom, whatever order they came in."
  (sort (mapcar (lambda (edge)
                  (list (drag-edge-edge edge) (drag-edge-extent edge)))
                edges)
        #'< :key (lambda (spec) (position (first spec) '(:left :right :top :bottom)))))

(defun drag-through (drag steps)
  "DRAG after each of STEPS, (dx dy) totals since the grab, in turn: moved to
the step, and holding the tree its resize gave."
  (reduce (lambda (current step)
            (destructuring-bind (dx dy) step
              (drag-wrote (drag-moved current dx dy)
                          (resize-tree current dx dy))))
          steps :initial-value drag))

(defun drag-live-under (drag &rest premises)
  "DRAG-LIVE-P of DRAG under the premises it was made in (its cell, last tree,
and its plan's area, history and style, WM unlocked, window open) except
PREMISES, keywords of DRAG-LIVE-P that replace them."
  (let ((plan (drag-plan drag)))
    (apply #'drag-live-p drag
           (append premises
                   (list :cell (drag-cell drag) :tree (drag-last-tree drag)
                         :area (plan-area plan) :history (plan-history plan)
                         :style (plan-style plan)
                         :locked-p nil :window-closed-p nil)))))
