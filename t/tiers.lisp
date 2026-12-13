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

;;; Chrome by tier in a WM (SL-029 PHASE-04, DEC-260): each tier is given the
;;; focus, the selection and the drag that belong to it, and render raises each
;;; tier's stack bottom to top, then the outlines once. The style is
;;; BARRED-STYLE: its rings are #xa1a1a1ff and #xa2a2a2ff over a focused window
;;; and #x111111ff and #x222222ff over any other, and its bars keep the tab and
;;; bar palettes for a focused group.

(defun ring-focus-colours (style)
  "The colours STYLE paints over the rings of a focused window."
  (mapcar #'ring-focused (style-rings style)))

(defun ring-unfocus-colours (style)
  "The colours STYLE paints over the rings of any other window."
  (mapcar #'ring-unfocused (style-rings style)))

(defun desired-chrome-of (wm)
  "The chrome WM asks for, read with *WM* bound as on the WM thread."
  (run-command wm #'orrery.wm::wm-desired-chrome wm))

(defun tier-chromes-of (wm)
  "The chrome of each tier of WM's display, bottom to top, read with *WM* bound
as on the WM thread."
  (run-command wm (lambda ()
                    (multiple-value-call #'orrery.wm::tier-chrome wm (wm-tiers wm)
                      (keyboard-focus (primary-seat wm) wm)))))

(test keyboard-on-a-pin-paints-its-pin-chrome-focused-and-no-base-ring
  ;; RV-133 F-7: a pin the seat focused keeps the keyboard, so its ring takes
  ;; the focused colour; the base keeps the rings it had, unfocused.
  (let ((style (barred-style)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :area '(0 0 100 100)))
               (p (pinned-window wm))
               (seat (primary-seat wm)))
          (take-focus seat p wm)
          (arranged wm)
          (let ((items (desired-chrome-of wm)))
            (is (= 4 (length (ring-keys-of items p)))
                "the pin has ~D ring strips, not four" (length (ring-keys-of items p)))
            (is (ring-painted-in-p items p (ring-focus-colours style))
                "the pin's ring is not painted in the focused colour")
            (is (ring-painted-in-p items a (ring-unfocus-colours style))
                "the base tile a took the focused ring")
            (is (ring-painted-in-p items b (ring-unfocus-colours style))
                "the base tile b took the focused ring")))))))

(test a-covered-pin-leaves-the-base-tab-bar-unfocused-and-its-pin-chrome-one-ring-set
  ;; RV-134 F-11: a tab group of the base whose covered child is the pin keeps
  ;; its shared bar, drawn for the base's focus and not the pin's, and the pin
  ;; has one ring set, not a second from the base.
  (let ((style (barred-style)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a) (adopted-windows :a)
        (let* ((p (boxed-window :p))
               (wm (make-pinned-wm :tree (list 'tabbed nil a p) :focus (list a)
                                   :pinned (floats-in-box p)
                                   :area '(0 0 100 100)))
               (seat (primary-seat wm)))
          (take-focus seat p wm)
          (arranged wm)
          (let* ((items (desired-chrome-of wm))
                 (bars (chrome-of-kind :bar items))
                 (focused-palette (append (style-bar-focused style)
                                          (style-tab-focused style))))
            (is (= 1 (length bars)) "the base tab bar did not survive the pin: ~S" bars)
            (is (null (intersection (step-colours (chrome-item-picture (first bars)))
                                    focused-palette))
                "the base tab bar is drawn in the pin's focused colour")
            (is (= 4 (length (ring-keys-of items p)))
                "the pin has ~D ring strips, not one set" (length (ring-keys-of items p)))
            (is (ring-painted-in-p items p (ring-focus-colours style))
                "the pin's ring is not painted in the focused colour")))))))

(test the-selection-outline-is-drawn-once-by-the-focused-cells-tiles-tier
  ;; Only the tiles tier of the cell the selection belongs to draws it, so the
  ;; joined chrome carries each of its strips once.
  (let ((style (outline-style)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                  :area '(0 0 400 300))))
          (run-command-as wm (primary-seat wm) #'select-parent)
          (arranged wm)
          (let* ((tiers (wm-tiers wm))
                 (chrome (tier-chromes-of wm))
                 (outlining (loop for tier in tiers
                                  for items in chrome
                                  when (find :selection items
                                             :key (lambda (item)
                                                    (chrome-key-kind (chrome-item-key item))))
                                    collect tier))
                 (all (apply #'append chrome))
                 (keys (mapcar #'chrome-item-key all)))
            (is (= (length tiers) (length chrome))
                "tier-chrome answered ~D items for ~D tiers"
                (length chrome) (length tiers))
            (is (= 1 (length outlining))
                "the selection outline is drawn in ~D tiers" (length outlining))
            (is (eq :tiled (tier-layer (first outlining)))
                "the selection outline is drawn by a floats tier")
            (is (eq (presented-cell wm) (tier-cell (first outlining)))
                "the selection outline is drawn by a tier of the wrong cell")
            (is (= 4 (count-if (lambda (key) (eq :selection (chrome-key-kind key)))
                               keys))
                "the selection outline is not four strips")
            (is (equal keys (remove-duplicates keys :test #'equal))
                "a chrome key appears twice in the desired chrome")))))))

(test a-run-selected-in-the-base-keeps-its-outline-while-a-pin-has-the-keyboard
  ;; RV-137 F-1: a committed run outlives a focus move to a pin — TAKE-FOCUS
  ;; ends the gesture, not the selection — so the base's tiles tier still draws
  ;; it: the outline is drawn in the cell it was made in.
  (let ((style (barred-style :selection-width 3 :selection-colour #x83a598ff)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :area '(0 0 400 300)))
               (seat (primary-seat wm))
               (base (presented-cell wm))
               (p (pinned-window wm)))
          (run-command-as wm seat #'start-span)
          (run-command wm #'span-forward)
          (is (= 2 (length (selected-items (seat-selection seat) (cell-tree base)
                                           (seat-focus seat base wm)
                                           (seat-stored-history seat))))
              "fixture: the selection is not a run of two base tiles")
          (take-focus seat p wm)
          (arranged wm)
          ;; The run is committed in the base: the seat's selection still stands
          ;; for it there while the keyboard is on the pin.
          (setf (seat-selection seat)
                (selection-of a (cell-tree base) a (seat-stored-history seat) b))
          (let* ((tiers (wm-tiers wm))
                 (chrome (tier-chromes-of wm))
                 (all (apply #'append chrome))
                 (outlining (loop for tier in tiers
                                  for items in chrome
                                  when (find :selection items
                                             :key (lambda (item)
                                                    (chrome-key-kind
                                                     (chrome-item-key item))))
                                    collect tier)))
            (is (= 8 (count-if (lambda (item)
                                 (eq :selection
                                     (chrome-key-kind (chrome-item-key item))))
                               all))
                "the run's two outlines, four strips each, are not drawn")
            (is (= 1 (length outlining))
                "the selection outline is drawn in ~D tiers" (length outlining))
            (when (first outlining)
              (is (eq :tiled (tier-layer (first outlining)))
                  "the selection outline is drawn by a floats tier")
              (is (eq base (tier-cell (first outlining)))
                  "the selection outline is drawn by a tier of the pin's cell"))
            (is (ring-painted-in-p all p (ring-focus-colours style))
                "the pin's ring is not painted in the focused colour")))))))

(test a-one-cell-display-splits-chrome-as-tier-chrome-does
  ;; RV-137 F-3: ONE-CELL-DISPLAY's split is the display's own, so a one-cell
  ;; display's chrome lands in the tier TIER-CHROME gives it: a plan with a tab
  ;; group, a container, a float, a selection and shadows.
  (let ((style (barred-style :float-shadow '((4) #x00000044)
                             :selection-width 3 :selection-colour #x83a598ff)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b c f) (adopted-windows :a :b :c :f)
        (let* ((wm (make-test-wm :tree (list 'share-h nil (list 'tabbed nil a b) c)
                                 :focus (list a)
                                 :floating (floats-in-box f)
                                 :area '(0 0 400 300)))
               (seat (primary-seat wm))
               (cell (presented-cell wm)))
          (run-command-as wm seat #'select-parent)
          (arranged wm)
          (let* ((plan (cell-plan cell))
                 (focus (seat-focus seat cell wm))
                 (outlined (selected-items (seat-selection seat) (cell-tree cell)
                                           focus (seat-stored-history seat)))
                 (items (desired-chrome plan #'window-size #'window-label
                                        focus outlined)))
            (flet ((keys-of (chrome)
                     (mapcar (lambda (items) (mapcar #'chrome-item-key items))
                             chrome)))
              ;; The pinned cell is shown, empty, and draws nothing: the
              ;; display of this one cell is the tiers of CELL.
              (let ((got (loop for tier in (wm-tiers wm)
                               for items in (tier-chromes-of wm)
                               when (eq cell (tier-cell tier))
                                 collect items)))
                (is-true (find :selection (mapcar (lambda (item)
                                                    (chrome-key-kind
                                                     (chrome-item-key item)))
                                                  (apply #'append got))
                               :test #'eq)
                         "fixture: the display draws no selection outline")
                (is-true (find :shadow (mapcar (lambda (item)
                                                 (chrome-key-kind
                                                  (chrome-item-key item)))
                                               (apply #'append got))
                               :test #'eq)
                         "fixture: the display draws no shadow")
                (is (equal '() (loop for tier in (wm-tiers wm)
                                     for items in (tier-chromes-of wm)
                                     unless (eq cell (tier-cell tier))
                                       append items))
                    "the empty pinned cell drew chrome")
                (is (equal (keys-of got)
                           (keys-of (second (multiple-value-list
                                             (one-cell-display plan items)))))
                    "tier-chrome splits the display's chrome otherwise than one-cell-display")))))))))

(test a-fullscreen-base-window-leaves-no-pin-chrome-until-it-ends
  ;; EX-5: river draws a fullscreen window over every window but shell
  ;; surfaces, so a tier above one whose plan shows a fullscreen window draws
  ;; no chrome; when the fullscreen ends, the pin's chrome returns.
  (let ((style (barred-style :float-shadow '((4) #x00000044))))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :area '(0 0 100 100)))
               (p (pinned-window wm))
               (base (presented-cell wm)))
          (mark-in-cell base a :fullscreen :on)
          (arranged wm)
          (let ((items (desired-chrome-of wm)))
            (is (null (ring-keys-of items p))
                "the pin's ring survived a fullscreen base window")
            (is (null (shadow-keys-of items p))
                "the pin's shadow survived a fullscreen base window"))
          (mark-in-cell base a :fullscreen nil)
          (arranged wm)
          (let ((items (desired-chrome-of wm)))
            (is (= 4 (length (ring-keys-of items p)))
                "the pin's ring did not return when the fullscreen ended")
            (is-true (shadow-keys-of items p)
                     "the pin's shadow did not return when the fullscreen ended")))))))

(test a-maximised-base-tile-leaves-the-base-floats-and-the-pin-chrome-drawn
  ;; EX-4 and EX-6: a maximised tile hides the other tiles alone, so the base's
  ;; float and the pin keep their rings and their shadows above it.
  (let ((style (barred-style :float-shadow '((4) #x00000044))))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b f) (adopted-windows :a :b :f)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :floating (floats-in-box f)
                                   :area '(0 0 100 100)))
               (p (pinned-window wm))
               (base (presented-cell wm)))
          (mark-in-cell base a :maximized :on)
          (arranged wm)
          (is (eq :maximized (plan-zoom-of (cell-plan base) a))
              "fixture: the base does not show a's maximised zoom")
          (let ((items (desired-chrome-of wm)))
            (is (= 4 (length (ring-keys-of items f)))
                "the base float above a maximised tile lost its ring")
            (is-true (shadow-keys-of items f)
                     "the base float above a maximised tile casts no shadow")
            (is (= 4 (length (ring-keys-of items p)))
                "the pin above a maximised base tile lost its ring")
            (is-true (shadow-keys-of items p)
                     "the pin above a maximised base tile casts no shadow")))))))

(test render-raises-each-tiers-stack-bottom-to-top-then-the-outlines-once
  ;; Design § The consumers: each tier's stack, bottom to top, then the outlines
  ;; once. The base's tile, the base's float and the pin are raised in that
  ;; order, and the four selection strips after them.
  (let ((style (outline-style)))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b f) (adopted-windows :a :b :f)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :floating (floats-in-box f)
                                   :area '(0 0 100 100)))
               (p (pinned-window wm)))
          (run-command-as wm (primary-seat wm) #'select-parent)
          (arranged wm)
          (let* ((outlines (remove-if-not
                            (lambda (item)
                              (eq :selection (chrome-key-kind (chrome-item-key item))))
                            (desired-chrome-of wm))))
            (is (= 4 (length outlines)) "fixture: the selection outline is not four strips")
            (dolist (item outlines)
              (setf (gethash (chrome-item-key item) (wm-chrome wm))
                    (make-chrome-surface :node (list :outline (chrome-item-key item))
                                         :item item)))
            (is (equal (append (list (orrery.wm::window-node a)
                                     (orrery.wm::window-node f)
                                     (orrery.wm::window-node p))
                               (mapcar (lambda (item)
                                         (list :outline (chrome-item-key item)))
                                       outlines))
                       (placed-on-top (rendered wm)))
                "render did not raise each tier bottom to top, then the outlines once")))))))

(test a-window-pinned-above-its-cell-gets-its-ring-from-the-pin-alone
  ;; Composition leaves the base tier without the window a higher tier holds,
  ;; so only the pin draws its rings and casts its shadow: no key is emitted
  ;; twice.
  (let ((style (barred-style :float-shadow '((4) #x00000044))))
    (with-saved-style
      (setf *style* style)
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                   :pinned (floats-in-box a)
                                   :area '(0 0 100 100))))
          (arranged wm)
          (let* ((tiers (wm-tiers wm))
                 (chrome (tier-chromes-of wm))
                 (base-tiles (find-if (lambda (tier)
                                        (and (eq :tiled (tier-layer tier))
                                             (eq (presented-cell wm)
                                                 (tier-cell tier))))
                                      tiers))
                 (base-items (nth (position base-tiles tiers) chrome))
                 (all (apply #'append chrome))
                 (keys (mapcar #'chrome-item-key all)))
            (is-true base-tiles "fixture: the base has no tiles tier")
            (is (null (ring-keys-of base-items a))
                "the base drew a ring for the window its pin covers")
            (is (null (shadow-keys-of base-items a))
                "the base cast a shadow for the window its pin covers")
            (is (= 4 (length (ring-keys-of all a)))
                "the pin does not have exactly one ring set")
            (is-true (shadow-keys-of all a) "the pin casts no shadow")
            (is (equal keys (remove-duplicates keys :test #'equal))
                "a chrome key appears twice")))))))
