;;;; A strip that slides, on a hand-built WM with its clock rebound: what each
;;;; render draws, what the motion handoff holds, and what puts the strip at rest. The
;;;; step under test is advance-strips, which render runs first.

(in-package #:orrery/tests)

(def-suite* motion :in :unit)

;;; A strip with room to slide: SLIDE-PARAMS' half-width columns over 1000 by 600
;;; under STRIP-STYLE, whose viewport is x 20..980, so the windows of a to d are at
;;; x 27, 507, 987 and 1467 on the canvas. With a focused the camera is 0; with d
;;; focused it is 960, the furthest it goes. A scroll from a to d therefore starts
;;; 960 px right of rest, and at a linear 100 ms it is at 720, 480, 240 and 0 after
;;; 25, 50, 75 and 100 ms.

(defmacro with-strip ((wm now &rest arguments) &body body)
  "Run BODY with WM, which has drawn the strip a to d at rest with a focused, and
the motion clock answering NOW, a variable that starts at 1000. ARGUMENTS are
PINNED-GRAB-WM's: the pinned context is empty without :PINNED."
  `(with-drag-session
     (let ((*style* (strip-style)))
       (with-clock (motion-instant ,now 1000)
         (let ((,wm (pinned-grab-wm ,@arguments :form `(run-h ,(slide-params) a b c d)
                                                :pinned '())))
           ,@body)))))

(defmacro with-slide ((wm now &rest arguments) &body body)
  "Run BODY as WITH-STRIP does, with WM in mid-slide: d took the focus at 1000, and
a render at NOW, 1050, has drawn the strip 480 px right of rest, which is checked."
  `(with-strip (,wm ,now ,@arguments)
     (frame-after ,wm (focusing ,wm 'd))
     (setf ,now 1050)
     (is-drawn-at 480 ,wm (frame-after ,wm))
     ,@body))

(defun focusing (wm name)
  "Work that gives the window NAME of WM's current cell the focus."
  (lambda () (user-focus (primary-seat wm) (window-in wm name) wm)))

(defun frame-after (wm &rest work)
  "The requests of WM's next render, after a manage sequence that runs WORK."
  (let ((managed (apply #'manage-after-posting wm work)))
    (is (null (calls-named :error managed)) "the manage failed: ~S" managed))
  (next-frame wm))

(defun next-frame (wm)
  "The requests of WM's next render, with no manage sequence before it."
  (let ((*wm* wm)) (rendered wm)))

(defun sent-x (requests window)
  "The x of the tile REQUESTS, a render's, draw WINDOW in: where its client is, and
how far into the client the clip starts."
  (let ((sent (window-requests window requests)))
    (+ (third (first (calls-named :set-position sent)))
       (third (first (calls-named :set-content-clip-box sent))))))

(defun is-drawn-at (offset wm requests)
  "Check that REQUESTS, WM's last render's, drew every shown tile of the current cell
OFFSET px right of its place in the stored plan, and that the motion handoff is full
just when OFFSET is not 0."
  (let ((offsets (loop for (window . placed) in (plan-windows
                                                 (layer-plan (shown-plan wm) :tiled))
                       when (placement-visible-p placed)
                         collect (- (sent-x requests window)
                                    (rect-x (placement-rect placed))))))
    (is (equal (list offset) (remove-duplicates offsets))
        "the tiles are drawn at ~S, not ~D px right of rest" offsets offset))
  (is (eq (/= 0 offset) (and (handoff-value (wm-motion-handoff wm)) t))
      "the handoff holds ~S at an offset of ~D"
      (handoff-value (wm-motion-handoff wm)) offset))

;;; The slide

(test a-focus-scroll-slides-and-ends-on-the-target
  "Each render draws the strip where the clock puts it, with a manage before it or
without one, and the last one draws it where it would have jumped to."
  (with-strip (wm now)
    (is-drawn-at 0 wm (next-frame wm))
    (is-drawn-at 960 wm (frame-after wm (focusing wm 'd)))
    (loop for (instant offset managed-p) in '((1025 720 t) (1050 480 nil) (1075 240 nil)
                                              (1100 0 t) (1200 0 nil))
          do (setf now instant)
             (is-drawn-at offset wm (if managed-p (frame-after wm) (next-frame wm))))))

;;; Commands and queries read the target layout, not the drawn strip

(defun layout-readings (wm)
  "What a reader learns of WM's layout: the stored plan's windows, the camera and the
TREE query."
  (list (windows-literal (shown-plan wm))
        (cell-camera (presented-cell wm))
        (run-command wm #'orrery.commands::tree)))

(test the-layout-is-the-same-during-a-slide
  "The stored plan's window forms, the camera and the TREE query answer alike in
mid-slide and after it, each after a manage."
  (with-slide (wm now)
    (let ((during (layout-readings wm)))
      (setf now 1100)
      (is-drawn-at 0 wm (frame-after wm))
      (let ((after (layout-readings wm)))
        (is (equalp during after)
            "the layout changed during the slide: ~S to ~S" during after)))))

(defun command-answers (wm)
  "What two commands that read the layout answer with d focused: the window to the
left of it, and the box it gets as it first floats."
  (run-command wm #'focus :left)
  (let ((left (focused-name wm))
        (d (window-in wm 'd)))
    (take-focus (primary-seat wm) d wm)
    (run-command wm #'toggle-floating)
    (list left (floating-box (presented-cell wm) d))))

(test a-command-in-mid-slide-reads-the-layout-at-rest
  (let ((at-rest (with-strip (wm now :focus '(d)) (command-answers wm))))
    (is (eq 'c (first at-rest)))
    (is (equalp at-rest (with-slide (wm now) (command-answers wm))))))

(test the-renders-of-a-slide-publish-nothing
  "A slide publishes once for the focus change; its ticks publish nothing more."
  (with-strip (wm now)
    (multiple-value-bind (recorder calls) (publish-recorder)
      (add-state-subscriber wm recorder)
      (is-drawn-at 0 wm (frame-after wm))
      (let ((before (call-count calls)))
        (is-true (plusp before) "fixture: the recorder has published nothing")
        (is-drawn-at 960 wm (frame-after wm (focusing wm 'd)))
        (is (= (1+ before) (call-count calls))
            "the scroll published ~D times" (- (call-count calls) before))
        (let ((settled (call-count calls)))
          (loop for (instant offset) in '((1025 720) (1050 480) (1075 240)
                                          (1100 0))
                do (setf now instant)
                   (is-drawn-at offset wm (frame-after wm))
                   (is (= settled (call-count calls))
                       "the render at ~D published" instant)))))))

(test a-render-at-rest-writes-nothing-to-the-handoff
  "The motion handoff is written once to start a slide and once to end it,
never at rest or on a tick."
  (with-strip (wm now)
    (let ((writes '()))
      (with-steps-before ((handoff-put (handoff value)
                           (when (eq handoff (wm-motion-handoff wm))
                             (push value writes))))
        (is-drawn-at 0 wm (next-frame wm))
        (is-drawn-at 0 wm (frame-after wm))
        (is-drawn-at 0 wm (next-frame wm))
        (is (null writes) "a render at rest wrote ~S" (reverse writes))
        (is-drawn-at 960 wm (frame-after wm (focusing wm 'd)))
        (loop for (instant offset) in '((1025 720) (1050 480) (1075 240))
              do (setf now instant)
                 (is-drawn-at offset wm (next-frame wm)))
        (is-true (and (= 1 (length writes)) (first writes))
                 "the slide wrote ~S" (reverse writes))
        (setf now 1100)
        (is-drawn-at 0 wm (next-frame wm))
        (is-true (and (= 2 (length writes)) (null (first writes)))
                 "ending the slide wrote ~S" (reverse writes))
        (is-drawn-at 0 wm (next-frame wm))
        (is-drawn-at 0 wm (next-frame wm))
        (is (= 2 (length writes)) "further renders wrote ~S" (reverse writes))))))

(test a-removed-context-leaves-no-drawn-strip
  "Removing the current context mid-slide leaves its cell no drawn strip at the
next render and empties the handoff."
  (with-slide (wm now)
    (let ((cell (presented-cell wm)))
      (is-true (assoc cell (wm-drawn-strips wm))
               "fixture: the slide's cell has no drawn strip")
      (warnings-from (lambda () (remove-context wm (current-context wm))))
      (next-frame wm)
      (is (null (assoc cell (wm-drawn-strips wm)))
          "the removed cell still has a drawn strip")
      (is (null (handoff-value (wm-motion-handoff wm)))
          "the handoff still holds ~S"
          (handoff-value (wm-motion-handoff wm))))))

(test the-first-render-draws-the-strip-at-rest
  "A strip whose first render follows a scroll is drawn at rest there, and the
next scroll back to a slides from -960."
  (with-strip (wm now)
    (setf (wm-drawn-strips wm) '())
    (is-drawn-at 0 wm (frame-after wm (focusing wm 'd)))
    (is-drawn-at -960 wm (frame-after wm (focusing wm 'a)))))

(test a-render-reads-the-motion-clock-once
  "A render reads the motion clock once, in its one ADVANCE-STRIPS pass."
  (with-slide (wm now)
    (let ((calls 0))
      (with-steps-before ((motion-instant () (incf calls)))
        (is-drawn-at 480 wm (next-frame wm)))
      (is (= 1 calls) "a render read the motion clock ~D times" calls))))

;;; Drawn at rest where it would otherwise slide. Each is checked at an instant when
;;; a slide would still be running.

(defun ruling (wm rule)
  "Work that gives the root of WM's current cell RULE; it keeps each rule's params."
  (lambda () (run-command wm #'set-rule rule :root)))

(defun switching (wm context)
  "Work that makes CONTEXT WM's current one."
  (lambda () (switch-to-context wm context)))

(defun is-resting (wm)
  "Check that WM's last render, which did not show the strip, recorded none and left
the motion handoff empty."
  (is (null (wm-drawn-strips wm)))
  (is (null (handoff-value (wm-motion-handoff wm)))))

(test a-context-switch-draws-the-strip-at-rest
  "Away and back, with a focus taken meanwhile that moves the camera, and in
mid-slide."
  (with-strip (wm now)
    (let ((home (current-context wm))
          (cell (presented-cell wm))
          (d (window-in wm 'd)))
      (frame-after wm (switching wm (trailing-context wm)))
      (focus-in-order (primary-seat wm) cell (list d))
      (is-drawn-at 0 wm (frame-after wm (switching wm home)))
      (is (= 960 (camera-slide (cell-camera cell))) "fixture: the camera did not move")))
  (with-slide (wm now)
    (let ((home (current-context wm)))
      (frame-after wm (switching wm (trailing-context wm)))
      (is-resting wm)
      (is-drawn-at 0 wm (frame-after wm (switching wm home))))))

(test a-rule-change-draws-the-strip-at-rest
  "To another rule and back, from rest and in mid-slide."
  (with-strip (wm now)
    (is-drawn-at 0 wm (frame-after wm (ruling wm 'share-h)))
    (is-drawn-at 0 wm (frame-after wm (focusing wm 'd) (ruling wm 'run-h)))
    (is-drawn-at -960 wm (frame-after wm (focusing wm 'a))))
  (with-slide (wm now)
    (is-drawn-at 0 wm (frame-after wm (ruling wm 'share-h)))
    (is-drawn-at 0 wm (frame-after wm (ruling wm 'run-h)))))

(test a-tile-zoom-draws-the-strip-at-rest
  "A tile zoomed as it is scrolled to, and in mid-slide; then the zoom's end, with a
scroll. The strip slides again after that."
  (dolist (zoom '(toggle-maximized toggle-fullscreen))
    (flet ((zooming (wm) (lambda () (run-command wm zoom)))
           (is-zoomed (wm)
             (is-true (plan-zooms (shown-plan wm)) "fixture: ~A did not zoom" zoom)
             (is-resting wm)))
      (with-strip (wm now)
        (frame-after wm (focusing wm 'd) (zooming wm))
        (is-zoomed wm))
      (with-slide (wm now)
        (frame-after wm (zooming wm))
        (is-zoomed wm)
        (is-drawn-at 0 wm (frame-after wm (zooming wm) (focusing wm 'a)))
        (is-drawn-at 960 wm (frame-after wm (focusing wm 'd)))))))

(defun shown-in-pad (wm float)
  "Float FLOAT, a window, in WM's pad, and summon the pad; return FLOAT."
  (let ((pad (ensure-pad "pad" wm)))
    (add-floats (context-cell pad) (floats-in-box float))
    (summon-pad pad (primary-seat wm) wm)
    float))

(defmacro with-each-float-place ((wm now cell float) &body body)
  "Run BODY with WM in mid-slide, as WITH-SLIDE does, once for each place of FLOAT, a
focused float: the strip's own CELL, the pinned context's and a pad's."
  (let ((place (gensym "PLACE")))
    `(dolist (,place '(:own :pinned :pad))
       (with-slide (,wm ,now :floating (when (eq :own ,place) (floats-in-box 'p))
                             :pinned (when (eq :pinned ,place) (floats-in-box 'p)))
         (let* ((,float (ecase ,place
                          (:own (window-in ,wm 'p))
                          (:pinned (pinned-window ,wm))
                          (:pad (let ((p (boxed-window :p)))
                                  (register-also ,wm p)
                                  (shown-in-pad ,wm p)))))
                (,cell (first (window-cells ,wm ,float))))
           (take-focus (primary-seat ,wm) ,float ,wm)
           ,@body)))))

(defun some-tier-p (predicate wm)
  "True when PREDICATE holds for the plan of a tier of WM's display."
  (some predicate (mapcar #'tier-plan (wm-tiers wm))))

(test a-fullscreen-float-draws-the-strip-at-rest
  "In mid-slide, and on the manage that uncovers the strip, with a scroll."
  (with-each-float-place (wm now cell float)
    (frame-after wm (lambda () (mark-in-cell cell float :fullscreen :on)))
    (is-true (some-tier-p #'plan-fullscreen-p wm) "fixture: nothing is fullscreen")
    (is-resting wm)
    (is-drawn-at 0 wm (frame-after
                       wm (lambda () (mark-in-cell cell float :fullscreen nil))
                       (focusing wm 'a)))))

(test a-maximised-float-leaves-the-slide-running
  (with-each-float-place (wm now cell float)
    (let ((requests (frame-after
                     wm (lambda () (mark-in-cell cell float :maximized :on)))))
      (is-true (some-tier-p #'plan-zooms wm) "fixture: nothing is maximised")
      (is-drawn-at 480 wm requests)
      (is (= 1 (length (wm-drawn-strips wm))) "a tier of floats was recorded as a strip")
      (setf now 1075)
      (is-drawn-at 240 wm (next-frame wm)))))

(test a-closed-handoff-draws-the-strip-at-rest
  "With no ticker left to finish a slide, none starts, and one under way ends."
  (with-strip (wm now)
    (handoff-close (wm-motion-handoff wm))
    (is-drawn-at 0 wm (frame-after wm (focusing wm 'd))))
  (with-slide (wm now)
    (handoff-close (wm-motion-handoff wm))
    (is-drawn-at 0 wm (next-frame wm))))

;;; The window a slide starts from

(test a-pinned-float-is-not-the-held-window
  "d is a tile of the strip, last drawn as a float of a tier above it. One sequence
hides that tier, focuses d and puts b before a. a was drawn in the strip at x 27 and
its place is now 507 - 960, so the slide starts 480 right of rest. Held by d, which the
strip never drew, it would start at 1467 - 507 = 960."
  (dolist (tier '(:pinned :pad))
    (with-strip (wm now :pinned (when (eq :pinned tier) (floats-in-box 'd)))
      (when (eq :pad tier) (shown-in-pad wm (window-in wm 'd)))
      (frame-after wm)
      (is-drawn-at 480 wm
                   (frame-after wm
                                (lambda () (setf (tier-shown-p tier wm) nil))
                                (lambda ()
                                  (edit-tree (presented-cell wm)
                                             (lambda (tree)
                                               (tree-swap-items tree (window-in wm 'a)
                                                                (window-in wm 'b)))))
                                (focusing wm 'd))))))

;;; Invalid settings

(defun setting (wm &rest settings)
  "Work that gives the root of WM's current cell SETTINGS, a plist of params."
  (lambda ()
    (loop for (key value) on settings by #'cddr
          do (edit-tree (presented-cell wm)
                        (lambda (tree) (tree-set-param tree :root key value))))))

(defun motion-warnings (requests)
  "The text of each warning of REQUESTS but those of the chrome, which a hand-built WM
cannot draw."
  (remove-if (lambda (text) (search "chrome operation" text))
             (mapcar #'second (calls-named :warning requests))))

(test an-invalid-setting-warns-once
  "Setting it warns of nothing. Each scroll is drawn at rest, and the first of its
renders names each bad param and its value."
  (loop for settings in '((:duration -5) (:easing :bounce)
                          (:duration "fast" :easing "slow"))
        do (with-strip (wm now)
             (flet ((warnings (requests)
                      (is-drawn-at 0 wm requests)
                      (motion-warnings requests)))
               (is (null (warnings (frame-after wm (apply #'setting wm settings)))))
               (let ((scroll (warnings (frame-after wm (focusing wm 'd)))))
                 (is (= 1 (length scroll)) "~S" scroll)
                 (dolist (part settings)
                   (is (search (format nil "~S" part) (first scroll) :test #'char-equal)
                       "~S does not name ~S" scroll part)))
               (is (null (warnings (frame-after wm))))
               (is (null (warnings (next-frame wm))))
               (is (= 1 (length (warnings (frame-after wm (focusing wm 'a))))))))))

(test a-setting-is-not-reported-when-the-held-window-stays
  "Removing a moves the camera from 960 to 480 and leaves d where it was."
  (with-strip (wm now :focus '(d))
    (frame-after wm (setting wm :easing :bounce))
    (let* ((a (window-in wm 'a))
           (cell (presented-cell wm))
           (requests (frame-after wm (lambda () (cell-remove-windows cell (list a))))))
      (is (= 480 (camera-slide (cell-camera cell)))
          "fixture: the camera did not move")
      (is-drawn-at 0 wm requests)
      (is (null (motion-warnings requests))))))

;;; The chrome of a strip that slides, and a press on it

(defmacro with-chrome-recorded ((operations) &body body)
  "Run BODY with OPERATIONS, a variable, holding the chrome operations of the last
render. The live table follows them as the applier would have it, each surface
under its item's key as its role; nothing is drawn."
  `(let ((,operations '()))
     (declare (ignorable ,operations))
     (call-with-definitions
      (list (cons 'apply-chrome
                  (lambda (wm new)
                    (setf ,operations new)
                    (loop for (kind argument) in new
                          do (if (eq :destroy kind)
                                 (remhash argument (wm-chrome wm))
                                 (let ((key (chrome-item-key argument)))
                                   (a-live-surface wm key key argument))))))
            (cons 'orrery.wm::raise-chrome (constantly nil)))
      (lambda () ,@body))))

(defmacro with-chromed-strip ((wm now operations &rest arguments) &body body)
  "Run BODY as WITH-STRIP and WITH-CHROME-RECORDED do, over a strip with two coloured
rings and 20 px bars whose last column is tabbed, d and e. The bar is 464 wide, at x
508 with the camera at 960: d's tab is its left half and e's its right."
  `(with-strip (,wm ,now ,@arguments
                    :form `(run-h ,(slide-params) a b c (tabbed () d e)))
     (setf *style* (barred-style :padding '(10 20 10 20)))
     (with-chrome-recorded (,operations)
       (frame-after ,wm)
       ,@body)))

(defun live-tab-bar (wm)
  "The live item of WM's one tab bar."
  (find 2 (orrery.wm::live-chrome-items wm)
        :key (lambda (item) (length (chrome-item-press-regions item)))))

(test the-chrome-of-a-sliding-strip-is-moved-and-not-redrawn
  "Each bar and ring strip is as far from its place at rest as the tiles are."
  (with-chromed-strip (wm now operations)
    (flet ((places ()
             (loop for item in (orrery.wm::live-chrome-items wm)
                   for (nil x y) = (chrome-item-origin item)
                   collect (list (chrome-item-key item) x y))))
      (frame-after wm (focusing wm 'd))
      (let ((frames (loop for (instant offset) in '((1000 960) (1050 480) (1075 240)
                                                    (1100 0))
                          do (setf now instant)
                             (is-drawn-at offset wm (next-frame wm))
                             (is (subsetp (kinds operations) '(:move)))
                          collect (cons offset (places)))))
        (is (equal '(:bar :ring)
                   (sort (remove-duplicates (mapcar #'chrome-key-kind
                                                    (mapcar #'first (places))))
                         #'string<))
            "fixture: the chrome is not a bar and rings")
        (loop for (offset . drawn) in frames
              do (is (equalp (loop for (key x y) in (places)
                                   collect (list key (+ x offset) y))
                             drawn)
                     "the chrome is not ~D px right of rest" offset))))))

(test a-press-on-a-moving-bar-focuses-the-tab-drawn-there
  "It is the tab drawn under the pointer, where the bar at rest has the other one, and
where the bar of the frame before had."
  ;; The bar is at x 748 at 1075, 700 at 1080 and 508 at rest, and its second tab
  ;; starts 232 further right.
  (loop for (x . tabs) in '((792 d d e)
                            (942 d e e))
        for (nil drawn) = tabs
        do (with-chromed-strip (wm now operations)
             (flet ((tab-at (instant offset)
                      (setf now instant)
                      (is-drawn-at offset wm (next-frame wm))
                      (window-proxy (press-region-window
                                     (pressed-region (live-tab-bar wm) (cons x 20))))))
               (frame-after wm (focusing wm (if (eq 'd drawn) 'e 'd)))
               (let* ((before (tab-at 1075 240))
                      (under (tab-at 1080 192))
                      (focused (pressed-chrome wm (chrome-item-key (live-tab-bar wm))
                                               :at (cons x 20))))
                 (is (equal tabs (list before under (tab-at 1100 0)))
                     "fixture: the tabs at ~D" x)
                 (is (equal `((:focus :seat ,drawn)) focused)))))))

(test a-float-over-the-strip-leaves-its-rings-alone
  "The float spans x 260 to 740, over the sides where b, drawn at 28, and c, at 508,
meet."
  (flet ((tile-rings (floating)
           (with-chromed-strip (wm now operations :floating floating)
             (frame-after wm (focusing wm 'd))
             (setf now 1050)
             (is-drawn-at 480 wm (next-frame wm))
             (loop for item in (orrery.wm::live-chrome-items wm)
                   for (kind window edge) = (chrome-item-key item)
                   when (and (eq :ring kind) (not (eq 'f (window-proxy window))))
                     collect (list (window-proxy window) edge
                                   (chrome-item-origin item) (chrome-item-width item)
                                   (chrome-item-height item)
                                   (chrome-item-picture item))))))
    (let ((rings (tile-rings '())))
      (is-true rings "fixture: no ring is drawn")
      (is (equalp rings (tile-rings (floats-in-box 'f)))))))
