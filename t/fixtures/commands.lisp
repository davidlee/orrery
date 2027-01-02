;;;; Commands in tests: a WM to run one on, what it then has in focus, and what one that
;;;; is refused must leave alone.

(in-package #:orrery/tests)

(defparameter *plan-area* '(0 0 800 600)
  "The area (x y width height) of the output a command that reads the plan
needs.")

(defparameter *sibling-form* '(share-h () a (share-v () b c) d)
  "A root of three children: the window a, the container T [b c], the window d.")

(defun command-wm (form focus &key area)
  "A WM whose cell holds the tree FORM. FOCUS is a window the one seat has in
focus, a list of them in focus order with the most recent last, NIL for a seat
with no focus, or :NO-SEAT for a WM without seats. AREA, when given, is the (x
y width height) of an output river has sized."
  (if (eq focus :no-seat)
      (make-test-wm :tree form :seats '() :area area)
      (make-test-wm :tree form
                    :focus (if (listp focus) focus (list focus))
                    :area area)))

(defun focus-seats-in-cell (wm)
  "Move each seat's focus history of WM from *BARE-CELL*, where
MAKE-FOCUSED-SEAT built it, into WM's own cell; return WM."
  (dolist (seat (wm-seats wm))
    (focus-in-order seat (presented-cell wm)
                    (reverse (seat-focus-history seat *bare-cell*))))
  wm)

(defun history-wm (form &rest history)
  "A WM whose cell holds FORM and whose one seat has focus HISTORY, most recent
first."
  (focus-seats-in-cell
   (make-test-wm :tree form :seats (list (apply #'make-focused-seat :seat-proxy history)))))

(defun outlined-wm (form focus levels)
  "A WM holding FORM whose one seat has FOCUS in focus and has selected the
container LEVELS above it."
  (select-up (history-wm form focus) levels))

(defun focused-after (wm command &rest arguments)
  "The window WM's seat has in focus after COMMAND, called with ARGUMENTS."
  (apply #'run-command wm command arguments)
  (primary-focus wm))

(defun focus-after (command form &rest focused)
  "The focus of a seat after COMMAND runs on a WM whose cell holds the tree
FORM, once the seat has focused each of FOCUSED in order."
  (focused-after (make-test-wm :tree form :focus focused) command))

(defun closes-asked (wm)
  "The proxy of each window one CLOSE-WINDOW of WM asks river to close, in order."
  (loop for call in (requests-sent (list (cons :close 'rwm:river-window-v1-close))
                                   (lambda () (run-command wm #'close-window)))
        when (eq :close (first call))
          collect (first (rest call))))

(defun stored-state (wm)
  "All that a move, or the settling of a pad operation, may write in WM: what each cell
stores, and each seat's history, pointer and switch. Compare with EQUAL."
  (list (mapcar (lambda (context)
                  (let ((cell (cell-of wm context)))
                    (list (cell-tree cell) (cell-floating cell))))
                (all-contexts wm))
        (mapcar (lambda (seat)
                  (list (seat-stored-history seat) (seat-stored-cell seat) (seat-switch seat)))
                (wm-seats wm))))

(defun is-refused-whole (wm message thunk label)
  "Check that THUNK, which acts on WM, answers NIL and says MESSAGE alone, and changes no cell,
history, seat, selection or hidden tier."
  (flet ((state ()
           (list (stored-state wm) (context-state wm) (seat-selection (wm-seat wm))
                 (tier-shown-p :pinned wm) (tier-shown-p :floats wm))))
    (let ((before (state)))
      (multiple-value-bind (warnings answer) (warnings-from thunk)
        (is (equal (list message) warnings) "~A: said ~S" label warnings)
        (is (null answer) "~A: answered ~S" label answer))
      (is-true (equal before (state)) "~A: changed something" label))))

(defun window-refusal (wm name which)
  "The text of the refusal that names the window NAME of WM: WHICH :SEND or :FLOAT."
  (format nil (ecase which
                (:send "orrery: window ~A cannot be sent now; nothing moved.")
                (:float "orrery: window ~A could not be floated; nothing moved."))
          (window-id (called wm name))))
