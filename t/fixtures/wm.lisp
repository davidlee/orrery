;;;; Hand-built WMs, seats and outputs; no compositor.

(in-package #:orrery/tests)

(defun sized-output (width height &key (x 0) (y 0))
  "An output with no proxy that river has sized WIDTH by HEIGHT at (X Y)."
  (let ((output (make-output nil)))
    (setf (output-x output) x
          (output-y output) y
          (output-width output) width
          (output-height output) height)
    output))

;;; Focus order is part of a seat's history, so the fixtures below go through
;;; FOCUS-IN-ORDER or build occurrences.

(defparameter *bare-cell* :bare-cell
  "The cell a test passes to a seat that has no WM: a seat does not read it.")

(defun focus-in-order (seat cell windows)
  "Focus each of WINDOWS on SEAT in CELL in turn, the first of them first, so
that the last ends as the most recent; return SEAT."
  (dolist (window windows seat)
    (focus-window seat cell window)))

(defun window-occurrences (windows &optional (cell *bare-cell*))
  "One occurrence of each of WINDOWS in CELL, most recent first."
  (mapcar (lambda (window) (occurrence cell window)) windows))

(defun switch-over (windows &optional (cell *bare-cell*))
  "A pending switch over the occurrences of WINDOWS in CELL, most recent first:
what SWITCH-WINDOW starts."
  (start-switch (window-occurrences windows cell)))

(defun make-test-wm (&key tree plan (seats (list (make-seat :seat))) focus area
                       (manager :manager) (xkb-bindings :xkb-bindings) layer-shell)
  "A WM built by hand. TREE is its cell's tree, a tree or a tree literal (a new
cell's tree without one), and PLAN the cell's stored plan, a plan or a plan
literal (a new cell's empty plan without one); SEATS its seats, by default one; FOCUS the
windows the first seat focuses, in focus order, the most recent last; AREA
\(x y width height) an output river has sized. MANAGER and XKB-BINDINGS are the
global proxies, by default keyword stand-ins that the request recorders ignore;
LAYER-SHELL the river_layer_shell_v1 proxy, by default NIL: not bound. The WM and
its cell share one new counting minter. The cell stores TREE stamped, a copy
whenever TREE has a container without an id: read the tree back with CELL-TREE,
and evaluate a plan from that, never from TREE."
  (let* ((minter (counting-minter))
         (wm (make-instance
              'wm :minter minter :manager manager :xkb-bindings xkb-bindings
                  :layer-shell layer-shell
                  :cell (apply #'make-cell
                               :minter minter
                               (append (when tree
                                         (list :tree (if (container-p tree)
                                                         tree
                                                         (tree-of tree))))
                                       (when plan
                                         (list :plan (if (plan-p plan)
                                                         plan
                                                         (plan-from-literal plan)))))))))
    (setf (wm-seats wm) seats)
    (focus-in-order (first seats) (current-cell wm) focus)
    (when area
      (destructuring-bind (x y width height) area
        (push (sized-output width height :x x :y y) (wm-outputs wm))))
    wm))

(defun primary-focus (wm)
  "The window the primary seat of WM has in focus in its current cell, or NIL."
  (seat-focus (first (wm-seats wm)) (current-cell wm)))

(defun forget-windows (wm windows)
  "FORGET-OCCURRENCES of WM for WINDOWS, as its reap and detach paths do."
  (forget-occurrences wm (lambda (occurrence)
                           (member (occurrence-window occurrence) windows))))

(defun hint-data (hint)
  "HINT, an insertion hint or nil, as the list (TARGET SIDE), for comparing."
  (and hint (list (hint-target hint) (hint-side hint))))

(defun cell-form (wm)
  "The literal for the tree of WM's cell."
  (tree-form (cell-tree (current-cell wm))))

(defun run-command (wm command &rest arguments)
  "Call COMMAND with ARGUMENTS and *WM* bound to WM; return its values."
  (let ((*wm* wm))
    (apply command arguments)))

(defun make-focused-seat (proxy &rest history)
  "A seat whose focus history is HISTORY, most recent first, in *BARE-CELL*."
  (focus-in-order (make-seat proxy) *bare-cell* (reverse history)))

(defun run-command-as (wm seat command &rest arguments)
  "Like RUN-COMMAND, with *SEAT* bound to SEAT, as during that seat's key
press."
  (let ((*seat* seat))
    (apply #'run-command wm command arguments)))

(defun fresh-visible-p (wm window)
  "True when WINDOW is visible in the fresh plan of WM's cell."
  (placement-visible-p (plan-placement (fresh-plan wm) window)))

(defun warnings-from (thunk)
  "Call THUNK, muffling every warning; return the text of each, oldest first."
  (let ((texts '()))
    (handler-bind ((warning (lambda (condition)
                              (push (princ-to-string condition) texts)
                              (muffle-warning condition))))
      (funcall thunk))
    (nreverse texts)))
