;;;; What the publish point's, the manage drain's and the restore tests share:
;;;; a subscriber that records what it was given, the names of a snapshot's
;;;; contexts, a recorded manage sequence and the requests it sends, a mailbox
;;;; post, and a WM with saved windows that publishes what a sequence leaves.

(in-package #:orrery/tests)

(defun publish-recorder ()
  "A state subscriber that records its calls, and a function that returns them:
\(values SUBSCRIBER CALLS). CALLS gives a list of (OLD NEW), oldest first."
  (let ((calls '()))
    (values (lambda (old new)
              (push (list old new) calls))
            (lambda ()
              (reverse calls)))))

(defun snapshot-names (snapshot)
  "The name of each context of SNAPSHOT, in its order: a string or NIL."
  (mapcar #'live-context-name (snapshot-contexts snapshot)))

(defun escaped (thunk)
  "Call THUNK; return the serious condition that escaped it, or NIL. A condition
that is not an ERROR would otherwise reach the debugger, which the suite's
non-interactive run turns into an abort."
  (handler-case (progn (funcall thunk) nil)
    (serious-condition (condition) condition)))

(defun unwinding-item ()
  "An item that unwinds the MANAGE of MANAGE-RECORDED: DRAIN contains every
condition, so only a non-local exit leaves the sequence."
  (leaving-item :manage-unwound))

(defun manage-recorded (wm &key (functions *manage-requests*) results signals
                             (around #'funcall)
                             (error-output (make-string-output-stream)))
  "The requests one MANAGE of WM sends, oldest first, as MANAGE-SENT records them
\(an escaping error last, as (:error text)), for FUNCTIONS with RESULTS, and
whether MANAGE was unwound, as two values. SIGNALS makes requests fail, as for
REQUESTS-SENT. MANAGE is unwound by stack exhaustion, as SKIP-EVENT does, or by
an UNWINDING-ITEM, and the unwind is not recorded as a request; any other
serious condition that escapes fails the test. AROUND is called with the thunk
that runs MANAGE. *ERROR-OUTPUT* is ERROR-OUTPUT, a string stream, and the root
keymap a test's. *WM* is WM, as on the WM thread."
  (let ((*wm* wm)
        (*cursor-theme* (theme-manage-runs-with wm))
        (*error-output* error-output)
        (unwound-p nil)
        (sent '()))
    (with-test-root ((test-keymap))
      (let ((stray (escaped
                    (lambda ()
                      (setf sent
                            (requests-sent
                             functions
                             (lambda ()
                               (funcall around
                                        (lambda ()
                                          (setf unwound-p t)
                                          (catch :manage-unwound
                                            (handler-case (progn (manage wm)
                                                                 (setf unwound-p nil))
                                              (storage-condition ()))))))
                             :results results :signals signals))))))
        (when stray
          (fail "a serious condition escaped MANAGE: ~S" stray))))
    (values sent unwound-p)))

(defun post-all (wm &rest items)
  "Post each of ITEMS to WM's mailbox, in order."
  (dolist (item items)
    (post (wm-mailbox wm) item)))

(defun snapshot-window (mint name)
  "An adopted window whose id MINT mints and whose river identifier is derived
from NAME, a string: one a snapshot keeps."
  (identified-window (funcall mint) :identifier (format nil "river-~A" name)))

(defun saved-wm (&key subscribers (contexts '((:name "other"))) held-p pending-restore
                   (seats (list (make-seat :seat))))
  "A WM with the windows A and B tiled in its current context, B focused last, and
CONTEXTS as for MAKE-TEST-WM. Its subscribers are SUBSCRIBERS, then a recorder:
\(values WM A B CALLS), CALLS a function that returns the recorder's calls (see
PUBLISH-RECORDER). Both windows are registered and carry river identifiers; the
ids and the WM's contexts come from one minter, so every id is a valid one."
  (let* ((mint (alphabet-minter))
         (a (snapshot-window mint "a"))
         (b (snapshot-window mint "b")))
    (multiple-value-bind (recorder calls) (publish-recorder)
      (let ((wm (make-test-wm :minter mint :tree (list 'share-h nil a b)
                              :focus (and seats (list a b)) :seats seats
                              :contexts contexts
                              :subscribers (append subscribers (list recorder))
                              :held-p held-p :pending-restore pending-restore)))
        (register-windows wm a b)
        (values wm a b calls)))))

(defmacro with-saved-wm ((wm a b calls &rest saved-wm-keys) &body body)
  "Run BODY with WM, A, B and CALLS bound to the values of SAVED-WM with
SAVED-WM-KEYS, under the configuration a manage sequence reads."
  `(with-manage-config
     (multiple-value-bind (,wm ,a ,b ,calls) (saved-wm ,@saved-wm-keys)
       (declare (ignorable ,a ,b ,calls))
       ,@body)))

(defun call-count (calls)
  "How many times the recorder behind CALLS has been called."
  (length (funcall calls)))

(defun last-published (calls)
  "The new snapshot of the recorder's last call."
  (second (first (last (funcall calls)))))

(defun published-keyboard (calls)
  "The keyboard plist of the last snapshot the recorder behind CALLS published."
  (snapshot-keyboard (last-published calls)))

(defun published-keymap (calls)
  "The keymap plist of the last snapshot the recorder behind CALLS published."
  (snapshot-keymap (last-published calls)))
