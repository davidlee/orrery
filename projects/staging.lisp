;;;; Files written beside their destinations, to be renamed over them together or
;;;; removed. Each rename is atomic, the set of them is not (DEC-464).
;;;; WRITE-RESTART-STATE in src/session/restart-state.lisp also writes and
;;;; renames, but one file in one step, synced to the disk: these can be exported
;;;; again, that cannot.

(in-package #:orrery.projects)

(defstruct (staged (:constructor make-staged (file destination))
                   (:copier nil) (:predicate nil))
  "FILE, a pathname, holds what is to be at DESTINATION, a normalised path."
  (file nil :read-only t)
  (destination nil :read-only t))

(define-condition replacement-error (error)
  ((destination :initarg :destination :reader replacement-error-destination)
   (replaced :initarg :replaced :reader replacement-error-replaced
             :documentation "The destinations replaced before it, in order.")
   (cause :initarg :cause :reader replacement-error-cause))
  (:report (lambda (condition stream)
             (format stream "Could not replace ~A: ~A~@[~%Already replaced: ~{~A~^, ~}~]"
                     (replacement-error-destination condition)
                     (replacement-error-cause condition)
                     (replacement-error-replaced condition)))))

(defun fresh-pathname-beside (destination)
  "A new name in DESTINATION's directory. It has no type, which RENAME-FILE would
add to a destination that has none."
  (make-pathname :name (format nil ".projects-~36R"
                               (random (expt 36 8) (make-random-state t)))
                 :type nil
                 :defaults (native-pathname destination)))

(defun stage-file (writer content destination)
  "Have WRITER, a function of CONTENT and a stream, write a new file beside
DESTINATION. An error leaves no file."
  (let ((file (fresh-pathname-beside destination)))
    (with-open-file (stream (ensure-directories-exist file)
                            :direction :output :if-exists :error
                            :external-format :utf-8)
      (funcall writer content stream)
      ;; a full disk shows here, while the stream still deletes what it made
      (finish-output stream))
    (make-staged file destination)))

(defun remove-staged (files)
  "Delete those of the staged FILES that have not replaced their destinations."
  (dolist (staged files)
    (ignore-errors (delete-file (staged-file staged)))))

(defun stage-files (writers content)
  "Stage CONTENT once for each of WRITERS, a list of (destination . writer): all
of them or, on an unwind, none."
  (let ((files '())
        (complete nil))
    (unwind-protect
         (loop for (destination . writer) in writers
               do (push (stage-file writer content destination) files)
               finally (setf complete t)
                       (return (reverse files)))
      (unless complete (remove-staged files)))))

(defun replace-destinations (files)
  "Rename the staged FILES over their destinations, in order, as far as the first
that fails: that is a REPLACEMENT-ERROR."
  (let ((replaced '()))
    (dolist (staged files)
      (let ((destination (staged-destination staged)))
        (handler-case (rename-file (staged-file staged) (native-pathname destination))
          (error (cause)
            (error 'replacement-error :destination destination
                                      :replaced (reverse replaced)
                                      :cause cause)))
        (push destination replaced)))))
