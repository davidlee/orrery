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

;;; The folds: an accordion's children easing from one concertina to the next.
;;; The rows use RULES's accordion of a, b and c in *tile*, 120 by 60 at y 20, under
;;; the barred style: strips 15 high, the open child 30. Its edges are (20 50 65 80)
;;; with a open, (20 35 65 80) with b and (20 35 50 80) with c.

(defun concertina-placements (active &optional (children '(a b c)) (place *tile*))
  "The accordion's placements of CHILDREN in the rect PLACE, the open one at ACTIVE."
  (placements-of 'accordion children :active active :rect place
                                     :params (accordion-params (barred-style))))

(defun fold-params (&key (duration 100) (easing :linear))
  "An accordion's params: a fold of DURATION and EASING."
  (list :duration duration :easing easing))

(defun folded (from to &optional (instant 0) (params (fold-params)))
  "FOLD-AFTER's values when the open child moves from FROM to TO at INSTANT, both
indexes, the accordion drawn at rest before."
  (fold-after (fold-after nil (concertina-placements from) params 0)
              (concertina-placements to) params instant))

(defun frame-forms (fold active instant)
  "The frame FOLD draws at INSTANT, of the accordion open at ACTIVE, as data: each
child's (y height kind), KIND that of its bar request."
  (loop for placed in (fold-placements fold (concertina-placements active) instant)
        for rect = (placement-rect placed)
        collect (list (rect-y rect) (rect-height rect)
                      (bar-request-kind (placement-request placed)))))

(defun target-forms (active)
  "The (y height kind) of each child of the accordion at rest, open at ACTIVE."
  (frame-forms (fold-after nil (concertina-placements active) (fold-params) 0)
               active 0))

(test easing-remaining-of-cubic-in-out-is-symmetric-about-the-middle
  (loop for (progress remaining) in '((0 1) (1/4 15/16) (1/2 1/2) (3/4 1/16) (1 0))
        do (is (= remaining (easing-remaining :cubic-in-out progress))
               "at ~S" progress)))

(test easing-remaining-of-expo-in-out-is-symmetric-and-exact-at-its-ends
  (loop for (progress remaining) in '((0 1) (1/4 63/64) (1/2 1/2) (3/4 1/64) (1 0))
        do (is (= remaining (easing-remaining :expo-in-out progress))
               "at ~S" progress)))

(test the-in-out-easings-are-valid
  (is (null (invalid-motion-params (fold-params :easing :cubic-in-out))))
  (is (null (invalid-motion-params (fold-params :easing :expo-in-out)))))

(test a-fold-with-none-before-it-is-drawn-at-rest
  (let ((fold (fold-after nil (concertina-placements 1) (fold-params) 0)))
    (is (null (drawn-fold-motions fold)))
    (is (equal '((20 15 :strip) (35 30 :title) (65 15 :strip))
               (frame-forms fold 1 0)))))

(test a-focus-change-folds-from-the-drawn-concertina-to-the-target
  ;; from a open to c open: the first frame is a open, the last c open, exactly
  (let ((fold (folded 0 2 100)))
    (is (equal (target-forms 0) (frame-forms fold 2 100)) "the first frame")
    (is (equal (target-forms 2) (frame-forms fold 2 200)) "the last frame")
    (is (equal (target-forms 2) (frame-forms fold 2 9000)) "long after")))

(test a-folding-concertina-keeps-its-children-abutting-in-its-rect
  ;; every frame partitions 20..80; b, a strip at both ends, stays one, as it rises
  (let ((fold (folded 0 2 0)))
    (loop for instant from 0 to 100 by 5
          for forms = (frame-forms fold 2 instant)
          do (is (= 20 (first (first forms))) "at ~S" instant)
             (is (= 80 (reduce #'+ (mapcar #'second forms)
                               :initial-value 20))
                 "at ~S: ~S" instant forms)
             (loop for (one other) on forms
                   while other
                   do (is (= (+ (first one) (second one)) (first other))
                          "at ~S: ~S" instant forms))
             (is (equal '(15 :strip) (rest (second forms)))
                 "at ~S: ~S" instant forms))))

(test a-child-taller-than-a-strip-is-open-and-no-shorter
  ;; halfway, linear: b's edges are each 7.5 from rest, rounded to 8; a and c
  ;; take the rest with titles
  (is (equal '((20 23 :title) (43 15 :strip) (58 22 :title))
             (frame-forms (folded 0 2 0) 2 50)))
  ;; a strip-high child, even one that is opening, is a strip
  (dolist (forms (loop for instant from 0 to 100
                       collect (frame-forms (folded 0 2 0) 2 instant)))
    (loop for (nil height kind) in forms
          do (is (eq (if (> height 15) :title :strip) kind) "~S" forms))))

(test a-focus-change-mid-fold-turns-from-where-the-children-are-drawn
  ;; a to c, then at 50 on to b: the new fold starts at the halfway frame
  (let* ((params (fold-params))
         (halfway (folded 0 2 0))
         (turned (fold-after halfway (concertina-placements 1) params 50)))
    (is (equal (frame-forms halfway 2 50) (frame-forms turned 1 50)))
    (is (equal (target-forms 1) (frame-forms turned 1 150)))))

(test an-unchanged-target-lets-the-fold-go-on
  (let* ((fold (folded 0 2 0))
         (next (fold-after fold (concertina-placements 2) (fold-params) 50)))
    (is (equal (frame-forms fold 2 50) (frame-forms next 2 50)))))

(test a-fold-comes-to-rest-when-its-motion-is-over
  (is (null (drawn-fold-motions
             (fold-after (folded 0 2 0) (concertina-placements 2) (fold-params)
                         100)))))

(test a-fold-snaps-when-it-cannot-move
  ;; a child arrived; a duration of 0; and no concertina, a single child
  (let ((fold (fold-after nil (concertina-placements 0) (fold-params) 0)))
    (is (null (drawn-fold-motions
               (fold-after fold (concertina-placements 3 '(a b c d)) (fold-params)
                           10)))))
  (is (null (drawn-fold-motions (folded 0 2 0 (fold-params :duration 0)))))
  (is (null (fold-after nil (concertina-placements 0 '(a)) (fold-params) 0))))

(test an-accordion-whose-own-place-changes-is-drawn-there-at-once
  ;; at rest and in mid-fold: its bottom edge dragged up by 10, or all of it moved
  ;; down by 10. Eased, it would be drawn over its neighbour (SL-047)
  (dolist (fold (list (fold-after nil (concertina-placements 0) (fold-params) 0)
                      (folded 0 2 0)))
    (dolist (place (list (rect 0 20 120 50) (rect 0 30 120 60)))
      (let ((placements (concertina-placements 0 '(a b c) place)))
        (is (null (drawn-fold-motions
                   (fold-after fold placements (fold-params) 50)))
            "~S" place)))))

(test a-fold-with-invalid-settings-snaps-and-says-so
  (multiple-value-bind (fold invalid-p) (folded 0 2 0 (fold-params :easing :bounce))
    (is (null (drawn-fold-motions fold)))
    (is-true invalid-p)))

;;; A fold in the plan: evaluation with the folds drawn (CALL-WITH-FOLDS), which
;;; places each accordion's children by its fold, so bars and clients come from one
;;; placement.

(defun fold-frames (instants &optional (params (fold-params)))
  "The plans of the accordion of a, b and c under PARAMS drawn at each of INSTANTS
once the open child has moved from a to c at 0."
  (let* ((tree (stamped `(accordion ,params a b c)))
         (folds (turned-folds tree)))
    (loop for instant in instants
          collect (folding-evaluation tree '(c) folds instant))))

;;; A default that no motion can use stops the motion of its own rule alone

(defun strip-motion ()
  "(values WARNINGS MOVING-P) of a strip that stores no setting as the focus
goes from a to d: MOVING-P true when it slides."
  (destructuring-bind (a b c d) (adopted-windows :a :b :c :d)
    (let ((wm (make-test-wm :tree (list 'run-h nil a b c d) :focus (list a)
                            :area (rect-form *strip-area*))))
      (arranged wm)
      (orrery.wm::advance-strips wm 0)
      (user-focus (first (wm-seats wm)) d wm)
      (arranged wm)
      (let (moving-p)
        (values (warnings-from
                 (lambda ()
                   (orrery.wm::advance-strips wm 0)
                   (setf moving-p
                         (not (at-rest-p (orrery.wm::cell-drawn-strip
                                          wm (presented-cell wm)))))
                   (orrery.wm::advance-strips wm 25)))
                moving-p)))))

(defun fold-motion ()
  "(values WARNINGS MOVING-P) of an accordion that stores no setting as its open
child changes: MOVING-P true when it folds."
  (let (folds)
    (values (warnings-from
             (lambda () (setf folds (turned-folds (stamped '(accordion () a b c))))))
            (and (drawn-fold-motions (cdr (first folds))) t))))

(test an-invalid-default-stops-only-its-own-rules-motion
  (loop for (rule key value) in '((run-h :duration -1) (run-h :easing :bounce)
                                  (accordion :duration -1)
                                  (accordion :easing :bounce))
        do (with-rule-defaults '((run-h :width 1/2 :margin 16 :duration 100
                                        :easing :linear)
                                 (accordion :duration 100 :easing :linear))
             (setf (rule-default rule key) value)
             (loop for (moved motion) in '((run-h strip-motion)
                                           (accordion fold-motion))
                   do (multiple-value-bind (warnings moving-p) (funcall motion)
                        (let ((bad-p (eq rule moved)))
                          (is (eq (not bad-p) moving-p)
                              "~S ~S ~S: does ~S move?" rule key value moved)
                          (is (= (if bad-p 1 0) (length warnings))
                              "~S ~S ~S: ~S warned ~S"
                              rule key value moved warnings)
                          (when bad-p
                            (is (search (format nil "~(~S~) ~S" key value)
                                        (first warnings) :test #'char-equal)
                                "~S does not name ~S ~S"
                                warnings key value))))))))

(defun window-bar (plan window)
  "The bar PLAN publishes for WINDOW."
  (find window (plan-bars plan) :key #'bar-subject))

(defun client-margins (plan window)
  "How far WINDOW's client in PLAN sits inside the space its bar leaves: (rows
between the bar and the client's top, rows between the client's bottom and its
tile's bottom); nil for a hidden client."
  (let ((placed (plan-placement plan window))
        (bar (window-bar plan window)))
    (when (placement-visible-p placed)
      (let ((client (placement-rect placed))
            (reserve (bar-reserve bar))
            (bounds (bar-bounds bar)))
        (list (- (rect-y client) (+ (rect-y reserve) (rect-height reserve)))
              (- (+ (rect-y bounds) (rect-height bounds))
                 (+ (rect-y client) (rect-height client))))))))

(test a-plan-drawn-at-rest-is-the-target-plan
  (let ((tree (stamped '(accordion () a b c))))
    (flet ((forms (plan) (mapcar (lambda (w) (window-form plan w)) '(a b c))))
      (is (equal (forms (evaluate tree *fold-area* '(b) (barred-style)))
                 (forms (call-with-folds '() 0
                                         (lambda ()
                                           (evaluate tree *fold-area* '(b)
                                                     (barred-style))))))))))

(test every-frame-of-a-fold-draws-each-client-just-under-its-bar
  ;; the target's open child c gives the margins a client keeps inside its tile;
  ;; every open child of every frame keeps them, and the tiles abut
  (destructuring-bind (settled &rest frames)
      (fold-frames (list* 100 (loop for i from 0 below 100 by 5 collect i)))
    (let ((margins (client-margins settled 'c))
          (open-seen nil))
      (is (null (client-margins settled 'a)) "fixture: a is folded at rest")
      (dolist (plan frames)
        (loop for (one other) on '(a b c)
              for bounds = (bar-bounds (window-bar plan one))
              while other
              do (is (= (+ (rect-y bounds) (rect-height bounds))
                        (rect-y (bar-bounds (window-bar plan other))))
                     "~S and ~S do not abut" one other))
        (dolist (window '(a b c))
          (let ((found (client-margins plan window)))
            (when found
              (push window open-seen)
              (is (equal margins found) "~S: ~S" window found)))))
      (is (subsetp '(a c) open-seen) "a frame showed a and c open"))))
