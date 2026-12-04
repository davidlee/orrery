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
    (is-true (wait-for (lambda () (in-wm (wm-area *wm*)))) "river reported no area")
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
observer. The sizes are computed first, from what the WM held once quiet;
then nothing but REFRESH can start a manage sequence (RV-007 F-4)."
  (multiple-value-bind (tree area)
      (in-wm-settled (values (current-tree) (wm-area *wm*)))
    (let ((expected (sizes-under tree area new-rule))
          (manage-count (observed-manage-count)))
      (is-false (observed-sizes-p expected) "the windows already report ~S" expected)
      ;; The F-4 window runs from the redefinition to the end of this form. It
      ;; holds only the redefinition, the passive checks, REFRESH and the
      ;; passive wait.
      (with-rule-functions ((rule (fdefinition new-rule)))
        (sleep *manage-quiet*)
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
      (in-wm (edit-tree (current-cell) (lambda (tree) (tree-set-param tree :root :ratio 1/3))))
      (await-plan-sizes)
      (let* ((before (in-wm (plan-sizes (current-plan))))
             (area (in-wm (wm-area *wm*)))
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
;;; sets up with IN-WM, waits for the WM to go quiet, then acts and watches
;;; only the observer, so no manage sequence of its own can stand in for the
;;; path under test.

(defun named-windows (names)
  "The current tree's windows in tree order, as LEAVES: (name . window) for
each of NAMES."
  (mapcar #'cons names (tree-windows (current-tree))))

(test split-down-puts-the-next-window-below-the-focused-one
  "With b focused in the row (a b), split-down hints that the next window goes
below b: the spawned window c shares b's column. Without the hint it would go
after b, as a third column."
  (with-session ()
    (with-observer
      (spawn-windows 2)
      (await-plan-sizes)
      (let* ((leaves (named-windows '(a b)))
             (area (in-wm-settled
                     (install-tree '(share-h () a b) leaves)
                     (focus-window (current-seat) (leaf 'b leaves))
                     (split-down)
                     (wm-area *wm*))))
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
  "Super+Shift+Right (move-right) takes c, last in the column (b c) of the row
(a (b c)), out beside the column, which collapses to b: the row is flat."
  (with-session (display)
    (with-observer
      (spawn-windows 3)
      (await-plan-sizes)
      (let* ((leaves (named-windows '(a b c)))
             (area (in-wm-settled
                     (install-tree '(share-h () a (share-v () b c)) leaves)
                     (focus-window (current-seat) (leaf 'c leaves))
                     (wm-area *wm*)))
             (proxies (leaf-proxies leaves))
             (column (literal-sizes '(share-h () a (share-v () b c)) proxies area))
             (flat (literal-sizes '(share-h () a b c) proxies area)))
        (is-true (await-observed-sizes column) "the column never reported ~S" column)
        (is (not (equal column flat)) "fixture: the move changes no size")
        (press display "Super+Shift+Right")
        (is-true (await-observed-sizes flat)
                 "after the move the windows never reported ~S" flat)))))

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

(defun inject-keymap-failure (not-a-keymap)
  "Make every manage sequence fail before ARRANGE: set *ROOT-KEYMAP* on the WM
thread to NOT-A-KEYMAP, which RECONCILE-BINDINGS refuses with a type error.
It is set directly, as UPDATE-KEYMAP would refuse it. Return a function of no
arguments that puts the keymap back."
  (let ((keymap (in-wm (shiftf (symbol-value '*root-keymap*) not-a-keymap))))
    (lambda () (in-wm (setf (symbol-value '*root-keymap*) keymap)))))

(defun injected-error-p (condition datum)
  "True when CONDITION is the type error a keymap variable holding DATUM, not
a keymap, makes RECONCILE-BINDINGS signal."
  (and (typep condition 'type-error)
       (eq datum (type-error-datum condition))))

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
