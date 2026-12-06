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

;;; A WM over the drag session: windows a and b side by side, a grab in a's
;;; right third.

(defparameter *grab-point* '(450 . 300)
  "In a's right third and middle band of GRAB-READY-WM's 1000 by 600 share-h:
a grab here picks the :right edge, the divider between a and b.")

(defparameter *grab-button* (parse-key "MouseRight")
  "The button the tests press to start a drag.")

(defmacro with-drag-session (&body body)
  "Run BODY with the root keymap, cancel keys, minimum share, style and rules
the drag session tests set themselves, never the shipped ones (STD-001)."
  `(with-test-root ((test-keymap))
     (with-minimum-share
       (let ((*style* (make-style))
             (*rules* '(share-h share-v)))
         ,@body))))

(defun grab-ready-wm (&key (seats (list (make-seat :seat))) second-context)
  "A WM over 1000 by 600 whose cell is a share-h of the adopted windows a and b,
its plan stored by one MANAGE and drawn by one RENDER, so a grab can start; each
seat of SEATS points at *GRAB-POINT*. With SECOND-CONTEXT a further context holds
c and d. Run under WITH-DRAG-SESSION."
  (let* ((windows (windows-by-name 'a 'b 'c 'd))
         (wm (make-test-wm :tree (sublis windows '(share-h () a b))
                           :focus (sublis windows '(a))
                           :seats seats :area '(0 0 1000 600)
                           :manager (make-instance 'rwm:river-window-manager-v1)
                           :contexts (and second-context
                                          (list (list :tree (sublis windows '(share-h () c d))
                                                      :focus (sublis windows '(c))))))))
    (apply #'register-windows wm (mapcar #'cdr windows))
    (dolist (seat seats)
      (setf (seat-pointer-position seat) *grab-point*))
    (let ((*wm* wm))
      (manage-sent wm)
      (rendered wm))
    wm))

(defun press-work (seat press)
  "A mailbox item that runs drag-resize as seat SEAT's binding does, with *PRESS*
bound to PRESS, a button, a key or NIL."
  (lambda ()
    (let ((*seat* seat) (*press* press))
      (drag-resize))))

(defun grab-sent (wm seat)
  "The requests one MANAGE of WM sends when SEAT presses *GRAB-BUTTON*."
  (manage-after-posting wm (press-work seat *grab-button*)))

(defun posted-by-river (wm thunk)
  "The items a river event handler posts: call THUNK, which calls it, with *WM*
bound as on the WM thread, and take what it posted off WM's mailbox, oldest first."
  (let ((*wm* wm))
    (funcall thunk))
  (take-all (wm-mailbox wm)))

(defun session-event-work (wm handler)
  "The items river's session lock event HANDLER, a function of the manager
proxy, posts to WM, built with a river_window_manager_v1 manager."
  (posted-by-river wm (lambda () (funcall handler (wm-manager wm)))))
