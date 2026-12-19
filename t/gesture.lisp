;;;; Presses and releases on bars, with their times, as a pure value. See design
;;;; section "Clicks, double-clicks and drags on bars".

(in-package #:orrery/tests)

(def-suite* gesture :in :unit)

;;; A bar is (KIND SUBJECT CELL), KIND being :float-title, :tile-title, or :bar for any
;;; tab, strip or container's bar. An event is (:press TIME SHADED-P [:subject S] [:cell C]
;;; [:kind K]), (:motion DX DY), the total since the press, or (:release TIME).

(defconstant +interval+ 220
  "The interval, in milliseconds, the times of these tables are written for.")

(defun gesture-acts (bar script)
  "What SCRIPT's events do on BAR, in order: a click ends at the press, but on a float's
title at the release, unless a motion made it a drag, which is :move."
  (let ((clicks (make-clicks))
        (held-p nil)
        (acts '()))
    (flet ((act (next outcome)
             (setf clicks next)
             (when outcome (push outcome acts))))
      (loop for (event . arguments) in script
            do (ecase event
                 (:press
                  (destructuring-bind (time shaded-p &key (kind (first bar))
                                                       (subject (second bar))
                                                       (cell (third bar)))
                      arguments
                    (multiple-value-bind (next outcome)
                        (clicks-pressed
                         clicks (make-press :subject subject :cell cell :time time
                                            :shaded-p shaded-p :title-p (not (eq :bar kind)))
                         +interval+)
                      (setf held-p (and (eq :float-title kind) (not (eq :ignored outcome))))
                      (unless (eq :ignored outcome)
                        (act next outcome)
                        (unless held-p
                          (multiple-value-call #'act (clicks-released clicks time +interval+)))))))
                 (:motion
                  (when (and held-p (apply #'passes-threshold-p arguments))
                    (setf held-p nil)
                    (act (clicks-dragged clicks) :move)))
                 (:release
                  (when held-p
                    (multiple-value-call #'act
                      (clicks-released clicks (first arguments) +interval+)))))))
    (reverse acts)))

(defun check-gestures (cases)
  "Check each of CASES, (LABEL KIND SUBJECT CELL SCRIPT ACTS)."
  (loop for (label kind subject cell script expected) in cases
        for acts = (gesture-acts (list kind subject cell) script)
        do (is (equal expected acts) "~S: ~S" label acts)))

(defparameter *gesture-cases*
  `((:open-float-title-click :float-title w c
     ((:press 0 nil) (:release 30)) (:focus))
    (:open-float-title-double :float-title w c
     ((:press 0 nil) (:release 30)
      (:press 100 nil) (:release 130))
     (:focus :focus :minimise))
    (:open-float-title-drag :float-title w c
     ((:press 0 nil) (:motion 9 0) (:release 30)) (:focus :move))
    (:shaded-float-bar-click :float-title w c
     ((:press 0 t) (:release 30)) (:restore))
    (:shaded-float-bar-double :float-title w c
     ((:press 0 t) (:release 30)
      (:press 100 nil) (:release 130))
     (:restore))
    (:shaded-float-bar-drag :float-title w c
     ((:press 0 t) (:motion 9 0) (:release 30)) (:move))
    (:tile-title-click :tile-title w c
     ((:press 0 nil) (:release 30)) (:focus))
    (:tile-title-double :tile-title w c
     ((:press 0 nil) (:release 0)
      (:press 100 nil) (:release 100))
     (:focus :focus :minimise))
    (:tile-title-drag :tile-title w c
     ((:press 0 nil) (:motion 9 0) (:release 30)) (:focus))
    (:minimised-tile-bar-click :bar w c
     ((:press 0 t) (:release 30)) (:restore))
    (:minimised-tile-bar-double :bar w c
     ((:press 0 t) (:release 0)
      (:press 100 nil) (:release 100))
     (:restore))
    (:minimised-tile-bar-drag :bar w c
     ((:press 0 t) (:motion 9 0) (:release 30)) (:restore))
    (:minimised-container-click :bar box c
     ((:press 0 t) (:release 30)) (:restore))
    (:minimised-container-double :bar box c
     ((:press 0 t) (:release 0)
      (:press 100 nil) (:release 100))
     (:restore))
    (:minimised-container-drag :bar box c
     ((:press 0 t) (:motion 9 0) (:release 30)) (:restore))
    (:minimised-window-tab-click :bar w c
     ((:press 0 t) (:release 30)) (:restore))
    (:minimised-window-tab-double :bar w c
     ((:press 0 t) (:release 0)
      (:press 100 nil) (:release 100))
     (:restore))
    (:minimised-window-tab-drag :bar w c
     ((:press 0 t) (:motion 9 0) (:release 30)) (:restore))
    (:other-tab-click :bar w c
     ((:press 0 nil) (:release 30)) (:focus))
    (:other-tab-double :bar w c
     ((:press 0 nil) (:release 30)
      (:press 100 nil) (:release 130))
     (:focus :focus))
    (:other-tab-drag :bar w c
     ((:press 0 nil) (:motion 9 0) (:release 30)) (:focus))
    ;; 220 ms is still within the interval; 221 ms is past it.
    (:second-press-at-220 :tile-title w c
     ((:press 0 nil) (:press 220 nil)) (:focus :focus :minimise))
    (:second-press-at-221 :tile-title w c
     ((:press 0 nil) (:press 221 nil)) (:focus :focus))
    ;; 100 to 600 ms is a 500 ms hold, but press to press is 0 to 100 ms.
    (:float-second-press-held :float-title w c
     ((:press 0 nil) (:release 50)
      (:press 100 nil) (:release 600))
     (:focus :focus :minimise))
    ;; A pair clears the stored press, so a third press starts again.
    (:third-press-after-pair :tile-title w c
     ((:press 0 nil) (:press 100 nil) (:press 150 nil))
     (:focus :focus :minimise :focus))
    (:press-on-another-subject-between :tile-title a c
     ((:press 0 nil) (:press 50 nil :subject b) (:press 100 nil))
     (:focus :focus :focus))
    ;; The two cells are EQUAL and not EQ.
    (:same-subject-another-cell :tile-title w ,(list :c)
     ((:press 0 nil) (:press 50 nil :cell ,(list :c)))
     (:focus :focus))
    ;; 8 px is not past the threshold; 9 px is.
    (:eight-pixels-in-the-second-press :float-title w c
     ((:press 0 nil) (:release 30)
      (:press 100 nil) (:motion 8 0) (:release 130))
     (:focus :focus :minimise))
    (:nine-pixels-in-the-first-press :float-title w c
     ((:press 0 nil) (:motion 9 0) (:release 30)
      (:press 100 nil) (:release 130))
     (:focus :move :focus))
    (:tab-then-title :bar w c
     ((:press 0 nil) (:press 50 nil :kind :tile-title)) (:focus :focus))
    (:title-then-tab :tile-title w c
     ((:press 0 nil) (:press 50 nil :kind :bar)) (:focus :focus))
    (:open-container-bar-double :bar box c
     ((:press 0 nil) (:press 100 nil)) (:focus :focus))
    ;; The first press lost its hold when the float was opened by other means.
    (:open-press-after-a-shaded-one :float-title w c
     ((:press 0 t) (:press 100 nil) (:release 130)) (:focus))
    (:minimised-window-double :bar w c
     ((:press 0 t) (:press 100 nil)) (:restore))))

(test passes-threshold-p-reads-drag-threshold
  (flet ((check (threshold cases)
           (let ((orrery.model:*drag-threshold* threshold))
             (loop for (dx dy expected) in cases
                   do (is (eq expected (passes-threshold-p dx dy))
                          "threshold ~D: ~D,~D should give ~S"
                          orrery.model:*drag-threshold* dx dy expected)))))
    ;; 8 px is at the threshold, not past it; sqrt(6^2+6^2) = 8.49 is past,
    ;; sqrt(5^2+6^2) = 7.81 is not; either sign counts.
    (check 8 '((8 0 nil) (9 0 t) (-9 0 t)
               (0 8 nil) (0 -9 t)
               (8 1 t) (6 6 t) (-6 -6 t)
               (5 6 nil) (-5 6 nil) (5 -6 nil)))
    ;; With a threshold of 5, 6 px is past it and a 4,3 move (5 px) is not.
    (check 5 '((5 0 nil) (6 0 t) (-6 0 t)
               (0 5 nil) (0 -6 t)
               (4 3 nil) (4 4 t) (-4 -4 t)
               (1 5 t) (-1 5 t) (3 4 nil)))))

(test a-table-of-presses-and-releases-gives-the-designs-outcomes
  (let ((*drag-threshold* 8))
    (check-gestures *gesture-cases*)))

(defparameter *gesture-ignore-cases*
  `((:tile-restore-press-starts-the-interval :bar w c
     ((:press 0 t) (:press 220 nil) (:press 221 nil))
     (:restore :focus))
    ;; Held from 1000 to 2000 ms; the interval counts from the release.
    (:float-restore-release-starts-the-interval :float-title w c
     ((:press 1000 t) (:release 2000)
      (:press 2220 nil) (:press 2221 nil) (:release 2230))
     (:restore :focus))
    (:ignored-press-on-a-float-title :bar w c
     ((:press 0 t) (:press 100 nil :subject f :kind :float-title))
     (:restore))
    (:ignored-press-on-a-tile-title :bar w c
     ((:press 0 t) (:press 100 nil :subject f :kind :tile-title))
     (:restore))
    (:ignored-press-on-a-tab :bar w c
     ((:press 0 t) (:press 100 nil :subject f :kind :bar))
     (:restore))
    (:ignored-press-on-a-shaded-bar :bar w c
     ((:press 0 t) (:press 100 t :subject x) (:press 150 t :subject f :kind :float-title)
      (:release 160))
     (:restore))
    ;; 250 is 150 ms after the ignored press at 100, but it was no first press.
    (:ignored-press-is-no-first-press :bar w c
     ((:press 0 t)
      (:press 100 nil :kind :tile-title)
      (:press 250 nil :kind :tile-title))
     (:restore :focus))
    (:minimise-ignores-nothing :tile-title w c
     ((:press 0 nil) (:press 100 nil) (:press 110 t :kind :bar))
     (:focus :focus :minimise :restore))
    (:plain-click-ignores-nothing :tile-title w c
     ((:press 0 nil) (:press 50 nil :subject x :kind :tile-title))
     (:focus :focus))))

(test presses-are-ignored-for-one-interval-after-a-restore
  (check-gestures *gesture-ignore-cases*)
  (is (eq :ignored
          (nth-value 1 (clicks-pressed
                        (clicks-dragged
                         (clicks-released
                          (clicks-pressed (make-clicks) (make-press :shaded-p t) +interval+)
                          0 +interval+))
                        (make-press :time 220) +interval+)))
      "a drag with a modifier ended the interval"))
