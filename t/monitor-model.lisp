;;;; The decisions about displays that need no window manager: which output is
;;;; which monitor, which is focused and what it shows, the order next and
;;;; previous follow, and a step from one display to the next. See SL-058's
;;;; design § Matching and § Direction.

(in-package #:orrery/tests)

(def-suite* monitor-model :in :unit)

;;; Matching. A SPEC is (subject [connector [description]]); a spec of the
;;; subject alone has no identity.

(defun identified (specs)
  "SPECS as the (subject . identity) list MATCHED-MONITORS takes."
  (loop for (subject . facts) in specs
        collect (cons subject (and facts
                                   (display-identity (first facts) (second facts))))))

(defparameter *matching-cases*
  '(("the same display on its socket"
     ((:o "DP-1" "Dell A (DP-1)")) ((:m "DP-1" "Dell A (DP-1)")) ((:o . :m)))
    ("the same display on another socket"
     ((:o "DP-2" "Dell A (DP-2)")) ((:m "DP-1" "Dell A (DP-1)")) ((:o . :m)))
    ("two alike on their sockets"
     ((:o1 "DP-1" "Dell (DP-1)") (:o2 "DP-2" "Dell (DP-2)"))
     ((:m2 "DP-2" "Dell (DP-2)") (:m1 "DP-1" "Dell (DP-1)"))
     ((:o1 . :m1) (:o2 . :m2)))
    ("two alike, one moved: the one that stayed is matched first"
     ((:o0 "DP-0" "Dell (DP-0)") (:o1 "DP-1" "Dell (DP-1)"))
     ((:m1 "DP-1" "Dell (DP-1)") (:m2 "DP-2" "Dell (DP-2)"))
     ((:o0 . :m2) (:o1 . :m1)))
    ("of several with the description, the one used last"
     ((:o "DP-3" "Dell (DP-3)"))
     ((:m2 "DP-2" "Dell (DP-2)") (:m1 "DP-1" "Dell (DP-1)"))
     ((:o . :m2)))
    ("only the connector that ends a description is dropped"
     ((:o "DP-2" "Dell (DP-1)")) ((:m "DP-1" "Dell (DP-1)")) ((:o)))
    ("no description: the connector alone"
     ((:o "DP-1")) ((:m "DP-1" "Dell (DP-1)")) ((:o . :m)))
    ("two absent descriptions are not the same one"
     ((:o "DP-2" "")) ((:m "DP-1" "")) ((:o)))
    ("the first monitor, with no identity, takes the first output"
     ((:o1 "DP-1" "A (DP-1)") (:o2 "DP-2" "B (DP-2)")) ((:m)) ((:o1 . :m) (:o2)))
    ("neither fact is no identity"
     ((:o "DP-1" "A (DP-1)")) ((:m "" "")) ((:o . :m)))
    ("a display that is known does not take the blank monitor"
     ((:o "DP-1" "A (DP-1)")) ((:blank) (:m "DP-1" "A (DP-1)")) ((:o . :m)))
    ("a new display"
     ((:o "DP-2" "B (DP-2)")) ((:m "DP-1" "A (DP-1)")) ((:o)))
    ("another display on a known monitor's connector is a new one"
     ((:o "DP-1" "B (DP-1)")) ((:m "DP-1" "A (DP-1)")) ((:o)))
    ("a known description wins over the monitor with no identity yet"
     ((:o "DP-2" "A (DP-2)")) ((:blank) (:m "DP-1" "A (DP-1)")) ((:o . :m))))
  "Each (case outputs monitors matches), the monitors most recently used first
and the matches in connector order.")

(test matched-monitors-matches-each-case-whatever-the-outputs-order
  (loop for (name outputs monitors expected) in *matching-cases*
        do (dolist (outputs (list outputs (reverse outputs)))
             (let ((matched (matched-monitors (identified outputs)
                                              (identified monitors))))
               (is (equal expected matched)
                   "~A: ~S gave ~S" name outputs matched)))))

(test identities-are-the-same-when-both-facts-are
  (flet ((same (a b)
           (same-identity-p (apply #'display-identity a) (apply #'display-identity b))))
    (is-true (same '("DP-1" "A") '("DP-1" "A")))
    (is-true (same '("DP-1" "") '("DP-1" nil)))
    (is-false (same '("DP-1" "A") '("DP-2" "A")))
    (is-false (same '("DP-1" "A") '("DP-1" "a")))
    (is-false (same-identity-p nil (display-identity nil nil)))))

;;; Which monitor is focused, what each shows, and the order next follows.

(test the-focused-monitor-is-the-first-connected-else-the-first-without-a-host
  (loop for (connected hosted expected)
        in '(((:b :c) () :b)
             ((:c) (:a) :c)
             ((:a) (:a) :a)
             (() (:a) :b)
             (() () :a)
             (() (:a :b :c) nil))
        do (is (eq expected
                   (focused-among '(:a :b :c)
                                  :connected-p (lambda (m) (member m connected))
                                  :host (lambda (m) (member m hosted))))
               "connected ~S, hosted ~S" connected hosted)))

(test a-monitor-shows-the-context-it-holds-else-the-shared-one
  (is (eq :held (shown-context :held :shared)))
  (is (eq :shared (shown-context nil :shared))))

(test monitors-are-ordered-left-to-right-then-top-to-bottom
  (is (equal '(:a :b :c :d)
             (monitors-by-position (list (cons :d (rect 1000 500 500 500))
                                         (cons :c (rect 1000 0 500 500))
                                         (cons :b (rect 0 500 500 500))
                                         (cons :a (rect 0 0 500 500)))))))

;;; Direction between displays.

(test monitor-towards-answers-the-next-one-on-a-side
  (let ((row (list (cons :a (rect 0 0 1000 800)) (cons :b (rect 1000 0 1000 800))))
        (stack (list (cons :a (rect 0 0 1000 800)) (cons :b (rect 0 800 1000 800))))
        (gap (list (cons :a (rect 0 0 1000 800)) (cons :b (rect 1500 0 1000 800))
                   (cons :c (rect 2500 0 1000 800))))
        ;; :b is wider, so its middle lies to the right of :a's
        (wide (list (cons :a (rect 0 800 1000 800)) (cons :b (rect 0 0 1600 800)))))
    (loop for (monitors from side expected)
          in (list (list row :a :right :b)
                   (list row :b :left :a)
                   (list row :a :left nil)
                   (list row :a :bottom nil)
                   (list stack :a :bottom :b)
                   (list stack :b :top :a)
                   (list wide :a :top :b)
                   (list wide :a :right nil)
                   (list wide :b :left nil)
                   (list gap :a :right :b)
                   (list gap :c :left :b))
          do (is (eq expected (monitor-towards monitors from side))
                 "~S of ~S in ~S" side from monitors))))

(test monitor-towards-answers-the-one-opposite-the-middle-of-the-window
  ;; :a has :b above :c at its right, and :c is wider
  (let ((monitors (list (cons :a (rect 0 0 1000 1200))
                        (cons :b (rect 1000 0 1000 600))
                        (cons :c (rect 1000 600 2000 600))))
        (gap (list (cons :a (rect 0 0 1000 1200))
                   (cons :b (rect 1000 0 1000 400))
                   (cons :c (rect 1000 1000 1000 200)))))
    (loop for (monitors side window expected)
          in (list (list monitors :right (rect 0 0 1000 300) :b)
                   (list monitors :right (rect 0 900 1000 300) :c)
                   ;; level with both, and mostly with the one whose middle is farther
                   (list monitors :right (rect 0 500 1000 700) :c)
                   (list monitors :right (rect 0 100 1000 700) :b)
                   ;; a column of a strip, past the next display
                   (list monitors :right (rect 2500 900 1000 300) :c)
                   ;; only its part within the display counts
                   (list monitors :right (rect 0 500 1000 5000) :c)
                   ;; no window, or none of it within: the middle of the edge
                   (list gap :right nil :b)
                   (list gap :right (rect 0 1300 1000 100) :b)
                   ;; opposite neither: the nearest
                   (list gap :right (rect 0 500 1000 100) :b)
                   (list gap :right (rect 0 800 1000 100) :c))
          do (is (eq expected (monitor-towards monitors :a side window))
                 "~S of ~S in ~S" side window monitors))
    ;; on the seam of two alike, the first given
    (let ((b (cons :b (rect 1000 0 1000 600))) (c (cons :c (rect 1000 600 1000 600))))
      (loop for (first second) in (list (list b c) (list c b))
            do (is (eq (car first)
                       (monitor-towards (list (first monitors) first second)
                                        :a :right (rect 0 0 1000 1200))))))
    ;; the same down and up, where the extent is the width
    (let ((below (list (cons :a (rect 0 0 1200 800))
                       (cons :b (rect 0 800 600 800)) (cons :c (rect 600 800 600 800)))))
      (is (eq :b (monitor-towards below :a :bottom (rect 0 0 400 800))))
      (is (eq :c (monitor-towards below :a :bottom (rect 800 0 400 800)))))))

(defun crossed (side from window onto items)
  "The window a step towards SIDE lands on, as CROSSING and STEP-TOWARDS choose it
from the rects FROM, of the output left, WINDOW, and ONTO, of the next one, whose
windows are ITEMS."
  (multiple-value-bind (origin stops) (crossing side from window onto items)
    (let ((stop (step-towards stops origin side nil)))
      (and stop (focus-stop-subject stop)))))

(defparameter *left-output* (rect 0 0 1000 800))
(defparameter *right-output* (rect 1000 0 1000 800))

(defun halves (&key (x 1000) (height 800))
  "Two windows filling an output at X, :TOP above :BOTTOM."
  (let ((half (/ height 2)))
    (list (cons :top (rect x 0 1000 half)) (cons :bottom (rect x half 1000 half)))))

(test a-step-starts-at-the-edge-of-the-output-being-left
  (loop for (side window edge)
        in (list (list :right (rect 0 200 500 300) (rect 1000 200 0 300))
                 (list :left (rect 0 200 500 300) (rect 0 200 0 300))
                 (list :top (rect 200 0 300 500) (rect 200 0 300 0))
                 (list :bottom (rect 200 0 300 500) (rect 200 800 300 0))
                 ;; only the part of the window's extent within the output
                 (list :right (rect 900 600 500 400) (rect 1000 600 0 200))
                 ;; no window, or none of it within: the whole edge
                 (list :right nil (rect 1000 0 0 800))
                 (list :right (rect 0 900 500 100) (rect 1000 0 0 800)))
        do (let ((origin (crossing side *left-output* window *right-output* '())))
             (is (equalp edge origin) "~S from ~S started at ~S" side window origin))))

(test a-step-lands-on-windows-cut-to-the-next-output
  (multiple-value-bind (origin stops)
      (crossing :right *left-output* nil *right-output*
                (list (cons :over (rect 1900 0 500 800))
                      (cons :outside (rect 2000 0 500 800))))
    (declare (ignore origin))
    (is (equal '(:over) (mapcar #'focus-stop-window stops)))
    (is (equalp (rect 1900 0 100 800) (focus-stop-rect (first stops))))))

(test crossing-reaches-the-next-display-from-an-off-screen-column
  ;; the column lies beyond the next display, so its own rect leads nowhere
  (is (eq :near (crossed :right *left-output* (rect 2500 0 500 800) *right-output*
                         (list (cons :far (rect 1500 0 500 800))
                               (cons :near (rect 1000 0 500 800)))))))

(test crossing-takes-the-window-level-with-the-one-left
  (is (eq :bottom (crossed :right *left-output* (rect 800 500 600 300)
                           *right-output* (halves))))
  (is (eq :top (crossed :right *left-output* (rect 800 0 600 300)
                        *right-output* (halves)))))

(test crossing-between-displays-of-unequal-height
  (is (eq :bottom (crossed :right (rect 0 0 1000 1200) (rect 0 900 1000 300)
                           (rect 1000 0 1000 600) (halves :height 600)))))

(test crossing-to-a-display-with-nothing-lands-nowhere
  (is (null (crossed :right *left-output* (rect 0 0 500 800) *right-output* '()))))
