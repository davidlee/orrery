;;;; The new orrery, loaded from the checkout this file is in, and what its
;;;; format 8 asks of a file of format 7 (CHR-046): a floating entry has its own
;;;; box, (weight marks box identifier), where it was (weight marks identifier) and
;;;; its window had the box. Each entry is given its window's box, which the
;;;; window keeps as the one it remembers. Any fault signals, and writes no file.
(let ((*error-output* (make-broadcast-stream))) ; quiet: loading says much
  (require :asdf)
  (require :sb-posix))

(defparameter *tree*
  (truename (merge-pathnames "../../../../" (uiop:pathname-directory-pathname (truename *load-truename*))))
  "The checkout: this file is in its .doctrine/backlog/chore/046/.")

(let ((*standard-output* (make-broadcast-stream)) (*error-output* (make-broadcast-stream)))
  (asdf:initialize-source-registry
   `(:source-registry (:directory ,*tree*) (:tree ,(merge-pathnames "vendor/" *tree*))
                      :inherit-configuration))
  (asdf:load-system "orrery"))

(unless (equal *tree* (truename (asdf:system-source-directory "orrery")))
  (error "it loaded from ~A" (asdf:system-source-directory "orrery")))
(unless (eql 8 (symbol-value (uiop:find-symbol* '#:+restart-state-format+ '#:orrery.model)))
  (error "~A is not of format 8" *tree*))

(defun model (name &rest arguments)
  "Call the function NAME of the new orrery's model. A second value that is a string,
or a third, is a problem, and signals."
  (let ((values (multiple-value-list (apply #'uiop:symbol-call '#:orrery.model name arguments))))
    (when (some #'stringp (rest values)) (error "~A" (find-if #'stringp (rest values))))
    (values-list values)))

(defun boxed-entry (entry windows)
  "ENTRY, (weight marks identifier), with the box of its window among the saved WINDOWS."
  (destructuring-bind (weight marks identifier) entry
    (let ((window (find identifier windows :test #'equal
                                           :key (lambda (window) (getf window :identifier)))))
      (list weight marks (or (getf window :box) (error "the float ~A has no box" identifier))
            identifier))))

(defun converted-header (header)
  "HEADER, the header of a file of format 7, for format 8."
  (unless (eql 7 (getf (rest header) :format)) (error "the file is not of format 7"))
  (let ((new (copy-list header)))
    (setf (getf (rest new) :format) 8)
    new))

(defun converted-context (context windows)
  "The saved CONTEXT with the entries it floats each in its box."
  (let ((new (copy-list context)))
    (setf (getf new :floating)
          (mapcar (lambda (entry) (boxed-entry entry windows)) (getf context :floating)))
    new))

(defun converted-body (body)
  "BODY, the body of a file of format 7, for format 8."
  (let ((new (copy-list body)))
    (setf (getf new :contexts)
          (mapcar (lambda (context) (converted-context context (getf body :windows)))
                  (getf body :contexts)))
    new))

(defun decoded-identifiers (path)
  "The identifiers of the windows the new orrery reads at PATH."
  (with-open-file (stream path :external-format :utf-8)
    (model '#:read-restart-header stream)
    (mapcar (lambda (facts) (model '#:window-facts-identifier facts))
            (model '#:saved-state-windows (model '#:decode-restart-state stream)))))

(defun convert-file (old new)
  "Write OLD, a file of format 7, to NEW in format 8, as the encoder prints it; return
the identifiers of its windows, as the new orrery reads them."
  (destructuring-bind (header body)
      (with-open-file (stream old :external-format :utf-8)
        (list (converted-header (model '#:read-restart-form stream "header"))
              (converted-body (model '#:read-restart-form stream "body"))))
    (with-open-file (stream new :direction :output :if-exists :supersede :external-format :utf-8)
      (with-standard-io-syntax
        (let ((*package* (find-package :keyword)) (*print-readably* nil))
          (format stream "~S~%~S~%" header body)))))
  (decoded-identifiers new))
