;;;; Shared drop helpers for the pure drop tests (SL-040 PHASE-02).

(in-package #:orrery/tests)

(defun floating-entries (&rest entries)
  "A floating list from (ITEM MARKS BOX) triples."
  (loop for (item marks box) in entries
        collect (child-with (first (floating-list-of (list (cons item marks))))
                            :box box)))

;;; The drop proposal (SL-040 PHASE-03)

(defun dropped-hint (drag inputs proposal)
  "The HINT-BOX of DRAG's item DROPPED by PROPOSAL into the tree and floating list of
INPUTS, or NIL when that is refused."
  (multiple-value-bind (tree floating applied-p)
      (dropped (plan-inputs-tree inputs) (plan-inputs-floating inputs)
               (drag-item drag) proposal)
    (and applied-p
         (hint-box drag (plan-inputs-with inputs :tree tree :floating floating)))))

(defun drop-drag (item point plan &key (start point) floating-p)
  "A placing drag of ITEM at POINT, (x . y), in PLAN, started at START."
  (move-drag item plan :start start :point point :floating-p floating-p))

(defun drop-tile-rect (plan window)
  "The tile WINDOW occupies in PLAN, with PLAN's placed bars."
  (orrery.model::window-tile-rect plan window (plan-placement plan window)
                                  (placed-bars plan)))

(defun bar-press-point (plan item &key (fraction 1/2))
  "A point in ITEM's press span on PLAN's first placed bar holding it, at
FRACTION of the span, at the bar's middle row."
  (loop for placed in (placed-bars plan)
        for box = (placed-bar-box placed)
        for spans = (orrery.model::bar-press-spans
                     (orrery.model::placed-bar-bar placed) (third box))
        for span = (find item spans :key #'first :test #'same-item-p)
        when span
          return (destructuring-bind (x y width height) box
                   (declare (ignore width))
                   (destructuring-bind (subject start . end) span
                     (declare (ignore subject))
                     (cons (+ x start (floor (* (- end start) fraction)))
                           (+ y (floor height 2)))))))

(defun is-proposal (proposal operation target where window)
  "Check PROPOSAL names OPERATION, TARGET (by SAME-ITEM-P), WHERE and WINDOW."
  (is-true proposal "expected a proposal, got NIL")
  (when proposal
    (is (eq operation (proposal-operation proposal))
        "proposal operation ~S, expected ~S"
        (proposal-operation proposal) operation)
    (is (if target
            (same-item-p target (proposal-target proposal))
            (null (proposal-target proposal)))
        "proposal target ~S, expected ~S"
        (proposal-target proposal) target)
    (is (equal where (proposal-where proposal))
        "proposal where ~S, expected ~S"
        (proposal-where proposal) where)
    (is (if window
            (same-item-p window (proposal-window proposal))
            (null (proposal-window proposal)))
        "proposal window ~S, expected ~S"
        (proposal-window proposal) window)))

(defun is-no-proposal (proposal)
  "Check PROPOSAL is NIL."
  (is-false proposal "expected no proposal, got ~S" proposal))

(defun band-style ()
  "A barred style with non-zero gaps, rings and borders and titles, so a
titled tile's geometry differs from its client box."
  (barred-style :inner-gap 10 :rings '((1 0 0) (2 0 0))
                :inner-border (make-ring :width 1)
                :container-border 2 :title-bars t))

(defun band-plan ()
  "B in a nested column beside A in a 980 wide area under BAND-STYLE: B's tile
is (490 0 490 300) and its parent column's content (490 0 490 600)."
  (barred-plan '(share-h () a (share-v () b c)) :history '(b)
               :area (rect 0 0 980 600) :style (band-style)))

;;; The hint box (SL-040 PHASE-03, VT-3)

(defun recorded-inputs (plan &optional zoom)
  "The plan inputs PLAN, a rule plan, records, with ZOOM, a ZOOM-INPUTS or NIL."
  (make-plan-inputs :tree (plan-tree plan) :floating (plan-floating plan)
                    :area (plan-area plan) :history (plan-history plan)
                    :style (plan-style plan) :camera (plan-camera plan)
                    :stacking (plan-stacking plan) :dialogs (plan-dialogs plan)
                    :zoom zoom))

(defun drop-box-tile (proposal plan)
  "The tile PROPOSAL's :float box names in PLAN, read with PLAN's float style,
or NIL when PROPOSAL is NIL."
  (and proposal
       (floating-tile (proposal-box proposal) (plan-area plan)
                      (floating-style (plan-style plan)))))
