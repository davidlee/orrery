;;;; Desired chrome: chrome items, ring strips and tab bars, decided from a
;;;; plan. See design § Desired chrome.

(in-package #:orrery.model)

;;; Items

(defstruct (chrome-item (:copier nil))
  "One piece of chrome as a plain value. KEY identifies it across plans: a ring
strip is (:ring window edge), EDGE one of :top :bottom :left :right. ORIGIN is
where it sits relative to its window's client: (:window window dx dy), the
client being the window as sized by the client itself. WIDTH and HEIGHT are its
planned size. PICTURE is the list of its drawing steps, (:fill x y width
height colour) in item coordinates, painted in order; colours are integers
#xRRGGBBAA."
  (key nil :read-only t)
  (origin nil :read-only t)
  (width 0 :read-only t)
  (height 0 :read-only t)
  (picture '() :read-only t))

;;; Ring strips. Rings lie innermost first around the window rect; T is their
;;; total width. The top and bottom strips are T tall and span the window
;;; plus T either side (they own the corners); the left and right strips are T
;;; wide and as tall as the window.

(defparameter *ring-edges* '(:top :bottom :left :right)
  "The edges of a window that carry a ring strip, in the order they are
returned.")

(defun opaque-p (colour)
  "True when COLOUR, #xRRGGBBAA, has a non-zero alpha."
  (plusp (ldb (byte 8 0) colour)))

(defun ring-bands (style focused-p)
  "The rings of STYLE as (distance width colour), innermost first: DISTANCE is
the summed widths of the rings inside it, COLOUR its focused colour when
FOCUSED-P. Rings with no width or no colour are left out; they still count in
the distances."
  (loop with distance = 0
        for ring in (style-rings style)
        for width = (ring-width ring)
        for colour = (if focused-p (ring-focused ring) (ring-unfocused ring))
        when (and (plusp width) (opaque-p colour))
          collect (list distance width colour)
        do (incf distance width)))

(defun ring-band-fills (edge total size band)
  "The :fill steps of the BAND (distance width colour) in the strip at EDGE, in
strip coordinates. TOTAL is the width of all rings, SIZE a (width height) list
of the window rect. The top and bottom strips take the band's run and, when it
lies off the window's flank, a leg down each side."
  (destructuring-bind (width height) size
    (destructuring-bind (d w colour) band
      (let ((outer (- total d w))
            (span (+ width (* 2 d) (* 2 w))))
        (flet ((fills (run-y leg-y)
                 (cons (list :fill outer run-y span w colour)
                       (when (plusp d)
                         (list (list :fill outer leg-y w d colour)
                               (list :fill (+ total width d) leg-y w d
                                     colour))))))
          (ecase edge
            (:top (fills outer (- total d)))
            (:bottom (fills d 0))
            (:left (list (list :fill outer 0 w height colour)))
            (:right (list (list :fill d 0 w height colour)))))))))

(defun strip-rect (edge rect total)
  "The planned (x y width height) of the ring strip at EDGE of RECT, TOTAL the
width of all rings."
  (destructuring-bind (x y width height) (list (rect-x rect) (rect-y rect)
                                               (rect-width rect)
                                               (rect-height rect))
    (let ((flank (- x total)) (across (+ width (* 2 total))))
      (ecase edge
        (:top (list flank (- y total) across total))
        (:bottom (list flank (+ y height) across total))
        (:left (list flank y total height))
        (:right (list (+ x width) y total height))))))

(defun window-ring-strips (window rect style focused-p size-of)
  "The ring strips of WINDOW placed at RECT under STYLE, as chrome items. The
origins follow the size the client reports through SIZE-OF."
  (let ((total (reduce #'+ (style-rings style) :key #'ring-width))
        (bands (ring-bands style focused-p))
        (size (list (rect-width rect) (rect-height rect))))
    (when (and (plusp total) (has-area-p rect))
      (multiple-value-bind (ax ay)
          (multiple-value-call #'align rect (funcall size-of window))
        (loop for edge in *ring-edges*
              for (x y width height) = (strip-rect edge rect total)
              collect (make-chrome-item
                       :key (list :ring window edge)
                       :origin (list :window window (- x ax) (- y ay))
                       :width width :height height
                       :picture (loop for band in bands
                                      append (ring-band-fills
                                              edge total size band))))))))

(defun ring-strips (plan size-of focused)
  "The ring strips of every window of PLAN with area, hidden or not, as chrome
items: per window, in plan order, the :top, :bottom, :left and :right strips.
SIZE-OF maps a window to the (values width height) its client reports; FOCUSED
is the focused window or nil. The style is the plan's."
  (let ((style (plan-style plan)))
    (when style
      (loop for (window . placement) in (plan-windows plan)
            append (window-ring-strips window (placement-rect placement) style
                                       (eq window focused) size-of)))))
