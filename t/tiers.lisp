;;;; The WM drawing a display of tiers: the shown cells, a window in two tiers,
;;;; what render hides, and the cells a window is drawn in. See design § The
;;;; display and § Key tests.

(in-package #:orrery/tests)

(def-suite* tiers :in :unit)

;;; Which cells are shown

(test shown-cells-are-the-current-cell-then-the-pinned-cell
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (home (presented-cell wm))
         (pinned (pinned-cell wm)))
    (is (equal (list home pinned) (shown-cells wm))
        "shown-cells is not the current cell then the pinned cell")
    (switch-to-context wm (find-context wm "web"))
    (is (equal (list (presented-cell wm) pinned)
               (shown-cells wm))
        "shown-cells did not follow the context switch")))

(test a-sequence-cell-gives-tiles-and-floats-any-other-floats-only
  (let ((wm (make-pinned-wm)))
    (is (equal '(:tiled :floating) (cell-layers wm (presented-cell wm)))
        "a cell of the sequence does not give both layers")
    (is (equal '(:floating) (cell-layers wm (pinned-cell wm)))
        "the pinned cell gives more than its floats")
    (is (equal '(:floating) (cell-layers wm (make-cell :minter (wm-minter wm))))
        "a cell no context holds gives more than its floats")))

;;; A window in two tiers

(test a-window-pinned-and-still-in-the-base-gets-one-size-proposal-per-arrange
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :pinned (floats-in-box a)
                                 :area '(0 0 100 100)))
             (requests (arranged wm))
             (proposals (remove-if-not
                         (lambda (call)
                           (equal (window-proxy a) (second call)))
                         (calls-named :propose-dimensions requests)))
             (pinned-plan (cell-plan (pinned-cell wm)))
             (pinned-placement (plan-placement pinned-plan a)))
        (is (= 1 (length proposals))
            "the arrange proposed the pinned window ~D times: ~S"
            (length proposals) proposals)
        (is-true pinned-placement
                 "the pinned cell stores no entry for the window it holds")
        (when (and pinned-placement proposals)
          (is (equal (list :propose-dimensions (window-proxy a)
                           (rect-width (placement-rect pinned-placement))
                           (rect-height (placement-rect pinned-placement)))
                     (first proposals))
              "the one proposal is not the pinned occurrence's"))
        (let* ((requests (rendered wm))
               (draws (window-requests a requests))
               (shows (calls-named :show draws))
               (tile (placement-rect pinned-placement)))
          (is (= 1 (length shows))
              "the duplicate was drawn ~D times: ~S" (length shows) draws)
          (is (null (calls-named :hide draws))
              "the duplicate was hidden: ~S" draws)
          ;; the fixture's windows report no size, so a client sits centred in
          ;; its tile
          (multiple-value-bind (x y) (align tile 0 0)
            (is (equal (list (list :set-position (orrery.wm::window-node a) x y))
                       (calls-named :set-position draws))
                "the duplicate was not drawn at the pinned tier's position")
            (is (equal (list (list :set-content-clip-box (window-proxy a)
                                   (- (rect-x tile) x) (- (rect-y tile) y)
                                   (rect-width tile) (rect-height tile)))
                       (calls-named :set-content-clip-box draws))
                "the duplicate was not clipped to the pinned tier's tile"))
          (is (equal (list (window-proxy b))
                     (mapcar #'second
                             (calls-named :show (window-requests b requests))))
              "the other base window was not drawn"))))))

(test arrange-replans-an-empty-pinned-cell-in-the-outputs-area
  (with-zero-style
    (let* ((wm (make-pinned-wm :pinned '() :area '(0 0 100 100)))
           (cell (pinned-cell wm)))
      (is (null (plan-area (cell-plan cell)))
          "fixture: the pinned cell already has a plan in an area")
      (arranged wm)
      (is (equalp (wm-area wm) (plan-area (cell-plan cell)))
          "arrange left the empty pinned cell without a plan in the output's area"))))

(test arrange-sends-a-maximised-pinned-floats-zoom-request
  (with-zero-style
    (let* ((wm (make-pinned-wm :area '(0 0 100 100)))
           (p (pinned-window wm)))
      (mark-in-cell (pinned-cell wm) p :maximized :on)
      (is-true (find (list :inform-maximized (window-proxy p))
                     (arranged wm) :test #'equal)
               "arrange did not tell the pinned cell's maximised float"))))

;;; Zoom across tiers (SL-029 PHASE-12, DEC-271)

(test a-maximised-and-pinned-window-keeps-the-zoom-its-client-requests
  ;; The client's own request counts in both tiers, so the pin keeps the zoom
  ;; the base must not take (design § Zoom: "the pinned occurrence decides").
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :pinned (floats-in-box a)
                                 :pinned-focus (list a)
                                 :area '(0 0 100 100)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (setf (window-maximize-requested-p a) t)
        (let ((requests (arranged wm)))
          (is (null (plan-zoom-of (cell-plan base) a))
              "the base zoomed for a window the pinned cell holds")
          (is-true (placement-visible-p (plan-placement (cell-plan base) b))
                   "the base's other tile was hidden by a zoom for the pinned window")
          (is (eq :maximized (plan-zoom-of (cell-plan pinned) a))
              "the pinned cell lost the zoom its own client requests")
          (is (equal (list (list :inform-maximized (window-proxy a)))
                     (zoom-calls requests))
              "the client was not told once, and only, that it is maximised: ~S"
              (zoom-calls requests)))
        (is (null (zoom-calls (arranged wm)))
            "a further arrange un-maximised the pinned window its client keeps asking for")))))

(test a-client-requested-pin-zoom-stays-only-while-that-window-is-the-most-recent-pin
  ;; PHASE-12 EX-2: a client's own request counts in both tiers, so it stays
  ;; while that window is the most recent pin and ends when another is.
  (with-zero-style
    (destructuring-bind (a c) (adopted-windows :a :c)
      (let* ((wm (make-pinned-wm :pinned (floats-in-box a c)
                                 :pinned-focus (list c a)
                                 :area '(0 0 100 100)))
             (seat (first (wm-seats wm)))
             (pinned (pinned-cell wm))
             (ordinary (progn (arranged wm)
                              (placement-rect (plan-placement (cell-plan pinned) a)))))
        (setf (window-maximize-requested-p a) t)
        (let ((requests (arranged wm)))
          (is (eq :maximized (plan-zoom-of (cell-plan pinned) a))
              "the most recent pin lost the zoom its client requests")
          (is (not (equalp ordinary
                           (placement-rect (plan-placement (cell-plan pinned) a))))
              "fixture: the maximised pin is drawn at its ordinary float rect")
          (is (equal (list (list :inform-maximized (window-proxy a)))
                     (zoom-calls requests))
              "the client was not told once that it is maximised: ~S"
              (zoom-calls requests)))
        (take-focus seat c wm)
        (let ((requests (arranged wm)))
          (is (null (plan-zoom-of (cell-plan pinned) a))
              "a client-requested zoom stayed when a stopped being the most recent pin")
          (is (equalp ordinary (placement-rect (plan-placement (cell-plan pinned) a)))
              "the no-longer-most-recent pin was not drawn at its ordinary float rect")
          (is-true (placement-visible-p (plan-placement (cell-plan pinned) a))
                   "the no-longer-most-recent pin was not drawn")
          (is (equal (list (list :inform-unmaximized (window-proxy a)))
                     (zoom-calls requests))
              "the client was not told once that it is no longer maximised: ~S"
              (zoom-calls requests)))
        (take-focus seat a wm)
        (let ((requests (arranged wm)))
          (is (eq :maximized (plan-zoom-of (cell-plan pinned) a))
              "the refocused pin did not take up the zoom its client requests")
          (is (equal (list (list :inform-maximized (window-proxy a)))
                     (zoom-calls requests))
              "the client was not told once that it is maximised again: ~S"
              (zoom-calls requests)))
        (is (null (zoom-calls (arranged wm)))
            "a further arrange told the client of the zoom again")))))

(test a-window-maximised-and-pinned-leaves-the-base-unzoomed
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :pinned '() :area '(0 0 100 100)))
             (base (presented-cell wm))
             (pinned (pinned-cell wm)))
        (register-also wm a b)
        (mark-in-cell base a :maximized :on)
        (is (equal (list (list :inform-maximized (window-proxy a)))
                   (zoom-calls (arranged wm)))
            "the maximised base window's client was not told it is maximised")
        (is (eq :maximized (plan-zoom-of (cell-plan base) a))
            "fixture: the base does not zoom for its maximised tile")
        ;; the pin appears, the window staying where it was in the base
        (add-floats pinned (floats-in-box a))
        (let ((requests (arranged wm)))
          (is (null (plan-zoom-of (cell-plan base) a))
              "the base zoomed for a window the pinned cell holds")
          (is-true (placement-visible-p (plan-placement (cell-plan base) b))
                   "the base's other tile was hidden by a zoom for the pinned window")
          (is (equal (list (list :inform-unmaximized (window-proxy a)))
                     (zoom-calls requests))
              "the client was not told once that it is no longer maximised: ~S"
              (zoom-calls requests)))
        (detach-from-context wm (list a) (pinned-context wm))
        (is (equal (list (list :inform-maximized (window-proxy a)))
                   (zoom-calls (arranged wm)))
            "the client was not told once that it is maximised again")
        (is (eq :maximized (plan-zoom-of (cell-plan base) a))
            "the base zoom did not return when the window was unpinned")
        (is (null (zoom-calls (arranged wm)))
            "a further arrange told the client of the zoom again")))))

(test a-window-maximised-and-pinned-shows-no-base-zoom-when-the-pinned-cell-fails
  (with-zero-style
    (with-rules ((boom))
      (destructuring-bind (a b tile) (adopted-windows :a :b :tile)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :pinned (floats-in-box a)
                                   :area '(0 0 100 100)))
               (base (presented-cell wm))
               (pinned (pinned-cell wm)))
          (register-also wm tile)
          (edit-tree pinned (lambda (tree) (tree-insert tree tile :last)))
          (mark-in-cell base a :maximized :on)
          (edit-tree pinned (lambda (tree) (tree-set-rule tree :root boom)))
          (with-rule-functions
              ((boom (lambda (&rest arguments)
                       (declare (ignore arguments))
                       (error "orrery-test-pinned-cell-boom"))))
            (let ((warnings (calls-named :warning (arranged wm))))
              (is (= 1 (length warnings))
                  "the pinned cell's evaluation did not fail: ~S" warnings))
            (is (null (plan-zoom-of (cell-plan base) a))
                "the base zoomed for a window the pinned tier still holds, though its plan is empty")
            (is-true (placement-visible-p (plan-placement (cell-plan base) b))
                     "the base's other tile was hidden by a zoom for the pinned window")))))))

;;; What render draws

(test render-hides-a-window-in-no-tier-and-shows-windows-in-a-tier
  (with-zero-style
    (destructuring-bind (a z) (adopted-windows :a :z)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :area '(0 0 100 100)))
             (p (pinned-window wm)))
        (register-also wm z)
        (arranged wm)
        (let ((requests (rendered wm)))
          (is-true (find (list :hide (window-proxy z)) requests :test #'equal)
                   "the window in no tier was not hidden")
          (is-false (find (list :hide (window-proxy a)) requests :test #'equal)
                    "the base tile was hidden")
          (is-false (find (list :hide (window-proxy p)) requests :test #'equal)
                    "the pinned window was hidden")
          (is-true (find (list :show (window-proxy a)) requests :test #'equal)
                   "the base tile was not shown")
          (is-true (find (list :show (window-proxy p)) requests :test #'equal)
                   "the pinned window was not shown"))))))

(test a-tile-in-the-pinned-cell-is-hidden-and-still-stored-in-its-plan
  (with-zero-style
    (destructuring-bind (a tile) (adopted-windows :a :tile)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :area '(0 0 100 100)))
             (cell (pinned-cell wm)))
        (register-also wm tile)
        (edit-tree cell (lambda (tree) (tree-insert tree tile :last)))
        (arranged wm)
        (is-true (plan-placement (cell-plan cell) tile)
                 "the pinned cell's plan has no entry for the tile it holds")
        (let ((requests (rendered wm)))
          (is-true (find (list :hide (window-proxy tile)) requests :test #'equal)
                   "the tile in the pinned cell was not hidden"))))))

(test a-maximised-tile-in-the-pinned-cell-leaves-every-pin-drawn
  ;; A maximised tile in the pinned cell leaves every pin of that cell drawn
  ;; (SL-029 PHASE-12). The covered tile itself is
  ;; a-tile-in-the-pinned-cell-is-hidden-and-still-stored-in-its-plan; that
  ;; LAYER-PLAN does not carry a cell's zoom into a tier that does not hold its
  ;; subject is layer-plan-keeps-each-layers-own-zoom in T/DISPLAY.LISP.
  (with-zero-style
    (destructuring-bind (a p q) (adopted-windows :a :p :q)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :pinned (floats-in-box p q)
                                 :pinned-focus (list p q)
                                 :area '(0 0 100 100)))
             (cell (pinned-cell wm)))
        (edit-tree cell (lambda (tree) (tree-insert tree a :last)))
        (mark-in-cell cell a :maximized :on)
        (arranged wm)
        (is (eq :on (getf (window-marks (cell-tree cell) a) :maximized))
            "fixture: the tile in the pinned cell is not marked maximised")
        (let ((requests (rendered wm)))
          (dolist (pin (list p q))
            (is-true (find (list :show (window-proxy pin)) requests :test #'equal)
                     "the pin ~S was not drawn beside the maximised tile"
                     (window-proxy pin))
            (is-false (find (list :hide (window-proxy pin)) requests :test #'equal)
                      "the maximised tile hid the pin ~S" (window-proxy pin))))))))

(test a-pinned-window-stays-drawn-across-a-context-switch
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm
                  :tree (list 'share-h nil a) :focus (list a)
                  :contexts (list (list :tree (list 'share-h nil b)
                                        :focus (list b) :name "web"))
                  :area '(0 0 100 100)))
             (p (pinned-window wm)))
        (register-also wm b)
        (arranged wm)
        (let ((before (rendered wm)))
          (is-true (find (list :show (window-proxy p)) before :test #'equal)
                   "the pinned window was not drawn before the switch")
          (is-false (find (list :hide (window-proxy p)) before :test #'equal)
                    "the pinned window was hidden before the switch"))
        (switch-to-context wm (find-context wm "web"))
        (arranged wm)
        (let ((after (rendered wm)))
          (is-true (find (list :show (window-proxy p)) after :test #'equal)
                   "the pinned window was not drawn after the switch")
          (is-false (find (list :hide (window-proxy p)) after :test #'equal)
                    "the pinned window was hidden after the switch"))))))

;;; A cell whose evaluation failed

(test when-the-pinned-cell-fails-a-window-pinned-and-in-the-base-is-hidden
  (with-zero-style
    (with-rules ((boom))
      (destructuring-bind (a tile) (adopted-windows :a :tile)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                   :pinned (floats-in-box a)
                                   :area '(0 0 100 100)))
               (cell (pinned-cell wm)))
          (register-also wm tile)
          (edit-tree cell (lambda (tree) (tree-insert tree tile :last)))
          (arranged wm)
          (is-true (plan-placement (cell-plan cell) a)
                   "fixture: the pinned cell's plan does not place the window")
          (edit-tree cell
                     (lambda (tree) (tree-set-rule tree :root boom)))
          (with-rule-functions
              ((boom (lambda (&rest arguments)
                       (declare (ignore arguments))
                       (error "orrery-test-pinned-cell-boom"))))
            (let ((warnings (calls-named :warning (arranged wm))))
              (is (= 1 (length warnings))
                  "the pinned cell's evaluation did not fail: ~S" warnings))
            (let ((requests (rendered wm)))
              (is-true (find (list :hide (window-proxy a)) requests :test #'equal)
                       "the window in both cells was not hidden")
              (is-false (find (list :show (window-proxy a)) requests :test #'equal)
                        "the window in both cells was still shown"))))))))

(test when-the-base-cell-fails-the-pins-are-still-drawn
  (with-zero-style
    (with-rules ((boom))
      (destructuring-bind (a) (adopted-windows :a)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                   :area '(0 0 100 100)))
               (cell (presented-cell wm))
               (p (pinned-window wm)))
          (edit-tree cell
                     (lambda (tree) (tree-set-rule tree :root boom)))
          (with-rule-functions
              ((boom (lambda (&rest arguments)
                       (declare (ignore arguments))
                       (error "orrery-test-base-cell-boom"))))
            (let ((warnings (calls-named :warning (arranged wm))))
              (is (= 1 (length warnings))
                  "the base cell's evaluation did not fail: ~S" warnings))
            (let ((requests (rendered wm)))
              (is-true (find (list :show (window-proxy p)) requests :test #'equal)
                       "the pinned window was not drawn")
              (is-false (find (list :hide (window-proxy p)) requests :test #'equal)
                        "the pinned window was hidden"))))))))

;;; Which cell holds a window

(test showing-cell-resolves-the-higher-shown-cell-that-holds-the-window
  (with-zero-style
    (destructuring-bind (a b tile) (adopted-windows :a :b :tile)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :pinned (floats-in-box a)
                                 :area '(0 0 100 100)))
             (cell (pinned-cell wm)))
        (register-also wm b tile)
        (edit-tree cell (lambda (tree) (tree-insert tree tile :last)))
        (is (eq (pinned-cell wm) (showing-cell a wm))
            "a window in both cells was not resolved to the pinned cell")
        (is (eq (presented-cell wm) (showing-cell b wm))
            "a base-only tile was not resolved to the base cell")
        (is (null (showing-cell tile wm))
            "a tile in the pinned cell was resolved as held")))))

;;; What render recorded, and what wm-tiers composes

(test render-records-the-shown-cells
  (let ((wm (make-pinned-wm)))
    (rendered wm)
    (is (equal (list (presented-cell wm) (context-cell (pinned-context wm)))
               (wm-rendered-cells wm))
        "render recorded something other than the shown cells")))

(test wm-tiers-composes-a-cells-plan-when-read
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :area '(0 0 100 100)))
             (cell (presented-cell wm))
             (style (make-style)))
        (replan cell (rect 0 0 100 100) '() style (origin-camera))
        (let* ((before (find-if
                        (lambda (tier)
                          (and (eq cell (tier-cell tier))
                               (eq :tiled (tier-layer tier))))
                        (wm-tiers wm)))
               (before-form (window-form (tier-plan before) a)))
          (is-true before "wm-tiers has no tiled tier for the current cell")
          (replan cell (rect 0 0 400 100) '() style (origin-camera))
          (let* ((after (find-if
                         (lambda (tier)
                           (and (eq cell (tier-cell tier))
                                (eq :tiled (tier-layer tier))))
                         (wm-tiers wm)))
                 (after-form (window-form (tier-plan after) a)))
            (is (not (equal before-form after-form))
                "wm-tiers did not reflect the replanned cell")
            (is (equal (window-form (cell-plan cell) a) after-form)
                "wm-tiers is not composed from the cell's stored plan")))))))
