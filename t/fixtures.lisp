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

;;; Focus order is part of a seat's history, so both fixtures below go through
;;; FOCUS-IN-ORDER.

(defun focus-in-order (seat windows)
  "Focus each of WINDOWS on SEAT in turn, the first of them first, so that the
last ends as the most recent; return SEAT."
  (dolist (window windows seat)
    (focus-window seat window)))

(defun make-test-wm (&key tree plan (seats (list (make-seat :seat))) focus area)
  "A WM built by hand. TREE is a tree literal for its cell (a new cell's tree
without one) and PLAN the cell's stored plan, a plan or a plan literal (a new
cell's empty plan without one); SEATS its seats, by default one; FOCUS the
windows the first seat focuses, in focus order, the most recent last; AREA
\(x y width height) an output river has sized."
  (let ((wm (make-instance
             'wm :cell (apply #'make-cell
                              (append (when tree (list :tree (tree-of tree)))
                                      (when plan
                                        (list :plan (if (plan-p plan)
                                                        plan
                                                        (plan-from-literal plan)))))))))
    (setf (wm-seats wm) seats)
    (focus-in-order (first seats) focus)
    (when area
      (destructuring-bind (x y width height) area
        (push (sized-output width height :x x :y y) (wm-outputs wm))))
    wm))

(defun cell-form (wm)
  "The literal for the tree of WM's cell."
  (tree-form (cell-tree (current-cell wm))))

(defun run-command (wm command &rest arguments)
  "Call COMMAND with ARGUMENTS and *WM* bound to WM; return its values."
  (let ((*wm* wm))
    (apply command arguments)))

(defun make-focused-seat (proxy &rest history)
  "A seat whose focus history is HISTORY, most recent first."
  (focus-in-order (make-seat proxy) (reverse history)))

(defun run-command-as (wm seat command &rest arguments)
  "Like RUN-COMMAND, with *SEAT* bound to SEAT, as during that seat's key
press."
  (let ((*seat* seat))
    (apply #'run-command wm command arguments)))

(defun test-style (&rest keys &key rings &allow-other-keys)
  "A style built with MAKE-STYLE from KEYS; with none, the zero style. Each
element of RINGS is a ring, or a short form (width focused unfocused
[reserved-p]) for MAKE-RING, where reserved-p defaults to true."
  (apply #'make-style
         :rings (mapcar (lambda (ring)
                          (if (listp ring)
                              (destructuring-bind (width focused unfocused
                                                   &optional (reserved-p t))
                                  ring
                                (make-ring :width width :focused focused
                                           :unfocused unfocused
                                           :reserved-p reserved-p))
                              ring))
                        rings)
         keys))
