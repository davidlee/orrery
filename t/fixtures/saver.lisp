;;;; Saver fixtures (SL-017): a state path in a temporary directory, a saver on
;;;; it whose reports a test can read, and the file as a decoded state.
;;;;
;;;; A test publishes with PUBLISH and waits with AWAIT-FILE-STATE; it never
;;;; reads the file's text, only what it decodes to (compare FILE-STATE-FORM
;;;; with SNAPSHOT-STATE-FORM).

(in-package #:orrery/tests)

;;; Paths and directories

(defmacro with-state-path ((path) &body body)
  "Run BODY with PATH, a state-file path in a fresh directory of mode 0700;
nothing exists at it yet. The directory is deleted afterwards."
  `(call-with-socket-path (lambda (,path) ,@body)))

(defun directory-entry-names (path)
  "The names of the files and subdirectories in the directory of PATH, sorted."
  (let ((directory (uiop:ensure-directory-pathname (directory-of path))))
    (sort (append (mapcar #'file-namestring (uiop:directory-files directory))
                  (mapcar (lambda (entry) (car (last (pathname-directory entry))))
                          (uiop:subdirectories directory)))
          #'string<)))

(defun remove-directory-of (path)
  "Delete the directory of PATH, and what it holds."
  (uiop:delete-directory-tree (uiop:ensure-directory-pathname (directory-of path))
                              :validate t :if-does-not-exist :ignore))

(defun restore-directory-of (path)
  "Make the directory of PATH again, empty, with mode 0700."
  (let ((directory (directory-of path)))
    (ensure-directories-exist (uiop:ensure-directory-pathname directory))
    (sb-posix:chmod directory #o700)))

(defun make-nonempty-directory-at (path)
  "Make PATH a directory with a file in it, so that nothing can be renamed or
unlinked onto it."
  (ensure-directories-exist (uiop:ensure-directory-pathname path))
  (with-open-file (stream (concatenate 'string path "/keep") :direction :output)
    (write-line "x" stream)))

(defun permission-bits (path)
  "The permission bits of the file at PATH, as an integer."
  (logand #o7777 (sb-posix:stat-mode (sb-posix:stat path))))

(defun file-size (path)
  "The size in octets of the file at PATH."
  (sb-posix:stat-size (sb-posix:stat path)))

;;; The file's content

(defun stream-octets (stream)
  "Every octet STREAM, a binary input stream, has left, as a vector."
  (let ((octets (make-array 0 :element-type '(unsigned-byte 8) :adjustable t
                              :fill-pointer t)))
    (loop for octet = (read-byte stream nil)
          while octet do (vector-push-extend octet octets))
    (coerce octets '(simple-array (unsigned-byte 8) (*)))))

(defun file-octets (path)
  "The octets of the file at PATH."
  (with-open-file (stream path :element-type '(unsigned-byte 8))
    (stream-octets stream)))

(defun file-inode (path)
  "The inode of the file at PATH, not following a link; NIL when there is none."
  (second (path-identity path)))

(defun file-state (path)
  "The file at PATH read as the restart-state reader does, a saved state: NIL when there is
no file, and (values NIL problem) when it does not read, including when reading it exhausts
the stack (a file nested too deeply). It asserts nothing, so a wait may call it often."
  (handler-case
      (with-open-file (stream path :if-does-not-exist nil)
        (when stream
          (multiple-value-bind (format session problem) (read-restart-header stream)
            (declare (ignore session))
            (if problem
                (values nil problem)
                (decode-restart-state stream format)))))
    (serious-condition (condition)
      (values nil (princ-to-string (type-of condition))))))

(defun file-state-form (path)
  "FILE-STATE of PATH as a body literal (see SAVED-STATE-FORM), for a file of one monitor:
NIL when there is no file, and (values NIL problem) when it does not read. A caller compares
its answer with SNAPSHOT-STATE-FORM's."
  (multiple-value-bind (saved problem) (file-state path)
    (if saved
        (saved-state-form saved)
        (values nil problem))))

(defun file-context-names (path)
  "The name of each context the file at PATH decodes to, in file order; NIL when
the file does not read."
  (mapcar (lambda (context) (getf context :name))
          (getf (file-state-form path) :contexts)))

(defun file-context-attributes (path id)
  "The attribute record the file at PATH holds for the context with ID, as the
reader decodes it; NIL when the file has no such context or the context has none."
  (getf (find id (getf (file-state-form path) :contexts)
              :key (lambda (context) (getf context :id)) :test #'equal)
        :attributes))

(defun snapshot-state-form (snapshot)
  "What the file for SNAPSHOT decodes to, as a body literal."
  (saved-state-form (round-trip snapshot)))

(defun await-file-state (path snapshot)
  "Wait until the file at PATH decodes to what SNAPSHOT encodes to: true if it
does within the deadline."
  (let ((expected (snapshot-state-form snapshot)))
    (wait-for (lambda () (equal expected (file-state-form path))) :interval 0.005)))

;;; Snapshots that differ

(defun windows-snapshot (count &key params)
  "A snapshot of one share-h container, with PARAMS, over COUNT windows (at
most 7). Snapshots of different COUNTs decode to different states."
  (snapshot-of :contexts (list (list :tree `(share-h ,params ,@(subseq '(a b c d e f g)
                                                                        0 count))))))

(defun left-out-params ()
  "Params of which the codec writes :ratio and leaves out :hook, noting it."
  (list :ratio 3/5 :hook #'car))

(defun too-deep-snapshot ()
  "A snapshot whose tree is one level past the depth bound: the codec writes
it, and the decoder refuses it."
  (let ((tree (container 'share-h :children (list (child 'a)))))
    (dotimes (level +restart-state-max-depth+)
      (setf tree (container 'share-h :children (list (child tree)))))
    (snapshot-of :contexts (list (list :tree tree)))))

;;; Reports

(defclass report-recorder (sb-gray:fundamental-character-output-stream)
  ((lock :initform (sb-thread:make-mutex :name "report recorder") :reader recorder-lock)
   (text :initform (make-array 0 :element-type 'character :adjustable t :fill-pointer t)
         :reader recorder-text))
  (:documentation "A character output stream that keeps what is written to it,
safe to read from one thread while another writes."))

(defmethod sb-gray:stream-write-char ((stream report-recorder) character)
  (sb-thread:with-mutex ((recorder-lock stream))
    (vector-push-extend character (recorder-text stream)))
  character)

(defmethod sb-gray:stream-line-column ((stream report-recorder))
  (sb-thread:with-mutex ((recorder-lock stream))
    (let ((text (recorder-text stream)))
      (- (length text) (1+ (or (position #\Newline text :from-end t) -1))))))

(defvar *saver-reports* nil
  "The REPORT-RECORDER that WITH-SAVER's saver writes its reports to.")

(defun reported-lines ()
  "The lines the saver has reported so far, oldest first."
  (let ((recorder *saver-reports*))
    (remove "" (uiop:split-string (sb-thread:with-mutex ((recorder-lock recorder))
                                    (copy-seq (recorder-text recorder)))
                                  :separator '(#\Newline))
            :test #'string=)))

(defun reported-count (fragment)
  "The number of reported lines that contain FRAGMENT."
  (count-if (lambda (line) (search fragment line :test #'char-equal))
            (reported-lines)))

(defun await-report (fragment &optional (count 1))
  "Wait until at least COUNT reported lines contain FRAGMENT: true if they do
within the deadline."
  (wait-for (lambda () (>= (reported-count fragment) count)) :interval 0.005))

;;; The saver

(defmacro with-saver ((saver path &key (delay 0.05) (session '*saved-session*))
                      &body body)
  "Run BODY with SAVER, a saver on PATH, whose reports go to a fresh recorder
\(read them with REPORTED-LINES). The saver is stopped afterwards; a test may
stop it earlier."
  `(let ((*saver-reports* (make-instance 'report-recorder)))
     (let ((,saver (let ((*error-output* *saver-reports*))
                     (start-saver :path ,path :session ,session :delay ,delay))))
       (unwind-protect (progn ,@body)
         (let ((*error-output* *saver-reports*))
           (stop-saver ,saver))))))

(defun publish (saver snapshot &optional old)
  "Give SNAPSHOT to SAVER as the WM thread does, with OLD the snapshot before
it, through its subscriber."
  (funcall (saver-subscriber saver) old snapshot))

(defun file-after-publish (saver path snapshot &optional old)
  "Give SAVER SNAPSHOT with OLD before it, stop SAVER so it writes at once what
its handoff holds, and answer (values state exists): the file at PATH decoded as
FILE-STATE-FORM gives it, and whether there is a file."
  (publish saver snapshot old)
  (stop-saver saver)
  (values (file-state-form path) (and (probe-file path) t)))

(defun publish-and-await (saver path snapshot)
  "Publish SNAPSHOT, then check that the file at PATH comes to hold it."
  (publish saver snapshot)
  (is-true (await-file-state path snapshot)
           "the saver never wrote the published state to ~A" path))

(defun put-text (path text)
  "Make PATH hold TEXT, written as UTF-8."
  (with-open-file (stream path :direction :output :if-exists :supersede
                               :external-format :utf-8)
    (write-string text stream)))
