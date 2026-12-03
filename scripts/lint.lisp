;;;; Compile orrery and its tests from scratch; exit non-zero on any compiler
;;;; warning, style warnings included, in orrery's own files. Vendored code is
;;;; compiled too but not counted, nor are load-time redefinition notices.
;;;; Undefined names are reported once, after the whole compilation, with no
;;;; file to blame: they count, wherever they come from.
;;;; Layer violations (an upward package reference or qualified name) count
;;;; like warnings. See design § The layer check.

(defvar *warnings* '())

(defvar *this-script* *load-truename*)

(defun warning-source ()
  "Where a warning comes from: the file being compiled, else the file being
loaded (FiveAM compiles each test body while its fasl loads), else :deferred
for an undefined name reported at the end of the whole compilation. NIL for
vendored code, which is not counted."
  (let ((file (or *compile-file-truename*
                  (and (not (equal *load-truename* *this-script*)) *load-truename*))))
    (cond ((null file) :deferred)
          ((search "/vendor/" (namestring file)) nil)
          (t file))))

(handler-bind ((warning (lambda (c)
                          (let ((source (warning-source)))
                            (when (and source
                                       (not (typep c 'sb-kernel:redefinition-warning)))
                              (push (format nil "~A: ~A" source c) *warnings*))))))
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
