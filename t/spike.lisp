(in-package #:orrery/tests)

(def-suite* spike :in :integration)

(defun window-sizes ()
  "Sizes the windows actually took, as reported by river, sorted."
  (sort-sizes (call-in-wm (lambda ()
                            (mapcar (lambda (w) (list (window-width w) (window-height w)))
                                    (wm-windows *wm*))))))

(defun layout-sizes (layout count area)
  (sort-sizes (mapcar (lambda (r) (list (rect-width r) (rect-height r)))
                      (funcall layout count area))))

(defun sort-sizes (sizes)
  (sort (copy-list sizes) (lambda (a b) (or (< (first a) (first b))
                                            (and (= (first a) (first b))
                                                 (< (second a) (second b)))))))

(defun settles-to (layout count area)
  "True once the real windows take the sizes LAYOUT gives them."
  (let ((expected (layout-sizes layout count area)))
    (wait-for (lambda () (equal expected (window-sizes))))))

(defun columns (count area)
  (loop for (x . width) in (split-evenly (rect-x area) (rect-width area) count)
        collect (rect x (rect-y area) width (rect-height area))))

(defun rows (count area)
  (loop for (y . height) in (split-evenly (rect-y area) (rect-height area) count)
        collect (rect (rect-x area) y (rect-width area) height)))

(test layout-reaches-windows-and-reloads-live
  (with-headless-river (display)
    (with-orrery (display)
      (let ((area (wait-for (lambda () (call-in-wm (lambda () (wm-area *wm*)))))))
        (is-true area "river reported no output area")
        (spawn "foot")
        (spawn "foot")
        (is-true (settles-to 'master-stack 2 area)
                 "windows never took master-stack sizes: ~S" (window-sizes))
        ;; Hot reload: point *layout* at a symbol, then redefine the function
        ;; it names, as a DEFUN at the REPL would.
        (let ((old-layout *layout*))
          (unwind-protect
               (progn
                 (setf (fdefinition 'spike-layout) #'columns
                       *layout* 'spike-layout)
                 (refresh)
                 (is-true (settles-to 'columns 2 area)
                          "windows never took column sizes: ~S" (window-sizes))
                 (setf (fdefinition 'spike-layout) #'rows)
                 (refresh)
                 (is-true (settles-to 'rows 2 area)
                          "windows never took row sizes: ~S" (window-sizes)))
            (setf *layout* old-layout)))))))
