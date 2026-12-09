;;;; RFC-004 T5 timing: what it costs to evaluate a layout plan, against the
;;;; edit that precedes it. Evidence, not a test: nothing asserts.
;;;; Date: 2026-12-09.
;;;; Cases: a flat share-h root, b master-stack root, c share-h/share-v
;;;; alternating to depth 5 with windows spread over the leaves, d tabbed root.
;;;; Run from the repo root:
;;;;   CL_SOURCE_REGISTRY="$PWD/:$PWD/vendor//" sbcl --noinform --non-interactive --load .doctrine/rfc/004/rfc-004-t5-timing.lisp
;;;; (or, without sbcl on PATH, prefix with: nix develop -c sh -c '...')
;;;;
;;;; For each case and N this reports, in microseconds per call: EVALUATE of
;;;; the tree, one TREE-MOVE of its last window towards :left, and NORMALISE of
;;;; the tree; and the bytes consed per EVALUATE.
(require :asdf)
(handler-bind ((warning #'muffle-warning)) (asdf:load-system "orrery"))
(in-package :orrery.model)

;;; The area is the size of a real output, so that 100 windows still have
;;; area and no rule takes a short path for empty tiles. The style is the zero
;;; style, as in t/plan.lisp:78, `(evaluate tree *tile* nil (make-style))`: no
;;; gaps, rings or tab bars, so a tabbed container reserves nothing.

(defparameter *case-area* (rect 0 0 2560 1440)
  "A 2560 by 1440 output.")
(defparameter *case-style* (make-style)
  "The zero style (t/plan.lisp:78).")

;;; Trees

(defun window-list (n)
  "N windows, keywords, in tree order."
  (loop for i below n collect (intern (format nil "W~D" i) :keyword)))

(defun alternate-rule (rule)
  (if (eq rule 'share-h) 'share-v 'share-h))

(defun nested-tree (windows depth rule)
  "WINDOWS spread across the leaves of a tree alternating RULE, to DEPTH."
  (if (or (zerop depth) (null (rest windows)))
      (container rule :children (mapcar #'child windows))
      (let ((mid (floor (length windows) 2)))
        (container rule
                   :children (list (child (nested-tree (subseq windows 0 mid)
                                                       (1- depth)
                                                       (alternate-rule rule)))
                                   (child (nested-tree (subseq windows mid)
                                                       (1- depth)
                                                       (alternate-rule rule))))))))

(defun case-tree (case n)
  "The tree of CASE, one of :a :b :c :d, holding N windows."
  (let ((windows (window-list n)))
    (ecase case
      (:a (container 'share-h :children (mapcar #'child windows)))
      (:b (container 'master-stack :children (mapcar #'child windows)))
      (:c (nested-tree windows 5 'share-h))
      (:d (container 'tabbed :children (mapcar #'child windows))))))

;;; Timing

(defvar *timing-sink* nil
  "Keeps the last result of a timed call live past the loop.")

(declaim (notinline keep-live))

(defun keep-live (value)
  "Record VALUE, and answer it: the call cannot be dropped as dead code."
  (setf *timing-sink* value)
  value)

(defun measure (function)
  "Values: microseconds per call of FUNCTION, bytes consed per call, and the
call count. The timed loop is grown until it runs at least 0.2 s, after a full
GC and a warm-up of at least 200 calls. (The clock here ticks in about a
millisecond, so a short probe would read zero.)"
  (dotimes (i 200) (keep-live (funcall function)))
  (loop with calls = 1000
        with limit = 5000000
        do (sb-ext:gc :full t)
           (let* ((bytes-before (sb-ext:get-bytes-consed))
                  (start (get-internal-real-time)))
             (dotimes (i calls) (keep-live (funcall function)))
             (let* ((elapsed (- (get-internal-real-time) start))
                    (microseconds (/ (* elapsed 1000000d0)
                                     internal-time-units-per-second calls))
                    (bytes (/ (- (sb-ext:get-bytes-consed) bytes-before)
                              (float calls 1d0))))
               (if (and (< elapsed (* 0.2d0 internal-time-units-per-second))
                        (< calls limit))
                   (setf calls (* calls 4))
                   (return (values microseconds bytes calls)))))))

(defun safe-measure (function)
  "MEASURE's three values, or four, the last the condition text when FUNCTION
signals an error."
  (handler-case (multiple-value-list (measure function))
    (error (condition) (list nil nil nil (format nil "~A" condition)))))

;;; The table

(defun print-row (case n tree)
  (let* ((windows (tree-windows tree))
         (history windows)
         (window (car (last windows)))
         (evaluate (safe-measure (lambda () (evaluate tree *case-area* history *case-style*))))
         (move (safe-measure (lambda () (tree-move tree window :left))))
         (normalise (safe-measure (lambda () (normalise tree)))))
    (flet ((cell (result index)
             (if (nth index result)
                 (format nil "~,2F" (nth index result))
                 "error")))
      (format t "~&~4A ~4D  ~13A ~14A ~14A ~A"
              case n
              (cell evaluate 0)
              (cell move 0)
              (cell normalise 0)
              (cell evaluate 1))
      (loop for result in (list evaluate move normalise)
            for label in '("evaluate" "tree-move" "normalise")
            when (nth 3 result)
              do (format t "  ! ~A: ~A" label (nth 3 result)))
      (terpri))))

(format t "~&~A~%~A~%"
        "RFC-004 T5 timing: microseconds per call, bytes consed per evaluate"
        (format nil "~&~A  N    evaluate us    tree-move us    normalise us   consed/evaluate (B)"
                "case"))

(loop for case in '(:a :b :c :d)
      do (loop for n in '(1 4 10 30 100)
               for tree = (case-tree case n)
               do (print-row case n tree)))

(format t "~&~%SBCL ~A, ~A~%"
        (lisp-implementation-version)
        (machine-version))
