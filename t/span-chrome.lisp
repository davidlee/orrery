;;;; The run's chrome: the selection outline round each member of the
;;;; run, each where the picture shows it, in place of the selected container's.

(in-package #:orrery/tests)

(def-suite* span-chrome :in :unit)

(defun span-plan (form &key (history '(a)))
  "The barred plan of FORM under a style whose selection outline has a width."
  (barred-plan form :history history
                    :style (barred-style :selection-width 2
                                         :selection-colour *outline-colour*)))

(defun shown-box (plan item)
  "The box (x y width height) ITEM shows as in PLAN's picture, or nil."
  (let ((rect (orrery.model::shown-item-rect plan (placed-bars plan) item)))
    (and rect (orrery.model::rect-box rect))))

(defun second-item (plan)
  "The second child of PLAN's root."
  (child-item (second (container-children (plan-tree plan)))))

(test each-member-is-outlined-inside-its-own-rect
  (let* ((plan (span-plan '(share-h () a b) :history '(a)))
         (items (orrery.model::selection-outline plan (placed-bars plan) '(a b))))
    (is (= 8 (length items)) "four strips a member, not four round both")
    (loop for window in '(a b)
          for (top) on items by #'cddddr
          for (x y) = (shown-box plan window)
          do (is (equal (list :screen x y) (chrome-item-origin top))
                 "~A's box starts at ~A's corner" window window))))

(test a-container-member-shows-as-its-own-rect-not-as-its-windows
  (let* ((plan (span-plan '(share-h () a (share-v () b c)) :history '(b)))
         (entry (second (plan-containers plan))))
    (is (equal (orrery.model::rect-box (container-entry-rect entry))
               (shown-box plan (second-item plan))))
    (is (not (equal (shown-box plan (second-item plan)) (shown-box plan 'b))))))

(test a-folded-container-member-shows-as-its-strip
  (let* ((plan (span-plan *fold-beside-an-open-child*))
         (folds (orrery.model::folded-container-rects plan (placed-bars plan))))
    (is (equal (orrery.model::rect-box (cdr (first folds)))
               (shown-box plan (second-item plan))))))

(test the-window-a-folded-container-stands-for-shows-as-nothing
  ;; RV-120 F-5. A folded container publishes one strip, and the strip's subject is
  ;; the container, not the window it stands for: the window takes no box of its
  ;; own, so a run over folded tabs cannot claim that strip once per member. The
  ;; container itself still resolves to the strip (the test above).
  (let* ((plan (span-plan *fold-beside-an-open-child*))
         (bars (placed-bars plan))
         (container (second-item plan))
         (fold (first (orrery.model::folded-container-rects plan bars)))
         (window (car fold))
         (strip (orrery.model::rect-box (cdr fold))))
    (is (equal strip (shown-box plan container)) "fixture: the container shows as its strip")
    (is (null (shown-box plan window)) "the window the strip stands for shows as nothing")
    (is (null (orrery.model::selection-outline plan bars (list window)))
        "so a run over it draws no box at all")))

(test a-member-the-picture-does-not-show-takes-no-box
  (let* ((plan (span-plan *fold-beside-an-open-child*))
         (buried (first (tree-windows (second-item plan)))))
    (is (null (shown-box plan buried)))
    (is (= 4 (length (orrery.model::selection-outline
                      plan (placed-bars plan) (list 'a buried))))
        "the one member that shows is the one outlined")))

(test a-seats-run-is-outlined-in-place-of-its-selected-container
  (let* ((wm (outline-wm))
         (seat (wm-seat wm)))
    (run-command-as wm seat #'start-span)       ; a run of one, on c
    (run-command-as wm seat #'span-backward)    ; b and c
    (let ((both '((0 :top) (0 :bottom) (0 :left) (0 :right)
                  (1 :top) (1 :bottom) (1 :left) (1 :right))))
      (is (equal both (outline-strips wm)))
      (run-command-as wm seat #'leave-keymap)
      (is (equal both (outline-strips wm)) "and still, once the mode is left"))))

(test a-stale-plan-in-the-mode-outlines-the-focus-alone-and-nothing-after
  ;; the mode outlines the focus even when its selection is void. Once the
  ;; mode is left the run is still void, and a single window is not outlined.
  (let* ((wm (outline-wm :stale t))
         (seat (wm-seat wm)))
    (run-command-as wm seat #'start-span)
    (is-true (seat-selecting-p seat) "fixture: the run's mode is up")
    (is (= 4 (length (outline-strips wm))) "the focus alone is outlined")
    (run-command-as wm seat #'leave-keymap)
    (is (null (outline-strips wm)))))
