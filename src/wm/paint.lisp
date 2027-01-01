;;;; The painter: the one interpreter of chrome pictures. It draws a picture
;;;; (a list of steps, see chrome-item) into ARGB32 memory with cairo. It knows
;;;; nothing of the compositor.

(in-package #:orrery.wm)

(defun check-status (status what)
  "Signal an error naming WHAT and cairo's message unless STATUS is success."
  (unless (= status +cairo-status-success+)
    (error "cairo ~A: ~A" what (cairo-status-to-string status))))

(defun clear-pixels (pointer stride height)
  "Zero STRIDE x HEIGHT bytes at POINTER: transparent ARGB32."
  (dotimes (index (floor (* stride height) 4))
    (setf (cffi:mem-aref pointer :uint32 index) 0)))

(defun set-source-colour (context colour)
  "Make COLOUR, an integer #xRRGGBBAA, the source of CONTEXT."
  (flet ((channel (position)
           (/ (ldb (byte 8 position) colour) 255)))
    (cairo-set-source-rgba context (channel 24) (channel 16) (channel 8)
                           (channel 0))))

(defun paint-fill (context x y width height colour)
  "Fill the rectangle with COLOUR."
  (set-source-colour context colour)
  (cairo-rectangle context x y width height)
  (cairo-fill context))

(defun paint-shape (context rings colour)
  "Fill RINGS, flat x y lists, as one path in COLOUR, even-odd: a ring inside
another cuts a hole in it."
  (cairo-save context)
  (dolist (ring rings)
    (cairo-move-to context (first ring) (second ring))
    (loop for (x y) on (cddr ring) by #'cddr
          do (cairo-line-to context x y))
    (cairo-close-path context))
  (cairo-set-fill-rule context +cairo-fill-rule-even-odd+)
  (set-source-colour context colour)
  (cairo-fill context)
  (cairo-restore context))

(defun text-baseline (y height ascent descent)
  "The baseline that centres ASCENT and DESCENT vertically in HEIGHT from Y."
  (+ y (/ (- height (+ ascent descent)) 2) ascent))

(defun ink-centred-x (context text x width)
  "The x from which TEXT, in CONTEXT's current font, draws its ink centred
across WIDTH from X."
  (multiple-value-bind (left ink-width) (cairo-ink-left-width context text)
    (- (+ x (/ (- width ink-width) 2)) left)))

(defun select-font (context family size)
  "Have CONTEXT draw and measure text in FAMILY at SIZE pixels."
  (cairo-select-font-face context family +cairo-font-slant-normal+
                          +cairo-font-weight-normal+)
  (cairo-set-font-size context size))

(defun paint-text (context text x y width height colour family size
                   &optional centred-p)
  "Draw TEXT on one line from the left of the rectangle, or with its ink
centred across it when CENTRED-P, centred vertically and clipped to it."
  (cairo-save context)
  (cairo-rectangle context x y width height)
  (cairo-clip context)
  (select-font context family size)
  (multiple-value-bind (ascent descent) (cairo-font-ascent-descent context)
    (cairo-move-to context
                   (if centred-p (ink-centred-x context text x width) x)
                   (text-baseline y height ascent descent)))
  (set-source-colour context colour)
  (cairo-show-text context text)
  (cairo-restore context))

(defun paint-step (context step)
  "Paint one picture STEP: :fill, :text, :glyph, text centred, or :shape;
signal for any other."
  (case (first step)
    (:fill (apply #'paint-fill context (rest step)))
    (:shape (apply #'paint-shape context (rest step)))
    (:text (apply #'paint-text context (rest step)))
    (:glyph (apply #'paint-text context (append (rest step) '(t))))
    (t (error "unknown picture step ~S" step))))

(defun argb32-stride (width)
  "The row size in bytes of WIDTH ARGB32 pixels: the one stride rule shared by
the painter and the buffers that hold its pixels."
  (cairo-format-stride-for-width +cairo-format-argb32+ width))

(defun turn-upright (context height)
  "Turn what is drawn on CONTEXT next from lying to standing: a picture HEIGHT
wide, from its lower left corner upwards."
  (cairo-translate context 0 height)
  (cairo-rotate context (/ pi -2)))

(defun call-with-context (pointer width height function)
  "Call FUNCTION with a cairo context that draws onto POINTER, which holds
(argb32-stride WIDTH) x HEIGHT bytes, and answer what it answers. Signals when
cairo refuses the surface, FUNCTION then not called, or fails a step. Cairo
objects are destroyed on every exit."
  ;; cairo and the font libraries under it compute with C's float traps off;
  ;; with SBCL's on, fontconfig can trap while it matches a font.
  (sb-int:with-float-traps-masked (:overflow :invalid :divide-by-zero)
    (let ((surface (cairo-image-surface-create-for-data
                    pointer +cairo-format-argb32+ width height (argb32-stride width)))
          (context nil))
      (unwind-protect
           (progn
             (check-status (cairo-surface-status surface) "surface")
             (setf context (cairo-create surface))
             (check-status (cairo-status context) "context")
             (multiple-value-prog1 (funcall function context)
               (check-status (cairo-status context) "context after painting")
               (cairo-surface-flush surface)))
        (when context
          (cairo-destroy context))
        (cairo-surface-destroy surface)))))

(defun paint (picture pointer width height orientation
              &optional (left 0) (top 0) (whole-height height))
  "Paint PICTURE onto POINTER, which holds (argb32-stride WIDTH) x HEIGHT bytes: the
part of it from (LEFT TOP), WHOLE-HEIGHT being the height of all of it.
With ORIENTATION :vertical the picture is one composed lying down, WHOLE-HEIGHT wide and
as high as it stands wide, and is turned a quarter anticlockwise: it reads from bottom
to top.
Clears exactly those bytes to transparent, then paints the steps in order.
Signals for an unknown step or when cairo refuses the surface or fails a step;
a refused size writes nothing."
  (call-with-context
   pointer width height
   (lambda (context)
     (clear-pixels pointer (argb32-stride width) height)
     (cairo-translate context (- left) (- top))
     (when (eq :vertical orientation)
       (turn-upright context whole-height))
     (dolist (step picture)
       (paint-step context step)))))

(defun text-width (text family size)
  "How many whole pixels TEXT, drawn on one line in FAMILY at SIZE, reaches to
the right of the point it is drawn at."
  (cffi:with-foreign-object (pixel :uint32)
    (call-with-context
     pixel 1 1
     (lambda (context)
       (select-font context family size)
       (multiple-value-bind (left width) (cairo-ink-left-width context text)
         (ceiling (+ left width)))))))
