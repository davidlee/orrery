(in-package #:orrery.model)

;;;; The drop proposal and the pure applier. See design § The drop proposal and § dropped.

;;; What a press carries

(defun carried-item (floating window)
  "What a window press on WINDOW carries: the item of the float holding WINDOW
and T when WINDOW floats, else WINDOW and NIL."
  (let ((entry (holding-entry floating window)))
    (if entry
        (values (child-item entry) t)
        (values window nil))))

(defun bar-carried-item (floating subject)
  "What a bar press on SUBJECT carries: the item of SUBJECT's float and T when
SUBJECT is an entry's item, else SUBJECT and NIL."
  (let ((entry (floating-entry floating subject)))
    (if entry
        (values (child-item entry) t)
        (values subject nil))))

;;; Applying a drop

(defun settle-floating (floating)
  "FLOATING with each entry settled and empty entries dropped; FLOATING itself
when nothing changes."
  (let ((settled (mapcar #'settled-entry floating)))
    (if (every #'eq settled floating)
        floating
        (remove nil settled))))

(defun settle-dropped (tree floating)
  "TREE normalised and FLOATING settled: (values tree* floating* applied-p),
applied true."
  (values (normalise tree)
          (settle-floating floating)
          t))

(defun plain-float-p (floating item)
  "ITEM's entry when ITEM is a plain float of FLOATING, a window that floats
alone; else NIL."
  (and (not (container-p item))
       (floating-entry floating item)))

(defun drop-target (tree floating proposal)
  "PROPOSAL's target resolved again in TREE and FLOATING after the take, and a
\:join tab's anchor resolved in WHERE: (values target where), or NIL when either
is missing or the target is the root of its holding tree; a plain float is
lifted rather than refused."
  (let* ((target (resolved-item tree floating (proposal-target proposal)))
         (where (proposal-where proposal))
         (anchor (and (consp where)
                      (resolved-item tree floating (second where)))))
    (when (and target
               (or (plain-float-p floating target)
                   (rest (lineage (holding-tree tree floating target) target)))
               (or (not (consp where)) anchor))
      (values target (if (consp where) (list (first where) anchor) where)))))

(defun insert-dropped (held item child position)
  "HELD with ITEM inserted at POSITION, its marks restored from CHILD."
  (tree-set-marks (tree-insert held item position)
                  item (constantly (child-marks child))))

(defun put-dropped (tree floating item child proposal)
  "TREE and FLOATING with ITEM, taken out as CHILD, put by PROPOSAL:
\(values tree* floating* applied-p), NIL when the target does not resolve."
  (let ((operation (proposal-operation proposal)))
    (if (eq operation :float)
        (values tree
                (append floating
                        (list (child-with (fresh-child child)
                                          :box (proposal-box proposal))))
                t)
        (multiple-value-bind (target where)
            (drop-target tree floating proposal)
          (if (null target)
              (values tree floating nil)
              (let* ((entry (plain-float-p floating target))
                     (floating (if entry
                                   (substitute (lifted-entry tree floating target)
                                               entry floating :test #'eq)
                                   floating)))
                (multiple-value-bind (tree floating)
                    (with-holding-tree
                        tree floating target
                      (lambda (held)
                        (ecase operation
                          ((:beside :band)
                           (insert-dropped held item child
                                           (list :beside target where)))
                          (:join
                           (if where
                               (insert-dropped held item child where)
                               (tree-joined held target child 'tabbed))))))
                  (values tree floating t))))))))

(defun dropped (tree floating item proposal)
  "Apply PROPOSAL to TREE and FLOATING carrying ITEM: (values tree* floating*
applied-p). When APPLIED-P is NIL both collections come back unchanged.
\:box changes nothing; :swap exchanges ITEM and the target (EXCHANGED); every
other operation resolves ITEM, takes it out, resolves a named target again, puts
ITEM by operation, and settles."
  (flet ((settled (tree* floating* applied-p)
           (if applied-p
               (settle-dropped tree* floating*)
               (values tree floating nil))))
    (case (proposal-operation proposal)
      (:box (values tree floating t))
      (:swap (multiple-value-call #'settled
               (exchanged tree floating item (proposal-target proposal))))
      (t
       (let ((resolved (resolved-item tree floating item)))
         (if resolved
             (multiple-value-bind (tree* floating* child)
                 (taken-out tree floating resolved)
               (multiple-value-call #'settled
                 (put-dropped tree* floating* resolved child proposal)))
             (values tree floating nil)))))))
