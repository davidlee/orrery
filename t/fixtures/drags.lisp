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

(defun total-motion-to (drag point)
  "(values DX DY): the total motion since DRAG's grab that puts the pointer at
POINT, (x . y)."
  (values (- (car point) (car (drag-start drag)))
          (- (cdr point) (cdr (drag-start drag)))))

(defun drag-moved-to (drag point)
  "DRAG moved so that its point is POINT, (x . y)."
  (multiple-value-call #'drag-moved drag (total-motion-to drag point)))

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
and its plan's area, history, style and camera, WM unlocked, window open)
except PREMISES, keywords of DRAG-LIVE-P that replace them. The camera is the
one DRAG's plan records, NIL for the plans the drag fixtures evaluate."
  (let ((plan (drag-plan drag)))
    (apply #'drag-live-p drag
           (append premises
                   (list :cell (drag-cell drag) :tree (drag-last-tree drag)
                         :area (plan-area plan) :history (plan-history plan)
                         :style (plan-style plan) :camera (plan-camera plan)
                         :locked-p nil :window-closed-p nil)))))

;;; A WM over the drag session: windows a and b side by side, a grab in a's
;;; right third.

(defparameter *grab-point* '(450 . 300)
  "In a's right third and middle band of GRAB-READY-WM's 1000 by 600 share-h:
a grab here picks the :right edge, the divider between a and b.")

(defparameter *grab-button* (parse-key "MouseRight")
  "The button the tests press to start a drag.")

(defparameter *middle-float* '((f (1/4 1/4 1/2 1/2)))
  "GRAB-READY-WM's :FLOATING for the float f over the middle of the cell, x 250
to 750: it covers *GRAB-POINT* and the divider between a and b.")

(defmacro with-drag-session (&body body)
  "Run BODY with the root keymap, cancel keys, minimum share, style and rules
the drag session tests set themselves, never the shipped ones (STD-001)."
  `(with-test-root ((test-keymap))
     (with-minimum-share
       (with-manage-config
         ,@body))))

(defun grab-ready-wm (&key (seats (list (make-seat :seat))) second-context
                        (form '(share-h () a b)) floating (focus '(a)))
  "A WM over 1000 by 600 whose cell is the tree literal FORM, by default a share-h
of the adopted windows a and b; FORM may name c and d too. FLOATING, a list of
\(NAME BOX [MARKS]) as MAKE-TEST-WM's :FLOATING takes them but with the window
a name, floats those windows as well. Its plan is stored by
one MANAGE and drawn by one RENDER, so a grab can start; each seat of SEATS points
at *GRAB-POINT*. FOCUS names the windows in focus, most recent first. With
SECOND-CONTEXT a further context holds c and d. Run under WITH-DRAG-SESSION."
  (let* ((windows (apply #'windows-by-name 'a 'b 'c 'd (mapcar #'first floating)))
         (wm (make-test-wm :tree (sublis windows form)
                           :floating (sublis windows floating)
                           :focus (sublis windows focus)
                           :seats seats :area '(0 0 1000 600)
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

(defun press-work (seat press &optional (command #'drag-resize))
  "A mailbox message that runs COMMAND, drag-resize or drag-under-pointer, as
seat SEAT's binding does, with *PRESS* bound to PRESS, a button, a key or NIL."
  (lambda ()
    (let ((*seat* seat) (*press* press))
      (funcall command))))

(defun grab-sent (wm seat &optional (command #'drag-resize))
  "The requests one MANAGE of WM sends when SEAT presses *GRAB-BUTTON* to run
COMMAND."
  (manage-after-posting wm (press-work seat *grab-button* command)))

(defun drop-sent (wm seat point &rest earlier-work)
  "The requests one MANAGE of WM sends when EARLIER-WORK, mailbox messages, has run
and SEAT's drag then steps to POINT, (x . y), and river reports the release, all
in that one sequence."
  (apply #'manage-after-posting wm
         (append earlier-work
                 (list (lambda ()
                         (multiple-value-call #'drag-step seat
                           (total-motion-to (seat-drag seat) point)))
                       (lambda () (drag-finish seat))))))

(defun swap-roles (items)
  "The role, :grabbed or :target, of each swap outline among ITEMS, chrome items,
in order."
  (loop for item in items
        for key = (chrome-item-key item)
        when (eq :swap (chrome-key-kind key))
          collect (second key)))

(defun posted-by-river (wm thunk)
  "The messages a river event handler posts: call THUNK, which calls it, with *WM*
bound as on the WM thread, and take what it posted off WM's mailbox, oldest first."
  (let ((*wm* wm))
    (funcall thunk))
  (take-all (wm-mailbox wm)))

(defun posted-message-of (wm thunk)
  "The one message THUNK, a call of a river handler, posts to WM; NIL, with a failed
check, when it posts none or several."
  (let* ((messages (posted-by-river wm thunk))
         (posted (length messages)))
    (is (= 1 posted) "expected one posted message, got ~S" messages)
    (and (= 1 posted) (first messages))))

(defun a-river-manager ()
  "A river_window_manager_v1 proxy for river's own event handlers: they dispatch
on the proxy of the object the event names and post to the WM thread's mailbox,
so a test needs no manager of its own to deliver one."
  (make-instance 'rwm:river-window-manager-v1))

(defun session-event-work (wm handler)
  "The items river's session lock event HANDLER, a function of the manager
proxy, posts to WM, built with A-RIVER-MANAGER: the handler dispatches on the
proxy it is handed, not on WM's own."
  (posted-by-river wm (lambda () (funcall handler (a-river-manager)))))
