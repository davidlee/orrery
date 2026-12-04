;;;; Desired chrome: chrome items, ring strips and tab bars.

(in-package #:orrery/tests)

(def-suite* chrome :in :unit)

;;; Helpers. Plans are built from literals; a window reports its planned size
;;; unless a test says the client took another.

(defun placed-plan (style &rest entries)
  "A plan under STYLE of ENTRIES, window literals (window x y width height
[:hidden])."
  (plan-from-literal (list :windows entries :style style)))

(defun reported-sizes (plan &rest reports)
  "A size-of function for PLAN. Each window answers its entry in REPORTS,
\((window width height) ...), else the size of its planned rect."
  (lambda (window)
    (let ((report (assoc window reports)))
      (if report
          (values-list (rest report))
          (let ((rect (placement-rect (plan-placement plan window))))
            (values (rect-width rect) (rect-height rect)))))))

(defun strips-of (plan &key focused reports)
  "The ring strips of PLAN with FOCUSED focused, each window of REPORTS
\((window width height) ...) having taken that size."
  (ring-strips plan (apply #'reported-sizes plan reports) focused))

(defun strip-picture (plan window edge &key focused)
  "The picture of the ring strip of WINDOW at EDGE in PLAN."
  (chrome-item-picture
   (find (list :ring window edge) (strips-of plan :focused focused)
         :key #'chrome-item-key :test #'equal)))

(defun one-ring-plan (&rest entries)
  "A plan of ENTRIES under one ring 2 wide: focused #xff0000ff, unfocused
#x00ff00ff."
  (apply #'placed-plan (test-style :rings '((2 #xff0000ff #x00ff00ff)))
         entries))

;;; Sizes, origins and pictures

(test one-ring-gives-four-strips
  ;; T = 2 around (10 20 100 50): the strips are planned at top (8 18 104 2),
  ;; bottom (8 70 104 2), left (8 20 2 50) and right (110 20 2 50). The window
  ;; sits where it was proposed, (10 20), so each origin is planned - (10 20).
  (is-chrome
   '(((:ring a :top) (:window a -2 -2) 104 2 ((:fill 0 0 104 2 #x00ff00ff)))
     ((:ring a :bottom) (:window a -2 50) 104 2
      ((:fill 0 0 104 2 #x00ff00ff)))
     ((:ring a :left) (:window a -2 0) 2 50 ((:fill 0 0 2 50 #x00ff00ff)))
     ((:ring a :right) (:window a 100 0) 2 50 ((:fill 0 0 2 50 #x00ff00ff))))
   (strips-of (one-ring-plan '(a 10 20 100 50)))))

(test strips-come-in-plan-order-then-top-bottom-left-right
  (let ((plan (one-ring-plan '(b 200 20 100 50) '(a 10 20 100 50))))
    (is (equal '((:ring b :top) (:ring b :bottom) (:ring b :left)
                 (:ring b :right) (:ring a :top) (:ring a :bottom)
                 (:ring a :left) (:ring a :right))
               (mapcar #'chrome-item-key (strips-of plan))))))

(test two-rings-give-a-run-and-legs-per-ring
  ;; rings 1 (#x112233ff) and 2 (#x445566ff), T = 3 around (10 20 100 50):
  ;; the outer ring crosses the top and bottom strips as a run and two legs,
  ;; because those strips own the corners.
  (let ((plan (placed-plan (test-style :rings '((1 #xaa0000ff #x112233ff)
                                                (2 #x00bb00ff #x445566ff)))
                           '(a 10 20 100 50))))
    (is-chrome
     '(((:ring a :top) (:window a -3 -3) 106 3
        ((:fill 2 2 102 1 #x112233ff) (:fill 0 0 106 2 #x445566ff)
         (:fill 0 2 2 1 #x445566ff) (:fill 104 2 2 1 #x445566ff)))
       ((:ring a :bottom) (:window a -3 50) 106 3
        ((:fill 2 0 102 1 #x112233ff) (:fill 0 1 106 2 #x445566ff)
         (:fill 0 0 2 1 #x445566ff) (:fill 104 0 2 1 #x445566ff)))
       ((:ring a :left) (:window a -3 0) 3 50
        ((:fill 2 0 1 50 #x112233ff) (:fill 0 0 2 50 #x445566ff)))
       ((:ring a :right) (:window a 100 0) 3 50
        ((:fill 0 0 1 50 #x112233ff) (:fill 1 0 2 50 #x445566ff))))
     (strips-of plan))))

(test three-rings-step-outwards-by-the-widths-inside-them
  ;; widths 1, 2, 3: T = 6, the strips 112 wide (top, bottom) or 6 wide.
  (let ((plan (placed-plan (test-style :rings '((1 0 #x110000ff)
                                                (2 0 #x220000ff)
                                                (3 0 #x330000ff)))
                           '(a 10 20 100 50))))
    (is (equal '((:fill 5 5 102 1 #x110000ff)
                 (:fill 3 3 106 2 #x220000ff) (:fill 3 5 2 1 #x220000ff)
                 (:fill 107 5 2 1 #x220000ff)
                 (:fill 0 0 112 3 #x330000ff) (:fill 0 3 3 3 #x330000ff)
                 (:fill 109 3 3 3 #x330000ff))
               (strip-picture plan 'a :top)))
    (is (equal '((:fill 5 0 1 50 #x110000ff) (:fill 3 0 2 50 #x220000ff)
                 (:fill 0 0 3 50 #x330000ff))
               (strip-picture plan 'a :left)))
    (is (equal '((:fill 0 0 1 50 #x110000ff) (:fill 1 0 2 50 #x220000ff)
                 (:fill 3 0 3 50 #x330000ff))
               (strip-picture plan 'a :right)))
    (is (equal '((:fill 5 0 102 1 #x110000ff)
                 (:fill 3 1 106 2 #x220000ff) (:fill 3 0 2 1 #x220000ff)
                 (:fill 107 0 2 1 #x220000ff)
                 (:fill 0 3 112 3 #x330000ff) (:fill 0 0 3 3 #x330000ff)
                 (:fill 109 0 3 3 #x330000ff))
               (strip-picture plan 'a :bottom)))))

;;; Colour

(test the-focused-window-takes-the-focused-colours
  (let ((plan (one-ring-plan '(a 10 20 100 50) '(b 200 20 100 50))))
    (flet ((top-colour (window focused)
             (sixth (first (strip-picture plan window :top
                                                       :focused focused))))
           (left-colour (window focused)
             (sixth (first (strip-picture plan window :left
                                                       :focused focused)))))
      (is (= #xff0000ff (top-colour 'a 'a)))
      (is (= #x00ff00ff (top-colour 'b 'a)))
      (is (= #xff0000ff (left-colour 'a 'a)))
      (is (= #xff0000ff (top-colour 'b 'b)))
      (is (= #x00ff00ff (top-colour 'a 'b)))
      ;; nobody, or a window not in the plan: all unfocused
      (is (= #x00ff00ff (top-colour 'a nil)))
      (is (= #x00ff00ff (top-colour 'b nil)))
      (is (= #x00ff00ff (top-colour 'a 'other))))))

;;; No step

(defun gapped-style ()
  "Rings 1 (opaque), 2 (transparent when unfocused), 0 wide, 3 (opaque): T = 6;
distances 0, 1, 3 and 3."
  (test-style :rings (list (make-ring :width 1 :focused #xaa0000ff
                                      :unfocused #x110000ff)
                           (make-ring :width 2 :focused #xbb0000ff
                                      :unfocused #x22222200)
                           (make-ring :width 0 :focused #xcc0000ff
                                      :unfocused #x330000ff)
                           (make-ring :width 3 :focused #xdd0000ff
                                      :unfocused #x440000ff))))

(test transparent-and-zero-width-rings-give-no-step
  ;; the outer ring still lies 3 out: the zero-width ring adds nothing to the
  ;; distance and the transparent one adds its 2
  (let ((plan (placed-plan (gapped-style) '(a 10 20 100 50))))
    (is (equal '((:fill 5 5 102 1 #x110000ff)
                 (:fill 0 0 112 3 #x440000ff) (:fill 0 3 3 3 #x440000ff)
                 (:fill 109 3 3 3 #x440000ff))
               (strip-picture plan 'a :top)))
    (is (equal '((:fill 5 0 1 50 #x110000ff) (:fill 0 0 3 50 #x440000ff))
               (strip-picture plan 'a :left)))
    ;; focused, the ring has an opaque colour and steps in; only the zero
    ;; width ring is still without
    (is (equal '((:fill 5 5 102 1 #xaa0000ff)
                 (:fill 3 3 106 2 #xbb0000ff) (:fill 3 5 2 1 #xbb0000ff)
                 (:fill 107 5 2 1 #xbb0000ff)
                 (:fill 0 0 112 3 #xdd0000ff) (:fill 0 3 3 3 #xdd0000ff)
                 (:fill 109 3 3 3 #xdd0000ff))
               (strip-picture plan 'a :top :focused 'a)))))

(test a-strip-whose-rings-give-no-step-is-still-a-strip-with-no-picture
  (let ((plan (placed-plan (test-style :rings '((2 #xff0000ff #x00ff0000)))
                           '(a 10 20 100 50))))
    (is-chrome
     '(((:ring a :top) (:window a -2 -2) 104 2 ())
       ((:ring a :bottom) (:window a -2 50) 104 2 ())
       ((:ring a :left) (:window a -2 0) 2 50 ())
       ((:ring a :right) (:window a 100 0) 2 50 ()))
     (strips-of plan))))

;;; The focus ring

(defun focus-ringed-style ()
  "Reserved rings 1 and 2 (R = 3) and an unreserved focus ring 3 wide that is
transparent unfocused."
  (test-style :rings '((1 #xa1a1a1ff #x111111ff) (2 #xa2a2a2ff #x222222ff)
                       (3 #xffcc00ff #x00000000 nil))))

(test the-focus-ring-draws-only-for-the-focused-window-outside-the-border-box
  ;; in (share-h () a b) over 0 0 1000 600, a's window rect is (3 3 494 594)
  ;; and its border box (0 0 500 600). T = 6: the top strip is planned at
  ;; (-3 -3 506 6), the left at (-3 3 6 594), the right at (497 3 6 594).
  (let* ((style (focus-ringed-style))
         (plan (evaluated-plan '(share-h () a b) :area *wide-area*
                                                 :style style)))
    (is (equal '(0 0 500 600) (border-box-form plan 'a style)))
    ;; unfocused: reserved rings only
    (is (equal '((:fill 5 5 496 1 #x111111ff)
                 (:fill 3 3 500 2 #x222222ff) (:fill 3 5 2 1 #x222222ff)
                 (:fill 501 5 2 1 #x222222ff))
               (strip-picture plan 'a :top)))
    ;; focused: the focus ring too, its fills on screen y -3 to 0 (top), x -3
    ;; to 0 (left) and x 500 to 503 (right): outside the border box
    (is (equal '((:fill 5 5 496 1 #xa1a1a1ff)
                 (:fill 3 3 500 2 #xa2a2a2ff) (:fill 3 5 2 1 #xa2a2a2ff)
                 (:fill 501 5 2 1 #xa2a2a2ff)
                 (:fill 0 0 506 3 #xffcc00ff) (:fill 0 3 3 3 #xffcc00ff)
                 (:fill 503 3 3 3 #xffcc00ff))
               (strip-picture plan 'a :top :focused 'a)))
    (is (equal '((:fill 5 0 1 594 #xa1a1a1ff) (:fill 3 0 2 594 #xa2a2a2ff)
                 (:fill 0 0 3 594 #xffcc00ff))
               (strip-picture plan 'a :left :focused 'a)))
    (is (equal '((:fill 0 0 1 594 #xa1a1a1ff) (:fill 1 0 2 594 #xa2a2a2ff)
                 (:fill 3 0 3 594 #xffcc00ff))
               (strip-picture plan 'a :right :focused 'a)))
    ;; the other window is unfocused: no focus step
    (is (= 4 (length (strip-picture plan 'b :top :focused 'a))))))

;;; Which windows have strips

(test a-hidden-window-with-area-has-four-strips
  (let ((plan (one-ring-plan '(a 10 20 100 50 :hidden))))
    (is (equal '((:ring a :top) (:ring a :bottom) (:ring a :left)
                 (:ring a :right))
               (mapcar #'chrome-item-key (strips-of plan))))))

(test a-window-without-area-has-no-strips
  (is (null (strips-of (one-ring-plan '(a 10 20 0 50)))))
  (is (null (strips-of (one-ring-plan '(a 10 20 100 0)))))
  ;; only the window with area is dressed
  (is (equal '((:ring b :top) (:ring b :bottom) (:ring b :left)
               (:ring b :right))
             (mapcar #'chrome-item-key
                     (strips-of (one-ring-plan '(a 10 20 0 50)
                                               '(b 10 20 100 50)))))))

(test no-ring-width-means-no-strips
  (is (null (strips-of (placed-plan (test-style) '(a 10 20 100 50)))))
  (is (null (strips-of
             (placed-plan (test-style :rings '((0 #xff0000ff #x00ff00ff)))
                          '(a 10 20 100 50))))))

(test the-empty-plan-has-no-strips
  (is (null (strips-of (make-plan))))
  (is (null (strips-of (make-plan) :focused 'a))))

;;; Origins for a client of another size

(test a-smaller-client-moves-the-origins-not-the-strips
  ;; one ring 2 wide around (10 20 100 50); planned positions: top (8 18),
  ;; bottom (8 70), left (8 20), right (110 20).
  ;; 91 by 41: spare 9 and 9, floor 4 each, so the window sits at (14 24).
  (let ((plan (one-ring-plan '(a 10 20 100 50))))
    (is (equal '((:window a -6 -6) (:window a -6 46) (:window a -6 -4)
                 (:window a 96 -4))
               (mapcar #'chrome-item-origin
                       (strips-of plan :reports '((a 91 41))))))
    ;; 90 by 40: spare 10 and 10, the window at (15 25)
    (is (equal '((:window a -7 -7) (:window a -7 45) (:window a -7 -5)
                 (:window a 95 -5))
               (mapcar #'chrome-item-origin
                       (strips-of plan :reports '((a 90 40))))))
    ;; odd on x and even on y: 91 by 40, the window at (14 25)
    (is (equal '((:window a -6 -7) (:window a -6 45) (:window a -6 -5)
                 (:window a 96 -5))
               (mapcar #'chrome-item-origin
                       (strips-of plan :reports '((a 91 40))))))
    ;; a client larger than its rect sits at the rect's origin
    (is (equal '((:window a -2 -2) (:window a -2 50) (:window a -2 0)
                 (:window a 100 0))
               (mapcar #'chrome-item-origin
                       (strips-of plan :reports '((a 120 60))))))))

(test a-hidden-window-origins-follow-its-client-too
  (let ((plan (one-ring-plan '(a 10 20 100 50 :hidden))))
    (is (equal '((:window a -7 -7) (:window a -7 45) (:window a -7 -5)
                 (:window a 95 -5))
               (mapcar #'chrome-item-origin
                       (strips-of plan :reports '((a 90 40))))))))

(test a-client-resize-changes-only-the-origins
  (let* ((plan (one-ring-plan '(a 10 20 100 50)))
         (proposed (strips-of plan))
         (resized (strips-of plan :reports '((a 90 40)))))
    (flet ((without-origin (items)
             (mapcar (lambda (form)
                       (list (first form) (third form) (fourth form)
                             (fifth form)))
                     (chrome-literal items))))
      (is (equal (without-origin proposed) (without-origin resized)))
      (is (notevery #'equal
                    (mapcar #'chrome-item-origin proposed)
                    (mapcar #'chrome-item-origin resized))))))

;;; The style is the plan's

(test ring-strips-read-the-plans-style-not-the-global-one
  (let ((dressed (let ((*style* (test-style)))
                   (strips-of (placed-plan (ringed-style)
                                           '(a 10 20 100 50)))))
        (bare (let ((*style* (ringed-style)))
                (strips-of (placed-plan (test-style) '(a 10 20 100 50))))))
    (is (= 4 (length dressed)))
    (is (null bare))))

;;; The literals themselves

(test chrome-literal-reads-an-item-as-a-form
  (let ((item (make-chrome-item :key '(:ring a :top)
                                :origin '(:window a -2 -2)
                                :width 104 :height 2
                                :picture '((:fill 0 0 104 2 255)))))
    (is (equal '(((:ring a :top) (:window a -2 -2) 104 2
                  ((:fill 0 0 104 2 255))))
               (chrome-literal (list item))))
    (is-chrome (chrome-literal (list item)) (list item))
    ;; two items built alike read as equal forms (EQUAL on the structs
    ;; themselves would compare identity)
    (is (equal (chrome-item-form item)
               (chrome-item-form
                (make-chrome-item :key '(:ring a :top)
                                  :origin '(:window a -2 -2)
                                  :width 104 :height 2
                                  :picture '((:fill 0 0 104 2 255))))))))

(test is-chrome-reports-the-first-difference
  (let* ((top (make-chrome-item :key '(:ring a :top) :origin '(:window a 0 0)
                                :width 4 :height 1 :picture '()))
         (left (make-chrome-item :key '(:ring a :left) :origin '(:window a 0 0)
                                 :width 1 :height 4 :picture '()))
         (forms (chrome-literal (list top left))))
    (is (null (chrome-difference forms (list top left))))
    ;; a differing second item: index, its key, the expected and actual forms
    (is (equal (list 1 '(:ring a :left) (second forms)
                     '((:ring a :left) (:window a 0 0) 2 4 ()))
               (chrome-difference forms
                                  (list top (make-chrome-item
                                             :key '(:ring a :left)
                                             :origin '(:window a 0 0)
                                             :width 2 :height 4
                                             :picture '())))))
    ;; a missing item, and an extra one
    (is (equal (list 1 '(:ring a :left) (second forms) nil)
               (chrome-difference forms (list top))))
    (is (equal (list 2 '(:ring a :left) nil (second forms))
               (chrome-difference (list (first forms) (second forms))
                                  (list top left left))))))
