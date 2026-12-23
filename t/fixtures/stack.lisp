;;;; Stack exhaustion, for the tests of what contains it.

(in-package #:orrery/tests)

(defun recurse-forever (depth)
  "Exhaust the control stack: not a tail call, so every frame stays."
  (1+ (recurse-forever (1+ depth))))

(defclass exhausted-stream (sb-gray:fundamental-character-output-stream) ()
  (:documentation "An output stream whose every write signals stack
exhaustion: a serious condition that is not an ERROR."))

(defmethod sb-gray:stream-write-char ((stream exhausted-stream) char)
  (declare (ignore char))
  (error 'storage-condition))

;;; Conditions whose report misbehaves, for the tests of what renders one.

(define-condition secretive (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (write-string "SECRET-TEXT" stream)))
  (:documentation "A condition whose report text is distinctive."))

(define-condition runaway-report (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition stream))
             (recurse-forever 0)))
  (:documentation "A condition whose report exhausts the control stack."))

(define-condition failing-report (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition stream))
             (error "the report fails")))
  (:documentation "A condition whose report signals."))

(defvar *counted-reports* 0
  "How many times a COUNTED-REPORT condition's report has run.")

(define-condition counted-report (error) ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (incf *counted-reports*)
             (write-string "counted text" stream)))
  (:documentation "A condition whose report counts its calls, in *COUNTED-REPORTS*."))

(defun deeply-nested-list (depth)
  "A list nested DEPTH levels, ((( ... NIL ... ))), built without recursion:
printing it, or any recursive walk, exhausts the control stack."
  (let ((list '()))
    (dotimes (level depth list)
      (setf list (list list)))))

(defun deeply-nested-tree (depth leaf &optional beside)
  "A tree nested DEPTH containers around LEAF, built without recursion, in an
outer container that also holds BESIDE before the nesting when given: printing
or any recursive walk exhausts the control stack."
  (let ((deep leaf))
    (dotimes (level depth)
      (setf deep (container 'outer :children (list (child deep)))))
    (container 'outer :children (if beside
                                    (list (child beside) (child deep))
                                    (list (child deep))))))
