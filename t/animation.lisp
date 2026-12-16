;;;; The motion layer: an offset easing to 0, the drawn strip that follows
;;;; another, and the ticks. See SL-037 design § The motion layer.

(in-package #:orrery/tests)

(def-suite* animation :in :unit)

(test motion-offset-is-the-share-of-the-distance-its-easing-leaves
  ;; (from start duration easing instant offset). Linear leaves 1 - p of the
  ;; distance, cubic-out (1 - p)^3: at 1/4, 1/2 and 3/4 of it, 202.5, 60 and 7.5
  ;; of 480, and at 17/18 less than half a pixel. The shortest duration is over, as any
  ;; other, though the number of times it has passed is too large for a float.
  (dolist (row `((480 0 100 :linear 0 480)
                 (480 0 100 :linear 50 240)
                 (480 0 100 :linear 100 0)
                 (-480 0 100 :linear 50 -240)
                 (480 0 100 :cubic-out 50 60)
                 (480 100 180 :cubic-out 100 480)
                 (480 100 180 :cubic-out 145 202)
                 (480 100 180 :cubic-out 190 60)
                 (480 100 180 :cubic-out 235 8)
                 (480 100 180 :cubic-out 270 0)
                 (480 500 100 :linear 100000 0)
                 (480 500 100 :cubic-out 100000 0)
                 (480 0 ,least-positive-normalized-double-float :linear 17 0)))
    (destructuring-bind (from start duration easing instant expected) row
      (is (= expected
             (motion-offset
              (make-motion :from from :start start :duration duration
                           :easing easing)
              instant))
          "~S" row))))

;;; The strips of these rows: columns half of a viewport at x 20..980, so each is
;;; 480 wide and its window, 466 wide, is 7 inside it. On the canvas the windows
;;; of four columns are at x 27, 507, 987 and 1467. The camera ranges over 0..480
;;; for three columns and 0..960 for four.

(defun slide-params (&key (duration 100) (easing :linear))
  "A strip's params: half-width columns, and a slide of DURATION and EASING."
  (list :width 1/2 :margin 16 :duration duration :easing easing))

(defun target-after (before columns history &optional (params (slide-params)))
  "The target plan of a strip of COLUMNS under PARAMS, focused on HISTORY, that
follows BEFORE, the plan its camera starts from; the origin camera for nil."
  (show-camera (strip-plan `(run-h ,params ,@columns) history)
               (if before (plan-camera before) (origin-camera))))

(defun scrolled (before after &optional (instant 0))
  "STRIP-AFTER's two values when AFTER follows BEFORE, drawn at rest, at INSTANT."
  (strip-after (strip-after nil before 0) after instant))

(defun drawn-x (window strip)
  "The x STRIP, a drawn strip, draws WINDOW at."
  (first (window-form (frame-plan (drawn-strip-plan strip) (drawn-strip-offset strip))
                      window)))

(defun at-rest-p (strip)
  "True when STRIP, a drawn strip, is at its target with no motion."
  (and (zerop (drawn-strip-offset strip)) (null (drawn-strip-motion strip))))

(defun rests-p (strip &optional invalid-p)
  "True for STRIP-AFTER's values when STRIP is at rest and no setting is reported."
  (and (at-rest-p strip) (null invalid-p)))

(defun mid-slide ()
  "(values STRIP PLAN): a strip of a, b, e and f 25 ms into its slide from a to f,
720 pixels from rest, and its target plan, whose camera is 960."
  (let* ((plan (target-after (target-after nil '(a b e f) '(a)) '(a b e f) '(f)))
         (strip (strip-after (scrolled (target-after nil '(a b e f) '(a)) plan)
                             plan 25)))
    (is (= 720 (drawn-strip-offset strip)) "fixture: the strip is not in mid-slide")
    (values strip plan)))

(test a-strip-with-none-before-it-is-drawn-at-rest
  ;; nothing was due to move, so a bad setting is not reported
  (dolist (params (list (slide-params) (slide-params :easing :bounce)))
    (is-true (multiple-value-call #'rests-p
               (strip-after nil (target-after nil '(a b e) '(e) params) 0))
             "~S" params)))

(test the-first-frame-draws-every-column-where-it-was
  ;; from a, camera 0, to e, camera 480
  (let* ((before (target-after nil '(a b e) '(a)))
         (after (target-after before '(a b e) '(e)))
         (strip (scrolled before after)))
    (is (= 480 (drawn-strip-offset strip)))
    (is (equal (windows-literal before)
               (windows-literal (frame-plan after (drawn-strip-offset strip)))))))

(test a-slide-advances-with-the-instant-and-ends-on-the-target
  (let* ((before (target-after nil '(a b e) '(a)))
         (after (target-after before '(a b e) '(e)))
         (strip (scrolled before after 1000)))
    (loop for (instant offset) in '((1025 360) (1075 120) (1100 0))
          do (multiple-value-bind (next invalid-p) (strip-after strip after instant)
               (is (eq after (drawn-strip-plan next)))
               (is (= offset (drawn-strip-offset next)) "at ~D" instant)
               (is (eq (zerop offset) (at-rest-p next)) "at ~D" instant)
               (is (null invalid-p) "at ~D" instant)))))

(test a-slide-runs-by-the-settings-its-strip-has-when-it-starts
  ;; half way through 200 ms, cubic-out leaves an eighth of 480
  (let* ((before (target-after nil '(a b e) '(a)))
         (after (target-after before '(a b e) '(e)
                              (slide-params :duration 200 :easing :cubic-out))))
    (is (= 60 (drawn-strip-offset (strip-after (scrolled before after) after 100))))))

(test a-retarget-starts-from-where-the-held-window-was-drawn
  ;; a's window is at 27 - 960 in the plan last drawn, drawn at 27 - 960 + 720 =
  ;; -213, and at 27 in the new plan: the new slide starts from -240
  (multiple-value-bind (strip plan) (mid-slide)
    (is (= -213 (drawn-x 'a strip)) "fixture: a is not where the comment says")
    (let* ((back (target-after plan '(a b e f) '(a)))
           (next (strip-after strip back 25)))
      (is (= -240 (drawn-strip-offset next)))
      (is (= -213 (drawn-x 'a next)))
      (is (= -120 (drawn-strip-offset (strip-after next back 75)))))))

(test opening-a-window-eases-from-the-window-that-had-the-focus
  ;; f, as wide as the viewport, opens between a and b: b goes from 507 to 1467
  ;; on the canvas and the camera from 0 to 480. Easing from a would start at 480
  (let* ((before (target-after nil '(a b) '(b a)))
         (strip (scrolled before (target-after before '(a (f 1 1) b) '(f b a)))))
    (is (= -480 (drawn-strip-offset strip)))
    (is (= 507 (drawn-x 'b strip)))))

(test closing-an-off-screen-column-starts-no-slide
  ;; f stays at 507 as the camera goes from 960 to 480. Nothing would have moved,
  ;; so a bad setting is not reported either
  (let ((before (target-after nil '(a b e f) '(f))))
    (dolist (params (list (slide-params) (slide-params :easing :bounce)))
      (let ((after (target-after before '(b e f) '(f) params)))
        (is (not (equalp (plan-camera before) (plan-camera after)))
            "fixture: the camera did not change")
        (is-true (multiple-value-call #'rests-p (scrolled before after)) "~S" params)))))

(test a-scroll-that-leaves-the-held-window-in-place-ends-the-slide
  ;; at 50 ms e is drawn at 27 + 480. Closing f takes the camera from 960 to 480,
  ;; where e is at 507
  (multiple-value-bind (strip plan) (mid-slide)
    (let ((strip (strip-after strip plan 50)))
      (is (= 507 (drawn-x 'e strip)) "fixture: e is not where the comment says")
      (is-true (multiple-value-call #'rests-p
                 (strip-after strip (target-after plan '(a b e) '(e)) 50))))))

(test moving-the-focused-column-to-the-far-end
  ;; a, at 27, goes to the end: 1467 - 960 = 507. Its right edge is the strip's
  ;; last window's: 493 at first, with space after it, and 973 at rest, 7 inside
  ;; the viewport's edge
  (let* ((before (target-after nil '(a b e f) '(a)))
         (after (target-after before '(b e f a) '(a)))
         (strip (scrolled before after)))
    (is (= -480 (drawn-strip-offset strip)))
    (is (= 27 (drawn-x 'a strip)))
    (is (= 507 (drawn-x 'a (strip-after strip after 100))))))

(test an-inactive-tab-is-not-the-held-window
  ;; d is hidden before and c after, so e is held, though it was out of view: from
  ;; 1467 to 27. The group goes from the first column to the last, so either tab
  ;; would start the slide from -480
  (let* ((before (target-after nil '((tabbed () c d) a b e) '(c e)))
         (after (target-after before '(a b e (tabbed () c d)) '(d c e)))
         (strip (scrolled before after)))
    (is (eq :hidden (fifth (window-form before 'd))) "fixture: d is shown before")
    (is (eq :hidden (fifth (window-form after 'c))) "fixture: c is shown after")
    (is (= 1440 (drawn-strip-offset strip)))
    (is (= 1467 (drawn-x 'e strip)))))

(test the-held-window-comes-from-the-new-history
  ;; f goes from 1467 to 987 - 489 = 498; a, held by the old history, would start
  ;; the slide from 27 - (1467 - 489) = -951
  (let* ((before (target-after nil '(a b e f) '(a f)))
         (strip (scrolled before (target-after before '(b e f a) '(f a)))))
    (is (= 969 (drawn-strip-offset strip)))
    (is (= 1467 (drawn-x 'f strip)))))

(test an-edit-that-keeps-the-camera-keeps-the-slide
  ;; linear, 960 over 100 ms: 240 left at 75 ms. Settings are read when a slide
  ;; starts, so a change to them waits for the next one, a bad one included
  (multiple-value-bind (strip plan) (mid-slide)
    (dolist (params (list (slide-params) (slide-params :duration 1000 :easing :bounce)))
      (let ((after (target-after plan '(b a e f) '(f) params)))
        (is (equalp (plan-camera plan) (plan-camera after))
            "fixture: the camera changed")
        (multiple-value-bind (next invalid-p) (strip-after strip after 75)
          (is (= 240 (drawn-strip-offset next)) "~S" params)
          (is (null invalid-p) "~S" params))))))

(test replacing-every-tile-drops-the-slide
  (multiple-value-bind (strip plan) (mid-slide)
    (loop for (history same-p) in '(((z) t) ((w) nil))
          for after = (target-after plan '(w x y z) history
                                    (slide-params :easing :bounce))
          do (is (eq same-p (equalp (plan-camera plan) (plan-camera after)))
                 "fixture: the camera of ~S" history)
             (is-true (multiple-value-call #'rests-p (strip-after strip after 50))
                      "~S" history))))

(test a-duration-of-zero-starts-no-slide
  (multiple-value-bind (strip plan) (mid-slide)
    (let ((back (target-after plan '(a b e f) '(a) (slide-params :duration 0))))
      (is-true (multiple-value-call #'rests-p (scrolled plan back)) "from rest")
      (is-true (multiple-value-call #'rests-p (strip-after strip back 25))
               "in mid-slide"))))

(test invalid-settings-start-no-slide-and-are-reported-once
  (multiple-value-bind (strip plan) (mid-slide)
    (dolist (params (list (slide-params :duration -1) (slide-params :easing :bounce)
                          (slide-params :duration 0 :easing :bounce)))
      (let ((back (target-after plan '(a b e f) '(a) params)))
        (dolist (before (list strip (strip-after nil plan 0)))
          (multiple-value-bind (next invalid-p) (strip-after before back 25)
            (is-true (at-rest-p next) "~S" params)
            (is-true invalid-p "~S was not reported" params)
            (is-true (multiple-value-call #'rests-p (strip-after next back 50))
                     "~S was reported again" params)))))))

(test easing-strip-p-is-true-for-a-strip-without-a-zoomed-tile
  (flet ((shown (marks &optional floating)
           (show-in-output (marked-plan *strip* marks :area *strip-area*
                                                      :history (if floating '(z) '(a))
                                                      :floating floating))))
    (is-true (easing-strip-p (strip-plan)))
    (is-false (easing-strip-p (strip-plan '(share-h () a b))) "another rule")
    (is-false (easing-strip-p (make-plan)) "the empty plan")
    (dolist (zoom '(:maximized :fullscreen))
      (let ((plan (shown `((a ,zoom :on)))))
        (is (eq zoom (plan-zoom-of plan 'a)) "fixture: a is not ~S" zoom)
        (is-false (easing-strip-p plan) "a ~S tile" zoom)))
    (let ((plan (shown '() (floats-in-box '(z :maximized :on)))))
      (is (eq :maximized (plan-zoom-of plan 'z)) "fixture: z is not maximised")
      (is-true (easing-strip-p (layer-plan plan :tiled)) "under a maximised float"))))

(test next-tick-keeps-its-cadence-and-starts-again-after-a-pause
  ;; a period is 50/3 ms: the tick after 100 is at 350/3, unless that has passed
  (loop for (now next) in '((90 350/3) (116 350/3) (350/3 350/3)
                            (117 401/3) (5000 15050/3))
        do (is (= next (next-tick 100 now)) "at ~S" now))
  (let ((due 100))
    (loop repeat 10 do (setf due (next-tick due (+ due 3))))
    (is (= 800/3 due) "ten wakes, each 3 ms late, moved the ticks to ~S" due)))
