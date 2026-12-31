(in-package #:orrery/tests)

;;; The cell's plan reaches real clients, through river. Each test covers what
;;; a unit test cannot: what river and the clients do with the requests sent.

(def-suite* arrangement :in :integration)

(defun check-use-ssd-once (proxies entries)
  "Check that ENTRIES hold exactly one use_ssd for each window proxy of PROXIES."
  (let ((use-ssd (requests-named 'rwm:river-window-v1-use-ssd entries)))
    (dolist (proxy proxies)
      (is (= 1 (count proxy use-ssd :key #'second))
          "~S received use_ssd ~D times" proxy (count proxy use-ssd :key #'second)))))

(defun check-render-brackets (entries)
  "Check that ENTRIES hold a set_position or place_top, that each lies in a
render bracket, and that no use_ssd or propose_dimensions does: river takes
those only in a manage sequence. The second half catches a bracket that is
shifted, one render's finish to the next one's, rather than missing."
  (flet ((requests-in (requests)
           (remove-if-not (lambda (entry) (member (first entry) requests)) entries))
         (bracketed-p (entry) (in-render-bracket-p entry entries)))
    (let ((placements (requests-in '(rwm:river-node-v1-set-position
                                     rwm:river-node-v1-place-top)))
          (managing (requests-in '(rwm:river-window-v1-use-ssd
                                   rwm:river-window-v1-propose-dimensions))))
      (is (plusp (length placements)) "no set_position or place_top was sent")
      (is (every #'bracketed-p placements)
          "placed outside a render bracket: ~S" (remove-if #'bracketed-p placements))
      (is (plusp (length managing)) "no use_ssd or propose_dimensions was sent")
      (is (notany #'bracketed-p managing)
          "sent inside a render bracket: ~S" (remove-if-not #'bracketed-p managing)))))

(defun check-render-sequences-closed (entries)
  "Check that ENTRIES hold a render-start mark, and that each is followed by a
render-finish before the next render-start."
  (let ((marks (mapcar #'first (remove-if-not #'render-mark-p entries))))
    (is (member :render-start marks) "no render sequence was recorded")
    (is-false (loop for (mark next) on marks
                    thereis (and (eq mark :render-start)
                                 (not (eq next 'rwm:river-window-manager-v1-render-finish))))
              "a render-start is not followed by its render-finish: ~S" marks)))

(test sizes-reach-clients
  ;; The request observer is installed before the windows spawn. It also shows
  ;; that the generated request functions are not inlined into orrery: if they
  ;; were, swapping their definitions would record nothing, and no window
  ;; would be seen to receive use_ssd.
  (with-session ()
    (is-true (wait-for (lambda () (in-wm (monitor-area (focused-monitor)))))
             "river reported no area")
    (with-observer
      (with-request-observer (rwm:river-window-v1 rwm:river-node-v1)
        (spawn-windows 3)
        (await-plan-sizes)
        (multiple-value-bind (planned tree-windows)
            (in-wm (values (mapcar #'car (plan-windows (current-plan)))
                           (tree-windows (current-tree))))
          (is (= 3 (length planned)))
          (is (null (set-exclusive-or planned tree-windows))
              "the plan names ~S, the tree holds ~S" planned tree-windows))
        ;; Settled: the render sequence after the last manage sequence has
        ;; finished, so no bracket is still open when the record is read.
        (let ((proxies (in-wm-settled (mapcar #'window-proxy (wm-windows *wm*))))
              (entries (observed-requests)))
          (is (= 3 (length proxies)))
          (check-use-ssd-once proxies entries)
          (check-render-brackets entries)
          (check-render-sequences-closed entries))))))

(test window-app-id-is-the-one-river-announced
  (with-session ()
    (spawn-windows 1)
    (is-eventually (in-wm (every (lambda (window) (equal "foot" (window-app-id window)))
                                 (wm-windows *wm*)))
                   "the window's app id is ~S"
                   (in-wm (mapcar #'window-app-id (wm-windows *wm*))))))

(defun check-redefinition-applies (rule new-rule)
  "Redefine RULE, the root's rule, as NEW-RULE's function, call REFRESH, and
check that the windows report the sizes NEW-RULE gives them. Needs an
observer. The sizes are computed first, from what the WM held once idle;
then nothing but REFRESH can start a manage sequence (RV-007 F-4)."
  (multiple-value-bind (tree area)
      (in-wm-settled (values (current-tree) (monitor-area (focused-monitor))))
    (let ((expected (sizes-under tree area new-rule))
          (manage-count (observed-manage-count)))
      (is-false (observed-sizes-p expected) "the windows already report ~S" expected)
      ;; The F-4 window runs from the redefinition to the end of this form. It
      ;; holds only the redefinition, the passive checks, REFRESH and the
      ;; passive wait.
      (with-rule-functions ((rule (fdefinition new-rule)))
        ;; No wait before these two checks: the WM was idle, and a redefinition
        ;; sends river nothing, so there is no later event to wait for.
        (is (= manage-count (observed-manage-count))
            "a manage sequence ran before REFRESH")
        (is-false (observed-sizes-p expected) "a manage sequence ran before REFRESH")
        (refresh)
        (is-true (await-observed-sizes expected)
                 "after REFRESH the windows never reported ~S" expected)))))

(test overlay-and-back
  "Under overlay every window, hidden ones too, takes the whole area; back
under master-stack each takes its earlier size, and river kept the
connection through the hides and shows."
  (with-session ()
    (with-observer
      (spawn-windows 3)
      ;; the test supplies its starting rule, whatever a new root takes
      (in-wm (edit-tree (presented-cell)
                        (lambda (tree)
                          (tree-set-param (tree-set-rule tree :root 'master-stack)
                                          :root :ratio 1/3))))
      (await-plan-sizes)
      (let* ((before (in-wm (plan-sizes (current-plan))))
             (area (in-wm (monitor-area (focused-monitor))))
             (whole (loop for (proxy) in before
                          collect (list proxy (rect-width area) (rect-height area)))))
        (is (= 3 (length before)))
        (is (null (intersection before whole :test #'equal))
            "some window already had the whole area: ~S" before)
        (in-wm (set-rule 'overlay))
        (is-true (await-observed-sizes whole)
                 "under overlay the windows never reported the whole area ~S" whole)
        (in-wm (set-rule 'master-stack))
        (is-true (await-observed-sizes before)
                 "back under master-stack the windows never reported ~S" before)
        (is-true (wm-alive-p) "river ended the session")))))

(test live-redefinition
  "REQ-001: redefine a rule function, call REFRESH, and the sizes clients
report change. REFRESH is the only thing that can start the manage sequence
that changes them (RV-007 F-4)."
  (with-session ()
    (with-observer
      (with-rules ((rule))
        (with-rule-functions ((rule #'share-h))
          (spawn-windows 2)
          (in-wm (set-rule rule))
          (await-plan-sizes)
          (check-redefinition-applies rule 'share-v))))))

;;; Directional commands: the tree they leave reaches the clients. Each test
;;; sets up with IN-WM, waits for the WM to go idle, then acts and watches
;;; only the observer, so no manage sequence of its own can stand in for the
;;; path under test.

(test split-down-puts-the-next-window-below-the-focused-one
  "With b focused in the row (a b), split-down hints that the next window goes
below b: the spawned window c shares b's column. Without the hint it would go
after b, as a third column."
  (with-session ()
    (with-observer
      (tile-two-windows :focus 'b)
      (let ((leaves (named-windows '(a b)))
            (area (in-wm-settled (split-down) (monitor-area (focused-monitor)))))
        (spawn "foot")
        (let* ((known (leaf-proxies leaves))
               (proxies (acons 'c (or (await-new-proxy (mapcar #'cdr known))
                                      (error "The new window never reported a size."))
                               known))
               (expected (literal-sizes '(share-h () a (share-v () b c)) proxies area))
               (unhinted (literal-sizes '(share-h () a b c) proxies area)))
          (is (not (equal expected unhinted)) "fixture: the hint changes no size")
          (is-true (await-observed-sizes expected)
                   "the windows never reported ~S" expected))))))

(test move-right-takes-the-window-out-of-its-column
  "MOVE-RIGHT, on a key this test binds itself inside WITH-SAVED-ROOT-KEYMAP,
takes c, last in the column (b c) of the row (a (b c)), out beside the column,
which collapses to b: the row is flat."
  (with-saved-root-keymap
    (with-session (display)
      (wait-for-seat)
      (bind-and-wait "Super+Shift+Right" 'move-right)
      (with-observer
        (spawn-windows 3)
        (await-plan-sizes)
        (let* ((leaves (named-windows '(a b c)))
               (area (in-wm-settled
                       (install-tree '(share-h () a (share-v () b c)) leaves)
                       (setf (seat-focus (current-seat) (presented-cell))
                             (leaf 'c leaves))
                       (monitor-area (focused-monitor))))
               (proxies (leaf-proxies leaves))
               (column (literal-sizes '(share-h () a (share-v () b c)) proxies area))
               (flat (literal-sizes '(share-h () a b c) proxies area)))
          (is-true (await-observed-sizes column)
                   "the column never reported ~S" column)
          (is (not (equal column flat)) "fixture: the move changes no size")
          (press display "Super+Shift+Right")
          (is-true (await-observed-sizes flat)
                   "after the move the windows never reported ~S" flat))))))

(defun failing-on-children (count)
  "A rule that lays children out as share-h, but fails when it is given COUNT."
  (lambda (children params rect active)
    (if (= count (length children))
        (error "orrery test: this rule fails on ~D children" count)
        (share-h children params rect active))))

(test close-with-failing-rule
  "Closing W leaves a rule that fails in the manage sequence that reaps W. W
leaves the tree, the stored plan is empty and the WM keeps running; once the
rule works again, REFRESH alone lays the rest out (RV-007 F-4)."
  (with-session ()
    (with-observer
      (with-rules ((rule))
        (with-rule-functions ((rule (failing-on-children 2)))
          (spawn-windows 3)
          ;; The root takes the rule once all three windows are in the tree,
          ;; so it first sees two children in the sequence that reaps W.
          (in-wm (set-rule rule))
          (await-plan-sizes)
          (let ((w (first (tree-windows (current-tree)))))
            (is-true (plan-placement (current-plan) w)
                     "the published plan does not name W")
            (in-wm (request-close w))
            (is-eventually (not (member w (tree-windows (current-tree))))
                           "W never left the tree")
            ;; Reap empties the plan and a working rule would refill it.
            (is (null (plan-windows (current-plan))) "the stored plan is not empty")
            (is-true (wm-alive-p) "river ended the session")
            (check-redefinition-applies rule 'share-h)))))))

(test a-command-whose-evaluation-fails-is-rolled-back-and-the-session-lives
  "A command that edits and then evaluates the layout (FOCUS-RIGHT reads a fresh
plan) under a root rule that fails: the failure reaches the command's unit, which
rolls its edit back, so the next sequence finds it absent, and the WM keeps
running. Before PHASE-06 of SL-051 a failed evaluation warned and answered an
empty plan, so the command went on and its edit stayed. No shipped command edits
before it evaluates, so the test composes an edit and a command in one CALL-IN-WM
unit."
  (with-skipped-wm-errors
    (with-session ()
      (with-observer
        (with-rules ((rule))
          (with-rule-functions ((rule (failing-on-children 3)))
            (spawn-windows 3)
            (await-plan-sizes)
            (let ((names (in-wm (context-names *wm*)))
                  (first-window (first (in-wm (tree-windows (current-tree))))))
              (in-wm (set-rule rule)
                     (setf (seat-focus (current-seat) (presented-cell)) first-window))
              (let ((condition (handler-case
                                   (progn (in-wm (rename-current-context *wm*)
                                                 (focus-right))
                                          nil)
                                 (error (condition) condition))))
                (is-true condition "the failed evaluation did not reach the command's unit")
                (is (equal names (in-wm (context-names *wm*)))
                    "the command's edit stayed after its evaluation failed")
                (is (eq :alive (in-wm :alive)) "the WM did not answer after the failure")
                (is-true (wm-alive-p) "river ended the session")))))))))

(test close-before-arrange
  "Closing W while every manage sequence fails before ARRANGE: reap has
already emptied the plan, so no render sends to W's destroyed proxies, the
only errors are the injected one, and the WM keeps running. Each error is
skipped through river.lisp's skip-event restart (WITH-SKIPPED-WM-ERRORS)."
  (with-saved-root-keymap
    (with-skipped-wm-errors
      (let ((not-a-keymap (make-symbol "NOT-A-KEYMAP")))
        (flet ((only-injected-errors-p ()
                 (every (lambda (condition) (injected-error-p condition not-a-keymap))
                        (skipped-errors))))
          (with-session ()
            (spawn-windows 2)
            (await-plan-sizes)
            (let ((w (first (tree-windows (current-tree)))))
              (is-true (plan-placement (current-plan) w)
                       "the published plan does not name W")
              (let ((restore-keymap (inject-keymap-failure not-a-keymap)))
                (in-wm (request-close w))
                (is-eventually (in-wm (not (member w (wm-windows *wm*))))
                               "W was never reaped")
                (is (null (plan-placement (current-plan) w))
                    "the stored plan still names W")
                (is (plusp (length (skipped-errors))) "the injected error was never skipped")
                (is-true (only-injected-errors-p) "other errors were skipped: ~S"
                         (skipped-errors))
                (is-true (wm-alive-p) "river ended the session")
                (funcall restore-keymap))
              (refresh)
              (await-plan-sizes)
              (is-true (only-injected-errors-p) "other errors were skipped: ~S" (skipped-errors))
              (is-true (wm-alive-p) "river ended the session")))
          (is-true (only-injected-errors-p)
                   "errors while orrery stopped were not the injected one: ~S"
                   (skipped-errors)))))))

;;; Settling itself (IN-WM-SETTLED, t/headless.lisp).

(test settling-outlasts-every-sequence-river-owes
  "Each of five sequences asks for the next, so river owes one whenever one
ends: settling returns only after the last."
  (with-session ()
    (with-observer
      (let ((ran 0))
        (labels ((run-and-ask-for-the-next ()
                   (when (< (incf ran) 5)
                     (post (wm-mailbox *wm*) #'run-and-ask-for-the-next)
                     (send-manage-dirty *wm*))))
          (in-wm-settled (run-and-ask-for-the-next))
          (is (= 5 ran)))))))

(test settling-answers-as-its-body-does-and-adds-no-sequence
  (with-session ()
    (with-observer
      (is (equal '(1 2) (multiple-value-list (in-wm-settled (values 1 2)))))
      (signals not-running (in-wm-settled (error 'not-running)))
      (let ((count (observed-manage-count)))
        (in-wm-settled nil)
        (is (= (1+ count) (observed-manage-count)))))))

;;; The request observer itself (t/headless.lisp). No river: a stub stands in
;;; for a generated request, so nothing is sent.

(test request-observer-wraps-each-request-function-of-an-interface
  (let ((window (observed-request-functions '(rwm:river-window-v1)))
        (surface (observed-request-functions '(com.andrewsoutar.cl-wayland-client:wl-surface)))
        (callback (observed-request-functions '(com.andrewsoutar.cl-wayland-client:wl-callback))))
    (is (subsetp '(rwm:river-window-v1-use-ssd rwm:river-window-v1-get-node
                   rwm:river-window-v1-destroy rwm:river-window-manager-v1-render-finish)
                 window)
        "wrapped for river_window_v1: ~S" window)
    (is (subsetp '(com.andrewsoutar.cl-wayland-client:wl-surface-commit
                   com.andrewsoutar.cl-wayland-client:wl-surface-attach
                   com.andrewsoutar.cl-wayland-client:wl-surface-destroy)
                 surface)
        "wrapped for wl_surface: ~S" surface)
    ;; wl_callback has no requests; the generator defines its destroy.
    (is (equal '(com.andrewsoutar.cl-wayland-client:wl-callback-destroy
                 rwm:river-window-manager-v1-render-finish)
               callback))
    (is (notany (lambda (symbol) (typep (fdefinition symbol) 'generic-function))
                (append window surface callback))
        "an event's generic function would be wrapped")))

(test request-observer-records-and-restores-definitions
  (let ((proxy (make-instance 'rwm:river-window-v1))
        (use-ssd 'rwm:river-window-v1-use-ssd))
    (with-rule-functions ((use-ssd (lambda (window) (list :sent window))))
      (let* ((wrapped (observed-request-functions '(rwm:river-window-v1)))
             (originals (mapcar #'fdefinition wrapped)))
        (flet ((restored-p ()
                 (every (lambda (symbol original) (eq original (fdefinition symbol)))
                        wrapped originals)))
          (with-request-observer (rwm:river-window-v1)
            (is-false (restored-p) "nothing was swapped")
            ;; Through the symbol, so the call is not checked against the
            ;; generated ftype: the stub answers a value use_ssd does not.
            (is (equal (list :sent proxy) (funcall use-ssd proxy))
                "the recorder does not return the original's values")
            (is (equal (list (list use-ssd proxy)) (observed-requests))))
          (is-true (restored-p) "not restored after a normal exit")
          (is (null *request-observer*))
          (block escape
            (with-request-observer (rwm:river-window-v1)
              (return-from escape)))
          (is-true (restored-p) "not restored after a non-local exit")
          (is (null *request-observer*)))))))

(test render-brackets-hold-what-lies-between-a-start-and-its-finish
  (let* ((finish 'rwm:river-window-manager-v1-render-finish)
         (before '(request :before))
         (inside '(request :inside))
         (between '(request :between))
         (unfinished '(request :unfinished))
         (entries (list before
                        (list :render-start :manager) inside (list finish :manager)
                        between
                        (list :render-start :manager) unfinished)))
    (is (equal (list (list inside)) (render-brackets entries)))
    (is-true (in-render-bracket-p inside entries))
    (is-false (in-render-bracket-p before entries))
    (is-false (in-render-bracket-p between entries))
    (is-false (in-render-bracket-p unfinished entries))
    (is (equal (list before inside between unfinished)
               (requests-named 'request entries)))))

;;; A slide on a real river (SL-037)

(test a-focus-scroll-is-drawn-in-between-and-settles
  "Only river can show this (STD-005): that a manage request from another thread,
with nothing else happening, brings a manage and a render, and so the next frame of
a slide. So after the focus change the test asks for no sequence: it reads what was
sent. Without the wake service's requests a stays at its first position."
  (with-session ()
    (with-observer
      (spawn-windows 3)
      (await-plan-sizes)
      (let* ((leaves (named-windows '(a b c)))
             (node (orrery.wm::window-node (leaf 'a leaves))))
        (flet ((sent-xs ()
                 (loop for (nil proxy x) in (requests-named 'rwm:river-node-v1-set-position
                                                            (observed-requests))
                       when (eq node proxy) collect x))
               (focus-on (name)
                 (setf (seat-focus (current-seat) (presented-cell)) (leaf name leaves)))
               (planned-x (plan)
                 (rect-x (placement-rect (plan-placement plan (leaf 'a leaves))))))
          (in-wm-settled (install-tree '(run-h (:width 1/2 :duration 600 :easing :linear)
                                         a b c)
                                       leaves)
                         (focus-on 'a))
          (await-plan-sizes)
          (with-request-observer (rwm:river-node-v1)
            (is (zerop (in-wm-settled (cell-offset *wm* (presented-cell))))
                "fixture: the strip is not at rest")
            (let* ((start (first (last (sent-xs))))
                   (target (+ start (in-wm (focus-on 'c)
                                           (- (planned-x (fresh-plan))
                                              (planned-x (cell-plan (presented-cell))))))))
              (is (< target start) "fixture: the focus change does not scroll")
              (is-eventually (eql target (first (last (sent-xs))))
                             "a never came to ~D: ~S" target (sent-xs))
              (is (some (lambda (x) (< target x start)) (sent-xs))
                  "nothing was drawn between ~D and ~D: ~S" start target (sent-xs)))))))))
