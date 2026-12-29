(in-package #:orrery/tests)

(def-suite* paint :in :unit)

;;; Helpers. The painter draws into foreign memory, so each test pre-fills the
;;; memory with a sentinel, paints, and reads the pixels back as colours.

(defconstant +sentinel+ #xDEADBEEF
  "A word no painter writes by accident: an unpainted pixel shows it.")

(defun argb-word-colour (word)
  "The #xRRGGBBAA colour of WORD, a native ARGB32 pixel (#xAARRGGBB). Exact for
opaque and transparent pixels; premultiplication is not undone."
  (logior (ash (ldb (byte 24 0) word) 8) (ldb (byte 8 24) word)))

(defun painted (picture width height &key (fill +sentinel+) (orientation :horizontal))
  "Paint PICTURE in ORIENTATION into WIDTH x HEIGHT pixels of foreign memory
pre-filled with FILL, and answer a function (x y) -> colour (#xRRGGBBAA) over the
result. A painter error propagates."
  (let* ((count (* width height))
         (memory (cffi:foreign-alloc :uint32 :count count
                                         :initial-element fill)))
    (unwind-protect
         (progn
           (paint picture memory width height orientation)
           (let ((pixels (make-array count)))
             (dotimes (index count)
               (setf (aref pixels index)
                     (argb-word-colour (cffi:mem-aref memory :uint32 index))))
             (lambda (x y) (aref pixels (+ x (* y width))))))
      (cffi:foreign-free memory))))

(defun pixels-where (pixel width height predicate)
  "The (x y colour) of every pixel of PIXEL, a function (x y) -> colour over
WIDTH x HEIGHT, for which (PREDICATE x y colour) is true. A failing test names
the offending pixels."
  (loop for y below height
        append (loop for x below width
                     for colour = (funcall pixel x y)
                     when (funcall predicate x y colour)
                       collect (list x y colour))))

(defun in-box-p (x y box)
  "True when pixel (X Y) is inside BOX, an (x y width height) list."
  (destructuring-bind (left top width height) box
    (and (<= left x (+ left width -1)) (<= top y (+ top height -1)))))

(defun wrong-inside (pixel width height box colour)
  "The pixels inside BOX that are not COLOUR."
  (pixels-where pixel width height
                (lambda (x y found) (and (in-box-p x y box) (/= found colour)))))

(defun not-transparent-outside (pixel width height boxes)
  "The pixels outside every one of BOXES that are not transparent."
  (pixels-where pixel width height
                (lambda (x y found)
                  (and (notany (lambda (box) (in-box-p x y box)) boxes)
                       (/= found 0)))))

;;; Fills

(test fill-colours-exactly-its-rect
  (let ((pixel (painted '((:fill 3 2 5 4 #xFF8000FF)) 12 10)))
    (is (null (wrong-inside pixel 12 10 '(3 2 5 4) #xFF8000FF)))
    (is (null (not-transparent-outside pixel 12 10 '((3 2 5 4)))))))

(test later-steps-cover-earlier-ones
  (let ((pixel (painted '((:fill 0 0 6 6 #xFF0000FF)
                          (:fill 3 3 6 6 #x00FF00FF))
                        10 10)))
    (is (= #x00FF00FF (funcall pixel 3 3)) "overlap shows the later colour")
    (is (= #x00FF00FF (funcall pixel 8 8)))
    (is (= #xFF0000FF (funcall pixel 0 0)) "earlier-only part keeps its colour")
    (is (= #xFF0000FF (funcall pixel 5 2)))
    (is (null (wrong-inside pixel 10 10 '(3 3 6 6) #x00FF00FF)))
    (is (= 0 (funcall pixel 9 0)) "outside both is transparent")
    (is (= 0 (funcall pixel 0 9)))))

(test pixels-outside-every-step-are-transparent
  (let ((empty (painted '() 8 6)))
    (is (null (pixels-where empty 8 6 (lambda (x y colour)
                                         (declare (ignore x y))
                                         (/= colour 0))))
        "an empty picture clears sentinel memory"))
  (let ((pixel (painted '((:fill 2 2 3 2 #x112233FF)) 8 6)))
    (is (null (not-transparent-outside pixel 8 6 '((2 2 3 2)))))))

;;; Text

(defun text-picture (text rect)
  "A one-step picture: TEXT in RECT (x y width height), opaque red."
  (destructuring-bind (x y width height) rect
    `((:text ,text ,x ,y ,width ,height #xFF0000FF ,*test-font* 14))))

(test text-changes-pixels-inside-its-rect-and-none-outside
  (let* ((rect '(10 5 60 20))
         (pixel (painted (text-picture "Hello" rect) 100 30)))
    (is (pixels-where pixel 100 30
                      (lambda (x y colour)
                        (and (in-box-p x y rect) (/= colour 0))))
        "some pixel inside the rect is drawn")
    (is (null (not-transparent-outside pixel 100 30 (list rect))))))

(test text-wider-than-its-rect-is-clipped-to-it
  (let* ((rect '(10 5 30 20))
         (pixel (painted (text-picture
                          "The quick brown fox jumps over the lazy dog" rect)
                         100 30)))
    (is (pixels-where pixel 100 30
                      (lambda (x y colour)
                        (and (in-box-p x y rect) (/= colour 0))))
        "some pixel inside the rect is drawn")
    (is (null (not-transparent-outside pixel 100 30 (list rect))))))

(test a-glyph-is-centred-in-its-rect
  ;; "|" is a narrow upright: its ink's columns straddle the rect's middle, 30
  (let* ((rect '(10 5 40 20))
         (pixel (painted `((:glyph "|" ,@rect #xFF0000FF ,*test-font* 14)) 60 30))
         (columns (mapcar #'first (pixels-where pixel 60 30
                                                (lambda (x y colour)
                                                  (declare (ignore x y))
                                                  (/= colour 0))))))
    (is-true columns "the glyph is drawn")
    (is (null (not-transparent-outside pixel 60 30 (list rect))))
    (is (<= (abs (- 30 (/ (+ (reduce #'min columns) (reduce #'max columns) 1) 2)))
            1)
        "ink columns ~D..~D" (reduce #'min columns) (reduce #'max columns))))

(test a-shape-fills-its-rings-even-odd
  ;; a frame: the 10 x 10 ring at (5 5) less the 6 x 6 hole inside it
  (let* ((pixel (painted '((:shape ((5 5 15 5 15 15 5 15) (7 7 13 7 13 13 7 13))
                             #xFF0000FF))
                         20 20))
         (edges '((5 5 10 2) (5 13 10 2) (5 5 2 10) (13 5 2 10))))
    (dolist (edge edges)
      (is (null (wrong-inside pixel 20 20 edge #xFF0000FF))))
    (is (null (not-transparent-outside pixel 20 20 edges)))))

;;; The turn. A vertical bar's picture is composed lying down and read from bottom
;;; to top: its left end is at the bottom, its top edge on the left.

(test a-vertical-bar-is-the-horizontal-picture-turned
  ;; 12 by 5 lying down; pixel (x y) standing is pixel ((11 - y) x) lying
  (let* ((picture '((:fill 0 0 12 5 #x808080FF) (:fill 1 1 3 2 #xFF0000FF)
                    (:fill 8 3 4 1 #x0000FFFF)))
         (lying (painted picture 12 5))
         (standing (painted picture 5 12 :orientation :vertical)))
    (is (null (wrong-inside standing 5 12 '(1 8 2 3) #xFF0000FF)))
    (is (null (wrong-inside standing 5 12 '(3 0 1 4) #x0000FFFF)))
    (is (null (pixels-where standing 5 12
                            (lambda (x y colour)
                              (/= colour (funcall lying (- 11 y) x))))))))

(test text-on-a-vertical-bar-starts-at-the-bottom
  ;; the rect (5 3 60 20) of a picture 80 by 26 stands at (3 15 20 60); one
  ;; letter takes less than 20 of its length
  (let* ((picture (text-picture "i" '(5 3 60 20)))
         (lying (painted picture 80 26))
         (standing (painted picture 26 80 :orientation :vertical)))
    (is (null (not-transparent-outside lying 80 26 '((5 3 20 20)))))
    (is (null (not-transparent-outside standing 26 80 '((3 55 20 20)))))
    (is-true (pixels-where standing 26 80 (lambda (x y colour)
                                            (declare (ignore x y))
                                            (/= colour 0)))
             "no text was drawn")))

(test text-clip-ends-with-its-step
  (let* ((picture (append (text-picture "Hello" '(0 0 10 10))
                          '((:fill 20 0 5 5 #x00FF00FF))))
         (pixel (painted picture 30 10)))
    (is (null (wrong-inside pixel 30 10 '(20 0 5 5) #x00FF00FF))
        "a fill after a text step is not clipped to the text's rect")))

;;; Errors

(defun painter-refusal (thunk cause)
  "The error THUNK signals when its message contains CAUSE, or NIL. Any other
error (an undefined PAINT, a type error) is not the painter refusing."
  (let ((condition (handler-case (progn (funcall thunk) nil)
                     (error (condition) condition))))
    (when (and condition
               (not (typep condition 'undefined-function))
               (search cause (princ-to-string condition)))
      condition)))

(test unknown-step-signals
  (let ((circle '(:circle 1 1 2 2 #xFF0000FF)))
    (is (painter-refusal (lambda () (painted (list circle) 8 8))
                         "unknown picture step"))
    (is (painter-refusal
         (lambda () (painted (list '(:fill 0 0 2 2 #xFF0000FF) circle) 8 8))
         "unknown picture step"))))

(test a-step-cairo-fails-signals
  ;; A lone surrogate encodes to bytes cairo rejects as UTF-8. show_text then
  ;; puts the context in error; only the status check after the last step
  ;; sees it.
  (let ((text (coerce (list #\a (code-char #xD800)) 'string)))
    (is (painter-refusal (lambda () (painted (text-picture text '(0 0 20 10))
                                             20 10))
                        "cairo context after painting"))))

(test size-cairo-refuses-signals-and-leaves-memory-untouched
  (let* ((width 32768)                  ; cairo's limit is 32767
         (height 1)
         (memory (cffi:foreign-alloc :uint32 :count (* width height)
                                              :initial-element +sentinel+)))
    (unwind-protect
         (progn
           (is (painter-refusal
                (lambda () (painted '((:fill 0 0 2 1 #xFF0000FF)) width height))
                "cairo surface"))
           (is (painter-refusal
                (lambda ()
                  (paint '((:fill 0 0 2 1 #xFF0000FF)) memory width height :horizontal))
                "cairo surface"))
           (is (null (loop for index below (* width height)
                           unless (= +sentinel+
                                     (cffi:mem-aref memory :uint32 index))
                             collect index))
               "a refused size writes nothing"))
      (cffi:foreign-free memory))))

;;; Measuring

(test text-is-measured-as-wider-the-longer-and-the-larger-it-is
  (let ((short (text-width "mm" "sans-serif" 14)))
    (is (plusp short))
    (is (< short (text-width "mmmm" "sans-serif" 14)))
    (is (< short (text-width "mm" "sans-serif" 28)))
    (is (zerop (text-width "" "sans-serif" 14)))))

;;; Float traps

(test a-c-library-may-overflow-while-cairo-draws-and-lisp-traps-as-before
  (let ((traps (getf (sb-int:get-floating-point-modes) :traps))
        (overflowed nil))
    (cffi:with-foreign-object (pixel :uint32)
      (orrery.wm::call-with-context
       pixel 1 1
       (lambda (context)
         (declare (ignore context))
         (setf overflowed
               (cffi:foreign-funcall "exp" :double 1000d0 :double)))))
    (is (sb-ext:float-infinity-p overflowed))
    (is (equal traps (getf (sb-int:get-floating-point-modes) :traps)))))

;;; Shared memory bindings

(test shared-memory-bindings-round-trip-a-painted-fill
  (let* ((side 16)
         (size (* side side 4))
         (fd (memfd-create "orrery-paint-test" +mfd-cloexec+))
         (pointer nil))
    (is (>= fd 0))
    (unwind-protect
         (progn
           (is (= 0 (%ftruncate fd size)))
           (setf pointer (mmap (cffi:null-pointer) size
                               (logior +prot-read+ +prot-write+)
                               +map-shared+ fd 0))
           (is (not (map-failed-p pointer)))
           (unless (map-failed-p pointer)
             (paint '((:fill 0 0 16 16 #xFF0000FF)) pointer side side :horizontal)
             (is (= #xFF0000FF
                    (argb-word-colour (cffi:mem-aref pointer :uint32 0))))))
      (when (and pointer (not (map-failed-p pointer)))
        (is (= 0 (munmap pointer size))))
      (when (>= fd 0)
        (is (= 0 (%close fd)))))))
