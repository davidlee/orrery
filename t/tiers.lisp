;;;; The WM drawing a display of tiers: the shown cells, a window in two tiers,
;;;; what render hides, and the cells a window is drawn in. See design § The
;;;; display and § Key tests.

(in-package #:orrery/tests)

(def-suite* tiers :in :unit)

;;; Which cells are shown

(test display-cells-states-the-current-cell-the-pinned-cell-and-a-shown-pad
  ;; EX-7: one function states the stack, and the pad is its third cell.
  (let* ((wm (make-pinned-wm :contexts '((:name "web"))))
         (monitor (focused-monitor wm))
         (home (presented-cell wm))
         (pinned (pinned-cell wm)))
    (is (equal (list home pinned) (display-cells wm monitor))
        "display-cells is not the current cell then the pinned cell")
    (is (equal (display-cells wm monitor) (shown-cells wm))
        "shown-cells is not display-cells with no pad shown")
    (switch-to-context wm (find-context wm "web"))
    (is (equal (list (presented-cell wm) pinned) (display-cells wm monitor))
        "display-cells did not follow the context switch")
    (let* ((pad (ensure-pad "notes" wm))
           (cell (cell-of wm pad)))
      (summon-pad pad (first (wm-seats wm)) wm)
      (is (equal (list (presented-cell wm) pinned cell) (display-cells wm monitor))
          "display-cells does not stack a shown pad above the pinned cell")
      (is (equal (display-cells wm monitor) (shown-cells wm))
          "shown-cells is not display-cells with a pad shown")
      (setf (pad-shown-p wm) nil)
      (is (equal (list (presented-cell wm) pinned) (display-cells wm monitor))
          "display-cells keeps a hidden pad in the stack"))))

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
      (is (equalp (monitor-area (focused-monitor wm) wm) (plan-area (cell-plan cell)))
          "arrange left the empty pinned cell without a plan in the output's area"))))

(test arrange-sends-a-maximised-pinned-floats-zoom-request
  (with-zero-style
    (let* ((wm (make-pinned-wm :area '(0 0 100 100)))
           (p (pinned-window wm)))
      (mark-in-cell (pinned-cell wm) p :maximized :on)
      (setf (seat-focus (wm-seat wm) (pinned-cell wm)) p)
      (is-true (find (list :inform-maximized (window-proxy p))
                     (arranged wm) :test #'equal)
               "arrange did not tell the pinned cell's maximised float"))))

;;; Zoom across tiers (SL-029 PHASE-12, DEC-271)

;;; No window shows a zoom above the keyboard's context: it would cover the window
;;; the keyboard is in (DEC-273, across cells)

(test a-pin-shows-its-zoom-only-while-nothing-beneath-it-has-the-keyboard
  (with-zero-style
    (dolist (zoom '(:fullscreen :maximized))
      (destructuring-bind (a p q) (adopted-windows :a :p :q)
        (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                                :pinned (floats-in-box p) :pads (floats-in-box q)
                                :area '(0 0 1000 600)))
               (seat (wm-seat wm))
               (pinned (pinned-cell wm)))
          (flet ((shown ()
                   (arranged wm)
                   (list (plan-zoom-of (cell-plan pinned) p)
                         (window-form (cell-plan pinned) p))))
            (let ((box (shown)))
              (mark-in-cell pinned p zoom :on)
              (is (equal box (shown)) "~S above the focused tile" zoom)
              (setf (seat-focus seat pinned) p)
              (let ((zoomed (shown)))
                (is (eq zoom (first zoomed)) "~S with the focus" zoom)
                (setf (seat-focus seat (presented-cell wm)) a)
                (is (equal box (shown)) "~S once the focus is beneath it again" zoom)
                (setf (seat-focus seat pinned) p)
                (summon-pad (find-context wm "pad") seat wm)
                (is (eq q (shown-focus seat wm)) "fixture: the pad has no focus")
                (is (equal zoomed (shown)) "~S beneath the focused pad" zoom)))))))))

(test a-fullscreen-tile-stays-so-beneath-a-focused-pin
  (with-zero-style
    (destructuring-bind (a p) (adopted-windows :a :p)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a) :focus (list a)
                                 :pinned (floats-in-box p) :area '(0 0 1000 600)))
             (base (presented-cell wm)))
        (mark-in-cell base a :fullscreen :on)
        (setf (seat-focus (wm-seat wm) (pinned-cell wm)) p)
        (arranged wm)
        (is (eq :fullscreen (plan-zoom-of (cell-plan base) a)))))))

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
            (let ((failures (calls-named :contained (arranged wm))))
              (is (= 1 (length failures))
                  "the pinned cell's evaluation did not fail: ~S" failures))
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

;;; A shown pad (SL-030, EX-5): the pad is the third cell of the display stack,
;;; above the pin, so what is drawn, and what covers what, follow from the list
;;; of cells alone (design § The display). These tests read one RENDER's
;;; requests.

(test summon-pad-draws-the-pads-windows-above-the-pin
  (with-zero-style
    (destructuring-bind (a p q) (adopted-windows :a :p :q)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pinned (floats-in-box p)
                              :pads (floats-in-box q)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad")))
        (arranged wm)
        (let ((before (rendered wm)))
          (is-true (drawn-p before p) "fixture: the pin was not drawn")
          (is-false (drawn-p before q) "a hidden pad's window was drawn"))
        (summon-pad pad (first (wm-seats wm)) wm)
        (arranged wm)
        (let ((requests (rendered wm)))
          (is-true (drawn-p requests q) "the shown pad's window was not drawn")
          (is (equal (list (orrery.wm::window-node p) (orrery.wm::window-node q))
                     (last (placed-on-top requests) 2))
              "the pad's window was not raised above the pin"))))))

(test hiding-the-shown-pad-draws-nothing-from-it-and-it-covers-nothing-below
  (with-zero-style
    (destructuring-bind (a b f) (adopted-windows :a :b :f)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a b) :focus (list a)
                              :pads (floats-in-box f)
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (base (presented-cell wm)))
        (summon-pad pad (first (wm-seats wm)) wm)
        (arranged wm)
        (is-true (drawn-p (rendered wm) f) "fixture: the pad's window was not drawn")
        (setf (pad-shown-p wm) nil)
        (arranged wm)
        (let ((requests (rendered wm)))
          (is-false (drawn-p requests f) "a hidden pad's window was drawn")
          (is-true (hidden-p requests f) "a hidden pad's window was not hidden")
          (is-true (drawn-p requests a)
                   "a base tile under the hidden pad was not drawn")
          (is-true (drawn-p requests b)
                   "a base tile under the hidden pad was not drawn"))
        (is (null (set-difference (list a b) (owned-windows wm base)))
            "a hidden pad's window covers a base tile")))))

(test a-window-in-a-shown-pad-and-the-current-context-is-drawn-once-in-the-pad
  ;; Composition removes the lower entry (plan-without), so the window is drawn
  ;; once, in the topmost tier that holds it, and the base cell's own plan keeps
  ;; its entry throughout.
  (with-zero-style
    (destructuring-bind (a) (adopted-windows :a)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pads (floats-in-box a) :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (base (presented-cell wm)))
        (summon-pad pad (first (wm-seats wm)) wm)
        (arranged wm)
        (let* ((requests (rendered wm))
               (base-tiles (find-if (lambda (tier)
                                      (and (eq base (tier-cell tier))
                                           (eq :tiled (tier-layer tier))))
                                    (wm-tiers wm))))
          (is (= 1 (times-drawn requests a))
              "the window in the pad and the base was drawn ~D times"
              (times-drawn requests a))
          (is-true (placement-visible-p (plan-placement (cell-plan (cell-of wm pad)) a))
                   "the pad's own plan does not place the window it draws")
          (is (null (plan-placement (tier-plan base-tiles) a))
              "the base's tiles tier still places a window the shown pad draws"))
        (is-true (plan-placement (cell-plan base) a)
                 "the base cell's plan lost its own entry for the window")
        (setf (pad-shown-p wm) nil)
        (arranged wm)
        (let ((requests (rendered wm)))
          (is (= 1 (times-drawn requests a))
              "the hidden pad left the window drawn ~D times"
              (times-drawn requests a))
          (is-true (placement-visible-p (plan-placement (cell-plan base) a))
                   "the base does not draw the window again after the hide"))
        (is-true (plan-placement (cell-plan base) a)
                 "the base cell's plan lost its entry after the hide")))))

(test summon-pad-hides-the-previous-pads-windows-without-moving-them
  (with-zero-style
    (destructuring-bind (a p q) (adopted-windows :a :p :q)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pad "first" :pinned '()
                              :pads (floats-in-box p)
                              :area '(0 0 100 100)))
             (first-pad (find-context wm "first"))
             (second-pad (ensure-pad "second" wm))
             (seat (first (wm-seats wm)))
             (p-float (copy-tree
                       (floating-entry (cell-floating (cell-of wm first-pad)) p))))
        (add-floats (cell-of wm second-pad) (floats-in-box q))
        (register-also wm q)
        (summon-pad first-pad seat wm)
        (arranged wm)
        (let ((before (rendered wm)))
          (is-true (drawn-p before p) "fixture: the first pad's window was not drawn")
          (is-false (drawn-p before q) "the second pad's window was drawn"))
        (summon-pad second-pad seat wm)
        (arranged wm)
        (let ((after (rendered wm)))
          (is-false (drawn-p after p) "the previous pad's window is still drawn")
          (is-true (hidden-p after p) "the previous pad's window was not hidden")
          (is (equalp p-float
                      (floating-entry (cell-floating (cell-of wm first-pad)) p))
              "summoning the second pad moved the previous pad's window")
          (is-true (drawn-p after q) "the second pad's window was not drawn"))
        (is (equal (list p) (cell-windows (cell-of wm first-pad)))
            "summoning the second pad took a window from the first")))))

(test moving-a-float-into-a-hidden-pad-hides-it-and-into-the-shown-pad-draws-it
  (with-zero-style
    (destructuring-bind (a f) (adopted-windows :a :f)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :floating (floats-in-box f) :pinned '() :pads '()
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (seat (first (wm-seats wm)))
             (base (current-context wm)))
        (arranged wm)
        (is-true (drawn-p (rendered wm) f) "fixture: the base float was not drawn")
        (is (eq :moved (move-window-to-cell wm seat f (cell-of wm pad) (cell-of wm base)))
            "fixture: the float did not move into the pad")
        (arranged wm)
        (let ((requests (rendered wm)))
          (is-false (drawn-p requests f) "a window in a hidden pad was drawn")
          (is-true (hidden-p requests f) "a window in a hidden pad was not hidden"))
        (summon-pad pad seat wm)
        (arranged wm)
        (let ((requests (rendered wm)))
          (is (= 1 (times-drawn requests f))
              "the shown pad's window was drawn ~D times" (times-drawn requests f))
          (is-true (drawn-p requests f) "the shown pad's window was not drawn"))
        (is (equal (list f) (cell-windows (cell-of wm pad)))
            "the pad does not hold the window that moved into it")
        (is (null (member f (cell-windows (presented-cell wm))))
            "the window is still in the context it left")))))

(test a-shown-pad-leaves-the-current-contexts-own-floats-drawn
  (with-zero-style
    (destructuring-bind (a f p) (adopted-windows :a :f :p)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :floating (floats-in-box f)
                              :pinned (floats-in-box p) :pads '()
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad")))
        (summon-pad pad (first (wm-seats wm)) wm)
        (arranged wm)
        (let ((requests (rendered wm)))
          (is-true (drawn-p requests a) "the shown pad hid the base tile")
          (is-true (drawn-p requests f) "the shown pad hid the current context's float")
          (is-true (drawn-p requests p) "the shown pad hid the pin"))))))

(test a-shown-pad-is-drawn-again-after-switching-away-and-back
  (with-zero-style
    (destructuring-bind (a b q) (adopted-windows :a :b :q)
      (let* ((wm (make-pad-wm :tree (list 'share-h nil a) :focus (list a)
                              :pads (floats-in-box q) :pinned '()
                              :contexts (list (list :tree (list 'share-h nil b)
                                                    :focus (list b) :name "web"))
                              :area '(0 0 100 100)))
             (pad (find-context wm "pad"))
             (seat (first (wm-seats wm)))
             (home (current-context wm))
             (web (find-context wm "web")))
        (summon-pad pad seat wm)
        (arranged wm)
        (let ((drawn (plan-placement (cell-plan (cell-of wm pad)) q)))
          (is-true (drawn-p (rendered wm) q) "the pad's window was not drawn")
          (switch-to-context wm web)
          (arranged wm)
          (let ((requests (rendered wm)))
            (is-true (drawn-p requests q)
                     "the shown pad's window was lost on a context switch")
            (is-true (drawn-p requests b) "the incoming context's tile was not drawn"))
          (switch-to-context wm home)
          (arranged wm)
          (let ((requests (rendered wm)))
            (is-true (drawn-p requests q)
                     "the pad's window was not drawn again after switching back")
            (is (equalp drawn (plan-placement (cell-plan (cell-of wm pad)) q))
                "the pad's window was drawn again somewhere else")
            (is-true (drawn-p requests a)
                     "the returning context's tile was not drawn")))))))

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
            (let ((failures (calls-named :contained (arranged wm))))
              (is (= 1 (length failures))
                  "the pinned cell's evaluation did not fail: ~S" failures))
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
            (let ((failures (calls-named :contained (arranged wm))))
              (is (= 1 (length failures))
                  "the base cell's evaluation did not fail: ~S" failures))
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

(test render-records-the-layers-it-drew
  (let ((wm (make-pinned-wm)))
    (rendered wm)
    (let ((monitor (focused-monitor wm)))
      (is (equal (list (list (presented-cell wm) :tiled monitor)
                       (list (presented-cell wm) :floating monitor)
                       (list (pinned-cell wm) :floating monitor (pinned-window wm)))
                 (wm-rendered-layers wm))
          "render recorded something other than the layers shown"))))

(test wm-tiers-composes-a-cells-plan-when-read
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (make-pinned-wm :tree (list 'share-h nil a b) :focus (list a)
                                 :area '(0 0 100 100)))
             (cell (presented-cell wm))
             (style (make-style)))
        (replan cell (cell-inputs cell (rect 0 0 100 100) :style style))
        (let* ((before (find-if
                        (lambda (tier)
                          (and (eq cell (tier-cell tier))
                               (eq :tiled (tier-layer tier))))
                        (wm-tiers wm)))
               (before-form (window-form (tier-plan before) a)))
          (is-true before "wm-tiers has no tiled tier for the current cell")
          (replan cell (cell-inputs cell (rect 0 0 400 100) :style style))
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

(test a-run-selected-in-the-base-is-void-and-unoutlined-once-a-pin-has-the-keyboard
  ;; A selection applies only under the focus and history it was made in
  ;; (DEC-083), and moving the focus stores a new history, so a run selected in
  ;; the base is void once the keyboard moves to a pin: no tier draws it.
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
          (arranged wm)
          (is (= 8 (length (outline-strips wm)))
              "fixture: the run's two outlines, four strips each, are not drawn")
          (take-focus seat p wm)
          (arranged wm)
          (is (= 1 (length (selected-items (seat-selection seat) (cell-tree base)
                                           (seat-focus seat base wm)
                                           (seat-stored-history seat))))
              "the base's run still stands for two tiles with the keyboard on the pin")
          (is (zerop (length (outline-strips wm)))
              "~D selection strips are drawn with the keyboard on the pin"
              (length (outline-strips wm)))
          (is (ring-painted-in-p (apply #'append (tier-chromes-of wm)) p
                                 (ring-focus-colours style))
              "the pin's ring is not painted in the focused colour"))))))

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
                                        focus outlined
                                        :monitor (monitor-id (focused-monitor wm)))))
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

;;; A stack of tiers for each monitor (SL-058 PHASE-04): the stacks of the connected
;;; monitors, the one used last on top. A TWO-MONITOR-WM focuses DP-1, so DP-2's
;;; stack is the lower.

(defun stack-of (wm connector &rest contexts)
  "The cells of CONTEXTS, by default WM's current one and its pinned one, for the
monitor on CONNECTOR, bottom to top."
  (loop for context in (or contexts (list (current-context wm) (pinned-context wm)))
        collect (cell-of wm context connector)))

(defun planned (cell tiles &key zoom)
  "Store in CELL a plan made by hand: TILED-PLAN of TILES and ZOOM."
  (setf (orrery.wm::cell-%plan cell) (tiled-plan tiles :zoom zoom)))

(test the-display-is-each-connected-monitors-stack-the-last-used-on-top
  (let* ((wm (make-test-wm :outputs '(("DP-1" (0 0 100 100)) ("DP-2" (100 0 100 100)))))
         (dp-1 (monitor-on wm "DP-1"))
         (dp-2 (monitor-on wm "DP-2")))
    (is (equal (append (stack-of wm "DP-2") (stack-of wm "DP-1")) (shown-cells wm)))
    (is (equal (append (stack-of wm "DP-1") (stack-of wm "DP-2")) (shown-cells wm dp-2))
        "the monitor asked for is not on top")
    (is (equal (stack-of wm "DP-2") (display-cells wm dp-2)))
    (is (every (lambda (cell) (eq dp-2 (cell-monitor wm cell))) (stack-of wm "DP-2")))
    (is (null (cell-monitor wm (make-cell :minter (wm-minter wm))))
        "a cell of no context has a monitor")
    (setf (wm-monitors wm) (list dp-2 dp-1))
    (is (equal (append (stack-of wm "DP-1") (stack-of wm "DP-2")) (shown-cells wm))
        "the order of use did not order the stacks")
    (let ((pad (ensure-pad "notes" wm)))
      (summon-pad pad (first (wm-seats wm)) wm)
      (summon-pad pad nil wm nil dp-1)
      (is (equal (loop for connector in '("DP-1" "DP-2")
                       append (stack-of wm connector (current-context wm)
                                        (pinned-context wm) pad))
                 (shown-cells wm))
          "a stack lacks its own cell of the shown pad"))
    (setf (pad-shown-p wm dp-1) nil
          (pad-shown-p wm dp-2) nil
          (monitor-output dp-2) nil)
    (is (equal (stack-of wm "DP-1") (shown-cells wm))
        "a monitor that is not connected is shown")))

(test with-no-monitor-connected-the-display-is-the-focused-monitors-stack
  (let ((wm (two-monitor-wm)))
    (dolist (monitor (wm-monitors wm))
      (setf (monitor-output monitor) nil))
    (is (equal (display-cells wm (focused-monitor wm)) (shown-cells wm)))))

(test a-displays-plan-is-in-rivers-coordinates
  (with-zero-style
    (destructuring-bind (a b) (adopted-windows :a :b)
      (let* ((wm (register-windows (two-monitor-wm) a b))
             (far (cell-of wm (current-context wm) "DP-2")))
        (tile-last far a b)
        (arranged wm)
        (dolist (window (list a b))
          (let ((tile (placement-rect (plan-placement (cell-plan far) window))))
            (is (equalp tile (rect-intersection tile (rect 100 0 200 100)))
                "~S is not inside DP-2" tile)))))))

(test a-fullscreen-window-hides-nothing-on-the-other-display
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a b))
           (near (cell-of wm))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far b)
      (planned near (list (list a 0 0 100 100)))
      (planned far (list (list b 100 0 200 100)) :zoom (cons b :fullscreen))
      (let ((drawn (mapcar #'tier-cell (drawn-tiers (wm-tiers wm)))))
        (is (member near drawn) "a fullscreen on DP-2 hid DP-1's tiles")
        (is (member far drawn) "the fullscreen tier is not drawn")
        (is (not (member (cell-of wm (pinned-context wm) "DP-2") drawn))
            "a tier above the fullscreen one is drawn")))))

(test a-window-two-displays-hold-is-owned-by-the-one-used-last
  (destructuring-bind (a) (adopted-windows :a)
    (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a))
           (near (cell-of wm))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far a)
      (flet ((is-owner (owner other)
               (is (equal (list a) (owned-windows wm owner)))
               (is (null (owned-windows wm other)))
               (is (eq owner (showing-cell a wm)))))
        (is-owner near far)
        (use-other-display wm)
        (is-owner far near)))))

(test a-cell-not-shown-is-reckoned-in-its-own-monitors-stack
  (destructuring-bind (p q r) (adopted-windows :p :q :r)
    (let* ((wm (register-windows (two-monitor-wm) p q r))
           (hidden (add-context wm))
           (pad (ensure-pad "pad" wm))
           (cell (cell-of wm hidden "DP-2"))
           (pad-cell (cell-of wm pad "DP-2")))
      (tile-last cell p q r)
      (add-floats (cell-of wm (pinned-context wm) "DP-2") (floats-in-box p))
      (add-floats (cell-of wm (pinned-context wm) "DP-1") (floats-in-box q))
      (add-floats pad-cell (floats-in-box q r))
      (flet ((is-reckoned ()
               (is (equal (list r) (owned-windows wm cell))
                   "p is DP-2's pins', q is the display's above")
               (is (equal (list r) (owned-windows wm pad-cell))
                   "q is the display's above")))
        (is-reckoned)
        (setf (monitor-output (monitor-on wm "DP-2")) nil)
        (is-reckoned)))))

(test a-zoom-is-shown-by-the-display-that-owns-the-window
  (with-manage-rules
    (with-zero-style
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a b))
               (far (cell-of wm (current-context wm) "DP-2")))
          (tile-last far b a)
          (mark-in-cell far a :maximized :on)
          (mark-in-cell far b :maximized :on)
          (arranged wm)
          (is (null (plan-zoom-of (cell-plan far) a)) "DP-1 owns a")
          (is (eq :maximized (plan-zoom-of (cell-plan far) b))))))))

(test a-display-used-after-the-keyboards-still-shows-its-zoom
  ;; DP-1's stack lies over DP-2's, but covers nothing of it.
  (with-manage-rules
    (with-zero-style
      (destructuring-bind (a b) (adopted-windows :a :b)
        (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a b))
               (near (cell-of wm))
               (far (cell-of wm (current-context wm) "DP-2")))
          (tile-last far b)
          (mark-in-cell near a :maximized :on)
          (setf (seat-focus (wm-seat wm) far) b)
          (arranged wm)
          (is (eq far (nth-value 1 (shown-focus (wm-seat wm) wm)))
              "fixture: the keyboard is not on DP-2")
          (is (eq :maximized (plan-zoom-of (cell-plan near) a))))))))

(test the-next-tier-is-one-of-the-windows-own-display
  (destructuring-bind (a b g) (adopted-windows :a :b :g)
    (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a b g))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far b)
      (add-floats far (floats-in-box g))
      (flet ((next (window) (next-tier-window (wm-tiers wm) '() window)))
        (is (eq g (next b)))
        (is (eq b (next g)))
        (is (null (next a)) "DP-1 has one tier with a window")))))

;; easing-possible-p is asked of one monitor's stack.
(test a-strip-slides-while-the-other-display-shows-a-fullscreen-window
  (with-drag-session
    (let* ((*style* (strip-style))
           (names '(:a :b :c :d :e :f :g :h))
           (windows (apply #'adopted-windows names)))
      (dolist (full '("DP-1" "DP-2"))
        (let* ((wm (apply #'register-windows
                          (make-test-wm :outputs '(("DP-1" (0 0 1000 600))
                                                   ("DP-2" (1000 0 1000 600)))
                                        :tree (list* 'run-h (slide-params)
                                                     (subseq windows 0 4)))
                          windows))
               (other (if (equal full "DP-1") "DP-2" "DP-1"))
               (covered (cell-of wm (current-context wm) full))
               (sliding (cell-of wm (current-context wm) other)))
          (edit-tree (cell-of wm (current-context wm) "DP-2")
                     (lambda (tree)
                       (declare (ignore tree))
                       (stamped (list* 'run-h (slide-params) (subseq windows 4)))))
          (arranged wm)
          (let ((window (first (cell-windows covered))))
            (planned covered (list (list window 0 0 1000 600))
                     :zoom (cons window :fullscreen)))
          (orrery.wm::advance-strips wm 0)
          (is-true (orrery.wm::cell-drawn-strip wm sliding)
                   "a fullscreen on ~A stopped the strip on ~A" full other)
          (is (null (orrery.wm::cell-drawn-strip wm covered))))))))

(test a-zoomed-float-on-the-other-display-leaves-a-resize-running
  (with-drag-session
    (let* ((wm (grab-ready-wm))
           (f (adopted-window :f :f-node)))
      (set-up-monitor wm "DP-2" :area '(1000 0 1000 600))
      (register-windows wm (window-in wm 'a) (window-in wm 'b) f)
      (let ((far (cell-of wm (current-context wm) "DP-2")))
        (add-floats far (floats-in-box (list f :maximized :on)))
        (arranged wm)
        (rendered wm)
        (is (eq :maximized (plan-zoom-of (cell-plan far) f)) "fixture: f is not zoomed")
        (is (eq :running (drag-after wm 'drag-resize (constantly nil))))))))

;;; Orrery's message is no tier's chrome: MESSAGE-CHROME puts it over one display.

(test the-message-lies-over-the-focused-monitors-area
  (let ((wm (two-monitor-wm)))
    (flet ((message ()
             (run-command wm (lambda ()
                               (orrery.wm::show-message wm "a message")
                               (first (orrery.wm::message-chrome wm)))))
           (lies-in-p (item area)
             (destructuring-bind (x y) (rest (chrome-item-origin item))
               (let ((box (rect x y (chrome-item-width item) (chrome-item-height item))))
                 (equalp box (rect-intersection box area))))))
      (let ((near (message)))
        (is (lies-in-p near (rect 0 0 100 100)) "not on DP-1, which has the focus")
        (use-other-display wm)
        (let ((far (message)))
          (is (lies-in-p far (rect 100 0 200 100)) "it did not follow the focus")
          (is (equal (chrome-item-key near) (chrome-item-key far))
              "the message has a key for each display"))))))

;;; What the pointer meets, over two displays

(test the-pointer-meets-only-its-own-displays-tiers
  (destructuring-bind (a b) (adopted-windows :a :b)
    (let* ((wm (register-windows (two-monitor-wm :tree (list 'share-h nil a)) a b))
           (far (cell-of wm (current-context wm) "DP-2")))
      (tile-last far b)
      ;; a, of DP-1, overhangs DP-2.
      (planned (cell-of wm) (list (list a 0 0 200 100)))
      (planned far (list (list b 200 0 100 100)))
      (flet ((met (point)
               (remove-duplicates
                (loop for tier in (orrery.wm::pointer-tiers wm point)
                      append (mapcar #'car (plan-windows (tier-plan tier))))))
             (on (point)
               (remove-duplicates
                (mapcar #'tier-monitor (orrery.wm::pointer-tiers wm point)))))
        (is (equal (list a) (met '(50 . 50))))
        (is (equal (list b) (met '(150 . 50))) "a press on DP-2 meets DP-1's window")
        ;; No output under the point, and no point: the focused display's.
        (dolist (point (list '(5000 . 50) nil))
          (is (equal (list (focused-monitor wm)) (on point))
              "~S is not on the focused display" point))
        (use-other-display wm)
        (is (equal (list (monitor-on wm "DP-2")) (on '(5000 . 50))))))))

(test a-fullscreen-window-refuses-a-drag-on-its-own-display-only
  (with-drag-session
    (let* ((wm (two-display-grab-wm))
           (far (cell-of wm (current-context wm) "DP-2")))
      (mark-in-cell far (called wm 'c) :fullscreen :on)
      (arranged wm)
      (rendered wm)
      (is-true (plan-fullscreen-p (cell-plan far)) "fixture: nothing is fullscreen")
      (is (drag-pressed-at wm *grab-point*)
          "a fullscreen on DP-2 refused a drag on DP-1")
      (is (null (drag-pressed-at wm *on-dp-2*))
          "a drag started over a fullscreen"))))

(test a-stale-plan-on-the-other-display-refuses-no-press
  ;; A press comes before the ARRANGE of its sequence, which would bring the plan
  ;; up to date: DP-1's is made stale again before each.
  (with-drag-session
    (let ((wm (two-display-grab-wm)))
      (flet ((pressed-over-a-stale-dp-1 (rule point)
               (let ((cell (cell-of wm (current-context wm) "DP-1")))
                 (edit-tree cell (lambda (tree) (tree-set-rule tree :root rule)))
                 (is-false (orrery.wm::cell-plan-current-p wm cell)
                           "fixture: DP-1's plan is current")
                 (drag-pressed-at wm point))))
        (is (null (pressed-over-a-stale-dp-1 'share-v *grab-point*))
            "a press started over a stale plan")
        (is (pressed-over-a-stale-dp-1 'share-h *on-dp-2*)
            "DP-1's stale plan refused a press on DP-2")))))

(test a-panels-zone-is-part-of-its-display
  (let ((wm (two-monitor-wm)))
    (setf (output-non-exclusive-area (monitor-output (monitor-on wm "DP-2")))
          (rect 100 20 200 80))
    (is (equal (list (monitor-on wm "DP-2"))
               (remove-duplicates
                (mapcar #'tier-monitor (orrery.wm::pointer-tiers wm '(150 . 10)))))
        "a point under DP-2's panel is not on DP-2")))
