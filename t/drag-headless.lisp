(in-package #:orrery/tests)

;;; The drag session against a real river (SL-012 design § Verification →
;;; Headless tests; RV-051 F-6): a real resize gesture whose last motion shares
;;; a frame with the release. The observer's manage sequences (t/headless.lisp)
;;; show which sequence river delivered each delta in.

(def-suite* drag-headless :in :integration)

(defparameter *divider-tolerance* 12
  "Pixels a divider may differ from where the pointer's motion puts it: gaps
and share rounding.")

(defun windows-left-to-right ()
  "The windows of the current plan, the one whose tile is leftmost first."
  (mapcar #'car (sort (copy-list (plan-windows (current-plan))) #'<
                      :key (lambda (entry) (rect-x (placement-rect (cdr entry)))))))

(defun left-window ()
  "The window whose tile is leftmost in the current plan."
  (first (windows-left-to-right)))

(defun current-tile-rect (window)
  "The rect of WINDOW's tile in the current plan."
  (placement-rect (plan-placement (current-plan) window)))

(defun tile-right-edge (window)
  "The x of WINDOW's tile's right edge in the current plan."
  (let ((rect (current-tile-rect window)))
    (+ (rect-x rect) (rect-width rect))))

(defun drag-slot ()
  "The primary seat's drag slot, read on the WM thread."
  (in-wm (seat-drag (current-seat))))

(defun delta-event (dx &optional (dy 0))
  "The observed event of a total motion DX DY."
  (list :op-delta dx dy))

(defun sequence-holds-p (sequence event)
  "True when SEQUENCE, a list of observed seat events, holds EVENT."
  (member event sequence :test #'equal))

(defun release-run (n)
  "The finished manage sequences from just after the N-1'th sequence that
delivered op_release through the N'th, or NIL until the N'th has finished."
  (let ((sequences (observed-sequences))
        (start 0)
        (found 0))
    (loop for index from 0
          for sequence in sequences
          when (sequence-holds-p sequence '(:op-release))
            do (when (= (incf found) n)
                 (return (subseq sequences start (1+ index))))
               (setf start (1+ index)))))

(defun drag-gesture (button start waypoint end &key at-waypoint)
  "Press BUTTON, a designator, at START, (X . Y), and wait until the seat holds
the drag; move to WAYPOINT and wait until river has reported that delta, then
call AT-WAYPOINT, a function of no arguments, if given; then send the motion to
END, the release and the frame in one flush."
  (pointer-move-to (car start) (cdr start))
  (pointer-press button)
  (is-eventually (let ((drag (drag-slot)))
                   (and (drag-p drag) (equal start (drag-start drag))))
                 "the seat never held a drag from ~S: ~S" start (drag-slot))
  (pointer-move-to (car waypoint) (cdr waypoint))
  (is-eventually (some (lambda (sequence)
                         (sequence-holds-p sequence
                                           (delta-event (- (car waypoint) (car start))
                                                        (- (cdr waypoint) (cdr start)))))
                       (observed-sequences))
                 "river never reported the delta to ~S" waypoint)
  (when at-waypoint (funcall at-waypoint))
  (release-drag-at button end))

(defun await-divider-near (window expected)
  "Wait until WINDOW's tile's right edge is within *DIVIDER-TOLERANCE* of EXPECTED."
  (is-eventually (<= (abs (- expected (tile-right-edge window))) *divider-tolerance*)
                 "the divider is at ~D, not near ~D" (tile-right-edge window) expected))

(defun check-release-delta (n dx &optional (dy 0))
  "Check that the Nth drag's total motion DX DY first appears in the sequence that
delivered its op_release, and in none of the sequences before it since the drag
before."
  (is-eventually (release-run n) "river never delivered the ~:R op_release" n)
  (let ((run (release-run n))
        (event (delta-event dx dy)))
    (is (sequence-holds-p (car (last run)) event)
        "the release sequence lacks the delta ~D ~D: ~S" dx dy (car (last run)))
    (is (notany (lambda (sequence) (sequence-holds-p sequence event))
                (butlast run))
        "the delta ~D ~D arrived before the release sequence: ~S" dx dy run)))

(test resize-gesture-follows-the-delta-of-the-release-sequence
  "A resize drag's final motion shares a frame with the release. The divider
follows that final delta, which first appears in the release sequence; the next
sequence finds the seat's slot clear; and a second drag from another start is
measured from its own start."
  (with-saved-values (*default-rule* *root-keymap*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap))
    (with-session (display)
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display "Super")
          (bind-and-wait "Super+MouseRight" 'drag-resize)
          (with-virtual-pointer (display)
            (let* ((left (left-window))
                   (first-divider (tile-right-edge left))
                   (y (cdr (window-centre left)))
                   (x0 (- first-divider 10))
                   (x1 (+ x0 150))
                   (x2 (- x0 150)))
              (drag-gesture "MouseRight" (cons x0 y) (cons x1 y) (cons x2 y))
              (check-release-delta 1 (- x2 x0))
              (is-eventually (null (drag-slot))
                             "the seat's drag slot is still ~S" (drag-slot))
              (await-divider-near left (+ first-divider (- x2 x0)))
              (is (> (abs (- (tile-right-edge left) (+ first-divider (- x1 x0))))
                     *divider-tolerance*)
                  "the divider stopped at the waypoint's, ~D" (tile-right-edge left))
              (let* ((second-divider (tile-right-edge left))
                     (x0* (+ second-divider 10))
                     (x3 (+ x0* 100)))
                (drag-gesture "MouseRight" (cons x0* y) (cons (+ x0* 50) y) (cons x3 y))
                (check-release-delta 2 (- x3 x0*))
                (await-divider-near left (+ second-divider (- x3 x0*)))))))))))

(defun drop-outline-items (role)
  "The desired chrome items of the running carry whose key is a drop outline of
ROLE, :grabbed or :hint, read on the WM thread."
  (in-wm (remove-if-not (lambda (item)
                          (let ((key (chrome-item-key item)))
                            (and (eq :drop (chrome-key-kind key))
                                 (eq role (second key)))))
                        (desired-chrome-of *wm*))))

(test alt-swap-gesture-exchanges-the-grabbed-window-with-the-one-under-the-waypoint
  "A Super+Alt+MouseLeft drag from the left window passes over the middle one,
with Alt held: the stored proposal is a :swap of the middle window and its
\(:drop :hint ...\) outline is drawn. The release frame's last motion is over
the right window, but the stored proposal swaps the left and middle windows;
the right one stays, the decisive delta first appears in the release sequence,
and no drop outline outlives the drag."
  (with-saved-values (*default-rule* *root-keymap*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap))
    (with-session (display)
      (spawn-windows 3)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display "Super" "Alt")
          (bind-and-wait "Super+Alt+MouseLeft" 'drag-under-pointer)
          (with-virtual-pointer (display)
            (destructuring-bind (a b c) (windows-left-to-right)
              (let ((start (window-centre a))
                    (over-b (window-centre b))
                    (over-c (window-centre c))
                    (rect-a (current-tile-rect a))
                    (rect-b (current-tile-rect b))
                    (rect-c (current-tile-rect c)))
                (drag-gesture "MouseLeft" start over-b over-c
                              :at-waypoint
                              (lambda ()
                                (is-eventually
                                 (let ((drag (drag-slot)))
                                   (and (drag-p drag)
                                        (let ((proposal (drag-proposal drag)))
                                          (and proposal
                                               (eq :swap (proposal-operation proposal))
                                               (eq b (proposal-target proposal))))))
                                 "the stored proposal is not a :swap of b: ~S"
                                 (let ((drag (drag-slot)))
                                   (and (drag-p drag) (drag-proposal drag))))
                                (is-eventually (not (null (drop-outline-items :hint)))
                                               "no :hint drop outline is drawn")))
                (check-release-delta 1 (- (car over-c) (car start)))
                (is-eventually (null (drag-slot)) "the seat's drag slot is still ~S" (drag-slot))
                (is-eventually (equalp rect-b (current-tile-rect a))
                               "a is at ~S, not in b's place" (current-tile-rect a))
                (is (equalp rect-a (current-tile-rect b)) "b is at ~S" (current-tile-rect b))
                (is (equalp rect-c (current-tile-rect c)) "c moved to ~S" (current-tile-rect c))
                (is-eventually (and (null (drop-outline-items :hint))
                                    (null (drop-outline-items :grabbed)))
                               "drop outlines remain: ~S" (drop-outline-items :hint))))))))))

(test move-gesture-inserts-beside-the-window-under-the-pointer
  "A Super+MouseLeft drag of the left tile of a b c, carried over b's right
half near its right edge, stores a :beside proposal to b's right; the release
inserts a there, so the order is b a c: b takes a's old rect, a takes b's, c
stays, and no hint outlives the drag."
  (with-saved-values (*default-rule* *root-keymap*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap))
    (with-session (display)
      (spawn-windows 3)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display "Super")
          (bind-and-wait "Super+MouseLeft" 'drag-under-pointer)
          (with-virtual-pointer (display)
            (destructuring-bind (a b c) (windows-left-to-right)
              (let* ((start (window-centre a))
                     (rect-a (current-tile-rect a))
                     (rect-b (current-tile-rect b))
                     (rect-c (current-tile-rect c))
                     (b-rect (current-tile-rect b))
                     (y (+ (rect-y b-rect) (floor (rect-height b-rect) 2)))
                     (right (+ (rect-x b-rect) (rect-width b-rect)))
                     (waypoint (cons (- right 40) y))
                     (end (cons (- right 10) y)))
                (drag-gesture "MouseLeft" start waypoint end
                              :at-waypoint
                              (lambda ()
                                (is-eventually
                                 (let ((drag (drag-slot)))
                                   (and (drag-p drag)
                                        (let ((proposal (drag-proposal drag)))
                                          (and proposal
                                               (eq :beside (proposal-operation proposal))
                                               (eq b (proposal-target proposal))
                                               (eq :right (proposal-where proposal))))))
                                 "the stored proposal is not :beside b on the :right: ~S"
                                 (let ((drag (drag-slot)))
                                   (and (drag-p drag) (drag-proposal drag))))))
                (check-release-delta 1 (- (car end) (car start)))
                (is-eventually (null (drag-slot))
                               "the seat's drag slot is still ~S" (drag-slot))
                (is (equal (list b a c) (windows-left-to-right))
                    "the order is ~S, not b a c" (windows-left-to-right))
                (is-eventually (equalp rect-a (current-tile-rect b))
                               "b is at ~S, not in a's place" (current-tile-rect b))
                (is (equalp rect-b (current-tile-rect a)) "a is at ~S" (current-tile-rect a))
                (is (equalp rect-c (current-tile-rect c)) "c moved to ~S" (current-tile-rect c))
                (is-eventually (null (drop-outline-items :hint))
                               "drop outlines remain: ~S" (drop-outline-items :hint))))))))))

(test mouse-right-inside-a-move-flips-the-destination
  "During a Super+MouseLeft :move of a tile, Super+MouseRight (drag-resize in
the test's keymap) flips the seat's drag to float instead of starting a resize:
the drag is still the same :move of the tile, its drag-floating-p is now true,
the stored proposal is :float, and the release floats the tile."
  (with-saved-values (*default-rule* *root-keymap*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap))
    (with-session (display)
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display "Super")
          (bind-and-wait "Super+MouseLeft" 'drag-under-pointer)
          (bind-and-wait "Super+MouseRight" 'drag-resize)
          (with-virtual-pointer (display)
            (destructuring-bind (a b) (windows-left-to-right)
              (declare (ignore b))
              (let* ((start (window-centre a))
                     (waypoint (cons (+ (car start) 60) (+ (cdr start) 40)))
                     (end (cons (+ (car waypoint) 30) (cdr waypoint))))
                (pointer-move-to (car start) (cdr start))
                (pointer-press "MouseLeft")
                (is-eventually (let ((drag (drag-slot)))
                                 (and (drag-p drag)
                                      (eq :move (drag-kind drag))
                                      (equal start (drag-start drag))))
                               "the seat never held a :move drag from ~S: ~S"
                               start (drag-slot))
                (let ((before (drag-slot)))
                  (is (not (drag-floating-p before))
                      "a tile :move starts with floating-p true"))
                (pointer-move-to (car waypoint) (cdr waypoint))
                (is-eventually (some (lambda (sequence)
                                       (sequence-holds-p
                                        sequence
                                        (delta-event (- (car waypoint) (car start))
                                                     (- (cdr waypoint) (cdr start)))))
                                     (observed-sequences))
                               "river never reported the delta to ~S" waypoint)
                (pointer-press "MouseRight")
                (is-eventually
                 (let* ((drag (drag-slot))
                        (proposal (and (drag-p drag) (drag-proposal drag))))
                   (and (drag-p drag)
                        (eq :move (drag-kind drag))
                        (eq a (drag-item drag))
                        (equal start (drag-start drag))
                        (drag-floating-p drag)
                        proposal
                        (eq :float (proposal-operation proposal))))
                 "Super+MouseRight did not flip the tile :move to a :float: ~S"
                 (let ((drag (drag-slot)))
                   (and (drag-p drag)
                        (list (drag-kind drag) (drag-item drag)
                              (drag-floating-p drag) (drag-proposal drag)))))
                ;; Both buttons are down now; release both with the motion to
                ;; END, so river ends the op in the release batch.
                (pointer-queue
                 (lambda () (pointer-motion-to (car end) (cdr end)))
                 (lambda () (pointer-button-request (button-code-of "MouseLeft") :released))
                 (lambda () (pointer-button-request (button-code-of "MouseRight") :released))
                 #'pointer-frame)
                (is-eventually (null (drag-slot))
                               "the seat's drag slot is still ~S" (drag-slot))
                (is-eventually (eq a (floated-window))
                               "a did not float; the floats are ~S"
                               (in-wm (floating-form (presented-cell))))))))))))

;;; Moving and growing a float with the pointer (IMP-109, IMP-111): the gestures
;;; a real river runs over a float move its box, and resize the sides of it, and
;;; the tiles around it keep theirs.

(defun floated-window ()
  "The window in the current cell's floating list, read on the WM thread."
  (in-wm (first (mapcar #'first (floating-form (presented-cell))))))

(defun centre-float (float)
  "Put FLOAT in the whole middle box of its cell, settled: a lifted tile hangs
past the float margin, and a float centred this way has room to grow."
  (let ((cell (in-wm (presented-cell))))
    (in-wm-settled (setf (floating-box cell float) (rect 1/4 1/4 1/2 1/2)))
    (await-plan-sizes)))

(defun tile-rects-beside (float)
  "The rects of the windows of the current plan other than FLOAT, as (window .
rect)."
  (mapcar (lambda (window) (cons window (current-tile-rect window)))
          (remove float (windows-left-to-right))))

(test move-gesture-carries-the-float-by-the-pointers-total-motion
  "A pointer drag over a float — what a left press starts — moves its tile by the
pointer's total motion, its size unchanged, and the tiles beneath it keep their
rects."
  (with-saved-values (*default-rule* *root-keymap*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap))
    (with-session (display (bare-float-style))
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display "Super")
          (bind-and-wait "Super+MouseLeft" 'drag-under-pointer)
          (with-virtual-pointer (display)
            (in-wm-settled (toggle-floating))
            (await-plan-sizes)
            (let ((float (floated-window))
                  (rect nil)
                  (start nil)
                  (end nil)
                  (tile-rects nil))
              (centre-float float)
              (setf rect (current-tile-rect float)
                    start (window-centre float)
                    end (cons (+ (car start) 60) (+ (cdr start) 40))
                    tile-rects (tile-rects-beside float))
              (drag-gesture "MouseLeft" start
                            (cons (+ (car start) 30) (cdr start)) end)
              (check-release-delta 1 (- (car end) (car start))
                                  (- (cdr end) (cdr start)))
              (await-plan-sizes)
              (let ((moved (current-tile-rect float)))
                (is (<= (abs (- (+ (rect-x rect) 60) (rect-x moved)))
                        *divider-tolerance*)
                    "the float is at x ~D, not ~D" (rect-x moved) (+ (rect-x rect) 60))
                (is (<= (abs (- (+ (rect-y rect) 40) (rect-y moved)))
                        *divider-tolerance*)
                    "the float is at y ~D, not ~D" (rect-y moved) (+ (rect-y rect) 40))
                (is (= (rect-width rect) (rect-width moved)) "the float's width changed")
                (is (= (rect-height rect) (rect-height moved)) "the float's height changed"))
              (dolist (entry tile-rects)
                (is (equalp (cdr entry) (current-tile-rect (car entry)))
                    "the tile beside the float moved")))))))))

(defun alt-down-with-delta-p (sequence alt)
  "True when SEQUENCE, a list of observed events, holds a modifiers_update with
ALT's bits down and an op_delta."
  (and (find-if (lambda (event)
                  (and (eq :modifiers (first event)) (logtest alt (second event))))
                sequence)
       (assoc :op-delta sequence)))

(test alt-pressed-mid-move-reaches-the-wm-with-a-delta
  "Alt pressed alone during a float move starts a manage sequence carrying
Alt's modifiers_update and an op_delta, and the seat reads Alt as held."
  (let ((alt-bit (modifier-bits "Alt")))
    (with-saved-values (*default-rule* *root-keymap*)
      (setf *default-rule* 'share-h
            *root-keymap* (empty-keymap))
      (with-session (display (bare-float-style))
        (spawn-windows 2)
        (await-plan-sizes)
        (with-observer
          (with-held-modifiers (display "Super")
            (bind-and-wait "Super+MouseLeft" 'drag-under-pointer)
            (with-virtual-pointer (display)
              (in-wm-settled (toggle-floating))
              (await-plan-sizes)
              (let ((float (floated-window)))
                (centre-float float)
                (let* ((start (window-centre float))
                       (waypoint (cons (+ (car start) 30) (cdr start)))
                       (end (cons (+ (car start) 60) (+ (cdr start) 40))))
                  (drag-gesture "MouseLeft" start waypoint end
                                :at-waypoint
                                (lambda ()
                                  (is-eventually
                                   (logtest alt-bit (in-wm (seat-watched (current-seat))))
                                   "the seat never watched Alt; it watches ~S"
                                   (in-wm (seat-watched (current-seat))))
                                  (let ((baseline (length (observed-sequences)))
                                        (alt nil))
                                    (unwind-protect
                                         (progn
                                           (setf alt (launch-holding-keyboard
                                                      display '("Alt")
                                                      :start-key nil :end-key nil))
                                           (is-eventually
                                            (some (lambda (sequence)
                                                    (alt-down-with-delta-p sequence alt-bit))
                                                  (nthcdr baseline (observed-sequences)))
                                            "no sequence after ~D held Alt's modifiers_update and an op_delta: ~S"
                                            baseline (nthcdr baseline (observed-sequences)))
                                           (is-true (in-wm (alt-held-p (current-seat)))
                                                    "the seat did not read Alt as held")
                                           (end-hold alt)
                                           (uiop:wait-process alt)
                                           (setf alt nil))
                                      (when alt
                                        (ignore-errors (end-hold alt))
                                        (uiop:wait-process alt))))))
                  (is-eventually (null (drag-slot))
                                 "the release left ~S" (drag-slot)))))))))))

(test grow-gesture-widens-the-float-by-the-pointers-total-motion
  "A resize drag over a float takes the side the grid picks at the grab — here
the float's right — and moves it by the pointer's total motion. The side
opposite stays where the grab found it, and the tiles around it keep their rects."
  (with-saved-values (*default-rule* *root-keymap*)
    (setf *default-rule* 'share-h
          *root-keymap* (empty-keymap))
    (with-session (display (bare-float-style))
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (with-held-modifiers (display "Super")
          (bind-and-wait "Super+MouseRight" 'drag-resize)
          (with-virtual-pointer (display)
            (in-wm-settled (toggle-floating))
            (await-plan-sizes)
            (let* ((float (floated-window))
                   (rect nil)
                   (start nil)
                   (end nil)
                   (tile-rects nil))
              (centre-float float)
              (setf rect (current-tile-rect float)
                    start (cons (+ (rect-x rect) (rect-width rect) -20)
                                (+ (rect-y rect) (floor (rect-height rect) 2)))
                    end (cons (+ (car start) 100) (cdr start))
                    tile-rects (tile-rects-beside float))
              (is (and (<= (rect-x rect) (car start)
                           (+ (rect-x rect) (rect-width rect) -1))
                       (<= (rect-y rect) (cdr start)
                           (+ (rect-y rect) (rect-height rect) -1)))
                  "fixture: the grab is on the float")
              (drag-gesture "MouseRight" start (cons (+ (car start) 60) (cdr start)) end)
              (check-release-delta 1 (- (car end) (car start)))
              (await-plan-sizes)
              (let ((grown (current-tile-rect float)))
                (is (= (rect-x rect) (rect-x grown)) "the float's left side moved")
                (is (<= (abs (- (+ (rect-width rect) 100) (rect-width grown)))
                        *divider-tolerance*)
                    "the float is ~D wide, not ~D" (rect-width grown)
                    (+ (rect-width rect) 100))
                (is (= (rect-height rect) (rect-height grown)) "the float's height changed"))
              (dolist (entry tile-rects)
                (is (equalp (cdr entry) (current-tile-rect (car entry)))
                    "the tile beside the float moved")))))))))

(test a-shrunk-float-stops-at-the-minimum-size-its-client-states
  "Only river shows that a client's own xdg_toplevel.set_min_size reaches the
float's floor. River sends the hint with the client's first dimensions, after it
announces the window, so the test waits for it."
  (with-session (display (bare-float-style))
    (with-observer
      (with-activating-client (client display :min-size '(300 . 200))
        (is-eventually (= 1 (tree-window-count)) "the client was not adopted")
        (in-wm-settled (toggle-floating))
        (let ((float (floated-window)))
          (is-eventually (equal '(300 200)
                                (in-wm (multiple-value-list (window-min-size float))))
                         "river never sent the client's minimum size")
          (in-wm-settled (move-edge :right -9/10)
                         (move-edge :bottom -9/10))
          (is (equal '(300 200) (cddr (shown-rect float)))
              "the float is ~S, not at its client's minimum" (shown-rect float))
          (is-eventually (equal '(300 . 200) (activator-size client))
                         "the client was last configured to ~S" (activator-size client))
          (activator-roundtrip client)
          (is (null (activator-error client))))))))

(defun title-centre (window)
  "The centre of WINDOW's settled title bar, (x . y) on screen."
  (destructuring-bind (x y width height) (placed-bar-box (settled-bar-of window))
    (cons (+ x (floor width 2)) (+ y (floor height 2)))))

(defmacro with-titled-float-session ((a f) &body body)
  "Run BODY on a real connection under a virtual pointer, modifiers held off, with
every window titled: tile A beside F, floated a quarter of the output in and a
quarter wide, and A focused. Then check river kept the session."
  `(with-spawn-rule
     (with-session (display (style-with (chrome-test-style) :title-bars t))
       (with-observer
         (spawn-windows 2)
         (await-plan-sizes)
         (let* ((leaves (named-windows '(a f)))
                (,a (leaf 'a leaves))
                (,f (leaf 'f leaves)))
           (in-wm-settled (install-tree '(share-h () a f) leaves)
                          (float-item (presented-cell) ,f (rect 1/4 1/4 1/4 1/4))
                          (setf (seat-focus (current-seat) (presented-cell)) ,a))
           (with-held-modifiers (display)
             (with-virtual-pointer (display)
               ,@body)))
         (is-true (wm-alive-p) "river ended the session")))))

(defun float-place (f)
  "The rect form of float F's placement in the current plan."
  (in-wm (rect-form (placement-rect (plan-placement (current-plan) f)))))

(defun title-drag-moves-float (f)
  "Drag float F by its title (60 . 40), the waypoint keeping the start's y (the
virtual pointer sends fractions of the output, and not every pixel survives them);
check it moved by that and the release cleared the slot. Answers the end point."
  (let* ((before (float-place f))
         (start (title-centre f))
         (end (cons (+ (car start) 60) (+ (cdr start) 40))))
    (drag-gesture "MouseLeft" start (cons (+ (car start) 30) (cdr start)) end)
    (is-eventually (equal (list* (+ 60 (first before)) (+ 40 (second before))
                                 (cddr before))
                          (float-place f))
                   "from ~S the float went to ~S" before (float-place f))
    (is-eventually (null (drag-slot)) "the release left ~S" (drag-slot))
    end))

(test a-floats-title-moves-it-with-an-unbound-button
  "On a real connection: an unbound left press on a float's title focuses the float
and drags it, and the release ends the drag; a click with no motion leaves it where
it is and no drag behind (IMP-158)."
  (with-titled-float-session (a f)
    (let ((end (title-drag-moves-float f)))
      (is-eventually (eq f (primary-seat-focus)) "the drag did not focus it")
      (let ((moved (float-place f)))
        (click-at (car end) (cdr end))
        (is-eventually (release-run 2) "the click's op_release never came")
        (is-eventually (null (drag-slot)) "the click left ~S" (drag-slot))
        (is (equal moved (float-place f)) "the click moved the float")))))

(test a-second-bar-gesture-after-a-bar-drag-holds-and-releases
  "After a float's title has been dragged past the threshold and its drag slot
cleared, a second bar gesture on a tile's title takes a hold below the threshold,
releases as a click, and leaves the slot clear."
  (with-titled-float-session (a f)
    (title-drag-moves-float f)
    (let ((tile-start (title-centre a)))
      (pointer-move-to (car tile-start) (cdr tile-start))
      (pointer-press "MouseLeft")
      (is-eventually
       (let ((drag (drag-slot)))
         (and (drag-p drag)
              (eq :move (drag-kind drag))
              (not (drag-past-threshold-p drag))
              (eq a (drag-window drag))
              (equal tile-start (drag-start drag))))
       "the second bar gesture never took a hold on a: ~S" (drag-slot))
      (pointer-release "MouseLeft")
      (is-eventually (release-run 2) "the second bar gesture's op_release never came")
      (is-eventually (null (drag-slot)) "the second release left ~S" (drag-slot)))))

(test a-quick-bar-click-in-one-flush-releases-the-op
  "A left press and release on a title sent in one flush: river queues the
release behind the hold's op start, so the hold starts and its release arrives
as op_release; the slot clears and the title's window is focused."
  (with-titled-float-session (a f)
    (let ((start (title-centre f))
          (left (button-code-of "MouseLeft")))
      (is (eq a (primary-seat-focus)) "fixture: a is not focused")
      (pointer-move-to (car start) (cdr start))
      (pointer-queue
       (lambda () (pointer-button-request left :pressed))
       (lambda () (pointer-button-request left :released))
       #'pointer-frame)
      (is-eventually (release-run 1) "the quick click's op_release never came")
      (is-eventually (null (drag-slot)) "the quick click left ~S" (drag-slot))
      (is-eventually (eq f (primary-seat-focus)) "the quick click did not focus it"))))
