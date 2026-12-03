;;;; Compile orrery and its tests from scratch; exit non-zero on any compiler
;;;; warning, style warnings included, in orrery's own files. Vendored code is
;;;; compiled too but not counted, nor are load-time redefinition notices.
;;;; Layer violations (an upward package reference or qualified name) count
;;;; like warnings. See design § The layer check.

(defvar *warnings* '())

(defun compiling-orrery-file-p ()
  (let ((file *compile-file-truename*))
    (and file (not (search "/vendor/" (namestring file))))))

(handler-bind ((warning (lambda (c)
                          (when (compiling-orrery-file-p)
                            (push (format nil "~A: ~A" *compile-file-truename* c)
                                  *warnings*)))))
  (asdf:compile-system "orrery/integration"
                       :force '("orrery" "orrery/tests" "orrery/integration")))

;; The layer checker is loaded only after compiling, so this script reads fine
;; even though package orrery/layers does not exist when it is read.
(asdf:load-system "orrery/layers")
(let* ((package (find-package "ORRERY/LAYERS"))
       (layers (symbol-value (find-symbol "*LAYERS*" package)))
       (violations (funcall (find-symbol "TREE-VIOLATIONS" package)
                            layers
                            (asdf:system-relative-pathname "orrery" "src/"))))
  (dolist (violation violations)
    (push (format nil "layer: ~A" violation) *warnings*)))

(format t "~&~{~A~%~}lint: ~D warning~:P~%" (reverse *warnings*) (length *warnings*))
(uiop:quit (if *warnings* 1 0))
