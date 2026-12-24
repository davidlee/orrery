;;;; The pending gestures: a switch, a snapshot of a focus history and a
;;;; position in it, and a step, a subject in a cell.
;;;;
;;;; The entry at the position is the candidate. The snapshot fixes only the
;;;; order of candidates and is never written back; the effective history is
;;;; built from the live history and the candidate its caller resolves, an
;;;; occurrence in the cell that shows the window now. Entries are occurrences
;;;; in a seat's switch and may be windows alone, so comparisons use `equal`.
;;;; See design § Focus history (Model layer) and § The switcher; DEC-058,
;;;; DEC-106, DEC-264.

(in-package #:orrery.model)

(defstruct (pending-switch (:constructor %make-pending-switch (snapshot position)))
  "A snapshot of a focus history and the position of the candidate in it."
  (snapshot '() :type list :read-only t)
  (position 1 :type (integer 0) :read-only t))

(defstruct (pending-step (:constructor pending-step (subject cell)))
  "A reach step: what it landed on and the cell it was taken in, all it keeps.
The subject as it stands, its window and the next step's origin are derived on
each read (DEC-364)."
  (subject nil :read-only t)   ; a window, or the id of a container
  (cell nil :read-only t))     ; the cell the step was taken in

(defun step-onto (subject cell)
  "A pending step onto SUBJECT, a window or a container, in CELL: a container is
held by its id, which survives a tree edit's rebuild (DEC-364)."
  (pending-step (if (container-p subject) (container-id subject) subject) cell))

(defun switch-at-position (switch position)
  "SWITCH moved to POSITION, taken modulo the snapshot's length."
  (let ((snapshot (pending-switch-snapshot switch)))
    (%make-pending-switch snapshot (mod position (length snapshot)))))

(defun start-switch (history)
  "A pending switch over HISTORY at position 1, the previous entry; NIL with
fewer than two entries."
  (when (rest history)
    (%make-pending-switch history 1)))

(defun switch-step (switch direction &optional (offered-p (constantly t)))
  "SWITCH moved :NEXT (older) or :PREVIOUS (newer), wrapping over the snapshot, to
the first entry on the way that OFFERED-P accepts, by default the adjacent one. At the
same place when it accepts no other."
  (loop with step = (ecase direction (:next 1) (:previous -1))
        for places from 1 below (length (pending-switch-snapshot switch))
        for moved = (switch-at-position switch (+ (pending-switch-position switch)
                                                  (* places step)))
        when (funcall offered-p (switch-candidate moved))
          return moved
        finally (return switch)))

(defun switch-candidate (switch)
  "The entry at SWITCH's position."
  (nth (pending-switch-position switch) (pending-switch-snapshot switch)))

(defun switch-forget (switch entry)
  "SWITCH without ENTRY. The position follows its candidate; if ENTRY was the
candidate, the next entry takes its place, wrapping. SWITCH itself when ENTRY
is not in the snapshot; NIL once the snapshot is empty."
  (let* ((snapshot (pending-switch-snapshot switch))
         (index (position entry snapshot :test #'equal))
         (position (pending-switch-position switch)))
    (cond ((null index) switch)
          ((null (rest snapshot)) nil)
          (t (let ((remaining (remove entry snapshot :test #'equal)))
               (switch-at-position
                (%make-pending-switch remaining 0)
                (if (< index position) (1- position) position)))))))

(defun switch-drop (switch predicate)
  "SWITCH with each snapshot entry PREDICATE accepts forgotten; NIL once the
snapshot is empty."
  (reduce (lambda (switch entry)
            (when switch
              (if (funcall predicate entry)
                  (switch-forget switch entry)
                  switch)))
          (pending-switch-snapshot switch)
          :initial-value switch))

(defun effective-history (history candidate)
  "HISTORY with CANDIDATE, an occurrence in a cell or NIL, raised first; HISTORY
itself when CANDIDATE is NIL. CANDIDATE is raised whether or not HISTORY holds
it: a window pinned while it is the switch's candidate has no occurrence in the
pinned cell yet."
  (if candidate
      (mru-raise history candidate)
      history))
