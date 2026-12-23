;;;; What a press and a release on a bar mean: a click, the second of a double-click,
;;;; or nothing. Pure, and it reads no clock: each time is an argument. See design
;;;; section "Clicks, double-clicks and drags on bars".

(in-package #:orrery.model)

(declaim (type (integer 0) *drag-threshold*))
(defparameter *drag-threshold* 8
  "Pixels: the furthest a press on a bar moves and is still a click.")

(defstruct (press (:copier nil))
  "One press on a bar. SUBJECT is the window or container whose bar it is, CELL the
cell it was pressed in, compared with EQ only, and TIME its instant in milliseconds.
SHADED-P says whether SUBJECT was minimised at the press, which its release obeys;
TITLE-P whether the bar is SUBJECT's own title or tab, the bars on which a
double-click means anything (DEC-433), and not a folded strip."
  (subject nil :read-only t)
  (cell nil :read-only t)
  (time 0 :read-only t)
  (shaded-p nil :read-only t)
  (title-p nil :read-only t))

(defstruct (clicks (:copier nil))
  "What a seat remembers of presses on bars: the last PRESS that counted, or NIL;
SECOND-P, whether it made a double-click with the one before; and IGNORED-UNTIL, the
last instant at which presses are ignored, or NIL."
  (press nil :read-only t)
  (second-p nil :read-only t)
  (ignored-until nil :read-only t))

(defun second-press-p (last press interval)
  "Whether PRESS makes a double-click with LAST, the press before it or NIL: both on
the title of one open subject in one cell, PRESS within INTERVAL milliseconds of LAST."
  (flet ((open-title-p (press)
           (and (press-title-p press) (not (press-shaded-p press)))))
    (and last
         (open-title-p last)
         (open-title-p press)
         (eq (press-subject last) (press-subject press))
         (eq (press-cell last) (press-cell press))
         (<= (- (press-time press) (press-time last)) interval))))

(defun clicks-pressed (clicks press interval)
  "CLICKS after PRESS, and what the press does at once: :FOCUS its open subject; NIL,
nothing yet, for a shaded one; or :IGNORED, nothing at all, with CLICKS unchanged,
since something was restored within the last INTERVAL, in milliseconds, which is also
the longest a double-click takes (DEC-344). A click ends with
CLICKS-RELEASED: at the release of a float's bar, at the press of any other."
  (let ((until (clicks-ignored-until clicks)))
    (if (and until (<= (press-time press) until))
        (values clicks :ignored)
        (values (make-clicks :press press
                             :second-p (second-press-p (clicks-press clicks) press interval))
                (if (press-shaded-p press) nil :focus)))))

(defun clicks-released (clicks time interval)
  "CLICKS after the last press ended at TIME as a click, and what it does: :RESTORE a
subject that was shaded at the press; :MINIMISE one pressed the second time of a
double-click; else NIL, nothing more than the press did. Both forget the press, so
that the next starts again, and a restore has presses ignored for INTERVAL
milliseconds from TIME: the bar has moved from under the pointer, and another may lie there."
  (let ((press (clicks-press clicks)))
    (cond ((null press) (values clicks nil))
          ((press-shaded-p press)
           (values (make-clicks :ignored-until (+ time interval))
                   :restore))
          ((clicks-second-p clicks) (values (make-clicks) :minimise))
          (t (values clicks nil)))))

(defun clicks-dragged (clicks)
  "CLICKS once a drag has begun: the last press is forgotten, so it is no click, nor
the first of two."
  (make-clicks :ignored-until (clicks-ignored-until clicks)))

(defun passes-threshold-p (dx dy)
  "Whether the total motion DX DY, in pixels, makes a press on a float's bar a drag."
  (> (+ (* dx dx) (* dy dy)) (expt *drag-threshold* 2)))
