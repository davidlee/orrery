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

(defun make-test-wm (&key tree plan (seats (list (make-seat :seat))) focus area
                       (manager :manager) (xkb-bindings :xkb-bindings) layer-shell)
  "A WM built by hand. TREE is a tree literal for its cell (a new cell's tree
without one) and PLAN the cell's stored plan, a plan or a plan literal (a new
cell's empty plan without one); SEATS its seats, by default one; FOCUS the
windows the first seat focuses, in focus order, the most recent last; AREA
\(x y width height) an output river has sized. MANAGER and XKB-BINDINGS are the
global proxies, by default keyword stand-ins that the request recorders ignore;
LAYER-SHELL the river_layer_shell_v1 proxy, by default NIL: not bound."
  (let ((wm (make-instance
             'wm :manager manager :xkb-bindings xkb-bindings :layer-shell layer-shell
                 :cell (apply #'make-cell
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

;;; Request recording

(defparameter *render-requests*
  '((:propose-dimensions . rwm:river-window-v1-propose-dimensions)
    (:show . rwm:river-window-v1-show)
    (:hide . rwm:river-window-v1-hide)
    (:set-position . rwm:river-node-v1-set-position)
    (:place-top . rwm:river-node-v1-place-top))
  "The five river requests that arrange and render send, by the keyword
REQUESTS-SENT records them under.")

(defparameter *xkb-requests*
  '((:get-seat . xkb-bindings:river-xkb-bindings-v1-get-seat)
    (:watch-modifiers . xkb-bindings:river-xkb-bindings-seat-v1-modifiers-watch)
    (:ensure-eaten . xkb-bindings:river-xkb-bindings-seat-v1-ensure-next-key-eaten)
    (:cancel-eaten . xkb-bindings:river-xkb-bindings-seat-v1-cancel-ensure-next-key-eaten)
    (:destroy-xkb-seat . xkb-bindings:river-xkb-bindings-seat-v1-destroy))
  "The river requests the bindings-seat step sends, by the keyword
REQUESTS-SENT records them under.")

(defparameter *adoption-requests*
  (append *render-requests*
          '((:set-tiled . rwm:river-window-v1-set-tiled)
            (:use-ssd . rwm:river-window-v1-use-ssd)))
  "*RENDER-REQUESTS* and the two a window gets when it is adopted.")

(defparameter *manage-requests*
  (append *xkb-requests* *adoption-requests*
          '((:get-binding . xkb-bindings:river-xkb-bindings-v1-get-xkb-binding)
            (:enable-binding . xkb-bindings:river-xkb-binding-v1-enable)
            (:destroy-binding . xkb-bindings:river-xkb-binding-v1-destroy)
            (:destroy-seat . rwm:river-seat-v1-destroy)
            (:destroy-node . rwm:river-node-v1-destroy)
            (:destroy-window . rwm:river-window-v1-destroy)
            (:focus . rwm:river-seat-v1-focus-window)
            (:manage-dirty . rwm:river-window-manager-v1-manage-dirty)
            (:stop . rwm:river-window-manager-v1-stop)))
  "Every river request one manage sequence of a WM without chrome can send, by
the keyword REQUESTS-SENT records them under.")

(defun signal-due-p (keyword count signals)
  "True when the COUNTth call (1-based) of KEYWORD is to signal: SIGNALS has
KEYWORD, or (KEYWORD COUNT)."
  (some (lambda (signal)
          (if (consp signal)
              (and (eq keyword (first signal)) (eql count (second signal)))
              (eq keyword signal)))
        signals))

(defun requests-sent (functions thunk &key results signals)
  "Call THUNK with each function of FUNCTIONS recording instead of doing its
work; return the requests, oldest first, each (KEYWORD . ARGUMENTS).
FUNCTIONS is a list of (KEYWORD . SYMBOL). A call returns what RESULTS, an
alist of KEYWORD and a function of the call's arguments, gives for its
keyword, else NIL. A call that SIGNALS names is recorded, then signals an
error: SIGNALS holds KEYWORD (every call) or (KEYWORD N) (the Nth call only).
A warning THUNK signals is recorded as (:warning text) in sequence and
muffled; an error it lets escape is recorded last as (:error text)."
  (let ((sent '())
        (counts (make-hash-table)))
    (flet ((recorder (keyword)
             (lambda (&rest arguments)
               (push (cons keyword arguments) sent)
               (when (signal-due-p keyword (incf (gethash keyword counts 0)) signals)
                 (error "orrery test: ~S was made to fail." keyword))
               (let ((result (cdr (assoc keyword results))))
                 (and result (apply result arguments))))))
      (call-with-definitions
       (loop for (keyword . symbol) in functions
             collect (cons symbol (recorder keyword)))
       (lambda ()
         (handler-case
             (handler-bind ((warning (lambda (warning)
                                       (push (list :warning (princ-to-string warning)) sent)
                                       (muffle-warning warning))))
               (funcall thunk))
           (error (condition) (push (list :error (princ-to-string condition)) sent))))))
    (nreverse sent)))

(defun kinds (requests)
  "The keyword of each of REQUESTS, in order."
  (mapcar #'first requests))

;;; Keymap helpers, shared by the keymap and session tests.

(defun lookup (keymap string)
  "The target KEYMAP gives the key spelled STRING, or NIL."
  (keymap-lookup keymap (parse-key string)))

(defun keymap-options (keymap)
  "KEYMAP's mode options as a list (EXIT HELD CANCEL-P EATS-P)."
  (list (keymap-exit keymap) (keymap-held keymap)
        (keymap-cancel-p keymap) (keymap-eats-p keymap)))

(defun test-keymap (&rest key-target-pairs)
  "A keymap binding each KEY-STRING to its TARGET in KEY-TARGET-PAIRS."
  (let ((keymap (empty-keymap)))
    (loop for (key-string target) on key-target-pairs by #'cddr
          do (setf keymap (keymap-bind keymap (parse-key key-string) target)))
    keymap))

(defun test-cancel-keys ()
  "The cancel keys tests use, never *CANCEL-KEYS*'s default: F12 and Ctrl+F12."
  (list (parse-key "F12") (parse-key "Ctrl+F12")))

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
