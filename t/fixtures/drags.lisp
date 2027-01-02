;;;; Drag values from tree literals, and the readings and drives tests make of them.

(in-package #:orrery/tests)

(defun grabbed-drag (kind tree window point
                     &key (area *wide-area*) history (style (make-style))
                       (cell :cell) (edges nil edges-p) floating
                       (stacking history))
  "A drag of KIND (:resize or :swap) on WINDOW, grabbed at POINT, (x . y), in the
plan of TREE evaluated in AREA with HISTORY and STYLE, with the floats FLOATING
and their STACKING as EVALUATED-PLAN takes them. TREE is a named tree keyword, a tree literal or a
tree. A resize takes the edges RESIZE-EDGES picks at POINT, unless EDGES gives
them as (edge extent) specs."
  (let ((plan (evaluated-plan (if (keywordp tree) (named-form tree) tree)
                              :history history :area area :style style
                              :floating floating :stacking stacking)))
    (make-drag :kind kind :cell cell :window window :start point :plan plan
               :edges (cond (edges-p
                             (loop for (edge extent) in edges
                                   collect (make-drag-edge :edge edge
                                                           :extent extent)))
                            ((eq kind :resize)
                             (resize-edges plan window point))))))

(defun resized-tree (drag dx dy)
  "The tree of DRAG's one grip after the total motion DX DY."
  (first (resized-trees drag dx dy)))

(defun last-tree (drag)
  "The tree DRAG's one grip last wrote."
  (grip-last (first (drag-grips drag))))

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
                          (resized-trees current dx dy))))
          steps :initial-value drag))

(defun move-drag (item plan &key (window (if (container-p item)
                                            (first (item-windows item))
                                            item))
                              (start '(100 . 100)) (point start) floating-p
                              (past-threshold-p t) shade-changed-p)
  "A :move drag carrying ITEM in PLAN, grabbed on WINDOW at START and at POINT,
\(x . y), whose destination is FLOATING-P, with threshold state
PAST-THRESHOLD-P and SHADE-CHANGED-P."
  (make-drag :kind :move :cell :cell :window window :start start :point point
             :plan plan :item item :floating-p floating-p
             :past-threshold-p past-threshold-p
             :shade-changed-p shade-changed-p))

(defun drag-live-under (drag &rest premises &key (floating (plan-floating (drag-plan drag)))
                                                  (tree (if (drag-grips drag)
                                                            (last-tree drag)
                                                            (plan-tree (drag-plan drag))))
                             &allow-other-keys)
  "DRAG-LIVE-P of DRAG under the premises it was made in (its cell, that owns its
plan's windows, its last tree, and its plan's floating list, area, history and
style, drawn layers :tiled and :floating, WM unlocked, window open) except
PREMISES, keywords of DRAG-LIVE-P that replace them. The trees of its grips are those TREE
and FLOATING hold."
  (let ((plan (drag-plan drag)))
    (apply #'drag-live-p drag
           (append premises
                   (list :cell (drag-cell drag)
                         :owned (mapcar #'car (plan-windows plan))
                         :tree tree
                         :floating floating
                         :held (loop for grip in (drag-grips drag)
                                     collect (holding-tree tree floating (grip-item grip)))
                         :area (plan-area plan) :history (plan-history plan)
                         :style (plan-style plan)
                         :drawn-layers '(:tiled :floating)
                         :locked-p nil :window-closed-p nil)))))

;;; A WM over the drag session: windows a and b side by side, a grab in a's
;;; right third.

(defparameter *grab-point* '(450 . 300)
  "In a's right third and middle band of GRAB-READY-WM's 1000 by 600 share-h:
a grab here picks the :right edge, the divider between a and b.")

(defparameter *grab-button* (parse-key "MouseRight")
  "The button the tests press to start a drag.")

(defun holding (seat name &optional (down t))
  "Make the modifier NAME known and down on SEAT when DOWN, else known and up,
leaving any other modifier bits as they were."
  (let ((bits (modifier-bits name)))
    (setf (seat-known seat) (logior (seat-known seat) bits)
          (seat-modifiers seat) (if down
                                    (logior (seat-modifiers seat) bits)
                                    (logand (seat-modifiers seat) (lognot bits))))
    seat))

(defun holding-alt (seat &optional (down t))
  "HOLDING for Alt."
  (holding seat "Alt" down))

(defparameter *middle-float* '((f (1/4 1/4 1/2 1/2)))
  "GRAB-READY-WM's :FLOATING for the float f over the middle of the cell, x 250
to 750: it covers *GRAB-POINT* and the divider between a and b.")

(defparameter *shaded-float* '((f (1/4 1/4 1/2 1/2) (:minimised :on)))
  "*MIDDLE-FLOAT*, minimised: its title alone shows, (250 130 500 20).")

(defun float-state (wm)
  "(FOCUS SHADE DX DY): the window with the keyboard, whether f is :open or :shaded, and
how far in pixels it has moved from where *MIDDLE-FLOAT* has it."
  (let* ((cell (presented-cell wm))
         (f (called wm 'f))
         (box (floating-box cell f)))
    (list (focused-name wm)
          (if (member f (cell-suppressed-windows cell)) :shaded :open)
          (* 1000 (- (rect-x box) 1/4))
          (* 600 (- (rect-y box) 1/4)))))

(defparameter *test-drop-hint-colours*
  '(:beside #x0a0a0aff :band #x0b0b0bff :join #x0c0c0cff
    :swap #x0d0d0dff :float #x0e0e0eff)
  "Hint colours distinct from each other and from the shipped defaults.")

(defparameter *test-drop-grabbed-colour* #x010203ff
  "A grabbed outline colour distinct from the shipped default.")

(defmacro with-drop-outline-style ((&key (width 2)) &body body)
  "Run BODY with the drop outline width WIDTH and the test colours, never the
shipped defaults (STD-001)."
  `(let ((*drop-outline-width* ,width)
         (*drop-grabbed-colour* *test-drop-grabbed-colour*)
         (*drop-hint-colours* *test-drop-hint-colours*))
     ,@body))

(defmacro with-drag-session (&body body)
  "Run BODY with the root keymap, cancel keys, minimum share, style, rules, drop
outlines, drag threshold (8 px) and drop band (24 px) the drag session tests set
themselves, never the shipped ones (STD-001)."
  `(with-test-root ((test-keymap))
     (with-minimum-share
       (with-manage-config
         (with-drop-outline-style ()
           (let ((*drag-threshold* 8)
                 (*drop-band-width* 24))
             ,@body))))))

(defun grab-ready-wm (&key (seats (list (make-seat :seat))) second-context
                        (form '(share-h () a b)) floating (focus '(a)))
  "A WM over 1000 by 600 whose cell is the tree literal FORM, by default a share-h
of the adopted windows a and b; FORM may name c and d too. FLOATING, a list of
\(ITEM BOX [MARKS]) as MAKE-TEST-WM's :FLOATING takes them but with each window
a name, floats those windows as well: ITEM a name or a container literal. Its plan is stored by
one MANAGE and drawn by one RENDER, so a grab can start; each seat of SEATS points
at *GRAB-POINT*. FOCUS names the windows in focus, most recent last. With
SECOND-CONTEXT a further context holds c and d. Run under WITH-DRAG-SESSION."
  (let* ((windows (apply #'windows-by-name 'a 'b 'c 'd
                         (loop for (item) in floating
                               append (item-windows (item-of item)))))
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

(defun pressing (seat point &optional (command #'drag-under-pointer))
  "A mailbox message in which SEAT presses at POINT, (x . y), to run COMMAND, a swap by default."
  (setf (seat-pointer-position seat) point)
  (press-work seat *grab-button* command))

(defun grab-sent (wm seat &optional (command #'drag-resize))
  "The requests one MANAGE of WM sends when SEAT presses *GRAB-BUTTON* to run
COMMAND."
  (manage-after-posting wm (press-work seat *grab-button* command)))

(defun drag-step-to (seat point)
  "A mailbox message in which SEAT's drag steps to POINT, (x . y)."
  (lambda ()
    (multiple-value-call #'drag-step seat (total-motion-to (seat-drag seat) point))))

(defun drop-sent (wm seat point &rest earlier-work)
  "The requests one MANAGE of WM sends when EARLIER-WORK, mailbox messages, has run
and SEAT's drag then steps to POINT, (x . y), and river reports the release, all
in that one sequence."
  (apply #'manage-after-posting wm
         (append earlier-work
                 (list (drag-step-to seat point)
                       (lambda () (drag-finish seat))))))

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

;;; The pointer across tiers (SL-029 PHASE-06): a hand-built display, the
;;; geometry HIT-TILE hits an item in.

(defun item-frame (plan window)
  "The rect PLAN frames WINDOW in: the frame HIT-TILE grows by the style's rings
to hit the window in."
  (second (assoc window (orrery.model::plan-item-frames plan (placed-bars plan)))))

(defun a-ring-only-point (plan window)
  "A point outside WINDOW's frame in PLAN and inside the rect HIT-TILE hits it
in: the ring band alone."
  (let ((frame (item-frame plan window)))
    (cons (1- (rect-x frame))
          (+ (rect-y frame) (floor (rect-height frame) 2)))))

;;; A WM of a base cell and a pinned cell drawn together, as MAKE-PINNED-WM
;;; builds it: the display the drag session's pointer crosses.

(defun pinned-grab-wm (&key (form '(share-h () a b)) (pinned (floats-in-box 'p))
                            pinned-focus floating (focus '(a))
                            (seats (list (make-seat :seat))) (point *grab-point*))
  "A WM over 1000 by 600 whose base cell holds the tree literal FORM, by default
a share-h of a and b, focused on the windows of FOCUS, most recent last, and
whose pinned context floats PINNED, each (NAME BOX [MARKS]) as MAKE-TEST-WM's
:FLOATING takes them but with the window a NAME: by default p mid-cell, focusing
PINNED-FOCUS. FLOATING is GRAB-READY-WM's. Its plans are stored by one MANAGE
and drawn by one RENDER, so a press can start a drag; each seat of SEATS points
at POINT, (x . y). Run under WITH-DRAG-SESSION."
  (let* ((names (remove-duplicates
                 (append (tree-windows (tree-of form))
                         (mapcar #'first pinned)
                         (mapcar #'first floating))))
         (windows (apply #'windows-by-name names))
         (wm (make-pinned-wm :tree (sublis windows form)
                             :floating (sublis windows floating)
                             :focus (sublis windows focus)
                             :pinned (sublis windows pinned)
                             :pinned-focus (sublis windows pinned-focus)
                             :seats seats :area '(0 0 1000 600))))
    (apply #'register-windows wm (mapcar #'cdr windows))
    ;; The pinned cell ends focused; give the base the keyboard, as a display
    ;; with nothing pressed starts.
    (focus-in-order (first seats) (presented-cell wm) (sublis windows focus))
    (dolist (seat seats)
      (setf (seat-pointer-position seat) point))
    (let ((*wm* wm))
      (manage-sent wm)
      (rendered wm))
    wm))

(defun pinned-window-in (wm name)
  "The window of WM's pinned cell whose proxy is NAME."
  (find name (cell-windows (pinned-cell wm)) :key #'window-proxy))

(defun press-and-release-sent (wm seat point &optional (command #'drag-under-pointer))
  "The requests one MANAGE of WM sends when SEAT's press of *GRAB-BUTTON* at
POINT, (x . y), starts COMMAND's drag and SEAT releases it in that sequence: a
click, which takes the focus of what it presses."
  (manage-after-posting wm (pressing seat point command)
                        (lambda () (drag-finish seat))))

;;; Shared with the drag-session and tier-visibility suites.

(defparameter *over-b* '(900 . 300)
  "A point in b's tile of GRAB-READY-WM, also when a's weight is 3.")

(defparameter *over-b-beneath-the-float* '(600 . 300)
  "A point in b's tile that the float f of *MIDDLE-FLOAT* covers.")

(defun grabbed (wm seat &optional (command #'drag-resize))
  "Run the sequence in which SEAT presses the grab button in WM to run COMMAND;
return SEAT's drag, which must have started."
  (grab-sent wm seat command)
  (seat-drag seat))

(defun drag-after (wm command work &optional (seat (first (wm-seats wm))))
  "What becomes of SEAT's drag of COMMAND when WORK, a mailbox message, runs in
the next sequence: :ENDED, with one op_end sent, or :RUNNING, with none; NIL for
anything else. SEAT is WM's first seat by default."
  (is (drag-p (grabbed wm seat command)) "fixture: ~S started no drag" command)
  (let ((ends (calls-named :op-end (manage-after-posting wm work))))
    (cond ((and (equal (list (list :op-end (seat-proxy seat))) ends)
                (eq :ending (seat-drag seat)))
           :ended)
          ((and (null ends) (drag-p (seat-drag seat)))
           :running))))

(defun focuses (wm name)
  "A mailbox message in which WM's first seat clicks the window NAME of the
current cell."
  (lambda () (click-focus (first (wm-seats wm)) (window-in wm name))))

(defun float-placement (wm name)
  "The placement of float NAME in WM's stored plan."
  (let ((*wm* wm))
    (plan-placement (cell-plan (presented-cell wm)) (window-in wm name))))

(defun moved-sent (wm seat point)
  "The requests one MANAGE of WM sends when SEAT's running drag steps to POINT."
  (manage-after-posting wm (drag-step-to seat point)))

(defun left-chrome-press (seat position instant &optional released)
  "Record what SEAT's chrome pointer reports before river's interaction: a left
press on the chrome surface :SURFACE at POSITION at INSTANT, then its release
when RELEASED. A test that leaves it out models a touch, a tablet or another
button."
  (let ((left (button-code (parse-key "MouseLeft"))))
    (chrome-button seat left t :surface position instant)
    (when released
      (chrome-button seat left nil :surface position instant))))

(defun title-press-sent (wm name point &key (mouse t) released)
  "The requests one MANAGE of WM sends when river reports its first seat's press,
the pointer at POINT, on the title of the window NAME. With MOUSE (the default) a
left chrome press at :SURFACE at POINT comes first, and its release when RELEASED."
  (let* ((seat (first (wm-seats wm)))
         (window (window-in wm name))
         (instant (orrery.wm::seat-interaction-instant seat)))
    (a-live-surface wm (list :bar :child window) :title-role
                    (a-strip-item window window (presented-cell wm)))
    (setf (seat-pointer-position seat) point)
    (manage-after-posting
     wm (lambda ()
          (when mouse (left-chrome-press seat point instant released))
          (setf (seat-shell-interaction seat) :title-role)))))

;;; A press on a bar WM draws (SL-036 PHASE-10), with its instant.

(defun bar-press (wm subject instant &key (mouse t) released cell)
  "A mailbox message in which river reports that WM's first seat pressed, at INSTANT,
the middle of what WM's chrome draws for SUBJECT, a window or a container: its title,
its strip or its tab, in CELL when CELL is given. The seat's pointer goes there now. With
MOUSE (the default) a
left chrome press at :SURFACE at that position comes first, and its release when
RELEASED."
  (flet ((region-in (item)
           (find-if (lambda (region)
                      (and (eq subject (press-region-subject region))
                           (or (null cell) (eq cell (press-region-cell region)))))
                    (chrome-item-press-regions item))))
    (let* ((seat (first (wm-seats wm)))
           (item (find-if #'region-in (desired-chrome-of wm)))
           (key (chrome-item-key item)))
      (destructuring-bind ((x y width height) (origin-x origin-y))
          (list (press-region-box (region-in item)) (rest (chrome-item-origin item)))
        (let ((position (cons (+ origin-x x (floor width 2))
                              (+ origin-y y (floor height 2)))))
          (setf (seat-pointer-position seat) position)
          (a-live-surface wm key key item)
          (lambda ()
            (when mouse (left-chrome-press seat position instant released))
            (record-press seat key instant)))))))

(defun press-bar (wm subject instant &key (mouse t) released cell)
  "The requests of WM's next manage sequence, in which BAR-PRESS's message runs, and
of the render after it."
  (let ((managed (manage-after-posting
                  wm (bar-press wm subject instant :mouse mouse :released released
                                                    :cell cell))))
    (append managed (let ((*wm* wm)) (rendered wm)))))

(defun group-of (wm name)
  "The container that holds the window NAME in WM's current cell."
  (tree-container-of (cell-tree (presented-cell wm)) (called wm name)))

;;; Two displays under the pointer (SL-058)

(defparameter *on-dp-2* '(1100 . 300)
  "A point of DP-2 of TWO-DISPLAY-GRAB-WM, in its first tile.")

(defun two-display-grab-wm (&key (far '(c d)))
  "GRAB-READY-WM's share-h of a and b on DP-1, and beside it DP-2, as large, whose
cell tiles the windows FAR names, of a, b, c and d: a or b there is held by both.
DP-1 has the focus and the seat points at *GRAB-POINT*. Its plans are stored by one
MANAGE and drawn by one RENDER. Run under WITH-DRAG-SESSION."
  (let* ((windows (windows-by-name 'a 'b 'c 'd))
         (wm (make-test-wm :outputs '(("DP-1" (0 0 1000 600))
                                      ("DP-2" (1000 0 1000 600)))
                           :tree (sublis windows '(share-h () a b))
                           :focus (sublis windows '(a)))))
    (apply #'register-windows wm (mapcar #'cdr windows))
    (apply #'tile-last (cell-of wm (current-context wm) "DP-2") (sublis windows far))
    (setf (seat-pointer-position (first (wm-seats wm))) *grab-point*)
    (let ((*wm* wm))
      (manage-sent wm)
      (rendered wm))
    wm))

(defun drag-pressed-at (wm point)
  "The drag WM's first seat has after it presses at POINT, (x . y), to swap, or
NIL; a drag it started is finished, so that the next press is free."
  (let ((seat (first (wm-seats wm))))
    (manage-after-posting wm (pressing seat point))
    (prog1 (and (drag-p (seat-drag seat)) (seat-drag seat))
      (manage-after-posting wm (lambda () (drag-finish seat)))
      (manage-sent wm))))

(defparameter *left-of-the-float* '(100 . 300)
  "A point in a's tile that the float f of *MIDDLE-FLOAT* does not cover.")

(defparameter *right-of-the-float* '(720 . 300)
  "A point in the right third of the float f of *MIDDLE-FLOAT*: a grab here takes
its right side.")

(defmacro with-titled-drag-session (&body body)
  "WITH-DRAG-SESSION, every window titled, and presses on bars timed for a
double-click interval of 220 ms."
  `(with-drag-session
     (let ((*style* (test-style :title-bars t :bar-height 20))
           (*double-click-interval* 220))
       ,@body)))
