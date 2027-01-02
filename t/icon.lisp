;;;; Drawn icons (IMP-218): an icon is data, shapes on a square grid, scaled
;;;; into a cell as :shape picture steps.

(in-package #:orrery/tests)

(def-suite* icon :in :unit)

(test an-icon-is-a-grid-and-shapes-inside-it
  (is-true (icon-p '(:grid 16)))
  (is-true (icon-p '(:grid 16 (:rect 0 0 16 16) (:frame 1 2 6 12 1)
                     (:polygon 0 0 16 0 8 16))))
  (is-false (icon-p "T"))
  (is-false (icon-p '(:grid 0)))
  (is-false (icon-p '(:grid 16 (:rect 0 0 17 16))) "it leaves the grid")
  (is-false (icon-p '(:grid 16 (:rect 0 0 16))))
  (is-false (icon-p '(:grid 16 (:polygon 0 0 1 1))) "two points")
  (is-false (icon-p '(:grid 16 (:circle 8 8 4)))))

(test an-icon-fills-the-square-centred-in-its-box
  ;; a 10 x 20 box at (100 0): the square is 10, from y 5
  (is (equal '((:shape ((100 5 110 5 110 15 100 15)) #xff0000ff))
             (icon-steps '(:grid 4 (:rect 0 0 4 4)) '(100 0 10 20) #xff0000ff))))

(test a-frame-is-its-outline-around-a-hole
  ;; grid 4 into 8: a grid unit is 2 pixels
  (is (equal '((:shape ((0 0 8 0 8 8 0 8) (2 2 6 2 6 6 2 6)) 1))
             (icon-steps '(:grid 4 (:frame 0 0 4 4 1)) '(0 0 8 8) 1))))

(test grid-points-round-to-whole-pixels
  ;; grid 16 into 21: 1 is 1.3, 15 is 19.7 and 8 is 10.5, to even
  (is (equal '((:shape ((1 1 20 1 10 20)) 1))
             (icon-steps '(:grid 16 (:polygon 1 1 15 1 8 15)) '(0 0 21 21) 1))))

(test each-shape-is-a-step-of-its-own
  ;; so shapes that overlap both fill: even-odd cuts holes within a shape only
  (is (= 2 (length (icon-steps '(:grid 2 (:rect 0 0 2 2) (:rect 0 0 1 1))
                               '(0 0 8 8) 1)))))

(test an-icon-as-svg-has-a-path-for-each-shape
  ;; on its grid, each filled even-odd on its own, as ICON-STEPS draws them
  (is (string= (format nil "~{~A~%~}"
                       '("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 4 4\" shape-rendering=\"crispEdges\">"
                         "<path fill=\"#fff\" fill-rule=\"evenodd\" d=\"M0 0L4 0L4 4L0 4ZM1 1L3 1L3 3L1 3Z\"/>"
                         "<path fill=\"#fff\" fill-rule=\"evenodd\" d=\"M0 0L4 0L2 4Z\"/>"
                         "</svg>"))
               (icon-svg '(:grid 4 (:frame 0 0 4 4 1) (:polygon 0 0 4 0 2 4))))))

(test the-noctalia-plugins-icon-files-are-the-built-in-layout-icons
  ;; `just layout-icons` writes them
  (let ((files (uiop:directory-files
                (asdf:system-relative-pathname "orrery" "contrib/noctalia/keys/icons/"))))
    (is (equal (sort (loop for (rule icon) on *layout-icons* by #'cddr
                           collect (cons (string-downcase rule) (icon-svg icon)))
                     #'string< :key #'car)
               (sort (loop for file in files
                           collect (cons (pathname-name file) (uiop:read-file-string file)))
                     #'string< :key #'car)))))

(test the-built-in-layout-icons-are-a-setting
  (is (equal *layout-icons*
             (style-layout-icons (make-style :layout-icons *layout-icons*)))))
