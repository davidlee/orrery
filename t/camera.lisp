;;;; The camera: where a strip is seen from. See SL-020 design § The camera.
;;;;
;;;; Cameras are built with CAMERA-AT and compared with EQUALP, never read.

(in-package #:orrery/tests)

(def-suite* camera :in :unit)

(defparameter *viewport* (rect 0 0 1000 800)
  "The viewport of the camera rows: edges at 0 and 1000.")

(defun follows-to (from rect margin expected-x expected-left
                   &key (viewport *viewport*))
  "Check that the camera at X = FROM, following RECT (a canvas rect, given as
\(x y width height)) with MARGIN in VIEWPORT, is the camera at EXPECTED-X, and
that it shows RECT with its left edge at EXPECTED-LEFT, as integer pixels."
  (let* ((rect (apply #'rect rect))
         (camera (camera-following (camera-at from) rect viewport margin))
         (shown (camera-rect camera rect)))
    (is (equalp (camera-at expected-x) camera)
        "from ~D, ~S, margin ~D: expected the camera at ~D" from (rect-form rect)
        margin expected-x)
    (is (equal (list expected-left (rect-width rect))
               (list (rect-x shown) (rect-width shown))))
    (is (every #'integerp (rect-form shown)))))

(test a-rect-wholly-inside-the-viewport-leaves-the-camera-where-it-is
  ;; viewport 0..1000, margin 32. Each rect shows inside it, though the first
  ;; two are within the margin of an edge: columns that fit never scroll.
  (follows-to 0 '(4 0 200 100) 32 0 4)          ; 4..204, 4 px from the left
  (follows-to 0 '(790 0 200 100) 32 0 790)      ; 790..990, 10 px from the right
  (follows-to 0 '(800 0 200 100) 32 0 800)      ; 800..1000, flush right
  ;; under a camera at 50: 54 - 50 = 4 and 790 - 50 = 740
  (follows-to 50 '(54 0 200 100) 32 50 4)
  (follows-to 50 '(790 0 200 100) 32 50 740))

(test a-rect-off-the-left-lands-its-margin-inside-the-left-edge
  ;; camera 0, rect -300..-100: camera = -300 - 0 - 32 = -332, shown at 32
  (follows-to 0 '(-300 0 200 100) 32 -332 32)
  ;; camera 100, rect 50..250 shows at -50: camera = 50 - 0 - 32 = 18
  (follows-to 100 '(50 0 200 100) 32 18 32)
  ;; a rect 1 px over the edge moves too: shown at -1, camera 0 + -1 - 32
  (follows-to 0 '(-1 0 200 100) 32 -33 32)
  ;; margin 0 lands flush with the edge: camera = -300
  (follows-to 0 '(-300 0 200 100) 0 -300 0))

(test a-rect-off-the-right-lands-its-margin-inside-the-right-edge
  ;; camera 0, rect 1200..1400: camera = 1400 - (1000 - 32) = 432, shown at 768
  ;; (right edge 968)
  (follows-to 0 '(1200 0 200 100) 32 432 768)
  ;; rect 800..1001 sticks out by 1: camera = 1001 - 968 = 33, shown at 767
  (follows-to 0 '(800 0 201 100) 32 33 767)
  ;; under a camera at -500, rect 100..300 shows at 600..800 inside; rect
  ;; 600..800 shows at 1100..1300: camera = 800 - 968 = -168, shown at 768
  (follows-to -500 '(100 0 200 100) 32 -500 600)
  (follows-to -500 '(600 0 200 100) 32 -168 768))

(test a-rect-with-less-room-than-two-margins-lands-wholly-inside
  ;; width 900 leaves 100 of room; margin 60 wants 120, so the margin is half
  ;; the room, 50: off the right, camera = 1900 - (1000 - 50) = 950, shown 50
  (follows-to 0 '(1000 0 900 100) 60 950 50)
  ;; off the left, camera = -950 - 0 - 50 = -1000, shown at 50
  (follows-to 0 '(-950 0 900 100) 60 -1000 50)
  ;; width 899 leaves 101; half is 50.5, floored to 50: camera = 1899 - 950
  ;; = 949, shown 51..950
  (follows-to 0 '(1000 0 899 100) 60 949 51)
  ;; a column as wide as the viewport has no room: margin 0, camera = 2000 -
  ;; 1000 = 1000, shown at 0
  (follows-to 0 '(1000 0 1000 800) 32 1000 0)
  (follows-to 0 '(-1000 0 1000 800) 32 -1000 0)
  ;; the same column at the left edge, seen from camera 500 (shown at -500)
  (follows-to 500 '(0 0 1000 800) 32 0 0))

(test a-rect-wider-than-the-viewport-lands-with-its-left-edge-at-the-viewports
  ;; width 1200 > 1000: no margin; camera = 300 - 0 = 300, shown at 0
  (follows-to 0 '(300 0 1200 100) 32 300 0)
  ;; already at the left edge but too wide to be inside: camera stays 0
  (follows-to 0 '(0 0 1200 100) 32 0 0)
  ;; in a viewport at x 20: left edge lands at 20, camera = 300 - 20 = 280
  (follows-to 0 '(300 0 1200 100) 32 280 20 :viewport (rect 20 10 1000 800)))

(test the-origin-camera-moves-no-rect
  (is (equal '(5 6 7 8)
             (rect-form (camera-rect (origin-camera) (rect 5 6 7 8)))))
  (is (equal '(-5 6 7 8)
             (rect-form (camera-rect (origin-camera) (rect -5 6 7 8))))))

(test a-camera-moves-a-rect-left-by-its-slide
  (is (equal '(-95 6 7 8) (rect-form (camera-rect (camera-at 100) (rect 5 6 7 8))))))

(test a-half-pixel-viewport-gives-an-integer-camera-inside-its-rounded-edges
  ;; viewport 1/2..999.5: edges round inward to 1 and 999
  (let ((viewport (rect 1/2 0 999 800)))
    ;; rect 0..200 lies left of 1: camera = 0 - 1 - 32 = -33, shown at 33
    (follows-to 0 '(0 0 200 100) 32 -33 33 :viewport viewport)
    ;; rect -300..-100: camera = -300 - 1 - 32 = -333, shown at 33
    (follows-to 0 '(-300 0 200 100) 32 -333 33 :viewport viewport)
    ;; rect 1200..1400: camera = 1400 - (999 - 32) = 433, right edge at 967
    (follows-to 0 '(1200 0 200 100) 32 433 767 :viewport viewport)
    ;; rect 800..1000 sticks out past 999: camera = 1000 - 967 = 33, shown 767
    (follows-to 0 '(800 0 200 100) 32 33 767 :viewport viewport)
    ;; a rect inside the rounded edges stays
    (follows-to 0 '(1 0 200 100) 32 0 1 :viewport viewport)))

(test a-centring-camera-shows-a-rects-centre-at-the-viewports
  ;; viewport 0..1000, centre 500: a rect centred at 200 needs the camera at
  ;; -300; a viewport 20..980 has the same centre. A half-pixel centre rounds
  ;; to a whole camera.
  (dolist (row '(((100 0 200 100) (0 0 1000 800) -300)
                 ((660 0 320 100) (20 0 960 800) 320)
                 ((0 0 301 100) (0 0 1000 800) -350)))
    (destructuring-bind (rect viewport expected) row
      (let ((camera (camera-centring (apply #'rect rect) (apply #'rect viewport))))
        (is (equalp (camera-at expected) camera) "~S in ~S" rect viewport)
        (is (integerp (rect-x (camera-rect camera (apply #'rect rect)))))))))

(defun kept-within (from extent expected-x &key (viewport *viewport*))
  "Check that the camera at X = FROM, kept within EXTENT (a canvas rect, given
as (x y width height)) in VIEWPORT, is the camera at EXPECTED-X."
  (is (equalp (camera-at expected-x)
              (camera-within (camera-at from) (apply #'rect extent) viewport))
      "from ~D, extent ~S: expected the camera at ~D" from extent expected-x))

(test a-camera-never-shows-space-before-or-after-a-strip
  ;; viewport 0..1000; strip 0..2000: the camera ranges over 0..1000
  (kept-within -25 '(0 0 2000 800) 0)
  (kept-within 0 '(0 0 2000 800) 0)
  (kept-within 500 '(0 0 2000 800) 500)
  (kept-within 1000 '(0 0 2000 800) 1000)
  (kept-within 1025 '(0 0 2000 800) 1000)
  ;; in a viewport at x 20, a strip from 20 starts at camera 0
  (kept-within -25 '(20 0 2000 800) 0 :viewport (rect 20 0 1000 800))
  (kept-within 1100 '(20 0 2000 800) 1000 :viewport (rect 20 0 1000 800)))

(test a-strip-that-fits-is-seen-from-its-left-edge
  ;; strip 0..800 inside 0..1000: whatever the camera, it is 0
  (kept-within -25 '(0 0 800 800) 0)
  (kept-within 25 '(0 0 800 800) 0)
  ;; a strip exactly as wide as the viewport
  (kept-within 25 '(0 0 1000 800) 0))

(test a-half-pixel-strip-end-keeps-the-camera-an-integer
  ;; strip 0..1500.5: the camera stops at 501, rounded outward, so a tile
  ;; rounded to 1501 can still be shown
  (kept-within 600 '(0 0 3001/2 800) 501)
  ;; strip from 1/2 in a viewport at 1/2 (edges 1..): the camera may reach -1
  (kept-within -5 '(1/2 0 3000 800) -1 :viewport (rect 1/2 0 999 800)))

(test camera-then-shows-what-two-cameras-show-in-turn
  ;; (first then both): slides add up
  (dolist (row '((0 0 0) (0 120 120) (120 0 120) (-60 100 40)
                 (100 -60 40) (-80 -20 -100)))
    (destructuring-bind (first then total) row
      (let ((both (camera-then (camera-at first) (camera-at then)))
            (rect (rect 500 6 7 8)))
        (is (equalp (camera-at total) both) "~D then ~D" first then)
        (is (equal (rect-form (camera-rect (camera-at then)
                                           (camera-rect (camera-at first) rect)))
                   (rect-form (camera-rect both rect)))
            "~D then ~D" first then)))))

(test offset-camera-shows-a-rect-its-offset-to-the-right
  ;; drawing a rect 100 right is a camera sliding 100 left, at -100; and -40
  ;; is a camera at 40.
  (dolist (row '((100 -100) (-40 40)))
    (destructuring-bind (offset slide) row
      (let ((camera (offset-camera offset)))
        (is (equalp (camera-at slide) camera) "offset ~D" offset)
        (is (equal (list (+ 500 offset) 6 7 8)
                   (rect-form (camera-rect camera (rect 500 6 7 8))))
            "offset ~D" offset)))))

(test a-strips-camera-reaches-a-minimised-column-at-its-end
  ;; 960 inside 20..980, gap insets 5, so a 20+10 bar is 30 wide; with
  ;; :bar-height 40 it is 50. Open columns 1440 end at 2900; extents 2940
  ;; (2980) end 2960 (3000), cameras 2960-980=1980 and 3000-980=2020.
  (let* ((style (test-style :bar-height 20 :inner-gap 10 :padding '(5 20 5 20)))
         (area (rect 0 0 1000 800))
         (padded (padded-area area style))
         (rows '(((:width 3/2) 1980 (955 10 20 780))
                 ((:width 3/2 :bar-height 40) 2020 (935 10 40 780)))))
    (is (equal '(20 5 960 790) (rect-form padded)) "fixture: padded viewport")
    (dolist (row rows)
      (destructuring-bind (params camera reserve) row
        (let* ((form `(run-h ,params a b (:minimised c) (:minimised d)))
               (plan (show-camera (evaluated-plan form :area area :style style)
                                  (camera-at 5000)))
               (bars (plan-bars plan)))
          (is (equalp (camera-at camera) (plan-camera plan)) "camera")
          (is (eq 'd (and bars (bar-subject (car (last bars)))))
              "fixture: d is the last bar")
          (when bars
            (is (equal reserve (rect-form (bar-reserve (car (last bars))))))
            (is (< (+ (rect-x (bar-reserve (car (last bars))))
                      (rect-width (bar-reserve (car (last bars)))))
                   (+ (rect-x padded) (rect-width padded)))
                "the reserve ends inside the padded viewport")))))))
