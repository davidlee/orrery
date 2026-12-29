(in-package #:orrery.model)

;;; Containment: the one handler that stops a failure of a piece of work, and
;;; the one place a stopped failure is reported (DEC-444). The report goes to a
;;; sink the session above sets; this layer knows nothing of the session.

(defun say-guarded (control &rest arguments)
  "Say one line on stderr, prefixed orrery: and a space: CONTROL's text
formatted with ARGUMENTS as FORMAT's ~? takes them. The report, or a stream
that fails, is silent: a report must not be the fault it reports."
  (handler-case
      (let ((*print-pretty* nil))     ; no pprint dispatch: no user code
        (format *error-output* "~&orrery: ~?~%" control arguments))
    (serious-condition () nil)))

(defparameter *report-length-limit* 400
  "The most characters of a condition's text a report keeps.")

(defparameter *frame-limit* 40
  "The most frames a failure's backtrace names.")

(defun surrogate-p (character)
  "True when CHARACTER is a surrogate code point: SBCL can hold one, and no
encoder accepts it."
  (<= #xD800 (char-code character) #xDFFF))

(defun on-one-line (text)
  "TEXT with line breaks as spaces and a surrogate as U+FFFD."
  (substitute-if
   (code-char #xFFFD) #'surrogate-p
   (substitute-if #\Space (lambda (char) (member char '(#\Newline #\Return))) text)))

(defun bounded-line (control &rest arguments)
  "CONTROL formatted with ARGUMENTS as one bounded line (ON-ONE-LINE): printing bounded
in length, depth and cycles, never readably, cut to *REPORT-LENGTH-LIMIT*
characters."
  (let ((text (let ((*print-length* 20)
                    (*print-level* 4)
                    (*print-circle* t)
                    (*print-readably* nil)
                    (*print-pretty* nil))
                (apply #'format nil control arguments))))
    (on-one-line (subseq text 0 (min (length text) *report-length-limit*)))))

(defun condition-report (condition)
  "CONDITION as one bounded line of text, for the error log and stderr. A
STORAGE-CONDITION is reported by its type alone, and so is a condition whose
printing signals. A custom :report or PRINT-OBJECT is trusted extension code;
it runs where the report is made: at a containment point, after the unwind of the
unit that failed, and in the skip hook, where it skips, before any unwind."
  (flet ((type-text () (princ-to-string (type-of condition))))
    (if (typep condition 'storage-condition)
        (type-text)
        (handler-case
            (bounded-line "~A" condition)
          (serious-condition () (type-text))))))

(defun frame-names (&optional condition)
  "The names of the frames above the caller, newest first, at most
*FRAME-LIMIT*, each as a string; NIL for a STORAGE-CONDITION CONDITION, whose
stack has no room for the work, and NIL if the walk itself fails."
  (unless (typep condition 'storage-condition)
    (handler-case
        (let ((names '()))
          (sb-debug:map-backtrace
           (lambda (frame)
             (push (let ((*print-length* 5) (*print-level* 3) (*print-pretty* nil))
                     (princ-to-string (sb-di:debug-fun-name (sb-di:frame-debug-fun frame))))
                   names))
           :count *frame-limit*)
          (nreverse names))
      (serious-condition () nil))))

(deftype failure-kind ()
  "What a contained failure was: a step's (:CONTAINED), a commit action's
(:EFFECT), or a unit's rollback (:RESTORE-FAILED)."
  '(member :contained :effect :restore-failed))

(defun default-report (kind what condition frames)
  "The sink with no session: one line on stderr naming WHAT and CONDITION."
  (declare (ignore kind frames))
  (say-guarded "~A failed: ~A" what (condition-report condition)))

(defvar *report-contained* #'default-report
  "A function of (KIND WHAT CONDITION FRAMES), called once for each failure a
containment point stops. The session sets the global value, so every thread of
it reports through its sink; a test may bind it.")

(defun report-contained (kind what condition frames)
  "Call the sink for a stopped failure. A sink that fails is silent."
  (handler-case (funcall *report-contained* kind what condition frames)
    (serious-condition () nil)))

(defun call-contained (what thunk &key on-failure (kind :contained))
  "Call THUNK, the step named by the string WHAT, and return its values. Any
serious condition it signals is stopped, interrupts and storage conditions
included: the stack unwinds, running every restore, then the failure is
reported once to *REPORT-CONTAINED* under KIND, and ON-FAILURE's value for the
condition is returned, or NIL. What the step did before failing stays."
  (check-type kind failure-kind)
  (destructuring-bind (condition . frames)
      (block stopped
        (handler-bind ((serious-condition
                         (lambda (condition)
                           (return-from stopped
                             (cons condition (frame-names condition))))))
          (return-from call-contained (funcall thunk))))
    (report-contained kind what condition frames)
    (and on-failure (funcall on-failure condition))))

(defun run-contained (what thunks)
  "Call each of THUNKS in order, each as its own CALL-CONTAINED step named by
the string WHAT: the mailbox's work, or steps that must not fail their caller.
A serious condition in one is stopped and reported, and the rest still run."
  (dolist (thunk thunks)
    (call-contained what thunk)))
