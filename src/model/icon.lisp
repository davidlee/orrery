;;;; Drawn icons (IMP-218): an icon is data, shapes on a square grid, which
;;;; ICON-STEPS scales into a cell as :shape picture steps.

(in-package #:orrery.model)

;;; An icon is (:grid n shape...): shapes in grid units, 0 to n on each axis.
;;; A shape is filled: (:rect x y width height); (:frame x y width height line),
;;; the rect's outline LINE thick; or (:polygon x1 y1 x2 y2 x3 y3 ...).

(defun box-ring (x y width height)
  "The ring of the rect at X Y, WIDTH by HEIGHT: its corners, a flat x y list."
  (list x y (+ x width) y (+ x width) (+ y height) x (+ y height)))

(defun shape-rings (shape)
  "The rings of SHAPE, flat x y lists in grid units, filled even-odd: a ring
inside another cuts a hole in it."
  (destructuring-bind (kind &rest numbers) shape
    (ecase kind
      (:rect (list (apply #'box-ring numbers)))
      (:frame (destructuring-bind (x y width height line) numbers
                (list (box-ring x y width height)
                      (box-ring (+ x line) (+ y line)
                                (- width line line) (- height line line)))))
      (:polygon (list numbers)))))

(defun shape-p (shape grid)
  "True when SHAPE is a well-formed shape whose points lie on GRID."
  (and (consp shape) (alexandria:proper-list-p shape)
       (every #'realp (rest shape))
       (let ((count (length (rest shape))))
         (case (first shape)
           (:rect (= count 4))
           (:frame (= count 5))
           (:polygon (and (evenp count) (>= count 6)))))
       (every (lambda (ring) (every (lambda (number) (<= 0 number grid)) ring))
              (shape-rings shape))))

(defun icon-p (value)
  "True when VALUE is an icon: (:grid n shape...), N a positive integer."
  (and (alexandria:proper-list-p value) (eq :grid (first value))
       (typep (second value) '(integer 1))
       (every (lambda (shape) (shape-p shape (second value))) (cddr value))))

(defun icon-steps (icon box colour)
  "The :shape steps of ICON in COLOUR, one per shape, in the largest square
that fits BOX, centred in it. Each grid point is scaled and rounded to a whole
pixel, so edges along the axes are sharp."
  (destructuring-bind (grid &rest shapes) (rest icon)
    (destructuring-bind (x y width height) box
      (let* ((size (min width height))
             (left (+ x (floor (- width size) 2)))
             (top (+ y (floor (- height size) 2))))
        (flet ((scaled (ring)
                 (loop for (column row) on ring by #'cddr
                       append (list (+ left (round (* column size) grid))
                                    (+ top (round (* row size) grid))))))
          (loop for shape in shapes
                collect (list :shape (mapcar #'scaled (shape-rings shape))
                              colour)))))))

(defun icon-svg (icon)
  "ICON as the text of an SVG file, white on nothing, with a path for each shape: for a
program that draws it itself and gives it a colour, as noctalia does."
  (destructuring-bind (grid &rest shapes) (rest icon)
    (format nil "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 ~D ~:*~D\" ~
                 shape-rendering=\"crispEdges\">~%~
                 ~{<path fill=\"#fff\" fill-rule=\"evenodd\" d=\"~{M~{~A ~A~^L~}Z~}\"/>~%~}~
                 </svg>~%"
            grid (mapcar #'shape-rings shapes))))

(defparameter *layout-icons*
  '(share-h (:grid 16 (:frame 1 2 6 12 1) (:frame 9 2 6 12 1))
    share-v (:grid 16 (:frame 2 1 12 6 1) (:frame 2 9 12 6 1))
    master-stack (:grid 16 (:rect 1 2 8 12) (:frame 10 2 5 5 1)
                  (:frame 10 9 5 5 1))
    grid (:grid 16 (:frame 1 1 6 6 1) (:frame 9 1 6 6 1)
          (:frame 1 9 6 6 1) (:frame 9 9 6 6 1))
    overlay (:grid 16 (:frame 5 1 10 9 1) (:rect 1 6 10 9))
    tabbed (:grid 16 (:rect 1 1 6 3) (:frame 8 1 7 3 1) (:frame 1 5 14 10 1))
    accordion (:grid 16 (:rect 2 1 12 2) (:frame 2 4 12 8 1) (:rect 2 13 12 2))
    run-h (:grid 16 (:rect 0 3 3 10) (:frame 5 2 6 12 1) (:rect 13 3 3 10)))
  "The built-in drawn icons of the layout rules, a :layout-icons plist.")
