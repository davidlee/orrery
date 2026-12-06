;;;; The drag session over MANAGE. See design § The drag session.

(in-package #:orrery/tests)

(def-suite* drag-session :in :unit)

(defun a-width (wm)
  "The width of window a's tile in the fresh plan of WM's cell."
  (let ((*wm* wm))
    (rect-width (placement-rect (plan-placement (fresh-plan wm) (window-in wm 'a))))))

(defun grabbed (wm seat)
  "Run the sequence in which SEAT presses the grab button in WM; return SEAT's
drag, which must have started."
  (grab-sent wm seat)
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
        (is (eq (current-cell wm) (drag-cell drag)))))))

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
  ;; EX-2 guards 4 and 5: a position, and a window under it.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (setf (seat-pointer-position seat) nil)
      (is (null (calls-named :op-start-pointer (grab-sent wm seat))))
      (setf (seat-pointer-position seat) '(-5 . -5))
      (is (null (calls-named :op-start-pointer (grab-sent wm seat))))
      (is (null (seat-drag seat)))
      (setf (seat-pointer-position seat) *grab-point*)
      (is (drag-p (grabbed wm seat)) "a pointer over a tile does not start"))))

(test a-press-before-the-stored-plan-is-current-starts-nothing
  ;; EX-2 guard 4: plan-current-p; the press runs before arrange replans.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (current-cell wm)))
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
           (cell (current-cell wm))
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
           (cell (current-cell wm)))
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
           (cell (current-cell wm))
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

;;; Adapters: the handler changes no state, the posted item does

(defun posted-item-of (wm thunk)
  "The one item THUNK, a call of a river handler, posts to WM; NIL, with a failed
check, when it posts none or several."
  (let ((items (posted-by-river wm thunk)))
    (is (= 1 (length items)) "expected one posted item, got ~S" items)
    (and (= 1 (length items)) (first items))))

(test river-seat-op-delta-only-posts
  ;; design § Events and adapters: the posted item steps the seat's drag.
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat))))
    (let ((item (posted-item-of wm (lambda () (rwm:river-seat-v1-op-delta proxy 3 4)))))
      (is (null (seat-drag seat)) "the handler changed the seat")
      (when (functionp item)
        (funcall item)
        (is (eq :ending (seat-drag seat)))))
    (is (null (posted-by-river
                wm (lambda ()
                     (rwm:river-seat-v1-op-delta (make-instance 'rwm:river-seat-v1) 1 1))))
        "a stranger posted work")))

(test river-seat-op-release-only-posts
  ;; design § Events and adapters: the posted item ends the seat's running drag.
  (let* ((proxy (make-instance 'rwm:river-seat-v1))
         (seat (make-seat proxy))
         (wm (make-test-wm :seats (list seat)))
         (held (grabbed-drag :resize '(share-h () a b) 'a '(450 . 300))))
    (setf (seat-drag seat) held)
    (let ((item (posted-item-of wm (lambda () (rwm:river-seat-v1-op-release proxy)))))
      (is (eq held (seat-drag seat)) "the handler changed the seat")
      (when (functionp item)
        (let ((sent (requests-sent *manage-requests* (lambda () (funcall item)))))
          (is (equal (list (list :op-end proxy)) (calls-named :op-end sent)))
          (is (eq :ending (seat-drag seat))))))
    (is (null (posted-by-river
                wm (lambda ()
                     (rwm:river-seat-v1-op-release (make-instance 'rwm:river-seat-v1)))))
        "a stranger posted work")))

(test river-session-lock-events-only-post
  ;; design § Lock and removal: the posted items set and clear locked-p.
  (let* ((manager (make-instance 'rwm:river-window-manager-v1))
         (wm (make-test-wm :manager manager)))
    (let ((lock (posted-item-of
                 wm (lambda () (rwm:river-window-manager-v1-session-locked manager)))))
      (is (not (wm-locked-p wm)) "the handler changed the WM")
      (when (functionp lock)
        (funcall lock)
        (is (wm-locked-p wm))))
    (let ((unlock (posted-item-of
                   wm (lambda () (rwm:river-window-manager-v1-session-unlocked manager)))))
      (is (wm-locked-p wm) "the handler changed the WM")
      (when (functionp unlock)
        (funcall unlock)
        (is (not (wm-locked-p wm)))))))
