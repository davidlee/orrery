;;;; Compile orrery and its tests from scratch; exit non-zero on any compiler
;;;; warning, style warnings included, in orrery's own files. Vendored code is
;;;; compiled too but not counted, nor are load-time redefinition notices.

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

(format t "~&~{~A~%~}lint: ~D warning~:P~%" (reverse *warnings*) (length *warnings*))
(uiop:quit (if *warnings* 1 0))
