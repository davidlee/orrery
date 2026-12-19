;;;; The drag session over MANAGE. See design § The drag session.

(in-package #:orrery/tests)

(def-suite* drag-session :in :unit)

(defun tile-width (wm name)
  "The width of window NAME's tile in the fresh plan of WM's cell."
  (let ((*wm* wm))
    (rect-width (placement-rect (plan-placement (fresh-plan wm) (window-in wm name))))))

(defun a-width (wm)
  "The width of window a's tile in the fresh plan of WM's cell."
  (tile-width wm 'a))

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

(test a-resize-drag-starts-on-a-strip-column-and-self-resizes-it
  (with-drag-session
    (let* ((wm (grab-ready-wm
                :form '(run-h (:width 1/4) (a 1 1/2) (b 1 1/4) (c 1 1/4))))
           (seat (first (wm-seats wm))))
      (is (equal '((:op-start-pointer :seat))
                 (calls-named :op-start-pointer (grab-sent wm seat))))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "no drag started")
        (when (drag-p drag)
          (is (eq :resize (drag-kind drag)))
          (is (eq (window-in wm 'a) (drag-window drag)))))
      (manage-after-posting wm (lambda () (drag-step seat 100 0)))
      (is (= 600 (a-width wm)) "the column's edge did not follow the pointer")
      (is (= 250 (tile-width wm 'b)) "the next column moved"))))

(test a-strip-resize-outlives-the-camera-scroll-it-causes
  ;; ISS-045: b's right edge leaves the screen, and the camera follows b.
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(run-h () (a 1 1/2) (b 1 1/2)) :focus '(b)))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) '(950 . 300))
      (let ((grab-camera (plan-camera (drag-plan (grabbed wm seat #'drag-resize)))))
        (flet ((step-to (dx)
                 (manage-after-posting wm (lambda () (drag-step seat dx 0)))))
          (is (null (calls-named :op-end (step-to 100))) "the scroll ended the drag")
          (is (not (equalp grab-camera (plan-camera (cell-plan (presented-cell wm)))))
              "fixture: the step did not scroll the camera")
          (is (= 600 (tile-width wm 'b)))
          (step-to 150)
          (is (= 650 (tile-width wm 'b)) "the step after the scroll did nothing"))))))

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
        (is (null (swap-roles (desired-chrome-of wm)))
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
      (drop-sent wm seat '(580 . 300) (closing-item (window-in wm 'b)))
      (is (equal '(share-h () (a 3) (c 2)) (proxy-form wm))))))

;;; A window that closed leaves the stored plans when it is reaped, after the mailbox
;;; that holds the presses and the drops of its sequence. They go through it.

(test a-press-on-a-closed-tile-focuses-nothing
  (with-drag-session
    (dolist (command (list #'drag-resize #'drag-under-pointer))
      (let* ((wm (grab-ready-wm :focus '(b)))
             (seat (first (wm-seats wm)))
             (focused nil)
             (sent (manage-after-posting
                    wm (closing-item (window-in wm 'a))
                    (press-work seat *grab-button* command)
                    ;; before the reap takes a's focus away again
                    (lambda () (setf focused (primary-focus wm))))))
        (is (eq (window-in wm 'b) focused) "~S focused a" command)
        (is (null (calls-named :op-start-pointer sent)) "~S started a drag" command)
        (is (null (seat-drag seat)) "~S started a drag" command)))))

(test a-press-on-a-closed-float-focuses-the-tile-beneath
  ;; a float of the tiles' own cell, and a pin
  (with-drag-session
    (loop for (wm float) in (let ((own (grab-ready-wm :floating *middle-float* :focus '(b)))
                                  (pinned (pinned-grab-wm :focus '(b))))
                              (list (list own (window-in own 'f))
                                    (list pinned (pinned-window-in pinned 'p))))
          do (is (eq (window-in wm 'b) (primary-focus wm)) "fixture: b has not the focus")
             (manage-after-posting wm (closing-item float)
                                   (press-work (first (wm-seats wm)) *grab-button*))
             (is (eq (window-in wm 'a) (primary-focus wm))
                 "~A took the press" (window-proxy float)))))

(test a-tile-drag-pressed-through-a-closed-float-ends-in-that-sequence
  ;; as a tile drag does whenever a float leaves the layout
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(b)))
           (seat (first (wm-seats wm)))
           (dragged nil)
           (sent (manage-after-posting
                  wm (closing-item (window-in wm 'f))
                  (press-work seat *grab-button* #'drag-under-pointer)
                  (lambda () (setf dragged (drag-window (seat-drag seat)))))))
      (is (eq (window-in wm 'a) dragged) "the press did not drag a")
      (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
      (is (eq :ending (seat-drag seat))))))

(test a-drop-on-a-closed-float-lands-on-the-tile-beneath
  ;; a, pressed left of the float, is dropped where the float covers b: a pin, and
  ;; a float of the drag's own cell, which ends the drag, but after the drop
  (with-drag-session
    (flet ((form-after (wm window closed-p)
             (let ((seat (first (wm-seats wm))))
               (setf (seat-pointer-position seat) '(100 . 300))
               (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no drag")
               (apply #'drop-sent wm seat *over-b-beneath-the-float*
                      (when closed-p (list (closing-item window))))
               (proxy-form wm))))
      (loop for (closed-p form) in '((nil (share-h () a b)) (t (share-h () b a)))
            do (let ((pinned (pinned-grab-wm))
                     (own (grab-ready-wm :floating *middle-float*)))
                 (is (equal form (form-after pinned (pinned-window-in pinned 'p) closed-p))
                     "a pin, closed: ~A" closed-p)
                 (is (equal form (form-after own (window-in own 'f) closed-p))
                     "a float, closed: ~A" closed-p))))))

(test a-drop-where-a-closed-tile-overlaps-a-live-one
  ;; a 12 px ring over each edge: at x 655, on the line between b and c, both are
  ;; hit, and b, the earlier, wins while it is open
  (with-drag-session
    (let ((*style* (test-style :rings '((12 #xffffffff #xaaaaaaaa nil)))))
      (loop for (closed-p form) in '((nil (share-h () b a c)) (t (share-h () c a)))
            do (let* ((wm (grab-ready-wm :form '(share-h () a b c)))
                      (seat (first (wm-seats wm))))
                 (setf (seat-pointer-position seat) '(180 . 300))
                 (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no drag")
                 (apply #'drop-sent wm seat '(655 . 300)
                        (when closed-p (list (closing-item (window-in wm 'b)))))
                 (is (equal form (proxy-form wm)) "with b closed: ~A" closed-p))))))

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
                 (swap-roles (desired-chrome-of wm)))))))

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

;;; What a focus or a zoom among the floats does to a running drag of a tile
;;; (SL-035, design § A drag ends with its tier).

(test focusing-an-ordinary-float-leaves-a-tile-drag-running
  ;; The same drags with the other tile focused end.
  (flet ((a-wm () (grab-ready-wm :floating '((f (0 0 1/10 1/10))))))
    (with-drag-session
      (dolist (command '(drag-resize drag-under-pointer))
        (let ((wm (a-wm)))
          (is (eq :ended (drag-after wm command (focuses wm 'b)))
              "~S outlived the focus of another tile" command)))
      (let* ((wm (a-wm))
             (before (a-width wm)))
        (is (eq :running (drag-after wm 'drag-resize (focuses wm 'f))))
        (is (eq (window-in wm 'f) (primary-focus wm)) "fixture: f has no focus")
        (moved-sent wm (first (wm-seats wm)) '(550 . 300))
        (is (< before (a-width wm)) "the resize took no further step"))
      (let ((wm (a-wm)))
        (is (eq :running (drag-after wm 'drag-under-pointer (focuses wm 'f))))
        (drop-sent wm (first (wm-seats wm)) *over-b*)
        (is (equal '(share-h () b a) (proxy-form wm)) "the swap did not drop")))))

(defun target-outlined (wm)
  "The proxy of the tile WM's desired chrome outlines as a swap's target, found by
where the outline sits, or NIL."
  (let* ((tiles (layer-plan (cell-plan (presented-cell wm)) :tiled))
         (top (find '(:swap :target :top) (desired-chrome-of wm)
                    :key #'chrome-item-key :test #'equal))
         (tile (and top
                    (find-if (lambda (entry)
                               (let ((rect (placement-rect (cdr entry))))
                                 (equal (list :screen (rect-x rect) (rect-y rect))
                                        (chrome-item-origin top))))
                             (plan-windows tiles)))))
    (and tile (window-proxy (car tile)))))

(test a-swap-targets-the-tile-last-drawn-in-front-where-two-rings-overlap
  ;; The rings of b and c overlap at the point. The tile with the primary seat's focus
  ;; is in front; with neither focused the hit goes to b, the earlier.
  (with-drag-session
    (let ((*style* (test-style :rings '((12 #xffffffff #xaaaaaaaa nil))))
          (point '(655 . 300)))
      ;; What the first seat does after the second seat's grab of a, when, the tile
      ;; then outlined, and the form the drop leaves.
      (loop for (focus act when outlined form)
              in '(((c f) :hide  :before-a-render      c (share-h () c b a))
                   ((c f) c      :before-a-render      c (share-h () c b a))
                   ((f c) f      :before-a-render      b (share-h () b a c))
                   ((c f) c      :in-the-release-batch b (share-h () b a c))
                   ((f c) f      :in-the-release-batch c (share-h () c b a)))
            for wm = (grab-ready-wm :seats (list (make-seat :one) (make-seat :two))
                                    :form '(share-h () a b c)
                                    :floating '((f (0 0 1/10 1/10))) :focus focus)
            for seat = (second (wm-seats wm))
            for work = (if (eq act :hide)
                           (lambda () (setf (tier-shown-p :floats wm) nil))
                           (focuses wm act))
            do (setf (seat-pointer-position seat) '(180 . 300))
               (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no swap drag")
               (when (eq when :before-a-render)
                 (manage-after-posting wm work))
               (moved-sent wm seat point)
               (rendered wm)
               (is (eq outlined (target-outlined wm))
                   "~S, ~S ~S: the outline" focus act when)
               (apply #'drop-sent wm seat point
                      (and (eq when :in-the-release-batch) (list work)))
               (is (equal form (proxy-form wm)) "~S, ~S ~S: the drop" focus act when)))))

(test a-zoomed-float-drawn-over-the-tiles-ends-a-tile-drag
  ;; A float's mark shows no zoom until the float has the cell's focus.
  (with-drag-session
    (dolist (zoom '(:fullscreen :maximized))
      (dolist (command '(drag-resize drag-under-pointer))
        (loop for (name answer) in '((a :running) (f :ended))
              for wm = (grab-ready-wm :floating `((f (0 0 1/10 1/10) (,zoom :on))))
              do (is (eq answer (drag-after wm command (focuses wm name)))
                     "~S, with ~A focused and f marked ~S" command name zoom))))))

(test a-drop-in-the-batch-of-a-floats-zoom-acts-on-the-tiles-the-user-saw
  ;; In a batch of its own, the focus that shows the zoom ends the swap: the test above.
  (with-drag-session
    (dolist (zoom '(:fullscreen :maximized))
      (let* ((wm (grab-ready-wm :floating `((f (0 0 1/10 1/10) (,zoom :on)))))
             (seat (first (wm-seats wm))))
        (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no swap drag")
        (let ((sent (drop-sent wm seat *over-b* (focuses wm 'f))))
          (is-true (zoomed-float-drawn-p (wm-tiers wm)) "fixture: no float is zoomed")
          (is (equal '(share-h () b a) (proxy-form wm)) "~A: the swap did not drop" zoom)
          (is (equal '((:op-end :seat)) (calls-named :op-end sent)) "~A: op_end" zoom))))))

(test a-zoomed-float-drawn-without-the-focus-ends-a-tile-drag
  (with-drag-session
    (dolist (command '(drag-resize drag-under-pointer))
      (loop for (mark answer) in '((nil :running) (:on :ended))
            for wm = (pinned-grab-wm :pinned '((p (0 0 1/10 1/10))) :pinned-focus '(p))
            for pin = (pinned-window-in wm 'p)
            do (is (eq answer
                       (drag-after wm command
                                   (lambda ()
                                     (mark-in-cell (pinned-cell wm) pin :maximized mark))))
                   "~S, with the pin's mark ~S" command mark)
               (is (eq (window-in wm 'a) (keyboard-focus (first (wm-seats wm)) wm))
                   "fixture: the keyboard left a")))))

(test a-fullscreen-pin-over-a-fullscreen-tile-ends-a-resize
  ;; The tile's own zoom leaves the resize running; river draws the pin over both.
  (with-drag-session
    (loop for (mark answer) in '((nil :running) (:on :ended))
          for wm = (pinned-grab-wm :pinned '((p (0 0 1/10 1/10))) :pinned-focus '(p))
          for a = (window-in wm 'a)
          for pin = (pinned-window-in wm 'p)
          do (is (eq answer
                     (drag-after wm 'drag-resize
                                 (lambda ()
                                   (orrery.wm::client-requests wm a :fullscreen t)
                                   (mark-in-cell (pinned-cell wm) pin :fullscreen mark))))
                 "with the pin's mark ~S" mark)
             (is (eq :fullscreen (plan-zoom-of (cell-plan (presented-cell wm)) a))
                 "fixture: the tile shows no zoom"))))

(test a-zoomed-float-leaves-a-floats-drag-running
  (with-drag-session
    (loop for (command kind) in '((drag-under-pointer :move) (drag-resize :grow))
          for wm = (pinned-grab-wm :floating '((f (1/4 1/4 1/2 1/2) (:maximized :on)))
                                   :focus '(a f))
          for seat = (first (wm-seats wm))
          do (is (eq :running (drag-after wm command (constantly nil))))
             (is (eq kind (drag-kind (seat-drag seat))))
             (is-true (zoomed-float-drawn-p (wm-tiers wm)) "fixture: no float is zoomed"))))

(test a-tiles-own-zoom-ends-a-swap-and-leaves-a-resize
  (with-drag-session
    (loop for (command answer) in '((drag-resize :running) (drag-under-pointer :ended))
          for wm = (grab-ready-wm)
          for a = (window-in wm 'a)
          do (is (eq answer
                     (drag-after wm command
                                 (lambda ()
                                   (orrery.wm::client-requests wm a :fullscreen t))))
                 "~S under its own tile's zoom" command)
             (is (eq :fullscreen (plan-zoom-of (cell-plan (presented-cell wm)) a))
                 "fixture: the tile shows no zoom"))))

(test a-floats-drag-ends-when-a-tier-above-takes-the-float
  (with-drag-session
    (loop for (name answer) in '((f :ended) (a :running))
          for wm = (grab-ready-wm :floating *middle-float*)
          for pad = (ensure-pad "pad" wm)
          do (add-floats (context-cell pad) (floats-in-box (window-in wm name)))
             (is (eq answer
                     (drag-after wm 'drag-under-pointer
                                 (lambda () (summon-pad pad (first (wm-seats wm)) wm))))
                 "a shown pad holds ~A" name))))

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

;;; A press on a float's title moves the float (IMP-158). River names the bar's
;;; surface and the seat's pointer says where the press was. *MIDDLE-FLOAT*'s
;;; title, 20 high, is (250 130 500 20).

(defparameter *on-the-floats-title* '(400 . 140)
  "A point in the title of *MIDDLE-FLOAT* in GRAB-READY-WM.")

(defmacro with-titled-drag-session (&body body)
  "WITH-DRAG-SESSION, every window titled, and presses on bars timed for a
double-click interval of 220 ms."
  `(with-drag-session
     (let ((*style* (test-style :title-bars t :bar-height 20))
           (*double-click-interval* 220))
       ,@body)))

(test a-press-on-a-floats-title-focuses-the-float-and-moves-it
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (sent (title-press-sent wm 'f *on-the-floats-title*)))
      (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
      (is (eq (window-in wm 'f) (let ((*wm* wm)) (primary-focus wm))))
      (is (drag-p (seat-drag seat)))
      (when (drag-p (seat-drag seat))
        (moved-sent wm seat '(500 . 190))
        (is (equal '(350 200 500 300) (placement-form (float-placement wm 'f)))
            "the float did not follow the pointer by (100 50)")))))

(test a-title-press-that-can-start-no-move-only-focuses
  (loop for (case name point floating)
          in '(("a tile's title" b (700 . 10) ((f (1/4 1/4 1/2 1/2))))
               ("a touch, the mouse over another window" f (100 . 300)
                ((f (1/4 1/4 1/2 1/2))))
               ("a maximised float" f (400 . 10)
                ((f (1/4 1/4 1/2 1/2) (:maximized :on)))))
        do (with-titled-drag-session
             (let* ((wm (grab-ready-wm :floating floating))
                    (sent (title-press-sent wm name point)))
               (is (null (calls-named :op-start-pointer sent)) "~A started a drag" case)
               (is (null (seat-drag (first (wm-seats wm)))) "~A holds a drag" case)
               (is (eq (window-in wm name) (let ((*wm* wm)) (primary-focus wm)))
                   "~A did not take the focus" case)))))

(test a-move-by-nothing-leaves-the-box-as-it-was-stored
  ;; a click on a title is a move of no distance; the box is neither rounded to
  ;; pixels nor clamped by it
  (let ((style (test-style))
        (area (rect 0 0 1000 600)))
    (dolist (box (list (rect 1/3 1/3 1/7 1/7) (rect 2 1/4 1/2 1/2)))
      (is (equalp box (moved-box box area style 0 0))))))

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
  ;; Its premise is membership in the floating list, not the start plan.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (a-move-drag wm seat)
      (let ((sent (manage-after-posting
                   wm (lambda ()
                        (unfloat-item (presented-cell wm) (window-in wm 'f) :last)))))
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

(test a-grow-step-on-an-inner-edge-moves-it-and-leaves-the-box
  ;; f and g side by side in one float over (250 150 500 300); *GRAB-POINT* is in
  ;; f's right third, so the grab takes the edge between them.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating '(((share-h () f g) (1/4 1/4 1/2 1/2)))
                              :focus '(f)))
           (seat (first (wm-seats wm))))
      (is (eq :grow (drag-kind (grabbed wm seat))))
      (moved-sent wm seat (cons (+ 50 (car *grab-point*)) (cdr *grab-point*)))
      (is (equal '(250 150 300 300) (placement-form (float-placement wm 'f)))
          "f did not grow by 50 to the right")
      (is (equal '(550 150 200 300) (placement-form (float-placement wm 'g)))
          "g did not give f the 50, the box's right side staying")
      (is (drag-p (seat-drag seat)) "the step ended the drag it wrote"))))

(test a-grow-from-a-corner-moves-an-inner-edge-and-a-side-of-the-box
  ;; A grab in f's top-right cell takes the edge between f and g, and the box's
  ;; top; each step moves both from where the grab found them.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating '(((share-h () f g) (1/4 1/4 1/2 1/2)))
                              :focus '(f)))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) '(450 . 180))
      (is (eq :grow (drag-kind (grabbed wm seat))))
      (loop for (dx dy f g) in '((50 -30 (250 120 300 330) (550 120 200 330))
                                 (-50 30 (250 180 200 270) (450 180 300 270)))
            do (moved-sent wm seat (cons (+ 450 dx) (+ 180 dy)))
               (is (equal f (placement-form (float-placement wm 'f))) "f at ~D, ~D" dx dy)
               (is (equal g (placement-form (float-placement wm 'g))) "g at ~D, ~D" dx dy)
               (is (drag-p (seat-drag seat)) "the step at ~D, ~D ended the drag" dx dy)))))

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
  ;; Its premise is membership in the floating list, not the tree the start plan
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
                        (unfloat-item (presented-cell wm) (window-in wm 'f) :last)))))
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

;;; The pointer across tiers (SL-029 PHASE-06, design § The consumers). DRAG-START-SITE
;;; walks the composed tiers of WM's display top down — the base cell's, then the
;;; pinned context's — and takes the cell and plan of the tier it hits, so a press
;;; on a pin moves the pin and a press beside it reaches the tile beneath. The
;;; displays are PINNED-GRAB-WM's: MAKE-PINNED-WM's base and pinned cells, stored
;;; by one MANAGE and drawn by one RENDER.

(test a-press-on-a-pin-gives-it-the-keyboard-and-a-press-on-a-base-tile-takes-it-back
  ;; EX-6, EN-2: the keyboard is the PINNED CONTEXT's to give, and a pin keeps the
  ;; history of its own cell when the keyboard leaves it.
  (with-drag-session
    (let* ((wm (pinned-grab-wm :pinned-focus '(p)))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm))
           (pinned (pinned-cell wm))
           (pin (pinned-window-in wm 'p)))
      (is (equal (list (window-in wm 'a) base)
                 (multiple-value-list (keyboard-focus seat wm)))
          "fixture: the base's a holds the keyboard")
      (press-and-release-sent wm seat *grab-point*)
      (is (equal (list pin pinned)
                 (multiple-value-list (keyboard-focus seat wm)))
          "a press on the pin left the keyboard in the base")
      (press-and-release-sent wm seat '(100 . 300))
      (is (equal (list (window-in wm 'a) base)
                 (multiple-value-list (keyboard-focus seat wm)))
          "a press on the base tile did not take the keyboard back")
      (is (equal '(p) (run-command wm #'seat-history-names seat pinned))
          "the pin's history in its own cell was lost"))))

(test a-press-on-a-pin-focuses-it-when-the-base-cells-evaluation-fails
  ;; EX-6: a cell whose evaluation fails draws nothing for that pass, and the
  ;; keyboard stays where it is; a press on a pin above it still focuses the pin.
  (with-drag-session
    (with-rules ((boom))
      (let* ((wm (pinned-grab-wm :pinned-focus '(p)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm))
             (pin (pinned-window-in wm 'p)))
        (edit-tree (presented-cell wm)
                   (lambda (tree) (tree-set-rule tree :root boom)))
        (with-rule-functions
            ((boom (lambda (&rest arguments)
                     (declare (ignore arguments))
                     (error "orrery-test-base-cell-boom"))))
          (is-true (calls-named :warning (manage-after-posting wm))
                   "fixture: the base cell's evaluation did not fail")
          (press-and-release-sent wm seat *grab-point*)
          (is (equal (list pin pinned)
                     (multiple-value-list (keyboard-focus seat wm)))
              "a press on the pin focused nothing while the base failed"))))))

(test a-drag-begun-on-a-pin-moves-it-and-one-begun-beside-it-reaches-the-base-tile
  ;; EX-1, EX-6: the site is the tier hit, top down, with that tier's cell and plan.
  (with-drag-session
    (let* ((wm (pinned-grab-wm))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm))
           (pinned (pinned-cell wm))
           (pin (pinned-window-in wm 'p)))
      (is (equal '(250 150 500 300) (window-form (cell-plan pinned) pin))
          "fixture: the pin is drawn mid-cell, over the divider of a and b")
      (let ((drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "a press on the pin started nothing")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "the pin's press is not a move")
          (is (eq pin (drag-window drag)))
          (is (eq pinned (drag-cell drag))
              "the drag's cell is not the pinned cell's")))
      (let ((sent (moved-sent wm seat '(550 . 350))))
        (is (equal '(350 200 500 300) (window-form (cell-plan pinned) pin))
            "the pin did not follow the pointer")
        (is (null (calls-named :op-end sent)) "the move ended on its first step"))
      (manage-after-posting wm (lambda () (drag-finish seat)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (let ((drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "a press beside the pin started nothing")
        (when (drag-p drag)
          (is (eq base (drag-cell drag)) "the drag's cell is not the base's")
          (is (eq (window-in wm 'a) (drag-window drag))
              "the drag is not on the base tile beneath")
          (is (eq :swap (drag-kind drag))))))))

(test a-drag-starts-ordinarily-when-the-pinned-cell-is-empty
  ;; RV-131 F-9/F-19: an empty pinned cell is replanned by ARRANGE, so its stored
  ;; plan is current and holds nothing: an ordinary base drag still starts.
  (with-drag-session
    (let* ((wm (grab-ready-wm))          ; MAKE-TEST-WM: nothing pinned
           (seat (first (wm-seats wm))))
      (is (null (cell-windows (pinned-cell wm))) "fixture: something is pinned")
      (is-true (plan-current-p (cell-plan (pinned-cell wm))
                               (cell-tree (pinned-cell wm))
                               (cell-floating (pinned-cell wm))
                               (wm-area wm) '() *style*
                               (cell-camera (pinned-cell wm)) '())
               "fixture: the empty pinned cell's stored plan is not current")
      (let ((drag (grabbed wm seat)))
        (is (drag-p drag) "an ordinary base drag did not start")
        (when (drag-p drag)
          (is (eq (presented-cell wm) (drag-cell drag)))
          (is (eq :resize (drag-kind drag)))
          (is (eq (window-in wm 'a) (drag-window drag))))))))

(test a-drag-starts-only-when-every-tier-it-looks-through-is-as-render-drew-it
  ;; EX-1 (VT-2): drag-start-site answers NIL unless WM-RENDERED-LAYERS equals
  ;; SHOWN-LAYERS, and unless the stored plan of every tier it looks through, from
  ;; the top down to the one it hits, is current. A pinned-context tier is looked
  ;; through even when the press falls past it to the base.
  (flet ((stale-pin (wm pin)
           ;; The pin's box in the pinned cell moves with no ARRANGE after it.
           (setf (floating-box (pinned-cell wm) pin) (rect 0 0 1/5 1/5))
           wm))
    (with-drag-session
      ;; A layer RENDER did not draw, though it drew every shown cell.
      (let* ((wm (pinned-grab-wm))
             (seat (first (wm-seats wm))))
        (setf (wm-rendered-layers wm) (remove (cons (presented-cell wm) :floating)
                                              (shown-layers wm) :test #'equal))
        (is (null (calls-named :op-start-pointer (grab-sent wm seat)))
            "a press started on a display render did not draw")
        (is (null (seat-drag seat))))
      ;; The pinned plan is stale, with the press over the pin.
      (let* ((wm (pinned-grab-wm))
             (seat (first (wm-seats wm))))
        (stale-pin wm (pinned-window-in wm 'p))
        (is (null (calls-named :op-start-pointer (grab-sent wm seat)))
            "a press over a stale pin started a drag")
        (is (null (seat-drag seat))))
      ;; The pinned plan is stale, with the press falling through to the base.
      (let* ((wm (pinned-grab-wm))
             (seat (first (wm-seats wm))))
        (stale-pin wm (pinned-window-in wm 'p))
        (setf (seat-pointer-position seat) '(100 . 300))
        (is (null (calls-named :op-start-pointer (grab-sent wm seat)))
            "a press started while a tier it looked through was stale")
        (is (null (seat-drag seat)))
        (is (drag-p (grabbed wm seat)) "the next sequence does not start")))))

;;; A swap drag over a display (SL-029 PHASE-06): a covered tile's place is no
;;; target, whether a pin or a float covers it, and the outline and the drop read
;;; the one answer. In PINNED-GRAB-WM's 1000 by 600 base, three tiles are 333
;;; wide and the pin is drawn at (250 150 500 300).

(test a-swap-between-base-tiles-survives-an-arrange-that-draws-a-tile-a-pin-holds
  ;; EX-4, RV-134 F-5: a swap drag of two ordinary tiles is live while a third,
  ;; covered tile changes what its plan's tiles are, and it lands.
  (with-drag-session
    (let* ((wm (pinned-grab-wm :form '(share-h () a b c)
                               :pinned (floats-in-box 'c)))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm)))
      (is (eq (pinned-cell wm) (showing-cell (pinned-window-in wm 'c) wm))
          "fixture: c is drawn in the pinned cell")
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no swap drag")
      (is (null (calls-named :op-end (manage-after-posting wm)))
          "ARRANGE over the covered tile ended the drag")
      (is (drag-p (seat-drag seat)) "the drag is no longer running")
      (let ((sent (drop-sent wm seat '(450 . 50))))  ; over b, above the pin
        (is (equal '(share-h () b a c) (proxy-form wm))
            "the drop did not swap the two ordinary tiles")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat))))
      (is (eq base (presented-cell wm))))))

(test a-swap-over-a-pin-a-float-or-a-covered-tiles-place-outlines-no-target
  ;; EX-3, EX-6, T10: the outline and the drop share DRAG-TARGET, and neither
  ;; names a window the user cannot see.
  (with-drag-session
    (dolist (row (list (list :note "a pin"
                             :form '(share-h () a b)
                             :pinned (floats-in-box 'p)
                             :start '(100 . 300) :drop '(600 . 300))
                       (list :note "a base float"
                             :form '(share-h () a b)
                             :pinned nil
                             :floating (floats-in-box 'f)
                             :start '(100 . 300) :drop '(600 . 300))
                       (list :note "a covered tile's place"
                             :form '(share-h () a b c)
                             :pinned (floats-in-box 'c)
                             :start '(100 . 300) :drop '(900 . 300))))
      (destructuring-bind (&key note form pinned floating start drop) row
        (let* ((wm (pinned-grab-wm :form form :pinned pinned :floating floating))
               (seat (first (wm-seats wm)))
               (before (proxy-form wm)))
          (setf (seat-pointer-position seat) start)
          (is (drag-p (grabbed wm seat #'drag-under-pointer)) "~A: no swap drag" note)
          (manage-after-posting
           wm (lambda ()
                (multiple-value-call #'drag-step seat
                  (total-motion-to (seat-drag seat) drop))))
          (is (drag-p (seat-drag seat)) "~A: the drag ended on its step" note)
          (is (not (member :target (swap-outline-roles wm)))
              "~A: the outline named a target" note)
          (is (= 4 (count :grabbed (swap-outline-roles wm)))
              "~A: the grabbed window lost its outline" note)
          (let ((sent (manage-after-posting wm (lambda () (drag-finish seat)))))
            (is (equal before (proxy-form wm)) "~A: the drop swapped" note)
            (is (equal '((:op-end :seat)) (calls-named :op-end sent))
                "~A: the drop sent no op_end" note)
            (is (null (swap-outline-roles wm))
                "~A: an outline outlived the drag" note)))))))

(test a-swap-drag-released-after-a-summon-pad-in-the-same-drain-is-abandoned
  ;; VT-4, EX-6: DRAG-FINISH drops only when the cell stack is the one the last
  ;; render drew, so a summon that lands first in the same drain abandons the
  ;; drop, and the drag ends all the same, whatever pad that render knew.
  (with-drag-session
    (dolist (rendered '(:no-pad :the-pad-hidden :another-pad))
      (let* ((wm (pinned-grab-wm))
             (seat (first (wm-seats wm)))
             (pad (ensure-pad "pad" wm))
             (before (proxy-form wm)))
        (ecase rendered
          (:no-pad)
          (:the-pad-hidden (summon-pad pad seat wm)
                           (setf (pad-shown-p wm) nil))
          (:another-pad (summon-pad (ensure-pad "other" wm) seat wm)))
        (let ((*wm* wm)) (manage-sent wm) (rendered wm))
        (setf (seat-pointer-position seat) '(100 . 300))  ; over a
        (is (drag-p (grabbed wm seat #'drag-under-pointer))
            "~A: fixture: no swap drag" rendered)
        (moved-sent wm seat *over-b*)
        (is (drag-p (seat-drag seat)) "~A: fixture: the drag ended on its step" rendered)
        (is (member :target (swap-outline-roles wm))
            "~A: fixture: the drag names no target to swap with" rendered)
        (let ((sent (manage-after-posting wm
                                          (lambda () (summon-pad pad seat wm))
                                          (lambda () (drag-finish seat)))))
          (is (equal before (proxy-form wm))
              "~A: the drop swapped after a summon-pad" rendered)
          (is (equal '((:op-end :seat)) (calls-named :op-end sent))
              "~A: the abandoned drop sent no op_end" rendered)
          (is (eq :ending (seat-drag seat))
              "~A: the abandoned drop left the drag running" rendered))))))

(test no-drag-starts-while-a-shown-cell-shows-a-fullscreen-window
  ;; EX-2: no drag starts while any shown cell shows a fullscreen window, the
  ;; base's press included. A-DRAWN-FLOAT-OVER-A-MAXIMISED-TILE-CANNOT-BE-DRAGGED
  ;; guards the zoomed cell's own refusal.
  (with-drag-session
    (let* ((wm (pinned-grab-wm :pinned-focus '(p)))
           (seat (first (wm-seats wm)))
           (pin (pinned-window-in wm 'p)))
      (mark-in-cell (pinned-cell wm) pin :fullscreen :on)
      (manage-after-posting wm)
      (is-true (plan-fullscreen-p (cell-plan (pinned-cell wm)))
               "fixture: the pinned plan shows no fullscreen window")
      (setf (seat-pointer-position seat) '(100 . 300))
      (dolist (command (list #'drag-resize #'drag-under-pointer))
        (is (null (calls-named :op-start-pointer (grab-sent wm seat command)))
            "~S started while a shown cell showed a fullscreen window" command)
        (is (null (seat-drag seat)))))))

(test a-drag-begun-on-a-pin-above-a-maximised-base-window-moves-the-pin
  ;; EX-2: the zoom is the hit cell's, so a base showing a zoom starts nothing,
  ;; while the pin drawn above it is a site and moves.
  (with-drag-session
    (let* ((wm (pinned-grab-wm))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm))
           (pinned (pinned-cell wm))
           (pin (pinned-window-in wm 'p)))
      (mark-in-cell base (window-in wm 'a) :maximized :on)
      (manage-after-posting wm)
      (is-true (plan-zooms (cell-plan base)) "fixture: the base shows no zoom")
      (setf (seat-pointer-position seat) '(50 . 300))
      (is (null (calls-named :op-start-pointer (grab-sent wm seat #'drag-under-pointer)))
          "a drag started in a cell showing a zoom")
      (is (null (seat-drag seat)))
      (setf (seat-pointer-position seat) *grab-point*)  ; over the pin
      (let ((before (window-form (cell-plan pinned) pin))
            (drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "a press on the pin above a maximised window started nothing")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)))
          (is (eq pinned (drag-cell drag))))
        (let ((sent (moved-sent wm seat '(550 . 350))))
          (is (not (equal before (window-form (cell-plan pinned) pin)))
              "the pin did not move")
          (is (null (calls-named :op-end sent))))))))

(test write-float-box-writes-a-pin-through-the-cell-it-is-given
  ;; EX-4: what it writes is the pin's box, and no tile of either cell.
  (with-drag-session
    (let* ((wm (pinned-grab-wm))
           (base (presented-cell wm))
           (pinned (pinned-cell wm))
           (pin (pinned-window-in wm 'p))
           (a-before (window-form (cell-plan base) (window-in wm 'a))))
      (is (equal '(250 150 500 300) (window-form (cell-plan pinned) pin)))
      (let ((*wm* wm))
        (orrery.wm::write-float-box
         wm pinned pin (floating-box pinned pin)
         (lambda (box area style)
           (declare (ignore box area style))
           (rect 1/5 1/4 1/2 1/2))))
      (manage-after-posting wm)
      (is (equalp (rect 1/5 1/4 1/2 1/2) (floating-box pinned pin))
          "the pinned cell's write did not reach the pin's box")
      (is (equal '(200 150 500 300) (window-form (cell-plan pinned) pin))
          "the pinned plan did not follow the written box")
      (is (equal a-before (window-form (cell-plan base) (window-in wm 'a)))
          "the write moved a base tile"))))

;;; A press on a strip across tiers (EX-5). A strip is drawn from a cell and
;;; stands for a window of it, which a pin may cover. The press opens its subject
;;; on the first window under it that the cell still owns, and on the window the
;;; strip names when every one is covered. A cell outside the sequence draws the
;;; floats layer alone and bars come from tiles, so no strip can be drawn from
;;; the pinned cell: the acceptance of a press from that shown, non-presented
;;; cell is read through the resolver with that cell's own windows.

(defparameter *a-strip-subject* '(share-h () a (tabbed () d b c))
  "A base cell with one window a and a tab group: the group is the subject of
the strip the tests below press, and b, d and c are its windows in tree order.")

(defun the-tab-group (cell)
  "The tab group of CELL, whose tree is *A-STRIP-SUBJECT*: the subject a strip
over its windows names."
  (child-item (second (container-children (cell-tree cell)))))

(test strip-focus-window-answers-the-window-a-strips-press-focuses
  ;; EX-5, the one rule: the strip's window while the cell owns it; else the
  ;; first window under the subject in tree order that the cell owns; else the
  ;; window itself, the pin.
  (let* ((base (tree-of *a-strip-subject*))
         (subject (child-item (second (container-children base))))
         (d (child-item (first (container-children subject))))
         (b (child-item (second (container-children subject))))
         (c (child-item (third (container-children subject)))))
    (is (eq 'a (orrery.model::strip-focus-window 'a 'a '(a)))
        "a window the cell owns is not what its strip focuses")
    (is (eq d (orrery.model::strip-focus-window c subject (list d b)))
        "the strip did not open on the first window under it in tree order")
    (is (eq b (orrery.model::strip-focus-window c subject (list b)))
        "the strip did not open on the only window under it the cell owns")
    (is (eq c (orrery.model::strip-focus-window c subject '()))
        "with every window covered the strip did not keep its own window")))

(test a-press-on-a-strip-of-a-covered-window-opens-it-on-the-last-used-not-covered
  ;; c's place is held by the pin, so the group opens on b, which the base's own
  ;; history (c b d, less the covered c) has next, and not on d, the first of its
  ;; windows in tree order that the base still owns (SL-036 design § Restoring).
  (with-drag-session
    (let* ((wm (pinned-grab-wm :form *a-strip-subject*
                               :pinned (floats-in-box 'c)
                               :focus '(d b c)))
           (base (presented-cell wm))
           (c (window-in wm 'c)))
      (is (not (member c (orrery.wm::owned-windows wm base)))
          "fixture: the base still owns c")
      (is (eq 'b (first (run-command wm #'seat-history-names
                                     (first (wm-seats wm)) base)))
          "fixture: the base's own history would open the group on b")
      (a-live-surface wm (list :bar :child 'c) :strip-role
                      (a-strip-item c (the-tab-group base) base))
      (is (equal '((:focus :seat b)) (pressed-chrome wm :strip-role))
          "the strip did not open on the last used that is not covered")
      (is (eq 'b (focused-name wm))))))

(test a-press-on-a-strip-whose-windows-are-all-covered-focuses-the-pin
  ;; EX-5, EX-6: every window under the strip is covered, so the press keeps the
  ;; window the strip names, and the keyboard goes to the pin's cell.
  (with-drag-session
    (let* ((wm (pinned-grab-wm :form *a-strip-subject*
                               :pinned (floats-in-box 'd 'b 'c)
                               :pinned-focus '(c b d)
                               :focus '(d b c)))
           (base (presented-cell wm))
           (pinned (pinned-cell wm))
           (c (window-in wm 'c)))
      (is (notany (lambda (window) (member window (orrery.wm::owned-windows wm base)))
                  (list c (window-in wm 'b) (window-in wm 'd)))
          "fixture: the base still owns a window under the strip")
      (a-live-surface wm (list :bar :child 'c) :strip-role
                      (a-strip-item c (the-tab-group base) base))
      (is (equal '((:focus :seat c)) (pressed-chrome wm :strip-role))
          "the strip did not focus the pin when every window under it was covered")
      (is (equal (list c pinned)
                 (multiple-value-list
                  (keyboard-focus (first (wm-seats wm)) wm)))
          "the keyboard did not reach the pin in the pinned cell"))))
;;; Gestures on a float's bar (SL-036 PHASE-10). It acts on the release, as its press
;;; may begin a drag. The bar is *MIDDLE-FLOAT*'s title, and a has the focus at first.

(defun gesture-message (wm event)
  "EVENT as a mailbox message: (:press NAME INSTANT) on that window's bar, (:move DX DY),
the total since the press, (:release INSTANT), or a function, itself."
  (let ((seat (first (wm-seats wm))))
    (if (functionp event)
        event
        (destructuring-bind (kind one &optional two) event
          (ecase kind
            (:press (bar-press wm (called wm one) two))
            (:move (lambda () (drag-step seat one two)))
            (:release (lambda () (drag-finish seat one))))))))

(defun after-events (wm &rest sequences)
  "FLOAT-STATE of WM after SEQUENCES, the events of one manage sequence each, with a
render after each."
  (dolist (events sequences (float-state wm))
    (apply #'manage-after-posting wm
           (loop for event in events collect (gesture-message wm event)))
    (let ((*wm* wm)) (rendered wm))))

(defun gesture-state (floating &rest sequences)
  "AFTER-EVENTS of SEQUENCES in a fresh WM whose float is FLOATING."
  (with-titled-drag-session
    (apply #'after-events (grab-ready-wm :floating floating) sequences)))

(test a-floats-bar-acts-on-its-release
  (loop for (case floating expected . sequences)
          in `(("an open one, pressed" ,*middle-float* (f :open 0 0)
                ((:press f 1000)))
               ("an open one, clicked" ,*middle-float* (f :open 0 0)
                ((:press f 1000)) ((:release 1050)))
               ("a second press, held" ,*middle-float* (f :open 0 0)
                ((:press f 1000)) ((:release 1050)) ((:press f 1220)))
               ("a second press, released late" ,*middle-float* (a :shaded 0 0)
                ((:press f 1000)) ((:release 1050)) ((:press f 1220)) ((:release 2000)))
               ("a second press too late" ,*middle-float* (f :open 0 0)
                ((:press f 1000)) ((:release 1050)) ((:press f 1221)) ((:release 1230)))
               ("a second press in the sequence of the first release" ,*middle-float*
                (a :shaded 0 0)
                ((:press f 1000)) ((:release 1050) (:press f 1100)))
               ("a shaded one, held" ,*shaded-float* (a :shaded 0 0)
                ((:press f 1000)))
               ("a shaded one, clicked" ,*shaded-float* (f :open 0 0)
                ((:press f 1000)) ((:release 1050)))
               ("a shaded one, clicked twice" ,*shaded-float* (f :open 0 0)
                ((:press f 1000)) ((:release 1050)) ((:press f 1100)) ((:release 1150)))
               ("a press ignored takes no hold" ,*shaded-float* (f :open 0 0)
                ((:press f 1000)) ((:release 1050)) ((:press f 1100)) ((:move 50 0)))
               ("another bar, an interval from a late release" ,*shaded-float*
                (f :open 0 0)
                ((:press f 1000)) ((:release 2000)) ((:press a 2220)))
               ("another bar, after that interval" ,*shaded-float* (a :open 0 0)
                ((:press f 1000)) ((:release 2000)) ((:press a 2221))))
        do (is (equal expected (apply #'gesture-state floating sequences)) "~A" case)))

(test a-press-takes-hold-of-a-floats-bar-below-the-threshold
  (loop for (floating focused) in `((,*middle-float* f) (,*shaded-float* a))
        do (with-titled-drag-session
             (let* ((wm (grab-ready-wm :floating floating))
                    (seat (first (wm-seats wm)))
                    (sent (press-bar wm (called wm 'f) 1000)))
               (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
               (is (eq focused (focused-name wm)))
               (is (eq :move (drag-kind (seat-drag seat))))
               (is-false (drag-past-threshold-p (seat-drag seat)))
               (after-events wm '((:move 9 0)))
               (is-true (drag-past-threshold-p (seat-drag seat)))
               (after-events wm '((:move 0 0)))
               (is-true (drag-past-threshold-p (seat-drag seat)) "it did not stay true")))))

(test reconcile-xkb-seats-runs-after-act-on-presses
  ;; A bar hold starts its :move drag in act-on-presses, so the same manage's
  ;; reconcile watches Alt, after the op start it sends.
  (let ((alt (modifier-bits "Alt")))
    (with-titled-drag-session
      (let* ((wm (grab-ready-wm :floating *middle-float*))
             (sent (manage-after-posting wm (bar-press wm (called wm 'f) 1000)))
             (order (kinds sent))
             (op (position :op-start-pointer order))
             (watch (find :watch-modifiers sent :key #'first)))
        (is (drag-p (seat-drag (first (wm-seats wm)))) "fixture: no drag started")
        (is-true op "the bar press sent no op start")
        (is-true watch "no watch-modifiers request in the drag's own manage: ~S"
                 order)
        (when (and op watch)
          (is (< op (position :watch-modifiers order))
              "the watch was sent before the op start")
          (is (not (zerop (logand (third watch) alt)))
              "the watch mask did not include Alt: ~S" watch))))))

(test a-float-held-by-its-bar-moves-once-the-motion-passes-the-threshold
  (loop for (expected . motions) in '(((0 0) (8 0)) ((0 0) (5 -6)) ((9 0) (9 0))
                                      ((100 50) (100 50)) ((3 4) (9 0) (3 4))
                                      ((0 0) (-9 0) (0 0)))
        do (is (equal (list* 'f :open expected)
                      (apply #'gesture-state *middle-float* '((:press f 1000))
                             (loop for motion in motions collect `((:move ,@motion)))))
               "~S" motions)))

(test a-tremor-within-the-threshold-leaves-a-click-a-click
  (is (equal '(f :open 0 0)
             (gesture-state *shaded-float* '((:press f 1000)) '((:move 8 0))
                            '((:release 1050)))))
  (is (equal '(a :shaded 0 0)
             (gesture-state *middle-float* '((:press f 1000)) '((:release 1050))
                            '((:press f 1100)) '((:move 0 -8)) '((:release 1150))))))

(test a-drag-that-returns-to-its-start-is-not-a-click
  (is (equal '(a :shaded 0 0)
             (gesture-state *shaded-float* '((:press f 1000)) '((:move 9 0))
                            '((:move 0 0) (:release 1050)))))
  (is (equal '(f :open 0 0)
             (gesture-state *middle-float* '((:press f 1000)) '((:release 1050))
                            '((:press f 1100)) '((:move 9 0)) '((:move 0 0))
                            '((:release 1150))))
      "nor the second of two")
  (is (equal '(f :open 0 0)
             (gesture-state *middle-float* '((:press f 1000)) '((:move 9 0))
                            '((:move 0 0)) '((:release 1050)) '((:press f 1100))
                            '((:release 1150))))
      "nor the first of two"))

(test a-shaded-float-is-dragged-shaded
  (is (equal '(a :shaded 100 50)
             (gesture-state *shaded-float* '((:press f 1000)) '((:move 100 50))
                            '((:release 1500)))))
  (is (equal '(f :open 100 50)
             (gesture-state *shaded-float* '((:press f 1000)) '((:move 100 50))
                            '((:release 1500)) '((:press f 1600)) '((:release 1650))))
      "it opens at the new place"))

(test a-drag-with-a-modifier-moves-from-the-first-pixel-and-is-no-click
  (dolist (case `((,*middle-float* f :open) (,*shaded-float* a :shaded)))
    (destructuring-bind (floating . state) case
      (with-titled-drag-session
        (let* ((wm (grab-ready-wm :floating floating))
               (grab (pressing (first (wm-seats wm)) *on-the-floats-title*)))
          (is (equal (append state '(1 0)) (after-events wm (list grab) '((:move 1 0)))))
          (is (equal (append state '(0 0))
                     (after-events wm '((:move 0 0)) '((:release 1050))))))))))

(test a-drag-with-a-modifier-comes-between-two-clicks
  (with-titled-drag-session
    (let ((wm (grab-ready-wm :floating *middle-float*)))
      (after-events wm '((:press a 1000)))
      (after-events wm (list (pressing (first (wm-seats wm)) *on-the-floats-title*))
                    '((:move 1 0)) '((:release 1050)))
      (is (equal '(a :open 1 0) (after-events wm '((:press a 1100))))))))

;;; What loses a hold

(defun locking (wm)
  "What river's lock event has the mailbox run."
  (first (session-event-work wm #'rwm:river-window-manager-v1-session-locked)))

(defun state-around-release (floating losing before between)
  "FLOAT-STATE just before and just after the release of a press on f's bar, read in the
drain that runs it. FLOATING is the float, and LOSING makes, of the WM, a message that
loses the hold. BEFORE are the sequences before the last press; BETWEEN is true when
LOSING has a sequence of its own, and false when it shares the release's."
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating floating :second-context t))
           (states '())
           (read (lambda () (push (float-state-of-first wm) states)))
           (loss (funcall losing wm)))
      (apply #'after-events wm (append before '(((:press f 1100)))))
      (is (drag-p (seat-drag (first (wm-seats wm)))) "fixture: the press took no hold")
      (apply #'manage-after-posting wm
             (append (if between (progn (manage-after-posting wm loss) '()) (list loss))
                     (list read (gesture-message wm '(:release 1150)) read)))
      (is (= 2 (length states)) "fixture: the drain stopped")
      (nreverse states))))

(defun float-state-of-first (wm)
  "The shade f has in each cell of WM, and the window with the keyboard."
  (list (marks-in-cells wm (called wm 'f) :minimised) (focused-name wm)))

(defun closing (wm) (closing-item (called wm 'f)))

(defun switching-away (wm)
  (lambda () (switch-to-context wm (second (context-sequence wm)))))

(defun check-lost-holds (between losses)
  "Check for each of LOSSES, functions of the WM, that the release does nothing: a click
would have restored a shaded f, and minimised an open one pressed for the second time."
  (dolist (losing losses)
    (loop for (floating . before)
            in `((,*shaded-float*)
                 (,*middle-float* ((:press f 1000)) ((:release 1050))))
          do (destructuring-bind (one other)
                 (state-around-release floating losing before between)
               (is (equal one other) "~S: ~S, then ~S" losing one other)))))

(test a-release-after-a-close-in-the-same-drain-does-nothing
  (check-lost-holds nil (list #'closing)))

(test a-lock-or-a-switch-that-ends-a-hold-restores-and-minimises-nothing
  (dolist (between '(nil t))
    (check-lost-holds between (list #'locking #'switching-away))))

(defun toggling-shade (wm)
  "A message that opens f when it is shaded and minimises it when it is open."
  (lambda ()
    (let ((cell (presented-cell wm))
          (f (called wm 'f)))
      (if (member f (cell-suppressed-windows cell))
          (restore-item cell f)
          (minimise-item wm cell f)))))

(test a-release-after-the-shade-changed-by-other-means-does-nothing
  (dolist (between '(nil t))
    (check-lost-holds between (list #'toggling-shade))))

(defun toggling-shade-twice (wm)
  "A message that changes f's shade and changes it back."
  (let ((toggle (toggling-shade wm)))
    (lambda () (funcall toggle) (funcall toggle))))

(defun zooming (wm &rest marks)
  "A message that gives f each of MARKS, :on or NIL, as its maximised mark in turn."
  (lambda ()
    (dolist (mark marks)
      (mark-in-cell (presented-cell wm) (called wm 'f) :maximized mark))))

(defun toggling-shade-twice-and-zooming (wm)
  "A message that changes f's shade, changes it back, and then maximises f."
  (let ((toggle (toggling-shade-twice wm))
        (zoom (zooming wm :on)))
    (lambda () (funcall toggle) (funcall zoom))))

(test a-release-after-the-shade-changed-and-changed-back-does-nothing
  (dolist (between '(nil t))
    (check-lost-holds between (list #'toggling-shade-twice
                                    #'toggling-shade-twice-and-zooming))))

(defun moving-there-and-back (wm)
  "A message that moves f to the other context of WM and back, where it lands open, and
gives a the keyboard."
  (lambda ()
    (destructuring-bind (home other) (subseq (context-sequence wm) 0 2)
      (let ((seat (first (wm-seats wm)))
            (f (called wm 'f)))
        (move-to-context wm seat f other home)
        (move-to-context wm seat f home other)
        (user-focus seat (called wm 'a) wm)))))

(test a-release-after-the-float-was-replaced-by-an-open-one-does-nothing
  (dolist (between '(nil t))
    (destructuring-bind (one other)
        (state-around-release *shaded-float* #'moving-there-and-back '() between)
      (is (equal one other) "~S, then ~S" one other))))

(test a-zoom-during-a-hold-leaves-it-a-click
  (loop for (floating expected . before)
          in `((,*shaded-float* (f :open 0 0))
               (,*middle-float* (a :shaded 0 0) ((:press f 1000)) ((:release 1050))))
        do (loop for marks in '((:on) (:on nil))
                 do (with-titled-drag-session
                      (let ((wm (grab-ready-wm :floating floating)))
                        (is (equal expected
                                   (apply #'after-events wm
                                          (append before
                                                  (list '((:press f 1100))
                                                        (list (apply #'zooming wm marks)
                                                              '(:release 1150))))))
                            "~S ~S" expected marks))))))

(defun writing-the-mark-again (wm)
  "A message that opens f when it is open, and minimises it when it is minimised."
  (lambda ()
    (let ((cell (presented-cell wm))
          (f (called wm 'f)))
      (if (member f (cell-suppressed-windows cell))
          (minimise-item wm cell f)
          (restore-item cell f)))))

(defun minimising-another (wm)
  "A message that minimises b beside f."
  (lambda () (minimise-item wm (presented-cell wm) (called wm 'b))))

(defun minimising-f-elsewhere (wm)
  "A message that has another context hold f as well, and opens and minimises it there."
  (lambda ()
    (let ((cell (context-cell (second (context-sequence wm))))
          (f (called wm 'f)))
      (add-floats cell (floats-in-box f))
      (minimise-item wm cell f))))

(test a-mark-that-does-not-change-the-floats-shade-leaves-the-hold-a-click
  (dolist (writing (list #'writing-the-mark-again #'minimising-another
                         #'minimising-f-elsewhere))
    (loop for (floating expected . before)
            in `((,*shaded-float* (f :open 0 0))
                 (,*middle-float* (a :shaded 0 0) ((:press f 1000)) ((:release 1050))))
          do (with-titled-drag-session
               (let ((wm (grab-ready-wm :floating floating :second-context t)))
                 (is (equal expected
                            (apply #'after-events wm
                                   (append before
                                           (list '((:press f 1100))
                                                 (list (funcall writing wm)
                                                       '(:release 1150))))))
                     "~S ~S" writing expected))))))

(defun covering (wm)
  "A message that pins f as well, over the cell where it is held."
  (lambda ()
    (let ((pins (context-cell (pinned-context wm)))
          (f (called wm 'f)))
      (add-floating pins (child f 1 '() nil (floating-box (presented-cell wm) f))))))

(test a-release-after-a-higher-tier-took-the-float-does-nothing
  (check-lost-holds nil (list #'covering)))

(test a-hold-whose-shade-changed-is-no-drag-either
  (with-titled-drag-session
    (loop for (floating shade) in `((,*shaded-float* :open) (,*middle-float* :shaded))
          for wm = (grab-ready-wm :floating floating)
          do (is (equal (list 'a shade 0 0)
                        (after-events wm '((:press f 1000)) (list (toggling-shade wm))
                                      '((:move 100 0))))
                 "~S" shade))))

(test a-drag-goes-on-when-only-the-mark-changes
  (loop for (floating shade) in `((,*shaded-float* :open) (,*middle-float* :shaded))
        do (with-titled-drag-session
             (let ((wm (grab-ready-wm :floating floating)))
               (is (equal (list 'a shade 100 0)
                          (after-events wm '((:press f 1000)) '((:move 50 0))
                                        (list (toggling-shade wm)) '((:move 100 0)))))
               (is (drag-p (seat-drag (first (wm-seats wm)))))
               (is (equal (list 'a shade 100 0) (after-events wm '((:release 1050)))))))))

(test a-resize-press-on-a-shaded-floats-bar-starts-nothing
  ;; The box is out of sight, so a grow would change it unseen: blocked, by the
  ;; user's ruling at SL-036's audit. The bar is all of it, (250 130 500 20).
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *shaded-float*))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) '(720 . 140))
      (let ((sent (grab-sent wm seat #'drag-resize)))
        (is (null (calls-named :op-start-pointer sent)))
        (is (null (seat-drag seat)))
        (is (equal '(:shaded 0 0) (rest (float-state wm))))))))

(test a-press-restores-a-shaded-float-where-no-drag-can-start
  (with-titled-drag-session
    (let ((wm (grab-ready-wm :floating *shaded-float*)))
      (mark-in-cell (presented-cell wm) (called wm 'a) :maximized :on)
      (after-events wm '())
      (is (equal '(f :open 0 0) (after-events wm '((:press f 1000)))))
      (is (null (seat-drag (first (wm-seats wm)))))))
  (is (equal '(a :shaded 0 0)
             (gesture-state '((f (1/4 1/4 1/2 1/2) (:maximized :on)))
                            '((:press f 1000)) '((:press f 1100))))
      "a maximised float's second press"))

(test a-release-of-one-bar-after-a-press-on-another-does-nothing
  ;; A touch can press a tile's title while the mouse holds the float.
  (is (equal '(b :shaded 0 0)
             (gesture-state *shaded-float* '((:press f 1000)) '((:press b 1100))
                            '((:release 1150)))))
  (is (equal '(a :shaded 0 0)
             (gesture-state *shaded-float* '((:press f 1000)) '((:press b 1100))
                            '((:press b 1200)) '((:release 1250))))
      "nor after two, which minimise b"))

(test a-release-has-the-time-at-which-river-reported-it
  (with-titled-drag-session
    (with-clock (motion-instant now 1000)
      (let* ((proxy (make-instance 'rwm:river-seat-v1))
             (wm (grab-ready-wm :floating *shaded-float*
                                :seats (list (make-seat proxy)))))
        (after-events wm '((:press f 1000)))
        (setf now 2000)
        (let ((release (posted-message-of
                        wm (lambda () (rwm:river-seat-v1-op-release proxy)))))
          (setf now 9000)
          (is (equal '(f :open 0 0) (after-events wm (list release))))
          (is (equal '(f :open 0 0) (after-events wm '((:press a 2220)))))
          (is (equal '(a :open 0 0) (after-events wm '((:press a 2221))))))))))
