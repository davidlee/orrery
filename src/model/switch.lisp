;;;; The pending switch: a snapshot of a focus history and a position in it.
;;;;
;;;; The window at the position is the candidate. The snapshot fixes only the
;;;; order of candidates and is never written back; the effective history is
;;;; built from the live history. See design § The switcher (The pending
;;;; switch, The effective history); DEC-058.

(in-package #:orrery.model)

(defstruct (pending-switch (:constructor %make-pending-switch (snapshot position)))
  "A snapshot of a focus history and the position of the candidate in it."
  (snapshot '() :type list :read-only t)
  (position 1 :type (integer 0) :read-only t))

(defun switch-at-position (switch position)
  "SWITCH moved to POSITION, taken modulo the snapshot's length."
  (let ((snapshot (pending-switch-snapshot switch)))
    (%make-pending-switch snapshot (mod position (length snapshot)))))

(defun start-switch (history)
  "A pending switch over HISTORY at position 1, the previous window; NIL with
fewer than two windows."
  (when (rest history)
    (%make-pending-switch history 1)))

(defun switch-step (switch direction)
  "SWITCH moved one place, :NEXT (older) or :PREVIOUS (newer), wrapping over
the snapshot."
  (switch-at-position switch (+ (pending-switch-position switch)
                                (ecase direction (:next 1) (:previous -1)))))

(defun switch-candidate (switch)
  "The window at SWITCH's position."
  (nth (pending-switch-position switch) (pending-switch-snapshot switch)))

(defun switch-forget (switch window)
  "SWITCH without WINDOW. The position follows its candidate; if WINDOW was
the candidate, the next window takes its place, wrapping. SWITCH itself when
WINDOW is not in the snapshot; NIL once the snapshot is empty."
  (let* ((snapshot (pending-switch-snapshot switch))
         (index (position window snapshot :test #'eq))
         (position (pending-switch-position switch)))
    (cond ((null index) switch)
          ((null (rest snapshot)) nil)
          (t (let ((remaining (remove window snapshot :test #'eq)))
               (switch-at-position
                (%make-pending-switch remaining 0)
                (if (< index position) (1- position) position)))))))

(defun effective-history (history switch)
  "HISTORY with SWITCH's candidate raised; HISTORY itself when SWITCH is NIL or
its candidate is no longer in HISTORY."
  (if (and switch (member (switch-candidate switch) history :test #'eq))
      (history-raise history (switch-candidate switch))
      history))
