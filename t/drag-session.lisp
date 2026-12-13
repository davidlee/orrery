;;;; The drag session over MANAGE. See design § The drag session.

(in-package #:orrery/tests)

(def-suite* drag-session :in :unit)

(defun a-width (wm)
  "The width of window a's tile in the fresh plan of WM's cell."
  (let ((*wm* wm))
    (rect-width (placement-rect (plan-placement (fresh-plan wm) (window-in wm 'a))))))

(defun grabbed (wm seat &optional (command #'drag-resize))
  "Run the sequence in which SEAT presses the grab button in WM to run COMMAND;
return SEAT's drag, which must have started."
  (grab-sent wm seat command)
  (seat-drag seat))

;;; Start guards

(test a-button-press-over-a-tile-starts-a-resize-drag
  ;; EX-2: all guards hold; state is set, then op_start_pointer is sent once.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (sent (grab-sent wm seat))
           (drag (seat-drag seat)))
      (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
      (is (drag-p drag))
      (when (drag-p drag)
        (is (eq :resize (drag-kind drag)))
        (is (eq (window-in wm 'a) (drag-window drag)))
        (is (eq (presented-cell wm) (drag-cell drag)))))))

(test a-key-press-or-no-press-starts-no-drag
  ;; EX-6 row 1: guard (button-p *press*).
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (is (null (calls-named :op-start-pointer
                             (manage-after-posting
                              wm (press-work seat (parse-key "Super+x"))
                              (press-work seat nil)))))
      (is (null (seat-drag seat)))
      (is (drag-p (grabbed wm seat)) "the button press does not start"))))

(test a-press-without-a-pointer-position-or-over-no-tile-starts-nothing
  ;; EX-2 guards 4 and 5: a position, and a window under it. A press over no
  ;; window is no site at all: nothing to read a tile from, and nothing said
  ;; about it.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (dolist (command (list #'drag-resize #'drag-under-pointer))
        (setf (seat-pointer-position seat) nil)
        (is (quiet-p (grab-sent wm seat command)) "~S reported a press with no pointer"
            command)
        (setf (seat-pointer-position seat) '(-5 . -5))
        (let ((sent (grab-sent wm seat command)))
          (is (null (calls-named :op-start-pointer sent)))
          (is (quiet-p sent) "~S reported a press over no tile" command))
        (is (null (seat-drag seat))))
      (setf (seat-pointer-position seat) *grab-point*)
      (is (drag-p (grabbed wm seat)) "a pointer over a tile does not start"))))

(test a-press-before-the-stored-plan-is-current-starts-nothing
  ;; EX-2 guard 4: plan-current-p; the press runs before arrange replans.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm)))
      (is (null (calls-named
                 :op-start-pointer
                 (manage-after-posting
                  wm
                  (lambda ()
                    (edit-tree cell (lambda (tree) (tree-set-rule tree :root 'share-v))))
                  (press-work seat *grab-button*)))))
      (is (null (seat-drag seat)))
      (is (drag-p (grabbed wm seat)) "once replanned the press does not start"))))

(test a-start-while-locked-does-nothing
  ;; EX-2 guard 2: the WM is not locked.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (apply #'manage-after-posting wm
             (session-event-work wm #'rwm:river-window-manager-v1-session-locked))
      (is (wm-locked-p wm))
      (is (null (calls-named :op-start-pointer (grab-sent wm seat))))
      (is (null (seat-drag seat)))
      (apply #'manage-after-posting wm
             (session-event-work wm #'rwm:river-window-manager-v1-session-unlocked))
      (is (drag-p (grabbed wm seat)) "an unlocked WM does not start"))))

(test a-press-while-the-plan-shows-a-zoom-starts-nothing
  ;; RV-064 F-11 (QUE-009): no drag starts while the rendered plan shows a zoom.
  (with-drag-session
    (let* ((wm (wm-with-output (grab-ready-wm) :out 1000 600))
           (seat (first (wm-seats wm)))
           (a (window-in wm 'a)))
      (flet ((zoom-a (mark)
               (mark-in-cell (presented-cell wm) a :maximized mark)
               (let ((*wm* wm))
                 (manage-sent wm)
                 (rendered wm))))
        (zoom-a :on)
        (is (plan-zooms (cell-plan (presented-cell wm))) "the plan shows a zoom")
        (dolist (command (list #'drag-resize #'drag-under-pointer))
          (is (null (calls-named :op-start-pointer (grab-sent wm seat command)))
              "~S started under a zoom" command)
          (is (null (seat-drag seat))))
        (zoom-a :off)
        (is (drag-p (grabbed wm seat)) "with the zoom ended the press does not start")))))

(test a-drawn-float-over-a-maximised-tile-cannot-be-dragged
  ;; SL-029 PHASE-14 (design.md 421-424): a maximised tile persists under a
  ;; focused float, so the float is drawn; the plan still shows a zoom, and no
  ;; drag starts, the drawn float included.
  (with-drag-session
    (let* ((wm (wm-with-output
                (grab-ready-wm :floating *middle-float* :focus '(f a))
                :out 1000 600))
           (seat (first (wm-seats wm)))
           (a (window-in wm 'a))
           (f (window-in wm 'f)))
      (mark-in-cell (presented-cell wm) a :maximized :on)
      (let ((*wm* wm))
        (manage-sent wm)
        (rendered wm))
      (let ((plan (cell-plan (presented-cell wm))))
        (is (eq :maximized (plan-zoom-of plan a))
            "fixture: the tile's zoom persists under the float")
        (is-true (placement-visible-p (plan-placement plan f))
                 "fixture: the float is drawn"))
      (dolist (command (list #'drag-resize #'drag-under-pointer))
        (is (null (calls-named :op-start-pointer (grab-sent wm seat command)))
            "~S started on a drawn float under a zoom" command)
        (is (null (seat-drag seat)))))))

(test a-start-is-refused-while-another-seats-drag-runs
  ;; EX-2 guard 3: one drag at a time in the WM.
  (with-drag-session
    (let* ((first-seat (make-seat :seat-a))
           (second-seat (make-seat :seat-b))
           (wm (grab-ready-wm :seats (list first-seat second-seat))))
      (is (drag-p (grabbed wm first-seat)))
      (is (null (calls-named :op-start-pointer (grab-sent wm second-seat))))
      (is (null (seat-drag second-seat))))))

;;; The :ending slot

(test a-delta-with-no-drag-sets-ending-and-sends-nothing
  ;; EX-3: a stray op_delta on a NIL slot sets :ending.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (sent (manage-after-posting wm (lambda () (drag-step seat 5 5)))))
      (is (eq :ending (seat-drag seat)))
      (is (null (calls-named :op-start-pointer sent)))
      (is (null (calls-named :op-end sent))))))

(test a-start-is-refused-while-the-slot-is-ending
  ;; EX-6 row 4: the stray delta then the press in one sequence; the next sequence starts.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (is (null (calls-named :op-start-pointer
                             (manage-after-posting
                              wm (lambda () (drag-step seat 5 5))
                              (press-work seat *grab-button*)))))
      (is (drag-p (grabbed wm seat)) "the slot did not clear for the next sequence"))))

(test ending-clears-before-the-next-sequences-mailbox
  ;; EX-5: a start posted in the sequence after the stray delta succeeds.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (manage-after-posting wm (lambda () (drag-step seat 5 5)))
      (is (eq :ending (seat-drag seat)))
      (is (equal '((:op-start-pointer :seat))
                 (calls-named :op-start-pointer (grab-sent wm seat)))))))

(test the-unlock-sequence-starts-no-drag
  ;; EX-6 row 7: session_unlocked, a stray op_delta, a scheduled press, in order.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (apply #'manage-after-posting wm
             (session-event-work wm #'rwm:river-window-manager-v1-session-locked))
      (is (null (calls-named
                 :op-start-pointer
                 (apply #'manage-after-posting wm
                        (append (session-event-work
                                 wm #'rwm:river-window-manager-v1-session-unlocked)
                                (list (lambda () (drag-step seat 5 5))
                                      (press-work seat *grab-button*)))))))
      (is (not (wm-locked-p wm)))
      (is (drag-p (grabbed wm seat)) "the next sequence does not start"))))

(test a-start-after-a-release-in-the-same-sequence-is-refused
  ;; EX-6 row 12: op_start_pointer never follows that seat's op_end in a sequence.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (is (drag-p (grabbed wm seat)))
      (let ((sent (manage-after-posting wm (lambda () (drag-finish seat))
                                        (press-work seat *grab-button*))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (null (calls-named :op-start-pointer sent)))))))

;;; Steps and release

(test a-live-step-writes-the-resized-tree-through-the-cell
  ;; EX-3: resize-tree is stored with edit-tree and recorded with drag-wrote.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (before (cell-tree cell)))
      (grabbed wm seat)
      (let ((sent (manage-after-posting wm (lambda () (drag-step seat 100 0)))))
        (is (not (eq before (cell-tree cell))))
        (is (= 600 (a-width wm)) "the divider did not follow the pointer")
        (is (drag-p (seat-drag seat)))
        (is (eq (cell-tree cell) (drag-last-tree (seat-drag seat))))
        (is (equal '(550 . 300) (drag-point (seat-drag seat))))
        (is (null (calls-named :op-end sent)) "the drag ended")))))

(test a-step-that-changes-nothing-writes-nothing
  ;; EX-3, EX-6 row 10: an equal tree is not stored; the drag stays live.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm)))
      (grabbed wm seat)
      (manage-after-posting wm (lambda () (drag-step seat 100 0)))
      (let ((written (cell-tree cell))
            (sent (manage-after-posting wm (lambda () (drag-step seat 100 0)))))
        (is (eq written (cell-tree cell)) "an equal tree was stored again")
        (is (drag-p (seat-drag seat)))
        (is (null (calls-named :op-end sent)))))))

(test a-release-sends-op-end-and-the-slot-is-ending
  ;; EX-4: drag-finish ends a running drag.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (grabbed wm seat)
      (let ((sent (manage-after-posting wm (lambda () (drag-finish seat)))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

;;; Settling: a drag that is no longer live ends in the sequence that ends it

(test a-lock-mid-drag-ends-the-drag-in-that-sequence
  ;; EX-5, EX-6 row 8: session_locked, then settle-drags ends the drag.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (grabbed wm seat)
      (let ((sent (apply #'manage-after-posting wm
                         (session-event-work
                          wm #'rwm:river-window-manager-v1-session-locked))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test a-context-switch-ends-the-drag-in-that-sequence
  ;; EX-5, EX-6 row 9: the drag's cell is no longer the current cell.
  (with-drag-session
    (let* ((wm (grab-ready-wm :second-context t))
           (seat (first (wm-seats wm))))
      (grabbed wm seat)
      (let ((sent (manage-after-posting
                   wm (lambda () (let ((*seat* seat)) (next-context))))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test a-step-after-a-context-switch-ends-the-drag-and-writes-nothing
  ;; EX-3: drag-step checks liveness before it edits; on failure, end-drag.
  (with-drag-session
    (let* ((wm (grab-ready-wm :second-context t))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (before (cell-tree cell)))
      (grabbed wm seat)
      (let ((sent (manage-after-posting
                   wm (lambda () (let ((*seat* seat)) (next-context)))
                   (lambda () (drag-step seat 100 0)))))
        (is (eq before (cell-tree cell)) "the step wrote a cell that is not current")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test a-window-adopted-mid-drag-ends-the-drag-in-that-sequence
  ;; EX-5: settle-drags runs after the manage-time tree writers, not just the mailbox.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (grabbed wm seat)
      (setf (wm-windows wm) (append (wm-windows wm) (list (make-window :e :e-node))))
      (let ((sent (manage-after-posting wm)))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test removing-a-seat-discards-its-drag-and-sends-it-no-op-end
  ;; EX-1, EX-6 row 11: even in a sequence that locks, so the drag is not live.
  (with-drag-session
    (let* ((primary (make-seat :seat-a))
           (dragging (make-seat :seat-b))
           (wm (grab-ready-wm :seats (list primary dragging))))
      (is (drag-p (grabbed wm dragging)))
      ;; river's op_delta and op_release for the seat, queued after the removal
      (let ((sent (apply #'manage-after-posting wm
                         (lambda () (mark-seat-removed dragging))
                         (append (session-event-work
                                  wm #'rwm:river-window-manager-v1-session-locked)
                                 (list (lambda () (drag-step dragging 5 5))
                                       (lambda () (drag-finish dragging)))))))
        (is (null (calls-named :op-end sent)))
        (is (not (drag-p (seat-drag dragging))) "the removed seat kept its drag")))))

;;; Adapters: the handler changes no state, the posted message does

(test river-seat-op-delta-only-posts
  ;; design § Events and adapters: the posted message steps the seat's drag.
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat))))
    (let ((message (posted-message-of wm (lambda () (rwm:river-seat-v1-op-delta proxy 3 4)))))
      (is (null (seat-drag seat)) "the handler changed the seat")
      (when (functionp message)
        (funcall message)
        (is (eq :ending (seat-drag seat)))))
    (is (null (posted-by-river
                wm (lambda ()
                     (rwm:river-seat-v1-op-delta (make-instance 'rwm:river-seat-v1) 1 1))))
        "a stranger posted work")))

(test river-seat-op-release-only-posts
  ;; design § Events and adapters: the posted message ends the seat's running drag.
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat)))
         (held (grabbed-drag :resize '(share-h () a b) 'a '(450 . 300))))
    (setf (seat-drag seat) held)
    (let ((message (posted-message-of wm (lambda () (rwm:river-seat-v1-op-release proxy)))))
      (is (eq held (seat-drag seat)) "the handler changed the seat")
      (when (functionp message)
        (let ((sent (requests-sent *manage-requests* (lambda () (funcall message)))))
          (is (equal (list (list :op-end proxy)) (calls-named :op-end sent)))
          (is (eq :ending (seat-drag seat))))))
    (is (null (posted-by-river
                wm (lambda ()
                     (rwm:river-seat-v1-op-release (make-instance 'rwm:river-seat-v1)))))
        "a stranger posted work")))

(test river-session-lock-events-only-post
  ;; design § Lock and removal: the posted messages set and clear locked-p.
  (let* ((manager (make-instance 'rwm:river-window-manager-v1))
         (wm (make-test-wm :manager manager)))
    (let ((lock (posted-message-of
                 wm (lambda () (rwm:river-window-manager-v1-session-locked manager)))))
      (is (not (wm-locked-p wm)) "the handler changed the WM")
      (when (functionp lock)
        (funcall lock)
        (is (wm-locked-p wm))))
    (let ((unlock (posted-message-of
                   wm (lambda () (rwm:river-window-manager-v1-session-unlocked manager)))))
      (is (wm-locked-p wm) "the handler changed the WM")
      (when (functionp unlock)
        (funcall unlock)
        (is (not (wm-locked-p wm)))))))

;;; Swap drags (SL-012 PHASE-07). In grab-ready-wm's 1000 by 600 share-h, a is the
;;; left half and b the right; grabbed at *GRAB-POINT*, in a.

(defparameter *over-b* '(900 . 300)
  "A point in b's tile of GRAB-READY-WM, also when a's weight is 3.")

(defun dropped-form (point &key (form '(share-h () a b)))
  "The tree literal after a swap drag of a, grabbed at *GRAB-POINT* in the WM of
FORM, steps to POINT and is released; and, second, the tree before."
  (with-drag-session
    (let* ((wm (grab-ready-wm :form form))
           (seat (first (wm-seats wm)))
           (before (proxy-form wm)))
      (grabbed wm seat #'drag-under-pointer)
      (drop-sent wm seat point)
      (values (proxy-form wm) before))))

(test a-grab-takes-focus
  ;; A press that starts a drag is a press on that window, as a click is: the
  ;; grabbed window is the focused one. For a float that is also what raises it,
  ;; since floats stack by focus recency.
  (dolist (command (list #'drag-resize #'drag-under-pointer))
    (with-drag-session
      (let* ((wm (grab-ready-wm :focus '(b)))
             (seat (first (wm-seats wm))))
        (is (eq (window-in wm 'b) (primary-focus wm)) "fixture: b has the focus")
        (is (drag-p (grabbed wm seat command)))
        (is (eq (window-in wm 'a) (primary-focus wm))
            "~S did not take the focus of the window it grabbed" command)))))

(test a-focus-change-after-the-grab-ends-the-swap-drag
  ;; The grab's own focus write must not end the drag (A-GRAB-TAKES-FOCUS). A
  ;; focus change the grab did not make must: the focus is a premise of the
  ;; plan, and a swap drag acts on that plan.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (before (cell-tree cell)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "no swap drag")
      (let ((sent (drop-sent wm seat *over-b*
                             (lambda () (click-focus seat (window-in wm 'b))))))
        (is (eq before (cell-tree cell)) "the drop swapped after the focus moved")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))))))

(test a-grab-of-a-float-takes-focus-and-raises-it
  ;; f lies under g where they overlap. The grab at f's own corner takes the
  ;; focus, and the focus is the stacking order among floats, so the point they
  ;; share now hits f.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating '((f (0 0 1/2 1/2)) (g (1/4 1/4 1/2 1/2)))
                              :focus '(g)))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (overlap '(300 . 200)))
      (is (eq (window-in wm 'g) (hit-tile (cell-plan cell) overlap))
          "fixture: g is the float on top")
      (setf (seat-pointer-position seat) '(100 . 100))
      (let ((*wm* wm))
        (grab-sent wm seat #'drag-under-pointer)
        (is (eq (window-in wm 'f) (primary-focus wm))
            "the grab did not take the float's focus")
        (is (eq (window-in wm 'f) (hit-tile (cell-plan cell) overlap))
            "the grabbed float did not come to the front")))))

(test a-press-over-a-float-takes-its-focus-as-well-as-starting-a-grow
  ;; The press is a press on that window whatever follows it: the focus moves
  ;; and the grow starts, in that order.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(b)))
           (seat (first (wm-seats wm))))
      (let ((sent (grab-sent wm seat #'drag-resize)))
        (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
        (is (eq :grow (drag-kind (seat-drag seat))))
        (is (eq (window-in wm 'f) (primary-focus wm))
            "a press over a float left the focus where it was")))))

(test a-press-of-drag-under-pointer-starts-a-swap-drag-on-the-window-under-the-pointer
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (sent (grab-sent wm seat #'drag-under-pointer))
           (drag (seat-drag seat)))
      (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
      (is (drag-p drag))
      (when (drag-p drag)
        (is (eq :swap (drag-kind drag)))
        (is (eq (window-in wm 'a) (drag-window drag)))))))

(test a-swap-drag-starts-on-a-lone-window-where-a-resize-has-no-edge-to-move
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () a)))
           (seat (first (wm-seats wm))))
      (is (null (calls-named :op-start-pointer (grab-sent wm seat))) "a resize started")
      (is (eq :swap (drag-kind (grabbed wm seat #'drag-under-pointer)))))))

(test a-drop-on-another-window-swaps-places-and-keeps-each-places-weight
  (is (equal '(share-h () (b 3) a) (dropped-form *over-b* :form '(share-h () (a 3) b)))))

(test a-drop-leaves-the-focus-and-ends-the-drag
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (focused (primary-focus wm)))
      (grabbed wm seat #'drag-under-pointer)
      (let ((sent (drop-sent wm seat *over-b*)))
        (is (eq focused (primary-focus wm)) "the drop moved the focus")
        (is (eq (window-in wm 'a) (primary-focus wm)))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))
        (is (null (swap-roles (run-command wm #'orrery.wm::wm-desired-chrome wm)))
            "an outline outlived the drag")))))

(test a-drop-on-the-grabbed-window-or-outside-the-cell-changes-nothing
  (loop for (name point) in '(("the grabbed window" (460 . 310))
                              ("outside the cell" (1500 . 300)))
        do (multiple-value-bind (after before) (dropped-form point)
             (is (equal before after) "a drop on ~A swapped" name))))

(test a-drop-in-a-gap-changes-nothing
  (with-drag-session
    (let* ((*style* (test-style :inner-gap 40))
           (wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (gap (gap-point (cell-plan (presented-cell wm)) (window-in wm 'a)))
           (before (cell-tree (presented-cell wm))))
      (is (null (hit-tile (cell-plan (presented-cell wm)) gap)) "the layout has no gap")
      (grabbed wm seat #'drag-under-pointer)
      (drop-sent wm seat gap)
      (is (eq before (cell-tree (presented-cell wm)))))))

(test a-drop-on-a-closed-window-changes-nothing-and-the-survivors-keep-their-weights
  ;; b is closed but still in the plan when the drop lands; the reap follows it
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () (a 3) b (c 2))))
           (seat (first (wm-seats wm))))
      (grabbed wm seat #'drag-under-pointer)
      (drop-sent wm seat '(580 . 300)
                 (lambda () (setf (window-closed-p (window-in wm 'b)) t)))
      (is (equal '(share-h () (a 3) (c 2)) (proxy-form wm))))))

(defmacro with-live-rule ((rule) &body body)
  "Run BODY with RULE bound to a fresh rule that lays out as share-h until BODY
redefines it."
  `(with-rules ((,rule))
     (with-rule-functions ((,rule (fdefinition 'share-h)))
       ,@body)))

(defun redefine-as-share-v (rule)
  "Redefine RULE's function as share-v's: the same tree, area, history and style,
other tiles."
  (setf (fdefinition rule) (fdefinition 'share-v)))

(test a-rule-redefined-mid-drag-ends-the-swap-drag-in-the-sequence-that-replans
  (with-drag-session
    (with-live-rule (live)
      (let* ((wm (grab-ready-wm :form (list live nil 'a 'b)))
             (seat (first (wm-seats wm))))
        (grabbed wm seat #'drag-under-pointer)
        (is (null (calls-named :op-end (manage-after-posting wm))) "the drag was not live")
        (redefine-as-share-v live)
        (let ((sent (manage-after-posting wm)))
          (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
          (is (eq :ending (seat-drag seat))))))))

(test a-rule-redefined-ahead-of-the-release-in-its-sequence-refuses-the-drop
  (with-drag-session
    (with-live-rule (live)
      (let* ((wm (grab-ready-wm :form (list live nil 'a 'b)))
             (seat (first (wm-seats wm)))
             (before (cell-tree (presented-cell wm))))
        (grabbed wm seat #'drag-under-pointer)
        (let ((sent (drop-sent wm seat *over-b* (lambda () (redefine-as-share-v live)))))
          (is (eq before (cell-tree (presented-cell wm))) "the drop swapped")
          (is (equal '((:op-end :seat)) (calls-named :op-end sent))))))))

(test a-drop-after-work-in-its-batch-broke-its-liveness-swaps-nothing
  ;; EX-3: the release needs the whole liveness check, not only the tiles. The
  ;; drag reaches b in one sequence; each row then queues its work ahead of a
  ;; release that brings no op_delta, so the release alone sees the break.
  (with-drag-session
    (dolist (row
             ;; name, a second context, the work queued ahead of the release in
             ;; the batch, and the tree the drop must leave, from the tree before
             (list
              (list "a locked WM" nil
                    (lambda (wm)
                      (session-event-work
                       wm #'rwm:river-window-manager-v1-session-locked))
                    #'identity)
              (list "a tree edited, moving no tile" nil
                    (lambda (wm)
                      (list (lambda ()
                              (edit-tree (presented-cell wm)
                                         (lambda (tree)
                                           (tree-set-param tree :root :marker 1))))))
                    (lambda (tree) (tree-set-param tree :root :marker 1)))
              (list "another context made current" t
                    (lambda (wm)
                      (list (lambda ()
                              (let ((*seat* (first (wm-seats wm))))
                                (next-context)))))
                    #'identity)))
      (destructuring-bind (name second-context breakers tree-after) row
        (let* ((wm (grab-ready-wm :second-context second-context))
               (seat (first (wm-seats wm)))
               (cell (presented-cell wm))
               (before (cell-tree cell)))
          (is (drag-p (grabbed wm seat #'drag-under-pointer)) "~A: no swap drag" name)
          (manage-after-posting
           wm (lambda ()
                (multiple-value-call #'drag-step seat
                  (total-motion-to (seat-drag seat) *over-b*))))
          (let ((sent (apply #'manage-after-posting wm
                             (append (funcall breakers wm)
                                     (list (lambda () (drag-finish seat)))))))
            (is (tree-equal-p (funcall tree-after before) (cell-tree cell))
                "~A: the drop swapped" name)
            (is (equal '((:op-end :seat)) (calls-named :op-end sent))
                "~A: the drop sent no op_end" name)))))))

(test a-secondary-seats-swap-drag-draws-its-outlines-with-the-primary-idle
  (with-drag-session
    (let* ((primary (make-seat :seat-a))
           (secondary (make-seat :seat-b))
           (wm (grab-ready-wm :seats (list primary secondary))))
      (grabbed wm secondary #'drag-under-pointer)
      (is (null (seat-drag primary)))
      (manage-after-posting
       wm (lambda ()
            (multiple-value-call #'drag-step secondary
              (total-motion-to (seat-drag secondary) *over-b*))))
      (is (equal '(:grabbed :grabbed :grabbed :grabbed :target :target :target :target)
                 (swap-roles (run-command wm #'orrery.wm::wm-desired-chrome wm)))))))

;;; Floats and the liveness of a swap drag (SL-016 PHASE-03). The float sits in
;;; the top left corner of GRAB-READY-WM's 1000 by 600 output, (0 0 100 60), so
;;; neither *GRAB-POINT* nor *OVER-B* lies over it: until floats are refused as
;;; targets a point over one would hit it like a tile.

(defparameter *corner-float* '((f (0 0 1/10 1/10) (:fullscreen :on)))
  "A float of grab-ready-wm's: f in the top left corner, marked fullscreen.")

(defmacro with-grabbed-swap ((wm seat) &body body)
  "Run BODY with WM a GRAB-READY-WM holding *CORNER-FLOAT*, SEAT its first seat
holding a swap drag of a that the next sequence leaves running."
  `(with-drag-session
     (let* ((,wm (grab-ready-wm :floating *corner-float*))
            (,seat (first (wm-seats ,wm))))
       (is (drag-p (grabbed ,wm ,seat #'drag-under-pointer)) "fixture: no swap drag")
       (is (null (calls-named :op-end (manage-after-posting ,wm)))
           "fixture: the drag was not live")
       ,@body)))

(defun clears-the-floats-mark (wm)
  "A mailbox message for WM's float f in which its client leaves fullscreen,
clearing the user's :fullscreen mark."
  (lambda () (orrery.wm::client-requests wm (window-in wm 'f) :fullscreen nil)))

(defun requests-another-zoom (wm)
  "A mailbox message for WM's float f in which its client asks to maximise, which
it has no mark to clear: it sets the request flag only."
  (lambda () (orrery.wm::client-requests wm (window-in wm 'f) :maximized t)))

(test a-floats-box-change-ends-the-swap-drag-in-the-sequence-that-replans
  (with-grabbed-swap (wm seat)
    (setf (floating-box (presented-cell wm) (window-in wm 'f)) (rect 0 0 1/5 1/5))
    (let ((sent (manage-after-posting wm)))
      (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
      (is (eq :ending (seat-drag seat))))))

(test a-floats-cleared-mark-ends-the-swap-drag-in-the-sequence-that-replans
  (with-grabbed-swap (wm seat)
    (let ((sent (manage-after-posting wm (clears-the-floats-mark wm))))
      (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
      (is (eq :ending (seat-drag seat))))))

(test a-floats-mark-cleared-ahead-of-the-release-in-its-sequence-refuses-the-drop
  (with-grabbed-swap (wm seat)
    (let* ((before (cell-tree (presented-cell wm)))
           (sent (drop-sent wm seat *over-b* (clears-the-floats-mark wm))))
      (is (eq before (cell-tree (presented-cell wm))) "the drop swapped")
      (is (equal '((:op-end :seat)) (calls-named :op-end sent))))))

(test a-flag-only-request-ahead-of-the-release-in-its-sequence-leaves-the-drop-live
  ;; it clears no mark, so the drop acts on the plan the user saw
  (with-grabbed-swap (wm seat)
    (let ((sent (drop-sent wm seat *over-b* (requests-another-zoom wm))))
      (is (equal '(share-h () b a) (proxy-form wm)) "the drop did not swap")
      (is (equal '((:op-end :seat)) (calls-named :op-end sent))))))

;;; Floats under the pointer (SL-016 PHASE-07, design § The pointer; IMP-109,
;;; IMP-111): the float blocks the tile beneath it, a :swap drag over one moves it,
;;; and a :resize over one grows it by its own sides. In GRAB-READY-WM the float f
;;; covers the middle of the cell, its tile (250 150 500 300), so *GRAB-POINT* and
;;; the divider between a and b are inside it.

(defparameter *left-of-the-float* '(100 . 300)
  "A point in a's tile that the float f of *MIDDLE-FLOAT* does not cover.")

(defparameter *right-of-the-float* '(720 . 300)
  "A point in the right third of the float f of *MIDDLE-FLOAT*: a grab here takes
its right side.")

(defparameter *over-b-beneath-the-float* '(600 . 300)
  "A point in b's tile that the float f of *MIDDLE-FLOAT* covers.")

(defun start-drag-sent (wm seat kind)
  "The requests one MANAGE of WM sends when SEAT's press of *GRAB-BUTTON* starts
a drag of KIND, :resize or :swap, by START-DRAG itself."
  (manage-after-posting wm (lambda ()
                             (let ((*press* *grab-button*))
                               (start-drag seat kind)))))

(test a-resize-press-over-a-float-starts-a-grow
  ;; A float has no container edge, so it is resized by its own sides: the grid
  ;; picks them at the grab, as it does for a tile.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) *right-of-the-float*)
      (let ((sent (grab-sent wm seat #'drag-resize))
            (drag (seat-drag seat)))
        (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
        (is (drag-p drag))
        (when (drag-p drag)
          (is (eq :grow (drag-kind drag)))
          (is (eq (window-in wm 'f) (drag-window drag)))
          (is (eq (presented-cell wm) (drag-cell drag)))
          (is (equal '(:right) (drag-edges drag))
              "the grab in the float's right third took its right side"))))))

(test a-press-of-the-pointer-drag-over-a-float-starts-a-move
  ;; IMP-109: the float is the move's site, not the tile beneath it.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (sent (grab-sent wm seat #'drag-under-pointer))
           (drag (seat-drag seat)))
      (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
      (is (drag-p drag))
      (when (drag-p drag)
        (is (eq :move (drag-kind drag)))
        (is (eq (window-in wm 'f) (drag-window drag)))
        (is (eq (presented-cell wm) (drag-cell drag)))))))

;;; Moving a float (IMP-109): the box is the float's position, so a step writes
;;; it and the plan the sequence arranges from it renders the float where the
;;; pointer took it. In GRAB-READY-WM *MIDDLE-FLOAT*'s tile is (250 150 500 300),
;;; and a grab at *GRAB-POINT* is inside it.

(defun float-placement (wm name)
  "The placement of float NAME in WM's stored plan."
  (let ((*wm* wm))
    (plan-placement (cell-plan (presented-cell wm)) (window-in wm name))))

(defun moved-sent (wm seat point)
  "The requests one MANAGE of WM sends when SEAT's running drag steps to POINT."
  (manage-after-posting
   wm (lambda ()
        (multiple-value-call #'drag-step seat
          (total-motion-to (seat-drag seat) point)))))

(defun a-move-drag (wm seat)
  "SEAT's move drag of GRAB-READY-WM's float f in WM, just started."
  (grabbed wm seat #'drag-under-pointer)
  (seat-drag seat))

(test a-move-step-moves-the-floats-tile-by-the-pointer-motion
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (is (equal '(250 150 500 300) (placement-form (float-placement wm 'f)))
          "fixture: f starts mid-cell")
      (a-move-drag wm seat)
      (moved-sent wm seat '(550 . 350))
      (is (equal '(350 200 500 300) (placement-form (float-placement wm 'f)))
          "the float did not follow the pointer by (100 50)"))))

(test a-move-drag-stays-live-through-its-own-steps-and-ends-on-release
  ;; The step rewrites the box, so the drag must not mistake its own write for
  ;; a foreign change to the plan.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (a-move-drag wm seat)
      (is (null (calls-named :op-end (moved-sent wm seat '(500 . 320))))
          "the first step ended the drag")
      (is (null (calls-named :op-end (manage-after-posting wm)))
          "a sequence with no message ended the drag")
      (is (null (calls-named :op-end (moved-sent wm seat '(600 . 380))))
          "a later step ended the drag")
      (let ((sent (drop-sent wm seat '(650 . 400))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test an-unfloat-ends-the-move-drag-in-the-sequence-that-replans
  ;; Its premise is membership in the floating input, not the start plan.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (a-move-drag wm seat)
      (let ((sent (manage-after-posting
                   wm (lambda ()
                        (unfloat-window (presented-cell wm) (window-in wm 'f) :last)))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test a-move-past-the-clamp-keeps-the-float-margin-visible-and-no-blind-zone
  ;; The clamp is the display rule (SL-016): a float may hang outside the area,
  ;; and the pointer may take it no further than STYLE's float margin inside.
  ;; The step reads the box back through the clamp, so the box is where the
  ;; float was shown, and a drag back needs no second pass over the margin.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (before (placement-form (float-placement wm 'f))))
      (a-move-drag wm seat)
      (moved-sent wm seat '(5450 . 3350))
      (let* ((plan (cell-plan (presented-cell wm)))
             (margin (style-float-margin (plan-style plan)))
             (rect (placement-rect (float-placement wm 'f))))
        (is (= (- (rect-width (plan-area plan)) margin) (rect-x rect))
            "the float is not held a margin inside the area's right edge")
        (is (= (- (rect-height (plan-area plan)) margin) (rect-y rect))
            "the float is not held a margin inside the area's bottom edge"))
      (moved-sent wm seat *grab-point*)
      (is (equal before (placement-form (float-placement wm 'f)))
          "a move back to the grab point did not restore the float"))))

;;; Growing a float (IMP-111): a resize over one moves the sides the grid picked,
;;; the opposite side staying where the grab found it, and the box the float is
;;; placed from is what a step rewrites.

(defun a-grow-drag (wm seat)
  "SEAT's grow drag of GRAB-READY-WM's float f in WM, just started at its right
third, the tile being (250 150 500 300)."
  (setf (seat-pointer-position seat) *right-of-the-float*)
  (grabbed wm seat #'drag-resize)
  (seat-drag seat))

(test a-grow-step-widens-the-floats-tile-by-the-pointer-motion
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (is (equal '(250 150 500 300) (placement-form (float-placement wm 'f)))
          "fixture: f starts mid-cell")
      (a-grow-drag wm seat)
      (moved-sent wm seat (cons (+ 100 (car *right-of-the-float*))
                                (cdr *right-of-the-float*)))
      (is (equal '(250 150 600 300) (placement-form (float-placement wm 'f)))
          "the float did not grow by 100 to the right, its left edge staying"))))

(test a-grow-step-stops-at-the-floor-whatever-size-the-client-reports
  ;; The size a client reports is where it is drawn, not the least it will take
  ;; (IMP-091): a pane popped to floating while nearly fullscreen goes on being
  ;; drawn that large, and the floor must not follow it, or the float can never be
  ;; made small again.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (window (window-in wm 'f)))
      (setf (window-width window) 1900
            (window-height window) 1000)
      (a-grow-drag wm seat)
      (moved-sent wm seat (cons 0 (cdr *right-of-the-float*)))
      (is (equal '(250 150 100 300) (placement-form (float-placement wm 'f)))
          "the side kept the least float window, not the size the client reports"))))

;;; The least extent the client will take (IMP-091): river sends it in
;;; dimensions_hint, before it manages the window and again whenever it changes,
;;; and a grow drag holds its side there.

(test a-dimensions-hint-records-the-least-the-client-will-take
  (let* ((window (proxied-window :node))
         (wm (register-windows (make-test-wm) window)))
    (is (equal '(0 0) (multiple-value-list (window-min-size window)))
        "fixture: the client has said nothing")
    (deliver-window-event wm 'rwm:river-window-v1-dimensions-hint window 300 200 0 0)
    (is (equal '(300 200) (multiple-value-list (window-min-size window))))
    (is (equal '(0 0) (multiple-value-list (window-size window)))
        "a hint is not a size: the client reports where it is drawn, separately")))

(test a-grow-step-stops-where-the-client-says-it-will-shrink-no-further
  ;; f's tile is (250 150 500 300), its right side grabbed at 720, so a floor of
  ;; 300 wide stops that side at 550 -- not at the 100 placeholder. A step out
  ;; again is the grab box's 500 plus the pointer's total motion, 130.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (window (window-in wm 'f)))
      ;; The hint written straight to the slots: a fixture window's proxy is a
      ;; keyword, so river's event cannot dispatch on it. The event itself is
      ;; A-DIMENSIONS-HINT-RECORDS-THE-LEAST-THE-CLIENT-WILL-TAKE's business.
      (setf (window-min-width window) 300)
      (a-grow-drag wm seat)
      (moved-sent wm seat (cons 0 (cdr *right-of-the-float*)))
      (is (equal '(250 150 300 300) (placement-form (float-placement wm 'f)))
          "the side stopped where the client says it stops, not at the placeholder")
      (moved-sent wm seat (cons 850 (cdr *right-of-the-float*)))
      (is (equal '(250 150 630 300) (placement-form (float-placement wm 'f)))
          "the float did not follow the pointer's total motion")
      (setf (window-min-width window) 900)
      (is (equal '(250 150 630 300) (window-form (fresh-plan wm) window))
          "a hint arriving after the box was stored rewrote the float"))))

(test a-grow-drag-stays-live-through-its-own-steps-and-ends-on-release
  ;; Its premise is membership in the floating input, not the tree the start plan
  ;; held: the step rewrites the box, and must not mistake that for a replan.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (a-grow-drag wm seat)
      (is (null (calls-named :op-end (moved-sent wm seat '(760 . 300))))
          "the first step ended the drag")
      (is (null (calls-named :op-end (manage-after-posting wm)))
          "a sequence with no message ended the drag")
      (is (null (calls-named :op-end (moved-sent wm seat '(600 . 300))))
          "a step shrinking it back ended the drag")
      (is (equal '(250 150 380 300) (placement-form (float-placement wm 'f))))
      (let ((sent (drop-sent wm seat '(600 . 300))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test an-unfloat-ends-the-grow-drag-in-the-sequence-that-replans
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (a-grow-drag wm seat)
      (let ((sent (manage-after-posting
                   wm (lambda ()
                        (unfloat-window (presented-cell wm) (window-in wm 'f) :last)))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test a-grow-past-the-margin-keeps-the-float-margin-visible
  ;; The sides stop where FLOAT-ROOM does, so a float grown past the edge is held
  ;; the margin inside it, as a moved one is.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (a-grow-drag wm seat)
      (moved-sent wm seat '(5450 . 300))
      (let* ((plan (cell-plan (presented-cell wm)))
             (margin (style-float-margin (plan-style plan)))
             (rect (placement-rect (float-placement wm 'f))))
        (is (equal 250 (rect-x rect)) "the left edge moved")
        (is (= (- (rect-width (plan-area plan)) margin) (+ (rect-x rect) (rect-width rect)))
            "the right edge is not held a margin inside the area's right edge")))))

(test a-swap-drag-started-on-a-tile-and-released-over-a-float-swaps-nothing
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (before (proxy-form wm)))
      (setf (seat-pointer-position seat) *left-of-the-float*)
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: the swap drag started")
      (let ((sent (drop-sent wm seat *over-b-beneath-the-float*)))
        (is (equal before (proxy-form wm)) "the drop swapped")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))))
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) *left-of-the-float*)
      (grabbed wm seat #'drag-under-pointer)
      (drop-sent wm seat *over-b*)
      (is (equal '(share-h () b a) (proxy-form wm))
          "fixture: beyond the float the same drop swaps"))))
