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

;;; A failed op_start retires its drag

(defun grab-in-unit (wm seat &key signals)
  "The requests one MANAGE of WM sends when SEAT presses the grab button, the press
run as one unit, with SIGNALS making requests fail as REQUESTS-SENT takes them."
  (post (wm-mailbox wm)
        (lambda ()
          (call-unit "a grab" (press-work seat *grab-button*))))
  (let ((*wm* wm))
    (let ((*cursor-theme* (theme-manage-runs-with wm)))
      (requests-sent *manage-requests* (lambda () (manage wm)) :signals signals))))

(test a-failed-op-start-retires-the-drag-and-a-later-one-starts-normally
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (sent (grab-in-unit wm seat :signals '(:op-start-pointer))))
      (is (equal '(("op_start_pointer" simple-error)) (contained-in sent))
          "reported ~S" (contained-in sent))
      (is (eq :ending (seat-drag seat)) "the drag was not retired")
      (is (null (seat-chrome-press seat)))
      (is (= 1 (length (calls-named :op-end sent))) "op_end sent ~S" sent)
      ;; the :ending slot clears with the next sequence, which then starts a drag
      (is (drag-p (grabbed wm seat)) "a later grab started no drag"))))

;;; A release is one unit; its op_end is not part of it (DEC-441)

(defun carried-over-bs-right ()
  "A WM, and the seat that carries a over b's right third, ready to drop in the next
sequence: (values WM SEAT). Run under WITH-DRAG-SESSION."
  (let* ((wm (grab-ready-wm))
         (seat (first (wm-seats wm))))
    (setf (seat-pointer-position seat) '(100 . 300))
    (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
    (moved-sent wm seat *over-b*)
    (is-proposal (drag-proposal (seat-drag seat)) :beside (window-in wm 'b) :right
                 (window-in wm 'b))
    (values wm seat)))

(test a-drop-that-fails-is-undone-and-reported-once-and-the-drag-still-ends
  ;; PHASE-05 EX-1, VT-3: the drop edit is one unit and END-DRAG its cleanup, outside
  ;; it, so the failure leaves the cells as they were, op_end goes out once and the
  ;; seat's slot is :ending. The same release without the fault drops (control).
  (with-drag-session
    (multiple-value-bind (wm seat) (carried-over-bs-right)
      (let ((before (proxy-form wm))
            (sent nil))
        (let ((fault (with-fault ('orrery.wm::store-drop :witness (lambda () (proxy-form wm)))
                       (setf sent (manage-after-posting wm (lambda () (drag-finish seat)))))))
          (is-fault-sound fault))
        (is (equal before (proxy-form wm)) "the failed drop's edit stayed")
        (is (= 1 (length (contained-in sent))) "reported ~S" (contained-in sent))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))
    (multiple-value-bind (wm seat) (carried-over-bs-right)
      (let ((before (proxy-form wm))
            (sent (manage-after-posting wm (lambda () (drag-finish seat)))))
        (is (not (equal before (proxy-form wm))) "control: the drop did not apply")
        (is (null (contained-in sent)))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))))))

(test a-command-that-starts-a-drag-and-fails-leaves-no-drag-and-sends-no-op-start
  ;; PHASE-05 EX-1, VT-3: a press runs its target as one unit, so a command that
  ;; starts a drag and then fails undoes the start, and its deferred op_start is
  ;; dropped. A later press starts a drag normally.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm))))
      (flet ((press-sent (command)
               (let ((*root-keymap* (test-keymap "MouseRight" command)))
                 (manage-after-posting wm (orrery.wm::press-work wm seat *grab-button*)))))
        (let ((sent (press-sent (lambda () (drag-resize) (error "orrery test: start, then fail")))))
          (is (= 1 (length (contained-in sent))) "reported ~S" (contained-in sent))
          (is (null (seat-drag seat)) "the failed press left a drag: ~S" (seat-drag seat))
          (is (null (calls-named :op-start-pointer sent)) "an op_start went out: ~S" sent))
        (let ((sent (press-sent #'drag-resize)))
          (is (drag-p (seat-drag seat)) "a later press started no drag")
          (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent))))))))

(test a-river-thunk-that-is-no-unit-and-fails-costs-only-its-message
  ;; PHASE-05 EX-2: a step that signals is reported once and stays as far as it
  ;; got (no unit puts it back); the next message of the sequence still runs.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (later nil))
      (is (drag-p (grabbed wm seat)))
      (let (sent)
        (let ((fault (with-fault ('orrery.wm::drag-step-live :at :before)
                       (setf sent (manage-after-posting wm
                                                        (lambda () (drag-step seat 100 0))
                                                        (lambda () (setf later t)))))))
          (is (eql 1 (fault-fired fault)) "fixture: the step did not fail"))
        (is (= 1 (length (contained-in sent))) "reported ~S" (contained-in sent))
        (is-true later "the next message did not run")
        (is (drag-p (seat-drag seat)) "the failed step ended the drag")))))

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
  ;; EX-3: the resized tree is stored with edit-tree and recorded with drag-wrote.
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
        (is (eq (cell-tree cell) (last-tree (seat-drag seat))))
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

(test a-session-lock-leaves-every-mode
  "RSK-007: a mode's keys are not live under a lock, so the lock ends it."
  (with-test-root ((test-keymap))
    (let* ((manager (make-instance 'rwm:river-window-manager-v1))
           (seat (make-seat :seat))
           (wm (make-test-wm :manager manager :seats (list seat))))
      (setf (seat-keymap seat) '*test-sticky-keymap*)
      (let ((lock (posted-message-of
                   wm (lambda () (rwm:river-window-manager-v1-session-locked manager)))))
        (when (functionp lock) (funcall lock))
        (is (eq '*root-keymap* (seat-keymap seat)) "the lock left the seat in its mode")))))

;;; Placements and swaps by the carry (SL-012 PHASE-07, SL-040 PHASE-05). In
;;; grab-ready-wm's 1000 by 600 share-h, a is the left half and b the right;
;;; grabbed at *GRAB-POINT*, in a. Swaps are made with Alt held across a frame
;;; that stores the :swap proposal.

(defun dropped-form (point &key (form '(share-h () a b)) alt-p)
  "The tree literal after a carry of a, grabbed at *GRAB-POINT* in the WM of
FORM, is moved to POINT and released; and, second, the tree before. With ALT-P,
Alt is held across the frame that stores the proposal, so the drop swaps by the
stored :swap."
  (with-drag-session
    (let* ((wm (grab-ready-wm :form form))
           (seat (first (wm-seats wm)))
           (before (proxy-form wm)))
      (grabbed wm seat #'drag-under-pointer)
      (when alt-p
        (holding-alt seat t)
        (moved-sent wm seat point))
      (drop-sent wm seat point)
      (values (proxy-form wm) before))))

(defun drop-roles (items)
  "The role, :grabbed or :hint, of each drop outline among ITEMS, chrome items,
in order."
  (loop for item in items
        for key = (chrome-item-key item)
        when (eq :drop (chrome-key-kind key))
          collect (second key)))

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

(test a-focus-change-after-the-grab-keeps-the-carry-live
  ;; Reversed (EX-7, DEC-375): a focus change by others does not end a tile
  ;; carry; the next frame recomputes its proposal. A release in the same batch
  ;; as the focus change is refused by the release guard (CELL-PLAN-CURRENT-P:
  ;; the focus history moved) and ends the drag.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (b (window-in wm 'b))
           (before (cell-tree cell)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "no carry")
      (holding-alt seat t)
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :swap b nil b)
      (is (null (calls-named :op-end (manage-after-posting wm (focuses wm 'b)))))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "the focus change ended the carry")
        (when (drag-p drag)
          (is-proposal (drag-proposal drag) :swap b nil b)))
      (let ((sent (drop-sent wm seat *over-b* (focuses wm 'a))))
        (is (eq (cell-tree cell) before) "the drop applied after the focus moved")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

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

(test a-press-of-drag-under-pointer-starts-a-move-carry-on-the-window-under-the-pointer
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (sent (grab-sent wm seat #'drag-under-pointer))
           (drag (seat-drag seat)))
      (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent)))
      (is (drag-p drag))
      (when (drag-p drag)
        (is (eq :move (drag-kind drag)))
        (is (eq (window-in wm 'a) (drag-window drag)))))))

(test a-move-carry-starts-on-a-lone-window-where-a-resize-has-no-edge-to-move
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () a)))
           (seat (first (wm-seats wm))))
      (is (null (calls-named :op-start-pointer (grab-sent wm seat))) "a resize started")
      (is (eq :move (drag-kind (grabbed wm seat #'drag-under-pointer)))))))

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
  (is (equal '(share-h () (b 3) a)
             (dropped-form *over-b* :form '(share-h () (a 3) b) :alt-p t))))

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
        (is (null (drop-roles (desired-chrome-of wm)))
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

(defun press-as-zoomed-float-closes (zoom)
  "(values drag a sent) of a swap press in the sequence that closes the float f of
a GRAB-READY-WM, f zoomed by ZOOM: the seat's drag, the tile a and the requests
sent."
  (let* ((wm (grab-ready-wm :floating `((f (1/4 1/4 1/2 1/2) (,zoom :on)))
                            :focus '(f)))
         (seat (first (wm-seats wm)))
         (a (window-in wm 'a)))
    (is (not (null (plan-zooms (cell-plan (presented-cell wm)))))
        "fixture: f shows no zoom")
    (let ((sent (manage-after-posting
                 wm (closing-item (window-in wm 'f))
                 (press-work seat *grab-button* #'drag-under-pointer))))
      (values (seat-drag seat) a sent))))

(test a-press-as-a-maximised-float-closes-takes-the-tile-beneath
  (with-drag-session
    (multiple-value-bind (drag a) (press-as-zoomed-float-closes :maximized)
      (is-true (drag-p drag) "the press started no drag")
      (when (drag-p drag)
        (is (eq a (drag-window drag)))))))

(test a-press-as-a-fullscreen-float-closes-does-nothing
  ;; Holds today, and still: the stored plan hid every tile under the float, so
  ;; none was on screen.
  (with-drag-session
    (multiple-value-bind (drag a sent) (press-as-zoomed-float-closes :fullscreen)
      (declare (ignore a))
      (is (null drag))
      (is (null (calls-named :op-start-pointer sent))))))

(test a-tile-drag-pressed-through-a-closed-float-runs-on-in-that-sequence
  ;; Reversed (EX-7, DEC-375): a float closing is an edit by others and does
  ;; not end a tile carry. The press through the closed float starts a :move of
  ;; a, and the sequence ends with it still running and no op_end sent.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(b)))
           (seat (first (wm-seats wm)))
           (dragged nil)
           (sent (manage-after-posting
                  wm (closing-item (window-in wm 'f))
                  (press-work seat *grab-button* #'drag-under-pointer)
                  (lambda () (setf dragged (drag-window (seat-drag seat)))))))
      (is (eq (window-in wm 'a) dragged) "the press did not drag a")
      (is (null (calls-named :op-end sent)) "closing a float ended the tile carry")
      (is (drag-p (seat-drag seat)) "the tile carry did not run on")
      (is (eq :move (drag-kind (seat-drag seat))))
      (is (null (calls-named :op-end (manage-after-posting wm)))
          "the next sequence ended the tile carry"))))

(test a-drop-on-a-closed-float-is-refused-by-the-release-guard
  ;; Reversed (EX-7): a carry of a over a float stores :swap as its proposal;
  ;; a release in the batch that closes that float is refused by the release
  ;; guard for closed windows and ends the drag, leaving the tree share-h a b.
  ;; A pin is held above the base cell, so the drop over it already has no
  ;; proposal.
  (with-drag-session
    (flet ((form-after-closing (wm window)
             (let ((seat (first (wm-seats wm))))
               (setf (seat-pointer-position seat) '(100 . 300))
               (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no drag")
               (holding-alt seat t)
               (moved-sent wm seat *over-b-beneath-the-float*)
               (let ((sent (drop-sent wm seat *over-b-beneath-the-float*
                                      (closing-item window))))
                 (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
                 (is (eq :ending (seat-drag seat))))
               (proxy-form wm))))
      (let ((pinned (pinned-grab-wm))
            (own (grab-ready-wm :floating *middle-float*)))
        (is (equal '(share-h () a b)
                   (form-after-closing pinned (pinned-window-in pinned 'p)))
            "a pin: the drop after closing the pin")
        (is (equal '(share-h () a b)
                   (form-after-closing own (window-in own 'f)))
            "a float: the drop after closing the float")))))

(test a-drop-where-a-closed-tile-overlaps-a-live-one
  ;; A 12 px ring over each edge: at x 655, on the line between b and c, both are
  ;; hit, and b, the earlier, wins while it is open. Reversed (EX-7) for the
  ;; closed row: closing b leaves the tile carry of a live, the next frame
  ;; recomputes its proposal over the only live tile c, and the Alt drop swaps
  ;; a with it.
  (with-drag-session
    (let ((*style* (test-style :rings '((12 #xffffffff #xaaaaaaaa nil)))))
      (loop for (closed-p form target-name)
              in '((nil (share-h () b a c) b) (t (share-h () c a) c))
            do (let* ((wm (grab-ready-wm :form '(share-h () a b c)))
                      (seat (first (wm-seats wm)))
                      (target (window-in wm target-name)))
                 (setf (seat-pointer-position seat) '(180 . 300))
                 (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no drag")
                 (holding-alt seat t)
                 (when closed-p
                   (is (null (calls-named :op-end
                                          (manage-after-posting
                                           wm (closing-item (window-in wm 'b))))))
                   (is (drag-p (seat-drag seat))
                       "closing b ended the tile carry"))
                 (moved-sent wm seat '(655 . 300))
                 (is-proposal (drag-proposal (seat-drag seat)) :swap target nil target)
                 (drop-sent wm seat '(655 . 300))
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

(test a-rule-redefined-mid-drag-keeps-the-carry-live-and-recomputes-its-proposal
  ;; Reversed (EX-7, DEC-375): redefining the root rule does not end a tile
  ;; carry; the next frame recomputes its proposal against the new layout. Under
  ;; share-h the pointer is over the carried a (no proposal); redefined to
  ;; share-v, a is above and b below, so with Alt held the pointer in b is :swap b.
  (with-drag-session
    (with-live-rule (live)
      (let* ((wm (grab-ready-wm :form (list live nil 'a 'b)))
             (seat (first (wm-seats wm)))
             (b (window-in wm 'b)))
        (setf (seat-pointer-position seat) '(100 . 300))
        (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
        (holding-alt seat t)
        (moved-sent wm seat '(250 . 400))
        (is-false (drag-proposal (seat-drag seat)) "fixture: a proposal over a")
        (redefine-as-share-v live)
        (let ((sent (manage-after-posting wm)))
          (is (null (calls-named :op-end sent)) "the rule change ended the carry")
          (let ((drag (seat-drag seat)))
            (is (drag-p drag) "the carry did not run on")
            (when (drag-p drag)
              (is-proposal (drag-proposal drag) :swap b nil b))))))))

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
          (is (drag-p (grabbed wm seat #'drag-under-pointer)) "~A: no carry" name)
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

(test a-secondary-seats-carry-draws-its-drop-outlines-with-the-primary-idle
  ;; Hint form (EX-17): the secondary seat's tile carry draws its grabbed item's
  ;; outline and its stored hint's outline, four edges each; the primary is idle.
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
      (is (equal '(:grabbed :grabbed :grabbed :grabbed
                   :hint :hint :hint :hint)
                 (drop-roles (desired-chrome-of wm)))))))

;;; Floats and the liveness of a carry (SL-016 PHASE-03, SL-040 PHASE-05). The
;;; float sits in the top left corner of GRAB-READY-WM's 1000 by 600 output,
;;; (0 0 100 60), so neither *GRAB-POINT* nor *OVER-B* lies over it.

(defparameter *corner-float* '((f (0 0 1/10 1/10) (:fullscreen :on)))
  "A float of grab-ready-wm's: f in the top left corner, marked fullscreen.")

(defmacro with-grabbed-carry ((wm seat) &body body)
  "Run BODY with WM a GRAB-READY-WM holding *CORNER-FLOAT*, SEAT its first seat
holding a carry of a that the next sequence leaves running."
  `(with-drag-session
     (let* ((,wm (grab-ready-wm :floating *corner-float*))
            (,seat (first (wm-seats ,wm))))
       (is (drag-p (grabbed ,wm ,seat #'drag-under-pointer)) "fixture: no carry")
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

(test a-floats-box-change-keeps-the-carry-live-and-recomputes-its-proposal
  ;; Reversed (EX-7, DEC-375): changing the float's box does not end a tile
  ;; carry; the next frame recomputes the proposal. Outside f's old box f is not
  ;; under the pointer; after f's box grows to (0 0 1/5 1/5), Alt over it makes
  ;; the proposal :swap f.
  (with-grabbed-carry (wm seat)
    (holding-alt seat t)
    (moved-sent wm seat '(150 . 40))
    (is-false (drag-proposal (seat-drag seat)) "fixture: f already covered the point")
    (setf (floating-box (presented-cell wm) (window-in wm 'f)) (rect 0 0 1/5 1/5))
    (let ((sent (manage-after-posting wm))
          (drag (seat-drag seat)))
      (is (null (calls-named :op-end sent)) "the float box change ended the carry")
      (is (drag-p drag) "the carry did not run on")
      (when (drag-p drag)
        (is-proposal (drag-proposal drag) :swap (window-in wm 'f) nil
                     (window-in wm 'f))))))

(test a-floats-cleared-mark-keeps-the-carry-live-and-recomputes-its-proposal
  ;; Reversed (EX-7, DEC-375): clearing f's user mark does not end a tile carry;
  ;; the next frame recomputes the same :swap f over the float.
  (with-grabbed-carry (wm seat)
    (holding-alt seat t)
    (moved-sent wm seat '(50 . 30))
    (is-proposal (drag-proposal (seat-drag seat)) :swap (window-in wm 'f) nil
                 (window-in wm 'f))
    (let ((sent (manage-after-posting wm (clears-the-floats-mark wm)))
          (drag (seat-drag seat)))
      (is (null (calls-named :op-end sent)) "clearing the mark ended the carry")
      (is (drag-p drag) "the carry did not run on")
      (when (drag-p drag)
        (is-proposal (drag-proposal drag) :swap (window-in wm 'f) nil
                     (window-in wm 'f))))))

(test a-floats-mark-cleared-ahead-of-the-release-in-its-sequence-refuses-the-drop
  (with-grabbed-carry (wm seat)
    (let* ((before (cell-tree (presented-cell wm)))
           (sent (drop-sent wm seat *over-b* (clears-the-floats-mark wm))))
      (is (eq before (cell-tree (presented-cell wm))) "the drop swapped")
      (is (equal '((:op-end :seat)) (calls-named :op-end sent))))))

(test a-flag-only-request-ahead-of-the-release-in-its-sequence-leaves-the-drop-live
  ;; it clears no mark, so the drop acts on the plan the user saw: Alt over b
  ;; stored :swap b, and the flag-only request does not refuse the release.
  (with-grabbed-carry (wm seat)
    (holding-alt seat t)
    (moved-sent wm seat *over-b*)
    (let ((sent (drop-sent wm seat *over-b* (requests-another-zoom wm))))
      (is (equal '(share-h () b a) (proxy-form wm)) "the drop did not swap")
      (is (equal '((:op-end :seat)) (calls-named :op-end sent))))))

;;; What a focus or a zoom among the floats does to a running drag of a tile
;;; (SL-035, design § A drag ends with its tier).

(test focusing-an-ordinary-float-leaves-a-tile-drag-running
  ;; Reversed (EX-7, DEC-375): a focus change leaves a move carry running (a
  ;; :resize still ends on another tile's focus). The carry then drops by its
  ;; stored Alt proposal.
  (flet ((a-wm () (grab-ready-wm :floating '((f (0 0 1/10 1/10))))))
    (with-drag-session
      (dolist (command '(drag-resize drag-under-pointer))
        (let ((wm (a-wm))
              (answer (if (eq command 'drag-resize) :ended :running)))
          (is (eq answer (drag-after wm command (focuses wm 'b)))
              "~S after the focus of another tile" command)))
      (let* ((wm (a-wm))
             (before (a-width wm)))
        (is (eq :running (drag-after wm 'drag-resize (focuses wm 'f))))
        (is (eq (window-in wm 'f) (primary-focus wm)) "fixture: f has no focus")
        (moved-sent wm (first (wm-seats wm)) '(550 . 300))
        (is (< before (a-width wm)) "the resize took no further step"))
      (let* ((wm (a-wm))
             (seat (first (wm-seats wm))))
        (is (eq :running (drag-after wm 'drag-under-pointer (focuses wm 'f))))
        (holding-alt seat t)
        (moved-sent wm seat *over-b*)
        (drop-sent wm seat *over-b*)
        (is (equal '(share-h () b a) (proxy-form wm)) "the swap did not drop")))))

(defun hint-target-outlined (wm)
  "The proxy of the tile WM's desired chrome's (:drop :hint ...) outline frames,
found by where the hint sits, or NIL."
  (let* ((tiles (layer-plan (cell-plan (presented-cell wm)) :tiled))
         (top (find (drop-key :hint :top) (desired-chrome-of wm)
                    :key #'chrome-item-key :test #'equal))
         (tile (and top
                    (find-if (lambda (entry)
                               (let ((rect (placement-rect (cdr entry))))
                                 (equal (list :screen (rect-x rect) (rect-y rect))
                                        (chrome-item-origin top))))
                             (plan-windows tiles)))))
    (and tile (window-proxy (car tile)))))

(test a-hint-targets-the-tile-last-drawn-in-front-where-two-rings-overlap
  ;; Hint form (EX-17): the rings of b and c overlap at the point. The tile with
  ;; the primary seat's focus is in front; with neither focused the hit goes to
  ;; b, the earlier. Alt held across the frame stores :swap at the visible tile,
  ;; whose (:drop :grabbed ...) and (:drop :hint ...) outlines the chrome draws.
  ;; Reversed (EX-7) in the release-batch rows: the focus change in the release
  ;; batch makes the stored plan stale (CELL-PLAN-CURRENT-P), refusing the drop.
  (with-drag-session
    (let ((*style* (test-style :rings '((12 #xffffffff #xaaaaaaaa nil))))
          (point '(655 . 300)))
      ;; What the first seat does after the second seat's grab of a, when, the tile
      ;; the hint targets, and the form the drop leaves.
      (loop for (focus act when outlined form)
              in '(((c f) :hide  :before-a-render      c (share-h () c b a))
                   ((c f) c      :before-a-render      c (share-h () c b a))
                   ((f c) f      :before-a-render      b (share-h () b a c))
                   ((c f) c      :in-the-release-batch b (share-h () a b c))
                   ((f c) f      :in-the-release-batch c (share-h () a b c)))
            for wm = (grab-ready-wm :seats (list (make-seat :one) (make-seat :two))
                                    :form '(share-h () a b c)
                                    :floating '((f (0 0 1/10 1/10))) :focus focus)
            for seat = (second (wm-seats wm))
            for work = (if (eq act :hide)
                           (lambda () (setf (tier-shown-p :floats wm) nil))
                           (focuses wm act))
            do (setf (seat-pointer-position seat) '(180 . 300))
               (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
               (holding-alt seat t)
               (when (eq when :before-a-render)
                 (manage-after-posting wm work))
               (moved-sent wm seat point)
               (rendered wm)
               (is (equal '(:grabbed :grabbed :grabbed :grabbed
                            :hint :hint :hint :hint)
                          (drop-roles (desired-chrome-of wm)))
                   "~S, ~S ~S: the outlines" focus act when)
               (is (eq outlined (hint-target-outlined wm))
                   "~S, ~S ~S: the hint targets" focus act when)
               (apply #'drop-sent wm seat point
                      (and (eq when :in-the-release-batch) (list work)))
               (is (equal form (proxy-form wm)) "~S, ~S ~S: the drop" focus act when)))))

(test a-zoomed-float-drawn-over-the-tiles-ends-a-resize-and-leaves-a-carry
  ;; Reversed (EX-9, DEC-389): a placing :move under a zoomed float runs on with
  ;; NIL/NIL, while a :resize still ends. A float's mark shows no zoom until the
  ;; float has the cell's focus.
  (with-drag-session
    (dolist (zoom '(:fullscreen :maximized))
      (dolist (command '(drag-resize drag-under-pointer))
        (loop for (name answer) in (if (eq command 'drag-resize)
                                       '((a :running) (f :ended))
                                       '((a :running) (f :running)))
              for wm = (grab-ready-wm :floating `((f (0 0 1/10 1/10) (,zoom :on))))
              do (is (eq answer (drag-after wm command (focuses wm name)))
                     "~S, with ~A focused and f marked ~S" command name zoom)
                 (when (and (eq command 'drag-under-pointer) (eq name 'f))
                   (let ((drag (seat-drag (first (wm-seats wm)))))
                     (is (drag-p drag) "fixture: the carry ended")
                     (when (drag-p drag)
                       (is-false (drag-proposal drag)
                                 "a placing carry under a zoom stored a proposal")
                       (is-false (drag-hint drag)
                                 "a placing carry under a zoom stored a hint")))))))))

(test a-drop-in-the-batch-of-a-floats-zoom-is-refused-and-ends-the-drag
  ;; Reversed (EX-7, DEC-375): the stored Alt :swap b is refused by the release
  ;; guard when the batch that releases also focuses f, showing its zoom: the
  ;; focus history makes the stored plan stale (CELL-PLAN-CURRENT-P).
  (with-drag-session
    (dolist (zoom '(:fullscreen :maximized))
      (let* ((wm (grab-ready-wm :floating `((f (0 0 1/10 1/10) (,zoom :on)))))
             (seat (first (wm-seats wm)))
             (b (window-in wm 'b)))
        (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
        (holding-alt seat t)
        (moved-sent wm seat *over-b*)
        (is-proposal (drag-proposal (seat-drag seat)) :swap b nil b)
        (let ((sent (drop-sent wm seat *over-b* (focuses wm 'f))))
          (is-true (zoomed-float-drawn-p (wm-tiers wm)) "fixture: no float is zoomed")
          (is (equal '(share-h () a b) (proxy-form wm))
              "~A: the drop applied after the zoom's focus" zoom)
          (is (equal '((:op-end :seat)) (calls-named :op-end sent)) "~A: op_end" zoom)
          (is (eq :ending (seat-drag seat))))))))

(test a-zoomed-pin-that-takes-the-focus-ends-a-resize-and-leaves-a-carry
  ;; Reversed under a zoom (EX-9): a :resize ends, while a :move carry runs on
  ;; with NIL/NIL when the zoomed pin is drawn.
  (with-drag-session
    (dolist (command '(drag-resize drag-under-pointer))
      (loop for (mark answer) in '((nil :running) (:on :ended))
            for expected = (if (and (eq command 'drag-under-pointer) (eq mark :on))
                               :running answer)
            for wm = (pinned-grab-wm :pinned '((p (0 0 1/10 1/10))) :pinned-focus '(p))
            for pin = (pinned-window-in wm 'p)
            do (is (eq expected
                       (drag-after wm command
                                   (lambda ()
                                     (mark-in-cell (pinned-cell wm) pin :maximized mark)
                                     (setf (seat-focus (wm-seat wm) (pinned-cell wm)) pin))))
                   "~S, with the pin's mark ~S" command mark)
               (when (and (eq command 'drag-under-pointer) (eq mark :on))
                 (let ((drag (seat-drag (first (wm-seats wm)))))
                   (when (drag-p drag)
                     (is-false (drag-proposal drag))
                     (is-false (drag-hint drag)))))
               (is (eq pin (keyboard-focus (first (wm-seats wm)) wm))
                   "fixture: the pin has no focus")))))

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
                                   (mark-in-cell (pinned-cell wm) pin :fullscreen mark)
                                   (setf (seat-focus (wm-seat wm) (pinned-cell wm)) pin))))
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

(test a-tiles-own-zoom-leaves-a-carry-and-a-resize
  ;; Reversed (EX-7, EX-9): a tile's own zoom changes the plan but neither a
  ;; :resize nor a :move carry ends.
  (with-drag-session
    (loop for command in '(drag-resize drag-under-pointer)
          for wm = (grab-ready-wm)
          for a = (window-in wm 'a)
          do (is (eq :running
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
          do (add-floats (cell-of wm pad) (floats-in-box (window-in wm name)))
             (is (eq answer
                     (drag-after wm 'drag-under-pointer
                                 (lambda () (summon-pad pad (first (wm-seats wm)) wm))))
                 "a shown pad holds ~A" name))))

;;; Floats under the pointer (SL-016 PHASE-07, design § The pointer; IMP-109,
;;; IMP-111): the float blocks the tile beneath it, a :move carry over one moves
;;; it (or targets it), and a :resize over one grows it by its own sides. In GRAB-READY-WM the float f
;;; covers the middle of the cell, its tile (250 150 500 300), so *GRAB-POINT* and
;;; the divider between a and b are inside it.

(defparameter *left-of-the-float* '(100 . 300)
  "A point in a's tile that the float f of *MIDDLE-FLOAT* does not cover.")

(defparameter *right-of-the-float* '(720 . 300)
  "A point in the right third of the float f of *MIDDLE-FLOAT*: a grab here takes
its right side.")

(defun start-drag-sent (wm seat kind)
  "The requests one MANAGE of WM sends when SEAT's press of *GRAB-BUTTON* starts
a drag of KIND, :resize or :move, by START-DRAG itself."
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

(test a-title-touch-takes-no-hold-and-only-focuses
  ;; No left chrome press matched the interaction (:mouse nil): a touch, a tablet
  ;; or another button follows the click path wherever the pointer is.
  (loop for (case name point floating)
          in '(("a tile's title" b (700 . 10) ((f (1/4 1/4 1/2 1/2))))
               ("a touch, the mouse over another window" f (100 . 300)
                ((f (1/4 1/4 1/2 1/2))))
               ("a maximised float" f (400 . 10)
                ((f (1/4 1/4 1/2 1/2) (:maximized :on)))))
        do (with-titled-drag-session
             (let* ((wm (grab-ready-wm :floating floating))
                    (sent (title-press-sent wm name point :mouse nil)))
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

;;; River names a window's parent, or null for none (IMP-260).

(test a-parent-event-records-the-parent-until-it-is-taken-back-or-closes
  (let* ((parent (proxied-window :parent-node))
         (window (proxied-window :node))
         (wm (register-windows (make-test-wm) parent window)))
    (flet ((parent-sent (proxy)
             (deliver-window-event wm 'rwm:river-window-v1-parent window proxy)
             (window-parent window)))
      (is (null (window-parent window)))
      (is (eq parent (parent-sent (window-proxy parent))))
      (is (null (parent-sent nil)))
      (parent-sent (window-proxy parent))
      (setf (window-closed-p parent) t)
      (reap-sent wm)
      (is (null (window-parent window)) "it still names a window river destroyed"))))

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

(test a-carry-started-on-a-tile-and-released-over-a-float-swaps-the-float
  ;; Alt form (EX-12): over a float Alt targets the visible float f, not the
  ;; tile b it covers; beyond the float it targets b. Both swap by the stored
  ;; proposal.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (f (window-in wm 'f)))
      (setf (seat-pointer-position seat) *left-of-the-float*)
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (holding-alt seat t)
      (moved-sent wm seat *over-b-beneath-the-float*)
      (is-proposal (drag-proposal (seat-drag seat)) :swap f nil f)
      (drop-sent wm seat *over-b-beneath-the-float*)
      (is (equal '(share-h () f b) (proxy-form wm))
          "the drop over the float did not swap with the float"))
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (b (window-in wm 'b)))
      (setf (seat-pointer-position seat) *left-of-the-float*)
      (grabbed wm seat #'drag-under-pointer)
      (holding-alt seat t)
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :swap b nil b)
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
          (is-true (calls-named :contained (manage-after-posting wm))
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
          (is (eq :move (drag-kind drag))))))))

(test a-drag-starts-ordinarily-when-the-pinned-cell-is-empty
  ;; RV-131 F-9/F-19: an empty pinned cell is replanned by ARRANGE, so its stored
  ;; plan is current and holds nothing: an ordinary base drag still starts.
  (with-drag-session
    (let* ((wm (grab-ready-wm))          ; MAKE-TEST-WM: nothing pinned
           (seat (first (wm-seats wm))))
      (is (null (cell-windows (pinned-cell wm))) "fixture: something is pinned")
      (is-true (plan-current-p (cell-plan (pinned-cell wm))
                               (cell-inputs (pinned-cell wm) (monitor-area (focused-monitor wm))
                                            :style *style*
                                            :camera (cell-camera (pinned-cell wm))))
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
        (setf (wm-rendered-layers wm)
              (remove-if (lambda (record)
                           (and (eq (presented-cell wm) (first record))
                                (eq :floating (second record))))
                         (shown-layers wm)))
        (is (< (length (wm-rendered-layers wm)) (length (shown-layers wm)))
            "fixture: no layer was left out")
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

;;; A carry over a display (SL-029 PHASE-06, SL-040 PHASE-05): a covered tile's
;;; place is no target, whether a pin or a float covers it, and the outline and
;;; the drop read the one answer. In PINNED-GRAB-WM's 1000 by 600 base, three
;;; tiles are 333 wide and the pin is drawn at (250 150 500 300).

(test a-swap-between-base-tiles-survives-an-arrange-that-draws-a-tile-a-pin-holds
  ;; EX-4, RV-134 F-5: an Alt carry of a over b is live while a third, covered
  ;; tile changes what its plan's tiles are, and its stored :swap b lands.
  (with-drag-session
    (let* ((wm (pinned-grab-wm :form '(share-h () a b c)
                               :pinned (floats-in-box 'c)))
           (seat (first (wm-seats wm)))
           (base (presented-cell wm)))
      (is (eq (pinned-cell wm) (showing-cell (pinned-window-in wm 'c) wm))
          "fixture: c is drawn in the pinned cell")
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (holding-alt seat t)
      (is (null (calls-named :op-end (moved-sent wm seat '(450 . 50))))
          "ARRANGE over the covered tile ended the carry")
      (is (drag-p (seat-drag seat)) "the carry is no longer running")
      (let ((sent (drop-sent wm seat '(450 . 50))))  ; over b, above the pin
        (is (equal '(share-h () b a c) (proxy-form wm))
            "the drop did not swap the two ordinary tiles")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat))))
      (is (eq base (presented-cell wm))))))

(test a-carry-over-a-pin-a-float-or-a-covered-tiles-place-outlines-its-target
  ;; EX-3, EX-6, EX-17, T10: the drop outlines draw the visible target only: a
  ;; pin above and a covered tile's place have no proposal and no hint outline,
  ;; while a float of the drag's cell is a visible target. The grabbed item's
  ;; outline stays in every row, and nothing outlives the drag.
  (with-drag-session
    (dolist (row (list (list :note "a pin"
                             :form '(share-h () a b)
                             :pinned (floats-in-box 'p)
                             :start '(100 . 300) :drop '(600 . 300)
                             :target nil :form-after '(share-h () a b))
                       (list :note "a base float"
                             :form '(share-h () a b)
                             :pinned nil
                             :floating (floats-in-box 'f)
                             :start '(100 . 300) :drop '(600 . 300)
                             :target 'f :form-after '(share-h () f b))
                       (list :note "a covered tile's place"
                             :form '(share-h () a b c)
                             :pinned (floats-in-box 'c)
                             :start '(100 . 300) :drop '(900 . 300)
                             :target nil :form-after '(share-h () a b c))))
      (destructuring-bind (&key note form pinned floating start drop
                                target form-after) row
        (let* ((wm (pinned-grab-wm :form form :pinned pinned :floating floating))
               (seat (first (wm-seats wm)))
               (target-window (and target (window-in wm target))))
          (setf (seat-pointer-position seat) start)
          (is (drag-p (grabbed wm seat #'drag-under-pointer)) "~A: no carry" note)
          (holding-alt seat t)
          (moved-sent wm seat drop)
          (is (drag-p (seat-drag seat)) "~A: the drag ended on its step" note)
          (if target-window
              (is-proposal (drag-proposal (seat-drag seat)) :swap target-window
                           nil target-window)
              (is-false (drag-proposal (seat-drag seat))
                        "~A: the drop named an unseen target" note))
          (let ((roles (drop-roles (desired-chrome-of wm))))
            (is (= 4 (count :grabbed roles))
                "~A: the grabbed window lost its outline" note)
            (is (= (if target-window 4 0) (count :hint roles))
                "~A: the hint outline did not match the visible target" note))
          (let ((sent (manage-after-posting wm (lambda () (drag-finish seat)))))
            (is (equal form-after (proxy-form wm)) "~A: the drop" note)
            (is (equal '((:op-end :seat)) (calls-named :op-end sent))
                "~A: the drop sent no op_end" note)
            (is (null (drop-roles (desired-chrome-of wm)))
                "~A: an outline outlived the drag" note)))))))

(test a-carry-released-after-a-summon-pad-in-the-same-drain-is-abandoned
  ;; VT-4, EX-6: DRAG-FINISH drops only when the cell stack is the one the last
  ;; render drew, so a summon that lands first in the same drain abandons the
  ;; stored Alt :swap drop, and the drag ends all the same, whatever pad that
  ;; render knew.
  (with-drag-session
    (dolist (rendered '(:no-pad :the-pad-hidden :another-pad))
      (let* ((wm (pinned-grab-wm))
             (seat (first (wm-seats wm)))
             (pad (ensure-pad "pad" wm))
             (b (window-in wm 'b))
             (before (proxy-form wm)))
        (ecase rendered
          (:no-pad)
          (:the-pad-hidden (summon-pad pad seat wm)
                           (setf (pad-shown-p wm) nil))
          (:another-pad (summon-pad (ensure-pad "other" wm) seat wm)))
        (let ((*wm* wm)) (manage-sent wm) (rendered wm))
        (setf (seat-pointer-position seat) '(100 . 300))  ; over a
        (is (drag-p (grabbed wm seat #'drag-under-pointer))
            "~A: fixture: no carry" rendered)
        (holding-alt seat t)
        (moved-sent wm seat *over-b*)
        (is (drag-p (seat-drag seat)) "~A: fixture: the drag ended on its step" rendered)
        (is-proposal (drag-proposal (seat-drag seat)) :swap b nil b)
        (is (member :hint (drop-roles (desired-chrome-of wm)))
            "~A: fixture: the drag drew no hint" rendered)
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
      (setf (seat-focus seat (pinned-cell wm)) pin)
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

(test a-pins-carry-ends-when-a-tile-beneath-goes-fullscreen
  (with-drag-session
    (let ((wm (pinned-grab-wm)))
      (is (eq :ended
              (drag-after wm #'drag-under-pointer
                          (lambda ()
                            (mark-in-cell (presented-cell wm) (window-in wm 'a)
                                          :fullscreen :on))))))))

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
;;; on the last used window under it that the cell still owns, and on the window the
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
      (after-events wm '((:press a 1000)) '((:release 1010)))
      (after-events wm (list (pressing (first (wm-seats wm)) *on-the-floats-title*))
                    '((:move 1 0)) '((:release 1050)))
      (is (equal '(a :open 1 0)
                 (after-events wm '((:press a 1100)) '((:release 1110))))))))

;;; Bar presses and holds (SL-040 PHASE-08)

(test a-tiles-title-takes-a-hold-and-carries-past-the-threshold
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (sent (press-bar wm (called wm 'b) 1000))
           (drag (seat-drag seat)))
      (is (equal '((:op-start-pointer :seat)) (calls-named :op-start-pointer sent))
          "a tile's title did not start a hold")
      (is-true (drag-p drag) "the title press left no drag")
      (when (drag-p drag)
        (is (eq :move (drag-kind drag)) "the hold is not a :move")
        (is-false (drag-past-threshold-p drag) "the hold started past the threshold")
        (is-false (wm-tile-drag-since-render-p wm)
                  "a hold below the threshold set the strip-rest flag")
        (manage-after-posting wm (lambda () (drag-step seat 0 0)))
        (is-false (drag-past-threshold-p (seat-drag seat))
                  "motion of nothing passed the threshold")
        (is-false (wm-tile-drag-since-render-p wm)
                  "a hold below the threshold set the flag on its step")
        (let ((sent (manage-after-posting wm (lambda () (drag-step seat 9 0)))))
          (is-true (drag-past-threshold-p (seat-drag seat))
                   "motion past the threshold did not carry the tile")
          (is-true (wm-tile-drag-since-render-p wm)
                   "a tile carry past the threshold left the strip-rest flag clear")
          (is (null (calls-named :op-end sent))
              "the tile carry ended on its first crossing step"))))))

(test a-tile-title-click-focuses-and-a-second-click-minimises-it
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (b (called wm 'b)))
      (is (eq 'a (focused-name wm)) "fixture: a is not focused")
      (press-bar wm b 1000)
      (let ((drag (seat-drag seat)))
        (is-true (drag-p drag) "the first press took no hold")
        (when (drag-p drag)
          (is-false (drag-past-threshold-p drag) "fixture: past the threshold")))
      (let ((sent (manage-after-posting wm (lambda () (drag-finish seat 1050)))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent))
            "the release of the first click sent no op end")
        (is (eq 'b (focused-name wm)) "the click did not focus b")
        (is-false (member 'b (suppressed-names (presented-cell wm)))
                  "the first click minimised b"))
      (press-bar wm b 1100)
      (is-true (drag-p (seat-drag seat)) "the second press took no hold")
      (manage-after-posting wm (lambda () (drag-finish seat 1150)))
      (is-true (member 'b (suppressed-names (presented-cell wm)))
               "the second click within the interval did not minimise b"))))

(test a-hold-on-a-folded-strip-released-below-the-threshold-restores-it
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () a (share-v () b c))
                              :focus '(a)))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (container (group-of wm 'b)))
      (minimise-item wm cell container)
      (manage-after-posting wm)
      (let ((*wm* wm)) (rendered wm))
      (is-true (and (member 'b (suppressed-names cell))
                    (member 'c (suppressed-names cell)))
               "fixture: the container is not folded")
      (let ((sent (press-bar wm container 1000))
            (drag (seat-drag seat)))
        (is (equal '((:op-start-pointer :seat))
                   (calls-named :op-start-pointer sent))
            "the folded strip did not start a hold")
        (is-true (drag-p drag) "the folded strip press left no drag")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "the hold is not a :move")
          (is-false (drag-past-threshold-p drag) "fixture: past the threshold")))
      (let ((sent (manage-after-posting wm (lambda () (drag-finish seat 1050)))))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent))
            "the release of the hold sent no op end")
        (is-false (or (member 'b (suppressed-names cell))
                      (member 'c (suppressed-names cell)))
                  "the click on the folded strip did not restore the container")))))

(test a-folded-floating-containers-strip-holds-the-whole-float
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm
                :floating '(((share-v () f g) (1/4 1/4 1/2 1/2) (:minimised :on)))
                :focus '(a)))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (container (child-item (first (cell-floating cell)))))
      (is-true (minimised-p (first (cell-floating cell)))
               "fixture: the floating container is not folded")
      (let ((sent (press-bar wm container 1000))
            (drag (seat-drag seat)))
        (is (equal '((:op-start-pointer :seat))
                   (calls-named :op-start-pointer sent))
            "the folded strip did not start a hold")
        (is-true (drag-p drag) "the strip press left no drag")
        (when (drag-p drag)
          (is (same-item-p container (drag-item drag))
              "the strip did not carry the floating container")
          (is-true (drag-floating-p drag)
                   "the floating container's carry is not floating"))))))

;;; A press with a modifier on a strip in a float

(defun fold-float-wm ()
  "A GRAB-READY-WM whose float shows f over the strip of a folded group of g and h,
a tile having the focus after f."
  (grab-ready-wm :floating '(((accordion () f (tabbed () g h)) (1/4 1/4 1/2 1/2)))
                 :focus '(f a)))

(defun float-entry-of-first (wm)
  "The bottom float of WM's cell."
  (first (cell-floating (presented-cell wm))))

(defun float-strip-point (wm name)
  "A point on the strip that stands for the container of WM's float holding the
window NAME, or for the float itself when it is minimised to its bar."
  (let* ((entry (float-entry-of-first wm))
         (float (child-item entry)))
    (bar-press-point (cell-plan (presented-cell wm))
                     (if (minimised-p entry)
                         float
                         (tree-container-of float (called wm name))))))

(test a-swap-on-a-strip-in-a-float-carries-the-float
  (with-titled-drag-session
    (let* ((wm (fold-float-wm))
           (seat (first (wm-seats wm))))
      (manage-after-posting wm (pressing seat (float-strip-point wm 'g)))
      (let ((drag (seat-drag seat)))
        (is-true (drag-p drag) "the strip press started no drag")
        (when (drag-p drag)
          (is (same-item-p (child-item (float-entry-of-first wm)) (drag-item drag))
              "the press did not carry the float")
          (is-true (drag-floating-p drag)))))))

(test a-resize-on-a-strip-in-a-float-moves-the-floats-edge
  (with-titled-drag-session
    (let* ((wm (fold-float-wm))
           (seat (first (wm-seats wm)))
           (point (float-strip-point wm 'g))
           (form (item-form (child-item (float-entry-of-first wm)))))
      (manage-after-posting wm (pressing seat point #'drag-resize))
      (is-true (drag-p (seat-drag seat)) "the strip press started no drag")
      (when (drag-p (seat-drag seat))
        (moved-sent wm seat (cons (+ (car point) 40) (+ (cdr point) 30)))
        (is (equalp (rect 1/4 1/4 1/2 11/20)
                    (child-box (float-entry-of-first wm)))
            "the box's bottom edge did not follow the pointer")
        (is (equal form (item-form (child-item (float-entry-of-first wm))))
            "a divider in the float moved"))))
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm
                :floating '(((share-v () f g) (1/4 1/4 1/2 1/2) (:minimised :on)))
                :focus '(a)))
           (seat (first (wm-seats wm)))
           (point (float-strip-point wm 'f)))
      (let ((sent (manage-after-posting wm (pressing seat point #'drag-resize))))
        (is (null (calls-named :op-start-pointer sent))
            "a minimised float was resized")
        (is (null (seat-drag seat))))
      (manage-after-posting wm (pressing seat point))
      (is-true (and (drag-p (seat-drag seat))
                    (same-item-p (child-item (float-entry-of-first wm))
                                 (drag-item (seat-drag seat))))
               "a swap did not carry the minimised float"))))

(test a-drag-on-a-strip-outlives-its-closed-caption-window
  (loop for command in (list #'drag-under-pointer #'drag-resize)
        do (with-titled-drag-session
             (let* ((wm (fold-float-wm))
                    (seat (first (wm-seats wm)))
                    (h (called wm 'h))
                    (dragged nil)
                    (sent (manage-after-posting
                           wm (closing-item (called wm 'g))
                           (pressing seat (float-strip-point wm 'g) command)
                           (lambda ()
                             (when (drag-p (seat-drag seat))
                               (setf dragged (drag-window (seat-drag seat))))))))
               (is (eq h dragged) "~S did not start on the open window" command)
               (is (null (calls-named :op-end sent)) "~S ended" command)
               (is-true (drag-p (seat-drag seat)) "~S did not run on" command)))))

(test a-title-press-of-a-window-in-a-floating-container-holds-that-window
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm
                :floating '(((share-h () f g) (1/4 1/4 1/2 1/2)))
                :focus '(f a)))
           (seat (first (wm-seats wm)))
           (f (called wm 'f)))
      (let ((sent (press-bar wm f 1000))
            (drag (seat-drag seat)))
        (is (equal '((:op-start-pointer :seat))
                   (calls-named :op-start-pointer sent))
            "a title inside a floating container did not start a hold")
        (is-true (drag-p drag) "the title press left no drag")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "the hold is not a :move")
          (is-false (drag-past-threshold-p drag) "fixture: past the threshold")
          (is (same-item-p f (drag-item drag))
              "the title press did not hold its own window alone")
          (is-false (drag-floating-p drag)
                    "a window inside a floating container carried floating"))))))

(test a-touch-interaction-on-a-bar-takes-no-hold
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (sent (press-bar wm (called wm 'f) 1000 :mouse nil)))
      (is (null (calls-named :op-start-pointer sent))
          "a touch press on a float's bar started an op")
      (is (null (seat-drag seat))
          "a touch press on a float's bar took a hold: ~S" (seat-drag seat))
      (is (eq 'f (focused-name wm))
          "a touch press on a float's bar did not focus it"))))

(test a-touch-after-a-left-press-with-right-held-takes-no-hold
  ;; River reports no interaction for a button pressed while another is held, so
  ;; the interaction here is a touch on the bar the left press was on.
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (right (button-code (parse-key "MouseRight"))))
      (chrome-button seat right t :surface '(0 . 0) 900)
      (let ((sent (press-bar wm (called wm 'f) 1000)))
        (is-false (seat-chrome-press seat)
                  "fixture: a left press with Right held recorded a chrome press")
        (is (null (calls-named :op-start-pointer sent))
            "a left press with Right held started an op")
        (is (null (seat-drag seat))
            "a left press with Right held took a hold")
        (is (eq 'f (focused-name wm))
            "the unmatched press did not follow the click path")))))

(test a-release-already-seen-finishes-the-click-at-the-press
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (sent (press-bar wm (called wm 'f) 1000 :released t)))
      (is (null (calls-named :op-start-pointer sent))
          "a press whose release was already seen started an op")
      (is (null (seat-drag seat))
          "a press whose release was already seen took a hold")
      (is (eq 'f (focused-name wm))
          "a press whose release was already seen did not focus at the press")
      (is-false (member 'f (suppressed-names (presented-cell wm)))
                "the release-seen click minimised the open float"))))

(test a-release-before-the-first-delta-ends-the-hold-as-a-click
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (left (button-code (parse-key "MouseLeft"))))
      (press-bar wm (called wm 'f) 1000)
      (is-true (drag-p (seat-drag seat)) "fixture: the press took no hold")
      (let* ((position (seat-pointer-position seat))
             (sent (manage-after-posting
                    wm
                    (lambda ()
                      (chrome-button seat left nil :surface position 1050))
                    (lambda () (drag-step seat 0 0)))))
        (is-false (drag-p (seat-drag seat))
                  "the drag outlived the release seen before its first delta")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent))
            "the release before the first delta sent no op end")
        (is (eq 'f (focused-name wm))
            "the click behaviour was not applied")))))

(test a-hold-whose-release-came-first-ends-at-the-instant-of-that-release
  ;; The release opens f, and presses on bars are ignored for 220 ms after it.
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *shaded-float*))
           (seat (first (wm-seats wm)))
           (left (button-code (parse-key "MouseLeft"))))
      (after-events wm '((:press f 1000))
                    (list (lambda ()
                            (chrome-button seat left nil :surface
                                           (seat-pointer-position seat) 2000))
                          '(:move 0 0)))
      (is (equal '(f :open 0 0) (after-events wm '((:press a 2220))))
          "a press within the interval of the release was not ignored")
      (is (equal '(a :open 0 0) (after-events wm '((:press a 2221))))))))

(test a-hold-consumes-the-chrome-press-and-its-end-retires-it
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (press-bar wm (called wm 'f) 1000)
      (is-true (drag-p (seat-drag seat)) "fixture: the press took no hold")
      (let ((press (seat-chrome-press seat)))
        (is-true press "the press recorded no chrome-press")
        (when press
          (is-true (chrome-press-consumed-p press)
                   "the hold did not consume the chrome-press")))
      (manage-after-posting wm (lambda () (drag-finish seat 1050)))
      (is-false (seat-chrome-press seat)
                "drag-finish left the chrome-press behind")))
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (press-bar wm (called wm 'f) 1000)
      (is-true (drag-p (seat-drag seat)) "fixture: the press took no hold")
      (manage-after-posting wm (lambda () (end-drag seat)))
      (is-false (seat-chrome-press seat)
                "end-drag left the chrome-press behind"))))

(test a-bindings-press-makes-alt-known-from-the-first-frame
  (loop for (modifiers held-p) in `((0 nil) (,(modifier-bits "Alt") t))
        do (with-drag-session
             (let* ((wm (grab-ready-wm))
                    (seat (first (wm-seats wm)))
                    (press (designator-with-modifiers (parse-key "Super+MouseLeft")
                                                      modifiers)))
               (manage-after-posting wm (press-work seat press #'drag-under-pointer))
               (is-true (drag-p (seat-drag seat)) "fixture: no carry")
               (is-true (logtest (modifier-bits "Alt") (seat-known seat))
                        "Alt is unknown at the first frame")
               (is (eq held-p (and (alt-held-p seat) t)))))))

(test a-bar-hold-watches-alt-from-its-own-sequence
  (let ((alt (modifier-bits "Alt")))
    (with-titled-drag-session
      (let* ((wm (grab-ready-wm :focus '(b)))
             (seat (first (wm-seats wm)))
             (a (called wm 'a))
             (b (called wm 'b)))
        (let ((sent (press-bar wm a 1000))
              (drag (seat-drag seat)))
          (is (equal '((:op-start-pointer :seat))
                     (calls-named :op-start-pointer sent))
              "a tile's title did not start a hold")
          (is-true (drag-p drag) "the title press left no drag")
          (is-true (logtest alt (seat-watched seat))
                   "the hold did not watch Alt in its own manage")
          (is-false (alt-held-p seat)
                    "Alt unwatched before the hold read as held at the first frame")
          (when (drag-p drag)
            (manage-after-posting
             wm
             (lambda () (modifiers-changed seat alt))
             (drag-step-to seat *over-b*))
            (let ((after (seat-drag seat)))
              (is-true (drag-p after) "the carry ended on the crossing delta")
              (when (drag-p after)
                (is-true (alt-held-p seat)
                         "Alt pressed during the hold was not known at the crossing")
                (is-proposal (drag-proposal after) :swap b nil b)))))))))

(test a-bar-hold-keeps-alt-a-mode-already-watches
  (let ((alt (modifier-bits "Alt")))
    (with-titled-drag-session
      (let* ((wm (grab-ready-wm :focus '(b)))
             (seat (first (wm-seats wm)))
             (a (called wm 'a)))
        (enter-mode seat '*test-alt-release-keymap*)
        (manage-after-posting wm)
        (modifiers-changed seat alt)
        (is-true (logtest alt (seat-known seat))
                 "fixture: the mode's watch did not make Alt known")
        (is-true (alt-held-p seat) "fixture: river's report of Alt did not read back")
        (let ((sent (press-bar wm a 1000))
              (drag (seat-drag seat)))
          (is (equal '((:op-start-pointer :seat))
                     (calls-named :op-start-pointer sent))
              "a tile's title did not start a hold")
          (is-true (drag-p drag) "the title press left no drag")
          (is-true (logtest alt (seat-known seat))
                   "the hold lost the Alt the mode already watched")
          (is-true (alt-held-p seat)
                   "the bar hold did not keep Alt as river last reported"))))))

;;; What loses a hold

(defun locking (wm)
  "What river's lock event has the mailbox run."
  (first (session-event-work wm #'rwm:river-window-manager-v1-session-locked)))

(test a-press-whose-focus-zooms-its-window-only-focuses
  ;; QUE-009: the plan shows no zoom until the press focuses the maximised float,
  ;; and a drag begun there would move a box nobody sees.
  (flet ((grab (command)
           (lambda (wm)
             (manage-after-posting
              wm (pressing (first (wm-seats wm)) *grab-point* command)))))
    (loop for (case . press)
            in (list (cons "its title" (lambda (wm) (press-bar wm (called wm 'f) 1000)))
                     (cons "a move" (grab #'drag-under-pointer))
                     (cons "a resize" (grab #'drag-resize)))
          do (with-titled-drag-session
               (let* ((wm (grab-ready-wm
                           :floating '((f (1/4 1/4 1/2 1/2) (:maximized :on)))))
                      (cell (presented-cell wm)))
                 (is-false (plan-zooms (cell-plan cell)) "fixture: a zoom is shown")
                 (let ((sent (funcall press wm)))
                   (is (null (calls-named :op-start-pointer sent))
                       "~A started a drag" case)
                   (is-false (seat-drag (first (wm-seats wm))) "~A left a drag" case)
                   (is (eq 'f (focused-name wm)) "~A did not focus f" case)
                   (is-true (plan-zooms (cell-plan cell)) "~A did not zoom f" case)))))))

(test a-bar-hold-refused-ends-the-click-at-the-press
  ;; SL-040 PHASE-08 EX-2: a refused grab-bar leaves no hold and no op start,
  ;; and the press follows the click path (focus at the press).
  (loop for case in '(:locked :seat-drag :slot-ending :stale :zoom :moving-strip)
        do (with-titled-drag-session
             (with-clock (motion-instant now 1000)
               (multiple-value-bind (wm seat expected-focus expected-slot press)
                   (ecase case
                     (:locked
                      (let* ((wm (grab-ready-wm))
                             (seat (first (wm-seats wm))))
                        (manage-after-posting wm (locking wm))
                        (is-true (wm-locked-p wm) "fixture: the WM is not locked")
                        (values wm seat nil nil
                                (lambda () (press-bar wm (called wm 'b) 1000)))))
                     (:seat-drag
                      (let* ((wm (grab-ready-wm))
                             (seat (first (wm-seats wm)))
                             (b (called wm 'b)))
                        (grabbed wm seat)
                        (is-true (drag-p (seat-drag seat)) "fixture: the seat holds no drag")
                        (values wm seat 'b :ending
                                (lambda () (press-bar wm b 1000)))))
                     (:slot-ending
                      (let* ((wm (grab-ready-wm))
                             (seat (first (wm-seats wm)))
                             (b (called wm 'b)))
                        (is (eq 'a (focused-name wm)) "fixture: a is not focused")
                        (values wm seat 'b :ending
                                (lambda ()
                                  (let ((ending-before nil))
                                    (let ((sent (manage-after-posting
                                                 wm
                                                 (lambda ()
                                                   (drag-step seat 5 5)
                                                   (setf ending-before
                                                         (eq :ending (seat-drag seat))))
                                                 (bar-press wm b 1000))))
                                      (is-true ending-before
                                               "fixture: the slot is not :ending before the press")
                                      sent))))))
                     (:stale
                      (let* ((wm (grab-ready-wm))
                             (seat (first (wm-seats wm)))
                             (cell (presented-cell wm))
                             (b (called wm 'b)))
                        (edit-tree cell (lambda (tree) (tree-set-rule tree :root 'share-v)))
                        (is-false (orrery.wm::cell-plan-current-p wm cell)
                                  "fixture: the stored plan is still current")
                        (values wm seat 'b nil
                                (lambda () (press-bar wm b 1000)))))
                     (:zoom
                      (let* ((wm (grab-ready-wm
                                  :floating '((f (0 0 1/2 1/4))
                                              (g (1/2 0 1/2 1/4)))
                                  :focus '(a f)))
                             (seat (first (wm-seats wm)))
                             (cell (presented-cell wm))
                             (a (called wm 'a))
                             (g (called wm 'g)))
                        (mark-in-cell cell a :maximized :on)
                        (manage-after-posting wm)
                        (let ((*wm* wm)) (rendered wm))
                        (is-true (plan-zooms (cell-plan cell))
                                 "fixture: the plan shows no zoom")
                        (is (eq 'f (focused-name wm)) "fixture: f is not focused")
                        (values wm seat 'g nil
                                (lambda () (press-bar wm g 1000)))))
                     (:moving-strip
                      (let* ((wm (grab-ready-wm
                                  :form `(run-h ,(slide-params) a b c d)
                                  :focus '(a)))
                             (seat (first (wm-seats wm)))
                             (cell (presented-cell wm)))
                        (manage-after-posting
                         wm (lambda () (user-focus seat (window-in wm 'd) wm)))
                        (let ((*wm* wm)) (rendered wm))
                        (setf now 1050)
                        (let ((*wm* wm)) (rendered wm))
                        (is (plusp (orrery.wm::cell-offset wm cell))
                            "fixture: the strip is not moving")
                        (is (eq 'd (focused-name wm)) "fixture: d is not focused")
                        (values wm seat 'b nil
                                (lambda () (press-bar wm (called wm 'b) 1000))))))
                 (let ((sent (funcall press))
                       (drag (seat-drag seat)))
                   (is (null (calls-named :op-start-pointer sent))
                       "~S: a refused bar hold sent an op start" case)
                   (is-false (drag-p drag)
                             "~S: a refused bar hold left a drag: ~S" case drag)
                   (is (eq expected-slot drag)
                       "~S: the refused press left ~S, not ~S" case drag expected-slot)
                   (when expected-focus
                     (is (eq expected-focus (focused-name wm))
                         "~S: the click did not focus ~S: ~S" case expected-focus
                         (focused-name wm)))))))))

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
        (move-window-to-cell wm seat f (cell-of wm other) (cell-of wm home))
        (move-window-to-cell wm seat f (cell-of wm home) (cell-of wm other))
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
    (let ((cell (cell-of wm (second (context-sequence wm))))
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
    (let ((pins (pinned-cell wm))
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

;;; The carry (SL-040 PHASE-05): one :move from grab to drop

(test propose-drops-drag-proposed-alt-toggles-the-proposal-mid-carry
  ;; GRAB-READY-WM is 1000x600 share-h: a (0 0 500 600), b (500 0 500 600).
  ;; Carry a, grabbed at *GRAB-POINT* (450 . 300) in a, to (550 . 300) in b's
  ;; left third: :beside b on the :left, hint a's left tile (0 0 500 600).
  ;; With Alt held the same point is :swap b, hint b's tile (500 0 500 600).
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (b (window-in wm 'b))
           (over-b-left '(550 . 300)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat over-b-left)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the carry ended")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "the carry is not a :move")
          (is-proposal (drag-proposal drag) :beside b :left b)
          (is (equal '(0 0 500 600)
                     (let ((hint (drag-hint drag)))
                       (and hint (rect-form hint))))
              "the beside hint is not where a lands")))
      (holding-alt seat t)
      (manage-after-posting wm)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the carry ended")
        (when (drag-p drag)
          (is-proposal (drag-proposal drag) :swap b nil b)
          (is (equal '(500 0 500 600)
                     (let ((hint (drag-hint drag)))
                       (and hint (rect-form hint))))
              "the swap hint is not b's tile")))
      (holding-alt seat nil)
      (manage-after-posting wm)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the carry ended")
        (when (drag-p drag)
          (is-proposal (drag-proposal drag) :beside b :left b)
          (is (equal '(0 0 500 600)
                     (let ((hint (drag-hint drag)))
                       (and hint (rect-form hint))))
              "Alt up did not restore the beside proposal and hint"))))))

(test propose-drops-stored-swap-drops-when-alt-changes-in-the-release-batch
  ;; Carry a from *GRAB-POINT* (in a) to *OVER-B* (900 . 300, b's right third)
  ;; with Alt held: the stored proposal is :swap b. In the release batch Alt
  ;; goes up and the pointer returns to *GRAB-POINT* over a before the release;
  ;; the drop still applies the stored :swap, leaving share-h b a.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (b (window-in wm 'b)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (holding-alt seat t)
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :swap b nil b)
      (let ((sent (drop-sent wm seat *grab-point*
                             (lambda () (holding-alt seat nil)))))
        (is (equal '(share-h () b a) (proxy-form wm))
            "the drop did not apply the stored :swap")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test propose-drops-release-guards-refuse-the-drop-and-end-the-drag
  ;; Each case has a stored placing proposal and breaks one release guard in
  ;; the release batch: the drop is abandoned and the drag still ends.
  ;; 1. A closed target. share-h a b c is 333 wide a tile each, c x 667..1000;
  ;; carry a from (100 . 300) to (900 . 300) in c's right third -> :beside c
  ;; :right. Closing c and releasing leaves share-h a b, not b a.
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () a b c)))
           (seat (first (wm-seats wm)))
           (c (window-in wm 'c))
           (over-c '(900 . 300)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat over-c)
      (is-proposal (drag-proposal (seat-drag seat)) :beside c :right c)
      (let ((sent (drop-sent wm seat over-c (closing-item c))))
        (is (equal '(share-h () a b) (proxy-form wm))
            "a drop landed on a closed target")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat))))))
  ;; 2. A stale plan: the root rule becomes share-v in the release batch, ahead
  ;; of the release, so the stored plan (share-h a|b) no longer describes the
  ;; cell. Refused, the tree is share-v a b, not share-v b a.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (b (window-in wm 'b)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :beside b :right b)
      (let ((sent (drop-sent wm seat *over-b*
                             (lambda ()
                               (edit-tree cell
                                          (lambda (tree)
                                            (tree-set-rule tree :root 'share-v)))))))
        (is (equal '(share-v () a b) (proxy-form wm))
            "a drop applied against a stale plan")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat))))))
  ;; 3. An unrendered display: an empty pad is summoned in the release batch,
  ;; after the last render, so display-as-rendered-p is false. Refused, the
  ;; tree stays share-h a b.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (b (window-in wm 'b))
           (pad (ensure-pad "pad" wm)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :beside b :right b)
      (let ((sent (drop-sent wm seat *over-b*
                             (lambda () (summon-pad pad seat wm)))))
        (is (equal '(share-h () a b) (proxy-form wm))
            "a drop landed on a display that was not rendered")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

(test write-carried-boxes-live-box-takes-its-final-motion-at-release
  ;; *MIDDLE-FLOAT* is (1/4 1/4 1/2 1/2) = (250 150 500 300); *GRAB-POINT*
  ;; (450 . 300) is inside f, so drag-under-pointer carries the whole float.
  ;; With Alt up its stored proposal is :box and a hint is NIL. In the release
  ;; batch the pointer takes its final motion to (550 . 350), total (100 . 50):
  ;; the step alone writes no box, and the release writes (350 200 500 300).
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (f (window-in wm 'f))
           (start-box (floating-box cell f))
           (box-before-release nil))
      (let ((drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "fixture: the float grab left no running carry")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "the float grab is not a :move")
          (is-proposal (drag-proposal drag) :box nil nil nil)
          (is-false (drag-hint drag) "a live box stored a hint")
          (let ((sent (manage-after-posting
                       wm
                       (drag-step-to seat '(550 . 350))
                       (lambda () (setf box-before-release (floating-box cell f)))
                       (lambda () (drag-finish seat)))))
            (is (equalp start-box box-before-release)
                "the step wrote the float's box")
            (is (equal '(350 200 500 300)
                       (placement-form (float-placement wm 'f)))
                "the release did not write the box from the total motion")
            (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
            (is (eq :ending (seat-drag seat)))))))))

(test drag-proposed-a-float-title-press-stores-box-before-the-crossing-drain
  ;; RV-264 F-11. A title press on f at (400 . 140) starts its own manage; the
  ;; drag is below the threshold, so propose-drops stores (proposal :box) with
  ;; NIL hint. The crossing delta to (500 . 190) and the release then share the
  ;; next drain with no frame between: the float lands at the pointer, f's box
  ;; (250 150 500 300) moved by (100 50) to (350 200 500 300).
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (title-press-sent wm 'f *on-the-floats-title*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the title press left no running carry")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "the title press is not a :move")
          (is-false (drag-past-threshold-p drag)
                    "fixture: the press passed the threshold")
          (is-proposal (drag-proposal drag) :box nil nil nil)
          (is-false (drag-hint drag) "a hold stored a hint")
          (let ((sent (drop-sent wm seat '(500 . 190))))
            (is (equal '(350 200 500 300)
                       (placement-form (float-placement wm 'f)))
                "the float did not land at the pointer")
            (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
            (is (eq :ending (seat-drag seat)))))))))

(test propose-drops-sets-wm-tile-drag-since-render-p-past-the-threshold-not-below
  ;; A whole-float carry of *MIDDLE-FLOAT* grabbed at *GRAB-POINT* is past its
  ;; threshold. Clearing the flag and managing with Alt held makes it a tile
  ;; drag, so propose-drops sets the strip-rest flag even with no proposal.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (let ((drag (a-move-drag wm seat)))
        (is (drag-p drag) "fixture: no carry")
        (when (drag-p drag)
          (is-true (drag-past-threshold-p drag) "fixture: below the threshold")
          (setf (wm-tile-drag-since-render-p wm) nil)
          (holding-alt seat t)
          (manage-after-posting wm)
          (is-true (wm-tile-drag-since-render-p wm)
                   "Alt on a past-threshold carry did not set the flag")))))
  ;; Below the threshold a float title press is still a hold: Alt held leaves
  ;; the flag clear.
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (title-press-sent wm 'f *on-the-floats-title*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: no hold")
        (when (drag-p drag)
          (is-false (drag-past-threshold-p drag) "fixture: past the threshold")
          (setf (wm-tile-drag-since-render-p wm) nil)
          (holding-alt seat t)
          (manage-after-posting wm)
          (is-false (wm-tile-drag-since-render-p wm)
                    "a hold below the threshold set the flag"))))))

(test write-carried-boxes-propose-drops-manage-order-arrange-then-settle
  ;; 1. The proposal is computed against the plan ARRANGE stores in this
  ;; sequence. Carry a in share-h a|b; in the drain edit the root rule to
  ;; share-v (a top, b bottom: a (0 0 1000 300), b (0 300 1000 300)) and move
  ;; the pointer to (250 . 400) in b's top band. The old plan had that point in
  ;; a (no proposal); the new stored plan gives :beside b :top.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (b (window-in wm 'b))
           (point '(250 . 400)))
      (let ((drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "fixture: no carry")
        (when (drag-p drag)
          (manage-after-posting
           wm
           (lambda ()
             (edit-tree cell (lambda (tree) (tree-set-rule tree :root 'share-v))))
           (drag-step-to seat point))
          (is (equal '(share-v () a b) (proxy-form wm))
              "fixture: ARRANGE did not store the edited rule")
          (let ((after (seat-drag seat)))
            (is (drag-p after) "fixture: the carry ended on the edit")
            (when (drag-p after)
              (is-proposal (drag-proposal after) :beside b :top b)))))))
  ;; 2. A whole float's box is written before ARRANGE: f starts (250 150 500
  ;; 300), steps to (550 . 350), motion (100 . 50), and this manage's stored
  ;; cell plan already shows (350 200 500 300); propose-drops then stores :box.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (cell (presented-cell wm))
           (f (window-in wm 'f)))
      (let ((drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "fixture: no carry")
        (when (drag-p drag)
          (manage-after-posting wm (drag-step-to seat '(550 . 350)))
          (is (equal '(350 200 500 300)
                     (window-form (cell-plan cell) f))
              "write-carried-boxes did not run before ARRANGE")
          (let ((after (seat-drag seat)))
            (is (drag-p after) "fixture: the carry ended on the step")
            (when (drag-p after)
              (is-proposal (drag-proposal after) :box nil nil nil)))))))
  ;; 3. propose-drops runs after settle-drags: hide the float tier in the drain
  ;; so the drag is not live, clear the flag, and hold Alt (a tile drag past its
  ;; threshold). settle-drags ends the drag before propose-drops sees it, so
  ;; the flag stays clear; proposing first would have set it.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm))))
      (let ((drag (grabbed wm seat #'drag-under-pointer)))
        (is (drag-p drag) "fixture: no carry")
        (when (drag-p drag)
          (setf (wm-tile-drag-since-render-p wm) nil)
          (let ((sent (manage-after-posting
                       wm
                       (lambda () (holding-alt seat t))
                       (lambda () (setf (tier-shown-p :floats wm) nil)))))
            (is (equal '((:op-end :seat)) (calls-named :op-end sent))
                "settle-drags did not end the hide's drag")
            (is (eq :ending (seat-drag seat)))
            (is-false (wm-tile-drag-since-render-p wm)
                      "propose-drops saw a drag settle-drags had ended")))))))

(test wm-tile-drag-since-render-p-alt-grab-and-nothing-before-arrange
  ;; 1. EX-5: a Super+Alt+MouseLeft grab of the whole float f (its box
  ;; (250 150 500 300), *GRAB-POINT* inside it) started and released in one
  ;; drain latches wm-tile-drag-since-render-p at the grab from the press's
  ;; own Alt bits, before any proposal exists.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (f (window-in wm 'f))
           (press (designator-with-modifiers (parse-key "Super+MouseLeft")
                                             (modifier-bits "Alt")))
           (at-grab nil)
           (captured nil))
      (is-true (logtest (modifier-bits "Alt") (button-modifiers press))
               "fixture: the press has no Alt")
      (let ((sent (manage-after-posting
                   wm
                   (press-work seat press #'drag-under-pointer)
                   (lambda () (setf at-grab (wm-tile-drag-since-render-p wm)
                                    captured (seat-drag seat)))
                   (lambda () (drag-finish seat)))))
        (is (drag-p captured) "fixture: the grab started no drag")
        (when (drag-p captured)
          (is (eq :move (drag-kind captured)) "the float grab is not a :move")
          (is-true (drag-floating-p captured) "the float grab is not a whole float")
          (is (same-item-p f (drag-item captured)) "the carry is not the whole float"))
        (is-true at-grab "the grab-time Alt did not latch the strip-rest flag")
        (is-true (wm-tile-drag-since-render-p wm) "the flag did not outlive the release")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat))))))
  ;; 2. EX-15: a tile carry of a starts at (100 . 300), steps to *OVER-B*
  ;; (900 . 300) and releases all in one drain, before any ARRANGE has stored a
  ;; plan for it: no proposal or hint is stored and the tree stays share-h a b.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (first (wm-seats wm)))
           (before (proxy-form wm))
           (at-release nil))
      (setf (seat-pointer-position seat) '(100 . 300))
      (let ((sent (manage-after-posting
                   wm
                   (press-work seat *grab-button* #'drag-under-pointer)
                   (drag-step-to seat *over-b*)
                   (lambda () (setf at-release (seat-drag seat)))
                   (lambda () (drag-finish seat)))))
        (is (drag-p at-release) "fixture: the press started no drag")
        (is-false (drag-proposal at-release)
                  "a proposal was stored before any ARRANGE")
        (is-false (drag-hint at-release)
                  "a hint was stored before any ARRANGE")
        (is (equal before (proxy-form wm))
            "a drop before any ARRANGE changed the tree")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))))))

;;; SL-040 PHASE-05 Part B: the WM carry, VT-2 rows B9-B16.

(defun drop-chrome-items (items role)
  "The (:drop ROLE edge) items of ITEMS."
  (remove-if-not (lambda (item)
                   (let ((key (chrome-item-key item)))
                     (and (eq :drop (chrome-key-kind key))
                          (eq role (second key)))))
                 items))

(defun tier-chrome-for (wm cell layer)
  "The flat chrome of WM's drawn tier of CELL and LAYER, or NIL when there is none."
  (loop for tier in (wm-tiers wm)
        for chrome in (tier-chromes-of wm)
        when (and (eq cell (tier-cell tier))
                  (eq layer (tier-layer tier)))
          return chrome))

(test propose-drops-a-pad-window-over-a-tile-with-floats-hidden-refuses-the-drop
  ;; Base share-h a|b is 500 wide each in a 1000x600 area; a is (0 0 500 600),
  ;; b (500 0 500 600). The pad floats w in *FLOAT-BOX*, (250 150 500 300),
  ;; covering x 250..750. Hiding the base's :floats layer leaves :tiled as
  ;; the cell's topmost drawn layer, so the pad tier above is in ABOVE.
  ;; Carry a from (100 . 300) (a's left, outside w) to (600 . 300), inside
  ;; both b's tile and the pad window w. The base plan alone would put a
  ;; :beside b :left; the pad tier above shows the point, so the drop is
  ;; refused: both proposal and hint are NIL.
  (with-drag-session
    (destructuring-bind (a b w) (adopted-windows :a :b :w)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a b)
                              :focus (list a)
                              :pinned '()
                              :pads (floats-in-box w)
                              :area '(0 0 1000 600)))
             (seat (wm-seat wm))
             (pad (find-context wm "pad"))
             (point '(600 . 300)))
        (summon-pad pad seat wm)
        (setf (tier-shown-p :floats wm) nil)
        (let ((*wm* wm))
          (manage-sent wm)
          (rendered wm))
        (setf (seat-pointer-position seat) '(100 . 300))
        (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
        (moved-sent wm seat point)
        (let ((drag (seat-drag seat)))
          (is (drag-p drag) "fixture: the carry ended on its step")
          (when (drag-p drag)
            (is (eq :move (drag-kind drag)) "the carry is not a :move")
            (is-false (drag-proposal drag)
                      "the pad tier above did not refuse the drop (ABOVE)")
            (is-false (drag-hint drag)
                      "the refused drop stored a hint")))))))

(test a-placing-drop-leaves-focus-history-and-selection-alone
  ;; EX-14. share-h a (share-v b c) in 1000x600: a is (0 0 500 600), b is
  ;; (500 0 500 300), c is (500 300 500 300). Focus c and select its parent
  ;; share-v, then grab a at (100 . 100) (a's tile), giving a the focus and
  ;; raising it in the history. Carry a to (900 . 150), in b's right third:
  ;; :beside b :right. Compare focus, history and selection before and after
  ;; the placing release; only the tree changes.
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () a (share-v () b c))
                              :focus '(c)))
           (seat (wm-seat wm))
           (cell (presented-cell wm))
           (a (window-in wm 'a)))
      (run-command-as wm seat #'select-parent)
      (is-true (seat-selection seat) "fixture: nothing selected")
      (setf (seat-pointer-position seat) '(100 . 100))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat '(900 . 150))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the carry ended on its step")
        (when (drag-p drag)
          (is-proposal (drag-proposal drag) :beside (window-in wm 'b) :right
                       (window-in wm 'b))))
      (let ((focus-before (primary-focus wm))
            (history-before (seat-history-names seat cell))
            (selection-before (seat-selection seat))
            (form-before (proxy-form wm)))
        (is (eq a focus-before) "fixture: the grab did not focus the carried a")
        (let ((sent (manage-after-posting wm (lambda () (drag-finish seat)))))
          (is (not (equal form-before (proxy-form wm)))
              "fixture: the placing drop did not apply")
          (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
          (is (eq focus-before (primary-focus wm))
              "the drop moved the focus off the carried window")
          (is (equal history-before (seat-history-names seat cell))
              "the drop changed the focus history")
          (is (eq selection-before (seat-selection seat))
              "the drop forced the selection instead of leaving its resolver"))))))

(test store-collections-mints-ids-for-a-stored-drops-new-containers
  ;; EX-18. share-h a b (500 wide each); plain float p in *FLOAT-BOX*,
  ;; (250 150 500 300). Carry a from (100 . 300) to (400 . 300), inside p:
  ;; its nearest edge is :left, so a drops :beside p :left, lifting the
  ;; plain float into a new share-h container (a p) in FLOATING. That
  ;; container exists only in the hint preview with no id; `dropped` finds
  ;; it by eq. Once stored, edit-floating mints its id.
  (with-drag-session
    (let* ((wm (grab-ready-wm :form '(share-h () a b)
                              :floating '((p (1/4 1/4 1/2 1/2)))
                              :focus '(a)))
           (seat (wm-seat wm))
           (cell (presented-cell wm))
           (p (window-in wm 'p))
           (point '(400 . 300)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat point)
      (let* ((drag (seat-drag seat))
             (proposal (and (drag-p drag) (drag-proposal drag))))
        (is (drag-p drag) "fixture: the carry ended on its step")
        (is-proposal proposal :beside p :left p)
        (when proposal
          (multiple-value-bind (preview-tree preview-floating applied-p)
              (dropped (cell-tree cell) (cell-floating cell) (drag-item drag)
                       proposal)
            (is-true applied-p "fixture: the preview drop was refused")
            (let ((new (child-item (first preview-floating))))
              (is (container-p new) "fixture: the drop created no container")
              (is-false (container-id new)
                        "dropped minted an id in the hint's preview")
              (is (eq new (resolved-item preview-tree preview-floating new))
                  "the preview-only container was not found by eq")))))
      (let ((sent (drop-sent wm seat point)))
        (is (equal '((:op-end :seat)) (calls-named :op-end sent)))
        (is (eq :ending (seat-drag seat)))
        (let* ((entry (first (cell-floating cell)))
               (stored (and entry (child-item entry))))
          (is-true stored "the stored drop left no floating container")
          (when stored
            (is-true (container-id stored)
                     "the stored drop's new container has no id")
            (is (equal '(share-h () a p)
                       (named-by-proxy (cell-windows cell) (item-form stored)))
                "the stored container is not a beside a p")))))))

(test propose-drops-renders-the-stored-hint-in-the-drawn-chrome
  ;; Tile carry of a in share-h a|b (500 each, 1000x600) from *GRAB-POINT* to
  ;; *OVER-B* (900 . 300), b's right third: :beside b :right, so the hint is
  ;; the right half (500 0 500 600). One render with strips at rest draws the
  ;; desired chrome's (:drop :hint ...) strips as a frame whose envelope is
  ;; the stored drag-hint box.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat *over-b*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the carry ended on its step")
        (when (drag-p drag)
          (is (equal '(500 0 500 600)
                     (let ((hint (drag-hint drag)))
                       (and hint (rect-form hint))))
              "fixture: the stored hint is not a's right half")))
      (let ((*wm* wm))
        (rendered wm))
      (is (zerop (orrery.wm::cell-offset wm cell))
          "fixture: the strip is not at rest")
      (let* ((drag (seat-drag seat))
             (hint (and (drag-p drag) (drag-hint drag)))
             (hint-items (drop-chrome-items (desired-chrome-of wm) :hint)))
        (is-true hint "fixture: no stored hint")
        (is-true hint-items "the desired chrome has no (:drop :hint ...) items")
        (when (and hint hint-items)
          (destructuring-bind (x y width height) (rect-form hint)
            (flet ((item-left (item) (second (chrome-item-origin item)))
                   (item-top (item) (third (chrome-item-origin item)))
                   (item-right (item)
                     (+ (second (chrome-item-origin item))
                        (chrome-item-width item)))
                   (item-bottom (item)
                     (+ (third (chrome-item-origin item))
                        (chrome-item-height item))))
              (is (equal (list x y (+ x width) (+ y height))
                         (list (reduce #'min hint-items :key #'item-left)
                               (reduce #'min hint-items :key #'item-top)
                               (reduce #'max hint-items :key #'item-right)
                               (reduce #'max hint-items :key #'item-bottom)))
                  "the (:drop :hint ...) items do not frame drag-hint"))))))))

(test a-carry-under-a-zoomed-float-runs-on-and-a-whole-float-returns-to-the-live-box
  ;; DEC-389. 1. Tile carry under a zoomed float: base share-h a|b, float f
  ;; in *FLOAT-BOX* (250 150 500 300). Grab a at (100 . 300), then in one
  ;; manage maximize f and step to (550 . 300). The zoomed float is drawn
  ;; over the tiles; the placing :move stores NIL/NIL and runs on.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (manage-after-posting
       wm
       (lambda ()
         (mark-in-cell cell (window-in wm 'f) :maximized :on)
         (take-focus seat (window-in wm 'f) wm))
       (drag-step-to seat '(550 . 300)))
      (is-true (zoomed-float-drawn-p (wm-tiers wm))
               "fixture: no zoomed float is drawn")
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "settle-drags ended a placing :move under the zoom")
        (when (drag-p drag)
          (is-false (drag-proposal drag)
                    "a placing :move under the zoom stored a proposal")
          (is-false (drag-hint drag)
                    "a placing :move under the zoom stored a hint")))))
  ;; 2. Whole float carry returns by Alt up. Floats f (*FLOAT-BOX*) and g
  ;; (100 60 200 120); focus f, so *GRAB-POINT* (450 . 300) grabs f. With
  ;; Alt held and g maximized the carry is placing at the start box. Alt up
  ;; makes it the live box: total motion (100 . 50) writes f to
  ;; (350 200 500 300).
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating '((f (1/4 1/4 1/2 1/2))
                                          (g (1/10 1/10 1/5 1/5)))
                              :focus '(f a)))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no float carry")
      (holding-alt seat t)
      (manage-after-posting
       wm
       (lambda ()
         (mark-in-cell cell (window-in wm 'g) :maximized :on)
         (take-focus seat (window-in wm 'g) wm))
       (drag-step-to seat '(550 . 350)))
      (is-true (zoomed-float-drawn-p (wm-tiers wm))
               "fixture: no zoomed float is drawn")
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "the whole-float carry ended under the zoom")
        (when (drag-p drag)
          (is-false (drag-proposal drag) "placing under the zoom stored a proposal")
          (is-false (drag-hint drag) "placing under the zoom stored a hint")))
      (is (equal '(250 150 500 300)
                 (rect-form (placement-rect (float-placement wm 'f))))
          "placing under the zoom moved the carried float")
      (manage-after-posting wm (lambda () (holding-alt seat nil)))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "Alt up ended the whole-float carry")
        (when (drag-p drag)
          (is-proposal (drag-proposal drag) :box nil nil nil)
          (is-false (drag-hint drag) "the live box stored a hint")))
      (is (equal '(350 200 500 300)
                 (rect-form (placement-rect (float-placement wm 'f))))
          "Alt up did not move the float by its total motion")
      (is (equalp (rect 7/20 1/3 1/2 1/2)
                  (floating-box cell (window-in wm 'f)))
          "Alt up did not write the moved box through edit-floating")))
  ;; 3. Whole float carry returns by a flip. Flip f to the tree destination
  ;; before the zoom (drag-resize press while :move runs), then maximize g
  ;; and step to (550 . 350): placing under the zoom keeps the start box.
  ;; A second drag-resize press flips f back to floating with Alt up, the
  ;; live box, and writes (350 200 500 300) from the total motion.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating '((f (1/4 1/4 1/2 1/2))
                                          (g (1/10 1/10 1/5 1/5)))
                              :focus '(f a)))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no float carry")
      (manage-after-posting wm (press-work seat *grab-button* #'drag-resize))
      (is-false (drag-floating-p (seat-drag seat))
                "fixture: the first flip did not choose the tree destination")
      (manage-after-posting
       wm
       (lambda ()
         (mark-in-cell cell (window-in wm 'g) :maximized :on)
         (take-focus seat (window-in wm 'g) wm))
       (drag-step-to seat '(550 . 350)))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "placing under the zoom ended the flipped carry")
        (when (drag-p drag)
          (is-false (drag-proposal drag) "placing under the zoom stored a proposal")
          (is-false (drag-hint drag) "placing under the zoom stored a hint")))
      (is (equal '(250 150 500 300)
                 (rect-form (placement-rect (float-placement wm 'f))))
          "placing under the zoom moved the flipped float")
      (manage-after-posting wm (press-work seat *grab-button* #'drag-resize))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "the flip back ended the carry")
        (when (drag-p drag)
          (is-true (drag-floating-p drag) "the flip did not restore floating-p")
          (is-proposal (drag-proposal drag) :box nil nil nil)
          (is-false (drag-hint drag) "the live box stored a hint")))
      (is (equal '(350 200 500 300)
                 (rect-form (placement-rect (float-placement wm 'f))))
          "the flip back to the live box did not write the moved box")))
  ;; 4. A :resize still ends under a zoomed float: grab a's right edge at
  ;; (450 . 50) (above f's box), then maximize f; settle-drags ends it.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (setf (seat-pointer-position seat) '(450 . 50))
      (is (drag-p (grabbed wm seat #'drag-resize)) "fixture: no resize drag")
      (is (eq :resize (drag-kind (seat-drag seat))) "fixture: not a resize")
      (let ((sent (manage-after-posting
                   wm
                   (lambda ()
                     (mark-in-cell cell (window-in wm 'f) :maximized :on)
                     (take-focus seat (window-in wm 'f) wm)))))
        (is-true (zoomed-float-drawn-p (wm-tiers wm))
                 "fixture: no zoomed float is drawn")
        (is (equal '((:op-end :seat)) (calls-named :op-end sent))
            "a :resize did not end under the zoomed float")
        (is (eq :ending (seat-drag seat)))))))

(defun carried-to-b (&key floating flipped held)
  "The operation of the proposal stored, then the tree and the names that float after
the drop, when what is under *GRAB-POINT* is carried over b with the modifiers HELD, by
name. FLOATING is as for GRAB-READY-WM; FLIPPED presses DRAG-RESIZE first."
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating floating))
           (seat (wm-seat wm)))
      (grabbed wm seat #'drag-under-pointer)
      (when flipped
        (manage-after-posting wm (press-work seat *grab-button* #'drag-resize)))
      (dolist (name held) (holding seat name))
      (moved-sent wm seat *over-b*)
      (let ((proposal (drag-proposal (seat-drag seat))))
        (drop-sent wm seat *over-b*)
        (list (and proposal (proposal-operation proposal))
              (proxy-form wm)
              (mapcar #'window-proxy
                      (floating-windows (cell-floating (presented-cell wm)))))))))

(test shift-held-during-a-carry-inverts-its-destination
  (is (equal '(:float (share-h () b) (a)) (carried-to-b :held '("Shift")))
      "a tile did not float")
  (is (equal '(:beside (share-h () a b f) ())
             (carried-to-b :floating *middle-float* :held '("Shift")))
      "a float was not placed")
  (is (equal '(:beside (share-h () b a) ()) (carried-to-b :flipped t :held '("Shift")))
      "Shift did not invert a destination Super+MouseRight had flipped"))

(test alt-swaps-whether-or-not-shift-is-held
  (dolist (floating (list '() *middle-float*))
    (let ((swapped (carried-to-b :floating floating :held '("Alt"))))
      (is (eq :swap (first swapped)) "fixture: Alt did not swap")
      (is (equal swapped (carried-to-b :floating floating :held '("Alt" "Shift")))))))

(test a-float-waits-where-it-was-while-shift-is-held-and-follows-again-after
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (wm-seat wm)))
      (flet ((box () (rect-form (placement-rect (float-placement wm 'f)))))
        (grabbed wm seat #'drag-under-pointer)
        (moved-sent wm seat '(550 . 350))
        (is (equal '(350 200 500 300) (box)) "fixture: the float did not follow")
        (manage-after-posting wm (lambda () (holding seat "Shift")))
        (is (equal '(250 150 500 300) (box)) "the float is not back where it was")
        (manage-after-posting wm (lambda () (holding seat "Shift" nil)))
        (is (equal '(350 200 500 300) (box)) "the float did not follow again")
        (drop-sent wm seat '(550 . 350))
        (is (equal '(350 200 500 300) (box)) "the drop did not keep the box")))))

(test a-grab-with-shift-held-is-inverted-from-its-first-frame
  ;; The strips rest from the grab itself only when the carry acts on the tiles.
  (loop for (floating tile-drag-p) in `((() nil) (,*middle-float* t))
        do (with-drag-session
             (let* ((wm (grab-ready-wm :floating floating))
                    (seat (wm-seat wm))
                    (press (designator-with-modifiers (parse-key "Super+MouseLeft")
                                                      (modifier-bits "Shift")))
                    (at-grab nil))
               (setf (wm-tile-drag-since-render-p wm) nil)
               (manage-after-posting
                wm
                (press-work seat press #'drag-under-pointer)
                (lambda () (setf at-grab (wm-tile-drag-since-render-p wm))))
               (is (drag-p (seat-drag seat)) "fixture: no carry")
               (is (eq tile-drag-p at-grab))
               (is (eq tile-drag-p (and (orrery.wm::tile-drag-running-p wm) t)))))))

(test drag-flipped-inverts-the-destination-without-a-second-op-start-pointer
  ;; EX-10. Carry whole float f of *MIDDLE-FLOAT* from *GRAB-POINT*: :move,
  ;; FLOATING-P true. A drag-resize press with Alt in its own press modifiers
  ;; finds the running :move, replaces it with (drag-flipped drag): FLOATING-P
  ;; inverts, the op is the same (no second op-start-pointer), and the press's
  ;; modifiers are not stored in seat-pressed-modifiers.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (wm-seat wm))
           (press (designator-with-modifiers (parse-key "Super+MouseRight")
                                             (modifier-bits "Alt"))))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no float carry")
      (let ((before (seat-drag seat)))
        (is (eq :move (drag-kind before)) "fixture: the carry is not a :move")
        (is-true (drag-floating-p before) "fixture: the float is not carried floating")
        (is-true (logtest (modifier-bits "Alt") (button-modifiers press))
                 "fixture: the press has no Alt")
        (setf (seat-pressed-modifiers seat) nil)
        (let ((at-flip :unset))
          (let ((sent (manage-after-posting
                       wm
                       (press-work seat press #'drag-resize)
                       (lambda () (setf at-flip (seat-pressed-modifiers seat))))))
            (let ((after (seat-drag seat)))
              (is (drag-p after) "the flip ended the running carry")
              (when (drag-p after)
                (is (eq :move (drag-kind after)) "the flip changed the drag kind")
                (is (not (eq (drag-floating-p before) (drag-floating-p after)))
                    "the flip did not invert floating-p")
                (is-false (drag-floating-p after)
                          "the float carry did not flip to the tree destination")
                (is (eq (drag-item before) (drag-item after))
                    "the flip changed the carried item")
                (is (eq (drag-window before) (drag-window after))
                    "the flip changed the grabbed window")
                (is (eq (drag-plan before) (drag-plan after))
                    "the flip changed the plan")
                (is (equal (drag-start before) (drag-start after))
                    "the flip changed the grab point")))
            (is (null (calls-named :op-start-pointer sent))
                "the flip sent a second op-start-pointer")
            (is (null (calls-named :op-end sent))
                "the flip sent op-end")
            (is (null at-flip)
                "the flip stored the press's modifiers in seat-pressed-modifiers")))))))

(test running-carry-draws-the-hint-in-the-tier-holding-item-and-nothing-for-a-hold-or-live-box
  ;; EX-16.
  ;; 1. Tile carry of a in share-h a|b to *OVER-B* (900 . 300): :beside b
  ;; :right, hint a's right half (500 0 500 600), drawn by the base cell's
  ;; tiles tier, not its floating tier.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (setf (seat-pointer-position seat) '(100 . 300))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no tile carry")
      (moved-sent wm seat *over-b*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the tile carry ended")
        (when (drag-p drag)
          (is (eq :move (drag-kind drag)) "fixture: the carry is not a :move")
          (is-true (drag-hint drag) "fixture: no stored hint")))
      (let ((tiles (tier-chrome-for wm cell :tiled))
            (floats (tier-chrome-for wm cell :floating)))
        (is-true (drop-chrome-items tiles :hint)
                 "the tiles tier did not draw the tile carry's hint")
        (is-true (drop-chrome-items tiles :grabbed)
                 "the tiles tier did not draw the tile carry's grabbed outline")
        (is-false (drop-chrome-items floats :hint)
                  "the floating tier drew the tile carry's hint")
        (is-false (drop-chrome-items floats :grabbed)
                  "the floating tier drew the tile carry's grabbed outline"))))
  ;; 2. Whole float carry of f in *MIDDLE-FLOAT* with Alt held, pointer moved
  ;; from *GRAB-POINT* to *OVER-B* (900 . 300), outside f's start box
  ;; (250 150 500 300): :swap b, hint b's tile (500 0 500 600), drawn by the
  ;; base cell's floating tier, not its tiles tier.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (wm-seat wm))
           (cell (presented-cell wm)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no float carry")
      (holding-alt seat t)
      (moved-sent wm seat *over-b*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the whole-float carry ended")
        (when (drag-p drag)
          (is-true (drag-hint drag) "fixture: no stored hint")))
      (let ((tiles (tier-chrome-for wm cell :tiled))
            (floats (tier-chrome-for wm cell :floating)))
        (is-true (drop-chrome-items floats :hint)
                 "the floating tier did not draw the whole-float carry's hint")
        (is-true (drop-chrome-items floats :grabbed)
                 "the floating tier did not draw the whole-float grabbed outline")
        (is-false (drop-chrome-items tiles :hint)
                  "the tiles tier drew the whole-float carry's hint")
        (is-false (drop-chrome-items tiles :grabbed)
                  "the tiles tier drew the whole-float grabbed outline"))))
  ;; 3. A pad cell shows :floating alone. make-pad-wm with pad floats w
  ;; (0 0 250 300) and x (500 150 500 300); grab w at (100 . 100), hold Alt
  ;; and step to (700 . 300) over x: :swap x, hint x's box (500 150 500 300),
  ;; drawn by the pad cell's floating tier.
  (with-drag-session
    (destructuring-bind (a w x) (adopted-windows :a :w :x)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a)
                              :focus (list a)
                              :pinned '()
                              :pads (list (list w '(0 0 1/4 1/2) nil)
                                          (list x '(1/2 1/4 1/2 1/2) nil))
                              :area '(0 0 1000 600)))
             (seat (wm-seat wm))
             (pad (find-context wm "pad"))
             (pad-cell (cell-of wm pad)))
        (summon-pad pad seat wm)
        (let ((*wm* wm))
          (manage-sent wm)
          (rendered wm))
        (is-false (find-if (lambda (tier)
                             (and (eq pad-cell (tier-cell tier))
                                  (eq :tiled (tier-layer tier))))
                           (wm-tiers wm))
                  "fixture: the pad cell has a tiles tier")
        (setf (seat-pointer-position seat) '(100 . 100))
        (is (drag-p (grabbed wm seat #'drag-under-pointer))
            "fixture: no pad float carry")
        (holding-alt seat t)
        (moved-sent wm seat '(700 . 300))
        (let ((drag (seat-drag seat)))
          (is (drag-p drag) "fixture: the pad float carry ended")
          (when (drag-p drag)
            (is (equal '(500 150 500 300)
                       (let ((hint (drag-hint drag)))
                         (and hint (rect-form hint))))
                "fixture: the pad float hint is not x's box")))
        (let ((pad-floats (tier-chrome-for wm pad-cell :floating)))
          (is-true (drop-chrome-items pad-floats :hint)
                   "the pad cell's floating tier did not draw the hint")
          (is-true (drop-chrome-items pad-floats :grabbed)
                   "the pad cell's floating tier did not draw the grabbed outline")))))
  ;; 4. Nothing for a hold below the threshold: a title press on f's bar at
  ;; *ON-THE-FLOATS-TITLE* starts a :move below the threshold, storing :box
  ;; and NIL hint. No tier draws any (:drop ...) items.
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (wm-seat wm)))
      (title-press-sent wm 'f *on-the-floats-title*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the title press left no hold")
        (when (drag-p drag)
          (is-false (drag-past-threshold-p drag) "fixture: past the threshold")))
      (let ((items (apply #'append (tier-chromes-of wm))))
        (is-false (drop-chrome-items items :hint) "a hold drew a hint")
        (is-false (drop-chrome-items items :grabbed) "a hold drew a grabbed outline"))))
  ;; 5. Nothing for a live box: whole float f carried with Alt up from
  ;; *GRAB-POINT* stores (proposal :box) and NIL hint; no tier draws drop items.
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (wm-seat wm)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no float carry")
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the float carry ended")
        (when (drag-p drag)
          (is-proposal (drag-proposal drag) :box nil nil nil)
          (is-false (drag-hint drag) "the live box stored a hint")))
      (let ((items (apply #'append (tier-chromes-of wm))))
        (is-false (drop-chrome-items items :hint) "a live box drew a hint")
        (is-false (drop-chrome-items items :grabbed) "a live box drew a grabbed outline")))))

(test running-carry-answers-only-a-move-past-its-threshold
  ;; EX-16: (running-carry wm) is the running :move past its threshold, or NIL.
  ;; 1. No drag.
  (with-drag-session
    (is-false (orrery.wm::running-carry (grab-ready-wm))
              "a WM with no drag has a running carry"))
  ;; 2. A :resize drag.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (wm-seat wm)))
      (is (drag-p (grabbed wm seat #'drag-resize)) "fixture: no resize drag")
      (is (eq :resize (drag-kind (seat-drag seat))) "fixture: not a resize")
      (is-false (orrery.wm::running-carry wm) "a :resize drag is a running carry")))
  ;; 3. A bar hold below the threshold, then the same :move past it.
  (with-titled-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float* :focus '(f a)))
           (seat (wm-seat wm)))
      (title-press-sent wm 'f *on-the-floats-title*)
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the title press left no hold")
        (when (drag-p drag)
          (is-false (drag-past-threshold-p drag) "fixture: past the threshold")))
      (is-false (orrery.wm::running-carry wm)
                "a hold below the threshold is a running carry")
      (manage-after-posting wm (drag-step-to seat '(500 . 190)))
      (let ((drag (seat-drag seat)))
        (is (drag-p drag) "fixture: the hold ended past the threshold")
        (when (drag-p drag)
          (is-true (drag-past-threshold-p drag) "fixture: still below the threshold"))
        (is (eq drag (orrery.wm::running-carry wm))
            "a :move past its threshold is not the running carry"))))
  ;; 4. A binding-started :move of a tile, past its threshold at the grab.
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (seat (wm-seat wm)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no tile carry")
      (let ((drag (seat-drag seat)))
        (is (eq :move (drag-kind drag)) "fixture: the carry is not a :move")
        (is (eq drag (orrery.wm::running-carry wm))
            "a running :move is not the running carry")))))

;;; Two displays (SL-058): a press and a drop ask of the pointer's own.

(test a-press-starts-a-drag-on-either-display-after-only-their-order-changes
  (with-drag-session
    (dolist (point (list *on-dp-2* *grab-point*))
      (let ((wm (two-display-grab-wm)))
        (use-other-display wm)
        (is (drag-pressed-at wm point) "a press at ~S started no drag" point)))))

(test a-window-that-moved-displays-is-not-grabbed-until-it-is-drawn-there
  (with-drag-session
    (let* ((wm (two-display-grab-wm :far '(a)))
           (far (cell-of wm (current-context wm) "DP-2")))
      (use-other-display wm)
      (arranged wm)
      (is-true (orrery.wm::cell-plan-current-p wm far)
               "fixture: DP-2's plan does not have the window yet")
      (dolist (point (list *on-dp-2* *over-b*))
        (is-false (orrery.wm::display-as-rendered-p wm point)
                  "the display at ~S passes for drawn" point)
        (is (null (drag-pressed-at wm point))
            "a press at ~S started a drag before the render" point))
      (rendered wm)
      (is (drag-pressed-at wm *on-dp-2*) "the render did not let the press start")))
  ;; A window that joins a layer is as much undrawn as one that moved displays.
  (with-drag-session
    (let* ((wm (two-display-grab-wm :far '(c)))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far (called wm 'd))
      (arranged wm)
      (is (null (drag-pressed-at wm *on-dp-2*))
          "a press started on a layer that gained a window since the render")
      (is (drag-pressed-at wm *grab-point*)
          "the other display's new window stopped a press on this one"))))

(test a-layer-drawn-and-since-removed-still-counts-as-drawn
  (with-drag-session
    (let* ((wm (two-display-grab-wm))
           (pad (ensure-pad "pad" wm)))
      (summon-pad pad (first (wm-seats wm)) wm)
      (arranged wm)
      (rendered wm)
      (is-true (orrery.wm::display-as-rendered-p wm *grab-point*) "fixture: not drawn")
      (setf (monitor-pad-shown-p (focused-monitor wm)) nil
            (monitor-current-pad (focused-monitor wm)) nil
            (wm-overlays wm) (remove pad (wm-overlays wm)))
      (is-false (orrery.wm::display-as-rendered-p wm *grab-point*)
                "the removed pad's layer no longer counts as drawn"))))

(test a-tile-dropped-on-another-display-goes-nowhere
  (with-drag-session
    (let* ((wm (two-display-grab-wm))
           (seat (first (wm-seats wm)))
           (far (cell-of wm (current-context wm) "DP-2"))
           (far-windows (cell-windows far)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (dolist (point (list *on-dp-2* '(1002 . 300) '(1998 . 598)))
        (moved-sent wm seat point)
        (is (null (drag-proposal (seat-drag seat)))
            "a drop at ~S was proposed" point))
      (drop-sent wm seat *on-dp-2*)
      (is (equal '(share-h () a b) (proxy-form wm)))
      (is (equal far-windows (cell-windows far)))))
  ;; The last frame proposed a drop on DP-1; the pointer crosses to DP-2 and the
  ;; button goes up before the next.
  (with-drag-session
    (let* ((wm (two-display-grab-wm))
           (seat (first (wm-seats wm)))
           (b (window-in wm 'b)))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :beside b :right b)
      (drop-sent wm seat *on-dp-2*)
      (is (equal '(share-h () a b) (proxy-form wm))
          "the drop landed on DP-1 with the pointer on DP-2"))))

(test a-window-the-other-display-owns-is-no-target-of-a-drop
  (with-drag-session
    (let* ((wm (two-display-grab-wm :far '(b)))
           (seat (first (wm-seats wm)))
           (near (cell-of wm (current-context wm) "DP-1")))
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      ;; the user turns to DP-2 with the button down
      (use-other-display wm)
      (arranged wm)
      (rendered wm)
      (is (not (member (called wm 'b) (owned-windows wm near)))
          "fixture: b is not DP-2's alone")
      (moved-sent wm seat *over-b*)
      (is (null (drag-proposal (seat-drag seat)))
          "a drop beside the window DP-1 does not draw was proposed")
      (drop-sent wm seat *over-b*)
      (is (equal (list (called wm 'a) (called wm 'b)) (cell-windows near))
          "the drop reordered DP-1's tiles"))))

(test a-zoomed-float-on-the-other-display-leaves-a-carry-its-proposal
  (with-drag-session
    (let* ((wm (two-display-grab-wm :far '()))
           (seat (first (wm-seats wm)))
           (b (window-in wm 'b))
           (f (adopted-window :f :f-node))
           (far (cell-of wm (current-context wm) "DP-2")))
      (register-also wm f)
      (add-floats far (floats-in-box (list f :maximized :on)))
      (arranged wm)
      (rendered wm)
      (is (eq :maximized (plan-zoom-of (cell-plan far) f)) "fixture: f is not zoomed")
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (moved-sent wm seat *over-b*)
      (is-proposal (drag-proposal (seat-drag seat)) :beside b :right b))))

(test a-live-box-dragged-over-another-display-goes-on
  (with-drag-session
    (let* ((wm (grab-ready-wm :floating *middle-float*))
           (seat (first (wm-seats wm)))
           (f (window-in wm 'f)))
      (set-up-monitor wm "DP-2" :area '(1000 0 1000 600))
      (arranged wm)
      (rendered wm)
      (is (drag-p (grabbed wm seat #'drag-under-pointer)) "fixture: no carry")
      (let ((start (floating-box (presented-cell wm) f)))
        (moved-sent wm seat *on-dp-2*)
        (is-proposal (drag-proposal (seat-drag seat)) :box nil nil nil)
        (is (not (equalp start (floating-box (presented-cell wm) f)))
            "the box did not follow the pointer")))))
