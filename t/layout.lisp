(in-package #:orrery/tests)

(def-suite* spike-master-stack :in :unit)

(defparameter *area* (rect 0 0 1000 600))

(test no-windows
  (is (null (spike-master-stack 0 *area*))))

(test one-window-fills-area
  (is (equalp (list *area*) (spike-master-stack 1 *area*))))

(test two-windows-split-columns
  (is (equalp (list (rect 0 0 500 600) (rect 500 0 500 600))
              (spike-master-stack 2 *area*))))

(test stack-shares-right-column
  (is (equalp (list (rect 0 0 500 600)
                    (rect 500 0 500 300)
                    (rect 500 300 500 300))
              (spike-master-stack 3 *area*))))

(test last-tile-absorbs-remainder
  (let ((rects (spike-master-stack 4 (rect 10 20 1001 601))))
    (is (equalp (rect 10 20 500 601) (first rects)))
    (is (equalp (list 200 200 201) (mapcar #'rect-height (rest rects))))
    (is (= (+ 20 601) (let ((last (car (last rects))))
                        (+ (rect-y last) (rect-height last)))))))
