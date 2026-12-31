;;;; The command oracle (SL-051 PHASE-05): a command that fails part-way leaves the
;;;; WM as it was. A trial enters a command through the boundary a row names, with
;;;; a fault (faults.lisp) at one position among the command's writes, and is
;;;; judged by independent behaviour readers and by what a state subscriber was
;;;; published: never the last published snapshot alone, never an image.

(in-package #:orrery/tests)

;;; The readers

(defun rect-form (rect)
  "RECT as a list (X Y WIDTH HEIGHT), which EQUAL compares."
  (list (rect-x rect) (rect-y rect) (rect-width rect) (rect-height rect)))

(defun cell-readings (wm cell)
  "What CELL answers to the readers that depend on its writes: the tree it stores
and the windows it floats, the hint its next insertion would use, and the box a
fresh plan under the current style gives each window it holds."
  (let ((hint (cell-hint cell))
        (plan (fresh-plan wm cell)))
    (list (cell-proxy-form cell)
          (mapcar #'window-proxy (floating-windows (cell-floating cell)))
          (and hint (list (window-proxy (hint-target hint)) (hint-side hint)))
          (loop for window in (cell-windows cell)
                for placement = (plan-placement plan window)
                collect (list (window-proxy window)
                              (and placement (rect-form (placement-rect placement))))))))

(defun seat-readings (wm seat)
  "What SEAT of WM resolves to: the window its keyboard is on, the context it is
in, and the windows it remembers in each context's cell, most recent first."
  (let ((window (keyboard-focus seat wm)))
    (list (and window (window-proxy window))
          (position (active-cell seat wm) (all-contexts wm)
                    :key (lambda (context) (cell-of wm context)))
          (loop for context in (all-contexts wm)
                collect (mapcar #'window-proxy
                                (seat-focus-history seat (cell-of wm context) wm))))))

(defun oracle-readings (wm)
  "What independent readers say of WM, comparable with EQUAL: the sequence of
contexts by name and the current one; each context's CELL-READINGS; each seat's
SEAT-READINGS, both seats of a two-seat WM."
  (list (mapcar #'orrery.wm::context-name (all-contexts wm))
        (position (current-context wm) (all-contexts wm))
        (loop for context in (all-contexts wm)
              collect (cell-readings wm (cell-of wm context)))
        (loop for seat in (wm-seats wm)
              collect (seat-readings wm seat))))

;;; A trial

(defstruct (trial (:constructor make-trial (fault before after reports published)))
  "One entry of a command: the FAULT it ran under (NIL for the control), what the
readers said BEFORE and AFTER, the REPORTS (WHAT CONDITION-TYPE) the containment
points made, and how many times a state subscriber was PUBLISHED to."
  fault before after reports published)

(defun reports-made-by (thunk &key global)
  "The (WHAT CONDITION-TYPE) of each report the containment points make to the
sink while THUNK runs, oldest first, as CONTAINED-IN gives a sequence's. With
GLOBAL the sink is the global one, which the WM thread reads."
  (loop for (nil what type) in (nth-value 1 (if global
                                                (call-recording-global-reports thunk)
                                                (contained-reports thunk)))
        collect (list what type)))

(defun fault-positions (steps)
  "Each position a fault can take around STEPS, in order: a symbol, or a list of
a symbol and the call that matters, as (SYMBOL :AT AT :CALL N), before then after."
  (loop for step in steps
        for (symbol call) = (alexandria:ensure-list step)
        append (loop for at in '(:before :after)
                     collect (list symbol :at at :call (or call 1)))))

(defun on-this-thread (wm thunk)
  "Call THUNK, a trial's, with nothing around it: the WM is entered on this thread."
  (declare (ignore wm))
  (funcall thunk))

(defun run-trial (make enter &key position (read #'oracle-readings) (around #'on-this-thread)
                              (settle #'manage-sent))
  "A fresh WM of MAKE, a function of no arguments, that has published its state
once, entered by ENTER, a function of the WM that answers the reports it made,
with a fault at POSITION, as FAULT-POSITIONS gives it, when given. READ answers
the readings; AROUND is called with the WM and a thunk that is the trial, and
SETTLE is what lets the WM publish what the entry left (a sequence of it)."
  (let ((wm (funcall make)))
    (multiple-value-bind (recorder calls) (publish-recorder)
      (add-state-subscriber wm recorder)
      (funcall around wm
               (lambda ()
                 (funcall settle wm)
                 (let ((published (call-count calls))
                       (before (funcall read wm))
                       (fault (when position
                                (apply #'make-fault (first position)
                                       :witness (lambda () (funcall read wm))
                                       (rest position))))
                       (reports '()))
                   (flet ((enter () (setf reports (funcall enter wm))))
                     (if fault
                         (call-with-fault fault #'enter)
                         (enter)))
                   (funcall settle wm)
                   (make-trial fault before (funcall read wm) reports
                               (- (call-count calls) published))))))))

;;; A WM on its own thread

(defun on-wm-thread (read &rest running-keys)
  "The keys of RUN-TRIAL that enter a WM running on its own thread, as
WITH-RUNNING-WM with RUNNING-KEYS runs it: READ, a function of the WM, is run on
that thread, and a settle is two calls into it, the second served by a sequence
that began after the first's publish."
  (list :read (lambda (wm) (call-in-wm (lambda () (funcall read wm))))
        :around (lambda (wm thunk) (apply #'call-with-running-wm wm thunk running-keys))
        :settle (lambda (wm)
                  (declare (ignore wm))
                  (call-in-wm (constantly nil))
                  (call-in-wm (constantly nil)))))

;;; What a trial must show

(defun is-rolled-back (trial &key unwritten)
  "Check that TRIAL, with a fault, left the WM as the readers found it and no
subscriber published to, and reported the fault once. Its fault proves
something, unless UNWRITTEN: it fell before any write, so only that is said."
  (let ((fault (trial-fault trial)))
    (if unwritten
        (is (equal '("no edit was visible at the fault point") (fault-problems fault))
            "a fault before any write: ~S" (fault-problems fault))
        (is-fault-sound fault))
    (is (equal (trial-before trial) (trial-after trial))
        "~S ~S left the readers changed~%before ~S~%after  ~S"
        (fault-at fault) (fault-step fault) (trial-before trial) (trial-after trial))
    (is (zerop (trial-published trial))
        "~S ~S: a subscriber was published ~D time~:P"
        (fault-at fault) (fault-step fault) (trial-published trial))
    (is (equal '(injected-fault) (mapcar #'second (trial-reports trial)))
        "~S ~S: reported ~S" (fault-at fault) (fault-step fault) (trial-reports trial))))

(defun is-effective (trial)
  "Check that TRIAL, with no fault, changed what the readers say, published, and
reported nothing: the control that makes a rolled-back trial mean something."
  (is (not (equal (trial-before trial) (trial-after trial)))
      "the entry changed nothing the readers read")
  (is (plusp (trial-published trial)) "no subscriber was published to")
  (is (null (trial-reports trial)) "reported ~S" (trial-reports trial)))

(defun check-command-oracle (make enter steps &rest run-keys &key unwritten
                             &allow-other-keys)
  "Run the control, then one trial with a fault before and one after each of
STEPS (see FAULT-POSITIONS), each on a fresh WM of MAKE entered by ENTER, with
the other RUN-KEYS of RUN-TRIAL. UNWRITTEN is a list of the positions, (SYMBOL
AT), at which nothing is written yet."
  (let ((keys (alexandria:remove-from-plist run-keys :unwritten)))
    (flet ((trial (&optional position)
             (apply #'run-trial make enter :position position keys)))
      (is-effective (trial))
      (dolist (position (fault-positions steps))
        (is-rolled-back (trial position)
                        :unwritten (member (list (first position) (third position))
                                           unwritten :test #'equal))))))
