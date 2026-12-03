(in-package #:orrery/tests)

;;; The cell's plan reaches real clients: three foot windows take the sizes the
;;; plan gives them, and the plan names exactly the tree's windows.

(def-suite* arrangement :in :integration)

(test sizes-reach-clients
  (with-session (display)
    (declare (ignore display))
    (is-true (wait-for (lambda () (in-wm (wm-area *wm*)))) "river reported no area")
    (spawn-windows 3)
    (await-plan-sizes)
    (multiple-value-bind (plan-windows tree-windows)
        (in-wm (values (mapcar #'car (cell-plan (current-cell *wm*)))
                       (tree-windows (cell-tree (current-cell *wm*)))))
      (is (= 3 (length plan-windows)))
      (is (null (set-exclusive-or plan-windows tree-windows))
          "the plan names ~S, the tree holds ~S" plan-windows tree-windows))))
