;;;; The display: a plan split by layer, tiers composed, what render sends, and
;;;; the windows a zoom may be shown for. See design § The display and § Key
;;;; tests.

(in-package #:orrery/tests)

(def-suite* display :in :unit)

;;; The plan split by layer

(test layer-plan-splits-a-plan-into-its-tiles-and-its-floats
  (let* ((plan (split-layer-plan))
         (tiled (layer-plan plan :tiled))
         (floating (layer-plan plan :floating)))
    (is (equal '(a b c) (mapcar #'car (plan-windows tiled)))
        "the tiled layer is not the plan's tiles")
    (is (equal '(f) (mapcar #'car (plan-windows floating)))
        "the floating layer is not the plan's floats")
    (is (equal (container-entry-forms plan) (container-entry-forms tiled))
        "the tiled layer dropped a container")
    (is (equal (remove 'f (bar-forms plan) :key #'second) (bar-forms tiled))
        "the tiled layer's bars are not the tiles'")
    (is-true (find :title (plan-bars tiled) :key #'bar-kind)
             "the tiled layer dropped a title bar")
    (is-true (find :tab (plan-bars tiled) :key #'bar-kind)
             "the tiled layer dropped a tab bar")
    (is (null (plan-containers floating))
        "the floating layer kept a container")
    (is (equal '((:title f))
               (mapcar (lambda (form) (subseq form 0 2)) (bar-forms floating)))
        "the floating layer's bars are not the floats' titles")))

(test layer-plan-keeps-each-layers-own-zoom
  (let* ((plan (two-zoom-plan))
         (tiled (layer-plan plan :tiled))
         (floating (layer-plan plan :floating)))
    (is (eq :maximized (plan-zoom-of plan 'a))
        "fixture: the tile is not maximised")
    (is (eq :maximized (plan-zoom-of plan 'f))
        "fixture: the float is not maximised")
    (is (eq :maximized (plan-zoom-of tiled 'a))
        "the tiled layer lost its own zoom")
    (is (null (plan-zoom-of tiled 'f))
        "the tiled layer kept the float's zoom")
    (is (eq :maximized (plan-zoom-of floating 'f))
        "the floating layer lost its own zoom")
    (is (null (plan-zoom-of floating 'a))
        "the floating layer kept the tile's zoom")))

(test a-layers-plan-still-names-its-cells-tree-history-and-floating-list
  (let ((plan (show-camera (split-layer-plan) (origin-camera))))
    (is-true (plan-camera plan) "fixture: the plan has no camera")
    (dolist (layer '(:tiled :floating))
      (let ((layered (layer-plan plan layer)))
        (is (eq (plan-tree plan) (plan-tree layered))
            "~S lost the plan's tree" layer)
        (is (equal (plan-history plan) (plan-history layered))
            "~S lost the plan's history" layer)
        (is (equal (plan-floating plan) (plan-floating layered))
            "~S lost the floating list" layer)
        (is (eq (plan-style plan) (plan-style layered))
            "~S lost the plan's style" layer)
        (is (eq (plan-area plan) (plan-area layered))
            "~S lost the plan's area" layer)
        (is (eq (plan-camera plan) (plan-camera layered))
            "~S lost the plan's camera" layer)))))

;;; Composition

(test compose-display-omits-a-window-a-higher-tier-holds-and-drops-its-title
  (let* ((lower (evaluated-plan '(share-h () a (tabbed () (share-v () b) c))
                                :history '(b c)
                                :style (barred-style :title-bars t)))
         (higher (tiled-plan '((b 0 0 10 10))))
         (tiers (list (a-tier lower :cell :lower)
                      (a-tier higher :cell :higher :layer :floating)))
         (composed (compose-display tiers))
         (low (tier-plan (first composed)))
         (high (tier-plan (second composed)))
         (group-bar (find-if (lambda (bar)
                               (and (eq :tab (bar-kind bar))
                                    (member 'b (tree-windows (bar-subject bar)))))
                             (plan-bars lower))))
    (is-true (find 'b (plan-bars lower) :key #'bar-subject :test #'eq)
             "fixture: B has no title bar")
    (is-true group-bar
             "fixture: the tabbed group holding B has no tab bar")
    (is-true (plan-placement high 'b)
             "the higher tier lost the window it holds")
    (is (null (plan-placement low 'b))
        "the lower tier kept a window the higher tier holds")
    (is-false (find 'b (plan-bars low) :key #'bar-subject :test #'eq)
              "the lower tier kept B's own title bar")
    (is-true (member group-bar (plan-bars low) :test #'eq)
             "the lower tier dropped the tab bar of the group holding the covered window")
    (is-true (find-if (lambda (bar)
                        (and (eq :title (bar-kind bar))
                             (eq 'a (bar-subject bar))))
                      (plan-bars low))
             "the lower tier dropped a surviving window's own title bar")
    (dolist (window '(a c))
      (is (equal (placement-form (plan-placement lower window))
                 (placement-form (plan-placement low window)))
          "~S moved in the lower tier" window))
    (is (eq :lower (tier-cell (first composed)))
        "the lower tier lost its cell")
    (is (eq :higher (tier-cell (second composed)))
        "the higher tier lost its cell")
    (is (equal '(a b c) (tier-windows (first composed)))
        "the lower tier lost the windows it holds")
    (is (equal '(b) (tier-windows (second composed)))
        "the higher tier lost the windows it holds")))

(test compose-display-omits-a-window-the-higher-tier-holds-even-with-an-empty-plan
  (let* ((lower (tiled-plan '((a 0 0 10 10) (b 10 0 10 10))))
         (higher (make-plan))
         (composed (compose-display
                    (list (a-tier lower :cell :lower)
                          (a-tier higher :cell :higher :layer :floating
                                  :windows '(b)))))
         (low (tier-plan (first composed)))
         (high (tier-plan (second composed))))
    (is (plan-placement low 'a) "the lower tier lost its other window")
    (is (null (plan-placement low 'b))
        "the lower tier kept a window the higher tier holds")
    (is (null (plan-windows high))
        "the empty higher plan gained an entry")))

(test compose-display-leaves-tiers-that-share-no-window-as-they-are
  (let* ((lower (split-layer-plan))
         (higher (tiled-plan '((z 0 0 10 10))))
         (composed (compose-display
                    (list (a-tier lower :cell :lower)
                          (a-tier higher :cell :higher :layer :floating))))
         (low (tier-plan (first composed)))
         (high (tier-plan (second composed))))
    (dolist (pair (list (cons lower low) (cons higher high)))
      (is (equal (plan-literal (car pair)) (plan-literal (cdr pair)))
          "a plan with no shared window changed")
      (is (equal (bar-forms (car pair)) (bar-forms (cdr pair)))
          "a plan with no shared window lost or changed a bar")
      (is (eq (plan-tree (car pair)) (plan-tree (cdr pair)))
          "a plan with no shared window lost its tree"))
    (is (equal '(a b c f) (tier-windows (first composed)))
        "the lower tier lost the windows it holds")
    (is (equal '(z) (tier-windows (second composed)))
        "the higher tier lost the windows it holds")))

(test compose-display-keeps-the-plan-of-a-tier-no-higher-tier-narrows
  (let* ((lower (split-layer-plan))
         (higher (tiled-plan '((z 0 0 10 10))))
         (composed (compose-display
                    (list (a-tier lower :cell :lower)
                          (a-tier higher :cell :higher :layer :floating)))))
    (is (eq lower (tier-plan (first composed)))
        "composition copied a plan that lost no window entry and no bar")
    (is (eq higher (tier-plan (second composed)))
        "composition copied the plan of the topmost tier")))

;;; What the display draws

(test display-render-operations-shows-each-tiers-windows-and-hides-the-rest
  (let* ((lower (tiled-plan '((a 0 0 10 10) (b 10 0 10 10))))
         (higher (tiled-plan '((c 0 0 10 10))))
         (tiers (list (a-tier lower :cell :lower)
                      (a-tier higher :cell :higher :layer :floating
                              :windows '(b c))))
         (operations
           (display-render-operations
            (compose-display tiers)
            '(a b c d)
            (lambda (window) (declare (ignore window)) (values 10 10)))))
    (is (equal '(a c) (mapcar #'second (calls-named :show operations)))
        "the display did not show each tier's windows")
    (is (equal '(b d) (mapcar #'second (calls-named :hide operations)))
        "the display did not hide the live windows no tier places")))

;;; Which windows a higher tier holds (SL-029 PHASE-12, DEC-271)

(test covering-windows-answers-what-is-owned-above-each-tier
  (let* ((lower (tiled-plan '((a 0 0 10 10))))
         (empty-middle (make-plan))
         (topmost (tiled-plan '((c 0 0 10 10))))
         (tiers (list (a-tier lower :cell :lower)
                      (a-tier empty-middle :cell :middle :layer :floating
                              :windows '(b))
                      (a-tier topmost :cell :top :layer :floating)))
         (covering (covering-windows tiers)))
    (is (null (plan-windows empty-middle))
        "fixture: the middle tier's plan is not empty")
    (is (equal '((b c) (c) ()) covering)
        "covering-windows did not answer every tier above each tier: ~S"
        covering)))

;;; What a display cuts at its edge: each tier by its own monitor's rect

(defun display-operations (entries &key (cut-of (constantly nil)) clipped (size '(10 10)))
  "What DISPLAY-RENDER-OPERATIONS answers for a tier on each monitor of ENTRIES, a list of
\(MONITOR . PLACED), PLACED as TILED-PLAN takes it. CUT-OF maps a monitor to its cut rect,
CLIPPED is the windows that have a clip, and every client reports SIZE."
  (let ((tiers (loop for (monitor . placed) in entries
                     collect (a-tier (tiled-plan placed) :cell monitor :monitor monitor))))
    (display-render-operations
     tiers '() (lambda (window) (declare (ignore window)) (values-list size))
     (lambda (tier) (funcall cut-of (tier-monitor tier)))
     (lambda (window) (member window clipped)))))

(defun window-clips (operations)
  (calls-named :window-clip operations))

(test a-window-is-clipped-to-its-own-monitors-rect-in-its-own-frame
  ;; a is centred in its tile, 5 right of it and 3 below
  (let ((operations (display-operations
                     '((:left (a 0 0 20 16)) (:right (b 120 10 20 16)))
                     :cut-of (lambda (monitor)
                               (if (eq :left monitor) (rect 0 0 15 100) (rect 100 0 30 100)))
                     :size '(10 10))))
    (is (equal '((:window-clip a -5 -3 15 100) (:window-clip b -25 -13 30 100))
               (window-clips operations)))
    (is (equal '(a b) (mapcar #'second (calls-named :show operations))))
    (is (equal '((:show a) (:position a 5 3) (:clip a -5 -3 20 16)
                 (:window-clip a -5 -3 15 100))
               (subseq operations 0 4)))))

(test a-window-wholly-outside-its-monitors-rect-is-hidden
  (let ((operations (display-operations
                     '((:left (a 100 0 20 16) (b 0 200 20 16) (c 99 0 20 16)))
                     :cut-of (constantly (rect 0 0 100 100)))))
    (is (equal '((:hide a) (:hide b)) (subseq operations 0 2)))
    (is (equal '(c) (mapcar #'second (calls-named :show operations))))))

(test a-cut-that-has-stopped-is-turned-off-with-a-box-of-no-size
  (let ((operations (display-operations '((:left (a 0 0 10 10) (b 10 0 10 10)))
                                        :clipped '(a))))
    (is (equal '((:window-clip a 0 0 0 0)) (window-clips operations)))
    (is (equal '(:show :position :clip :window-clip :show :position :clip)
               (kinds operations)))))

;;; Which tiers a fullscreen window leaves drawn (RV-147 F-8)

(test drawn-tiers-keeps-every-tier-when-none-shows-a-fullscreen-window
  (let* ((base (tiled-plan '((a 0 0 10 10))))
         (floats (tiled-plan '((f 0 0 10 10))))
         (tiers (list (a-tier base :cell :base)
                      (a-tier floats :cell :base :layer :floating)
                      (a-tier floats :cell :pin :layer :floating))))
    (is (equal '(:base :base :pin) (mapcar #'tier-cell (drawn-tiers tiers)))
        "a display with no fullscreen window left a tier out")))

(test drawn-tiers-stops-above-the-first-fullscreen-tier
  (let* ((base (tiled-plan '((a 0 0 10 10))))
         (fullscreen (tiled-plan '((f 0 0 10 10)) :zoom (cons 'f :fullscreen)))
         (top (tiled-plan '((g 0 0 10 10))))
         (tiers (list (a-tier base :cell :base)
                      (a-tier fullscreen :cell :middle :layer :floating)
                      (a-tier top :cell :top :layer :floating))))
    (is (plan-fullscreen-p fullscreen) "fixture: the middle tier is not fullscreen")
    (is (equal '(:base :middle) (mapcar #'tier-cell (drawn-tiers tiers)))
        "the tiers above a fullscreen one were drawn")))

(test drawn-tiers-keeps-a-fullscreen-bottom-tier-alone
  (let* ((fullscreen (tiled-plan '((a 0 0 10 10)) :zoom (cons 'a :fullscreen)))
         (top (tiled-plan '((f 0 0 10 10))))
         (tiers (list (a-tier fullscreen :cell :base)
                      (a-tier top :cell :top :layer :floating))))
    (is (equal '(:base) (mapcar #'tier-cell (drawn-tiers tiers)))
        "a tier above a fullscreen bottom tier was drawn")))

(test drawn-tiers-draws-every-tier-when-the-zoom-is-only-maximised
  (let* ((base (tiled-plan '((a 0 0 10 10))))
         (maximised (tiled-plan '((f 0 0 10 10)) :zoom (cons 'f :maximized)))
         (tiers (list (a-tier base :cell :base)
                      (a-tier maximised :cell :middle :layer :floating))))
    (is (not (plan-fullscreen-p maximised)) "fixture: the middle tier is fullscreen")
    (is (equal '(:base :middle) (mapcar #'tier-cell (drawn-tiers tiers)))
        "a maximised tier stopped the tiers above it")))

(test drawn-tiers-stops-within-each-monitors-stack
  (let* ((plain (tiled-plan '((a 0 0 10 10))))
         (full (tiled-plan '((f 0 0 10 10)) :zoom (cons 'f :fullscreen)))
         (tiers (list (a-tier full :cell :b1 :monitor :b)
                      (a-tier plain :cell :b2 :monitor :b)
                      (a-tier plain :cell :a1 :monitor :a)
                      (a-tier full :cell :a2 :monitor :a)
                      (a-tier plain :cell :a3 :monitor :a))))
    (is (equal '(:b1 :a1 :a2) (mapcar #'tier-cell (drawn-tiers tiers))))))

(test next-tier-window-goes-round-one-monitors-tiers
  (let ((tiers (list (a-tier (tiled-plan '((b 0 0 10 10))) :cell :b1 :monitor :b)
                     (a-tier (tiled-plan '((g 0 0 10 10))) :cell :b2 :monitor :b)
                     (a-tier (tiled-plan '((a 0 0 10 10))) :cell :a1 :monitor :a))))
    (is (eq 'g (next-tier-window tiers '() 'b)))
    (is (eq 'b (next-tier-window tiers '() 'g)))
    (is (null (next-tier-window tiers '() 'a)))))

(test zoomed-float-drawn-p-answers-for-each-display
  ;; Each tier, bottom to top, is (LAYER ZOOM): one window, showing ZOOM.
  (loop for (name drawn-p . tiers)
          in '(("no zoom" nil (:tiled nil) (:floating nil))
               ("a fullscreen float" t (:tiled nil) (:floating :fullscreen))
               ("a maximised float" t (:tiled nil) (:floating :maximized))
               ("a fullscreen tile" nil (:tiled :fullscreen) (:floating nil))
               ("a maximised tile" nil (:tiled :maximized) (:floating nil))
               ("a maximised float over a maximised tile" t
                (:tiled :maximized) (:floating :maximized))
               ("a maximised float behind a fullscreen tile" nil
                (:tiled :fullscreen) (:floating :maximized))
               ("a maximised pin behind a fullscreen tile" nil
                (:tiled :fullscreen) (:floating nil) (:floating :maximized))
               ("a tile and a pin both fullscreen" t
                (:tiled :fullscreen) (:floating nil) (:floating :fullscreen))
               ("a fullscreen float in a tier below a fullscreen tile" nil
                (:floating :fullscreen) (:tiled :fullscreen))
               ("a maximised pin over an ordinary float" t
                (:tiled nil) (:floating nil) (:floating :maximized))
               ("a maximised float under an ordinary pin" t
                (:tiled nil) (:floating :maximized) (:floating nil)))
        for display = (loop for (layer zoom) in tiers
                            collect (a-tier (tiled-plan '((a 0 0 10 10))
                                                        :zoom (and zoom (cons 'a zoom)))
                                            :layer layer))
        do (is (eq drawn-p (and (zoomed-float-drawn-p display) t)) "~A" name)))

;;; Which zoom a tier may show

(test show-zoom-shows-only-a-subject-the-cells-tiers-own
  (let* ((plan (two-zoom-plan :shown-p nil))
         (owned (show-zoom plan #'no-requests *output-rect*))
         (unowned (show-zoom plan #'no-requests *output-rect*
                             (lambda (window) (declare (ignore window)) nil)))
         (float-excluded (show-zoom plan #'no-requests *output-rect*
                                    (lambda (window) (not (eq window 'f))))))
    (is (eq :maximized (plan-zoom-of owned 'f))
        "fixture: with every window owned, F does not show its maximised zoom")
    (is (eq plan unowned)
        "a plan whose subjects no tier owns showed a zoom")
    (is (null (plan-zooms unowned))
        "the unowned plan recorded a zoom")
    (is (eq :maximized (plan-zoom-of float-excluded 'a))
        "the tile's zoom did not stand when only the float's was unowned")
    (is (null (plan-zoom-of float-excluded 'f))
        "the unowned float's zoom was shown")))

(test show-zoom-shows-no-tile-zoom-for-a-tiles-subject-owned-elsewhere
  (let* ((plan (two-zoom-plan :shown-p nil))
         (shown (show-zoom plan #'no-requests *output-rect*))
         (tile-excluded (show-zoom plan #'no-requests *output-rect*
                                   (lambda (window) (not (eq window 'a))))))
    (is (eq :maximized (plan-zoom-of shown 'a))
        "fixture: the tile resolves no maximised zoom")
    (is (null (plan-zoom-of tile-excluded 'a))
        "the tile zoomed for a subject no tier of its cell owns")
    (is (eq :maximized (plan-zoom-of tile-excluded 'f))
        "the float's zoom did not stand when the tile's subject was unowned")
    (is-true (placement-visible-p (plan-placement tile-excluded 'b))
             "the unowned tile's zoom hid the cell's other tiles")))

;;; The plan a cell aims at is what it owns (SL-029 PHASE-07, EX-3).
;;; OWNED-PLAN keeps a window entry only for a window the cell owns, and a bar
;;; only where an owned window lies under its subject: a covered window's place
;;; is no candidate, and neither is a folded group with nothing left under it.

(test owned-plan-drops-covered-windows-and-groups-with-nothing-left-under-them
  (let* ((plan (split-layer-plan))
         (tab (find :tab (plan-bars plan) :key #'bar-kind)))
    (is-true tab "fixture: the tab group publishes a tab bar")
    ;; a covered window's entry goes; the group it lies in keeps its bar
    (let ((owned (owned-plan plan (list 'a 'b))))
      (is (equal '(a b) (mapcar #'car (plan-windows owned)))
          "the covered window's entry stayed, or an owned one went")
      (is-true (find tab (plan-bars owned) :test #'eq)
               "the bar of a group with an owned window under it went"))
    ;; a group with no owned window under it is no candidate at all
    (let ((owned (owned-plan plan (list 'a))))
      (is (equal '(a) (mapcar #'car (plan-windows owned)))
          "a covered window's entry stayed")
      (is (null (find (bar-subject tab) (plan-bars owned)
                      :key #'bar-subject :test #'eq))
          "the bar of a group with no owned window under it stayed"))
    ;; with nothing to drop the plan itself answers
    (is (eq plan (owned-plan plan (mapcar #'car (plan-windows plan))))
        "a plan with nothing to drop came back as a copy")))
