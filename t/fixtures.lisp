;;;; Shared WM fixtures: hand-built WMs, no compositor. Loaded first among the
;;;; unit tests, so it uses no test macro; trees are built with TREE-OF when a
;;;; fixture runs.

(in-package #:orrery/tests)

(defun sized-output (width height &key (x 0) (y 0))
  "An output with no proxy that river has sized WIDTH by HEIGHT at (X Y)."
  (let ((output (make-output nil)))
    (setf (output-x output) x
          (output-y output) y
          (output-width output) width
          (output-height output) height)
    output))

(defun make-test-wm (&key tree plan (seats (list (make-seat :seat))) focus area)
  "A WM built by hand. TREE is a tree literal for its cell (a new cell's tree
without one) and PLAN the cell's stored plan; SEATS its seats, by default one;
FOCUS the windows the first seat focuses, in order; AREA (x y width height) an
output river has sized."
  (let ((wm (make-instance 'wm :cell (if tree
                                         (make-cell :tree (tree-of tree) :plan plan)
                                         (make-cell :plan plan)))))
    (setf (wm-seats wm) seats)
    (dolist (window focus)
      (focus-window (first seats) window))
    (when area
      (destructuring-bind (x y width height) area
        (push (sized-output width height :x x :y y) (wm-outputs wm))))
    wm))

(defun run-command (wm command &rest arguments)
  "Call COMMAND with ARGUMENTS and *WM* bound to WM; return its values."
  (let ((*wm* wm))
    (apply command arguments)))
