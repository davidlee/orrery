;;;; A strip that slides, on a hand-built WM with its clock rebound: what each
;;;; render draws, whether the wakes tick, and what puts the strip at rest. The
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
OFFSET px right of its place in the stored plan, and that the wakes tick
just when OFFSET is not 0."
  (let ((offsets (loop for (window . placed) in (plan-windows
                                                 (layer-plan (on-screen-plan wm) :tiled))
                       when (placement-visible-p placed)
                         collect (- (sent-x requests window)
                                    (rect-x (placement-rect placed))))))
    (is (equal (list offset) (remove-duplicates offsets))
        "the tiles are drawn at ~S, not ~D px right of rest" offsets offset))
  (is (eq (/= 0 offset) (wakes-ticking-p (wm-wakes wm)))
      "the wakes tick: ~S, at an offset of ~D"
      (wakes-ticking-p (wm-wakes wm)) offset))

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

(test a-strip-that-names-no-setting-slides
  "A strip that stores no motion setting follows the run-h defaults: here 180 ms
along :cubic-out, so an eighth of the 960 px is left at half time, and a 64th at
three quarters."
  (with-defaults-of ('run-h '(:width 1/2 :margin 32 :duration 180 :easing :cubic-out))
    (with-strip (wm now :form '(run-h (:width 1/2) a b c d))
      (is-drawn-at 960 wm (frame-after wm (focusing wm 'd)))
      (loop for (instant offset) in '((1090 120) (1135 15) (1180 0))
            do (setf now instant)
               (is-drawn-at offset wm (next-frame wm))))))

;;; Commands and queries read the target layout, not the drawn strip

(defun layout-readings (wm)
  "What a reader learns of WM's layout: the stored plan's windows, the camera and the
TREE query."
  (list (windows-literal (on-screen-plan wm))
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

(test a-render-at-rest-writes-nothing-to-the-wakes
  "The wakes are written once to start a slide and once to end it,
never at rest or on a tick."
  (with-strip (wm now)
    (let ((writes '()))
      (with-steps-before ((set-ticking (wakes ticking-p)
                            (declare (ignore wakes))
                            (push ticking-p writes)))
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
next render and stops the ticking."
  (with-slide (wm now)
    (let ((cell (presented-cell wm)))
      (is-true (assoc cell (wm-drawn-strips wm))
               "fixture: the slide's cell has no drawn strip")
      (warnings-from (lambda () (remove-context wm (current-context wm))))
      (next-frame wm)
      (is (null (assoc cell (wm-drawn-strips wm)))
          "the removed cell still has a drawn strip")
      (is-false (wakes-ticking-p (wm-wakes wm)) "the wakes still tick"))))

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
nothing ticking."
  (is (null (wm-drawn-strips wm)))
  (is-false (wakes-ticking-p (wm-wakes wm))))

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
             (is-true (plan-zooms (on-screen-plan wm)) "fixture: ~A did not zoom" zoom)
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
    (add-floats (cell-of wm pad) (floats-in-box float))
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

(test closed-wakes-draw-the-strip-at-rest
  "With no wake service left to finish a slide, none starts, and one under way ends."
  (with-strip (wm now)
    (close-wakes (wm-wakes wm))
    (is-drawn-at 0 wm (frame-after wm (focusing wm 'd))))
  (with-slide (wm now)
    (close-wakes (wm-wakes wm))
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

;;; Drags during and after a slide

;;; A drag render never saw is the one to look for: the press and what ends the drag
;;; come in one sequence. A press at (990 . 300) over the strip at rest is on the part
;;; of c in view: it focuses c, which moves the camera from 0 to 489, so the scroll
;;; would ease from 489.

(defun camera-of (wm)
  "The pixels the camera of WM's current cell has slid the canvas left."
  (camera-slide (cell-camera (presented-cell wm))))

(defun scrolls-at-rest (wm &rest work)
  "Check that WORK, in one manage sequence, moves WM's camera, and that the next
render draws the strip at rest: at the instant of the scroll, where a slide would be
at its full offset."
  (let ((before (camera-of wm))
        (requests (apply #'frame-after wm work)))
    (is (/= before (camera-of wm)) "fixture: the camera did not move")
    (is-drawn-at 0 wm requests)))

(defun eases-next (wm)
  "Check that a focus scroll to a, in WM's next sequence, slides. a's window is at 27
on the canvas with the camera at 0, so it starts as far left of rest as the camera was."
  (is-drawn-at (- (camera-of wm)) wm (frame-after wm (focusing wm 'a))))

(defun ending-work (wm seat ending &optional (lost 'd))
  "Work that ends SEAT's running tile drag of WM: ENDING is :release, with the pointer
back over c, which exchanges nothing, :opened, a window e, :closed, the window LOST,
:locked, or :removed, the seat itself."
  (ecase ending
    (:release (list (drag-step-to seat '(700 . 300)) (lambda () (drag-finish seat))))
    (:opened (list (lambda ()
                     (setf (wm-windows wm)
                           (append (wm-windows wm) (list (make-window :e :e-node)))))))
    (:closed (list (closing-item (window-in wm lost))))
    (:locked (session-event-work wm #'rwm:river-window-manager-v1-session-locked))
    (:removed (list (lambda () (mark-seat-removed seat))))))

(defun check-drag-seen (wm seat point &optional (command #'drag-under-pointer))
  "Press as PRESSING says, and check that a render has drawn WM with the drag running."
  (is-drawn-at 0 wm (frame-after wm (pressing seat point command)))
  (is (drag-p (seat-drag seat)) "fixture: no drag runs"))

(defun check-drag-unseen (wm seat press &rest ending)
  "Check that PRESS, work, starts a drag of SEAT that the work ENDING ends in the same
sequence, so that no render of WM sees it; that the two scroll the strip, at rest; and
that the next scroll eases."
  (is (null (wm-tile-drag-since-render-p wm)) "fixture: a drag ran before the press")
  (let ((started nil))
    (apply #'scrolls-at-rest wm press
           (lambda () (setf started (drag-p (seat-drag seat))))
           ending)
    (is-true started "fixture: the press started no drag")
    (is (not (drag-p (seat-drag seat))) "fixture: the drag was running at the render"))
  (eases-next wm))

(defun frame-without-drag (wm seat &rest work)
  "The requests of WM's next render after WORK, a press of SEAT last, which must start
no drag."
  (let ((starts 0))
    (with-steps-before ((rwm:river-seat-v1-op-start-pointer (proxy)
                          (declare (ignore proxy))
                          (incf starts)))
      (prog1 (apply #'frame-after wm work)
        (is (zerop starts) "river was told of a drag")
        (is (null (seat-drag seat)) "a drag started")))))

(test a-float-drag-leaves-the-slide-running
  "In mid-slide it starts by each press, at 480, steps at 384 and ends at 192, by the
release, a lock or the loss of the float."
  (loop for (command kind ending) in `((,#'drag-under-pointer :move :release)
                                       (,#'drag-resize :grow :locked)
                                       (:title :move :closed))
        do (with-slide (wm now :floating (floats-in-box 'f))
             (let ((seat (primary-seat wm))
                   (point '(300 . 300)))
               (is-drawn-at 480 wm
                            (cond ((eq :title command)
                                   (title-press-sent wm 'f point)
                                   (next-frame wm))
                                  (t (frame-after wm (pressing seat point command)))))
               (is (eq kind (drag-kind (seat-drag seat))) "~S" kind)
               (setf now 1060)
               (is-drawn-at 384 wm (frame-after wm (drag-step-to seat '(400 . 320))))
               (setf now 1080)
               (is-drawn-at 192 wm (apply #'frame-after wm (ending-work wm seat ending 'f)))
               (is (not (drag-p (seat-drag seat))) "fixture: ~S ended no drag" ending)))))

(test a-scroll-beside-a-float-drag-eases-and-beside-a-tile-drag-does-not
  "The same steps in one sequence: a press at (300 . 300), over f or over a, the release
and a focus scroll to d."
  (with-strip (wm now :floating (floats-in-box 'f))
    (let ((seat (primary-seat wm))
          (kind nil))
      (is-drawn-at 960 wm (frame-after wm (pressing seat '(300 . 300))
                                       (lambda () (setf kind (drag-kind (seat-drag seat))))
                                       (lambda () (drag-finish seat))
                                       (focusing wm 'd)))
      (is (eq :move kind) "fixture: the press started no float drag")))
  (with-strip (wm now)
    (let ((seat (primary-seat wm)))
      (check-drag-unseen wm seat (pressing seat '(300 . 300))
                         (lambda () (drag-finish seat))
                         (focusing wm 'd)))))

(test a-title-hold-lets-its-scroll-ease-until-it-becomes-a-carry
  (with-chromed-strip (wm now operations)
    (let ((seat (primary-seat wm)))
      (frame-after wm (bar-press wm (called wm 'd) 1000))
      (is-true (drag-p (seat-drag seat)) "fixture: the press took no hold")
      (setf now 1050)
      (is-drawn-at 480 wm (next-frame wm))
      (is-drawn-at 0 wm (frame-after wm (lambda () (drag-step seat 9 0)))))))

(test a-tile-press-during-a-slide-focuses-and-starts-no-drag
  "b is drawn at 27 under x 300, where c is at rest. Its focus moves the camera from 960
to 471, where b rests at 36: the next slide starts at -9, and 25 ms later is at -7. A
press on d, at 990, which has the focus, lets the first slide go on. So does the same
press again, whichever way the strip slides."
  (dolist (command (list #'drag-under-pointer #'drag-resize))
    (loop for (x name first next) in '((300 b -9 -7) (990 d 480 240))
          do (with-slide (wm now)
               (let ((seat (primary-seat wm)))
                 (is-drawn-at first wm
                              (frame-without-drag
                               wm seat (pressing seat (cons x 300) command)))
                 (is (eq name (focused-name wm)) "~S has the focus" (focused-name wm))
                 (setf now 1075)
                 (is-drawn-at next wm
                              (frame-without-drag
                               wm seat (pressing seat (cons x 300) command))))))))

(test another-seats-tile-press-during-a-slide-starts-no-drag
  "The camera follows the first seat's focus, so the second seat's press on b, drawn at
27, leaves the slide as it is."
  (dolist (command (list #'drag-under-pointer #'drag-resize))
    (with-slide (wm now :seats (list (make-seat :one) (make-seat :two)))
      (let ((seat (second (wm-seats wm))))
        (is-drawn-at 480 wm (frame-without-drag
                             wm seat (pressing seat '(300 . 300) command)))
        (is (eq (window-in wm 'b) (seat-focus seat (presented-cell wm))))
        (setf now 1075)
        (is-drawn-at 240 wm (next-frame wm))))))

(test a-scroll-from-a-resize-is-drawn-at-rest
  "b has the focus, and the camera follows its right edge: in two steps, and in a last
one that the release comes with."
  (with-strip (wm now :focus '(b))
    (let ((seat (primary-seat wm)))
      (check-drag-seen wm seat '(950 . 300) #'drag-resize)
      (scrolls-at-rest wm (drag-step-to seat '(1050 . 300)))
      (scrolls-at-rest wm (drag-step-to seat '(1150 . 300)))
      (scrolls-at-rest wm (drag-step-to seat '(1250 . 300)) (lambda () (drag-finish seat)))
      (is (not (drag-p (seat-drag seat))) "fixture: the drag still runs")
      (eases-next wm))))

(defun drop-c-on-b (wm)
  "Check that WM's first seat drags c, which a render sees, and drops it on b, at x 18
to 484 with the camera at 489. c takes b's place, at 507 on the canvas, and the camera
goes to 471 to show it whole: the scroll would ease from 462. It is drawn at rest.
Alt is held (EX-12) across the frame that stores the :swap proposal, whose release in
the next manage applies it."
  (let ((seat (primary-seat wm)))
    (check-drag-seen wm seat '(990 . 300))
    (holding-alt seat t)
    (moved-sent wm seat '(200 . 300))
    (scrolls-at-rest wm (lambda () (drag-finish seat)))
    (is (equal '(a c b d) (mapcar #'window-proxy
                                  (tree-windows (cell-tree (presented-cell wm)))))
        "fixture: the drop exchanged nothing")))

(test a-scroll-from-a-drop-is-drawn-at-rest
  (with-strip (wm now)
    (drop-c-on-b wm)))

(test the-focus-scroll-after-a-drop-eases
  "c is drawn at 36 and d's focus takes it to 507 - 960, so the slide starts at 489."
  (with-strip (wm now)
    (drop-c-on-b wm)
    (is-drawn-at 489 wm (frame-after wm (focusing wm 'd)))
    (setf now 1075)
    (is-drawn-at 122 wm (next-frame wm))))

(test a-press-and-release-in-one-sequence-draw-at-rest
  (dolist (command (list #'drag-under-pointer #'drag-resize))
    (with-strip (wm now)
      (let ((seat (primary-seat wm)))
        (check-drag-unseen wm seat (pressing seat '(990 . 300) command)
                           (lambda () (drag-finish seat)))))))

(test a-press-and-another-edit-in-one-sequence-leaves-the-carry-at-rest
  ;; Reversed (EX-7, DEC-375): opening e (camera 969) and closing d (camera 480)
  ;; are edits by others and leave the tile carry running, the strip at rest;
  ;; a lock still ends it unseen.
  (with-strip (wm now)
    (let ((seat (primary-seat wm)))
      (apply #'check-drag-unseen wm seat (pressing seat '(990 . 300))
             (ending-work wm seat :locked))))
  (dolist (ending '(:opened :closed))
    (with-strip (wm now)
      (let ((seat (primary-seat wm))
            (started nil))
        (apply #'scrolls-at-rest wm (pressing seat '(990 . 300))
               (lambda () (setf started (drag-p (seat-drag seat))))
               (ending-work wm seat ending))
        (is-true started "fixture: the press started no drag")
        (is (drag-p (seat-drag seat)) "~A ended the tile carry" ending)
        (is-drawn-at 0 wm (frame-after wm (focusing wm 'a)))))))

(test a-scroll-as-a-carry-ends-or-runs-on-is-drawn-at-rest
  "The drag was seen. A lock and a release end it and d takes the focus too;
  Reversed (EX-7, DEC-375): opening e and closing d leave the tile carry running,
  so the next scroll stays at rest."
  (loop for (ending . focus) in '((:release d) (:locked d))
        do (with-strip (wm now)
             (let ((seat (primary-seat wm)))
               (check-drag-seen wm seat '(990 . 300))
               (apply #'scrolls-at-rest wm
                      (append (ending-work wm seat ending)
                              (mapcar (lambda (name) (focusing wm name)) focus)))
               (is (not (drag-p (seat-drag seat))) "fixture: ~S ended no drag" ending)
               (eases-next wm))))
  (dolist (ending '(:opened :closed))
    (with-strip (wm now)
      (let ((seat (primary-seat wm)))
        (check-drag-seen wm seat '(990 . 300))
        (apply #'scrolls-at-rest wm (ending-work wm seat ending))
        (is (drag-p (seat-drag seat)) "~A ended the tile carry" ending)
        (is-drawn-at 0 wm (frame-after wm (focusing wm 'a)))))))

(test a-removed-seats-swap-draws-at-rest
  "One seat drags a, the second or the first, and goes in the sequence where the focus
of the other scrolls the strip."
  (loop for (dragging seen-p) in `((,#'second nil) (,#'second t) (,#'first nil) (,#'first t))
        do (with-strip (wm now :seats (list (make-seat :one) (make-seat :two)))
             (let* ((seat (funcall dragging (wm-seats wm)))
                    (end (append (ending-work wm seat :removed) (list (focusing wm 'd))))
                    (point '(300 . 300)))
               (cond (seen-p (check-drag-seen wm seat point)
                             (apply #'scrolls-at-rest wm end)
                             (eases-next wm))
                     (t (apply #'check-drag-unseen wm seat (pressing seat point)
                               end)))))))

(test a-closed-window-takes-no-press-during-a-slide
  "At (300 . 300) b is drawn, or the float f over it."
  (dolist (command (list #'drag-under-pointer #'drag-resize))
    (loop for (closed floating focused) in `((b () d) (f ,(floats-in-box 'f) b))
          do (with-slide (wm now :floating floating)
               (let ((seat (primary-seat wm)))
                 (frame-without-drag wm seat (closing-item (window-in wm closed))
                                     (pressing seat '(300 . 300) command))
                 (is (eq focused (focused-name wm))
                     "~S closed under a press, and ~S has the focus"
                     closed (focused-name wm)))))))

(test a-tile-drag-starts-without-a-wake-service
  "From rest, and once a render has put a slide that was cut short at rest."
  (dolist (command (list #'drag-under-pointer #'drag-resize))
    (with-strip (wm now)
      (close-wakes (wm-wakes wm))
      (is (drag-p (grabbed wm (primary-seat wm) command)) "~S" command))
    (with-slide (wm now)
      (close-wakes (wm-wakes wm))
      (is-drawn-at 0 wm (next-frame wm))
      (is (drag-p (grabbed wm (primary-seat wm) command)) "~S, after a slide" command))))
;;; A press on a bar of a strip that slides (SL-036 PHASE-10)

(test a-press-during-a-slide-opens-the-column-drawn-there
  "Two columns are minimised, side by side. The press is where the one is drawn and where
the other is at rest."
  (with-chromed-strip (wm now operations
                       :form `(run-h ,(slide-params) a d (:minimised b) (:minimised c) e))
    (flet ((bar-x (name)
             (second (chrome-item-origin
                      (find (window-in wm name) (orrery.wm::live-chrome-items wm)
                            :key (lambda (item)
                                   (let ((region (first (chrome-item-press-regions item))))
                                     (and region (press-region-subject region)))))))))
      (frame-after wm (focusing wm 'e))
      (let* ((far (camera-of wm))
             (apart (- (bar-x 'c) (bar-x 'b))))
        (is (< 20 apart far) "fixture: the bars are ~D apart, and the slide is ~D" apart far)
        (setf now (+ 1000 (* 100 (- 1 (/ apart far)))))
        (is-drawn-at apart wm (next-frame wm))
        (let ((x (bar-x 'b)))
          (setf (seat-pointer-position (primary-seat wm)) (cons (+ x 10) 300))
          (manage-after-posting
           wm (lambda ()
                (record-press (primary-seat wm)
                              (chrome-item-key
                               (find x (orrery.wm::live-chrome-items wm)
                                     :key (lambda (item)
                                            (and (chrome-item-press-regions item)
                                                 (second (chrome-item-origin item))))))
                              now)))
          (is (eq 'b (focused-name wm)) "~S opened" (focused-name wm))
          (is (equal '(c) (suppressed-names (presented-cell wm))))
          (setf now 2000)
          (next-frame wm))))))

(test a-shaded-float-is-held-while-the-strip-slides
  "It is dragged, or clicked, by its bar, and the strip slides on."
  ;; The padding leaves 960 by 580, of which FLOAT-STATE reckons in 1000 by 600.
  (loop for (step . expected) in `(((100 20) :shaded ,(* 100 1000/960) ,(* 20 600/580))
                                   ((3 4) :open 0 0))
        do (with-chromed-strip (wm now operations
                                :floating *shaded-float*)
             (let ((seat (primary-seat wm)))
               (is-drawn-at 960 wm (frame-after wm (focusing wm 'd)))
               (setf now 1050)
               (is-drawn-at 480 wm (frame-after wm (bar-press wm (called wm 'f) 1050)))
               (is (drag-p (seat-drag seat)) "the press took no hold")
               (setf now 1060)
               (is-drawn-at 384 wm (frame-after wm (lambda ()
                                                     (apply #'drag-step seat step))))
               (setf now 1080)
               (is-drawn-at 192 wm (frame-after wm (lambda () (drag-finish seat 1080))))
               (let ((state (float-state wm)))
                 (is (equal (cons (if (eq :open (first expected)) 'f 'd) expected) state)
                     "~S: ~S" step state))))))

;;; A fold: an accordion of a, b and c, a open, whose focus moves to c at 1000 and
;;; folds over a linear 100 ms (SL-047).

(defmacro with-fold ((wm now) &body body)
  "Run BODY with WM, which has drawn the accordion a, b, c at rest with a open,
and then c took the focus at NOW, 1000, and a render drew the fold's first frame."
  `(with-drag-session
     (let ((*style* (barred-style)))
       (with-clock (motion-instant ,now 1000)
         (let ((,wm (pinned-grab-wm :form '(accordion (:duration 100 :easing :linear)
                                            a b c)
                                    :pinned '())))
           (frame-after ,wm (focusing ,wm 'c))
           ,@body)))))

(defun clip-height (requests window)
  "The height of the content clip REQUESTS, a render's, give WINDOW; nil for none."
  (sixth (first (calls-named :set-content-clip-box (window-requests window requests)))))

(test a-fold-draws-the-opening-client-taller-each-frame-and-ends-on-the-target
  (with-fold (wm now)
    (let ((heights (loop for instant in '(1025 1050 1075)
                         do (setf now instant)
                         collect (clip-height (next-frame wm) (window-in wm 'c)))))
      (is (every #'numberp heights) "c was not shown: ~S" heights)
      (is (apply #'< heights) "c did not open frame by frame: ~S" heights)
      (is-true (wakes-ticking-p (wm-wakes wm)) "the ticking stopped mid-fold"))
    (setf now 1100)
    (let ((target (rect-height (placement-rect (plan-placement (on-screen-plan wm)
                                                               (window-in wm 'c))))))
      (is (= target (clip-height (next-frame wm) (window-in wm 'c)))))
    (is-false (wakes-ticking-p (wm-wakes wm)) "the wakes tick at rest")))

(test a-manage-in-mid-fold-proposes-only-the-target-sizes
  ;; a folding client keeps its size: the mask, not the client, folds
  (with-fold (wm now)
    (setf now 1050)
    (let ((target (loop for (nil window width height)
                          in (arrange-operations (on-screen-plan wm))
                        collect (list (window-proxy window) width height))))
      (is-true (wakes-ticking-p (wm-wakes wm)) "fixture: not in mid-fold")
      (dolist (call (calls-named :propose-dimensions
                                 (manage-after-posting wm (constantly nil))))
        (is (member (rest call) target :test #'equal)
            "~S is not a target size of ~S" call target)))))

;;; What a display cuts at its edge, on a strip wider than it. The strip's display is
;;; 1000 by 600 at (0 0), and an output of no monitor beside it is the second display.
;;; With a focused, d lies at x 1467, wholly outside the first.

(defun tiled-windows (wm)
  "The windows the tiled plan on WM's screen places."
  (mapcar #'car (plan-windows (layer-plan (on-screen-plan wm) :tiled))))

(defun sent-position (requests window)
  "The (x y) REQUESTS, a render's, draw WINDOW's client at, or NIL."
  (cddr (first (calls-named :set-position (window-requests window requests)))))

(defun sent-clip-boxes (requests window)
  "The window clip boxes REQUESTS, a render's, give WINDOW, each (x y width height)."
  (mapcar #'cddr (calls-named :set-clip-box (window-requests window requests))))

(defun is-cut-to (rect wm requests)
  "Check that REQUESTS, a render of WM's, give each window they position one window clip,
RECT in the window's own frame, and each other window none."
  (dolist (window (tiled-windows wm))
    (let ((at (sent-position requests window)))
      (is (equal (when at
                   (destructuring-bind (x y) at
                     (list (list (- (rect-x rect) x) (- (rect-y rect) y)
                                 (rect-width rect) (rect-height rect)))))
                 (sent-clip-boxes requests window))
          "~S at ~S was sent ~S" (window-proxy window) at
          (sent-clip-boxes requests window)))))

(defun scrolled-to (wm name now-setter)
  "The requests of the renders of a scroll of WM to the window NAME: its first frame,
one in mid-slide and the one at rest. NOW-SETTER sets the motion clock."
  (let ((first (frame-after wm (focusing wm name))))
    (loop for instant in '(1050 1100)
          collect (progn (funcall now-setter instant) (next-frame wm)) into rest
          finally (return (cons first rest)))))

(test a-slide-sends-no-clip-box-with-one-output
  (with-strip (wm now)
    (dolist (requests (cons (next-frame wm)
                            (scrolled-to wm 'd (lambda (instant) (setf now instant)))))
      (is (null (calls-named :set-clip-box requests))))))

(test each-position-of-a-slide-comes-with-a-clip-box-once-a-second-output-is-connected
  ;; :outputs, not monitors: this one has no monitor yet
  (with-strip (wm now)
    (add-bare-output wm)
    (let ((frames (cons (next-frame wm)
                        (scrolled-to wm 'd (lambda (instant) (setf now instant))))))
      (dolist (requests frames)
        (is (some (lambda (window) (sent-position requests window)) (tiled-windows wm)))
        (is-cut-to (rect 0 0 1000 600) wm requests)))))

(test a-clip-box-is-turned-off-once-when-the-other-output-goes
  (with-strip (wm now)
    (let ((other (add-bare-output wm)))
      (next-frame wm)
      (scrolled-to wm 'd (lambda (instant) (setf now instant)))
      (is (hidden-p (next-frame wm) (window-in wm 'a)) "fixture: a is not hidden")
      (setf (wm-outputs wm) (remove other (wm-outputs wm)))
      (let ((requests (next-frame wm)))
        (dolist (window (tiled-windows wm))
          (is (sent-position requests window))
          (is (equal '((0 0 0 0)) (sent-clip-boxes requests window))
              "~S was sent ~S" (window-proxy window)
              (sent-clip-boxes requests window)))
        (is (null (calls-named :set-clip-box (next-frame wm))) "turned off once")))))

(test a-window-wholly-outside-its-display-is-hidden-and-direction-brings-it-back
  ;; Only a window is clipped: river places each popup within an output itself,
  ;; and orrery has no request that cuts one.
  (with-strip (wm now)
    (add-bare-output wm)
    (let* ((d (window-in wm 'd))
           (rest (next-frame wm)))
      (is (placement-visible-p (plan-placement (on-screen-plan wm) d)))
      (is (hidden-p rest d))
      (is (not (drawn-p rest d)))
      (let ((frames (loop for instant in '(1200 1400 1600)
                          collect (frame-after wm (lambda () (run-command wm #'focus :right)))
                          do (setf now instant))))
        (is (eq d (window-in wm (focused-name wm))) "direction reaches it")
        (setf now 1800)
        (let ((shown (next-frame wm)))
          (is (drawn-p shown d))
          (is (sent-clip-boxes shown d)))
        (let ((cut (loop for requests in (cons rest frames)
                         append (mapcar #'second (calls-named :set-clip-box requests)))))
          (is (not (null cut)))
          (is (subsetp cut (mapcar #'window-proxy (tiled-windows wm)))
              "a clip box went to something that is no window"))))))

(test a-river-too-old-for-a-content-clip-is-sent-no-clip-box-either
  (with-strip (wm now)
    (add-bare-output wm)
    (setf (wm-manager wm) (river-manager 2))
    (is (null (calls-named :set-clip-box (next-frame wm))))
    (is (notany #'window-clipped-p (tiled-windows wm)))))

(defun screen-box (item)
  "The screen box that ITEM, a chrome item with a :screen origin, shows."
  (destructuring-bind (x y) (rest (chrome-item-origin item))
    (destructuring-bind (left top width height) (chrome-item-shown-box item)
      (list (+ x left) (+ y top) width height))))

(defun boxes-outside (rect items)
  "The screen boxes of ITEMS that do not lie wholly inside RECT."
  (loop for item in items
        for box = (screen-box item)
        unless (equalp (apply #'rect box) (rect-intersection (apply #'rect box) rect))
          collect box))

(test the-chrome-of-a-strip-is-cut-at-its-displays-edge
  (with-chromed-strip (wm now operations)
    (let ((whole (orrery.wm::live-chrome-items wm)))
      (is (notany #'chrome-item-shown whole) "fixture: one output already cuts")
      (is (boxes-outside (rect 0 0 1000 600) whole) "fixture: no chrome over the edge")
      (add-bare-output wm)
      (next-frame wm)
      (let ((cut (orrery.wm::live-chrome-items wm)))
        (is (< (length cut) (length whole)) "what is wholly outside is left out")
        (is (some #'chrome-item-shown cut))
        (is (null (boxes-outside (rect 0 0 1000 600) cut)))))))

(test each-display-cuts-what-it-shows-by-its-own-rect
  (let ((*style* (barred-style :padding '(10 20 10 20))))
    (multiple-value-bind (wm seat near far a b) (two-display-wm)
      (declare (ignore seat near far))
      (with-chrome-recorded (operations)
        (arranged wm)
        (let ((requests (next-frame wm)))
          (loop for (window rect) in (list (list a (rect 0 0 100 100))
                                           (list b (rect 100 0 200 100)))
                for items = (remove-if-not
                             (lambda (item)
                               (let ((key (chrome-item-key item)))
                                 (and (eq :ring (chrome-key-kind key))
                                      (eq window (chrome-key-window key)))))
                             (orrery.wm::live-chrome-items wm))
                do (is (not (null items)) "~S has no ring" (window-proxy window))
                   (is (null (boxes-outside rect items)))
                   (destructuring-bind (x y) (sent-position requests window)
                     (is (equal (list (list (- (rect-x rect) x) (- (rect-y rect) y)
                                            (rect-width rect) (rect-height rect)))
                                (sent-clip-boxes requests window))))))))))
