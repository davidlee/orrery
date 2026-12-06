(in-package #:orrery/tests)

;;; The drag session against a real river (SL-012 design § Verification →
;;; Headless tests; RV-051 F-6): a real resize gesture whose last motion shares
;;; a frame with the release. The observer's manage sequences (t/headless.lisp)
;;; show which sequence river delivered each delta in.

(def-suite* drag-headless :in :integration)

(defparameter *divider-tolerance* 12
  "Pixels a divider may differ from where the pointer's motion puts it: gaps
and share rounding.")

(defun left-window ()
  "The window whose tile is leftmost in the current plan."
  (car (first (sort (copy-list (plan-windows (current-plan))) #'<
                    :key (lambda (entry) (rect-x (placement-rect (cdr entry))))))))

(defun tile-right-edge (window)
  "The x of WINDOW's tile's right edge in the current plan."
  (let ((rect (placement-rect (plan-placement (current-plan) window))))
    (+ (rect-x rect) (rect-width rect))))

(defun drag-slot ()
  "The primary seat's drag slot, read on the WM thread."
  (in-wm (seat-drag (current-seat))))

(defun delta-event (dx)
  "The observed event of a horizontal total motion DX."
  (list :op-delta dx 0))

(defun sequence-holds-p (sequence event)
  "True when SEQUENCE, a list of observed seat events, holds EVENT."
  (member event sequence :test #'equal))

(defun release-run (n)
  "The finished manage sequences from just after the N-1'th sequence that
delivered op_release through the N'th, or NIL until the N'th has finished."
  (let ((sequences (observed-sequences))
        (start 0)
        (found 0))
    (loop for index from 0
          for sequence in sequences
          when (sequence-holds-p sequence '(:op-release))
            do (when (= (incf found) n)
                 (return (subseq sequences start (1+ index))))
               (setf start (1+ index)))))

(defun resize-gesture (start waypoint end)
  "Press MouseRight at START, (X . Y), and wait until the seat holds the drag;
move to WAYPOINT and wait until river has reported that delta; then send the
motion to END, the release and the frame in one flush."
  (pointer-move-to (car start) (cdr start))
  (pointer-press "MouseRight")
  (is-eventually (let ((drag (drag-slot)))
                   (and (drag-p drag) (equal start (drag-start drag))))
                 "the seat never held a drag from ~S: ~S" start (drag-slot))
  (pointer-move-to (car waypoint) (cdr waypoint))
  (is-eventually (some (lambda (sequence)
                         (sequence-holds-p sequence (delta-event (- (car waypoint) (car start)))))
                       (observed-sequences))
                 "river never reported the delta to ~S" waypoint)
  (release-drag-at "MouseRight" end))

(defun await-divider-near (window expected)
  "Wait until WINDOW's tile's right edge is within *DIVIDER-TOLERANCE* of EXPECTED."
  (is-eventually (<= (abs (- expected (tile-right-edge window))) *divider-tolerance*)
                 "the divider is at ~D, not near ~D" (tile-right-edge window) expected))

(defun check-release-delta (n dx)
  "Check that the Nth drag's total motion DX first appears in the sequence that
delivered its op_release, and in none of the sequences before it since the drag
before."
  (is-eventually (release-run n) "river never delivered the ~:R op_release" n)
  (let ((run (release-run n)))
    (is (sequence-holds-p (car (last run)) (delta-event dx))
        "the release sequence lacks the delta ~D: ~S" dx (car (last run)))
    (is (notany (lambda (sequence) (sequence-holds-p sequence (delta-event dx)))
                (butlast run))
        "the delta ~D arrived before the release sequence: ~S" dx run)))

(test resize-gesture-follows-the-delta-of-the-release-sequence
  "A resize drag's final motion shares a frame with the release. The divider
follows that final delta, which first appears in the release sequence; the next
sequence finds the seat's slot clear; and a second drag from another start is
measured from its own start."
  (with-saved-values (*rules* *root-keymap*)
    (setf *rules* '(share-h)
          *root-keymap* (empty-keymap))
    (with-session (display)
      (spawn-windows 2)
      (await-plan-sizes)
      (with-observer
        (let ((*hold-milliseconds* 8000))
          (with-held-modifiers (display "Super")
            (bind-and-wait "Super+MouseRight" 'drag-resize)
            (with-virtual-pointer (display)
              (let* ((left (left-window))
                     (first-divider (tile-right-edge left))
                     (y (cdr (window-centre left)))
                     (x0 (- first-divider 10))
                     (x1 (+ x0 150))
                     (x2 (- x0 150)))
                (resize-gesture (cons x0 y) (cons x1 y) (cons x2 y))
                (check-release-delta 1 (- x2 x0))
                (is-eventually (null (drag-slot))
                               "the seat's drag slot is still ~S" (drag-slot))
                (await-divider-near left (+ first-divider (- x2 x0)))
                (is (> (abs (- (tile-right-edge left) (+ first-divider (- x1 x0))))
                       *divider-tolerance*)
                    "the divider stopped at the waypoint's, ~D" (tile-right-edge left))
                (let* ((second-divider (tile-right-edge left))
                       (x0* (+ second-divider 10))
                       (x3 (+ x0* 100)))
                  (resize-gesture (cons x0* y) (cons (+ x0* 50) y) (cons x3 y))
                  (check-release-delta 2 (- x3 x0*))
                  (await-divider-near left (+ second-divider (- x3 x0*))))))))))))
