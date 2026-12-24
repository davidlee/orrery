;;;; Compile orrery and its tests from scratch and load them; exit non-zero on
;;;; any compiler warning, style warnings included, in orrery's own files.
;;;; Dependencies are built first and not counted, nor are load-time
;;;; redefinition notices.
;;;; Undefined names are reported once, after the whole compilation, with no
;;;; file to blame: they count, wherever they come from. A name a test body
;;;; reads before its definition is reported that way, since FiveAM compiles
;;;; each body when its fasl loads (IMP-110): search t/ for it.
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

(defparameter *own-systems*
  '("orrery" "orrery/layers" "orrery/tests" "orrery/integration"
    "orrery/projects" "orrery/projects-tests")
  "The systems loaded, compiled from scratch and counted.")

;; Build their other dependencies first, outside the count. On a cold fasl
;; cache vendored code compiles here, so an undefined name it leaves, reported
;; at the end of the compilation unit with no file to blame, cannot count
;; (ISS-008).
(apply #'asdf:load-systems
       (set-difference (mapcan (lambda (name)
                                 (copy-list (asdf:system-depends-on
                                             (asdf:find-system name))))
                               *own-systems*)
                       *own-systems*
                       :test #'equal))

(handler-bind ((warning (lambda (c)
                          (let ((source (warning-source)))
                            (when (and source
                                       (not (typep c 'sb-kernel:redefinition-warning)))
                              (push (format nil "~A: ~A" source c) *warnings*))))))
  ;; Load before compiling from scratch: it is what compiles a test body, and
  ;; it cannot follow, because compiling integration loads orrery/tests on the
  ;; way, which leaves the later load with nothing to do.
  ;; The library's tests stand apart: integration does not reach them.
  (asdf:load-system "orrery/integration")
  (asdf:load-system "orrery/projects-tests")
  (asdf:compile-system "orrery/integration" :force *own-systems*)
  (asdf:compile-system "orrery/projects-tests"
                       :force '("orrery/projects-tests")))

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
