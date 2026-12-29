;;;; What a launched session runs: scripts/session from this checkout, or, in an
;;;; external run, an installed executable, whose image every launched process
;;;; must prove to be (SL-057, RV-317 F-6).

(in-package #:orrery/tests)

(defstruct (external-run (:constructor make-external-run (executable image)))
  "What an external run exercises: the program it launches, and the image the
process that results is of, both native namestrings."
  executable image)

(defvar *external-run* nil
  "The EXTERNAL-RUN under way, or NIL in a source run.")

(defun checkout-session-script ()
  (uiop:native-namestring
   (asdf:system-relative-pathname "orrery" "scripts/session")))

(defun session-program ()
  "The program a launched session runs."
  (if *external-run*
      (external-run-executable *external-run*)
      (checkout-session-script)))

(defun resolved-path (path)
  "PATH, every link followed, as a native namestring."
  (uiop:native-namestring (truename (uiop:parse-native-namestring path))))

(defun external-selection (executable image)
  "The external run of EXECUTABLE, an absolute path to a program, and IMAGE, the
image it starts: EXECUTABLE's own when IMAGE is NIL or empty. Signal an error for
a path that is missing, relative or, for EXECUTABLE, not executable."
  (flet ((absolute (name value)
           (unless (and value (uiop:string-prefix-p "/" value))
             (error "~A must be an absolute path, not ~S." name value))
           (unless (probe-file (uiop:parse-native-namestring value))
             (error "~A names no file: ~A" name value))
           value))
    (absolute "ORRERY_EXECUTABLE" executable)
    (unless (orrery.session::program-file-p executable)
      (error "ORRERY_EXECUTABLE is not executable: ~A" executable))
    (make-external-run
     executable
     (resolved-path (if (plusp (length image))
                        (absolute "ORRERY_EXECUTABLE_IMAGE" image)
                        executable)))))

;;; The identity of a launched process: it reports it itself, from inside, so
;;; there is no other process to find and no race with its end.

(defun identity-init-file (init-file)
  "The text of an init file that writes the executable of the process that loads it
to the file $ORRERY_TEST_IDENTITY, a line, and then loads INIT-FILE."
  (format nil "(with-open-file (out (uiop:getenv \"ORRERY_TEST_IDENTITY\")
                     :direction :output :if-exists :supersede)
  (write-line (sb-posix:readlink \"/proc/self/exe\") out))
(load ~S)~%"
          (uiop:native-namestring init-file)))

(defun write-once (path text)
  "Make TEXT the whole of the file at PATH, unless it is already: a session that
is loading it must not find it half written."
  (unless (equal text (file-text path))
    (write-text path text)))

(defun reported-executable (report)
  "The path a process wrote, as a line, to the file REPORT, or NIL."
  (let* ((text (file-text report))
         (end (and text (position #\Newline text))))
    (and end (subseq text 0 end))))

(defun identity-problem (executable image)
  "Why the process that reported EXECUTABLE, NIL for none, is not of the image at
the path IMAGE; NIL when it is."
  (let ((image (resolved-path image)))
    (cond ((null executable)
           "a launched session never reported what it runs")
          ((string/= executable image)
           (format nil "a launched session runs ~A, not the image ~A" executable image)))))

;;; The runs, and what each says it exercised

(defun river-exercised ()
  "The river on PATH and its version."
  (format nil "river ~A, ~A"
          (orrery.session::program-on-path "river")
          (uiop:run-program '("river" "-version")
                            :output '(:string :stripped t) :error-output :output)))

(defmethod suite-heading ((suite (eql :integration)))
  (format nil "source run: scripts/session and orrery in the test image, ~A"
          (river-exercised)))

(defmethod suite-heading ((suite (eql :external)))
  (format nil "external run: ~A, image ~A, ~A"
          (external-run-executable *external-run*)
          (external-run-image *external-run*)
          (river-exercised)))

(defun run-external ()
  "Run the tests that launch orrery against ORRERY_EXECUTABLE, whose image is
ORRERY_EXECUTABLE_IMAGE when that is a wrapper (see EXTERNAL-SELECTION)."
  (let ((*external-run* (external-selection (uiop:getenv "ORRERY_EXECUTABLE")
                                            (uiop:getenv "ORRERY_EXECUTABLE_IMAGE"))))
    (run-suite :external)))
