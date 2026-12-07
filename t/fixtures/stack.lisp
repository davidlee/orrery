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

(defun deeply-nested-list (depth)
  "A list nested DEPTH levels, ((( ... NIL ... ))), built without recursion:
printing it, or any recursive walk, exhausts the control stack."
  (let ((list '()))
    (dotimes (level depth list)
      (setf list (list list)))))
